# "Copy fix script" catalog: web servers (NDES, Web Enrollment, Online Responder, the CRL publication folder). DATA ONLY (REQUIREMENTS section 11.1, FS-01 to FS-05). Read with Import-PowerShellDataFile by
# src/Model/FixScripts.ps1; the product never runs a Script value (hard rule 1): it is shown and copied, and the user reviews and runs it.
# The same script text as docs/REMEDIATION-PLAYBOOK.md ("Tested fix scripts"; tests/Fix3.FixScripts.Tests.ps1 compares them). Generic names only.
# State (FINISH-1, docs/FIX-MODE.md section 12; owner decisions D23 to D26): Offerable, UnderRevision or Withdrawn, with StateWhy unless
# Offerable. Only an Offerable entry that is complete and proven (FS-06) is ever offered, and only on a finding whose run CONFIRMED the
# cause named in Repairs (an id of FixCauses.psd1). AppliesTo never offers anything: it says which findings the entry is about.
# Class: Repair, or Removal (deletes directory data of a CA or service: needs a retirement proof, and the user confirms in words).
# A state changes only with an owner decision; tests/Finish1.FixStates.Tests.ps1 pins the list.
# AppliesTo: the findings the entry repairs (status code, diagnosis topic, finding category, message), taken from recorded lab runs.
@{
    Entries = @(
        @{
            Id             = 'RP-15'
            Title          = 'Start the NDES (SCEP) application pool or web site'
            ScriptName     = 'Fix-NdesAppPool.ps1'
            State          = 'UnderRevision'
            StateWhy       = 'Not offered yet: the script was changed after its lab proof (its backup now goes to a folder for Administrators and SYSTEM only), so it needs a new lab proof.'
            Repairs        = 'ndes-pool-stopped'
            Class          = 'Repair'
            AppliesTo      = @(
                @{ StatusCode = 'SERVICE_FAILING'; Category = 'NDES'; MessageLike = '*503*' },
                @{ Topic = 'NDES_UNREACHABLE' }
            )
            WhyItHappens   = 'The pool was stopped by hand, or IIS stopped it after repeated failures (rapid-fail protection), for example after the service account''s password changed or it lost its rights. The site can be stopped by hand or by a port conflict.'
            WhyTheFixWorks = 'Starting the pool (and the site) lets IIS load the NDES handler again; if the pool stops again at once, its identity or rights are the cause (System log, source WAS).'
            Safety         = 'The script only starts what is stopped; it changes no setting and stops when the pool or site does not exist.'
            RightsNeeded   = 'Local administrator on the NDES server.'
            WhereToRun     = 'On the NDES server named in the finding, in an elevated Windows PowerShell 5.1 window.'
            HostFrom       = @{ Field = 'Target'; Pattern = '^([A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+)$' }
            Parameters     = @(
                @{ Name = 'PoolName'; Required = $false; Default = '''SCEP'''; Description = 'The IIS application pool that runs NDES (SCEP is the name NDES setup gives it).' },
                @{ Name = 'SiteName'; Required = $false; Default = '''Default Web Site'''; Description = 'The IIS web site that hosts /certsrv/mscep.' },
                @{ Name = 'BackupPath'; Required = $false; Default = '(Join-Path $env:ProgramData (''MSPKI-HealthCheck\Backups\RP-15-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Description = 'Folder for the record of the state before the change (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).' },
                @{ Name = 'TimeoutSeconds'; Required = $false; Default = '20'; Description = 'Time limit in seconds for the local SCEP test request.' }
            )
            HowToVerify    = 'The script ends with "Result: fixed" only after its own check passes; a second run says "Result: nothing to do". It checks that pool and site run and that GetCACaps answers HTTP 200 locally. Then run the health check: the NDES Fail (HTTP 503) or the Warning "SCEP is not reachable on this NDES server" is gone.'
            HowToUndo      = 'Stop-WebAppPool -Name <pool> or Stop-Website -Name <site> (only for a test).'
            RiskLevel      = 'Low: it only starts what is stopped and changes no setting.'
            RestartImpact  = 'None: the pool or site was not running; starting it took about 4 to 8 seconds in the lab.'
            ProvenOn       = '2026-12-01'
            Proof          = @{ Session = 'FIX-4'; Injected = '2026-12-01'; Detected = '2026-12-01'; Fixed = '2026-12-01'; Verified = '2026-12-01'; Undone = '2026-12-01'; UndoHow = 'Stop-WebAppPool SCEP (the same action as the inject), then the script again; the stopped-site variant fixed by the same script'; History = 'FIX-8 (owner decisions D32 and D33): the script text changed (the backup goes to %ProgramData%\MSPKI-HealthCheck\Backups under a folder for Administrators and SYSTEM only, parameter -BackupPath); offerable again only after a passed live cycle of this build in FIX-8.' }
            Script         = @'
<#
Fix: the NDES (SCEP) application pool or the web site that hosts it is stopped, so SCEP clients (Intune, MDM, network devices) get HTTP 503
or no answer from /certsrv/mscep/mscep.dll (fix script RP-15).
Run ON THE NDES SERVER in an elevated Windows PowerShell 5.1 window, as a local administrator.
Example: .\Fix-NdesAppPool.ps1   (defaults: pool SCEP, site Default Web Site)

Why the fault happens: the pool was stopped by hand, or IIS stopped it after repeated failures (rapid-fail protection), for example after
the service account's password changed or it lost its rights. The site can be stopped by hand or by a port conflict.
Why the fix works: starting the pool (and the site) lets IIS load the NDES handler again; if the pool stops again at once, its identity
or rights are the cause (System log, source WAS).
Safety: the script only starts what is stopped; it changes no setting and stops when the pool or site does not exist.
A pool or site that is still starting or stopping is given 60 seconds to settle; if it does not, nothing is changed. After a start the
script waits up to 60 seconds for both to be Started.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the state before the change is in
the backup folder the script printed).
Undo: Stop-WebAppPool -Name <pool> or Stop-Website -Name <site> (only for a test).
#>
[CmdletBinding()]
param(
    # The IIS application pool that runs NDES (SCEP is the name NDES setup gives it).
    [string]$PoolName = 'SCEP',
    # The IIS web site that hosts /certsrv/mscep.
    [string]$SiteName = 'Default Web Site',
    # Folder for the record of the state before the change (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-15-{0:yyyyMMdd-HHmmss}' -f (Get-Date))),
    # Time limit in seconds for the local SCEP test request.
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
function Get-UrlStatus([string]$Url) {
    $r = [Net.HttpWebRequest]::Create($Url); $r.Proxy = $null; $r.UseDefaultCredentials = $false; $r.Timeout = $TimeoutSeconds * 1000; $r.AllowAutoRedirect = $false
    try { $resp = $r.GetResponse(); $c = [int]$resp.StatusCode; $resp.Close(); return $c }
    catch [Net.WebException] { if ($_.Exception.Response) { return [int]$_.Exception.Response.StatusCode } return -1 }
}
function Get-IisState([string]$Kind) {
    try { if ($Kind -eq 'pool') { return [string](Get-WebAppPoolState -Name $PoolName).Value }; return [string](Get-WebsiteState -Name $SiteName).Value }
    catch { return 'Unknown' }
}
# Reads the state every 2 seconds, for up to 60 seconds, until it is one of the wanted ones; returns the last state read.
function Wait-IisState([string]$Kind, [string[]]$Wanted) {
    $now = Get-IisState $Kind
    for ($i = 0; $i -lt 30 -and $Wanted -notcontains $now; $i++) { Start-Sleep -Seconds 2; $now = Get-IisState $Kind }
    return $now
}
$caps = 'http://localhost/certsrv/mscep/mscep.dll/pkiclient.exe?operation=GetCACaps'
# 1. Precheck (read-only).
if (-not (Test-Path ('IIS:\AppPools\{0}' -f $PoolName))) { Exit-Result 1 ('Result: not fixed - no application pool {0} on this server: run the script on the NDES server, or give -PoolName. Nothing was changed.' -f $PoolName) }
if (-not (Test-Path ('IIS:\Sites\{0}' -f $SiteName))) { Exit-Result 1 ('Result: not fixed - no web site {0} on this server: give -SiteName. Nothing was changed.' -f $SiteName) }
$settled = @('Started', 'Stopped')
$pool = Wait-IisState 'pool' $settled
if ($settled -notcontains $pool) { Exit-Result 1 ('Result: not fixed - the application pool {0} was still not Started or Stopped after 60 seconds (state: {1}), so nothing was changed: wait a minute and run the script again.' -f $PoolName, $pool) }
$site = Wait-IisState 'site' $settled
if ($settled -notcontains $site) { Exit-Result 1 ('Result: not fixed - the web site {0} was still not Started or Stopped after 60 seconds (state: {1}), so nothing was changed: wait a minute and run the script again.' -f $SiteName, $site) }
$first = Get-UrlStatus $caps
Write-Output ('Before: pool {0} {1}; site {2} {3}; GetCACaps {4}' -f $PoolName, $pool, $SiteName, $site, $(if ($first -lt 0) { 'no answer' } else { 'HTTP {0}' -f $first }))
if ($pool -eq 'Started' -and $site -eq 'Started') { Exit-Result 0 'Result: nothing to do - pool and site are running (if SCEP still fails, the cause is elsewhere: its CA, the RA certificates, the service account).' }
# 2. Backup (a record of the state; no setting is changed).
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
('Pool {0}={1}; Site {2}={3}' -f $PoolName, $pool, $SiteName, $site) | Out-File (Join-Path $BackupPath 'state-before.txt')
if (-not (Test-Path (Join-Path $BackupPath 'state-before.txt'))) { Exit-Result 1 'Result: not fixed - the backup could not be written; nothing was changed.' }
Write-Output ('Backup written to {0}' -f $BackupPath)
# 3. Change.
# A start that IIS refuses is not shown as an error: the states read below say what happened.
if ($site -ne 'Started') { $changed = $true; try { Start-Website -Name $SiteName } catch { Write-Output 'IIS did not accept the start of the web site.' } }
if ($pool -ne 'Started') { $changed = $true; try { Start-WebAppPool -Name $PoolName } catch { Write-Output 'IIS did not accept the start of the application pool.' } }
# 4. Verify: both started, and SCEP answers GetCACaps locally.
$site = Wait-IisState 'site' @('Started')
$pool = Wait-IisState 'pool' @('Started')
if ($site -ne 'Started' -or $pool -ne 'Started') { Exit-Result 2 ('Result: stopped partway - after waiting 60 seconds the web site is {0} and the application pool is {1}: check the System log (source WAS), the pool''s identity and, for the site, a port conflict. The state before the change is in {2}.' -f $site, $pool, $BackupPath) }
Start-Sleep -Seconds 3
$code = Get-UrlStatus $caps
$answer = $(if ($code -lt 0) { 'no answer' } else { 'HTTP {0}' -f $code })
Write-Output ('After: pool {0}; site {1}; GetCACaps {2}' -f (Get-IisState 'pool'), (Get-IisState 'site'), $answer)
if ($code -ne 200) { Exit-Result 2 ('Result: stopped partway - the pool and site were started, but the SCEP test request on this server did not succeed: if the pool stopped again, check its identity and the System log (source WAS). The state before the change is in {0}.' -f $BackupPath) }
Exit-Result 0 'Result: fixed - NDES answers SCEP requests again.'
'@
        },
        @{
            Id             = 'RP-16'
            Title          = 'Web Enrollment: require HTTPS with Extended Protection (ESC8)'
            ScriptName     = 'Fix-WebEnrollmentRequireSsl.ps1'
            State          = 'Offerable'
            StateWhy       = ''
            Repairs        = 'web-enrollment-windows-signin-http'
            Class          = 'Repair'
            AppliesTo      = @(
                @{ Category = 'WebEnrollment'; StatusCode = 'CONFIG_RISK'; Topic = 'ESC8' }
            )
            HostFrom       = @{ Field = 'Target'; Pattern = '^https?://([A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+)[:/]' }
            WhyItHappens   = '"Require SSL" was cleared on /certsrv (often because HTTPS was broken), so the site answers with a Windows sign-in challenge over HTTP; Extended Protection is off unless someone turned it on.'
            WhyTheFixWorks = 'With "Require SSL" IIS answers HTTP with 403.4 before any sign-in, and the script sets Extended Protection to Required for Windows Authentication on /CertSrv, which binds the sign-in to the TLS channel so a relayed sign-in is refused. That is Microsoft''s guidance (KB5005413): HTTPS with Extended Protection, or removing Web Enrollment if nobody uses it.'
            Safety         = 'The script acts only on /CertSrv of the site named, changes nothing when SSL is required and Extended Protection is Required already, and refuses in a window that is not elevated, when the site has no /CertSrv folder (Web Enrollment is not on this server), has no https binding, or HTTPS does not answer on this host (requiring SSL then would only make Web Enrollment unusable). Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway. Security tools: it runs appcmd.exe to change IIS settings on a CA host; that is expected.'
            RightsNeeded   = 'Local administrator on that host.'
            WhereToRun     = 'On the Web Enrollment host named in the finding (often the CA host), in an elevated Windows PowerShell 5.1 window. HTTPS with a trusted certificate must already work there. Run it on the server that the health check named.'
            Parameters     = @(
                @{ Name = 'SiteName'; Required = $false; Default = '''Default Web Site'''; Description = 'The IIS web site that hosts /CertSrv.' },
                @{ Name = 'BackupPath'; Required = $false; Default = '(Join-Path $env:ProgramData (''MSPKI-HealthCheck\Backups\RP-16-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Description = 'Folder for the copy of the IIS configuration and the record of the old settings (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).' },
                @{ Name = 'TimeoutSeconds'; Required = $false; Default = '15'; Description = 'Time limit in seconds for each local test request.' }
            )
            HowToVerify    = 'The script ends with "Result: fixed" only after it has read both settings back and HTTP /certsrv/ answers 403 with no sign-in offered while HTTPS still answers; a second run says "Result: nothing to do". Then run the health check: the Warning "offers Windows sign-in ... over plain HTTP: an NTLM relay target (ESC8)" is gone.'
            HowToUndo      = 'Run the line the script printed after "Undo:". It sets "Require SSL" and Extended Protection on /CertSrv back to the values they had before, without reloading the rest of IIS. The IIS configuration as it was before the change is copied in the backup folder (applicationHost.config), for reference.'
            RiskLevel      = 'Medium: people and tools that use Web Enrollment over plain HTTP, or a client that cannot send Extended Protection (channel binding), can no longer sign in there; the script refuses when HTTPS does not answer.'
            RestartImpact  = 'None: IIS applies both settings to /CertSrv by itself within a few seconds; nothing restarts.'
            ProvenOn       = '2026-12-23'
            Proof          = @{ Session = 'LAB-7'; Injected = '2026-12-23'; Detected = '2026-12-23'; Fixed = '2026-12-23'; Verified = '2026-12-23'; Undone = '2026-12-23'; UndoHow = 'from a window that is not elevated (a standard account, on another IIS server) it refused with exit code 1 before it read anything; fixed (exit 0, the IIS configuration hash-equal to the state before the fault); a second run said nothing to do (exit 0); the printed undo line gave the fault back hash-equal; fixed again (exit 0); final runs of both accounts equal to the baseline'; History = 'LAB-7 (owner decision D108): it now says first when the window is not elevated; one cycle passed.'; Commit = '65b446e68ed44a815412cd52d7c0c5b13a3716d2'; ProvenHash = '7bfaad5752693b060503199e4b2b7c5b3b80b9a112a96ed3f52159422a67c4ff'; TextHash = '7bfaad5752693b060503199e4b2b7c5b3b80b9a112a96ed3f52159422a67c4ff' }
            Script         = @'
<#
Fix: Web Enrollment (/certsrv) accepts Windows sign-in (NTLM or Negotiate) over plain HTTP (the "ESC8" pattern): an attacker who makes a
computer or a domain controller authenticate to it can relay that sign-in and enroll a certificate as that account (fix script RP-16).
Run ON THE WEB ENROLLMENT HOST (often the CA host) in an elevated Windows PowerShell 5.1 window, as a local administrator. A working HTTPS
binding with a trusted certificate must exist first.
Example: .\Fix-WebEnrollmentRequireSsl.ps1

Why the fault happens: "Require SSL" was cleared on /certsrv (often because HTTPS was broken), so the site answers with a Windows sign-in
challenge over HTTP; Extended Protection is off unless someone turned it on.
Why the fix works: with "Require SSL" IIS answers HTTP with 403.4 before any sign-in, and Extended Protection (Required) on Windows
Authentication binds the sign-in to the TLS channel, so a relayed sign-in is refused. Microsoft's guidance (KB5005413) is HTTPS with
Extended Protection, or removing Web Enrollment if nobody uses it.
Safety: only /CertSrv of the site named; nothing changes when both settings are right already; refused when the site has no /CertSrv folder
(Web Enrollment is not on this server), when it has no https binding, or when HTTPS does not answer on this host (requiring SSL then would
only make Web Enrollment unusable).
Security tools: the script runs appcmd.exe to change IIS settings on a CA host; that is expected.
Backup: %ProgramData%\MSPKI-HealthCheck\Backups\RP-16-<time> (or -BackupPath), with access for Administrators and SYSTEM only: a copy of
the IIS configuration (applicationHost.config) and the two old values; nothing is written to IIS's own backup store.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the backup folder the script printed holds
the IIS configuration before the change, and the printed undo line sets both settings back).
Undo: the script prints the exact command at the end ("Undo: ..."): it sets both settings back to the values they had before.
#>
[CmdletBinding()]
param(
    # The IIS web site that hosts /CertSrv.
    [string]$SiteName = 'Default Web Site',
    # Folder for the copy of the IIS configuration and the record of the old settings (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-16-{0:yyyyMMdd-HHmmss}' -f (Get-Date))),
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
$ac = Join-Path $env:windir 'System32\inetsrv\appcmd.exe'
if (-not (Test-Path $ac)) { Exit-Result 1 'Result: not fixed - IIS (appcmd.exe) is not on this computer: run the script on the Web Enrollment host. Nothing was changed.' }
$loc = '{0}/CertSrv' -f $SiteName
$win = 'system.webServer/security/authentication/windowsAuthentication'
$fqdn = [Net.Dns]::GetHostEntry($env:COMPUTERNAME).HostName
function Get-Answer([string]$Url) {
    $r = [Net.HttpWebRequest]::Create($Url); $r.Proxy = $null; $r.UseDefaultCredentials = $false; $r.Timeout = $TimeoutSeconds * 1000; $r.AllowAutoRedirect = $false
    try { $resp = $r.GetResponse(); $o = @{ Code = [int]$resp.StatusCode; Auth = [string]$resp.Headers['WWW-Authenticate'] }; $resp.Close(); return $o }
    catch [Net.WebException] { if ($_.Exception.Response) { $x = $_.Exception.Response; return @{ Code = [int]$x.StatusCode; Auth = [string]$x.Headers['WWW-Authenticate'] } } return @{ Code = -1; Auth = '' } }
}
function Get-Ssl { $v = [string](& $ac list config $loc /section:access /text:sslFlags); if ($LASTEXITCODE -ne 0) { return $null }; if (-not $v.Trim()) { return 'None' }; return $v.Trim() }
function Get-Epa {
    $x = [xml]((& $ac list config $loc /section:$win /config:* /xml) -join "`n")
    $n = $x.SelectSingleNode('//extendedProtection')
    if ($null -eq $n -or -not $n.GetAttribute('tokenChecking')) { return 'None' }
    return $n.GetAttribute('tokenChecking')
}
function Get-Literal([string]$s) { "'" + $s.Replace("'", "''") + "'" }
# 1. Precheck (read-only): /CertSrv exists; its two settings; the site has an https binding and HTTPS answers here; what is not right yet.
# The whole list of IIS folders is read: asked for one folder by its name, appcmd answers for the site's root when that folder does not exist.
$folders = @(& $ac list vdir /text:vdir.name | ForEach-Object { ([string]$_).TrimEnd('/') })
if ($folders -notcontains $loc) { Exit-Result 1 ('Result: not fixed - the web site {0} on this server has no /CertSrv folder: Web Enrollment is not installed here. Run the script on the server that the health check named. Nothing was changed.' -f $SiteName) }
$ssl = Get-Ssl
if ($null -eq $ssl) { Exit-Result 1 ('Result: not fixed - the settings of {0} could not be read. Nothing was changed.' -f $loc) }
$epa = Get-Epa
Write-Output ('Before: {0}: sslFlags {1}; Extended Protection {2}; http://{3}/certsrv/ answers {4}' -f $loc, $ssl, $epa, $fqdn, (Get-Answer ('http://{0}/certsrv/' -f $fqdn)).Code)
$needSsl = ($ssl -notmatch '\bSsl\b')
$needEpa = ($epa -ne 'Require')
if (-not $needSsl -and -not $needEpa) { Exit-Result 0 'Result: nothing to do - SSL is required and Extended Protection is Required on /CertSrv.' }
if ([string](& $ac list site $SiteName /text:bindings) -notmatch 'https/') { Exit-Result 1 ('Result: not fixed - the site {0} has no https binding: add HTTPS with a trusted certificate first. Nothing was changed.' -f $SiteName) }
$https = Get-Answer ('https://{0}/certsrv/' -f $fqdn)
if ($https.Code -lt 0) { Exit-Result 1 'Result: not fixed - HTTPS does not answer on this host with a trusted certificate: repair the HTTPS binding first (requiring SSL now would make Web Enrollment unusable). Nothing was changed.' }
# 2. Backup: a copy of the IIS configuration and the two old values, in the backup folder.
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
('sslFlags={0}' -f $ssl), ('extendedProtection.tokenChecking={0}' -f $epa) | Out-File (Join-Path $BackupPath 'webenroll-before.txt')
if (-not (Test-Path (Join-Path $BackupPath 'applicationHost.config')) -or -not (Test-Path (Join-Path $BackupPath 'webenroll-before.txt'))) { Exit-Result 1 'Result: not fixed - the backup could not be written; nothing was changed.' }
Write-Output ('Backup written to {0}' -f $BackupPath)
$undo = ('Undo: & {0} set config {1} /section:access /sslFlags:"{2}" /commit:apphost; & {0} set config {1} -section:{3} /extendedProtection.tokenChecking:"{4}" /commit:apphost' -f (Get-Literal $ac), (Get-Literal $loc), $ssl, $win, $epa)
# 3. Change: Require SSL and Extended Protection (Required) on /CertSrv only.
$changed = $true
if ($needSsl) { & $ac set config $loc /section:access /sslFlags:"Ssl, Ssl128" /commit:apphost | Out-Null; if ($LASTEXITCODE -ne 0) { Exit-Result 2 ('Result: stopped partway - IIS did not accept "Require SSL" on {0}. Put the old values back with the undo line below; the IIS configuration as it was is in {1}.' -f $loc, $BackupPath) } }
if ($needEpa) { & $ac set config $loc -section:$win /extendedProtection.tokenChecking:"Require" /commit:apphost | Out-Null; if ($LASTEXITCODE -ne 0) { Exit-Result 2 ('Result: stopped partway - IIS did not accept Extended Protection (Required) on {0}. Put the old values back with the undo line below; the IIS configuration as it was is in {1}.' -f $loc, $BackupPath) } }
# 4. Verify: both settings read back; HTTP answers 403 without a sign-in challenge; HTTPS still answers.
Start-Sleep -Seconds 5
$h = Get-Answer ('http://{0}/certsrv/' -f $fqdn); $s = Get-Answer ('https://{0}/certsrv/' -f $fqdn)
$ssl2 = Get-Ssl; $epa2 = Get-Epa
Write-Output ('After: sslFlags {0}; Extended Protection {1}; HTTP /certsrv/ answers {2}, sign-in offered over HTTP: {3}; HTTPS /certsrv/ answers {4}' -f $ssl2, $epa2, $h.Code, $(if ($h.Auth) { $h.Auth } else { 'none' }), $s.Code)
if ($ssl2 -notmatch '\bSsl\b' -or $epa2 -ne 'Require' -or $h.Auth -or $h.Code -ne 403 -or $s.Code -lt 0) { Exit-Result 2 ('Result: stopped partway - HTTP answers {0}{1}, HTTPS {2}; settings {3} / {4}. Put the old values back with the undo line below; the IIS configuration as it was is in {5}.' -f $h.Code, $(if ($h.Auth) { ' with a sign-in challenge' } else { '' }), $s.Code, $ssl2, $epa2, $BackupPath) }
Exit-Result 0 'Result: fixed - Web Enrollment no longer accepts a Windows sign-in over plain HTTP, and over HTTPS the sign-in is bound to the TLS channel.'
'@
        },
        @{
            Id             = 'RP-18'
            Title          = 'Start the Online Responder service'
            ScriptName     = 'Fix-OcspService.ps1'
            State          = 'Offerable'
            StateWhy       = ''
            Repairs        = 'ocsp-service-stopped'
            Class          = 'Repair'
            AppliesTo      = @(
                @{ Category = 'OCSP'; StatusCode = 'HTTP_500'; Topic = 'OCSP_ERROR_STATUS' },
                @{ Category = 'OCSP'; StatusCode = 'SERVICE_FAILING'; Topic = 'OCSP_ERROR_STATUS' }
            )
            HostFrom       = @{ Field = 'Target'; Pattern = '^([A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+)$' }
            WhyItHappens   = 'The Online Responder runs as the Windows service OCSPSvc behind the IIS application /ocsp. When the service is stopped (maintenance, a failed update, a manual stop), IIS still accepts the connection but the /ocsp application cannot get an answer from the service, so every OCSP request fails (HTTP 500 or an empty answer).'
            WhyTheFixWorks = 'Starting the service lets the ISAPI extension hand requests to the responder again; the service reloads its revocation configurations at start.'
            Safety         = 'The script changes nothing when the service runs, waits up to 30 seconds for a service that is starting or stopping, and refuses a service that is DISABLED or PAUSED (a responder switched off on purpose). It changes no setting. Every path ends with a Result line. Security tools: it starts a service on a PKI server; that is expected. Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.'
            RightsNeeded   = 'Local administrator on the OCSP host.'
            WhereToRun     = 'On the OCSP host named in the finding, in an elevated Windows PowerShell 5.1 window.'
            Parameters     = @(
                @{ Name = 'BackupPath'; Required = $false; Default = '(Join-Path $env:ProgramData (''MSPKI-HealthCheck\Backups\RP-18-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Description = 'Folder for the record of the service state before the change. Delete it when no longer needed (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).' }
            )
            HowToVerify    = 'The script ends with "Result: fixed" only after it has checked that OCSPSvc runs and that every revocation configuration reports error code 0; a second run says "Result: nothing to do". Then run the health check as an administrator: the Fail "returns an error to a valid OCSP request" is gone.'
            HowToUndo      = 'Run the line the script printed after "Undo:" (Stop-Service OCSPSvc), only if the responder must be off on purpose.'
            RiskLevel      = 'Low: it starts a stopped service and changes no setting; a disabled service is refused.'
            RestartImpact  = 'None: the service was not running; starting it took about 6 seconds in the lab.'
            ProvenOn       = '2026-12-10'
            Proof          = @{ Session = 'NIGHT-3'; Injected = '2026-12-10'; Detected = '2026-12-10'; Fixed = '2026-12-10'; Verified = '2026-12-10'; Undone = '2026-12-10'; UndoHow = 'on the legacy root CA host: refused with exit code 1 and nothing changed on a computer without the Online Responder; fixed (exit 0, every revocation configuration 0x0); the printed undo line run (exit 0, the service stopped, the configurations 0x80070648), the fault back; fixed again (exit 0); a second run said nothing to do (exit 0); the service Running and Automatic, every configuration 0x0; final runs of both accounts equal to the baseline; backup folders for Administrators and SYSTEM only'; Commit = '1d2b16ee1f572414685437dd26a545a682bb0306'; ProvenHash = '49b62f43c3a8800aa3f5ef1c915b4a0bc18fcaba827d988b2fa266aa3147e035'; TextHash = '28d83df8f9e1588b7e01a020e24f5e87688e8c868193d4687b27a3799ef54794' }
            Script         = @'
<#
Fix: the Online Responder service (OCSPSvc) is stopped on an OCSP host, so every OCSP request fails and clients fall back to CRLs
(slower, or failing where CRLs are not reachable) (fix script RP-18).
Run ON THE OCSP HOST in an elevated Windows PowerShell 5.1 window, as a local administrator.
Example: .\Fix-OcspService.ps1

Why the fault happens: the Online Responder runs as the Windows service OCSPSvc behind the IIS application /ocsp. When the service is
stopped (maintenance, a failed update, a manual stop), IIS still accepts the connection but the /ocsp application cannot get an answer
from the service, so every OCSP request fails (HTTP 500 or an empty answer).
Why the fix works: starting the service lets the ISAPI extension hand requests to the responder again; the service reloads its
revocation configurations at start.
Safety: the script changes nothing when the service runs; it waits up to 30 seconds for a service that is starting or stopping; it refuses
a service that is DISABLED or PAUSED (a responder switched off on purpose); every path ends with a Result line.
Security tools: the script starts a service on a PKI server; that is expected.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the printed undo line stops the service
again).
Undo: the script prints the exact command at the end ("Undo: ..."); run it only if the responder must be off on purpose.
#>
[CmdletBinding()]
param(
    # Folder for the record of the service state before the change (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-18-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))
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
# 1. Precheck (read-only).
$s = Get-Service OCSPSvc -ErrorAction SilentlyContinue
if ($null -eq $s) { Exit-Result 1 'Result: not fixed - this computer has no Online Responder (OCSPSvc): run the script on the OCSP host named in the finding. Nothing was changed.' }
$start = (Get-CimInstance Win32_Service -Filter "Name='OCSPSvc'").StartMode
Write-Output ('Before: OCSPSvc {0}, start mode {1}' -f $s.Status, $start)
# A service that is starting or stopping is given 30 seconds to settle first (every path ends with a Result line).
if ([string]$s.Status -match 'Pending') {
    $deadline = (Get-Date).AddSeconds(30)
    do { Start-Sleep -Seconds 2; $s = Get-Service OCSPSvc } while ([string]$s.Status -match 'Pending' -and (Get-Date) -lt $deadline)
    Write-Output ('Settled: OCSPSvc {0}' -f $s.Status)
    if ([string]$s.Status -match 'Pending') { Exit-Result 1 ('Result: not fixed - OCSPSvc stays {0} after 30 seconds: see the Application log (source Microsoft-Windows-OnlineRevocationServices). Nothing was changed.' -f $s.Status) }
}
if ($s.Status -eq 'Running') { Exit-Result 0 'Result: nothing to do - the service already runs.' }
if ($s.Status -eq 'Paused') { Exit-Result 1 'Result: not fixed - OCSPSvc is PAUSED, which someone did on purpose: resume it with Resume-Service OCSPSvc if the responder must answer. Nothing was changed.' }
if ($start -eq 'Disabled') { Exit-Result 1 'Result: not fixed - OCSPSvc is DISABLED, which is usually on purpose. Nothing was changed; enable it yourself only if the responder must run.' }
# 2. Backup (a record of the state).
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
('Status={0}; StartMode={1}' -f $s.Status, $start) | Out-File (Join-Path $BackupPath 'ocspsvc-before.txt')
if (-not (Test-Path (Join-Path $BackupPath 'ocspsvc-before.txt'))) { Exit-Result 1 'Result: not fixed - the backup could not be written; nothing was changed.' }
Write-Output ('Backup written to {0}' -f $BackupPath)
$undo = 'Undo: Stop-Service -Name OCSPSvc'
# 3. Change.
$changed = $true
try { Start-Service OCSPSvc } catch { Exit-Result 2 ('Result: stopped partway - OCSPSvc could not be started ({0}): see the Application log (source Microsoft-Windows-OnlineRevocationServices).' -f $_.Exception.Message) }
$deadline = (Get-Date).AddSeconds(60)
do { Start-Sleep -Seconds 2 } while ((Get-Service OCSPSvc).Status -ne 'Running' -and (Get-Date) -lt $deadline)
Start-Sleep -Seconds 3
# 4. Verify.
# A bare GET of /ocsp/ answers 500 even when the responder works (it is not an OCSP request), so the check is the responder's own state:
# each revocation configuration must report error code 0.
$bad = 0
$states = @()
try {
    $a = New-Object -ComObject CertAdm.OCSPAdmin
    $a.GetConfiguration($env:COMPUTERNAME, $true)
    $states = @(foreach ($c in $a.OCSPCAConfigurationCollection) { if ([int64]$c.ErrorCode -ne 0) { $bad++ }; '{0}: error code 0x{1:x}' -f $c.Identifier, [int64]$c.ErrorCode })
}
catch { Exit-Result 2 ('Result: stopped partway - OCSPSvc is {0}, but its revocation configurations could not be read ({1}): open Online Responder Management to check them.' -f (Get-Service OCSPSvc).Status, $_.Exception.Message) }
Write-Output ('After: OCSPSvc {0}; revocation configurations: {1}' -f (Get-Service OCSPSvc).Status, ($states -join '; '))
if ((Get-Service OCSPSvc).Status -ne 'Running') { Exit-Result 2 ('Result: stopped partway - OCSPSvc did not start: see the Application log (source Microsoft-Windows-OnlineRevocationServices). The state before the change is in {0}.' -f $BackupPath) }
if ($bad -gt 0) { Exit-Result 2 ('Result: stopped partway - the service runs but {0} revocation configuration(s) report an error: open Online Responder Management for the reason.' -f $bad) }
Exit-Result 0 'Result: fixed - the Online Responder runs and every revocation configuration is healthy.'
'@
        },
        @{
            Id             = 'RP-19'
            Title          = 'Start the Online Responder''s IIS application pool'
            ScriptName     = 'Fix-OcspAppPool.ps1'
            State          = 'Offerable'
            StateWhy       = ''
            Repairs        = 'ocsp-pool-stopped'
            Class          = 'Repair'
            AppliesTo      = @(
                @{ StatusCode = 'SERVICE_FAILING'; Topic = 'OCSP_UNAVAILABLE' }
            )
            WhyItHappens   = 'The responder''s address (http://<host>/ocsp) is served by IIS from the application pool OCSPISAPIAppPool. When that pool is stopped (by hand, or by rapid-fail protection after repeated crashes) or the web site is stopped, the address answers HTTP 503 or does not answer at all, so no client gets an OCSP answer although the Online Responder service itself runs.'
            WhyTheFixWorks = 'Starting the pool (and the site) makes IIS route /ocsp requests to the responder again.'
            Safety         = 'The script only starts what is stopped and changes no setting. A pool or site that is still starting or stopping gets 60 seconds to settle; otherwise nothing is changed (this pool can take more than a minute to stop: then run the script again). Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.'
            RightsNeeded   = 'Local administrator on the OCSP host.'
            WhereToRun     = 'On the OCSP host named in the finding, in an elevated Windows PowerShell 5.1 window.'
            HostFrom       = @{ Field = 'Target'; Pattern = '^([A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+)$' }
            Parameters     = @(
                @{ Name = 'PoolName'; Required = $false; Default = '''OCSPISAPIAppPool'''; Description = 'The IIS application pool of the Online Responder (OCSPISAPIAppPool is the name setup gives it).' },
                @{ Name = 'SiteName'; Required = $false; Default = '''Default Web Site'''; Description = 'The IIS web site that hosts /ocsp.' },
                @{ Name = 'BackupPath'; Required = $false; Default = '(Join-Path $env:ProgramData (''MSPKI-HealthCheck\Backups\RP-19-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Description = 'Folder for the copy of the IIS configuration and the record of the state before the change (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).' },
                @{ Name = 'TimeoutSeconds'; Required = $false; Default = '15'; Description = 'Time limit in seconds for the local test request.' }
            )
            HowToVerify    = 'The script ends with "Result: fixed" only after its own check passes; a second run says "Result: nothing to do". It checks that pool and site run and that /ocsp/ no longer answers 503. Then run the health check: the OCSP findings "answers HTTP 503 (service unavailable)" are gone.'
            HowToUndo      = 'Stop-WebAppPool OCSPISAPIAppPool (only for a test; the pool can take more than a minute to stop).'
            RiskLevel      = 'Low: it only starts what is stopped (it waits for a pool that is still stopping) and changes no setting.'
            RestartImpact  = 'None: the pool was not running; starting it took about 4 seconds in the lab.'
            ProvenOn       = '2026-12-09'
            Proof          = @{ Session = 'FIX-13'; Injected = '2026-12-09'; Detected = '2026-12-09'; Fixed = '2026-12-09'; Verified = '2026-12-09'; Undone = '2026-12-09'; UndoHow = 'Stop-WebAppPool (the HowToUndo, the same action as the inject; about 72 s to stop), then the script again (exit 0); a second run said nothing to do (exit 0); backup only in its folder under %ProgramData% (a copy of applicationHost.config and the state before) for Administrators and SYSTEM only; nothing new in IIS''s own backup store after any run'; Commit = '977d5364bd499714b0c26b5571d9ed2e29de4c03'; ProvenHash = 'b4c5ecf4b876921f62c2456e5d61b3990db1b2007539a672554aff54e7a7d072'; TextHash = '8f860fbe9865cb3e288efd3055426313a69b598fc51893c037e6fa4f29aae927' }
            Script         = @'
<#
Fix: the IIS application pool of the Online Responder (or its web site) is stopped on an OCSP host, so its address answers HTTP 503 or
nothing (fix script RP-19).
Run ON THE OCSP HOST in an elevated Windows PowerShell 5.1 window, as a local administrator.
Example: .\Fix-OcspAppPool.ps1   (defaults: pool OCSPISAPIAppPool, site Default Web Site)

Why the fault happens: the responder's address (http://<host>/ocsp) is served by IIS from the application pool OCSPISAPIAppPool. When
that pool is stopped (by hand, or by rapid-fail protection after repeated crashes) or the web site is stopped, the address answers
HTTP 503 or does not answer at all, so no client gets an OCSP answer although the Online Responder service itself runs.
Why the fix works: starting the pool (and the site) makes IIS route /ocsp requests to the responder again.
Safety: the script only starts what is stopped; it changes no setting. A pool or site that is still starting or stopping is given 60
seconds to settle; if it does not, nothing is changed (this pool can take more than a minute to stop: then run the script again).
After a start the script waits up to 60 seconds for both to be Started.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the state before the change is in
the backup folder the script printed).
Backup: %ProgramData%\MSPKI-HealthCheck\Backups\RP-19-<time> (or -BackupPath), with access for Administrators and SYSTEM only: a copy of
the IIS configuration (applicationHost.config) and the state before the change; nothing is written to IIS's own backup store.
Undo: Stop-WebAppPool OCSPISAPIAppPool (only if the responder must be off on purpose).
#>
[CmdletBinding()]
param(
    # The IIS application pool of the Online Responder (OCSPISAPIAppPool is the name setup gives it).
    [string]$PoolName = 'OCSPISAPIAppPool',
    # The IIS web site that hosts /ocsp.
    [string]$SiteName = 'Default Web Site',
    # Folder for the copy of the IIS configuration and the record of the state before the change (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-19-{0:yyyyMMdd-HHmmss}' -f (Get-Date))),
    # Time limit in seconds for the local test request.
    [int]$TimeoutSeconds = 15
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
function Get-UrlStatus([string]$Url) {
    $r = [Net.HttpWebRequest]::Create($Url); $r.Proxy = $null; $r.UseDefaultCredentials = $false; $r.Timeout = $TimeoutSeconds * 1000; $r.AllowAutoRedirect = $false
    try { $resp = $r.GetResponse(); $c = [int]$resp.StatusCode; $resp.Close(); return $c }
    catch [Net.WebException] { if ($_.Exception.Response) { return [int]$_.Exception.Response.StatusCode } return -1 }
}
function Get-IisState([string]$Kind) {
    try { if ($Kind -eq 'pool') { return [string](Get-WebAppPoolState -Name $PoolName).Value }; return [string](Get-WebsiteState -Name $SiteName).Value }
    catch { return 'Unknown' }
}
# Reads the state every 2 seconds, for up to 60 seconds, until it is one of the wanted ones; returns the last state read.
function Wait-IisState([string]$Kind, [string[]]$Wanted) {
    $now = Get-IisState $Kind
    for ($i = 0; $i -lt 30 -and $Wanted -notcontains $now; $i++) { Start-Sleep -Seconds 2; $now = Get-IisState $Kind }
    return $now
}
function Format-Answer([int]$Code) { if ($Code -lt 0) { return 'no answer' }; return ('HTTP {0}' -f $Code) }
$ocsp = 'http://localhost/ocsp/'
# 1. Precheck (read-only).
if (-not (Test-Path ('IIS:\AppPools\{0}' -f $PoolName))) { Exit-Result 1 ('Result: not fixed - no application pool {0}: run the script on the OCSP host, or give -PoolName. Nothing was changed.' -f $PoolName) }
if (-not (Test-Path ('IIS:\Sites\{0}' -f $SiteName))) { Exit-Result 1 ('Result: not fixed - no web site {0} on this server: give -SiteName. Nothing was changed.' -f $SiteName) }
$settled = @('Started', 'Stopped')
$pool = Wait-IisState 'pool' $settled
if ($settled -notcontains $pool) { Exit-Result 1 ('Result: not fixed - the application pool {0} was still not Started or Stopped after 60 seconds (state: {1}), so nothing was changed: wait a minute and run the script again.' -f $PoolName, $pool) }
$site = Wait-IisState 'site' $settled
if ($settled -notcontains $site) { Exit-Result 1 ('Result: not fixed - the web site {0} was still not Started or Stopped after 60 seconds (state: {1}), so nothing was changed: wait a minute and run the script again.' -f $SiteName, $site) }
Write-Output ('Before: pool {0} {1}; site {2} {3}; GET /ocsp/ -> {4}' -f $PoolName, $pool, $SiteName, $site, (Format-Answer (Get-UrlStatus $ocsp)))
if ($pool -eq 'Started' -and $site -eq 'Started') { Exit-Result 0 'Result: nothing to do - pool and site already run.' }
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
('Pool={0}; Site={1}' -f $pool, $site) | Out-File (Join-Path $BackupPath 'state-before.txt')
if (-not (Test-Path (Join-Path $BackupPath 'applicationHost.config')) -or -not (Test-Path (Join-Path $BackupPath 'state-before.txt'))) { Exit-Result 1 'Result: not fixed - the backup could not be written; nothing was changed.' }
Write-Output ('Backup written to {0}' -f $BackupPath)
# 3. Change. A start that IIS refuses is not shown as an error: the states read below say what happened.
if ($site -ne 'Started') { $changed = $true; try { Start-Website -Name $SiteName } catch { Write-Output 'IIS did not accept the start of the web site.' } }
if ($pool -ne 'Started') { $changed = $true; try { Start-WebAppPool -Name $PoolName } catch { Write-Output 'IIS did not accept the start of the application pool.' } }
# 4. Verify: both started, and /ocsp/ handed to the responder (a bare GET of /ocsp/ is not an OCSP request: any answer but 503 or no
# answer means IIS hands it to the responder).
$site = Wait-IisState 'site' @('Started')
$pool = Wait-IisState 'pool' @('Started')
if ($site -ne 'Started' -or $pool -ne 'Started') { Exit-Result 2 ('Result: stopped partway - after waiting 60 seconds the web site is {0} and the application pool is {1}: see the System log (source WAS). The state before the change is in {2}.' -f $site, $pool, $BackupPath) }
Start-Sleep -Seconds 3
$code = Get-UrlStatus $ocsp
Write-Output ('After: pool {0}; site {1}; GET /ocsp/ -> {2}' -f (Get-IisState 'pool'), (Get-IisState 'site'), (Format-Answer $code))
if ($code -eq 503 -or $code -lt 0) { Exit-Result 2 ('Result: stopped partway - pool and site run, but /ocsp/ still gives {0}: if the pool stopped again, see the System log (source WAS). The state before the change is in {1}.' -f (Format-Answer $code), $BackupPath) }
Exit-Result 0 'Result: fixed - IIS hands OCSP requests to the responder again.'
'@
        },
        @{
            Id             = 'RP-20'
            Title          = 'Publish a CRL again when its file is missing from the web publication folder (HTTP 404)'
            ScriptName     = 'Fix-WebCrlMissing.ps1'
            State          = 'Offerable'
            StateWhy       = ''
            Repairs        = 'crl-file-missing-on-web'
            Class          = 'Repair'
            AppliesTo      = @(
                @{ StatusCode = 'HTTP_404'; Topic = 'HTTP_NOT_FOUND'; Category = 'CDP' }
            )
            WhyItHappens   = 'The file was deleted or never copied, or the CA writes its CRLs to a different folder than the one the web server serves. A CA only rewrites a publication file when it publishes a CRL (weekly for a base CRL), so a deleted file stays missing. Clients that cannot use LDAP (not domain-joined, devices, other forests) then fail revocation checking.'
            WhyTheFixWorks = 'When the CA''s publication list contains a file or share location that the web server serves (flag 1, and 64 for delta CRLs), publishing a CRL now makes the CA write fresh base and delta files there. Nothing else changes: a new CRL with the next number is what the CA would publish anyway at its next period.'
            Safety         = 'The script acts only when the address answers 404, its file name belongs to this CA, the CA runs and answers (it waits up to 60 seconds for a CA that is starting), and the CA publishes to a share or folder besides its own CertEnroll folder; otherwise it stops without a change and says why. An address that answers 200 needs nothing; any other answer (none, 403, 500) is not a missing file and is refused. Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.'
            RightsNeeded   = 'CA administrator ("Manage CA") and local administrator on the CA host.'
            WhereToRun     = 'On the CA host whose CRL the address names, in an elevated Windows PowerShell 5.1 window.'
            Parameters     = @(
                @{ Name = 'CrlUrl'; FillFrom = @{ Field = 'Endpoint'; Pattern = '^(http://[^\s''"]+\.crl)$' }; Required = $true; Default = ''; Description = 'The HTTP CRL address that answers 404, from the finding.' },
                @{ Name = 'BackupPath'; Required = $false; Default = '(Join-Path $env:ProgramData (''MSPKI-HealthCheck\Backups\RP-20-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Description = 'Folder for a copy of the CA''s current CRL files before the new publication (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).' },
                @{ Name = 'TimeoutSeconds'; Required = $false; Default = '15'; Description = 'Time limit in seconds for each test request.' }
            )
            HowToVerify    = 'The script ends with "Result: fixed" only after its own check passes; a second run says "Result: nothing to do". It checks that the address answers HTTP 200 after the CA published. Then run the health check: the Fail "The CRL could not be downloaded: HTTP 404" is gone.'
            HowToUndo      = 'A published CRL is not taken back and needs no undo (the CA''s previous CRL files are in the backup folder). To put the missing-file state back for a test, move the file out of the web folder again.'
            RiskLevel      = 'Low: the CA publishes a new CRL with the next number, which it would do anyway at its next period; nothing else changes.'
            RestartImpact  = 'None: no service restarts; the publication took about 4 seconds in the lab.'
            ProvenOn       = '2026-12-14'
            Proof          = @{ Session = 'FIX-4B'; Injected = '2026-12-14'; Detected = '2026-12-14'; Fixed = '2026-12-14'; Verified = '2026-12-14'; Undone = '2026-12-14'; UndoHow = 'the base CRL file of the modern sub CA moved out of the web folder: Fail HTTP_404 with the confirmed cause, both accounts; refused with exit code 1 and nothing changed on a computer without Certificate Services and for another CA''s file name; the reworded refusal (a CA that publishes to no share or folder) seen on the legacy root CA, with the script cut off before its backup step; fixed (exit 0, the one CRL publication the owner authorised for this cycle); a second run said nothing to do (exit 0); the HowToUndo (the file moved out of the web folder again, the address 404), then the same file moved back (hash-equal, 200); fixing again would publish a second CRL and was not run; final runs of both accounts equal to the baseline; backup folder for Administrators and SYSTEM only'; Commit = '73202b137081d23e355d86d58ad35cea0506b874'; ProvenHash = '54e0f47490df97ad68397c9c1668ee3b7663ec2313cdf8f0b926e9e2887636df'; TextHash = '54e0f47490df97ad68397c9c1668ee3b7663ec2313cdf8f0b926e9e2887636df' }
            Script         = @'
<#
Fix: a CRL (or delta CRL) that a CA names in its certificates is missing from the web folder: the HTTP address answers 404 (fix script RP-20).
Run ON THE CA HOST in an elevated Windows PowerShell 5.1 window, as a CA administrator ("Manage CA").
Example: .\Fix-WebCrlMissing.ps1 -CrlUrl http://pki.corp.example.test/pki/Example-Sub-CA2.crl

Why the fault happens: the file was deleted or never copied, or the CA writes its CRLs to a different folder than the one the web
server serves. A CA only rewrites a publication file when it publishes a CRL (weekly for a base CRL), so a deleted file stays missing.
Clients that cannot use LDAP (not domain-joined, devices, other forests) then fail revocation checking.
Why the fix works: when the CA's publication list contains a file or share location that the web server serves (flag 1, and 64 for
delta CRLs), publishing a CRL now makes the CA write fresh base and delta files there. Nothing else changes: a new CRL with the next
number is what the CA would publish anyway at its next period.
Safety: the script acts only when the address answers 404, its file name belongs to this CA, the CA runs and answers, and the CA
publishes to a share or folder besides its own CertEnroll folder; otherwise it stops without a change and says why. An address that
answers 200 needs nothing; any other answer (none, 403, 500) is not a missing file and is refused.
Backup: %ProgramData%\MSPKI-HealthCheck\Backups\RP-20-<time> (or -BackupPath), with access for Administrators and SYSTEM only: a copy of
the CA's current CRL files.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the CA was asked to publish but the
address does not serve the file yet; the CA's previous CRL files are in the backup folder the script printed).
Undo: a published CRL cannot be taken back, and nothing needs to be: the CA's previous CRL files are kept in the backup folder. To put
back the missing-file state for a test, move the file out of the web folder again.
#>
[CmdletBinding()]
param(
    # The HTTP CRL address that answers 404, from the finding.
    [Parameter(Mandatory = $true)][string]$CrlUrl,
    # Folder for a copy of the CA's current CRL files before the new publication (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-20-{0:yyyyMMdd-HHmmss}' -f (Get-Date))),
    # Time limit in seconds for each test request.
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
# Certificate Services: its state is read every 2 seconds for up to 60 seconds, and before the publication the CA itself is asked every
# 2 seconds for up to 60 seconds (a CA that is still starting cannot publish).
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
function Get-UrlStatus([string]$Url) {
    $r = [Net.HttpWebRequest]::Create($Url); $r.Proxy = $null; $r.UseDefaultCredentials = $false; $r.Timeout = $TimeoutSeconds * 1000; $r.AllowAutoRedirect = $false
    try { $resp = $r.GetResponse(); $code = [int]$resp.StatusCode; $resp.Close(); return $code }
    catch [Net.WebException] { if ($_.Exception.Response) { return [int]$_.Exception.Response.StatusCode } return -1 }
}
# 1. Precheck (read-only).
if ($null -eq (Get-Service -Name CertSvc -ErrorAction SilentlyContinue)) { Exit-Result 1 'Result: not fixed - this computer has no Certificate Services: run the script on the CA host whose CRL is missing. Nothing was changed.' }
$before = Get-UrlStatus $CrlUrl
if ($before -eq 200) { Exit-Result 0 ('Result: nothing to do - {0} answers 200.' -f $CrlUrl) }
if ($before -ne 404) { Exit-Result 1 ('Result: not fixed - {0} answers {1}, not 404: this script repairs only a file missing from the web folder (no answer, 403 or 500 have other causes; see the finding). Nothing was changed.' -f $CrlUrl, $(if ($before -lt 0) { 'nothing' } else { $before })) }
$active = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration').Active
$cfgKey = "HKLM:\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration\$active"
$fileName = [Uri]::UnescapeDataString(([Uri]$CrlUrl).Segments[-1])
$sanitized = (Get-ItemProperty $cfgKey).CommonName
if (-not $sanitized) { $sanitized = $active }
if (-not $fileName.StartsWith($sanitized, [StringComparison]::OrdinalIgnoreCase)) { Exit-Result 1 ('Result: not fixed - {0} is not a CRL file of this CA ({1}): run the script on the CA that the file name belongs to. Nothing was changed.' -f $fileName, $sanitized) }
$list = @((Get-ItemProperty $cfgKey).CRLPublicationURLs)
$targets = @($list | Where-Object { $_ -match '^(\d+):(\\\\|file:|[A-Za-z]:\\)' -and ([int]$Matches[1] -band 1) -and $_ -notmatch 'CertSrv\\CertEnroll' })
if ($targets.Count -eq 0) { Exit-Result 1 'Result: not fixed - the CA publishes CRLs to no share or folder besides CertEnroll: publishing will not reach the web folder. Copy the file by hand, and add the web folder as a CRL location (properties of the CA, Extensions tab). Nothing was changed.' }
$svcState = Wait-SvcState @('Running', 'Stopped')
if ($svcState -ne 'Running') { Exit-Result 1 ('Result: not fixed - Certificate Services is not running ({0}): start the CA first (RP-01), then run the script again. Nothing was changed.' -f $svcState) }
if (-not (Wait-CaAnswer)) { Exit-Result 1 'Result: not fixed - Certificate Services runs but the CA did not answer within 60 seconds, so it cannot publish: see the Application log (source CertificationAuthority). Nothing was changed.' }
Write-Output ('Before: {0} -> {1}; the CA publishes to: {2}' -f $CrlUrl, $before, ($targets -join ' ; '))
# 2. Backup: the CA's current CRL files (the new publication replaces them in every location).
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
Copy-Item -Path (Join-Path $env:windir 'System32\CertSrv\CertEnroll\*.crl') -Destination $BackupPath
if (@(Get-ChildItem $BackupPath -Filter *.crl).Count -eq 0) { Exit-Result 1 'Result: not fixed - the backup could not be written; nothing was changed.' }
Write-Output ('Backup of the current CRL files written to {0}' -f $BackupPath)
# 3. Change: publish a new base and delta CRL; the CA writes them to every location in its list.
$changed = $true
& certutil.exe -crl | Out-Null
if ($LASTEXITCODE -ne 0) { Exit-Result 2 ('Result: stopped partway - certutil -crl failed with exit code {0} (see the Application log, events 65/66); the CA may or may not have published. The CA''s previous CRL files are in {1}.' -f $LASTEXITCODE, $BackupPath) }
Start-Sleep -Seconds 3
# 4. Verify: the address answers 200 again.
$after = Get-UrlStatus $CrlUrl
Write-Output ('After: {0} -> {1}' -f $CrlUrl, $after)
if ($after -ne 200) { Exit-Result 2 ('Result: stopped partway - the CA published a new CRL, but {0} still answers {1}: the CA writes to a folder the web server does not serve, or it cannot write there (Application log events 65/66). The CA''s previous CRL files are in {2}.' -f $CrlUrl, $after, $BackupPath) }
Exit-Result 0 'Result: fixed - the CA published a new CRL and the address serves it again.'
'@
        },
        @{
            Id             = 'RP-21'
            Title          = 'Serve CRLs and CA certificates with the RFC content types'
            ScriptName     = 'Fix-WebCrlMimeType.ps1'
            State          = 'Offerable'
            StateWhy       = ''
            Repairs        = 'http-content-type-wrong'
            Class          = 'Repair'
            AppliesTo      = @(
                @{ StatusCode = 'CONTENT_WRONG_TYPE'; Topic = 'HTTP_CONTENT_LABEL' }
            )
            WhyItHappens   = 'Someone changed the MIME map of the site or folder (or of the whole server), or the folder was created on a server whose MIME map was customised. RFC 5280 says a server that publishes a CRL over HTTP SHOULD label it application/pkix-crl, and RFC 2585 defines application/pkix-crl and application/pkix-cert. Windows clients ignore the label, but other clients and devices (appliances, Java and OpenSSL-based software) may refuse a CRL labelled text/plain or text/html, so revocation checking fails for them.'
            WhyTheFixWorks = 'A mimeMap at the publication folder''s own location overrides any inherited mapping; IIS then sends the RFC types.'
            Safety         = 'The script changes nothing when the CRL is already served as application/pkix-crl; it changes only the .crl and .crt entries of that one folder, after it has copied the IIS configuration and the folder''s content types into its backup folder. Before any change it checks that the site exists and that the test address lies inside the folder (a mistyped folder would otherwise get a map no address uses). Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.'
            RightsNeeded   = 'Local administrator on the web server.'
            WhereToRun     = 'On the IIS web server that serves the publication folder, in an elevated Windows PowerShell 5.1 window.'
            Parameters     = @(
                @{ Name = 'SitePath'; Required = $true; Default = ''; Description = 'IIS path of the publication folder, for example "Default Web Site/pki".' },
                @{ Name = 'TestUrl'; FillFrom = @{ Field = 'Endpoint'; Pattern = '^(https?://[^\s''"]+\.crl)$' }; Required = $true; Default = ''; Description = 'One .crl address in that folder, from the finding.' },
                @{ Name = 'BackupPath'; Required = $false; Default = '(Join-Path $env:ProgramData (''MSPKI-HealthCheck\Backups\RP-21-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Description = 'Folder for the copy of the IIS configuration and of the folder''s content types taken before the change (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).' },
                @{ Name = 'TimeoutSeconds'; Required = $false; Default = '15'; Description = 'Time limit in seconds for each test request.' }
            )
            HowToVerify    = 'The script ends with "Result: fixed" only after its own check passes; a second run says "Result: nothing to do". It checks that the CRL address is now served as application/pkix-crl. Then run the health check: the Warnings "served with Content-Type text/plain" are gone.'
            HowToUndo      = 'Run the lines the script printed after "Undo:": they put back the content types the folder served before. The IIS configuration as it was before the change is copied in the backup folder (applicationHost.config), for reference.'
            RiskLevel      = 'Low: it changes the .crl and .crt content types of that one folder, after a copy of the IIS configuration.'
            RestartImpact  = 'None: IIS applies the folder setting by itself (about 2 seconds in the lab).'
            ProvenOn       = '2026-12-10'
            Proof          = @{ Session = 'NIGHT-3'; Injected = '2026-12-10'; Detected = '2026-12-10'; Fixed = '2026-12-10'; Verified = '2026-12-10'; Undone = '2026-12-10'; UndoHow = 'on the web server (this computer): refused with exit code 1, no backup and nothing changed for a folder that does not hold the test address and for an unknown site (the first refusal check of this session found the old check let a mistyped folder through: it ended with exit code 2 and a stray location block, now removed; the script was given the folder check and the cycle repeated); fixed (exit 0); the printed undo lines run, the fault back; fixed again (exit 0); a second run said nothing to do (exit 0); the IIS configuration file hash-equal to the copy taken before the cycle; no IIS-store backups; final runs of both accounts equal to the baseline; backup folders for Administrators and SYSTEM only'; Commit = 'b490c27459d89de7c5387ad3411a7028edac6f08'; ProvenHash = '812fb55e28f2e0fcaf21577d3884b2c78ecc1e12d0b11fa29128319d18c59b40'; TextHash = 'd0b8e8e94ae1a05e312f314a2641400478ba5f817bd553537a3e96ad3306f39f' }
            Script         = @'
<#
Fix: a PKI publication folder on IIS serves CRL files (.crl) or CA certificates (.crt) with a wrong Content-Type (fix script RP-21).
Run ON THE WEB SERVER in an elevated Windows PowerShell 5.1 window, as a local administrator. Uses only appcmd.exe (part of IIS).
Example: .\Fix-WebCrlMimeType.ps1 -SitePath "Default Web Site/pki" -TestUrl http://pki.corp.example.test/pki/Example-Sub-CA2.crl

Why the fault happens: someone changed the MIME map of the site or folder (or of the whole server), or the folder was created on a server
whose MIME map was customised. RFC 5280 says a server that publishes a CRL over HTTP SHOULD label it application/pkix-crl,
and RFC 2585 defines application/pkix-crl and application/pkix-cert. Windows clients ignore the label, but other clients and devices
(appliances, Java and OpenSSL-based software) may refuse a CRL labelled text/plain or text/html, so revocation checking fails for them.
Why the fix works: a mimeMap at the publication folder's own location overrides any inherited mapping; IIS then sends the RFC types.
Safety: the script changes nothing when the CRL is already served as application/pkix-crl; it changes only the .crl and .crt entries of
that one folder, after it has copied the IIS configuration and the folder's content types into its backup folder.
Backup: %ProgramData%\MSPKI-HealthCheck\Backups\RP-21-<time> (or -BackupPath), with access for Administrators and SYSTEM only.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (run the printed undo lines; the IIS
configuration as it was is in the printed backup folder).
Undo: the script prints the exact commands at the end ("Undo: ..."): they put back the content types the folder served before.
#>
[CmdletBinding()]
param(
    # IIS path of the publication folder, for example "Default Web Site/pki".
    [Parameter(Mandatory = $true)][string]$SitePath,
    # One .crl address in that folder, from the finding.
    [Parameter(Mandatory = $true)][string]$TestUrl,
    # Folder for the copy of the IIS configuration taken before the change (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-21-{0:yyyyMMdd-HHmmss}' -f (Get-Date))),
    # Time limit in seconds for each test request.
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
$appcmd = Join-Path $env:windir 'System32\inetsrv\appcmd.exe'
if (-not (Test-Path $appcmd)) { Exit-Result 1 'Result: not fixed - appcmd.exe not found: run this on the IIS server that serves the publication folder. Nothing was changed.' }
function Get-ContentType([string]$Url) {
    $r = [Net.HttpWebRequest]::Create($Url); $r.Proxy = $null; $r.UseDefaultCredentials = $false; $r.Timeout = $TimeoutSeconds * 1000
    $resp = $r.GetResponse(); try { return [string]$resp.ContentType } finally { $resp.Close() }
}
$wanted = [ordered]@{ '.crl' = 'application/pkix-crl'; '.crt' = 'application/pkix-cert' }
# 1. Precheck (read-only).
$before = Get-ContentType $TestUrl
Write-Output ('Before: {0} -> Content-Type {1}' -f $TestUrl, $before)
if ($before -eq $wanted['.crl']) { Exit-Result 0 ('Result: nothing to do - {0} is already served as {1}.' -f $TestUrl, $before) }
# The folder must be one this server serves, and the test address must lie inside it: appcmd accepts any path under a site, so a
# mistyped folder would otherwise get a map that no address uses.
$site = ($SitePath -split '/', 2)[0]
$sub = ''; if ($SitePath -match '/') { $sub = '/' + (($SitePath -split '/', 2)[1]).Trim('/') }
$siteOut = & $appcmd list site $site
if ($LASTEXITCODE -ne 0 -or -not $siteOut) { Exit-Result 1 ('Result: not fixed - there is no IIS site "{0}" on this server. Nothing was changed.' -f $site) }
if ($sub -and $sub -ne '/' -and -not ([Uri]$TestUrl).AbsolutePath.StartsWith($sub + '/', [StringComparison]::OrdinalIgnoreCase)) { Exit-Result 1 ('Result: not fixed - the test address {0} is not in the folder {1}, so the change could not be checked. Nothing was changed.' -f $TestUrl, $SitePath) }
$current = & $appcmd list config $SitePath -section:system.webServer/staticContent
if ($LASTEXITCODE -ne 0) { Exit-Result 1 ('Result: not fixed - {0} is not an IIS path on this server. Nothing was changed.' -f $SitePath) }
# 2. Backup: a copy of the IIS configuration and of the folder's content types, in the backup folder.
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
($current -join "`r`n") | Out-File (Join-Path $BackupPath 'staticContent-before.txt')
if (-not (Test-Path (Join-Path $BackupPath 'applicationHost.config')) -or -not (Test-Path (Join-Path $BackupPath 'staticContent-before.txt'))) { Exit-Result 1 'Result: not fixed - the backup could not be written; nothing was changed.' }
Write-Output ('Backup written to {0}' -f $BackupPath)
# The undo, worked out before the change: per extension, the folder's entry goes, and the content type it served before comes back.
$undo = New-Object System.Collections.ArrayList
foreach ($ext in $wanted.Keys) {
    [void]$undo.Add(('Undo: & "{0}" set config "{1}" -section:system.webServer/staticContent "/-[fileExtension=''{2}'']" /commit:apphost' -f $appcmd, $SitePath, $ext))
    $old = [regex]::Match(($current -join "`n"), ('fileExtension="{0}" mimeType="([^"]+)"' -f [regex]::Escape($ext)))
    if ($old.Success) { [void]$undo.Add(('Undo: & "{0}" set config "{1}" -section:system.webServer/staticContent "/+[fileExtension=''{2}'',mimeType=''{3}'']" /commit:apphost' -f $appcmd, $SitePath, $ext, $old.Groups[1].Value)) }
}
# 3. Change: at the folder's location, replace the map of each extension with the RFC type.
$changed = $true
foreach ($ext in $wanted.Keys) {
    if (($current -join "`n") -match [regex]::Escape("fileExtension=""$ext""")) {
        & $appcmd set config $SitePath -section:system.webServer/staticContent "/-[fileExtension='$ext']" /commit:apphost | Out-Null
    }
    & $appcmd set config $SitePath -section:system.webServer/staticContent "/+[fileExtension='$ext',mimeType='$($wanted[$ext])']" /commit:apphost | Out-Null
    if ($LASTEXITCODE -ne 0) { Exit-Result 2 ("Result: stopped partway - setting the map for $ext failed; the undo lines below put the old types back, and the IIS configuration as it was is in {0}." -f $BackupPath) }
}
Start-Sleep -Seconds 2
# 4. Verify.
$after = Get-ContentType $TestUrl
Write-Output ('After: {0} -> Content-Type {1}' -f $TestUrl, $after)
if ($after -ne $wanted['.crl']) { Exit-Result 2 ("Result: stopped partway - the map is set but the address is still served as $after (a web.config in the folder may override it); the undo lines below put the old types back, and the IIS configuration as it was is in {0}." -f $BackupPath) }
Exit-Result 0 'Result: fixed - CRLs and CA certificates in that folder are served with the RFC content types.'
'@
        },
        @{
            Id             = 'RP-22'
            Title          = 'Allow the delta CRL''s plus sign on the publication folder (IIS double escaping)'
            ScriptName     = 'Fix-WebDoubleEscaping.ps1'
            State          = 'Offerable'
            StateWhy       = ''
            Repairs        = 'web-double-escaping-off'
            Class          = 'Repair'
            AppliesTo      = @(
                @{ StatusCode = 'HTTP_404'; MessageLike = '*delta CRL could not be downloaded*' }
            )
            WhyItHappens   = 'AD CS names delta CRLs <CA name>+.crl. IIS request filtering treats "+" as a risky character (it may be decoded as a space) and, unless double escaping is allowed, rejects the request with 404.11. Clients that use HTTP then never get the delta CRL, and revocations published since the last base CRL stay unknown to them (with a weekly base: up to a week).'
            WhyTheFixWorks = 'AllowDoubleEscaping=true on the publication folder only lets IIS serve the file name as it is. The folder holds only static, signed CRL and certificate files, so the usual reason for the filter (scripts that misparse paths) does not apply.'
            Safety         = 'The script acts only on a URL with a plus sign that answers 404 (404.11 when IIS names the substatus), whose file is in the folder on disk, while double escaping is off for that folder. It refuses an address outside the folder, a missing file (RP-20), any other answer and a second run. It changes that one setting of that one folder, after it has copied the IIS configuration and the folder''s request filtering into its backup folder. Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.'
            RightsNeeded   = 'Local administrator on the web server.'
            WhereToRun     = 'On the IIS web server that serves the publication folder, in an elevated Windows PowerShell 5.1 window.'
            Parameters     = @(
                @{ Name = 'SitePath'; Required = $true; Default = ''; Description = 'IIS path of the publication folder, for example "Default Web Site/pki".' },
                @{ Name = 'DeltaUrl'; FillFrom = @{ Field = 'Endpoint'; Pattern = '^(https?://[^\s''"]+\+[^\s''"/]*\.crl)$' }; Required = $true; Default = ''; Description = 'The delta CRL address (with "+") that answers 404, from the finding.' },
                @{ Name = 'BackupPath'; Required = $false; Default = '(Join-Path $env:ProgramData (''MSPKI-HealthCheck\Backups\RP-22-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Description = 'Folder for the copy of the IIS configuration and of the folder''s request filtering taken before the change (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).' },
                @{ Name = 'TimeoutSeconds'; Required = $false; Default = '15'; Description = 'Time limit in seconds for each test request.' }
            )
            HowToVerify    = 'The script ends with "Result: fixed" only after its own check passes; a second run says "Result: nothing to do". It checks that the delta CRL address answers HTTP 200. Then run the health check: the Fail "The delta CRL could not be downloaded: HTTP 404" is gone.'
            HowToUndo      = 'Run the line the script printed after "Undo:": it turns double escaping off again for that folder only. The IIS configuration as it was before the change is copied in the backup folder (applicationHost.config), for reference.'
            RiskLevel      = 'Low: it allows double escaping on the publication folder only, which holds only static signed files; a URL without a plus sign is refused.'
            RestartImpact  = 'None: IIS applies the folder setting by itself (about 2 seconds in the lab).'
            ProvenOn       = '2026-12-10'
            Proof          = @{ Session = 'NIGHT-3'; Injected = '2026-12-10'; Detected = '2026-12-10'; Fixed = '2026-12-10'; Verified = '2026-12-10'; Undone = '2026-12-10'; UndoHow = 'the printed undo line run (exit 0, double escaping off again, the delta answered 404), the fault back; refused with exit code 1 and nothing changed for an address without a plus sign and for an address outside the folder; fixed (exit 0); fixed again (exit 0); a second run said nothing to do (exit 0); the folder settings equal to before, no backup in the IIS store; final runs of both accounts equal to the baseline; backup folders for Administrators and SYSTEM only'; Commit = 'fda190ca5ffaff39d67337eaf5392901dd2ea679'; ProvenHash = 'e8b10e78e54463dec78816288c55d7e70d76e1005293150d9d3ef92a196a938f'; TextHash = 'd443c2071885cb2c3e1da76dfdb2c4e414e1a25ed960068475f4345a396be0b1' }
            Script         = @'
<#
Fix: the delta CRL (a file name with a plus sign, such as Example-Sub-CA2+.crl) cannot be downloaded from IIS: HTTP 404
(IIS substatus 404.11, "double escape sequence"), while the base CRL in the same folder downloads (fix script RP-22).
Run ON THE WEB SERVER in an elevated Windows PowerShell 5.1 window, as a local administrator. Uses only appcmd.exe (part of IIS).
Example: .\Fix-WebDoubleEscaping.ps1 -SitePath "Default Web Site/pki" -DeltaUrl http://pki.corp.example.test/pki/Example-Sub-CA2+.crl

Why the fault happens: AD CS names delta CRLs <CA name>+.crl. IIS request filtering treats "+" as a risky character (it may be decoded
as a space) and, unless double escaping is allowed, rejects the request with 404.11. Clients that use HTTP then never get the delta
CRL, and revocations published since the last base CRL stay unknown to them (with a weekly base: up to a week).
Why the fix works: allowDoubleEscaping=true on the publication folder only lets IIS serve the file name as it is. The folder holds only
static, signed CRL and certificate files, so the usual reason for the filter (scripts that misparse paths) does not apply.
Safety: the script acts only on a URL with a plus sign that answers 404 (IIS 404.11 when IIS names it), whose file is in the
folder on disk, while double escaping is off for that folder; it changes that one setting of that one folder, after it has copied
the IIS configuration and the folder's request filtering into its backup folder. It refuses an address outside the folder, a missing
file (RP-20), any other answer and a second run.
Backup: %ProgramData%\MSPKI-HealthCheck\Backups\RP-22-<time> (or -BackupPath), with access for Administrators and SYSTEM only.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the backup folder the script printed
holds the IIS configuration before the change, and the printed undo line turns double escaping off again).
Undo: the script prints the exact command at the end ("Undo: ..."): it turns double escaping off again for that folder.
#>
[CmdletBinding()]
param(
    # IIS path of the publication folder, for example "Default Web Site/pki".
    [Parameter(Mandatory = $true)][string]$SitePath,
    # The delta CRL address (with "+") that answers 404, from the finding.
    [Parameter(Mandatory = $true)][string]$DeltaUrl,
    # Folder for the copy of the IIS configuration taken before the change (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-22-{0:yyyyMMdd-HHmmss}' -f (Get-Date))),
    # Time limit in seconds for each test request.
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
$appcmd = Join-Path $env:windir 'System32\inetsrv\appcmd.exe'
if (-not (Test-Path $appcmd)) { Exit-Result 1 'Result: not fixed - appcmd.exe not found: run this on the IIS server that serves the publication folder. Nothing was changed.' }
# The status of one anonymous GET, and the IIS substatus its error page names (IIS names it to a request from the server itself).
function Get-UrlAnswer([string]$Url) {
    $r = [Net.HttpWebRequest]::Create($Url); $r.Proxy = $null; $r.UseDefaultCredentials = $false; $r.AllowAutoRedirect = $false; $r.Timeout = $TimeoutSeconds * 1000
    $resp = $null
    try { $resp = $r.GetResponse() }
    catch [Net.WebException] { if ($null -eq $_.Exception.Response) { return [pscustomobject]@{ Code = -1; Sub = '' } }; $resp = $_.Exception.Response }
    try {
        $sub = ''
        if ([int]$resp.StatusCode -eq 404) {
            $sr = New-Object IO.StreamReader($resp.GetResponseStream())
            $m = [regex]::Match($sr.ReadToEnd(), 'Detailed Error - (404\.[0-9]{1,2}) - ')
            if ($m.Success) { $sub = $m.Groups[1].Value }
        }
        return [pscustomobject]@{ Code = [int]$resp.StatusCode; Sub = $sub }
    }
    finally { $resp.Close() }
}
# 1. Precheck (read-only).
if ($DeltaUrl -notmatch '\+|%2B') { Exit-Result 1 'Result: not fixed - the URL has no plus sign: this fix does not apply (a missing file is RP-20). Nothing was changed.' }
$u = [Uri]$DeltaUrl
# The folder: the IIS virtual directory that SitePath names (or the one it lies in), and its folder on disk.
$site, $vpath = $SitePath.Trim('/') -split '/', 2
$vpath = '/' + [string]$vpath
$xml = [xml]((& $appcmd list vdir /xml) -join "`n")
$best = $null
foreach ($v in @($xml.appcmd.VDIR)) {
    $name = ([string]$v.'VDIR.NAME').TrimEnd('/')
    $want = ('{0}{1}' -f $site, $vpath).TrimEnd('/')
    if (($want -eq $name -or $want.StartsWith($name + '/', [StringComparison]::OrdinalIgnoreCase)) -and ($null -eq $best -or $name.Length -gt $best.Name.Length)) { $best = [pscustomobject]@{ Name = $name; Path = [string]$v.physicalPath } }
}
if ($null -eq $best) { Exit-Result 1 ('Result: not fixed - {0} is not an IIS folder on this server. Nothing was changed.' -f $SitePath) }
$rest = ('{0}{1}' -f $site, $vpath).TrimEnd('/').Substring($best.Name.Length).TrimStart('/')
$folder = [Environment]::ExpandEnvironmentVariables($best.Path)
if ($rest) { $folder = Join-Path $folder ($rest -replace '/', '\') }
$urlFolder = $u.AbsolutePath.Substring(0, $u.AbsolutePath.LastIndexOf('/'))
if ([Uri]::UnescapeDataString($urlFolder).TrimEnd('/') -ne $vpath.TrimEnd('/') -and -not ($vpath -eq '/' -and $urlFolder -eq '')) { Exit-Result 1 ('Result: not fixed - the address {0} is not in the folder {1}: give the IIS path of the folder that serves it. Nothing was changed.' -f $DeltaUrl, $SitePath) }
$file = Join-Path $folder ([Uri]::UnescapeDataString($u.AbsolutePath.Substring($u.AbsolutePath.LastIndexOf('/') + 1)))
if (-not (Test-Path -LiteralPath $file)) { Exit-Result 1 ('Result: not fixed - {0} is not in the folder on disk: the file is missing (RP-20 copies it), IIS did not refuse it. Nothing was changed.' -f $file) }
$before = Get-UrlAnswer $DeltaUrl
if ($before.Code -eq 200) { Exit-Result 0 ('Result: nothing to do - {0} answers 200.' -f $DeltaUrl) }
if ($before.Code -ne 404) { Exit-Result 1 ('Result: not fixed - {0} answers {1}, not 404: this fix does not apply. Nothing was changed.' -f $DeltaUrl, $before.Code) }
if ($before.Sub -and $before.Sub -ne '404.11') { Exit-Result 1 ('Result: not fixed - IIS answers {0}, not 404.11 (a refused double escape sequence): this fix does not apply. Nothing was changed.' -f $before.Sub) }
$cfg = (& $appcmd list config $SitePath -section:system.webServer/security/requestFiltering) -join "`n"
if ($LASTEXITCODE -ne 0) { Exit-Result 1 ('Result: not fixed - the request filtering of {0} could not be read. Nothing was changed.' -f $SitePath) }
if ($cfg -match 'allowDoubleEscaping="true"') { Exit-Result 1 'Result: not fixed - double escaping is already allowed for this folder: the 404 has another cause. Nothing was changed.' }
Write-Output ('Before: {0} -> 404{1}; the file is in {2}; allowDoubleEscaping is off' -f $DeltaUrl, $(if ($before.Sub) { ' (IIS ' + $before.Sub + ')' } else { '' }), $folder)
# 2. Backup: a copy of the IIS configuration and of the folder's request filtering, in the backup folder.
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
$cfg | Out-File (Join-Path $BackupPath 'requestFiltering-before.txt')
if (-not (Test-Path (Join-Path $BackupPath 'applicationHost.config')) -or -not (Test-Path (Join-Path $BackupPath 'requestFiltering-before.txt'))) { Exit-Result 1 'Result: not fixed - the backup could not be written; nothing was changed.' }
Write-Output ('Backup written to {0}' -f $BackupPath)
$undo = 'Undo: & "{0}" set config "{1}" -section:system.webServer/security/requestFiltering /allowDoubleEscaping:false /commit:apphost' -f $appcmd, $SitePath
# 3. Change: allow double escaping for the publication folder only.
$changed = $true
& $appcmd set config $SitePath -section:system.webServer/security/requestFiltering /allowDoubleEscaping:true /commit:apphost | Out-Null
if ($LASTEXITCODE -ne 0) { Exit-Result 2 ('Result: stopped partway - appcmd could not make the change; the IIS configuration as it was is in {0}.' -f $BackupPath) }
Start-Sleep -Seconds 2
# 4. Verify.
$after = Get-UrlAnswer $DeltaUrl
Write-Output ('After: {0} -> {1}' -f $DeltaUrl, $after.Code)
if ($after.Code -ne 200) { Exit-Result 2 ('Result: stopped partway - double escaping is now allowed, but the address still answers {0}: run the undo line below if this change is unwanted. The IIS configuration as it was is in {1}.' -f $after.Code, $BackupPath) }
Exit-Result 0 'Result: fixed - the delta CRL downloads again.'
'@
        },
        @{
            Id             = 'RP-23'
            Title          = 'Give the CA back its write right on the publication share (web copy stale)'
            ScriptName     = 'Fix-CrlShareWrite.ps1'
            State          = 'UnderRevision'
            StateWhy       = 'Not offered: the health check cannot confirm the cause this script repairs, because it does not read the rights on the publication share. The script itself was proven in a lab and waits for an independent check.'
            Repairs        = 'crl-share-write-denied'
            Class          = 'Repair'
            AppliesTo      = @(
                @{ StatusCode = 'STALE_DATA'; Topic = 'CRL_STALE'; MessageLike = 'http*' }
            )
            WhyItHappens   = 'The CA service runs as Local System and writes to a remote share as its computer account. When that account loses its share right (or its NTFS right on the folder), every publication to the share fails (CA events 65/66, "could not publish") while AD and the CA''s local folder still get the new CRL. HTTP clients keep downloading the old CRL until it expires, so recent revocations are invisible to them, and when it expires their revocation checks fail.'
            WhyTheFixWorks = 'The share right "Change" and NTFS "Modify" for the CA''s computer account (and nobody else) let the CA write again; publishing a CRL then refreshes the web copy at once instead of at the next scheduled publication.'
            Safety         = 'The script grants only the missing right(s), only to the CA''s computer account, which it reads from AD (the CA''s Enrollment Services object names its host), after saving the share rights and the folder ACL. It refuses a CA that AD does not list, a -CaHost that is not the CA''s host and a Deny entry for the account (set on purpose), and it changes nothing when both rights are there. Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.'
            RightsNeeded   = 'Local administrator on that server and read access to AD (any domain user); with -CaHost also CA administrator on the CA and PowerShell remoting to it.'
            WhereToRun     = 'On the server that holds the publication share (the web server), in an elevated Windows PowerShell 5.1 window.'
            Parameters     = @(
                @{ Name = 'ShareName'; Required = $true; Default = ''; Description = 'The share the CA publishes to, for example PKI$ (from the CA''s CRL publication list).' },
                @{ Name = 'CaName'; Required = $true; Default = ''; FillFrom = @{ Field = 'RelatedCA'; Pattern = '^([^,]+)$' }; Description = 'The CA''s name as AD lists it under Enrollment Services, from the finding. The script reads the CA''s computer account from AD.' },
                @{ Name = 'CaHost'; Required = $false; Default = ''''''; Description = 'Optional: the CA host''s DNS name; it must be the host AD names for the CA. With it the script asks the CA to publish a CRL at once (CA administrator rights and PowerShell remoting to the CA host). Without it, run "certutil -crl" on the CA yourself.' },
                @{ Name = 'BackupPath'; Required = $false; Default = '(Join-Path $env:ProgramData (''MSPKI-HealthCheck\Backups\RP-23-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Description = 'Folder for the backup of the share rights and the folder ACL (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).' }
            )
            HowToVerify    = 'The script ends with "Result: fixed" only after its own check passes; a second run says "Result: nothing to do". It re-reads the share and folder rights and, with -CaHost, checks that the CA rewrote its CRL files on the share. Then run the health check: the Warnings "serves base (or delta) CRL number ... but the CA holds number ..." on the HTTP addresses are gone.'
            HowToUndo      = 'Run the line the script printed after "Undo:": it puts the CA account''s share entry back as it was and restores the folder ACL from the backup (icacls restores it on the parent folder).'
            RiskLevel      = 'Low: it grants only the missing right, only to the CA''s own computer account, after saving the share rights and the folder ACL.'
            RestartImpact  = 'None: no service restarts; the optional publication is a normal CRL publication.'
            ProvenOn       = '2026-12-05'
            Proof          = @{ Session = 'FIX-6'; Injected = '2026-12-05'; Detected = '2026-12-05'; Fixed = '2026-12-05'; Verified = '2026-12-05'; Undone = '2026-12-05'; UndoHow = 'the printed undo line run (the share right gone again; the next publication was refused and detected), then the script again; refused: a CA not in AD, another CA host, a deny entry, a second run'; History = 'Repaired in FIX-6 for AUDIT-6B A6B-14 (the CA''s computer account is read from AD, other hosts and deny entries are refused, the printed undo puts back exactly what the run changed) and re-proven in the lab in FIX-6. Not offerable while its cause cannot be confirmed (docs/ROADMAP.md, engine gaps: reading the share rights or the CA''s publication events needs an owner decision). Waits for verification by another session and an owner decision (docs/FIX-MODE.md 12.5). NIGHT-3 (owner decision F11-2): the script now follows the exit-code convention; that alone does not change the state.' }
            Script         = @'
<#
Fix: the web copy of a CA's CRLs is stale (the web serves an older CRL number than the CA and AD) because the CA can no longer write
to the file share it publishes to (fix script RP-23).
Run ON THE WEB SERVER THAT HOLDS THE SHARE, in an elevated Windows PowerShell 5.1 window, as a local administrator.
Example: .\Fix-CrlShareWrite.ps1 -ShareName 'PKI$' -CaName 'Example-Sub-CA2' -CaHost sub-ca02.corp.example.test

Why the fault happens: the CA service runs as Local System and writes to a remote share as its computer account. When that account
loses its share right (or its NTFS right on the folder), every publication to the share fails (CA events 65/66, "could not publish")
while AD and the CA's local folder still get the new CRL. HTTP clients keep downloading the old CRL until it expires, so recent
revocations are invisible to them, and when it expires their revocation checks fail.
Why the fix works: the share right "Change" and NTFS "Modify" for the CA's computer account (and nobody else) let the CA write again;
publishing a CRL then refreshes the web copy at once instead of at the next scheduled publication.
Safety: the script grants only the missing right(s), only to the CA's computer account read from AD (the CA's Enrollment Services
object names its host), after saving the share rights and the folder ACL. It refuses a CA that AD does not list, a -CaHost that is not
the CA's host and a Deny entry for the account, and it changes nothing when both rights are there.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the state before the change is in the
printed backup folder).
Undo: the script prints the exact command at the end ("Undo: ..."): the share entry as it was and the folder ACL from the backup.
#>
[CmdletBinding()]
param(
    # The share the CA publishes to, for example PKI$ (from the CA's CRL publication list).
    [Parameter(Mandatory = $true)][string]$ShareName,
    # The CA's name as AD lists it under Enrollment Services, for example Example-Sub-CA2. The script reads the CA's computer account from AD.
    [Parameter(Mandatory = $true)][string]$CaName,
    # Optional: the CA host's DNS name; when given, it must be the host AD names for the CA, and the script asks the CA to publish a CRL
    # at once (needs CA administrator rights and PowerShell remoting to the CA host). Without it, run "certutil -crl" on the CA yourself.
    [string]$CaHost = '',
    # Folder for the backup of the share rights and the folder ACL (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-23-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))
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
# 1. Precheck (read-only).
$share = Get-SmbShare -Name $ShareName -ErrorAction SilentlyContinue
if ($null -eq $share) { Exit-Result 1 ('Result: not fixed - no share {0} on this server: run the script on the server that holds it. Nothing was changed.' -f $ShareName) }
# The CA's computer account comes from AD: its Enrollment Services object names its host, the host names its computer account.
$cfg = [string]([adsi]'LDAP://RootDSE').Properties['configurationNamingContext'][0]
$es = New-Object DirectoryServices.DirectorySearcher([adsi]('LDAP://CN=Enrollment Services,CN=Public Key Services,CN=Services,{0}' -f $cfg), ('(cn={0})' -f ($CaName -replace '([\\*()])', '\$1')), @('dNSHostName'))
$caObj = $es.FindOne()
if ($null -eq $caObj -or -not $caObj.Properties['dnshostname']) { Exit-Result 1 ('Result: not fixed - {0} is not an Enterprise CA of this forest (no Enrollment Services object with a host): give the share rights to another CA by hand. Nothing was changed.' -f $CaName) }
$caDns = [string]$caObj.Properties['dnshostname'][0]
if ($CaHost -and $CaHost.TrimEnd('.') -ne $caDns) { Exit-Result 1 ('Result: not fixed - {0} is not the host of {1}: AD names {2}. Nothing was changed.' -f $CaHost, $CaName, $caDns) }
$forest = [DirectoryServices.ActiveDirectory.Forest]::GetCurrentForest().Name
$cs = New-Object DirectoryServices.DirectorySearcher([adsi]('GC://{0}' -f $forest), ('(&(objectCategory=computer)(dNSHostName={0}))' -f $caDns), @('objectSid'))
$comp = @($cs.FindAll())
if ($comp.Count -ne 1) { Exit-Result 1 ('Result: not fixed - {0} computer accounts carry the host name {1}: check by hand. Nothing was changed.' -f $comp.Count, $caDns) }
$sid = (New-Object Security.Principal.SecurityIdentifier([byte[]]$comp[0].Properties['objectsid'][0], 0)).Value
$account = (New-Object Security.Principal.SecurityIdentifier($sid)).Translate([Security.Principal.NTAccount]).Value
$isCa = { param($name) try { (New-Object Security.Principal.NTAccount($name)).Translate([Security.Principal.SecurityIdentifier]).Value -eq $sid } catch { $false } }
# A deny entry for the CA's account was set on purpose: the script does not override it.
if (@(Get-SmbShareAccess -Name $ShareName | Where-Object { $_.AccessControlType -eq 'Deny' -and (& $isCa $_.AccountName) }).Count -gt 0 -or
    @((Get-Acl $share.Path).Access | Where-Object { $_.AccessControlType -eq 'Deny' -and (& $isCa ([string]$_.IdentityReference)) }).Count -gt 0) {
    Exit-Result 1 ('Result: not fixed - a Deny entry for {0} is on the share or its folder: it was set on purpose; remove it by hand if the CA should publish here. Nothing was changed.' -f $account)
}
function Test-Rights {
    $sa = @(Get-SmbShareAccess -Name $ShareName | Where-Object { $_.AccessControlType -eq 'Allow' -and (& $isCa $_.AccountName) })
    $s = @($sa | Where-Object { $_.AccessRight -in 'Change', 'Full' }).Count -gt 0
    $n = @((Get-Acl $share.Path).Access | Where-Object { $_.AccessControlType -eq 'Allow' -and ($_.FileSystemRights -band [Security.AccessControl.FileSystemRights]::Modify) -eq [Security.AccessControl.FileSystemRights]::Modify -and (& $isCa ([string]$_.IdentityReference)) }).Count -gt 0
    return @{ Share = $s; Ntfs = $n; ShareRight = $(if ($sa.Count -gt 0) { [string]$sa[0].AccessRight } else { '' }) }
}
$r = Test-Rights
Write-Output ('Before: share {0} ({1}): {2} (the computer account of {3}, from AD): share Change = {4}; NTFS Modify = {5}' -f $ShareName, $share.Path, $account, $CaName, $r.Share, $r.Ntfs)
if ($r.Share -and $r.Ntfs) { Exit-Result 0 'Result: nothing to do - the CA account has both rights: the cause is elsewhere (firewall to TCP 445, the path in the CA list, a renamed share).' }
# 2. Backup: the share rights and the folder ACL.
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
Get-SmbShareAccess -Name $ShareName | Export-Clixml (Join-Path $BackupPath 'share-access.xml')
$aclFile = Join-Path $BackupPath 'folder-acl.txt'
& icacls.exe $share.Path /save $aclFile | Out-Null
if (-not (Test-Path $aclFile)) { Exit-Result 1 'Result: not fixed - the backup could not be written. Nothing was changed.' }
Write-Output ('Backup written to {0}' -f $BackupPath)
# The undo puts back exactly what this run changes: the share entry as it was, and the folder ACL (icacls restores it on the parent).
$parts = @()
if (-not $r.Share) {
    $parts += ("Revoke-SmbShareAccess -Name '{0}' -AccountName '{1}' -Force" -f $ShareName, $account)
    if ($r.ShareRight) { $parts += ("Grant-SmbShareAccess -Name '{0}' -AccountName '{1}' -AccessRight {2} -Force" -f $ShareName, $account, $r.ShareRight) }
}
if (-not $r.Ntfs) { $parts += ('icacls.exe "{0}" /restore "{1}"' -f (Split-Path -Parent $share.Path), $aclFile) }
$undo = 'Undo: ' + ($parts -join '; ')
# 3. Change: only the missing right(s), only for the CA's computer account.
$changed = $true
if (-not $r.Share) { Grant-SmbShareAccess -Name $ShareName -AccountName $account -AccessRight Change -Force | Out-Null }
if (-not $r.Ntfs) { & icacls.exe $share.Path /grant ('*{0}:(OI)(CI)M' -f $sid) | Out-Null }
# 4. Verify: rights present; optionally publish and see the files refreshed.
$r2 = Test-Rights
Write-Output ('After: share Change = {0}; NTFS Modify = {1}' -f $r2.Share, $r2.Ntfs)
if (-not ($r2.Share -and $r2.Ntfs)) { Exit-Result 2 ('Result: stopped partway - a right is still missing: check the share and folder by hand. The state before the change is in {0}.' -f $BackupPath) }
if ($CaHost) {
    $t0 = Get-Date
    $exit = Invoke-Command -ComputerName $caDns -ScriptBlock { & certutil.exe -crl | Out-Null; $LASTEXITCODE }
    Write-Output ('certutil -crl on {0}: exit {1}' -f $caDns, $exit)
    Start-Sleep -Seconds 3
    $fresh = @(Get-ChildItem $share.Path -Filter *.crl | Where-Object { $_.LastWriteTime -ge $t0.AddSeconds(-5) })
    Write-Output ('CRL files rewritten by the CA: {0}' -f (($fresh | ForEach-Object Name) -join ', '))
    if ($fresh.Count -eq 0) { Exit-Result 2 ('Result: stopped partway - the rights are back but the CA did not write to the share: check its Application log (events 65/66) and the firewall (TCP 445). The state before the change is in {0}.' -f $BackupPath) }
    Exit-Result 0 'Result: fixed - the CA writes to the share again and the web copy is current.'
}
Exit-Result 0 'Result: fixed - the CA may write to the share again. Next: on the CA, run "certutil -crl" (or wait for its next publication) to refresh the web copy.'
'@
        },
        @{
            Id             = 'RP-24'
            Title          = 'Start the web site that serves the PKI publication folder'
            ScriptName     = 'Fix-PkiWebSite.ps1'
            State          = 'Offerable'
            StateWhy       = ''
            Repairs        = 'web-site-stopped'
            Class          = 'Repair'
            AppliesTo      = @(
                @{ StatusCode = 'TCP_FAIL'; MessageLike = '*does not accept connections on TCP 80*' },
                @{ StatusCode = 'TIMEOUT'; MessageLike = '*does not accept connections on TCP 80*' }
            )
            WhyItHappens   = 'The site (or its application pool, or the whole web service) was stopped by hand, during maintenance, or by a port conflict at start-up. Domain clients may still fall back to LDAP, but every other client fails revocation checking, and all clients first wait for the HTTP address to time out.'
            WhyTheFixWorks = 'Starting the web service, the site and its pool lets IIS listen on port 80 again; the files never went away.'
            Safety         = 'The script only starts what is stopped; it changes no setting and stops when the site does not exist. The web service, the site and its pool, when still starting or stopping, get 60 seconds each to settle; otherwise nothing is changed. Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.'
            RightsNeeded   = 'Local administrator on the web server.'
            WhereToRun     = 'On the IIS web server named in the finding, in an elevated Windows PowerShell 5.1 window.'
            Parameters     = @(
                @{ Name = 'SiteName'; Required = $false; Default = '''Default Web Site'''; Description = 'The IIS web site that serves the publication folder.' },
                @{ Name = 'TestUrl'; FillFrom = @{ Field = 'Endpoint'; Pattern = '^(http://[^\s''"]+\.crl)$' }; Required = $true; Default = ''; Description = 'One CRL address on that site, from the finding.' },
                @{ Name = 'BackupPath'; Required = $false; Default = '(Join-Path $env:ProgramData (''MSPKI-HealthCheck\Backups\RP-24-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Description = 'Folder for the record of the state before the change (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).' },
                @{ Name = 'TimeoutSeconds'; Required = $false; Default = '15'; Description = 'Time limit in seconds for each test request.' }
            )
            HowToVerify    = 'The script ends with "Result: fixed" only after its own check passes; a second run says "Result: nothing to do". It checks that the CRL address answers HTTP 200. Then run the health check: the Fails "does not accept connections on TCP 80" are gone.'
            HowToUndo      = 'Stop-Website -Name <site> (only for a test).'
            RiskLevel      = 'Low: it only starts what is stopped and changes no setting.'
            RestartImpact  = 'None: the site was not running; starting it took about 4 to 6 seconds in the lab.'
            ProvenOn       = '2026-12-07'
            Proof          = @{ Session = 'FIX-11'; Injected = '2026-12-07'; Detected = '2026-12-07'; Fixed = '2026-12-07'; Verified = '2026-12-07'; Undone = '2026-12-07'; UndoHow = 'Stop-Website (the HowToUndo, the same action as the inject), then the script again (exit code 0); a second run said nothing to do (exit 0); the web service caught while stopping: the script waited, then fixed it (exit 0); backup folders under %ProgramData% for Administrators and SYSTEM only'; Commit = '77c70e3f601f60d2d17460eb5f82f68c5fbdf411'; ProvenHash = '879b008862e411c1a148c939348085c9b6f786e996c0649f09566d7982666afb'; TextHash = '5f5f34440cb3149bd82853cc6cd021f28d6c43381781f68e8fb0c0654b9eed09' }
            Script         = @'
<#
Fix: the web site that serves a PKI publication folder (CRLs and CA certificates over HTTP) is stopped: the host answers, but nothing
accepts connections on TCP 80, so every HTTP CDP and AIA address on it fails (fix script RP-24).
Run ON THE WEB SERVER in an elevated Windows PowerShell 5.1 window, as a local administrator.
Example: .\Fix-PkiWebSite.ps1 -SiteName 'Default Web Site' -TestUrl http://pki.corp.example.test/pki/Example-Sub-CA2.crl

Why the fault happens: the site (or its application pool, or the whole web service) was stopped by hand, during maintenance, or by a
port conflict at start-up. Domain clients may still fall back to LDAP, but every other client fails revocation checking, and all
clients first wait for the HTTP address to time out.
Why the fix works: starting the web service, the site and its pool lets IIS listen on port 80 again; the files never went away.
Safety: the script only starts what is stopped; it changes no setting and stops when the site does not exist. The web service, the
site and its pool, when still starting or stopping, are each given 60 seconds to settle; if one does not, nothing is changed. After a
start the script waits up to 60 seconds for each to run.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the state before the change is in
the backup folder the script printed).
Undo: Stop-Website -Name <site> (only for a test).
#>
[CmdletBinding()]
param(
    # The IIS web site that serves the publication folder.
    [string]$SiteName = 'Default Web Site',
    # One CRL address on that site, from the finding.
    [Parameter(Mandatory = $true)][string]$TestUrl,
    # Folder for the record of the state before the change (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-24-{0:yyyyMMdd-HHmmss}' -f (Get-Date))),
    # Time limit in seconds for each test request.
    [int]$TimeoutSeconds = 15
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
function Get-UrlStatus([string]$Url) {
    $r = [Net.HttpWebRequest]::Create($Url); $r.Proxy = $null; $r.UseDefaultCredentials = $false; $r.Timeout = $TimeoutSeconds * 1000
    try { $resp = $r.GetResponse(); $c = [int]$resp.StatusCode; $resp.Close(); return $c }
    catch [Net.WebException] { if ($_.Exception.Response) { return [int]$_.Exception.Response.StatusCode } return -1 }
}
# The state of the web service (W3SVC), the site or its pool; "Unknown" when it cannot be read.
function Get-State([string]$Kind) {
    try {
        if ($Kind -eq 'service') { return [string](Get-Service -Name W3SVC).Status }
        if ($Kind -eq 'site') { return [string](Get-WebsiteState -Name $SiteName).Value }
        return [string](Get-WebAppPoolState -Name $pool).Value
    }
    catch { return 'Unknown' }
}
# Reads the state every 2 seconds, for up to 60 seconds, until it is one of the wanted ones; returns the last state read.
function Wait-State([string]$Kind, [string[]]$Wanted) {
    $now = Get-State $Kind
    for ($i = 0; $i -lt 30 -and $Wanted -notcontains $now; $i++) { Start-Sleep -Seconds 2; $now = Get-State $Kind }
    return $now
}
function Format-Answer([int]$Code) { if ($Code -lt 0) { return 'no answer' }; return ('HTTP {0}' -f $Code) }
# 1. Precheck (read-only).
if (-not (Test-Path ('IIS:\Sites\{0}' -f $SiteName))) { Exit-Result 1 ('Result: not fixed - no web site {0} on this server: give -SiteName, or run the script on the web server named in the finding. Nothing was changed.' -f $SiteName) }
$pool = (Get-Item "IIS:\Sites\$SiteName").applicationPool
$settled = @('Started', 'Stopped')
$svc = Wait-State 'service' @('Running', 'Stopped')
if (@('Running', 'Stopped') -notcontains $svc) { Exit-Result 1 ('Result: not fixed - the web service (W3SVC) was still not Running or Stopped after 60 seconds (state: {0}), so nothing was changed: wait a minute and run the script again.' -f $svc) }
if ($svc -eq 'Running') {
    $siteState = Wait-State 'site' $settled
    if ($settled -notcontains $siteState) { Exit-Result 1 ('Result: not fixed - the web site {0} was still not Started or Stopped after 60 seconds (state: {1}), so nothing was changed: wait a minute and run the script again.' -f $SiteName, $siteState) }
    $poolState = Wait-State 'pool' $settled
    if ($settled -notcontains $poolState) { Exit-Result 1 ('Result: not fixed - the application pool {0} was still not Started or Stopped after 60 seconds (state: {1}), so nothing was changed: wait a minute and run the script again.' -f $pool, $poolState) }
}
else {
    # While the web service is stopped IIS may not report the site; both are read again, and waited for, once the service runs.
    $siteState = Get-State 'site'
    $poolState = Get-State 'pool'
}
Write-Output ('Before: W3SVC {0}; site {1} {2}; pool {3} {4}; {5} -> {6}' -f $svc, $SiteName, $siteState, $pool, $poolState, $TestUrl, (Format-Answer (Get-UrlStatus $TestUrl)))
if ($svc -eq 'Running' -and $siteState -eq 'Started' -and $poolState -eq 'Started') { Exit-Result 0 'Result: nothing to do - web service, site and pool are running: the cause is elsewhere (firewall, binding, DNS).' }
# 2. Backup (a record of the state; no setting is changed).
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
('W3SVC={0}; Site {1}={2}; Pool {3}={4}' -f $svc, $SiteName, $siteState, $pool, $poolState) | Out-File (Join-Path $BackupPath 'state-before.txt')
if (-not (Test-Path (Join-Path $BackupPath 'state-before.txt'))) { Exit-Result 1 'Result: not fixed - the backup could not be written; nothing was changed.' }
Write-Output ('Backup written to {0}' -f $BackupPath)
# 3. Change: start what is stopped, the web service first. A start that is refused is not shown as an error: the states read below say
# what happened. The service start returns at once (Start-Service would wait without a time limit).
if ($svc -ne 'Running') {
    $changed = $true
    try { (Get-Service -Name W3SVC).Start() } catch { Write-Output 'Windows did not accept the start of the web service (W3SVC).' }
    $svc = Wait-State 'service' @('Running')
    if ($svc -ne 'Running') { Exit-Result 2 ('Result: stopped partway - after waiting 60 seconds the web service (W3SVC) is {0}, not Running: see the System log (source Service Control Manager). The state before the change is in {1}.' -f $svc, $BackupPath) }
    $poolState = Wait-State 'pool' $settled
    $siteState = Wait-State 'site' $settled
}
if ($poolState -ne 'Started') { $changed = $true; try { Start-WebAppPool -Name $pool } catch { Write-Output 'IIS did not accept the start of the application pool.' } }
if ($siteState -ne 'Started') { $changed = $true; try { Start-Website -Name $SiteName } catch { Write-Output 'IIS did not accept the start of the web site.' } }
# 4. Verify: pool and site started, and the CRL address answers 200.
$poolState = Wait-State 'pool' @('Started')
$siteState = Wait-State 'site' @('Started')
if ($siteState -ne 'Started' -or $poolState -ne 'Started') { Exit-Result 2 ('Result: stopped partway - after waiting 60 seconds the web site is {0} and the application pool is {1}: the System log (source WAS/HTTP) tells why (a port conflict, the pool''s identity). The state before the change is in {2}.' -f $siteState, $poolState, $BackupPath) }
Start-Sleep -Seconds 2
$after = Get-UrlStatus $TestUrl
Write-Output ('After: W3SVC {0}; site {1}; pool {2}; {3} -> {4}' -f (Get-State 'service'), $siteState, $poolState, $TestUrl, (Format-Answer $after))
if ($after -ne 200) { Exit-Result 2 ('Result: stopped partway - the site runs but the address does not answer 200: check the binding (port 80, host name) and the firewall. The state before the change is in {0}.' -f $BackupPath) }
Exit-Result 0 'Result: fixed - the publication folder answers over HTTP again.'
'@
        },
        @{
            Id             = 'RP-25'
            Title          = 'Empty the Online Responder''s response cache when it still answers "good" for a revoked certificate'
            ScriptName     = 'Fix-OcspStaleAnswer.ps1'
            State          = 'UnderRevision'
            StateWhy       = 'Not offered yet: the script was revised and proven again in a lab, and it waits for an independent check before it can be offered.'
            Repairs        = 'ocsp-response-cache-stale'
            Class          = 'Repair'
            AppliesTo      = @(
                @{ StatusCode = 'STALE_DATA'; Topic = 'OCSP_REVOKED_ANSWERED_GOOD'; Category = 'OCSP'; MessageLike = '*comes from its response cache*' }
            )
            WhyItHappens   = 'The Windows Online Responder signs an answer once and keeps it in a response cache inside the IIS worker process of its /ocsp application (pool OCSPISAPIAppPool), per identical request, until the answer''s next update (the next update of the CRL it was built from: days or weeks). It does not drop cached answers when it loads a newer CRL, and the cache is not in the Online Responder service, so restarting the service does not clear it. Clients that ask the same question keep getting "good" for a revoked certificate.'
            WhyTheFixWorks = 'Recycling the responder''s application pool empties that cache; the next request is answered from the revocation data the responder already holds (the newest CRL), so the revoked certificate is answered "revoked".'
            Safety         = 'The script recycles the pool only when the responder answers "good" for the certificate AND the CA''s current CRL (downloaded from the certificate''s own HTTP CRL addresses) lists it as revoked; otherwise it stops without a change. A recycle changes no setting. Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.'
            RightsNeeded   = 'Local administrator on the OCSP host.'
            WhereToRun     = 'On the OCSP host that answers, in an elevated Windows PowerShell 5.1 window, with the revoked certificate (public part) saved to a file: the finding names its serial number; the CA console (Revoked Certificates) can save it.'
            Parameters     = @(
                @{ Name = 'CertificateFile'; Required = $true; Default = ''; Description = 'Path of the revoked certificate (.cer, public part only) that the responder still answers "good" for.' },
                @{ Name = 'IssuerFile'; Required = $false; Default = ''''''; Description = 'Path of the issuing CA''s certificate; when empty, it is looked up in this computer''s certificate stores.' },
                @{ Name = 'ResponderUrl'; Required = $false; Default = ''''''; Description = 'The responder address; when empty, the OCSP address in the certificate is used.' },
                @{ Name = 'PoolName'; Required = $false; Default = '''OCSPISAPIAppPool'''; Description = 'The IIS application pool of the Online Responder (OCSPISAPIAppPool is the name setup gives it).' },
                @{ Name = 'BackupPath'; Required = $false; Default = '(Join-Path $env:ProgramData (''MSPKI-HealthCheck\Backups\RP-25-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Description = 'Folder for the record of the answers and CRL check before the change (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).' },
                @{ Name = 'TimeoutSeconds'; Required = $false; Default = '15'; Description = 'Time limit in seconds for each request.' }
            )
            HowToVerify    = 'The script ends with "Result: fixed" only after the same OCSP question is answered "revoked"; a second run says "Result: nothing to do". Then check a client: certutil -verify -urlfetch <certificate> must no longer report "Verified OCSP" for it.'
            HowToUndo      = 'None is needed and none is possible: the recycle only emptied a cache, which fills again with each new answer.'
            RiskLevel      = 'Low: it recycles one IIS application pool, which changes no setting; it acts only when the responder answers "good" for a certificate that the CA''s current CRL lists as revoked.'
            RestartImpact  = 'Recycles the Online Responder application pool: about 5 seconds in the lab; OCSP requests in that moment fail and clients retry or fall back to the CRL'
            ProvenOn       = '2026-12-05'
            Proof          = @{ Session = 'FIX-6'; Injected = '2026-12-05'; Detected = '2026-12-01'; Fixed = '2026-12-05'; Verified = '2026-12-05'; Undone = '2026-12-01'; UndoHow = 'FIX-6: the repaired script (DER reading, pool check) fixed the live fault on the OCSP host ("good" from the cache, then "revoked" after the recycle), a second run said nothing to do, and it refused a computer without an Online Responder. The product did not see the fault in FIX-6 (F6-03: the responder serves three CAs and its one request is built for another CA), so detection and the undo cycle are those of FIX-5: the cache itself cannot be put back; proven like RP-01: the fault created again (a second test certificate answered "good", then revoked and the CRL loaded by the responder), detected again, then the script again'; DetectedAs = 'Fail STALE_DATA, topic OCSP_REVOKED_ANSWERED_GOOD, first cause the response cache (both accounts, FIX-5 B2); not seen in FIX-6 (F6-03)'; History = 'Repaired in FIX-6 for AUDIT-6B A6B-12 (the CRL and the certificate''s addresses are read as DER, the same in every display language; the pool must be started; the record is kept under ProgramData); its cause is confirmed by the run (F4-05). Re-proven in the lab in FIX-6. Waits for verification by another session and an owner decision (docs/FIX-MODE.md 12.5). NIGHT-3 (owner decision F11-2): the script now follows the exit-code convention; that alone does not change the state.' }
            Script         = @'
<#
Fix: an Online Responder keeps answering "good" for a certificate that its CA has revoked, because the IIS web proxy of the responder
serves a response it signed and cached before the revocation (fix script RP-25).
Run ON THE OCSP HOST in an elevated Windows PowerShell 5.1 window, as a local administrator.
Example: .\Fix-OcspStaleAnswer.ps1 -CertificateFile C:\Temp\revoked.cer

Why the fault happens: the Windows Online Responder signs an answer once and keeps it in a response cache inside the IIS worker process
of its /ocsp application (pool OCSPISAPIAppPool), per identical request, until the answer's next update (the next update of the CRL it was
built from: days or weeks). It does not drop cached answers when it loads a newer CRL, and the cache is not in the Online Responder
service, so restarting the service does not clear it. Clients that ask the same question keep getting "good" for a revoked certificate.
Why the fix works: recycling the responder's application pool empties that cache; the next request is answered from the revocation data
the responder already holds (the newest CRL), so the revoked certificate is answered "revoked".
Safety: the script recycles the pool only when the responder answers "good" for the certificate AND the CA's current CRL (downloaded from
the certificate's own HTTP CRL addresses) lists it as revoked; otherwise it stops without a change. A recycle changes no setting.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the state before the change is in the
printed backup folder).
Undo: none is needed and none is possible: the recycle only emptied a cache, which fills again with each new answer. (Clients that cached
the old answer themselves keep it until it expires; certutil -urlcache * delete empties a Windows client's cache.)
#>
[CmdletBinding()]
param(
    # Path of the revoked certificate (.cer, public part only) that the responder still answers "good" for.
    [Parameter(Mandatory = $true)][string]$CertificateFile,
    # Path of the issuing CA's certificate; when empty, it is looked up in this computer's certificate stores.
    [string]$IssuerFile = '',
    # The responder address; when empty, the OCSP address in the certificate is used.
    [string]$ResponderUrl = '',
    # The IIS application pool of the Online Responder (OCSPISAPIAppPool is the name setup gives it).
    [string]$PoolName = 'OCSPISAPIAppPool',
    # Folder for the record of the answers and CRL check before the change (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-25-{0:yyyyMMdd-HHmmss}' -f (Get-Date))),
    # Time limit in seconds for each request.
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
Import-Module WebAdministration
# --- small helpers: DER encoding and reading, and plain HTTP (no proxy, no credentials) ---
function New-Der([byte]$Tag, [byte[]]$Content) {
    $n = $Content.Length
    $len = $(if ($n -lt 0x80) { [byte[]]@($n) } elseif ($n -lt 0x100) { [byte[]]@(0x81, $n) } else { [byte[]]@(0x82, [byte]($n -shr 8), [byte]($n -band 0xFF)) })
    return [byte[]](@($Tag) + $len + $Content)
}
function Read-Tlv([byte[]]$B, [int]$At) {
    $l = [int]$B[$At + 1]; $h = 2
    if ($l -ge 0x80) { $k = $l - 0x80; $l = 0; for ($i = 0; $i -lt $k; $i++) { $l = ($l * 256) + $B[$At + 2 + $i] }; $h = 2 + $k }
    return @{ Tag = $B[$At]; Start = $At + $h; End = $At + $h + $l }
}
function Get-Children([byte[]]$B, $T) { $out = @(); $p = $T.Start; while ($p -lt $T.End) { $c = Read-Tlv $B $p; $out += , $c; $p = $c.End }; return , $out }
# The URIs (GeneralName [6]) anywhere inside a DER value: the addresses of an extension, read as DER, never as formatted text (that text
# depends on the display language).
function Get-ExtensionUris([byte[]]$B) {
    $out = New-Object System.Collections.ArrayList
    $walk = { param([int]$From, [int]$To) $p = $From; while ($p -lt $To) { $x = Read-Tlv $B $p; if ($x.Tag -eq 0x86) { [void]$out.Add([Text.Encoding]::ASCII.GetString($B, $x.Start, $x.End - $x.Start)) } elseif (($x.Tag -band 0x20) -ne 0) { & $walk $x.Start $x.End }; $p = $x.End } }
    & $walk 0 $B.Length
    return $out.ToArray()
}
# The OCSP addresses of an Authority Information Access extension (access method 1.3.6.1.5.5.7.48.1).
function Get-AiaOcspUris([byte[]]$B) {
    $out = @()
    foreach ($ad in (Get-Children $B (Read-Tlv $B 0))) {
        $k = Get-Children $B $ad
        if ($k.Count -ge 2 -and $k[0].Tag -eq 0x06 -and $k[1].Tag -eq 0x86 -and [BitConverter]::ToString($B, $k[0].Start, $k[0].End - $k[0].Start) -eq '2B-06-01-05-05-07-30-01') { $out += [Text.Encoding]::ASCII.GetString($B, $k[1].Start, $k[1].End - $k[1].Start) }
    }
    return $out
}
# The serial numbers a CRL lists (hex, leading zeros removed) and its Freshest CRL (delta) addresses, read from its DER.
function Get-CrlSerials([byte[]]$B) {
    $k = Get-Children $B ((Get-Children $B (Read-Tlv $B 0))[0])
    $i = $(if ($k[0].Tag -eq 0x02) { 1 } else { 0 }) + 3
    if ($i -lt $k.Count -and ($k[$i].Tag -eq 0x17 -or $k[$i].Tag -eq 0x18)) { $i++ }
    $serials = @(); $fresh = @()
    if ($i -lt $k.Count -and $k[$i].Tag -eq 0x30) {
        foreach ($entry in (Get-Children $B $k[$i])) { $s = (Get-Children $B $entry)[0]; $serials += ([BitConverter]::ToString($B, $s.Start, $s.End - $s.Start) -replace '-', '').TrimStart('0') }
        $i++
    }
    if ($i -lt $k.Count -and $k[$i].Tag -eq 0xA0) {
        foreach ($x in (Get-Children $B ((Get-Children $B $k[$i])[0]))) {
            $p = Get-Children $B $x
            if ([BitConverter]::ToString($B, $p[0].Start, $p[0].End - $p[0].Start) -eq '55-1D-2E') { $v = $p[$p.Count - 1]; $fresh += @(Get-ExtensionUris ([byte[]]$B[$v.Start..($v.End - 1)])) }
        }
    }
    return @{ Serials = $serials; Fresh = $fresh }
}
function Invoke-Get([string]$Url) {
    $r = [Net.HttpWebRequest]::Create($Url); $r.Proxy = $null; $r.UseDefaultCredentials = $false; $r.Timeout = $TimeoutSeconds * 1000; $r.AllowAutoRedirect = $false
    $resp = $r.GetResponse(); try { $ms = New-Object IO.MemoryStream; $resp.GetResponseStream().CopyTo($ms); return , $ms.ToArray() } finally { $resp.Close() }
}
# Asks the responder (RFC 6960 GET form, the same request a Windows client sends) and returns the answer for this certificate.
function Get-OcspAnswer($Cert, $Issuer, [string]$Url) {
    $sha1 = [Security.Cryptography.SHA1]::Create()
    $serial = $Cert.GetSerialNumber(); [array]::Reverse($serial); if ($serial[0] -ge 0x80) { $serial = [byte[]](@(0) + $serial) }
    $alg = New-Der 0x30 ([byte[]](0x06, 0x05, 0x2B, 0x0E, 0x03, 0x02, 0x1A, 0x05, 0x00))
    $certId = New-Der 0x30 ([byte[]]($alg + (New-Der 0x04 $sha1.ComputeHash($Cert.IssuerName.RawData)) + (New-Der 0x04 $sha1.ComputeHash($Issuer.PublicKey.EncodedKeyValue.RawData)) + (New-Der 0x02 $serial)))
    $req = New-Der 0x30 (New-Der 0x30 (New-Der 0x30 (New-Der 0x30 $certId)))
    $b = Invoke-Get ('{0}/{1}' -f $Url.TrimEnd('/'), [Uri]::EscapeDataString([Convert]::ToBase64String($req)))
    $top = Get-Children $b (Read-Tlv $b 0)
    $status = [int]$b[$top[0].Start]
    if ($status -ne 0) { return @{ Status = ('OCSP error status {0}' -f $status); ProducedAt = '' } }
    $basic = Read-Tlv $b (Get-Children $b (Read-Tlv $b $top[1].Start))[1].Start
    $data = (Get-Children $b $basic)[0]
    $kids = Get-Children $b $data
    $produced = @($kids | Where-Object { $_.Tag -eq 0x18 })[0]
    $responses = @($kids | Where-Object { $_.Tag -eq 0x30 })[-1]
    $single = (Get-Children $b $responses)[0]
    $tag = (Get-Children $b $single)[1].Tag
    $word = $(switch ($tag) { 0x80 { 'good' } 0xA1 { 'revoked' } 0x82 { 'unknown' } default { 'unreadable' } })
    return @{ Status = $word; ProducedAt = [Text.Encoding]::ASCII.GetString($b, $produced.Start, $produced.End - $produced.Start) }
}
# 1. Precheck (read-only).
if ($null -eq (Get-Service -Name OCSPSvc -ErrorAction SilentlyContinue)) { Exit-Result 1 'Result: not fixed - this computer has no Online Responder: run the script on the OCSP host that answers. Nothing was changed.' }
if (-not (Test-Path ('IIS:\AppPools\{0}' -f $PoolName))) { Exit-Result 1 ('Result: not fixed - no application pool {0} on this server. Nothing was changed.' -f $PoolName) }
$pool = Get-Item ('IIS:\AppPools\{0}' -f $PoolName)
if ($pool.State -ne 'Started') { Exit-Result 1 ('Result: not fixed - the pool {0} is {1}, not started: a recycle would start it; start the responder''s pool on purpose first. Nothing was changed.' -f $PoolName, $pool.State) }
$cert = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2((Resolve-Path -LiteralPath $CertificateFile).Path)
$issuer = $null
if ($IssuerFile) { $issuer = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2((Resolve-Path -LiteralPath $IssuerFile).Path) }
else { $issuer = @(Get-ChildItem Cert:\LocalMachine\CA, Cert:\LocalMachine\Root | Where-Object { $_.Subject -eq $cert.Issuer })[0] }
if ($null -eq $issuer) { Exit-Result 1 'Result: not fixed - the issuing CA certificate was not found on this computer: give -IssuerFile. Nothing was changed.' }
$aia = ($cert.Extensions | Where-Object { $_.Oid.Value -eq '1.3.6.1.5.5.7.1.1' })
if (-not $ResponderUrl -and $aia) { $ResponderUrl = @(Get-AiaOcspUris $aia.RawData | Where-Object { $_ -match '^http://' })[0] }
if (-not $ResponderUrl) { Exit-Result 1 'Result: not fixed - the certificate names no OCSP address: give -ResponderUrl. Nothing was changed.' }
$before = Get-OcspAnswer $cert $issuer $ResponderUrl
Write-Output ('Before: {0} answers "{1}" for serial {2} (answer produced {3})' -f $ResponderUrl, $before.Status, $cert.SerialNumber, $before.ProducedAt)
if ($before.Status -ne 'good') { Exit-Result 0 ('Result: nothing to do - the responder does not answer "good" for this certificate (it answers "{0}").' -f $before.Status) }
$cdp = ($cert.Extensions | Where-Object { $_.Oid.Value -eq '2.5.29.31' })
$crlUrls = @(); if ($cdp) { $crlUrls = @(Get-ExtensionUris $cdp.RawData | Where-Object { $_ -match '^http://' }) }
if ($crlUrls.Count -eq 0) { Exit-Result 1 'Result: not fixed - the certificate names no HTTP CRL address, so the script cannot confirm the revocation. Nothing was changed.' }
$revokedIn = @()
$serialHex = $cert.SerialNumber.TrimStart('0')
foreach ($u in $crlUrls) {
    $crl = Get-CrlSerials (Invoke-Get $u)
    if ($crl.Serials -contains $serialHex) { $revokedIn += $u }
    foreach ($d in @($crl.Fresh | Where-Object { $_ -match '^http://' })) { if ((Get-CrlSerials (Invoke-Get $d)).Serials -contains $serialHex) { $revokedIn += $d } }
}
Write-Output ('The CA''s current CRL lists the certificate as revoked: {0}' -f $(if ($revokedIn) { $revokedIn -join ', ' } else { 'no' }))
if ($revokedIn.Count -eq 0) { Exit-Result 0 'Result: nothing to do - the CA''s current CRLs do not list this certificate as revoked, so "good" is the right answer (publish the CRL first if the revocation is new).' }
# 2. Backup (a record of the state; a recycle changes no setting).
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
('{0}: responder {1} answered "{2}" (produced {3}); revoked in: {4}' -f (Get-Date).ToUniversalTime().ToString('o'), $ResponderUrl, $before.Status, $before.ProducedAt, ($revokedIn -join ', ')) | Out-File (Join-Path $BackupPath 'answer-before.txt')
if (-not (Test-Path (Join-Path $BackupPath 'answer-before.txt'))) { Exit-Result 1 'Result: not fixed - the record could not be written; nothing was changed.' }
Write-Output ('Record written to {0}' -f $BackupPath)
# 3. Change: recycle the responder's application pool (empties its response cache).
$changed = $true
Restart-WebAppPool -Name $PoolName
Start-Sleep -Seconds 5
# 4. Verify: the same question now gets "revoked".
$after = Get-OcspAnswer $cert $issuer $ResponderUrl
Write-Output ('After: {0} answers "{1}" (answer produced {2})' -f $ResponderUrl, $after.Status, $after.ProducedAt)
if ($after.Status -ne 'revoked') { Exit-Result 2 ('Result: stopped partway - the pool was restarted (that changes no setting), but the responder still does not answer "revoked": it may not have loaded the newest CRL yet (wait for its CRL refresh interval, then run the script again), or another responder of the array answered. The state before the change is in {0}.' -f $BackupPath) }
Exit-Result 0 'Result: fixed - the responder answers "revoked" for the certificate.'
'@
        }
    )
}
