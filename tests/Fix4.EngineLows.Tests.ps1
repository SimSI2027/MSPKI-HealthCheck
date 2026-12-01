# FIX-4 D2: open engine items, each red on the old behaviour, then green. Generic names only. Fixed, awaiting independent verification.
# F2-03: AD_CA_CERT_NOT_PUBLISHED ranked "never published (offline root ...)" first for a SUBORDINATE CA, because the root-only signal
#        matched the word "root" in an evidence line ("Certification Authorities container: root CN=...").
# B2-10: a stale-reference finding for a stopped web site ranked "the host is switched off" first (its signal matched the class name
#        "UnreachableReference" and "Probe outcome: Unreachable"), while the endpoint finding of the same address said "actively refused".
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:mk = { param([hashtable]$p) InModuleScope MspkiHealthCheck -Parameters @{ P = $p } { param($P) New-MspkiFinding @P } }
    $script:diag = { param($f) InModuleScope MspkiHealthCheck -Parameters @{ F = $f } { param($F) Get-MspkiFindingDiagnosis -Finding $F -Recompute } }
}

Describe 'F2-03: a CA certificate missing from the AIA container' {
    It 'ranks "removed" first for a subordinate CA, even when an evidence line names its root' {
        $f = & $script:mk @{ Category = 'ADContainer'; Role = 'EnterpriseSubordinate'; Target = 'Example-Sub-CA'; RelatedCA = 'Example-Sub-CA'; Status = 'Warning'; StatusCode = 'NOT_DISCOVERED'
            Confidence = 'Confirmed'; Sources = @('AD:AIA'); Scope = 'Local'; Message = 'The current CA certificate of Example-Sub-CA was not found in the AIA container.'
            Evidence = @('Current CA certificate: CN=Example-Sub-CA, DC=corp, DC=example, DC=test [0123]', 'AIA container: not found', 'NTAuthCertificates: published',
                'Certification Authorities container: root CN=Example-Root-CA, DC=corp, DC=example, DC=test [4567] published') }
        $d = & $script:diag $f
        $d.Topic | Should -Be 'AD_CA_CERT_NOT_PUBLISHED'
        @($d.Causes)[0].Id | Should -Be 'cleaned-up'
    }
    It 'keeps "never published" first for a root CA (an offline root is published by hand)' {
        $f = & $script:mk @{ Category = 'ADContainer'; Role = 'StandaloneRoot'; Target = 'Example-Root-CA2'; RelatedCA = 'Example-Root-CA2'; Status = 'Warning'; StatusCode = 'NOT_DISCOVERED'
            Confidence = 'Confirmed'; Sources = @('AD:AIA'); Scope = 'Local'; Message = 'The current CA certificate of Example-Root-CA2 was not found in the AIA container.'
            Evidence = @('Current CA certificate: CN=Example-Root-CA2 [89ab]', 'AIA container: not found') }
        @((& $script:diag $f).Causes)[0].Id | Should -Be 'publish-never-done'
    }
}

Describe 'B2-03: a CA certificate added to NTAuth minutes ago is not yet in this computer''s store' {
    It 'says when AD changed the object and ranks "published recently, not copied yet" first' {
        $now = [DateTime]::Parse('2026-12-01T12:00:00Z').ToUniversalTime()
        $f = InModuleScope MspkiHealthCheck -Parameters @{ N = $now } { param($N)
            Test-MspkiTrustStoreCoverage -Container 'NTAuthCertificates' -Store 'Cert:\LocalMachine\NTAuth' -Expected @([pscustomobject]@{ Thumbprint = 'AA'; Subject = 'CN=Example-Sub-CA2' }) `
                -Present @() -ContainerChanged '2026-12-01T11:40:00Z' -Now $N }
        $f.Status | Should -Be 'Warning'
        (@($f.Evidence) -join "`n") | Should -Match 'changed in AD 20 minutes ago'
        @((& $script:diag $f).Causes)[0].Id | Should -Be 'recent-publication'
    }
    It 'keeps "Group Policy has not applied" first when the object changed long before the last policy cycle' {
        $now = [DateTime]::Parse('2026-12-01T12:00:00Z').ToUniversalTime()
        $f = InModuleScope MspkiHealthCheck -Parameters @{ N = $now } { param($N)
            Test-MspkiTrustStoreCoverage -Container 'NTAuthCertificates' -Store 'Cert:\LocalMachine\NTAuth' -Expected @([pscustomobject]@{ Thumbprint = 'AA'; Subject = 'CN=Example-Sub-CA2' }) `
                -Present @() -ContainerChanged '2026-11-20T08:00:00Z' -Now $N }
        @((& $script:diag $f).Causes)[0].Id | Should -Be 'gpo-not-applied'
    }
}

Describe 'B2-10: a stale reference to an address whose web site is stopped' {
    It 'does not rank "the host is switched off" first from the words of its own classification' {
        $f = & $script:mk @{ Category = 'StaleRef'; Role = 'CDPEndpoint'; Target = 'pki.corp.example.test'; Endpoint = 'http://pki.corp.example.test/pki/Example-Sub-CA2.crl'; Status = 'Warning'; StatusCode = 'TCP_FAIL'
            Confidence = 'Referenced'; Sources = @('Probe results'); Scope = 'Local'; Message = 'http://pki.corp.example.test/pki/Example-Sub-CA2.crl does not answer (TCP; UnreachableReference); it is referenced by current configuration.'
            Evidence = @('Classification: UnreachableReference', 'Rule: current reference whose host does not answer', 'Probe outcome: Unreachable at TCP',
                'Probe result F0054: Fail/TCP_FAIL (DNS Pass, TCP Fail, TLS NotTested, HTTP NotTested, content NotTested) - pki.corp.example.test does not accept connections on TCP 80.') }
        $d = & $script:diag $f
        $d.Topic | Should -Be 'TCP_UNREACHABLE'
        @($d.Causes)[0].Id | Should -Not -Be 'host-down'
    }
    It 'carries the probe''s TCP answer into its evidence, so it ranks the same first cause as the address''s own finding' {
        $lead = [pscustomobject]@{ Url = 'http://pki.corp.example.test/pki/Example-Sub-CA2.crl'; Variants = @('http://pki.corp.example.test/pki/Example-Sub-CA2.crl') }
        $probe = & $script:mk @{ Category = 'CDP'; Role = 'CDPEndpoint'; Target = 'pki.corp.example.test'; Endpoint = 'http://pki.corp.example.test/pki/Example-Sub-CA2.crl'; Status = 'Fail'; StatusCode = 'TCP_FAIL'
            Confidence = 'Referenced'; Sources = @('CDP'); Scope = 'Local'; Message = 'pki.corp.example.test does not accept connections on TCP 80.'
            Evidence = @('DNS: 192.0.2.12', 'TCP: Fail No connection could be made because the target machine actively refused it 192.0.2.12:80') }
        $o = InModuleScope MspkiHealthCheck -Parameters @{ L = $lead; F = @($probe) } { param($L, $F) Get-MspkiLeadProbeOutcome -Lead $L -Findings $F }
        (@($o.Lines) -join "`n") | Should -Match 'actively refused'
    }
}
