# "Copy fix script" catalog: Active Directory (NTAuth, AIA, templates, CRLs in AD). DATA ONLY (REQUIREMENTS section 11.1, FS-01 to FS-05). Read with Import-PowerShellDataFile by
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
            Id             = 'RP-04'
            Title          = 'Remove a leftover CA certificate of an earlier installation from NTAuth'
            ScriptName     = 'Fix-NtAuthLeftover.ps1'
            State          = 'Offerable'
            StateWhy       = ''
            Repairs        = 'ca-installation-retired'
            Class          = 'Removal'
            AppliesTo      = @(
                @{ StatusCode = 'CONFIG_MISMATCH'; Topic = 'NTAUTH_AIA_MISMATCH'; MessageLike = '* is in NTAuth but not in the AIA container: a leftover of an earlier installation*' }
            )
            WhyItHappens   = 'A CA was reinstalled with a new key; AIA was cleaned, NTAuth was not. The old certificate stays trusted for sign-in with certificates (smart card, PKINIT, client authentication) although no CA signs with that key any more.'
            WhyTheFixWorks = 'Removing only that one value leaves every current CA certificate in NTAuth; computers drop it at their next policy refresh.'
            Safety         = 'The script removes the value only when it is a leftover: it has the same CA name as an Enterprise CA of this forest, no Enterprise CA object carries it, and no AIA object holds it (an older generation that still signs valid certificates stays in AIA and must stay in NTAuth). A third-party or standalone CA that was put into NTAuth on purpose is never touched. Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.'
            RightsNeeded   = 'Enterprise Admins (write on CN=NTAuthCertificates in the Configuration partition).'
            WhereToRun     = 'On any domain-joined computer, in Windows PowerShell 5.1.'
            Parameters     = @(
                @{ Name = 'Thumbprint'; FillFrom = @{ Field = 'Target'; Pattern = '\(([0-9A-Fa-f]{40})\)\s*$' }; Required = $true; Default = ''; Description = 'Thumbprint (SHA-1, 40 hex characters) of the leftover certificate, from the finding.' },
                @{ Name = 'BackupPath'; Required = $false; Default = '(Join-Path $env:ProgramData (''MSPKI-HealthCheck\Backups\RP-04-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Description = 'Folder for the backup of every NTAuth value as a .cer file (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).' }
            )
            HowToVerify    = 'The script ends with "Result: fixed" only after its own check passes; a second run says "Result: nothing to do". It re-reads NTAuthCertificates: the value is gone and every other value is still there. Then run the health check: the Warning "... is in NTAuth but not in the AIA container: a leftover of an earlier installation" is gone; a computer that still holds it locally drops it at its next policy refresh (certutil -pulse to hurry; in the lab the run then equalled the baseline).'
            HowToUndo      = 'Run the line the script printed after "Undo:": certutil -dspublish -f <backup folder>\ntauth-<thumbprint>.cer NTAuthCA (only for a test).'
            RiskLevel      = 'High: it removes a CA certificate from forest-wide sign-in trust; if certificates of that old key were still used to sign in, those sign-ins would fail. The script removes it only when it has the name of an Enterprise CA of this forest and no Enterprise CA object and no AIA object carries it.'
            RestartImpact  = 'None: no service restarts; computers drop the value at their next policy refresh (about 8 hours, or certutil -pulse).'
            ProvenOn       = '2026-12-10'
            Proof          = @{ Session = 'NIGHT-3'; Injected = '2026-12-10'; Detected = '2026-12-10'; Fixed = '2026-12-10'; Verified = '2026-12-10'; Undone = '2026-12-10'; UndoHow = 'the leftover put back from its saved copy; both accounts Warning CONFIG_MISMATCH with the cause, old and new build; refused with exit code 1 and nothing changed: a current CA certificate; fixed (exit 0), the health check then equal to the baseline; the printed undo line run (the leftover back), then the script again (exit 0); a second run said nothing to do (exit 0); NTAuth ordered and sorted hashes equal to before; final runs of both accounts equal to the baseline; backup folders for Administrators and SYSTEM only'; Commit = '203b35a524285fd8147b9b8ccb99e457b7ed5d32'; ProvenHash = 'f56dfcc865411330e348959d0d4fe8d1eda2d414c94e17ab6d49a9d6f09af621'; TextHash = 'aca90feb43558d9f1df6ea3fa81327aefe0b4e06d0b2edf7b81d2b41b46e940f' }
            Script         = @'
<#
Fix: NTAuthCertificates holds a CA certificate of an earlier installation that no CA uses any more (fix script RP-04).
Run on a domain-joined computer as an Enterprise Admin, in Windows PowerShell 5.1. Changes one forest-wide AD object.
Example: .\Fix-NtAuthLeftover.ps1 -Thumbprint 0123456789ABCDEF0123456789ABCDEF01234567

Why the fault happens: a CA was reinstalled with a new key; AIA was cleaned, NTAuth was not. The old certificate stays trusted for
sign-in with certificates (smart card, PKINIT, client authentication) although no CA signs with that key any more.
Why the fix works: removing only that one value leaves every current CA certificate in NTAuth; computers drop it at their next policy
refresh.
Safety: the script removes the value only when it is a leftover: it has the same CA name as an Enterprise CA of this forest, no
Enterprise CA object carries it, and no AIA object holds it (an older generation that still signs valid certificates stays in AIA
and must stay in NTAuth). A third-party or standalone CA that was put into NTAuth on purpose is never touched.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (every NTAuth value before the change is
in the backup folder the script printed, and the printed undo line puts the removed value back).
Undo: the script prints the exact command at the end ("Undo: ..."): certutil -dspublish -f <the saved .cer file in the backup folder> NTAuthCA
#>
[CmdletBinding()]
param(
    # Thumbprint (SHA-1, 40 hex characters) of the leftover certificate, from the finding.
    [Parameter(Mandatory = $true)][ValidatePattern('^[0-9A-Fa-f]{40}$')][string]$Thumbprint,
    # Folder for the backup of every NTAuth value as a .cer file (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-04-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))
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
$tp = $Thumbprint.ToUpperInvariant()
function Get-Cert([byte[]]$b) { New-Object System.Security.Cryptography.X509Certificates.X509Certificate2(,$b) }
$cfg = [string]([ADSI]'LDAP://RootDSE').Properties['configurationNamingContext'][0]
$pks = 'CN=Public Key Services,CN=Services,{0}' -f $cfg
$dn = 'CN=NTAuthCertificates,{0}' -f $pks
$o = [ADSI]('LDAP://' + $dn)
# 1. Precheck (read-only): exactly one value with that thumbprint; same CA name as an Enterprise CA; no Enterprise CA object and no AIA object carries it.
$vals = @($o.Properties['cACertificate'])
$match = @($vals | Where-Object { (Get-Cert ([byte[]]$_)).Thumbprint -eq $tp })
if ($match.Count -eq 0) { Exit-Result 0 'Result: nothing to do - that certificate is not in NTAuthCertificates.' }
if ($match.Count -gt 1) { Exit-Result 1 'Result: not fixed - more than one value has that thumbprint: check by hand. Nothing was changed.' }
$old = Get-Cert ([byte[]]$match[0])
$sameName = $false
foreach ($ca in ([ADSI]('LDAP://CN=Enrollment Services,{0}' -f $pks)).Children) {
    foreach ($c in @($ca.Properties['cACertificate'])) {
        $x = Get-Cert ([byte[]]$c)
        if ($x.Thumbprint -eq $tp) { Exit-Result 1 ('Result: not fixed - the Enterprise CA {0} still carries this certificate: it is not a leftover. Nothing was changed.' -f $ca.Properties['cn'][0]) }
        if ($x.Subject -eq $old.Subject) { $sameName = $true }
    }
}
if (-not $sameName) { Exit-Result 1 ('Result: not fixed - no Enterprise CA of this forest has the name {0}: this may be a third-party or standalone CA put into NTAuth on purpose. Nothing was changed.' -f $old.Subject) }
foreach ($a in ([ADSI]('LDAP://CN=AIA,{0}' -f $pks)).Children) {
    foreach ($c in @($a.Properties['cACertificate'])) { if ((Get-Cert ([byte[]]$c)).Thumbprint -eq $tp) { Exit-Result 1 ('Result: not fixed - the AIA object {0} still holds this certificate: it may be an older generation that still signs valid certificates. Nothing was changed.' -f $a.Properties['cn'][0]) } }
}
Write-Output ('Before: NTAuthCertificates holds {0} value(s); the leftover is {1} (valid {2:yyyy-MM-dd} to {3:yyyy-MM-dd})' -f $vals.Count, $old.Subject, $old.NotBefore, $old.NotAfter)
# 2. Backup: every NTAuth value as a .cer file.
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
foreach ($v in $vals) { $x = Get-Cert ([byte[]]$v); [IO.File]::WriteAllBytes((Join-Path $BackupPath ('ntauth-{0}.cer' -f $x.Thumbprint)), [byte[]]$v) }
$saved = Join-Path $BackupPath ('ntauth-{0}.cer' -f $tp)
if (-not (Test-Path -LiteralPath $saved)) { Exit-Result 1 'Result: not fixed - the backup could not be written; nothing was changed.' }
Write-Output ('Backup of {0} value(s) written to {1}' -f $vals.Count, $BackupPath)
# 3. Change: remove that one value.
$undo = 'Undo: certutil -dspublish -f "{0}" NTAuthCA' -f $saved
$changed = $true
[void]$o.Properties['cACertificate'].Remove($match[0])
$o.CommitChanges()
# 4. Verify: re-read; the value is gone and the others are still there.
$left = @(([ADSI]('LDAP://' + $dn)).Properties['cACertificate'] | ForEach-Object { (Get-Cert ([byte[]]$_)).Thumbprint })
Write-Output ('After: NTAuthCertificates holds {0} value(s): {1}' -f $left.Count, ($left -join ', '))
if ($left -contains $tp) { Exit-Result 2 ('Result: stopped partway - the value is still there after the change. Every value before the change is in {0}.' -f $BackupPath) }
if ($left.Count -ne $vals.Count - 1) { Exit-Result 2 ('Result: stopped partway - expected {0} value(s) left, found {1}: put the missing values back from {2} (certutil -dspublish -f <file> NTAuthCA) and check by hand.' -f ($vals.Count - 1), $left.Count, $BackupPath) }
Exit-Result 0 'Result: fixed - the leftover certificate is no longer in NTAuthCertificates; computers drop it at their next policy refresh (certutil -pulse or gpupdate to hurry).'
'@
        },
        @{
            Id             = 'RP-10'
            Title          = 'Add an Enterprise CA''s current certificate to NTAuth'
            ScriptName     = 'Fix-NtAuthMissing.ps1'
            State          = 'Offerable'
            StateWhy       = ''
            Repairs        = 'ntauth-missing-ca-certificate'
            Class          = 'Repair'
            AppliesTo      = @(
                @{ StatusCode = 'NOT_DISCOVERED'; Topic = 'NTAUTH_MISSING' }
            )
            WhyItHappens   = 'The value was removed by a cleanup, or the CA certificate was renewed and the new one never published (an Enterprise CA publishes it at install and renewal only when the account has the rights).'
            WhyTheFixWorks = 'Certutil -dspublish adds exactly that certificate to the object; domain controllers and clients pick it up at their next policy refresh (about 8 hours, or gpupdate /force; certutil -pulse on a client).'
            Safety         = 'The script adds only a certificate that an Enterprise CA object of this forest carries (its current CA certificate) and that has not expired. Putting any other CA into NTAuth would let it issue sign-in certificates for the forest, so that is refused. Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.'
            RightsNeeded   = 'Enterprise Admins (write on CN=NTAuthCertificates in the Configuration partition).'
            WhereToRun     = 'On any domain-joined computer, in Windows PowerShell 5.1, with the CA certificate exported to a file first.'
            Parameters     = @(
                @{ Name = 'CertificateFile'; Required = $true; Default = ''; Description = 'Path of the CA certificate file (.cer, DER or Base64) of the CA named in the finding.' },
                @{ Name = 'BackupPath'; Required = $false; Default = '(Join-Path $env:ProgramData (''MSPKI-HealthCheck\Backups\RP-10-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Description = 'Folder for the backup of every NTAuth value as a .cer file (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).' }
            )
            HowToVerify    = 'The script ends with "Result: fixed" only after its own check passes; a second run says "Result: nothing to do". It re-reads NTAuthCertificates: the certificate is there and every earlier value too. Then run the health check: the Warning "The current CA certificate of ... was not found in NTAuthCertificates" is gone (certutil -pulse refreshes this computer''s copy; in the lab the run then equalled the baseline).'
            HowToUndo      = 'Remove that one value from cACertificate of CN=NTAuthCertificates again (certutil -viewdelstore on that object and pick the certificate; only for a test).'
            RiskLevel      = 'Medium: domain controllers then accept sign-in certificates from that CA forest-wide; the script adds only the current certificate of an Enterprise CA of this forest that has not expired.'
            RestartImpact  = 'None: no service restarts; domain controllers pick the value up at their next policy refresh (about 8 hours, or gpupdate /force).'
            ProvenOn       = '2026-12-10'
            Proof          = @{ Session = 'NIGHT-3'; Injected = '2026-12-10'; Detected = '2026-12-10'; Fixed = '2026-12-10'; Verified = '2026-12-10'; Undone = '2026-12-10'; UndoHow = 'the value removed again (the HowToUndo, the same action as the inject), the fault back; refused with exit code 1 and nothing changed for a certificate that no Enterprise CA carries (the offline root); fixed (exit 0, 4 to 5 values); fixed again (exit 0); a second run said nothing to do (exit 0); the same five values as before (sorted hash equal; the directory returns them in another order, which carries no meaning); final runs of both accounts equal to the baseline; backup folders for Administrators and SYSTEM only'; Commit = '477849b373b19a971cdc8406dcb18922739665b5'; ProvenHash = '22573581f807a3bffaa19872a82b3cdf5c0e59c6d7666815474e00ed957dab60'; TextHash = '93c6aeaa6a3381b1bf45aaa57e1225866a581059ae7b4fab9c27a864f08f1b2f' }
            Script         = @'
<#
Fix: the current certificate of an Enterprise CA is missing from NTAuthCertificates, so domain controllers reject sign-in with
certificates it issues (smart card, PKINIT, Windows Hello for Business certificate trust, 802.1X with certificate mapping) (fix script RP-10).
Run on a domain-joined computer as an Enterprise Admin, in Windows PowerShell 5.1. Adds one value to a forest-wide AD object.
Example: .\Fix-NtAuthMissing.ps1 -CertificateFile C:\Temp\Example-Sub-CA.cer
(Export the CA certificate first, for example: certutil -ca.cert C:\Temp\Example-Sub-CA.cer on the CA host, or from the CA's AIA object.)

Why the fault happens: the value was removed by a cleanup, or the CA certificate was renewed and the new one never published (an Enterprise
CA publishes it at install and renewal only when the account has the rights).
Why the fix works: certutil -dspublish adds exactly that certificate to the object; domain controllers and clients pick it up at their next
policy refresh (about 8 hours, or gpupdate /force; certutil -pulse on a client).
Safety: the script adds only a certificate that an Enterprise CA object of this forest carries (its current CA certificate) and that has
not expired. Putting any other CA into NTAuth would let it issue sign-in certificates for the forest, so that is refused.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the backup folder the script printed
holds every NTAuth value before the change).
Undo: certutil -viewdelstore "ldap:///CN=NTAuthCertificates,CN=Public Key Services,CN=Services,<configuration DN>?cACertificate?base?objectClass=certificationAuthority"
and select that certificate (only for a test).
#>
[CmdletBinding()]
param(
    # Path of the CA certificate file (.cer, DER or Base64) of the CA named in the finding.
    [Parameter(Mandatory = $true)][string]$CertificateFile,
    # Folder for the backup of every NTAuth value as a .cer file (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-10-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))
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
function Get-Cert([byte[]]$b) { New-Object System.Security.Cryptography.X509Certificates.X509Certificate2(,$b) }
$file = (Resolve-Path -LiteralPath $CertificateFile).Path
$cert = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2($file)
$cfg = [string]([ADSI]'LDAP://RootDSE').Properties['configurationNamingContext'][0]
$pks = 'CN=Public Key Services,CN=Services,{0}' -f $cfg
$dn = 'CN=NTAuthCertificates,{0}' -f $pks
$o = [ADSI]('LDAP://' + $dn)
# 1. Precheck (read-only): not there yet; an Enterprise CA object of this forest carries this exact certificate; not expired.
$tps = @($o.Properties['cACertificate'] | ForEach-Object { (Get-Cert ([byte[]]$_)).Thumbprint })
Write-Output ('Before: NTAuthCertificates holds {0} value(s); certificate {1} ({2})' -f $tps.Count, $cert.Thumbprint, $cert.Subject)
if ($tps -contains $cert.Thumbprint) { Exit-Result 0 'Result: nothing to do - the certificate is already in NTAuthCertificates.' }
$owner = $null
foreach ($ca in ([ADSI]('LDAP://CN=Enrollment Services,{0}' -f $pks)).Children) {
    foreach ($c in @($ca.Properties['cACertificate'])) { if ((Get-Cert ([byte[]]$c)).Thumbprint -eq $cert.Thumbprint) { $owner = [string]$ca.Properties['cn'][0] } }
}
if (-not $owner) { Exit-Result 1 'Result: not fixed - no Enterprise CA of this forest carries this certificate: adding another CA to NTAuth would let it issue sign-in certificates. Nothing was changed.' }
if ($cert.NotAfter -lt (Get-Date)) { Exit-Result 1 ('Result: not fixed - the certificate expired on {0:yyyy-MM-dd}. Nothing was changed.' -f $cert.NotAfter) }
# 2. Backup: the current values.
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
foreach ($v in @($o.Properties['cACertificate'])) { $x = Get-Cert ([byte[]]$v); [IO.File]::WriteAllBytes((Join-Path $BackupPath ('ntauth-{0}.cer' -f $x.Thumbprint)), [byte[]]$v) }
('NTAuth before: {0}' -f ($tps -join ', ')) | Out-File (Join-Path $BackupPath 'ntauth-before.txt')
if (-not (Test-Path (Join-Path $BackupPath 'ntauth-before.txt'))) { Exit-Result 1 'Result: not fixed - the backup could not be written; nothing was changed.' }
Write-Output ('Backup of {0} value(s) written to {1}' -f $tps.Count, $BackupPath)
# 3. Change.
$changed = $true
certutil -dspublish -f $file NTAuthCA | Out-Null
$code = $LASTEXITCODE
# 4. Verify.
$now = @(([ADSI]('LDAP://' + $dn)).Properties['cACertificate'] | ForEach-Object { (Get-Cert ([byte[]]$_)).Thumbprint })
Write-Output ('After: NTAuthCertificates holds {0} value(s); added certificate present: {1}' -f $now.Count, ($now -contains $cert.Thumbprint))
if ($now -notcontains $cert.Thumbprint) { Exit-Result 2 ('Result: stopped partway - the certificate was not added (certutil ended with {0}). The NTAuth values before the change are in {1}.' -f $code, $BackupPath) }
if (@($tps | Where-Object { $now -notcontains $_ }).Count -gt 0) { Exit-Result 2 ('Result: stopped partway - a value that was there before is missing now: restore it from {0}.' -f $BackupPath) }
Exit-Result 0 ('Result: fixed - the certificate of {0} is in NTAuthCertificates; domain controllers trust it for sign-in after their next policy refresh (gpupdate /force to hurry).' -f $owner)
'@
        },
        @{
            Id             = 'RP-11'
            Title          = 'Add the current certificate of a subordinate CA to its AIA object in Active Directory'
            ScriptName     = 'Fix-AiaMissing.ps1'
            State          = 'Offerable'
            StateWhy       = ''
            Repairs        = 'aia-missing-ca-certificate'
            Class          = 'Repair'
            AppliesTo      = @(
                @{ StatusCode = 'NOT_DISCOVERED'; Topic = 'AD_CA_CERT_NOT_PUBLISHED'; MessageLike = '*not found in the AIA container*' },
                @{ StatusCode = 'CONFIG_MISMATCH'; MessageLike = 'The current certificate of * is in NTAuth but not in the AIA container*' }
            )
            WhyItHappens   = 'A cleanup removed the value or the object, or a renewed CA certificate was never published (the CA publishes at install and renewal only when the account has the rights).'
            WhyTheFixWorks = 'Certutil -dspublish with the type SubCA writes exactly that certificate to the CA''s AIA object and to no other container; nothing else changes. When the object itself was deleted, certutil creates it again and gives Full Control to the Cert Publishers group, which lets the CA renew.'
            Safety         = 'The script takes the certificate from the CA''s own Enrollment Services object (a file is accepted only when it is that same certificate), refuses a CA name that is not exactly one Enterprise CA of this forest, an expired certificate and a self-signed one: it never publishes a root, because a root decides forest-wide trust. Nothing is removed. Security tools: directory monitoring records one change on the AIA object, made with certutil; that is expected. Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.'
            RightsNeeded   = 'Enterprise Admins (or write rights on that AIA object, and on the AIA container when the object must be created).'
            WhereToRun     = 'On any domain-joined computer, in Windows PowerShell 5.1.'
            Parameters     = @(
                @{ Name = 'CAName'; Required = $true; Default = ''; Description = 'The CA''s name (the name of its Enrollment Services object), from the finding, for example Example-Sub-CA.'; FillFrom = @{ Field = 'RelatedCA'; Pattern = '^(.+)$' } },
                @{ Name = 'CertificateFile'; Required = $false; Default = ''; Description = 'Optional: a CA certificate file; it is used only when it is the certificate the CA''s Enrollment Services object carries.' },
                @{ Name = 'BackupPath'; Required = $false; Default = '(Join-Path $env:ProgramData (''MSPKI-HealthCheck\Backups\RP-11-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Description = 'Folder for the backup of the AIA object''s values and of the added certificate as .cer files. Under ProgramData, not TEMP: the undo reads the added certificate from it, and TEMP is per account and cleaned by tools. Delete it when the undo is no longer needed (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).' }
            )
            HowToVerify    = 'The script ends with "Result: fixed" only after it has read the AIA object again and found the certificate and every earlier value; a second run says "Result: nothing to do". Then run the health check: the Warning "was not found in the AIA container" is gone (certutil -pulse refreshes this computer''s CA store).'
            HowToUndo      = 'Run the line the script printed after "Undo:". It removes exactly the value the script added, from the copy in the backup folder, or deletes the AIA object when the script created it.'
            RiskLevel      = 'Medium: it writes to a forest-wide directory object that every client reads when it builds chains over LDAP; it adds only the current, unexpired certificate of an Enterprise subordinate CA of this forest, as that CA''s own object carries it, and never a root.'
            RestartImpact  = 'None: no service restarts.'
            ProvenOn       = '2026-12-10'
            Proof          = @{ Session = 'NIGHT-3'; Injected = '2026-12-10'; Detected = '2026-12-10'; Fixed = '2026-12-10'; Verified = '2026-12-10'; Undone = '2026-12-10'; UndoHow = 'the printed undo line run (exit 0, PutEx delete of the added value), the fault back; refused with exit code 1 and nothing changed for a CA name that does not exist and for a root CA; fixed (exit 0); fixed again (exit 0); a second run said nothing to do (exit 0); the object restored, every value and the security descriptor equal to the state before the cycle; final runs of both accounts equal to the baseline; backup folders for Administrators and SYSTEM only'; Commit = 'eefe06b46d126f096a096e12b61489564babb11d'; ProvenHash = '417798bd3a24f15f8afe9838eadaf634f5db8d228913676aa86d2a89d4a96797'; TextHash = '83ce457719cf4dbac9b811b8415683f60a44b69fc48273cf141ff2ccd62b1286' }
            Script         = @'
<#
Fix: the current certificate of an Enterprise subordinate CA is missing from its object in the AIA container
(CN=<CA>,CN=AIA,CN=Public Key Services), so clients that build chains from LDAP (and the CA's own ldap:///...CN=AIA... addresses)
cannot find the issuer certificate (fix script RP-11).
Run on a domain-joined computer as an Enterprise Admin (or with write rights on that AIA object), in Windows PowerShell 5.1.
Example: .\Fix-AiaMissing.ps1 -CAName 'Example-Sub-CA'
The certificate is taken from the CA's own Enrollment Services object; -CertificateFile is accepted only when it is that same certificate.

Why the fault happens: a cleanup removed the value or the object, or a renewed CA certificate was never published (the CA publishes at
install and renewal only when the account has the rights).
Why the fix works: certutil -dspublish with the type SubCA writes exactly that certificate to the CA's AIA object and to no other
container. When the object itself was deleted, certutil creates it again and gives Full Control to Cert Publishers, which lets the CA renew.
Safety: only the current, unexpired certificate of an Enterprise CA of this forest, as that CA's own Enrollment Services object carries
it, and only a subordinate CA's: a self-signed certificate is refused, because publishing a root decides forest-wide trust. A CA name that
is not exactly one Enterprise CA, a file of another CA and a value that is already there are refused. Nothing is removed.
Security tools: directory monitoring records one change on the AIA object, made with certutil; that is expected.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the backup folder the script printed
holds every value before the change, and the printed undo line takes the added certificate off again).
Undo: the script prints the exact command at the end ("Undo: ..."): it removes the one value it added, from the copy in the backup
folder, or deletes the object when the script created it.
#>
[CmdletBinding()]
param(
    # The CA's name (the name of its Enrollment Services object), from the finding, for example Example-Sub-CA.
    [Parameter(Mandatory = $true)][string]$CAName,
    # Optional: a CA certificate file; it is used only when it is the certificate the CA's Enrollment Services object carries.
    [string]$CertificateFile = '',
    # Folder for the backup of the AIA object's values and of the added certificate as .cer files (created when needed). Under ProgramData, not TEMP: the undo reads the added certificate from it, and TEMP is per account and cleaned by tools.
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-11-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))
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
function Get-Cert([byte[]]$b) { New-Object System.Security.Cryptography.X509Certificates.X509Certificate2(,$b) }
function Get-Literal([string]$s) { "'" + $s.Replace("'", "''") + "'" }
$cfg = [string]([ADSI]'LDAP://RootDSE').Properties['configurationNamingContext'][0]
$pks = 'CN=Public Key Services,CN=Services,{0}' -f $cfg
# 1. Precheck (read-only): exactly one Enterprise CA of that name; the certificate its object carries; a subordinate CA; not expired;
#    the AIA object of that name does not hold it yet.
$es = @(([ADSI]('LDAP://CN=Enrollment Services,{0}' -f $pks)).Children | Where-Object { [string]$_.Properties['cn'][0] -eq $CAName })
if ($es.Count -ne 1) { Exit-Result 1 ('Result: not fixed - no Enterprise CA of this forest is named "{0}" (objects found: {1}). Nothing was changed.' -f $CAName, $es.Count) }
$carried = @($es[0].Properties['cACertificate'] | ForEach-Object { Get-Cert ([byte[]]$_) })
if ($carried.Count -eq 0) { Exit-Result 1 ('Result: not fixed - the Enrollment Services object of {0} carries no certificate. Nothing was changed.' -f $CAName) }
$cert = @($carried | Sort-Object NotAfter -Descending)[0]
if ($CertificateFile) {
    $file = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2((Resolve-Path -LiteralPath $CertificateFile).Path)
    $cert = @($carried | Where-Object { $_.Thumbprint -eq $file.Thumbprint })[0]
    if ($null -eq $cert) { Exit-Result 1 ('Result: not fixed - the file ({0}) is not the certificate the Enrollment Services object of {1} carries. Nothing was changed.' -f $file.Thumbprint, $CAName) }
}
$bc = $cert.Extensions | Where-Object { $_.Oid.Value -eq '2.5.29.19' }
if ($null -eq $bc -or -not ([System.Security.Cryptography.X509Certificates.X509BasicConstraintsExtension]$bc).CertificateAuthority) { Exit-Result 1 'Result: not fixed - the certificate is not a CA certificate. Nothing was changed.' }
if ($cert.Subject -eq $cert.Issuer) { Exit-Result 1 'Result: not fixed - the certificate is self-signed (a root CA): publishing a root decides forest-wide trust, so this script never does it. Use the guided steps. Nothing was changed.' }
if ($cert.NotAfter -lt (Get-Date)) { Exit-Result 1 ('Result: not fixed - the certificate expired on {0:yyyy-MM-dd}. Nothing was changed.' -f $cert.NotAfter) }
$sn = $cert.GetNameInfo([System.Security.Cryptography.X509Certificates.X509NameType]::SimpleName, $false)
if ($sn -ne $CAName) { Exit-Result 1 ('Result: not fixed - the certificate''s name ({0}) differs from the CA''s object name ({1}), so certutil would write another object. Use the guided steps. Nothing was changed.' -f $sn, $CAName) }
$dn = 'CN={0},CN=AIA,{1}' -f $CAName, $pks
$exists = [ADSI]::Exists('LDAP://' + $dn)
$vals = @(); if ($exists) { $vals = @(([ADSI]('LDAP://' + $dn)).Properties['cACertificate']) }
$tps = @($vals | ForEach-Object { (Get-Cert ([byte[]]$_)).Thumbprint })
Write-Output ('Before: AIA object {0} exists: {1}; values: {2}; certificate of {0}: {3} (valid to {4:yyyy-MM-dd})' -f $CAName, $exists, $(if ($tps) { $tps -join ', ' } else { 'none' }), $cert.Thumbprint, $cert.NotAfter)
if ($tps -contains $cert.Thumbprint) { Exit-Result 0 'Result: nothing to do - the certificate is already in its AIA object.' }
# 2. Backup: every value the object holds now, and the certificate that will be added.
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
foreach ($v in $vals) { $x = Get-Cert ([byte[]]$v); [IO.File]::WriteAllBytes((Join-Path $BackupPath ('aia-{0}.cer' -f $x.Thumbprint)), [byte[]]$v) }
$added = Join-Path $BackupPath ('added-{0}.cer' -f $cert.Thumbprint)
[IO.File]::WriteAllBytes($added, $cert.RawData)
('AIA object {0} existed: {1}; values: {2}; added: {3}' -f $dn, $exists, ($tps -join ', '), $cert.Thumbprint) | Out-File (Join-Path $BackupPath 'aia-before.txt')
if (-not (Test-Path (Join-Path $BackupPath 'aia-before.txt')) -or -not (Test-Path $added)) { Exit-Result 1 'Result: not fixed - the backup could not be written; nothing was changed.' }
Write-Output ('Backup written to {0}' -f $BackupPath)
$undo = $(if ($exists) { 'Undo: $o = [ADSI]{0}; $o.PutEx(4, ''cACertificate'', @(,[byte[]][IO.File]::ReadAllBytes({1}))); $o.SetInfo()' -f (Get-Literal ('LDAP://' + $dn)), (Get-Literal $added) } else { 'Undo: ([ADSI]{0}).Delete(''certificationAuthority'', {1})' -f (Get-Literal ('LDAP://CN=AIA,' + $pks)), (Get-Literal ('CN=' + $CAName)) })
# 3. Change: the certificate from the CA's own object, published as a subordinate CA certificate (AIA container only).
$changed = $true
& certutil.exe -dspublish -f $added SubCA | Out-Null
$code = $LASTEXITCODE
# 4. Verify: read the object again (certutil's text is not read; only its exit code).
$now = @(([ADSI]('LDAP://' + $dn)).Properties['cACertificate'] | ForEach-Object { (Get-Cert ([byte[]]$_)).Thumbprint })
Write-Output ('After: values {0}' -f ($now -join ', '))
if ($code -ne 0 -or $now -notcontains $cert.Thumbprint) { Exit-Result 2 ('Result: stopped partway - certutil ended with {0} and the certificate is {1} in the AIA object. The values before the change are in {2}.' -f $code, $(if ($now -contains $cert.Thumbprint) { 'now' } else { 'not' }), $BackupPath) }
if (@($tps | Where-Object { $now -notcontains $_ }).Count -gt 0) { Exit-Result 2 ('Result: stopped partway - a value that was there before is missing now: restore it from {0}.' -f $BackupPath) }
Exit-Result 0 ('Result: fixed - the certificate is in the AIA object of {0}.' -f $CAName)
'@
        },
        @{
            Id             = 'RP-12'
            Title          = 'Remove a published template name that has no template object'
            ScriptName     = 'Fix-TemplateNameWithoutObject.ps1'
            State          = 'Offerable'
            StateWhy       = ''
            Repairs        = 'template-name-without-object'
            Class          = 'Repair'
            AppliesTo      = @(
                @{ StatusCode = 'NOT_DISCOVERED'; Topic = 'TEMPLATE_OBJECT_MISSING' }
            )
            WhyItHappens   = 'The template object was deleted (or renamed) in AD while the CA kept its name in the list, or a name was typed by hand.'
            WhyTheFixWorks = 'Removing exactly that name from the list makes AD and the CA agree again; the CA reloads its list within minutes. The same change is "Certificate Templates > Delete" in the CA console.'
            Safety         = 'The script removes the name only when no template object of that name exists; it changes nothing when the name is not listed. Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.'
            RightsNeeded   = 'Enterprise Admins (or write rights on the CA''s Enrollment Services object).'
            WhereToRun     = 'On any domain-joined computer, in Windows PowerShell 5.1. The template name is in the finding''s evidence.'
            Parameters     = @(
                @{ Name = 'CaName'; FillFrom = @{ Field = 'Message'; Pattern = '^(.+?) publishes \d+ template name' }; Required = $true; Default = ''; Description = 'The CA''s name (the Enrollment Services object''s name), from the finding, for example Example-Sub-CA.' },
                @{ Name = 'TemplateName'; Required = $true; Default = ''; Description = 'The template name on that CA''s list that has no template object, from the finding.' },
                @{ Name = 'BackupPath'; Required = $false; Default = '(Join-Path $env:ProgramData (''MSPKI-HealthCheck\Backups\RP-12-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Description = 'Folder for the backup of the CA''s template list (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).' }
            )
            HowToVerify    = 'The script ends with "Result: fixed" only after its own check passes; a second run says "Result: nothing to do". It re-reads the CA''s list: the name is gone and nothing else changed. Then run the health check: the Warning "publishes 1 template name(s) for which no template object exists" is gone.'
            HowToUndo      = 'Add the name back to certificateTemplates of the Enrollment Services object (only for a test).'
            RiskLevel      = 'Low: the name points at nothing that can be issued; a name whose template object exists is refused.'
            RestartImpact  = 'None: no service restarts; the CA reloads its list within minutes.'
            ProvenOn       = '2026-12-10'
            Proof          = @{ Session = 'NIGHT-3'; Injected = '2026-12-10'; Detected = '2026-12-10'; Fixed = '2026-12-10'; Verified = '2026-12-10'; Undone = '2026-12-10'; UndoHow = 'the name added back (the HowToUndo, the same action as the inject), the fault back; refused with exit code 1 and nothing changed for a name that has a template object and for a CA that does not exist; fixed (exit 0, 24 to 23 names); fixed again (exit 0); a second run said nothing to do (exit 0); the list equal to the saved one (23 names); final runs of both accounts equal to the baseline except the legacy root CRL crossing 75 percent of its lifetime (time); backup folder for Administrators and SYSTEM only'; Commit = '5ad86613a1e49242d3f748ac1ddbff725cf95c81'; ProvenHash = '6ba41e7ee510fd66d5346d1ec9d3e97e5635d78f9662ac5c543dc1cc910b0744'; TextHash = 'b360af41d41fa4e96c02f6f110f86fcd15699c71744c1e4c1e26eeea0660e9b3' }
            Script         = @'
<#
Fix: an Enterprise CA's list of templates to issue (certificateTemplates on its Enrollment Services object) names a template that has no
template object in AD. Clients cannot enroll for it and the CA cannot issue it; it is noise that hides real changes (fix script RP-12).
Run on a domain-joined computer as an Enterprise Admin (or with write rights on that Enrollment Services object), in Windows PowerShell 5.1.
Example: .\Fix-TemplateNameWithoutObject.ps1 -CaName Example-Sub-CA -TemplateName OldTemplate

Why the fault happens: the template object was deleted (or renamed) in AD while the CA kept its name in the list, or a name was typed by hand.
Why the fix works: removing exactly that name from the list makes AD and the CA agree again; the CA reloads its list within minutes. The same
change is "Certificate Templates > Delete" in the CA console.
Safety: the script removes the name only when no template object of that name exists; it changes nothing when the name is not listed.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the backup folder the script printed
holds the list before the change).
Undo: add the name back to certificateTemplates (only for a test).
#>
[CmdletBinding()]
param(
    # The CA's name (the Enrollment Services object's name), from the finding, for example Example-Sub-CA.
    [Parameter(Mandatory = $true)][string]$CaName,
    # The template name on that CA's list that has no template object, from the finding.
    [Parameter(Mandatory = $true)][string]$TemplateName,
    # Folder for the backup of the CA's template list (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-12-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))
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
$esDn = 'CN={0},CN=Enrollment Services,CN=Public Key Services,CN=Services,{1}' -f $CaName, $cfg
# 1. Precheck (read-only): the CA object exists, the name is in its list, and no template object of that name exists.
if (-not [ADSI]::Exists('LDAP://' + $esDn)) { Exit-Result 1 ('Result: not fixed - no Enterprise CA named {0}. Nothing was changed.' -f $CaName) }
$es = [ADSI]('LDAP://' + $esDn)
$list = @($es.Properties['certificateTemplates'] | ForEach-Object { [string]$_ })
Write-Output ('Before: {0} lists {1} template name(s)' -f $CaName, $list.Count)
if ($list -notcontains $TemplateName) { Exit-Result 0 ('Result: nothing to do - {0} does not list {1}.' -f $CaName, $TemplateName) }
if ([ADSI]::Exists(('LDAP://CN={0},CN=Certificate Templates,CN=Public Key Services,CN=Services,{1}' -f $TemplateName, $cfg))) { Exit-Result 1 ('Result: not fixed - a template object {0} exists: this is not a name without an object. Nothing was changed.' -f $TemplateName) }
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
$list | Out-File (Join-Path $BackupPath 'certificateTemplates-before.txt')
if (-not (Test-Path (Join-Path $BackupPath 'certificateTemplates-before.txt'))) { Exit-Result 1 'Result: not fixed - the backup could not be written; nothing was changed.' }
Write-Output ('Backup of {0} name(s) written to {1}' -f $list.Count, $BackupPath)
# 3. Change.
$changed = $true
[void]$es.Properties['certificateTemplates'].Remove($TemplateName)
$es.CommitChanges()
# 4. Verify.
$now = @(([ADSI]('LDAP://' + $esDn)).Properties['certificateTemplates'] | ForEach-Object { [string]$_ })
Write-Output ('After: {0} lists {1} template name(s); {2} present: {3}' -f $CaName, $now.Count, $TemplateName, ($now -contains $TemplateName))
if ($now -contains $TemplateName) { Exit-Result 2 ('Result: stopped partway - the name is still listed after the change. The list before the change is in {0}.' -f $BackupPath) }
if ($now.Count -ne $list.Count - 1) { Exit-Result 2 ('Result: stopped partway - the list changed more than expected: restore it from {0}.' -f $BackupPath) }
Exit-Result 0 ('Result: fixed - {0} no longer lists {1}; the CA reloads its list within minutes.' -f $CaName, $TemplateName)
'@
        },
        @{
            Id             = 'RP-13'
            Title          = 'Write the CA''s current CRL back into Active Directory when AD serves an older one'
            ScriptName     = 'Fix-StaleCrlInAd.ps1'
            State          = 'Offerable'
            StateWhy       = ''
            Repairs        = 'ad-crl-older-than-ca'
            Class          = 'Repair'
            AppliesTo      = @(
                @{ StatusCode = 'STALE_DATA'; Topic = 'CRL_STALE'; MessageLike = 'ldap:///*' }
            )
            WhyItHappens   = 'Publication to AD failed (the CA could not reach a domain controller, rights on the CDP object, replication), or an old CRL was written back by hand or by a restore.'
            WhyTheFixWorks = 'The CA''s current CRL files in CertEnroll are what it last signed; certutil -dspublish writes exactly those bytes into the CA''s CDP object, without making a new CRL.'
            Safety         = 'The script writes only when AD differs from the CA''s own files and the CA''s file is the NEWER CRL (a higher CRL number); it never replaces a newer CRL in AD with an older file. Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.'
            RightsNeeded   = 'Local administrator on the CA host and Enterprise Admins (write on the CA''s CDP object).'
            WhereToRun     = 'On an admin workstation or the CA host, in Windows PowerShell 5.1 (the CA''s CertEnroll folder is read over \\<CA host>\ADMIN$).'
            Parameters     = @(
                @{ Name = 'CaHost'; Required = $true; Default = ''; Description = 'The CA host''s DNS name, from the finding (its CertEnroll folder is read over \\<host>\ADMIN$).' },
                @{ Name = 'CaName'; FillFrom = @{ Field = 'Message'; Pattern = '^ldap:///CN=([^,]+),CN=[^,]+,CN=CDP,'; UrlDecode = $true }; Required = $true; Default = ''; Description = 'The CA''s name as in its CDP object and CRL file names (a CA renewed with a new key adds (1), (2) ...), for example Example-Sub-CA.' },
                @{ Name = 'BackupPath'; Required = $false; Default = '(Join-Path $env:ProgramData (''MSPKI-HealthCheck\Backups\RP-13-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Description = 'Folder for the backup of the CRLs that AD serves now (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).' }
            )
            HowToVerify    = 'The script ends with "Result: fixed" only after its own check passes; a second run says "Result: nothing to do". It re-reads the CDP object: AD holds the same base and delta CRL as the CA (numbers shown in hexadecimal, as in the finding). Then run the health check: the Warning "ldap:///... serves delta CRL number ... but the CA holds number ..." is gone.'
            HowToUndo      = 'certutil -dspublish -f <backup folder>\ad-delta-before.crl (or ad-base-before.crl) <CA host short name> (only for a test).'
            RiskLevel      = 'Low: it writes the CA''s own signed CRL into its CDP object and never replaces a newer CRL with an older one.'
            RestartImpact  = 'None: no service restarts and no new CRL is made.'
            ProvenOn       = '2026-12-10'
            Proof          = @{ Session = 'NIGHT-3'; Injected = '2026-12-10'; Detected = '2026-12-10'; Fixed = '2026-12-10'; Verified = '2026-12-10'; Undone = '2026-12-10'; UndoHow = 'the fault made in AD only (an older, still valid delta CRL of the CA written into its CDP object; no CRL made on the CA); the HowToUndo (certutil -dspublish -f of the saved older delta, exit 0) put the fault back; refused with exit code 1 and nothing changed for a CDP object that does not exist; fixed (exit 0, delta 1D to 1E); fixed again (exit 0); a second run said nothing to do (exit 0); base, delta and security descriptor equal to the state before the cycle; final runs of both accounts equal to the baseline; backup folders for Administrators and SYSTEM only'; Commit = '20ddceb96d47bb6e3fc6e1c1406a90419f42b9a3'; ProvenHash = '1b8058f43ec7a66b236bc5916485c5e226f27b52bc353605a979c0f7d63eaf2d'; TextHash = '4a6a00be36671d8de403c038a9de0bc4d9717a2b494428e1f3dd77be1aa55068' }
            Script         = @'
<#
Fix: the CRL that Active Directory serves for a CA (its CDP object, certificateRevocationList or deltaRevocationList) is older than the CRL
the CA itself holds: LDAP clients get stale revocation data, and once its next-update time passes, revocation checks fail (fix script RP-13).
Run on an admin workstation or the CA host, in Windows PowerShell 5.1, as an account that is local administrator on the CA host (it reads
the CertEnroll folder over the admin share) and may write the CA's CDP object in AD (Enterprise Admins).
Example: .\Fix-StaleCrlInAd.ps1 -CaHost sub-ca01.corp.example.test -CaName Example-Sub-CA

Why the fault happens: publication to AD failed (the CA could not reach a domain controller, rights on the CDP object, replication), or an
old CRL was written back by hand or by a restore.
Why the fix works: the CA's current CRL files in CertEnroll are what it last signed; certutil -dspublish writes exactly those bytes into the
CA's CDP object, without making a new CRL.
Safety: the script writes only when AD differs from the CA's own files and the CA's file is the NEWER CRL (a higher CRL number); it never
replaces a newer CRL in AD with an older file.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the backup folder the script printed
holds the CRLs that AD served before the change).
Undo: write the saved old CRL back: certutil -dspublish -f <backup folder>\ad-base-before.crl (or ad-delta-before.crl) <CA host short name>
(only for a test).
#>
[CmdletBinding()]
param(
    # The CA host's DNS name, from the finding (its CertEnroll folder is read over \\<host>\ADMIN$).
    [Parameter(Mandatory = $true)][string]$CaHost,
    # The CA's name as in its CDP object and CRL file names (a CA renewed with a new key adds (1), (2) ...), for example Example-Sub-CA.
    [Parameter(Mandatory = $true)][string]$CaName,
    # Folder for the backup of the CRLs that AD serves now (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-13-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))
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
$short = ($CaHost -split '\.')[0]
$dir = '\\{0}\ADMIN$\System32\CertSrv\CertEnroll' -f $CaHost
$cfg = [string]([ADSI]'LDAP://RootDSE').Properties['configurationNamingContext'][0]
$dn = 'CN={0},CN={1},CN=CDP,CN=Public Key Services,CN=Services,{2}' -f $CaName, $short, $cfg
function Get-CrlNumber([byte[]]$b) {
    if ($null -eq $b -or $b.Count -lt 10) { return -1 }
    $f = Join-Path $env:TEMP ('crl-{0}.tmp' -f [guid]::NewGuid().ToString('N')); [IO.File]::WriteAllBytes($f, $b)
    $line = [string](certutil -dump $f | Select-String '^\s*CRL Number=' | Select-Object -First 1).Line; Remove-Item $f
    if ($line -match '=\s*([0-9a-fA-F]+)') { return [Convert]::ToInt64($Matches[1], 16) } else { return -1 }
}
function Format-No([int64]$x) { if ($x -lt 0) { 'none' } else { '{0:X2}' -f $x } }   # hexadecimal, as the CRL and the health check show it
function Test-SameBytes([byte[]]$a, [byte[]]$b) { if ($null -eq $a -or $null -eq $b -or $a.Count -ne $b.Count) { return $false }; for ($i = 0; $i -lt $a.Count; $i++) { if ($a[$i] -ne $b[$i]) { return $false } }; return $true }
# 1. Precheck (read-only): compare the CA's files with AD.
if (-not [ADSI]::Exists('LDAP://' + $dn)) { Exit-Result 1 ('Result: not fixed - no CDP object {0}: check -CaHost and -CaName. Nothing was changed.' -f $dn) }
$fBase = Join-Path $dir ('{0}.crl' -f $CaName); $fDelta = Join-Path $dir ('{0}+.crl' -f $CaName)
if (-not (Test-Path -LiteralPath $fBase)) { Exit-Result 1 ('Result: not fixed - {0} not found: check -CaName and that this account is an administrator of {1}. Nothing was changed.' -f $fBase, $CaHost) }
$o = [ADSI]('LDAP://' + $dn)
$adBase = [byte[]]$o.Properties['certificateRevocationList'].Value; $adDelta = [byte[]]$o.Properties['deltaRevocationList'].Value
$caBase = [IO.File]::ReadAllBytes($fBase); $caDelta = $null; if (Test-Path -LiteralPath $fDelta) { $caDelta = [IO.File]::ReadAllBytes($fDelta) }
$n = @{ AdBase = (Get-CrlNumber $adBase); CaBase = (Get-CrlNumber $caBase); AdDelta = (Get-CrlNumber $adDelta); CaDelta = (Get-CrlNumber $caDelta) }
Write-Output ('Before: base CRL number in AD {0} / on the CA {1}; delta in AD {2} / on the CA {3}' -f (Format-No $n.AdBase), (Format-No $n.CaBase), (Format-No $n.AdDelta), (Format-No $n.CaDelta))
$doBase = -not (Test-SameBytes $adBase $caBase) -and $n.CaBase -gt $n.AdBase
$doDelta = ($null -ne $caDelta) -and -not (Test-SameBytes $adDelta $caDelta) -and $n.CaDelta -gt $n.AdDelta
if (-not $doBase -and -not $doDelta) { Exit-Result 0 'Result: nothing to do - AD does not hold an older CRL than the CA''s own files.' }
# 2. Backup: what AD serves now.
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
if ($adBase) { [IO.File]::WriteAllBytes((Join-Path $BackupPath 'ad-base-before.crl'), $adBase) }
if ($adDelta) { [IO.File]::WriteAllBytes((Join-Path $BackupPath 'ad-delta-before.crl'), $adDelta) }
('AD base {0}, delta {1}; CA base {2}, delta {3}' -f (Format-No $n.AdBase), (Format-No $n.AdDelta), (Format-No $n.CaBase), (Format-No $n.CaDelta)) | Out-File (Join-Path $BackupPath 'crl-numbers-before.txt')
if (-not (Test-Path (Join-Path $BackupPath 'crl-numbers-before.txt'))) { Exit-Result 1 'Result: not fixed - the backup could not be written; nothing was changed.' }
Write-Output ('Backup written to {0}' -f $BackupPath)
# 3. Change: write the CA's current files into its CDP object.
$changed = $true
if ($doBase) { certutil -dspublish -f $fBase $short | Out-Null }
if ($doDelta) { certutil -dspublish -f $fDelta $short | Out-Null }
# 4. Verify.
$o2 = [ADSI]('LDAP://' + $dn)
$b2 = [byte[]]$o2.Properties['certificateRevocationList'].Value; $d2 = [byte[]]$o2.Properties['deltaRevocationList'].Value
Write-Output ('After: base CRL number in AD {0}; delta in AD {1}' -f (Format-No (Get-CrlNumber $b2)), (Format-No (Get-CrlNumber $d2)))
if ($doBase -and -not (Test-SameBytes $b2 $caBase)) { Exit-Result 2 ('Result: stopped partway - AD still does not hold the CA''s base CRL. The CRLs AD served before are in {0}.' -f $BackupPath) }
if ($doDelta -and -not (Test-SameBytes $d2 $caDelta)) { Exit-Result 2 ('Result: stopped partway - AD still does not hold the CA''s delta CRL. The CRLs AD served before are in {0}.' -f $BackupPath) }
Exit-Result 0 'Result: fixed - AD serves the same CRLs as the CA.'
'@
        },
        @{
            Id             = 'RP-14'
            Title          = 'Remove a broad group''s enroll or write rights from a risky template'
            ScriptName     = 'Fix-TemplateBroadRights.ps1'
            State          = 'UnderRevision'
            StateWhy       = 'Not offered: the health check reports what the permissions of a template say, and does not compute who can really use them, so the cause this script repairs is never confirmed. The script itself was proven in a lab.'
            Repairs        = 'template-broad-rights'
            Class          = 'Repair'
            AppliesTo      = @(
                @{ StatusCode = 'CONFIG_RISK'; Topic = 'ESC1' },
                @{ StatusCode = 'CONFIG_RISK'; Topic = 'ESC2' },
                @{ StatusCode = 'CONFIG_RISK'; Topic = 'ESC3' },
                @{ StatusCode = 'CONFIG_RISK'; Topic = 'ESC4' },
                @{ StatusCode = 'CONFIG_RISK'; Topic = 'ESC9' },
                @{ StatusCode = 'CONFIG_RISK'; Topic = 'ESC13' },
                @{ StatusCode = 'CONFIG_RISK'; Topic = 'ESC15' }
            )
            WhyItHappens   = 'A template is duplicated from one meant for everybody, or a broad group is added "for testing" and never removed; the dangerous part is the combination with a setting such as "supply in the request", Any Purpose, the Certificate Request Agent EKU, no security extension or an issuance policy linked to a group.'
            WhyTheFixWorks = 'Without the broad group, only the accounts that really need the certificate may enroll (or change the template), so the pattern no longer applies to every user. Add the right narrow group first if real users depend on the template.'
            Safety         = 'A broad WRITE right is always removed (nobody needs it). A broad ENROLL right is removed only when the template also has one of the dangerous settings above and neither manager approval nor an authorised signature is required: templates meant for everybody (such as the built-in User or Computer templates) are left alone. Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.'
            RightsNeeded   = 'Enterprise Admins (or write rights on the template''s security).'
            WhereToRun     = 'On any domain-joined computer, in Windows PowerShell 5.1.'
            Parameters     = @(
                @{ Name = 'TemplateName'; FillFrom = @{ Field = 'Endpoint'; Pattern = '^CN=([^,]+),CN=Certificate Templates,' }; Required = $true; Default = ''; Description = 'The template''s name (cn, as in the finding; not the display name with spaces), for example ExampleWebServerCopy.' },
                @{ Name = 'BackupPath'; Required = $false; Default = '(Join-Path $env:ProgramData (''MSPKI-HealthCheck\Backups\RP-14-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Description = 'Folder for the backup of the template''s access rules (SDDL) (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).' }
            )
            HowToVerify    = 'The script ends with "Result: fixed" only after its own check passes; a second run says "Result: nothing to do". It re-reads the template''s security: no broad group may write, and (when a dangerous setting exists) none may enroll. Then run the health check: the template''s "review pattern ESC..." finding is gone.'
            HowToUndo      = 'Write back the saved security: $o = [ADSI]''LDAP://<template DN>''; $o.ObjectSecurity.SetSecurityDescriptorSddlForm((Get-Content ''<backup folder>\<template>-dacl-before.sddl.txt''), ''Access''); $o.CommitChanges() (only for a test).'
            RiskLevel      = 'Medium: accounts that enrolled through the broad group lose access (add a narrow group first if real users depend on the template); a template with no dangerous setting is left alone.'
            RestartImpact  = 'None: no service restarts; the change applies at the next enrollment.'
            ProvenOn       = '2026-12-01'
            Proof          = @{ Session = 'FIX-4'; Injected = '2026-11-30'; Detected = '2026-11-30'; Fixed = '2026-11-30'; Verified = '2026-12-01'; Undone = '2026-12-01'; UndoHow = 'the saved SDDL written back on an enroll case (ESC1) and a write case (ESC4): the grants were back; the script again'; History = 'FIX-8 (D32, D33): the script text changed and was proven live from the catalog, but no live run can offer it: template risk findings are Referenced (effective access is not computed, Audit 2 M11) and only a Confirmed finding gets a cause (AUDIT-6A A6A-17). Waits for an owner decision. NIGHT-3 (owner decision F11-2): the script now follows the exit-code convention; that alone does not change the state.' }
            Script         = @'
<#
Fix: a certificate template gives Enroll, AutoEnroll or a write right to a broad group (Everyone, Users, Authenticated Users, Domain Users,
Domain Computers), which together with the template's other settings forms an escalation pattern (ESC1, ESC2, ESC3, ESC9, ESC13, ESC15:
broad Enroll; ESC4: broad write) (fix script RP-14).
Run on a domain-joined computer as an Enterprise Admin (or an account with write rights on the template's security), in Windows PowerShell 5.1.
Example: .\Fix-TemplateBroadRights.ps1 -TemplateName ExampleWebServerCopy

Why the fault happens: a template is duplicated from one meant for everybody, or a broad group is added "for testing" and never removed;
the dangerous part is the combination with a setting such as "supply in the request", Any Purpose, the Certificate Request Agent EKU,
no security extension or an issuance policy linked to a group.
Why the fix works: without the broad group, only the accounts that really need the certificate may enroll (or change the template), so the
pattern no longer applies to every user. Add the right narrow group first if real users depend on the template.
Safety: a broad WRITE right is always removed (nobody needs it). A broad ENROLL right is removed only when the template also has one of the
dangerous settings above and neither manager approval nor an authorised signature is required: templates meant for everybody (such as
the built-in User or Computer templates) are left alone.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the state before the change is in the
printed backup folder).
Undo: write back the saved security: $o = [ADSI]'LDAP://<template DN>'; $o.ObjectSecurity.SetSecurityDescriptorSddlForm((Get-Content
'<backup folder>\<template>-dacl-before.sddl.txt'), 'Access'); $o.CommitChanges() (only for a test).
#>
[CmdletBinding()]
param(
    # The template's name (cn, as in the finding; not the display name with spaces), for example ExampleWebServerCopy.
    [Parameter(Mandatory = $true)][string]$TemplateName,
    # Folder for the backup of the template's access rules (SDDL) (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-14-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))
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
$dn = 'CN={0},CN=Certificate Templates,{1}' -f $TemplateName, $pks
if (-not [ADSI]::Exists('LDAP://' + $dn)) { Exit-Result 1 ('Result: not fixed - template {0} not found (use the template name, not the display name). Nothing was changed.' -f $TemplateName) }
$o = [ADSI]('LDAP://' + $dn)
$broad = { param([string]$s) ($s -eq 'S-1-1-0' -or $s -eq 'S-1-5-11' -or $s -eq 'S-1-5-32-545' -or $s -match '^S-1-5-21-\d+-\d+-\d+-(513|515)$') }
$enroll = [guid]'0e10c968-78fb-11d2-90d4-00c04f79dc55'; $auto = [guid]'a05b8cc2-17bc-4802-a710-e7c15ab866a2'
# Rights by raw bit: control access 0x100 (Enroll/AutoEnroll with their GUID or none), WriteProperty 0x20, WriteDacl 0x40000,
# WriteOwner 0x80000, full control (all of 0xF01FF). The .NET names GenericAll / GenericWrite also contain read bits, so they are not used.
function Get-BroadRule($sec, [string]$kind) {
    @($sec.GetAccessRules($true, $false, [Security.Principal.SecurityIdentifier]) | Where-Object {
            $m = [int]$_.ActiveDirectoryRights
            $_.AccessControlType -eq 'Allow' -and (& $broad $_.IdentityReference.Value) -and $(if ($kind -eq 'Write') {
                    (($m -band 0xC0000) -ne 0) -or ((($m -band 0x20) -ne 0) -and $_.ObjectType -ne $enroll -and $_.ObjectType -ne $auto) -or (($m -band 0xF01FF) -eq 0xF01FF)
                } else { (($m -band 0x100) -ne 0) -and ($_.ObjectType -eq $enroll -or $_.ObjectType -eq $auto -or $_.ObjectType -eq [guid]::Empty) }) })
}
# The template settings that make broad enrollment dangerous (the same conditions the health check uses).
function Get-Danger($t) {
    $p = $t.Properties
    $eku = @($p['msPKI-Certificate-Application-Policy'] | ForEach-Object { [string]$_ }); if ($eku.Count -eq 0) { $eku = @($p['pKIExtendedKeyUsage'] | ForEach-Object { [string]$_ }) }
    $nf = [int64]([string]$p['msPKI-Certificate-Name-Flag'].Value); $ef = [int64]([string]$p['msPKI-Enrollment-Flag'].Value)
    $ra = [int]([string]$p['msPKI-RA-Signature'].Value); $schema = [int]([string]$p['msPKI-Template-Schema-Version'].Value)
    $clientAuth = ($eku.Count -eq 0) -or (@($eku | Where-Object { @('1.3.6.1.5.5.7.3.2', '1.3.6.1.5.2.3.4', '1.3.6.1.4.1.311.20.2.2', '2.5.29.37.0') -contains $_ }).Count -gt 0)
    $open = (($ef -band 0x2) -eq 0) -and $ra -eq 0
    $d = @()
    if ($open -and (($nf -band 0x1) -ne 0 -or ($nf -band 0x10000) -ne 0) -and $clientAuth) { $d += 'ESC1: the requester supplies the name and the certificate can sign in' }
    if ($open -and ($eku.Count -eq 0 -or $eku -contains '2.5.29.37.0')) { $d += 'ESC2: any purpose or no EKU' }
    if ($open -and $eku -contains '1.3.6.1.4.1.311.20.2.1') { $d += 'ESC3: Certificate Request Agent' }
    if ((($ef -band 0x80000) -ne 0) -and $clientAuth) { $d += 'ESC9: no security extension and the certificate can sign in' }
    if ($open -and $schema -eq 1 -and ($nf -band 0x1) -ne 0) { $d += 'ESC15: schema version 1 and the requester supplies the subject' }
    foreach ($pol in @($p['msPKI-Certificate-Policy'] | ForEach-Object { [string]$_ })) {
        $s = New-Object System.DirectoryServices.DirectorySearcher([ADSI]('LDAP://CN=OID,{0}' -f $pks), ('(&(msPKI-Cert-Template-OID={0})(msDS-OIDToGroupLink=*))' -f $pol))
        if ($s.FindOne()) { $d += ('ESC13: issuance policy {0} is linked to a group' -f $pol) }
    }
    return $d
}
# 1. Precheck (read-only).
$sec = $o.ObjectSecurity
$write = @(Get-BroadRule $sec 'Write')
$enrollRules = @(Get-BroadRule $sec 'Enroll')
$danger = @(Get-Danger $o)
$name = { param($r) '{0} {1}' -f $(try { $r.IdentityReference.Translate([Security.Principal.NTAccount]).Value } catch { $r.IdentityReference.Value }), $r.ActiveDirectoryRights }
Write-Output ('Before: broad write grant(s): {0}; broad enroll grant(s): {1}; dangerous settings: {2}' -f $write.Count, $enrollRules.Count, $(if ($danger) { $danger -join '; ' } else { 'none' }))
$remove = @($write)
if ($danger.Count -gt 0) { $remove += @($enrollRules | Where-Object { $write -notcontains $_ }) }
elseif ($enrollRules.Count -gt 0) { Write-Output 'The broad enroll grant(s) stay: the template has none of the dangerous settings (manager approval or a signature is required, or it is meant for everybody).' }
if ($remove.Count -eq 0) { Exit-Result 0 'Result: nothing to do - no broad group may write to this template, and broad enrollment is not dangerous here.' }
Write-Output ('To remove: {0}' -f (@($remove | ForEach-Object { & $name $_ }) -join '; '))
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
$bf = Join-Path $BackupPath ('{0}-dacl-before.sddl.txt' -f $TemplateName)
$sec.GetSecurityDescriptorSddlForm('Access') | Out-File $bf
if (-not (Test-Path $bf)) { Exit-Result 1 'Result: not fixed - the backup could not be written; nothing was changed.' }
Write-Output ('Backup written to {0}' -f $BackupPath)
# 3. Change: remove exactly those grants.
$changed = $true
foreach ($r in $remove) { [void]$sec.RemoveAccessRuleSpecific($r) }
$o.ObjectSecurity = $sec
$o.CommitChanges()
# 4. Verify.
$sec2 = ([ADSI]('LDAP://' + $dn)).ObjectSecurity
$leftW = @(Get-BroadRule $sec2 'Write'); $leftE = @(Get-BroadRule $sec2 'Enroll')
Write-Output ('After: broad write grant(s) left: {0}; broad enroll grant(s) left: {1}' -f $leftW.Count, $leftE.Count)
if ($leftW.Count -gt 0 -or ($danger.Count -gt 0 -and $leftE.Count -gt 0)) { Exit-Result 2 ('Result: stopped partway - some broad grants are still there. The state before the change is in {0}.' -f $BackupPath) }
Exit-Result 0 ('Result: fixed - {0} broad grant(s) removed from {1}. Give the accounts that need this template their own group if they lost access.' -f $remove.Count, $TemplateName)
'@
        },
        @{
            Id             = 'RP-17'
            Title          = 'Publish templates that a service depends on (for example the NDES RA templates)'
            ScriptName     = 'Fix-PublishTemplates.ps1'
            State          = 'Offerable'
            StateWhy       = ''
            Repairs        = 'service-template-unpublished'
            Class          = 'Repair'
            AppliesTo      = @(
                @{ StatusCode = 'NOT_CONFIGURED'; Topic = 'NDES_RA_TEMPLATE_UNPUBLISHED' },
                @{ StatusCode = 'NOT_CONFIGURED'; Topic = 'NDES_TEMPLATE_UNPUBLISHED' }
            )
            WhyItHappens   = 'A template cleanup removed them from the CA''s list ("nobody enrolls for these") while the NDES server still holds RA certificates from them; it keeps working until those certificates expire, then stops.'
            WhyTheFixWorks = 'Adding the names back to the CA''s list (certificateTemplates on its Enrollment Services object; the same as "Certificate Template to Issue" in the CA console) lets the CA issue them again; the CA reloads its list within minutes.'
            Safety         = 'The script adds only names whose template object exists, and only names that are missing; it removes nothing. Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.'
            RightsNeeded   = 'Enterprise Admins (or write rights on the CA''s Enrollment Services object).'
            WhereToRun     = 'On any domain-joined computer, in Windows PowerShell 5.1. The template names are in the finding; choose the CA that the service uses.'
            Parameters     = @(
                @{ Name = 'CaName'; FillFrom = @{ Field = 'Message'; Pattern = '^NDES on \S+ is configured to use the template [^\s,]+, which its CA ([^,]+?) does not publish' }; Required = $true; Default = ''; Description = 'The CA''s name (the Enrollment Services object''s name), from the finding, for example Example-Sub-CA.' },
                @{ Name = 'TemplateName'; FillFrom = @{ Field = 'Message'; Pattern = '^NDES on \S+ is configured to use the template ([^\s,]+), which its CA [^,]+? does not publish' }; Required = $true; Default = ''; Description = 'The template names (cn, not display names) to publish, from the finding; several may be given, separated by commas.' },
                @{ Name = 'BackupPath'; Required = $false; Default = '(Join-Path $env:ProgramData (''MSPKI-HealthCheck\Backups\RP-17-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Description = 'Folder for the backup of the CA''s template list (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).' }
            )
            HowToVerify    = 'The script ends with "Result: fixed" only after its own check passes; a second run says "Result: nothing to do". It re-reads the CA''s list: every named template is there and nothing else changed. Then run the health check: the Warning "Templates with the NDES RA purpose exist ... but no Enterprise CA publishes them" is gone.'
            HowToUndo      = 'Remove the added names again (CA console: Certificate Templates > Delete; only for a test).'
            RiskLevel      = 'Medium: the CA can issue these templates again; check their enroll rights first (an enrollment agent template must never be open to a broad group).'
            RestartImpact  = 'None: no service restarts; the CA reloads its list within minutes.'
            ProvenOn       = '2026-12-10'
            Proof          = @{ Session = 'NIGHT-3'; Injected = '2026-12-10'; Detected = '2026-12-10'; Fixed = '2026-12-10'; Verified = '2026-12-10'; Undone = '2026-12-10'; UndoHow = 'the added name removed again (the same action as the inject), the fault back; refused with exit code 1, no backup and nothing changed for an unknown CA and an unknown template; fixed (exit 0); fixed again (exit 0); a second run said nothing to do (exit 0); the list equal to the copy taken before; the CA reloaded its own list within about two minutes (a reading taken before that showed the expected AD-versus-CA difference); final runs of both accounts equal to the baseline; backup folders for Administrators and SYSTEM only'; Commit = 'c4bb35b5d1a244285765fa03015dfeb4a1e1e2e2'; ProvenHash = '1c0844f6acd6e4c300ccfe605a1fde676665807bc40d2271cc88c86db54a54c9'; TextHash = 'da591586cc9ce1d1f539ecdeafcbfe7d24895d477bc909bb309f9e5d9e1fc4b9' }
            Script         = @'
<#
Fix: templates that a service depends on (for example the NDES registration-authority templates: Exchange Enrollment Agent (Offline
request) and CEP Encryption, or their copies) are not published on the CA that serves it, so the service cannot renew its certificates
(fix script RP-17).
Run on a domain-joined computer as an Enterprise Admin (or with write rights on the CA's Enrollment Services object), in Windows PowerShell 5.1.
Example: .\Fix-PublishTemplates.ps1 -CaName Example-Sub-CA -TemplateName Example-NDES-01,Example-NDES-02

Why the fault happens: a template cleanup removed them from the CA's list ("nobody enrolls for these") while the NDES server still holds
RA certificates from them; it keeps working until those certificates expire, then stops.
Why the fix works: adding the names back to the CA's list (certificateTemplates on its Enrollment Services object; the same as "Certificate
Template to Issue" in the CA console) lets the CA issue them again; the CA reloads its list within minutes.
Safety: the script adds only names whose template object exists, and only names that are missing; it removes nothing.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the CA's template list before the
change is in the printed backup folder).
Undo: remove the added names again in the CA console (Certificate Templates > Delete), or from certificateTemplates (only for a test).
#>
[CmdletBinding()]
param(
    # The CA's name (the Enrollment Services object's name), from the finding, for example Example-Sub-CA.
    [Parameter(Mandatory = $true)][string]$CaName,
    # The template names (cn, not display names) to publish, from the finding; several may be given, separated by commas.
    [Parameter(Mandatory = $true)][string[]]$TemplateName,
    # Folder for the backup of the CA's template list (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-17-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))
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
$TemplateName = @($TemplateName | ForEach-Object { $_ -split ',' } | ForEach-Object { $_.Trim() } | Where-Object { $_ })
$cfg = [string]([ADSI]'LDAP://RootDSE').Properties['configurationNamingContext'][0]
$esDn = 'CN={0},CN=Enrollment Services,CN=Public Key Services,CN=Services,{1}' -f $CaName, $cfg
# 1. Precheck (read-only): the CA object exists; each template object exists; which names are missing from the list.
if (-not [ADSI]::Exists('LDAP://' + $esDn)) { Exit-Result 1 ('Result: not fixed - no Enterprise CA named {0}. Nothing was changed.' -f $CaName) }
$es = [ADSI]('LDAP://' + $esDn)
$list = @($es.Properties['certificateTemplates'] | ForEach-Object { [string]$_ })
foreach ($t in $TemplateName) { if (-not [ADSI]::Exists(('LDAP://CN={0},CN=Certificate Templates,CN=Public Key Services,CN=Services,{1}' -f $t, $cfg))) { Exit-Result 1 ('Result: not fixed - no template object {0} (use the template name, not the display name). Nothing was changed.' -f $t) } }
$missing = @($TemplateName | Where-Object { $list -notcontains $_ })
Write-Output ('Before: {0} lists {1} template(s); to publish: {2}' -f $CaName, $list.Count, $(if ($missing.Count) { $missing -join ', ' } else { 'none' }))
if ($missing.Count -eq 0) { Exit-Result 0 'Result: nothing to do - every named template is already published.' }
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
$list | Out-File (Join-Path $BackupPath 'certificateTemplates-before.txt')
if (-not (Test-Path (Join-Path $BackupPath 'certificateTemplates-before.txt'))) { Exit-Result 1 'Result: not fixed - the backup could not be written; nothing was changed.' }
Write-Output ('Backup written to {0}' -f $BackupPath)
# 3. Change.
$changed = $true
foreach ($t in $missing) { [void]$es.Properties['certificateTemplates'].Add($t) }
$es.CommitChanges()
# 4. Verify.
$now = @(([ADSI]('LDAP://' + $esDn)).Properties['certificateTemplates'] | ForEach-Object { [string]$_ })
$still = @($TemplateName | Where-Object { $now -notcontains $_ })
Write-Output ('After: {0} lists {1} template(s); still missing: {2}' -f $CaName, $now.Count, $(if ($still.Count) { $still -join ', ' } else { 'none' }))
if ($still.Count -gt 0 -or @($list | Where-Object { $now -notcontains $_ }).Count -gt 0) { Exit-Result 2 ('Result: stopped partway - the list is not as expected: restore it from {0} and check it by hand.' -f $BackupPath) }
Exit-Result 0 ('Result: fixed - {0} publishes {1} again; the CA reloads its list within minutes.' -f $CaName, ($missing -join ', '))
'@
        },
        # BUILD-3 F4 begin: the directory entries a retired CA leaves behind (generated; proven in BUILD-3 Part F)
        @{
            Id             = 'RP-37'
            Title          = 'Remove the Enrollment Services object of a retired CA'
            ScriptName     = 'Remove-RetiredCaEnrollmentObject.ps1'
            State          = 'Offerable'
                        StateWhy       = ''
            Repairs        = 'ca-host-retired'
            Class          = 'Removal'
            AppliesTo      = @(@{ Category = 'StaleRef'; StatusCode = 'DNS_FAIL'; Topic = 'STALE_CA_OBJECT' }, @{ Category = 'StaleRef'; StatusCode = 'TCP_FAIL'; Topic = 'STALE_CA_OBJECT' }, @{ Category = 'StaleRef'; StatusCode = 'TIMEOUT'; Topic = 'STALE_CA_OBJECT' }, @{ Category = 'StaleRef'; StatusCode = 'STALE_REFERENCE'; Topic = 'STALE_CA_OBJECT' })
            WhyItHappens   = 'The CA''s server was removed or rebuilt without uninstalling the role (uninstalling removes this object), or the object came back from an old backup.'
            WhyTheFixWorks = 'Clients and the enrollment policy service list Enterprise CAs from CN=Enrollment Services; without the object nobody is sent to the dead host, and its template list and CES addresses go with it.'
            Safety         = 'It acts only when the host that the object names is proven gone (the DNS servers of its own domain have no such name and the directory has no computer account for it); "this computer cannot resolve or reach it" is never enough. It refuses while the CA still has an AIA or KRA object, CDP objects or its certificate in NTAuthCertificates (their removal scripts read the host name in this object, so it goes last). It writes every value of the object and its owner, group and access list (and its audit list when readable) to files before it deletes the one object, and names what no undo can give back. The CA name is escaped in every directory path (RFC 4514). Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway. A CA that was moved to another server is alive although its old server is gone: the script also reads when the CRLs of the CA in the directory were signed, and stops at a sign of life.'
            RightsNeeded   = 'Enterprise Admin (the object is in the Configuration partition).'
            WhereToRun     = 'On a domain-joined management computer, in Windows PowerShell 5.1, as that account. Run it last: the removal scripts of the CA''s AIA, CDP, KRA and NTAuth entries read the host name in this object.'
            Parameters     = @(
                @{ Default = ''; Name = 'CAName'; Description = 'The CA''s name (the Enrollment Services object''s name), from the finding.'; FillFrom = @{ Field = 'RelatedCA'; Pattern = '^([^,]+)$' }; Required = $true },
                @{ Default = ''; Name = 'ServerGoneSince'; Description = 'Optional: the day on which the server of the CA was lost (yyyy-MM-dd). Anything the CA signed after it stops the script.'; Required = $false },
                @{ Default = ''; Name = 'LastCrlConfirmed'; Description = 'Switch: you confirm that the CA was not moved to another server and that its newest CRL is its last one (needed while that CRL is not overdue).'; Required = $false },
                @{ Default = '(Join-Path $env:ProgramData (''MSPKI-HealthCheck\Backups\RP-37-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Name = 'BackupPath'; Description = 'Folder for the export of the object (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).'; Required = $false }
            )
            HowToVerify    = 'The script ends with "Result: fixed" only when the object is gone; a second run says "Result: nothing to do". Then run the health check: the CA and its "registered in AD, but its host does not answer" finding are gone.'
            HowToUndo      = 'Run the line the script printed after "Undo:": it re-creates the object from the backup with every value it held and its owner, group and access list (and its audit list when the account that ran the script could read it). No undo can give back what the directory sets itself for a new object: its GUID and its creation and change stamps; the script names them before it changes anything. A tool that remembered the object by its GUID must look it up again.'
            RiskLevel      = 'High: it deletes the object that makes clients see an Enterprise CA. It acts only when the host is proven gone; a CA that is only switched off, behind a firewall or missing from DNS is refused.'
            RestartImpact  = 'None: nothing restarts; clients read the directory again at their next refresh.'
            ProvenOn       = '2026-12-26'
            Proof          = @{ Session = 'FIX-5'; Injected = '2026-12-26'; Detected = '2026-12-26'; Fixed = '2026-12-26'; Verified = '2026-12-26'; Undone = '2026-12-26'; UndoHow = 'test objects of one invented CA only (its Enterprise CA, AIA and KRA objects, two CRL containers as after a move, one NTAuth value): both accounts saw the cause confirmed while its newest CRL was overdue, and no cause while it was current; refused (exit 1, nothing changed) while the newest CRL was current, and while the other entries of the CA remained; fixed (exit 0); a second run said nothing to do (exit 0); the printed undo gave everything back (all five containers hash-equal); fixed again (exit 0); in the end the five containers were hash-equal to before'; History = 'FIX-12 (owner decision D44): moved from Withdrawn to Under revision; not offerable until a passed live cycle and an owner decision. History: AUDIT-6B A6B-01 (Blocker): withdrawn (owner decision D26). Its only test of "retired" is that the host does not resolve or answer from the computer that runs it, so it can delete the object of a running CA. Not offerable until rebuilt with a positive proof of retirement, a full export and an undo that is a command, and proven again. Rebuilt in FIX-6 (Part B): the script proves in itself, as the health check does (docs/FIX-MODE.md 12.6), that the host is gone (the DNS servers of its own domain and the directory), never from "this computer cannot resolve or reach it"; it writes every value to files and prints an undo command. Rebuilt again in FIX-8 for VERIFY-1 V1-02: it refuses while the CA''s AIA, CDP or KRA objects or its NTAuth entry remain, so it runs last. Stays withdrawn until verified by another session and an owner decision (D26, D33). NIGHT-3 (owner decision F15-2, D60): rebuilt so that the printed undo gives back every value the script removed (the object''s whole record and its owner, group, access list and audit list; what the directory sets itself is named before the change), the CA name is escaped in every directory path, and every ending follows the exit-code convention; one ghost-CA cycle passed on this build (the undo re-created the object hash-equal). The state is decided by the next independent check (F15-2), whatever this result. LAB-7 (owner decisions D106 and D107): it also sees an earlier certificate of a renewed CA in NTAuth; one directory cycle together with RP-41 passed; Offerable. The typed name stays and it never becomes a one-click fix. FIX-5 of 2026-12-26 (CHECK-5 C5-04, ROADMAP L9-1): looks for a sign of life of the CA itself and stops at one; one directory cycle of all five passed.'; Commit = 'c02c4385f8d65095542feeaa3022e348cde33456'; ProvenHash = '98d5fe445e4af76bd3e5a950c3b8654ca17df46878db2f72fc43610bcd96c3ea'; TextHash = '98d5fe445e4af76bd3e5a950c3b8654ca17df46878db2f72fc43610bcd96c3ea' }
            Script         = @'
<#
Fix: the Enrollment Services object of a retired CA (its host no longer exists) is still in Active Directory: clients still see it as an
Enterprise CA (fix script RP-37).
Run on a domain-joined management computer in Windows PowerShell 5.1, as an Enterprise Admin (the object is in the Configuration partition).
Example: .\Remove-RetiredCaEnrollmentObject.ps1 -CAName Example-Old-CA

Why the fault happens: a CA host that was switched off or rebuilt without uninstalling the role leaves its Enrollment Services object.
Why the fix works: the object is what makes clients offer and contact the CA; once the CA is gone, removing it ends the failed attempts.
Safety: it acts only when the host that the object names is proven gone (the DNS servers of its own domain have no such name and the
directory has no computer account for it; "this computer cannot resolve or reach it" is never enough). It refuses while the CA still
has an AIA or KRA object, CDP objects or a certificate (an earlier one too) in NTAuthCertificates: their removal scripts read the host name here, so this
object goes last. It writes every value of the object and its security descriptor to files first.
What it proves: that the server is gone, and that the directory shows no sign of life of the CA itself. A CA can be moved to another server
with its name and its key, and then it is alive. So the script reads when the CRLs of this CA in the directory were signed, and which CA
certificates it signed. It stops when one was signed after the day you give with -ServerGoneSince, when a current CRL stands under a
server that is not proven gone, and while the newest CRL is not overdue (unless you confirm with -LastCrlConfirmed that the CA was not
moved). It does not see a CRL that is published only on a web server: the health check reads those.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the backup folder the script printed
holds every value, and the printed undo line gives the object back).
Undo: the script prints the exact command at the end ("Undo: ..."): it re-creates the object from the backup with every value and its
owner, group and access list (and its audit list when this account could read it). Before it changes anything, the script names what no
undo can give back (the GUID and the creation and change stamps that the directory sets itself).
#>
[CmdletBinding()]
param(
    # The CA's name (the Enrollment Services object's name, or its display name), from the finding.
    [Parameter(Mandatory = $true)][string]$CAName,
    # Optional: the day on which the server of the CA was lost (yyyy-MM-dd). Anything the CA signed after it stops the script.
    [Nullable[datetime]]$ServerGoneSince,
    # Switch: you confirm that the CA was not moved to another server and that its newest CRL is its last one (needed while that CRL is
    # not overdue).
    [switch]$LastCrlConfirmed,
    # Folder for the export of the object (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-37-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))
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
# Proof of retirement: the same two facts the health check reads, never "this computer cannot resolve or reach
# it". 1. The DNS servers of the host's own domain (its domain controllers, at most three), asked directly, each one that answers says
# the name does not exist (DNS error 9003, the same in every display language), and at least one answers. 2. The global catalog holds
# no computer account with that DNS host name or HOST/ name, and the same search finds a domain controller's own account (an account
# that cannot see computer accounts proves nothing by finding none).
function Get-RetirementProof([string]$HostName) {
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
    $gc = [ADSI]('GC://' + $forest.Name)
    $s = New-Object DirectoryServices.DirectorySearcher($gc, ('(&(objectCategory=computer)(|(dNSHostName={0})(servicePrincipalName=HOST/{0})))' -f $h))
    $acc = @($s.FindAll())
    $s2 = New-Object DirectoryServices.DirectorySearcher($gc, ('(&(objectCategory=computer)(dNSHostName={0}))' -f $dcs[0].ToLowerInvariant()))
    $seen = @($s2.FindAll()).Count
    [void]$lines.Add(('Global catalog: {0} computer account(s) named {1}; the domain controller''s own account {2}' -f $acc.Count, $h, $(if ($seen -gt 0) { 'found (the search sees computer accounts)' } else { 'NOT found (the search proves nothing)' })))
    $proven = ($nx -ge 1 -and $exists -eq 0 -and $acc.Count -eq 0 -and $seen -gt 0)
    return [pscustomobject]@{ Proven = $proven; Lines = @($lines) }
}
# A sign of life of the CA itself. The proof above is about the server only: a CA can move to another server with its name and its key,
# and then it is alive. Read here, from the directory: every CRL kept for this CA name, under every host container, and every CA
# certificate that names this CA as its issuer. A CRL counts by its name alone, without a check of its signature: a wrong one can only
# stop this script. A CRL that is published only on a web server is not seen here; the health check reads those addresses.
function Read-DerItem([byte[]]$B, [int]$At) {
    $len = [int]$B[$At + 1]; $s = $At + 2
    if ($len -ge 128) { $n = $len - 128; $len = 0; for ($i = 0; $i -lt $n; $i++) { $len = $len * 256 + $B[$s + $i] }; $s += $n }
    return [pscustomobject]@{ Tag = [int]$B[$At]; Start = $s; End = $s + $len }
}
function ConvertFrom-DerTime([byte[]]$B, $Item) {
    $t = [Text.Encoding]::ASCII.GetString($B, $Item.Start, $Item.End - $Item.Start)
    if ($Item.Tag -eq 0x17) { $t = $(if ([int]$t.Substring(0, 2) -lt 50) { '20' } else { '19' }) + $t }
    return [datetime]::ParseExact($t.Substring(0, 14), 'yyyyMMddHHmmss', [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]'AssumeUniversal, AdjustToUniversal')
}
# When a CRL was signed, and when the next one is due (its "next CRL publish" time, else the end of its validity).
function Get-CrlDate([byte[]]$Crl) {
    $tbs = Read-DerItem $Crl (Read-DerItem $Crl 0).Start
    $p = $tbs.Start; $times = @()
    while ($p -lt $tbs.End) { $x = Read-DerItem $Crl $p; if ($x.Tag -eq 0x17 -or $x.Tag -eq 0x18) { $times += (ConvertFrom-DerTime $Crl $x) } elseif ($times.Count -gt 0) { break }; $p = $x.End }
    if ($times.Count -eq 0) { return $null }
    $due = $(if ($times.Count -gt 1) { $times[1] } else { [datetime]::MaxValue })
    $from = [math]::Max(0, $Crl.Length - 8192)
    $i = [BitConverter]::ToString($Crl, $from).IndexOf('06-09-2B-06-01-04-01-82-37-15-04-04-')
    if ($i -ge 0) { $o = Read-DerItem $Crl ($from + $i / 3 + 11); $due = ConvertFrom-DerTime $Crl (Read-DerItem $Crl $o.Start) }
    return [pscustomobject]@{ Signed = $times[0]; Due = $due }
}
# The proof of Get-RetirementProof for a server of which only the short name is known (a CRL container is named that way): in every
# domain of the forest.
function Get-ShortNameProof([string]$ShortName) {
    $lines = New-Object System.Collections.ArrayList; $all = $true
    foreach ($dm in @([DirectoryServices.ActiveDirectory.Forest]::GetCurrentForest().Domains)) {
        $pf = Get-RetirementProof ('{0}.{1}' -f $ShortName, $dm.Name)
        foreach ($l in $pf.Lines) { [void]$lines.Add($l) }
        if (-not $pf.Proven) { $all = $false }
    }
    # A container name is cut after 15 characters: then a longer name that begins with it would be the same server.
    if ($ShortName.Length -ge 15) {
        $sl = New-Object DirectoryServices.DirectorySearcher(([ADSI]('GC://' + [DirectoryServices.ActiveDirectory.Forest]::GetCurrentForest().Name)), ('(&(objectCategory=computer)(dNSHostName={0}*))' -f ($ShortName -replace '[^A-Za-z0-9-]', '')))
        if (@($sl.FindAll()).Count -gt 0) { $all = $false; [void]$lines.Add(('Global catalog: a computer account begins with {0}' -f $ShortName)) }
    }
    return [pscustomobject]@{ Proven = $all; Lines = @($lines) }
}
# Returns { Stop (the reason to stop, or empty); Lines (what was read) }.
function Get-SignOfLife([string]$CaCn, [string]$CaHost, $CaCertificates) {
    $lines = New-Object System.Collections.ArrayList; $stop = { param($why) return [pscustomobject]@{ Stop = $why; Lines = @($lines) } }
    $now = [datetime]::UtcNow; $bad = ''; $q = $CaCn -replace '\\', '\5c' -replace '\*', '\2a' -replace '\(', '\28' -replace '\)', '\29'
    $sr = New-Object DirectoryServices.DirectorySearcher(([ADSI]('LDAP://CN=CDP,' + $pks)), ('(&(objectClass=cRLDistributionPoint)(|(cn={0})(cn={0}\28*\29)))' -f $q))
    foreach ($n in 'distinguishedName', 'certificateRevocationList', 'deltaRevocationList') { [void]$sr.PropertiesToLoad.Add($n) }
    $seen = @(foreach ($x in @($sr.FindAll())) {
        $box = ([string]$x.Properties['distinguishedname'][0] -split '(?<!\\),')[1] -replace '^CN=', ''
        foreach ($a in 'certificaterevocationlist', 'deltarevocationlist') {
            foreach ($v in @($x.Properties[$a] | Where-Object { $_ -is [byte[]] -and $_.Length -gt 100 })) {
                try { $k = Get-CrlDate $v; if ($null -eq $k) { $bad = ('a CRL of {0} under {1} holds no date, so nothing shows whether the CA still works' -f $CaCn, $box); continue }; [pscustomobject]@{ What = ('the CRL under {0}' -f $box); Box = $box; Signed = $k.Signed; Due = $k.Due } }
                catch { $bad = ('a CRL of {0} under {1} could not be read ({2}), so nothing shows whether the CA still works' -f $CaCn, $box, $_.Exception.Message) }
            }
        }
    })
    if ($bad) { return (& $stop $bad) }
    $subjects = @($CaCertificates | Where-Object { $_ -is [byte[]] -and $_.Length -gt 1 } | ForEach-Object { (New-Object System.Security.Cryptography.X509Certificates.X509Certificate2 (, [byte[]]$_)).Subject } | Select-Object -Unique)
    foreach ($o in @(([ADSI]('LDAP://CN=AIA,{0}' -f $pks)).Children)) {
        foreach ($v in @($o.Properties['cACertificate'] | Where-Object { $_ -is [byte[]] -and $_.Length -gt 1 })) {
            $c = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2 (, [byte[]]$v)
            if ($subjects -ccontains $c.Issuer -and $c.Issuer -cne $c.Subject) { $seen += [pscustomobject]@{ What = ('the certificate of {0}' -f $c.Subject); Box = ''; Signed = $c.NotBefore.ToUniversalTime(); Due = [datetime]::MinValue } }
        }
    }
    if ($seen.Count -eq 0) { [void]$lines.Add(('the directory holds no CRL of {0} and no certificate that it signed' -f $CaCn)); return (& $stop '') }
    foreach ($s in $seen) { [void]$lines.Add(('{0} was signed on {1:yyyy-MM-dd HH:mm} UTC{2}' -f $s.What, $s.Signed, $(if ($s.Due -gt [datetime]::MinValue) { '; the next one is due on {0:yyyy-MM-dd HH:mm} UTC' -f $s.Due } else { '' }))) }
    if ($null -ne $ServerGoneSince) {
        $late = @($seen | Where-Object { $_.Signed -gt ([datetime]$ServerGoneSince).ToUniversalTime() } | Sort-Object Signed -Descending)
        if ($late.Count -gt 0) { return (& $stop ('{0} was signed on {1:yyyy-MM-dd HH:mm} UTC, after the day you gave for the loss of its server: the CA works on another server' -f $late[0].What, $late[0].Signed)) }
    }
    $current = @($seen | Where-Object { $_.Due -gt $now.AddDays(-1) } | Sort-Object Signed -Descending)
    foreach ($s in @($current | Where-Object { $_.Box -and $_.Box -ine ($CaHost -split '\.')[0] })) {
        if (-not (Get-ShortNameProof $s.Box).Proven) { return (& $stop ('the CA publishes its CRL under {0} (signed on {1:yyyy-MM-dd HH:mm} UTC), and that server is not proven gone: the CA was moved there' -f $s.Box, $s.Signed)) }
    }
    if ($current.Count -gt 0 -and -not $LastCrlConfirmed) { return (& $stop ('{0} was signed on {1:yyyy-MM-dd HH:mm} UTC and the next one is only due on {2:yyyy-MM-dd HH:mm} UTC, so nothing shows yet that the CA stopped. Wait until that day has passed: a new CRL then means that the CA works on another server. Or run again with -LastCrlConfirmed when you know that the CA was not moved' -f $current[0].What, $current[0].Signed, $current[0].Due)) }
    return (& $stop '')
}
# CA names in directory paths (RFC 4514): a name is escaped before it goes into a path, so a CA whose name holds a
# comma, a plus sign or another special character is found under its own name, never under another one.
function ConvertTo-RdnValue([string]$Value) {
    $sb = New-Object System.Text.StringBuilder
    for ($i = 0; $i -lt $Value.Length; $i++) {
        $ch = $Value[$i]
        if ('\,+"<>;='.IndexOf($ch) -ge 0 -or ($i -eq 0 -and ($ch -eq '#' -or $ch -eq ' ')) -or ($i -eq $Value.Length - 1 -and $ch -eq ' ')) { [void]$sb.Append('\') }
        [void]$sb.Append($ch)
    }
    return $sb.ToString()
}
# A value inside a directory search filter (RFC 4515).
function ConvertTo-FilterValue([string]$Value) {
    $sb = New-Object System.Text.StringBuilder
    foreach ($ch in $Value.ToCharArray()) { if ('\*()'.IndexOf($ch) -ge 0 -or $ch -eq [char]0) { [void]$sb.AppendFormat('\{0:x2}', [int]$ch) } else { [void]$sb.Append($ch) } }
    return $sb.ToString()
}
# A distinguished name as an ADSI path (ADSI also needs a slash escaped).
function Get-AdsPath([string]$Dn) { return 'LDAP://' + $Dn.Replace('/', '\/') }
# Everything the undo needs to give an object back: its place, class and name, every value it holds, and its
# security descriptor (owner, group and access list, and the audit list when this account can read it). What no undo can give back is
# named, with the reason, before anything is changed.
$DirectorySet = [ordered]@{
    objectGUID            = 'the directory gives every new object a new GUID'
    whenCreated           = 'the directory stamps the time an object is created'
    whenChanged           = 'the directory stamps the time an object is changed'
    uSNCreated            = 'the directory numbers every creation itself'
    uSNChanged            = 'the directory numbers every change itself'
    dSCorePropagationData = 'the directory stamps it when it propagates permissions'
}
# Given back by re-creating the object with the same class and name in the same place (instanceType: the directory sets the same value).
$SameByItself = @('distinguishedName', 'name', 'cn', 'objectClass', 'instanceType', 'nTSecurityDescriptor')
function Get-UndoRecord($Entry, [string]$ParentDn, [string]$Rdn) {
    $values = New-Object System.Collections.ArrayList; $lost = [ordered]@{}; $odd = New-Object System.Collections.ArrayList
    foreach ($n in @($Entry.Properties.PropertyNames | Sort-Object)) {
        if ($SameByItself -contains $n) { continue }
        if ($DirectorySet.Contains($n)) { $lost[$n] = $DirectorySet[$n]; continue }
        $vals = @($Entry.Properties[$n])
        if (@($vals | Where-Object { $_ -is [byte[]] -or $_ -is [string] -or $_ -is [int] -or $_ -is [bool] }).Count -ne $vals.Count) { [void]$odd.Add($n); continue }
        [void]$values.Add([pscustomobject]@{ Name = $n; Values = @($vals) })
    }
    $masks = 'Owner, Group, Dacl, Sacl'; $sections = 'Owner, Group, Access, Audit'; $sddl = ''
    try { $sd = New-Object DirectoryServices.DirectoryEntry($Entry.psbase.Path); $sd.psbase.Options.SecurityMasks = $masks; $sd.psbase.RefreshCache(); $sddl = $sd.psbase.ObjectSecurity.GetSecurityDescriptorSddlForm('All') } catch { $sddl = '' }
    if (-not $sddl) {
        $masks = 'Owner, Group, Dacl'; $sections = 'Owner, Group, Access'
        try { $sd = New-Object DirectoryServices.DirectoryEntry($Entry.psbase.Path); $sd.psbase.Options.SecurityMasks = $masks; $sd.psbase.RefreshCache(); $sddl = $sd.psbase.ObjectSecurity.GetSecurityDescriptorSddlForm('Owner, Group, Access') } catch { $sddl = '' }
        if (-not $sddl) { Exit-Result 1 ('Result: not fixed - the security descriptor of {0},{1} could not be read, so the undo could not give it back. Nothing was changed.' -f $Rdn, $ParentDn) }
        $lost['audit list (SACL)'] = 'this account could not read it (that needs the right to manage auditing and the security log)'
    }
    $dn = '{0},{1}' -f $Rdn, $ParentDn
    return [pscustomobject]@{ Dn = $dn; Path = (Get-AdsPath $dn); ParentPath = (Get-AdsPath $ParentDn); Rdn = $Rdn.Replace('/', '\/'); Class = [string]@($Entry.Properties['objectClass'])[-1]
        Values = @($values); Sddl = $sddl; Masks = $masks; Sections = $sections; Lost = $lost; Odd = @($odd) }
}
# The certificates of one CA, by thumbprint: those in its Enterprise CA object, and each earlier one that a later one of them names itself
# (the extension "Previous CA certificate hash", 1.3.6.1.4.1.311.21.2, inside the signed certificate) or that has the same name and the
# same key. A name alone is never enough: any certificate can copy it.
function Get-CaCertificateList($Own, $Others) {
    $set = New-Object System.Collections.ArrayList; $rest = New-Object System.Collections.ArrayList
    foreach ($v in $Own) { if ($v -is [byte[]] -and $v.Length -gt 1) { [void]$set.Add((New-Object System.Security.Cryptography.X509Certificates.X509Certificate2 (, $v))) } }
    foreach ($v in $Others) { if ($v -is [byte[]] -and $v.Length -gt 1) { [void]$rest.Add((New-Object System.Security.Cryptography.X509Certificates.X509Certificate2 (, $v))) } }
    do {
        $more = @(foreach ($c in $rest) {
            if (@($set | Where-Object { $_.Thumbprint -eq $c.Thumbprint }).Count -gt 0) { continue }
            foreach ($k in $set) {
                $named = $k.Extensions['1.3.6.1.4.1.311.21.2']
                if (($null -ne $named -and ([BitConverter]::ToString($named.RawData) -replace '-', '') -eq ('0414' + $c.Thumbprint)) -or ($k.Subject -ceq $c.Subject -and $k.GetPublicKeyString() -eq $c.GetPublicKeyString())) { $c; break }
            }
        })
        foreach ($c in $more) { [void]$set.Add($c) }
    } while ($more.Count -gt 0)
    return @($set | ForEach-Object { $_.Thumbprint } | Select-Object -Unique)
}
$Kind = 'EnrollmentServices'
$parent = 'CN=Enrollment Services,{0}' -f $pks
# The object, found by the name in the finding: its display name or its directory name (AD CS stores a CA name that holds special
# characters in a sanitised form, so the two can differ). Its directory name names the CA's other objects.
$sr = New-Object DirectoryServices.DirectorySearcher(([ADSI](Get-AdsPath $parent)), ('(&(objectClass=pKIEnrollmentService)(|(cn={0})(displayName={0})))' -f (ConvertTo-FilterValue $CAName)))
$sr.SearchScope = 'OneLevel'
$hits = @($sr.FindAll())
if ($hits.Count -gt 1) { Exit-Result 1 ('Result: not fixed - {0} Enterprise CA objects answer to the name {1}: give the CA''s directory name (the name of its object). Nothing was changed.' -f $hits.Count, $CAName) }
# 1. Precheck (read-only).
if ($hits.Count -eq 0) { Exit-Result 0 ('Result: nothing to do - no Enrollment Services object {0}.' -f $CAName) }
$o = $hits[0].GetDirectoryEntry()
$cn = [string]$o.Properties['cn'][0]
$rdn = 'CN=' + (ConvertTo-RdnValue $cn)
$dn = '{0},{1}' -f $rdn, $parent
$caHost = [string]$o.Properties['dNSHostName'].Value
$proof = Get-RetirementProof $caHost
foreach ($l in $proof.Lines) { Write-Output ('Proof: ' + $l) }
if (-not $proof.Proven) { Exit-Result 1 ('Result: not fixed - it is not proven that the host {0} of {1} is gone (see the lines "Proof:" above): a CA whose host only this computer cannot resolve or reach is not retired; uninstall the role on it instead. Nothing was changed.' -f $caHost, $CAName) }
$life = Get-SignOfLife $cn $caHost $o.Properties['cACertificate']
foreach ($l in $life.Lines) { Write-Output ('Sign of life: ' + $l) }
if ($life.Stop) { Exit-Result 1 ('Result: not fixed - the server of {0} is gone, but that does not prove that the CA is: {1}. Nothing was changed.' -f $CAName, $life.Stop) }
Write-Output ('Before: {0} is registered on {1}, which no longer exists (proven above)' -f $CAName, $caHost)
# This object goes last: the removal scripts of the CA's AIA, CDP, KRA and NTAuth entries prove retirement from the host
# name held here, and once it is gone the health check no longer names those entries as leftovers of a retired CA. Refused while any remains.
$left = New-Object System.Collections.ArrayList
foreach ($c in @('AIA', 'KRA')) { if ([ADSI]::Exists((Get-AdsPath ('{0},CN={1},{2}' -f $rdn, $c, $pks)))) { [void]$left.Add(('its {0} object' -f $c)) } }
$cdpSearch = New-Object DirectoryServices.DirectorySearcher(([ADSI](Get-AdsPath ('CN=CDP,' + $pks))), ('(&(objectClass=cRLDistributionPoint)(|(cn={0})(cn={0}\28*\29)))' -f (ConvertTo-FilterValue $cn)))
$cdpLeft = @($cdpSearch.FindAll())
if ($cdpLeft.Count -gt 0) { [void]$left.Add(('{0} CDP object(s)' -f $cdpLeft.Count)) }
$inNtAuth = @(([ADSI](Get-AdsPath ('CN=NTAuthCertificates,' + $pks))).Properties['cACertificate'] | Where-Object { $_ -is [byte[]] -and $_.Length -gt 1 })
$ntThumbs = @($inNtAuth | ForEach-Object { (New-Object System.Security.Cryptography.X509Certificates.X509Certificate2 (, $_)).Thumbprint })
$inNt = @(Get-CaCertificateList $o.Properties['cACertificate'] $inNtAuth | Where-Object { $ntThumbs -contains $_ })
if ($inNt.Count -gt 0) { [void]$left.Add(('{0} certificate(s) in NTAuthCertificates' -f $inNt.Count)) }
if ($left.Count -gt 0) { Exit-Result 1 ('Result: not fixed - {0} still has {1}: remove those first (their removal scripts prove retirement from the host name in this object), then run this script last. Nothing was changed.' -f $CAName, ($left -join ', ')) }
# What the undo gives back, and what no undo can: named here, before anything is changed.
$records = New-Object System.Collections.ArrayList
[void]$records.Add((Get-UndoRecord $o $parent $rdn))
$odd = @($records | ForEach-Object { $_.Odd })
if ($odd.Count -gt 0) { Exit-Result 1 ('Result: not fixed - the undo could not give back {0}: they are of a kind the undo cannot write back. Nothing was changed.' -f ($odd -join ', ')) }
foreach ($r in $records) {
    Write-Output ('Undo restores: {0}: {1} value(s) of {2} attribute(s), and its {3}' -f $r.Dn, [int](@($r.Values | ForEach-Object { @($_.Values).Count }) | Measure-Object -Sum).Sum, @($r.Values).Count, $(if ($r.Sections -match 'Audit') { 'owner, group, access list and audit list' } else { 'owner, group and access list' }))
    foreach ($k in $r.Lost.Keys) { Write-Output ('Undo cannot restore: {0} of {1} ({2})' -f $k, $r.Dn, $r.Lost[$k]) }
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
$safe = $cn -replace '[\\/:*?"<>|]', '_'
$lines = foreach ($n in @($o.Properties.PropertyNames | Sort-Object)) { foreach ($v in @($o.Properties[$n])) { if ($v -is [byte[]]) { '{0}: <{1} bytes>' -f $n, $v.Length } else { '{0}: {1}' -f $n, [string]$v } } }
@('distinguishedName: ' + $dn) + $lines | Out-File (Join-Path $BackupPath ('{0}-{1}.txt' -f $Kind, $safe))
$data = Join-Path $BackupPath ('{0}-{1}-undo.xml' -f $Kind, $safe)
$records | Select-Object Dn, Path, ParentPath, Rdn, Class, Values, Sddl, Masks, Sections | Export-Clixml -LiteralPath $data -Depth 5
$check = @(Import-Clixml -LiteralPath $data)
if ($check.Count -ne $records.Count -or @($check | Where-Object { -not $_.Sddl }).Count -gt 0) { Exit-Result 1 'Result: not fixed - the backup could not be written. Nothing was changed.' }
Write-Output ('Backup: {0} (every value and the security descriptor, in {1})' -f $BackupPath, (Split-Path -Leaf $data))
$undo = "Undo: foreach (`$r in @(Import-Clixml -LiteralPath '{0}')) {{ if ([adsi]::Exists(`$r.Path)) {{ continue }}; `$n = ([adsi]`$r.ParentPath).Create(`$r.Class, `$r.Rdn); foreach (`$a in @(`$r.Values)) {{ foreach (`$v in @(`$a.Values)) {{ [void]`$n.Properties[`$a.Name].Add(`$v) }} }}; `$n.CommitChanges(); `$n.psbase.Options.SecurityMasks = `$r.Masks; `$n.psbase.ObjectSecurity.SetSecurityDescriptorSddlForm(`$r.Sddl, `$r.Sections); `$n.CommitChanges() }}" -f ($data -replace "'", "''")
# 3. Change.
$changed = $true
$o.DeleteTree()
# 4. Verify.
if ([ADSI]::Exists((Get-AdsPath $dn))) { Exit-Result 2 ('Result: stopped partway - the object is still there. The state before the change is in {0}.' -f $BackupPath) }
Write-Output 'After: the object is gone'
Exit-Result 0 'Result: fixed - the Enrollment Services object of the retired CA is removed.'
'@
        },
        @{
            Id             = 'RP-38'
            Title          = 'Remove a leftover AIA object of a retired CA'
            ScriptName     = 'Remove-RetiredCaAiaObject.ps1'
            State          = 'Offerable'
            StateWhy       = ''
            Repairs        = 'ca-host-retired'
            Class          = 'Removal'
            AppliesTo      = @(@{ Category = 'StaleRef'; StatusCode = 'STALE_REFERENCE'; Topic = 'CA_LEFTOVER_AIA' })
            WhyItHappens   = 'Uninstalling a CA removes only its Enrollment Services object; the AIA object stays (on purpose: clients still need the CA certificate for the certificates it issued) until someone removes it.'
            WhyTheFixWorks = 'Once no certificate of the CA can be valid, nothing needs its CA certificate in AD; removing the object ends the leftover.'
            Safety         = 'It acts only when the host that the CA''s Enrollment Services object names is proven gone (the DNS servers of its own domain have no such name and the directory has no computer account for it), and refuses while a CA certificate of the CA has not expired unless you confirm with -NoValidCertificateLeft that no certificate it issued is still valid. It writes every value of the object to files first. It finds the CA by the name in the finding (its display name or its directory name) and escapes the name in every directory path (RFC 4514). Before it changes anything it names what no undo can give back. A CA that was moved to another server is alive although its old server is gone: the script also reads when the CRLs of the CA in the directory were signed, and stops at a sign of life.'
            RightsNeeded   = 'Enterprise Admin (the object is in the Configuration partition).'
            WhereToRun     = 'On a domain-joined management computer, in Windows PowerShell 5.1, as that account. Remove the Enrollment Services object of the CA last: its host name is what the proof of retirement is made for.'
            Parameters     = @(
                @{ Default = ''; Name = 'CAName'; Description = 'The CA''s name (the AIA object''s name), from the finding.'; FillFrom = @{ Field = 'RelatedCA'; Pattern = '^(.+)$' }; Required = $true },
                @{ Default = ''; Name = 'NoValidCertificateLeft'; Description = 'Switch: you confirm that no certificate this CA issued is still valid (needed while its CA certificate has not expired).'; Required = $false },
                @{ Default = ''; Name = 'ServerGoneSince'; Description = 'Optional: the day on which the server of the CA was lost (yyyy-MM-dd). Anything the CA signed after it stops the script.'; Required = $false },
                @{ Default = ''; Name = 'LastCrlConfirmed'; Description = 'Switch: you confirm that the CA was not moved to another server and that its newest CRL is its last one (needed while that CRL is not overdue).'; Required = $false },
                @{ Default = '(Join-Path $env:ProgramData (''MSPKI-HealthCheck\Backups\RP-38-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Name = 'BackupPath'; Description = 'Folder for the export of the object (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).'; Required = $false }
            )
            HowToVerify    = 'The script ends with "Result: fixed" only when the object is gone; a second run says "Result: nothing to do". Then run the health check: the leftover AIA finding is gone.'
            HowToUndo      = 'Run the line the script printed after "Undo:": it re-creates the object from the backup with every value it held and its owner, group and access list (and its audit list when the account that ran the script could read it). No undo can give back what the directory sets itself for a new object: its GUID and its creation and change stamps; the script names them before it changes anything. A tool that remembered the object by its GUID must look it up again.'
            RiskLevel      = 'Low: it refuses while a CA certificate of the CA is valid unless you confirm that no certificate it issued is still valid (before that, clients could fail to build their chains).'
            RestartImpact  = 'None: nothing restarts; clients read the directory again at their next refresh.'
            ProvenOn       = '2026-12-26'
            Proof          = @{ Session = 'FIX-5'; Injected = '2026-12-26'; Detected = '2026-12-26'; Fixed = '2026-12-26'; Verified = '2026-12-26'; Undone = '2026-12-26'; UndoHow = 'test objects of one invented CA only (its Enterprise CA, AIA and KRA objects, two CRL containers as after a move, one NTAuth value): both accounts saw the cause confirmed while its newest CRL was overdue, and no cause while it was current; refused (exit 1, nothing changed) while the newest CRL was current, and when it was signed after the day given for the loss of the server; fixed (exit 0); a second run said nothing to do (exit 0); the printed undo gave everything back (all five containers hash-equal); fixed again (exit 0); in the end the five containers were hash-equal to before'; History = 'FIX-5 of 2026-12-26 (CHECK-5 C5-04, ROADMAP L9-1): looks for a sign of life of the CA itself and stops at one; one directory cycle of all five passed.'; Commit = 'c02c4385f8d65095542feeaa3022e348cde33456'; ProvenHash = 'd4fae322232fb66bd7b63e922fcec00d7a62d2f807c3cc1a0dbcc084d0bebc58'; TextHash = 'd4fae322232fb66bd7b63e922fcec00d7a62d2f807c3cc1a0dbcc084d0bebc58' }
            Script         = @'
<#
Fix: the AIA object of a retired CA (its host no longer exists) is still in Active Directory (fix script RP-38).
Run on a domain-joined management computer in Windows PowerShell 5.1, as an Enterprise Admin (the object is in the Configuration partition).
Example: .\Remove-RetiredCaAiaObject.ps1 -CAName Example-Old-CA

Why the fault happens: uninstalling a CA removes only its Enrollment Services object; the AIA object stays (on purpose: clients still
need it for the certificates the CA issued) until someone removes it.
Why the fix works: once no certificate of the CA can be valid, nothing needs its CA certificate any more; removing the object ends the
leftover and its findings.
Safety: it acts only when the host that the CA's Enrollment Services object names is proven gone (the DNS servers of its own domain
have no such name and the directory has no computer account for it; "this computer cannot resolve or reach it" is never enough), and
refuses while a CA certificate of the CA has not expired unless you confirm with -NoValidCertificateLeft that no certificate it issued
is still valid. It writes every value of the object to files first. Remove the Enrollment Services object last (its host name is the
proof).
What it proves: that the server is gone, and that the directory shows no sign of life of the CA itself. A CA can be moved to another server
with its name and its key, and then it is alive. So the script reads when the CRLs of this CA in the directory were signed, and which CA
certificates it signed. It stops when one was signed after the day you give with -ServerGoneSince, when a current CRL stands under a
server that is not proven gone, and while the newest CRL is not overdue (unless you confirm with -LastCrlConfirmed that the CA was not
moved). It does not see a CRL that is published only on a web server: the health check reads those.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the backup folder the script printed
holds every value, and the printed undo line gives the objects back).
Undo: the script prints the exact command at the end ("Undo: ..."): it re-creates the object from the backup with every value and its
owner, group and access list (and its audit list when this account could read it). Before it changes anything, the script names what no
undo can give back (the GUID and the creation and change stamps that the directory sets itself).
#>
[CmdletBinding()]
param(
    # The CA's name (the object's name), from the finding.
    [Parameter(Mandatory = $true)][string]$CAName,
    # Switch: you confirm that no certificate this CA issued is still valid (needed while its CA certificate has not expired).
    [switch]$NoValidCertificateLeft,
    # Optional: the day on which the server of the CA was lost (yyyy-MM-dd). Anything the CA signed after it stops the script.
    [Nullable[datetime]]$ServerGoneSince,
    # Switch: you confirm that the CA was not moved to another server and that its newest CRL is its last one (needed while that CRL is
    # not overdue).
    [switch]$LastCrlConfirmed,
    # Folder for the export of the object (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-38-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))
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
# Proof of retirement: the same two facts the health check reads, never "this computer cannot resolve or reach
# it". 1. The DNS servers of the host's own domain (its domain controllers, at most three), asked directly, each one that answers says
# the name does not exist (DNS error 9003, the same in every display language), and at least one answers. 2. The global catalog holds
# no computer account with that DNS host name or HOST/ name, and the same search finds a domain controller's own account (an account
# that cannot see computer accounts proves nothing by finding none).
function Get-RetirementProof([string]$HostName) {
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
    $gc = [ADSI]('GC://' + $forest.Name)
    $s = New-Object DirectoryServices.DirectorySearcher($gc, ('(&(objectCategory=computer)(|(dNSHostName={0})(servicePrincipalName=HOST/{0})))' -f $h))
    $acc = @($s.FindAll())
    $s2 = New-Object DirectoryServices.DirectorySearcher($gc, ('(&(objectCategory=computer)(dNSHostName={0}))' -f $dcs[0].ToLowerInvariant()))
    $seen = @($s2.FindAll()).Count
    [void]$lines.Add(('Global catalog: {0} computer account(s) named {1}; the domain controller''s own account {2}' -f $acc.Count, $h, $(if ($seen -gt 0) { 'found (the search sees computer accounts)' } else { 'NOT found (the search proves nothing)' })))
    $proven = ($nx -ge 1 -and $exists -eq 0 -and $acc.Count -eq 0 -and $seen -gt 0)
    return [pscustomobject]@{ Proven = $proven; Lines = @($lines) }
}
# A sign of life of the CA itself. The proof above is about the server only: a CA can move to another server with its name and its key,
# and then it is alive. Read here, from the directory: every CRL kept for this CA name, under every host container, and every CA
# certificate that names this CA as its issuer. A CRL counts by its name alone, without a check of its signature: a wrong one can only
# stop this script. A CRL that is published only on a web server is not seen here; the health check reads those addresses.
function Read-DerItem([byte[]]$B, [int]$At) {
    $len = [int]$B[$At + 1]; $s = $At + 2
    if ($len -ge 128) { $n = $len - 128; $len = 0; for ($i = 0; $i -lt $n; $i++) { $len = $len * 256 + $B[$s + $i] }; $s += $n }
    return [pscustomobject]@{ Tag = [int]$B[$At]; Start = $s; End = $s + $len }
}
function ConvertFrom-DerTime([byte[]]$B, $Item) {
    $t = [Text.Encoding]::ASCII.GetString($B, $Item.Start, $Item.End - $Item.Start)
    if ($Item.Tag -eq 0x17) { $t = $(if ([int]$t.Substring(0, 2) -lt 50) { '20' } else { '19' }) + $t }
    return [datetime]::ParseExact($t.Substring(0, 14), 'yyyyMMddHHmmss', [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]'AssumeUniversal, AdjustToUniversal')
}
# When a CRL was signed, and when the next one is due (its "next CRL publish" time, else the end of its validity).
function Get-CrlDate([byte[]]$Crl) {
    $tbs = Read-DerItem $Crl (Read-DerItem $Crl 0).Start
    $p = $tbs.Start; $times = @()
    while ($p -lt $tbs.End) { $x = Read-DerItem $Crl $p; if ($x.Tag -eq 0x17 -or $x.Tag -eq 0x18) { $times += (ConvertFrom-DerTime $Crl $x) } elseif ($times.Count -gt 0) { break }; $p = $x.End }
    if ($times.Count -eq 0) { return $null }
    $due = $(if ($times.Count -gt 1) { $times[1] } else { [datetime]::MaxValue })
    $from = [math]::Max(0, $Crl.Length - 8192)
    $i = [BitConverter]::ToString($Crl, $from).IndexOf('06-09-2B-06-01-04-01-82-37-15-04-04-')
    if ($i -ge 0) { $o = Read-DerItem $Crl ($from + $i / 3 + 11); $due = ConvertFrom-DerTime $Crl (Read-DerItem $Crl $o.Start) }
    return [pscustomobject]@{ Signed = $times[0]; Due = $due }
}
# The proof of Get-RetirementProof for a server of which only the short name is known (a CRL container is named that way): in every
# domain of the forest.
function Get-ShortNameProof([string]$ShortName) {
    $lines = New-Object System.Collections.ArrayList; $all = $true
    foreach ($dm in @([DirectoryServices.ActiveDirectory.Forest]::GetCurrentForest().Domains)) {
        $pf = Get-RetirementProof ('{0}.{1}' -f $ShortName, $dm.Name)
        foreach ($l in $pf.Lines) { [void]$lines.Add($l) }
        if (-not $pf.Proven) { $all = $false }
    }
    # A container name is cut after 15 characters: then a longer name that begins with it would be the same server.
    if ($ShortName.Length -ge 15) {
        $sl = New-Object DirectoryServices.DirectorySearcher(([ADSI]('GC://' + [DirectoryServices.ActiveDirectory.Forest]::GetCurrentForest().Name)), ('(&(objectCategory=computer)(dNSHostName={0}*))' -f ($ShortName -replace '[^A-Za-z0-9-]', '')))
        if (@($sl.FindAll()).Count -gt 0) { $all = $false; [void]$lines.Add(('Global catalog: a computer account begins with {0}' -f $ShortName)) }
    }
    return [pscustomobject]@{ Proven = $all; Lines = @($lines) }
}
# Returns { Stop (the reason to stop, or empty); Lines (what was read) }.
function Get-SignOfLife([string]$CaCn, [string]$CaHost, $CaCertificates) {
    $lines = New-Object System.Collections.ArrayList; $stop = { param($why) return [pscustomobject]@{ Stop = $why; Lines = @($lines) } }
    $now = [datetime]::UtcNow; $bad = ''; $q = $CaCn -replace '\\', '\5c' -replace '\*', '\2a' -replace '\(', '\28' -replace '\)', '\29'
    $sr = New-Object DirectoryServices.DirectorySearcher(([ADSI]('LDAP://CN=CDP,' + $pks)), ('(&(objectClass=cRLDistributionPoint)(|(cn={0})(cn={0}\28*\29)))' -f $q))
    foreach ($n in 'distinguishedName', 'certificateRevocationList', 'deltaRevocationList') { [void]$sr.PropertiesToLoad.Add($n) }
    $seen = @(foreach ($x in @($sr.FindAll())) {
        $box = ([string]$x.Properties['distinguishedname'][0] -split '(?<!\\),')[1] -replace '^CN=', ''
        foreach ($a in 'certificaterevocationlist', 'deltarevocationlist') {
            foreach ($v in @($x.Properties[$a] | Where-Object { $_ -is [byte[]] -and $_.Length -gt 100 })) {
                try { $k = Get-CrlDate $v; if ($null -eq $k) { $bad = ('a CRL of {0} under {1} holds no date, so nothing shows whether the CA still works' -f $CaCn, $box); continue }; [pscustomobject]@{ What = ('the CRL under {0}' -f $box); Box = $box; Signed = $k.Signed; Due = $k.Due } }
                catch { $bad = ('a CRL of {0} under {1} could not be read ({2}), so nothing shows whether the CA still works' -f $CaCn, $box, $_.Exception.Message) }
            }
        }
    })
    if ($bad) { return (& $stop $bad) }
    $subjects = @($CaCertificates | Where-Object { $_ -is [byte[]] -and $_.Length -gt 1 } | ForEach-Object { (New-Object System.Security.Cryptography.X509Certificates.X509Certificate2 (, [byte[]]$_)).Subject } | Select-Object -Unique)
    foreach ($o in @(([ADSI]('LDAP://CN=AIA,{0}' -f $pks)).Children)) {
        foreach ($v in @($o.Properties['cACertificate'] | Where-Object { $_ -is [byte[]] -and $_.Length -gt 1 })) {
            $c = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2 (, [byte[]]$v)
            if ($subjects -ccontains $c.Issuer -and $c.Issuer -cne $c.Subject) { $seen += [pscustomobject]@{ What = ('the certificate of {0}' -f $c.Subject); Box = ''; Signed = $c.NotBefore.ToUniversalTime(); Due = [datetime]::MinValue } }
        }
    }
    if ($seen.Count -eq 0) { [void]$lines.Add(('the directory holds no CRL of {0} and no certificate that it signed' -f $CaCn)); return (& $stop '') }
    foreach ($s in $seen) { [void]$lines.Add(('{0} was signed on {1:yyyy-MM-dd HH:mm} UTC{2}' -f $s.What, $s.Signed, $(if ($s.Due -gt [datetime]::MinValue) { '; the next one is due on {0:yyyy-MM-dd HH:mm} UTC' -f $s.Due } else { '' }))) }
    if ($null -ne $ServerGoneSince) {
        $late = @($seen | Where-Object { $_.Signed -gt ([datetime]$ServerGoneSince).ToUniversalTime() } | Sort-Object Signed -Descending)
        if ($late.Count -gt 0) { return (& $stop ('{0} was signed on {1:yyyy-MM-dd HH:mm} UTC, after the day you gave for the loss of its server: the CA works on another server' -f $late[0].What, $late[0].Signed)) }
    }
    $current = @($seen | Where-Object { $_.Due -gt $now.AddDays(-1) } | Sort-Object Signed -Descending)
    foreach ($s in @($current | Where-Object { $_.Box -and $_.Box -ine ($CaHost -split '\.')[0] })) {
        if (-not (Get-ShortNameProof $s.Box).Proven) { return (& $stop ('the CA publishes its CRL under {0} (signed on {1:yyyy-MM-dd HH:mm} UTC), and that server is not proven gone: the CA was moved there' -f $s.Box, $s.Signed)) }
    }
    if ($current.Count -gt 0 -and -not $LastCrlConfirmed) { return (& $stop ('{0} was signed on {1:yyyy-MM-dd HH:mm} UTC and the next one is only due on {2:yyyy-MM-dd HH:mm} UTC, so nothing shows yet that the CA stopped. Wait until that day has passed: a new CRL then means that the CA works on another server. Or run again with -LastCrlConfirmed when you know that the CA was not moved' -f $current[0].What, $current[0].Signed, $current[0].Due)) }
    return (& $stop '')
}
# CA names in directory paths (RFC 4514): a name is escaped before it goes into a path, so a CA whose name holds a
# comma, a plus sign or another special character is found under its own name, never under another one.
function ConvertTo-RdnValue([string]$Value) {
    $sb = New-Object System.Text.StringBuilder
    for ($i = 0; $i -lt $Value.Length; $i++) {
        $ch = $Value[$i]
        if ('\,+"<>;='.IndexOf($ch) -ge 0 -or ($i -eq 0 -and ($ch -eq '#' -or $ch -eq ' ')) -or ($i -eq $Value.Length - 1 -and $ch -eq ' ')) { [void]$sb.Append('\') }
        [void]$sb.Append($ch)
    }
    return $sb.ToString()
}
# A value inside a directory search filter (RFC 4515).
function ConvertTo-FilterValue([string]$Value) {
    $sb = New-Object System.Text.StringBuilder
    foreach ($ch in $Value.ToCharArray()) { if ('\*()'.IndexOf($ch) -ge 0 -or $ch -eq [char]0) { [void]$sb.AppendFormat('\{0:x2}', [int]$ch) } else { [void]$sb.Append($ch) } }
    return $sb.ToString()
}
# A distinguished name as an ADSI path (ADSI also needs a slash escaped).
function Get-AdsPath([string]$Dn) { return 'LDAP://' + $Dn.Replace('/', '\/') }
# Everything the undo needs to give an object back: its place, class and name, every value it holds, and its
# security descriptor (owner, group and access list, and the audit list when this account can read it). What no undo can give back is
# named, with the reason, before anything is changed.
$DirectorySet = [ordered]@{
    objectGUID            = 'the directory gives every new object a new GUID'
    whenCreated           = 'the directory stamps the time an object is created'
    whenChanged           = 'the directory stamps the time an object is changed'
    uSNCreated            = 'the directory numbers every creation itself'
    uSNChanged            = 'the directory numbers every change itself'
    dSCorePropagationData = 'the directory stamps it when it propagates permissions'
}
# Given back by re-creating the object with the same class and name in the same place (instanceType: the directory sets the same value).
$SameByItself = @('distinguishedName', 'name', 'cn', 'objectClass', 'instanceType', 'nTSecurityDescriptor')
function Get-UndoRecord($Entry, [string]$ParentDn, [string]$Rdn) {
    $values = New-Object System.Collections.ArrayList; $lost = [ordered]@{}; $odd = New-Object System.Collections.ArrayList
    foreach ($n in @($Entry.Properties.PropertyNames | Sort-Object)) {
        if ($SameByItself -contains $n) { continue }
        if ($DirectorySet.Contains($n)) { $lost[$n] = $DirectorySet[$n]; continue }
        $vals = @($Entry.Properties[$n])
        if (@($vals | Where-Object { $_ -is [byte[]] -or $_ -is [string] -or $_ -is [int] -or $_ -is [bool] }).Count -ne $vals.Count) { [void]$odd.Add($n); continue }
        [void]$values.Add([pscustomobject]@{ Name = $n; Values = @($vals) })
    }
    $masks = 'Owner, Group, Dacl, Sacl'; $sections = 'Owner, Group, Access, Audit'; $sddl = ''
    try { $sd = New-Object DirectoryServices.DirectoryEntry($Entry.psbase.Path); $sd.psbase.Options.SecurityMasks = $masks; $sd.psbase.RefreshCache(); $sddl = $sd.psbase.ObjectSecurity.GetSecurityDescriptorSddlForm('All') } catch { $sddl = '' }
    if (-not $sddl) {
        $masks = 'Owner, Group, Dacl'; $sections = 'Owner, Group, Access'
        try { $sd = New-Object DirectoryServices.DirectoryEntry($Entry.psbase.Path); $sd.psbase.Options.SecurityMasks = $masks; $sd.psbase.RefreshCache(); $sddl = $sd.psbase.ObjectSecurity.GetSecurityDescriptorSddlForm('Owner, Group, Access') } catch { $sddl = '' }
        if (-not $sddl) { Exit-Result 1 ('Result: not fixed - the security descriptor of {0},{1} could not be read, so the undo could not give it back. Nothing was changed.' -f $Rdn, $ParentDn) }
        $lost['audit list (SACL)'] = 'this account could not read it (that needs the right to manage auditing and the security log)'
    }
    $dn = '{0},{1}' -f $Rdn, $ParentDn
    return [pscustomobject]@{ Dn = $dn; Path = (Get-AdsPath $dn); ParentPath = (Get-AdsPath $ParentDn); Rdn = $Rdn.Replace('/', '\/'); Class = [string]@($Entry.Properties['objectClass'])[-1]
        Values = @($values); Sddl = $sddl; Masks = $masks; Sections = $sections; Lost = $lost; Odd = @($odd) }
}
$Kind = 'AIA'
$parent = 'CN=AIA,{0}' -f $pks
# The CA's Enterprise CA object, found by the name in the finding: its display name or its directory name (AD CS stores a CA name that
# holds special characters in a sanitised form, so the two can differ). Its directory name names the CA's other objects.
$sr = New-Object DirectoryServices.DirectorySearcher(([ADSI](Get-AdsPath ('CN=Enrollment Services,' + $pks))), ('(&(objectClass=pKIEnrollmentService)(|(cn={0})(displayName={0})))' -f (ConvertTo-FilterValue $CAName)))
$sr.SearchScope = 'OneLevel'
$hits = @($sr.FindAll())
if ($hits.Count -gt 1) { Exit-Result 1 ('Result: not fixed - {0} Enterprise CA objects answer to the name {1}: give the CA''s directory name (the name of its object). Nothing was changed.' -f $hits.Count, $CAName) }
$cn = $(if ($hits.Count -eq 1) { [string]$hits[0].Properties['cn'][0] } else { $CAName })
$rdn = 'CN=' + (ConvertTo-RdnValue $cn)
$dn = '{0},{1}' -f $rdn, $parent
# 1. Precheck (read-only).
if (-not [ADSI]::Exists((Get-AdsPath $dn))) { Exit-Result 0 ('Result: nothing to do - no AIA object {0}.' -f $dn) }
$o = [ADSI](Get-AdsPath $dn)
if ($hits.Count -eq 0) { Exit-Result 1 ('Result: not fixed - {0} has no Enrollment Services object, so this script cannot prove that its host is gone (it reads the host name there). Remove the Enrollment Services object last. Nothing was changed.' -f $CAName) }
$eo = $hits[0].GetDirectoryEntry(); $caHost = [string]$eo.Properties['dNSHostName'].Value; $esCerts = @($eo.Properties['cACertificate'])
$proof = Get-RetirementProof $caHost
foreach ($l in $proof.Lines) { Write-Output ('Proof: ' + $l) }
if (-not $proof.Proven) { Exit-Result 1 ('Result: not fixed - it is not proven that the host {0} of {1} is gone (see the lines "Proof:" above): a CA whose host only this computer cannot resolve or reach is not retired. Nothing was changed.' -f $caHost, $CAName) }
$life = Get-SignOfLife $cn $caHost $esCerts
foreach ($l in $life.Lines) { Write-Output ('Sign of life: ' + $l) }
if ($life.Stop) { Exit-Result 1 ('Result: not fixed - the server of {0} is gone, but that does not prove that the CA is: {1}. Nothing was changed.' -f $CAName, $life.Stop) }
Write-Output ('Before: {0} is registered on {1}, which no longer exists (proven above)' -f $CAName, $caHost)
$aiaPath = Get-AdsPath ('{0},CN=AIA,{1}' -f $rdn, $pks); if ([ADSI]::Exists($aiaPath)) { $aia = @(([ADSI]$aiaPath).Properties['cACertificate']) } else { $aia = @() }
$live = @(@($aia) + @($esCerts) | Where-Object { $_ -is [byte[]] -and $_.Length -gt 1 } | ForEach-Object { New-Object System.Security.Cryptography.X509Certificates.X509Certificate2 (,[byte[]]$_) } | Where-Object { $_.NotAfter -gt (Get-Date) } | Sort-Object NotAfter -Descending)
if ($live.Count -gt 0 -and -not $NoValidCertificateLeft) { Exit-Result 1 ('Result: not fixed - a CA certificate of {0} is valid until {1:yyyy-MM-dd}, so certificates it issued may still be valid and need this entry. Run again with -NoValidCertificateLeft only when you know that no certificate it issued is still valid. Nothing was changed.' -f $CAName, $live[0].NotAfter) }
# What the undo gives back, and what no undo can: named here, before anything is changed.
$records = New-Object System.Collections.ArrayList
[void]$records.Add((Get-UndoRecord $o $parent $rdn))
$odd = @($records | ForEach-Object { $_.Odd })
if ($odd.Count -gt 0) { Exit-Result 1 ('Result: not fixed - the undo could not give back {0}: they are of a kind the undo cannot write back. Nothing was changed.' -f ($odd -join ', ')) }
foreach ($r in $records) {
    Write-Output ('Undo restores: {0}: {1} value(s) of {2} attribute(s), and its {3}' -f $r.Dn, [int](@($r.Values | ForEach-Object { @($_.Values).Count }) | Measure-Object -Sum).Sum, @($r.Values).Count, $(if ($r.Sections -match 'Audit') { 'owner, group, access list and audit list' } else { 'owner, group and access list' }))
    foreach ($k in $r.Lost.Keys) { Write-Output ('Undo cannot restore: {0} of {1} ({2})' -f $k, $r.Dn, $r.Lost[$k]) }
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
$safe = $cn -replace '[\\/:*?"<>|]', '_'
$lines = foreach ($n in @($o.Properties.PropertyNames | Sort-Object)) { foreach ($v in @($o.Properties[$n])) { if ($v -is [byte[]]) { '{0}: <{1} bytes>' -f $n, $v.Length } else { '{0}: {1}' -f $n, [string]$v } } }
@('distinguishedName: ' + $dn) + $lines | Out-File (Join-Path $BackupPath ('{0}-{1}.txt' -f $Kind, $safe))
$data = Join-Path $BackupPath ('{0}-{1}-undo.xml' -f $Kind, $safe)
$records | Select-Object Dn, Path, ParentPath, Rdn, Class, Values, Sddl, Masks, Sections | Export-Clixml -LiteralPath $data -Depth 5
$check = @(Import-Clixml -LiteralPath $data)
if ($check.Count -ne $records.Count -or @($check | Where-Object { -not $_.Sddl }).Count -gt 0) { Exit-Result 1 'Result: not fixed - the backup could not be written. Nothing was changed.' }
Write-Output ('Backup: {0} (every value and the security descriptor, in {1})' -f $BackupPath, (Split-Path -Leaf $data))
$undo = "Undo: foreach (`$r in @(Import-Clixml -LiteralPath '{0}')) {{ if ([adsi]::Exists(`$r.Path)) {{ continue }}; `$n = ([adsi]`$r.ParentPath).Create(`$r.Class, `$r.Rdn); foreach (`$a in @(`$r.Values)) {{ foreach (`$v in @(`$a.Values)) {{ [void]`$n.Properties[`$a.Name].Add(`$v) }} }}; `$n.CommitChanges(); `$n.psbase.Options.SecurityMasks = `$r.Masks; `$n.psbase.ObjectSecurity.SetSecurityDescriptorSddlForm(`$r.Sddl, `$r.Sections); `$n.CommitChanges() }}" -f ($data -replace "'", "''")
# 3. Change.
$changed = $true
$o.DeleteTree()
# 4. Verify.
if ([ADSI]::Exists((Get-AdsPath $dn))) { Exit-Result 2 ('Result: stopped partway - the object is still there. The state before the change is in {0}.' -f $BackupPath) }
Write-Output 'After: the object is gone'
Exit-Result 0 'Result: fixed - the AIA object of the retired CA is removed.'
'@
        },
        @{
            Id             = 'RP-39'
            Title          = 'Remove a leftover CDP object of a retired CA'
            ScriptName     = 'Remove-RetiredCaCdpObject.ps1'
            State          = 'Offerable'
            StateWhy       = ''
            Repairs        = 'ca-host-retired'
            Class          = 'Removal'
            AppliesTo      = @(@{ Category = 'StaleRef'; StatusCode = 'STALE_REFERENCE'; Topic = 'CA_LEFTOVER_CDP' })
            WhyItHappens   = 'Uninstalling a CA leaves its CDP objects (on purpose: clients still check revocation of the certificates it issued) until someone removes them.'
            WhyTheFixWorks = 'Once no certificate of the CA can be valid, nobody reads its CRLs; removing every CDP object of the CA in that host container (and the container when it is empty) ends the leftover.'
            Safety         = 'It acts only when the host that the CA''s Enrollment Services object names is proven gone (the DNS servers of its own domain have no such name and the directory has no computer account for it) and the CDP container is that host''s, or that of an earlier server of the CA that is proven gone in the same way, and refuses while a CA certificate of the CA has not expired unless you confirm with -NoValidCertificateLeft. It takes every CDP object of the CA in that container: the one named after the CA and those of earlier CA keys ("CA(1)", "CA(2)" ...), and nothing whose name only starts with the CA''s name; objects of the CA under another host container are named and left alone. It writes every value of each (base and delta CRL) to files first and removes the host container only when it is empty. It finds the CA by the name in the finding (its display name or its directory name) and escapes the name in every directory path (RFC 4514). Before it changes anything it names what no undo can give back. A CA that was moved to another server is alive although its old server is gone: the script also reads when the CRLs of the CA in the directory were signed, and stops at a sign of life.'
            RightsNeeded   = 'Enterprise Admin (the object is in the Configuration partition).'
            WhereToRun     = 'On a domain-joined management computer, in Windows PowerShell 5.1, as that account. Remove the Enrollment Services object of the CA last: its host name is what the proof of retirement is made for.'
            Parameters     = @(
                @{ Default = ''; Name = 'CAName'; Description = 'The CA''s name (the name of its CDP objects, without the key index), from the finding.'; FillFrom = @{ Field = 'RelatedCA'; Pattern = '^(.+)$' }; Required = $true },
                @{ Default = ''; Name = 'HostName'; Description = 'The CDP host container the objects are in (the CA host''s short name), from the finding.'; FillFrom = @{ Field = 'Target'; Pattern = '^CN=(?:\\.|[^,\\])+,CN=((?:\\.|[^,\\])+),CN=CDP,' }; Required = $true },
                @{ Default = ''; Name = 'NoValidCertificateLeft'; Description = 'Switch: you confirm that no certificate this CA issued is still valid (needed while its CA certificate has not expired).'; Required = $false },
                @{ Default = ''; Name = 'ServerGoneSince'; Description = 'Optional: the day on which the server of the CA was lost (yyyy-MM-dd). Anything the CA signed after it stops the script.'; Required = $false },
                @{ Default = ''; Name = 'LastCrlConfirmed'; Description = 'Switch: you confirm that the CA was not moved to another server and that its newest CRL is its last one (needed while that CRL is not overdue).'; Required = $false },
                @{ Default = '(Join-Path $env:ProgramData (''MSPKI-HealthCheck\Backups\RP-39-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Name = 'BackupPath'; Description = 'Folder for the export of the object (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).'; Required = $false }
            )
            HowToVerify    = 'The script ends with "Result: fixed" only when every CDP object of the CA in that container is gone; a second run says "Result: nothing to do". Then run the health check: the leftover CDP findings and the CRL findings of those objects are gone.'
            HowToUndo      = 'Run the line the script printed after "Undo:": it re-creates the host container (when the script removed it) and every CDP object it removed from the backup, each with every value it held and its owner, group and access list (and its audit list when the account that ran the script could read it). No undo can give back what the directory sets itself for a new object: its GUID and its creation and change stamps; the script names them before it changes anything. A tool that remembered the object by its GUID must look it up again.'
            RiskLevel      = 'Low: it refuses while a CA certificate of the CA is valid unless you confirm that no certificate it issued is still valid (before that, revocation checks through LDAP could fail).'
            RestartImpact  = 'None: nothing restarts; clients read the directory again at their next refresh.'
            ProvenOn       = '2026-12-26'
            Proof          = @{ Session = 'FIX-5'; Injected = '2026-12-26'; Detected = '2026-12-26'; Fixed = '2026-12-26'; Verified = '2026-12-26'; Undone = '2026-12-26'; UndoHow = 'test objects of one invented CA only (its Enterprise CA, AIA and KRA objects, two CRL containers as after a move, one NTAuth value): both accounts saw the cause confirmed while its newest CRL was overdue, and no cause while it was current; refused (exit 1, nothing changed) while the newest CRL was current, and while a current CRL stood under a server that exists; the container of the earlier server of a moved CA was taken as well; fixed (exit 0); a second run said nothing to do (exit 0); the printed undo gave everything back (all five containers hash-equal); fixed again (exit 0); in the end the five containers were hash-equal to before'; History = 'FIX-5 of 2026-12-26 (CHECK-5 C5-04, ROADMAP L9-1): looks for a sign of life of the CA itself and stops at one; one directory cycle of all five passed.'; Commit = 'c02c4385f8d65095542feeaa3022e348cde33456'; ProvenHash = 'f77efea0f4cb0f6d873d21d6f4818b6a2761c3dfce1dac5c57631c8b3b8f0d70'; TextHash = 'f77efea0f4cb0f6d873d21d6f4818b6a2761c3dfce1dac5c57631c8b3b8f0d70' }
            Script         = @'
<#
Fix: the CDP object of a retired CA (its host no longer exists) is still in Active Directory; nobody publishes a new CRL there
(fix script RP-39).
Run on a domain-joined management computer in Windows PowerShell 5.1, as an Enterprise Admin (the object is in the Configuration partition).
Example: .\Remove-RetiredCaCdpObject.ps1 -CAName Example-Old-CA -HostName OLD-CA01

Why the fault happens: uninstalling a CA leaves its CDP objects (on purpose: clients still check revocation of the certificates it issued)
until someone removes them.
Why the fix works: once no certificate of the CA can be valid, nobody reads its CRLs; removing every CDP object of the CA in that host
container (and the container when it is empty) ends the leftover.
Safety: it acts only when the host that the CA's Enrollment Services object names is proven gone (the DNS servers of its own domain
have no such name and the directory has no computer account for it; "this computer cannot resolve or reach it" is never enough) and
the CDP container is that host's, or that of an earlier server of the CA that is proven gone in the same way; it refuses while a CA certificate of the CA has not expired unless you confirm with
-NoValidCertificateLeft that no certificate it issued is still valid. It takes every CDP object of the CA in that container: the one
named after the CA and those of earlier CA keys ("CA(1)", "CA(2)" ...); objects of the CA under another host container are named and
left alone. It writes every value of each object (base and delta CRL) to files first and removes the host container only when it is
empty. Remove the Enrollment Services object last (its host name is the proof).
What it proves: that the server is gone, and that the directory shows no sign of life of the CA itself. A CA can be moved to another server
with its name and its key, and then it is alive. So the script reads when the CRLs of this CA in the directory were signed, and which CA
certificates it signed. It stops when one was signed after the day you give with -ServerGoneSince, when a current CRL stands under a
server that is not proven gone, and while the newest CRL is not overdue (unless you confirm with -LastCrlConfirmed that the CA was not
moved). It does not see a CRL that is published only on a web server: the health check reads those.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the backup folder the script printed
holds every value, and the printed undo line gives the objects back).
Undo: the script prints the exact command at the end ("Undo: ..."): it re-creates the container when it was removed and every object
from the backup, each with every value and its owner, group and access list (and its audit list when this account could read it).
Before it changes anything, the script names what no undo can give back (the GUID and the creation and change stamps that the directory
sets itself).
#>
[CmdletBinding()]
param(
    # The CA's name (the name of its CDP objects, without the key index), from the finding.
    [Parameter(Mandatory = $true)][string]$CAName,
    # The CDP host container the objects are in (the CA host's short name), from the finding.
    [Parameter(Mandatory = $true)][string]$HostName,
    # Switch: you confirm that no certificate this CA issued is still valid (needed while its CA certificate has not expired).
    [switch]$NoValidCertificateLeft,
    # Optional: the day on which the server of the CA was lost (yyyy-MM-dd). Anything the CA signed after it stops the script.
    [Nullable[datetime]]$ServerGoneSince,
    # Switch: you confirm that the CA was not moved to another server and that its newest CRL is its last one (needed while that CRL is
    # not overdue).
    [switch]$LastCrlConfirmed,
    # Folder for the export of the object (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-39-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))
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
# Proof of retirement: the same two facts the health check reads, never "this computer cannot resolve or reach
# it". 1. The DNS servers of the host's own domain (its domain controllers, at most three), asked directly, each one that answers says
# the name does not exist (DNS error 9003, the same in every display language), and at least one answers. 2. The global catalog holds
# no computer account with that DNS host name or HOST/ name, and the same search finds a domain controller's own account (an account
# that cannot see computer accounts proves nothing by finding none).
function Get-RetirementProof([string]$HostName) {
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
    $gc = [ADSI]('GC://' + $forest.Name)
    $s = New-Object DirectoryServices.DirectorySearcher($gc, ('(&(objectCategory=computer)(|(dNSHostName={0})(servicePrincipalName=HOST/{0})))' -f $h))
    $acc = @($s.FindAll())
    $s2 = New-Object DirectoryServices.DirectorySearcher($gc, ('(&(objectCategory=computer)(dNSHostName={0}))' -f $dcs[0].ToLowerInvariant()))
    $seen = @($s2.FindAll()).Count
    [void]$lines.Add(('Global catalog: {0} computer account(s) named {1}; the domain controller''s own account {2}' -f $acc.Count, $h, $(if ($seen -gt 0) { 'found (the search sees computer accounts)' } else { 'NOT found (the search proves nothing)' })))
    $proven = ($nx -ge 1 -and $exists -eq 0 -and $acc.Count -eq 0 -and $seen -gt 0)
    return [pscustomobject]@{ Proven = $proven; Lines = @($lines) }
}
# A sign of life of the CA itself. The proof above is about the server only: a CA can move to another server with its name and its key,
# and then it is alive. Read here, from the directory: every CRL kept for this CA name, under every host container, and every CA
# certificate that names this CA as its issuer. A CRL counts by its name alone, without a check of its signature: a wrong one can only
# stop this script. A CRL that is published only on a web server is not seen here; the health check reads those addresses.
function Read-DerItem([byte[]]$B, [int]$At) {
    $len = [int]$B[$At + 1]; $s = $At + 2
    if ($len -ge 128) { $n = $len - 128; $len = 0; for ($i = 0; $i -lt $n; $i++) { $len = $len * 256 + $B[$s + $i] }; $s += $n }
    return [pscustomobject]@{ Tag = [int]$B[$At]; Start = $s; End = $s + $len }
}
function ConvertFrom-DerTime([byte[]]$B, $Item) {
    $t = [Text.Encoding]::ASCII.GetString($B, $Item.Start, $Item.End - $Item.Start)
    if ($Item.Tag -eq 0x17) { $t = $(if ([int]$t.Substring(0, 2) -lt 50) { '20' } else { '19' }) + $t }
    return [datetime]::ParseExact($t.Substring(0, 14), 'yyyyMMddHHmmss', [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]'AssumeUniversal, AdjustToUniversal')
}
# When a CRL was signed, and when the next one is due (its "next CRL publish" time, else the end of its validity).
function Get-CrlDate([byte[]]$Crl) {
    $tbs = Read-DerItem $Crl (Read-DerItem $Crl 0).Start
    $p = $tbs.Start; $times = @()
    while ($p -lt $tbs.End) { $x = Read-DerItem $Crl $p; if ($x.Tag -eq 0x17 -or $x.Tag -eq 0x18) { $times += (ConvertFrom-DerTime $Crl $x) } elseif ($times.Count -gt 0) { break }; $p = $x.End }
    if ($times.Count -eq 0) { return $null }
    $due = $(if ($times.Count -gt 1) { $times[1] } else { [datetime]::MaxValue })
    $from = [math]::Max(0, $Crl.Length - 8192)
    $i = [BitConverter]::ToString($Crl, $from).IndexOf('06-09-2B-06-01-04-01-82-37-15-04-04-')
    if ($i -ge 0) { $o = Read-DerItem $Crl ($from + $i / 3 + 11); $due = ConvertFrom-DerTime $Crl (Read-DerItem $Crl $o.Start) }
    return [pscustomobject]@{ Signed = $times[0]; Due = $due }
}
# The proof of Get-RetirementProof for a server of which only the short name is known (a CRL container is named that way): in every
# domain of the forest.
function Get-ShortNameProof([string]$ShortName) {
    $lines = New-Object System.Collections.ArrayList; $all = $true
    foreach ($dm in @([DirectoryServices.ActiveDirectory.Forest]::GetCurrentForest().Domains)) {
        $pf = Get-RetirementProof ('{0}.{1}' -f $ShortName, $dm.Name)
        foreach ($l in $pf.Lines) { [void]$lines.Add($l) }
        if (-not $pf.Proven) { $all = $false }
    }
    # A container name is cut after 15 characters: then a longer name that begins with it would be the same server.
    if ($ShortName.Length -ge 15) {
        $sl = New-Object DirectoryServices.DirectorySearcher(([ADSI]('GC://' + [DirectoryServices.ActiveDirectory.Forest]::GetCurrentForest().Name)), ('(&(objectCategory=computer)(dNSHostName={0}*))' -f ($ShortName -replace '[^A-Za-z0-9-]', '')))
        if (@($sl.FindAll()).Count -gt 0) { $all = $false; [void]$lines.Add(('Global catalog: a computer account begins with {0}' -f $ShortName)) }
    }
    return [pscustomobject]@{ Proven = $all; Lines = @($lines) }
}
# Returns { Stop (the reason to stop, or empty); Lines (what was read) }.
function Get-SignOfLife([string]$CaCn, [string]$CaHost, $CaCertificates) {
    $lines = New-Object System.Collections.ArrayList; $stop = { param($why) return [pscustomobject]@{ Stop = $why; Lines = @($lines) } }
    $now = [datetime]::UtcNow; $bad = ''; $q = $CaCn -replace '\\', '\5c' -replace '\*', '\2a' -replace '\(', '\28' -replace '\)', '\29'
    $sr = New-Object DirectoryServices.DirectorySearcher(([ADSI]('LDAP://CN=CDP,' + $pks)), ('(&(objectClass=cRLDistributionPoint)(|(cn={0})(cn={0}\28*\29)))' -f $q))
    foreach ($n in 'distinguishedName', 'certificateRevocationList', 'deltaRevocationList') { [void]$sr.PropertiesToLoad.Add($n) }
    $seen = @(foreach ($x in @($sr.FindAll())) {
        $box = ([string]$x.Properties['distinguishedname'][0] -split '(?<!\\),')[1] -replace '^CN=', ''
        foreach ($a in 'certificaterevocationlist', 'deltarevocationlist') {
            foreach ($v in @($x.Properties[$a] | Where-Object { $_ -is [byte[]] -and $_.Length -gt 100 })) {
                try { $k = Get-CrlDate $v; if ($null -eq $k) { $bad = ('a CRL of {0} under {1} holds no date, so nothing shows whether the CA still works' -f $CaCn, $box); continue }; [pscustomobject]@{ What = ('the CRL under {0}' -f $box); Box = $box; Signed = $k.Signed; Due = $k.Due } }
                catch { $bad = ('a CRL of {0} under {1} could not be read ({2}), so nothing shows whether the CA still works' -f $CaCn, $box, $_.Exception.Message) }
            }
        }
    })
    if ($bad) { return (& $stop $bad) }
    $subjects = @($CaCertificates | Where-Object { $_ -is [byte[]] -and $_.Length -gt 1 } | ForEach-Object { (New-Object System.Security.Cryptography.X509Certificates.X509Certificate2 (, [byte[]]$_)).Subject } | Select-Object -Unique)
    foreach ($o in @(([ADSI]('LDAP://CN=AIA,{0}' -f $pks)).Children)) {
        foreach ($v in @($o.Properties['cACertificate'] | Where-Object { $_ -is [byte[]] -and $_.Length -gt 1 })) {
            $c = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2 (, [byte[]]$v)
            if ($subjects -ccontains $c.Issuer -and $c.Issuer -cne $c.Subject) { $seen += [pscustomobject]@{ What = ('the certificate of {0}' -f $c.Subject); Box = ''; Signed = $c.NotBefore.ToUniversalTime(); Due = [datetime]::MinValue } }
        }
    }
    if ($seen.Count -eq 0) { [void]$lines.Add(('the directory holds no CRL of {0} and no certificate that it signed' -f $CaCn)); return (& $stop '') }
    foreach ($s in $seen) { [void]$lines.Add(('{0} was signed on {1:yyyy-MM-dd HH:mm} UTC{2}' -f $s.What, $s.Signed, $(if ($s.Due -gt [datetime]::MinValue) { '; the next one is due on {0:yyyy-MM-dd HH:mm} UTC' -f $s.Due } else { '' }))) }
    if ($null -ne $ServerGoneSince) {
        $late = @($seen | Where-Object { $_.Signed -gt ([datetime]$ServerGoneSince).ToUniversalTime() } | Sort-Object Signed -Descending)
        if ($late.Count -gt 0) { return (& $stop ('{0} was signed on {1:yyyy-MM-dd HH:mm} UTC, after the day you gave for the loss of its server: the CA works on another server' -f $late[0].What, $late[0].Signed)) }
    }
    $current = @($seen | Where-Object { $_.Due -gt $now.AddDays(-1) } | Sort-Object Signed -Descending)
    foreach ($s in @($current | Where-Object { $_.Box -and $_.Box -ine ($CaHost -split '\.')[0] })) {
        if (-not (Get-ShortNameProof $s.Box).Proven) { return (& $stop ('the CA publishes its CRL under {0} (signed on {1:yyyy-MM-dd HH:mm} UTC), and that server is not proven gone: the CA was moved there' -f $s.Box, $s.Signed)) }
    }
    if ($current.Count -gt 0 -and -not $LastCrlConfirmed) { return (& $stop ('{0} was signed on {1:yyyy-MM-dd HH:mm} UTC and the next one is only due on {2:yyyy-MM-dd HH:mm} UTC, so nothing shows yet that the CA stopped. Wait until that day has passed: a new CRL then means that the CA works on another server. Or run again with -LastCrlConfirmed when you know that the CA was not moved' -f $current[0].What, $current[0].Signed, $current[0].Due)) }
    return (& $stop '')
}
# CA names in directory paths (RFC 4514): a name is escaped before it goes into a path, so a CA whose name holds a
# comma, a plus sign or another special character is found under its own name, never under another one.
function ConvertTo-RdnValue([string]$Value) {
    $sb = New-Object System.Text.StringBuilder
    for ($i = 0; $i -lt $Value.Length; $i++) {
        $ch = $Value[$i]
        if ('\,+"<>;='.IndexOf($ch) -ge 0 -or ($i -eq 0 -and ($ch -eq '#' -or $ch -eq ' ')) -or ($i -eq $Value.Length - 1 -and $ch -eq ' ')) { [void]$sb.Append('\') }
        [void]$sb.Append($ch)
    }
    return $sb.ToString()
}
# A value inside a directory search filter (RFC 4515).
function ConvertTo-FilterValue([string]$Value) {
    $sb = New-Object System.Text.StringBuilder
    foreach ($ch in $Value.ToCharArray()) { if ('\*()'.IndexOf($ch) -ge 0 -or $ch -eq [char]0) { [void]$sb.AppendFormat('\{0:x2}', [int]$ch) } else { [void]$sb.Append($ch) } }
    return $sb.ToString()
}
# A distinguished name as an ADSI path (ADSI also needs a slash escaped).
function Get-AdsPath([string]$Dn) { return 'LDAP://' + $Dn.Replace('/', '\/') }
# Everything the undo needs to give an object back: its place, class and name, every value it holds, and its
# security descriptor (owner, group and access list, and the audit list when this account can read it). What no undo can give back is
# named, with the reason, before anything is changed.
$DirectorySet = [ordered]@{
    objectGUID            = 'the directory gives every new object a new GUID'
    whenCreated           = 'the directory stamps the time an object is created'
    whenChanged           = 'the directory stamps the time an object is changed'
    uSNCreated            = 'the directory numbers every creation itself'
    uSNChanged            = 'the directory numbers every change itself'
    dSCorePropagationData = 'the directory stamps it when it propagates permissions'
}
# Given back by re-creating the object with the same class and name in the same place (instanceType: the directory sets the same value).
$SameByItself = @('distinguishedName', 'name', 'cn', 'objectClass', 'instanceType', 'nTSecurityDescriptor')
function Get-UndoRecord($Entry, [string]$ParentDn, [string]$Rdn) {
    $values = New-Object System.Collections.ArrayList; $lost = [ordered]@{}; $odd = New-Object System.Collections.ArrayList
    foreach ($n in @($Entry.Properties.PropertyNames | Sort-Object)) {
        if ($SameByItself -contains $n) { continue }
        if ($DirectorySet.Contains($n)) { $lost[$n] = $DirectorySet[$n]; continue }
        $vals = @($Entry.Properties[$n])
        if (@($vals | Where-Object { $_ -is [byte[]] -or $_ -is [string] -or $_ -is [int] -or $_ -is [bool] }).Count -ne $vals.Count) { [void]$odd.Add($n); continue }
        [void]$values.Add([pscustomobject]@{ Name = $n; Values = @($vals) })
    }
    $masks = 'Owner, Group, Dacl, Sacl'; $sections = 'Owner, Group, Access, Audit'; $sddl = ''
    try { $sd = New-Object DirectoryServices.DirectoryEntry($Entry.psbase.Path); $sd.psbase.Options.SecurityMasks = $masks; $sd.psbase.RefreshCache(); $sddl = $sd.psbase.ObjectSecurity.GetSecurityDescriptorSddlForm('All') } catch { $sddl = '' }
    if (-not $sddl) {
        $masks = 'Owner, Group, Dacl'; $sections = 'Owner, Group, Access'
        try { $sd = New-Object DirectoryServices.DirectoryEntry($Entry.psbase.Path); $sd.psbase.Options.SecurityMasks = $masks; $sd.psbase.RefreshCache(); $sddl = $sd.psbase.ObjectSecurity.GetSecurityDescriptorSddlForm('Owner, Group, Access') } catch { $sddl = '' }
        if (-not $sddl) { Exit-Result 1 ('Result: not fixed - the security descriptor of {0},{1} could not be read, so the undo could not give it back. Nothing was changed.' -f $Rdn, $ParentDn) }
        $lost['audit list (SACL)'] = 'this account could not read it (that needs the right to manage auditing and the security log)'
    }
    $dn = '{0},{1}' -f $Rdn, $ParentDn
    return [pscustomobject]@{ Dn = $dn; Path = (Get-AdsPath $dn); ParentPath = (Get-AdsPath $ParentDn); Rdn = $Rdn.Replace('/', '\/'); Class = [string]@($Entry.Properties['objectClass'])[-1]
        Values = @($values); Sddl = $sddl; Masks = $masks; Sections = $sections; Lost = $lost; Odd = @($odd) }
}
$Kind = 'CDP'
# AD CS keeps one CDP object per CA key: the one named after the CA (key index 0) and, after each renewal with a new key, one named
# "CA(1)", "CA(2)" ... (the CRL name suffix). Every one of them belongs to the CA; a name that only starts with the CA's name does not.
function Test-CaCdpName([string]$Name, [string]$CaName) {
    if (-not $Name -or -not $CaName) { return $false }
    return ($Name -ieq $CaName -or $Name -imatch ('^' + [regex]::Escape($CaName) + '\(\d+\)$'))
}
$hostRdn = 'CN=' + (ConvertTo-RdnValue $HostName)
$parent = '{0},CN=CDP,{1}' -f $hostRdn, $pks
# The CA's Enterprise CA object, found by the name in the finding: its display name or its directory name (AD CS stores a CA name that
# holds special characters in a sanitised form, so the two can differ). Its directory name names the CA's other objects.
$sr = New-Object DirectoryServices.DirectorySearcher(([ADSI](Get-AdsPath ('CN=Enrollment Services,' + $pks))), ('(&(objectClass=pKIEnrollmentService)(|(cn={0})(displayName={0})))' -f (ConvertTo-FilterValue $CAName)))
$sr.SearchScope = 'OneLevel'
$hits = @($sr.FindAll())
if ($hits.Count -gt 1) { Exit-Result 1 ('Result: not fixed - {0} Enterprise CA objects answer to the name {1}: give the CA''s directory name (the name of its object). Nothing was changed.' -f $hits.Count, $CAName) }
$cn = $(if ($hits.Count -eq 1) { [string]$hits[0].Properties['cn'][0] } else { $CAName })
$rdn = 'CN=' + (ConvertTo-RdnValue $cn)
# 1. Precheck (read-only).
# Every CDP object of the CA in the host container, in name order.
if (-not [ADSI]::Exists((Get-AdsPath $parent))) { Exit-Result 0 ('Result: nothing to do - no CDP host container {0}.' -f $parent) }
$hc = [ADSI](Get-AdsPath $parent)
$targets = @(@($hc.Children) | Where-Object { $_.psbase.SchemaClassName -eq 'cRLDistributionPoint' -and (Test-CaCdpName ([string]$_.Properties['cn'].Value) $cn) } | Sort-Object { [string]$_.Properties['cn'].Value })
if ($targets.Count -eq 0) { Exit-Result 0 ('Result: nothing to do - no CDP object of {0} under {1}.' -f $cn, $parent) }
# CDP objects of the same CA under another host container (an earlier host of the CA) are named and left alone: their host is not the one proven gone.
$sx = New-Object DirectoryServices.DirectorySearcher(([ADSI](Get-AdsPath ('CN=CDP,' + $pks))), ('(&(objectClass=cRLDistributionPoint)(|(cn={0})(cn={0}\28*)))' -f (ConvertTo-FilterValue $cn)))
$hcDn = [string]$hc.Properties['distinguishedName'].Value
foreach ($x in @($sx.FindAll())) {
    $xdn = [string]$x.Properties['distinguishedName'][0]
    if ((Test-CaCdpName ([string]$x.Properties['cn'][0]) $cn) -and -not $xdn.EndsWith(',' + $hcDn, [StringComparison]::OrdinalIgnoreCase)) { Write-Output ('Not touched (another host container): {0}' -f $xdn) }
}
if ($hits.Count -eq 0) { Exit-Result 1 ('Result: not fixed - {0} has no Enrollment Services object, so this script cannot prove that its host is gone (it reads the host name there). Remove the Enrollment Services object last. Nothing was changed.' -f $CAName) }
$eo = $hits[0].GetDirectoryEntry(); $caHost = [string]$eo.Properties['dNSHostName'].Value; $esCerts = @($eo.Properties['cACertificate'])
$proof = Get-RetirementProof $caHost
foreach ($l in $proof.Lines) { Write-Output ('Proof: ' + $l) }
if (-not $proof.Proven) { Exit-Result 1 ('Result: not fixed - it is not proven that the host {0} of {1} is gone (see the lines "Proof:" above): a CA whose host only this computer cannot resolve or reach is not retired. Nothing was changed.' -f $caHost, $CAName) }
$life = Get-SignOfLife $cn $caHost $esCerts
foreach ($l in $life.Lines) { Write-Output ('Sign of life: ' + $l) }
if ($life.Stop) { Exit-Result 1 ('Result: not fixed - the server of {0} is gone, but that does not prove that the CA is: {1}. Nothing was changed.' -f $CAName, $life.Stop) }
Write-Output ('Before: {0} is registered on {1}, which no longer exists (proven above)' -f $CAName, $caHost)
# The container of another server than the one the CA names now: an earlier server of a CA that was moved. It must be proven gone as well.
if ($HostName -ine ($caHost -split '\.')[0]) {
    $old = Get-ShortNameProof $HostName
    foreach ($l in $old.Lines) { Write-Output ('Proof ({0}): {1}' -f $HostName, $l) }
    if (-not $old.Proven) { Exit-Result 1 ('Result: not fixed - the CDP container {0} is not the container of the host {1} that {2} is registered on, and it is not proven that the server {0} is gone (see the lines "Proof" above). Nothing was changed.' -f $HostName, $caHost, $CAName) }
    Write-Output ('Before: {0} is the container of an earlier server of {1}, which no longer exists either (proven above)' -f $HostName, $CAName)
}
$aiaPath = Get-AdsPath ('{0},CN=AIA,{1}' -f $rdn, $pks); if ([ADSI]::Exists($aiaPath)) { $aia = @(([ADSI]$aiaPath).Properties['cACertificate']) } else { $aia = @() }
$live = @(@($aia) + @($esCerts) | Where-Object { $_ -is [byte[]] -and $_.Length -gt 1 } | ForEach-Object { New-Object System.Security.Cryptography.X509Certificates.X509Certificate2 (,[byte[]]$_) } | Where-Object { $_.NotAfter -gt (Get-Date) } | Sort-Object NotAfter -Descending)
if ($live.Count -gt 0 -and -not $NoValidCertificateLeft) { Exit-Result 1 ('Result: not fixed - a CA certificate of {0} is valid until {1:yyyy-MM-dd}, so certificates it issued may still be valid and need these entries. Run again with -NoValidCertificateLeft only when you know that no certificate it issued is still valid. Nothing was changed.' -f $CAName, $live[0].NotAfter) }
Write-Output ('Before: {0} CDP object(s) of {1} under {2}: {3}' -f $targets.Count, $cn, $HostName, (@($targets | ForEach-Object { [string]$_.Properties['cn'].Value }) -join ', '))
# What the undo gives back, and what no undo can: named here, before anything is changed. The host container is kept
# for the undo (and removed) only when every child of it is one of the CA's CDP objects.
$records = New-Object System.Collections.ArrayList
if (@($hc.Children).Count -eq $targets.Count) { [void]$records.Add((Get-UndoRecord $hc ('CN=CDP,' + $pks) $hostRdn)) }
foreach ($t in $targets) { [void]$records.Add((Get-UndoRecord $t $parent ('CN=' + (ConvertTo-RdnValue ([string]$t.Properties['cn'].Value))))) }
$odd = @($records | ForEach-Object { $_.Odd })
if ($odd.Count -gt 0) { Exit-Result 1 ('Result: not fixed - the undo could not give back {0}: they are of a kind the undo cannot write back. Nothing was changed.' -f ($odd -join ', ')) }
foreach ($r in $records) {
    Write-Output ('Undo restores: {0}: {1} value(s) of {2} attribute(s), and its {3}' -f $r.Dn, [int](@($r.Values | ForEach-Object { @($_.Values).Count }) | Measure-Object -Sum).Sum, @($r.Values).Count, $(if ($r.Sections -match 'Audit') { 'owner, group, access list and audit list' } else { 'owner, group and access list' }))
    foreach ($k in $r.Lost.Keys) { Write-Output ('Undo cannot restore: {0} of {1} ({2})' -f $k, $r.Dn, $r.Lost[$k]) }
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
$safe = $cn -replace '[\\/:*?"<>|]', '_'
foreach ($t in $targets) {
    $tn = [string]$t.Properties['cn'].Value
    $lines = foreach ($n in @($t.Properties.PropertyNames | Sort-Object)) { foreach ($v in @($t.Properties[$n])) { if ($v -is [byte[]]) { '{0}: <{1} bytes>' -f $n, $v.Length } else { '{0}: {1}' -f $n, [string]$v } } }
    @('distinguishedName: ' + [string]$t.Properties['distinguishedName'].Value) + $lines | Out-File (Join-Path $BackupPath ('{0}-{1}.txt' -f $Kind, ($tn -replace '[\\/:*?"<>|]', '_')))
}
$data = Join-Path $BackupPath ('{0}-{1}-undo.xml' -f $Kind, $safe)
$records | Select-Object Dn, Path, ParentPath, Rdn, Class, Values, Sddl, Masks, Sections | Export-Clixml -LiteralPath $data -Depth 5
$check = @(Import-Clixml -LiteralPath $data)
if ($check.Count -ne $records.Count -or @($check | Where-Object { -not $_.Sddl }).Count -gt 0) { Exit-Result 1 'Result: not fixed - the backup could not be written. Nothing was changed.' }
Write-Output ('Backup: {0} (every value and the security descriptor of {1} object(s), in {2})' -f $BackupPath, $records.Count, (Split-Path -Leaf $data))
$undo = "Undo: foreach (`$r in @(Import-Clixml -LiteralPath '{0}')) {{ if ([adsi]::Exists(`$r.Path)) {{ continue }}; `$n = ([adsi]`$r.ParentPath).Create(`$r.Class, `$r.Rdn); foreach (`$a in @(`$r.Values)) {{ foreach (`$v in @(`$a.Values)) {{ [void]`$n.Properties[`$a.Name].Add(`$v) }} }}; `$n.CommitChanges(); `$n.psbase.Options.SecurityMasks = `$r.Masks; `$n.psbase.ObjectSecurity.SetSecurityDescriptorSddlForm(`$r.Sddl, `$r.Sections); `$n.CommitChanges() }}" -f ($data -replace "'", "''")
# 3. Change: every CDP object of the CA, then the host container when it is empty.
$changed = $true
$gonePaths = @($targets | ForEach-Object { [string]$_.psbase.Path })
foreach ($t in $targets) { $t.DeleteTree() }
$p = [ADSI](Get-AdsPath $parent); if (@($p.Children).Count -eq 0) { $p.DeleteTree(); Write-Output ('Removed the empty container {0}' -f $HostName) }
# 4. Verify: every one is gone.
if (@($gonePaths | Where-Object { [ADSI]::Exists($_) }).Count -gt 0) { Exit-Result 2 ('Result: stopped partway - a CDP object of the CA is still there. The state before the change is in {0}.' -f $BackupPath) }
Write-Output ('After: {0} CDP object(s) gone' -f $gonePaths.Count)
Exit-Result 0 'Result: fixed - every CDP object of the retired CA in that host container is removed.'
'@
        },
        @{
            Id             = 'RP-40'
            Title          = 'Remove a leftover KRA object of a retired CA'
            ScriptName     = 'Remove-RetiredCaKraObject.ps1'
            State          = 'Offerable'
            StateWhy       = ''
            Repairs        = 'ca-host-retired'
            Class          = 'Removal'
            AppliesTo      = @(@{ Category = 'StaleRef'; StatusCode = 'STALE_REFERENCE'; Topic = 'CA_LEFTOVER_KRA' })
            WhyItHappens   = 'Uninstalling a CA does not remove its KRA object.'
            WhyTheFixWorks = 'Without a CA there is nothing to recover keys from; keys the CA archived stay in its database or backup, not in this object. Removing it ends the leftover.'
            Safety         = 'It acts only when the host that the CA''s Enrollment Services object names is proven gone (the DNS servers of its own domain have no such name and the directory has no computer account for it). It writes every value of the object to files first. It finds the CA by the name in the finding (its display name or its directory name) and escapes the name in every directory path (RFC 4514). Before it changes anything it names what no undo can give back. A CA that was moved to another server is alive although its old server is gone: the script also reads when the CRLs of the CA in the directory were signed, and stops at a sign of life.'
            RightsNeeded   = 'Enterprise Admin (the object is in the Configuration partition).'
            WhereToRun     = 'On a domain-joined management computer, in Windows PowerShell 5.1, as that account. Remove the Enrollment Services object of the CA last: its host name is what the proof of retirement is made for.'
            Parameters     = @(
                @{ Default = ''; Name = 'CAName'; Description = 'The CA''s name (the KRA object''s name), from the finding.'; FillFrom = @{ Field = 'RelatedCA'; Pattern = '^(.+)$' }; Required = $true },
                @{ Default = ''; Name = 'ServerGoneSince'; Description = 'Optional: the day on which the server of the CA was lost (yyyy-MM-dd). Anything the CA signed after it stops the script.'; Required = $false },
                @{ Default = ''; Name = 'LastCrlConfirmed'; Description = 'Switch: you confirm that the CA was not moved to another server and that its newest CRL is its last one (needed while that CRL is not overdue).'; Required = $false },
                @{ Default = '(Join-Path $env:ProgramData (''MSPKI-HealthCheck\Backups\RP-40-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Name = 'BackupPath'; Description = 'Folder for the export of the object (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).'; Required = $false }
            )
            HowToVerify    = 'The script ends with "Result: fixed" only when the object is gone; a second run says "Result: nothing to do". Then run the health check: the leftover KRA finding is gone.'
            HowToUndo      = 'Run the line the script printed after "Undo:": it re-creates the object from the backup with every value it held and its owner, group and access list (and its audit list when the account that ran the script could read it). No undo can give back what the directory sets itself for a new object: its GUID and its creation and change stamps; the script names them before it changes anything. A tool that remembered the object by its GUID must look it up again.'
            RiskLevel      = 'Low: a retired CA cannot use it.'
            RestartImpact  = 'None: nothing restarts; clients read the directory again at their next refresh.'
            ProvenOn       = '2026-12-26'
            Proof          = @{ Session = 'FIX-5'; Injected = '2026-12-26'; Detected = '2026-12-26'; Fixed = '2026-12-26'; Verified = '2026-12-26'; Undone = '2026-12-26'; UndoHow = 'test objects of one invented CA only (its Enterprise CA, AIA and KRA objects, two CRL containers as after a move, one NTAuth value): both accounts saw the cause confirmed while its newest CRL was overdue, and no cause while it was current; refused (exit 1, nothing changed) while the newest CRL was current; fixed (exit 0); a second run said nothing to do (exit 0); the printed undo gave everything back (all five containers hash-equal); fixed again (exit 0); in the end the five containers were hash-equal to before'; History = 'FIX-5 of 2026-12-26 (CHECK-5 C5-04, ROADMAP L9-1): looks for a sign of life of the CA itself and stops at one; one directory cycle of all five passed.'; Commit = 'c02c4385f8d65095542feeaa3022e348cde33456'; ProvenHash = 'c237ed190a8910cbbe0bf6385923b2f548e27c810d8dd25c85299e0cbcf240df'; TextHash = 'c237ed190a8910cbbe0bf6385923b2f548e27c810d8dd25c85299e0cbcf240df' }
            Script         = @'
<#
Fix: the KRA object of a retired CA (its host no longer exists) is still in Active Directory (fix script RP-40).
Run on a domain-joined management computer in Windows PowerShell 5.1, as an Enterprise Admin (the object is in the Configuration partition).
Example: .\Remove-RetiredCaKraObject.ps1 -CAName Example-Old-CA

Why the fault happens: uninstalling a CA does not remove its KRA object.
Why the fix works: without a CA there is nothing to recover keys from; keys the CA archived stay in its database or backup, not in this
object. Removing it ends the leftover.
Safety: it acts only when the host that the CA's Enrollment Services object names is proven gone (the DNS servers of its own domain
have no such name and the directory has no computer account for it; "this computer cannot resolve or reach it" is never enough). It
writes every value of the object to files first. Remove the Enrollment Services object last (its host name is the proof).
What it proves: that the server is gone, and that the directory shows no sign of life of the CA itself. A CA can be moved to another server
with its name and its key, and then it is alive. So the script reads when the CRLs of this CA in the directory were signed, and which CA
certificates it signed. It stops when one was signed after the day you give with -ServerGoneSince, when a current CRL stands under a
server that is not proven gone, and while the newest CRL is not overdue (unless you confirm with -LastCrlConfirmed that the CA was not
moved). It does not see a CRL that is published only on a web server: the health check reads those.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the backup folder the script printed
holds every value, and the printed undo line gives the objects back).
Undo: the script prints the exact command at the end ("Undo: ..."): it re-creates the object from the backup with every value and its
owner, group and access list (and its audit list when this account could read it). Before it changes anything, the script names what no
undo can give back (the GUID and the creation and change stamps that the directory sets itself).
#>
[CmdletBinding()]
param(
    # The CA's name (the object's name), from the finding.
    [Parameter(Mandatory = $true)][string]$CAName,
    # Optional: the day on which the server of the CA was lost (yyyy-MM-dd). Anything the CA signed after it stops the script.
    [Nullable[datetime]]$ServerGoneSince,
    # Switch: you confirm that the CA was not moved to another server and that its newest CRL is its last one (needed while that CRL is
    # not overdue).
    [switch]$LastCrlConfirmed,
    # Folder for the export of the object (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-40-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))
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
# Proof of retirement: the same two facts the health check reads, never "this computer cannot resolve or reach
# it". 1. The DNS servers of the host's own domain (its domain controllers, at most three), asked directly, each one that answers says
# the name does not exist (DNS error 9003, the same in every display language), and at least one answers. 2. The global catalog holds
# no computer account with that DNS host name or HOST/ name, and the same search finds a domain controller's own account (an account
# that cannot see computer accounts proves nothing by finding none).
function Get-RetirementProof([string]$HostName) {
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
    $gc = [ADSI]('GC://' + $forest.Name)
    $s = New-Object DirectoryServices.DirectorySearcher($gc, ('(&(objectCategory=computer)(|(dNSHostName={0})(servicePrincipalName=HOST/{0})))' -f $h))
    $acc = @($s.FindAll())
    $s2 = New-Object DirectoryServices.DirectorySearcher($gc, ('(&(objectCategory=computer)(dNSHostName={0}))' -f $dcs[0].ToLowerInvariant()))
    $seen = @($s2.FindAll()).Count
    [void]$lines.Add(('Global catalog: {0} computer account(s) named {1}; the domain controller''s own account {2}' -f $acc.Count, $h, $(if ($seen -gt 0) { 'found (the search sees computer accounts)' } else { 'NOT found (the search proves nothing)' })))
    $proven = ($nx -ge 1 -and $exists -eq 0 -and $acc.Count -eq 0 -and $seen -gt 0)
    return [pscustomobject]@{ Proven = $proven; Lines = @($lines) }
}
# A sign of life of the CA itself. The proof above is about the server only: a CA can move to another server with its name and its key,
# and then it is alive. Read here, from the directory: every CRL kept for this CA name, under every host container, and every CA
# certificate that names this CA as its issuer. A CRL counts by its name alone, without a check of its signature: a wrong one can only
# stop this script. A CRL that is published only on a web server is not seen here; the health check reads those addresses.
function Read-DerItem([byte[]]$B, [int]$At) {
    $len = [int]$B[$At + 1]; $s = $At + 2
    if ($len -ge 128) { $n = $len - 128; $len = 0; for ($i = 0; $i -lt $n; $i++) { $len = $len * 256 + $B[$s + $i] }; $s += $n }
    return [pscustomobject]@{ Tag = [int]$B[$At]; Start = $s; End = $s + $len }
}
function ConvertFrom-DerTime([byte[]]$B, $Item) {
    $t = [Text.Encoding]::ASCII.GetString($B, $Item.Start, $Item.End - $Item.Start)
    if ($Item.Tag -eq 0x17) { $t = $(if ([int]$t.Substring(0, 2) -lt 50) { '20' } else { '19' }) + $t }
    return [datetime]::ParseExact($t.Substring(0, 14), 'yyyyMMddHHmmss', [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]'AssumeUniversal, AdjustToUniversal')
}
# When a CRL was signed, and when the next one is due (its "next CRL publish" time, else the end of its validity).
function Get-CrlDate([byte[]]$Crl) {
    $tbs = Read-DerItem $Crl (Read-DerItem $Crl 0).Start
    $p = $tbs.Start; $times = @()
    while ($p -lt $tbs.End) { $x = Read-DerItem $Crl $p; if ($x.Tag -eq 0x17 -or $x.Tag -eq 0x18) { $times += (ConvertFrom-DerTime $Crl $x) } elseif ($times.Count -gt 0) { break }; $p = $x.End }
    if ($times.Count -eq 0) { return $null }
    $due = $(if ($times.Count -gt 1) { $times[1] } else { [datetime]::MaxValue })
    $from = [math]::Max(0, $Crl.Length - 8192)
    $i = [BitConverter]::ToString($Crl, $from).IndexOf('06-09-2B-06-01-04-01-82-37-15-04-04-')
    if ($i -ge 0) { $o = Read-DerItem $Crl ($from + $i / 3 + 11); $due = ConvertFrom-DerTime $Crl (Read-DerItem $Crl $o.Start) }
    return [pscustomobject]@{ Signed = $times[0]; Due = $due }
}
# The proof of Get-RetirementProof for a server of which only the short name is known (a CRL container is named that way): in every
# domain of the forest.
function Get-ShortNameProof([string]$ShortName) {
    $lines = New-Object System.Collections.ArrayList; $all = $true
    foreach ($dm in @([DirectoryServices.ActiveDirectory.Forest]::GetCurrentForest().Domains)) {
        $pf = Get-RetirementProof ('{0}.{1}' -f $ShortName, $dm.Name)
        foreach ($l in $pf.Lines) { [void]$lines.Add($l) }
        if (-not $pf.Proven) { $all = $false }
    }
    # A container name is cut after 15 characters: then a longer name that begins with it would be the same server.
    if ($ShortName.Length -ge 15) {
        $sl = New-Object DirectoryServices.DirectorySearcher(([ADSI]('GC://' + [DirectoryServices.ActiveDirectory.Forest]::GetCurrentForest().Name)), ('(&(objectCategory=computer)(dNSHostName={0}*))' -f ($ShortName -replace '[^A-Za-z0-9-]', '')))
        if (@($sl.FindAll()).Count -gt 0) { $all = $false; [void]$lines.Add(('Global catalog: a computer account begins with {0}' -f $ShortName)) }
    }
    return [pscustomobject]@{ Proven = $all; Lines = @($lines) }
}
# Returns { Stop (the reason to stop, or empty); Lines (what was read) }.
function Get-SignOfLife([string]$CaCn, [string]$CaHost, $CaCertificates) {
    $lines = New-Object System.Collections.ArrayList; $stop = { param($why) return [pscustomobject]@{ Stop = $why; Lines = @($lines) } }
    $now = [datetime]::UtcNow; $bad = ''; $q = $CaCn -replace '\\', '\5c' -replace '\*', '\2a' -replace '\(', '\28' -replace '\)', '\29'
    $sr = New-Object DirectoryServices.DirectorySearcher(([ADSI]('LDAP://CN=CDP,' + $pks)), ('(&(objectClass=cRLDistributionPoint)(|(cn={0})(cn={0}\28*\29)))' -f $q))
    foreach ($n in 'distinguishedName', 'certificateRevocationList', 'deltaRevocationList') { [void]$sr.PropertiesToLoad.Add($n) }
    $seen = @(foreach ($x in @($sr.FindAll())) {
        $box = ([string]$x.Properties['distinguishedname'][0] -split '(?<!\\),')[1] -replace '^CN=', ''
        foreach ($a in 'certificaterevocationlist', 'deltarevocationlist') {
            foreach ($v in @($x.Properties[$a] | Where-Object { $_ -is [byte[]] -and $_.Length -gt 100 })) {
                try { $k = Get-CrlDate $v; if ($null -eq $k) { $bad = ('a CRL of {0} under {1} holds no date, so nothing shows whether the CA still works' -f $CaCn, $box); continue }; [pscustomobject]@{ What = ('the CRL under {0}' -f $box); Box = $box; Signed = $k.Signed; Due = $k.Due } }
                catch { $bad = ('a CRL of {0} under {1} could not be read ({2}), so nothing shows whether the CA still works' -f $CaCn, $box, $_.Exception.Message) }
            }
        }
    })
    if ($bad) { return (& $stop $bad) }
    $subjects = @($CaCertificates | Where-Object { $_ -is [byte[]] -and $_.Length -gt 1 } | ForEach-Object { (New-Object System.Security.Cryptography.X509Certificates.X509Certificate2 (, [byte[]]$_)).Subject } | Select-Object -Unique)
    foreach ($o in @(([ADSI]('LDAP://CN=AIA,{0}' -f $pks)).Children)) {
        foreach ($v in @($o.Properties['cACertificate'] | Where-Object { $_ -is [byte[]] -and $_.Length -gt 1 })) {
            $c = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2 (, [byte[]]$v)
            if ($subjects -ccontains $c.Issuer -and $c.Issuer -cne $c.Subject) { $seen += [pscustomobject]@{ What = ('the certificate of {0}' -f $c.Subject); Box = ''; Signed = $c.NotBefore.ToUniversalTime(); Due = [datetime]::MinValue } }
        }
    }
    if ($seen.Count -eq 0) { [void]$lines.Add(('the directory holds no CRL of {0} and no certificate that it signed' -f $CaCn)); return (& $stop '') }
    foreach ($s in $seen) { [void]$lines.Add(('{0} was signed on {1:yyyy-MM-dd HH:mm} UTC{2}' -f $s.What, $s.Signed, $(if ($s.Due -gt [datetime]::MinValue) { '; the next one is due on {0:yyyy-MM-dd HH:mm} UTC' -f $s.Due } else { '' }))) }
    if ($null -ne $ServerGoneSince) {
        $late = @($seen | Where-Object { $_.Signed -gt ([datetime]$ServerGoneSince).ToUniversalTime() } | Sort-Object Signed -Descending)
        if ($late.Count -gt 0) { return (& $stop ('{0} was signed on {1:yyyy-MM-dd HH:mm} UTC, after the day you gave for the loss of its server: the CA works on another server' -f $late[0].What, $late[0].Signed)) }
    }
    $current = @($seen | Where-Object { $_.Due -gt $now.AddDays(-1) } | Sort-Object Signed -Descending)
    foreach ($s in @($current | Where-Object { $_.Box -and $_.Box -ine ($CaHost -split '\.')[0] })) {
        if (-not (Get-ShortNameProof $s.Box).Proven) { return (& $stop ('the CA publishes its CRL under {0} (signed on {1:yyyy-MM-dd HH:mm} UTC), and that server is not proven gone: the CA was moved there' -f $s.Box, $s.Signed)) }
    }
    if ($current.Count -gt 0 -and -not $LastCrlConfirmed) { return (& $stop ('{0} was signed on {1:yyyy-MM-dd HH:mm} UTC and the next one is only due on {2:yyyy-MM-dd HH:mm} UTC, so nothing shows yet that the CA stopped. Wait until that day has passed: a new CRL then means that the CA works on another server. Or run again with -LastCrlConfirmed when you know that the CA was not moved' -f $current[0].What, $current[0].Signed, $current[0].Due)) }
    return (& $stop '')
}
# CA names in directory paths (RFC 4514): a name is escaped before it goes into a path, so a CA whose name holds a
# comma, a plus sign or another special character is found under its own name, never under another one.
function ConvertTo-RdnValue([string]$Value) {
    $sb = New-Object System.Text.StringBuilder
    for ($i = 0; $i -lt $Value.Length; $i++) {
        $ch = $Value[$i]
        if ('\,+"<>;='.IndexOf($ch) -ge 0 -or ($i -eq 0 -and ($ch -eq '#' -or $ch -eq ' ')) -or ($i -eq $Value.Length - 1 -and $ch -eq ' ')) { [void]$sb.Append('\') }
        [void]$sb.Append($ch)
    }
    return $sb.ToString()
}
# A value inside a directory search filter (RFC 4515).
function ConvertTo-FilterValue([string]$Value) {
    $sb = New-Object System.Text.StringBuilder
    foreach ($ch in $Value.ToCharArray()) { if ('\*()'.IndexOf($ch) -ge 0 -or $ch -eq [char]0) { [void]$sb.AppendFormat('\{0:x2}', [int]$ch) } else { [void]$sb.Append($ch) } }
    return $sb.ToString()
}
# A distinguished name as an ADSI path (ADSI also needs a slash escaped).
function Get-AdsPath([string]$Dn) { return 'LDAP://' + $Dn.Replace('/', '\/') }
# Everything the undo needs to give an object back: its place, class and name, every value it holds, and its
# security descriptor (owner, group and access list, and the audit list when this account can read it). What no undo can give back is
# named, with the reason, before anything is changed.
$DirectorySet = [ordered]@{
    objectGUID            = 'the directory gives every new object a new GUID'
    whenCreated           = 'the directory stamps the time an object is created'
    whenChanged           = 'the directory stamps the time an object is changed'
    uSNCreated            = 'the directory numbers every creation itself'
    uSNChanged            = 'the directory numbers every change itself'
    dSCorePropagationData = 'the directory stamps it when it propagates permissions'
}
# Given back by re-creating the object with the same class and name in the same place (instanceType: the directory sets the same value).
$SameByItself = @('distinguishedName', 'name', 'cn', 'objectClass', 'instanceType', 'nTSecurityDescriptor')
function Get-UndoRecord($Entry, [string]$ParentDn, [string]$Rdn) {
    $values = New-Object System.Collections.ArrayList; $lost = [ordered]@{}; $odd = New-Object System.Collections.ArrayList
    foreach ($n in @($Entry.Properties.PropertyNames | Sort-Object)) {
        if ($SameByItself -contains $n) { continue }
        if ($DirectorySet.Contains($n)) { $lost[$n] = $DirectorySet[$n]; continue }
        $vals = @($Entry.Properties[$n])
        if (@($vals | Where-Object { $_ -is [byte[]] -or $_ -is [string] -or $_ -is [int] -or $_ -is [bool] }).Count -ne $vals.Count) { [void]$odd.Add($n); continue }
        [void]$values.Add([pscustomobject]@{ Name = $n; Values = @($vals) })
    }
    $masks = 'Owner, Group, Dacl, Sacl'; $sections = 'Owner, Group, Access, Audit'; $sddl = ''
    try { $sd = New-Object DirectoryServices.DirectoryEntry($Entry.psbase.Path); $sd.psbase.Options.SecurityMasks = $masks; $sd.psbase.RefreshCache(); $sddl = $sd.psbase.ObjectSecurity.GetSecurityDescriptorSddlForm('All') } catch { $sddl = '' }
    if (-not $sddl) {
        $masks = 'Owner, Group, Dacl'; $sections = 'Owner, Group, Access'
        try { $sd = New-Object DirectoryServices.DirectoryEntry($Entry.psbase.Path); $sd.psbase.Options.SecurityMasks = $masks; $sd.psbase.RefreshCache(); $sddl = $sd.psbase.ObjectSecurity.GetSecurityDescriptorSddlForm('Owner, Group, Access') } catch { $sddl = '' }
        if (-not $sddl) { Exit-Result 1 ('Result: not fixed - the security descriptor of {0},{1} could not be read, so the undo could not give it back. Nothing was changed.' -f $Rdn, $ParentDn) }
        $lost['audit list (SACL)'] = 'this account could not read it (that needs the right to manage auditing and the security log)'
    }
    $dn = '{0},{1}' -f $Rdn, $ParentDn
    return [pscustomobject]@{ Dn = $dn; Path = (Get-AdsPath $dn); ParentPath = (Get-AdsPath $ParentDn); Rdn = $Rdn.Replace('/', '\/'); Class = [string]@($Entry.Properties['objectClass'])[-1]
        Values = @($values); Sddl = $sddl; Masks = $masks; Sections = $sections; Lost = $lost; Odd = @($odd) }
}
$Kind = 'KRA'
$parent = 'CN=KRA,{0}' -f $pks
# The CA's Enterprise CA object, found by the name in the finding: its display name or its directory name (AD CS stores a CA name that
# holds special characters in a sanitised form, so the two can differ). Its directory name names the CA's other objects.
$sr = New-Object DirectoryServices.DirectorySearcher(([ADSI](Get-AdsPath ('CN=Enrollment Services,' + $pks))), ('(&(objectClass=pKIEnrollmentService)(|(cn={0})(displayName={0})))' -f (ConvertTo-FilterValue $CAName)))
$sr.SearchScope = 'OneLevel'
$hits = @($sr.FindAll())
if ($hits.Count -gt 1) { Exit-Result 1 ('Result: not fixed - {0} Enterprise CA objects answer to the name {1}: give the CA''s directory name (the name of its object). Nothing was changed.' -f $hits.Count, $CAName) }
$cn = $(if ($hits.Count -eq 1) { [string]$hits[0].Properties['cn'][0] } else { $CAName })
$rdn = 'CN=' + (ConvertTo-RdnValue $cn)
$dn = '{0},{1}' -f $rdn, $parent
# 1. Precheck (read-only).
if (-not [ADSI]::Exists((Get-AdsPath $dn))) { Exit-Result 0 ('Result: nothing to do - no KRA object {0}.' -f $dn) }
$o = [ADSI](Get-AdsPath $dn)
if ($hits.Count -eq 0) { Exit-Result 1 ('Result: not fixed - {0} has no Enrollment Services object, so this script cannot prove that its host is gone (it reads the host name there). Remove the Enrollment Services object last. Nothing was changed.' -f $CAName) }
$eo = $hits[0].GetDirectoryEntry(); $caHost = [string]$eo.Properties['dNSHostName'].Value; $esCerts = @($eo.Properties['cACertificate'])
$proof = Get-RetirementProof $caHost
foreach ($l in $proof.Lines) { Write-Output ('Proof: ' + $l) }
if (-not $proof.Proven) { Exit-Result 1 ('Result: not fixed - it is not proven that the host {0} of {1} is gone (see the lines "Proof:" above): a CA whose host only this computer cannot resolve or reach is not retired. Nothing was changed.' -f $caHost, $CAName) }
$life = Get-SignOfLife $cn $caHost $esCerts
foreach ($l in $life.Lines) { Write-Output ('Sign of life: ' + $l) }
if ($life.Stop) { Exit-Result 1 ('Result: not fixed - the server of {0} is gone, but that does not prove that the CA is: {1}. Nothing was changed.' -f $CAName, $life.Stop) }
Write-Output ('Before: {0} is registered on {1}, which no longer exists (proven above)' -f $CAName, $caHost)
# What the undo gives back, and what no undo can: named here, before anything is changed.
$records = New-Object System.Collections.ArrayList
[void]$records.Add((Get-UndoRecord $o $parent $rdn))
$odd = @($records | ForEach-Object { $_.Odd })
if ($odd.Count -gt 0) { Exit-Result 1 ('Result: not fixed - the undo could not give back {0}: they are of a kind the undo cannot write back. Nothing was changed.' -f ($odd -join ', ')) }
foreach ($r in $records) {
    Write-Output ('Undo restores: {0}: {1} value(s) of {2} attribute(s), and its {3}' -f $r.Dn, [int](@($r.Values | ForEach-Object { @($_.Values).Count }) | Measure-Object -Sum).Sum, @($r.Values).Count, $(if ($r.Sections -match 'Audit') { 'owner, group, access list and audit list' } else { 'owner, group and access list' }))
    foreach ($k in $r.Lost.Keys) { Write-Output ('Undo cannot restore: {0} of {1} ({2})' -f $k, $r.Dn, $r.Lost[$k]) }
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
$safe = $cn -replace '[\\/:*?"<>|]', '_'
$lines = foreach ($n in @($o.Properties.PropertyNames | Sort-Object)) { foreach ($v in @($o.Properties[$n])) { if ($v -is [byte[]]) { '{0}: <{1} bytes>' -f $n, $v.Length } else { '{0}: {1}' -f $n, [string]$v } } }
@('distinguishedName: ' + $dn) + $lines | Out-File (Join-Path $BackupPath ('{0}-{1}.txt' -f $Kind, $safe))
$data = Join-Path $BackupPath ('{0}-{1}-undo.xml' -f $Kind, $safe)
$records | Select-Object Dn, Path, ParentPath, Rdn, Class, Values, Sddl, Masks, Sections | Export-Clixml -LiteralPath $data -Depth 5
$check = @(Import-Clixml -LiteralPath $data)
if ($check.Count -ne $records.Count -or @($check | Where-Object { -not $_.Sddl }).Count -gt 0) { Exit-Result 1 'Result: not fixed - the backup could not be written. Nothing was changed.' }
Write-Output ('Backup: {0} (every value and the security descriptor, in {1})' -f $BackupPath, (Split-Path -Leaf $data))
$undo = "Undo: foreach (`$r in @(Import-Clixml -LiteralPath '{0}')) {{ if ([adsi]::Exists(`$r.Path)) {{ continue }}; `$n = ([adsi]`$r.ParentPath).Create(`$r.Class, `$r.Rdn); foreach (`$a in @(`$r.Values)) {{ foreach (`$v in @(`$a.Values)) {{ [void]`$n.Properties[`$a.Name].Add(`$v) }} }}; `$n.CommitChanges(); `$n.psbase.Options.SecurityMasks = `$r.Masks; `$n.psbase.ObjectSecurity.SetSecurityDescriptorSddlForm(`$r.Sddl, `$r.Sections); `$n.CommitChanges() }}" -f ($data -replace "'", "''")
# 3. Change.
$changed = $true
$o.DeleteTree()
# 4. Verify.
if ([ADSI]::Exists((Get-AdsPath $dn))) { Exit-Result 2 ('Result: stopped partway - the object is still there. The state before the change is in {0}.' -f $BackupPath) }
Write-Output 'After: the object is gone'
Exit-Result 0 'Result: fixed - the KRA object of the retired CA is removed.'
'@
        },
        @{
            Id             = 'RP-41'
            Title          = 'Remove a retired CA''s certificate from NTAuth'
            ScriptName     = 'Remove-RetiredCaNtAuthCertificate.ps1'
            State          = 'Offerable'
            StateWhy       = ''
            Repairs        = 'ca-host-retired'
            Class          = 'Removal'
            AppliesTo      = @(@{ Category = 'StaleRef'; StatusCode = 'STALE_REFERENCE'; Topic = 'CA_LEFTOVER_NTAUTH' })
            WhyItHappens   = 'The server of the CA was lost or wiped without uninstalling the CA, so nothing took its certificate out of NTAuth. (After a proper uninstall the certificate stays there too, but then nothing in the directory proves whose it is any more: follow the guided steps in that case.)'
            WhyTheFixWorks = 'Domain controllers and clients read NTAuth from this object (clients copy it at their next autoenrolment refresh); without the value the retired CA is no longer trusted for smart card and certificate logon.'
            Safety         = 'It removes only the one value with this thumbprint, and only when the certificate belongs to an Enterprise CA object of this forest and the host it names is proven gone (the DNS servers of its own domain and the directory). An earlier certificate of a renewed CA belongs to it when a later one names it or has the same name and key; any other certificate is refused, also that of a CA that was uninstalled properly. It refuses while the certificate is valid unless you confirm with -NoValidCertificateLeft, and while it is the only certificate on the list, and writes every NTAuth certificate to a file first. Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway. A CA that was moved to another server is alive although its old server is gone: the script also reads when the CRLs of the CA in the directory were signed, and stops at a sign of life.'
            RightsNeeded   = 'Enterprise Admin (the object is in the Configuration partition).'
            WhereToRun     = 'On a domain-joined management computer, in Windows PowerShell 5.1, as that account. Move users to logon certificates from the CA that stays first, and run it before the CA''s Enterprise CA object is removed (its host name is the proof).'
            Parameters     = @(
                @{ Default = ''; Name = 'Thumbprint'; Description = 'The thumbprint of the CA certificate to remove from NTAuth, from the finding.'; FillFrom = @{ Field = 'Message'; Pattern = 'CA certificate ([0-9A-F]{40})' }; Required = $true },
                @{ Default = ''; Name = 'NoValidCertificateLeft'; Decide = $true; Description = 'A switch you must decide: write $true only when you know that no certificate this CA issued is still valid; with $false the script refuses while the CA certificate has not expired, and nothing is changed.'; Required = $false },
                @{ Default = ''; Name = 'ServerGoneSince'; Description = 'Optional: the day on which the server of the CA was lost (yyyy-MM-dd). Anything the CA signed after it stops the script.'; Required = $false },
                @{ Default = ''; Name = 'LastCrlConfirmed'; Description = 'Switch: you confirm that the CA was not moved to another server and that its newest CRL is its last one (needed while that CRL is not overdue).'; Required = $false },
                @{ Default = '(Join-Path $env:ProgramData (''MSPKI-HealthCheck\Backups\RP-41-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Name = 'BackupPath'; Description = 'Folder for the export of the NTAuth values (created when needed, with access for Administrators and SYSTEM only; default under %ProgramData%\MSPKI-HealthCheck\Backups).'; Required = $false }
            )
            HowToVerify    = 'The script ends with "Result: fixed" only when the value is gone; a second run says "Result: nothing to do". Then run the health check: the leftover NTAuth finding is gone (a client''s local NTAuth copy follows at its next autoenrolment refresh).'
            HowToUndo      = 'Run the line the script printed after "Undo:": it adds the certificate to NTAuth again.'
            RiskLevel      = 'High: logon with certificates the CA issued stops working. It acts only when the CA''s host is proven gone, and refuses while the certificate is valid unless you confirm that no certificate it issued is still valid.'
            RestartImpact  = 'None: nothing restarts; clients read the directory again at their next refresh.'
            ProvenOn       = '2026-12-26'
            Proof          = @{ Session = 'FIX-5'; Injected = '2026-12-26'; Detected = '2026-12-26'; Fixed = '2026-12-26'; Verified = '2026-12-26'; Undone = '2026-12-26'; UndoHow = 'test objects of one invented CA only (its Enterprise CA, AIA and KRA objects, two CRL containers as after a move, one NTAuth value): both accounts saw the cause confirmed while its newest CRL was overdue, and no cause while it was current; refused (exit 1, nothing changed) while the newest CRL was current, when it was signed after the day given for the loss of the server, while a current CRL stood under a server that exists, and without the confirmation about valid certificates; fixed (exit 0); a second run said nothing to do (exit 0); the printed undo gave everything back (all five containers hash-equal); fixed again (exit 0); in the end the five containers were hash-equal to before'; History = 'FIX-12 (owner decision D44): moved from Withdrawn to Under revision; not offerable until a passed live cycle and an owner decision. History: AUDIT-6B A6B-02: withdrawn (owner decision D26). It can remove the logon trust of a CA that is alive: it has no check at all when no Enterprise CA object holds the certificate, and otherwise only the test "does not answer from here". Not offerable until rebuilt with a positive proof of retirement and proven again. Rebuilt in FIX-6 (Part B): the script proves in itself, as the health check does (docs/FIX-MODE.md 12.6), that the host is gone (the DNS servers of its own domain and the directory), never from "this computer cannot resolve or reach it"; it writes every value to files and prints an undo command. Stays withdrawn until verified by another session and an owner decision (D26). NIGHT-3 (owner decision F11-2): the script now follows the exit-code convention; that alone does not change the state. LAB-7 (owner decisions D106 and D107): the reason, the only certificate on the list and the earlier certificates of a renewed CA repaired (C4B-07); one directory cycle together with RP-37 passed; Offerable. The typed name stays and it never becomes a one-click fix. FIX-5 of 2026-12-26 (CHECK-5 C5-04, ROADMAP L9-1): looks for a sign of life of the CA itself and stops at one; one directory cycle of all five passed.'; Commit = 'c02c4385f8d65095542feeaa3022e348cde33456'; ProvenHash = 'e26976c6b3c44f9bfa1a3ad1bf83f9056b8b8f5d98d5a6f6a8f1d78cbdde5b02'; TextHash = 'e26976c6b3c44f9bfa1a3ad1bf83f9056b8b8f5d98d5a6f6a8f1d78cbdde5b02' }
            Script         = @'
<#
Fix: NTAuth still trusts the CA certificate of a retired CA (its host no longer exists) for smart card and certificate logon
(fix script RP-41).
Run on a domain-joined management computer in Windows PowerShell 5.1, as an Enterprise Admin (NTAuth is in the Configuration partition).
Example: .\Remove-RetiredCaNtAuthCertificate.ps1 -Thumbprint 0123456789ABCDEF0123456789ABCDEF01234567

Why the fault happens: the server of the CA was lost or wiped without uninstalling the CA, so nothing took its certificate out of NTAuth.
Why the fix works: NTAuth is the list of CAs whose certificates domain controllers accept for logon; a retired CA does not belong there.
Safety: it acts only when an Enterprise CA object of this forest holds the certificate and the host it names is proven gone (the DNS
servers of its own domain have no such name and the directory has no computer account for it; "this computer cannot resolve or reach
it" is never enough). An earlier certificate of a CA that was renewed counts as its own when a later certificate of the CA names it, or
when it has the same name and the same key. Any other certificate is refused, also that of a CA that was uninstalled properly: that takes
the Enterprise CA object away, and with it the proof. It refuses while the certificate is valid unless you confirm with
-NoValidCertificateLeft, and while it is the only certificate on the list (the directory does not accept an empty list), and writes every
NTAuth certificate to a file first. Run it before the Enterprise CA object is removed (its host name is the proof).
What it proves: that the server is gone, and that the directory shows no sign of life of the CA itself. A CA can be moved to another server
with its name and its key, and then it is alive. So the script reads when the CRLs of this CA in the directory were signed, and which CA
certificates it signed. It stops when one was signed after the day you give with -ServerGoneSince, when a current CRL stands under a
server that is not proven gone, and while the newest CRL is not overdue (unless you confirm with -LastCrlConfirmed that the CA was not
moved). It does not see a CRL that is published only on a web server: the health check reads those.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the state before the change is in the
printed backup folder).
Undo: the script prints the exact command at the end ("Undo: ..."): it adds the certificate to NTAuth again.
#>
[CmdletBinding()]
param(
    # The thumbprint of the CA certificate to remove from NTAuth, from the finding.
    [Parameter(Mandatory = $true)][string]$Thumbprint,
    # Switch: you confirm that no certificate this CA issued is still valid (needed while the CA certificate has not expired).
    [switch]$NoValidCertificateLeft,
    # Optional: the day on which the server of the CA was lost (yyyy-MM-dd). Anything the CA signed after it stops the script.
    [Nullable[datetime]]$ServerGoneSince,
    # Switch: you confirm that the CA was not moved to another server and that its newest CRL is its last one (needed while that CRL is
    # not overdue).
    [switch]$LastCrlConfirmed,
    # Folder for the NTAuth export (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-41-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))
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
# Proof of retirement: the same two facts the health check reads, never "this computer cannot resolve or reach
# it". 1. The DNS servers of the host's own domain (its domain controllers, at most three), asked directly, each one that answers says
# the name does not exist (DNS error 9003, the same in every display language), and at least one answers. 2. The global catalog holds
# no computer account with that DNS host name or HOST/ name, and the same search finds a domain controller's own account (an account
# that cannot see computer accounts proves nothing by finding none).
function Get-RetirementProof([string]$HostName) {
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
    $gc = [ADSI]('GC://' + $forest.Name)
    $s = New-Object DirectoryServices.DirectorySearcher($gc, ('(&(objectCategory=computer)(|(dNSHostName={0})(servicePrincipalName=HOST/{0})))' -f $h))
    $acc = @($s.FindAll())
    $s2 = New-Object DirectoryServices.DirectorySearcher($gc, ('(&(objectCategory=computer)(dNSHostName={0}))' -f $dcs[0].ToLowerInvariant()))
    $seen = @($s2.FindAll()).Count
    [void]$lines.Add(('Global catalog: {0} computer account(s) named {1}; the domain controller''s own account {2}' -f $acc.Count, $h, $(if ($seen -gt 0) { 'found (the search sees computer accounts)' } else { 'NOT found (the search proves nothing)' })))
    $proven = ($nx -ge 1 -and $exists -eq 0 -and $acc.Count -eq 0 -and $seen -gt 0)
    return [pscustomobject]@{ Proven = $proven; Lines = @($lines) }
}
# A sign of life of the CA itself. The proof above is about the server only: a CA can move to another server with its name and its key,
# and then it is alive. Read here, from the directory: every CRL kept for this CA name, under every host container, and every CA
# certificate that names this CA as its issuer. A CRL counts by its name alone, without a check of its signature: a wrong one can only
# stop this script. A CRL that is published only on a web server is not seen here; the health check reads those addresses.
function Read-DerItem([byte[]]$B, [int]$At) {
    $len = [int]$B[$At + 1]; $s = $At + 2
    if ($len -ge 128) { $n = $len - 128; $len = 0; for ($i = 0; $i -lt $n; $i++) { $len = $len * 256 + $B[$s + $i] }; $s += $n }
    return [pscustomobject]@{ Tag = [int]$B[$At]; Start = $s; End = $s + $len }
}
function ConvertFrom-DerTime([byte[]]$B, $Item) {
    $t = [Text.Encoding]::ASCII.GetString($B, $Item.Start, $Item.End - $Item.Start)
    if ($Item.Tag -eq 0x17) { $t = $(if ([int]$t.Substring(0, 2) -lt 50) { '20' } else { '19' }) + $t }
    return [datetime]::ParseExact($t.Substring(0, 14), 'yyyyMMddHHmmss', [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]'AssumeUniversal, AdjustToUniversal')
}
# When a CRL was signed, and when the next one is due (its "next CRL publish" time, else the end of its validity).
function Get-CrlDate([byte[]]$Crl) {
    $tbs = Read-DerItem $Crl (Read-DerItem $Crl 0).Start
    $p = $tbs.Start; $times = @()
    while ($p -lt $tbs.End) { $x = Read-DerItem $Crl $p; if ($x.Tag -eq 0x17 -or $x.Tag -eq 0x18) { $times += (ConvertFrom-DerTime $Crl $x) } elseif ($times.Count -gt 0) { break }; $p = $x.End }
    if ($times.Count -eq 0) { return $null }
    $due = $(if ($times.Count -gt 1) { $times[1] } else { [datetime]::MaxValue })
    $from = [math]::Max(0, $Crl.Length - 8192)
    $i = [BitConverter]::ToString($Crl, $from).IndexOf('06-09-2B-06-01-04-01-82-37-15-04-04-')
    if ($i -ge 0) { $o = Read-DerItem $Crl ($from + $i / 3 + 11); $due = ConvertFrom-DerTime $Crl (Read-DerItem $Crl $o.Start) }
    return [pscustomobject]@{ Signed = $times[0]; Due = $due }
}
# The proof of Get-RetirementProof for a server of which only the short name is known (a CRL container is named that way): in every
# domain of the forest.
function Get-ShortNameProof([string]$ShortName) {
    $lines = New-Object System.Collections.ArrayList; $all = $true
    foreach ($dm in @([DirectoryServices.ActiveDirectory.Forest]::GetCurrentForest().Domains)) {
        $pf = Get-RetirementProof ('{0}.{1}' -f $ShortName, $dm.Name)
        foreach ($l in $pf.Lines) { [void]$lines.Add($l) }
        if (-not $pf.Proven) { $all = $false }
    }
    # A container name is cut after 15 characters: then a longer name that begins with it would be the same server.
    if ($ShortName.Length -ge 15) {
        $sl = New-Object DirectoryServices.DirectorySearcher(([ADSI]('GC://' + [DirectoryServices.ActiveDirectory.Forest]::GetCurrentForest().Name)), ('(&(objectCategory=computer)(dNSHostName={0}*))' -f ($ShortName -replace '[^A-Za-z0-9-]', '')))
        if (@($sl.FindAll()).Count -gt 0) { $all = $false; [void]$lines.Add(('Global catalog: a computer account begins with {0}' -f $ShortName)) }
    }
    return [pscustomobject]@{ Proven = $all; Lines = @($lines) }
}
# Returns { Stop (the reason to stop, or empty); Lines (what was read) }.
function Get-SignOfLife([string]$CaCn, [string]$CaHost, $CaCertificates) {
    $lines = New-Object System.Collections.ArrayList; $stop = { param($why) return [pscustomobject]@{ Stop = $why; Lines = @($lines) } }
    $now = [datetime]::UtcNow; $bad = ''; $q = $CaCn -replace '\\', '\5c' -replace '\*', '\2a' -replace '\(', '\28' -replace '\)', '\29'
    $sr = New-Object DirectoryServices.DirectorySearcher(([ADSI]('LDAP://CN=CDP,' + $pks)), ('(&(objectClass=cRLDistributionPoint)(|(cn={0})(cn={0}\28*\29)))' -f $q))
    foreach ($n in 'distinguishedName', 'certificateRevocationList', 'deltaRevocationList') { [void]$sr.PropertiesToLoad.Add($n) }
    $seen = @(foreach ($x in @($sr.FindAll())) {
        $box = ([string]$x.Properties['distinguishedname'][0] -split '(?<!\\),')[1] -replace '^CN=', ''
        foreach ($a in 'certificaterevocationlist', 'deltarevocationlist') {
            foreach ($v in @($x.Properties[$a] | Where-Object { $_ -is [byte[]] -and $_.Length -gt 100 })) {
                try { $k = Get-CrlDate $v; if ($null -eq $k) { $bad = ('a CRL of {0} under {1} holds no date, so nothing shows whether the CA still works' -f $CaCn, $box); continue }; [pscustomobject]@{ What = ('the CRL under {0}' -f $box); Box = $box; Signed = $k.Signed; Due = $k.Due } }
                catch { $bad = ('a CRL of {0} under {1} could not be read ({2}), so nothing shows whether the CA still works' -f $CaCn, $box, $_.Exception.Message) }
            }
        }
    })
    if ($bad) { return (& $stop $bad) }
    $subjects = @($CaCertificates | Where-Object { $_ -is [byte[]] -and $_.Length -gt 1 } | ForEach-Object { (New-Object System.Security.Cryptography.X509Certificates.X509Certificate2 (, [byte[]]$_)).Subject } | Select-Object -Unique)
    foreach ($o in @(([ADSI]('LDAP://CN=AIA,{0}' -f $pks)).Children)) {
        foreach ($v in @($o.Properties['cACertificate'] | Where-Object { $_ -is [byte[]] -and $_.Length -gt 1 })) {
            $c = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2 (, [byte[]]$v)
            if ($subjects -ccontains $c.Issuer -and $c.Issuer -cne $c.Subject) { $seen += [pscustomobject]@{ What = ('the certificate of {0}' -f $c.Subject); Box = ''; Signed = $c.NotBefore.ToUniversalTime(); Due = [datetime]::MinValue } }
        }
    }
    if ($seen.Count -eq 0) { [void]$lines.Add(('the directory holds no CRL of {0} and no certificate that it signed' -f $CaCn)); return (& $stop '') }
    foreach ($s in $seen) { [void]$lines.Add(('{0} was signed on {1:yyyy-MM-dd HH:mm} UTC{2}' -f $s.What, $s.Signed, $(if ($s.Due -gt [datetime]::MinValue) { '; the next one is due on {0:yyyy-MM-dd HH:mm} UTC' -f $s.Due } else { '' }))) }
    if ($null -ne $ServerGoneSince) {
        $late = @($seen | Where-Object { $_.Signed -gt ([datetime]$ServerGoneSince).ToUniversalTime() } | Sort-Object Signed -Descending)
        if ($late.Count -gt 0) { return (& $stop ('{0} was signed on {1:yyyy-MM-dd HH:mm} UTC, after the day you gave for the loss of its server: the CA works on another server' -f $late[0].What, $late[0].Signed)) }
    }
    $current = @($seen | Where-Object { $_.Due -gt $now.AddDays(-1) } | Sort-Object Signed -Descending)
    foreach ($s in @($current | Where-Object { $_.Box -and $_.Box -ine ($CaHost -split '\.')[0] })) {
        if (-not (Get-ShortNameProof $s.Box).Proven) { return (& $stop ('the CA publishes its CRL under {0} (signed on {1:yyyy-MM-dd HH:mm} UTC), and that server is not proven gone: the CA was moved there' -f $s.Box, $s.Signed)) }
    }
    if ($current.Count -gt 0 -and -not $LastCrlConfirmed) { return (& $stop ('{0} was signed on {1:yyyy-MM-dd HH:mm} UTC and the next one is only due on {2:yyyy-MM-dd HH:mm} UTC, so nothing shows yet that the CA stopped. Wait until that day has passed: a new CRL then means that the CA works on another server. Or run again with -LastCrlConfirmed when you know that the CA was not moved' -f $current[0].What, $current[0].Signed, $current[0].Due)) }
    return (& $stop '')
}
# The certificates of one CA, by thumbprint: those in its Enterprise CA object, and each earlier one that a later one of them names itself
# (the extension "Previous CA certificate hash", 1.3.6.1.4.1.311.21.2, inside the signed certificate) or that has the same name and the
# same key. A name alone is never enough: any certificate can copy it.
function Get-CaCertificateList($Own, $Others) {
    $set = New-Object System.Collections.ArrayList; $rest = New-Object System.Collections.ArrayList
    foreach ($v in $Own) { if ($v -is [byte[]] -and $v.Length -gt 1) { [void]$set.Add((New-Object System.Security.Cryptography.X509Certificates.X509Certificate2 (, $v))) } }
    foreach ($v in $Others) { if ($v -is [byte[]] -and $v.Length -gt 1) { [void]$rest.Add((New-Object System.Security.Cryptography.X509Certificates.X509Certificate2 (, $v))) } }
    do {
        $more = @(foreach ($c in $rest) {
            if (@($set | Where-Object { $_.Thumbprint -eq $c.Thumbprint }).Count -gt 0) { continue }
            foreach ($k in $set) {
                $named = $k.Extensions['1.3.6.1.4.1.311.21.2']
                if (($null -ne $named -and ([BitConverter]::ToString($named.RawData) -replace '-', '') -eq ('0414' + $c.Thumbprint)) -or ($k.Subject -ceq $c.Subject -and $k.GetPublicKeyString() -eq $c.GetPublicKeyString())) { $c; break }
            }
        })
        foreach ($c in $more) { [void]$set.Add($c) }
    } while ($more.Count -gt 0)
    return @($set | ForEach-Object { $_.Thumbprint } | Select-Object -Unique)
}
function Get-Thumb([byte[]]$B) { (New-Object System.Security.Cryptography.X509Certificates.X509Certificate2 (,$B)).Thumbprint }
$want = ($Thumbprint -replace '[^0-9A-Fa-f]', '').ToUpperInvariant()
$nt = [ADSI]('LDAP://CN=NTAuthCertificates,{0}' -f $pks)
# 1. Precheck (read-only).
$vals = @($nt.Properties['cACertificate'] | Where-Object { $_ -is [byte[]] -and $_.Length -gt 1 })
$match = @($vals | Where-Object { (Get-Thumb $_) -eq $want })
Write-Output ('Before: NTAuth holds {0} certificate(s); matching {1}' -f $vals.Count, $match.Count)
if ($match.Count -eq 0) { Exit-Result 0 'Result: nothing to do - the certificate is not in NTAuth (any more).' }
# The CA whose certificate this is must be an Enterprise CA of this forest whose host is proven gone. A certificate that belongs to no
# Enterprise CA object (a third-party or standalone CA put into NTAuth on purpose, a CA that was uninstalled) has no such proof: refused.
# The certificates between an earlier one and the current one are looked for in NTAuth and in the CA's AIA object.
$aia = @(([ADSI]('LDAP://CN=AIA,{0}' -f $pks)).Children)
$holders = @(foreach ($ca in @(([ADSI]('LDAP://CN=Enrollment Services,{0}' -f $pks)).Children)) {
    $name = [string]$ca.Properties['cn'].Value
    $others = New-Object System.Collections.ArrayList; foreach ($v in $vals) { [void]$others.Add($v) }
    foreach ($x in $aia) { if ([string]$x.Properties['cn'].Value -eq $name) { foreach ($v in $x.Properties['cACertificate']) { [void]$others.Add($v) } } }
    if ((Get-CaCertificateList $ca.Properties['cACertificate'] $others) -contains $want) { $ca }
})
if ($holders.Count -eq 0) { Exit-Result 1 ('Result: not fixed - the certificate {0} belongs to no Enterprise CA object of this forest, so nothing proves that its CA is retired (it may be a CA put into NTAuth on purpose, or a CA that was uninstalled properly). Nothing was changed.' -f $want) }
foreach ($hd in $holders) {
    $caName = [string]$hd.Properties['cn'].Value; $caHost = [string]$hd.Properties['dNSHostName'].Value
    $proof = Get-RetirementProof $caHost
    foreach ($l in $proof.Lines) { Write-Output ('Proof ({0}): {1}' -f $caName, $l) }
    if ((Get-CaCertificateList $hd.Properties['cACertificate'] @()) -notcontains $want) { Write-Output ('Proof ({0}): the certificate is an earlier certificate of this CA (a later one names it, or it has the same name and key)' -f $caName) }
    if (-not $proof.Proven) { Exit-Result 1 ('Result: not fixed - it is not proven that the host {0} of {1} is gone (see the lines "Proof:" above): a CA whose host only this computer cannot resolve or reach is not retired. Nothing was changed.' -f $caHost, $caName) }
    $life = Get-SignOfLife $caName $caHost $hd.Properties['cACertificate']
    foreach ($l in $life.Lines) { Write-Output ('Sign of life ({0}): {1}' -f $caName, $l) }
    if ($life.Stop) { Exit-Result 1 ('Result: not fixed - the server of {0} is gone, but that does not prove that the CA is: {1}. Nothing was changed.' -f $caName, $life.Stop) }
}
if (@($nt.Properties['cACertificate']).Count -le $match.Count) { Exit-Result 1 'Result: not fixed - it is the only certificate in NTAuth, and the directory does not accept an empty list. Put the certificate of the CA that stays into NTAuth first (certutil -dspublish -f <its certificate file> NTAuthCA), then run the script again. Nothing was changed.' }
$cert = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2 (,[byte[]]$match[0])
if ($cert.NotAfter -gt (Get-Date) -and -not $NoValidCertificateLeft) { Exit-Result 1 ('Result: not fixed - the CA certificate {0} is valid until {1:yyyy-MM-dd}, so logon certificates the CA issued may still be valid and stop working. Run again with -NoValidCertificateLeft only when you know that no certificate it issued is still valid. Nothing was changed.' -f $want, $cert.NotAfter) }
# 2. Backup: every NTAuth certificate as a file.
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
$i = 0; foreach ($v in $vals) { $i++; [IO.File]::WriteAllBytes((Join-Path $BackupPath ('NTAuth-{0}-{1}.cer' -f $i, (Get-Thumb $v))), [byte[]]$v) }
$mine = Join-Path $BackupPath ('removed-{0}.cer' -f $want); [IO.File]::WriteAllBytes($mine, [byte[]]$match[0])
if (-not (Test-Path -LiteralPath $mine)) { Exit-Result 1 'Result: not fixed - the backup could not be written. Nothing was changed.' }
Write-Output ('Backup: {0} ({1} file(s))' -f $BackupPath, $i)
$undo = "Undo: `$nt = [adsi]'LDAP://CN=NTAuthCertificates,{0}'; `$nt.PutEx(3, 'cACertificate', @(,[byte[]][IO.File]::ReadAllBytes('{1}'))); `$nt.SetInfo()" -f ($pks -replace "'", "''"), ($mine -replace "'", "''")
# 3. Change: one write, which the directory takes as a whole or not at all. After an error, what the list holds then decides.
$refused = ''
foreach ($m in $match) { [void]$nt.PutEx(4, 'cACertificate', @(, [byte[]]$m)) }
try { [void]$nt.SetInfo() } catch { $refused = $_.Exception.Message.Trim() }
$readBack = {
    $now = [ADSI]('LDAP://CN=NTAuthCertificates,{0}' -f $pks); $now.RefreshCache(@('cACertificate'))
    foreach ($v in $now.Properties['cACertificate']) { if ($v -is [byte[]] -and $v.Length -gt 1) { Get-Thumb $v } }
}
if ($refused) {
    try { $held = @(& $readBack) } catch { Exit-Result 2 ('Result: stopped partway - the directory answered the change with an error ({0}) and the list could not be read again. The state before the change is in {1}.' -f $refused, $BackupPath) }
    if ($held -contains $want) { $undo = ''; Exit-Result 1 ('Result: not fixed - the directory did not accept the change: {0} Nothing was changed.' -f $refused) }
}
$changed = $true
# 4. Verify, in the directory itself.
$held = @(& $readBack)
Write-Output ('After: NTAuth holds {0} certificate(s)' -f $held.Count)
if ($held -contains $want) { Exit-Result 2 ('Result: stopped partway - the certificate is still in NTAuth. The state before the change is in {0}.' -f $BackupPath) }
Exit-Result 0 'Result: fixed - NTAuth no longer trusts the retired CA for logon. Clients drop it at their next autoenrolment refresh (certutil -pulse on a client starts one).'
'@
        }
        # BUILD-3 F4 end
        @{
            Id             = 'RP-42'
            Title          = 'Add an Enterprise CA to the Cert Publishers group of another domain of the forest'
            ScriptName     = 'Add-CaToCertPublishers.ps1'
            State          = 'Offerable'
            StateWhy       = ''
            Repairs        = 'ca-not-in-cert-publishers'
            Class          = 'Repair'
            AppliesTo      = @(@{ Category = 'CA'; StatusCode = 'CONFIG_MISMATCH'; Topic = 'CA_NOT_CERT_PUBLISHER' })
            WhyItHappens   = 'Setup adds the CA''s computer account only to the Cert Publishers group of its own domain; the group of every other domain of the forest is changed by hand, or a clean-up removed the CA from it.'
            WhyTheFixWorks = 'Cert Publishers (a domain local group) holds the write right on the userCertificate attribute of that domain''s users and computers; members can come from any domain of the forest.'
            Safety         = 'It adds only the one CA computer account, found by the CA''s host name in its Enrollment Services object and in the global catalog, and writes the current member list to a file first. Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.'
            RightsNeeded   = 'A Domain Admin of the domain whose group changes (or an account delegated to manage that group).'
            WhereToRun     = 'On a domain-joined management computer, in Windows PowerShell 5.1, as that account.'
            Parameters     = @(
                @{ Default = ''; Description = 'The CA''s name (its Enrollment Services object), from the finding, for example Example-Sub-CA3.'; FillFrom = @{ Field = 'Target'; Pattern = '^(.+)$' }; Name = 'CAName'; Required = $true },
                @{ Default = ''; Description = 'The DNS name of the domain whose Cert Publishers group should hold the CA, from the finding, for example corp.example.test.'; FillFrom = @{ Field = 'Message'; Pattern = 'Cert Publishers group of ([A-Za-z0-9.-]+?):' }; Name = 'Domain'; Required = $true },
                @{ Default = '(Join-Path $env:ProgramData (''MSPKI-HealthCheck\Backups\RP-42-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Description = 'Folder for the member list written before the change (created when needed).'; Name = 'BackupPath'; Required = $false }
            )
            HowToVerify    = 'The script ends with "Result: fixed" only when the CA is a member; a second run says "Result: nothing to do". The CA uses the membership after a restart of Certificate Services (or within about 10 hours); then a certificate it issues to a user or computer of that domain is published to the object (no event 80 on the CA).'
            HowToUndo      = 'Run the line the script printed after "Undo:". It removes the CA computer account from that domain''s Cert Publishers group again (only for a test).'
            RiskLevel      = 'Low: the CA gets only the publishing right that every Enterprise CA is meant to have in each domain of the forest.'
            RestartImpact  = 'None: nothing restarts; the CA uses the membership at its next sign-in to the directory (a restart of Certificate Services applies it at once).'
            ProvenOn       = '2026-12-10'
            Proof          = @{ Session = 'NIGHT-3'; Injected = '2026-12-10'; Detected = '2026-12-10'; Fixed = '2026-12-10'; Verified = '2026-12-10'; Undone = '2026-12-10'; UndoHow = 'the fault is the lab baseline (the CA not a member); refused with exit code 1 and nothing changed: a CA name and a domain that do not exist; fixed (exit 0), the health check then showed Pass; the printed undo line run, then the script again (exit 0); a second run said nothing to do (exit 0); restored with the undo line, the member list hash-equal to before; final runs of both accounts equal to the baseline; backup folders for Administrators and SYSTEM only'; Commit = '836d6e87691601dad3128904c42eabf279873e31'; ProvenHash = '546b2334205f556b494ba973556c9e4015a8557409363f5e9cd1d68a8b0215f4'; TextHash = '7e560ba6ab8ec74b21a8bc2f32b399866ba9a85d47e0536e57d19280f6fbc5e0' }
            Script         = @'
<#
Fix: the computer account of an Enterprise CA is not a member of the Cert Publishers group of a domain of the forest, so the CA cannot
publish certificates to the user and computer objects of that domain (it issues them, but the directory copy is missing; event 80 on
the CA) (fix script RP-42). Setup adds the CA only to the Cert Publishers group of its own domain.
Run on a domain-joined management computer in Windows PowerShell 5.1, as an account that may change the group in the target domain
(a Domain Admin of that domain).
Example: .\Add-CaToCertPublishers.ps1 -CAName Example-Sub-CA3 -Domain corp.example.test

Why the fault happens: setup joins the CA's own domain only; the group of another domain was never changed, or a clean-up removed it.
Why the fix works: Cert Publishers (a domain local group) holds the write right on userCertificate of that domain's users and computers
(AdminSDHolder and the default schema security); its members may publish there. Members can come from any domain of the forest.
Safety: it adds only the one CA computer account, found by the CA's host name in the Enrollment Services object and the global catalog;
it writes the current member list to a file first. The CA uses the new membership after its next logon to the directory (restart of
Certificate Services, or the next ticket renewal within about 10 hours).
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the member list before the change is in
the backup folder the script printed, and the printed undo line removes the member again).
Undo: the script prints the exact command at the end ("Undo: ..."): it removes the CA's computer account from the group again.
#>
[CmdletBinding()]
param(
    # The CA's name (its Enrollment Services object), from the finding.
    [Parameter(Mandatory = $true)][string]$CAName,
    # The DNS name of the domain whose Cert Publishers group should hold the CA, from the finding.
    [Parameter(Mandatory = $true)][string]$Domain,
    # Folder for the member list written before the change (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-42-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))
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
# CA names in directory paths (RFC 4514): a name is escaped before it goes into a path, so a CA whose name holds a
# comma, a plus sign or another special character is found under its own name, never under another one.
function ConvertTo-RdnValue([string]$Value) {
    $sb = New-Object System.Text.StringBuilder
    for ($i = 0; $i -lt $Value.Length; $i++) {
        $ch = $Value[$i]
        if ('\,+"<>;='.IndexOf($ch) -ge 0 -or ($i -eq 0 -and ($ch -eq '#' -or $ch -eq ' ')) -or ($i -eq $Value.Length - 1 -and $ch -eq ' ')) { [void]$sb.Append('\') }
        [void]$sb.Append($ch)
    }
    return $sb.ToString()
}
# A value inside a directory search filter (RFC 4515).
function ConvertTo-FilterValue([string]$Value) {
    $sb = New-Object System.Text.StringBuilder
    foreach ($ch in $Value.ToCharArray()) { if ('\*()'.IndexOf($ch) -ge 0 -or $ch -eq [char]0) { [void]$sb.AppendFormat('\{0:x2}', [int]$ch) } else { [void]$sb.Append($ch) } }
    return $sb.ToString()
}
$cfg = [string]([ADSI]'LDAP://RootDSE').Properties['configurationNamingContext'][0]
# 1. Precheck (read-only): the CA, its host, its computer account, the group.
$caPath = 'LDAP://' + ('CN={0},CN=Enrollment Services,CN=Public Key Services,CN=Services,{1}' -f (ConvertTo-RdnValue $CAName), $cfg).Replace('/', '\/')
if (-not [ADSI]::Exists($caPath)) { Exit-Result 1 ('Result: not fixed - no Enterprise CA named {0} in this forest (use the CA name from the finding). Nothing was changed.' -f $CAName) }
$caHost = [string]([ADSI]$caPath).Properties['dNSHostName'].Value
if (-not $caHost) { Exit-Result 1 'Result: not fixed - the CA object names no host, so its computer account cannot be found. Nothing was changed.' }
# The whole global catalog (every tree of the forest, not only the forest root domain's subtree).
$gc = [DirectoryServices.ActiveDirectory.Forest]::GetCurrentForest().FindGlobalCatalog().GetDirectorySearcher()
$gc.Filter = '(&(objectCategory=computer)(dNSHostName={0}))' -f (ConvertTo-FilterValue $caHost)
[void]$gc.PropertiesToLoad.AddRange(@('distinguishedName', 'objectSid'))
$hits = @($gc.FindAll())
if ($hits.Count -ne 1) { Exit-Result 1 ('Result: not fixed - {0} computer account(s) found for {1} in the global catalog (expected 1). Nothing was changed.' -f $hits.Count, $caHost) }
$caDn = [string]$hits[0].Properties['distinguishedname'][0]
$caSid = (New-Object Security.Principal.SecurityIdentifier([byte[]]$hits[0].Properties['objectsid'][0], 0)).Value
$domSidBytes = $null
try { $domSidBytes = [byte[]](([ADSI]('LDAP://{0}' -f $Domain)).Properties['objectSid'].Value) } catch { $domSidBytes = $null }
if ($null -eq $domSidBytes) { Exit-Result 1 ('Result: not fixed - the domain {0} could not be read (use the DNS name of a domain of this forest, from the finding). Nothing was changed.' -f $Domain) }
$domSid = (New-Object Security.Principal.SecurityIdentifier($domSidBytes, 0)).Value
$groupPath = 'LDAP://{0}/<SID={1}-517>' -f $Domain, $domSid
$group = [ADSI]$groupPath
$members = @($group.Properties['member'] | ForEach-Object { [string]$_ })
Write-Output ('Before: CA {0} on {1} = {2}; {3}\Cert Publishers has {4} member(s); the CA is a member: {5}' -f $CAName, $caHost, $caDn, $Domain, $members.Count, ($members -contains $caDn))
if ($members -contains $caDn) { Exit-Result 0 'Result: nothing to do - the CA is already a member.' }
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
$file = Join-Path $BackupPath ('CertPublishers-{0}-before.txt' -f $Domain)
Set-Content -Path $file -Value $members -Encoding UTF8
if (-not (Test-Path -LiteralPath $file)) { Exit-Result 1 'Result: not fixed - the backup could not be written; nothing was changed.' }
Write-Output ('Backup: {0}' -f $file)
# 3. Change.
$undo = 'Undo: ([ADSI]''{0}'').Remove(''LDAP://<SID={1}>'')' -f $groupPath, $caSid
$changed = $true
$group.Add(('LDAP://<SID={0}>' -f $caSid))
# 4. Verify.
$group.RefreshCache(@('member'))
$after = @($group.Properties['member'] | ForEach-Object { [string]$_ })
Write-Output ('After: {0}\Cert Publishers has {1} member(s)' -f $Domain, $after.Count)
if ($after -notcontains $caDn) { Exit-Result 2 ('Result: stopped partway - the CA is still not a member after the change. The member list before the change is in {0}.' -f $file) }
Exit-Result 0 ('Result: fixed - {0} may publish certificates to the objects of {1}. It uses the membership after a restart of Certificate Services on {2} (or within about 10 hours).' -f $CAName, $Domain, $caHost)
'@
        },
        @{
            Id             = 'RP-45'
            Title          = 'Make a domain member take its time from the domain hierarchy again'
            ScriptName     = 'Fix-MemberTimeSource.ps1'
            State          = 'UnderRevision'
            StateWhy       = 'Not offered: no check finds this fault yet (a member computer that follows a time source set by hand), so there is no finding to offer the script on.'
            Repairs        = 'member-time-source-manual'
            Class          = 'Repair'
            AppliesTo      = @()
            WhyItHappens   = 'Someone ran "w32tm /config /manualpeerlist:... /syncfromflags:manual" on the member (copied from the steps for the forest root PDC emulator, or to work around a time problem), or an image carried that setting.'
            WhyTheFixWorks = 'With /syncfromflags:DOMHIER the Windows Time service (type NT5DS) takes its time from a domain controller of its domain, which follows the forest''s time hierarchy, as Microsoft documents for every domain member.'
            Safety         = 'It changes only the local Windows Time configuration of this member, after exporting the W32Time registry key; it refuses on a domain controller and when Group Policy sets the time source; it never sets the clock by hand. Exit code 0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway.'
            RightsNeeded   = 'Local administrator on the member.'
            WhereToRun     = 'On the member named in the finding (never on a domain controller), in an elevated Windows PowerShell 5.1 window.'
            Parameters     = @(
                @{ Default = '(Join-Path $env:ProgramData (''MSPKI-HealthCheck\Backups\RP-45-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Description = 'Folder for the export of the W32Time registry key (created when needed).'; Name = 'BackupPath'; Required = $false },
                @{ Default = '60'; Description = 'How long to wait for the first synchronisation with a domain controller, in seconds.'; Name = 'TimeoutSeconds'; Required = $false }
            )
            HowToVerify    = 'The script ends with "Result: fixed" only when the time source is a domain controller of the computer''s domain; a second run says "Result: nothing to do". Also: w32tm /query /source, and w32tm /stripchart /computer:<domain controller> /samples:3.'
            HowToUndo      = 'Run the line the script printed after "Undo:": it imports the saved time service settings and tells the service to read them; only for a test.'
            RiskLevel      = 'Low: the member follows the time of its domain controllers, as Microsoft documents for every member; the clock is never set by hand.'
            RestartImpact  = 'None: the Windows Time service reads the new setting at once (w32tm /config /update); nothing restarts.'
            ProvenOn       = '2026-12-05'
            Proof          = @{ Session = 'FIX-6'; Injected = '2026-12-05'; Detected = 'not detected: no check yet (B4-17)'; Fixed = '2026-12-05'; Verified = '2026-12-05'; Undone = '2026-12-05'; UndoHow = 'on a member: the printed undo line put the manual peer back (Type NTP), then the script again; a second run said nothing to do; the source after the fix is a domain controller of the domain'; History = 'No check of the product finds this fault yet (docs/SCENARIOS.md section 2.3, B4-17): the script returns once a check finds a member that follows a manual time source and the cycle is proven again. NIGHT-3 (owner decision F11-2): the script now follows the exit-code convention; that alone does not change the state.' }
            Script         = @'
<#
Fix: a domain member (here a CA host or another PKI server) takes its time from a manually set NTP server instead of the domain
hierarchy, so its clock can drift away from the domain controllers': Kerberos fails beyond 5 minutes, and a CA stamps certificates and
CRLs with a wrong time (fix script RP-45).
Run on the member computer named in the finding (never on a domain controller), in an elevated Windows PowerShell 5.1 window.
Example: .\Fix-MemberTimeSource.ps1

Why the fault happens: someone ran "w32tm /config /manualpeerlist:... /syncfromflags:manual" on the member (copied from the steps for
the forest root PDC emulator, or to work around a time problem), or an image carried that setting.
Why the fix works: with /syncfromflags:DOMHIER the Windows Time service (type NT5DS) takes its time from a domain controller of its
domain, which follows the forest's time hierarchy, as Microsoft documents for every domain member.
Safety: it changes only the local Windows Time configuration of this member, after exporting the W32Time registry key; it refuses on a
domain controller and when Group Policy sets the time source (then fix the GPO). It never sets the clock by hand.
Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the state before the change is in the
printed backup folder).
Undo: the script prints the exact command at the end ("Undo: reg import ..."): it puts the saved time settings back.
#>
[CmdletBinding()]
param(
    # Folder for the export of the W32Time registry key (created when needed).
    [string]$BackupPath = (Join-Path $env:ProgramData ('MSPKI-HealthCheck\Backups\RP-45-{0:yyyyMMdd-HHmmss}' -f (Get-Date))),
    # How long to wait for the first synchronisation with a domain controller, in seconds.
    [int]$TimeoutSeconds = 60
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
$cs = Get-CimInstance Win32_ComputerSystem
$role = $cs.DomainRole
if ($role -ge 4) { Exit-Result 1 'Result: not fixed - this computer is a domain controller; this script is for members only (the DC time hierarchy has its own steps). Nothing was changed.' }
if ($role -notin 1, 3) { Exit-Result 1 'Result: not fixed - this computer is not a domain member. Nothing was changed.' }
$pol = Get-ItemProperty -Path 'HKLM:\SOFTWARE\Policies\Microsoft\W32Time\Parameters' -ErrorAction SilentlyContinue
if ($pol -and $pol.Type) { Exit-Result 1 ('Result: not fixed - Group Policy sets the time source of this computer (Type={0}, NtpServer={1}); change the GPO (gpresult /h shows which one). Nothing was changed.' -f $pol.Type, $pol.NtpServer) }
$par = Get-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Services\W32Time\Parameters'
# The domain controllers of this computer's domain, from their DNS locator records (no directory sign-in needed).
$dcs = @(Resolve-DnsName -Name ('_ldap._tcp.dc._msdcs.{0}' -f $cs.Domain) -Type SRV -DnsOnly -ErrorAction Stop | Where-Object { $_.Type -eq 'SRV' } | ForEach-Object { ([string]$_.NameTarget).TrimEnd('.').ToLowerInvariant() } | Sort-Object -Unique)
if ($dcs.Count -eq 0) { Exit-Result 1 ('Result: not fixed - no domain controller of {0} found in DNS. Nothing was changed.' -f $cs.Domain) }
function Get-Source { ([string](& w32tm.exe /query /source)).Trim() }
$src = Get-Source
$srcHost = ($src -split ',')[0].Trim().ToLowerInvariant()
$fromDc = ($dcs -contains $srcHost) -or (@($dcs | Where-Object { $_.Split('.')[0] -eq $srcHost }).Count -gt 0)
Write-Output ('Before: Type={0}; NtpServer={1}; source now: {2} (a domain controller of this domain: {3})' -f $par.Type, $par.NtpServer, $src, $fromDc)
if ($par.Type -eq 'NT5DS' -and $fromDc) { Exit-Result 0 'Result: nothing to do - this member follows the domain hierarchy.' }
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
$file = Join-Path $BackupPath 'W32Time-before.reg'
& reg.exe export 'HKLM\SYSTEM\CurrentControlSet\Services\W32Time' $file /y | Out-Null
if (-not (Test-Path -LiteralPath $file)) { Exit-Result 1 'Result: not fixed - the registry export failed. Nothing was changed.' }
Write-Output ('Backup: {0}' -f $file)
$undo = 'Undo: reg import "{0}"; w32tm /config /update; w32tm /resync' -f $file
# 3. Change.
$changed = $true
& w32tm.exe /config /syncfromflags:DOMHIER /update | Out-Null
& w32tm.exe /resync /rediscover | Out-Null
# 4. Verify.
$deadline = (Get-Date).AddSeconds($TimeoutSeconds)
do {
    Start-Sleep -Seconds 3
    $src = Get-Source; $srcHost = ($src -split ',')[0].Trim().ToLowerInvariant()
    $fromDc = ($dcs -contains $srcHost) -or (@($dcs | Where-Object { $_.Split('.')[0] -eq $srcHost }).Count -gt 0)
} until ($fromDc -or (Get-Date) -gt $deadline)
$type = (Get-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Services\W32Time\Parameters').Type
Write-Output ('After: Type={0}; source now: {1}' -f $type, $src)
if ($type -ne 'NT5DS' -or -not $fromDc) { Exit-Result 2 ('Result: stopped partway - the member does not take its time from a domain controller yet (check that UDP 123 to the domain controllers is open: w32tm /stripchart /computer:<DC> /samples:3). The state before the change is in {0}.' -f $BackupPath) }
$off = @(& w32tm.exe /stripchart /computer:$srcHost /samples:1 /dataonly 2>$null | Where-Object { $_ -match ',\s*[+-]' } | Select-Object -Last 1)
if ($off.Count) { Write-Output ('Offset to {0}: {1}' -f $srcHost, ($off[0] -split ',')[1].Trim()) }
Exit-Result 0 ('Result: fixed - this member takes its time from the domain controller {0}.' -f $srcHost)
'@
        }
    )
}
