<#
.SYNOPSIS
DEVELOPER-ONLY (tools\dev, never shipped, never referenced by the product). FIX-5 D1: builds the simulated second hierarchy of the demo
world, so that the REAL ENGINE discovers it (no hand-made results): an offline standalone root ("Alcyone Polaris Offline Root CA") and an
Enterprise issuing CA under it ("Alcyone Aurora Issuing CA"), with their public certificates and CRLs, directory objects, CA answers,
HTTP publication, three templates and issued-certificate rows.

.DESCRIPTION
Writes, under tools\dev\demo-site\estate (NOT site\world: the public demo site is unchanged):
  pki\polaris-root.cer, polaris-root.crl, aurora.cer, aurora.crl, aurora+.crl   public DER only; the signing keys live in memory only
                                                                               (CLAUDE.md "Developer-only tools") and are disposed
  two-hierarchies.json   a scenario overlay = the mixed-sample scenario plus the second hierarchy, read by Invoke-MspkiScenario.ps1 with
                         -ScenarioPath and -ExtraPki
Two faults are part of the sample on purpose, so that its findings carry offerable "Copy fix script" entries: Aurora's base CRL is
missing from the web folder (HTTP 404, playbook RP-20) and Aurora's template list names a template that has no object (RP-12).
Fictional names only (docs\DEMO-WORLD.md). Windows PowerShell 5.1.
#>
[CmdletBinding()]
param([string]$Output = '')
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 2
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$repo = Split-Path (Split-Path (Split-Path $here))
if (-not $Output) { $Output = Join-Path $here 'estate' }
$pkiOut = Join-Path $Output 'pki'
foreach ($d in $Output, $pkiOut) { if (-not (Test-Path -LiteralPath $d)) { [void](New-Item -ItemType Directory -Path $d) } }
$X = 'System.Security.Cryptography.X509Certificates'
$sha256 = [System.Security.Cryptography.HashAlgorithmName]::SHA256
$pkcs1 = [System.Security.Cryptography.RSASignaturePadding]::Pkcs1
$cfgDn = 'CN=Configuration,DC=alcyone-orbital,DC=example'
$pks = 'CN=Public Key Services,CN=Services,' + $cfgDn
$domSid = 'S-1-5-21-2718281828-3141592653-1618033988'

# --- DER (the same small encoder as New-MspkiWorldPki.ps1) ------------------------------------------------------------------------
function Join-Bytes { param([object[]]$Parts) $l = New-Object System.Collections.Generic.List[byte]; foreach ($p in $Parts) { if ($null -ne $p) { $l.AddRange([byte[]]$p) } }; return , $l.ToArray() }
function New-Der {
    param([int]$Tag, [byte[]]$Content)
    $n = $Content.Length
    if ($n -lt 128) { $len = [byte[]]@($n) }
    else { $b = New-Object System.Collections.Generic.List[byte]; $v = $n; while ($v -gt 0) { $b.Insert(0, [byte]($v -band 0xFF)); $v = $v -shr 8 }; $len = Join-Bytes @([byte[]]@(0x80 + $b.Count), $b.ToArray()) }
    return , (Join-Bytes @([byte[]]@($Tag), $len, $Content))
}
function New-DerSeq { param([object[]]$Parts) return , (New-Der 0x30 (Join-Bytes $Parts)) }
function New-DerInt { param([byte[]]$B) if ($B[0] -ge 0x80) { $B = Join-Bytes @([byte[]]@(0), $B) }; return , (New-Der 0x02 $B) }
function New-DerIntValue { param([long]$Value) $b = New-Object System.Collections.Generic.List[byte]; $v = $Value; do { $b.Insert(0, [byte]($v -band 0xFF)); $v = $v -shr 8 } while ($v -gt 0); return , (New-DerInt $b.ToArray()) }
function New-DerOid { param([string]$Oid) return , ([System.Security.Cryptography.CryptoConfig]::EncodeOID($Oid)) }
function New-DerNull { return , ([byte[]]@(0x05, 0x00)) }
function New-DerOctets { param([byte[]]$B) return , (New-Der 0x04 $B) }
function New-DerBits { param([byte[]]$B) return , (New-Der 0x03 (Join-Bytes @([byte[]]@(0), $B))) }
function New-DerTime { param([DateTime]$T) $s = $T.ToUniversalTime().ToString('yyMMddHHmmss') + 'Z'; return , (New-Der 0x17 ([System.Text.Encoding]::ASCII.GetBytes($s))) }
function New-DerCtx { param([int]$N, [byte[]]$Content, [switch]$Primitive) $tag = $(if ($Primitive) { 0x80 + $N } else { 0xA0 + $N }); return , (New-Der $tag $Content) }
function New-Ext { param([string]$Oid, [byte[]]$Value, [bool]$Critical = $false) return (New-Object "$X.X509Extension" ($Oid, $Value, $Critical)) }
function New-UriNames { param([string[]]$Uris) $p = @(foreach ($u in $Uris) { , (New-Der 0x86 ([System.Text.Encoding]::ASCII.GetBytes($u))) }); return , (Join-Bytes $p) }
function New-CdpExt { param([string[]]$Uris) return New-Ext '2.5.29.31' (New-DerSeq @(, (New-DerSeq @(, (New-DerCtx 0 (New-DerCtx 0 (New-UriNames $Uris))))))) }
function New-AiaExt {
    param([string[]]$CaIssuers = @())
    $ad = @(foreach ($u in $CaIssuers) { , (New-DerSeq @((New-DerOid '1.3.6.1.5.5.7.48.2'), (New-Der 0x86 ([System.Text.Encoding]::ASCII.GetBytes($u))))) })
    return New-Ext '1.3.6.1.5.5.7.1.1' (New-DerSeq $ad)
}
function Get-KeyId { param($Rsa) $p = $Rsa.ExportParameters($false); $sha = [System.Security.Cryptography.SHA1]::Create(); $spki = New-DerSeq @((New-DerInt $p.Modulus), (New-DerInt $p.Exponent)); return , $sha.ComputeHash($spki) }

# --- issuing (keys in memory only) -------------------------------------------------------------------------------------------------
$keys = @{}; $certs = @{}
function New-EstateCert {
    param([string]$Name, [string]$Subject, [string]$Issuer = '', [DateTime]$NotBefore, [DateTime]$NotAfter, [string[]]$Cdp = @(), [string[]]$Aia = @(), [byte[]]$Serial)
    $keys[$Name] = [System.Security.Cryptography.RSA]::Create(2048)
    $req = New-Object "$X.CertificateRequest" ($Subject, $keys[$Name], $sha256, $pkcs1)
    $req.CertificateExtensions.Add((New-Object "$X.X509KeyUsageExtension" ([System.Security.Cryptography.X509Certificates.X509KeyUsageFlags]'DigitalSignature, KeyCertSign, CrlSign', $false)))
    $req.CertificateExtensions.Add((New-Object "$X.X509BasicConstraintsExtension" ($true, $false, 0, $true)))
    $req.CertificateExtensions.Add((New-Ext '2.5.29.14' (New-DerOctets (Get-KeyId $keys[$Name]))))
    $req.CertificateExtensions.Add((New-Ext '1.3.6.1.4.1.311.21.1' (New-DerIntValue 0)))
    if ($Issuer) {
        $req.CertificateExtensions.Add((New-Ext '1.3.6.1.4.1.311.20.2' (New-Der 0x1E ([System.Text.Encoding]::BigEndianUnicode.GetBytes('SubCA')))))
        $req.CertificateExtensions.Add((New-Ext '2.5.29.35' (New-DerSeq @(, (New-DerCtx 0 (Get-KeyId $keys[$Issuer]) -Primitive)))))
        if ($Cdp.Count) { $req.CertificateExtensions.Add((New-CdpExt $Cdp)) }
        if ($Aia.Count) { $req.CertificateExtensions.Add((New-AiaExt $Aia)) }
        $gen = [System.Security.Cryptography.X509Certificates.X509SignatureGenerator]::CreateForRSA($keys[$Issuer], $pkcs1)
        $c = $req.Create($certs[$Issuer].SubjectName, $gen, [DateTimeOffset]$NotBefore, [DateTimeOffset]$NotAfter, $Serial)
    }
    else { $c = $req.CreateSelfSigned([DateTimeOffset]$NotBefore, [DateTimeOffset]$NotAfter) }
    $pub = New-Object "$X.X509Certificate2" (, $c.RawData)
    $c.Dispose()
    $certs[$Name] = $pub
    [System.IO.File]::WriteAllBytes((Join-Path $pkiOut ($Name + '.cer')), $pub.RawData)
}
function New-EstateCrl {
    param([string]$File, [string]$Issuer, [DateTime]$ThisUpdate, [DateTime]$NextUpdate, [DateTime]$NextPublish, [long]$Number, [long]$DeltaOf = -1, [object[]]$Revoked = @(), [string[]]$Freshest = @())
    $key = $keys[$Issuer]
    $alg = New-DerSeq @((New-DerOid '1.2.840.113549.1.1.11'), (New-DerNull))
    $exts = @(
        (New-DerSeq @((New-DerOid '2.5.29.35'), (New-DerOctets (New-DerSeq @(, (New-DerCtx 0 (Get-KeyId $key) -Primitive)))))),
        (New-DerSeq @((New-DerOid '1.3.6.1.4.1.311.21.1'), (New-DerOctets (New-DerIntValue 0)))),
        (New-DerSeq @((New-DerOid '2.5.29.20'), (New-DerOctets (New-DerIntValue $Number)))),
        (New-DerSeq @((New-DerOid '1.3.6.1.4.1.311.21.4'), (New-DerOctets (New-DerTime $NextPublish)))))
    if ($DeltaOf -ge 0) { $exts += , (New-DerSeq @((New-DerOid '2.5.29.27'), [byte[]]@(0x01, 0x01, 0xFF), (New-DerOctets (New-DerIntValue $DeltaOf)))) }
    if ($Freshest.Count) { $exts += , (New-DerSeq @((New-DerOid '2.5.29.46'), (New-DerOctets (New-DerSeq @(, (New-DerSeq @(, (New-DerCtx 0 (New-DerCtx 0 (New-UriNames $Freshest)))))))))) }
    $parts = @((New-DerIntValue 1), $alg, $certs[$Issuer].SubjectName.RawData, (New-DerTime $ThisUpdate), (New-DerTime $NextUpdate))
    if ($Revoked.Count) { $parts += , (New-DerSeq @(foreach ($r in $Revoked) { , (New-DerSeq @((New-DerInt ([byte[]]$r.Serial)), (New-DerTime $r.Date))) })) }
    $parts += , (New-DerCtx 0 (New-DerSeq $exts))
    $tbs = New-DerSeq $parts
    $crl = New-DerSeq @($tbs, $alg, (New-DerBits ($key.SignData($tbs, $sha256, $pkcs1))))
    [System.IO.File]::WriteAllBytes((Join-Path $pkiOut $File), $crl)
}
$t = { param([string]$s) [DateTime]::SpecifyKind([DateTime]::Parse($s, [Globalization.CultureInfo]::InvariantCulture), [DateTimeKind]::Utc) }
$rootName = 'Alcyone Polaris Offline Root CA'; $subName = 'Alcyone Aurora Issuing CA'; $subHost = 'issuing-ca3.vault.alcyone-orbital.example'
$web = 'http://pki.alcyone-orbital.example/pki/'
$rootCrlHttp = $web + 'Alcyone%20Polaris%20Offline%20Root%20CA.crl'; $rootCrtHttp = $web + 'Alcyone%20Polaris%20Offline%20Root%20CA.crt'
$subCrlHttp = $web + 'Alcyone%20Aurora%20Issuing%20CA.crl'; $subDeltaHttp = $web + 'Alcyone%20Aurora%20Issuing%20CA+.crl'; $subCrtHttp = $web + 'Alcyone%20Aurora%20Issuing%20CA.crt'
$rootCdpLdap = 'ldap:///CN={0},CN=polaris-root,CN=CDP,{1}?certificateRevocationList?base?objectClass=cRLDistributionPoint' -f $rootName, $pks
$rootAiaLdap = 'ldap:///CN={0},CN=AIA,{1}?cACertificate?base?objectClass=certificationAuthority' -f $rootName, $pks
$subCdpLdap = 'ldap:///CN={0},CN=issuing-ca3,CN=CDP,{1}?certificateRevocationList?base?objectClass=cRLDistributionPoint' -f $subName, $pks
$subAiaLdap = 'ldap:///CN={0},CN=AIA,{1}?cACertificate?base?objectClass=certificationAuthority' -f $subName, $pks
try {
    New-EstateCert -Name 'polaris-root' -Subject ('CN={0}, DC=alcyone-orbital, DC=example' -f $rootName) -NotBefore (& $t '2025-01-10 09:00:00') -NotAfter (& $t '2045-01-10 09:00:00')
    New-EstateCert -Name 'aurora' -Subject ('CN={0}, DC=alcyone-orbital, DC=example' -f $subName) -Issuer 'polaris-root' -NotBefore (& $t '2025-02-03 10:00:00') -NotAfter (& $t '2035-02-03 10:00:00') `
        -Cdp @($rootCrlHttp, $rootCdpLdap) -Aia @($rootCrtHttp, $rootAiaLdap) -Serial ([byte[]](0x2A, 0x00, 0x00, 0x00, 0x03))
    New-EstateCrl -File 'polaris-root.crl' -Issuer 'polaris-root' -ThisUpdate (& $t '2026-09-01 09:00:00') -NextUpdate (& $t '2027-03-08 09:00:00') -NextPublish (& $t '2027-03-01 09:00:00') -Number 3
    $rev = @(@{ Serial = [byte[]](0x61, 0x00, 0x00, 0x00, 0x2C); Date = (& $t '2026-10-02 08:00:00') }, @{ Serial = [byte[]](0x61, 0x00, 0x00, 0x00, 0x41); Date = (& $t '2026-11-12 14:30:00') })
    New-EstateCrl -File 'aurora.crl' -Issuer 'aurora' -ThisUpdate (& $t '2026-11-17 08:00:00') -NextUpdate (& $t '2026-11-25 20:00:00') -NextPublish (& $t '2026-11-24 08:00:00') -Number 0x1C -Revoked $rev -Freshest @($subDeltaHttp)
    New-EstateCrl -File 'aurora+.crl' -Issuer 'aurora' -ThisUpdate (& $t '2026-11-20 06:00:00') -NextUpdate (& $t '2026-11-21 18:00:00') -NextPublish (& $t '2026-11-21 06:00:00') -Number 0x1D -DeltaOf 0x1C
}
finally { foreach ($k in @($keys.Keys)) { $keys[$k].Dispose() }; $keys.Clear() }

# --- the scenario overlay: mixed-sample plus the second hierarchy -----------------------------------------------------------------------
$mixed = Get-Content -Raw -LiteralPath (Join-Path $repo 'site\world\scenarios\mixed-sample.json') | ConvertFrom-Json
$world = Get-Content -Raw -LiteralPath (Join-Path $repo 'site\world\world.json') | ConvertFrom-Json
$ov = [ordered]@{ directory = [ordered]@{ objects = [ordered]@{} }; cas = [ordered]@{}; network = [ordered]@{ dns = [ordered]@{}; ptr = [ordered]@{}; tcp = [ordered]@{}; http = [ordered]@{} } }
$obj = $ov.directory.objects
$tplOid = { param([int]$n) '1.3.6.1.4.1.311.21.8.4718263.9937315.12810493.16219837.6011209.47.{0}' -f $n }
$sddl = { param([string[]]$EnrollRids, [string[]]$AutoRids)
    $a = 'O:{0}-512G:{0}-512D:PAI(A;;LCRPLORC;;;AU)(A;;CCDCLCSWRPWPDTLOSDRCWDWO;;;{0}-512)(A;;CCDCLCSWRPWPDTLOSDRCWDWO;;;{0}-519)' -f $domSid
    foreach ($r in $EnrollRids) { $a += '(OA;;CR;0e10c968-78fb-11d2-90d4-00c04f79dc55;;{0}-{1})' -f $domSid, $r }
    foreach ($r in $AutoRids) { $a += '(OA;;CR;a05b8cc2-17bc-4802-a710-e7c15ab866a2;;{0}-{1})' -f $domSid, $r }
    'sddl:' + $a }
$tpls = @(
    @{ Name = 'Alcyone-Aurora-TLS'; Display = 'Alcyone Aurora TLS'; Oid = (& $tplOid 301); Eku = @('1.3.6.1.5.5.7.3.1'); NameFlag = 1; Enroll = @('512'); Auto = @() }
    @{ Name = 'Alcyone-Aurora-Device'; Display = 'Alcyone Aurora Device'; Oid = (& $tplOid 302); Eku = @('1.3.6.1.5.5.7.3.2'); NameFlag = 0x08000000; Enroll = @('515'); Auto = @('515') }
    @{ Name = 'Alcyone-Aurora-User'; Display = 'Alcyone Aurora User'; Oid = (& $tplOid 303); Eku = @('1.3.6.1.5.5.7.3.2', '1.3.6.1.5.5.7.3.4'); NameFlag = 0x02000000; Enroll = @('513'); Auto = @('513') })
foreach ($x in $tpls) {
    $obj[('CN={0},CN=Certificate Templates,{1}' -f $x.Name, $pks)] = [ordered]@{ cn = $x.Name; displayName = $x.Display; 'msPKI-Certificate-Application-Policy' = $x.Eku; 'msPKI-Certificate-Name-Flag' = $x.NameFlag
        'msPKI-Cert-Template-OID' = $x.Oid; 'msPKI-Enrollment-Flag' = 32; 'msPKI-RA-Signature' = 0; 'msPKI-Template-Schema-Version' = 2; nTSecurityDescriptor = (& $sddl $x.Enroll $x.Auto)
        objectClass = @('top', 'pKICertificateTemplate'); pKIExtendedKeyUsage = $x.Eku; whenChanged = 'time:2026-02-10T10:00:00Z' }
}
$missingTpl = 'Alcyone-Aurora-Legacy'   # on the CA's list, no template object in AD (RP-12)
$obj[('CN={0},CN=Enrollment Services,{1}' -f $subName, $pks)] = [ordered]@{ cACertificate = @('pki:aurora.cer'); certificateTemplates = @(@($tpls | ForEach-Object { $_.Name }) + 'SubCA' + $missingTpl)
    cn = $subName; displayName = $subName; dNSHostName = $subHost; flags = 10; objectClass = @('top', 'pKIEnrollmentService'); whenChanged = 'time:2026-02-10T10:05:00Z'; whenCreated = 'time:2025-02-03T10:20:00Z' }
$obj[('CN={0},CN=AIA,{1}' -f $subName, $pks)] = [ordered]@{ cACertificate = @('pki:aurora.cer'); cn = $subName; objectClass = @('top', 'certificationAuthority'); whenChanged = 'time:2025-02-03T10:20:00Z' }
$obj[('CN={0},CN=AIA,{1}' -f $rootName, $pks)] = [ordered]@{ cACertificate = @('pki:polaris-root.cer'); cn = $rootName; objectClass = @('top', 'certificationAuthority'); whenChanged = 'time:2025-01-10T09:30:00Z' }
$obj[('CN={0},CN=Certification Authorities,{1}' -f $rootName, $pks)] = [ordered]@{ cACertificate = @('pki:polaris-root.cer'); cn = $rootName; objectClass = @('top', 'certificationAuthority'); whenChanged = 'time:2025-01-10T09:30:00Z' }
$obj[('CN=polaris-root,CN=CDP,{0}' -f $pks)] = [ordered]@{ cn = 'polaris-root'; objectClass = @('top', 'container'); whenChanged = 'time:2025-01-10T09:30:00Z' }
$obj[('CN={0},CN=polaris-root,CN=CDP,{1}' -f $rootName, $pks)] = [ordered]@{ certificateRevocationList = @('pki:polaris-root.crl'); cn = $rootName; objectClass = @('top', 'cRLDistributionPoint'); whenChanged = 'time:2026-09-01T09:10:00Z' }
$obj[('CN=issuing-ca3,CN=CDP,{0}' -f $pks)] = [ordered]@{ cn = 'issuing-ca3'; objectClass = @('top', 'container'); whenChanged = 'time:2025-02-03T10:20:00Z' }
$obj[('CN={0},CN=issuing-ca3,CN=CDP,{1}' -f $subName, $pks)] = [ordered]@{ certificateRevocationList = @('pki:aurora.crl'); deltaRevocationList = @('pki:aurora+.crl'); cn = $subName; objectClass = @('top', 'cRLDistributionPoint'); whenChanged = 'time:2026-11-20T06:00:00Z' }
# NTAuth: what the merged world holds, plus the new issuing CA.
$merged = Get-Content -Raw -LiteralPath (Join-Path $repo 'site\world\world.json') | ConvertFrom-Json
$ntDn = 'CN=NTAuthCertificates,{0}' -f $pks
$nt = @($merged.directory.objects.$ntDn.cACertificate)
if ($null -ne $mixed.world.PSObject.Properties['directory'] -and $null -ne $mixed.world.directory.objects.PSObject.Properties[$ntDn]) { $nt = @($mixed.world.directory.objects.$ntDn.cACertificate) }
$ntObj = $merged.directory.objects.$ntDn | ConvertTo-Json -Depth 4 | ConvertFrom-Json
$ntObj.cACertificate = @($nt + 'pki:aurora.cer'); $obj[$ntDn] = $ntObj
# The CA's answers (GetCAProperty), cloned from the first issuing CA with the new names, files and URLs.
$merCfg = 'issuing-ca.vault.alcyone-orbital.example\Alcyone Meridian Issuing CA'
$v = $world.cas.$merCfg.values | ConvertTo-Json -Depth 4 | ConvertFrom-Json
$v.CAName = $subName; $v.SanitizedCAName = $subName; $v.DnsName = $subHost
$v.Templates = ((@($tpls | ForEach-Object { $_.Name; $_.Oid }) + @('SubCA', '1.3.6.1.4.1.311.21.8.4718263.9937315.12810493.16219837.6011209.1.29', $missingTpl, (& $tplOid 309))) -join "`n") + "`n"
$v.'CASigCert[0]' = 'b64pki:aurora.cer'; $v.'BaseCrl[0]' = 'b64pki:aurora.crl'; $v.'DeltaCrl[0]' = 'b64pki:aurora+.crl'
$v.'CertCdpUrls[0]' = ($subCrlHttp, $subCdpLdap) -join "`n"; $v.'CertAiaUrls[0]' = ($subCrtHttp, $subAiaLdap) -join "`n"; $v.'CertAiaOcspUrls[0]' = ''
$issuedRows = New-Object System.Collections.ArrayList
$names = @('ground-web', 'ground-laptop', 'groundstation-unit01', 'flight-ops01', 'telemetry-gw', 'ops-analyst', 'web-admin', 'svc-deploy')
for ($i = 1; $i -le 72; $i++) {
    $x = $tpls[$i % 3]
    $nb = (& $t '2026-01-05 08:00:00').AddDays($i * 4)
    $life = $(if ($i % 3 -eq 0) { 730 } else { 365 })
    [void]$issuedRows.Add([ordered]@{ 'Request.RequestID' = [string]($i + 2); CertificateTemplate = $x.Oid; 'Request.RequesterName' = ('ALCYONE\{0}' -f $(if ($i % 3 -eq 2) { 'svc-autoenroll' } else { $names[$i % $names.Count] + $(if ($i % 3 -eq 1) { '$' } else { '' }) }))
        CommonName = ('{0}{1:00}.alcyone-orbital.example' -f $names[$i % $names.Count], $i); NotBefore = $nb.ToString('yyyy-MM-ddTHH:mm:ssZ'); NotAfter = $nb.AddDays($life).ToString('yyyy-MM-ddTHH:mm:ssZ')
        SerialNumber = ('6100000{0:X3}' -f (0x10 + $i)); 'Request.Disposition' = $(if ($i -in 39, 61) { '21' } else { '20' }) })
}
$ov.cas[('{0}\{1}' -f $subHost, $subName)] = [ordered]@{ values = $v; errors = [ordered]@{}; issued = @($issuedRows) }
# The first issuing CA answers the inventory too (a few rows, built-in templates by name).
$merIssued = @(for ($i = 1; $i -le 12; $i++) { [ordered]@{ 'Request.RequestID' = [string](100 + $i); CertificateTemplate = @('WebServer', 'Machine', 'User')[$i % 3]; 'Request.RequesterName' = 'ALCYONE\pki-admin'
            CommonName = ('meridian-host{0:00}.alcyone-orbital.example' -f $i); NotBefore = (& $t '2026-06-01 08:00:00').AddDays($i * 9).ToString('yyyy-MM-ddTHH:mm:ssZ'); NotAfter = (& $t '2026-06-01 08:00:00').AddDays($i * 9 + 365).ToString('yyyy-MM-ddTHH:mm:ssZ')
            SerialNumber = ('5B00000{0:X3}' -f $i); 'Request.Disposition' = '20' } })
$ov.cas[$merCfg] = [ordered]@{ issued = $merIssued }
# Network: the new CA host (as the first issuing CA's host answers), its reverse name, and the HTTP publication under /pki/.
$ov.network.dns[$subHost] = [ordered]@{ a = @('192.0.2.23') }
$ov.network.ptr['192.0.2.23'] = @($subHost)
foreach ($port in 135, 80, 443) { $ov.network.tcp[('{0}:{1}' -f $subHost, $port)] = $world.network.tcp.('issuing-ca.vault.alcyone-orbital.example:{0}' -f $port) }
$ok = { param([string]$file, [string]$type) [ordered]@{ status = 200; contentType = $type; server = 'Microsoft-IIS/10.0'; body = ('pki:' + $file) } }
$ov.network.http[$rootCrlHttp] = & $ok 'polaris-root.crl' 'application/pkix-crl'
$ov.network.http[$rootCrtHttp] = & $ok 'polaris-root.cer' 'application/pkix-cert'
$ov.network.http[$subCrtHttp] = & $ok 'aurora.cer' 'application/pkix-cert'
$ov.network.http[$subDeltaHttp] = & $ok 'aurora+.crl' 'application/pkix-crl'
$ov.network.http[$subCrlHttp] = [ordered]@{ status = 404; contentType = 'text/html'; server = 'Microsoft-IIS/10.0'; body = 'text:<html><body>404 - File or directory not found.</body></html>' }   # RP-20
# This computer has received the new hierarchy through Group Policy (as a domain member does after its next refresh): the root in the
# trusted roots, the issuing CA in the intermediate store, and the issuing CA in the Enterprise NTAuth store.
$l = $world.local
$ov.local = [ordered]@{
    trustedRoots = @(@($l.trustedRoots) + 'pki:polaris-root.cer')
    stores = [ordered]@{ 'LocalMachine\Root' = @(@($l.stores.'LocalMachine\Root') + 'pki:polaris-root.cer'); 'LocalMachine\CA' = @(@($l.stores.'LocalMachine\CA') + 'pki:aurora.cer'); 'LocalMachine\NTAuth' = @(@($l.stores.'LocalMachine\NTAuth') + 'pki:aurora.cer') }
    enterprise = [ordered]@{ Root = @(@($l.enterprise.Root) + 'pki:polaris-root.cer'); CA = @(@($l.enterprise.CA) + 'pki:aurora.cer'); NTAuth = @(@($l.enterprise.NTAuth) + 'pki:aurora.cer') }
}
$doc = [ordered]@{
    id = 'two-hierarchies'
    title = 'Two hierarchies (estate sample)'
    summary = 'The mixed estate plus a second hierarchy: an offline standalone root and an issuing CA under it, with three templates, issued certificates, a base CRL missing from the web folder and a template name without an object.'
    expect = $mixed.expect
    note = 'DEVELOPER-ONLY (tools\dev\demo-site\New-MspkiEstateWorld.ps1, FIX-5 D1). Not part of the public demo site. The world part is the mixed-sample overlay merged with the second hierarchy.'
}
# Deep-merge the mixed-sample overlay with the additions (the loader's own merge), so that one file holds the whole scenario.
. (Join-Path $here 'MspkiSimulation.ps1')
$doc.world = Merge-MspkiSimData -Base $mixed.world -Overlay (([pscustomobject]$ov) | ConvertTo-Json -Depth 12 | ConvertFrom-Json)
[System.IO.File]::WriteAllText((Join-Path $Output 'two-hierarchies.json'), (ConvertTo-Json -InputObject ([pscustomobject]$doc) -Depth 14), (New-Object System.Text.UTF8Encoding($false)))
Write-Host ('Estate world written to {0} (5 PKI files, scenario two-hierarchies)' -f $Output)
