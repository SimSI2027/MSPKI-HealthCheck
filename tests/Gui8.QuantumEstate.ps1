# GUI-8 Priority 2, shared by tests\Gui8.Quantum.Tests.ps1 and tests\Gui8.QuantumWindow.Tests.ps1 (dot-sourced in BeforeAll, after
# TestHelpers.ps1 and the module): the small estate of tests\Pqc1.QuantumReadiness.Tests.ps1, analysed by the engine, so both tests
# read the Quantum Readiness model exactly as the engine makes it. Fixtures: tests\fixtures\pqc (generic names).
#   & $script:Analyze (& $script:Estate)                 the administrator's run
#   & $script:Analyze (& $script:Estate -StandardUser)   a normal user's run (the CA hosts refuse the read of build and key provider)
$script:Pqc = Join-Path $script:FixturePath 'pqc'
$script:Load = { param([string]$Name) New-Object System.Security.Cryptography.X509Certificates.X509Certificate2(, [IO.File]::ReadAllBytes((Join-Path $script:Pqc $Name))) }
$script:Entry = {
    param($Cert, [string]$CaName, [string]$Role)
    $info = InModuleScope MspkiHealthCheck -Parameters @{ C = $Cert } { param($C) Get-MspkiCertificateInfo -Certificate $C }
    [pscustomobject]@{ Thumbprint = $Cert.Thumbprint; CAName = $CaName; Role = $Role; Lifecycle = 'Current'; LifecycleConfidence = 'Referenced'; Leftover = $false
        LifecycleBasis = 'test'; Sources = @('AD:CertificationAuthorities'); Info = $info; Certificate = $Cert }
}
$script:Platform = { param([string]$Build, $Ubr, [string]$Name = 'Windows Server 2025 Datacenter', [string]$Display = '24H2')
    [pscustomobject]@{ OsRead = $true; OsBuild = $Build; OsUbr = $Ubr; OsProductName = $Name; OsDisplayVersion = $Display; OsEditionID = 'ServerDatacenter'; OsInstallationType = 'Server'
        CspRead = $true; CspProvider = 'Microsoft Software Key Storage Provider'; CspProviderType = 0; CNGHashAlgorithm = 'SHA256'; CNGPublicKeyAlgorithm = 'RSA'; HashAlgorithm = 0 } }
# The estate of tests\Pqc1.QuantumReadiness.Tests.ps1: a classical root that lives past 2035 with an ML-DSA sub under it (mixed),
# and a post-quantum root with its sub (pilot). -StandardUser: the CA hosts refuse the read of their build and key provider.
$script:Estate = {
    param([switch]$StandardUser)
    $rsaRoot = & $script:Load 'rsa3072-root.cer'; $mixedSub = & $script:Load 'mldsa65-sub-under-rsa.cer'
    $pqRoot = & $script:Load 'mldsa87-root.cer'; $pqSub = & $script:Load 'mldsa65-sub.cer'
    $pqCrl = [IO.File]::ReadAllBytes((Join-Path $script:Pqc 'mldsa65-sub.crl'))
    $cas = @(
        [pscustomobject]@{ Name = 'Example-Sub-CA-Mixed'; CommonName = 'Example-Sub-CA-Mixed'; DnsHostName = 'ca01.corp.example.test'; Config = 'ca01.corp.example.test\Example-Sub-CA-Mixed'; Templates = @('WebServer'); CertificateThumbprints = @($mixedSub.Thumbprint); Properties = $null }
        [pscustomobject]@{ Name = 'Example-PQC-Sub-CA'; CommonName = 'Example-PQC-Sub-CA'; DnsHostName = 'pqc-sub01.corp.example.test'; Config = 'pqc-sub01.corp.example.test\Example-PQC-Sub-CA'; Templates = @('PQC-WebServer')
            CertificateThumbprints = @($pqSub.Thumbprint)
            Properties = [pscustomobject]@{ SigningCertificates = @([pscustomobject]@{ AiaUrls = @('http://pki.example.test/pqc/sub.crt'); CdpUrls = @('http://pki.example.test/pqc/sub.crl'); BaseCrl = $null; DeltaCrl = $null }) } }
    )
    $certs = @((& $script:Entry $rsaRoot '' 'StandaloneRoot'), (& $script:Entry $mixedSub 'Example-Sub-CA-Mixed' 'EnterpriseSubordinate'), (& $script:Entry $pqRoot '' 'StandaloneRoot'), (& $script:Entry $pqSub 'Example-PQC-Sub-CA' 'EnterpriseSubordinate'))
    $tpl = @(
        [pscustomobject]@{ Name = 'WebServer'; DisplayName = 'Web Server'; SchemaVersion = 1; Providers = @('Microsoft RSA SChannel Cryptographic Provider'); KeySpec = 1; KeyFlag = 0; CryptoSettings = $null }
        [pscustomobject]@{ Name = 'PQC-WebServer'; DisplayName = 'PQC Web Server'; SchemaVersion = 3; Providers = @('Microsoft Software Key Storage Provider'); KeySpec = 2; KeyFlag = 0x02020000
            CryptoSettings = [pscustomobject]@{ Read = $true; AsymmetricAlgorithm = 'ML-DSA:65'; HashAlgorithm = 'SHA256'; KeyUsage = 2; Settings = @{} } }
    )
    $settings = @(
        [pscustomobject]@{ CA = 'Example-Sub-CA-Mixed'; Host = 'ca01.corp.example.test'; Outcome = $(if ($StandardUser) { 'Denied' } else { 'Read' }); Platform = $(if ($StandardUser) { $null } else { & $script:Platform '26100' 32860 }) }
        [pscustomobject]@{ CA = 'Example-PQC-Sub-CA'; Host = 'pqc-sub01.corp.example.test'; Outcome = $(if ($StandardUser) { 'Denied' } else { 'Read' }); Platform = $(if ($StandardUser) { $null } else { & $script:Platform '29706' 1000 'Windows Server 2028 Datacenter' 'Dev' }) }
    )
    $inv = [pscustomobject]@{ AdRead = $true; TemplatesRead = $true; EnterpriseCAs = $cas; CACertificates = $certs; Templates = $tpl; CaSettings = $settings
        Leads = @(); NdesHosts = @(); Kra = @(); AdContext = [pscustomobject]@{ DomainController = '' } }
    $chainOk = New-MspkiFinding -Category 'Hierarchy' -Target 'Example-PQC-Sub-CA' -Status 'Pass' -StatusCode 'OK' -Sources @('AD:EnrollmentServices') -Message 'Chain of Example-PQC-Sub-CA is complete and every signature verifies.'
    InModuleScope MspkiHealthCheck -Parameters @{ Crl = $pqCrl } { param($Crl)
        Reset-MspkiCryptoSighting
        Add-MspkiCryptoSighting -Touchpoint 'CDP' -Address 'http://pki.example.test/pqc/sub.crl' -RelatedCA 'Example-PQC-Sub-CA' -Crl (ConvertFrom-MspkiCrl -Bytes $Crl)
    }
    return [pscustomobject]@{ Discovery = [pscustomobject]@{ Inventory = $inv }; Findings = @($chainOk) }
}
$script:Analyze = { param($e)
    InModuleScope MspkiHealthCheck -Parameters @{ D = $e.Discovery; F = $e.Findings } { param($D, $F)
        Invoke-MspkiQuantumReadinessAnalysis -Discovery $D -Findings $F -Now ([DateTime]::new(2026, 12, 8, 0, 0, 0, [DateTimeKind]::Utc)) } }
