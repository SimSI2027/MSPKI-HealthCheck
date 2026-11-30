# "Copy fix script" catalog: web servers (NDES, Web Enrollment, Online Responder, the CRL publication folder). DATA ONLY (REQUIREMENTS section 11.1, FS-01 to FS-05). Read with Import-PowerShellDataFile by
# src/Model/FixScripts.ps1; the product never runs a Script value (hard rule 1): it is shown and copied, and the user reviews and runs it.
# Copied from docs/REMEDIATION-PLAYBOOK.md ("Tested fix scripts", each proven in the lab by inject, fix, verify and rollback); the
# scripts are not rewritten. Generic names only. An empty field is one the playbook does not have (listed in docs/PROGRESS.md, FIX-3).
# AppliesTo: the findings the playbook entry names (status code, diagnosis topic, finding category, message); empty when that is not clear.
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
                @{ Name = 'PoolName'; Required = $false; Default = '''SCEP'''; Description = '(default SCEP)' },
                @{ Name = 'SiteName'; Required = $false; Default = '''Default Web Site'''; Description = '' }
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
or no answer from /certsrv/mscep/mscep.dll.
Run ON THE NDES SERVER in an elevated Windows PowerShell 5.1 window, as a local administrator.

Why the fault happens: the pool was stopped by hand, or IIS stopped it after repeated failures (rapid-fail protection), for example after
the service account's password changed or it lost its rights. The site can be stopped by hand or by a port conflict.
Why the fix works: starting the pool (and the site) lets IIS load the NDES handler again; if the pool stops again at once, its identity
or rights are the cause (Application log, source WAS).
Undo: Stop-WebAppPool -Name <pool> (only for a test).
#>
[CmdletBinding()]
param([string]$PoolName = 'SCEP', [string]$SiteName = 'Default Web Site')
$ErrorActionPreference = 'Stop'
Import-Module WebAdministration
# 1. Precheck (read-only).
$pool = (Get-WebAppPoolState -Name $PoolName).Value
$site = (Get-WebsiteState -Name $SiteName).Value
Write-Output ('Before: pool {0} {1}; site {2} {3}' -f $PoolName, $pool, $SiteName, $site)
if ($pool -eq 'Started' -and $site -eq 'Started') { Write-Output 'Pool and site are running: nothing to do.'; return }
# 2. Backup: nothing is changed in the configuration; the state is written above.
# 3. Change.
if ($site -ne 'Started') { Start-Website -Name $SiteName }
if ($pool -ne 'Started') { Start-WebAppPool -Name $PoolName }
Start-Sleep -Seconds 3
# 4. Verify: both started, and SCEP answers GetCACaps locally.
$r = $null; try { $r = Invoke-WebRequest -Uri 'http://localhost/certsrv/mscep/mscep.dll/pkiclient.exe?operation=GetCACaps' -UseBasicParsing -TimeoutSec 20 } catch { }
Write-Output ('After: pool {0}; site {1}; GetCACaps HTTP {2}' -f (Get-WebAppPoolState -Name $PoolName).Value, (Get-WebsiteState -Name $SiteName).Value, $(if ($r) { $r.StatusCode } else { 'error' }))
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
                @{ Name = 'SiteName'; Required = $false; Default = '''Default Web Site'''; Description = '' },
                @{ Name = 'SslFlags'; Required = $false; Default = '''Ssl, Ssl128'''; Description = '' },
                @{ Name = 'BackupFolder'; Required = $false; Default = '(Join-Path $env:TEMP (''WebEnrollSslFix-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Description = '' }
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
computer or a domain controller authenticate to it can relay that sign-in and enroll a certificate as that account.
Run ON THE WEB ENROLLMENT HOST (often the CA host) in an elevated Windows PowerShell 5.1 window, as a local administrator. A working HTTPS
binding with a trusted certificate must exist first.

Why the fault happens: "Require SSL" was cleared on /certsrv (often because HTTPS was broken), so the site answers with a Windows sign-in
challenge over HTTP.
Why the fix works: with "Require SSL" IIS answers HTTP with 403.4 before any sign-in, and over HTTPS Extended Protection binds the sign-in
to the TLS channel, which a relay cannot reproduce. Microsoft's guidance (KB5005413) is HTTPS with Extended Protection, or removing Web
Enrollment if nobody uses it.
Undo: appcmd set config "<site>/CertSrv" /section:access /sslFlags:None /commit:apphost (only for a test).
#>
[CmdletBinding()]
param([string]$SiteName = 'Default Web Site', [string]$SslFlags = 'Ssl, Ssl128',
    [string]$BackupFolder = (Join-Path $env:TEMP ('WebEnrollSslFix-{0:yyyyMMdd-HHmmss}' -f (Get-Date))))
$ErrorActionPreference = 'Stop'
$ac = Join-Path $env:windir 'System32\inetsrv\appcmd.exe'
$loc = '{0}/CertSrv' -f $SiteName
# 1. Precheck (read-only): HTTPS must already work here, and SSL is not required yet.
$flags = (& $ac list config $loc /section:access /text:sslFlags)
Write-Output ('Before: sslFlags on {0}: {1}' -f $loc, $flags)
if ($flags -match 'Ssl') { Write-Output 'SSL is already required: nothing to do.'; return }
$https = $null; try { $https = Invoke-WebRequest -Uri ('https://{0}/' -f ([Net.Dns]::GetHostEntry($env:COMPUTERNAME).HostName)) -UseBasicParsing -TimeoutSec 15 } catch { if ($_.Exception.Response) { $https = $_.Exception.Response } }
if ($null -eq $https) { throw 'HTTPS does not answer on this host: repair the HTTPS binding first (requiring SSL now would make Web Enrollment unusable).' }
# 2. Backup.
New-Item -ItemType Directory -Path $BackupFolder -Force | Out-Null
& $ac add backup ('WebEnrollSsl-{0:yyyyMMddHHmmss}' -f (Get-Date)) | Out-Null
('sslFlags={0}' -f $flags) | Out-File (Join-Path $BackupFolder 'sslflags-before.txt')
Write-Output ('Backup written to {0} (and an IIS configuration backup)' -f $BackupFolder)
# 3. Change.
& $ac set config $loc /section:access /sslFlags:$SslFlags /commit:apphost | Out-Null
# 4. Verify: HTTP answers 403 without a sign-in challenge (IIS applies the change within a few seconds).
Start-Sleep -Seconds 5
$code = 0; $auth = ''
try { $r = Invoke-WebRequest -Uri ('http://{0}/certsrv/' -f $env:COMPUTERNAME) -UseBasicParsing -TimeoutSec 15; $code = $r.StatusCode } catch { $code = [int]$_.Exception.Response.StatusCode; $auth = [string]$_.Exception.Response.Headers['WWW-Authenticate'] }
Write-Output ('After: sslFlags {0}; HTTP /certsrv/ answers {1}; sign-in offered over HTTP: {2}' -f (& $ac list config $loc /section:access /text:sslFlags), $code, $(if ($auth) { $auth } else { 'none' }))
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
                @{ Name = 'BackupFolder'; Required = $false; Default = '(Join-Path $env:TEMP (''OcspSvcFix-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Description = '' }
            )
            HowToVerify    = 'the service is Running, its start type is Automatic, and every revocation configuration reports error code 0.'
            HowToUndo      = 'Stop-Service OCSPSvc (only if the responder must be off on purpose).'
            RiskLevel      = ''
            RestartImpact  = ''
            ProvenOn       = '2026-11-30 (FIX-2)'
            Proof          = $null
            Script         = @'
<#
.SYNOPSIS
Starts the Online Responder service (OCSPSvc) on this OCSP host and checks that the responder answers again.

.DESCRIPTION
Why the fault happens: the Online Responder runs as the Windows service OCSPSvc behind the IIS application /ocsp. When the service is
stopped (maintenance, a failed update, a manual stop), IIS still accepts the connection but the /ocsp application cannot get an answer
from the service, so every OCSP request fails and clients fall back to CRLs (slower, or failing where CRLs are not reachable).
Why the fix works: starting the service lets the ISAPI extension hand requests to the responder again; the service reloads its
revocation configurations at start.
Rights: local administrator on the OCSP host. Run it ON the OCSP host (or with Invoke-Command -FilePath).
Verify: the service is Running, its start type is Automatic, and every revocation configuration reports error code 0.
Undo: Stop-Service OCSPSvc (only if the responder must be off on purpose).
#>
[CmdletBinding()]
param([string]$BackupFolder = (Join-Path $env:TEMP ('OcspSvcFix-{0:yyyyMMdd-HHmmss}' -f (Get-Date))))
$ErrorActionPreference = 'Stop'
# 1. Precheck (read-only).
$s = Get-Service OCSPSvc
$start = (Get-CimInstance Win32_Service -Filter "Name='OCSPSvc'").StartMode
Write-Output ('Before: OCSPSvc {0}, start mode {1}' -f $s.Status, $start)
if ($s.Status -eq 'Running' -and $start -eq 'Auto') { Write-Output 'The service already runs: nothing to do.'; return }
# 2. Backup (the state, for the record).
New-Item -ItemType Directory -Path $BackupFolder -Force | Out-Null
('Status={0}; StartMode={1}' -f $s.Status, $start) | Out-File (Join-Path $BackupFolder 'ocspsvc-before.txt')
Write-Output ('Backup written to {0}' -f $BackupFolder)
# 3. Change.
if ($start -ne 'Auto') { Set-Service OCSPSvc -StartupType Automatic }
Start-Service OCSPSvc
Start-Sleep -Seconds 5
# 4. Verify.
# A bare GET of /ocsp/ answers 500 even when the responder works (it is not an OCSP request), so the check is the responder's own state:
# each revocation configuration must report error code 0.
$a = New-Object -ComObject CertAdm.OCSPAdmin
$a.GetConfiguration($env:COMPUTERNAME, $true)
$states = @(foreach ($c in $a.OCSPCAConfigurationCollection) { '{0}: error code 0x{1:x}' -f $c.Identifier, [int64]$c.ErrorCode })
Write-Output ('After: OCSPSvc {0}; revocation configurations: {1}' -f (Get-Service OCSPSvc).Status, ($states -join '; '))
if ((Get-Service OCSPSvc).Status -ne 'Running') { throw 'OCSPSvc did not start.' }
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
                @{ Name = 'PoolName'; Required = $false; Default = '''OCSPISAPIAppPool'''; Description = '' },
                @{ Name = 'SiteName'; Required = $false; Default = '''Default Web Site'''; Description = '' },
                @{ Name = 'BackupFolder'; Required = $false; Default = '(Join-Path $env:TEMP (''OcspPoolFix-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Description = '' }
            )
            HowToVerify    = 'the pool and the site are Started and an anonymous GET of http://localhost/ocsp/ no longer returns 503.'
            HowToUndo      = 'Stop-WebAppPool OCSPISAPIAppPool (only if the responder must be off on purpose).'
            RiskLevel      = ''
            RestartImpact  = ''
            ProvenOn       = '2026-11-30 (FIX-2)'
            Proof          = $null
            Script         = @'
<#
.SYNOPSIS
Starts the IIS application pool of the Online Responder (and its web site) on this OCSP host.

.DESCRIPTION
Why the fault happens: the responder's address (http://<host>/ocsp) is served by IIS from the application pool OCSPISAPIAppPool. When
that pool is stopped (by hand, or by rapid-fail protection after repeated crashes) or the web site is stopped, the address answers
HTTP 503 or does not answer at all, so no client gets an OCSP answer although the Online Responder service itself runs.
Why the fix works: starting the pool (and the site) makes IIS route /ocsp requests to the responder again.
Rights: local administrator on the OCSP host. Run it ON the OCSP host (or with Invoke-Command -FilePath).
Verify: the pool and the site are Started and an anonymous GET of http://localhost/ocsp/ no longer returns 503.
Undo: Stop-WebAppPool OCSPISAPIAppPool (only if the responder must be off on purpose).
#>
[CmdletBinding()]
param([string]$PoolName = 'OCSPISAPIAppPool', [string]$SiteName = 'Default Web Site',
    [string]$BackupFolder = (Join-Path $env:TEMP ('OcspPoolFix-{0:yyyyMMdd-HHmmss}' -f (Get-Date))))
$ErrorActionPreference = 'Stop'
Import-Module WebAdministration
# 1. Precheck (read-only). A pool that is still stopping or starting is waited for (up to 120 s; the responder pool can take more than a minute to stop): starting it then would fail.
$deadline = (Get-Date).AddSeconds(120)
while ((Get-WebAppPoolState -Name $PoolName).Value -in @('Stopping', 'Starting') -and (Get-Date) -lt $deadline) { Start-Sleep -Seconds 2 }
$pool = (Get-WebAppPoolState -Name $PoolName).Value
$site = (Get-Website -Name $SiteName).State
Write-Output ('Before: pool {0} {1}; site {2} {3}' -f $PoolName, $pool, $SiteName, $site)
if ($pool -eq 'Started' -and $site -eq 'Started') { Write-Output 'Pool and site already run: nothing to do.'; return }
# 2. Backup.
New-Item -ItemType Directory -Path $BackupFolder -Force | Out-Null
('Pool={0}; Site={1}' -f $pool, $site) | Out-File (Join-Path $BackupFolder 'state-before.txt')
& "$env:windir\system32\inetsrv\appcmd.exe" add backup ('OcspPoolFix-{0:yyyyMMddHHmmss}' -f (Get-Date)) | Out-Null
Write-Output ('Backup written to {0} (and an IIS configuration backup)' -f $BackupFolder)
# 3. Change.
if ($site -ne 'Started') { Start-Website -Name $SiteName }
if ($pool -ne 'Started') { Start-WebAppPool -Name $PoolName }
Start-Sleep -Seconds 3
# 4. Verify.
$code = 0
try { $r = Invoke-WebRequest -Uri 'http://localhost/ocsp/' -UseBasicParsing -TimeoutSec 15; $code = [int]$r.StatusCode } catch { if ($_.Exception.Response) { $code = [int]$_.Exception.Response.StatusCode } }
Write-Output ('After: pool {0}; site {1}; GET /ocsp/ -> HTTP {2}' -f (Get-WebAppPoolState -Name $PoolName).Value, (Get-Website -Name $SiteName).State, $code)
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
                @{ Name = 'SitePath'; Required = $true; Default = ''; Description = 'IIS path of the publication folder, e.g. "Default Web Site/pki"' },
                @{ Name = 'TestUrl'; Required = $true; Default = ''; Description = 'one .crl address in that folder, from the finding' },
                @{ Name = 'TimeoutSeconds'; Required = $false; Default = '15'; Description = '' }
            )
            HowToVerify    = ''
            HowToUndo      = '"%windir%\System32\inetsrv\appcmd.exe restore backup <name the script printed>".'
            RiskLevel      = ''
            RestartImpact  = ''
            ProvenOn       = '2026-11-30 (BUILD-2)'
            Proof          = $null
            Script         = @'
<#
Fix: a PKI publication folder on IIS serves CRL files (.crl) or CA certificates (.crt) with a wrong Content-Type.
Run on the web server in an elevated Windows PowerShell 5.1 window, as a local administrator. Uses only appcmd.exe (part of IIS).
Example: -SitePath "Default Web Site/pki" -TestUrl http://pki.corp.example.test/pki/Example-Sub-CA2.crl

Why the fault happens: someone changed the MIME map of the site or folder (or of the whole server), or the folder was created on a server
whose MIME map was customised. RFC 5280 says a server that publishes a CRL over HTTP SHOULD label it application/pkix-crl,
and RFC 2585 defines application/pkix-crl and application/pkix-cert. Windows clients ignore the label, but other clients and devices
(appliances, Java and OpenSSL-based software) may refuse a CRL labelled text/plain or text/html, so revocation checking fails for them.
Why the fix works: a mimeMap at the publication folder's own location overrides any inherited mapping; IIS then sends the RFC types.
Undo: "%windir%\System32\inetsrv\appcmd.exe restore backup <name the script printed>".
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$SitePath,      # IIS path of the publication folder, e.g. "Default Web Site/pki"
    [Parameter(Mandatory = $true)][string]$TestUrl,       # one .crl address in that folder, from the finding
    [int]$TimeoutSeconds = 15
)
$ErrorActionPreference = 'Stop'
$appcmd = Join-Path $env:windir 'System32\inetsrv\appcmd.exe'
if (-not (Test-Path $appcmd)) { throw 'appcmd.exe not found: run this on the IIS server that serves the publication folder.' }
function Get-ContentType([string]$Url) {
    $r = [Net.HttpWebRequest]::Create($Url); $r.Proxy = $null; $r.UseDefaultCredentials = $false; $r.Timeout = $TimeoutSeconds * 1000
    $resp = $r.GetResponse(); try { return [string]$resp.ContentType } finally { $resp.Close() }
}
$wanted = [ordered]@{ '.crl' = 'application/pkix-crl'; '.crt' = 'application/pkix-cert' }
# 1. Precheck (read-only).
$before = Get-ContentType $TestUrl
if ($before -eq $wanted['.crl']) { Write-Output ('{0} is already served as {1}: nothing to do.' -f $TestUrl, $before); return }
$current = & $appcmd list config $SitePath -section:system.webServer/staticContent
Write-Output ('Before: {0} -> Content-Type {1}' -f $TestUrl, $before)
# 2. Backup of the whole IIS configuration.
$backup = 'pki-mime-' + (Get-Date).ToString('yyyyMMdd-HHmmss')
& $appcmd add backup $backup | Out-Null
if ($LASTEXITCODE -ne 0) { throw 'IIS configuration backup failed: no change made.' }
Write-Output ('IIS configuration backup: {0}' -f $backup)
# 3. Change: at the folder's location, replace the map of each extension with the RFC type.
foreach ($ext in $wanted.Keys) {
    if (($current -join "`n") -match [regex]::Escape("fileExtension=""$ext""")) {
        & $appcmd set config $SitePath -section:system.webServer/staticContent "/-[fileExtension='$ext']" /commit:apphost | Out-Null
    }
    & $appcmd set config $SitePath -section:system.webServer/staticContent "/+[fileExtension='$ext',mimeType='$($wanted[$ext])']" /commit:apphost | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "Setting the map for $ext failed; restore with: appcmd restore backup $backup" }
}
Start-Sleep -Seconds 2
# 4. Verify.
$after = Get-ContentType $TestUrl
Write-Output ('After: {0} -> Content-Type {1}' -f $TestUrl, $after)
if ($after -ne $wanted['.crl']) { throw "Still $after (a web.config in the folder may override it); restore with: appcmd restore backup $backup" }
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
                @{ Name = 'SitePath'; Required = $true; Default = ''; Description = 'IIS path of the publication folder, e.g. "Default Web Site/pki"' },
                @{ Name = 'DeltaUrl'; Required = $true; Default = ''; Description = 'the delta CRL address that answers 404, from the finding' },
                @{ Name = 'TimeoutSeconds'; Required = $false; Default = '15'; Description = '' }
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
(IIS substatus 404.11, "double escape sequence"), while the base CRL in the same folder downloads.
Run on the web server in an elevated Windows PowerShell 5.1 window, as a local administrator. Uses only appcmd.exe (part of IIS).
Example: -SitePath "Default Web Site/pki" -DeltaUrl http://pki.corp.example.test/pki/Example-Sub-CA2+.crl

Why the fault happens: AD CS names delta CRLs <CA name>+.crl. IIS request filtering treats "+" as a risky character (it may be decoded
as a space) and, unless double escaping is allowed, rejects the request with 404.11. Clients that use HTTP then never get the delta
CRL, and revocations published since the last base CRL stay unknown to them (with a weekly base: up to a week).
Why the fix works: allowDoubleEscaping=true on the publication folder only lets IIS serve the file name as it is. The folder holds only
static, signed CRL and certificate files, so the usual reason for the filter (scripts that misparse paths) does not apply.
Undo: "%windir%\System32\inetsrv\appcmd.exe restore backup <name the script printed>".
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$SitePath,      # IIS path of the publication folder, e.g. "Default Web Site/pki"
    [Parameter(Mandatory = $true)][string]$DeltaUrl,      # the delta CRL address that answers 404, from the finding
    [int]$TimeoutSeconds = 15
)
$ErrorActionPreference = 'Stop'
$appcmd = Join-Path $env:windir 'System32\inetsrv\appcmd.exe'
if (-not (Test-Path $appcmd)) { throw 'appcmd.exe not found: run this on the IIS server that serves the publication folder.' }
function Get-UrlStatus([string]$Url) {
    $r = [Net.HttpWebRequest]::Create($Url); $r.Proxy = $null; $r.UseDefaultCredentials = $false; $r.Timeout = $TimeoutSeconds * 1000
    try { $resp = $r.GetResponse(); $c = [int]$resp.StatusCode; $resp.Close(); return $c }
    catch [Net.WebException] { if ($_.Exception.Response) { return [int]$_.Exception.Response.StatusCode } return -1 }
}
# 1. Precheck (read-only): the delta URL has a plus sign and answers 404; double escaping is off for the folder.
if ($DeltaUrl -notmatch '\+|%2B') { throw 'The URL has no plus sign: this fix does not apply (see the 404 entry of the playbook).' }
$before = Get-UrlStatus $DeltaUrl
if ($before -eq 200) { Write-Output ('{0} answers 200: nothing to do.' -f $DeltaUrl); return }
$cfg = (& $appcmd list config $SitePath -section:system.webServer/security/requestFiltering) -join "`n"
if ($cfg -match 'allowDoubleEscaping="true"') { throw 'Double escaping is already allowed for this folder: the 404 has another cause (file missing: RP-20).' }
Write-Output ('Before: {0} -> {1}; allowDoubleEscaping is off' -f $DeltaUrl, $before)
# 2. Backup of the whole IIS configuration.
$backup = 'pki-escaping-' + (Get-Date).ToString('yyyyMMdd-HHmmss')
& $appcmd add backup $backup | Out-Null
if ($LASTEXITCODE -ne 0) { throw 'IIS configuration backup failed: no change made.' }
Write-Output ('IIS configuration backup: {0}' -f $backup)
# 3. Change: allow double escaping for the publication folder only.
& $appcmd set config $SitePath -section:system.webServer/security/requestFiltering /allowDoubleEscaping:true /commit:apphost | Out-Null
if ($LASTEXITCODE -ne 0) { throw "The change failed; restore with: appcmd restore backup $backup" }
Start-Sleep -Seconds 2
# 4. Verify.
$after = Get-UrlStatus $DeltaUrl
Write-Output ('After: {0} -> {1}' -f $DeltaUrl, $after)
if ($after -ne 200) { throw "Still ${after}: the file may be missing too; restore with: appcmd restore backup $backup if this change is unwanted" }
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
                @{ Name = 'ShareName'; Required = $true; Default = ''; Description = 'e.g. PKI$' },
                @{ Name = 'CaComputerAccount'; Required = $true; Default = ''; Description = 'DOMAIN\HOST$ of the CA, from the finding / the CA''s host name' },
                @{ Name = 'CaHost'; Required = $false; Default = ''''''; Description = 'optional: publish a CRL on the CA at once (needs CA admin rights)' }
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
to the file share it publishes to.
Run on the web server that holds the share, in an elevated Windows PowerShell 5.1 window, as a local administrator.
Example: -ShareName 'PKI$' -CaComputerAccount 'CORP\sub-ca02$' -CaHost sub-ca02.corp.example.test

Why the fault happens: the CA service runs as Local System and writes to a remote share as its computer account. When that account
loses its share right (or its NTFS right on the folder), every publication to the share fails (CA events 65/66, "could not publish")
while AD and the CA's local folder still get the new CRL. HTTP clients keep downloading the old CRL until it expires, so recent
revocations are invisible to them, and when it expires their revocation checks fail.
Why the fix works: the share right "Change" and NTFS "Modify" for the CA's computer account (and nobody else) let the CA write again;
publishing a CRL then refreshes the web copy at once instead of at the next scheduled publication.
Undo: Revoke-SmbShareAccess -Name <share> -AccountName <account> -Force; icacls <folder> /restore of the saved ACL file (path printed).
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$ShareName,            # e.g. PKI$
    [Parameter(Mandatory = $true)][string]$CaComputerAccount,    # DOMAIN\HOST$ of the CA, from the finding / the CA's host name
    [string]$CaHost = ''                                         # optional: publish a CRL on the CA at once (needs CA admin rights)
)
$ErrorActionPreference = 'Stop'
# 1. Precheck (read-only).
$share = Get-SmbShare -Name $ShareName
$sid = (New-Object Security.Principal.NTAccount($CaComputerAccount)).Translate([Security.Principal.SecurityIdentifier]).Value
$shareOk = @(Get-SmbShareAccess -Name $ShareName | Where-Object { $_.AccountName -eq $CaComputerAccount -and $_.AccessControlType -eq 'Allow' -and $_.AccessRight -in 'Change', 'Full' }).Count -gt 0
$acl = Get-Acl $share.Path
$ntfsOk = @($acl.Access | Where-Object { $_.AccessControlType -eq 'Allow' -and ($_.FileSystemRights -band [Security.AccessControl.FileSystemRights]::Modify) -eq [Security.AccessControl.FileSystemRights]::Modify -and
    $(try { $_.IdentityReference.Translate([Security.Principal.SecurityIdentifier]).Value -eq $sid } catch { $false }) }).Count -gt 0
Write-Output ('Before: share {0} ({1}): Change for {2} = {3}; NTFS Modify = {4}' -f $ShareName, $share.Path, $CaComputerAccount, $shareOk, $ntfsOk)
if ($shareOk -and $ntfsOk) { Write-Output 'The CA account has both rights: the cause is elsewhere (firewall to TCP 445, the path in the CA list, a renamed share).'; return }
# 2. Backup: the share rights and the folder ACL.
$bdir = Join-Path $env:ProgramData ('PkiShareFix-' + (Get-Date).ToString('yyyyMMdd-HHmmss')); New-Item -ItemType Directory $bdir | Out-Null
Get-SmbShareAccess -Name $ShareName | Export-Clixml (Join-Path $bdir 'share-access.xml')
& icacls.exe $share.Path /save (Join-Path $bdir 'folder-acl.txt') | Out-Null
Write-Output ('Backup: {0}' -f $bdir)
# 3. Change: only the missing right(s), only for the CA's computer account.
if (-not $shareOk) { Grant-SmbShareAccess -Name $ShareName -AccountName $CaComputerAccount -AccessRight Change -Force | Out-Null }
if (-not $ntfsOk) { & icacls.exe $share.Path /grant ('*{0}:(OI)(CI)M' -f $sid) | Out-Null }
# 4. Verify: rights present; optionally publish and see the files refreshed.
$shareNow = @(Get-SmbShareAccess -Name $ShareName | Where-Object { $_.AccountName -eq $CaComputerAccount -and $_.AccessRight -in 'Change', 'Full' }).Count -gt 0
Write-Output ('After: share Change = {0}' -f $shareNow)
if ($CaHost) {
    $t0 = Get-Date
    Invoke-Command -ComputerName $CaHost -ScriptBlock { & certutil.exe -crl | Out-Null; $LASTEXITCODE } | ForEach-Object { Write-Output ('certutil -crl on {0}: exit {1}' -f $CaHost, $_) }
    Start-Sleep -Seconds 3
    $fresh = @(Get-ChildItem $share.Path -Filter *.crl | Where-Object { $_.LastWriteTime -ge $t0.AddSeconds(-5) })
    Write-Output ('CRL files rewritten by the CA: {0}' -f (($fresh | ForEach-Object Name) -join ', '))
    if ($fresh.Count -eq 0) { throw 'The CA did not write to the share: check its Application log (events 65/66) and the firewall (TCP 445).' }
} else { Write-Output 'Next: on the CA, run "certutil -crl" (or wait for its next publication) to refresh the web copy.' }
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
                @{ Name = 'SiteName'; Required = $false; Default = '''Default Web Site'''; Description = '' },
                @{ Name = 'TestUrl'; Required = $true; Default = ''; Description = 'one CRL address on that site, from the finding' },
                @{ Name = 'TimeoutSeconds'; Required = $false; Default = '15'; Description = '' }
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
accepts connections on TCP 80, so every HTTP CDP and AIA address on it fails.
Run on the web server in an elevated Windows PowerShell 5.1 window, as a local administrator.
Example: -SiteName 'Default Web Site' -TestUrl http://pki.corp.example.test/pki/Example-Sub-CA2.crl

Why the fault happens: the site (or its application pool, or the whole web service) was stopped by hand, during maintenance, or by a
port conflict at start-up. Domain clients may still fall back to LDAP, but every other client fails revocation checking, and all
clients first wait for the HTTP address to time out.
Why the fix works: starting the web service, the site and its pool lets IIS listen on port 80 again; the files never went away.
Undo: Stop-Website -Name <site> (only for a test).
#>
[CmdletBinding()]
param(
    [string]$SiteName = 'Default Web Site',
    [Parameter(Mandatory = $true)][string]$TestUrl,     # one CRL address on that site, from the finding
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
$svc = (Get-Service W3SVC).Status
$pool = (Get-Item "IIS:\Sites\$SiteName").applicationPool
$siteState = (Get-WebsiteState -Name $SiteName).Value
$poolState = (Get-WebAppPoolState -Name $pool).Value
Write-Output ('Before: W3SVC {0}; site {1} {2}; pool {3} {4}; {5} -> {6}' -f $svc, $SiteName, $siteState, $pool, $poolState, $TestUrl, (Get-UrlStatus $TestUrl))
if ($svc -eq 'Running' -and $siteState -eq 'Started' -and $poolState -eq 'Started') { Write-Output 'Web service, site and pool are running: the cause is elsewhere (firewall, binding, DNS).'; return }
# 2. Backup: nothing in the configuration changes; the state is written above.
# 3. Change: start what is stopped.
if ($svc -ne 'Running') { Start-Service W3SVC }
if ((Get-WebAppPoolState -Name $pool).Value -ne 'Started') { Start-WebAppPool -Name $pool }
if ((Get-WebsiteState -Name $SiteName).Value -ne 'Started') { Start-Website -Name $SiteName }
Start-Sleep -Seconds 2
# 4. Verify.
$after = Get-UrlStatus $TestUrl
Write-Output ('After: site {0}; pool {1}; {2} -> {3}' -f (Get-WebsiteState -Name $SiteName).Value, (Get-WebAppPoolState -Name $pool).Value, $TestUrl, $after)
if ($after -ne 200) { throw 'The site runs but the address does not answer 200: check the binding (port 80, host name) and the firewall; the System log (source WAS/HTTP) tells why a site cannot start.' }
'@
        }
    )
}
