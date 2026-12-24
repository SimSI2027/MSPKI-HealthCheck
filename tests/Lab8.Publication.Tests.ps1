# LAB-7, second half: two statements that the lab showed to be wrong.
# 1. "X publishes its CRL only over LDAP" was said as a fact although only a certificate the CA issued earlier was read, not the CA's own settings: the CA had an HTTP
#    address by then. 2. A finding about a template (1024-bit keys, SHA-1 request signatures) named "the CA certificate was made years ago" as its first cause.
# Generic names only.
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:Ldap = 'ldap:///CN=Example-Sub-CA,CN=sub-ca01,CN=CDP,CN=Public Key Services,CN=Services,CN=Configuration,DC=corp,DC=example,DC=test?certificateRevocationList?base?objectClass=cRLDistributionPoint'
    $script:Web = 'http://pki.example.test/CertEnroll/Example-Sub-CA.crl'
    # The two steps the analysis takes per CA: which list counts ($CaUrls: the CA's own settings; $CertUrls: a certificate it issued), then the grading.
    $script:Run = { param([string[]]$CaUrls, [string[]]$CertUrls, [hashtable]$Outcome = @{})
        InModuleScope MspkiHealthCheck -Parameters @{ L = $CaUrls; C = $CertUrls; O = $Outcome } { param($L, $C, $O)
            $own = 'URL properties of Example-Sub-CA (what it writes into the certificates it issues)'
            $p = $(if (Get-Command Get-MspkiPublicationBasis -ErrorAction SilentlyContinue) { Get-MspkiPublicationBasis -Kind CDP -Urls $C -From 'certificate CN=app01 issued by Example-Sub-CA' -CaUrls $L -CaFrom $own } else { [pscustomobject]@{ Urls = $C; Basis = 'none'; From = ''; Note = '' } })
            $a = @{ IssuerName = 'Example-Sub-CA'; Kind = 'CDP'; Urls = $p.Urls; UrlOutcome = $O }; if ($p.Basis -ne 'none') { $a.Basis = $p.Basis }
            $f = Test-MspkiPublicationProtocol @a; [void](Add-MspkiFindingDiagnosis -Findings @($f)); [pscustomobject]@{ Finding = $f; From = $p.From; Note = $p.Note }
        } }
}

Describe 'What a CA publishes is said from what was read' {
    It 'the CA was not read: the sentence is about a certificate it issued, and says what was not read' {
        $r = & $script:Run @() @($script:Ldap)
        $r.Finding.Status | Should -Be 'Warning'
        $r.Finding.Message | Should -Match '^A certificate issued by Example-Sub-CA names its CRL \(CDP\) only over LDAP'
        $r.Finding.Message | Should -Match 'What the CA writes into new certificates was not read in this run'
        $r.Finding.Message | Should -Not -Match 'Example-Sub-CA publishes'
        $r.Finding.Diagnosis.Topic | Should -Be 'CDP_LDAP_ONLY'
    }
    It 'the CA already writes an HTTP address: only the earlier certificate is LDAP only, and the step is to renew it' {
        $r = & $script:Run @($script:Ldap, $script:Web) @($script:Ldap)
        $r.Finding.Message | Should -Match '^An earlier certificate issued by Example-Sub-CA'
        $r.Finding.Message | Should -Match 'The CA now writes an HTTP address into new certificates'
        $r.Finding.Remediation | Should -Match '^Renew the certificate'
        $r.Finding.Remediation | Should -Not -Match 'add an HTTP'
        $r.Note | Should -Match 'pki\.example\.test'
        $r.Finding.Diagnosis.Topic | Should -Be 'CDP_LDAP_ONLY'
    }
    It 'the CA no longer writes the HTTP address that an earlier certificate has: a Warning, not a Pass' {
        $r = & $script:Run @($script:Ldap) @($script:Ldap, $script:Web) @{ $script:Web = 'Usable' }
        $r.Finding.Status | Should -Be 'Warning'
        $r.Finding.Message | Should -Match '^Example-Sub-CA publishes its CRL \(CDP\) only over LDAP'
        $r.Note | Should -Match 'An earlier certificate still names an HTTP address'
    }
    It 'the settings of the CA say LDAP only: the plain sentence stays, with or without a certificate' {
        (& $script:Run @($script:Ldap) @($script:Ldap)).Finding.Message | Should -Match '^Example-Sub-CA publishes its CRL \(CDP\) only over LDAP \(1 address, no HTTP address\)'
    }
    It 'an HTTP address on both sides stays a Pass' {
        (& $script:Run @($script:Ldap, $script:Web) @($script:Ldap, $script:Web) @{ $script:Web = 'Usable' }).Finding.Status | Should -Be 'Pass'
    }
    It 'the analysis hands both lists to the check' {
        $src = Get-Content -Raw -LiteralPath (Join-Path $script:RepoRoot 'src\Analyzers\HierarchyHealth.ps1')
        $src | Should -Match 'Get-MspkiPublicationBasis -Kind \$k [^\r\n]*-CaUrls @\(\$i\[''Live'' \+ \$k\]\)'
        $src | Should -Match 'Test-MspkiPublicationProtocol [^\r\n]*-Basis \$pb\.Basis'
    }
}

Describe 'Weak cryptography: the first cause is about the thing the finding names' {
    It '<Name>' -ForEach @(
        @{ Name = 'a template with 1024-bit keys'; Role = 'Template'; Category = 'Template'; Text = 'Weak today: the published template Example-Web allows keys of 1024 bits (RSA under 2048 bits).'; Id = 'old-template' }
        @{ Name = 'a template that asks for SHA-1'; Role = 'Template'; Category = 'Template'; Text = 'Weak today: the published template Example-OCSP asks for SHA-1 request signatures (its hash algorithm setting).'; Id = 'sha1-request-hash' }
        @{ Name = 'a template with a DSS provider'; Role = 'Template'; Category = 'Template'; Text = 'Weak today: the published template Example-Old allows DSA keys (provider Microsoft Base DSS Cryptographic Provider; not approved for new signatures at any size, FIPS 186-5).'; Id = 'dsa-key' }
        @{ Name = 'a CA that signs with SHA-1'; Role = 'IssuingCA'; Category = 'Hierarchy'; Text = 'Weak today: the CA Example-Sub-CA signs with SHA-1: its current CRL (2026-12-01, published at http://pki.example.test/x.crl) has a SHA-1 signature (sha1RSA).'; Id = 'ca-signing-hash' }
        @{ Name = 'an old CA certificate'; Role = 'IssuingCA'; Category = 'Hierarchy'; Text = 'Weak today: the CA certificate of Example-Sub-CA has a SHA-1 signature (sha1RSA) and an RSA key of 1024 bits (under 2048 bits).'; Id = 'legacy-ca' }
    ) {
        $f = InModuleScope MspkiHealthCheck -Parameters @{ T = $Text; R = $Role; C = $Category } { param($T, $R, $C)
            $x = New-MspkiFinding -Category $C -Role $R -Stage 'Analysis' -Target 'x' -Status 'Warning' -StatusCode 'CONFIG_RISK' -Severity 'Medium' -Confidence 'Confirmed' -Sources @('Analysis:WeakCryptography') -Message $T
            [void](Add-MspkiFindingDiagnosis -Findings @($x)); $x }
        $f.Diagnosis.Topic | Should -Be 'WEAK_TODAY_CRYPTO'
        $f.Diagnosis.Causes[0].Id | Should -Be $Id
    }
}

Describe 'Texts for users' {
    It 'never speak of "the lab": the reader does not know it ("proven in a lab" is explained in the glossary)' {
        $bad = New-Object System.Collections.ArrayList
        foreach ($f in Get-ChildItem (Join-Path $script:RepoRoot 'src') -Recurse -Include *.ps1, *.psd1 | Where-Object { $_.Name -notlike 'FixScripts.*' }) {
            $t = $null; $e = $null
            [void][System.Management.Automation.Language.Parser]::ParseFile($f.FullName, [ref]$t, [ref]$e)
            foreach ($k in $t) { if ($k -is [System.Management.Automation.Language.StringToken] -and [string]$k.Value -match '(?i)\b(in|on) the lab\b|\bthe lab (case|run)\b|\(lab:|\bseen in a lab\b') { [void]$bad.Add(('{0}:{1}' -f $f.Name, $k.Extent.StartLineNumber)) } }
        }
        ($bad -join ', ') | Should -BeNullOrEmpty
    }
}
