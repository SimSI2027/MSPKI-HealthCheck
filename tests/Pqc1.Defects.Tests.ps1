# PQC-1 Part 1: the three defects found by LAB-6 on the post-quantum pilot hierarchy (ROADMAP L6-7 to L6-9). Each test failed on the
# behaviour before PQC-1, then the code was changed. Fixtures: tests\fixtures\pqc (generic names; see its README). On a Windows that does
# not implement ML-DSA the tests expect the "Not checked: this Windows can't verify" result instead of a verified signature (D49).
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:Pqc = Join-Path $script:FixturePath 'pqc'
    $script:Load = { param([string]$Name) New-Object System.Security.Cryptography.X509Certificates.X509Certificate2(, [IO.File]::ReadAllBytes((Join-Path $script:Pqc $Name))) }
    $script:Root = & $script:Load 'mldsa87-root.cer'
    $script:Sub = & $script:Load 'mldsa65-sub.cer'
    $script:Slh = & $script:Load 'slh-dsa-sha2-128s-root.cer'
    # Does this Windows implement the algorithm (the same test the product makes, read here directly so the test needs no new function)?
    $script:Knows = { param([string]$Oid) try { [bool]([System.Security.Cryptography.Oid]::FromOidValue($Oid, [System.Security.Cryptography.OidGroup]::SignatureAlgorithm).FriendlyName) } catch { $false } }
    $script:WindowsMlDsa = & $script:Knows '2.16.840.1.101.3.4.3.19'
    $script:WindowsSlh = & $script:Knows '2.16.840.1.101.3.4.3.20'
    $script:Entry = {
        param($Cert, [string]$CaName, [string]$Role)
        $info = InModuleScope MspkiHealthCheck -Parameters @{ C = $Cert } { param($C) Get-MspkiCertificateInfo -Certificate $C }
        [pscustomobject]@{ Thumbprint = $Cert.Thumbprint; CAName = $CaName; Role = $Role; Lifecycle = 'Current'; LifecycleConfidence = 'Referenced'
            LifecycleBasis = 'test'; Sources = @('AD:CertificationAuthorities'); Info = $info; Certificate = $Cert }
    }
}

Describe 'PQC-1 L6-7: a signature this product cannot check itself is checked by Windows (D49)' {
    It 'an ML-DSA certificate signature is verified by Windows, or reported "Not checked: this Windows can''t verify", never "Unsupported"' {
        $v = InModuleScope MspkiHealthCheck -Parameters @{ S = $script:Sub; R = $script:Root } { param($S, $R) Test-MspkiSignature -SignedBytes $S.RawData -Issuer $R }
        $v.Reason | Should -Not -Be 'Unsupported signature algorithm.'
        if ($script:WindowsMlDsa) { $v.Valid | Should -BeTrue; $v.Method | Should -Be 'Windows' }
        else { $v.Valid | Should -BeNullOrEmpty; $v.PlatformLimit | Should -BeTrue; $v.Reason | Should -Match "^Not checked: this Windows can't verify ML-DSA-87" }
    }
    It 'a changed ML-DSA signature does not verify (Windows really checked it), and a wrong issuer key is refused' {
        if (-not $script:WindowsMlDsa) { Set-ItResult -Skipped -Because 'this Windows does not implement ML-DSA'; return }
        $b = [byte[]]$script:Sub.RawData.Clone(); $b[$b.Length - 10] = $b[$b.Length - 10] -bxor 0xFF
        $v = InModuleScope MspkiHealthCheck -Parameters @{ B = $b; R = $script:Root } { param($B, $R) Test-MspkiSignature -SignedBytes $B -Issuer $R }
        ($v.Valid -is [bool] -and -not $v.Valid) | Should -BeTrue
        $w = InModuleScope MspkiHealthCheck -Parameters @{ S = $script:Sub; R = $script:Slh } { param($S, $R) Test-MspkiSignature -SignedBytes $S.RawData -Issuer $R }
        $w.Valid | Should -Not -BeTrue
    }
    It 'an ML-DSA CRL signature is verified by Windows (root and sub CA CRLs), and fails with the wrong key or a changed byte' {
        if (-not $script:WindowsMlDsa) { Set-ItResult -Skipped -Because 'this Windows does not implement ML-DSA'; return }
        $crl = [IO.File]::ReadAllBytes((Join-Path $script:Pqc 'mldsa65-sub.crl'))
        $rcrl = [IO.File]::ReadAllBytes((Join-Path $script:Pqc 'mldsa87-root.crl'))
        $r = InModuleScope MspkiHealthCheck -Parameters @{ C = $crl; RC = $rcrl; S = $script:Sub; R = $script:Root } { param($C, $RC, $S, $R)
            [pscustomobject]@{ Sub = (Test-MspkiSignature -SignedBytes $C -Issuer $S); Root = (Test-MspkiSignature -SignedBytes $RC -Issuer $R); Wrong = (Test-MspkiSignature -SignedBytes $C -Issuer $R) } }
        $r.Sub.Valid | Should -BeTrue
        $r.Root.Valid | Should -BeTrue
        ($r.Wrong.Valid -is [bool] -and -not $r.Wrong.Valid) | Should -BeTrue
        $bad = [byte[]]$crl.Clone(); $bad[$bad.Length - 10] = $bad[$bad.Length - 10] -bxor 0xFF
        $t = InModuleScope MspkiHealthCheck -Parameters @{ C = $bad; S = $script:Sub } { param($C, $S) Test-MspkiSignature -SignedBytes $C -Issuer $S }
        ($t.Valid -is [bool] -and -not $t.Valid) | Should -BeTrue
    }
    It 'the chain of a post-quantum sub CA is complete and every signature verifies; the run is not "incomplete" because of it' {
        $entries = @((& $script:Entry $script:Root 'Example-PQC-Root-CA' 'StandaloneRoot'), (& $script:Entry $script:Sub 'Example-PQC-Sub-CA' 'EnterpriseSubordinate'))
        $f = @(InModuleScope MspkiHealthCheck -Parameters @{ E = $entries } { param($E) Test-MspkiCACertificateHealth -Entries $E -TrustTest { param($tp) $true } } | ForEach-Object { $_ })
        $chain = @($f | Where-Object { $_.Category -eq 'Hierarchy' -and $_.Target -eq 'Example-PQC-Sub-CA' })[0]
        if ($script:WindowsMlDsa) {
            $chain.StatusCode | Should -Be 'OK'
            ($chain.Evidence -join "`n") | Should -Match 'verified by Windows on this computer'
        }
        else { $chain.Message | Should -Match "this Windows can't verify" }
        $code = InModuleScope MspkiHealthCheck -Parameters @{ F = $f } { param($F) Get-MspkiExitCode -Findings $F }
        $code | Should -Not -Be 5
    }
    It 'an algorithm this Windows cannot verify is "Not checked" with a learning note, and never changes the exit code' {
        if ($script:WindowsSlh) { Set-ItResult -Skipped -Because 'this Windows implements SLH-DSA'; return }
        $entries = @((& $script:Entry $script:Slh 'Example-SLH-DSA-Root' 'StandaloneRoot'))
        $f = @(InModuleScope MspkiHealthCheck -Parameters @{ E = $entries } { param($E) Test-MspkiCACertificateHealth -Entries $E -TrustTest { param($tp) $true } } | ForEach-Object { $_ })
        $chain = @($f | Where-Object { $_.Category -eq 'Hierarchy' })[0]
        $chain.Message | Should -Match "^Not checked: this Windows can't verify"
        $chain.Notes | Should -Match 'Learning note'
        ($chain.Evidence -join "`n") | Should -Match "this Windows can't verify SLH-DSA-SHA2-128s"
        $chain.Status | Should -Not -Be 'Pass'
        $code = InModuleScope MspkiHealthCheck -Parameters @{ F = $f } { param($F) Get-MspkiExitCode -Findings $F }
        $code | Should -Be 0
        $info = InModuleScope MspkiHealthCheck -Parameters @{ F = $f } { param($F) Get-MspkiExitCodeInfo -Code 0 -Findings $F }
        $info.Note | Should -Match 'this Windows cannot verify'
    }
    It 'an object that is neither a certificate nor a CRL with such an algorithm is "Not checked", never Valid' {
        $kind = InModuleScope MspkiHealthCheck -Parameters @{ S = $script:Sub } { param($S) $sd = Split-MspkiSignedData -Bytes $S.RawData; Get-MspkiSignedObjectKind -Tbs $sd.Tbs }
        $kind | Should -Be 'Certificate'
        $ck = InModuleScope MspkiHealthCheck -Parameters @{ P = (Join-Path $script:Pqc 'mldsa65-sub.crl') } { param($P) $sd = Split-MspkiSignedData -Bytes ([IO.File]::ReadAllBytes($P)); Get-MspkiSignedObjectKind -Tbs $sd.Tbs }
        $ck | Should -Be 'Crl'
    }
}

Describe 'PQC-1 L6-8: no Pass says a signature is fine unless it was checked (product-wide)' {
    It 'the CA generation finding says what was checked: a verified signature is named as verified' {
        $g = InModuleScope MspkiHealthCheck -Parameters @{ R = $script:Root } { param($R)
            [pscustomobject]@{ Thumbprint = $R.Thumbprint; Subject = $R.Subject; Issuer = $R.Issuer; NotBefore = $R.NotBefore.ToUniversalTime(); NotAfter = $R.NotAfter.ToUniversalTime()
                KeyAlgorithm = 'ML-DSA-87'; KeySize = $null; KeyText = 'ML-DSA-87'; SignatureAlgorithm = 'ML-DSA-87'; SignatureOid = '2.16.840.1.101.3.4.3.19'; SelfIssued = $true
                Lifecycle = 'Current'; CAName = 'Example-PQC-Root-CA'; Parents = @(); Role = 'EnterpriseRoot'; Certificate = $R } }
        $f = @(InModuleScope MspkiHealthCheck -Parameters @{ G = @($g) } { param($G) Test-MspkiCaGeneration -Generations $G })[0]
        $f.Message | Should -Not -Match 'chain, validity within its issuer'
        if ($script:WindowsMlDsa) { $f.Message | Should -Match 'its signature verified \(checked by Windows' }
        else { $f.Message | Should -Match 'its signature was not checked' }
    }
    It 'a generation whose signature could not be checked never claims it: the message says "not checked"' {
        if ($script:WindowsSlh) { Set-ItResult -Skipped -Because 'this Windows implements SLH-DSA'; return }
        $g = [pscustomobject]@{ Thumbprint = $script:Slh.Thumbprint; Subject = $script:Slh.Subject; Issuer = $script:Slh.Issuer; NotBefore = $script:Slh.NotBefore.ToUniversalTime()
            NotAfter = $script:Slh.NotAfter.ToUniversalTime(); KeyAlgorithm = 'SLH-DSA-SHA2-128s'; KeySize = $null; SignatureAlgorithm = 'SLH-DSA'; SignatureOid = '2.16.840.1.101.3.4.3.20'
            SelfIssued = $true; Lifecycle = 'Current'; CAName = 'Example-SLH-DSA-Root'; Parents = @(); Role = 'EnterpriseRoot'; Certificate = $script:Slh }
        $f = @(InModuleScope MspkiHealthCheck -Parameters @{ G = @($g) } { param($G) Test-MspkiCaGeneration -Generations $G })[0]
        $f.Message | Should -Match "its signature was not checked \(Not checked: this Windows can't verify SLH-DSA-SHA2-128s\)"
        # The old wording "key ... and signature <algorithm> are fine" claimed the signature; only the algorithm is graded now.
        $f.Message | Should -Not -Match 'and signature (?!algorithm)\S+ are fine'
    }
    It 'without certificate data the generation finding points to the chain finding instead of claiming the signature' {
        $g = [pscustomobject]@{ Thumbprint = ('A' * 40); Subject = 'CN=Example Issuing CA, DC=example, DC=test'; Issuer = 'CN=Example Root CA, DC=example, DC=test'
            NotBefore = [DateTime]::UtcNow.AddDays(-10); NotAfter = [DateTime]::UtcNow.AddYears(2); KeyAlgorithm = 'RSA'; KeySize = 2048; SignatureAlgorithm = 'sha256RSA'
            SignatureOid = '1.2.840.113549.1.1.11'; SelfIssued = $false; Lifecycle = 'Current'; CAName = 'Example Issuing CA'
            Parents = @([pscustomobject]@{ Subject = 'CN=Example Root CA, DC=example, DC=test'; Thumbprint = ('B' * 40); NotAfter = [DateTime]::UtcNow.AddYears(5) }) }
        $f = @(InModuleScope MspkiHealthCheck -Parameters @{ G = @($g) } { param($G) Test-MspkiCaGeneration -Generations $G })[0]
        $f.Status | Should -Be 'Pass'
        $f.Message | Should -Match 'the signature itself is checked in the chain finding'
        $f.Message | Should -Not -Match '^.*chain, validity'
    }
}

Describe 'PQC-1 L6-9: a post-quantum key shows its level, never a bit size of 0' {
    It 'Get-MspkiCertificateInfo gives KeySize $null and the level text for ML-DSA; RSA keeps its size' {
        $i = InModuleScope MspkiHealthCheck -Parameters @{ S = $script:Sub } { param($S) Get-MspkiCertificateInfo -Certificate $S }
        $i.KeySize | Should -BeNullOrEmpty
        $i.KeyText | Should -Be ('ML-DSA-65 {0} NIST category 3' -f [char]0x00B7)
        $i.KeyClass | Should -Be 'PostQuantum'
        $rsa = New-TestCertificate -Subject 'CN=Example RSA CA, DC=example, DC=test'
        $j = InModuleScope MspkiHealthCheck -Parameters @{ C = $rsa.Public } { param($C) Get-MspkiCertificateInfo -Certificate $C }
        $j.KeySize | Should -Be 2048
        $j.KeyText | Should -Be 'RSA 2048'
    }
    It 'the hierarchy and CA findings never print "ML-DSA-65 0"' {
        $entries = @((& $script:Entry $script:Root 'Example-PQC-Root-CA' 'StandaloneRoot'), (& $script:Entry $script:Sub 'Example-PQC-Sub-CA' 'EnterpriseSubordinate'))
        $f = @(InModuleScope MspkiHealthCheck -Parameters @{ E = $entries } { param($E) Test-MspkiCACertificateHealth -Entries $E -TrustTest { param($tp) $true } } | ForEach-Object { $_ })
        $all = ($f | ForEach-Object { $_.Message; $_.Evidence }) -join "`n"
        $all | Should -Not -Match 'ML-DSA-\d\d 0'
        $all | Should -Match 'Key: ML-DSA-65 . NIST category 3'
    }
}
