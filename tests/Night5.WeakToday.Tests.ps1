# NIGHT-5 B2, owner decision D83: the weak-today health check also covers DSA keys in CA certificates and templates, and the hash each CA
# signs with. That hash is read from what the CA signed last: its current CRL, or a newer certificate it issued whose signature verifies with
# the CA's current certificate. Never from a name alone, never from the registry of the CA, never from a watched address (the watch-list does
# not change the score). What was not read is "not checked" and names the right. Keys live in memory only; names are the test names.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:Root = New-TestCertificate -Subject 'CN=Example-Root-CA' -DaysValid 3000
    $script:Ca = New-TestCertificate -Subject 'CN=Example-Sub-CA' -Signer $script:Root.Full -DaysValid 2000
    $script:Entry = {
        param($Cert, [string]$CaName, [string]$Lifecycle = 'Current', [bool]$Leftover = $false)
        $info = InModuleScope MspkiHealthCheck -Parameters @{ C = $Cert } { param($C) Get-MspkiCertificateInfo -Certificate $C }
        [pscustomobject]@{ Thumbprint = $Cert.Thumbprint; CAName = $CaName; Lifecycle = $Lifecycle; Leftover = $Leftover; Sources = @('AD:AIA'); Info = $info; Certificate = $Cert }
    }
    $script:Crl = { param([byte[]]$Bytes) InModuleScope MspkiHealthCheck -Parameters @{ B = $Bytes } { param($B) ConvertFrom-MspkiCrl -Bytes $B } }
    # Runs the check on one Enterprise CA. Own = the CRL the CA holds itself; Sightings = @{ Touchpoint; Crl | Certificate } the run saw.
    $script:Run = {
        param($Own = $null, [hashtable[]]$Sightings = @(), [object[]]$Entries = $null, [object[]]$Findings = @(), [object[]]$Templates = @(), [string[]]$Published = @(), [switch]$SkipNetwork)
        if ($null -eq $Entries) { $Entries = @((& $script:Entry $script:Root.Public ''), (& $script:Entry $script:Ca.Public 'Example-Sub-CA')) }
        # The shape of a real run: the inventory holds the JSON-safe summary, the live certificates and CA properties travel beside it
        # (a first version read them from the inventory, passed its own tests and found nothing in the lab).
        $map = @{}; foreach ($e in $Entries) { $map[$e.Thumbprint] = $e.Certificate }
        $live = @{}; if ($null -ne $Own) { $live['Example-Sub-CA'] = [pscustomobject]@{ SigningCertificates = @([pscustomobject]@{ BaseCrl = $Own; DeltaCrl = $null }) } }
        $export = @($Entries | ForEach-Object { $x = $_; InModuleScope MspkiHealthCheck -Parameters @{ E = $x } { param($E) ConvertTo-MspkiCACertificateExport -Entry $E } })
        @($export | Where-Object { $_.PSObject.Properties['Certificate'] }).Count | Should -Be 0
        $inv = [pscustomobject]@{ AdRead = $true; TemplatesRead = $true; CACertificates = $export; Templates = @($Templates)
            EnterpriseCAs = @([pscustomobject]@{ Name = 'Example-Sub-CA'; Templates = @($Published); Properties = $null }) }
        InModuleScope MspkiHealthCheck -Parameters @{ I = $inv; S = $Sightings; F = $Findings; N = [bool]$SkipNetwork; M = $map; L = $live } {
            param($I, $S, $F, $N, $M, $L)
            Reset-MspkiCryptoSighting
            foreach ($x in $S) { if ($x.Crl) { Add-MspkiCryptoSighting -Touchpoint $x.Touchpoint -Address 'http://pki.example.test/x' -Crl $x.Crl } else { Add-MspkiCryptoSighting -Touchpoint $x.Touchpoint -Address 'x' -Certificate $x.Certificate } }
            Test-MspkiWeakCryptography -Inventory $I -Findings $F -SkipNetwork:$N -Certificates $M -CAProperties $L
        }
    }
    $script:Hash = { param($Result) @($Result | Where-Object { [string]$_.Message -match 'signs with|signing hash' }) }
    $script:Sha1Crl = & $script:Crl (New-TestCrl -Issuer $script:Ca -Hash SHA1)
    $script:GoodCrl = & $script:Crl (New-TestCrl -Issuer $script:Ca)
    $script:Tpl = {
        param([string]$Name, [string[]]$Providers, $KeySpec = 2, $MinKey = 1024, [string]$Alg = '')
        [pscustomobject]@{ Name = $Name; DisplayName = $Name; SchemaVersion = 1; Providers = @($Providers); KeySpec = $KeySpec; MinimalKeySize = $MinKey
            CryptoSettings = $(if ($Alg) { [pscustomobject]@{ Read = $true; AsymmetricAlgorithm = $Alg; HashAlgorithm = 'SHA256' } } else { $null }) }
    }
}

Describe 'D83: DSA keys' {
    It 'a CA certificate with a DSA key is a confirmed Warning, whatever its size' {
        $dsa = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2(, [IO.File]::ReadAllBytes((Join-Path $script:FixturePath 'pqc\dsa2048-root.cer')))
        $w = @(& $script:Run -Own $script:GoodCrl -Entries @((& $script:Entry $dsa ''), (& $script:Entry $script:Ca.Public 'Example-Sub-CA')) | Where-Object Status -eq 'Warning')
        $w.Count | Should -Be 1
        $w[0].Category | Should -BeExactly 'Hierarchy'; $w[0].StatusCode | Should -BeExactly 'CONFIG_RISK'; $w[0].Confidence | Should -BeExactly 'Confirmed'
        $w[0].Message | Should -Match '^Weak today: the CA certificate of .* has a DSA key \(2048 bits.*FIPS 186-5'
    }
    It 'a published template whose only provider makes DSA keys is a Warning' {
        $w = @(& $script:Run -Own $script:GoodCrl -Templates @((& $script:Tpl 'Dss-Only' @('Microsoft Base DSS Cryptographic Provider'))) -Published @('Dss-Only') | Where-Object Status -eq 'Warning')
        $w.Count | Should -Be 1; $w[0].Category | Should -BeExactly 'Template'; $w[0].Severity | Should -BeExactly 'Medium'
        $w[0].Message | Should -Match '^Weak today: the published template Dss-Only .*makes DSA keys.*FIPS 186-5'
    }
    It 'a published template that lists a DSA provider beside others allows DSA keys: a Warning that names the provider' {
        $w = @(& $script:Run -Own $script:GoodCrl -Templates @((& $script:Tpl 'Agent' @('Microsoft Enhanced Cryptographic Provider v1.0', 'Microsoft Base DSS Cryptographic Provider'))) -Published @('Agent') | Where-Object Status -eq 'Warning')
        $w.Count | Should -Be 1; $w[0].Severity | Should -BeExactly 'Medium'
        $w[0].Message | Should -Match 'allows DSA keys .*Microsoft Base DSS Cryptographic Provider'
    }
    It 'a minimum of 2048 bits keeps the DSA providers out (they stop at 1024 bits): no finding, the default enrollment agent template' {
        @(& $script:Run -Own $script:GoodCrl -Templates @((& $script:Tpl 'Agent' @('Microsoft Enhanced Cryptographic Provider v1.0', 'Microsoft Base DSS Cryptographic Provider') 2 2048)) -Published @('Agent') | Where-Object Status -eq 'Warning').Count | Should -Be 0
    }
    It 'a template that names DSA as its algorithm is a Warning' {
        @(& $script:Run -Own $script:GoodCrl -Templates @((& $script:Tpl 'Cng-Dsa' @() 2 2048 'DSA')) -Published @('Cng-Dsa') | Where-Object Status -eq 'Warning').Count | Should -Be 1
    }
    It 'a Diffie-Hellman key exchange provider, and a template nobody publishes, are not DSA findings' {
        $t = @((& $script:Tpl 'Dh' @('Microsoft RSA SChannel Cryptographic Provider', 'Microsoft DH SChannel Cryptographic Provider') 1 2048), (& $script:Tpl 'Dh2' @('Microsoft Base DSS and Diffie-Hellman Cryptographic Provider') 1 0), (& $script:Tpl 'Unused' @('Microsoft Base DSS Cryptographic Provider')))
        @(& $script:Run -Own $script:GoodCrl -Templates $t -Published @('Dh', 'Dh2') | Where-Object Status -eq 'Warning').Count | Should -Be 0
    }
}

Describe 'D83: the hash a CA signs with' {
    It 'the CA''s own current CRL signed with SHA-1 is a confirmed Warning about that CA, with the diagnosis of the check' {
        $h = @(& $script:Hash (& $script:Run -Own $script:Sha1Crl))
        $h.Count | Should -Be 1
        $h[0].Status | Should -BeExactly 'Warning'; $h[0].StatusCode | Should -BeExactly 'CONFIG_RISK'; $h[0].Confidence | Should -BeExactly 'Confirmed'
        $h[0].Category | Should -BeExactly 'Hierarchy'; $h[0].RelatedCA | Should -BeExactly 'Example-Sub-CA'
        $h[0].Message | Should -Match '^Weak today: the CA Example-Sub-CA signs with SHA-1: its current CRL'
        $d = InModuleScope MspkiHealthCheck -Parameters @{ F = $h[0] } { param($F) Get-MspkiFindingDiagnosis -Finding $F }
        $d.Topic | Should -BeExactly 'WEAK_TODAY_CRYPTO'
        @($d.Causes | Where-Object { [string]$_.Cause -match 'signs with' }).Count | Should -Be 1
    }
    It 'a SHA-256 CRL is a Pass that names the CA' {
        $h = @(& $script:Hash (& $script:Run -Own $script:GoodCrl))
        $h.Count | Should -Be 1; $h[0].Status | Should -BeExactly 'Pass'; $h[0].Message | Should -Match 'Example-Sub-CA'
    }
    It 'a published CRL counts when the CA itself was not read and its signature verifies' {
        $h = @(& $script:Hash (& $script:Run -Sightings @(@{ Touchpoint = 'CDP'; Crl = $script:Sha1Crl })))
        $h[0].Status | Should -BeExactly 'Warning'
    }
    It 'a CRL that only carries the CA''s name (another key) is not evidence' {
        $fake = New-TestCertificate -Subject 'CN=Example-Sub-CA' -DaysValid 900
        $h = @(& $script:Hash (& $script:Run -Sightings @(@{ Touchpoint = 'CDP'; Crl = (& $script:Crl (New-TestCrl -Issuer $fake -Hash SHA1)) })))
        @($h | Where-Object Status -eq 'Warning').Count | Should -Be 0
        $h[0].Status | Should -BeExactly 'Skipped'
    }
    It 'what the CA signed last decides: a newer SHA-1 certificate beats an older good CRL, an older SHA-1 certificate does not' {
        $new = New-TestCertificate -Subject 'CN=web01.corp.example.test' -Signer $script:Ca.Full -Hash SHA1 -DaysBefore 0 -IsCA $false
        $old = New-TestCertificate -Subject 'CN=web02.corp.example.test' -Signer $script:Ca.Full -Hash SHA1 -DaysBefore 20 -IsCA $false
        $h = @(& $script:Hash (& $script:Run -Own $script:GoodCrl -Sightings @(@{ Touchpoint = 'OCSP'; Certificate = $new.Public })))
        $h[0].Status | Should -BeExactly 'Warning'; $h[0].Message | Should -Match 'a certificate it issued on \d{4}-\d{2}-\d{2}'
        (& $script:Hash (& $script:Run -Own $script:GoodCrl -Sightings @(@{ Touchpoint = 'OCSP'; Certificate = $old.Public })))[0].Status | Should -BeExactly 'Pass'
    }
    It 'a certificate alone is evidence of the day it was issued, so the confidence is Inferred' {
        $old = New-TestCertificate -Subject 'CN=web02.corp.example.test' -Signer $script:Ca.Full -Hash SHA1 -DaysBefore 20 -IsCA $false
        $h = @(& $script:Hash (& $script:Run -Sightings @(@{ Touchpoint = 'ThisComputer'; Certificate = $old.Public })))
        $h[0].Status | Should -BeExactly 'Warning'; $h[0].Confidence | Should -BeExactly 'Inferred'
    }
    It 'a certificate of a watched address is not used: the watch-list never changes the score' {
        $new = New-TestCertificate -Subject 'CN=web01.corp.example.test' -Signer $script:Ca.Full -Hash SHA1 -DaysBefore 0 -IsCA $false
        (& $script:Hash (& $script:Run -Own $script:GoodCrl -Sightings @(@{ Touchpoint = 'WatchList'; Certificate = $new.Public })))[0].Status | Should -BeExactly 'Pass'
    }
    It 'a CRL past its next update is not the current one' {
        $h = @(& $script:Hash (& $script:Run -Own (& $script:Crl (New-TestCrl -Issuer $script:Ca -Hash SHA1 -HoursBefore 400 -HoursValid 100))))
        $h[0].Status | Should -BeExactly 'Skipped'
    }
    It 'an offline root that signs its CRL with SHA-1 is a Warning; a root with no CRL in the run is not mentioned' {
        $w = @(& $script:Run -Own $script:GoodCrl -Sightings @(@{ Touchpoint = 'CDP'; Crl = (& $script:Crl (New-TestCrl -Issuer $script:Root -Hash SHA1)) }) | Where-Object Status -eq 'Warning')
        $w.Count | Should -Be 1; $w[0].Message | Should -Match '^Weak today: the CA Example-Root-CA signs with SHA-1'
        @(& $script:Run -Own $script:GoodCrl | Where-Object { [string]$_.Message -match 'Example-Root-CA' }).Count | Should -Be 0
    }
    It 'nothing read is "could not check", never a Pass, never exit code 5 by itself, and names the right when the CA refused this account' {
        $h = @(& $script:Hash (& $script:Run))
        $h.Count | Should -Be 1; $h[0].Status | Should -BeExactly 'Skipped'; $h[0].StatusCode | Should -BeExactly 'NOT_DISCOVERED'; $h[0].Message | Should -Match '^Could not check'
        InModuleScope MspkiHealthCheck -Parameters @{ F = $h[0] } { param($F) Test-MspkiIncompleteFinding -Finding $F } | Should -BeFalse
        $h[0].Message | Should -Not -Match 'Read permission'
        $no = New-MspkiFinding -Category 'CA' -Target 'Example-Sub-CA' -RelatedCA 'Example-Sub-CA' -Status 'Error' -StatusCode 'PERMISSION_DENIED' -Sources @('CA:GetCAProperty') -Message 'refused'
        (& $script:Hash (& $script:Run -Findings @($no)))[0].Message | Should -Match ([regex]::Escape('the Read permission on the CA Example-Sub-CA'))
    }
    It 'with the network off it is skipped by choice and does not make the run incomplete' {
        $h = @(& $script:Hash (& $script:Run -SkipNetwork))
        $h[0].StatusCode | Should -BeExactly 'NOT_APPLICABLE'
        InModuleScope MspkiHealthCheck -Parameters @{ F = $h[0] } { param($F) Test-MspkiIncompleteFinding -Finding $F } | Should -BeFalse
    }
    It 'the engine runs the check after this computer''s certificates were read and before the watch-list' {
        $src = [System.IO.File]::ReadAllText((Join-Path $script:RepoRoot 'src\Start-MspkiHealthCheck.ps1'))
        $at = @('Analysis:LocalEvidence', 'Analysis:WeakCryptography', 'Probe:WatchList' | ForEach-Object { $src.IndexOf("Start-MspkiStageTimer -Stage '$_'") })
        $src | Should -Match 'Test-MspkiWeakCryptography [^\r\n]*-Certificates \$d\.Certificates -CAProperties \$d\.CAProperties'
        $at[0] | Should -BeGreaterThan 0; $at[1] | Should -BeGreaterThan $at[0]; $at[2] | Should -BeGreaterThan $at[1]
    }
}