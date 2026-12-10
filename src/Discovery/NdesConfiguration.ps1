# The certificate templates an NDES server is configured to use (FIX-6, ruling B4-15 of AUDIT-6B Part G, under the conditions of
# owner decision D11). Read-only and in-box.
#
# What is read, per NDES host, from its registry (HKLM\SOFTWARE\Microsoft\Cryptography\MSCEP): the three template names NDES asks its
# CA for, EncryptionTemplate, GeneralPurposeTemplate and SignatureTemplate. Nothing else.
#
# How: one CIM session over WS-Management (WinRM, port 5985, Kerberos as the running account, no credentials of its own) to the host,
# and only the read method GetStringValue of the in-box WMI registry provider StdRegProv. Nothing is written; no remote command,
# process, service or file is created; not the Remote Registry service (it would be started on demand: a change, hard rule 1).
# Bounded (hard rule 4, ruling B4-15): only a host proven to be NDES in this run (it answered GetCACaps and GetCACert, and its RA
# certificates name the CA it issues from); every call is time-limited. Rights: remote management is open to the host's administrators
# by default; a normal user is refused and the result is "needs rights" (PERMISSION_DENIED), never a pass and never silence; it does
# not change the exit code (D19, D27). docs/RESEARCH.md ("CA-side settings") says how security software may see such a read.

$script:MspkiNdesConfigSource = 'NdesHost:WMI:StdRegProv'

# Runs inside a separate runspace (Invoke-MspkiTimeLimitedScript), so it must be self-contained.
$script:MspkiNdesConfigReader = {
    param([string]$HostName, [int]$OperationSeconds)
    $r = @{ Outcome = 'Error'; Detail = ''; Templates = @{} }
    $s = $null
    try {
        $opt = New-CimSessionOption -Protocol Wsman
        $s = New-CimSession -ComputerName $HostName -Authentication Kerberos -SessionOption $opt -OperationTimeoutSec $OperationSeconds -ErrorAction Stop
        # DAY-3 N2-2: a WMI return value as an unsigned 32-bit number (HRESULT-safe: 0x80041005 as UInt32 or as a negative Int32 is the
        # same code; never an [int] overflow). -1 when there is no return value.
        $rc = { param($o) if ($null -eq $o -or $null -eq $o.PSObject.Properties['ReturnValue'] -or $null -eq $o.ReturnValue) { return [int64]-1 }; return ([int64]$o.ReturnValue -band 0xFFFFFFFFL) }
        $hklm = [uint32]2147483650
        $key = 'SOFTWARE\Microsoft\Cryptography\MSCEP'
        $found = $false
        foreach ($name in @('EncryptionTemplate', 'GeneralPurposeTemplate', 'SignatureTemplate')) {
            $a = @{ hDefKey = $hklm; sSubKeyName = $key; sValueName = $name }
            $o = Invoke-CimMethod -CimSession $s -Namespace 'root/default' -ClassName 'StdRegProv' -MethodName 'GetStringValue' -Arguments $a -OperationTimeoutSec $OperationSeconds -ErrorAction Stop
            if ((& $rc $o) -eq 0 -and [string]$o.sValue) { $r.Templates[$name] = [string]$o.sValue; $found = $true }
            elseif ((& $rc $o) -eq 5) { $r.Outcome = 'Denied'; $r.Detail = 'the registry provider refused the read (5, access denied)'; return $r }
        }
        if ($found) { $r.Outcome = 'Read' } else { $r.Outcome = 'NoKey'; $r.Detail = 'the host holds no NDES template names (HKLM\SOFTWARE\Microsoft\Cryptography\MSCEP)' }
    }
    catch {
        $e = $_.Exception
        $r.Detail = ([string]$e.Message).Trim()
        $native = ''; try { $native = [string]$e.NativeErrorCode } catch { $native = '' }
        if ($native -eq 'AccessDenied' -or $r.Detail -match '(?i)access is denied|0x80070005|AccessDenied') { $r.Outcome = 'Denied' }
        elseif ($r.Detail -match '(?i)cannot complete the operation|cannot connect|cannot find the computer|cannot be resolved|network path|timed out|timeout|WinRM cannot|no logon servers|0x80338012|0x803381|0x80072ee2') { $r.Outcome = 'NoAnswer' }
        else { $r.Outcome = 'Error' }
    }
    finally { if ($null -ne $s) { try { Remove-CimSession -CimSession $s -ErrorAction SilentlyContinue } catch { $null = $_ } } }
    return $r
}

function Get-MspkiNdesTemplateConfig {
    <#
    .SYNOPSIS
    Reads the three template names an NDES server is configured to use from its own registry, read-only and time-limited (WMI StdRegProv
    over WinRM). Call it only for a host proven to be NDES in this run (B4-15).

    .OUTPUTS
    { HostName; Outcome (Read, Denied, NoAnswer, NoKey, Error, Skipped); Detail; Templates (hashtable: value name -> template name); ElapsedMs }
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$HostName, [int]$TimeoutSeconds = 5, [switch]$SkipNetwork)
    $h = ConvertTo-MspkiHostName $HostName
    $o = [ordered]@{ HostName = $h; Outcome = 'Skipped'; Detail = ''; Templates = @{}; ElapsedMs = [int64]0 }
    if ($SkipNetwork) { $o.Detail = '-SkipNetwork'; return [pscustomobject]$o }
    $key = 'ndesconfig|{0}' -f $h
    $cached = Get-MspkiProbeCacheEntry -Key $key
    if ($null -ne $cached) { return $cached }
    $op = [math]::Max(10, [math]::Min(60, $TimeoutSeconds * 3))
    $limit = [math]::Max(30, $TimeoutSeconds * 6)
    Write-MspkiLog -Message ('NDES templates of {0}: read-only registry read through WMI StdRegProv over WinRM (time limit {1} s).' -f $h, $limit)
    $run = Invoke-MspkiTimeLimitedScript -ScriptBlock $script:MspkiNdesConfigReader -TimeoutSeconds $limit -ArgumentList @($h, $op) -ProgressText 'Reading the templates NDES uses'
    $o.ElapsedMs = [int64]$run.ElapsedMs
    $raw = $null
    if ($run.Completed) { $raw = @($run.Output | Where-Object { $_ -is [hashtable] -and $_.ContainsKey('Outcome') }) | Select-Object -First 1 }
    if ($run.TimedOut) { $o.Outcome = 'NoAnswer'; $o.Detail = ('no answer within {0} s' -f $limit) }
    elseif ($null -eq $raw) { $o.Outcome = 'Error'; $o.Detail = $(if (@($run.Errors).Count -gt 0) { (@($run.Errors) -join '; ') } else { 'the read returned nothing' }) }
    else { $o.Outcome = [string]$raw.Outcome; $o.Detail = [string]$raw.Detail; if ($raw.Templates -is [hashtable]) { $o.Templates = $raw.Templates } }
    $res = [pscustomobject]$o
    $outcome = @{ Read = 'Success'; Denied = 'PermissionDenied'; NoAnswer = 'NoAnswer'; NoKey = 'NotRead'; Error = 'Error' }[$res.Outcome]
    if (-not $outcome) { $outcome = 'NotRead' }
    Add-MspkiMethodOutcome -Method 'NdesHost:Configuration' -Outcome $outcome -ElapsedMs $res.ElapsedMs `
        -Detail $(if ($res.Outcome -eq 'Read') { '{0}: NDES template names read' -f $h } else { '{0}: {1}' -f $h, $res.Detail })
    Set-MspkiProbeCacheEntry -Key $key -Value $res
    return $res
}
