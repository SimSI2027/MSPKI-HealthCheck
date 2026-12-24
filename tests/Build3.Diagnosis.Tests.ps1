# BUILD-3 Part D (C3-08): a CES whose application pool is stopped answers HTTP 503; the first cause was "the TLS certificate is untrusted",
# because that cause's signal matched the word "TLS" in any evidence line ("TLS trust: trusted by this computer"). A signal must match a
# TLS failure, not the word.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:Diag = { param($F) InModuleScope MspkiHealthCheck -Parameters @{ F = $F } { param($F) Get-MspkiFindingDiagnosis -Finding $F -Recompute } }
    $script:Ev = @('Classification: Discovered', 'TLS trust: trusted by this computer', 'TLS name match: matches the host name', 'TLS server certificate: CN=enroll.corp.example.test (issuer CN=Example-Sub-CA2); protocol Tls13', 'HTTP hop: https://enroll.corp.example.test/x/service.svc/CES -> 503', 'Reachability (HTTP): the host answered with HTTP 503. A web server is there, but the service behind it is failing.')
}

Describe 'C3-15: a stopped sub CA whose issuer''s CRL is current (CRL findings name the CA since FIX-5 B4)' {
    # FIX-6 (AUDIT-6B A6B-41): a CRL that is current now says nothing about the failed start; it is linked as evidence and moves no cause.
    It 'links the current base CRL of the issuer as evidence; it neither backs nor pushes down a cause' {
        $issuerDn = 'CN=Example-Root-CA2'
        $stopped = New-MspkiFinding -Category 'CA' -Target 'Example-Sub-CA2' -Status 'Fail' -StatusCode 'SERVICE_STOPPED' -Confidence 'Confirmed' -Sources @('AD:EnrollmentServices', 'CA:GetCAProperty', 'CAHost:ServiceState') `
            -Message 'Certificate Services on the CA host sub-ca02.corp.example.test is not running (service state: Stopped), so the CA Example-Sub-CA2 was not read.' `
            -Evidence @('Certificate Services service state on the CA host sub-ca02.corp.example.test: Stopped (read from the host''s service manager in this run).', ('This CA''s certificate is issued by {0}: at start-up the CA checks the revocation of its own certificate against that CA''s CRL.' -f $issuerDn))
        $crl = New-MspkiFinding -Category 'CRL' -Target 'Example-Root-CA2' -Status 'Pass' -StatusCode 'OK' -Confidence 'Confirmed' -Sources @('LDAP') -Message 'base CRL of Example-Root-CA2 at ldap:///CN=Example-Root-CA2,CN=root-ca02,CN=CDP: 1% of its lifetime used, 4338 h left.'
        $d = InModuleScope MspkiHealthCheck -Parameters @{ Fs = @($stopped, $crl) } { param($Fs) $null = Add-MspkiFindingCorrelation -Findings $Fs; Get-MspkiFindingDiagnosis -Finding $Fs[0] -Recompute }
        ($stopped.Evidence -join ' ') | Should -Match 'Linked: the base CRL of the issuing CA'
        @($d.Causes)[0].Id | Should -Be 'stopped-by-hand'   # LAB-7: no sign of the start-up check in this run
        @($d.Causes | Where-Object { $_.Likelihood -eq 'Most likely' }).Count | Should -Be 0
    }
}

Describe 'C3-16: a CES in front of a CA that is not running says so' {
    It 'adds a Linked line to the CES service finding and to the CA finding' {
        $ca = New-MspkiFinding -Category 'CA' -Target 'Example-Sub-CA2' -Status 'Fail' -StatusCode 'SERVICE_STOPPED' -Confidence 'Confirmed' -Sources @('AD:EnrollmentServices', 'CA:GetCAProperty', 'CAHost:ServiceState') -Message 'Certificate Services on the CA host sub-ca02.corp.example.test is not running (service state: Stopped), so the CA Example-Sub-CA2 was not read.'
        $ces = New-MspkiFinding -Stage 'Analysis' -Category 'CES' -Target 'enroll.corp.example.test' -RelatedCA 'Example-Sub-CA2' -Status 'Pass' -StatusCode 'OK' -Confidence 'Inferred' -Sources @('AD:GC:servicePrincipalName') -Message 'The CES on enroll.corp.example.test (Kerberos) runs as svc-cepces ...'
        $n = InModuleScope MspkiHealthCheck -Parameters @{ Fs = @($ca, $ces) } { param($Fs) Add-MspkiFindingCorrelation -Findings $Fs }
        $n | Should -BeGreaterThan 1
        ($ces.Evidence -join ' ') | Should -Match 'Linked: the CA that this CES fronts, Example-Sub-CA2, .*not running'
        ($ca.Evidence -join ' ') | Should -Match 'Linked: .*enroll\.corp\.example\.test.*cannot issue'
    }
}

Describe 'FIX-6 (AUDIT-6B A6B-45): a stopped CA names the service addresses that serve it' {
    It 'links each probed CES, OCSP and NDES address of the stopped CA, and sums them up on the CA''s Fail; another CA''s addresses are left alone' {
        $ca = New-MspkiFinding -Category 'CA' -Target 'Example-Sub-CA2' -Status 'Fail' -StatusCode 'SERVICE_STOPPED' -Confidence 'Confirmed' -Sources @('AD:EnrollmentServices', 'CA:GetCAProperty', 'CAHost:ServiceState') -Message 'Certificate Services on the CA host sub-ca02.corp.example.test is not running (service state: Stopped), so the CA Example-Sub-CA2 was not read.'
        $ces = New-MspkiFinding -Stage 'Probe' -Category 'CES' -Target 'enroll.corp.example.test' -Endpoint 'https://enroll.corp.example.test/Example-Sub-CA2_CES_Kerberos/service.svc/CES' -RelatedCA 'Example-Sub-CA2' -Status 'Information' -StatusCode 'HTTP_401_403' -Confidence 'Confirmed' -Sources @('AD:EnrollmentServices') -Message 'Discovered CES endpoint asks for sign-in (HTTP 401), the expected answer.'
        $ocsp = New-MspkiFinding -Stage 'Probe' -Category 'OCSP' -Target 'ocsp.corp.example.test' -Endpoint 'http://ocsp.corp.example.test/ocsp' -RelatedCA 'Example-Sub-CA2' -Status 'Pass' -StatusCode 'OK' -Confidence 'Confirmed' -Sources @('CA:AIA') -Message 'The OCSP responder answers correctly.'
        $other = New-MspkiFinding -Stage 'Probe' -Category 'CES' -Target 'enroll1.corp.example.test' -Endpoint 'https://enroll1.corp.example.test/Example-Sub-CA_CES_Kerberos/service.svc/CES' -RelatedCA 'Example-Sub-CA' -Status 'Information' -StatusCode 'HTTP_401_403' -Confidence 'Confirmed' -Sources @('AD:EnrollmentServices') -Message 'Discovered CES endpoint asks for sign-in (HTTP 401), the expected answer.'
        $null = InModuleScope MspkiHealthCheck -Parameters @{ Fs = @($ca, $ces, $ocsp, $other) } { param($Fs) Add-MspkiFindingCorrelation -Findings $Fs }
        ($ces.Evidence -join ' ') | Should -Match 'Linked: the CA this address serves, Example-Sub-CA2, .*not running.*requests through it for this CA fail'
        ($ocsp.Evidence -join ' ') | Should -Match 'Linked: .*Example-Sub-CA2.*not running.*publishes no new CRL'
        ($other.Evidence -join ' ') | Should -Not -Match 'Linked'
        ($ca.Evidence -join ' ') | Should -Match 'Linked: service addresses that serve this CA in this run: .*enrollment web service \(CES\) https://enroll\.corp\.example\.test/.*OCSP responder http://ocsp\.corp\.example\.test/ocsp'
    }
}

Describe 'C3-11: a local enrolment that failed at an enrollment web service' {
    It 'ranks the enrollment web service first, not RPC to the CA' {
        $f = New-MspkiFinding -Category 'LocalEvidence' -Target 'Microsoft-Windows-CertificateServicesClient-CertEnroll event 13' -Status 'Warning' -StatusCode 'ENROLLMENT_FAIL' -Sources 'Local:EventLog' -Confidence 'Confirmed' `
            -Message 'Certificate enrollment on this computer reported a problem 1 time(s): Certificate enrollment for user failed: The certificate request could not be submitted to the certification authority. A message containing a fault was received from the remote endpoint. 0x803d0013 (-2143485933 WS_E_ENDPOINT_FAULT_RECEIVED)'
        @((& $script:Diag $f).Causes)[0].Id | Should -Be 'enrollment-web-service'
    }
    It 'FIX-6 (AUDIT-6B A6B-44): an event that carries 0x80094012 (the template denies the requester) ranks the template permission first' {
        $f = New-MspkiFinding -Category 'LocalEvidence' -Target 'x' -Status 'Warning' -StatusCode 'ENROLLMENT_FAIL' -Sources 'Local:EventLog' -Confidence 'Confirmed' -Message 'Certificate enrollment for Local system failed to enroll for a Example-Web certificate with request ID N/A from sub-ca02.corp.example.test\Example-Sub-CA2 (The permissions on the certificate template do not allow the current user to enroll for this type of certificate. 0x80094012 (-2146877422 CERTSRV_E_TEMPLATE_DENIED)).'
        @((& $script:Diag $f).Causes)[0].Id | Should -Be 'template-permission'
    }
    It 'an RPC failure still ranks RPC first' {
        $f = New-MspkiFinding -Category 'LocalEvidence' -Target 'x' -Status 'Warning' -StatusCode 'ENROLLMENT_FAIL' -Sources 'Local:EventLog' -Confidence 'Confirmed' -Message 'Certificate enrollment failed: The RPC server is unavailable. 0x800706ba'
        @((& $script:Diag $f).Causes)[0].Id | Should -Be 'ca-unreachable-or-denied'
    }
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
