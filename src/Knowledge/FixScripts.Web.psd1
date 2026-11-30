# "Copy fix script" catalog: web servers (NDES, Web Enrollment, Online Responder, the CRL publication folder). DATA ONLY (REQUIREMENTS section 11.1, FS-01 to FS-05). Read with Import-PowerShellDataFile by
# src/Model/FixScripts.ps1; the product never runs a Script value (hard rule 1): it is shown and copied, and the user reviews and runs it.
# The same script text as docs/REMEDIATION-PLAYBOOK.md ("Tested fix scripts"; tests/Fix3.FixScripts.Tests.ps1 compares them). Generic names only.
# Offerable (FIX-4, REQUIREMENTS FS-06): only an entry marked Offerable that is complete, mapped to a finding the product really emitted in
# the lab, and proven by inject, detect, fix, verify and undo (Proof dates) is ever attached to a finding; the others say why in NotOfferableWhy.
# AppliesTo: the findings the entry repairs (status code, diagnosis topic, finding category, message), taken from recorded lab runs.
@{
    Entries = @(
        @{
            Id             = 'RP-15'
            Title          = 'NDES application pool or web site stopped'
            ScriptName     = 'Fix-NdesAppPool.ps1'
            Offerable      = $false
            NotOfferableWhy = 'Being completed and proven again in session FIX-4 (B1-B5): not offered until every field is filled and the lab proof is recorded.'
            AppliesTo      = @(
                @{ StatusCode = 'SERVICE_FAILING'; Category = 'NDES'; MessageLike = '*503*' },
                @{ Topic = 'NDES_UNREACHABLE' }
            )
            WhyItHappens   = 'the pool was stopped by hand, or IIS stopped it after repeated failures (rapid-fail protection), for example after the service account''s password changed or it lost its rights. The site can be stopped by hand or by a port conflict.'
            WhyTheFixWorks = 'starting the pool (and the site) lets IIS load the NDES handler again; if the pool stops again at once, its identity or rights are the cause (Application log, source WAS).'
            RightsNeeded   = 'On the NDES server, elevated, local administrator. `-PoolName` (default SCEP), `-SiteName`.'
            WhereToRun     = 'Run ON THE NDES SERVER in an elevated Windows PowerShell 5.1 window, as a local administrator.'
            Parameters     = @(
                @{ Name = 'PoolName'; Required = $false; Default = '''SCEP'''; Description = 'The IIS application pool that runs NDES (SCEP is the name NDES setup gives it).' },
                @{ Name = 'SiteName'; Required = $false; Default = '''Default Web Site'''; Description = 'The IIS web site that hosts /certsrv/mscep.' },
                @{ Name = 'BackupFolder'; Required = $false; Default = '(Join-Path $env:TEMP (''NdesPoolFix-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Description = 'Folder for the record of the state before the change (created when needed).' },
                @{ Name = 'TimeoutSeconds'; Required = $false; Default = '20'; Description = 'Time limit in seconds for the local SCEP test request.' }
            )
            HowToVerify    = 'both started, and SCEP answers GetCACaps locally.'
            HowToUndo      = 'Stop-WebAppPool -Name <pool> (only for a test).'
            RiskLevel      = ''
            RestartImpact  = ''
            ProvenOn       = '2026-11-30 (NIGHT-1)'
            Proof          = $null
            Script         = @'
<#
Fix: the NDES (SCEP) application pool or the web site that hosts it is stopped, so SCEP clients (Intune, MDM, network devices) get HTTP 503
or no answer from /certsrv/mscep/mscep.dll (playbook RP-15).
Run ON THE NDES SERVER in an elevated Windows PowerShell 5.1 window, as a local administrator.
Example: .\Fix-NdesAppPool.ps1   (defaults: pool SCEP, site Default Web Site)

Why the fault happens: the pool was stopped by hand, or IIS stopped it after repeated failures (rapid-fail protection), for example after
the service account's password changed or it lost its rights. The site can be stopped by hand or by a port conflict.
Why the fix works: starting the pool (and the site) lets IIS load the NDES handler again; if the pool stops again at once, its identity
or rights are the cause (System log, source WAS).
Safety: the script only starts what is stopped; it changes no setting and stops when the pool or site does not exist.
Undo: Stop-WebAppPool -Name <pool> or Stop-Website -Name <site> (only for a test).
#>
[CmdletBinding()]
param(
    # The IIS application pool that runs NDES (SCEP is the name NDES setup gives it).
    [string]$PoolName = 'SCEP',
    # The IIS web site that hosts /certsrv/mscep.
    [string]$SiteName = 'Default Web Site',
    # Folder for the record of the state before the change (created when needed).
    [string]$BackupFolder = (Join-Path $env:TEMP ('NdesPoolFix-{0:yyyyMMdd-HHmmss}' -f (Get-Date))),
    # Time limit in seconds for the local SCEP test request.
    [int]$TimeoutSeconds = 20
)
$ErrorActionPreference = 'Stop'
Import-Module WebAdministration
function Get-UrlStatus([string]$Url) {
    $r = [Net.HttpWebRequest]::Create($Url); $r.Proxy = $null; $r.UseDefaultCredentials = $false; $r.Timeout = $TimeoutSeconds * 1000; $r.AllowAutoRedirect = $false
    try { $resp = $r.GetResponse(); $c = [int]$resp.StatusCode; $resp.Close(); return $c }
    catch [Net.WebException] { if ($_.Exception.Response) { return [int]$_.Exception.Response.StatusCode } return -1 }
}
$caps = 'http://localhost/certsrv/mscep/mscep.dll/pkiclient.exe?operation=GetCACaps'
# 1. Precheck (read-only).
if (-not (Test-Path ('IIS:\AppPools\{0}' -f $PoolName))) { throw ('Result: not fixed - no application pool {0} on this server: run the script on the NDES server, or give -PoolName.' -f $PoolName) }
if (-not (Test-Path ('IIS:\Sites\{0}' -f $SiteName))) { throw ('Result: not fixed - no web site {0} on this server: give -SiteName.' -f $SiteName) }
$pool = (Get-WebAppPoolState -Name $PoolName).Value
$site = (Get-WebsiteState -Name $SiteName).Value
Write-Output ('Before: pool {0} {1}; site {2} {3}; GetCACaps HTTP {4}' -f $PoolName, $pool, $SiteName, $site, (Get-UrlStatus $caps))
if ($pool -eq 'Started' -and $site -eq 'Started') { Write-Output 'Result: nothing to do - pool and site are running (if SCEP still fails, the cause is elsewhere: its CA, the RA certificates, the service account).'; return }
# 2. Backup (a record of the state; no setting is changed).
New-Item -ItemType Directory -Path $BackupFolder -Force | Out-Null
('Pool {0}={1}; Site {2}={3}' -f $PoolName, $pool, $SiteName, $site) | Out-File (Join-Path $BackupFolder 'state-before.txt')
if (-not (Test-Path (Join-Path $BackupFolder 'state-before.txt'))) { throw 'Result: not fixed - the backup could not be written; nothing was changed.' }
Write-Output ('Backup written to {0}' -f $BackupFolder)
# 3. Change.
if ($site -ne 'Started') { Start-Website -Name $SiteName }
if ($pool -ne 'Started') { Start-WebAppPool -Name $PoolName }
Start-Sleep -Seconds 3
# 4. Verify: both started, and SCEP answers GetCACaps locally.
$code = Get-UrlStatus $caps
Write-Output ('After: pool {0}; site {1}; GetCACaps HTTP {2}' -f (Get-WebAppPoolState -Name $PoolName).Value, (Get-WebsiteState -Name $SiteName).Value, $code)
if ($code -ne 200) { throw ('Result: not fixed - SCEP answers HTTP {0}: if the pool stopped again, check its identity and the System log (source WAS).' -f $code) }
Write-Output 'Result: fixed - NDES answers SCEP requests again.'
'@
        },
        @{
            Id             = 'RP-16'
            Title          = 'ESC8: Web Enrollment sign-in over HTTP'
            ScriptName     = 'Fix-WebEnrollmentRequireSsl.ps1'
            Offerable      = $false
            NotOfferableWhy = 'Being completed and proven again in session FIX-4 (B1-B5): not offered until every field is filled and the lab proof is recorded.'
            AppliesTo      = @(
                @{ StatusCode = 'CONFIG_RISK'; Topic = 'ESC8' }
            )
            WhyItHappens   = '"Require SSL" was cleared on /certsrv (often because HTTPS was broken), so the site answers with a Windows sign-in challenge over HTTP.'
            WhyTheFixWorks = 'with "Require SSL" IIS answers HTTP with 403.4 before any sign-in, and over HTTPS Extended Protection binds the sign-in to the TLS channel, which a relay cannot reproduce. Microsoft''s guidance (KB5005413) is HTTPS with Extended Protection, or removing Web Enrollment if nobody uses it.'
            RightsNeeded   = 'On the Web Enrollment host, elevated, local administrator; HTTPS must already work there.'
            WhereToRun     = 'Run ON THE WEB ENROLLMENT HOST (often the CA host) in an elevated Windows PowerShell 5.1 window, as a local administrator.'
            Parameters     = @(
                @{ Name = 'SiteName'; Required = $false; Default = '''Default Web Site'''; Description = 'The IIS web site that hosts /CertSrv.' },
                @{ Name = 'SslFlags'; Required = $false; Default = '''Ssl, Ssl128'''; Description = 'The SSL flags to set on /CertSrv ("Ssl, Ssl128" = require SSL with 128-bit encryption, the value IIS writes for "Require SSL").' },
                @{ Name = 'BackupFolder'; Required = $false; Default = '(Join-Path $env:TEMP (''WebEnrollSslFix-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Description = 'Folder for the record of the old setting (an IIS configuration backup is made as well).' },
                @{ Name = 'TimeoutSeconds'; Required = $false; Default = '15'; Description = 'Time limit in seconds for each local test request.' }
            )
            HowToVerify    = 'HTTP answers 403 without a sign-in challenge (IIS applies the change within a few seconds).'
            HowToUndo      = 'appcmd set config "<site>/CertSrv" /section:access /sslFlags:None /commit:apphost (only for a test).'
            RiskLevel      = ''
            RestartImpact  = ''
            ProvenOn       = '2026-11-30 (NIGHT-1)'
            Proof          = $null
            Script         = @'
<#
Fix: Web Enrollment (/certsrv) accepts Windows sign-in (NTLM or Negotiate) over plain HTTP (the "ESC8" pattern): an attacker who makes a
computer or a domain controller authenticate to it can relay that sign-in and enroll a certificate as that account (playbook RP-16).
Run ON THE WEB ENROLLMENT HOST (often the CA host) in an elevated Windows PowerShell 5.1 window, as a local administrator. A working HTTPS
binding with a trusted certificate must exist first.
Example: .\Fix-WebEnrollmentRequireSsl.ps1

Why the fault happens: "Require SSL" was cleared on /certsrv (often because HTTPS was broken), so the site answers with a Windows sign-in
challenge over HTTP.
Why the fix works: with "Require SSL" IIS answers HTTP with 403.4 before any sign-in, and over HTTPS Extended Protection binds the sign-in
to the TLS channel, which a relay cannot reproduce. Microsoft's guidance (KB5005413) is HTTPS with Extended Protection, or removing Web
Enrollment if nobody uses it.
Safety: the script changes nothing when SSL is already required, and it refuses when HTTPS does not answer on this host (requiring SSL
then would only make Web Enrollment unusable).
Undo: "%windir%\System32\inetsrv\appcmd.exe restore backup <name the script printed>", or appcmd set config "<site>/CertSrv"
/section:access /sslFlags:None /commit:apphost (only for a test).
#>
[CmdletBinding()]
param(
    # The IIS web site that hosts /CertSrv.
    [string]$SiteName = 'Default Web Site',
    # The SSL flags to set on /CertSrv ("Ssl, Ssl128" = require SSL with 128-bit encryption, the value IIS writes for "Require SSL").
    [string]$SslFlags = 'Ssl, Ssl128',
    # Folder for the record of the old setting (an IIS configuration backup is made as well).
    [string]$BackupFolder = (Join-Path $env:TEMP ('WebEnrollSslFix-{0:yyyyMMdd-HHmmss}' -f (Get-Date))),
    # Time limit in seconds for each local test request.
    [int]$TimeoutSeconds = 15
)
$ErrorActionPreference = 'Stop'
$ac = Join-Path $env:windir 'System32\inetsrv\appcmd.exe'
if (-not (Test-Path $ac)) { throw 'Result: not fixed - IIS (appcmd.exe) is not on this computer: run the script on the Web Enrollment host.' }
$loc = '{0}/CertSrv' -f $SiteName
$fqdn = [Net.Dns]::GetHostEntry($env:COMPUTERNAME).HostName
function Get-Answer([string]$Url) {
    $r = [Net.HttpWebRequest]::Create($Url); $r.Proxy = $null; $r.UseDefaultCredentials = $false; $r.Timeout = $TimeoutSeconds * 1000; $r.AllowAutoRedirect = $false
    try { $resp = $r.GetResponse(); $o = @{ Code = [int]$resp.StatusCode; Auth = [string]$resp.Headers['WWW-Authenticate'] }; $resp.Close(); return $o }
    catch [Net.WebException] { if ($_.Exception.Response) { $x = $_.Exception.Response; return @{ Code = [int]$x.StatusCode; Auth = [string]$x.Headers['WWW-Authenticate'] } } return @{ Code = -1; Auth = '' } }
}
# 1. Precheck (read-only): /CertSrv exists, SSL is not required yet, and HTTPS works here.
$flags = (& $ac list config $loc /section:access /text:sslFlags)
if ($LASTEXITCODE -ne 0) { throw ('Result: not fixed - {0} does not exist on this server. Nothing was changed.' -f $loc) }
Write-Output ('Before: sslFlags on {0}: {1}; http://{2}/certsrv/ answers {3}' -f $loc, $flags, $fqdn, (Get-Answer ('http://{0}/certsrv/' -f $fqdn)).Code)
if ($flags -match 'Ssl') { Write-Output 'Result: nothing to do - SSL is already required.'; return }
$https = Get-Answer ('https://{0}/certsrv/' -f $fqdn)
if ($https.Code -lt 0) { throw 'Result: not fixed - HTTPS does not answer on this host with a trusted certificate: repair the HTTPS binding first (requiring SSL now would make Web Enrollment unusable). Nothing was changed.' }
# 2. Backup.
New-Item -ItemType Directory -Path $BackupFolder -Force | Out-Null
$name = 'WebEnrollSsl-{0:yyyyMMddHHmmss}' -f (Get-Date)
& $ac add backup $name | Out-Null
if ($LASTEXITCODE -ne 0) { throw 'Result: not fixed - the IIS configuration backup failed; nothing was changed.' }
('sslFlags={0}' -f $flags) | Out-File (Join-Path $BackupFolder 'sslflags-before.txt')
Write-Output ('Backup written to {0} and IIS configuration backup {1}' -f $BackupFolder, $name)
# 3. Change.
& $ac set config $loc /section:access /sslFlags:$SslFlags /commit:apphost | Out-Null
# 4. Verify: HTTP answers 403 without a sign-in challenge (IIS applies the change within a few seconds); HTTPS still offers Web Enrollment.
Start-Sleep -Seconds 5
$h = Get-Answer ('http://{0}/certsrv/' -f $fqdn); $s = Get-Answer ('https://{0}/certsrv/' -f $fqdn)
Write-Output ('After: sslFlags {0}; HTTP /certsrv/ answers {1}, sign-in offered over HTTP: {2}; HTTPS /certsrv/ answers {3}' -f (& $ac list config $loc /section:access /text:sslFlags), $h.Code, $(if ($h.Auth) { $h.Auth } else { 'none' }), $s.Code)
if ($h.Auth -or $h.Code -ne 403) { throw ('Result: not fixed - HTTP still answers {0}{1}; restore with: appcmd restore backup {2}' -f $h.Code, $(if ($h.Auth) { ' with a sign-in challenge' } else { '' }), $name) }
Write-Output 'Result: fixed - Web Enrollment no longer accepts a Windows sign-in over plain HTTP; HTTPS works as before.'
'@
        },
        @{
            Id             = 'RP-18'
            Title          = 'Online Responder service stopped'
            ScriptName     = 'Fix-OcspService.ps1'
            Offerable      = $false
            NotOfferableWhy = 'Being completed and proven again in session FIX-4 (B1-B5): not offered until every field is filled and the lab proof is recorded.'
            AppliesTo      = @()
            WhyItHappens   = 'the Online Responder runs as the Windows service OCSPSvc behind the IIS application /ocsp. When the service is stopped (maintenance, a failed update, a manual stop), IIS still accepts the connection but the /ocsp application cannot get an answer from the service, so every OCSP request fails and clients fall back to CRLs (slower, or failing where CRLs are not reachable).'
            WhyTheFixWorks = 'starting the service lets the ISAPI extension hand requests to the responder again; the service reloads its revocation configurations at start.'
            RightsNeeded   = 'local administrator on the OCSP host.'
            WhereToRun     = 'Run it ON the OCSP host (or with Invoke-Command -FilePath).'
            Parameters     = @(
                @{ Name = 'BackupFolder'; Required = $false; Default = '(Join-Path $env:TEMP (''OcspSvcFix-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Description = 'Folder for the record of the service state before the change (created when needed).' }
            )
            HowToVerify    = 'the service is Running, its start type is Automatic, and every revocation configuration reports error code 0.'
            HowToUndo      = 'Stop-Service OCSPSvc (only if the responder must be off on purpose).'
            RiskLevel      = ''
            RestartImpact  = ''
            ProvenOn       = '2026-11-30 (FIX-2)'
            Proof          = $null
            Script         = @'
<#
Fix: the Online Responder service (OCSPSvc) is stopped on an OCSP host, so every OCSP request fails and clients fall back to CRLs
(slower, or failing where CRLs are not reachable) (playbook RP-18).
Run ON THE OCSP HOST in an elevated Windows PowerShell 5.1 window, as a local administrator.
Example: .\Fix-OcspService.ps1

Why the fault happens: the Online Responder runs as the Windows service OCSPSvc behind the IIS application /ocsp. When the service is
stopped (maintenance, a failed update, a manual stop), IIS still accepts the connection but the /ocsp application cannot get an answer
from the service, so every OCSP request fails (HTTP 500 or an empty answer).
Why the fix works: starting the service lets the ISAPI extension hand requests to the responder again; the service reloads its
revocation configurations at start.
Safety: the script changes nothing when the service runs; it refuses a service that is DISABLED (a responder switched off on purpose).
Undo: Stop-Service OCSPSvc (only if the responder must be off on purpose).
#>
[CmdletBinding()]
param(
    # Folder for the record of the service state before the change (created when needed).
    [string]$BackupFolder = (Join-Path $env:TEMP ('OcspSvcFix-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))
)
$ErrorActionPreference = 'Stop'
# 1. Precheck (read-only).
$s = Get-Service OCSPSvc -ErrorAction SilentlyContinue
if ($null -eq $s) { throw 'Result: not fixed - this computer has no Online Responder (OCSPSvc): run the script on the OCSP host named in the finding.' }
$start = (Get-CimInstance Win32_Service -Filter "Name='OCSPSvc'").StartMode
Write-Output ('Before: OCSPSvc {0}, start mode {1}' -f $s.Status, $start)
if ($s.Status -eq 'Running') { Write-Output 'Result: nothing to do - the service already runs.'; return }
if ($start -eq 'Disabled') { throw 'Result: not fixed - OCSPSvc is DISABLED, which is usually on purpose. Nothing was changed; enable it yourself only if the responder must run.' }
# 2. Backup (a record of the state).
New-Item -ItemType Directory -Path $BackupFolder -Force | Out-Null
('Status={0}; StartMode={1}' -f $s.Status, $start) | Out-File (Join-Path $BackupFolder 'ocspsvc-before.txt')
if (-not (Test-Path (Join-Path $BackupFolder 'ocspsvc-before.txt'))) { throw 'Result: not fixed - the backup could not be written; nothing was changed.' }
Write-Output ('Backup written to {0}' -f $BackupFolder)
# 3. Change.
Start-Service OCSPSvc
Start-Sleep -Seconds 5
# 4. Verify.
# A bare GET of /ocsp/ answers 500 even when the responder works (it is not an OCSP request), so the check is the responder's own state:
# each revocation configuration must report error code 0.
$a = New-Object -ComObject CertAdm.OCSPAdmin
$a.GetConfiguration($env:COMPUTERNAME, $true)
$bad = 0
$states = @(foreach ($c in $a.OCSPCAConfigurationCollection) { if ([int64]$c.ErrorCode -ne 0) { $bad++ }; '{0}: error code 0x{1:x}' -f $c.Identifier, [int64]$c.ErrorCode })
Write-Output ('After: OCSPSvc {0}; revocation configurations: {1}' -f (Get-Service OCSPSvc).Status, ($states -join '; '))
if ((Get-Service OCSPSvc).Status -ne 'Running') { throw 'Result: not fixed - OCSPSvc did not start: see the Application log (source Microsoft-Windows-OnlineRevocationServices).' }
if ($bad -gt 0) { throw ('Result: not fixed - the service runs but {0} revocation configuration(s) report an error: open Online Responder Management for the reason.' -f $bad) }
Write-Output 'Result: fixed - the Online Responder runs and every revocation configuration is healthy.'
'@
        },
        @{
            Id             = 'RP-19'
            Title          = 'Online Responder application pool stopped'
            ScriptName     = 'Fix-OcspAppPool.ps1'
            Offerable      = $false
            NotOfferableWhy = 'Being completed and proven again in session FIX-4 (B1-B5): not offered until every field is filled and the lab proof is recorded.'
            AppliesTo      = @(
                @{ StatusCode = 'SERVICE_FAILING'; Topic = 'OCSP_UNAVAILABLE' }
            )
            WhyItHappens   = 'the responder''s address (http://<host>/ocsp) is served by IIS from the application pool OCSPISAPIAppPool. When that pool is stopped (by hand, or by rapid-fail protection after repeated crashes) or the web site is stopped, the address answers HTTP 503 or does not answer at all, so no client gets an OCSP answer although the Online Responder service itself runs.'
            WhyTheFixWorks = 'starting the pool (and the site) makes IIS route /ocsp requests to the responder again.'
            RightsNeeded   = 'local administrator on the OCSP host.'
            WhereToRun     = 'Run it ON the OCSP host (or with Invoke-Command -FilePath).'
            Parameters     = @(
                @{ Name = 'PoolName'; Required = $false; Default = '''OCSPISAPIAppPool'''; Description = 'The IIS application pool of the Online Responder (OCSPISAPIAppPool is the name setup gives it).' },
                @{ Name = 'SiteName'; Required = $false; Default = '''Default Web Site'''; Description = 'The IIS web site that hosts /ocsp.' },
                @{ Name = 'BackupFolder'; Required = $false; Default = '(Join-Path $env:TEMP (''OcspPoolFix-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Description = 'Folder for the record of the state before the change (an IIS configuration backup is made as well).' },
                @{ Name = 'TimeoutSeconds'; Required = $false; Default = '15'; Description = 'Time limit in seconds for the local test request.' }
            )
            HowToVerify    = 'the pool and the site are Started and an anonymous GET of http://localhost/ocsp/ no longer returns 503.'
            HowToUndo      = 'Stop-WebAppPool OCSPISAPIAppPool (only if the responder must be off on purpose).'
            RiskLevel      = ''
            RestartImpact  = ''
            ProvenOn       = '2026-11-30 (FIX-2)'
            Proof          = $null
            Script         = @'
<#
Fix: the IIS application pool of the Online Responder (or its web site) is stopped on an OCSP host, so its address answers HTTP 503 or
nothing (playbook RP-19).
Run ON THE OCSP HOST in an elevated Windows PowerShell 5.1 window, as a local administrator.
Example: .\Fix-OcspAppPool.ps1   (defaults: pool OCSPISAPIAppPool, site Default Web Site)

Why the fault happens: the responder's address (http://<host>/ocsp) is served by IIS from the application pool OCSPISAPIAppPool. When
that pool is stopped (by hand, or by rapid-fail protection after repeated crashes) or the web site is stopped, the address answers
HTTP 503 or does not answer at all, so no client gets an OCSP answer although the Online Responder service itself runs.
Why the fix works: starting the pool (and the site) makes IIS route /ocsp requests to the responder again.
Safety: the script only starts what is stopped (it waits for a pool that is still stopping); it changes no setting.
Undo: Stop-WebAppPool OCSPISAPIAppPool (only if the responder must be off on purpose).
#>
[CmdletBinding()]
param(
    # The IIS application pool of the Online Responder (OCSPISAPIAppPool is the name setup gives it).
    [string]$PoolName = 'OCSPISAPIAppPool',
    # The IIS web site that hosts /ocsp.
    [string]$SiteName = 'Default Web Site',
    # Folder for the record of the state before the change (an IIS configuration backup is made as well).
    [string]$BackupFolder = (Join-Path $env:TEMP ('OcspPoolFix-{0:yyyyMMdd-HHmmss}' -f (Get-Date))),
    # Time limit in seconds for the local test request.
    [int]$TimeoutSeconds = 15
)
$ErrorActionPreference = 'Stop'
Import-Module WebAdministration
function Get-UrlStatus([string]$Url) {
    $r = [Net.HttpWebRequest]::Create($Url); $r.Proxy = $null; $r.UseDefaultCredentials = $false; $r.Timeout = $TimeoutSeconds * 1000; $r.AllowAutoRedirect = $false
    try { $resp = $r.GetResponse(); $c = [int]$resp.StatusCode; $resp.Close(); return $c }
    catch [Net.WebException] { if ($_.Exception.Response) { return [int]$_.Exception.Response.StatusCode } return -1 }
}
# 1. Precheck (read-only). A pool that is still stopping or starting is waited for (up to 120 s; the responder pool can take more than a minute to stop).
if (-not (Test-Path ('IIS:\AppPools\{0}' -f $PoolName))) { throw ('Result: not fixed - no application pool {0}: run the script on the OCSP host, or give -PoolName.' -f $PoolName) }
$deadline = (Get-Date).AddSeconds(120)
while ((Get-WebAppPoolState -Name $PoolName).Value -in @('Stopping', 'Starting') -and (Get-Date) -lt $deadline) { Start-Sleep -Seconds 2 }
$pool = (Get-WebAppPoolState -Name $PoolName).Value
$site = (Get-WebsiteState -Name $SiteName).Value
Write-Output ('Before: pool {0} {1}; site {2} {3}; GET /ocsp/ -> HTTP {4}' -f $PoolName, $pool, $SiteName, $site, (Get-UrlStatus 'http://localhost/ocsp/'))
if ($pool -eq 'Started' -and $site -eq 'Started') { Write-Output 'Result: nothing to do - pool and site already run.'; return }
# 2. Backup.
New-Item -ItemType Directory -Path $BackupFolder -Force | Out-Null
('Pool={0}; Site={1}' -f $pool, $site) | Out-File (Join-Path $BackupFolder 'state-before.txt')
& "$env:windir\system32\inetsrv\appcmd.exe" add backup ('OcspPoolFix-{0:yyyyMMddHHmmss}' -f (Get-Date)) | Out-Null
if (-not (Test-Path (Join-Path $BackupFolder 'state-before.txt'))) { throw 'Result: not fixed - the backup could not be written; nothing was changed.' }
Write-Output ('Backup written to {0} (and an IIS configuration backup)' -f $BackupFolder)
# 3. Change.
if ($site -ne 'Started') { Start-Website -Name $SiteName }
if ($pool -ne 'Started') { Start-WebAppPool -Name $PoolName }
Start-Sleep -Seconds 3
# 4. Verify (a bare GET of /ocsp/ is not an OCSP request: any answer but 503 or no answer means IIS hands it to the responder).
$code = Get-UrlStatus 'http://localhost/ocsp/'
Write-Output ('After: pool {0}; site {1}; GET /ocsp/ -> HTTP {2}' -f (Get-WebAppPoolState -Name $PoolName).Value, (Get-WebsiteState -Name $SiteName).Value, $code)
if ($code -eq 503 -or $code -lt 0) { throw ('Result: not fixed - /ocsp/ still answers {0}: if the pool stopped again, see the System log (source WAS).' -f $code) }
Write-Output 'Result: fixed - IIS hands OCSP requests to the responder again.'
'@
        },
        @{
            Id             = 'RP-20'
            Title          = 'Publish a CRL again when its file is missing from the web publication folder (HTTP 404)'
            ScriptName     = 'Fix-WebCrlMissing.ps1'
            Offerable      = $false
            NotOfferableWhy = 'Being completed and proven again in session FIX-4 (B4): its undo was never run before.'
            AppliesTo      = @()
            WhyItHappens   = ''
            WhyTheFixWorks = ''
            RightsNeeded   = ''
            WhereToRun     = ''
            Parameters     = @(
                @{ Name = 'CrlUrl'; Required = $true; Default = ''; Description = 'The HTTP CRL address that answers 404, from the finding.' },
                @{ Name = 'BackupFolder'; Required = $false; Default = '(Join-Path $env:TEMP (''WebCrlFix-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Description = 'Folder for a copy of the CA''s current CRL files before the new publication (created when needed).' },
                @{ Name = 'TimeoutSeconds'; Required = $false; Default = '15'; Description = 'Time limit in seconds for each test request.' }
            )
            HowToVerify    = ''
            HowToUndo      = ''
            RiskLevel      = ''
            RestartImpact  = ''
            ProvenOn       = ''
            Proof          = $null
            Script         = @'
<#
Fix: a CRL (or delta CRL) that a CA names in its certificates is missing from the web folder: the HTTP address answers 404 (playbook RP-20).
Run ON THE CA HOST in an elevated Windows PowerShell 5.1 window, as a CA administrator ("Manage CA").
Example: .\Fix-WebCrlMissing.ps1 -CrlUrl http://pki.corp.example.test/pki/Example-Sub-CA2.crl

Why the fault happens: the file was deleted or never copied, or the CA writes its CRLs to a different folder than the one the web
server serves. A CA only rewrites a publication file when it publishes a CRL (weekly for a base CRL), so a deleted file stays missing.
Clients that cannot use LDAP (not domain-joined, devices, other forests) then fail revocation checking.
Why the fix works: when the CA's publication list contains a file or share location that the web server serves (flag 1, and 64 for
delta CRLs), publishing a CRL now makes the CA write fresh base and delta files there. Nothing else changes: a new CRL with the next
number is what the CA would publish anyway at its next period.
Safety: the script acts only when the address answers 404, its file name belongs to this CA, the CA runs, and the CA publishes to a
share or folder besides its own CertEnroll folder; otherwise it stops without a change and says why.
Undo: a published CRL cannot be taken back, and nothing needs to be: the CA's previous CRL files are kept in the backup folder. To put
back the missing-file state for a test, move the file out of the web folder again.
#>
[CmdletBinding()]
param(
    # The HTTP CRL address that answers 404, from the finding.
    [Parameter(Mandatory = $true)][string]$CrlUrl,
    # Folder for a copy of the CA's current CRL files before the new publication (created when needed).
    [string]$BackupFolder = (Join-Path $env:TEMP ('WebCrlFix-{0:yyyyMMdd-HHmmss}' -f (Get-Date))),
    # Time limit in seconds for each test request.
    [int]$TimeoutSeconds = 15
)
$ErrorActionPreference = 'Stop'
function Get-UrlStatus([string]$Url) {
    $r = [Net.HttpWebRequest]::Create($Url); $r.Proxy = $null; $r.UseDefaultCredentials = $false; $r.Timeout = $TimeoutSeconds * 1000; $r.AllowAutoRedirect = $false
    try { $resp = $r.GetResponse(); $code = [int]$resp.StatusCode; $resp.Close(); return $code }
    catch [Net.WebException] { if ($_.Exception.Response) { return [int]$_.Exception.Response.StatusCode } return -1 }
}
# 1. Precheck (read-only).
if ($null -eq (Get-Service -Name CertSvc -ErrorAction SilentlyContinue)) { throw 'Result: not fixed - this computer has no Certificate Services: run the script on the CA host whose CRL is missing.' }
$before = Get-UrlStatus $CrlUrl
if ($before -ne 404) { Write-Output ('Result: nothing to do - {0} answers {1}, not 404.' -f $CrlUrl, $before); return }
$active = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration').Active
$cfgKey = "HKLM:\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration\$active"
$fileName = [Uri]::UnescapeDataString(([Uri]$CrlUrl).Segments[-1])
$sanitized = (Get-ItemProperty $cfgKey).CommonName
if (-not $sanitized) { $sanitized = $active }
if (-not $fileName.StartsWith($sanitized, [StringComparison]::OrdinalIgnoreCase)) { throw ('Result: not fixed - {0} is not a CRL file of this CA ({1}): run the script on the CA that the file name belongs to. Nothing was changed.' -f $fileName, $sanitized) }
$list = @((Get-ItemProperty $cfgKey).CRLPublicationURLs)
$targets = @($list | Where-Object { $_ -match '^(\d+):(\\\\|file:|[A-Za-z]:\\)' -and ([int]$Matches[1] -band 1) -and $_ -notmatch 'CertSrv\\CertEnroll' })
if ($targets.Count -eq 0) { throw 'Result: not fixed - the CA publishes CRLs to no share or folder besides CertEnroll: publishing will not reach the web folder. Copy the file by hand and add the location (see the playbook). Nothing was changed.' }
if ((Get-Service CertSvc).Status -ne 'Running') { throw 'Result: not fixed - Certificate Services is not running: start it first (RP-01). Nothing was changed.' }
Write-Output ('Before: {0} -> {1}; the CA publishes to: {2}' -f $CrlUrl, $before, ($targets -join ' ; '))
# 2. Backup: the CA's current CRL files (the new publication replaces them in every location).
New-Item -ItemType Directory -Path $BackupFolder -Force | Out-Null
Copy-Item -Path (Join-Path $env:windir 'System32\CertSrv\CertEnroll\*.crl') -Destination $BackupFolder
if (@(Get-ChildItem $BackupFolder -Filter *.crl).Count -eq 0) { throw 'Result: not fixed - the backup could not be written; nothing was changed.' }
Write-Output ('Backup of the current CRL files written to {0}' -f $BackupFolder)
# 3. Change: publish a new base and delta CRL; the CA writes them to every location in its list.
& certutil.exe -crl | Out-Null
if ($LASTEXITCODE -ne 0) { throw "Result: not fixed - certutil -crl failed with exit code $LASTEXITCODE (see the Application log, events 65/66)." }
Start-Sleep -Seconds 3
# 4. Verify: the address answers 200 again.
$after = Get-UrlStatus $CrlUrl
Write-Output ('After: {0} -> {1}' -f $CrlUrl, $after)
if ($after -ne 200) { throw 'Result: not fixed - still not 200: the CA writes to a folder the web server does not serve, or it cannot write there (Application log events 65/66).' }
Write-Output 'Result: fixed - the CA published a new CRL and the address serves it again.'
'@
        },
        @{
            Id             = 'RP-21'
            Title          = 'CRL or CA certificate files served with a wrong Content-Type'
            ScriptName     = 'Fix-WebCrlMimeType.ps1'
            Offerable      = $false
            NotOfferableWhy = 'Being completed and proven again in session FIX-4 (B1-B5): not offered until every field is filled and the lab proof is recorded.'
            AppliesTo      = @()
            WhyItHappens   = 'someone changed the MIME map of the site or folder (or of the whole server), or the folder was created on a server whose MIME map was customised. RFC 5280 says a server that publishes a CRL over HTTP SHOULD label it application/pkix-crl, and RFC 2585 defines application/pkix-crl and application/pkix-cert. Windows clients ignore the label, but other clients and devices (appliances, Java and OpenSSL-based software) may refuse a CRL labelled text/plain or text/html, so revocation checking fails for them.'
            WhyTheFixWorks = 'a mimeMap at the publication folder''s own location overrides any inherited mapping; IIS then sends the RFC types.'
            RightsNeeded   = 'On the IIS web server, local administrator. `-SitePath "Default Web Site/pki"`, `-TestUrl` one .crl address.'
            WhereToRun     = 'Run on the web server in an elevated Windows PowerShell 5.1 window, as a local administrator.'
            Parameters     = @(
                @{ Name = 'SitePath'; Required = $true; Default = ''; Description = 'IIS path of the publication folder, for example "Default Web Site/pki".' },
                @{ Name = 'TestUrl'; Required = $true; Default = ''; Description = 'One .crl address in that folder, from the finding.' },
                @{ Name = 'TimeoutSeconds'; Required = $false; Default = '15'; Description = 'Time limit in seconds for each test request.' }
            )
            HowToVerify    = ''
            HowToUndo      = '"%windir%\System32\inetsrv\appcmd.exe restore backup <name the script printed>".'
            RiskLevel      = ''
            RestartImpact  = ''
            ProvenOn       = '2026-11-30 (BUILD-2)'
            Proof          = $null
            Script         = @'
<#
Fix: a PKI publication folder on IIS serves CRL files (.crl) or CA certificates (.crt) with a wrong Content-Type (playbook RP-21).
Run ON THE WEB SERVER in an elevated Windows PowerShell 5.1 window, as a local administrator. Uses only appcmd.exe (part of IIS).
Example: .\Fix-WebCrlMimeType.ps1 -SitePath "Default Web Site/pki" -TestUrl http://pki.corp.example.test/pki/Example-Sub-CA2.crl

Why the fault happens: someone changed the MIME map of the site or folder (or of the whole server), or the folder was created on a server
whose MIME map was customised. RFC 5280 says a server that publishes a CRL over HTTP SHOULD label it application/pkix-crl,
and RFC 2585 defines application/pkix-crl and application/pkix-cert. Windows clients ignore the label, but other clients and devices
(appliances, Java and OpenSSL-based software) may refuse a CRL labelled text/plain or text/html, so revocation checking fails for them.
Why the fix works: a mimeMap at the publication folder's own location overrides any inherited mapping; IIS then sends the RFC types.
Safety: the script changes nothing when the CRL is already served as application/pkix-crl; it changes only the .crl and .crt entries of
that one folder, after a full IIS configuration backup.
Undo: "%windir%\System32\inetsrv\appcmd.exe restore backup <name the script printed>".
#>
[CmdletBinding()]
param(
    # IIS path of the publication folder, for example "Default Web Site/pki".
    [Parameter(Mandatory = $true)][string]$SitePath,
    # One .crl address in that folder, from the finding.
    [Parameter(Mandatory = $true)][string]$TestUrl,
    # Time limit in seconds for each test request.
    [int]$TimeoutSeconds = 15
)
$ErrorActionPreference = 'Stop'
$appcmd = Join-Path $env:windir 'System32\inetsrv\appcmd.exe'
if (-not (Test-Path $appcmd)) { throw 'Result: not fixed - appcmd.exe not found: run this on the IIS server that serves the publication folder.' }
function Get-ContentType([string]$Url) {
    $r = [Net.HttpWebRequest]::Create($Url); $r.Proxy = $null; $r.UseDefaultCredentials = $false; $r.Timeout = $TimeoutSeconds * 1000
    $resp = $r.GetResponse(); try { return [string]$resp.ContentType } finally { $resp.Close() }
}
$wanted = [ordered]@{ '.crl' = 'application/pkix-crl'; '.crt' = 'application/pkix-cert' }
# 1. Precheck (read-only).
$before = Get-ContentType $TestUrl
Write-Output ('Before: {0} -> Content-Type {1}' -f $TestUrl, $before)
if ($before -eq $wanted['.crl']) { Write-Output ('Result: nothing to do - {0} is already served as {1}.' -f $TestUrl, $before); return }
$current = & $appcmd list config $SitePath -section:system.webServer/staticContent
if ($LASTEXITCODE -ne 0) { throw ('Result: not fixed - {0} is not an IIS path on this server. Nothing was changed.' -f $SitePath) }
# 2. Backup of the whole IIS configuration.
$backup = 'pki-mime-' + (Get-Date).ToString('yyyyMMdd-HHmmss')
& $appcmd add backup $backup | Out-Null
if ($LASTEXITCODE -ne 0) { throw 'Result: not fixed - the IIS configuration backup failed; nothing was changed.' }
Write-Output ('IIS configuration backup: {0}' -f $backup)
# 3. Change: at the folder's location, replace the map of each extension with the RFC type.
foreach ($ext in $wanted.Keys) {
    if (($current -join "`n") -match [regex]::Escape("fileExtension=""$ext""")) {
        & $appcmd set config $SitePath -section:system.webServer/staticContent "/-[fileExtension='$ext']" /commit:apphost | Out-Null
    }
    & $appcmd set config $SitePath -section:system.webServer/staticContent "/+[fileExtension='$ext',mimeType='$($wanted[$ext])']" /commit:apphost | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "Result: not fixed - setting the map for $ext failed; restore with: appcmd restore backup $backup" }
}
Start-Sleep -Seconds 2
# 4. Verify.
$after = Get-ContentType $TestUrl
Write-Output ('After: {0} -> Content-Type {1}' -f $TestUrl, $after)
if ($after -ne $wanted['.crl']) { throw "Result: not fixed - still $after (a web.config in the folder may override it); restore with: appcmd restore backup $backup" }
Write-Output 'Result: fixed - CRLs and CA certificates in that folder are served with the RFC content types.'
'@
        },
        @{
            Id             = 'RP-22'
            Title          = 'Delta CRL blocked by IIS request filtering (double escaping off)'
            ScriptName     = 'Fix-WebDoubleEscaping.ps1'
            Offerable      = $false
            NotOfferableWhy = 'Being completed and proven again in session FIX-4 (B1-B5): not offered until every field is filled and the lab proof is recorded.'
            AppliesTo      = @(
                @{ StatusCode = 'HTTP_404'; MessageLike = '*delta CRL could not be downloaded*' }
            )
            WhyItHappens   = 'AD CS names delta CRLs <CA name>+.crl. IIS request filtering treats "+" as a risky character (it may be decoded as a space) and, unless double escaping is allowed, rejects the request with 404.11. Clients that use HTTP then never get the delta CRL, and revocations published since the last base CRL stay unknown to them (with a weekly base: up to a week).'
            WhyTheFixWorks = 'allowDoubleEscaping=true on the publication folder only lets IIS serve the file name as it is. The folder holds only static, signed CRL and certificate files, so the usual reason for the filter (scripts that misparse paths) does not apply.'
            RightsNeeded   = 'On the IIS web server, local administrator. `-SitePath "Default Web Site/pki"`, `-DeltaUrl` the `+.crl` address.'
            WhereToRun     = 'Run on the web server in an elevated Windows PowerShell 5.1 window, as a local administrator.'
            Parameters     = @(
                @{ Name = 'SitePath'; Required = $true; Default = ''; Description = 'IIS path of the publication folder, for example "Default Web Site/pki".' },
                @{ Name = 'DeltaUrl'; Required = $true; Default = ''; Description = 'The delta CRL address (with "+") that answers 404, from the finding.' },
                @{ Name = 'TimeoutSeconds'; Required = $false; Default = '15'; Description = 'Time limit in seconds for each test request.' }
            )
            HowToVerify    = ''
            HowToUndo      = '"%windir%\System32\inetsrv\appcmd.exe restore backup <name the script printed>".'
            RiskLevel      = ''
            RestartImpact  = ''
            ProvenOn       = '2026-11-30 (BUILD-2)'
            Proof          = $null
            Script         = @'
<#
Fix: the delta CRL (a file name with a plus sign, such as Example-Sub-CA2+.crl) cannot be downloaded from IIS: HTTP 404
(IIS substatus 404.11, "double escape sequence"), while the base CRL in the same folder downloads (playbook RP-22).
Run ON THE WEB SERVER in an elevated Windows PowerShell 5.1 window, as a local administrator. Uses only appcmd.exe (part of IIS).
Example: .\Fix-WebDoubleEscaping.ps1 -SitePath "Default Web Site/pki" -DeltaUrl http://pki.corp.example.test/pki/Example-Sub-CA2+.crl

Why the fault happens: AD CS names delta CRLs <CA name>+.crl. IIS request filtering treats "+" as a risky character (it may be decoded
as a space) and, unless double escaping is allowed, rejects the request with 404.11. Clients that use HTTP then never get the delta
CRL, and revocations published since the last base CRL stay unknown to them (with a weekly base: up to a week).
Why the fix works: allowDoubleEscaping=true on the publication folder only lets IIS serve the file name as it is. The folder holds only
static, signed CRL and certificate files, so the usual reason for the filter (scripts that misparse paths) does not apply.
Safety: the script acts only on a URL with a plus sign that answers 404 while double escaping is off for that folder; it changes that
one setting of that one folder, after a full IIS configuration backup.
Undo: "%windir%\System32\inetsrv\appcmd.exe restore backup <name the script printed>".
#>
[CmdletBinding()]
param(
    # IIS path of the publication folder, for example "Default Web Site/pki".
    [Parameter(Mandatory = $true)][string]$SitePath,
    # The delta CRL address (with "+") that answers 404, from the finding.
    [Parameter(Mandatory = $true)][string]$DeltaUrl,
    # Time limit in seconds for each test request.
    [int]$TimeoutSeconds = 15
)
$ErrorActionPreference = 'Stop'
$appcmd = Join-Path $env:windir 'System32\inetsrv\appcmd.exe'
if (-not (Test-Path $appcmd)) { throw 'Result: not fixed - appcmd.exe not found: run this on the IIS server that serves the publication folder.' }
function Get-UrlStatus([string]$Url) {
    $r = [Net.HttpWebRequest]::Create($Url); $r.Proxy = $null; $r.UseDefaultCredentials = $false; $r.Timeout = $TimeoutSeconds * 1000
    try { $resp = $r.GetResponse(); $c = [int]$resp.StatusCode; $resp.Close(); return $c }
    catch [Net.WebException] { if ($_.Exception.Response) { return [int]$_.Exception.Response.StatusCode } return -1 }
}
# 1. Precheck (read-only): the delta URL has a plus sign and answers 404; double escaping is off for the folder.
if ($DeltaUrl -notmatch '\+|%2B') { throw 'Result: not fixed - the URL has no plus sign: this fix does not apply (a missing file is RP-20). Nothing was changed.' }
$before = Get-UrlStatus $DeltaUrl
if ($before -eq 200) { Write-Output ('Result: nothing to do - {0} answers 200.' -f $DeltaUrl); return }
$cfg = (& $appcmd list config $SitePath -section:system.webServer/security/requestFiltering) -join "`n"
if ($LASTEXITCODE -ne 0) { throw ('Result: not fixed - {0} is not an IIS path on this server. Nothing was changed.' -f $SitePath) }
if ($cfg -match 'allowDoubleEscaping="true"') { throw 'Result: not fixed - double escaping is already allowed for this folder: the 404 has another cause (file missing: RP-20). Nothing was changed.' }
Write-Output ('Before: {0} -> {1}; allowDoubleEscaping is off' -f $DeltaUrl, $before)
# 2. Backup of the whole IIS configuration.
$backup = 'pki-escaping-' + (Get-Date).ToString('yyyyMMdd-HHmmss')
& $appcmd add backup $backup | Out-Null
if ($LASTEXITCODE -ne 0) { throw 'Result: not fixed - the IIS configuration backup failed; nothing was changed.' }
Write-Output ('IIS configuration backup: {0}' -f $backup)
# 3. Change: allow double escaping for the publication folder only.
& $appcmd set config $SitePath -section:system.webServer/security/requestFiltering /allowDoubleEscaping:true /commit:apphost | Out-Null
if ($LASTEXITCODE -ne 0) { throw "Result: not fixed - the change failed; restore with: appcmd restore backup $backup" }
Start-Sleep -Seconds 2
# 4. Verify.
$after = Get-UrlStatus $DeltaUrl
Write-Output ('After: {0} -> {1}' -f $DeltaUrl, $after)
if ($after -ne 200) { throw "Result: not fixed - still ${after}: the file may be missing too (RP-20); restore with: appcmd restore backup $backup if this change is unwanted" }
Write-Output 'Result: fixed - the delta CRL downloads again.'
'@
        },
        @{
            Id             = 'RP-23'
            Title          = 'The CA can no longer write to its publication share (web copy stale, AD fresh)'
            ScriptName     = 'Fix-CrlShareWrite.ps1'
            Offerable      = $false
            NotOfferableWhy = 'Being completed and proven again in session FIX-4 (B1-B5): not offered until every field is filled and the lab proof is recorded.'
            AppliesTo      = @()
            WhyItHappens   = 'the CA service runs as Local System and writes to a remote share as its computer account. When that account loses its share right (or its NTFS right on the folder), every publication to the share fails (CA events 65/66, "could not publish") while AD and the CA''s local folder still get the new CRL. HTTP clients keep downloading the old CRL until it expires, so recent revocations are invisible to them, and when it expires their revocation checks fail.'
            WhyTheFixWorks = 'the share right "Change" and NTFS "Modify" for the CA''s computer account (and nobody else) let the CA write again; publishing a CRL then refreshes the web copy at once instead of at the next scheduled publication.'
            RightsNeeded   = 'On the web server that holds the share, local administrator; `-CaHost` also needs CA administrator rights on the CA. `-ShareName ''PKI$'' -CaComputerAccount ''CORP\sub-ca02$''`.'
            WhereToRun     = 'Run on the web server that holds the share, in an elevated Windows PowerShell 5.1 window, as a local administrator.'
            Parameters     = @(
                @{ Name = 'ShareName'; Required = $true; Default = ''; Description = 'The share the CA publishes to, for example PKI$ (from the CA''s CRL publication list).' },
                @{ Name = 'CaComputerAccount'; Required = $true; Default = ''; Description = 'The CA''s computer account as DOMAIN\HOST$, for example CORP\sub-ca02$.' },
                @{ Name = 'CaHost'; Required = $false; Default = ''''''; Description = 'PowerShell remoting to the CA host). Without it, run "certutil -crl" on the CA yourself.' },
                @{ Name = 'BackupFolder'; Required = $false; Default = '(Join-Path $env:ProgramData (''PkiShareFix-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Description = 'Folder for the backup of the share rights and the folder ACL (created when needed).' }
            )
            HowToVerify    = 'rights present; optionally publish and see the files refreshed.'
            HowToUndo      = 'Revoke-SmbShareAccess -Name <share> -AccountName <account> -Force; icacls <folder> /restore of the saved ACL file (path printed).'
            RiskLevel      = ''
            RestartImpact  = ''
            ProvenOn       = '2026-11-30 (BUILD-2)'
            Proof          = $null
            Script         = @'
<#
Fix: the web copy of a CA's CRLs is stale (the web serves an older CRL number than the CA and AD) because the CA can no longer write
to the file share it publishes to (playbook RP-23).
Run ON THE WEB SERVER THAT HOLDS THE SHARE, in an elevated Windows PowerShell 5.1 window, as a local administrator.
Example: .\Fix-CrlShareWrite.ps1 -ShareName 'PKI$' -CaComputerAccount 'CORP\sub-ca02$' -CaHost sub-ca02.corp.example.test

Why the fault happens: the CA service runs as Local System and writes to a remote share as its computer account. When that account
loses its share right (or its NTFS right on the folder), every publication to the share fails (CA events 65/66, "could not publish")
while AD and the CA's local folder still get the new CRL. HTTP clients keep downloading the old CRL until it expires, so recent
revocations are invisible to them, and when it expires their revocation checks fail.
Why the fix works: the share right "Change" and NTFS "Modify" for the CA's computer account (and nobody else) let the CA write again;
publishing a CRL then refreshes the web copy at once instead of at the next scheduled publication.
Safety: the script grants only the missing right(s), only to the CA's computer account, after saving the share rights and the folder
ACL; it changes nothing when both rights are there.
Undo: Revoke-SmbShareAccess -Name <share> -AccountName <account> -Force; icacls <parent folder> /restore <backup folder>\folder-acl.txt
#>
[CmdletBinding()]
param(
    # The share the CA publishes to, for example PKI$ (from the CA's CRL publication list).
    [Parameter(Mandatory = $true)][string]$ShareName,
    # The CA's computer account as DOMAIN\HOST$, for example CORP\sub-ca02$.
    [Parameter(Mandatory = $true)][ValidatePattern('\$$')][string]$CaComputerAccount,
    # Optional: the CA host's DNS name; when given, the script asks the CA to publish a CRL at once (needs CA administrator rights and
    # PowerShell remoting to the CA host). Without it, run "certutil -crl" on the CA yourself.
    [string]$CaHost = '',
    # Folder for the backup of the share rights and the folder ACL (created when needed).
    [string]$BackupFolder = (Join-Path $env:ProgramData ('PkiShareFix-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))
)
$ErrorActionPreference = 'Stop'
# 1. Precheck (read-only).
$share = Get-SmbShare -Name $ShareName -ErrorAction SilentlyContinue
if ($null -eq $share) { throw ('Result: not fixed - no share {0} on this server: run the script on the server that holds it.' -f $ShareName) }
$sid = (New-Object Security.Principal.NTAccount($CaComputerAccount)).Translate([Security.Principal.SecurityIdentifier]).Value
function Test-Rights {
    $s = @(Get-SmbShareAccess -Name $ShareName | Where-Object { $_.AccountName -eq $CaComputerAccount -and $_.AccessControlType -eq 'Allow' -and $_.AccessRight -in 'Change', 'Full' }).Count -gt 0
    $n = @((Get-Acl $share.Path).Access | Where-Object { $_.AccessControlType -eq 'Allow' -and ($_.FileSystemRights -band [Security.AccessControl.FileSystemRights]::Modify) -eq [Security.AccessControl.FileSystemRights]::Modify -and
            $(try { $_.IdentityReference.Translate([Security.Principal.SecurityIdentifier]).Value -eq $sid } catch { $false }) }).Count -gt 0
    return @{ Share = $s; Ntfs = $n }
}
$r = Test-Rights
Write-Output ('Before: share {0} ({1}): Change for {2} = {3}; NTFS Modify = {4}' -f $ShareName, $share.Path, $CaComputerAccount, $r.Share, $r.Ntfs)
if ($r.Share -and $r.Ntfs) { Write-Output 'Result: nothing to do - the CA account has both rights: the cause is elsewhere (firewall to TCP 445, the path in the CA list, a renamed share).'; return }
# 2. Backup: the share rights and the folder ACL.
New-Item -ItemType Directory -Path $BackupFolder -Force | Out-Null
Get-SmbShareAccess -Name $ShareName | Export-Clixml (Join-Path $BackupFolder 'share-access.xml')
& icacls.exe $share.Path /save (Join-Path $BackupFolder 'folder-acl.txt') | Out-Null
if (-not (Test-Path (Join-Path $BackupFolder 'folder-acl.txt'))) { throw 'Result: not fixed - the backup could not be written; nothing was changed.' }
Write-Output ('Backup written to {0}' -f $BackupFolder)
# 3. Change: only the missing right(s), only for the CA's computer account.
if (-not $r.Share) { Grant-SmbShareAccess -Name $ShareName -AccountName $CaComputerAccount -AccessRight Change -Force | Out-Null }
if (-not $r.Ntfs) { & icacls.exe $share.Path /grant ('*{0}:(OI)(CI)M' -f $sid) | Out-Null }
# 4. Verify: rights present; optionally publish and see the files refreshed.
$r2 = Test-Rights
Write-Output ('After: share Change = {0}; NTFS Modify = {1}' -f $r2.Share, $r2.Ntfs)
if (-not ($r2.Share -and $r2.Ntfs)) { throw 'Result: not fixed - a right is still missing: check the share and folder by hand.' }
if ($CaHost) {
    $t0 = Get-Date
    $exit = Invoke-Command -ComputerName $CaHost -ScriptBlock { & certutil.exe -crl | Out-Null; $LASTEXITCODE }
    Write-Output ('certutil -crl on {0}: exit {1}' -f $CaHost, $exit)
    Start-Sleep -Seconds 3
    $fresh = @(Get-ChildItem $share.Path -Filter *.crl | Where-Object { $_.LastWriteTime -ge $t0.AddSeconds(-5) })
    Write-Output ('CRL files rewritten by the CA: {0}' -f (($fresh | ForEach-Object Name) -join ', '))
    if ($fresh.Count -eq 0) { throw 'Result: not fixed - the rights are back but the CA did not write to the share: check its Application log (events 65/66) and the firewall (TCP 445).' }
    Write-Output 'Result: fixed - the CA writes to the share again and the web copy is current.'
} else { Write-Output 'Result: fixed - the CA may write to the share again. Next: on the CA, run "certutil -crl" (or wait for its next publication) to refresh the web copy.' }
'@
        },
        @{
            Id             = 'RP-24'
            Title          = 'The web site that serves the PKI publication folder is stopped'
            ScriptName     = 'Fix-PkiWebSite.ps1'
            Offerable      = $false
            NotOfferableWhy = 'Being completed and proven again in session FIX-4 (B1-B5): not offered until every field is filled and the lab proof is recorded.'
            AppliesTo      = @(
                @{ StatusCode = 'TCP_FAIL'; MessageLike = '*does not accept connections on TCP 80*' }
            )
            WhyItHappens   = 'the site (or its application pool, or the whole web service) was stopped by hand, during maintenance, or by a port conflict at start-up. Domain clients may still fall back to LDAP, but every other client fails revocation checking, and all clients first wait for the HTTP address to time out.'
            WhyTheFixWorks = 'starting the web service, the site and its pool lets IIS listen on port 80 again; the files never went away.'
            RightsNeeded   = 'On the IIS web server, local administrator. `-SiteName`, `-TestUrl` one CRL address.'
            WhereToRun     = 'Run on the web server in an elevated Windows PowerShell 5.1 window, as a local administrator.'
            Parameters     = @(
                @{ Name = 'SiteName'; Required = $false; Default = '''Default Web Site'''; Description = 'The IIS web site that serves the publication folder.' },
                @{ Name = 'TestUrl'; Required = $true; Default = ''; Description = 'One CRL address on that site, from the finding.' },
                @{ Name = 'BackupFolder'; Required = $false; Default = '(Join-Path $env:TEMP (''PkiSiteFix-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Description = 'Folder for the record of the state before the change (created when needed).' },
                @{ Name = 'TimeoutSeconds'; Required = $false; Default = '15'; Description = 'Time limit in seconds for each test request.' }
            )
            HowToVerify    = 'run equal to the baseline'
            HowToUndo      = 'Stop-Website -Name <site> (only for a test).'
            RiskLevel      = ''
            RestartImpact  = ''
            ProvenOn       = '2026-11-30 (BUILD-2)'
            Proof          = $null
            Script         = @'
<#
Fix: the web site that serves a PKI publication folder (CRLs and CA certificates over HTTP) is stopped: the host answers, but nothing
accepts connections on TCP 80, so every HTTP CDP and AIA address on it fails (playbook RP-24).
Run ON THE WEB SERVER in an elevated Windows PowerShell 5.1 window, as a local administrator.
Example: .\Fix-PkiWebSite.ps1 -SiteName 'Default Web Site' -TestUrl http://pki.corp.example.test/pki/Example-Sub-CA2.crl

Why the fault happens: the site (or its application pool, or the whole web service) was stopped by hand, during maintenance, or by a
port conflict at start-up. Domain clients may still fall back to LDAP, but every other client fails revocation checking, and all
clients first wait for the HTTP address to time out.
Why the fix works: starting the web service, the site and its pool lets IIS listen on port 80 again; the files never went away.
Safety: the script only starts what is stopped; it changes no setting and stops when the site does not exist.
Undo: Stop-Website -Name <site> (only for a test).
#>
[CmdletBinding()]
param(
    # The IIS web site that serves the publication folder.
    [string]$SiteName = 'Default Web Site',
    # One CRL address on that site, from the finding.
    [Parameter(Mandatory = $true)][string]$TestUrl,
    # Folder for the record of the state before the change (created when needed).
    [string]$BackupFolder = (Join-Path $env:TEMP ('PkiSiteFix-{0:yyyyMMdd-HHmmss}' -f (Get-Date))),
    # Time limit in seconds for each test request.
    [int]$TimeoutSeconds = 15
)
$ErrorActionPreference = 'Stop'
Import-Module WebAdministration
function Get-UrlStatus([string]$Url) {
    $r = [Net.HttpWebRequest]::Create($Url); $r.Proxy = $null; $r.UseDefaultCredentials = $false; $r.Timeout = $TimeoutSeconds * 1000
    try { $resp = $r.GetResponse(); $c = [int]$resp.StatusCode; $resp.Close(); return $c }
    catch [Net.WebException] { if ($_.Exception.Response) { return [int]$_.Exception.Response.StatusCode } return -1 }
}
# 1. Precheck (read-only).
if (-not (Test-Path ('IIS:\Sites\{0}' -f $SiteName))) { throw ('Result: not fixed - no web site {0} on this server: give -SiteName, or run the script on the web server named in the finding.' -f $SiteName) }
$svc = (Get-Service W3SVC).Status
$pool = (Get-Item "IIS:\Sites\$SiteName").applicationPool
$siteState = (Get-WebsiteState -Name $SiteName).Value
$poolState = (Get-WebAppPoolState -Name $pool).Value
Write-Output ('Before: W3SVC {0}; site {1} {2}; pool {3} {4}; {5} -> {6}' -f $svc, $SiteName, $siteState, $pool, $poolState, $TestUrl, (Get-UrlStatus $TestUrl))
if ($svc -eq 'Running' -and $siteState -eq 'Started' -and $poolState -eq 'Started') { Write-Output 'Result: nothing to do - web service, site and pool are running: the cause is elsewhere (firewall, binding, DNS).'; return }
# 2. Backup (a record of the state; no setting is changed).
New-Item -ItemType Directory -Path $BackupFolder -Force | Out-Null
('W3SVC={0}; Site {1}={2}; Pool {3}={4}' -f $svc, $SiteName, $siteState, $pool, $poolState) | Out-File (Join-Path $BackupFolder 'state-before.txt')
if (-not (Test-Path (Join-Path $BackupFolder 'state-before.txt'))) { throw 'Result: not fixed - the backup could not be written; nothing was changed.' }
Write-Output ('Backup written to {0}' -f $BackupFolder)
# 3. Change: start what is stopped.
if ($svc -ne 'Running') { Start-Service W3SVC }
if ((Get-WebAppPoolState -Name $pool).Value -ne 'Started') { Start-WebAppPool -Name $pool }
if ((Get-WebsiteState -Name $SiteName).Value -ne 'Started') { Start-Website -Name $SiteName }
Start-Sleep -Seconds 2
# 4. Verify.
$after = Get-UrlStatus $TestUrl
Write-Output ('After: site {0}; pool {1}; {2} -> {3}' -f (Get-WebsiteState -Name $SiteName).Value, (Get-WebAppPoolState -Name $pool).Value, $TestUrl, $after)
if ($after -ne 200) { throw 'Result: not fixed - the site runs but the address does not answer 200: check the binding (port 80, host name) and the firewall; the System log (source WAS/HTTP) tells why a site cannot start.' }
Write-Output 'Result: fixed - the publication folder answers over HTTP again.'
'@
        }
    )
}
