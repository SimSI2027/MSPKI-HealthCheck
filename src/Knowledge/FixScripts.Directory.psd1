# "Copy fix script" catalog: Active Directory (NTAuth, AIA, templates, CRLs in AD). DATA ONLY (REQUIREMENTS section 11.1, FS-01 to FS-05). Read with Import-PowerShellDataFile by
# src/Model/FixScripts.ps1; the product never runs a Script value (hard rule 1): it is shown and copied, and the user reviews and runs it.
# Copied from docs/REMEDIATION-PLAYBOOK.md ("Tested fix scripts", each proven in the lab by inject, fix, verify and rollback); the
# scripts are not rewritten. Generic names only. An empty field is one the playbook does not have (listed in docs/PROGRESS.md, FIX-3).
# AppliesTo: the findings the playbook entry names (status code, diagnosis topic, finding category, message); empty when that is not clear.
@{
    Entries = @(
        @{
            Id             = 'RP-04'
            Title          = 'Remove a leftover CA certificate of an earlier installation from NTAuth'
            ScriptName     = 'Fix-NtAuthLeftover.ps1'
            Offerable      = $false
            NotOfferableWhy = 'Being completed and proven again in session FIX-4 (B1-B5): not offered until every field is filled and the lab proof is recorded.'
            AppliesTo      = @(
                @{ StatusCode = 'CONFIG_MISMATCH'; MessageLike = 'A generation of * is in NTAuth but not in the AIA container*' },
                @{ StatusCode = 'CONFIG_MISMATCH'; MessageLike = '* is in NTAuth but not in the AIA container: a leftover of an earlier installation*' }
            )
            WhyItHappens   = 'a CA was reinstalled with a new key; AIA was cleaned, NTAuth was not. The old certificate stays trusted for sign-in with certificates (smart card, PKINIT, client authentication) although no CA signs with that key any more.'
            WhyTheFixWorks = 'removing only that one value leaves every current CA certificate in NTAuth; computers drop it at their next policy refresh.'
            RightsNeeded   = 'Any domain-joined computer, Enterprise Admin. `-Thumbprint` is the leftover certificate named in the finding.'
            WhereToRun     = 'Run on a domain-joined computer as an Enterprise Admin, in Windows PowerShell 5.1.'
            Parameters     = @(
                @{ Name = 'Thumbprint'; Required = $true; Default = ''; Description = 'the leftover certificate named in the finding' },
                @{ Name = 'BackupFolder'; Required = $false; Default = '(Join-Path $env:TEMP (''NtAuthFix-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Description = '' }
            )
            HowToVerify    = 'Bind again and list the values: the current CA certificate and the root are still there, the leftover is not; product run: the warning is gone, new Pass "Every CA certificate in NTAuth that has not expired (2) is also in AIA", one generation of the CA is listed, for both accounts.'
            HowToUndo      = 'certutil -dspublish -f <the saved .cer file> NTAuthCA'
            RiskLevel      = 'Medium to High'
            RestartImpact  = 'No restart; computers pick it up at their next policy refresh.'
            ProvenOn       = '2026-11-30 (NIGHT-1)'
            Proof          = $null
            Script         = @'
<#
Fix: NTAuthCertificates holds a CA certificate of an earlier installation that no CA uses any more (scenario S-06, playbook RP-04).
Run on a domain-joined computer as an Enterprise Admin, in Windows PowerShell 5.1. Changes one forest-wide AD object.

Why the fault happens: a CA was reinstalled with a new key; AIA was cleaned, NTAuth was not. The old certificate stays trusted for
sign-in with certificates (smart card, PKINIT, client authentication) although no CA signs with that key any more.
Why the fix works: removing only that one value leaves every current CA certificate in NTAuth; computers drop it at their next policy
refresh.
Undo: certutil -dspublish -f <the saved .cer file> NTAuthCA
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][ValidatePattern('^[0-9A-Fa-f]{40}$')][string]$Thumbprint,
    [string]$BackupFolder = (Join-Path $env:TEMP ('NtAuthFix-{0:yyyyMMdd-HHmmss}' -f (Get-Date)))
)
$ErrorActionPreference = 'Stop'
$cfg = [string]([ADSI]'LDAP://RootDSE').Properties['configurationNamingContext'][0]
$dn = 'CN=NTAuthCertificates,CN=Public Key Services,CN=Services,{0}' -f $cfg
$o = [ADSI]('LDAP://' + $dn)
# 1. Precheck (read-only): exactly one value with that thumbprint, and it is not a certificate an Enterprise CA object carries.
$vals = @($o.Properties['cACertificate'])
$match = @($vals | Where-Object { (New-Object System.Security.Cryptography.X509Certificates.X509Certificate2(,[byte[]]$_)).Thumbprint -eq $Thumbprint.ToUpperInvariant() })
if ($match.Count -eq 0) { Write-Output 'That certificate is not in NTAuthCertificates: nothing to do.'; return }
if ($match.Count -gt 1) { throw 'More than one value has that thumbprint: stopping, check by hand.' }
$es = [ADSI]('LDAP://CN=Enrollment Services,CN=Public Key Services,CN=Services,{0}' -f $cfg)
foreach ($ca in $es.Children) {
    foreach ($c in @($ca.Properties['cACertificate'])) {
        if ((New-Object System.Security.Cryptography.X509Certificates.X509Certificate2(,[byte[]]$c)).Thumbprint -eq $Thumbprint.ToUpperInvariant()) { throw ('{0} still carries this certificate: it is not a leftover. Stopping.' -f $ca.Name) }
    }
}
# 2. Backup: every NTAuth value as a .cer file.
New-Item -ItemType Directory -Path $BackupFolder -Force | Out-Null
foreach ($v in $vals) { $x = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2(,[byte[]]$v); [IO.File]::WriteAllBytes((Join-Path $BackupFolder ('ntauth-{0}.cer' -f $x.Thumbprint)), [byte[]]$v) }
if (-not (Test-Path (Join-Path $BackupFolder ('ntauth-{0}.cer' -f $Thumbprint.ToUpperInvariant())))) { throw 'Backup not written: stopping before any change.' }
Write-Output ('Backup of {0} value(s) written to {1}' -f $vals.Count, $BackupFolder)
# 3. Change: remove that one value.
[void]$o.Properties['cACertificate'].Remove($match[0])
$o.CommitChanges()
# 4. Verify: re-read; the value is gone and the others are still there.
$o2 = [ADSI]('LDAP://' + $dn)
$left = @($o2.Properties['cACertificate'] | ForEach-Object { (New-Object System.Security.Cryptography.X509Certificates.X509Certificate2(,[byte[]]$_)).Thumbprint })
Write-Output ('NTAuthCertificates now holds {0} value(s): {1}' -f $left.Count, ($left -join ', '))
if ($left -contains $Thumbprint.ToUpperInvariant()) { throw 'The value is still there.' }
'@
        },
        @{
            Id             = 'RP-10'
            Title          = 'A CA certificate missing from NTAuth'
            ScriptName     = 'Fix-NtAuthMissing.ps1'
            Offerable      = $false
            NotOfferableWhy = 'Being completed and proven again in session FIX-4 (B1-B5): not offered until every field is filled and the lab proof is recorded.'
            AppliesTo      = @()
            WhyItHappens   = 'the value was removed by a cleanup, or the CA certificate was renewed and the new one never published (an Enterprise CA publishes it at install and renewal only when the account has the rights).'
            WhyTheFixWorks = 'certutil -dspublish adds exactly that certificate to the object; domain controllers and clients pick it up at their next policy refresh (about 8 hours, or gpupdate /force; certutil -pulse on a client).'
            RightsNeeded   = 'Any domain-joined computer, Enterprise Admin. `-CertificateFile` = the CA certificate named in the finding (export it from the CA or AIA).'
            WhereToRun     = 'Run on a domain-joined computer as an Enterprise Admin, in Windows PowerShell 5.1.'
            Parameters     = @(
                @{ Name = 'CertificateFile'; Required = $true; Default = ''; Description = 'the CA certificate named in the finding (export it from the CA or AIA)' },
                @{ Name = 'BackupFolder'; Required = $false; Default = '(Join-Path $env:TEMP (''NtAuthAdd-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Description = '' }
            )
            HowToVerify    = ''
            HowToUndo      = 'certutil -viewdelstore "ldap:///CN=NTAuthCertificates,CN=Public Key Services,CN=Services,<config DN>?cACertificate?base?objectClass=certificationAuthority" (select that certificate) - only for a test.'
            RiskLevel      = ''
            RestartImpact  = ''
            ProvenOn       = '2026-11-30 (NIGHT-1)'
            Proof          = $null
            Script         = @'
<#
Fix: the current certificate of an issuing CA is missing from NTAuthCertificates, so domain controllers reject sign-in with certificates it
issues (smart card, PKINIT, Windows Hello for Business certificate trust, 802.1X with certificate mapping).
Run on a domain-joined computer as an Enterprise Admin, in Windows PowerShell 5.1. Adds one value to a forest-wide AD object.

Why the fault happens: the value was removed by a cleanup, or the CA certificate was renewed and the new one never published (an Enterprise
CA publishes it at install and renewal only when the account has the rights).
Why the fix works: certutil -dspublish adds exactly that certificate to the object; domain controllers and clients pick it up at their next
policy refresh (about 8 hours, or gpupdate /force; certutil -pulse on a client).
Undo: certutil -viewdelstore "ldap:///CN=NTAuthCertificates,CN=Public Key Services,CN=Services,<config DN>?cACertificate?base?objectClass=certificationAuthority"
(select that certificate) - only for a test.
#>
[CmdletBinding()]
param([Parameter(Mandatory = $true)][string]$CertificateFile,
    [string]$BackupFolder = (Join-Path $env:TEMP ('NtAuthAdd-{0:yyyyMMdd-HHmmss}' -f (Get-Date))))
$ErrorActionPreference = 'Stop'
$cert = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2($CertificateFile)
$cfg = [string]([ADSI]'LDAP://RootDSE').Properties['configurationNamingContext'][0]
$o = [ADSI]('LDAP://CN=NTAuthCertificates,CN=Public Key Services,CN=Services,{0}' -f $cfg)
# 1. Precheck (read-only): not there yet; the file is a CA certificate that an Enterprise CA object carries.
$tps = @($o.Properties['cACertificate'] | ForEach-Object { (New-Object System.Security.Cryptography.X509Certificates.X509Certificate2(,[byte[]]$_)).Thumbprint })
if ($tps -contains $cert.Thumbprint) { Write-Output 'The certificate is already in NTAuthCertificates: nothing to do.'; return }
$bc = $cert.Extensions | Where-Object { $_.Oid.Value -eq '2.5.29.19' }
if ($null -eq $bc -or -not ([System.Security.Cryptography.X509Certificates.X509BasicConstraintsExtension]$bc).CertificateAuthority) { throw 'The file is not a CA certificate: stopping.' }
# 2. Backup: the current values.
New-Item -ItemType Directory -Path $BackupFolder -Force | Out-Null
foreach ($v in @($o.Properties['cACertificate'])) { $x = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2(,[byte[]]$v); [IO.File]::WriteAllBytes((Join-Path $BackupFolder ('ntauth-{0}.cer' -f $x.Thumbprint)), [byte[]]$v) }
Write-Output ('Backup of {0} value(s) written to {1}' -f $tps.Count, $BackupFolder)
# 3. Change.
certutil -dspublish -f $CertificateFile NTAuthCA | Select-Object -Last 1 | Write-Output
# 4. Verify.
$o2 = [ADSI]('LDAP://CN=NTAuthCertificates,CN=Public Key Services,CN=Services,{0}' -f $cfg)
$now = @($o2.Properties['cACertificate'] | ForEach-Object { (New-Object System.Security.Cryptography.X509Certificates.X509Certificate2(,[byte[]]$_)).Thumbprint })
Write-Output ('NTAuthCertificates now holds {0} value(s); added certificate present: {1}' -f $now.Count, ($now -contains $cert.Thumbprint))
if ($now -notcontains $cert.Thumbprint) { throw 'The certificate was not added.' }
'@
        },
        @{
            Id             = 'RP-11'
            Title          = 'A CA certificate missing from its AIA object'
            ScriptName     = 'Fix-AiaMissing.ps1'
            Offerable      = $false
            NotOfferableWhy = 'Being completed and proven again in session FIX-4 (B1-B5): not offered until every field is filled and the lab proof is recorded.'
            AppliesTo      = @(
                @{ MessageLike = 'The current certificate of * is in NTAuth but not in the AIA container*' },
                @{ Topic = 'AD_CA_CERT_NOT_PUBLISHED' }
            )
            WhyItHappens   = 'a cleanup removed the value, or a renewed CA certificate was never published (the CA publishes at install and renewal only when the account has the rights).'
            WhyTheFixWorks = 'certutil -dspublish with the type SubCA (an issuing CA) or RootCA (a root) writes exactly that certificate to the CA''s AIA object (and, for RootCA, to Certification Authorities); nothing else changes.'
            RightsNeeded   = 'Any domain-joined computer, Enterprise Admin. `-CertificateFile` = the CA certificate; `-Kind SubCA` or `RootCA`.'
            WhereToRun     = 'Run on a domain-joined computer as an Enterprise Admin (or with write rights on that AIA object), in Windows PowerShell 5.1.'
            Parameters     = @(
                @{ Name = 'CertificateFile'; Required = $true; Default = ''; Description = 'the CA certificate' },
                @{ Name = 'Kind'; Required = $false; Default = '''SubCA'''; Description = 'SubCA or RootCA' },
                @{ Name = 'BackupFolder'; Required = $false; Default = '(Join-Path $env:TEMP (''AiaAdd-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Description = '' }
            )
            HowToVerify    = ''
            HowToUndo      = 'remove that value from the AIA object again (only for a test).'
            RiskLevel      = ''
            RestartImpact  = ''
            ProvenOn       = '2026-11-30 (NIGHT-1)'
            Proof          = $null
            Script         = @'
<#
Fix: the current certificate of a CA is missing from its object in the AIA container (CN=<CA>,CN=AIA,CN=Public Key Services), so clients
that build chains from LDAP (and the CA's own ldap:///...CN=AIA... addresses) cannot find the issuer certificate.
Run on a domain-joined computer as an Enterprise Admin (or with write rights on that AIA object), in Windows PowerShell 5.1.

Why the fault happens: a cleanup removed the value, or a renewed CA certificate was never published (the CA publishes at install and
renewal only when the account has the rights).
Why the fix works: certutil -dspublish with the type SubCA (an issuing CA) or RootCA (a root) writes exactly that certificate to the CA's
AIA object (and, for RootCA, to Certification Authorities); nothing else changes.
Undo: remove that value from the AIA object again (only for a test).
#>
[CmdletBinding()]
param([Parameter(Mandatory = $true)][string]$CertificateFile, [ValidateSet('SubCA', 'RootCA')][string]$Kind = 'SubCA',
    [string]$BackupFolder = (Join-Path $env:TEMP ('AiaAdd-{0:yyyyMMdd-HHmmss}' -f (Get-Date))))
$ErrorActionPreference = 'Stop'
$cert = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2($CertificateFile)
$cfg = [string]([ADSI]'LDAP://RootDSE').Properties['configurationNamingContext'][0]
$cn = ($cert.GetNameInfo([System.Security.Cryptography.X509Certificates.X509NameType]::SimpleName, $false))
$dn = 'CN={0},CN=AIA,CN=Public Key Services,CN=Services,{1}' -f $cn, $cfg
# 1. Precheck (read-only).
$exists = [ADSI]::Exists('LDAP://' + $dn)
$tps = @(); if ($exists) { $tps = @(([ADSI]('LDAP://' + $dn)).Properties['cACertificate'] | ForEach-Object { (New-Object System.Security.Cryptography.X509Certificates.X509Certificate2(,[byte[]]$_)).Thumbprint }) }
Write-Output ('Before: AIA object {0} exists: {1}; values: {2}' -f $cn, $exists, ($tps -join ', '))
if ($tps -contains $cert.Thumbprint) { Write-Output 'The certificate is already in its AIA object: nothing to do.'; return }
# 2. Backup.
New-Item -ItemType Directory -Path $BackupFolder -Force | Out-Null
if ($exists) { foreach ($v in @(([ADSI]('LDAP://' + $dn)).Properties['cACertificate'])) { $x = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2(,[byte[]]$v); [IO.File]::WriteAllBytes((Join-Path $BackupFolder ('aia-{0}.cer' -f $x.Thumbprint)), [byte[]]$v) } }
('AIA object existed: {0}; values: {1}' -f $exists, ($tps -join ', ')) | Out-File (Join-Path $BackupFolder 'aia-before.txt')
Write-Output ('Backup written to {0}' -f $BackupFolder)
# 3. Change.
certutil -dspublish -f $CertificateFile $Kind | Select-Object -Last 1 | Write-Output
# 4. Verify.
$now = @(([ADSI]('LDAP://' + $dn)).Properties['cACertificate'] | ForEach-Object { (New-Object System.Security.Cryptography.X509Certificates.X509Certificate2(,[byte[]]$_)).Thumbprint })
Write-Output ('After: values {0}' -f ($now -join ', '))
if ($now -notcontains $cert.Thumbprint) { throw 'The certificate was not added.' }
'@
        },
        @{
            Id             = 'RP-12'
            Title          = 'A published template name without a template object'
            ScriptName     = 'Fix-TemplateNameWithoutObject.ps1'
            Offerable      = $false
            NotOfferableWhy = 'Being completed and proven again in session FIX-4 (B1-B5): not offered until every field is filled and the lab proof is recorded.'
            AppliesTo      = @()
            WhyItHappens   = 'the template object was deleted (or renamed) in AD while the CA kept its name in the list, or a name was typed by hand.'
            WhyTheFixWorks = 'removing exactly that name from the list makes AD and the CA agree again; the CA reloads its list within minutes. The same change is "Certificate Templates > Delete" in the CA console.'
            RightsNeeded   = 'Any domain-joined computer, Enterprise Admin. `-CaName` and `-TemplateName` from the finding.'
            WhereToRun     = 'Run on a domain-joined computer as an Enterprise Admin (or with write rights on that Enrollment Services object), in Windows PowerShell 5.1.'
            Parameters     = @(
                @{ Name = 'CaName'; Required = $true; Default = ''; Description = 'from the finding' },
                @{ Name = 'TemplateName'; Required = $true; Default = ''; Description = 'from the finding' },
                @{ Name = 'BackupFolder'; Required = $false; Default = '(Join-Path $env:TEMP (''TplNameFix-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Description = '' }
            )
            HowToVerify    = ''
            HowToUndo      = 'add the name back to certificateTemplates (only for a test).'
            RiskLevel      = ''
            RestartImpact  = ''
            ProvenOn       = '2026-11-30 (NIGHT-1)'
            Proof          = $null
            Script         = @'
<#
Fix: an Enterprise CA's list of templates to issue (certificateTemplates on its Enrollment Services object) names a template that has no
template object in AD. Clients cannot enroll for it and the CA cannot issue it; it is noise that hides real changes.
Run on a domain-joined computer as an Enterprise Admin (or with write rights on that Enrollment Services object), in Windows PowerShell 5.1.

Why the fault happens: the template object was deleted (or renamed) in AD while the CA kept its name in the list, or a name was typed by hand.
Why the fix works: removing exactly that name from the list makes AD and the CA agree again; the CA reloads its list within minutes. The same
change is "Certificate Templates > Delete" in the CA console.
Undo: add the name back to certificateTemplates (only for a test).
#>
[CmdletBinding()]
param([Parameter(Mandatory = $true)][string]$CaName, [Parameter(Mandatory = $true)][string]$TemplateName,
    [string]$BackupFolder = (Join-Path $env:TEMP ('TplNameFix-{0:yyyyMMdd-HHmmss}' -f (Get-Date))))
$ErrorActionPreference = 'Stop'
$cfg = [string]([ADSI]'LDAP://RootDSE').Properties['configurationNamingContext'][0]
$es = [ADSI]('LDAP://CN={0},CN=Enrollment Services,CN=Public Key Services,CN=Services,{1}' -f $CaName, $cfg)
$list = @($es.Properties['certificateTemplates'] | ForEach-Object { [string]$_ })
# 1. Precheck (read-only): the name is in the list and no template object of that name exists.
if ($list -notcontains $TemplateName) { Write-Output ('{0} does not list {1}: nothing to do.' -f $CaName, $TemplateName); return }
if ([ADSI]::Exists(('LDAP://CN={0},CN=Certificate Templates,CN=Public Key Services,CN=Services,{1}' -f $TemplateName, $cfg))) { throw ('A template object {0} exists: this is not a name without an object. Stopping.' -f $TemplateName) }
# 2. Backup.
New-Item -ItemType Directory -Path $BackupFolder -Force | Out-Null
$list | Out-File (Join-Path $BackupFolder 'certificateTemplates-before.txt')
Write-Output ('Backup of {0} name(s) written to {1}' -f $list.Count, $BackupFolder)
# 3. Change.
[void]$es.Properties['certificateTemplates'].Remove($TemplateName)
$es.CommitChanges()
# 4. Verify.
$now = @(([ADSI]$es.Path).Properties['certificateTemplates'] | ForEach-Object { [string]$_ })
Write-Output ('{0} now lists {1} template(s); {2} present: {3}' -f $CaName, $now.Count, $TemplateName, ($now -contains $TemplateName))
'@
        },
        @{
            Id             = 'RP-13'
            Title          = 'A stale CRL in Active Directory'
            ScriptName     = 'Fix-StaleCrlInAd.ps1'
            Offerable      = $false
            NotOfferableWhy = 'Being completed and proven again in session FIX-4 (B1-B5): not offered until every field is filled and the lab proof is recorded.'
            AppliesTo      = @()
            WhyItHappens   = 'publication to AD failed (the CA could not reach a domain controller, rights on the CDP object, replication), or an old CRL was written back by hand or by a restore.'
            WhyTheFixWorks = 'the CA''s current CRL files in CertEnroll are what it last signed; certutil -dspublish writes exactly those bytes into the CA''s CDP object, without making a new CRL.'
            RightsNeeded   = 'An admin workstation (or the CA host), local administrator on the CA host and Enterprise Admin. `-CaHost`, `-CaName`.'
            WhereToRun     = 'Run on an admin workstation or the CA host, in Windows PowerShell 5.1, as an account that is local administrator on the CA host (it reads the CertEnroll folder over the admin share) and may write the CA''s CDP object in AD (Enterprise Admins).'
            Parameters     = @(
                @{ Name = 'CaHost'; Required = $true; Default = ''; Description = '' },
                @{ Name = 'CaName'; Required = $true; Default = ''; Description = '' },
                @{ Name = 'BackupFolder'; Required = $false; Default = '(Join-Path $env:TEMP (''CrlAdFix-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Description = '' }
            )
            HowToVerify    = ''
            HowToUndo      = 'write the saved old CRL back (certutil -dspublish -f <saved file> <CDP container name>) - only for a test.'
            RiskLevel      = ''
            RestartImpact  = ''
            ProvenOn       = '2026-11-30 (NIGHT-1)'
            Proof          = $null
            Script         = @'
<#
Fix: the CRL that Active Directory serves for a CA (its CDP object, certificateRevocationList or deltaRevocationList) is older than the CRL
the CA itself holds: LDAP clients get stale revocation data, and once its next-update time passes, revocation checks fail.
Run on an admin workstation or the CA host, in Windows PowerShell 5.1, as an account that is local administrator on the CA host (it reads
the CertEnroll folder over the admin share) and may write the CA's CDP object in AD (Enterprise Admins).

Why the fault happens: publication to AD failed (the CA could not reach a domain controller, rights on the CDP object, replication), or an
old CRL was written back by hand or by a restore.
Why the fix works: the CA's current CRL files in CertEnroll are what it last signed; certutil -dspublish writes exactly those bytes into the
CA's CDP object, without making a new CRL.
Undo: write the saved old CRL back (certutil -dspublish -f <saved file> <CDP container name>) - only for a test.
#>
[CmdletBinding()]
param([Parameter(Mandatory = $true)][string]$CaHost, [Parameter(Mandatory = $true)][string]$CaName, [string]$BackupFolder = (Join-Path $env:TEMP ('CrlAdFix-{0:yyyyMMdd-HHmmss}' -f (Get-Date))))
$ErrorActionPreference = 'Stop'
$ca = $CaName
$short = ($CaHost -split '\.')[0]
$dir = '\\{0}\ADMIN$\System32\CertSrv\CertEnroll' -f $CaHost
$cfg = [string]([ADSI]'LDAP://RootDSE').Properties['configurationNamingContext'][0]
$dn = 'CN={0},CN={1},CN=CDP,CN=Public Key Services,CN=Services,{2}' -f $ca, $short, $cfg
function Get-CrlNumber([byte[]]$b) { if ($null -eq $b -or $b.Count -lt 10) { return '' }; $f = Join-Path $env:TEMP ('crl-{0}.tmp' -f [guid]::NewGuid().ToString('N')); [IO.File]::WriteAllBytes($f, $b); $n = (certutil -dump $f | Select-String 'CRL Number=' | Select-Object -First 1).Line; Remove-Item $f; return ([string]$n).Trim() }
# 1. Precheck (read-only): compare the CA's files with AD.
$o = [ADSI]('LDAP://' + $dn)
$adBase = [byte[]]$o.Properties['certificateRevocationList'].Value; $adDelta = [byte[]]$o.Properties['deltaRevocationList'].Value
$fBase = Join-Path $dir ('{0}.crl' -f $ca); $fDelta = Join-Path $dir ('{0}+.crl' -f $ca)
$caBase = [IO.File]::ReadAllBytes($fBase); $caDelta = $null; if (Test-Path $fDelta) { $caDelta = [IO.File]::ReadAllBytes($fDelta) }
function Test-SameBytes([byte[]]$a, [byte[]]$b) { if ($null -eq $a -or $null -eq $b -or $a.Count -ne $b.Count) { return $false }; for ($i = 0; $i -lt $a.Count; $i++) { if ($a[$i] -ne $b[$i]) { return $false } }; return $true }
$baseSame = Test-SameBytes $adBase $caBase
$deltaSame = ($null -eq $caDelta) -or (Test-SameBytes $adDelta $caDelta)
Write-Output ('Before: base AD {0} / CA {1}; delta AD {2} / CA {3}' -f (Get-CrlNumber $adBase), (Get-CrlNumber $caBase), (Get-CrlNumber $adDelta), (Get-CrlNumber $caDelta))
if ($baseSame -and $deltaSame) { Write-Output 'AD serves the CA''s current CRLs: nothing to do.'; return }
# 2. Backup: what AD serves now.
New-Item -ItemType Directory -Path $BackupFolder -Force | Out-Null
if ($adBase) { [IO.File]::WriteAllBytes((Join-Path $BackupFolder 'ad-base-before.crl'), $adBase) }
if ($adDelta) { [IO.File]::WriteAllBytes((Join-Path $BackupFolder 'ad-delta-before.crl'), $adDelta) }
Write-Output ('Backup written to {0}' -f $BackupFolder)
# 3. Change: write the CA's current files into its CDP object.
if (-not $baseSame) { certutil -dspublish -f $fBase $short | Select-Object -Last 1 | Write-Output }
if (-not $deltaSame) { certutil -dspublish -f $fDelta $short | Select-Object -Last 1 | Write-Output }
# 4. Verify.
$o2 = [ADSI]('LDAP://' + $dn)
Write-Output ('After: base AD {0}; delta AD {1}' -f (Get-CrlNumber ([byte[]]$o2.Properties['certificateRevocationList'].Value)), (Get-CrlNumber ([byte[]]$o2.Properties['deltaRevocationList'].Value)))
'@
        },
        @{
            Id             = 'RP-14'
            Title          = 'Remove a broad group''s enroll or write rights from a template'
            ScriptName     = 'Fix-TemplateBroadRights.ps1'
            Offerable      = $false
            NotOfferableWhy = 'Being completed and proven again in session FIX-4 (B1-B5): not offered until every field is filled and the lab proof is recorded.'
            AppliesTo      = @(
                @{ Topic = 'ESC1' },
                @{ Topic = 'ESC2' },
                @{ Topic = 'ESC3' },
                @{ Topic = 'ESC4' },
                @{ Topic = 'ESC9' },
                @{ Topic = 'ESC13' },
                @{ Topic = 'ESC15' }
            )
            WhyItHappens   = 'a template is duplicated from one meant for everybody, or a broad group is added "for testing" and never removed; the dangerous part is the combination with a setting such as "supply in the request", Any Purpose, the Certificate Request Agent EKU, no security extension or an issuance policy linked to a group.'
            WhyTheFixWorks = 'without the broad group, only the accounts that really need the certificate may enroll (or change the template), so the pattern no longer applies to every user. Add the right narrow group first if real users depend on the template.'
            RightsNeeded   = 'Any domain-joined computer, Enterprise Admin (or write rights on the template''s security). `-TemplateName` from the finding. Add the right narrow group first if real users depend on the template.'
            WhereToRun     = 'Run on a domain-joined computer as an Enterprise Admin (or an account with write rights on the template''s security), in Windows PowerShell 5.1.'
            Parameters     = @(
                @{ Name = 'TemplateName'; Required = $true; Default = ''; Description = 'from the finding' },
                @{ Name = 'BackupFolder'; Required = $false; Default = '(Join-Path $env:TEMP (''TplRightsFix-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Description = '' }
            )
            HowToVerify    = 'finding gone'
            HowToUndo      = 'write back the security descriptor saved in step 2 (Set-Acl with the saved SDDL) - only for a test.'
            RiskLevel      = ''
            RestartImpact  = ''
            ProvenOn       = '2026-11-30 (NIGHT-1)'
            Proof          = $null
            Script         = @'
<#
Fix: a certificate template gives Enroll, AutoEnroll or a write right to a broad group (Everyone, Authenticated Users, Domain Users, Domain
Computers), which together with the template's other settings forms an escalation pattern (ESC1, ESC2, ESC3, ESC9, ESC13, ESC15: broad
Enroll; ESC4: broad write).
Run on a domain-joined computer as an Enterprise Admin (or an account with write rights on the template's security), in Windows PowerShell 5.1.

Why the fault happens: a template is duplicated from one meant for everybody, or a broad group is added "for testing" and never removed;
the dangerous part is the combination with a setting such as "supply in the request", Any Purpose, the Certificate Request Agent EKU,
no security extension or an issuance policy linked to a group.
Why the fix works: without the broad group, only the accounts that really need the certificate may enroll (or change the template), so the
pattern no longer applies to every user. Add the right narrow group first if real users depend on the template.
Undo: write back the security descriptor saved in step 2 (Set-Acl with the saved SDDL) - only for a test.
#>
[CmdletBinding()]
param([Parameter(Mandatory = $true)][string]$TemplateName,
    [string]$BackupFolder = (Join-Path $env:TEMP ('TplRightsFix-{0:yyyyMMdd-HHmmss}' -f (Get-Date))))
$ErrorActionPreference = 'Stop'
$cfg = [string]([ADSI]'LDAP://RootDSE').Properties['configurationNamingContext'][0]
$dn = 'CN={0},CN=Certificate Templates,CN=Public Key Services,CN=Services,{1}' -f $TemplateName, $cfg
if (-not [ADSI]::Exists('LDAP://' + $dn)) { throw ('Template {0} not found.' -f $TemplateName) }
$o = [ADSI]('LDAP://' + $dn)
$broad = { param([string]$s) ($s -eq 'S-1-1-0' -or $s -eq 'S-1-5-11' -or $s -match '^S-1-5-21-\d+-\d+-\d+-(513|515)$') }
$enroll = [guid]'0e10c968-78fb-11d2-90d4-00c04f79dc55'; $auto = [guid]'a05b8cc2-17bc-4802-a710-e7c15ab866a2'
# Write-type rights by raw bit: WriteProperty 0x20, WriteDacl 0x40000, WriteOwner 0x80000, or full control (all of 0xF01FF). The .NET names
# GenericAll / GenericWrite also contain read bits, so they are not used as masks here.
function Get-BroadRule($sec) {
    @($sec.GetAccessRules($true, $false, [Security.Principal.SecurityIdentifier]) | Where-Object {
        $_.AccessControlType -eq 'Allow' -and (& $broad $_.IdentityReference.Value) -and (
            (((([int]$_.ActiveDirectoryRights) -band 0x100) -ne 0) -and ($_.ObjectType -eq $enroll -or $_.ObjectType -eq $auto -or $_.ObjectType -eq [guid]::Empty)) -or
            ((([int]$_.ActiveDirectoryRights) -band 0xC0020) -ne 0) -or (((([int]$_.ActiveDirectoryRights) -band 0xF01FF) -eq 0xF01FF))) })
}
# 1. Precheck (read-only).
$sec = $o.ObjectSecurity
$rules = Get-BroadRule $sec
Write-Output ('Before: {0} broad grant(s): {1}' -f $rules.Count, (@($rules | ForEach-Object { '{0} {1}' -f $_.IdentityReference.Translate([Security.Principal.NTAccount]).Value, $_.ActiveDirectoryRights }) -join '; '))
if ($rules.Count -eq 0) { Write-Output 'No broad group may enroll in or write to this template: nothing to do.'; return }
# 2. Backup.
New-Item -ItemType Directory -Path $BackupFolder -Force | Out-Null
$sec.GetSecurityDescriptorSddlForm('Access') | Out-File (Join-Path $BackupFolder ('{0}-dacl-before.sddl.txt' -f $TemplateName))
Write-Output ('Backup written to {0}' -f $BackupFolder)
# 3. Change: remove exactly those grants.
foreach ($r in $rules) { [void]$sec.RemoveAccessRuleSpecific($r) }
$o.ObjectSecurity = $sec
$o.CommitChanges()
# 4. Verify.
$left = Get-BroadRule (([ADSI]('LDAP://' + $dn)).ObjectSecurity)
Write-Output ('After: {0} broad grant(s) left' -f $left.Count)
if ($left.Count -gt 0) { throw 'Some broad grants are still there.' }
'@
        },
        @{
            Id             = 'RP-17'
            Title          = 'Publish templates that a service depends on'
            ScriptName     = 'Fix-PublishTemplates.ps1'
            Offerable      = $false
            NotOfferableWhy = 'Being completed and proven again in session FIX-4 (B1-B5): not offered until every field is filled and the lab proof is recorded.'
            AppliesTo      = @()
            WhyItHappens   = 'a template cleanup removed them from the CA''s list ("nobody enrolls for these") while the NDES server still holds RA certificates from them; it keeps working until those certificates expire, then stops.'
            WhyTheFixWorks = 'adding the names back to the CA''s list (certificateTemplates on its Enrollment Services object; the same as "Certificate Template to Issue" in the CA console) lets the CA issue them again; the CA reloads its list within minutes.'
            RightsNeeded   = 'Any domain-joined computer, Enterprise Admin. `-CaName` and the `-TemplateName` list.'
            WhereToRun     = 'Run on a domain-joined computer as an Enterprise Admin (or with write rights on the CA''s Enrollment Services object), in Windows PowerShell 5.1.'
            Parameters     = @(
                @{ Name = 'CaName'; Required = $true; Default = ''; Description = '' },
                @{ Name = 'TemplateName'; Required = $true; Default = ''; Description = '' },
                @{ Name = 'BackupFolder'; Required = $false; Default = '(Join-Path $env:TEMP (''PublishTpl-{0:yyyyMMdd-HHmmss}'' -f (Get-Date)))'; Description = '' }
            )
            HowToVerify    = 'list equal to the saved one; both runs equal the baseline'
            HowToUndo      = 'remove the names again (only for a test).'
            RiskLevel      = ''
            RestartImpact  = ''
            ProvenOn       = '2026-11-30 (NIGHT-1)'
            Proof          = $null
            Script         = @'
<#
Fix: templates that a service depends on (for example the NDES registration-authority templates: Exchange Enrollment Agent (Offline
request) and CEP Encryption, or their copies) are not published on the CA that serves it, so the service cannot renew its certificates.
Run on a domain-joined computer as an Enterprise Admin (or with write rights on the CA's Enrollment Services object), in Windows PowerShell 5.1.

Why the fault happens: a template cleanup removed them from the CA's list ("nobody enrolls for these") while the NDES server still holds
RA certificates from them; it keeps working until those certificates expire, then stops.
Why the fix works: adding the names back to the CA's list (certificateTemplates on its Enrollment Services object; the same as "Certificate
Template to Issue" in the CA console) lets the CA issue them again; the CA reloads its list within minutes.
Undo: remove the names again (only for a test).
#>
[CmdletBinding()]
param([Parameter(Mandatory = $true)][string]$CaName, [Parameter(Mandatory = $true)][string[]]$TemplateName,
    [string]$BackupFolder = (Join-Path $env:TEMP ('PublishTpl-{0:yyyyMMdd-HHmmss}' -f (Get-Date))))
$ErrorActionPreference = 'Stop'
$TemplateName = @($TemplateName | ForEach-Object { $_ -split ',' } | Where-Object { $_ })
$cfg = [string]([ADSI]'LDAP://RootDSE').Properties['configurationNamingContext'][0]
$es = [ADSI]('LDAP://CN={0},CN=Enrollment Services,CN=Public Key Services,CN=Services,{1}' -f $CaName, $cfg)
$list = @($es.Properties['certificateTemplates'] | ForEach-Object { [string]$_ })
# 1. Precheck (read-only): each template object exists; which names are missing from the list.
foreach ($t in $TemplateName) { if (-not [ADSI]::Exists(('LDAP://CN={0},CN=Certificate Templates,CN=Public Key Services,CN=Services,{1}' -f $t, $cfg))) { throw ('No template object {0}: stopping.' -f $t) } }
$missing = @($TemplateName | Where-Object { $list -notcontains $_ })
Write-Output ('Before: {0} lists {1} template(s); to publish: {2}' -f $CaName, $list.Count, $(if ($missing.Count) { $missing -join ', ' } else { 'none' }))
if ($missing.Count -eq 0) { Write-Output 'Every named template is already published: nothing to do.'; return }
# 2. Backup.
New-Item -ItemType Directory -Path $BackupFolder -Force | Out-Null
$list | Out-File (Join-Path $BackupFolder 'certificateTemplates-before.txt')
Write-Output ('Backup written to {0}' -f $BackupFolder)
# 3. Change.
foreach ($t in $missing) { [void]$es.Properties['certificateTemplates'].Add($t) }
$es.CommitChanges()
# 4. Verify.
$now = @(([ADSI]$es.Path).Properties['certificateTemplates'] | ForEach-Object { [string]$_ })
Write-Output ('After: {0} lists {1} template(s); all named present: {2}' -f $CaName, $now.Count, (@($TemplateName | Where-Object { $now -notcontains $_ }).Count -eq 0))
'@
        }
    )
}
