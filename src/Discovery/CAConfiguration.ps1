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
#
# NIGHT-5 (owner decision D84): one more CA may be read, the one on THIS computer, when its own configuration says it is a standalone root
# (an offline root has no object in AD) and the account is a local Administrator here. The same read methods of the same in-box provider, on
# the local computer only: no session, no network.

$script:MspkiCaConfigSource = 'CAHost:WMI:StdRegProv'

# Runs inside a separate runspace (Invoke-MspkiTimeLimitedScript), so it must be self-contained.
$script:MspkiCaConfigReader = {
    param([string]$HostName, [string]$CaName, [int]$OperationSeconds)
    $r = @{ Outcome = 'Error'; Detail = ''; ErrorClass = ''; ActiveCa = ''; KeyFound = $false; Values = @{} }
    $s = $null
    try {
        # "." is this computer (D84): the in-box provider is asked locally, without a session. Any other host: WinRM with Kerberos.
        $on = @{}
        if ($HostName -ne '.') {
            $opt = New-CimSessionOption -Protocol Wsman
            $s = New-CimSession -ComputerName $HostName -Authentication Kerberos -SessionOption $opt -OperationTimeoutSec $OperationSeconds -ErrorAction Stop
            $on.CimSession = $s
        }
        # DAY-3 N2-2: a WMI return value as an unsigned 32-bit number (HRESULT-safe: 0x80041005 as UInt32 or as a negative Int32 is the
        # same code; never an [int] overflow). -1 when there is no return value.
        $rc = { param($o) if ($null -eq $o -or $null -eq $o.PSObject.Properties['ReturnValue'] -or $null -eq $o.ReturnValue) { return [int64]-1 }; return ([int64]$o.ReturnValue -band 0xFFFFFFFFL) }
        $hklm = [uint32]2147483650
        $root = 'SYSTEM\CurrentControlSet\Services\CertSvc\Configuration'
        $get = {
            param([string]$Method, [string]$Key, [string]$Value)
            $a = @{ hDefKey = $hklm; sSubKeyName = $Key; sValueName = $Value }
            $o = Invoke-CimMethod @on -Namespace 'root/default' -ClassName 'StdRegProv' -MethodName $Method -Arguments $a -OperationTimeoutSec $OperationSeconds -ErrorAction Stop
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
            # CHECK-5 C5-20: what the policy module does with every request (issue, hold, refuse).
            $rd = & $get 'GetDWORDValue' $pk 'RequestDisposition'
            $v.RequestDispositionRead = ((& $rc $rd) -eq 0); if ($v.RequestDispositionRead) { $v.RequestDisposition = [int64]$rd.uValue }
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
        # CHECK-5 C5-20: a paused CA still answers every read, so its service state is read here too (one query of one named service).
        try { $sv = @(Get-CimInstance @on -ClassName 'Win32_Service' -Filter "Name='CertSvc'" -Property @('Name', 'State') -OperationTimeoutSec $OperationSeconds -ErrorAction Stop)[0]; if ($null -ne $sv) { $v.ServiceState = [string]$sv.State } }
        catch { $v.ServiceState = '' }
        $sd = & $get 'GetBinaryValue' $base 'Security'
        $v.SecurityRead = ((& $rc $sd) -eq 0)
        if ($v.SecurityRead) { $v.Security = [byte[]]@($sd.uValue) }
        # NIGHT-2 (MIG-1; owner decision D11 as widened for the Migration Planner, D66): what a CA move needs. Read methods only, as above;
        # the file metadata (CAPolicy.inf, database and log sizes) comes from the WMI file class CIM_DataFile over the same CIM session:
        # names, sizes and dates only, never content, and no file share (no admin$ or C$).
        $m = @{}
        $per = @{}
        foreach ($n in @('ValidityPeriod', 'CRLPeriod', 'CRLDeltaPeriod', 'CRLOverlapPeriod', 'CRLDeltaOverlapPeriod')) { $x = & $get 'GetStringValue' $base $n; if ((& $rc $x) -eq 0) { $per[$n] = [string]$x.sValue } }
        foreach ($n in @('ValidityPeriodUnits', 'CRLPeriodUnits', 'CRLDeltaPeriodUnits', 'CRLOverlapUnits', 'CRLDeltaOverlapUnits')) { $x = & $get 'GetDWORDValue' $base $n; if ((& $rc $x) -eq 0) { $per[$n] = [int64]$x.uValue } }
        $m.PeriodsRead = ($per.ContainsKey('ValidityPeriod') -and $per.ContainsKey('ValidityPeriodUnits') -and $per.ContainsKey('CRLPeriod') -and $per.ContainsKey('CRLPeriodUnits'))
        $m.Periods = $per
        $pubOk = 0
        foreach ($n in @('CRLPublicationURLs', 'CACertPublicationURLs')) {
            $x = & $get 'GetMultiStringValue' $base $n
            if ((& $rc $x) -eq 0) { $m[$n] = @($x.sValue | ForEach-Object { [string]$_ }); $pubOk++ }
            elseif ((& $rc $x) -eq 1) { $m[$n] = @(); $pubOk++ }
        }
        $m.PublicationRead = ($pubOk -eq 2)
        $ek = '{0}\ExitModules' -f $base
        $x = & $get 'GetMultiStringValue' $ek 'Active'
        if ((& $rc $x) -eq 0) { $m.ExitModules = @($x.sValue | ForEach-Object { [string]$_ } | Where-Object { $_ }); $m.ExitModulesRead = $true }
        elseif ((& $rc $x) -eq 1) { $m.ExitModules = @(); $m.ExitModulesRead = $true }
        else {
            $y = & $get 'GetStringValue' $ek 'Active'
            if ((& $rc $y) -eq 0) { $m.ExitModules = @(@([string]$y.sValue) | Where-Object { $_ }); $m.ExitModulesRead = $true } else { $m.ExitModulesRead = $false }
        }
        $dbv = @{}
        foreach ($n in @('DBDirectory', 'DBLogDirectory', 'DBSystemDirectory', 'DBTempDirectory')) { $x = & $get 'GetStringValue' $root $n; if ((& $rc $x) -eq 0) { $dbv[$n] = [string]$x.sValue } }
        $sizeOf = {
            param([string]$Folder, [string[]]$Extensions)
            if ($Folder -notmatch '^([A-Za-z]:)(\\.*)$') { return $null }
            $drive = $Matches[1]; $path = $Matches[2].TrimEnd('\') + '\'
            $flt = "Drive='{0}' AND Path='{1}'" -f $drive, ($path -replace '\\', '\\' -replace "'", "\'")
            $files = @(Get-CimInstance @on -ClassName 'CIM_DataFile' -Filter $flt -Property 'Name', 'FileSize', 'Extension' -OperationTimeoutSec $OperationSeconds -ErrorAction Stop)
            $sum = [int64]0; $cnt = 0
            foreach ($f in $files) { if ($Extensions -contains ([string]$f.Extension).ToLowerInvariant()) { $sum += [int64]$f.FileSize; $cnt++ } }
            return @{ Bytes = $sum; Files = $cnt }
        }
        $m.DatabaseRead = $false
        if ($dbv.ContainsKey('DBDirectory')) {
            try {
                $d1 = & $sizeOf $dbv.DBDirectory @('edb')
                $d2 = & $sizeOf $(if ($dbv.ContainsKey('DBLogDirectory')) { $dbv.DBLogDirectory } else { $dbv.DBDirectory }) @('log', 'chk', 'jrs')
                if ($null -ne $d1 -and $null -ne $d2) {
                    $m.Database = @{ DatabaseDirectory = $dbv.DBDirectory; LogDirectory = [string]$dbv.DBLogDirectory; DatabaseBytes = $d1.Bytes; DatabaseFiles = $d1.Files; LogBytes = $d2.Bytes; LogFiles = $d2.Files }
                    $m.DatabaseRead = $true
                }
            }
            catch { $m.DatabaseError = ([string]$_.Exception.Message).Trim() }
        }
        if (-not $m.DatabaseRead -and $dbv.ContainsKey('DBDirectory')) { $m.Database = @{ DatabaseDirectory = $dbv.DBDirectory; LogDirectory = [string]$dbv.DBLogDirectory } }
        $cp = @{ Read = $false; Present = $false; Path = ''; ContentRead = $false }
        $sr = & $get 'GetStringValue' $nt 'SystemRoot'
        if ((& $rc $sr) -eq 0 -and [string]$sr.sValue) {
            $cp.Path = ('{0}\CAPolicy.inf' -f ([string]$sr.sValue).TrimEnd('\'))
            try {
                $flt = "Name='{0}'" -f ($cp.Path -replace '\\', '\\' -replace "'", "\'")
                $f = @(Get-CimInstance @on -ClassName 'CIM_DataFile' -Filter $flt -Property 'Name', 'FileSize', 'LastModified' -OperationTimeoutSec $OperationSeconds -ErrorAction Stop)
                $cp.Read = $true
                if ($f.Count -gt 0) { $cp.Present = $true; $cp.Size = [int64]$f[0].FileSize; if ($null -ne $f[0].LastModified) { $cp.LastModified = ([datetime]$f[0].LastModified).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ') } }
            }
            catch { $cp.Error = ([string]$_.Exception.Message).Trim() }
        }
        $m.CaPolicy = $cp
        $v.Migration = $m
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
        [switch]$SkipNetwork,
        # D84: this CA is the standalone root on this computer: read locally, without the network.
        [switch]$Local
    )
    $name = [string]$CA.Name
    $hostName = [string]$CA.DnsHostName
    $o = [ordered]@{ CA = $name; HostName = $hostName; Outcome = 'Skipped'; Detail = ''; ActiveCa = ''; AuditFilter = $null; AuditFilterRead = $false
        AuditFilterMissing = $false; InterfaceFlags = $null; InterfaceFlagsRead = $false; PolicyModule = ''; EditFlags = $null; EditFlagsRead = $false
        DisableExtensionList = @(); DisableExtensionListRead = $false; Security = $null; SecurityRead = $false; ElapsedMs = [int64]0
        ServiceState = ''; RequestDisposition = $null; RequestDispositionRead = $false
        OsRead = $false; OsBuild = ''; OsUbr = $null; OsProductName = ''; OsDisplayVersion = ''; OsEditionID = ''; OsInstallationType = ''
        CspRead = $false; CspProvider = ''; CspProviderType = $null; CNGHashAlgorithm = ''; CNGPublicKeyAlgorithm = ''; HashAlgorithm = $null
        Migration = $null }
    if ($SkipNetwork -and -not $Local) { $o.Detail = '-SkipNetwork'; return [pscustomobject]$o }
    if (-not $hostName -or -not $name) { $o.Detail = 'the CA object in AD names no host'; return [pscustomobject]$o }
    $key = 'caconfig|{0}|{1}' -f $hostName.ToLowerInvariant(), $name
    $cached = Get-MspkiProbeCacheEntry -Key $key
    if ($null -ne $cached) { return $cached }
    $op = [math]::Max(10, [math]::Min(60, $TimeoutSeconds * 3))
    $limit = [math]::Max(30, $TimeoutSeconds * 6)
    Write-MspkiLog -Message ('CA-side settings of {0}: read-only registry read on {1} through WMI StdRegProv {2} (time limit {3} s).' -f $name, $hostName, $(if ($Local) { 'on this computer' } else { 'over WinRM' }), $limit)
    $run = Invoke-MspkiTimeLimitedScript -ScriptBlock $script:MspkiCaConfigReader -TimeoutSeconds $limit -ArgumentList @($(if ($Local) { '.' } else { $hostName }), $name, $op) `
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
                    'DisableExtensionListRead', 'SecurityRead', 'ServiceState', 'RequestDisposition', 'RequestDispositionRead', 'OsRead', 'OsBuild', 'OsUbr', 'OsProductName', 'OsDisplayVersion', 'OsEditionID',
                    'OsInstallationType', 'CspRead', 'CspProvider', 'CspProviderType', 'CNGHashAlgorithm', 'CNGPublicKeyAlgorithm', 'HashAlgorithm')) { if ($v.ContainsKey($k)) { $o[$k] = $v[$k] } }
            if ($v.ContainsKey('DisableExtensionList')) { $o.DisableExtensionList = @($v.DisableExtensionList) }
            if ($v.ContainsKey('Security') -and $null -ne $v.Security) { $o.Security = [byte[]]@($v.Security) }
            # NIGHT-2 (D66): the values a CA move needs; the Migration Planner reads them. Never a finding of their own.
            if ($v.ContainsKey('Migration') -and $null -ne $v.Migration) { $o.Migration = ConvertTo-MspkiCaMigrationRead -Values $v.Migration -HostName $hostName }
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

function Get-MspkiLocalCaIdentity {
    <#
    .SYNOPSIS
    D84: which CA, if any, is set up on this computer: { State (None, Read, Refused or Error); Name; TypeId; Detail }. TypeId as the CA reports
    it: 0 enterprise root, 1 enterprise subordinate, 3 standalone root, 4 standalone subordinate. Read-only: three values of the local
    registry, opened for reading; a configuration left behind by a removed CA (no service) counts as none.
    #>
    [CmdletBinding()]
    param()
    $o = [pscustomobject]@{ State = 'None'; Name = ''; TypeId = $null; Detail = '' }
    $base = $null; $svc = $null; $cfg = $null; $ca = $null
    try {
        $base = [Microsoft.Win32.RegistryKey]::OpenBaseKey([Microsoft.Win32.RegistryHive]::LocalMachine, [Microsoft.Win32.RegistryView]::Registry64)
        $svc = $base.OpenSubKey('SYSTEM\CurrentControlSet\Services\CertSvc', $false)
        if ($null -eq $svc -or -not [string]$svc.GetValue('ImagePath')) { return $o }
        $cfg = $base.OpenSubKey('SYSTEM\CurrentControlSet\Services\CertSvc\Configuration', $false)
        if ($null -eq $cfg) { return $o }
        $name = [string]$cfg.GetValue('Active')
        if (-not $name) { return $o }
        $o.Name = $name
        $ca = $cfg.OpenSubKey($name, $false)
        if ($null -eq $ca) { return $o }
        $type = $ca.GetValue('CAType')
        if ($null -ne $type) { $o.TypeId = [int]$type }
        $o.State = 'Read'
    }
    catch {
        $e = $_.Exception; while ($null -ne $e.InnerException) { $e = $e.InnerException }
        $o.State = $(if ($e -is [System.Security.SecurityException] -or $e -is [System.UnauthorizedAccessException]) { 'Refused' } else { 'Error' })
        $o.Detail = ([string]$e.Message).Trim()
    }
    finally { foreach ($k in @($ca, $cfg, $svc, $base)) { if ($null -ne $k) { $k.Dispose() } } }
    return $o
}

function ConvertTo-MspkiCaPeriodText {
    # "2 Years" from the CA's period and units values; "off" for 0 units (a delta CRL that is not published); '' when not read.
    param($Units, [string]$Period)
    if (-not $Period -or $null -eq $Units) { return '' }
    if ([int64]$Units -eq 0) { return 'off' }
    return ('{0} {1}' -f $Units, $Period)
}

function Read-MspkiLocalCaPolicyFile {
    <#
    .SYNOPSIS
    The text of CAPolicy.inf on THIS computer (NIGHT-2, D66), at most 64 KB; $null when it is not there or larger. A local file read only:
    used when the CA host is the computer the product runs on. A remote CA host's file content is never read (no file share, no admin$ or
    C$): it stays a checklist item.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$Path)
    $fi = New-Object System.IO.FileInfo($Path)
    if (-not $fi.Exists -or $fi.Length -gt 65536) { return $null }
    return [System.IO.File]::ReadAllText($fi.FullName)
}

function ConvertTo-MspkiCaMigrationRead {
    <#
    .SYNOPSIS
    The migration values of the CA-side reader (NIGHT-2, D66) as the run keeps them: the periods in words, the publication addresses with
    their tokens, the exit modules, the database and log location and size, and CAPolicy.inf (presence, size, date; its content only when
    the CA host is this computer).
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][hashtable]$Values, [string]$HostName = '')
    $p = $Values['Periods']; if ($null -eq $p) { $p = @{} }
    $per = [pscustomobject][ordered]@{
        Validity = (ConvertTo-MspkiCaPeriodText $p['ValidityPeriodUnits'] ([string]$p['ValidityPeriod']))
        Crl = (ConvertTo-MspkiCaPeriodText $p['CRLPeriodUnits'] ([string]$p['CRLPeriod']))
        DeltaCrl = (ConvertTo-MspkiCaPeriodText $p['CRLDeltaPeriodUnits'] ([string]$p['CRLDeltaPeriod']))
        CrlOverlap = (ConvertTo-MspkiCaPeriodText $p['CRLOverlapUnits'] ([string]$p['CRLOverlapPeriod']))
        DeltaCrlOverlap = (ConvertTo-MspkiCaPeriodText $p['CRLDeltaOverlapUnits'] ([string]$p['CRLDeltaOverlapPeriod']))
        Raw = [pscustomobject]$p
    }
    $db = $null
    if ($null -ne $Values['Database']) { $d = $Values['Database']; $db = [pscustomobject][ordered]@{ DatabaseDirectory = [string]$d['DatabaseDirectory']; LogDirectory = [string]$d['LogDirectory']; DatabaseBytes = $d['DatabaseBytes']; DatabaseFiles = $d['DatabaseFiles']; LogBytes = $d['LogBytes']; LogFiles = $d['LogFiles'] } }
    $c = $Values['CaPolicy']; if ($null -eq $c) { $c = @{} }
    $cp = [ordered]@{ Read = [bool]$c['Read']; Present = [bool]$c['Present']; Path = [string]$c['Path']; Size = $c['Size']; LastModified = [string]$c['LastModified']; ContentRead = $false; Content = $null; Error = [string]$c['Error'] }
    if ($cp.Present -and $cp.Path) {
        $me = Get-MspkiLocalComputerIdentity
        if (Test-MspkiIsLocalHost -HostName $HostName -ComputerName $me.ComputerName -DnsDomain $me.DnsDomain) {
            try { $txt = Read-MspkiLocalCaPolicyFile -Path $cp.Path; if ($null -ne $txt) { $cp.Content = [string]$txt; $cp.ContentRead = $true } } catch { $cp.Error = ([string]$_.Exception.Message).Trim() }
        }
    }
    return [pscustomobject][ordered]@{
        PeriodsRead = [bool]$Values['PeriodsRead']; Periods = $per
        PublicationRead = [bool]$Values['PublicationRead']; CrlPublicationUrls = @($Values['CRLPublicationURLs']); CaCertPublicationUrls = @($Values['CACertPublicationURLs'])
        ExitModulesRead = [bool]$Values['ExitModulesRead']; ExitModules = @($Values['ExitModules'])
        DatabaseRead = [bool]$Values['DatabaseRead']; Database = $db; DatabaseError = [string]$Values['DatabaseError']
        CaPolicy = [pscustomobject]$cp
    }
}
