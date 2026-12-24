# NIGHT-1 Part E: fixes for defects found in the lab tonight (docs/SCENARIOS.md 2.3). Each test failed on the old behaviour (red), then the
# code was changed (green). Fixed, awaiting independent verification.
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:diag = { param($f) InModuleScope MspkiHealthCheck -Parameters @{ F = $f } { param($F) Get-MspkiFindingDiagnosis -Finding $F } }
    $script:finding = { param([hashtable]$p) InModuleScope MspkiHealthCheck -Parameters @{ P = $p } { param($P) New-MspkiFinding @P } }
}

Describe 'N1-13: the CA template list keeps a name whose OID is empty' {
    It 'pairs every later name with its own OID when one entry has an empty OID line' {
        $raw = @{ Values = @{ CAType = 1; CAName = 'Example-Sub-CA'; Templates = "Example-Ghost`n`nWebServer`n1.3.6.1.4.1.311.21.8.1.1`nUser`n1.3.6.1.4.1.311.21.8.1.2`n" }; Errors = @{}; Fatal = $null; Count = 0 }
        $p = InModuleScope MspkiHealthCheck -Parameters @{ R = $raw } { param($R) ConvertFrom-MspkiCAPropertyResult -Raw $R }
        @($p.Templates).Count | Should -Be 3
        @($p.Templates | ForEach-Object { $_.Name }) | Should -Be @('Example-Ghost', 'WebServer', 'User')
        @($p.Templates)[0].Oid | Should -Be ''
        @($p.Templates)[1].Oid | Should -Be '1.3.6.1.4.1.311.21.8.1.1'
        @($p.Templates)[2].Oid | Should -Be '1.3.6.1.4.1.311.21.8.1.2'
    }
    It 'still reads the normal name/OID list and tolerates a name with no OID line at all' {
        $raw = @{ Values = @{ CAType = 1; CAName = 'Example-Sub-CA'; Templates = "WebServer`r`n1.3.6.1.4.1.311.21.8.1.1`r`nOldV1`r`nUser`r`n1.3.6.1.4.1.311.21.8.1.2" }; Errors = @{}; Fatal = $null; Count = 0 }
        $p = InModuleScope MspkiHealthCheck -Parameters @{ R = $raw } { param($R) ConvertFrom-MspkiCAPropertyResult -Raw $R }
        @($p.Templates | ForEach-Object { $_.Name }) | Should -Be @('WebServer', 'OldV1', 'User')
        @($p.Templates)[1].Oid | Should -Be ''
    }
}

Describe 'N1-19: a reverse DNS record naming another host gets a DNS topic' {
    It 'does not get the template-list topic' {
        $f = & $script:finding @{ Category = 'Identity'; Target = 'ndes01.pki.example.test'; Status = 'Warning'; StatusCode = 'CONFIG_MISMATCH'; Confidence = 'Confirmed'; Sources = @('DNS:PTR'); Scope = 'Local'; Message = 'Reverse DNS for 192.0.2.4 names another host (web01.corp.example.test), not ndes01.pki.example.test.'; Notes = 'Forward and reverse names differ: clients that check the reverse name see another host.' }
        $d = & $script:diag $f
        $d.Topic | Should -Be 'PTR_OTHER_HOST'
        @($d.Causes)[0].Cause | Should -Match 'PTR'
    }
}

Describe 'N1-15: NDES answering 503 points at the application pool first' {
    It 'ranks a stopped SCEP application pool first for HTTP 503' {
        $f = & $script:finding @{ Category = 'NDES'; Target = 'ndes01.pki.example.test'; Status = 'Fail'; StatusCode = 'SERVICE_FAILING'; Confidence = 'Inferred'; Sources = @('HTTP'); Scope = 'Local'; Message = 'NDES on ndes01.pki.example.test is failing: it answers every SCEP request with a server error (GetCACaps HTTP 503, GetCACert HTTP 503), so devices cannot enroll.' }
        $d = & $script:diag $f
        @($d.Causes)[0].Id | Should -Be 'pool-stopped'
    }
    It 'keeps RA key access first for HTTP 500' {
        $f = & $script:finding @{ Category = 'NDES'; Target = 'ndes01.pki.example.test'; Status = 'Fail'; StatusCode = 'SERVICE_FAILING'; Confidence = 'Inferred'; Sources = @('HTTP'); Scope = 'Local'; Message = 'NDES on ndes01.pki.example.test is failing: it answers every SCEP request with a server error (GetCACaps HTTP 500, GetCACert HTTP 500), so devices cannot enroll.' }
        $d = & $script:diag $f
        @($d.Causes)[0].Id | Should -Not -Be 'pool-stopped'
    }
}

Describe 'N1-09: a stopped root CA is not told that its own revocation check failed' {
    It 'adds the root fact to the evidence when the CA is a root' {
        $d = InModuleScope MspkiHealthCheck { Get-MspkiCaRpcFailureDiagnosis -HResult '0x800706BA' -ElapsedMs 40 -HostName 'root-ca01.pki.example.test' -CAName 'Example-Root-CA' -ServiceState ([pscustomobject]@{ Read = $true; Running = $false; State = 'Stopped' }) -IsRoot }
        $d.StatusCode | Should -Be 'SERVICE_STOPPED'
        ($d.Evidence -join "`n") | Should -Match 'is a root CA'
    }
    It 'ranks the start-up revocation cause last for a root CA, right after an ordinary stop otherwise (LAB-7)' {
        $base = @{ Category = 'CA'; Target = 'Example-Root-CA'; Status = 'Fail'; StatusCode = 'SERVICE_STOPPED'; Confidence = 'Confirmed'; Sources = @('Service:CertSvc'); Scope = 'Local'
            Message = 'Certificate Services on the CA host root-ca01.pki.example.test is not running (service state: Stopped), so the CA Example-Root-CA was not read. While the service is down the CA issues no certificates and publishes no new CRLs.' }
        $root = $base.Clone(); $root.Evidence = @('Certificate Services service state on root-ca01.pki.example.test: Stopped', 'This CA is a root CA: its certificate on the Enrollment Services object is self-signed, so it never checks the revocation of its own certificate.')
        $d = & $script:diag (& $script:finding $root)
        @($d.Causes)[0].Id | Should -Not -Be 'startup-revocation'
        @($d.Causes)[-1].Id | Should -Be 'startup-revocation'
        $sub = $base.Clone(); $sub.Evidence = @('Certificate Services service state on sub-ca01.pki.example.test: Stopped')
        @((& $script:diag (& $script:finding $sub)).Causes)[0].Id | Should -Be 'stopped-by-hand'
        @((& $script:diag (& $script:finding $sub)).Causes)[1].Id | Should -Be 'startup-revocation'
    }
}
Describe 'N1-16: a proven NDES host that stops answering is a warning' {
    BeforeEach {
        Mock -ModuleName MspkiHealthCheck Get-MspkiNdesTransport { [pscustomobject]@{ Dns = [pscustomobject]@{ Status = 'Pass'; Addresses = @('192.0.2.4'); Error = '' }; Chosen = $null; Attempts = @('http:80 TIMEOUT', 'https:443 TIMEOUT'); FailCode = 'TIMEOUT'; FailLayer = 'Tcp'; Tls = $null } }
    }
    It 'warns when a host named by the NDES certificates and accounts resolves but does not answer' {
        $r = InModuleScope MspkiHealthCheck {
            Reset-MspkiLeadRegistry; Reset-MspkiProbeCache
            $lead = Add-MspkiLead -Url 'http://ndes01.pki.example.test/certsrv/mscep/mscep.dll' -Kind NDES -Source 'test:ndes' -Origin 'test fixture'
            $info = [pscustomobject]@{ Origin = 'Probable'; Lines = @('RA certificate CN=ndes01-MSCEP-RA'); Sources = @('test:ndes'); RelatedCAs = @('Example-Sub-CA') }
            Test-MspkiNdesHost -Lead $lead -Info $info -TimeoutSeconds 1
        }
        $f = @($r.Findings)[0]
        $f.Status | Should -Be 'Warning'
        $f.Message | Should -Match 'SCEP enrollment is down'
    }
    It 'stays Information for a mere candidate (not named by certificates and accounts)' {
        $r = InModuleScope MspkiHealthCheck {
            Reset-MspkiLeadRegistry; Reset-MspkiProbeCache
            $lead = Add-MspkiLead -Url 'http://maybe01.pki.example.test/certsrv/mscep/mscep.dll' -Kind NDES -Source 'test:ndes' -Origin 'test fixture'
            $info = [pscustomobject]@{ Origin = 'Candidate'; Lines = @('x'); Sources = @('test:ndes'); RelatedCAs = @() }
            Test-MspkiNdesHost -Lead $lead -Info $info -TimeoutSeconds 1
        }
        @($r.Findings)[0].Status | Should -Be 'Information'
    }
}
Describe 'N1-11 and N1-18: knowledge rules' {
    It 'N1-11: a current CA certificate missing only from NTAuth gets the NTAuth topic' {
        $f = & $script:finding @{ Category = 'ADContainer'; Target = 'Example-Sub-CA'; Status = 'Warning'; StatusCode = 'NOT_DISCOVERED'; Confidence = 'Confirmed'; Sources = @('AD:NTAuthCertificates'); Scope = 'Local'; Message = 'The current CA certificate of Example-Sub-CA was not found in NTAuthCertificates.' }
        (& $script:diag $f).Topic | Should -Be 'NTAUTH_MISSING'
        $g = & $script:finding @{ Category = 'ADContainer'; Target = 'Example-Sub-CA'; Status = 'Warning'; StatusCode = 'NOT_DISCOVERED'; Confidence = 'Confirmed'; Sources = @('AD:AIA'); Scope = 'Local'; Message = 'The current CA certificate of Example-Sub-CA was not found in the AIA container and NTAuthCertificates.' }
        (& $script:diag $g).Topic | Should -Be 'AD_CA_CERT_NOT_PUBLISHED'
    }
    It 'N1-18: a CEP or CES address whose host does not resolve gets the DNS topic' {
        $f = & $script:finding @{ Category = 'CEP'; Target = 'cep-gone.corp.example.test'; Status = 'Fail'; StatusCode = 'DNS_FAIL'; Confidence = 'Referenced'; Sources = @('Policy:CEP:HKLM'); Scope = 'Local'; Message = 'Configured CEP endpoint: cep-gone.corp.example.test does not resolve in DNS (Unreachable).' }
        (& $script:diag $f).Topic | Should -Be 'DNS_NO_ANSWER'
    }
}