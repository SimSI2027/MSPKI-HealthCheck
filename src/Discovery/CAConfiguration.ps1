# CA-side settings of an Enterprise CA (FIX-2 B1, owner decision D11 of 2026-11-30). Read-only and in-box.
#
# What is read, per Enterprise CA, from the registry of its own host (HKLM\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration\<CA>):
#   AuditFilter                                   CA auditing (which event categories the CA audits)
#   InterfaceFlags                                IF_ENFORCEENCRYPTICERTREQUEST (ESC11)
#   PolicyModules\<active module>\EditFlags        EDITF_ATTRIBUTESUBJECTALTNAME2 (ESC6)
#   PolicyModules\<active module>\DisableExtensionList   the SID security extension left out of every certificate (ESC16)
#   Security                                      the CA's own permissions: Manage CA, Issue and Manage Certificates (ESC7)
#
# How: one CIM session over WS-Management (WinRM, port 5985, Kerberos as the running account, no credentials of its own) to the CA
# host, and only the read methods of the in-box WMI registry provider StdRegProv (GetDWORDValue, GetStringValue, GetBinaryValue,
# GetMultiStringValue). Nothing is written; no remote command, process, service or file is created. Not the Remote Registry
# service: on current Windows Server it is stopped and starts on demand when a client connects, so connecting would start a service
# on the CA host (a change, hard rule 1). docs/RESEARCH.md ("CA-side settings") explains the choice and how AV/EDR tools may see it.
# Bounded (hard rule 4): the host is the dNSHostName of the CA's object in the Enrollment Services container of the Configuration
# partition (an authoritative source); no other host is contacted. Every call is time-limited.
# Rights: remote management on a CA host is open to its administrators by default. A normal user is refused: the result is then
# "needs rights" (PERMISSION_DENIED), never a pass and never silence.

$script:MspkiCaConfigSource = 'CAHost:WMI:StdRegProv'

# Runs inside a separate runspace (Invoke-MspkiTimeLimitedScript), so it must be self-contained.
$script:MspkiCaConfigReader = {
    param([string]$HostName, [string]$CaName, [int]$OperationSeconds)
    $r = @{ Outcome = 'Error'; Detail = ''; ErrorClass = ''; ActiveCa = ''; KeyFound = $false; Values = @{} }
    $s = $null
    try {
        $opt = New-CimSessionOption -Protocol Wsman
        $s = New-CimSession -ComputerName $HostName -Authentication Kerberos -SessionOption $opt -OperationTimeoutSec $OperationSeconds -ErrorAction Stop
        # DAY-3 N2-2: a WMI return value as an unsigned 32-bit number (HRESULT-safe: 0x80041005 as UInt32 or as a negative Int32 is the
        # same code; never an [int] overflow). -1 when there is no return value.
        $rc = { param($o) if ($null -eq $o -or $null -eq $o.PSObject.Properties['ReturnValue'] -or $null -eq $o.ReturnValue) { return [int64]-1 }; return ([int64]$o.ReturnValue -band 0xFFFFFFFFL) }
        $hklm = [uint32]2147483650
        $root = 'SYSTEM\CurrentControlSet\Services\CertSvc\Configuration'
        $get = {
            param([string]$Method, [string]$Key, [string]$Value)
            $a = @{ hDefKey = $hklm; sSubKeyName = $Key; sValueName = $Value }
            $o = Invoke-CimMethod -CimSession $s -Namespace 'root/default' -ClassName 'StdRegProv' -MethodName $Method -Arguments $a -OperationTimeoutSec $OperationSeconds -ErrorAction Stop
            return $o
        }
        $act = & $get 'GetStringValue' $root 'Active'
        if ((& $rc $act) -eq 0) { $r.ActiveCa = [string]$act.sValue }
        $base = '{0}\{1}' -f $root, $CaName
        # The value that every CA configuration key has; return value 2 means the key does not exist.
        $probe = & $get 'GetStringValue' $base 'CommonName'
        if ((& $rc $probe) -eq 2) { $r.Outcome = 'NoCaKey'; $r.Detail = ('no CA configuration named {0} on the host' -f $CaName); return $r }
        $r.KeyFound = $true
        $v = @{}
        $af = & $get 'GetDWORDValue' $base 'AuditFilter'
        $v.AuditFilterRead = ((& $rc $af) -eq 0); if ($v.AuditFilterRead) { $v.AuditFilter = [int64]$af.uValue }
        $v.AuditFilterMissing = ((& $rc $af) -eq 1)
        $if = & $get 'GetDWORDValue' $base 'InterfaceFlags'
        $v.InterfaceFlagsRead = ((& $rc $if) -eq 0); if ($v.InterfaceFlagsRead) { $v.InterfaceFlags = [int64]$if.uValue }
        $pm = & $get 'GetStringValue' ('{0}\PolicyModules' -f $base) 'Active'
        if ((& $rc $pm) -eq 0 -and [string]$pm.sValue) {
            $v.PolicyModule = [string]$pm.sValue
            $pk = '{0}\PolicyModules\{1}' -f $base, $v.PolicyModule
            $ef = & $get 'GetDWORDValue' $pk 'EditFlags'
            $v.EditFlagsRead = ((& $rc $ef) -eq 0); if ($v.EditFlagsRead) { $v.EditFlags = [int64]$ef.uValue }
            $dx = & $get 'GetMultiStringValue' $pk 'DisableExtensionList'
            $v.DisableExtensionListRead = ((& $rc $dx) -eq 0 -or (& $rc $dx) -eq 1)
            $v.DisableExtensionList = @($(if ((& $rc $dx) -eq 0) { @($dx.sValue | ForEach-Object { [string]$_ }) } else { @() }))
        }
        # PQC-1 (Quantum Readiness, design section 3; D11, D52): the CA host's Windows build and update level, and the CA's own key
        # provider and hash algorithm. Read methods only, as above.
        $nt = 'SOFTWARE\Microsoft\Windows NT\CurrentVersion'
        $b = & $get 'GetStringValue' $nt 'CurrentBuildNumber'
        $v.OsRead = ((& $rc $b) -eq 0)
        if ($v.OsRead) {
            $v.OsBuild = [string]$b.sValue
            $u = & $get 'GetDWORDValue' $nt 'UBR'; if ((& $rc $u) -eq 0) { $v.OsUbr = [int64]$u.uValue }
            foreach ($n in @('ProductName', 'DisplayVersion', 'EditionID', 'InstallationType')) { $x = & $get 'GetStringValue' $nt $n; if ((& $rc $x) -eq 0) { $v[('Os' + $n)] = [string]$x.sValue } }
        }
        $ck = '{0}\CSP' -f $base
        $p = & $get 'GetStringValue' $ck 'Provider'
        $v.CspRead = ((& $rc $p) -eq 0)
        if ($v.CspRead) {
            $v.CspProvider = [string]$p.sValue
            $pt = & $get 'GetDWORDValue' $ck 'ProviderType'; if ((& $rc $pt) -eq 0) { $v.CspProviderType = [int64]$pt.uValue }
            foreach ($n in @('CNGHashAlgorithm', 'CNGPublicKeyAlgorithm')) { $x = & $get 'GetStringValue' $ck $n; if ((& $rc $x) -eq 0) { $v[$n] = [string]$x.sValue } }
            $ha = & $get 'GetDWORDValue' $ck 'HashAlgorithm'; if ((& $rc $ha) -eq 0) { $v.HashAlgorithm = [int64]$ha.uValue }
        }
        $sd = & $get 'GetBinaryValue' $base 'Security'
        $v.SecurityRead = ((& $rc $sd) -eq 0)
        if ($v.SecurityRead) { $v.Security = [byte[]]@($sd.uValue) }
        $r.Values = $v
        $r.Outcome = 'Read'
    }
    catch {
        $e = $_.Exception
        $r.Detail = ([string]$e.Message).Trim()
        $hr = 0; try { $hr = [int]$e.HResult } catch { $hr = 0 }
        $native = ''; try { $native = [string]$e.NativeErrorCode } catch { $native = '' }
        $msgId = ''; try { $msgId = [string]$e.MessageId } catch { $msgId = '' }
        $r.ErrorClass = ('{0} {1} {2}' -f $native, $msgId, $hr).Trim()
        if ($native -eq 'AccessDenied' -or $r.Detail -match '(?i)access is denied|0x80070005|AccessDenied') { $r.Outcome = 'Denied' }
        elseif ($r.Detail -match '(?i)cannot complete the operation|cannot connect|cannot find the computer|cannot be resolved|network path|timed out|timeout|WinRM cannot|no logon servers|0x80338012|0x803381|0x80072ee2') { $r.Outcome = 'NoAnswer' }
        else { $r.Outcome = 'Error' }
    }
    finally { if ($null -ne $s) { try { Remove-CimSession -CimSession $s -ErrorAction SilentlyContinue } catch { $null = $_ } } }
    return $r
}

function Get-MspkiCaConfiguration {
    <#
    .SYNOPSIS
    Reads the CA-side settings of one Enterprise CA from its own host's registry, read-only and time-limited (WMI StdRegProv over WinRM).

    .DESCRIPTION
    Only the host named by the CA's Enrollment Services object is contacted. Outcome: Read, Denied (this account may not use remote
    management on the host: needs rights), NoAnswer (remote management did not answer in time or is not reachable), NoCaKey (the host
    has no CA configuration of that name), Skipped (-SkipNetwork or no host name), Error. Cached per host and CA for the run.

    .OUTPUTS
    { CA; HostName; Outcome; Detail; ActiveCa; AuditFilter; AuditFilterMissing; InterfaceFlags; PolicyModule; EditFlags;
      DisableExtensionList; Security (byte[]); Read*; ElapsedMs }
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]$CA,
        [int]$TimeoutSeconds = 5,
        [switch]$SkipNetwork
    )
    $name = [string]$CA.Name
    $hostName = [string]$CA.DnsHostName
    $o = [ordered]@{ CA = $name; HostName = $hostName; Outcome = 'Skipped'; Detail = ''; ActiveCa = ''; AuditFilter = $null; AuditFilterRead = $false
        AuditFilterMissing = $false; InterfaceFlags = $null; InterfaceFlagsRead = $false; PolicyModule = ''; EditFlags = $null; EditFlagsRead = $false
        DisableExtensionList = @(); DisableExtensionListRead = $false; Security = $null; SecurityRead = $false; ElapsedMs = [int64]0
        OsRead = $false; OsBuild = ''; OsUbr = $null; OsProductName = ''; OsDisplayVersion = ''; OsEditionID = ''; OsInstallationType = ''
        CspRead = $false; CspProvider = ''; CspProviderType = $null; CNGHashAlgorithm = ''; CNGPublicKeyAlgorithm = ''; HashAlgorithm = $null }
    if ($SkipNetwork) { $o.Detail = '-SkipNetwork'; return [pscustomobject]$o }
    if (-not $hostName -or -not $name) { $o.Detail = 'the CA object in AD names no host'; return [pscustomobject]$o }
    $key = 'caconfig|{0}|{1}' -f $hostName.ToLowerInvariant(), $name
    $cached = Get-MspkiProbeCacheEntry -Key $key
    if ($null -ne $cached) { return $cached }
    $op = [math]::Max(10, [math]::Min(60, $TimeoutSeconds * 3))
    $limit = [math]::Max(30, $TimeoutSeconds * 6)
    Write-MspkiLog -Message ('CA-side settings of {0}: read-only registry read on {1} through WMI StdRegProv over WinRM (time limit {2} s).' -f $name, $hostName, $limit)
    $run = Invoke-MspkiTimeLimitedScript -ScriptBlock $script:MspkiCaConfigReader -TimeoutSeconds $limit -ArgumentList @($hostName, $name, $op) `
        -ProgressText 'Reading the CA-side settings'
    $o.ElapsedMs = [int64]$run.ElapsedMs
    $raw = $null
    if ($run.Completed) { $raw = @($run.Output | Where-Object { $_ -is [hashtable] -and $_.ContainsKey('Outcome') }) | Select-Object -First 1 }
    if ($run.TimedOut) { $o.Outcome = 'NoAnswer'; $o.Detail = ('no answer within {0} s' -f $limit) }
    elseif ($null -eq $raw) { $o.Outcome = 'Error'; $o.Detail = $(if (@($run.Errors).Count -gt 0) { (@($run.Errors) -join '; ') } else { 'the read returned nothing' }) }
    else {
        $o.Outcome = [string]$raw.Outcome; $o.Detail = [string]$raw.Detail; $o.ActiveCa = [string]$raw.ActiveCa
        $v = $raw.Values
        if ($null -ne $v) {
            foreach ($k in @('AuditFilter', 'AuditFilterRead', 'AuditFilterMissing', 'InterfaceFlags', 'InterfaceFlagsRead', 'PolicyModule', 'EditFlags', 'EditFlagsRead',
                    'DisableExtensionListRead', 'SecurityRead', 'OsRead', 'OsBuild', 'OsUbr', 'OsProductName', 'OsDisplayVersion', 'OsEditionID',
                    'OsInstallationType', 'CspRead', 'CspProvider', 'CspProviderType', 'CNGHashAlgorithm', 'CNGPublicKeyAlgorithm', 'HashAlgorithm')) { if ($v.ContainsKey($k)) { $o[$k] = $v[$k] } }
            if ($v.ContainsKey('DisableExtensionList')) { $o.DisableExtensionList = @($v.DisableExtensionList) }
            if ($v.ContainsKey('Security') -and $null -ne $v.Security) { $o.Security = [byte[]]@($v.Security) }
        }
    }
    $res = [pscustomobject]$o
    $outcome = @{ Read = 'Success'; Denied = 'PermissionDenied'; NoAnswer = 'NoAnswer'; NoCaKey = 'NotRead'; Error = 'Error' }[$res.Outcome]
    if (-not $outcome) { $outcome = 'NotRead' }
    Add-MspkiMethodOutcome -Method 'CAHost:Configuration' -Outcome $outcome -ElapsedMs $res.ElapsedMs `
        -Detail $(if ($res.Outcome -eq 'Read') { '{0}: CA-side settings of {1} read' -f $hostName, $name } else { '{0}: {1}' -f $hostName, $res.Detail })
    Set-MspkiProbeCacheEntry -Key $key -Value $res
    return $res
}
