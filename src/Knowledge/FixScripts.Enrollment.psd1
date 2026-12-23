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
            WhyTheFixWorks = 'Starting the site and the pools lets IIS load the CEP and CES applications again; giving the pools the account''s current password (-PoolCredential) lets them sign in. A disabled or locked-out identity is refused: enabling it is a directory change, made by hand (see the finding about the account).'
            Safety         = 'It only starts what is stopped (and, with -PoolCredential, stores the given password for pools that already run as that account), writes its backup (a copy of the IIS configuration) first and refuses when the identity is disabled or locked out. The site and each pool, when still starting or stopping, get 60 seconds to settle; otherwise nothing is changed. Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.'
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
                @{ Default = '(Join-Path $env:ProgramData (''MSPKI-HealthCheck\Backups\RP-28-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Name = 'BackupPath'; Description = 'Folder for the copy of the IIS configuration and the record of the state before the change (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).'; Required = $false },
                @{ Default = '20'; Name = 'TimeoutSeconds'; Description = 'Time limit in seconds for each local test request.'; Required = $false }
            )
            HowToVerify    = 'The script ends with "Result: fixed" only after every CES and CEP address of the site answers without a server error (400, 401 or 403 are the normal answers to an unsigned request); a second run says "Result: nothing to do". Then run the health check: the HTTP 503 Fails (or "does not accept connections on TCP 443") of the CES addresses and the CEP Warning are gone.'
            HowToUndo      = 'Stop-WebAppPool -Name <pool> or Stop-Website -Name <site> (only for a test). After -PoolCredential the old identity settings are in the copy of applicationHost.config in the backup folder; copying that file back puts back all of IIS''s configuration (a last resort).'
            RiskLevel      = 'Low: it starts what is stopped; with -PoolCredential or -Recycle it restarts the pools (a few seconds).'
            RestartImpact  = 'None: what it starts was not running. With -PoolCredential or -Recycle it restarts both pools: about 5 seconds in the lab; a request in that moment gets HTTP 503 and is retried by the client.'
            ProvenOn       = '2026-12-09'
            Proof          = @{ Session = 'FIX-13'; Injected = '2026-12-09'; Detected = '2026-12-09'; Fixed = '2026-12-09'; Verified = '2026-12-09'; Undone = '2026-12-09'; UndoHow = 'Stop-WebAppPool (the HowToUndo, the same action as the inject), then the script again (exit 0); a second run said nothing to do (exit 0); backup only in its folder under %ProgramData% (a copy of applicationHost.config and the state before) for Administrators and SYSTEM only; nothing new in IIS''s own backup store after any run'; Commit = '977d5364bd499714b0c26b5571d9ed2e29de4c03'; ProvenHash = 'b332882f1fc5eb80579f813c58832b9820baeb0c42fdcffd147b96a8cf002261'; TextHash = '486259c745b2fdf69570408b9aa49279aa27487a4551b8673f398f9496294f94' }
            Script         = @'
<#
Fix: the application pool of the certificate enrollment web services (WSEnrollmentServer for CES, WSEnrollmentPolicyServer for CEP) or
the web site that hosts them is stopped, or a pool cannot start because its identity's password is out of step, so their addresses
answer HTTP 503 or nothing and clients cannot get policies or certificates (fix script RP-28).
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
account. It changes no other setting, writes its backup first, and refuses when the identity is disabled or locked out.
The site and each pool, when still starting or stopping, are given 60 seconds to settle; if one does not, nothing is changed. After a
start or restart the script waits up to 60 seconds for each to be Started.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the state before the change is in
the backup folder the script printed).
Backup: %ProgramData%\MSPKI-HealthCheck\Backups\RP-28-<time> (or -BackupPath), with access for Administrators and SYSTEM only: a copy of
the IIS configuration (applicationHost.config, which holds each pool's identity) and the state before the change;
nothing is written to IIS's own backup store.
Undo: Stop-WebAppPool -Name <pool> or Stop-Website -Name <site> (only for a test). After -PoolCredential the old identity settings are in
the copy of applicationHost.config in the backup folder; copying that file back puts back all of IIS's configuration (a last resort).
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
    # Folder for the copy of the IIS configuration and the record of the state before the change (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-28-{0:yyyyMMdd-HHmmss}' -f (Get-Date))),
    # Time limit in seconds for each local test request.
    [int]$TimeoutSeconds = 20
)
$ErrorActionPreference = 'Stop'
# Every outcome prints one "Result:" line and ends the script with its exit code; an unexpected error is reported the same way.
$changed = $false
function Exit-Result([int]$Code, [string]$Text) { Write-Output $Text; exit $Code }
trap {
    if ($changed) { Write-Output ('Result: stopped partway - an unexpected error after the change began: {0} The state before the change is in {1}.' -f $_.Exception.Message, $BackupPath); exit 2 }
    Write-Output ('Result: not fixed - an unexpected error: {0} Nothing was changed.' -f $_.Exception.Message); exit 1
}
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
function Get-IisState([string]$Kind, [string]$Name) {
    try { if ($Kind -eq 'pool') { return [string](Get-WebAppPoolState -Name $Name).Value }; return [string](Get-WebsiteState -Name $Name).Value }
    catch { return 'Unknown' }
}
# Reads the state every 2 seconds, for up to 60 seconds, until it is one of the wanted ones; returns the last state read.
function Wait-IisState([string]$Kind, [string]$Name, [string[]]$Wanted) {
    $now = Get-IisState $Kind $Name
    for ($i = 0; $i -lt 30 -and $Wanted -notcontains $now; $i++) { Start-Sleep -Seconds 2; $now = Get-IisState $Kind $Name }
    return $now
}
function Format-Answer([int]$Code) { if ($Code -lt 0) { return 'no answer' }; return ('HTTP {0}' -f $Code) }
# 1. Precheck (read-only).
if (-not (Test-Path ('IIS:\Sites\{0}' -f $SiteName))) { Exit-Result 1 ('Result: not fixed - no web site {0} on this server: run the script on the CES/CEP server, or give -SiteName. Nothing was changed.' -f $SiteName) }
$pools = @($PoolName | Where-Object { Test-Path ('IIS:\AppPools\{0}' -f $_) })
if ($pools.Count -eq 0) { Exit-Result 1 ('Result: not fixed - none of the pools {0} exists on this server: run the script on the CES/CEP server, or give -PoolName. Nothing was changed.' -f ($PoolName -join ', ')) }
$apps = @(Get-WebApplication -Site $SiteName | Where-Object { $pools -contains $_.applicationPool })
$urls = @($apps | ForEach-Object { $kind = $(if ($_.applicationPool -eq 'WSEnrollmentPolicyServer') { 'CEP' } else { 'CES' }); 'https://{0}{1}/service.svc/{2}' -f $HostName, $_.path, $kind })
$settled = @('Started', 'Stopped')
$site = Wait-IisState 'site' $SiteName $settled
if ($settled -notcontains $site) { Exit-Result 1 ('Result: not fixed - the web site {0} was still not Started or Stopped after 60 seconds (state: {1}), so nothing was changed: wait a minute and run the script again.' -f $SiteName, $site) }
$state = @{}
foreach ($p in $pools) {
    $state[$p] = Wait-IisState 'pool' $p $settled
    if ($settled -notcontains $state[$p]) { Exit-Result 1 ('Result: not fixed - the application pool {0} was still not Started or Stopped after 60 seconds (state: {1}), so nothing was changed: wait a minute and run the script again.' -f $p, $state[$p]) }
}
$codes = @{}; foreach ($u in $urls) { $codes[$u] = Get-UrlStatus $u }
Write-Output ('Before: site {0} {1}; {2}' -f $SiteName, $site, (($pools | ForEach-Object { '{0} {1}' -f $_, $state[$_] }) -join '; '))
foreach ($u in $urls) { Write-Output ('  {0} -> {1}' -f $u, (Format-Answer $codes[$u])) }
$bad = @($urls | Where-Object { $codes[$_] -lt 0 -or $codes[$_] -ge 500 })
if ($site -eq 'Started' -and @($pools | Where-Object { $state[$_] -ne 'Started' }).Count -eq 0 -and $bad.Count -eq 0 -and -not $PoolCredential -and -not $PurgeKerberosTickets -and -not $Recycle) {
    Exit-Result 0 'Result: nothing to do - the site and the pools run and every address answers (400, 401 or 403 are the normal answers to an unsigned request).'
}
foreach ($p in $pools) {
    $pm = Get-ItemProperty ('IIS:\AppPools\{0}' -f $p) -Name processModel
    if ($pm.identityType -eq 'SpecificUser') {
        $st = Get-AccountState $pm.userName
        Write-Output ('Pool {0} runs as {1}: account {2}' -f $p, $pm.userName, $st)
        if ($st -in @('disabled', 'locked out')) { Exit-Result 1 ('Result: not fixed - the identity {0} of pool {1} is {2}: a domain administrator must enable or unlock it first (Active Directory Users and Computers), then run this script again. Nothing was changed.' -f $pm.userName, $p, $st) }
    }
}
# 2. Backup.
# The backup folder: created with access for Administrators and SYSTEM only; a folder given with -BackupPath that
# already exists is used as it is. Nothing is changed before the backup below is written and checked.
if (-not (Test-Path -LiteralPath $BackupPath)) {
    $acl = New-Object System.Security.AccessControl.DirectorySecurity
    $acl.SetAccessRuleProtection($true, $false)
    foreach ($sid in @('S-1-5-32-544', 'S-1-5-18')) {
        $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), 'FullControl', 'ContainerInherit, ObjectInherit', 'None', 'Allow')))
    }
    [void][System.IO.Directory]::CreateDirectory($BackupPath, $acl)
}
if (-not (Test-Path -LiteralPath $BackupPath -PathType Container)) { Exit-Result 1 ('Result: not fixed - the backup folder {0} could not be created; nothing was changed.' -f $BackupPath) }
Write-Output ('Backup folder: {0}' -f $BackupPath)
Copy-Item -LiteralPath (Join-Path $env:windir 'System32\inetsrv\config\applicationHost.config') -Destination $BackupPath
(@("Site $SiteName=$site") + @($pools | ForEach-Object { '{0}={1}' -f $_, $state[$_] })) | Out-File (Join-Path $BackupPath 'state-before.txt')
if (-not (Test-Path (Join-Path $BackupPath 'applicationHost.config')) -or -not (Test-Path (Join-Path $BackupPath 'state-before.txt'))) { Exit-Result 1 'Result: not fixed - the backup could not be written; nothing was changed.' }
Write-Output ('Backup written to {0}' -f $BackupPath)
# 3. Change. A start or restart that IIS refuses is not shown as an error: the states read below say what happened.
if ($PoolCredential) {
    foreach ($p in $pools) {
        $pm = Get-ItemProperty ('IIS:\AppPools\{0}' -f $p) -Name processModel
        if ($pm.identityType -eq 'SpecificUser' -and $pm.userName -eq $PoolCredential.UserName) {
            $changed = $true
            Set-ItemProperty ('IIS:\AppPools\{0}' -f $p) -Name processModel -Value @{ userName = $PoolCredential.UserName; password = $PoolCredential.GetNetworkCredential().Password; identityType = 3 }
            Write-Output ('Pool {0}: stored the new password of {1}' -f $p, $PoolCredential.UserName)
        }
    }
}
if ($PurgeKerberosTickets) {
    $ids = @($pools | ForEach-Object { (Get-ItemProperty ('IIS:\AppPools\{0}' -f $_) -Name processModel) } | Where-Object { $_.identityType -eq 'SpecificUser' } | ForEach-Object { $_.userName } | Select-Object -Unique)
    foreach ($id in $ids) {
        foreach ($l in @(klist sessions | Where-Object { $_ -match ([regex]::Escape($id) + '\s') })) {
            if ($l -match ' 0:(0x[0-9a-fA-F]+) ') { $changed = $true; $null = klist -li $Matches[1] purge; Write-Output ('Kerberos tickets purged for {0} (logon session {1})' -f $id, $Matches[1]) }
        }
    }
}
if ($site -ne 'Started') { $changed = $true; try { Start-Website -Name $SiteName } catch { Write-Output 'IIS did not accept the start of the web site.' } }
foreach ($p in $pools) {
    if ($state[$p] -eq 'Started') {
        if ($PoolCredential -or $Recycle) { $changed = $true; try { Restart-WebAppPool -Name $p; Write-Output ('Pool {0} recycled' -f $p) } catch { Write-Output ('IIS did not accept the restart of pool {0}.' -f $p) } }
    }
    else { $changed = $true; try { Start-WebAppPool -Name $p } catch { Write-Output ('IIS did not accept the start of pool {0}.' -f $p) } }
}
# 4. Verify: site and pools run, and every address answers without a server error.
$site = Wait-IisState 'site' $SiteName @('Started')
foreach ($p in $pools) { $state[$p] = Wait-IisState 'pool' $p @('Started') }
$down = @($pools | Where-Object { $state[$_] -ne 'Started' } | ForEach-Object { '{0} {1}' -f $_, $state[$_] })
Write-Output ('After: site {0}; {1}' -f $site, (($pools | ForEach-Object { '{0} {1}' -f $_, $state[$_] }) -join '; '))
$undoText = $(if ($changed) { ' The state before the change is in {0}.' -f $BackupPath } else { ' Nothing was changed.' })
if ($site -ne 'Started' -or $down.Count -gt 0) {
    Exit-Result $(if ($changed) { 2 } else { 1 }) ('Result: {0} - after waiting 60 seconds the web site is {1} and not every pool is Started ({2}): look at the System log (source WAS: 5021 identity invalid, 5059 pool disabled) and the pool identity.{3}' -f $(if ($changed) { 'stopped partway' } else { 'not fixed' }), $site, $(if ($down.Count -gt 0) { $down -join '; ' } else { 'pools Started' }), $undoText)
}
Start-Sleep -Seconds 5
$after = @($urls | ForEach-Object { [pscustomobject]@{ Url = $_; Code = (Get-UrlStatus $_) } })
foreach ($a in $after) { Write-Output ('  {0} -> {1}' -f $a.Url, (Format-Answer $a.Code)) }
$still = @($after | Where-Object { $_.Code -lt 0 -or $_.Code -ge 500 })
if ($still.Count -gt 0) {
    Exit-Result $(if ($changed) { 2 } else { 1 }) ('Result: {0} - {1} address(es) still fail although the site and the pools run: look at the System log (source WAS: 5021 identity invalid, 5059 pool disabled) and the pool identity.{2}' -f $(if ($changed) { 'stopped partway' } else { 'not fixed' }), $still.Count, $undoText)
}
Exit-Result 0 'Result: fixed - the enrollment web services answer again.'
'@
        },
        @{
            Id             = 'RP-29'
            Title          = 'Register the Kerberos service name (SPN) of the enrollment web services on their account'
            ScriptName     = 'Fix-EnrollmentWebSpn.ps1'
            State          = 'UnderRevision'
            StateWhy       = 'Not offered yet: the script was rebuilt so that it accepts only the account that the CES and CEP application pools run as. It was proven in a lab and waits for an independent check.'
            Repairs        = 'ces-spn-missing'
            Class          = 'Repair'
            AppliesTo      = @(@{ Topic = 'CES_SPN_MISSING' })
            WhyItHappens   = 'The SPN was never registered on the account that runs the application pools, was removed by a clean-up, or was registered again on another account without removing it from the first.'
            WhyTheFixWorks = 'Clients ask a domain controller for a ticket to HTTP/<host name in the address>; with exactly one owner, the one whose key the application pools use, the ticket can be issued and read.'
            Safety         = 'It reads on the CES server, over Windows PowerShell remoting, only the identity of the application pools that serve the CES and CEP applications (never their password) and refuses unless every one of them runs as the account given (compared by SID): a pool that runs as the computer, another account, or an identity it cannot read stops it before any change. It searches the whole forest first (global catalog) and refuses when the service account does not exist or another account already holds the name (a duplicate or a computer name is for a person to resolve). It exports the account''s SPN list before the change and adds only this one name. Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.'
            RightsNeeded   = 'Domain administrator (or an account allowed to write servicePrincipalName on the accounts involved), and administrator on the CES server for the read of the application pool identity.'
            WhereToRun     = 'On a domain-joined management computer that can reach the CES server over Windows PowerShell remoting (WinRM), in Windows PowerShell 5.1, as that account.'
            Parameters     = @(
                @{ Default = ''; Name = 'HostName'; Description = 'The host name in the CES/CEP addresses (the alias clients use), from the finding.'; FillFrom = @{ Field = 'Target'; Pattern = '^([A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+)$' }; Required = $true },
                @{ Default = ''; Name = 'ServiceAccount'; Description = 'The sAMAccountName of the account that runs the CES and CEP application pools (IIS Manager > Application Pools > Identity on the CES server).'; Required = $true },
                @{ Default = ''; Name = 'CesServer'; Description = 'The computer name of the CES server (the server whose IIS runs the CES and CEP applications), for example ces01.corp.example.test. The script reads there which account the application pools run as.'; Required = $true },
                @{ Default = '(Join-Path $env:ProgramData (''MSPKI-HealthCheck\Backups\RP-29-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Name = 'BackupPath'; Description = 'Folder for the export of the SPN lists before the change (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).'; Required = $false }
            )
            HowToVerify    = 'The script ends with "Result: fixed" only when the global catalog shows exactly one owner, the service account; a second run says "Result: nothing to do". Then run the health check: "No account in Active Directory holds the service name" is gone and the CES service-account finding passes.'
            HowToUndo      = 'Run the line the script printed after "Undo:": it removes the name it added from the service account.'
            RiskLevel      = 'Low: it adds one service name to the account that runs the service, and only when no account in the forest holds it; it never removes a name.'
            RestartImpact  = 'None: clients pick up the change with their next Kerberos ticket (klist purge on a test client shows it at once).'
            ProvenOn       = '2026-12-06'
            Proof          = @{ Session = 'FIX-8'; Injected = '2026-12-06'; Detected = '2026-12-06'; Fixed = '2026-12-06'; Verified = '2026-12-06'; Undone = '2026-12-06'; UndoHow = 'the printed undo line run, the fault back, then the script again; a second run said nothing to do; refused: an existing account the application pools do not run as, and a server without CES; nothing changed by a refusal; backup folder under %ProgramData% for Administrators and SYSTEM only'; History = 'Repaired in FIX-6 for AUDIT-6B A6B-16 (the unproven -RemoveFrom branch is gone: a name held by another account is refused; an undo command is printed; the backup is kept under ProgramData); its cause is confirmed by the run''s forest-wide SPN search. Rebuilt in FIX-8 for VERIFY-1 V1-04: it reads on the CES server the identity the CES and CEP application pools run as and refuses any other account. Waits for verification by another session and an owner decision (docs/FIX-MODE.md 12.5; D33). NIGHT-3 (owner decision F11-2): the script now follows the exit-code convention; that alone does not change the state.' }
            Script         = @'
<#
Fix: the Kerberos service name HTTP/<host> of a certificate enrollment web service (CES/CEP) is missing, or registered on two accounts,
so Kerberos sign-in to its address fails (fix script RP-29).
Run on a domain-joined management computer that can reach the CES server over Windows PowerShell remoting, in Windows PowerShell 5.1,
as a domain administrator (or an account allowed to write servicePrincipalName on both accounts) who is administrator on the CES server.
Example (missing): .\Fix-EnrollmentWebSpn.ps1 -HostName enroll.corp.example.test -ServiceAccount svc-cepces -CesServer ces01.corp.example.test

Why the fault happens: the SPN was never registered on the account that runs the application pools, was removed by a clean-up, or was
registered again on another account (a test account, a new service account) without removing it from the first one.
Why the fix works: clients ask a domain controller for a ticket to HTTP/<host name in the address>; with exactly one owner, the one whose
key the application pools use, the ticket can be issued and read.
Safety: the script reads on the CES server only the identity of the application pools that serve the CES and CEP applications (never a
password) and refuses unless every one of them runs as the account given, compared by SID. It searches the whole forest first (global
catalog) and refuses when the service account does not exist or another account already holds the name (a duplicate or a computer name
is for a person to resolve: it never removes a name). It exports the account's SPN list before the change and adds only this one name.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the state before the change is in the
printed backup folder).
Undo: the script prints the exact command at the end ("Undo: ..."): it removes the name it added.
#>
[CmdletBinding()]
param(
    # The host name in the CES/CEP addresses (the alias clients use), for example enroll.corp.example.test.
    [Parameter(Mandatory = $true)][string]$HostName,
    # The sAMAccountName of the account that runs the CES and CEP application pools.
    [Parameter(Mandatory = $true)][string]$ServiceAccount,
    # The computer name of the CES server, where the script reads which account the application pools run as.
    [Parameter(Mandatory = $true)][string]$CesServer,
    # Folder for the export of the SPN list before the change (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-29-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))
)
$ErrorActionPreference = 'Stop'
# Every outcome prints one "Result:" line (then the undo line, once there is one) and ends the script with its exit code: 0 = fixed or
# nothing to do, 1 = not fixed and nothing was changed, 2 = stopped partway. An unexpected error is reported the same way.
$changed = $false
$undo = ''
function Exit-Result([int]$Code, [string]$Text) { Write-Output $Text; if ($undo) { Write-Output $undo }; exit $Code }
trap {
    if ($changed) { Write-Output ('Result: stopped partway - an unexpected error after the change began: {0} The state before the change is in {1}.' -f $_.Exception.Message, $BackupPath); if ($undo) { Write-Output $undo }; exit 2 }
    Write-Output ('Result: not fixed - an unexpected error: {0} Nothing was changed.' -f $_.Exception.Message); exit 1
}
$spn = 'HTTP/{0}' -f $HostName.ToLowerInvariant()
# Every account in the forest (global catalog) that holds one of the names.
function Find-Owner([string[]]$Names) {
    $gc = New-Object DirectoryServices.DirectoryEntry('GC:')
    $root = $null; foreach ($c in $gc.Children) { $root = $c }
    $f = '(|{0})' -f (($Names | ForEach-Object { '(servicePrincipalName={0})' -f $_ }) -join '')
    $s = New-Object DirectoryServices.DirectorySearcher($root, $f)
    [void]$s.PropertiesToLoad.Add('sAMAccountName'); [void]$s.PropertiesToLoad.Add('distinguishedName')
    @($s.FindAll() | ForEach-Object { [pscustomobject]@{ Sam = [string]$_.Properties['samaccountname'][0]; DN = [string]$_.Properties['distinguishedname'][0] } })
}
function Get-Account([string]$Sam) {
    $s = New-Object DirectoryServices.DirectorySearcher(('(sAMAccountName={0})' -f ($Sam -replace '([\\*()])', '\$1')))
    $r = $s.FindOne(); if ($null -eq $r) { return $null }; return $r.GetDirectoryEntry()
}
# 1. Precheck (read-only).
$svc = Get-Account $ServiceAccount
if ($null -eq $svc) { Exit-Result 1 ('Result: not fixed - no account {0} in this domain: give the account that runs the application pools. Nothing was changed.' -f $ServiceAccount) }
# The account must be the one the CES and CEP application pools run as: Kerberos uses that account's key, so the name
# on any other account would not help. Read on the CES server: the identity type and user name of each pool that serves a CES or CEP
# application, nothing else (no password).
try {
    $poolIds = @(Invoke-Command -ComputerName $CesServer -ErrorAction Stop -ScriptBlock {
            Import-Module WebAdministration -ErrorAction Stop
            $names = @(Get-WebApplication | Where-Object { [string]$_.path -match '_CE[SP]_' } | ForEach-Object { [string]$_.applicationPool } | Select-Object -Unique)
            foreach ($n in $names) {
                $pm = Get-ItemProperty ('IIS:\AppPools\{0}' -f $n) -Name processModel
                [pscustomobject]@{ Pool = $n; IdentityType = [string]$pm.identityType; UserName = [string]$pm.userName }
            }
        })
}
catch { Exit-Result 1 ('Result: not fixed - the identity of the application pools on {0} could not be read ({1}): run the script where it reaches that server as an administrator, or check the pools by hand. Nothing was changed.' -f $CesServer, $_.Exception.Message) }
if ($poolIds.Count -eq 0) { Exit-Result 1 ('Result: not fixed - {0} has no CES or CEP application in IIS: give the CES server. Nothing was changed.' -f $CesServer) }
$asComputer = @($poolIds | Where-Object { $_.IdentityType -ne 'SpecificUser' })
if ($asComputer.Count -gt 0) { Exit-Result 1 ('Result: not fixed - the application pool(s) {0} on {1} run as the computer ({2}): Kerberos then uses the computer account of {1}, and the name belongs on it, not on {3}. Nothing was changed.' -f (($asComputer | ForEach-Object { $_.Pool }) -join ', '), $CesServer, (($asComputer | ForEach-Object { $_.IdentityType } | Select-Object -Unique) -join ', '), $ServiceAccount) }
$svcSid = New-Object System.Security.Principal.SecurityIdentifier(([byte[]]$svc.Properties['objectSid'][0]), 0)
foreach ($p in $poolIds) {
    try { $poolSid = (New-Object System.Security.Principal.NTAccount($p.UserName)).Translate([System.Security.Principal.SecurityIdentifier]) }
    catch { Exit-Result 1 ('Result: not fixed - the account {0} of the application pool {1} could not be found: check the pool identity. Nothing was changed.' -f $p.UserName, $p.Pool) }
    if ($poolSid.Value -ne $svcSid.Value) { Exit-Result 1 ('Result: not fixed - the application pool {0} on {1} runs as {2}, not {3}: give the account the pools run as. Nothing was changed.' -f $p.Pool, $CesServer, $p.UserName, $ServiceAccount) }
}
Write-Output ('Pools: {0} on {1} run as {2} (the account given)' -f (($poolIds | ForEach-Object { $_.Pool }) -join ', '), $CesServer, $ServiceAccount)
$owners = @(Find-Owner @($spn, ('HOST/{0}' -f $HostName.ToLowerInvariant())))
Write-Output ('Before: {0} (or HOST/{1}) is held by: {2}' -f $spn, $HostName, $(if ($owners.Count) { ($owners | ForEach-Object { $_.Sam }) -join ', ' } else { 'nobody' }))
$others = @($owners | Where-Object { $_.Sam -ne $ServiceAccount })
# A name held by another account is a duplicate or a computer name: which account really runs the service is for a person to decide.
if ($others.Count -gt 0) { Exit-Result 1 ('Result: not fixed - the name is already held by {0}: find out which account really runs the service and resolve it by hand; this script never removes a name. Nothing was changed.' -f (($others | ForEach-Object { $_.Sam }) -join ', ')) }
if (@($owners | Where-Object { $_.Sam -eq $ServiceAccount }).Count -gt 0) { Exit-Result 0 ('Result: nothing to do - {0} belongs to {1} only.' -f $spn, $ServiceAccount) }
# 2. Backup.
# The backup folder: created with access for Administrators and SYSTEM only; a folder given with -BackupPath that
# already exists is used as it is. Nothing is changed before the backup below is written and checked.
if (-not (Test-Path -LiteralPath $BackupPath)) {
    $acl = New-Object System.Security.AccessControl.DirectorySecurity
    $acl.SetAccessRuleProtection($true, $false)
    foreach ($sid in @('S-1-5-32-544', 'S-1-5-18')) {
        $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), 'FullControl', 'ContainerInherit, ObjectInherit', 'None', 'Allow')))
    }
    [void][System.IO.Directory]::CreateDirectory($BackupPath, $acl)
}
if (-not (Test-Path -LiteralPath $BackupPath -PathType Container)) { Exit-Result 1 ('Result: not fixed - the backup folder {0} could not be created; nothing was changed.' -f $BackupPath) }
Write-Output ('Backup folder: {0}' -f $BackupPath)
@($svc.Properties['servicePrincipalName']) | Out-File (Join-Path $BackupPath ('spn-{0}.txt' -f $ServiceAccount))
if (-not (Test-Path (Join-Path $BackupPath ('spn-{0}.txt' -f $ServiceAccount)))) { Exit-Result 1 'Result: not fixed - the backup could not be written. Nothing was changed.' }
Write-Output ('Backup: the SPN list of {0} in {1}' -f $ServiceAccount, $BackupPath)
$dn = [string]$svc.Properties['distinguishedName'][0]
$undo = "Undo: `$e = [adsi]'LDAP://{0}'; [void]`$e.Properties['servicePrincipalName'].Remove('{1}'); `$e.CommitChanges()" -f ($dn -replace "'", "''"), $spn
# 3. Change: add the one name to the service account.
$changed = $true
$svc.Properties['servicePrincipalName'].Add($spn) | Out-Null; $svc.CommitChanges()
Write-Output ('Added {0} to {1}' -f $spn, $ServiceAccount)
# 4. Verify (the global catalog may take a few seconds to show the change).
$ok = $false
for ($i = 0; $i -lt 12 -and -not $ok; $i++) { Start-Sleep -Seconds 5; $now = @(Find-Owner @($spn)); $ok = ($now.Count -eq 1 -and $now[0].Sam -eq $ServiceAccount) }
Write-Output ('After: {0} is held by: {1}' -f $spn, ((@(Find-Owner @($spn)) | ForEach-Object { $_.Sam }) -join ', '))
if (-not $ok) { Exit-Result 2 ('Result: stopped partway - the global catalog does not show exactly one owner yet: wait for replication and run the script again. The state before the change is in {0}.' -f $BackupPath) }
Exit-Result 0 ('Result: fixed - {0} belongs to {1} only. Clients pick up the change with their next ticket (klist purge on a test client to see it at once).' -f $spn, $ServiceAccount)
'@
        },
        @{
            Id             = 'RP-30'
            Title          = 'Let the enrollment web service act for clients at its CA (constrained delegation)'
            ScriptName     = 'Fix-EnrollmentWebDelegation.ps1'
            State          = 'UnderRevision'
            StateWhy       = 'Not offered: the health check cannot confirm the cause this script repairs: it infers the service account from its service principal name and cannot read which account runs the application pools. The script itself was proven in a lab and waits for an independent check.'
            Repairs        = 'ces-delegation-missing'
            Class          = 'Repair'
            AppliesTo      = @(@{ Topic = 'CES_DELEGATION_MISSING' })
            WhyItHappens   = 'The delegation was never set, was removed by a review of delegation rights, or still names an old CA host.'
            WhyTheFixWorks = 'CES passes each request to the CA as the client; Kerberos constrained delegation to the CA host''s HOST and rpcss services lets it do that (Microsoft''s CES guide). "Use any authentication protocol" (-AnyProtocol) is needed for client-certificate or user-name endpoints.'
            Safety         = 'It adds only the four entries HOST/rpcss of the CA host (short and full name), keeps every other entry, refuses an account trusted for unconstrained delegation and exports the old values first. Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.'
            RightsNeeded   = 'Domain administrator (setting delegation needs the right to enable accounts to be trusted for delegation).'
            WhereToRun     = 'On a domain-joined management computer, in Windows PowerShell 5.1, as that account. Afterwards run RP-28 with -PurgeKerberosTickets on the CES server.'
            Parameters     = @(
                @{ Default = ''; Name = 'ServiceAccount'; Description = 'The sAMAccountName of the account that runs the CES application pool, from the finding.'; FillFrom = @{ Field = 'Message'; Pattern = '^The account (\S+) that runs the CES' }; Required = $true },
                @{ Default = ''; Name = 'CAHostName'; Description = 'The DNS name of the CA host that the CES fronts, from the finding.'; FillFrom = @{ Field = 'Message'; Pattern = 'rpcss of ([A-Za-z0-9.-]+) \(' }; Required = $true },
                @{ Default = ''; Name = 'AnyProtocol'; Description = 'Switch: set "use any authentication protocol" (protocol transition), needed for client-certificate or user-name endpoints.'; Required = $false },
                @{ Default = '(Join-Path $env:ProgramData (''MSPKI-HealthCheck\Backups\RP-30-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Name = 'BackupPath'; Description = 'Folder for the export of the old values (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).'; Required = $false }
            )
            HowToVerify    = 'The script ends with "Result: fixed" only when the four entries (and, with -AnyProtocol, protocol transition) are set; a second run says "Result: nothing to do". Then run RP-28 -PurgeKerberosTickets on the CES server and enrol a test certificate through the CES; the health check''s delegation Warning is gone.'
            HowToUndo      = 'Run the line the script printed after "Undo:": it writes back the delegation list and userAccountControl as they were.'
            RiskLevel      = 'High: with -AnyProtocol (protocol transition) whoever controls the service account can get a ticket to the CA host as any user, without that user''s sign-in; without the switch it lets the account act for users who signed in with Kerberos. Treat the account and the CES server like the CA: whoever controls one of them can get certificates in the name of other users.'
            RestartImpact  = 'None: nothing restarts; the pool identity keeps Kerberos tickets issued before the change for up to 10 hours unless they are purged (RP-28 -PurgeKerberosTickets, about 9 seconds in the lab).'
            ProvenOn       = '2026-12-05'
            Proof          = @{ Session = 'FIX-6'; Injected = '2026-12-05'; Detected = '2026-12-05'; Fixed = '2026-12-05'; Verified = '2026-12-05'; Undone = '2026-12-05'; UndoHow = 'the delegation list and protocol transition cleared; the printed undo line run, the fault back and detected again, then the script again; a second run said nothing to do; refused: an account that does not exist and a host that no Enrollment Services object names (nothing changed); not offered by the product (cause not confirmable), so the catalog text was run'; History = 'Repaired in FIX-6 for AUDIT-6B A6B-15 (the risk names protocol transition as High; an undo command is printed; the backup is kept under ProgramData) and re-proven in the lab in FIX-6 (it also refuses a host that is not a CA host). Not offerable while its cause cannot be confirmed (docs/ROADMAP.md, engine gaps: the run infers the account from the SPN, it cannot read which account runs the pools). Waits for verification by another session and an owner decision (docs/FIX-MODE.md 12.5). NIGHT-3 (owner decision F11-2): the script now follows the exit-code convention; that alone does not change the state.' }
            Script         = @'
<#
Fix: the account that runs a certificate enrollment web service (CES) may not act for clients at the CA it fronts (no constrained
delegation to HOST and rpcss of the CA host), so every new enrolment through the CES fails at the CA (fix script RP-30).
Run on a domain-joined management computer in Windows PowerShell 5.1, as a domain administrator (setting delegation needs the
"Enable computer and user accounts to be trusted for delegation" right, which domain administrators have).
Example: .\Fix-EnrollmentWebDelegation.ps1 -ServiceAccount svc-cepces -CAHostName sub-ca02.corp.example.test -AnyProtocol

Why the fault happens: the delegation was never set, removed by a review of delegation rights, or still names an old CA host.
Why the fix works: CES passes each request to the CA as the client; Kerberos constrained delegation to the CA host's HOST and rpcss services
is what lets it do that (Microsoft's CES guide). "Use any authentication protocol" (-AnyProtocol) is needed when a client-certificate (or
user-name) endpoint is published; "Kerberos only" is enough for Windows sign-in only.
Safety: the script adds only the four entries HOST/<CA host>, HOST/<short name>, rpcss/<CA host>, rpcss/<short name> and keeps every other
entry; it refuses for an account trusted for unconstrained delegation (a decision, not a repair) and exports the old values first.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the state before the change is in the
printed backup folder).
Undo: the script prints the exact command at the end ("Undo: ..."): it writes back the delegation list and userAccountControl as they were.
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
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-30-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))
)
$ErrorActionPreference = 'Stop'
# Every outcome prints one "Result:" line (then the undo line, once there is one) and ends the script with its exit code: 0 = fixed or
# nothing to do, 1 = not fixed and nothing was changed, 2 = stopped partway. An unexpected error is reported the same way.
$changed = $false
$undo = ''
function Exit-Result([int]$Code, [string]$Text) { Write-Output $Text; if ($undo) { Write-Output $undo }; exit $Code }
trap {
    if ($changed) { Write-Output ('Result: stopped partway - an unexpected error after the change began: {0} The state before the change is in {1}.' -f $_.Exception.Message, $BackupPath); if ($undo) { Write-Output $undo }; exit 2 }
    Write-Output ('Result: not fixed - an unexpected error: {0} Nothing was changed.' -f $_.Exception.Message); exit 1
}
$s = New-Object DirectoryServices.DirectorySearcher(('(sAMAccountName={0})' -f ([string]$ServiceAccount).Replace('\', '\5c').Replace('*', '\2a').Replace('(', '\28').Replace(')', '\29').Replace([string][char]0, '\00')))
$r = $s.FindOne(); if ($null -eq $r) { Exit-Result 1 ('Result: not fixed - no account {0} in this domain. Nothing was changed.' -f $ServiceAccount) }
$e = $r.GetDirectoryEntry()
$fq = $CAHostName.ToLowerInvariant(); $short = ($fq -split '\.')[0].ToUpperInvariant()
try { [void][Net.Dns]::GetHostEntry($fq) } catch { Exit-Result 1 ('Result: not fixed - {0} does not resolve: give the DNS name of the CA host. Nothing was changed.' -f $CAHostName) }
# The CA host must be one AD names for an Enterprise CA (its Enrollment Services object), never any computer.
$cfgNc = [string]([adsi]'LDAP://RootDSE').Properties['configurationNamingContext'][0]
$esS = New-Object DirectoryServices.DirectorySearcher([adsi]('LDAP://CN=Enrollment Services,CN=Public Key Services,CN=Services,' + $cfgNc), ('(dNSHostName={0})' -f ([string]$fq).Replace('\', '\5c').Replace('*', '\2a').Replace('(', '\28').Replace(')', '\29').Replace([string][char]0, '\00')))
if ($null -eq $esS.FindOne()) { Exit-Result 1 ('Result: not fixed - {0} is not the host of an Enterprise CA of this forest (no Enrollment Services object names it): give the CA host. Nothing was changed.' -f $CAHostName) }
$want = @(('HOST/{0}' -f $short), ('HOST/{0}' -f $fq), ('rpcss/{0}' -f $short), ('rpcss/{0}' -f $fq))
# 1. Precheck (read-only).
$uac = [int]$e.Properties['userAccountControl'].Value
$have = @($e.Properties['msDS-AllowedToDelegateTo'] | ForEach-Object { [string]$_ })
Write-Output ('Before: {0} delegates to: {1}; any protocol: {2}' -f $ServiceAccount, $(if ($have.Count) { $have -join ', ' } else { 'nothing' }), (($uac -band 0x1000000) -ne 0))
if (($uac -band 0x80000) -ne 0) { Exit-Result 1 'Result: not fixed - the account is trusted for unconstrained delegation: changing the kind of delegation is a decision (see the guided steps), not this repair. Nothing was changed.' }
$missing = @($want | Where-Object { $w = $_; @($have | Where-Object { $_ -ieq $w }).Count -eq 0 })
$needT = $AnyProtocol -and (($uac -band 0x1000000) -eq 0)
if ($missing.Count -eq 0 -and -not $needT) { Exit-Result 0 'Result: nothing to do - the delegation to HOST and rpcss of the CA host is set.' }
# 2. Backup.
# The backup folder: created with access for Administrators and SYSTEM only; a folder given with -BackupPath that
# already exists is used as it is. Nothing is changed before the backup below is written and checked.
if (-not (Test-Path -LiteralPath $BackupPath)) {
    $acl = New-Object System.Security.AccessControl.DirectorySecurity
    $acl.SetAccessRuleProtection($true, $false)
    foreach ($sid in @('S-1-5-32-544', 'S-1-5-18')) {
        $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), 'FullControl', 'ContainerInherit, ObjectInherit', 'None', 'Allow')))
    }
    [void][System.IO.Directory]::CreateDirectory($BackupPath, $acl)
}
if (-not (Test-Path -LiteralPath $BackupPath -PathType Container)) { Exit-Result 1 ('Result: not fixed - the backup folder {0} could not be created; nothing was changed.' -f $BackupPath) }
Write-Output ('Backup folder: {0}' -f $BackupPath)
@(('userAccountControl={0}' -f $uac)) + @($have | ForEach-Object { 'msDS-AllowedToDelegateTo=' + $_ }) | Out-File (Join-Path $BackupPath ('delegation-{0}.txt' -f $ServiceAccount))
Write-Output ('Backup: {0}' -f (Join-Path $BackupPath ('delegation-{0}.txt' -f $ServiceAccount)))
$dn = ([string]$e.Properties['distinguishedName'][0]) -replace "'", "''"
$undo = "Undo: `$a = [adsi]'LDAP://{0}'; `$a.Properties['msDS-AllowedToDelegateTo'].Clear(); {1}`$a.Properties['userAccountControl'].Value = {2}; `$a.CommitChanges()" -f $dn, (($have | ForEach-Object { "[void]`$a.Properties['msDS-AllowedToDelegateTo'].Add('{0}'); " -f $_ }) -join ''), $uac
# 3. Change.
$changed = $true
foreach ($m in $missing) { [void]$e.Properties['msDS-AllowedToDelegateTo'].Add($m) }
if ($needT) { $e.Properties['userAccountControl'].Value = ($uac -bor 0x1000000) }
$e.CommitChanges()
# 4. Verify.
$e.RefreshCache(@('msDS-AllowedToDelegateTo', 'userAccountControl'))
$now = @($e.Properties['msDS-AllowedToDelegateTo'] | ForEach-Object { [string]$_ })
$uac2 = [int]$e.Properties['userAccountControl'].Value
Write-Output ('After: {0} delegates to: {1}; any protocol: {2}' -f $ServiceAccount, ($now -join ', '), (($uac2 -band 0x1000000) -ne 0))
if (@($want | Where-Object { $w = $_; @($now | Where-Object { $_ -ieq $w }).Count -eq 0 }).Count -gt 0) { Exit-Result 2 ('Result: stopped partway - the entries are not all there. The state before the change is in {0}.' -f $BackupPath) }
if ($AnyProtocol -and (($uac2 -band 0x1000000) -eq 0)) { Exit-Result 2 ('Result: stopped partway - "use any authentication protocol" is not set. The state before the change is in {0}.' -f $BackupPath) }
Exit-Result 0 'Result: fixed - the account may act for clients at the CA. On the CES server run Fix-EnrollmentWebPools.ps1 -PurgeKerberosTickets (the pool identity keeps tickets issued before this change for up to 10 hours), then test an enrolment.'
'@
        },
        @{
            Id             = 'RP-31'
            Title          = 'Enable or unlock the account of the enrollment web services'
            ScriptName     = 'Enable-EnrollmentWebServiceAccount.ps1'
            State          = 'UnderRevision'
            StateWhy       = 'Not offered: the health check cannot confirm the cause this script repairs: it infers the service account from its service principal name and cannot read which account runs the application pools. The script itself was proven in a lab and waits for an independent check.'
            Repairs        = 'ces-account-disabled'
            Class          = 'Repair'
            AppliesTo      = @(@{ Topic = 'CES_ACCOUNT_DISABLED' })
            WhyItHappens   = 'The account was disabled on purpose or by a clean-up of accounts that "never sign in", or it was locked out by repeated attempts with an old password (often a pool whose stored password is out of step).'
            WhyTheFixWorks = 'An enabled, unlocked account can sign in again, so IIS can start the pools under it and domain controllers issue Kerberos tickets for its service names again.'
            Safety         = 'It only clears the "disabled" flag and the lockout of this one account, refuses an account that holds no HTTP/ service name, records the old state first and does not change the password. Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.'
            RightsNeeded   = 'Domain administrator (or an account allowed to enable and unlock that account).'
            WhereToRun     = 'On a domain-joined management computer, in Windows PowerShell 5.1, as that account. Afterwards run RP-28 on the CES server.'
            Parameters     = @(
                @{ Default = ''; Name = 'ServiceAccount'; Description = 'The sAMAccountName of the account that runs the CES and CEP application pools, from the finding.'; FillFrom = @{ Field = 'Message'; Pattern = '^The account (\S+) that holds' }; Required = $true },
                @{ Default = '(Join-Path $env:ProgramData (''MSPKI-HealthCheck\Backups\RP-31-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Name = 'BackupPath'; Description = 'Folder for the record of the state before the change (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).'; Required = $false }
            )
            HowToVerify    = 'The script ends with "Result: fixed" only when the account is enabled and not locked out; a second run says "Result: nothing to do". Then RP-28 on the CES server starts the pools, and the health check''s account Fail and HTTP 503 Fails are gone.'
            HowToUndo      = 'Run the line the script printed after "Undo:": it writes back userAccountControl as it was (disabled again). A cleared lockout is not put back.'
            RiskLevel      = 'Medium: it re-enables an account that may have been disabled on purpose (a retired or a compromised service account): ask its owner first. It does not change the password.'
            RestartImpact  = 'None: nothing restarts; the pools start afterwards with RP-28 (about 9 seconds in the lab).'
            ProvenOn       = '2026-12-05'
            Proof          = @{ Session = 'FIX-6'; Injected = '2026-12-05'; Detected = '2026-12-05'; Fixed = '2026-12-05'; Verified = '2026-12-05'; Undone = '2026-12-05'; UndoHow = 'the account disabled; the printed undo line run, the fault back and detected again, then the script again; a second run said nothing to do; refused an account that holds no HTTP/ name (nothing changed); not offered by the product (cause not confirmable), so the catalog text was run'; History = 'Repaired in FIX-6 for AUDIT-6B A6B-15 (the risk is Medium: the account may have been disabled on purpose; an undo command is printed; the backup is kept under ProgramData) and re-proven in the lab in FIX-6. Not offerable while its cause cannot be confirmed (docs/ROADMAP.md, engine gaps: the run infers the account from the SPN, it cannot read which account runs the pools). Waits for verification by another session and an owner decision (docs/FIX-MODE.md 12.5). NIGHT-3 (owner decision F11-2): the script now follows the exit-code convention; that alone does not change the state.' }
            Script         = @'
<#
Fix: the account that runs the certificate enrollment web services (CES/CEP) is disabled or locked out, so their application pools
cannot start and the addresses answer HTTP 503 (fix script RP-31).
Run on a domain-joined management computer in Windows PowerShell 5.1, as a domain administrator (or an account allowed to enable and
unlock that account). Afterwards run the pool repair on the CES/CEP server (Fix-EnrollmentWebPools.ps1, fix script RP-28).
Example: .\Enable-EnrollmentWebServiceAccount.ps1 -ServiceAccount svc-cepces

Why the fault happens: the account was disabled on purpose or by a clean-up of accounts that "never sign in" (a service account signs in
only as an application pool), or it was locked out by repeated attempts with an old password (very often a pool whose stored password
is out of step after a password change: fix the stored password with RP-28 -PoolCredential first, or it locks out again).
Why the fix works: an enabled, unlocked account can sign in again, so IIS can start the pools under it and domain controllers issue
Kerberos tickets for its service names again.
Safety: the script only clears the "disabled" flag and the lockout of this one account, refuses an account that does not hold an HTTP/
service name (so it is not used on an arbitrary account by mistake) and records the old state first. It does not change the password.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the state before the change is in the
printed backup folder).
Undo: the script prints the exact command at the end ("Undo: ..."): it writes back userAccountControl as it was. A cleared lockout is not put back.
#>
[CmdletBinding()]
param(
    # The sAMAccountName of the account that runs the CES and CEP application pools.
    [Parameter(Mandatory = $true)][string]$ServiceAccount,
    # Folder for the record of the state before the change (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-31-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))
)
$ErrorActionPreference = 'Stop'
# Every outcome prints one "Result:" line (then the undo line, once there is one) and ends the script with its exit code: 0 = fixed or
# nothing to do, 1 = not fixed and nothing was changed, 2 = stopped partway. An unexpected error is reported the same way.
$changed = $false
$undo = ''
function Exit-Result([int]$Code, [string]$Text) { Write-Output $Text; if ($undo) { Write-Output $undo }; exit $Code }
trap {
    if ($changed) { Write-Output ('Result: stopped partway - an unexpected error after the change began: {0} The state before the change is in {1}.' -f $_.Exception.Message, $BackupPath); if ($undo) { Write-Output $undo }; exit 2 }
    Write-Output ('Result: not fixed - an unexpected error: {0} Nothing was changed.' -f $_.Exception.Message); exit 1
}
# The name goes into an LDAP filter: escaped as RFC 4515 says, so a name with * ( ) or \ cannot widen the search.
$q = ([string]$ServiceAccount).Replace('\', '\5c').Replace('*', '\2a').Replace('(', '\28').Replace(')', '\29').Replace([string][char]0, '\00')
$s = New-Object DirectoryServices.DirectorySearcher(('(sAMAccountName={0})' -f $q))
$r = $s.FindOne(); if ($null -eq $r) { Exit-Result 1 ('Result: not fixed - no account {0} in this domain. Nothing was changed.' -f $ServiceAccount) }
$e = $r.GetDirectoryEntry()
# 1. Precheck (read-only).
$e.RefreshCache(@('msDS-User-Account-Control-Computed', 'lockoutTime'))
$uac = [int]$e.Properties['userAccountControl'].Value
$locked = (([int]$e.Properties['msDS-User-Account-Control-Computed'].Value -band 0x10) -ne 0)
$disabled = (($uac -band 2) -ne 0)
$http = @($e.Properties['servicePrincipalName'] | Where-Object { [string]$_ -like 'HTTP/*' })
Write-Output ('Before: {0} disabled={1} lockedOut={2}; HTTP names: {3}' -f $ServiceAccount, $disabled, $locked, $(if ($http.Count) { $http -join ', ' } else { 'none' }))
if ($http.Count -eq 0) { Exit-Result 1 ('Result: not fixed - {0} holds no HTTP/ service name, so it is not the account of an enrollment web service: check the name. Nothing was changed.' -f $ServiceAccount) }
if (-not $disabled -and -not $locked) { Exit-Result 0 'Result: nothing to do - the account is enabled and not locked out (if the pools still fail, run Fix-EnrollmentWebPools.ps1 on the server).' }
# 2. Backup.
# The backup folder: created with access for Administrators and SYSTEM only; a folder given with -BackupPath that
# already exists is used as it is. Nothing is changed before the backup below is written and checked.
if (-not (Test-Path -LiteralPath $BackupPath)) {
    $acl = New-Object System.Security.AccessControl.DirectorySecurity
    $acl.SetAccessRuleProtection($true, $false)
    foreach ($sid in @('S-1-5-32-544', 'S-1-5-18')) {
        $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), 'FullControl', 'ContainerInherit, ObjectInherit', 'None', 'Allow')))
    }
    [void][System.IO.Directory]::CreateDirectory($BackupPath, $acl)
}
if (-not (Test-Path -LiteralPath $BackupPath -PathType Container)) { Exit-Result 1 ('Result: not fixed - the backup folder {0} could not be created; nothing was changed.' -f $BackupPath) }
Write-Output ('Backup folder: {0}' -f $BackupPath)
('userAccountControl={0}; lockedOut={1}' -f $uac, $locked) | Out-File (Join-Path $BackupPath ('account-{0}.txt' -f $ServiceAccount))
Write-Output ('Backup: {0}' -f (Join-Path $BackupPath ('account-{0}.txt' -f $ServiceAccount)))
$undo = "Undo: `$a = [adsi]'LDAP://{0}'; `$a.Properties['userAccountControl'].Value = {1}; `$a.CommitChanges()" -f (([string]$e.Properties['distinguishedName'][0]) -replace "'", "''"), $uac
# 3. Change.
$changed = $true
if ($disabled) { $e.Properties['userAccountControl'].Value = ($uac -band (-bnot 2)) }
if ($locked) { $e.Properties['lockoutTime'].Value = 0 }
$e.CommitChanges()
# 4. Verify.
$e.RefreshCache(@('userAccountControl', 'msDS-User-Account-Control-Computed'))
$d2 = (([int]$e.Properties['userAccountControl'].Value -band 2) -ne 0); $l2 = (([int]$e.Properties['msDS-User-Account-Control-Computed'].Value -band 0x10) -ne 0)
Write-Output ('After: {0} disabled={1} lockedOut={2}' -f $ServiceAccount, $d2, $l2)
if ($d2 -or $l2) { Exit-Result 2 ('Result: stopped partway - the account is still disabled or locked out. The state before the change is in {0}.' -f $BackupPath) }
Exit-Result 0 'Result: fixed - the account can sign in again. Now start the pools on the CES/CEP server (Fix-EnrollmentWebPools.ps1).'
'@
        },
        @{
            Id             = 'RP-32'
            Title          = 'Bind a valid TLS certificate for every name to the enrollment web services'
            ScriptName     = 'Fix-EnrollmentWebTlsBinding.ps1'
            State          = 'UnderRevision'
            StateWhy       = 'Not offered: the health check does not confirm the cause this script repairs. The script itself was proven in a lab and waits for an independent check.'
            Repairs        = 'enrollment-web-tls-certificate-wrong'
            Class          = 'Repair'
            AppliesTo      = @(@{ StatusCode = 'TLS_NAME_MISMATCH'; Category = 'CES' }, @{ StatusCode = 'TLS_HANDSHAKE_FAIL'; Category = 'CES' })
            WhyItHappens   = 'The certificate was deleted or renewed and the binding still names the old thumbprint (the server keeps serving it from memory until a restart), or a certificate for another name (often the server''s own name only, not the alias in the addresses) was bound.'
            WhyTheFixWorks = 'IIS hands every client the certificate the binding names; binding a valid certificate that covers every name clients use, with its private key, lets the handshake and the name check succeed.'
            Safety         = 'It only chooses a certificate that is valid now, allows Server Authentication, chains to a trusted root without a revoked certificate and covers every name given; it refuses when none does, and records the old thumbprint and a copy of the IIS configuration first. The key is proven by the binding and a handshake with every name: when either fails, the old binding is put back at once. Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.'
            RightsNeeded   = 'Local administrator on the CES/CEP server.'
            WhereToRun     = 'On the CES/CEP server named in the finding, in an elevated Windows PowerShell 5.1 window. A valid certificate for the names must already be in the computer''s Personal store.'
            HostFrom       = @{ Field = 'Target'; Pattern = '^([A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+)$' }
            Parameters     = @(
                @{ Default = ''; Name = 'HostName'; Description = 'Every DNS name clients use for the CES/CEP addresses (the alias from the finding first; add the server''s own name, separated by commas).'; FillFrom = @{ Field = 'Target'; Pattern = '^([A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+)$' }; Required = $true },
                @{ Default = '''Default Web Site'''; Name = 'SiteName'; Description = 'The IIS web site that hosts CES and CEP.'; Required = $false },
                @{ Default = '443'; Name = 'Port'; Description = 'The HTTPS port of the site.'; Required = $false },
                @{ Default = ''''''; Name = 'BindingInformation'; Description = 'Only when the site has several https bindings on that port: the one to repair, as IIS writes it (address:port:host name).'; Required = $false },
                @{ Default = '(Join-Path $env:ProgramData (''MSPKI-HealthCheck\Backups\RP-32-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Name = 'BackupPath'; Description = 'Folder for the copy of the IIS configuration and the record of the old binding (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).'; Required = $false }
            )
            HowToVerify    = 'The script ends with "Result: fixed" only after a handshake with every name gets the new certificate and passes the name and chain checks; a second run says "Result: nothing to do". Then run the health check: the TLS Warnings of the CES addresses (and "closes every TLS handshake") are gone.'
            HowToUndo      = 'Run the line the script printed after "Undo:": it binds the old certificate again (or removes the binding when there was none). The script itself puts the old binding back when its change or check fails.'
            RiskLevel      = 'Low: it only rebinds HTTPS to a certificate that passes the same checks clients make.'
            RestartImpact  = 'None: the new binding is used for the next connection (within 2 seconds in the lab).'
            ProvenOn       = '2026-12-09'
            Proof          = @{ Session = 'FIX-13'; Injected = '2026-12-09'; Detected = '2026-12-09'; Fixed = '2026-12-09'; Verified = '2026-12-09'; Undone = '2026-12-09'; UndoHow = 'a certificate naming only the server (no Server Authentication purpose) bound; refused a name that no certificate covers (exit 1, nothing changed); the printed undo line run as printed (FIX-13 corrected it: it had lost $_ and could not bind the old certificate again), the fault back, then the script again (exit 0); a second run said nothing to do (exit 0); backup only in its folder under %ProgramData% (a copy of applicationHost.config and the old binding) for Administrators and SYSTEM only; nothing new in IIS''s own backup store after any run; not offered by the product (cause not confirmable), so the catalog text was run'; History = 'Repaired in FIX-6 for AUDIT-6B A6B-12 (the certificate''s names are read as DER and its chain with Test-Certificate, the same in every display language; the key is proven by the binding and a handshake; any failure of the change or the check puts the old binding back; an undo command is printed; the backup is kept under ProgramData). Not offerable while its cause is not confirmed by the run (docs/ROADMAP.md, engine gaps). Re-proven in the lab in FIX-6. Waits for verification by another session and an owner decision (docs/FIX-MODE.md 12.5). FIX-13 (owner decision D56): it backs up only to its D32 folder (nothing in IIS''s own backup store), and its printed undo line keeps $_ (before, the line lost it and could not bind the old certificate again); re-proven in the lab in FIX-13. NIGHT-3 (owner decision F11-2): the script now follows the exit-code convention; that alone does not change the state.' }
            Script         = @'
<#
Fix: the HTTPS binding of the certificate enrollment web services (CES/CEP) uses a certificate that no longer exists in the computer's
store, or one that does not name the host name clients use, so the TLS handshake fails or clients reject the name (fix script RP-32).
Run ON THE CES/CEP SERVER in an elevated Windows PowerShell 5.1 window, as a local administrator. A valid certificate for the names must
already be in the computer's Personal store (request one from the web server template first if there is none).
Example: .\Fix-EnrollmentWebTlsBinding.ps1 -HostName enroll.corp.example.test,cepces01.corp.example.test

Why the fault happens: the certificate was deleted or renewed and the binding still names the old thumbprint, or a certificate for another
name (often the server's own name only, not the alias in the addresses) was bound.
Why the fix works: IIS hands every client the certificate the binding names; binding a valid certificate that covers every name clients
use (and has its private key) lets the handshake and the name check succeed.
Safety: the script only chooses a certificate that is valid now, has its private key, allows Server Authentication, chains to a trusted
root and covers every name given; it refuses when none does, and records the old thumbprint and a copy of the IIS configuration first.
Backup: %ProgramData%\MSPKI-HealthCheck\Backups\RP-32-<time> (or -BackupPath), with access for Administrators and SYSTEM only: a copy of
the IIS configuration (applicationHost.config) and the old thumbprint; nothing is written to IIS's own backup store.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the state before the change is in the
printed backup folder).
Undo: the script prints the exact command at the end ("Undo: ..."): it binds the old certificate again (or removes the binding when there
was none).
#>
[CmdletBinding()]
param(
    # Every DNS name clients use for the CES/CEP addresses (the alias first), for example enroll.corp.example.test.
    [Parameter(Mandatory = $true)][string[]]$HostName,
    # The IIS web site that hosts CES and CEP.
    [string]$SiteName = 'Default Web Site',
    # The HTTPS port of the site.
    [int]$Port = 443,
    # Only when the site has several https bindings on that port: the one to repair, as IIS writes it (address:port:host name), for example *:443:enroll.corp.example.test.
    [string]$BindingInformation = '',
    # Folder for the copy of the IIS configuration and the record of the old binding (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-32-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))
)
$ErrorActionPreference = 'Stop'
# Every outcome prints one "Result:" line (then the undo line, once there is one) and ends the script with its exit code: 0 = fixed or
# nothing to do, 1 = not fixed and nothing was changed, 2 = stopped partway. An unexpected error is reported the same way.
$changed = $false
$undo = ''
function Exit-Result([int]$Code, [string]$Text) { Write-Output $Text; if ($undo) { Write-Output $undo }; exit $Code }
trap {
    if ($changed) { Write-Output ('Result: stopped partway - an unexpected error after the change began: {0} The state before the change is in {1}.' -f $_.Exception.Message, $BackupPath); if ($undo) { Write-Output $undo }; exit 2 }
    Write-Output ('Result: not fixed - an unexpected error: {0} Nothing was changed.' -f $_.Exception.Message); exit 1
}
Import-Module WebAdministration
$appcmd = Join-Path $env:windir 'System32\inetsrv\appcmd.exe'
$HostName = @($HostName | ForEach-Object { $_ -split ',' } | Where-Object { $_ } | ForEach-Object { $_.Trim().ToLowerInvariant() })
function Test-Covers($Cert, [string]$Name) {
    # The DNS names of the subject alternative name, read from its DER (tag 0x82), never from formatted text (that text depends on the
    # display language).
    $san = $Cert.Extensions | Where-Object { $_.Oid.Value -eq '2.5.29.17' }
    $names = @()
    if ($san) {
        $b = $san.RawData; $p = 2; if ($b[1] -ge 0x80) { $p = 2 + ($b[1] - 0x80) }
        while ($p -lt $b.Length) {
            $tag = $b[$p]; $l = [int]$b[$p + 1]; $h = 2
            if ($l -ge 0x80) { $k = $l - 0x80; $l = 0; for ($i = 0; $i -lt $k; $i++) { $l = ($l * 256) + $b[$p + 2 + $i] }; $h = 2 + $k }
            if ($tag -eq 0x82) { $names += [Text.Encoding]::ASCII.GetString($b, $p + $h, $l).ToLowerInvariant() }
            $p = $p + $h + $l
        }
    }
    foreach ($n in $names) { if ($n -eq $Name -or ($n.StartsWith('*.') -and $Name.EndsWith($n.Substring(1)) -and ($Name.Split('.').Count -eq $n.Split('.').Count))) { return $true } }
    return $false
}
function Get-Handshake([string]$Name) {
    $c = New-Object Net.Sockets.TcpClient
    try {
        $c.Connect($connectTo, $Port)
        $ssl = New-Object Net.Security.SslStream($c.GetStream(), $false)
        try { $ssl.AuthenticateAsClient($Name); return ('OK {0}' -f $ssl.RemoteCertificate.GetCertHashString()) } catch { return ('FAIL {0}' -f $_.Exception.InnerException.Message) } finally { $ssl.Dispose() }
    } catch { return ('FAIL {0}' -f $_.Exception.Message) } finally { $c.Close() }
}
# 1. Precheck (read-only).
# The https binding on the port, and the certificate entry that belongs to it: all addresses (0.0.0.0!port), one address
# (address!port) or a host name with Server Name Indication (!port!host name). Several bindings on the port: name one with -BindingInformation.
$all = @(Get-WebBinding -Name $SiteName -Protocol https | Where-Object { [string]$_.bindingInformation -match (':{0}:' -f $Port) })
if ($BindingInformation) { $all = @($all | Where-Object { [string]$_.bindingInformation -eq $BindingInformation }) }
if ($all.Count -eq 0) { Exit-Result 1 ('Result: not fixed - the site {0} has no https binding on port {1}{2}. Nothing was changed.' -f $SiteName, $Port, $(if ($BindingInformation) { ' that reads ' + $BindingInformation } else { '' })) }
if ($all.Count -gt 1) { Exit-Result 1 ('Result: not fixed - the site {0} has {1} https bindings on port {2} ({3}): give the one to repair with -BindingInformation. Nothing was changed.' -f $SiteName, $all.Count, $Port, (($all | ForEach-Object { [string]$_.bindingInformation }) -join ', ')) }
$binding = $all[0]
$bm = [regex]::Match([string]$binding.bindingInformation, '^(.*):(\d+):(.*)$')
$bindIp = $bm.Groups[1].Value; $bindHost = $bm.Groups[3].Value
$sni = (([int]$binding.sslFlags) -band 1) -ne 0
if ($sni) { $sslPath = 'IIS:\SslBindings\!{0}!{1}' -f $Port, $bindHost } elseif ($bindIp -in @('*', '', '0.0.0.0')) { $sslPath = 'IIS:\SslBindings\0.0.0.0!{0}' -f $Port } else { $sslPath = 'IIS:\SslBindings\{0}!{1}' -f $bindIp, $Port }
# The handshake goes to the address the binding listens on (this computer for an all-addresses binding).
$connectTo = $(if ($bindIp -in @('*', '', '0.0.0.0')) { 'localhost' } else { $bindIp })
$sslEntry = Get-Item $sslPath -ErrorAction SilentlyContinue
$oldHash = $(if ($sslEntry) { [string]$sslEntry.Thumbprint } else { '' })
$oldCert = $(if ($oldHash) { Get-Item ('Cert:\LocalMachine\My\{0}' -f $oldHash) -ErrorAction SilentlyContinue } else { $null })
Write-Output ('Before: binding https {0} ({3}) uses {1} ({2})' -f $binding.bindingInformation, $(if ($oldHash) { $oldHash } else { 'no certificate' }), $(if ($oldCert) { $oldCert.Subject } else { 'NOT in the computer store' }), $(if ($sni) { 'Server Name Indication' } elseif ($connectTo -eq 'localhost') { 'all addresses' } else { 'one address' }))
foreach ($n in $HostName) { Write-Output ('  handshake as {0}: {1}' -f $n, (Get-Handshake $n)) }
$now = Get-Date
function Test-CertUsable($Cert) {
    # The chain: Test-Certificate (in-box PKI module) builds it on this server with the SSL policy and checks revocation; it answers true
    # or false, the same in every display language. The key is proven by the binding itself and the handshake after it: when either
    # fails, the old binding is put back.
    try { return [bool](Test-Certificate -Cert $Cert -Policy SSL -ErrorAction Stop -WarningAction SilentlyContinue) } catch { return $false }
}
$fits = { param($c) $c.NotBefore -le $now -and $c.NotAfter -gt $now.AddDays(1) -and (Test-CertUsable $c) -and
    (@($c.EnhancedKeyUsageList | Where-Object { $_.ObjectId -eq '1.3.6.1.5.5.7.3.1' }).Count -gt 0) -and
    (@($HostName | Where-Object { -not (Test-Covers $c $_) }).Count -eq 0) }
if ($null -ne $oldCert -and (& $fits $oldCert)) { Exit-Result 0 'Result: nothing to do - the bound certificate exists, is valid and covers every name.' }
$pick = Get-ChildItem Cert:\LocalMachine\My | Where-Object { & $fits $_ } | Sort-Object NotAfter -Descending | Select-Object -First 1
if ($null -eq $pick) { Exit-Result 1 ('Result: not fixed - no certificate in the computer''s Personal store is valid, allows Server Authentication, chains to a trusted root without a revoked certificate and covers {0}: request one (web server template) first. Nothing was changed.' -f ($HostName -join ', ')) }
# 2. Backup.
# The backup folder: created with access for Administrators and SYSTEM only; a folder given with -BackupPath that
# already exists is used as it is. Nothing is changed before the backup below is written and checked.
if (-not (Test-Path -LiteralPath $BackupPath)) {
    $acl = New-Object System.Security.AccessControl.DirectorySecurity
    $acl.SetAccessRuleProtection($true, $false)
    foreach ($sid in @('S-1-5-32-544', 'S-1-5-18')) {
        $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), 'FullControl', 'ContainerInherit, ObjectInherit', 'None', 'Allow')))
    }
    [void][System.IO.Directory]::CreateDirectory($BackupPath, $acl)
}
if (-not (Test-Path -LiteralPath $BackupPath -PathType Container)) { Exit-Result 1 ('Result: not fixed - the backup folder {0} could not be created; nothing was changed.' -f $BackupPath) }
Write-Output ('Backup folder: {0}' -f $BackupPath)
Copy-Item -LiteralPath (Join-Path $env:windir 'System32\inetsrv\config\applicationHost.config') -Destination $BackupPath
('old thumbprint {0}' -f $oldHash) | Out-File (Join-Path $BackupPath 'binding-before.txt')
if (-not (Test-Path (Join-Path $BackupPath 'applicationHost.config')) -or -not (Test-Path (Join-Path $BackupPath 'binding-before.txt'))) { Exit-Result 1 'Result: not fixed - the backup could not be written; nothing was changed.' }
Write-Output ('Backup written to {0}' -f $BackupPath)
$undo = $(if ($oldHash) { "Undo: Import-Module WebAdministration; Remove-Item '{3}'; (Get-WebBinding -Name '{1}' -Protocol https | Where-Object {{ `$_.bindingInformation -eq '{4}' }}).AddSslCertificate('{2}', 'My')" -f $Port, $SiteName, $oldHash, $sslPath, $binding.bindingInformation } else { "Undo: Import-Module WebAdministration; Remove-Item '{0}'" -f $sslPath })
# 3. Change: bind the chosen certificate to the https binding. Any failure puts the old binding back at once.
$changed = $true
$rollback = {
    Remove-Item $sslPath -ErrorAction SilentlyContinue
    if ($oldHash) { $binding.AddSslCertificate($oldHash, 'My') }
}
try {
    if ($sslEntry) { Remove-Item $sslPath }
    $binding.AddSslCertificate($pick.Thumbprint, 'My')
}
catch { & $rollback; Exit-Result 2 ('Result: stopped partway - binding the new certificate failed ({0}); the old binding was put back (check it with netsh http show sslcert). The state before the change is in {1}.' -f $_.Exception.Message, $BackupPath) }
Write-Output ('Bound {0} ({1}, until {2:yyyy-MM-dd})' -f $pick.Thumbprint, $pick.Subject, $pick.NotAfter)
Start-Sleep -Seconds 2
# 4. Verify: a handshake with every name gets the new certificate and passes the name and chain checks.
$bad = 0
foreach ($n in $HostName) { $h = Get-Handshake $n; Write-Output ('After: handshake as {0}: {1}' -f $n, $h); if ($h -notlike ('OK {0}' -f $pick.Thumbprint)) { $bad++ } }
if ($bad -gt 0) { & $rollback; Exit-Result 2 ('Result: stopped partway - the handshake does not pass for every name; the old binding was put back (check it with netsh http show sslcert). The state before the change is in {0}.' -f $BackupPath) }
Exit-Result 0 'Result: fixed - HTTPS serves a valid certificate for every name clients use.'
'@
        },
        @{
            Id             = 'RP-33'
            Title          = 'Remove a stale CES address from the CA''s Enrollment Services object'
            ScriptName     = 'Remove-StaleEnrollmentServerUrl.ps1'
            State          = 'Withdrawn'
            StateWhy       = 'Withdrawn: the script removes the published address of a service, and the health check cannot prove that the service is retired. It was rebuilt with a proof of its own, and it stays withdrawn until an independent check has passed.'
            Repairs        = 'ces-host-retired'
            Class          = 'Removal'
            AppliesTo      = @(@{ Category = 'CES'; StatusCode = 'DNS_FAIL'; Topic = 'DNS_NO_ANSWER' })
            WhyItHappens   = 'CES setup writes its address into msPKI-Enrollment-Servers of the CA''s Enrollment Services object; removing the role, renaming the host or moving the service does not always remove it.'
            WhyTheFixWorks = 'Clients and the policy service read the CES addresses from that attribute; without the stale value nobody is sent to the dead host.'
            Safety         = 'It acts only when the host of the address is proven gone: the DNS servers of its own domain have no such name, no account of the forest holds its Kerberos names HTTP/<host> or HOST/<host> (a live CES that signs clients in with Kerberos must hold one, so a CES whose DNS name was only deleted is refused), and a Kerberos address of that host is published; "this computer cannot resolve or reach it" is never enough. It removes only that one address and writes every value to files first.'
            RightsNeeded   = 'Enterprise Admin (the object is in the Configuration partition).'
            WhereToRun     = 'On a domain-joined management computer, in Windows PowerShell 5.1, as that account.'
            Parameters     = @(
                @{ Default = ''; Name = 'CAName'; Description = 'The CA''s name (the Enrollment Services object''s name), from the finding.'; FillFrom = @{ Field = 'RelatedCA'; Pattern = '^([^,]+)$' }; Required = $true },
                @{ Default = ''; Name = 'Url'; Description = 'The stale CES address exactly as the finding shows it.'; FillFrom = @{ Field = 'Endpoint'; Pattern = '^(https?://\S+)$' }; Required = $true },
                @{ Default = '(Join-Path $env:ProgramData (''MSPKI-HealthCheck\Backups\RP-33-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Name = 'BackupPath'; Description = 'Folder for the export of the old values (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).'; Required = $false }
            )
            HowToVerify    = 'The script ends with "Result: fixed" only when the value is gone; a second run says "Result: nothing to do". Then run the health check: the DNS Fail of that CES address is gone.'
            HowToUndo      = 'Run the line the script printed after "Undo:": it adds the address again exactly as it was.'
            RiskLevel      = 'High: it removes an address clients use to enrol. It acts only when the host of the address is proven gone; a service whose name only this computer cannot resolve is refused.'
            RestartImpact  = 'None: clients read the list at their next policy refresh.'
            ProvenOn       = '2026-12-06'
            Proof          = @{ Session = 'FIX-8'; Injected = '2026-12-06'; Detected = '2026-12-06'; Fixed = '2026-12-06'; Verified = '2026-12-06'; Undone = '2026-12-06'; UndoHow = 'on a test address of a nonexistent host (ghost CA): the printed undo line put the address back exactly, then the script again; a second run said nothing to do; refused the live CES address (its DNS name and its HTTP/ name on the service account) and a nonexistent host with no Kerberos address; never offered by the product (cause not confirmable)'; History = 'AUDIT-6B A6B-03: withdrawn (owner decision D26). It removes the published address of a service that can be alive when only the computer that runs it cannot resolve or reach the host. Not offerable until rebuilt with a positive proof of retirement and proven again. Rebuilt in FIX-6 (Part B): the script proves in itself, as the health check does (docs/FIX-MODE.md 12.6), that the host is gone (the DNS servers of its own domain and the directory), never from "this computer cannot resolve or reach it"; it writes every value to files and prints an undo command. Rebuilt again in FIX-8 for VERIFY-1 V1-03: for an alias the directory half was always true; the proof now needs that no account of the forest holds HTTP/<host> or HOST/<host> and that a Kerberos address of the host is published. The health check still does not confirm the cause (ces-host-retired), so it is never offered. Stays withdrawn until verified by another session and an owner decision (D26, D33).' }
            Script         = @'
<#
Fix: an Enterprise CA still publishes the address of an enrollment web service (CES) whose host no longer exists (fix script RP-33).
Run on a domain-joined management computer in Windows PowerShell 5.1, as an Enterprise Admin (the value is in the Configuration partition).
Example: .\Remove-StaleEnrollmentServerUrl.ps1 -CAName Example-Sub-CA -Url https://old-enroll.corp.example.test/Example-Sub-CA_CES_Kerberos/service.svc/CES

Why the fault happens: removing a CES server without removing its address from the CA's Enrollment Services object leaves the address
published; clients try it first and wait for it to fail.
Why the fix works: clients read the list of addresses from the object; without the dead one they go to a working one at once.
Safety: it acts only when the host of the address is proven gone: the DNS servers of its own domain have no such name, no account of the
forest holds its Kerberos names HTTP/<host> or HOST/<host> (a live CES that signs clients in with Kerberos must hold one), and a
Kerberos address of that host is published; "this computer cannot resolve or reach it" is never enough. It removes only that one
address and writes every value to files first.
Undo: the script prints the exact command at the end ("Undo: ..."): it adds the address again exactly as it was.
#>
[CmdletBinding()]
param(
    # The CA's name (the Enrollment Services object's name), from the finding.
    [Parameter(Mandatory = $true)][string]$CAName,
    # The address of the retired service exactly as the finding shows it.
    [Parameter(Mandatory = $true)][string]$Url,
    # Folder for the export of the old values (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-33-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))
)
$ErrorActionPreference = 'Stop'
$cfg = [string]([ADSI]'LDAP://RootDSE').Properties['configurationNamingContext'][0]
$pks = 'CN=Public Key Services,CN=Services,{0}' -f $cfg
# Proof of retirement, never "this computer cannot resolve or reach it". 1. The DNS servers of the host's own domain (its domain
# controllers, at most three), asked directly, each one that answers says the name does not exist (DNS error 9003, the same in every
# display language), and at least one answers. 2. No account of the forest (global catalog) holds HTTP/<host> or HOST/<host> and no
# computer has that DNS name, and the same search finds a domain controller's own HOST/ name. 3. A Kerberos address of the host is
# published, so a live service behind it would hold that name.
function Get-RetirementProof([string]$HostName, [bool]$KerberosPublished) {
    $lines = New-Object System.Collections.ArrayList
    $h = ([string]$HostName).Trim().TrimEnd('.').ToLowerInvariant()
    $no = { param($why) [void]$lines.Add($why); return [pscustomobject]@{ Proven = $false; Lines = @($lines) } }
    if ($h -notmatch '^[a-z0-9-]+(\.[a-z0-9-]+)+$') { return (& $no ('"{0}" is not a DNS host name' -f $HostName)) }
    $dom = $h.Substring($h.IndexOf('.') + 1)
    $forest = [DirectoryServices.ActiveDirectory.Forest]::GetCurrentForest()
    $d = @($forest.Domains | Where-Object { $_.Name -ieq $dom })
    if ($d.Count -eq 0) { return (& $no ('{0} is not a domain of this forest, so its DNS servers are not known' -f $dom)) }
    # A domain whose controllers cannot be listed, or that lists none, proves nothing (and must not stop the script with an error).
    $dcs = @()
    try { $dcs = @($d[0].DomainControllers | Select-Object -First 3 | ForEach-Object { [string]$_.Name } | Where-Object { $_ }) } catch { return (& $no ('the domain controllers of {0} could not be listed ({1})' -f $dom, $_.Exception.Message)) }
    if ($dcs.Count -eq 0) { return (& $no ('the domain {0} lists no domain controller, so its DNS servers cannot be asked' -f $dom)) }
    $nx = 0; $exists = 0
    foreach ($dc in $dcs) {
        try {
            $r = @(Resolve-DnsName -Name $h -Type A -Server $dc -DnsOnly -NoHostsFile -QuickTimeout -ErrorAction Stop)
            $exists++; [void]$lines.Add(('DNS server {0}: the name exists' -f $dc))
        }
        catch {
            if ($_.Exception.NativeErrorCode -eq 9003) { $nx++; [void]$lines.Add(('DNS server {0}: no such name' -f $dc)) }
            else { [void]$lines.Add(('DNS server {0}: no usable answer ({1})' -f $dc, $_.Exception.Message)) }
        }
    }
    # The host of a CES address is normally an alias, which never has a computer account, so "no computer account" proves
    # nothing for it. What a live service cannot lack is its Kerberos name: a CES that signs clients in with Kerberos needs HTTP/<host> (or
    # HOST/<host> on a computer of that name) on the account it runs as. So: no account of the forest (any kind) holds either name and no
    # computer has that DNS name; the same search finds a domain controller's own HOST/ name (an account that cannot see service names
    # proves nothing by finding none); and a Kerberos address of the host is published (without one the directory cannot tell).
    $gc = [ADSI]('GC://' + $forest.Name)
    $s = New-Object DirectoryServices.DirectorySearcher($gc, ('(|(servicePrincipalName=HTTP/{0})(servicePrincipalName=HOST/{0})(dNSHostName={0}))' -f $h))
    [void]$s.PropertiesToLoad.Add('sAMAccountName')
    $holders = @($s.FindAll() | ForEach-Object { [string]$_.Properties['samaccountname'][0] })
    $s2 = New-Object DirectoryServices.DirectorySearcher($gc, ('(servicePrincipalName=HOST/{0})' -f $dcs[0]))
    $seen = @($s2.FindAll()).Count
    [void]$lines.Add(('Global catalog: {0} account(s) hold HTTP/{1} or HOST/{1} or are named {1}{2}; a domain controller''s own HOST/ name {3}' -f $holders.Count, $h, $(if ($holders.Count) { ' (' + ($holders -join ', ') + ')' } else { '' }), $(if ($seen -gt 0) { 'found (the search sees service names)' } else { 'NOT found (the search proves nothing)' })))
    [void]$lines.Add($(if ($KerberosPublished) { ('Published: a Kerberos address of {0} (a live service behind it must hold HTTP/{0})' -f $h) } else { ('Published: no Kerberos address of {0}, so the directory cannot show whether a service still answers for that name' -f $h) }))
    $proven = ($nx -ge 1 -and $exists -eq 0 -and $holders.Count -eq 0 -and $seen -gt 0 -and $KerberosPublished)
    return [pscustomobject]@{ Proven = $proven; Lines = @($lines) }
}
$dn = 'CN={0},CN=Enrollment Services,{1}' -f $CAName, $pks
if (-not [ADSI]::Exists('LDAP://' + $dn)) { Write-Output ('Result: nothing to do - no Enrollment Services object {0}, so it publishes no address.' -f $CAName); return }
$e = [ADSI]('LDAP://' + $dn)
# 1. Precheck (read-only).
$vals = @($e.Properties['msPKI-Enrollment-Servers'] | ForEach-Object { [string]$_ })
$match = @($vals | Where-Object { (($_ -split "`n") | Where-Object { $_ -like 'http*' } | Select-Object -First 1).Trim() -ieq $Url.Trim() })
Write-Output ('Before: {0} publishes {1} CES address(es); matching {2}' -f $CAName, $vals.Count, $match.Count)
if ($match.Count -eq 0) { Write-Output 'Result: nothing to do - the address is not published (any more).'; return }
$u = [Uri]$Url
# A Kerberos address of the same host (authentication type 2, the second line of the value) makes the directory half of the proof real.
$kerberos = @($vals | Where-Object { $kParts = @(([string]$_ -split "`n") | ForEach-Object { $_.Trim() }); $kUrl = @($kParts | Where-Object { $_ -like 'http*' } | Select-Object -First 1); $kParts.Count -ge 2 -and $kParts[1] -eq '2' -and $kUrl.Count -eq 1 -and ([Uri]$kUrl[0]).Host -ieq $u.Host }).Count -gt 0
$proof = Get-RetirementProof $u.Host $kerberos
foreach ($l in $proof.Lines) { Write-Output ('Proof: ' + $l) }
if (-not $proof.Proven) { throw ('Result: not fixed - it is not proven that the host {0} is gone (see the lines "Proof:" above): a service whose host only this computer cannot resolve or reach is not retired; repair the name (DNS) or the service instead. Nothing was changed.' -f $u.Host) }
# 2. Backup: every value, and each value to remove exactly as it is, as files.
# The backup folder: created with access for Administrators and SYSTEM only; a folder given with -BackupPath that
# already exists is used as it is. Nothing is changed before the backup below is written and checked.
if (-not (Test-Path -LiteralPath $BackupPath)) {
    $acl = New-Object System.Security.AccessControl.DirectorySecurity
    $acl.SetAccessRuleProtection($true, $false)
    foreach ($sid in @('S-1-5-32-544', 'S-1-5-18')) {
        $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), 'FullControl', 'ContainerInherit, ObjectInherit', 'None', 'Allow')))
    }
    [void][System.IO.Directory]::CreateDirectory($BackupPath, $acl)
}
if (-not (Test-Path -LiteralPath $BackupPath -PathType Container)) { throw ('Result: not fixed - the backup folder {0} could not be created; nothing was changed.' -f $BackupPath) }
Write-Output ('Backup folder: {0}' -f $BackupPath)
$vals | ForEach-Object { $_ -replace "`n", ' | ' } | Out-File (Join-Path $BackupPath ('msPKI-Enrollment-Servers-{0}.txt' -f $CAName))
$set = New-Object System.Collections.ArrayList; $i = 0
foreach ($m in $match) { $i++; $f = Join-Path $BackupPath ('removed-{0}.txt' -f $i); [IO.File]::WriteAllText($f, $m); if (-not (Test-Path -LiteralPath $f)) { throw 'Result: not fixed - the backup could not be written. Nothing was changed.' }; [void]$set.Add(("[void]`$e.Properties['msPKI-Enrollment-Servers'].Add([IO.File]::ReadAllText('{0}'))" -f ($f -replace "'", "''"))) }
Write-Output ('Backup: {0}' -f $BackupPath)
$undo = "Undo: `$e = [adsi]'LDAP://{0}'; {1}; `$e.CommitChanges()" -f ($dn -replace "'", "''"), ($set -join '; ')
# 3. Change.
foreach ($m in $match) { [void]$e.Properties['msPKI-Enrollment-Servers'].Remove($m) }
$e.CommitChanges()
# 4. Verify.
$e.RefreshCache(@('msPKI-Enrollment-Servers'))
$left = @($e.Properties['msPKI-Enrollment-Servers'] | Where-Object { ([string]$_) -match [regex]::Escape($Url.Trim()) })
Write-Output ('After: {0} publishes {1} CES address(es)' -f $CAName, @($e.Properties['msPKI-Enrollment-Servers']).Count)
if ($left.Count -gt 0) { Write-Output $undo; throw 'Result: not fixed - the value is still there.' }
Write-Output 'Result: fixed - the address of the retired service is no longer published.'
Write-Output $undo
'@
        },
        @{
            Id             = 'RP-34'
            Title          = 'HTTPS with Extended Protection on the enrollment web services (relay protection)'
            ScriptName     = 'Fix-EnrollmentWebEpa.ps1'
            State          = 'Offerable'
            StateWhy       = ''
            Repairs        = 'enrollment-web-windows-signin-http'
            Class          = 'Repair'
            AppliesTo      = @(@{ Category = 'CES'; StatusCode = 'CONFIG_RISK'; Topic = 'ESC8' }, @{ Category = 'CEP'; StatusCode = 'CONFIG_RISK'; Topic = 'ESC8' })
            HostFrom       = @{ Field = 'Target'; Pattern = '^([A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+)$' }
            WhyItHappens   = '"Require SSL" was cleared or Extended Protection was set to Off or Accept on the Windows sign-in application (often while troubleshooting a client), and the site also listens on HTTP.'
            WhyTheFixWorks = 'Microsoft''s KB5005413: with "Require SSL" IIS answers HTTP with 403 before any sign-in, and Extended Protection "Required" in IIS with policyEnforcement="Always" in the service''s web.config binds the Windows sign-in to the TLS channel, which a relayed sign-in cannot match. Removing the HTTP binding as well (-RemoveHttpBinding) leaves nothing on HTTP, which only a site that serves nothing else can afford.'
            Safety         = 'The script changes only the CES and CEP applications with Windows sign-in (*_Kerberos) of the site named, keeps every HTTP binding unless -RemoveHttpBinding is given, and refuses that switch when the site serves other applications, virtual directories or files (a CRL folder, OCSP or NDES on HTTP would stop). It refuses in a window that is not elevated and when HTTPS does not answer here, changes nothing when all is right already, and copies the IIS configuration and every web.config into its backup folder first. The HTTP firewall rule is found by its name and turned off only when no site on the server keeps an HTTP binding. Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway. Security tools: it changes IIS settings and web.config files on a PKI server; that is expected.'
            RightsNeeded   = 'Local administrator on the CES/CEP server.'
            WhereToRun     = 'On the CES/CEP server named in the finding (the name may be a DNS alias of that server), in an elevated Windows PowerShell 5.1 window. A working HTTPS binding must exist.'
            Parameters     = @(
                @{ Name = 'HostName'; Required = $false; Default = '([Net.Dns]::GetHostEntry([string]$env:COMPUTERNAME).HostName)'; Description = 'The name in the CES/CEP addresses that the TLS certificate covers (used for the local checks), from the finding.'; FillFrom = @{ Field = 'Target'; Pattern = '^([A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+)$' } },
                @{ Name = 'SiteName'; Required = $false; Default = '''Default Web Site'''; Description = 'The IIS web site that hosts CES and CEP.' },
                @{ Name = 'RemoveHttpBinding'; Required = $false; Default = ''; Description = 'Switch: also remove the HTTP bindings of the site (refused when the site serves anything besides CES and CEP).' },
                @{ Name = 'BackupPath'; Required = $false; Default = '(Join-Path $env:ProgramData (''MSPKI-HealthCheck\Backups\RP-34-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Description = 'Folder for copies of the IIS configuration, the web.config files and the state before the change. Under ProgramData, not TEMP: the undo needs these copies. Delete it when the undo is no longer needed (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).' },
                @{ Name = 'TimeoutSeconds'; Required = $false; Default = '15'; Description = 'Time limit in seconds for each local test request.' }
            )
            HowToVerify    = 'The script ends with "Result: fixed" only after it has read the settings back on every Windows sign-in application (Require SSL, Extended Protection Required, web.config Always) and HTTP offers no Windows sign-in there while HTTPS answers; a second run says "Result: nothing to do". Then run the health check: the Warning "served over HTTP, not HTTPS, as well ... offers Windows sign-in" is gone.'
            HowToUndo      = 'Run the line the script printed after "Undo:". It sets Require SSL and Extended Protection back to the old values, copies the saved web.config files back, and (after -RemoveHttpBinding) adds the HTTP bindings back and turns the firewall rule on again if the script turned it off.'
            RiskLevel      = 'Medium: clients that reach CES or CEP over plain HTTP, or that cannot send Extended Protection (channel binding), can no longer sign in there. With -RemoveHttpBinding everything else on that site stops answering over HTTP (CRL and CA certificate downloads, OCSP, NDES), so the script refuses it when the site serves anything besides CES and CEP.'
            RestartImpact  = 'Restarts the CES and CEP applications it changes: about 1 second (a settings or web.config change makes IIS start that application again; an application already right is not touched); a request in that second fails and the client retries.'
            ProvenOn       = '2026-12-23'
            Proof          = @{ Session = 'LAB-7'; Injected = '2026-12-23'; Detected = '2026-12-23'; Fixed = '2026-12-23'; Verified = '2026-12-23'; Undone = '2026-12-23'; UndoHow = 'with -RemoveHttpBinding; the fault was an HTTP binding *:80: and an IPv6 one with a host name, the web firewall rule on, and Require SSL and Extended Protection off on the Kerberos enrollment service; from a window that is not elevated (a standard account, on another IIS server) it refused with exit code 1 before it read anything; fixed (exit 0: SSL, Extended Protection, both bindings gone, firewall rule off, the IIS configuration hash-equal to the state before the fault); a second run said nothing to do (exit 0); the printed undo line gave the whole fault back hash-equal; fixed again (exit 0); final runs of both accounts equal to the baseline'; History = 'LAB-7 (owner decision D108): the first try stopped partway (exit 2): the command it used cannot find an IPv6 binding. The bindings are now removed and restored by their exact name; the cycle then passed.'; Commit = '13077a05962020c6e4b8f2c9f47ed52f6404e93c'; ProvenHash = '19edcc5262dcb12794571b0e9743a5bf3806cff73948ef6a9d91a0b7b41157fd'; TextHash = '19edcc5262dcb12794571b0e9743a5bf3806cff73948ef6a9d91a0b7b41157fd' }
            Script         = @'
<#
Fix: a certificate enrollment web service (CES/CEP) with Windows sign-in accepts that sign-in over plain HTTP (no "Require SSL", no
Extended Protection), so a captured Windows sign-in can be relayed to it and used to enrol a certificate as the victim (the ESC8
pattern, KB5005413) (fix script RP-34).
Run ON THE CES/CEP SERVER in an elevated Windows PowerShell 5.1 window, as a local administrator. A working HTTPS binding must exist.
Example: .\Fix-EnrollmentWebEpa.ps1 -HostName enroll.corp.example.test

Why the fault happens: "Require SSL" was cleared or Extended Protection was set to Off or Accept on the Windows sign-in application (often
while troubleshooting a client), and the site also listens on HTTP.
Why the fix works: with "Require SSL" IIS answers HTTP with 403 before any sign-in, and Extended Protection "Required" in IIS with
policyEnforcement="Always" in the service's web.config binds the sign-in to the TLS channel, which a relayed sign-in cannot match
(KB5005413). -RemoveHttpBinding also removes HTTP from the site, which only a site that serves nothing else can afford.
Safety: only the CES and CEP applications with Windows sign-in (*_Kerberos) of the site named; HTTP bindings stay unless
-RemoveHttpBinding is given, and that switch is refused when the site serves other applications, virtual directories or files (a CRL
folder, OCSP or NDES on HTTP would stop). Refused when HTTPS does not answer here; nothing changes when all is right already. The HTTP
firewall rule is found by its name and turned off only when no site on this server keeps an HTTP binding.
Security tools: the script changes IIS settings and web.config files on a PKI server; that is expected.
Backup: %ProgramData%\MSPKI-HealthCheck\Backups\RP-34-<time> (or -BackupPath), with access for Administrators and SYSTEM only: a copy of
the IIS configuration (applicationHost.config), of every web.config it changes and the old values (the undo needs them);
nothing is written to IIS's own backup store.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the backup folder the script printed holds
the state before the change, and the printed undo line puts it back).
Undo: the script prints the exact command at the end ("Undo: ...").
#>
[CmdletBinding()]
param(
    # The name in the CES/CEP addresses that the TLS certificate covers (used for the local checks), from the finding.
    [string]$HostName = ([Net.Dns]::GetHostEntry([string]$env:COMPUTERNAME).HostName),
    # The IIS web site that hosts CES and CEP.
    [string]$SiteName = 'Default Web Site',
    # Also remove the HTTP bindings of the site (refused when the site serves anything besides CES and CEP).
    [switch]$RemoveHttpBinding,
    # Folder for copies of the web.config files and the state before the change (created when needed). Under ProgramData, not TEMP: the undo needs these copies.
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-34-{0:yyyyMMdd-HHmmss}' -f (Get-Date))),
    # Time limit in seconds for each local test request.
    [int]$TimeoutSeconds = 15
)
$ErrorActionPreference = 'Stop'
# Every outcome prints one "Result:" line (then the undo line, once there is one) and ends the script with its exit code: 0 = fixed or
# nothing to do, 1 = not fixed and nothing was changed, 2 = stopped partway. An unexpected error is reported the same way.
$changed = $false
$undo = ''
function Exit-Result([int]$Code, [string]$Text) { Write-Output $Text; if ($undo) { Write-Output $undo }; exit $Code }
trap {
    if ($changed) { Write-Output ('Result: stopped partway - an unexpected error after the change began: {0} The state before the change is in {1}.' -f $_.Exception.Message, $BackupPath); if ($undo) { Write-Output $undo }; exit 2 }
    Write-Output ('Result: not fixed - an unexpected error: {0} Nothing was changed.' -f $_.Exception.Message); exit 1
}
# IIS answers only an elevated window: without that nothing can be read, and "not there" would be a guess.
function Test-Elevated { (New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator) }
if (-not (Test-Elevated)) { Exit-Result 1 'Result: not fixed - this window is not elevated, so the settings of IIS cannot be read or changed. Open Windows PowerShell with "Run as administrator" and run the script again. Nothing was changed.' }
$appcmd = Join-Path $env:windir 'System32\inetsrv\appcmd.exe'
if (-not (Test-Path $appcmd)) { Exit-Result 1 'Result: not fixed - IIS (appcmd.exe) is not on this computer: run the script on the CES/CEP server named in the finding. Nothing was changed.' }
Import-Module WebAdministration
$win = 'system.webServer/security/authentication/windowsAuthentication'
$fwName = 'IIS-WebServerRole-HTTP-In-TCP'
function Get-Answer([string]$Url) {
    $r = [Net.HttpWebRequest]::Create($Url); $r.Proxy = $null; $r.UseDefaultCredentials = $false; $r.Timeout = $TimeoutSeconds * 1000; $r.AllowAutoRedirect = $false
    try { $resp = $r.GetResponse(); $o = @{ Code = [int]$resp.StatusCode; Auth = [string]$resp.Headers['WWW-Authenticate'] }; $resp.Close(); return $o }
    catch [Net.WebException] { if ($_.Exception.Response) { $x = $_.Exception.Response; return @{ Code = [int]$x.StatusCode; Auth = [string]$x.Headers['WWW-Authenticate'] } } return @{ Code = -1; Auth = '' } }
}
function Get-Ssl([string]$loc) { $v = [string](& $appcmd list config $loc /section:system.webServer/security/access /text:sslFlags); if (-not $v.Trim()) { return 'None' }; return $v.Trim() }
function Get-Epa([string]$loc) { [string](Get-WebConfigurationProperty -PSPath IIS:\ -Location $loc -Filter $win -Name extendedProtection.tokenChecking) }
function Get-Pe([string]$path) { $x = [xml](Get-Content (Join-Path $path 'web.config') -Raw); @($x.SelectNodes('//extendedProtectionPolicy') | ForEach-Object { $_.policyEnforcement }) }
function Get-Literal([string]$s) { "'" + $s.Replace("'", "''") + "'" }
# 1. Precheck (read-only): the Windows sign-in applications; with -RemoveHttpBinding, nothing else on the site; what is not right; HTTPS answers.
if ($null -eq (Get-Website -Name $SiteName)) { Exit-Result 1 ('Result: not fixed - there is no web site {0} on this server. Nothing was changed.' -f $SiteName) }
$all = @(Get-WebApplication -Site $SiteName)
$apps = @($all | Where-Object { $_.path -match '_(CES|CEP)_Kerberos$' })
if ($apps.Count -eq 0) { Exit-Result 1 ('Result: not fixed - no CES or CEP application with Windows sign-in (*_Kerberos) on site {0}: run the script on the server named in the finding. Nothing was changed.' -f $SiteName) }
$http = @(Get-WebBinding -Name $SiteName -Protocol http)
if ($RemoveHttpBinding -and $http.Count -gt 0) {
    $other = @($all | Where-Object { $_.path -notmatch '_(CES|CEP)_(Kerberos|UsernamePassword|Certificate)$' } | ForEach-Object { 'application ' + $_.path })
    $other += @(Get-WebVirtualDirectory -Site $SiteName | ForEach-Object { 'virtual directory ' + $_.path })
    $root = [Environment]::ExpandEnvironmentVariables((Get-Item ('IIS:\Sites\{0}' -f $SiteName)).physicalPath)
    $other += @(Get-ChildItem -LiteralPath $root -Force -ErrorAction SilentlyContinue | Where-Object { $_.Name -notin @('iisstart.htm', 'iisstart.png', 'aspnet_client', 'web.config') } | ForEach-Object { 'file ' + $_.Name })
    if ($other.Count -gt 0) { Exit-Result 1 ('Result: not fixed - the site {0} serves other content as well ({1}): removing its HTTP binding would stop that too. Run the script without -RemoveHttpBinding (CES and CEP then require SSL while HTTP stays for the rest). Nothing was changed.' -f $SiteName, ($other -join ', ')) }
}
$state = @(); $wrong = 0
foreach ($a in $apps) {
    $loc = $SiteName + $a.path; $ssl = Get-Ssl $loc; $ep = Get-Epa $loc; $pe = @(Get-Pe $a.PhysicalPath)
    $bad1 = ($ep -ne 'Require' -or $ssl -notmatch '\bSsl\b' -or $pe.Count -eq 0 -or @($pe | Where-Object { $_ -ne 'Always' }).Count -gt 0)
    $state += [pscustomobject]@{ Path = $a.path; Loc = $loc; Ssl = $ssl; Epa = $ep; Pe = ($pe -join ','); Dir = $a.PhysicalPath; Wrong = $bad1 }
    Write-Output ('Before: {0}: sslFlags {1}; Extended Protection {2}; web.config policyEnforcement {3}' -f $a.path, $ssl, $ep, $(if ($pe.Count) { $pe -join ',' } else { 'not set' }))
    if ($bad1) { $wrong++ }
}
Write-Output ('Before: HTTP bindings on {0}: {1}' -f $SiteName, $(if ($http.Count) { ($http | ForEach-Object { $_.bindingInformation }) -join ', ' } else { 'none' }))
if ($wrong -eq 0 -and ($http.Count -eq 0 -or -not $RemoveHttpBinding)) { Exit-Result 0 'Result: nothing to do - Require SSL, Extended Protection Required and web.config Always on every Windows sign-in application.' }
$probe = 'https://{0}{1}/service.svc' -f $HostName, $apps[0].path
if ((Get-Answer $probe).Code -lt 0) { Exit-Result 1 ('Result: not fixed - HTTPS does not answer at {0} with a trusted certificate: repair HTTPS first (or give -HostName the name the certificate covers). Nothing was changed.' -f $probe) }
# 2. Backup: a copy of the IIS configuration, every web.config, the old values.
# The backup folder: created with access for Administrators and SYSTEM only; a folder given with -BackupPath that
# already exists is used as it is. Nothing is changed before the backup below is written and checked.
if (-not (Test-Path -LiteralPath $BackupPath)) {
    $acl = New-Object System.Security.AccessControl.DirectorySecurity
    $acl.SetAccessRuleProtection($true, $false)
    foreach ($sid in @('S-1-5-32-544', 'S-1-5-18')) {
        $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), 'FullControl', 'ContainerInherit, ObjectInherit', 'None', 'Allow')))
    }
    [void][System.IO.Directory]::CreateDirectory($BackupPath, $acl)
}
if (-not (Test-Path -LiteralPath $BackupPath -PathType Container)) { Exit-Result 1 ('Result: not fixed - the backup folder {0} could not be created; nothing was changed.' -f $BackupPath) }
Write-Output ('Backup folder: {0}' -f $BackupPath)
Copy-Item -LiteralPath (Join-Path $env:windir 'System32\inetsrv\config\applicationHost.config') -Destination $BackupPath
if (-not (Test-Path (Join-Path $BackupPath 'applicationHost.config'))) { Exit-Result 1 'Result: not fixed - the backup could not be written; nothing was changed.' }
$undoSteps = New-Object System.Collections.Generic.List[string]
foreach ($s in @($state | Where-Object { $_.Wrong })) {
    $copy = Join-Path $BackupPath ($s.Path.Trim('/') + '.web.config')
    Copy-Item -LiteralPath (Join-Path $s.Dir 'web.config') -Destination $copy
    if (-not (Test-Path -LiteralPath $copy)) { Exit-Result 1 'Result: not fixed - the backup could not be written; nothing was changed.' }
    $undoSteps.Add(('& {0} set config {1} /section:system.webServer/security/access /sslFlags:"{2}" /commit:apphost' -f (Get-Literal $appcmd), (Get-Literal $s.Loc), $s.Ssl))
    $undoSteps.Add(('& {0} set config {1} -section:{2} /extendedProtection.tokenChecking:"{3}" /commit:apphost' -f (Get-Literal $appcmd), (Get-Literal $s.Loc), $win, $s.Epa))
    $undoSteps.Add(('Copy-Item -LiteralPath {0} -Destination {1} -Force' -f (Get-Literal $copy), (Get-Literal (Join-Path $s.Dir 'web.config'))))
}
$state | Format-List | Out-File (Join-Path $BackupPath 'state-before.txt')
Write-Output ('Backup written to {0}' -f $BackupPath)
# 3. Change, only where it is not right yet: Require SSL, Extended Protection Required and web.config Always on each Windows sign-in
# application (an application already right is not touched, so it does not restart); HTTP only with -RemoveHttpBinding.
if ($undoSteps.Count -gt 0) { $undo = 'Undo: ' + ($undoSteps -join '; ') }
$changed = $true
foreach ($s in @($state | Where-Object { $_.Wrong })) {
    if ($s.Ssl -notmatch '\bSsl\b') { & $appcmd set config $s.Loc -section:system.webServer/security/access /sslFlags:'Ssl, Ssl128' /commit:apphost | Out-Null; if ($LASTEXITCODE -ne 0) { Exit-Result 2 ('Result: stopped partway - IIS did not accept "Require SSL" on {0}: put the old state back with the undo line below; its copy is in {1}.' -f $s.Path, $BackupPath) } }
    if ($s.Epa -ne 'Require') { & $appcmd set config $s.Loc -section:$win /extendedProtection.tokenChecking:Require /commit:apphost | Out-Null; if ($LASTEXITCODE -ne 0) { Exit-Result 2 ('Result: stopped partway - IIS did not accept Extended Protection (Required) on {0}: put the old state back with the undo line below; its copy is in {1}.' -f $s.Path, $BackupPath) } }
    $f = Join-Path $s.Dir 'web.config'
    $x = [xml](Get-Content $f -Raw); $edited = $false
    foreach ($t in @($x.SelectNodes("//binding[security/transport/@clientCredentialType='Windows']/security/transport"))) {
        $n = $t.SelectSingleNode('extendedProtectionPolicy')
        if ($null -eq $n) { $n = $x.CreateElement('extendedProtectionPolicy'); [void]$t.AppendChild($n) }
        if ($n.GetAttribute('policyEnforcement') -ne 'Always') { $n.SetAttribute('policyEnforcement', 'Always'); $edited = $true }
    }
    if ($edited) { $x.Save($f) }
    Write-Output ('{0}: Require SSL, Extended Protection Required, web.config Always' -f $s.Path)
}
if ($RemoveHttpBinding) {
    # Each binding by its exact name, as IIS itself writes it (address:port:host name). Remove-WebBinding reads "*" and "[ ]" as patterns: it
    # cannot find an IPv6 binding, and "*:80:" could mean more than one.
    foreach ($info in @($http | ForEach-Object { [string]$_.bindingInformation })) {
        $element = "bindings.[protocol='http',bindingInformation='{0}']" -f $info
        & $appcmd set site ('/site.name:' + $SiteName) ('/-' + $element) | Out-Null
        if ($LASTEXITCODE -ne 0) { Exit-Result 2 ('Result: stopped partway - IIS did not remove the HTTP binding {0}: put the old state back with the undo line below; its copy is in {1}.' -f $info, $BackupPath) }
        $undoSteps.Add(('& {0} set site {1} {2}' -f (Get-Literal $appcmd), (Get-Literal ('/site.name:' + $SiteName)), (Get-Literal ('/+' + $element))))
        $undo = 'Undo: ' + ($undoSteps -join '; ')
        Write-Output ('Removed HTTP binding {0}' -f $info)
    }
    $fw = @(Get-NetFirewallRule -Name 'IIS-WebServerRole-HTTP-In-TCP' -ErrorAction SilentlyContinue | Where-Object { $_.Enabled -eq 'True' })
    if ($fw.Count -gt 0 -and @(Get-WebBinding -Protocol http).Count -eq 0) { $fw | Disable-NetFirewallRule; $undoSteps.Add(('Enable-NetFirewallRule -Name {0}' -f (Get-Literal $fwName))); Write-Output ('Windows Firewall: rule {0} turned off (no site on this server keeps an HTTP binding)' -f $fwName) }
    elseif ($fw.Count -gt 0) { Write-Output ('Windows Firewall: rule {0} left on: another site on this server still uses HTTP' -f $fwName) }
}
if ($undoSteps.Count -gt 0) { $undo = 'Undo: ' + ($undoSteps -join '; ') }
Start-Sleep -Seconds 3
# 4. Verify: settings read back; no Windows sign-in over HTTP; HTTPS answers.
$bad = 0
foreach ($s in $state) {
    $ssl2 = Get-Ssl $s.Loc; $ep2 = Get-Epa $s.Loc; $pe2 = @(Get-Pe $s.Dir)
    $h = Get-Answer ('http://{0}{1}/service.svc' -f $HostName, $s.Path); $sa = Get-Answer ('https://{0}{1}/service.svc' -f $HostName, $s.Path)
    Write-Output ('After: {0}: sslFlags {1}; Extended Protection {2}; web.config {3}; HTTP -> {4}{5}; HTTPS -> {6}' -f $s.Path, $ssl2, $ep2, ($pe2 -join ','), $h.Code, $(if ($h.Auth) { ' with sign-in ' + $h.Auth } else { '' }), $sa.Code)
    if ($ssl2 -notmatch '\bSsl\b' -or $ep2 -ne 'Require' -or $pe2.Count -eq 0 -or @($pe2 | Where-Object { $_ -ne 'Always' }).Count -gt 0 -or ($h.Code -eq 401 -and $h.Auth) -or $sa.Code -lt 0) { $bad++ }
}
if ($RemoveHttpBinding -and @(Get-WebBinding -Name $SiteName -Protocol http).Count -gt 0) { $bad++ }
if ($bad -gt 0) { Exit-Result 2 ('Result: stopped partway - an application still offers Windows sign-in over HTTP, lacks a setting, or HTTPS stopped answering: put the old state back with the undo line below; its copy is in {0}.' -f $BackupPath) }
Exit-Result 0 ('Result: fixed - Windows sign-in to the enrollment web services needs HTTPS with Extended Protection{0}.' -f $(if ($RemoveHttpBinding) { '; the site has no HTTP binding' } else { '; HTTP bindings were kept' }))
'@
        },
        @{
            Id             = 'RP-35'
            Title          = 'Publish a template on its CA again'
            ScriptName     = 'Publish-TemplateOnCa.ps1'
            State          = 'Offerable'
            StateWhy       = ''
            Repairs        = 'template-unpublished-in-use'
            Class          = 'Repair'
            AppliesTo      = @(@{ Topic = 'LOCAL_CERT_TEMPLATE_UNPUBLISHED' })
            WhyItHappens   = 'The template was removed from the CA''s "Certificate Templates" list during a clean-up or a migration, or by mistake, while certificates from it were still in use.'
            WhyTheFixWorks = 'A CA issues and renews only templates on its list, which it reads from the certificateTemplates attribute of its Enrollment Services object; putting the name back lets clients renew and enrol again once the CA has reloaded its list.'
            Safety         = 'It refuses a template name that has no template object, a CA that has no Enrollment Services object, a template whose settings match a risk pattern the health check reports (ESC1, ESC2, ESC3, ESC9, ESC13, ESC15) unless every request needs approval or a signature, and a template that a broad group may change (ESC4). It adds only that one name and records the list before the change. Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.'
            RightsNeeded   = 'Enterprise Admin (or an account allowed to write the CA''s Enrollment Services object in the Configuration partition).'
            WhereToRun     = 'On a domain-joined management computer, in Windows PowerShell 5.1, as that account.'
            Parameters     = @(
                @{ Default = ''; Name = 'CAName'; Description = 'The CA that should issue the template (its Enrollment Services object''s name); the finding names the template, not the CA.'; Required = $true },
                @{ Default = ''; Name = 'TemplateName'; Description = 'The template''s name (cn), from the finding.'; FillFrom = @{ Field = 'Message'; Pattern = 'its template (\S+) is published by no' }; Required = $true },
                @{ Default = '(Join-Path $env:ProgramData (''MSPKI-HealthCheck\Backups\RP-35-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Name = 'BackupPath'; Description = 'Folder for the record of the list before the change (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).'; Required = $false }
            )
            HowToVerify    = 'The script ends with "Result: fixed" only when the name is on the list; a second run says "Result: nothing to do". Then run the health check: "cannot be renewed: its template ... is published by no Enterprise CA" is gone.'
            HowToUndo      = 'Run the line the script printed after "Undo:": it takes the name off the CA''s list again.'
            RiskLevel      = 'Medium: it makes a template available for enrollment at the CA again, with its own permissions. It refuses a template that matches a risk pattern (ESC1, ESC2, ESC3, ESC4, ESC9, ESC13, ESC15); whether a template was unpublished on purpose (superseded) is for its owner to judge.'
            RestartImpact  = 'None: the CA picks the change up within minutes; a restart of Certificate Services (about 2 seconds) applies it at once.'
            ProvenOn       = '2026-12-10'
            Proof          = @{ Session = 'NIGHT-3'; Injected = '2026-12-10'; Detected = '2026-12-10'; Fixed = '2026-12-10'; Verified = '2026-12-10'; Undone = '2026-12-10'; UndoHow = 'the printed undo line run (exit 0, the name taken off the CA list again), the fault back; refused with exit code 1 and nothing changed for an ESC1-like template and for a name with no template object; fixed (exit 0, 4 to 5 names); fixed again (exit 0); a second run said nothing to do (exit 0); the list equal to the saved one (5 names); final runs of both accounts equal to the baseline; backup folders for Administrators and SYSTEM only'; Commit = 'e9703d29f140eab8ea092d2043053a1f78e4ab9c'; ProvenHash = '82e03058aeb6edb07f1d6326fce8f146d13e171d6f847e45f79a4b2bf891327b'; TextHash = 'c72027dda92432b40fc86cbf16ead99b23fd3c8dfd08299645a088219097211f' }
            Script         = @'
<#
Fix: a certificate template that certificates in use come from is published by no Enterprise CA (it was taken off the CA's list), so those
certificates cannot be renewed and new requests for it fail (fix script RP-35).
Run on a domain-joined management computer in Windows PowerShell 5.1, as an Enterprise Admin (or an account allowed to write the CA's
Enrollment Services object in the Configuration partition).
Example: .\Publish-TemplateOnCa.ps1 -CAName Example-Sub-CA2 -TemplateName Example-CrossForestAuth

Why the fault happens: the template was removed from the CA's "Certificate Templates" list during a clean-up or a migration, or by
mistake, while certificates from it were still in use.
Why the fix works: a CA issues (and renews) only templates on its list, which it reads from the certificateTemplates attribute of its
Enrollment Services object in Active Directory; putting the name back lets clients renew and enrol again once the CA has reloaded its
template list (within minutes, or at once after a restart of Certificate Services).
Safety: the script refuses a template name that has no template object in Active Directory, a CA that has no Enrollment Services object,
a template that matches a risk pattern the health check reports (ESC1, ESC2, ESC3, ESC9, ESC13, ESC15) unless every request needs approval or
a signature, and a template that a broad group may change (ESC4); it changes only that one attribute by adding one name, and records the list
before the change.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the backup folder the script printed
holds the list before the change, and the printed undo line takes the name off again).
Undo: the script prints the exact command at the end ("Undo: ..."): it takes the name off the CA's list again.
#>
[CmdletBinding()]
param(
    # The CA's name (the Enrollment Services object's name).
    [Parameter(Mandatory = $true)][string]$CAName,
    # The template's name (cn), as the finding shows it.
    [Parameter(Mandatory = $true)][string]$TemplateName,
    # Folder for the record of the list before the change (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-35-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))
)
$ErrorActionPreference = 'Stop'
# Every outcome prints one "Result:" line (then the undo line, once there is one) and ends the script with its exit code: 0 = fixed or
# nothing to do, 1 = not fixed and nothing was changed, 2 = stopped partway. An unexpected error is reported the same way.
$changed = $false
$undo = ''
function Exit-Result([int]$Code, [string]$Text) { Write-Output $Text; if ($undo) { Write-Output $undo }; exit $Code }
trap {
    if ($changed) { Write-Output ('Result: stopped partway - an unexpected error after the change began: {0} The state before the change is in {1}.' -f $_.Exception.Message, $BackupPath); if ($undo) { Write-Output $undo }; exit 2 }
    Write-Output ('Result: not fixed - an unexpected error: {0} Nothing was changed.' -f $_.Exception.Message); exit 1
}
$cfg = [string]([ADSI]'LDAP://RootDSE').Properties['configurationNamingContext'][0]
$pks = 'CN=Public Key Services,CN=Services,{0}' -f $cfg
$esDn = 'CN={0},CN=Enrollment Services,{1}' -f $CAName, $pks
$tDn = 'CN={0},CN=Certificate Templates,{1}' -f $TemplateName, $pks
# 1. Precheck (read-only).
if (-not [ADSI]::Exists('LDAP://' + $esDn)) { Exit-Result 1 ('Result: not fixed - no Enrollment Services object {0}. Nothing was changed.' -f $CAName) }
if (-not [ADSI]::Exists('LDAP://' + $tDn)) { Exit-Result 1 ('Result: not fixed - no certificate template object {0} in Active Directory: check the name (the template''s cn, not its display name). Nothing was changed.' -f $TemplateName) }
# The template must not match a known risk pattern (the patterns the health check reports). Stricter than the health
# check: a pattern counts here whoever may enrol, because publishing offers the template to everyone its own permissions allow.
#   ESC1 the requester supplies the subject of a certificate that can sign in; ESC2 any purpose, or no purpose given; ESC3 a certificate
#   request agent; ESC9 no security extension on a certificate that can sign in; ESC13 an issuance policy linked to a group; ESC15 a
#   schema version 1 template whose requester supplies the subject: each unless every request needs a CA manager's approval or an
#   authorized signature. ESC4 a broad group may change the template itself: always refused (approval does not help).
$t = [ADSI]('LDAP://' + $tDn)
$nameFlag = [int]$t.Properties['msPKI-Certificate-Name-Flag'].Value; $enrollFlag = [int]$t.Properties['msPKI-Enrollment-Flag'].Value; $ra = [int]$t.Properties['msPKI-RA-Signature'].Value
$schema = [int]$t.Properties['msPKI-Template-Schema-Version'].Value
$ekus = @($t.Properties['msPKI-Certificate-Application-Policy'] | ForEach-Object { [string]$_ }); if ($ekus.Count -eq 0) { $ekus = @($t.Properties['pKIExtendedKeyUsage'] | ForEach-Object { [string]$_ }) }
$signIn = @($ekus | Where-Object { $_ -in @('1.3.6.1.5.5.7.3.2', '1.3.6.1.5.2.3.4', '1.3.6.1.4.1.311.20.2.2', '2.5.29.37.0') }).Count -gt 0
$patterns = @()
if (($nameFlag -band 1) -ne 0 -and ($signIn -or $ekus.Count -eq 0)) { $patterns += 'ESC1 (the requester supplies the subject of a certificate that can sign in)' }
if ($ekus.Count -eq 0 -or $ekus -contains '2.5.29.37.0') { $patterns += 'ESC2 (any purpose, or no purpose given)' }
if ($ekus -contains '1.3.6.1.4.1.311.20.2.1') { $patterns += 'ESC3 (certificate request agent)' }
if (($enrollFlag -band 0x80000) -ne 0 -and ($signIn -or $ekus.Count -eq 0)) { $patterns += 'ESC9 (no security extension on a certificate that can sign in)' }
if ($schema -eq 1 -and ($nameFlag -band 1) -ne 0) { $patterns += 'ESC15 (a schema version 1 template whose requester supplies the subject)' }
foreach ($pol in @($t.Properties['msPKI-Certificate-Policy'] | ForEach-Object { [string]$_ } | Where-Object { $_ -match '^[0-9.]+$' })) {
    $s = New-Object System.DirectoryServices.DirectorySearcher([ADSI]('LDAP://CN=OID,' + $pks), ('(&(msPKI-Cert-Template-OID={0})(msDS-OIDToGroupLink=*))' -f $pol))
    if ($null -ne $s.FindOne()) { $patterns += ('ESC13 (the issuance policy {0} is linked to a group)' -f $pol) }
}
if ($patterns.Count -gt 0 -and ($enrollFlag -band 2) -eq 0 -and $ra -eq 0) { Exit-Result 1 ('Result: not fixed - {0} matches a risk pattern: {1}. Publishing it would offer that to everyone who may enrol: review the template first. Nothing was changed.' -f $TemplateName, ($patterns -join '; ')) }
$broad = { param([string]$sid) $sid -in @('S-1-1-0', 'S-1-5-11', 'S-1-5-32-545') -or $sid -match '^S-1-5-21-\d+-\d+-\d+-(513|515)$' }
# A write right is full control (every bit of 0xF01FF), write-DACL (0x40000), write-owner (0x80000), or a write to properties (0x20) that
# covers all of them or one that decides what a certificate may be used for (the same attributes the health check counts). The rights
# are compared bit by bit: GenericRead and the Enroll entry share bits with the composite values GenericAll and GenericWrite.
$sensitiveIds = @('ea1dddc4-60ff-416e-8cc0-17cee534bce7', 'd15ef7d8-f226-46db-ae79-b34e560bd12c', 'fe17e04b-937d-4f7e-8e0e-9292c8d5683e',
    'bab04ac2-0435-4709-9307-28380e7c7001', '18976af6-3b9e-11d2-90cc-00c04fd91ab1', 'dbd90548-aa37-4202-9966-8c537ba5ce32',
    '3c91fbbf-4773-4ccd-a87b-85d53e7bcf6a', 'd546ae22-0951-4d47-817e-1c9f96faad46', '38942346-cc5b-424b-a7d8-6ffd12029c5f',
    'e96a63f5-417f-46d3-be52-db7703c503df')
$esc4 = @($t.ObjectSecurity.GetAccessRules($true, $true, [System.Security.Principal.SecurityIdentifier]) | Where-Object {
        $aceMask = [int64]$_.ActiveDirectoryRights; $aceObject = ([string]$_.ObjectType).ToLowerInvariant()
        $_.AccessControlType -eq 'Allow' -and ($_.PropagationFlags -band [System.Security.AccessControl.PropagationFlags]::InheritOnly) -eq 0 -and
        (& $broad ([string]$_.IdentityReference)) -and (
            ($aceMask -band 0xF01FF) -eq 0xF01FF -or ($aceMask -band 0xC0000) -ne 0 -or
            (($aceMask -band 0x20) -ne 0 -and ($_.ObjectType -eq [guid]::Empty -or $sensitiveIds -contains $aceObject))) } |
    ForEach-Object { [string]$_.IdentityReference } | Select-Object -Unique)
if ($esc4.Count -gt 0) { Exit-Result 1 ('Result: not fixed - {0} matches a risk pattern: ESC4 (a broad group may change the template itself: {1}). Fix the template''s permissions first. Nothing was changed.' -f $TemplateName, ($esc4 -join ', ')) }
$e = [ADSI]('LDAP://' + $esDn)
$list = @($e.Properties['certificateTemplates'] | ForEach-Object { [string]$_ })
Write-Output ('Before: {0} publishes {1} template(s): {2}' -f $CAName, $list.Count, ($list -join ', '))
if (@($list | Where-Object { $_ -ieq $TemplateName }).Count -gt 0) { Exit-Result 0 ('Result: nothing to do - {0} already publishes {1}.' -f $CAName, $TemplateName) }
# 2. Backup.
# The backup folder: created with access for Administrators and SYSTEM only; a folder given with -BackupPath that
# already exists is used as it is. Nothing is changed before the backup below is written and checked.
if (-not (Test-Path -LiteralPath $BackupPath)) {
    $acl = New-Object System.Security.AccessControl.DirectorySecurity
    $acl.SetAccessRuleProtection($true, $false)
    foreach ($backupSid in @('S-1-5-32-544', 'S-1-5-18')) {
        $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule((New-Object System.Security.Principal.SecurityIdentifier($backupSid)), 'FullControl', 'ContainerInherit, ObjectInherit', 'None', 'Allow')))
    }
    [void][System.IO.Directory]::CreateDirectory($BackupPath, $acl)
}
if (-not (Test-Path -LiteralPath $BackupPath -PathType Container)) { Exit-Result 1 ('Result: not fixed - the backup folder {0} could not be created; nothing was changed.' -f $BackupPath) }
Write-Output ('Backup folder: {0}' -f $BackupPath)
$list | Out-File (Join-Path $BackupPath ('certificateTemplates-{0}.txt' -f $CAName))
if (-not (Test-Path (Join-Path $BackupPath ('certificateTemplates-{0}.txt' -f $CAName)))) { Exit-Result 1 'Result: not fixed - the backup could not be written; nothing was changed.' }
Write-Output ('Backup: {0}' -f (Join-Path $BackupPath ('certificateTemplates-{0}.txt' -f $CAName)))
$undo = "Undo: `$a = [adsi]'LDAP://{0}'; [void]`$a.Properties['certificateTemplates'].Remove('{1}'); `$a.CommitChanges()" -f ($esDn -replace "'", "''"), $TemplateName
# 3. Change.
$changed = $true
[void]$e.Properties['certificateTemplates'].Add($TemplateName); $e.CommitChanges()
# 4. Verify.
$e.RefreshCache(@('certificateTemplates'))
$now = @($e.Properties['certificateTemplates'] | ForEach-Object { [string]$_ })
Write-Output ('After: {0} publishes {1} template(s)' -f $CAName, $now.Count)
if (@($now | Where-Object { $_ -ieq $TemplateName }).Count -ne 1) { Exit-Result 2 ('Result: stopped partway - the name is not on the list after the change. The list before the change is in {0}.' -f $BackupPath) }
Exit-Result 0 ('Result: fixed - {0} publishes {1} again. The CA picks the change up within minutes (a restart of Certificate Services applies it at once); then renew or enrol.' -f $CAName, $TemplateName)
'@
        },
        @{
            Id             = 'RP-36'
            Title          = 'Let the CA accept key-based renewals (renew on behalf of another subject)'
            ScriptName     = 'Fix-CaRenewOnBehalfFlag.ps1'
            State          = 'Offerable'
            StateWhy       = ''
            Repairs        = 'ca-kbr-flag-missing'
            Class          = 'Repair'
            AppliesTo      = @(@{ Topic = 'CA_KBR_FLAG_MISSING' })
            WhyItHappens   = 'The flag was never set when key-based renewal was built, or it was lost when the policy module settings were reset, the CA was restored from an older configuration, or edit flags were cleaned up.'
            WhyTheFixWorks = 'In key-based renewal mode CES submits each renewal in the name of the client whose existing key signed it; the CA''s default policy module accepts such requests only with EDITF_ENABLERENEWONBEHALFOF (Microsoft''s key-based renewal guide).'
            Safety         = 'The script refuses while Certificate Services is not running (its restart would start a CA that may be stopped on purpose). It changes only this one flag, exports the policy module registry key first, refuses on a computer that is not a CA, and restarts Certificate Services. Before the change it gives Certificate Services up to 60 seconds to settle; after the restart it waits until the CA answers (up to 60 seconds) and so does the printed undo line. Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.'
            RightsNeeded   = 'Local administrator (CA administrator) on the CA host.'
            WhereToRun     = 'On the CA host named in the finding, in an elevated Windows PowerShell 5.1 window. Afterwards run RP-28 -Recycle on the CES server.'
            HostFrom       = @{ Field = 'Endpoint'; Pattern = '^([A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+)$' }
            Parameters     = @(
                @{ Default = '(Join-Path $env:ProgramData (''MSPKI-HealthCheck\Backups\RP-36-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Name = 'BackupPath'; Description = 'Folder for the export of the policy module registry key (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).'; Required = $false }
            )
            HowToVerify    = 'The script ends with "Result: fixed" only when the flag is set and the CA answers after its restart; a second run says "Result: nothing to do". Then RP-28 -Recycle on the CES server, and a key-based renewal is issued; the health check''s Warning is gone (administrator run).'
            HowToUndo      = 'Run the line the script printed after "Undo:". It imports the saved policy module key and restarts Certificate Services.'
            RiskLevel      = 'Medium: the CA restarts, and it then accepts renewals signed by a client''s existing key for templates that allow key-based renewal (which is what the published CES is for).'
            RestartImpact  = 'Restarts Certificate Services: about 2 seconds in the lab; a request or CRL signing in that moment fails and is retried.'
            ProvenOn       = '2026-12-10'
            Proof          = @{ Session = 'NIGHT-3'; Injected = '2026-12-10'; Detected = '2026-12-10'; Fixed = '2026-12-10'; Verified = '2026-12-10'; Undone = '2026-12-10'; UndoHow = 'on the sub CA host: refused with exit code 1 and nothing changed on a computer without Certificate Services (and, for RP-09, for a default administrator and while the CA was stopped); fixed (exit 0) with the new restart (stop, start, then the CA asked every 2 seconds until it answered); the printed undo line run (exit 0, "The CA answers again."), the fault back; fixed again (exit 0); a second run said nothing to do (exit 0); every CA-side value equal to the saved baseline, Certificate Services running; final runs of both accounts equal to the baseline; backup folders for Administrators and SYSTEM only'; Commit = 'bf8171ef008e174f6d98de3b77cee83841a27430'; ProvenHash = '890f431ac85639e4c3fd3374c90358cbfe63eaaa621fa0a6d6f561122a60d307'; TextHash = 'dbf6777b291ab29f5459eb6919e2683a15bb054c2bc0194c24825c05f8abfeb7' }
            Script         = @'
<#
Fix: a CES is published for key-based renewal, but its CA does not accept renewals on behalf of another subject (policy module flag
EDITF_ENABLERENEWONBEHALFOF), so every key-based renewal fails (fix script RP-36).
Run ON THE CA HOST in an elevated Windows PowerShell 5.1 window, as a local administrator (CA administrator).
Example: .\Fix-CaRenewOnBehalfFlag.ps1

Why the fault happens: the flag was never set when key-based renewal was built, or it was lost when the policy module settings were reset,
the CA was restored from an older configuration, or edit flags were cleaned up.
Why the fix works: in key-based renewal mode CES submits each renewal in the name of the client whose existing key signed it; the CA's
default policy module accepts such requests only with this flag (Microsoft's key-based renewal guide).
Safety: the script changes only this one flag, exports the policy module registry key first, and restarts Certificate Services (a few
seconds without issuance); it refuses on a computer that is not a CA.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the backup folder the script printed
holds the policy module settings before the change, and the printed undo line writes them back and restarts Certificate Services).
Undo: the script prints the exact command at the end ("Undo: ..."): it imports the saved policy module key and restarts Certificate Services.
#>
[CmdletBinding()]
param(
    # Folder for the export of the policy module registry key (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-36-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))
)
$ErrorActionPreference = 'Stop'
# Every outcome prints one "Result:" line (then the undo line, once there is one) and ends the script with its exit code: 0 = fixed or
# nothing to do, 1 = not fixed and nothing was changed, 2 = stopped partway. An unexpected error is reported the same way.
$changed = $false
$undo = ''
function Exit-Result([int]$Code, [string]$Text) { Write-Output $Text; if ($undo) { Write-Output $undo }; exit $Code }
trap {
    if ($changed) { Write-Output ('Result: stopped partway - an unexpected error after the change began: {0} The state before the change is in {1}.' -f $_.Exception.Message, $BackupPath); if ($undo) { Write-Output $undo }; exit 2 }
    Write-Output ('Result: not fixed - an unexpected error: {0} Nothing was changed.' -f $_.Exception.Message); exit 1
}
# Certificate Services: its state is read every 2 seconds for up to 60 seconds; after a restart the CA itself is asked every 2 seconds for
# up to 60 seconds (it answers a second or two after the service reports Running).
function Get-SvcState { try { return [string](Get-Service -Name CertSvc).Status } catch { return 'Unknown' } }
function Wait-SvcState([string[]]$Wanted) {
    $now = Get-SvcState
    for ($i = 0; $i -lt 30 -and $Wanted -notcontains $now; $i++) { Start-Sleep -Seconds 2; $now = Get-SvcState }
    return $now
}
function Wait-CaAnswer {
    $caName = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration').Active
    for ($i = 0; $i -lt 30; $i++) {
        if ($i -gt 0) { Start-Sleep -Seconds 2 }
        certutil -config ('{0}\{1}' -f $env:COMPUTERNAME, $caName) -ping 2>&1 | Out-Null
        if ($LASTEXITCODE -eq 0) { return $true }
    }
    return $false
}
function Restart-CaService {
    try { (Get-Service -Name CertSvc).Stop() } catch { }
    $now = Wait-SvcState @('Stopped')
    if ($now -ne 'Stopped') { return ('Certificate Services did not stop within 60 seconds (state: {0}).' -f $now) }
    try { (Get-Service -Name CertSvc).Start() } catch { }
    $now = Wait-SvcState @('Running')
    if ($now -ne 'Running') { return ('Certificate Services is {0}, not Running, 60 seconds after the start; see the Application log (source CertificationAuthority).' -f $now) }
    if (-not (Wait-CaAnswer)) { return 'Certificate Services runs but the CA did not answer within 60 seconds; see the Application log (source CertificationAuthority).' }
    return ''
}
$flag = 0x04000000
# 1. Precheck (read-only).
$cfgKey = 'HKLM:\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration'
if (-not (Test-Path $cfgKey) -or -not (Get-Service CertSvc -ErrorAction SilentlyContinue)) { Exit-Result 1 'Result: not fixed - this computer is not a CA host (no Certificate Services configuration). Nothing was changed.' }
$svcState = Wait-SvcState @('Running', 'Stopped')
if ($svcState -ne 'Running') { Exit-Result 1 ('Result: not fixed - Certificate Services is not running ({0}): this script restarts it, which would start a CA that may be stopped on purpose. Start the CA first if it should run, then run the script again. Nothing was changed.' -f $svcState) }
$ca = (Get-ItemProperty $cfgKey).Active
$pm = (Get-ItemProperty ('{0}\{1}\PolicyModules' -f $cfgKey, $ca)).Active
$polKey = '{0}\{1}\PolicyModules\{2}' -f $cfgKey, $ca, $pm
if ($pm -ne 'CertificateAuthority_MicrosoftDefault.Policy') { Exit-Result 1 ('Result: not fixed - the active policy module of this CA is {0}, which is not the Microsoft default policy module this script changes. Nothing was changed.' -f $pm) }
$ef = [int64](Get-ItemProperty $polKey).EditFlags
Write-Output ('Before: CA {0}, policy module {1}, EditFlags 0x{2:X}; EDITF_ENABLERENEWONBEHALFOF set: {3}' -f $ca, $pm, $ef, (($ef -band $flag) -ne 0))
if (($ef -band $flag) -ne 0) { Exit-Result 0 'Result: nothing to do - the CA accepts renewals on behalf of another subject.' }
# 2. Backup.
# The backup folder: created with access for Administrators and SYSTEM only; a folder given with -BackupPath that
# already exists is used as it is. Nothing is changed before the backup below is written and checked.
if (-not (Test-Path -LiteralPath $BackupPath)) {
    $acl = New-Object System.Security.AccessControl.DirectorySecurity
    $acl.SetAccessRuleProtection($true, $false)
    foreach ($sid in @('S-1-5-32-544', 'S-1-5-18')) {
        $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), 'FullControl', 'ContainerInherit, ObjectInherit', 'None', 'Allow')))
    }
    [void][System.IO.Directory]::CreateDirectory($BackupPath, $acl)
}
if (-not (Test-Path -LiteralPath $BackupPath -PathType Container)) { Exit-Result 1 ('Result: not fixed - the backup folder {0} could not be created; nothing was changed.' -f $BackupPath) }
Write-Output ('Backup folder: {0}' -f $BackupPath)
$reg = Join-Path $BackupPath 'policy-module.reg'
& reg.exe export ($polKey -replace '^HKLM:', 'HKLM') $reg /y | Out-Null
if (-not (Test-Path $reg)) { Exit-Result 1 'Result: not fixed - the registry export failed; nothing was changed.' }
Write-Output ('Backup: {0}' -f $reg)
$undo = 'Undo: reg.exe import "{0}"; Restart-Service -Name CertSvc; $ok = $false; for ($i = 0; $i -lt 30 -and -not $ok; $i++) {{ Start-Sleep -Seconds 2; certutil -config (''{{0}}\{{1}}'' -f $env:COMPUTERNAME, (Get-ItemProperty ''HKLM:\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration'').Active) -ping 2>&1 | Out-Null; $ok = ($LASTEXITCODE -eq 0) }}; if ($ok) {{ ''The CA answers again.'' }} else {{ ''The CA did not answer within 60 seconds; see the Application log (source CertificationAuthority).'' }}' -f $reg
# 3. Change (certutil writes the value the CA reads), then restart the CA so it reads its policy again.
$changed = $true
& certutil.exe -setreg policy\EditFlags +EDITF_ENABLERENEWONBEHALFOF | Out-Null
$restartProblem = Restart-CaService
if ($restartProblem) { Exit-Result 2 ('Result: stopped partway - the change is made, but {0} The state before the change is in {1}.' -f $restartProblem, $BackupPath) }
# 4. Verify.
$ef2 = [int64](Get-ItemProperty $polKey).EditFlags
Write-Output ('After: EditFlags 0x{0:X}; EDITF_ENABLERENEWONBEHALFOF set: {1}; the CA answers again' -f $ef2, (($ef2 -band $flag) -ne 0))
if (($ef2 -band $flag) -eq 0) { Exit-Result 2 ('Result: stopped partway - the flag is not set after the change. The state before the change is in {0}.' -f $BackupPath) }
Exit-Result 0 'Result: fixed - the CA accepts key-based renewals again. On the CES server run Fix-EnrollmentWebPools.ps1 -Recycle (a renewal-only CES keeps what it read from the CA at its start), then renew.'
'@
        }
    )
}
