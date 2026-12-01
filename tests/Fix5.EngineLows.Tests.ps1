# FIX-5 B3: the FIX-4 Low defects F4-01 to F4-04 (docs/SCENARIOS.md section 2.3). Each test failed on the old behaviour (lab shapes,
# generic names). Fixed, awaiting independent verification.
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:root = New-TestCertificate -Subject 'CN=Example Root CA, DC=example, DC=test' -DaysBefore 800 -DaysValid 3650 -CAVersion 0
    $script:diag = { param($f) InModuleScope MspkiHealthCheck -Parameters @{ F = $f } { param($F) Get-MspkiFindingDiagnosis -Finding $F -Recompute } }
}

Describe 'F4-01: a responder while the CA that would name it could not be read' {
    It 'is not "named by nobody": whether that CA names it is not known' {
        $f = InModuleScope MspkiHealthCheck {
            Test-MspkiOcspResponderUse -HostName 'root-ca01.corp.example.test' -OcspUrls @() -UnreadCas @('Example-Sub-CA') `
                -Http ([pscustomobject]@{ Url = 'http://root-ca01.corp.example.test/ocsp/'; HttpStatus = 500; ElapsedMs = 4 }) }
        $f.Status | Should -Be 'Information'
        $f.StatusCode | Should -Not -Be 'CONFIG_MISMATCH'
        $f.Message | Should -Not -Match 'no client will ever ask'
        $f.Message | Should -Match 'Example-Sub-CA'
        $f.Message | Should -Match 'not known'
        (& $script:diag $f).Topic | Should -Not -Be 'OCSP_UNUSED'
    }
    It 'with every CA read, a responder nobody names is still the Warning it was' {
        $f = InModuleScope MspkiHealthCheck {
            Test-MspkiOcspResponderUse -HostName 'root-ca01.corp.example.test' -OcspUrls @() -UnreadCas @() `
                -Http ([pscustomobject]@{ Url = 'http://root-ca01.corp.example.test/ocsp/'; HttpStatus = 500; ElapsedMs = 4 }) }
        $f.Status | Should -Be 'Warning'
        $f.Message | Should -Match 'no client will ever ask'
    }
}

Describe 'F4-02: one stopped responder pool is one problem' {
    It 'the plain-path 503 Warning is not added when a real OCSP request to that host already reported the 503' {
        $r = InModuleScope MspkiHealthCheck {
            $probe = New-MspkiFinding -Stage 'Probe' -Category 'OCSP' -Target 'root-ca01.corp.example.test' -Endpoint 'http://root-ca01.corp.example.test/ocsp' -Status 'Fail' -StatusCode 'SERVICE_FAILING' -Sources 't' `
                -Message 'The OCSP responder at http://root-ca01.corp.example.test/ocsp answers HTTP 503 (service unavailable) to a valid OCSP request for Example-Sub-CA.'
            $h = [pscustomobject]@{ Url = 'http://root-ca01.corp.example.test/ocsp/'; HttpStatus = 503; ElapsedMs = 4 }
            [pscustomobject]@{
                With    = Test-MspkiOcspResponderUse -HostName 'root-ca01.corp.example.test' -OcspUrls @('http://root-ca01.corp.example.test/ocsp') -Http $h -ProbeFindings @($probe)
                Without = Test-MspkiOcspResponderUse -HostName 'root-ca01.corp.example.test' -OcspUrls @('http://root-ca01.corp.example.test/ocsp') -Http $h -ProbeFindings @()
            }
        }
        $r.With | Should -BeNullOrEmpty
        $r.Without.Status | Should -Be 'Warning'
        $r.Without.Message | Should -Match 'answers HTTP 503'
    }
    It 'the stale-reference review of a current address that its own finding already reports is a note, not a second Warning' {
        $f = InModuleScope MspkiHealthCheck {
            $u = 'http://root-ca01.corp.example.test/ocsp'
            $lead = [pscustomobject]@{ Id = 'L1'; Kind = 'OCSP'; Url = $u; Host = 'root-ca01.corp.example.test'; Scope = 'Local'; Depth = 0; Variants = @($u); Sources = @('CA:Example-Sub-CA:CertAiaOcspUrls'); Origins = @('test'); RelatedCAs = @('Example-Sub-CA') }
            $probe = New-MspkiFinding -Stage 'Probe' -Category 'OCSP' -Target 'root-ca01.corp.example.test' -Endpoint $u -Status 'Fail' -StatusCode 'SERVICE_FAILING' -Sources 't' -Message 'answers HTTP 503' -Layers @{ DnsStatus = 'Pass'; TcpStatus = 'Pass'; HttpStatus = 'Fail' }
            $inv = [pscustomobject]@{ CACertificates = @(); EnterpriseCAs = @([pscustomobject]@{ Name = 'Example-Sub-CA' }) }
            $all = Test-MspkiStaleReference -Inventory $inv -Leads @($lead) -Findings @($probe)
            @($all | ForEach-Object { $_ } | Where-Object { $_.Category -eq 'StaleRef' -and $_.Endpoint -eq $u })
        }
        @($f).Count | Should -Be 1
        $f[0].Status | Should -Be 'Information'
        $f[0].Message | Should -Match 'see the finding for this address'
    }
}

Describe 'F4-03: a CRL served with a wrong label still counts as read for the retrieval order' {
    It 'a CONTENT_WRONG_TYPE Warning beside a read CRL leaves the URL usable' {
        $o = InModuleScope MspkiHealthCheck {
            $u = 'http://pki.corp.example.test/pki/Example-Sub-CA2.crl'
            $label = New-MspkiFinding -Stage 'Probe' -Category 'CDP' -Target 'pki.corp.example.test' -Endpoint $u -Status 'Warning' -StatusCode 'CONTENT_WRONG_TYPE' -Sources 't' -Message 'The CRL at this address is served with Content-Type text/plain; RFC 5280 asks for application/pkix-crl (RFC 2585). Windows clients still read it; other clients and devices may refuse it.'
            $read = New-MspkiFinding -Stage 'Probe' -Category 'CDP' -Target 'pki.corp.example.test' -Endpoint $u -Status 'Pass' -StatusCode 'OK' -Sources 't' -Message 'CRL read'
            $out = Get-MspkiRetrievalOutcome -Findings @($label, $read)
            $out[(Get-MspkiRetrievalUrlKey -Url $u)]
        }
        $o | Should -Be 'Usable'
    }
}

Describe 'F4-04: the CA back-dates a CRL''s this-update time' {
    BeforeAll {
        $script:pub = {
            param([double]$OwnHoursBefore)
            $own = New-TestCrl -Issuer $script:root -Number 12 -CAVersion 0 -HoursBefore $OwnHoursBefore
            $old = New-TestCrl -Issuer $script:root -Number 11 -CAVersion 0 -HoursBefore 100 -HoursValid 240
            InModuleScope MspkiHealthCheck -Parameters @{ O = $own; S = $old } {
                param($O, $S)
                $own = @([pscustomobject]@{ CAName = 'Example-Sub-CA2'; Config = 'sub-ca02.pki.example.test\Example-Sub-CA2'; Index = 0; Kind = 'Base'; Crl = (ConvertFrom-MspkiCrl -Bytes $O); PublishStatus = 0 })
                $recs = @([pscustomobject]@{ Url = 'http://pki.corp.example.test/pki/Example-Sub-CA2.crl'
                        Lead = [pscustomobject]@{ Kind = 'CDP'; Id = 'L1'; RelatedCAs = @('Example-Sub-CA2'); Sources = @('Cert:AA:CDP'); Scope = 'Local' }
                        Crl = (ConvertFrom-MspkiCrl -Bytes $S); ExpectedIssuer = @() })
                @((Test-MspkiCaCrlPublication -CaCrls $own -Records $recs -Certificates @()).Findings | Where-Object { [string]$_.Endpoint -like 'http*' })[0]
            }
        }
    }
    It 'a CRL whose this-update is 10 minutes ago is not called "created 10 minutes ago": the clock-skew allowance is named' {
        $f = & $script:pub (10 / 60)
        $f.StatusCode | Should -Be 'STALE_DATA'
        $f.Message | Should -Not -Match 'created its newer CRL only 10 minutes ago'
        $f.Message | Should -Match 'clock-skew allowance'
        $f.Message | Should -Match 'just now|about 0 minutes'
    }
    It 'the grace period counts from when the CRL was made, not from its back-dated this-update' {
        # this-update 65 minutes ago = made about 55 minutes ago: still inside the 60-minute grace period.
        $f = & $script:pub (65 / 60)
        $f.StatusCode | Should -Be 'STALE_DATA'
        $f.Message | Should -Match 'about 55 minutes ago'
    }
}
