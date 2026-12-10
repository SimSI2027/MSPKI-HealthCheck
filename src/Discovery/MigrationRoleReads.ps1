# Migration Planner, slice MIG-2 (DAY-3; owner decision D66, reads approved in NIGHT-2): the administrator-only reads of the roles on the
# server a migration plan is made for. Made only when the run was started with -MigrationPlan, only on the named PKI server (and, for the
# shares, only on the hosts the CA's own publication addresses name), read-only, time-limited, never a finding and never the exit code.
#
# What is read, through the channel the product already uses for administrator reads (one CIM session over WS-Management, WinRM port
# 5985, Kerberos as the running account; never admin$ or C$, no remote command, process, service or file):
#   - OCSP: the names of the Online Responder's revocation configurations and, for each, the CA it serves (CAConfig), its signing template
#     (SigningCertificateTemplate) and signing flags (SigningFlags), from HKLM\SYSTEM\CurrentControlSet\Services\OCSPSvc\Responder, with the
#     read methods EnumKey, GetStringValue and GetDWORDValue of the in-box WMI registry provider StdRegProv. Certificates are not read.
#   - NDES: the members of the host's local group IIS_IUSRS (names only; Win32_Group and the Win32_GroupUser references), to see whether
#     the NDES service account is in it. The account and its SPNs come from the directory, as in every run.
#   - Shares named in the CA's publication addresses (\\host\share\...): the share's permissions (Win32_LogicalShareSecuritySetting,
#     the read method GetSecurityDescriptor): who may change files there. Folder (NTFS) permissions are not read: a checklist item.
#   - IIS on the server (sites, applications, pools and their state) through the existing reader (src/Discovery/WebServerState.ps1).
# Rights: local Administrators on each host read (the message names the host, D69). Without them each part is "not read" with the right,
# and the plan turns it into a checklist item.

$script:MspkiMigrationRoleReadSource = 'MigrationHost:WMI'

# Runs inside a separate runspace (Invoke-MspkiTimeLimitedScript), so it must be self-contained.
$script:MspkiMigrationRoleReader = {
    param([string]$HostName, [bool]$WantOcsp, [bool]$WantIisUsers, [string[]]$Shares, [int]$OperationSeconds, [bool]$Local)
    $r = @{ Outcome = 'Error'; Detail = ''; Ocsp = @{ Read = $false; Detail = ''; Configs = @() }; IisUsers = @{ Read = $false; Detail = ''; Members = @() }; Shares = @() }
    $denied = { param($m) [string]$m -match '(?i)access is denied|0x80070005|AccessDenied' }
    $s = $null
    try {
        # This computer: a local session (no network); another host: WS-Management with Kerberos.
        if ($Local) { $s = New-CimSession -SessionOption (New-CimSessionOption -Protocol Dcom) -OperationTimeoutSec $OperationSeconds -ErrorAction Stop }
        else { $s = New-CimSession -ComputerName $HostName -Authentication Kerberos -SessionOption (New-CimSessionOption -Protocol Wsman) -OperationTimeoutSec $OperationSeconds -ErrorAction Stop }
        $r.Outcome = 'Read'
        # A WMI return value as an unsigned 32-bit number (DAY-3 N2-2); -1 when there is none.
        $rc = { param($o) if ($null -eq $o -or $null -eq $o.PSObject.Properties['ReturnValue'] -or $null -eq $o.ReturnValue) { return [int64]-1 }; return ([int64]$o.ReturnValue -band 0xFFFFFFFFL) }
        $hklm = [uint32]2147483650
        $reg = { param($method, $key, $value)
            $a = @{ hDefKey = $hklm; sSubKeyName = $key }; if ($value) { $a.sValueName = $value }
            Invoke-CimMethod -CimSession $s -Namespace 'root/default' -ClassName 'StdRegProv' -MethodName $method -Arguments $a -OperationTimeoutSec $OperationSeconds -ErrorAction Stop
        }
        if ($WantOcsp) {
            try {
                $base = 'SYSTEM\CurrentControlSet\Services\OCSPSvc\Responder'
                $k = & $reg 'EnumKey' $base ''
                $code = & $rc $k
                if ($code -eq 0) {
                    $cfg = New-Object System.Collections.ArrayList
                    foreach ($n in @($k.sNames | Where-Object { $_ })) {
                        $sub = $base + '\' + [string]$n
                        $ca = & $reg 'GetStringValue' $sub 'CAConfig'; $tp = & $reg 'GetStringValue' $sub 'SigningCertificateTemplate'; $fl = & $reg 'GetDWORDValue' $sub 'SigningFlags'
                        [void]$cfg.Add(@{ Name = [string]$n; CAConfig = $(if ((& $rc $ca) -eq 0) { [string]$ca.sValue } else { '' }); SigningTemplate = $(if ((& $rc $tp) -eq 0) { [string]$tp.sValue } else { '' }); SigningFlags = $(if ((& $rc $fl) -eq 0) { [int64]$fl.uValue } else { [int64]-1 }) })
                    }
                    $r.Ocsp = @{ Read = $true; Detail = ''; Configs = $cfg.ToArray() }
                }
                elseif ($code -eq 2) { $r.Ocsp = @{ Read = $true; Detail = 'no Online Responder configuration key on this host'; Configs = @() } }
                elseif ($code -eq 5) { $r.Ocsp.Detail = 'Denied' }
                else { $r.Ocsp.Detail = ('the registry provider answered {0}' -f $code) }
            }
            catch { $r.Ocsp.Detail = $(if (& $denied $_.Exception.Message) { 'Denied' } else { ([string]$_.Exception.Message).Trim() }) }
        }
        if ($WantIisUsers) {
            try {
                $g = @(Get-CimInstance -CimSession $s -ClassName 'Win32_Group' -Filter "LocalAccount=True AND Name='IIS_IUSRS'" -OperationTimeoutSec $OperationSeconds -ErrorAction Stop)[0]
                if ($null -eq $g) { $r.IisUsers = @{ Read = $true; Detail = 'the host has no local group IIS_IUSRS'; Members = @() } }
                else {
                    # The membership references themselves (Win32_GroupUser filtered on this group): following them to the accounts would
                    # need the host to ask a domain controller on this account's behalf, which a remote session cannot (no delegation).
                    $f = 'GroupComponent="Win32_Group.Domain=''{0}'',Name=''IIS_IUSRS''"' -f ([string]$g.Domain -replace "['""\\]", '')
                    $m = @(Get-CimInstance -CimSession $s -ClassName 'Win32_GroupUser' -Filter $f -OperationTimeoutSec $OperationSeconds -ErrorAction Stop | ForEach-Object { '{0}\{1}' -f [string]$_.PartComponent.Domain, [string]$_.PartComponent.Name })
                    $r.IisUsers = @{ Read = $true; Detail = ''; Members = $m }
                }
            }
            catch { $r.IisUsers.Detail = $(if (& $denied $_.Exception.Message) { 'Denied' } else { ([string]$_.Exception.Message).Trim() }) }
        }
        $sh = New-Object System.Collections.ArrayList
        foreach ($name in @($Shares | Where-Object { $_ })) {
            $o = @{ Name = [string]$name; Read = $false; Detail = ''; Entries = @() }
            if ([string]$name -notmatch '^[^''"\\/\[\]:|<>+=;,?*]{1,80}$') { $o.Detail = 'not a share name this tool reads'; [void]$sh.Add($o); continue }
            try {
                $set = @(Get-CimInstance -CimSession $s -ClassName 'Win32_LogicalShareSecuritySetting' -Filter ("Name='{0}'" -f $name) -OperationTimeoutSec $OperationSeconds -ErrorAction Stop)[0]
                if ($null -eq $set) { $o.Read = $true; $o.Detail = 'the host has no share of that name' }
                else {
                    $d = Invoke-CimMethod -InputObject $set -MethodName 'GetSecurityDescriptor' -OperationTimeoutSec $OperationSeconds -ErrorAction Stop
                    if ((& $rc $d) -eq 0 -and $null -ne $d.Descriptor) {
                        $o.Entries = @(@($d.Descriptor.DACL) | Where-Object { $null -ne $_ } | ForEach-Object { @{ Trustee = $(if ([string]$_.Trustee.Domain) { [string]$_.Trustee.Domain + '\' + [string]$_.Trustee.Name } else { [string]$_.Trustee.Name }); AccessMask = [int64]$_.AccessMask; AceType = [int64]$_.AceType } })
                        $o.Read = $true
                    }
                    elseif ((& $rc $d) -eq 2) { $o.Detail = 'Denied' }
                    else { $o.Detail = ('GetSecurityDescriptor answered {0}' -f (& $rc $d)) }
                }
            }
            catch { $o.Detail = $(if (& $denied $_.Exception.Message) { 'Denied' } else { ([string]$_.Exception.Message).Trim() }) }
            [void]$sh.Add($o)
        }
        $r.Shares = $sh.ToArray()
    }
    catch {
        $r.Detail = ([string]$_.Exception.Message).Trim()
        if (& $denied $r.Detail) { $r.Outcome = 'Denied' }
        elseif ($r.Detail -match '(?i)cannot complete the operation|cannot connect|cannot find the computer|cannot be resolved|network path|timed out|timeout|WinRM cannot|0x80338012|0x803381|0x80072ee2') { $r.Outcome = 'NoAnswer' }
        else { $r.Outcome = 'Error' }
    }
    finally { if ($null -ne $s) { try { Remove-CimSession -CimSession $s -ErrorAction SilentlyContinue } catch { $null = $_ } } }
    return $r
}

function Get-MspkiMigrationRoleRead {
    <#
    .SYNOPSIS
    The MIG-2 administrator-only reads on one host (Online Responder configurations, the members of IIS_IUSRS, the permissions of the
    named shares), read-only and time-limited. Call it only for the server a migration plan is made for, or for a share host named by that
    server's CA's own publication addresses (owner decision D66).

    .OUTPUTS
    { HostName; Outcome (Read, Denied, NoAnswer, Error, Skipped); Detail; Right; Ocsp; IisUsers; Shares; ElapsedMs }
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$HostName, [switch]$Ocsp, [switch]$IisUsers, [string[]]$Shares = @(), [int]$TimeoutSeconds = 5, [switch]$Local, [switch]$SkipNetwork)
    $h = ConvertTo-MspkiHostName $HostName
    $o = [ordered]@{ HostName = $h; Outcome = 'Skipped'; Detail = ''; Right = (Get-MspkiRightPhrase -Kind LocalAdmin -Name $h); Ocsp = $null; IisUsers = $null; Shares = @(); ElapsedMs = [int64]0 }
    if ($SkipNetwork) { $o.Detail = '-SkipNetwork'; return [pscustomobject]$o }
    $key = 'migroles|{0}|{1}|{2}|{3}|{4}' -f $h, [bool]$Ocsp, [bool]$IisUsers, ((@($Shares) | Sort-Object) -join ','), [bool]$Local
    $cached = Get-MspkiProbeCacheEntry -Key $key
    if ($null -ne $cached) { return $cached }
    $op = [math]::Max(10, [math]::Min(60, $TimeoutSeconds * 3))
    $limit = [math]::Max(30, $TimeoutSeconds * 8)
    Write-MspkiLog -Message ('Migration reads on {0}: read-only, WMI over WinRM (time limit {1} s).' -f $h, $limit)
    $run = Invoke-MspkiTimeLimitedScript -ScriptBlock $script:MspkiMigrationRoleReader -TimeoutSeconds $limit -ArgumentList @($h, [bool]$Ocsp, [bool]$IisUsers, [string[]]@($Shares), $op, [bool]$Local) -ProgressText 'Reading the roles on the server to move'
    $o.ElapsedMs = [int64]$run.ElapsedMs
    $raw = $null
    if ($run.Completed) { $raw = @($run.Output | Where-Object { $_ -is [hashtable] -and $_.ContainsKey('Outcome') }) | Select-Object -First 1 }
    if ($run.TimedOut) { $o.Outcome = 'NoAnswer'; $o.Detail = ('no answer within {0} s' -f $limit) }
    elseif ($null -eq $raw) { $o.Outcome = 'Error'; $o.Detail = $(if (@($run.Errors).Count -gt 0) { (@($run.Errors) -join '; ') } else { 'the read returned nothing' }) }
    else {
        $o.Outcome = [string]$raw.Outcome; $o.Detail = [string]$raw.Detail
        if ($Ocsp) { $o.Ocsp = [pscustomobject]@{ Read = [bool]$raw.Ocsp.Read; Detail = [string]$raw.Ocsp.Detail; Configs = @(@($raw.Ocsp.Configs) | Where-Object { $_ -is [hashtable] } | ForEach-Object { [pscustomobject]$_ }) } }
        if ($IisUsers) { $o.IisUsers = [pscustomobject]@{ Read = [bool]$raw.IisUsers.Read; Detail = [string]$raw.IisUsers.Detail; Members = @($raw.IisUsers.Members | ForEach-Object { [string]$_ }) } }
        $o.Shares = @(@($raw.Shares) | Where-Object { $_ -is [hashtable] } | ForEach-Object { [pscustomobject]@{ Name = [string]$_.Name; Read = [bool]$_.Read; Detail = [string]$_.Detail; Entries = @(@($_.Entries) | ForEach-Object { [pscustomobject]$_ }) } })
    }
    $res = [pscustomobject]$o
    $outcome = @{ Read = 'Success'; Denied = 'PermissionDenied'; NoAnswer = 'NoAnswer'; Error = 'Error' }[$res.Outcome]
    if (-not $outcome) { $outcome = 'NotRead' }
    Add-MspkiMethodOutcome -Method 'MigrationHost:Roles' -Outcome $outcome -ElapsedMs $res.ElapsedMs -Detail ('{0}: {1}' -f $h, $(if ($res.Outcome -eq 'Read') { 'read' } elseif ($res.Outcome -eq 'Denied') { 'needs ' + $res.Right } else { $res.Detail }))
    Set-MspkiProbeCacheEntry -Key $key -Value $res
    return $res
}

function Get-MspkiMigrationShareTarget {
    # The shares named in UNC publication addresses (\\host\share\...) that belong to the subject server: those of the CAs on it, and
    # those of any CA whose share host is the subject (by its name, its short name or a name with the same addresses). Pure.
    param($Results, [string]$SubjectHost, [string[]]$AlsoKnownAs = @())
    $inv = Get-MspkiMigrationProp $Results 'Inventory'
    $h = ([string]$SubjectHost).ToLowerInvariant()
    $mine = @(@($h) + @($AlsoKnownAs | ForEach-Object { ([string]$_).ToLowerInvariant() }) | Where-Object { $_ })
    $isMine = { param($n) $n = ([string]$n).ToLowerInvariant().TrimEnd('.'); @($mine | Where-Object { $_ -eq $n -or ($n -notmatch '\.' -and $_.Split('.')[0] -eq $n) }).Count -gt 0 }
    $out = New-Object System.Collections.ArrayList
    foreach ($set in @(Get-MspkiMigrationProp $inv 'CaSettings' | Where-Object { $_ })) {
        $mig = Get-MspkiMigrationProp $set 'Migration'
        foreach ($u in @(@(Get-MspkiMigrationProp $mig 'CrlPublicationUrls') + @(Get-MspkiMigrationProp $mig 'CaCertPublicationUrls'))) {
            $m = [regex]::Match([string]$u, '^(\d+):\\\\([^\\]+)\\([^\\]+)(\\.*)?$')
            if (-not $m.Success) { continue }
            $sh = $m.Groups[2].Value.ToLowerInvariant(); $sn = $m.Groups[3].Value
            if (-not (([string]$set.Host).ToLowerInvariant() -eq $h -or (& $isMine $sh))) { continue }
            if (@($out | Where-Object { $_.Host -eq $sh -and $_.Share -ieq $sn }).Count) { continue }
            [void]$out.Add([pscustomobject][ordered]@{ Host = $sh; Share = $sn; Url = [string]$u; CA = [string]$set.CA })
        }
    }
    return @($out)
}

function Invoke-MspkiMigrationRoleRead {
    <#
    .SYNOPSIS
    The MIG-2 reads for one migration plan (D66): on the server the plan is for (Online Responder configurations, IIS_IUSRS, IIS) and on
    the hosts of the shares its publication addresses name (share permissions). Only discovered PKI hosts in this forest's DNS domains;
    administrator-only; read-only; never with -SkipNetwork. The server is read by the name that holds its computer account (a name with
    the same addresses, such as a service name with an A record of its own, has none). Returns { Reads; Iis }.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Results, [Parameter(Mandatory = $true)][string]$Server, [int]$TimeoutSeconds = 5, [switch]$SkipNetwork)
    $o = [pscustomobject][ordered]@{ Reads = @(); Iis = @() }
    if ($SkipNetwork) { return $o }
    $subject = $null
    try { $subject = Resolve-MspkiMigrationSubject -Results $Results -Name $Server } catch { return $o }
    if ($null -eq $subject -or -not [string]$subject.Host) { return $o }
    $inv = Get-MspkiMigrationProp $Results 'Inventory'
    $forest = @(Get-MspkiMigrationProp (Get-MspkiMigrationProp $inv 'AdContext') 'ForestDomains' | Where-Object { $_ } | ForEach-Object { [string]$_ })
    $dc = [string](Get-MspkiMigrationProp (Get-MspkiMigrationProp $inv 'AdContext') 'DomainController')
    $h = ([string]$subject.Host).ToLowerInvariant()
    $roles = @($subject.Roles)
    $reads = New-Object System.Collections.ArrayList; $iis = New-Object System.Collections.ArrayList
    # The computer to read: the first name of the server (its own, then the names with the same addresses) that has a computer account.
    $readHost = $h; $local = $false; $allowed = $false
    foreach ($n in @(@($h) + @($subject.AlsoKnownAs))) {
        $t = Get-MspkiWebHostReadTarget -HostName $n -ForestDomains $forest -TimeoutSeconds $TimeoutSeconds
        if ($null -eq $t -or -not $t.Allowed) { continue }
        if ($t.Local) { $readHost = [string]$t.HostName; $local = $true; $allowed = $true; break }
        $acct = Get-MspkiHostComputerAccount -HostName ([string]$t.HostName) -Server $dc -TimeoutSeconds ([Math]::Max(5, $TimeoutSeconds * 2))
        if ($acct.State -eq 'AccountExists') { $readHost = [string]$t.HostName; $allowed = $true; break }
        if (-not $allowed) { $readHost = [string]$t.HostName; $allowed = $true }
    }
    $shares = @(Get-MspkiMigrationShareTarget -Results $Results -SubjectHost $h -AlsoKnownAs @($subject.AlsoKnownAs))
    if ($allowed) {
        # IIS first: its applications show roles the directory and the probes may not (a CEP or NDES application), and decide what else is read.
        $w = Get-MspkiWebHostState -HostName $readHost -Local:$local -TimeoutSeconds ([Math]::Max(30, $TimeoutSeconds * 6))
        $copy = [pscustomobject][ordered]@{ HostName = $h; ReadFrom = $readHost; Local = $w.Local; Read = $w.Read; Method = $w.Method; Service = $w.Service; ServiceError = $w.ServiceError; Sites = @($w.Sites); Pools = $w.Pools; Detail = $w.Detail; ElapsedMs = $w.ElapsedMs }
        [void]$iis.Add($copy)
        $roles = @(@($roles) + @(Get-MspkiMigrationIisRole -Iis $copy | ForEach-Object { $_.Role }) | Select-Object -Unique)
        $mineShares = @($shares | Where-Object { $sh = $_.Host; $sh -eq $h -or $sh -eq $readHost -or ($sh -notmatch '\.' -and ($h.Split('.')[0] -eq $sh -or $readHost.Split('.')[0] -eq $sh)) } | ForEach-Object { $_.Share })
        $r = Get-MspkiMigrationRoleRead -HostName $readHost -Ocsp:($roles -contains 'OCSP') -IisUsers:($roles -contains 'NDES') -Shares $mineShares -TimeoutSeconds $TimeoutSeconds -Local:$local
        $r | Add-Member -NotePropertyName 'ReadFrom' -NotePropertyValue $readHost -Force; $r.HostName = $h
        [void]$reads.Add($r)
    }
    # Share hosts other than the server itself: only the shares named, only in this forest's DNS domains.
    foreach ($g in @($shares | Where-Object { $_.Host -ne $h -and $_.Host -ne $readHost -and -not ($_.Host -notmatch '\.' -and ($h.Split('.')[0] -eq $_.Host -or $readHost.Split('.')[0] -eq $_.Host)) } | Group-Object Host)) {
        $t = Get-MspkiWebHostReadTarget -HostName $g.Name -ForestDomains $forest -TimeoutSeconds $TimeoutSeconds
        if ($null -eq $t -or -not $t.Allowed) { continue }
        $r = Get-MspkiMigrationRoleRead -HostName ([string]$t.HostName) -Shares @($g.Group | ForEach-Object { $_.Share }) -TimeoutSeconds $TimeoutSeconds -Local:([bool]$t.Local)
        $r | Add-Member -NotePropertyName 'ReadFrom' -NotePropertyValue ([string]$t.HostName) -Force; $r.HostName = ConvertTo-MspkiHostName $g.Name
        [void]$reads.Add($r)
    }
    $o.Reads = @($reads); $o.Iis = @($iis)
    return $o
}