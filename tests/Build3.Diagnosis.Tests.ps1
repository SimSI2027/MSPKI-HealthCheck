# BUILD-3 Part D (C3-08): a CES whose application pool is stopped answers HTTP 503; the first cause was "the TLS certificate is untrusted",
# because that cause's signal matched the word "TLS" in any evidence line ("TLS trust: trusted by this computer"). A signal must match a
# TLS failure, not the word.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:Diag = { param($F) InModuleScope MspkiHealthCheck -Parameters @{ F = $F } { param($F) Get-MspkiFindingDiagnosis -Finding $F -Recompute } }
    $script:Ev = @('Classification: Discovered', 'TLS trust: trusted by this computer', 'TLS name match: matches the host name', 'TLS server certificate: CN=enroll.corp.example.test (issuer CN=Example-Sub-CA2); protocol Tls13', 'HTTP hop: https://enroll.corp.example.test/x/service.svc/CES -> 503', 'Reachability (HTTP): the host answered with HTTP 503. A web server is there, but the service behind it is failing.')
}

Describe 'C3-08: a 503 from an enrollment web service with a working TLS layer' {
    It 'ranks the stopped application pool first, not the TLS certificate' {
        $f = New-MspkiFinding -Category 'CES' -Target 'enroll.corp.example.test' -Status 'Fail' -StatusCode 'HTTP_500' -Sources 'AD:EnrollmentServices:msPKI-Enrollment-Servers' -Confidence 'Referenced' `
            -Message 'Discovered CES (Kerberos, for Example-Sub-CA2) endpoint enroll.corp.example.test is reachable but failing: HTTP 503 (Failing).' -Evidence $script:Ev -Layers @{ TlsStatus = 'Pass'; HttpStatus = 'Fail'; TcpStatus = 'Pass'; DnsStatus = 'Pass' }
        $d = & $script:Diag $f
        $d.Topic | Should -Be 'CES_CEP_ENDPOINT_FAIL'
        @($d.Causes)[0].Id | Should -Be 'app-pool-stopped'
    }
    It 'a TLS failure still ranks the TLS certificate first' {
        $f = New-MspkiFinding -Category 'CES' -Target 'enroll.corp.example.test' -Status 'Warning' -StatusCode 'TLS_NAME_MISMATCH' -Sources 'x' -Confidence 'Referenced' `
            -Message 'Discovered CES endpoint enroll.corp.example.test accepts connections, but TLS to it failed (TLS_NAME_MISMATCH).' -Layers @{ TlsStatus = 'Fail' }
        @((& $script:Diag $f).Causes)[0].Id | Should -Be 'tls-binding'
    }
}
