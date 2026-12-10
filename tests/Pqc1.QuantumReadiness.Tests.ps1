# PQC-1 Part 2: the Quantum Readiness engine (docs/PQC-DESIGN.md): classification of every algorithm family, an unknown identifier, SHA-1,
# the template profile, the CA platform verdict (D52), hierarchy facts, the readiness stage, the findings PQ-01 to PQ-12, exit neutrality
# (D53), the report section, the exports and both accounts (administrator and normal user). Fixtures: tests\fixtures\pqc (generic names).
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:Pqc = Join-Path $script:FixturePath 'pqc'
    $script:Load = { param([string]$Name) New-Object System.Security.Cryptography.X509Certificates.X509Certificate2(, [IO.File]::ReadAllBytes((Join-Path $script:Pqc $Name))) }
    $script:Crypto = { param([string]$Name) $c = & $script:Load $Name; InModuleScope MspkiHealthCheck -Parameters @{ C = $c } { param($C) Get-MspkiCertificateCrypto -Certificate $C } }
    $script:Entry = {
        param($Cert, [string]$CaName, [string]$Role)
        $info = InModuleScope MspkiHealthCheck -Parameters @{ C = $Cert } { param($C) Get-MspkiCertificateInfo -Certificate $C }
        [pscustomobject]@{ Thumbprint = $Cert.Thumbprint; CAName = $CaName; Role = $Role; Lifecycle = 'Current'; LifecycleConfidence = 'Referenced'; Leftover = $false
            LifecycleBasis = 'test'; Sources = @('AD:CertificationAuthorities'); Info = $info; Certificate = $Cert }
    }
    $script:Platform = { param([string]$Build, $Ubr, [string]$Name = 'Windows Server 2025 Datacenter', [string]$Display = '24H2')
        [pscustomobject]@{ OsRead = $true; OsBuild = $Build; OsUbr = $Ubr; OsProductName = $Name; OsDisplayVersion = $Display; OsEditionID = 'ServerDatacenter'; OsInstallationType = 'Server'
            CspRead = $true; CspProvider = 'Microsoft Software Key Storage Provider'; CspProviderType = 0; CNGHashAlgorithm = 'SHA256'; CNGPublicKeyAlgorithm = 'RSA'; HashAlgorithm = 0 } }
    # A small estate: a classical root that lives past 2035 with an ML-DSA sub under it (mixed), and a post-quantum root with its sub
    # (pilot). Built from the fixtures; names are the generic test names.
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
}

Describe 'PQC-1 2c: every algorithm family is classified, and nothing is guessed' {
    It '<File> is <Class>' -TestCases @(
        @{ File = 'rsa3072-root.cer'; Class = 'QuantumVulnerable' }
        @{ File = 'dsa2048-root.cer'; Class = 'WeakToday' }   # FIX-15 (owner decision D63): DSA is weak today at every size
        @{ File = 'ed25519-root.cer'; Class = 'QuantumVulnerable' }
        @{ File = 'ed448-root.cer'; Class = 'QuantumVulnerable' }
        @{ File = 'mldsa44-leaf.cer'; Class = 'PostQuantum' }
        @{ File = 'mldsa65-sub.cer'; Class = 'PostQuantum' }
        @{ File = 'mldsa87-root.cer'; Class = 'PostQuantum' }
        @{ File = 'slh-dsa-sha2-128s-root.cer'; Class = 'PostQuantum' }
        @{ File = 'slh-dsa-shake-192s-root.cer'; Class = 'PostQuantum' }
        @{ File = 'slh-dsa-sha2-256s-root.cer'; Class = 'PostQuantum' }
        @{ File = 'mldsa44-rsa2048-pss-sha256-rfc10073.cer'; Class = 'Composite' }
        @{ File = 'mldsa65-ecdsa-p256-sha512-rfc10073.cer'; Class = 'Composite' }
    ) {
        param($File, $Class)
        $x = & $script:Crypto $File
        $x.Key.Class | Should -Be $Class
        $x.Key.Text | Should -Not -Match ' 0$'
    }
    It 'an ML-KEM key is post-quantum and shows its level, never a bit size' {
        $x = & $script:Crypto 'mlkem768-leaf.cer'
        $x.Key.Class | Should -Be 'PostQuantum'
        $x.Key.Text | Should -Match 'ML-KEM-768'
    }
    It 'an ML-DSA key shows "ML-DSA-65 · NIST category 3" (D51)' {
        (& $script:Crypto 'mldsa65-sub.cer').Key.Text | Should -Be ('ML-DSA-65 {0} NIST category 3' -f [char]0x00B7)
    }
    It 'an unknown identifier is Unknown with its raw OID, never guessed' {
        $k = InModuleScope MspkiHealthCheck { Get-MspkiSignatureCrypto -Oid '1.3.6.1.4.1.99999.1.2.3' }
        $k.Class | Should -Be 'Unknown'
        $k.Known | Should -BeFalse
        $k.Text | Should -Match '1\.3\.6\.1\.4\.1\.99999\.1\.2\.3'
    }
    It 'a SHA-1 signature is weak today' {
        (InModuleScope MspkiHealthCheck { Get-MspkiSignatureCrypto -Oid '1.2.840.113549.1.1.5' }).Class | Should -Be 'WeakToday'
    }
    It 'an item takes the worse of its key and signature classes' {
        InModuleScope MspkiHealthCheck {
            Get-MspkiQuantumOverallClass -KeyClass 'PostQuantum' -SignatureClass 'QuantumVulnerable' | Should -Be 'QuantumVulnerable'
            Get-MspkiQuantumOverallClass -KeyClass 'QuantumVulnerable' -SignatureClass 'WeakToday' | Should -Be 'WeakToday'
            Get-MspkiQuantumOverallClass -KeyClass 'PostQuantum' -SignatureClass 'Unknown' | Should -Be 'Unknown'
            Get-MspkiQuantumOverallClass -KeyClass 'PostQuantum' -SignatureClass 'PostQuantum' | Should -Be 'PostQuantum'
        }
    }
}

Describe 'PQC-1 2b: the template reader and profile (PQ-08, PQ-09)' {
    It 'reads the post-quantum settings a template stores in msPKI-RA-Application-Policies' {
        InModuleScope MspkiHealthCheck {
            $x = ConvertFrom-MspkiTemplateCryptoSetting -Value @('msPKI-Asymmetric-Algorithm`PZPWSTR`ML-DSA:65`msPKI-Hash-Algorithm`PZPWSTR`SHA256`msPKI-Key-Usage`DWORD`2`')
            $x.Read | Should -BeTrue; $x.AsymmetricAlgorithm | Should -Be 'ML-DSA:65'; $x.HashAlgorithm | Should -Be 'SHA256'; $x.KeyUsage | Should -Be 2
            (ConvertFrom-MspkiTemplateCryptoSetting -Value @('1.3.6.1.4.1.311.20.2.1')).Read | Should -BeFalse
        }
    }
    It 'orders the provider list by its number' {
        InModuleScope MspkiHealthCheck {
            (ConvertFrom-MspkiTemplateProviderList -Value @('2,Second Provider', '1,First Provider')) -join ';' | Should -Be 'First Provider;Second Provider'
        }
    }
    It 'a Windows Server 2003 template with a legacy CSP cannot offer ML-DSA, and says why' {
        InModuleScope MspkiHealthCheck {
            $p = Get-MspkiQuantumTemplateProfile -Template ([pscustomobject]@{ Name = 'WebServer'; SchemaVersion = 1; Providers = @('Microsoft RSA SChannel Cryptographic Provider'); KeySpec = 1; KeyFlag = 0; CryptoSettings = $null })
            $p.Capable | Should -BeFalse; $p.Encrypts | Should -BeTrue
            ($p.Reasons -join ' ') | Should -Match 'Windows Server 2003'
            ($p.Reasons -join ' ') | Should -Match 'legacy cryptographic service provider'
        }
    }
    It 'a version 3 KSP signature template can, and one that names ML-DSA is post-quantum' {
        InModuleScope MspkiHealthCheck {
            $base = @{ Name = 'Sign'; SchemaVersion = 3; Providers = @('Microsoft Software Key Storage Provider'); KeySpec = 2; KeyFlag = 0x02020000; CryptoSettings = $null }
            (Get-MspkiQuantumTemplateProfile -Template ([pscustomobject]$base)).Capable | Should -BeTrue
            $base.CryptoSettings = [pscustomobject]@{ Read = $true; AsymmetricAlgorithm = 'ML-DSA:65'; KeyUsage = 2 }
            $p = Get-MspkiQuantumTemplateProfile -Template ([pscustomobject]$base)
            $p.PostQuantum | Should -BeTrue; $p.Purpose | Should -Be 'Signature'; $p.Compatibility | Should -Be 'Windows Server 2008 or later'
        }
    }
}

Describe 'PQC-1 2c: the CA platform verdict (D52)' {
    It 'Windows Server 2025 below 26100.32860 is not capable, at or above it is' {
        InModuleScope MspkiHealthCheck -Parameters @{ P1 = (& $script:Platform '26100' 32859); P2 = (& $script:Platform '26100' 32860) } { param($P1, $P2)
            $a = Get-MspkiQuantumPlatformVerdict -Platform $P1; $a.State | Should -Be 'NotCapable'; $a.Text | Should -Match 'KB5087539'
            (Get-MspkiQuantumPlatformVerdict -Platform $P2).State | Should -Be 'Capable'
        }
    }
    It 'a later build is Windows Server 2028, labelled preview while it is one, and names what the host calls itself' {
        InModuleScope MspkiHealthCheck -Parameters @{ P = (& $script:Platform '29667' 1000 'Windows Server 2025 Datacenter' 'Dev') } { param($P)
            $v = Get-MspkiQuantumPlatformVerdict -Platform $P
            $v.State | Should -Be 'Capable'
            $v.Text | Should -Match 'Windows Server 2028 build 29667\.1000 \(preview\)'
            $v.Text | Should -Match 'names itself "Windows Server 2025 Datacenter"'
        }
    }
    It 'an older build is not capable; an unread host is "could not check", with needs rights when it was refused' {
        InModuleScope MspkiHealthCheck -Parameters @{ P = (& $script:Platform '20348' 2400 'Windows Server 2022 Datacenter' '21H2') } { param($P)
            (Get-MspkiQuantumPlatformVerdict -Platform $P).State | Should -Be 'NotCapable'
            $d = Get-MspkiQuantumPlatformVerdict -Platform $null -Outcome 'Denied'
            $d.State | Should -Be 'CouldNotCheck'; $d.Text | Should -Match 'needs local Administrators on'  # DAY-3 N2-1: the exact right
        }
    }
    It 'a CA whose certificate already has a post-quantum key is capable by existence, which a normal user can see' {
        InModuleScope MspkiHealthCheck {
            $v = Get-MspkiQuantumPlatformVerdict -Platform $null -Outcome 'Denied' -HasPostQuantumCaCertificate $true
            $v.State | Should -Be 'Capable'; $v.Basis | Should -Match 'CA certificate'
        }
    }
}

Describe 'PQC-1 2c/2d: the analysis of an estate (administrator)' {
    BeforeAll { $script:R = & $script:Analyze (& $script:Estate) }
    It 'classifies the pilot hierarchy Post-quantum and the other Mixed with its weakest link' {
        $h = @($script:R.Model.Hierarchies)
        $h.Count | Should -Be 2
        @($h | Where-Object { $_.Fact -eq 'PostQuantum' }).Count | Should -Be 1
        $m = @($h | Where-Object { $_.Fact -eq 'Mixed' })
        $m.Count | Should -Be 1
        $m[0].WeakestLink | Should -Match 'sha'
    }
    It 'reaches Stage 3, Pilot, with the next step, and is not partial for an administrator' {
        $s = $script:R.Model.Stage
        $s.Number | Should -Be 3; $s.Name | Should -Be 'Pilot'; $s.Partial | Should -BeFalse
        $s.NextStep | Should -Match 'outside the pilot'
        @($script:R.Model.Stages).Count | Should -Be 4
    }
    It 'raises PQ-01, PQ-02 and PQ-05 for the classical root that lives past 2035' {
        $ids = @($script:R.Findings | ForEach-Object { $_.Rule })
        $ids | Should -Contain 'PQ-01'; $ids | Should -Contain 'PQ-02'; $ids | Should -Contain 'PQ-05'
    }
    It 'every finding is Quantum Readiness, explains itself and carries the exit-neutral source' {
        foreach ($f in $script:R.Findings) {
            $f.Category | Should -Be 'QuantumReadiness'
            @($f.Sources) | Should -Contain 'Analysis:QuantumReadiness'
            $f.Diagnosis | Should -Not -BeNullOrEmpty
            @($f.Diagnosis.Causes).Count | Should -BeGreaterThan 0
            @($f.Diagnosis.Sources).Count | Should -BeGreaterThan 0
            $f.Quantum.WhyItMatters | Should -Not -BeNullOrEmpty
            $f.Quantum.WhatToPlan | Should -Not -BeNullOrEmpty
        }
    }
    It 'PQ-06 finds both platforms capable and PQ-08 counts the post-quantum template' {
        ($script:R.Findings | Where-Object Rule -eq 'PQ-06').Message | Should -Match '2 of 2 CA platform'
        ($script:R.Findings | Where-Object Rule -eq 'PQ-08').Message | Should -Match '1 already name a post-quantum algorithm'
    }
    It 'the model holds the timeline lines, the inventory with its CRL row, the learning cards and the executive line' {
        $m = $script:R.Model
        @($m.Timeline.Lines | ForEach-Object Year) | Should -Contain 2030
        @($m.Timeline.Lines | ForEach-Object Year) | Should -Contain 2035
        @($m.Inventory.Rows | Where-Object { $_.Item -eq 'CRL' -and $_.Class -eq 'PostQuantum' }).Count | Should -Be 1
        @($m.LearningCards).Count | Should -BeGreaterThan 0
        $m.ExecutiveLine | Should -Match '^Quantum readiness: Stage 3, Pilot'
    }
}

Describe 'PQC-1 2g: a normal user (no rights on the CA hosts)' {
    BeforeAll { $script:U = & $script:Analyze (& $script:Estate -StandardUser) }
    It 'still reaches Stage 3, marked partial with the reason' {
        $s = $script:U.Model.Stage
        $s.Number | Should -Be 3; $s.Partial | Should -BeTrue
        $s.Text | Should -Match 'needs local Administrators on ca01\.corp\.example\.test'  # DAY-3 N2-1: the exact right and host
    }
    It 'proves a CA platform by its post-quantum CA key, read from AD, without rights on the host' {
        # Both CAs of the estate have an ML-DSA key (the mixed one under a classical root), so both prove the platform by existence.
        foreach ($x in @($script:U.Model.Platforms)) { $x.State | Should -Be 'Capable'; $x.Basis | Should -Match 'CA certificate'; $x.Read | Should -BeFalse }
    }
    It 'PQ-07 is "could not check" (needs rights), never a pass' {
        $f = $script:U.Findings | Where-Object Rule -eq 'PQ-07'
        $f.Status | Should -Be 'Skipped'; $f.StatusCode | Should -Be 'PERMISSION_DENIED'
    }
}

Describe 'PQC-1 PQ1-1 (D54): PQ-10 covers only the PKI servers the run reads and this computer, never the forest' {
    BeforeAll {
        Mock -ModuleName MspkiHealthCheck Get-MspkiLocalComputerIdentity { [pscustomobject]@{ ComputerName = 'DEVPC01'; DnsDomain = 'corp.example.test' } }
        Mock -ModuleName MspkiHealthCheck Get-MspkiHostOperatingSystem {
            @($HostName | ForEach-Object { [pscustomobject]@{ HostName = $_; Found = $true; OperatingSystem = 'Windows Server 2025 Datacenter'; Version = '10.0 (26100)'; Build = 26100; Detail = 'test' } }) }
        $e = & $script:Estate
        $e.Discovery.Inventory.AdContext = [pscustomobject]@{ DomainController = 'dc01.corp.example.test' }
        $script:P = & $script:Analyze $e
    }
    It 'asks only for the CA hosts the run proved and this computer' {
        Should -Invoke -ModuleName MspkiHealthCheck Get-MspkiHostOperatingSystem -Times 1 -Exactly -Scope Describe -ParameterFilter {
            $want = @('ca01.corp.example.test', 'pqc-sub01.corp.example.test', 'devpc01.corp.example.test')
            (@($HostName).Count -eq 3) -and (@($HostName | Where-Object { $want -notcontains $_ }).Count -eq 0) }
    }
    It 'PQ-10 says what it covered and tells administrators to check the wider estate with their own management tools' {
        $f = @($script:P.Findings | Where-Object Rule -eq 'PQ-10')[0]
        $f | Should -Not -BeNullOrEmpty
        $f.Message | Should -Match 'only the PKI servers this run read and this computer'
        $f.Message | Should -Match 'your own management tools'
        $f.Message | Should -Not -Match 'census|every computer in the forest'
    }
    It 'the model names the scope of the relying-party list for the window page' {
        $script:P.Model.RelyingPartiesScope | Should -Match 'PKI servers this run read and this computer'
        $script:P.Model.RelyingPartiesScope | Should -Match 'own management tools'
    }
    It 'a learning card for PQ-10 explains the wider estate and points to the administrator''s own tools' {
        $lc = @($script:P.Model.LearningCards | Where-Object Id -eq 'wider-estate')
        $lc.Count | Should -Be 1
        @($lc[0].Findings) | Should -Contain 'PQ-10'
        $lc[0].Text | Should -Match 'own management tools'
        $lc[0].Text | Should -Match 'never lists the computers'
        @($lc[0].Sources).Count | Should -BeGreaterThan 0
    }
    It 'the PQ-10 card plans the wider estate with the administrator''s own tools' {
        $c = @($script:P.Model.Cards | Where-Object Id -eq 'PQ-10')[0]
        $c.WhatToPlan | Should -Match 'own management tools'
    }
    It 'the report shows the wider-estate card with the finding it goes with' {
        $i = [pscustomobject]@{ QuantumReadiness = $script:P.Model }
        $h = InModuleScope MspkiHealthCheck -Parameters @{ I = $i } { param($I) New-MspkiHtmlQuantumReadiness -Inventory $I }
        $h | Should -Match 'Relying parties beyond the PKI servers'
        $h | Should -Match 'Goes with PQ-10'
    }
}

Describe 'PQC-1 PQ1-1 (D54): the operating-system reader is bounded to the host names it is given' {
    It 'the operating-system reader makes no directory call without host names' {
        Mock -ModuleName MspkiHealthCheck Get-MspkiLdapObject { @() }
        InModuleScope MspkiHealthCheck { @(Get-MspkiHostOperatingSystem -HostName @() -Server 'dc01.corp.example.test').Count | Should -Be 0 }
        Should -Invoke -ModuleName MspkiHealthCheck Get-MspkiLdapObject -Times 0 -Exactly
    }
    It 'every search the reader makes names each host exactly, with no wildcard' {
        Mock -ModuleName MspkiHealthCheck Get-MspkiLdapObject { @() }
        InModuleScope MspkiHealthCheck { [void](Get-MspkiHostOperatingSystem -HostName @('ca01.corp.example.test', 'web*.corp.example.test') -Server 'dc01.corp.example.test') }
        Should -Invoke -ModuleName MspkiHealthCheck Get-MspkiLdapObject -Times 1 -Exactly -ParameterFilter {
            $ldapFilter = [string]$PesterBoundParameters['Filter']
            $ldapFilter -match '^\(&\(objectCategory=computer\)\(\|(\(dNSHostName=[^()*]+\))+\)\)$' -and $ldapFilter -match 'web\\2a\.corp' }
    }
    It 'no engine code searches computer objects without naming a host (hard rule 4)' {
        $hits = @(Get-ChildItem -Path (Join-Path $script:RepoRoot 'src') -Recurse -Include '*.ps1', '*.psm1' | Select-String -Pattern 'objectCategory=computer|objectClass=computer' |
            Where-Object { $_.Line -notmatch 'dNSHostName=' })
        @($hits | ForEach-Object { '{0}:{1}' -f $_.Path, $_.LineNumber }) | Should -BeNullOrEmpty
    }
}

Describe 'PQC-1 D53: Quantum Readiness never changes the exit code' {
    It 'the exit code is the same with and without the Quantum Readiness findings, for both accounts' {
        foreach ($std in @($false, $true)) {
            $r = & $script:Analyze (& $script:Estate -StandardUser:$std)
            $base = @(New-MspkiFinding -Category 'Run' -Target 'x' -Status 'Pass' -StatusCode 'OK' -Sources @('Run') -Message 'ok')
            InModuleScope MspkiHealthCheck -Parameters @{ B = $base; Q = @($r.Findings) } { param($B, $Q)
                Get-MspkiExitCode -Findings (@($B) + @($Q)) | Should -Be (Get-MspkiExitCode -Findings $B)
                foreach ($f in $Q) { Test-MspkiExitNeutralFinding -Finding $f | Should -BeTrue }
            }
        }
    }
    It 'a Quantum Readiness finding keeps its own diagnosis' {
        $r = & $script:Analyze (& $script:Estate)
        $f = @($r.Findings | Where-Object Rule -eq 'PQ-02')[0]
        (Get-MspkiFindingDiagnosis -Finding $f).Topic | Should -Be 'PQ-02'
    }
}

Describe 'PQC-1 2e/2f: report section and exports' {
    BeforeAll { $script:M = (& $script:Analyze (& $script:Estate)).Model; $script:Inv = [pscustomobject]@{ QuantumReadiness = $script:M } }
    It 'the report section shows the stage, the hierarchies and the planning cards' {
        $h = InModuleScope MspkiHealthCheck -Parameters @{ I = $script:Inv } { param($I) New-MspkiHtmlQuantumReadiness -Inventory $I }
        $h | Should -Match '<section id="quantum">'
        $h | Should -Match 'Stage 3, Pilot'
        $h | Should -Match 'Post-quantum'
        $h | Should -Match 'PQ-02'
        $h | Should -Match 'it has no fix scripts'
        $h | Should -Not -Match '<pre'
    }
    It 'a result without the section says so instead of failing' {
        $h = InModuleScope MspkiHealthCheck { New-MspkiHtmlQuantumReadiness -Inventory ([pscustomobject]@{ Templates = @() }) }
        $h | Should -Match 'Not in this result'
    }
    It 'QuantumInventory.csv has the design columns and one line per item' {
        $csv = InModuleScope MspkiHealthCheck -Parameters @{ M = $script:M } { param($M) ConvertTo-MspkiQuantumInventoryCsv -Model $M }
        $lines = @($csv -split "`r`n" | Where-Object { $_ })
        $lines[0] | Should -Match '"Touchpoint","Hierarchy","Item","Role","Subject"'
        $lines[0] | Should -Match '"After2030","After2035","SourceAddress"'
        ($lines.Count - 1) | Should -Be @($script:M.Inventory.Rows).Count
    }
    It 'QuantumInventory.json parses and carries the stage and the items' {
        $j = InModuleScope MspkiHealthCheck -Parameters @{ M = $script:M } { param($M) ConvertTo-MspkiQuantumInventoryJson -Model $M } | ConvertFrom-Json
        $j.Stage.Number | Should -Be 3
        @($j.Items).Count | Should -Be @($script:M.Inventory.Rows).Count
    }
    It 'a results file opened from disk rebuilds the section read-only, with the executive line' {
        $dir = Join-Path $TestDrive 'qr'
        $res = Join-Path $TestDrive 'results.json'
        $doc = [ordered]@{ Schema = 'mspki-healthcheck/2'; SchemaVersion = 2; RunInfo = [pscustomobject]@{ StartedUtc = '2026-12-08T00:00:00Z'; Tool = 'MSPKI Health Check'; ToolVersion = '0.1.0'; Completed = $true }
            ExitCode = 0; Inventory = $script:Inv; Findings = @() }
        [IO.File]::WriteAllText($res, (ConvertTo-Json -InputObject $doc -Depth 14), (New-Object Text.UTF8Encoding($false)))
        $o = Export-MspkiReportFromResults -ResultsPath $res -OutputFolder $dir
        $html = [IO.File]::ReadAllText($o.HtmlPath)
        $html | Should -Match '<section id="quantum">'
        $html | Should -Match '<a href="#quantum">Quantum readiness: Stage 3, Pilot'
        Test-Path (Join-Path $dir 'QuantumInventory.csv') | Should -BeTrue
    }
}
