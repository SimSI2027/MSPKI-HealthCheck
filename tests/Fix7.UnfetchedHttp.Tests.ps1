# FIX-7 V1-19: a CA that is down cannot keep a Pass for an HTTP CRL that was not fetched. Its AIA and CDP addresses come from a verified
# certificate it issued (A6B-40), but nothing fetched them; "publishes its CRL over HTTP, so clients that are not in the domain can fetch
# it" stayed a Confirmed Pass. Now that claim needs an HTTP address that returned the object in this run. Fails on the old behaviour.
# Example names only (example.test).

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:Urls = @('ldap:///CN=Example-Sub-CA2,CN=sub-ca02,CN=CDP,CN=Public Key Services,CN=Services,CN=Configuration,DC=corp,DC=example,DC=test?certificateRevocationList?base?objectClass=cRLDistributionPoint',
        'http://pki.example.test/CertEnroll/Example-Sub-CA2.crl')
    $script:Pub = {
        param($Outcome, [string]$Kind = 'CDP')
        InModuleScope MspkiHealthCheck -Parameters @{ U = $script:Urls; O = $Outcome; K = $Kind } {
            param($U, $O, $K)
            $a = @{ IssuerName = 'Example-Sub-CA2'; Kind = $K; Urls = $U; Sources = @('Analysis:Hierarchy', 'certificate CN=web01 issued by Example-Sub-CA2') }
            if ($null -ne $O) { $a['UrlOutcome'] = $O }
            Test-MspkiPublicationProtocol @a
        }
    }
}

Describe 'V1-19: an HTTP address that nobody fetched is not a Pass' {
    It 'the down CA''s case: HTTP CDP not fetched -> Information "not shown", never the Confirmed claim' {
        $f = & $script:Pub @{}
        $f.Status | Should -Be 'Information'
        $f.StatusCode | Should -Be 'NOT_TESTED'
        $f.Confidence | Should -Not -Be 'Confirmed'
        $f.Message | Should -Match 'no HTTP address was fetched in this run'
        $f.Message | Should -Not -Match 'so clients that are not in the domain can fetch it'
        ($f.Evidence -join "`n") | Should -Match 'Example-Sub-CA2\.crl -> NotTested'
    }
    It 'the same for the AIA' {
        $f = & $script:Pub @{} 'AIA'
        $f.Status | Should -Be 'Information'
        $f.Message | Should -Match 'CA certificate \(AIA\)'
    }
    It 'an HTTP address that failed: Information, pointing to the retrieval-order finding' {
        $f = & $script:Pub @{ 'http://pki.example.test/CertEnroll/Example-Sub-CA2.crl' = 'Failed' }
        $f.Status | Should -Be 'Information'
        $f.Message | Should -Match 'retrieval-order finding'
    }
    It 'an HTTP address that returned the CRL in this run keeps the Pass (the healthy case, any spelling of the URL)' {
        $f = & $script:Pub @{ 'HTTP://PKI.example.test/CertEnroll/Example-Sub-CA2.crl' = 'Usable' }
        $f.Status | Should -Be 'Pass'
        $f.Confidence | Should -Be 'Confirmed'
        $f.Message | Should -Match 'can fetch it'
    }
    It 'LDAP only stays the design Warning, fetched or not' {
        $f = InModuleScope MspkiHealthCheck { Test-MspkiPublicationProtocol -IssuerName 'Example-Sub-CA2' -Kind 'CDP' -Urls @('ldap:///CN=x?certificateRevocationList') -UrlOutcome @{} }
        $f.Status | Should -Be 'Warning'
        $f.StatusCode | Should -Be 'CONFIG_RISK'
    }
    It 'the hierarchy analysis hands the run''s outcomes to the check' {
        $src = Get-Content -Raw -LiteralPath (Join-Path $script:RepoRoot 'src\Analyzers\HierarchyHealth.ps1')
        $src | Should -Match 'Test-MspkiPublicationProtocol [^\r\n]*-UrlOutcome \$urlOutcome'
    }
}
