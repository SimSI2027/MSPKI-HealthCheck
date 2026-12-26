# BUILD-2 D2: first-ranked causes for faults seen live on the new sub CA's HTTP publication point (docs/SCENARIOS.md 3.3).
# B2-09: a delta CRL blocked by IIS double escaping answers 404, not 400. B2-06: a retrieval-order warning whose failing URL is the HTTP
# address listed first. B2-12: NTAuth missing for a CA that publishes sign-in templates. Red on the old knowledge data, then green.
# Fixed, awaiting independent verification.
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:mk = { param([hashtable]$p) InModuleScope MspkiHealthCheck -Parameters @{ P = $p } { param($P) New-MspkiFinding @P } }
    $script:diag = { param($f) InModuleScope MspkiHealthCheck -Parameters @{ F = $f } { param($F) Get-MspkiFindingDiagnosis -Finding $F -Recompute } }
}

Describe 'B2-09: a 404 for a delta CRL name with a plus sign' {
    It 'ranks IIS double escaping first' {
        $f = & $script:mk @{ Category = 'CDP'; Role = 'CDPEndpoint'; Target = 'pki.corp.example.test'; Endpoint = 'http://pki.corp.example.test/pki/Example-Sub-CA2+.crl'
            Status = 'Fail'; StatusCode = 'HTTP_404'; Confidence = 'Referenced'; Sources = @('CDP'); Scope = 'Local'; Message = 'The delta CRL could not be downloaded: HTTP 404'
            Evidence = @('URL: http://pki.corp.example.test/pki/Example-Sub-CA2+.crl', 'HTTP 404 Not Found') }
        $d = & $script:diag $f
        $d.Topic | Should -Be 'HTTP_NOT_FOUND'
        @($d.Causes)[0].Id | Should -Be 'double-escaping'
    }
    It 'keeps "never published" first for a base CRL name without a plus sign' {
        $f = & $script:mk @{ Category = 'CDP'; Role = 'CDPEndpoint'; Target = 'pki.corp.example.test'; Endpoint = 'http://pki.corp.example.test/pki/Example-Sub-CA2.crl'
            Status = 'Fail'; StatusCode = 'HTTP_404'; Confidence = 'Referenced'; Sources = @('CDP'); Scope = 'Local'; Message = 'The CRL could not be downloaded: HTTP 404'
            Evidence = @('URL: http://pki.corp.example.test/pki/Example-Sub-CA2.crl', 'HTTP 404 Not Found') }
        @((& $script:diag $f).Causes)[0].Id | Should -Be 'not-published'
    }
}

Describe 'B2-06: retrieval order when the failing URL is the HTTP one listed first' {
    BeforeAll {
        $script:ro = { param([string[]]$ev, [string]$working) & $script:mk @{ Category = 'CDP'; Role = 'CDPEndpoint'; Target = 'Example-Sub-CA2'; RelatedCA = 'Example-Sub-CA2'
            Status = 'Warning'; StatusCode = 'RETRIEVAL_ORDER'; Severity = 'Low'; Confidence = 'Confirmed'; Sources = @('Analysis:RetrievalOrder'); Scope = 'Local'
            Message = ('Windows clients try 1 failing CDP URL(s) before the one that works ({0}) for the CRL of Example-Sub-CA2: each failing URL costs a time-out on every client without a cached copy.' -f $working)
            Evidence = $ev } }
    }
    It 'ranks "the first (HTTP) address stopped working" first, not the LDAP-order cause' {
        $f = & $script:ro @('1. http://pki.corp.example.test/pki/Example-Sub-CA2.crl -> Failed', '2. ldap:///CN=Example-Sub-CA2,CN=sub-ca02,CN=CDP,CN=Public%20Key%20Services?certificateRevocationList -> Usable') 'ldap:///CN=Example-Sub-CA2,CN=sub-ca02,CN=CDP,CN=Public%20Key%20Services?certificateRevocationList'
        $c = @((& $script:diag $f).Causes)
        $c[0].Id | Should -Be 'first-url-broken'
        @($c | Where-Object { $_.Id -eq 'ldap-from-outside' })[0].Likelihood | Should -Be 'Ruled out'
    }
    It 'still ranks the LDAP cause first when the failing URL is the LDAP one' {
        $f = & $script:ro @('1. ldap:///CN=Example-Sub-CA,CN=sub-ca01,CN=CDP,CN=Public%20Key%20Services?certificateRevocationList -> Failed', '2. http://pki.corp.example.test/pki/Example-Sub-CA.crl -> Usable') 'http://pki.corp.example.test/pki/Example-Sub-CA.crl'
        @((& $script:diag $f).Causes)[0].Id | Should -Be 'ldap-from-outside'
    }
}

Describe 'B2-12: a CA missing from NTAuth that publishes sign-in templates' {
    It 'does not rank "not a logon CA" first when the evidence names sign-in templates' {
        $f = & $script:mk @{ Category = 'ADContainer'; Target = 'Example-Sub-CA2'; RelatedCA = 'Example-Sub-CA2'; Status = 'Warning'; StatusCode = 'NOT_DISCOVERED'; Confidence = 'Confirmed'
            Sources = @('CA:GetCAProperty', 'AD:EnrollmentServices'); Scope = 'Local'; Message = 'The current CA certificate of Example-Sub-CA2 was not found in NTAuthCertificates.'
            Evidence = @('Current CA certificate: CN=Example-Sub-CA2 [AA11]', 'AIA container: published', 'NTAuthCertificates: not found; this CA publishes 2 template(s) that can be used to sign in: Example-ComputerAuth, Example-UserAuth') }
        $d = & $script:diag $f
        $d.Topic | Should -Be 'NTAUTH_MISSING'
        @($d.Causes)[0].Id | Should -Be 'removed-or-not-added'
        @($d.Causes)[0].Id | Should -Not -Be 'not-a-logon-ca'
    }
}
