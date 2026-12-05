# "Copy fix script" catalog: the enrollment web services (CES/CEP), their account, their CA settings and template publication (BUILD-3).
# DATA ONLY (REQUIREMENTS section 11.1, FS-01 to FS-06). Read with Import-PowerShellDataFile by src/Model/FixScripts.ps1; the product never
# runs a Script value (hard rule 1): it is shown and copied, and the user reviews and runs it. The same script text as docs/REMEDIATION-PLAYBOOK.md
# (section "BUILD-3"). Generic names only. Proven in the lab in session BUILD-3 by inject, detect, fix, verify and undo (docs/SCENARIOS.md 3.7).
@{
    Entries = @(
        @{
            Id             = 'RP-28'
            Title          = 'Start the application pools and web site of the enrollment web services (CES/CEP)'
            ScriptName     = 'Fix-EnrollmentWebPools.ps1'
            State          = 'Offerable'
            StateWhy       = ''
            Repairs        = 'ces-pool-stopped'
            Class          = 'Repair'
            AppliesTo      = @(@{ MessageLike = '*503*'; StatusCode = 'HTTP_500'; Topic = 'CES_CEP_ENDPOINT_FAIL' }, @{ Category = 'CES'; MessageLike = '*does not accept connections on TCP 443*'; Topic = 'CES_CEP_ENDPOINT_FAIL' })
            WhyItHappens   = 'A pool or the site was stopped by hand, or IIS disabled a pool after repeated failures, typically because its identity cannot sign in: the account was disabled or locked out, or its password was changed in Active Directory but not in IIS.'
            WhyTheFixWorks = 'Starting the site and the pools lets IIS load the CEP and CES applications again; giving the pools the account''s current password (-PoolCredential) lets them sign in. A disabled or locked-out identity is refused: enabling it is a directory change (RP-31).'
            Safety         = 'It only starts what is stopped (and, with -PoolCredential, stores the given password for pools that already run as that account), makes an IIS configuration backup first and refuses when the identity is disabled or locked out.'
            RightsNeeded   = 'Local administrator on the CES/CEP server.'
            WhereToRun     = 'On the CES/CEP server named in the finding, in an elevated Windows PowerShell 5.1 window.'
            HostFrom       = @{ Field = 'Target'; Pattern = '^([A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+)$' }
            Parameters     = @(
                @{ Default = '@(''WSEnrollmentServer'', ''WSEnrollmentPolicyServer'')'; Name = 'PoolName'; Description = 'The application pools of CES and CEP (the names their setup gives them); a pool that does not exist here is skipped.'; Required = $false },
                @{ Default = '''Default Web Site'''; Name = 'SiteName'; Description = 'The IIS web site that hosts the CES and CEP applications.'; Required = $false },
                @{ Default = '([Net.Dns]::GetHostEntry([string]$env:COMPUTERNAME).HostName)'; Name = 'HostName'; Description = 'The name in the CES/CEP addresses that the TLS certificate of this server covers (used for the local test requests).'; FillFrom = @{ Field = 'Target'; Pattern = '^([A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+)$' }; Required = $false },
                @{ Default = ''; Name = 'PoolCredential'; Description = 'Only when the identity''s password was changed in Active Directory: a credential object with the account and its current password.'; Required = $false },
                @{ Default = ''; Name = 'PurgeKerberosTickets'; Description = 'Switch: after a change to the identity''s delegation or service names, empty the Kerberos ticket caches of its logon sessions on this server.'; Required = $false },
                @{ Default = ''; Name = 'Recycle'; Description = 'Switch: restart running pools too (after a change on the CA that a renewal-only CES read at its start).'; Required = $false },
                @{ Default = '(Join-Path $env:TEMP (''EnrollWebPoolFix-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Name = 'BackupFolder'; Description = 'Folder for the record of the state before the change (created when needed).'; Required = $false },
                @{ Default = '20'; Name = 'TimeoutSeconds'; Description = 'Time limit in seconds for each local test request.'; Required = $false }
            )
            HowToVerify    = 'The script ends with "Result: fixed" only after every CES and CEP address of the site answers without a server error (400, 401 or 403 are the normal answers to an unsigned request); a second run says "Result: nothing to do". Then run the health check: the HTTP 503 Fails (or "does not accept connections on TCP 443") of the CES addresses and the CEP Warning are gone.'
            HowToUndo      = 'Stop-WebAppPool -Name <pool> or Stop-Website -Name <site> (only for a test); the IIS backup it printed restores an old identity password.'
            RiskLevel      = 'Low: it starts what is stopped; with -PoolCredential or -Recycle it restarts the pools (a few seconds).'
            RestartImpact  = 'None: what it starts was not running. With -PoolCredential or -Recycle it restarts both pools: about 5 seconds in the lab; a request in that moment gets HTTP 503 and is retried by the client.'
            ProvenOn       = '2026-12-01 (BUILD-3)'
            Proof          = @{ Injected = '2026-12-01'; Detected = '2026-12-01'; Undone = '2026-12-01'; Session = 'BUILD-3'; Fixed = '2026-12-01'; Verified = '2026-12-01'; UndoHow = 'the CEP pool stopped as a second fault (the same kind of action as the inject), then the script again; later the site stopped (D2), the identity disabled (D7a) and its password out of step (D7b, with -PoolCredential), each fixed by the script' }
            Script         = @'
<#
Fix: the application pool of the certificate enrollment web services (WSEnrollmentServer for CES, WSEnrollmentPolicyServer for CEP) or
the web site that hosts them is stopped, or a pool cannot start because its identity's password is out of step, so their addresses
answer HTTP 503 or nothing and clients cannot get policies or certificates (playbook RP-28).
Run ON THE CES/CEP SERVER in an elevated Windows PowerShell 5.1 window, as a local administrator.
Example: .\Fix-EnrollmentWebPools.ps1
Example after a password change of the service account: .\Fix-EnrollmentWebPools.ps1 -PoolCredential $cred   (a credential object for CORP\svc-cepces with its new password)

Why the fault happens: a pool or the site was stopped by hand, or IIS disabled a pool after repeated failures (rapid-fail protection),
typically because its identity cannot sign in: the account was disabled or locked out, or its password was changed in Active
Directory but not in IIS.
Why the fix works: starting the site and the pools lets IIS load the CEP and CES applications again; giving the pools the account's
current password lets them sign in. A disabled or locked-out account is refused here: enabling it is a directory change for a domain
administrator, and the script says so.
Safety: the script only starts what is stopped and, with -PoolCredential, stores the given password for pools that already run as that
account. It changes no other setting, makes an IIS configuration backup first, and refuses when the identity is disabled or locked out.
Undo: Stop-WebAppPool -Name <pool> or Stop-Website -Name <site> (only for a test); the IIS backup it printed restores the old identity.
#>
[CmdletBinding()]
param(
    # The application pools of CES and CEP (the names their setup gives them); a pool that does not exist here is skipped.
    [string[]]$PoolName = @('WSEnrollmentServer', 'WSEnrollmentPolicyServer'),
    # The IIS web site that hosts the CES and CEP applications.
    [string]$SiteName = 'Default Web Site',
    # The name in the CES/CEP addresses that the TLS certificate of this server covers (used for the local test requests).
    [string]$HostName = ([Net.Dns]::GetHostEntry([string]$env:COMPUTERNAME).HostName),
    # Only when the identity's password was changed in Active Directory: the account and its current password.
    [pscredential]$PoolCredential,
    # After a change to the identity's delegation or service names: empty the Kerberos ticket caches of its logon sessions on this server
    # (they survive pool recycles and keep tickets issued before the change for up to 10 hours).
    [switch]$PurgeKerberosTickets,
    # Restart running pools too (after a change on the CA that a renewal-only CES read at its start, such as the renew-on-behalf-of flag).
    [switch]$Recycle,
    # Folder for the record of the state before the change (created when needed).
    [string]$BackupFolder = (Join-Path $env:TEMP ('EnrollWebPoolFix-{0:yyyyMMdd-HHmmss}' -f (Get-Date))),
    # Time limit in seconds for each local test request.
    [int]$TimeoutSeconds = 20
)
$ErrorActionPreference = 'Stop'
Import-Module WebAdministration
$appcmd = Join-Path $env:windir 'System32\inetsrv\appcmd.exe'
function Get-UrlStatus([string]$Url) {
    $r = [Net.HttpWebRequest]::Create($Url); $r.Proxy = $null; $r.UseDefaultCredentials = $false; $r.Timeout = $TimeoutSeconds * 1000; $r.AllowAutoRedirect = $false
    try { $resp = $r.GetResponse(); $c = [int]$resp.StatusCode; $resp.Close(); return $c }
    catch [Net.WebException] { if ($_.Exception.Response) { return [int]$_.Exception.Response.StatusCode } return -1 }
}
function Get-AccountState([string]$Name) {
    # Read-only directory lookup of a DOMAIN\user identity: enabled, locked out.
    $sam = ($Name -split '\\')[-1]
    try {
        $s = New-Object DirectoryServices.DirectorySearcher(('(&(objectCategory=person)(sAMAccountName={0}))' -f $sam))
        [void]$s.PropertiesToLoad.Add('userAccountControl'); [void]$s.PropertiesToLoad.Add('distinguishedName')
        $r = $s.FindOne(); if ($null -eq $r) { return 'not found' }
        $e = $r.GetDirectoryEntry(); $e.RefreshCache(@('msDS-User-Account-Control-Computed'))
        if (([int]$r.Properties['useraccountcontrol'][0] -band 2) -ne 0) { return 'disabled' }
        if (([int]$e.Properties['msDS-User-Account-Control-Computed'].Value -band 0x10) -ne 0) { return 'locked out' }
        return 'enabled'
    }
    catch { return ('not checked ({0})' -f $_.Exception.Message.Trim()) }
}
# 1. Precheck (read-only).
if (-not (Test-Path ('IIS:\Sites\{0}' -f $SiteName))) { throw ('Result: not fixed - no web site {0} on this server: run the script on the CES/CEP server, or give -SiteName.' -f $SiteName) }
$pools = @($PoolName | Where-Object { Test-Path ('IIS:\AppPools\{0}' -f $_) })
if ($pools.Count -eq 0) { throw ('Result: not fixed - none of the pools {0} exists on this server: run the script on the CES/CEP server, or give -PoolName.' -f ($PoolName -join ', ')) }
$apps = @(Get-WebApplication -Site $SiteName | Where-Object { $pools -contains $_.applicationPool })
$urls = @($apps | ForEach-Object { $kind = $(if ($_.applicationPool -eq 'WSEnrollmentPolicyServer') { 'CEP' } else { 'CES' }); 'https://{0}{1}/service.svc/{2}' -f $HostName, $_.path, $kind })
$site = (Get-WebsiteState -Name $SiteName).Value
$state = @{}; foreach ($p in $pools) { $state[$p] = (Get-WebAppPoolState -Name $p).Value }
$codes = @{}; foreach ($u in $urls) { $codes[$u] = Get-UrlStatus $u }
Write-Output ('Before: site {0} {1}; {2}' -f $SiteName, $site, (($pools | ForEach-Object { '{0} {1}' -f $_, $state[$_] }) -join '; '))
foreach ($u in $urls) { Write-Output ('  {0} -> HTTP {1}' -f $u, $codes[$u]) }
$bad = @($urls | Where-Object { $codes[$_] -lt 0 -or $codes[$_] -ge 500 })
if ($site -eq 'Started' -and @($pools | Where-Object { $state[$_] -ne 'Started' }).Count -eq 0 -and $bad.Count -eq 0 -and -not $PoolCredential -and -not $PurgeKerberosTickets -and -not $Recycle) {
    Write-Output 'Result: nothing to do - the site and the pools run and every address answers (400, 401 or 403 are the normal answers to an unsigned request).'; return
}
foreach ($p in $pools) {
    $pm = Get-ItemProperty ('IIS:\AppPools\{0}' -f $p) -Name processModel
    if ($pm.identityType -eq 'SpecificUser') {
        $st = Get-AccountState $pm.userName
        Write-Output ('Pool {0} runs as {1}: account {2}' -f $p, $pm.userName, $st)
        if ($st -in @('disabled', 'locked out')) { throw ('Result: not fixed - the identity {0} of pool {1} is {2}: a domain administrator must enable or unlock it first (Active Directory Users and Computers), then run this script again.' -f $pm.userName, $p, $st) }
    }
}
# 2. Backup.
New-Item -ItemType Directory -Path $BackupFolder -Force | Out-Null
$bk = 'EnrollWebPoolFix-{0:yyyyMMdd-HHmmss}' -f (Get-Date)
& $appcmd add backup $bk | Out-Null
if ($LASTEXITCODE -ne 0) { throw 'Result: not fixed - the IIS configuration backup failed; nothing was changed.' }
(@("Site $SiteName=$site") + @($pools | ForEach-Object { '{0}={1}' -f $_, $state[$_] })) | Out-File (Join-Path $BackupFolder 'state-before.txt')
Write-Output ('Backup: IIS configuration backup {0}; state in {1}' -f $bk, $BackupFolder)
# 3. Change.
if ($PoolCredential) {
    foreach ($p in $pools) {
        $pm = Get-ItemProperty ('IIS:\AppPools\{0}' -f $p) -Name processModel
        if ($pm.identityType -eq 'SpecificUser' -and $pm.userName -eq $PoolCredential.UserName) {
            Set-ItemProperty ('IIS:\AppPools\{0}' -f $p) -Name processModel -Value @{ userName = $PoolCredential.UserName; password = $PoolCredential.GetNetworkCredential().Password; identityType = 3 }
            Write-Output ('Pool {0}: stored the new password of {1}' -f $p, $PoolCredential.UserName)
        }
    }
}
if ($PurgeKerberosTickets) {
    $ids = @($pools | ForEach-Object { (Get-ItemProperty ('IIS:\AppPools\{0}' -f $_) -Name processModel) } | Where-Object { $_.identityType -eq 'SpecificUser' } | ForEach-Object { $_.userName } | Select-Object -Unique)
    foreach ($id in $ids) {
        foreach ($l in @(klist sessions | Where-Object { $_ -match ([regex]::Escape($id) + '\s') })) {
            if ($l -match ' 0:(0x[0-9a-fA-F]+) ') { $null = klist -li $Matches[1] purge; Write-Output ('Kerberos tickets purged for {0} (logon session {1})' -f $id, $Matches[1]) }
        }
    }
}
if ($site -ne 'Started') { Start-Website -Name $SiteName }
foreach ($p in $pools) {
    # A pool that is still stopping refuses a start for a few seconds (0x80070425): wait for it first.
    $w = [Diagnostics.Stopwatch]::StartNew()
    while ((Get-WebAppPoolState -Name $p).Value -in @('Stopping', 'Starting') -and $w.Elapsed.TotalSeconds -lt 60) { Start-Sleep -Seconds 1 }
    try {
        if ((Get-WebAppPoolState -Name $p).Value -eq 'Started') { if ($PoolCredential -or $Recycle) { Restart-WebAppPool -Name $p; Write-Output ('Pool {0} recycled' -f $p) } }
        else { Start-WebAppPool -Name $p }
    }
    catch { throw ('Result: not fixed - pool {0} could not be started: {1}' -f $p, $_.Exception.Message) }
}
Start-Sleep -Seconds 5
# 4. Verify: site and pools run, and every address answers without a server error.
$after = @($urls | ForEach-Object { [pscustomobject]@{ Url = $_; Code = (Get-UrlStatus $_) } })
Write-Output ('After: site {0}; {1}' -f (Get-WebsiteState -Name $SiteName).Value, (($pools | ForEach-Object { '{0} {1}' -f $_, (Get-WebAppPoolState -Name $_).Value }) -join '; '))
foreach ($a in $after) { Write-Output ('  {0} -> HTTP {1}' -f $a.Url, $a.Code) }
$still = @($after | Where-Object { $_.Code -lt 0 -or $_.Code -ge 500 })
if ($still.Count -gt 0) { throw ('Result: not fixed - {0} address(es) still fail: look at the System log (source WAS: 5021 identity invalid, 5059 pool disabled) and the pool identity.' -f $still.Count) }
Write-Output 'Result: fixed - the enrollment web services answer again.'
'@
        },
        @{
            Id             = 'RP-29'
            Title          = 'Register the Kerberos service name (SPN) of the enrollment web services on their account'
            ScriptName     = 'Fix-EnrollmentWebSpn.ps1'
            State          = 'UnderRevision'
            StateWhy       = 'AUDIT-6B A6B-16: the -RemoveFrom branch was never run in a lab; it must leave the offered script. Then the entry is proven again.'
            Repairs        = ''
            Class          = 'Repair'
            AppliesTo      = @(@{ Topic = 'CES_SPN_MISSING' })
            WhyItHappens   = 'The SPN was never registered on the account that runs the application pools, was removed by a clean-up, or was registered again on another account without removing it from the first.'
            WhyTheFixWorks = 'Clients ask a domain controller for a ticket to HTTP/<host name in the address>; with exactly one owner, the one whose key the application pools use, the ticket can be issued and read.'
            Safety         = 'It searches the whole forest first (global catalog), refuses when the service account does not exist or a third account it was not told about holds the name, exports the SPN lists before the change and adds or removes only this one name.'
            RightsNeeded   = 'Domain administrator (or an account allowed to write servicePrincipalName on the accounts involved).'
            WhereToRun     = 'On a domain-joined management computer, in Windows PowerShell 5.1, as that account.'
            Parameters     = @(
                @{ Default = ''; Name = 'HostName'; Description = 'The host name in the CES/CEP addresses (the alias clients use), from the finding.'; FillFrom = @{ Field = 'Target'; Pattern = '^([A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+)$' }; Required = $true },
                @{ Default = ''; Name = 'ServiceAccount'; Description = 'The sAMAccountName of the account that runs the CES and CEP application pools (IIS Manager > Application Pools > Identity on the CES server).'; Required = $true },
                @{ Default = ''; Name = 'RemoveFrom'; Description = 'For a duplicate: the sAMAccountName of the account that must NOT hold the name.'; Required = $false },
                @{ Default = '(Join-Path $env:TEMP (''EnrollWebSpnFix-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Name = 'BackupFolder'; Description = 'Folder for the export of the SPN lists before the change (created when needed).'; Required = $false }
            )
            HowToVerify    = 'The script ends with "Result: fixed" only when the global catalog shows exactly one owner, the service account; a second run says "Result: nothing to do". Then run the health check: "No account in Active Directory holds the service name" is gone and the CES service-account finding passes.'
            HowToUndo      = 'setspn -D HTTP/<host> <account> removes an added name (only for a test); the backup folder holds the SPN lists before the change.'
            RiskLevel      = 'Low: it adds one service name to the account that runs the service; a name held by another account is removed only when you name that account.'
            RestartImpact  = 'None: clients pick up the change with their next Kerberos ticket (klist purge on a test client shows it at once).'
            ProvenOn       = '2026-12-02 (BUILD-3)'
            Proof          = @{ Injected = '2026-12-02'; Detected = '2026-12-02'; Undone = '2026-12-02'; Session = 'BUILD-3'; Fixed = '2026-12-02'; Verified = '2026-12-02'; UndoHow = 'the SPN removed again (the same action as the inject), then the script again; a duplicate could not be injected (the directory refuses a second owner: SPN uniqueness)' }
            Script         = @'
<#
Fix: the Kerberos service name HTTP/<host> of a certificate enrollment web service (CES/CEP) is missing, or registered on two accounts,
so Kerberos sign-in to its address fails (playbook RP-29).
Run on a domain-joined management computer in Windows PowerShell 5.1, as a domain administrator (or an account allowed to write
servicePrincipalName on both accounts).
Example (missing): .\Fix-EnrollmentWebSpn.ps1 -HostName enroll.corp.example.test -ServiceAccount svc-cepces
Example (duplicate): .\Fix-EnrollmentWebSpn.ps1 -HostName enroll.corp.example.test -ServiceAccount svc-cepces -RemoveFrom test-spn

Why the fault happens: the SPN was never registered on the account that runs the application pools, was removed by a clean-up, or was
registered again on another account (a test account, a new service account) without removing it from the first one.
Why the fix works: clients ask a domain controller for a ticket to HTTP/<host name in the address>; with exactly one owner, the one whose
key the application pools use, the ticket can be issued and read.
Safety: the script searches the whole forest first (global catalog), refuses when the service account does not exist or the name is
owned by a third account it was not told about, exports both accounts' SPN lists before the change and only adds or removes this one name.
Undo: the exported lists in the backup folder; setspn -D HTTP/<host> <account> removes an added name (only for a test).
#>
[CmdletBinding()]
param(
    # The host name in the CES/CEP addresses (the alias clients use), for example enroll.corp.example.test.
    [Parameter(Mandatory = $true)][string]$HostName,
    # The sAMAccountName of the account that runs the CES and CEP application pools.
    [Parameter(Mandatory = $true)][string]$ServiceAccount,
    # For a duplicate: the sAMAccountName of the account that must NOT hold the name.
    [string]$RemoveFrom = '',
    # Folder for the export of the SPN lists before the change (created when needed).
    [string]$BackupFolder = (Join-Path $env:TEMP ('EnrollWebSpnFix-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))
)
$ErrorActionPreference = 'Stop'
$spn = 'HTTP/{0}' -f $HostName.ToLowerInvariant()
function Find-Owner([string]$Name) {
    $gc = New-Object DirectoryServices.DirectoryEntry('GC:')
    $root = $null; foreach ($c in $gc.Children) { $root = $c }
    $s = New-Object DirectoryServices.DirectorySearcher($root, ('(servicePrincipalName={0})' -f $Name))
    [void]$s.PropertiesToLoad.Add('sAMAccountName'); [void]$s.PropertiesToLoad.Add('distinguishedName')
    @($s.FindAll() | ForEach-Object { [pscustomobject]@{ Sam = [string]$_.Properties['samaccountname'][0]; DN = [string]$_.Properties['distinguishedname'][0] } })
}
function Get-Account([string]$Sam) {
    $s = New-Object DirectoryServices.DirectorySearcher(('(sAMAccountName={0})' -f $Sam))
    $r = $s.FindOne(); if ($null -eq $r) { return $null }; return $r.GetDirectoryEntry()
}
# 1. Precheck (read-only).
$svc = Get-Account $ServiceAccount
if ($null -eq $svc) { throw ('Result: not fixed - no account {0} in this domain: give the account that runs the application pools.' -f $ServiceAccount) }
$owners = @(Find-Owner $spn)
Write-Output ('Before: {0} is held by: {1}' -f $spn, $(if ($owners.Count) { ($owners | ForEach-Object { $_.Sam }) -join ', ' } else { 'nobody' }))
$others = @($owners | Where-Object { $_.Sam -ne $ServiceAccount })
$unexpected = @($others | Where-Object { $_.Sam -ne $RemoveFrom })
if ($unexpected.Count -gt 0) { throw ('Result: not fixed - {0} is also held by {1}, which was not named with -RemoveFrom: find out which account really runs the service before removing anything.' -f $spn, (($unexpected | ForEach-Object { $_.Sam }) -join ', ')) }
$hasIt = @($owners | Where-Object { $_.Sam -eq $ServiceAccount }).Count -eq 1
if ($hasIt -and $others.Count -eq 0) { Write-Output ('Result: nothing to do - {0} belongs to {1} only.' -f $spn, $ServiceAccount); return }
# 2. Backup.
New-Item -ItemType Directory -Path $BackupFolder -Force | Out-Null
foreach ($a in @(@($ServiceAccount) + @($others | ForEach-Object { $_.Sam }))) {
    $e = Get-Account $a
    @($e.Properties['servicePrincipalName']) | Out-File (Join-Path $BackupFolder ('spn-{0}.txt' -f $a))
}
Write-Output ('Backup: SPN lists in {0}' -f $BackupFolder)
# 3. Change.
foreach ($o in $others) { $e = Get-Account $o.Sam; $e.Properties['servicePrincipalName'].Remove($spn); $e.CommitChanges(); Write-Output ('Removed {0} from {1}' -f $spn, $o.Sam) }
if (-not $hasIt) { $svc.Properties['servicePrincipalName'].Add($spn) | Out-Null; $svc.CommitChanges(); Write-Output ('Added {0} to {1}' -f $spn, $ServiceAccount) }
# 4. Verify (the global catalog may take a few seconds to show the change).
$ok = $false
for ($i = 0; $i -lt 12 -and -not $ok; $i++) { Start-Sleep -Seconds 5; $now = @(Find-Owner $spn); $ok = ($now.Count -eq 1 -and $now[0].Sam -eq $ServiceAccount) }
Write-Output ('After: {0} is held by: {1}' -f $spn, ((@(Find-Owner $spn) | ForEach-Object { $_.Sam }) -join ', '))
if (-not $ok) { throw 'Result: not fixed - the global catalog does not show exactly one owner yet: wait for replication and run the script again.' }
Write-Output ('Result: fixed - {0} belongs to {1} only. Clients pick up the change with their next ticket (klist purge on a test client to see it at once).' -f $spn, $ServiceAccount)
'@
        },
        @{
            Id             = 'RP-30'
            Title          = 'Let the enrollment web service act for clients at its CA (constrained delegation)'
            ScriptName     = 'Fix-EnrollmentWebDelegation.ps1'
            State          = 'UnderRevision'
            StateWhy       = 'AUDIT-6B A6B-15: the risk level understates -AnyProtocol (protocol transition), and the undo has no command. Then the entry is proven again.'
            Repairs        = ''
            Class          = 'Repair'
            AppliesTo      = @(@{ Topic = 'CES_DELEGATION_MISSING' })
            WhyItHappens   = 'The delegation was never set, was removed by a review of delegation rights, or still names an old CA host.'
            WhyTheFixWorks = 'CES passes each request to the CA as the client; Kerberos constrained delegation to the CA host''s HOST and rpcss services lets it do that (Microsoft''s CES guide). "Use any authentication protocol" (-AnyProtocol) is needed for client-certificate or user-name endpoints.'
            Safety         = 'It adds only the four entries HOST/rpcss of the CA host (short and full name), keeps every other entry, refuses an account trusted for unconstrained delegation and exports the old values first.'
            RightsNeeded   = 'Domain administrator (setting delegation needs the right to enable accounts to be trusted for delegation).'
            WhereToRun     = 'On a domain-joined management computer, in Windows PowerShell 5.1, as that account. Afterwards run RP-28 with -PurgeKerberosTickets on the CES server.'
            Parameters     = @(
                @{ Default = ''; Name = 'ServiceAccount'; Description = 'The sAMAccountName of the account that runs the CES application pool, from the finding.'; FillFrom = @{ Field = 'Message'; Pattern = '^The account (\S+) that runs the CES' }; Required = $true },
                @{ Default = ''; Name = 'CAHostName'; Description = 'The DNS name of the CA host that the CES fronts, from the finding.'; FillFrom = @{ Field = 'Message'; Pattern = 'rpcss of ([A-Za-z0-9.-]+) \(' }; Required = $true },
                @{ Default = ''; Name = 'AnyProtocol'; Description = 'Switch: set "use any authentication protocol" (protocol transition), needed for client-certificate or user-name endpoints.'; Required = $false },
                @{ Default = '(Join-Path $env:TEMP (''EnrollWebDelegationFix-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Name = 'BackupFolder'; Description = 'Folder for the export of the old values (created when needed).'; Required = $false }
            )
            HowToVerify    = 'The script ends with "Result: fixed" only when the four entries (and, with -AnyProtocol, protocol transition) are set; a second run says "Result: nothing to do". Then run RP-28 -PurgeKerberosTickets on the CES server and enrol a test certificate through the CES; the health check''s delegation Warning is gone.'
            HowToUndo      = 'Write back the values in the backup file (msDS-AllowedToDelegateTo and userAccountControl), only for a test.'
            RiskLevel      = 'Medium: delegation with protocol transition lets whoever controls the service account act as clients at the CA host; treat the account and the CES server like the CA (LAB-BUILD section 9.2).'
            RestartImpact  = 'None: nothing restarts; the pool identity keeps Kerberos tickets issued before the change for up to 10 hours unless they are purged (RP-28 -PurgeKerberosTickets, about 9 seconds in the lab).'
            ProvenOn       = '2026-12-02 (BUILD-3)'
            Proof          = @{ Injected = '2026-12-02'; Detected = '2026-12-02'; Undone = '2026-12-02'; Session = 'BUILD-3'; Fixed = '2026-12-02'; Verified = '2026-12-02'; UndoHow = 'the delegation cleared again (the same action as the inject), then this script and RP-28 -PurgeKerberosTickets; a Kerberos enrolment failed before and was issued after' }
            Script         = @'
<#
Fix: the account that runs a certificate enrollment web service (CES) may not act for clients at the CA it fronts (no constrained
delegation to HOST and rpcss of the CA host), so every new enrolment through the CES fails at the CA (playbook RP-30).
Run on a domain-joined management computer in Windows PowerShell 5.1, as a domain administrator (setting delegation needs the
"Enable computer and user accounts to be trusted for delegation" right, which domain administrators have).
Example: .\Fix-EnrollmentWebDelegation.ps1 -ServiceAccount svc-cepces -CAHostName sub-ca02.corp.example.test -AnyProtocol

Why the fault happens: the delegation was never set, removed by a review of delegation rights, or still names an old CA host.
Why the fix works: CES passes each request to the CA as the client; Kerberos constrained delegation to the CA host's HOST and rpcss services
is what lets it do that (Microsoft's CES guide). "Use any authentication protocol" (-AnyProtocol) is needed when a client-certificate (or
user-name) endpoint is published; "Kerberos only" is enough for Windows sign-in only.
Safety: the script adds only the four entries HOST/<CA host>, HOST/<short name>, rpcss/<CA host>, rpcss/<short name> and keeps every other
entry; it refuses for an account trusted for unconstrained delegation (a decision, not a repair) and exports the old values first.
Undo: write back the exported values (the backup file lists msDS-AllowedToDelegateTo and userAccountControl), only for a test.
#>
[CmdletBinding()]
param(
    # The sAMAccountName of the account that runs the CES application pool (the owner of HTTP/<CES host>).
    [Parameter(Mandatory = $true)][string]$ServiceAccount,
    # The DNS name of the CA host that the CES fronts.
    [Parameter(Mandatory = $true)][string]$CAHostName,
    # Set "use any authentication protocol" (protocol transition): needed for client-certificate or user-name endpoints.
    [switch]$AnyProtocol,
    # Folder for the export of the old values (created when needed).
    [string]$BackupFolder = (Join-Path $env:TEMP ('EnrollWebDelegationFix-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))
)
$ErrorActionPreference = 'Stop'
$s = New-Object DirectoryServices.DirectorySearcher(('(sAMAccountName={0})' -f $ServiceAccount))
$r = $s.FindOne(); if ($null -eq $r) { throw ('Result: not fixed - no account {0} in this domain.' -f $ServiceAccount) }
$e = $r.GetDirectoryEntry()
$fq = $CAHostName.ToLowerInvariant(); $short = ($fq -split '\.')[0].ToUpperInvariant()
try { [void][Net.Dns]::GetHostEntry($fq) } catch { throw ('Result: not fixed - {0} does not resolve: give the DNS name of the CA host.' -f $CAHostName) }
$want = @(('HOST/{0}' -f $short), ('HOST/{0}' -f $fq), ('rpcss/{0}' -f $short), ('rpcss/{0}' -f $fq))
# 1. Precheck (read-only).
$uac = [int]$e.Properties['userAccountControl'].Value
$have = @($e.Properties['msDS-AllowedToDelegateTo'] | ForEach-Object { [string]$_ })
Write-Output ('Before: {0} delegates to: {1}; any protocol: {2}' -f $ServiceAccount, $(if ($have.Count) { $have -join ', ' } else { 'nothing' }), (($uac -band 0x1000000) -ne 0))
if (($uac -band 0x80000) -ne 0) { throw 'Result: not fixed - the account is trusted for unconstrained delegation: changing the kind of delegation is a decision (see the guided steps), not this repair.' }
$missing = @($want | Where-Object { $w = $_; @($have | Where-Object { $_ -ieq $w }).Count -eq 0 })
$needT = $AnyProtocol -and (($uac -band 0x1000000) -eq 0)
if ($missing.Count -eq 0 -and -not $needT) { Write-Output 'Result: nothing to do - the delegation to HOST and rpcss of the CA host is set.'; return }
# 2. Backup.
New-Item -ItemType Directory -Path $BackupFolder -Force | Out-Null
@(('userAccountControl={0}' -f $uac)) + @($have | ForEach-Object { 'msDS-AllowedToDelegateTo=' + $_ }) | Out-File (Join-Path $BackupFolder ('delegation-{0}.txt' -f $ServiceAccount))
Write-Output ('Backup: {0}' -f (Join-Path $BackupFolder ('delegation-{0}.txt' -f $ServiceAccount)))
# 3. Change.
foreach ($m in $missing) { [void]$e.Properties['msDS-AllowedToDelegateTo'].Add($m) }
if ($needT) { $e.Properties['userAccountControl'].Value = ($uac -bor 0x1000000) }
$e.CommitChanges()
# 4. Verify.
$e.RefreshCache(@('msDS-AllowedToDelegateTo', 'userAccountControl'))
$now = @($e.Properties['msDS-AllowedToDelegateTo'] | ForEach-Object { [string]$_ })
$uac2 = [int]$e.Properties['userAccountControl'].Value
Write-Output ('After: {0} delegates to: {1}; any protocol: {2}' -f $ServiceAccount, ($now -join ', '), (($uac2 -band 0x1000000) -ne 0))
if (@($want | Where-Object { $w = $_; @($now | Where-Object { $_ -ieq $w }).Count -eq 0 }).Count -gt 0) { throw 'Result: not fixed - the entries are not all there.' }
if ($AnyProtocol -and (($uac2 -band 0x1000000) -eq 0)) { throw 'Result: not fixed - "use any authentication protocol" is not set.' }
Write-Output 'Result: fixed - the account may act for clients at the CA. On the CES server run Fix-EnrollmentWebPools.ps1 -PurgeKerberosTickets (the pool identity keeps tickets issued before this change for up to 10 hours), then test an enrolment.'
'@
        },
        @{
            Id             = 'RP-31'
            Title          = 'Enable or unlock the account of the enrollment web services'
            ScriptName     = 'Enable-EnrollmentWebServiceAccount.ps1'
            State          = 'UnderRevision'
            StateWhy       = 'AUDIT-6B A6B-15: the risk level understates enabling an account that may have been disabled on purpose. Then the entry is proven again.'
            Repairs        = ''
            Class          = 'Repair'
            AppliesTo      = @(@{ Topic = 'CES_ACCOUNT_DISABLED' })
            WhyItHappens   = 'The account was disabled on purpose or by a clean-up of accounts that "never sign in", or it was locked out by repeated attempts with an old password (often a pool whose stored password is out of step).'
            WhyTheFixWorks = 'An enabled, unlocked account can sign in again, so IIS can start the pools under it and domain controllers issue Kerberos tickets for its service names again.'
            Safety         = 'It only clears the "disabled" flag and the lockout of this one account, refuses an account that holds no HTTP/ service name, records the old state first and does not change the password.'
            RightsNeeded   = 'Domain administrator (or an account allowed to enable and unlock that account).'
            WhereToRun     = 'On a domain-joined management computer, in Windows PowerShell 5.1, as that account. Afterwards run RP-28 on the CES server.'
            Parameters     = @(
                @{ Default = ''; Name = 'ServiceAccount'; Description = 'The sAMAccountName of the account that runs the CES and CEP application pools, from the finding.'; FillFrom = @{ Field = 'Message'; Pattern = '^The account (\S+) that holds' }; Required = $true },
                @{ Default = '(Join-Path $env:TEMP (''EnrollWebAccountFix-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Name = 'BackupFolder'; Description = 'Folder for the record of the state before the change (created when needed).'; Required = $false }
            )
            HowToVerify    = 'The script ends with "Result: fixed" only when the account is enabled and not locked out; a second run says "Result: nothing to do". Then RP-28 on the CES server starts the pools, and the health check''s account Fail and HTTP 503 Fails are gone.'
            HowToUndo      = 'Disable the account again (Active Directory Users and Computers), only for a test.'
            RiskLevel      = 'Low: it re-enables the account that the service needs; if it was disabled on purpose (a retired service), ask its owner first.'
            RestartImpact  = 'None: nothing restarts; the pools start afterwards with RP-28 (about 9 seconds in the lab).'
            ProvenOn       = '2026-12-02 (BUILD-3)'
            Proof          = @{ Injected = '2026-12-02'; Detected = '2026-12-02'; Undone = '2026-12-02'; Session = 'BUILD-3'; Fixed = '2026-12-02'; Verified = '2026-12-02'; UndoHow = 'the account disabled again and IIS restarted (the same action as the inject), then this script and RP-28 again' }
            Script         = @'
<#
Fix: the account that runs the certificate enrollment web services (CES/CEP) is disabled or locked out, so their application pools
cannot start and the addresses answer HTTP 503 (playbook RP-31).
Run on a domain-joined management computer in Windows PowerShell 5.1, as a domain administrator (or an account allowed to enable and
unlock that account). Afterwards run the pool repair on the CES/CEP server (Fix-EnrollmentWebPools.ps1, playbook RP-28).
Example: .\Enable-EnrollmentWebServiceAccount.ps1 -ServiceAccount svc-cepces

Why the fault happens: the account was disabled on purpose or by a clean-up of accounts that "never sign in" (a service account signs in
only as an application pool), or it was locked out by repeated attempts with an old password (very often a pool whose stored password
is out of step after a password change: fix the stored password with RP-28 -PoolCredential first, or it locks out again).
Why the fix works: an enabled, unlocked account can sign in again, so IIS can start the pools under it and domain controllers issue
Kerberos tickets for its service names again.
Safety: the script only clears the "disabled" flag and the lockout of this one account, refuses an account that does not hold an HTTP/
service name (so it is not used on an arbitrary account by mistake) and records the old state first. It does not change the password.
Undo: disable the account again (Active Directory Users and Computers), only for a test.
#>
[CmdletBinding()]
param(
    # The sAMAccountName of the account that runs the CES and CEP application pools.
    [Parameter(Mandatory = $true)][string]$ServiceAccount,
    # Folder for the record of the state before the change (created when needed).
    [string]$BackupFolder = (Join-Path $env:TEMP ('EnrollWebAccountFix-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))
)
$ErrorActionPreference = 'Stop'
$s = New-Object DirectoryServices.DirectorySearcher(('(sAMAccountName={0})' -f $ServiceAccount))
$r = $s.FindOne(); if ($null -eq $r) { throw ('Result: not fixed - no account {0} in this domain.' -f $ServiceAccount) }
$e = $r.GetDirectoryEntry()
# 1. Precheck (read-only).
$e.RefreshCache(@('msDS-User-Account-Control-Computed', 'lockoutTime'))
$uac = [int]$e.Properties['userAccountControl'].Value
$locked = (([int]$e.Properties['msDS-User-Account-Control-Computed'].Value -band 0x10) -ne 0)
$disabled = (($uac -band 2) -ne 0)
$http = @($e.Properties['servicePrincipalName'] | Where-Object { [string]$_ -like 'HTTP/*' })
Write-Output ('Before: {0} disabled={1} lockedOut={2}; HTTP names: {3}' -f $ServiceAccount, $disabled, $locked, $(if ($http.Count) { $http -join ', ' } else { 'none' }))
if ($http.Count -eq 0) { throw ('Result: not fixed - {0} holds no HTTP/ service name, so it is not the account of an enrollment web service: check the name.' -f $ServiceAccount) }
if (-not $disabled -and -not $locked) { Write-Output 'Result: nothing to do - the account is enabled and not locked out (if the pools still fail, run Fix-EnrollmentWebPools.ps1 on the server).'; return }
# 2. Backup.
New-Item -ItemType Directory -Path $BackupFolder -Force | Out-Null
('userAccountControl={0}; lockedOut={1}' -f $uac, $locked) | Out-File (Join-Path $BackupFolder ('account-{0}.txt' -f $ServiceAccount))
Write-Output ('Backup: {0}' -f (Join-Path $BackupFolder ('account-{0}.txt' -f $ServiceAccount)))
# 3. Change.
if ($disabled) { $e.Properties['userAccountControl'].Value = ($uac -band (-bnot 2)) }
if ($locked) { $e.Properties['lockoutTime'].Value = 0 }
$e.CommitChanges()
# 4. Verify.
$e.RefreshCache(@('userAccountControl', 'msDS-User-Account-Control-Computed'))
$d2 = (([int]$e.Properties['userAccountControl'].Value -band 2) -ne 0); $l2 = (([int]$e.Properties['msDS-User-Account-Control-Computed'].Value -band 0x10) -ne 0)
Write-Output ('After: {0} disabled={1} lockedOut={2}' -f $ServiceAccount, $d2, $l2)
if ($d2 -or $l2) { throw 'Result: not fixed - the account is still disabled or locked out.' }
Write-Output 'Result: fixed - the account can sign in again. Now start the pools on the CES/CEP server (Fix-EnrollmentWebPools.ps1).'
'@
        },
        @{
            Id             = 'RP-32'
            Title          = 'Bind a valid TLS certificate for every name to the enrollment web services'
            ScriptName     = 'Fix-EnrollmentWebTlsBinding.ps1'
            State          = 'UnderRevision'
            StateWhy       = 'AUDIT-6B A6B-12: the script reads the text output of a tool, and it has no rollback when adding the binding fails. Then the entry is proven again.'
            Repairs        = ''
            Class          = 'Repair'
            AppliesTo      = @(@{ StatusCode = 'TLS_NAME_MISMATCH'; Category = 'CES' }, @{ StatusCode = 'TLS_HANDSHAKE_FAIL'; Category = 'CES' })
            WhyItHappens   = 'The certificate was deleted or renewed and the binding still names the old thumbprint (the server keeps serving it from memory until a restart), or a certificate for another name (often the server''s own name only, not the alias in the addresses) was bound.'
            WhyTheFixWorks = 'IIS hands every client the certificate the binding names; binding a valid certificate that covers every name clients use, with its private key, lets the handshake and the name check succeed.'
            Safety         = 'It only chooses a certificate that is valid now, has its private key, allows Server Authentication, chains to a trusted root and covers every name given; it refuses when none does, makes an IIS configuration backup and records the old thumbprint first.'
            RightsNeeded   = 'Local administrator on the CES/CEP server.'
            WhereToRun     = 'On the CES/CEP server named in the finding, in an elevated Windows PowerShell 5.1 window. A valid certificate for the names must already be in the computer''s Personal store.'
            HostFrom       = @{ Field = 'Target'; Pattern = '^([A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+)$' }
            Parameters     = @(
                @{ Default = ''; Name = 'HostName'; Description = 'Every DNS name clients use for the CES/CEP addresses (the alias from the finding first; add the server''s own name, separated by commas).'; FillFrom = @{ Field = 'Target'; Pattern = '^([A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+)$' }; Required = $true },
                @{ Default = '''Default Web Site'''; Name = 'SiteName'; Description = 'The IIS web site that hosts CES and CEP.'; Required = $false },
                @{ Default = '443'; Name = 'Port'; Description = 'The HTTPS port of the site.'; Required = $false },
                @{ Default = '(Join-Path $env:TEMP (''EnrollWebTlsFix-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Name = 'BackupFolder'; Description = 'Folder for the record of the old binding (created when needed).'; Required = $false }
            )
            HowToVerify    = 'The script ends with "Result: fixed" only after a handshake with every name gets the new certificate and passes the name and chain checks; a second run says "Result: nothing to do". Then run the health check: the TLS Warnings of the CES addresses (and "closes every TLS handshake") are gone.'
            HowToUndo      = 'Bind the old thumbprint again (IIS Manager > Site > Bindings > https), or restore the IIS backup it printed (only for a test).'
            RiskLevel      = 'Low: it only rebinds HTTPS to a certificate that passes the same checks clients make.'
            RestartImpact  = 'None: the new binding is used for the next connection (within 2 seconds in the lab).'
            ProvenOn       = '2026-12-02 (BUILD-3)'
            Proof          = @{ Injected = '2026-12-01'; Detected = '2026-12-02'; Undone = '2026-12-02'; Session = 'BUILD-3'; Fixed = '2026-12-02'; Verified = '2026-12-02'; UndoHow = 'a certificate naming only the server bound again (the inject of D4), then deleted while bound and the server restarted (D3), and the script again' }
            Script         = @'
<#
Fix: the HTTPS binding of the certificate enrollment web services (CES/CEP) uses a certificate that no longer exists in the computer's
store, or one that does not name the host name clients use, so the TLS handshake fails or clients reject the name (playbook RP-32).
Run ON THE CES/CEP SERVER in an elevated Windows PowerShell 5.1 window, as a local administrator. A valid certificate for the names must
already be in the computer's Personal store (request one from the web server template first if there is none).
Example: .\Fix-EnrollmentWebTlsBinding.ps1 -HostName enroll.corp.example.test,cepces01.corp.example.test

Why the fault happens: the certificate was deleted or renewed and the binding still names the old thumbprint, or a certificate for another
name (often the server's own name only, not the alias in the addresses) was bound.
Why the fix works: IIS hands every client the certificate the binding names; binding a valid certificate that covers every name clients
use (and has its private key) lets the handshake and the name check succeed.
Safety: the script only chooses a certificate that is valid now, has its private key, allows Server Authentication, chains to a trusted
root and covers every name given; it refuses when none does, makes an IIS configuration backup and records the old thumbprint first.
Undo: bind the old thumbprint again (IIS Manager > Site > Bindings > https), or restore the IIS backup it printed (only for a test).
#>
[CmdletBinding()]
param(
    # Every DNS name clients use for the CES/CEP addresses (the alias first), for example enroll.corp.example.test.
    [Parameter(Mandatory = $true)][string[]]$HostName,
    # The IIS web site that hosts CES and CEP.
    [string]$SiteName = 'Default Web Site',
    # The HTTPS port of the site.
    [int]$Port = 443,
    # Folder for the record of the old binding (created when needed).
    [string]$BackupFolder = (Join-Path $env:TEMP ('EnrollWebTlsFix-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))
)
$ErrorActionPreference = 'Stop'
Import-Module WebAdministration
$appcmd = Join-Path $env:windir 'System32\inetsrv\appcmd.exe'
$HostName = @($HostName | ForEach-Object { $_ -split ',' } | Where-Object { $_ } | ForEach-Object { $_.Trim().ToLowerInvariant() })
function Test-Covers($Cert, [string]$Name) {
    $san = $Cert.Extensions | Where-Object { $_.Oid.Value -eq '2.5.29.17' }
    $names = @(); if ($san) { $names = @(($san.Format($false) -split ',\s*') | Where-Object { $_ -match '^DNS Name=' } | ForEach-Object { ($_ -replace '^DNS Name=', '').ToLowerInvariant() }) }
    foreach ($n in $names) { if ($n -eq $Name -or ($n.StartsWith('*.') -and $Name.EndsWith($n.Substring(1)) -and ($Name.Split('.').Count -eq $n.Split('.').Count))) { return $true } }
    return $false
}
function Get-Handshake([string]$Name) {
    $c = New-Object Net.Sockets.TcpClient
    try {
        $c.Connect('localhost', $Port)
        $ssl = New-Object Net.Security.SslStream($c.GetStream(), $false)
        try { $ssl.AuthenticateAsClient($Name); return ('OK {0}' -f $ssl.RemoteCertificate.GetCertHashString()) } catch { return ('FAIL {0}' -f $_.Exception.InnerException.Message) } finally { $ssl.Dispose() }
    } catch { return ('FAIL {0}' -f $_.Exception.Message) } finally { $c.Close() }
}
# 1. Precheck (read-only).
$binding = Get-WebBinding -Name $SiteName -Protocol https | Where-Object { $_.bindingInformation -like ('*:{0}:*' -f $Port) } | Select-Object -First 1
if ($null -eq $binding) { throw ('Result: not fixed - the site {0} has no https binding on port {1}.' -f $SiteName, $Port) }
$sslEntry = Get-Item ('IIS:\SslBindings\0.0.0.0!{0}' -f $Port) -ErrorAction SilentlyContinue
$oldHash = $(if ($sslEntry) { [string]$sslEntry.Thumbprint } else { '' })
$oldCert = $(if ($oldHash) { Get-Item ('Cert:\LocalMachine\My\{0}' -f $oldHash) -ErrorAction SilentlyContinue } else { $null })
Write-Output ('Before: binding https *:{0} uses {1} ({2})' -f $Port, $(if ($oldHash) { $oldHash } else { 'no certificate' }), $(if ($oldCert) { $oldCert.Subject } else { 'NOT in the computer store' }))
foreach ($n in $HostName) { Write-Output ('  handshake as {0}: {1}' -f $n, (Get-Handshake $n)) }
$now = Get-Date
function Test-CertUsable([string]$Thumbprint) {
    # certutil tests the key ("test passed": this computer holds a usable key) and builds the chain ("Certificate is valid").
    $o = (& certutil.exe -silent -verifystore My $Thumbprint 2>&1) | Out-String
    return ($o -match 'test passed' -and $o -match 'Certificate is valid')
}
$fits = { param($c) $c.NotBefore -le $now -and $c.NotAfter -gt $now.AddDays(1) -and (Test-CertUsable $c.Thumbprint) -and
    (@($c.EnhancedKeyUsageList | Where-Object { $_.ObjectId -eq '1.3.6.1.5.5.7.3.1' }).Count -gt 0) -and
    (@($HostName | Where-Object { -not (Test-Covers $c $_) }).Count -eq 0) }
if ($null -ne $oldCert -and (& $fits $oldCert)) { Write-Output 'Result: nothing to do - the bound certificate exists, is valid and covers every name.'; return }
$pick = Get-ChildItem Cert:\LocalMachine\My | Where-Object { & $fits $_ } | Sort-Object NotAfter -Descending | Select-Object -First 1
if ($null -eq $pick) { throw ('Result: not fixed - no certificate in the computer''s Personal store is valid, has its key, allows Server Authentication, chains to a trusted root and covers {0}: request one (web server template) first.' -f ($HostName -join ', ')) }
# 2. Backup.
New-Item -ItemType Directory -Path $BackupFolder -Force | Out-Null
$bk = 'EnrollWebTlsFix-{0:yyyyMMdd-HHmmss}' -f (Get-Date)
& $appcmd add backup $bk | Out-Null
if ($LASTEXITCODE -ne 0) { throw 'Result: not fixed - the IIS configuration backup failed; nothing was changed.' }
('old thumbprint {0}' -f $oldHash) | Out-File (Join-Path $BackupFolder 'binding-before.txt')
Write-Output ('Backup: IIS configuration backup {0}; old thumbprint in {1}' -f $bk, $BackupFolder)
# 3. Change: bind the chosen certificate to the https binding.
if ($sslEntry) { Remove-Item ('IIS:\SslBindings\0.0.0.0!{0}' -f $Port) }
$binding.AddSslCertificate($pick.Thumbprint, 'My')
Write-Output ('Bound {0} ({1}, until {2:yyyy-MM-dd})' -f $pick.Thumbprint, $pick.Subject, $pick.NotAfter)
Start-Sleep -Seconds 2
# 4. Verify: a handshake with every name gets the new certificate and passes the name and chain checks.
$bad = 0
foreach ($n in $HostName) { $h = Get-Handshake $n; Write-Output ('After: handshake as {0}: {1}' -f $n, $h); if ($h -notlike ('OK {0}' -f $pick.Thumbprint)) { $bad++ } }
if ($bad -gt 0) { throw 'Result: not fixed - the handshake does not pass for every name yet.' }
Write-Output 'Result: fixed - HTTPS serves a valid certificate for every name clients use.'
'@
        },
        @{
            Id             = 'RP-33'
            Title          = 'Remove a stale CES address from the CA''s Enrollment Services object'
            ScriptName     = 'Remove-StaleEnrollmentServerUrl.ps1'
            State          = 'Withdrawn'
            StateWhy       = 'AUDIT-6B A6B-03: withdrawn (owner decision D26). It removes the published address of a service that can be alive when only the computer that runs it cannot resolve or reach the host. Not offerable until rebuilt with a positive proof of retirement and proven again.'
            Repairs        = ''
            Class          = 'Removal'
            AppliesTo      = @(@{ Category = 'CES'; StatusCode = 'DNS_FAIL'; Topic = 'DNS_NO_ANSWER' })
            WhyItHappens   = 'CES setup writes its address into msPKI-Enrollment-Servers of the CA''s Enrollment Services object; removing the role, renaming the host or moving the service does not always remove it.'
            WhyTheFixWorks = 'Clients and the policy service read the CES addresses from that attribute; without the stale value nobody is sent to the dead host.'
            Safety         = 'It removes only the one value whose URL equals -Url, refuses while that host still resolves and accepts connections (then it is not stale), and exports all values first.'
            RightsNeeded   = 'Enterprise Admin (the object is in the Configuration partition).'
            WhereToRun     = 'On a domain-joined management computer, in Windows PowerShell 5.1, as that account.'
            Parameters     = @(
                @{ Default = ''; Name = 'CAName'; Description = 'The CA''s name (the Enrollment Services object''s name), from the finding.'; FillFrom = @{ Field = 'RelatedCA'; Pattern = '^([^,]+)$' }; Required = $true },
                @{ Default = ''; Name = 'Url'; Description = 'The stale CES address exactly as the finding shows it.'; FillFrom = @{ Field = 'Endpoint'; Pattern = '^(https?://\S+)$' }; Required = $true },
                @{ Default = '(Join-Path $env:TEMP (''StaleCesUrlFix-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Name = 'BackupFolder'; Description = 'Folder for the export of the old values (created when needed).'; Required = $false },
                @{ Default = '5'; Name = 'TimeoutSeconds'; Description = 'Time limit in seconds for the reachability check.'; Required = $false }
            )
            HowToVerify    = 'The script ends with "Result: fixed" only when the value is gone; a second run says "Result: nothing to do". Then run the health check: the DNS Fail of that CES address is gone.'
            HowToUndo      = 'Write back the exported value (certutil -config "<CA host>\<CA>" -enrollmentServerURL <url> <auth> <priority>, or ADSI), only for a test.'
            RiskLevel      = 'Low: it removes only an address that does not resolve or answer; it refuses a live one.'
            RestartImpact  = 'None: clients read the list at their next policy refresh.'
            ProvenOn       = '2026-12-02 (BUILD-3)'
            Proof          = @{ Injected = '2026-12-02'; Detected = '2026-12-02'; Undone = '2026-12-02'; Session = 'BUILD-3'; Fixed = '2026-12-02'; Verified = '2026-12-02'; UndoHow = 'the stale value added again (the same action as the inject), then the script again; it refused the live address' }
            Script         = @'
<#
Fix: a CA's Enrollment Services object in Active Directory still publishes a CES address on a host that no longer exists or answers (a
leftover of a moved or retired enrollment web service), so clients that use the enrollment policy try it first and wait or fail
(playbook RP-33).
Run on a domain-joined management computer in Windows PowerShell 5.1, as an Enterprise Admin (the object is in the Configuration
partition).
Example: .\Remove-StaleEnrollmentServerUrl.ps1 -CAName Example-Sub-CA2 -Url https://ces-old.corp.example.test/Example-Sub-CA2_CES_Kerberos/service.svc/CES

Why the fault happens: CES setup writes its address into msPKI-Enrollment-Servers of the CA's Enrollment Services object; removing the role,
renaming the host or moving the service does not always remove it.
Why the fix works: clients and the policy service read the CES addresses from that attribute; without the stale value nobody is sent to
the dead host.
Safety: the script removes only the one value whose URL equals -Url, and refuses while that URL's host still resolves and accepts
connections on its port (then it is not stale: repair the service instead); it exports all values first.
Undo: write back the exported value (certutil -config "<CA host>\<CA>" -enrollmentServerURL <url> <auth> <priority>, or ADSI), only for a test.
#>
[CmdletBinding()]
param(
    # The CA's name (the Enrollment Services object's name).
    [Parameter(Mandatory = $true)][string]$CAName,
    # The stale CES address exactly as the finding shows it.
    [Parameter(Mandatory = $true)][string]$Url,
    # Folder for the export of the old values (created when needed).
    [string]$BackupFolder = (Join-Path $env:TEMP ('StaleCesUrlFix-{0:yyyyMMdd-HHmmss}' -f (Get-Date))),
    # Time limit in seconds for the reachability check.
    [int]$TimeoutSeconds = 5
)
$ErrorActionPreference = 'Stop'
$cfg = [string]([ADSI]'LDAP://RootDSE').Properties['configurationNamingContext'][0]
$dn = 'CN={0},CN=Enrollment Services,CN=Public Key Services,CN=Services,{1}' -f $CAName, $cfg
if (-not [ADSI]::Exists('LDAP://' + $dn)) { throw ('Result: not fixed - no Enrollment Services object {0}.' -f $CAName) }
$e = [ADSI]('LDAP://' + $dn)
# 1. Precheck (read-only).
$vals = @($e.Properties['msPKI-Enrollment-Servers'] | ForEach-Object { [string]$_ })
$match = @($vals | Where-Object { (($_ -split "`n") | Where-Object { $_ -like 'http*' } | Select-Object -First 1).Trim() -ieq $Url.Trim() })
Write-Output ('Before: {0} publishes {1} CES address(es); matching {2}' -f $CAName, $vals.Count, $match.Count)
if ($match.Count -eq 0) { Write-Output 'Result: nothing to do - the address is not published (any more).'; return }
$u = [Uri]$Url
$alive = $false
try { [void][Net.Dns]::GetHostEntry($u.Host); $t = New-Object Net.Sockets.TcpClient; $a = $t.BeginConnect($u.Host, $u.Port, $null, $null); $alive = $a.AsyncWaitHandle.WaitOne($TimeoutSeconds * 1000) -and $t.Connected; $t.Close() } catch { $alive = $false }
if ($alive) { throw ('Result: not fixed - {0} resolves and accepts connections on port {1}: the address is not stale. Repair the service, or remove the value by hand if it is really retired.' -f $u.Host, $u.Port) }
# 2. Backup.
New-Item -ItemType Directory -Path $BackupFolder -Force | Out-Null
$vals | ForEach-Object { $_ -replace "`n", ' | ' } | Out-File (Join-Path $BackupFolder ('msPKI-Enrollment-Servers-{0}.txt' -f $CAName))
Write-Output ('Backup: {0}' -f (Join-Path $BackupFolder ('msPKI-Enrollment-Servers-{0}.txt' -f $CAName)))
# 3. Change.
foreach ($m in $match) { [void]$e.Properties['msPKI-Enrollment-Servers'].Remove($m) }
$e.CommitChanges()
# 4. Verify.
$e.RefreshCache(@('msPKI-Enrollment-Servers'))
$left = @($e.Properties['msPKI-Enrollment-Servers'] | Where-Object { ([string]$_) -match [regex]::Escape($Url.Trim()) })
Write-Output ('After: {0} publishes {1} CES address(es)' -f $CAName, @($e.Properties['msPKI-Enrollment-Servers']).Count)
if ($left.Count -gt 0) { throw 'Result: not fixed - the value is still there.' }
Write-Output 'Result: fixed - the stale CES address is no longer published.'
'@
        },
        @{
            Id             = 'RP-34'
            Title          = 'HTTPS only with Extended Protection on the enrollment web services (relay protection)'
            ScriptName     = 'Fix-EnrollmentWebEpa.ps1'
            State          = 'UnderRevision'
            StateWhy       = 'AUDIT-6B A6B-08: HTTP must stay unless the user asks to remove it; a site with other content must be refused; the firewall rule must be found by its name. Then the entry is proven again.'
            Repairs        = ''
            Class          = 'Repair'
            AppliesTo      = @(@{ Category = 'CES'; StatusCode = 'CONFIG_RISK'; Topic = 'ESC8' }, @{ Category = 'CEP'; StatusCode = 'CONFIG_RISK'; Topic = 'ESC8' })
            WhyItHappens   = 'Extended Protection was set to Off or Accept (often while troubleshooting a client), "Require SSL" was cleared, or an HTTP binding was added to the site.'
            WhyTheFixWorks = 'Microsoft''s KB5005413: HTTPS only with "Require SSL", Extended Protection "Required" in IIS and policyEnforcement="Always" in the service''s web.config bind the Windows sign-in to this TLS channel, which a relayed sign-in cannot match; no HTTP binding leaves nothing to relay to.'
            Safety         = 'It refuses when HTTPS does not answer, makes an IIS configuration backup and copies every web.config it changes first; it changes only the CES and CEP applications with Windows sign-in and removes only HTTP bindings (and the HTTP firewall rule) of the one site.'
            RightsNeeded   = 'Local administrator on the CES/CEP server.'
            WhereToRun     = 'On the CES/CEP server named in the finding, in an elevated Windows PowerShell 5.1 window. A working HTTPS binding must exist.'
            HostFrom       = @{ Field = 'Target'; Pattern = '^([A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+)$' }
            Parameters     = @(
                @{ Default = '''Default Web Site'''; Name = 'SiteName'; Description = 'The IIS web site that hosts CES and CEP.'; Required = $false },
                @{ Default = '([Net.Dns]::GetHostEntry([string]$env:COMPUTERNAME).HostName)'; Name = 'HostName'; Description = 'The name in the CES/CEP addresses that the TLS certificate covers (used for the local HTTPS check).'; FillFrom = @{ Field = 'Target'; Pattern = '^([A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+)$' }; Required = $false },
                @{ Default = ''; Name = 'KeepHttpBinding'; Description = 'Switch: keep HTTP bindings of the site (only when another application on the site needs plain HTTP).'; Required = $false },
                @{ Default = '(Join-Path $env:TEMP (''EnrollWebEpaFix-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Name = 'BackupFolder'; Description = 'Folder for copies of the web.config files and the state before the change (created when needed).'; Required = $false },
                @{ Default = '15'; Name = 'TimeoutSeconds'; Description = 'Time limit in seconds for each local test request.'; Required = $false }
            )
            HowToVerify    = 'The script ends with "Result: fixed" only when no application offers Windows sign-in over HTTP and Extended Protection is Required; a second run says "Result: nothing to do". Then run the health check: the "served over HTTP, not HTTPS, as well" Warning is gone.'
            HowToUndo      = 'Restore the IIS backup it printed and copy the saved web.config files back (only for a test).'
            RiskLevel      = 'Medium: clients that reach the services over plain HTTP or without Extended Protection support (very old clients) stop working; current Windows clients are not affected.'
            RestartImpact  = 'None: IIS applies the settings to new requests at once (the web.config change recycles that application in about 1 second).'
            ProvenOn       = '2026-12-02 (BUILD-3)'
            Proof          = @{ Injected = '2026-12-02'; Detected = '2026-12-02'; Undone = '2026-12-02'; Session = 'BUILD-3'; Fixed = '2026-12-02'; Verified = '2026-12-02'; UndoHow = 'Extended Protection, Require SSL and the HTTP binding undone again (the same action as the inject), then the script again' }
            Script         = @'
<#
Fix: a certificate enrollment web service (CES/CEP) with Windows sign-in is reachable over plain HTTP and/or without Extended Protection
for Authentication, so a captured Windows sign-in can be relayed to it and used to enrol a certificate as the victim (the ESC8 pattern,
KB5005413) (playbook RP-34).
Run ON THE CES/CEP SERVER in an elevated Windows PowerShell 5.1 window, as a local administrator. A working HTTPS binding must exist.
Example: .\Fix-EnrollmentWebEpa.ps1

Why the fault happens: Extended Protection was set to Off or Accept (often while troubleshooting a client), "Require SSL" was cleared, or an
HTTP binding was added to the site.
Why the fix works: Microsoft's KB5005413: HTTPS only with "Require SSL", Extended Protection "Required" in IIS and policyEnforcement="Always"
in the service's web.config bind the Windows sign-in to this TLS channel, which a relayed sign-in cannot match; no HTTP binding leaves
nothing to relay to.
Safety: the script refuses when HTTPS does not answer, makes an IIS configuration backup and copies every web.config it changes first;
it changes only the applications of CES and CEP with Windows sign-in, and removes only HTTP bindings of the one site.
Undo: restore the IIS backup it printed and copy the saved web.config files back (only for a test).
#>
[CmdletBinding()]
param(
    # The IIS web site that hosts CES and CEP.
    [string]$SiteName = 'Default Web Site',
    # The name in the CES/CEP addresses that the TLS certificate covers (used for the local HTTPS check).
    [string]$HostName = ([Net.Dns]::GetHostEntry([string]$env:COMPUTERNAME).HostName),
    # Keep HTTP bindings of the site (only when another application on the site needs plain HTTP; the CES/CEP applications still require SSL).
    [switch]$KeepHttpBinding,
    # Folder for copies of the web.config files and the state before the change (created when needed).
    [string]$BackupFolder = (Join-Path $env:TEMP ('EnrollWebEpaFix-{0:yyyyMMdd-HHmmss}' -f (Get-Date))),
    # Time limit in seconds for each local test request.
    [int]$TimeoutSeconds = 15
)
$ErrorActionPreference = 'Stop'
Import-Module WebAdministration
$appcmd = Join-Path $env:windir 'System32\inetsrv\appcmd.exe'
function Get-UrlStatus([string]$Url) {
    $r = [Net.HttpWebRequest]::Create($Url); $r.Proxy = $null; $r.UseDefaultCredentials = $false; $r.Timeout = $TimeoutSeconds * 1000; $r.AllowAutoRedirect = $false
    try { $resp = $r.GetResponse(); $c = [int]$resp.StatusCode; $resp.Close(); return $c }
    catch [Net.WebException] { if ($_.Exception.Response) { return [int]$_.Exception.Response.StatusCode } return -1 }
}
# 1. Precheck (read-only).
$apps = @(Get-WebApplication -Site $SiteName | Where-Object { $_.path -match '_(CES|CEP)_Kerberos$' })
if ($apps.Count -eq 0) { throw ('Result: not fixed - no CES or CEP application with Windows sign-in (*_Kerberos) on site {0}.' -f $SiteName) }
$state = @(); $wrong = 0
foreach ($a in $apps) {
    $loc = $SiteName + $a.path
    $ep = (Get-WebConfigurationProperty -PSPath IIS:\ -Location $loc -Filter system.webServer/security/authentication/windowsAuthentication -Name extendedProtection.tokenChecking).ToString()
    $sv = Get-WebConfigurationProperty -PSPath IIS:\ -Location $loc -Filter system.webServer/security/access -Name sslFlags
    $ssl = $(if ($sv -is [string]) { $sv } elseif ($null -ne $sv -and $null -ne $sv.PSObject.Properties['Value']) { [string]$sv.Value } else { [string]$sv })
    if (-not $ssl) { $ssl = 'None' }
    $x = [xml](Get-Content (Join-Path $a.PhysicalPath 'web.config') -Raw)
    $pe = @($x.SelectNodes('//extendedProtectionPolicy') | ForEach-Object { $_.policyEnforcement })
    $state += ('{0}: EPA {1}; sslFlags {2}; web.config policyEnforcement {3}' -f $a.path, $ep, $ssl, ($pe -join ','))
    if ($ep -ne 'Require' -or $ssl -notmatch 'Ssl' -or @($pe | Where-Object { $_ -ne 'Always' }).Count -gt 0 -or $pe.Count -eq 0) { $wrong++ }
}
$http = @(Get-WebBinding -Name $SiteName -Protocol http)
$state | ForEach-Object { Write-Output ('Before: {0}' -f $_) }
Write-Output ('Before: HTTP bindings on {0}: {1}' -f $SiteName, $(if ($http.Count) { ($http | ForEach-Object { $_.bindingInformation }) -join ', ' } else { 'none' }))
if ($wrong -eq 0 -and ($http.Count -eq 0 -or $KeepHttpBinding)) { Write-Output 'Result: nothing to do - HTTPS only, Require SSL and Extended Protection Required on every Windows sign-in application.'; return }
$probe = 'https://{0}{1}/service.svc' -f $HostName, $apps[0].path
$code = Get-UrlStatus $probe
if ($code -lt 0) { throw ('Result: not fixed - HTTPS does not answer at {0}: repair HTTPS first (the TLS binding), or this change would leave no way in.' -f $probe) }
# 2. Backup.
New-Item -ItemType Directory -Path $BackupFolder -Force | Out-Null
$bk = 'EnrollWebEpaFix-{0:yyyyMMdd-HHmmss}' -f (Get-Date)
& $appcmd add backup $bk | Out-Null
if ($LASTEXITCODE -ne 0) { throw 'Result: not fixed - the IIS configuration backup failed; nothing was changed.' }
foreach ($a in $apps) { Copy-Item (Join-Path $a.PhysicalPath 'web.config') (Join-Path $BackupFolder (($a.path.Trim('/')) + '.web.config')) }
$state | Out-File (Join-Path $BackupFolder 'state-before.txt')
Write-Output ('Backup: IIS configuration backup {0}; web.config copies in {1}' -f $bk, $BackupFolder)
# 3. Change.
foreach ($a in $apps) {
    $loc = $SiteName + $a.path
    & $appcmd set config $loc -section:system.webServer/security/access /sslFlags:'Ssl, Ssl128' /commit:apphost | Out-Null
    & $appcmd set config $loc -section:system.webServer/security/authentication/windowsAuthentication /extendedProtection.tokenChecking:Require /commit:apphost | Out-Null
    $f = Join-Path $a.PhysicalPath 'web.config'
    $x = [xml](Get-Content $f -Raw)
    foreach ($t in @($x.SelectNodes("//binding[security/transport/@clientCredentialType='Windows']/security/transport"))) {
        $n = $t.SelectSingleNode('extendedProtectionPolicy')
        if ($null -eq $n) { $n = $x.CreateElement('extendedProtectionPolicy'); [void]$t.AppendChild($n) }
        $n.SetAttribute('policyEnforcement', 'Always')
    }
    $x.Save($f)
    Write-Output ('{0}: Require SSL, Extended Protection Required, web.config Always' -f $a.path)
}
if (-not $KeepHttpBinding) {
    foreach ($b in $http) { Remove-WebBinding -Name $SiteName -Protocol http -BindingInformation $b.bindingInformation; Write-Output ('Removed HTTP binding {0}' -f $b.bindingInformation) }
    $fw = Get-NetFirewallRule -DisplayName 'World Wide Web Services (HTTP Traffic-In)' -ErrorAction SilentlyContinue
    if ($fw -and @($fw | Where-Object { $_.Enabled -eq 'True' }).Count -gt 0) { $fw | Disable-NetFirewallRule; Write-Output 'Windows Firewall: "World Wide Web Services (HTTP Traffic-In)" turned off' }
}
Start-Sleep -Seconds 3
# 4. Verify.
$bad = 0
foreach ($a in $apps) {
    $loc = $SiteName + $a.path
    $ep = (Get-WebConfigurationProperty -PSPath IIS:\ -Location $loc -Filter system.webServer/security/authentication/windowsAuthentication -Name extendedProtection.tokenChecking).ToString()
    $hs = Get-UrlStatus ('http://{0}{1}/service.svc' -f $HostName, $a.path)
    $ss = Get-UrlStatus ('https://{0}{1}/service.svc' -f $HostName, $a.path)
    Write-Output ('After: {0}: EPA {1}; HTTP -> {2}; HTTPS -> {3}' -f $a.path, $ep, $hs, $ss)
    if ($ep -ne 'Require' -or $hs -eq 401 -or $ss -lt 0) { $bad++ }
}
if ($bad -gt 0) { throw 'Result: not fixed - an application still offers Windows sign-in over HTTP or lacks Extended Protection.' }
Write-Output 'Result: fixed - Windows sign-in to the enrollment web services is HTTPS only with Extended Protection.'
'@
        },
        @{
            Id             = 'RP-35'
            Title          = 'Publish a template on its CA again'
            ScriptName     = 'Publish-TemplateOnCa.ps1'
            State          = 'UnderRevision'
            StateWhy       = 'AUDIT-6B A6B-15: the risk level is too low, and the script does not look at the risk findings of the template it publishes. Then the entry is proven again.'
            Repairs        = ''
            Class          = 'Repair'
            AppliesTo      = @(@{ Topic = 'LOCAL_CERT_TEMPLATE_UNPUBLISHED' })
            WhyItHappens   = 'The template was removed from the CA''s "Certificate Templates" list during a clean-up or a migration, or by mistake, while certificates from it were still in use.'
            WhyTheFixWorks = 'A CA issues and renews only templates on its list, which it reads from the certificateTemplates attribute of its Enrollment Services object; putting the name back lets clients renew and enrol again once the CA has reloaded its list.'
            Safety         = 'It refuses a template name that has no template object and a CA that has no Enrollment Services object, adds only that one name and records the list before the change.'
            RightsNeeded   = 'Enterprise Admin (or an account allowed to write the CA''s Enrollment Services object in the Configuration partition).'
            WhereToRun     = 'On a domain-joined management computer, in Windows PowerShell 5.1, as that account.'
            Parameters     = @(
                @{ Default = ''; Name = 'CAName'; Description = 'The CA that should issue the template (its Enrollment Services object''s name); the finding names the template, not the CA.'; Required = $true },
                @{ Default = ''; Name = 'TemplateName'; Description = 'The template''s name (cn), from the finding.'; FillFrom = @{ Field = 'Message'; Pattern = 'its template (\S+) is published by no' }; Required = $true },
                @{ Default = '(Join-Path $env:TEMP (''PublishTemplateFix-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Name = 'BackupFolder'; Description = 'Folder for the record of the list before the change (created when needed).'; Required = $false }
            )
            HowToVerify    = 'The script ends with "Result: fixed" only when the name is on the list; a second run says "Result: nothing to do". Then run the health check: "cannot be renewed: its template ... is published by no Enterprise CA" is gone.'
            HowToUndo      = 'Remove the name again (Certification Authority console > Certificate Templates > Delete), only for a test.'
            RiskLevel      = 'Low: it publishes a template that already exists, with its own permissions; check first that it was not unpublished on purpose (a superseded template).'
            RestartImpact  = 'None: the CA picks the change up within minutes; a restart of Certificate Services (about 2 seconds) applies it at once.'
            ProvenOn       = '2026-12-02 (BUILD-3)'
            Proof          = @{ Injected = '2026-12-02'; Detected = '2026-12-02'; Undone = '2026-12-02'; Session = 'BUILD-3'; Fixed = '2026-12-02'; Verified = '2026-12-02'; UndoHow = 'the name removed again (the same action as the inject), then the script again; it refused a name without a template object' }
            Script         = @'
<#
Fix: a certificate template that certificates in use come from is published by no Enterprise CA (it was taken off the CA's list), so those
certificates cannot be renewed and new requests for it fail (playbook RP-35).
Run on a domain-joined management computer in Windows PowerShell 5.1, as an Enterprise Admin (or an account allowed to write the CA's
Enrollment Services object in the Configuration partition).
Example: .\Publish-TemplateOnCa.ps1 -CAName Example-Sub-CA2 -TemplateName Example-CrossForestAuth

Why the fault happens: the template was removed from the CA's "Certificate Templates" list during a clean-up or a migration, or by
mistake, while certificates from it were still in use.
Why the fix works: a CA issues (and renews) only templates on its list, which it reads from the certificateTemplates attribute of its
Enrollment Services object in Active Directory; putting the name back lets clients renew and enrol again once the CA has reloaded its
template list (within minutes, or at once after a restart of Certificate Services).
Safety: the script refuses a template name that has no template object in Active Directory and a CA that has no Enrollment Services
object, changes only that one attribute by adding one name, and records the list before the change.
Undo: remove the name again (Certification Authority console > Certificate Templates > Delete), only for a test.
#>
[CmdletBinding()]
param(
    # The CA's name (the Enrollment Services object's name).
    [Parameter(Mandatory = $true)][string]$CAName,
    # The template's name (cn), as the finding shows it.
    [Parameter(Mandatory = $true)][string]$TemplateName,
    # Folder for the record of the list before the change (created when needed).
    [string]$BackupFolder = (Join-Path $env:TEMP ('PublishTemplateFix-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))
)
$ErrorActionPreference = 'Stop'
$cfg = [string]([ADSI]'LDAP://RootDSE').Properties['configurationNamingContext'][0]
$pks = 'CN=Public Key Services,CN=Services,{0}' -f $cfg
$esDn = 'CN={0},CN=Enrollment Services,{1}' -f $CAName, $pks
$tDn = 'CN={0},CN=Certificate Templates,{1}' -f $TemplateName, $pks
# 1. Precheck (read-only).
if (-not [ADSI]::Exists('LDAP://' + $esDn)) { throw ('Result: not fixed - no Enrollment Services object {0}.' -f $CAName) }
if (-not [ADSI]::Exists('LDAP://' + $tDn)) { throw ('Result: not fixed - no certificate template object {0} in Active Directory: check the name (the template''s cn, not its display name).' -f $TemplateName) }
$e = [ADSI]('LDAP://' + $esDn)
$list = @($e.Properties['certificateTemplates'] | ForEach-Object { [string]$_ })
Write-Output ('Before: {0} publishes {1} template(s): {2}' -f $CAName, $list.Count, ($list -join ', '))
if (@($list | Where-Object { $_ -ieq $TemplateName }).Count -gt 0) { Write-Output ('Result: nothing to do - {0} already publishes {1}.' -f $CAName, $TemplateName); return }
# 2. Backup.
New-Item -ItemType Directory -Path $BackupFolder -Force | Out-Null
$list | Out-File (Join-Path $BackupFolder ('certificateTemplates-{0}.txt' -f $CAName))
Write-Output ('Backup: {0}' -f (Join-Path $BackupFolder ('certificateTemplates-{0}.txt' -f $CAName)))
# 3. Change.
[void]$e.Properties['certificateTemplates'].Add($TemplateName); $e.CommitChanges()
# 4. Verify.
$e.RefreshCache(@('certificateTemplates'))
$now = @($e.Properties['certificateTemplates'] | ForEach-Object { [string]$_ })
Write-Output ('After: {0} publishes {1} template(s)' -f $CAName, $now.Count)
if (@($now | Where-Object { $_ -ieq $TemplateName }).Count -ne 1) { throw 'Result: not fixed - the name is not on the list.' }
Write-Output ('Result: fixed - {0} publishes {1} again. The CA picks the change up within minutes (a restart of Certificate Services applies it at once); then renew or enrol.' -f $CAName, $TemplateName)
'@
        },
        @{
            Id             = 'RP-36'
            Title          = 'Let the CA accept key-based renewals (renew on behalf of another subject)'
            ScriptName     = 'Fix-CaRenewOnBehalfFlag.ps1'
            State          = 'UnderRevision'
            StateWhy       = 'AUDIT-6B A6B-11: the precheck must refuse, or ask, when Certificate Services is not running, and the entry must say so. Then the entry is proven again.'
            Repairs        = ''
            Class          = 'Repair'
            AppliesTo      = @(@{ Topic = 'CA_KBR_FLAG_MISSING' })
            WhyItHappens   = 'The flag was never set when key-based renewal was built, or it was lost when the policy module settings were reset, the CA was restored from an older configuration, or edit flags were cleaned up.'
            WhyTheFixWorks = 'In key-based renewal mode CES submits each renewal in the name of the client whose existing key signed it; the CA''s default policy module accepts such requests only with EDITF_ENABLERENEWONBEHALFOF (Microsoft''s key-based renewal guide).'
            Safety         = 'It changes only this one flag, exports the policy module registry key first, refuses on a computer that is not a CA, and restarts Certificate Services.'
            RightsNeeded   = 'Local administrator (CA administrator) on the CA host.'
            WhereToRun     = 'On the CA host named in the finding, in an elevated Windows PowerShell 5.1 window. Afterwards run RP-28 -Recycle on the CES server.'
            HostFrom       = @{ Field = 'Endpoint'; Pattern = '^([A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+)$' }
            Parameters     = @(
                @{ Default = '(Join-Path $env:TEMP (''CaKbrFlagFix-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Name = 'BackupFolder'; Description = 'Folder for the export of the policy module registry key (created when needed).'; Required = $false },
                @{ Default = '60'; Name = 'TimeoutSeconds'; Description = 'Time limit in seconds for the CA to answer after the restart.'; Required = $false }
            )
            HowToVerify    = 'The script ends with "Result: fixed" only when the flag is set and the CA answers after its restart; a second run says "Result: nothing to do". Then RP-28 -Recycle on the CES server, and a key-based renewal is issued; the health check''s Warning is gone (administrator run).'
            HowToUndo      = 'certutil -setreg policy\EditFlags -EDITF_ENABLERENEWONBEHALFOF and a restart of Certificate Services, or import the exported key (only for a test).'
            RiskLevel      = 'Medium: the CA restarts, and it then accepts renewals signed by a client''s existing key for templates that allow key-based renewal (which is what the published CES is for).'
            RestartImpact  = 'Restarts Certificate Services: about 2 seconds in the lab; a request or CRL signing in that moment fails and is retried.'
            ProvenOn       = '2026-12-02 (BUILD-3)'
            Proof          = @{ Injected = '2026-12-02'; Detected = '2026-12-02'; Undone = '2026-12-02'; Session = 'BUILD-3'; Fixed = '2026-12-02'; Verified = '2026-12-02'; UndoHow = 'the flag removed again and the CA restarted (the same action as the inject), then this script and RP-28 -Recycle; a key-based renewal failed before and was issued after' }
            Script         = @'
<#
Fix: a CES is published for key-based renewal, but its CA does not accept renewals on behalf of another subject (policy module flag
EDITF_ENABLERENEWONBEHALFOF), so every key-based renewal fails (playbook RP-36).
Run ON THE CA HOST in an elevated Windows PowerShell 5.1 window, as a local administrator (CA administrator).
Example: .\Fix-CaRenewOnBehalfFlag.ps1

Why the fault happens: the flag was never set when key-based renewal was built, or it was lost when the policy module settings were reset,
the CA was restored from an older configuration, or edit flags were cleaned up.
Why the fix works: in key-based renewal mode CES submits each renewal in the name of the client whose existing key signed it; the CA's
default policy module accepts such requests only with this flag (Microsoft's key-based renewal guide).
Safety: the script changes only this one flag, exports the policy module registry key first, and restarts Certificate Services (a few
seconds without issuance); it refuses on a computer that is not a CA.
Undo: certutil -setreg policy\EditFlags -EDITF_ENABLERENEWONBEHALFOF and a restart of Certificate Services, or import the exported key.
#>
[CmdletBinding()]
param(
    # Folder for the export of the policy module registry key (created when needed).
    [string]$BackupFolder = (Join-Path $env:TEMP ('CaKbrFlagFix-{0:yyyyMMdd-HHmmss}' -f (Get-Date))),
    # Time limit in seconds for the CA to answer after the restart.
    [int]$TimeoutSeconds = 60
)
$ErrorActionPreference = 'Stop'
$flag = 0x04000000
# 1. Precheck (read-only).
$cfgKey = 'HKLM:\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration'
if (-not (Test-Path $cfgKey) -or -not (Get-Service CertSvc -ErrorAction SilentlyContinue)) { throw 'Result: not fixed - this computer is not a CA host (no Certificate Services configuration).' }
$ca = (Get-ItemProperty $cfgKey).Active
$pm = (Get-ItemProperty ('{0}\{1}\PolicyModules' -f $cfgKey, $ca)).Active
$polKey = '{0}\{1}\PolicyModules\{2}' -f $cfgKey, $ca, $pm
$ef = [int64](Get-ItemProperty $polKey).EditFlags
Write-Output ('Before: CA {0}, policy module {1}, EditFlags 0x{2:X}; EDITF_ENABLERENEWONBEHALFOF set: {3}' -f $ca, $pm, $ef, (($ef -band $flag) -ne 0))
if (($ef -band $flag) -ne 0) { Write-Output 'Result: nothing to do - the CA accepts renewals on behalf of another subject.'; return }
# 2. Backup.
New-Item -ItemType Directory -Path $BackupFolder -Force | Out-Null
$reg = Join-Path $BackupFolder 'policy-module.reg'
& reg.exe export ($polKey -replace '^HKLM:', 'HKLM') $reg /y | Out-Null
if (-not (Test-Path $reg)) { throw 'Result: not fixed - the registry export failed; nothing was changed.' }
Write-Output ('Backup: {0}' -f $reg)
# 3. Change (certutil writes the value the CA reads), then restart the CA so it reads its policy again.
& certutil.exe -setreg policy\EditFlags +EDITF_ENABLERENEWONBEHALFOF | Out-Null
Restart-Service CertSvc
$sw = [Diagnostics.Stopwatch]::StartNew(); $ok = $false
while (-not $ok -and $sw.Elapsed.TotalSeconds -lt $TimeoutSeconds) { Start-Sleep -Seconds 1; & certutil.exe -ping | Out-Null; $ok = ($LASTEXITCODE -eq 0) }
# 4. Verify.
$ef2 = [int64](Get-ItemProperty $polKey).EditFlags
Write-Output ('After: EditFlags 0x{0:X}; EDITF_ENABLERENEWONBEHALFOF set: {1}; the CA answers: {2}' -f $ef2, (($ef2 -band $flag) -ne 0), $ok)
if (($ef2 -band $flag) -eq 0 -or -not $ok) { throw 'Result: not fixed - the flag is not set or the CA does not answer after the restart.' }
Write-Output 'Result: fixed - the CA accepts key-based renewals again. On the CES server run Fix-EnrollmentWebPools.ps1 -Recycle (a renewal-only CES keeps what it read from the CA at its start), then renew.'
'@
        }
    )
}
