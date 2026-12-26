# BUILD-2 D3 (F2-01, owner decision D15): one anonymous OCSP request (RFC 6960 GET form, no nonce, no signature, no credentials) to a
# responder address from CA configuration or a verified certificate, with a timeout and a 64 KB cap. It tells "answers correctly" from
# "returns an error". Fake responder on the loopback server only. Red on the old behaviour (TCP reachability only), then green.
# Fixed, awaiting independent verification.
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:root = New-TestCertificate -Subject 'CN=Example-Root-CA2'
    $script:sub = New-TestCertificate -Subject 'CN=Example-Sub-CA2' -Signer $script:root.Full
    $script:routes = [hashtable]::Synchronized(@{})
    $script:server = Start-TestHttpServer -Routes $script:routes
    $script:req = InModuleScope MspkiHealthCheck -Parameters @{ I = $script:sub.Public } { param($I) New-MspkiOcspRequest -IssuerCertificate $I -SerialHex '01' }
    # A BasicOCSPResponse for the request above, signed with the CA's in-memory test key unless a test says otherwise (FIX-6, A6B-28: the
    # product checks the signer as a client does). The next update is a week from today.
    $script:mkResp = { param([string]$Produced, $Signer = $script:sub.Full, [object[]]$Include = @(), [switch]$Unsigned, [string]$Next = ((Get-Date).ToUniversalTime().AddDays(7).ToString('yyyyMMddHHmmss') + 'Z'), [string]$OidDer = '')
        $rd = InModuleScope MspkiHealthCheck -Parameters @{ Q = $script:req; P = $Produced; N = $Next } { param($Q, $P, $N)
            $t = { param([int]$tag, [byte[]]$c) New-MspkiDerTlv -Tag $tag -Content $c }
            $time = { param([string]$s) New-MspkiDerTlv -Tag 0x18 -Content ([Text.Encoding]::ASCII.GetBytes($s)) }
            $hex = { param([string]$h) [byte[]]@(for ($i = 0; $i -lt $h.Length; $i += 2) { [Convert]::ToByte($h.Substring($i, 2), 16) }) }
            $alg = [byte[]](0x30, 0x09, 0x06, 0x05, 0x2B, 0x0E, 0x03, 0x02, 0x1A, 0x05, 0x00)
            $certId = & $t 0x30 (Join-MspkiBytes @($alg, (& $t 0x04 (& $hex $Q.NameHashHex)), (& $t 0x04 (& $hex $Q.KeyHashHex)), (& $t 0x02 ([byte[]](0x01)))))
            $single = & $t 0x30 (Join-MspkiBytes @($certId, ([byte[]](0x80, 0x00)), (& $time '20261130120000Z'), (& $t 0xA0 (& $time $N))))
            , (& $t 0x30 (Join-MspkiBytes @((& $t 0xA1 ([byte[]](0x30, 0x00))), (& $time $P), (& $t 0x30 $single))))
        }
        $basic = New-TestOcspBasicResponse -ResponseData ([byte[]]$rd) -Signer $Signer -Include $Include -Unsigned:$Unsigned -SignatureOidDer $OidDer
        $oid = [byte[]](0x06, 0x09, 0x2B, 0x06, 0x01, 0x05, 0x05, 0x07, 0x30, 0x01, 0x01)
        , (New-TestDer -Tag 0x30 -Content (Join-TestBytes @(([byte[]](0x0A, 0x01, 0x00)), (New-TestDer -Tag 0xA0 -Content (New-TestDer -Tag 0x30 -Content (Join-TestBytes @($oid, (New-TestDer -Tag 0x04 -Content $basic))))))))
    }
    $script:goodResponse = & $script:mkResp '20261130121500Z'
    $script:path = InModuleScope MspkiHealthCheck -Parameters @{ Q = $script:req } { param($Q) ([Uri](Get-MspkiOcspGetUrl -ResponderUrl 'http://x/ocsp' -RequestBytes $Q.Bytes)).PathAndQuery }
    $script:check = {
        param([string]$Trust = 'Authoritative', [bool]$WithIssuer = $true)
        InModuleScope MspkiHealthCheck -Parameters @{ U = ($script:server.Base + '/ocsp'); T = $Trust; K = $(if ($WithIssuer) { @{ ($script:sub.Public.Thumbprint) = $script:sub.Public } } else { @{} }) } {
            param($U, $T, $K)
            [void](Initialize-MspkiRun); Reset-MspkiLeadRegistry; Reset-MspkiProbeCache; Set-MspkiWebProbeOption; $script:MspkiOcspIssuerSet = [pscustomobject]@{ Eligible = @(@($K.Values) | ForEach-Object { [pscustomobject]@{ Certificate = $_; Names = @($_.GetNameInfo([System.Security.Cryptography.X509Certificates.X509NameType]::SimpleName, $false).ToLowerInvariant()); Basis = 'test: the CA''s current certificate, chain trusted (FIX-15 D59; selection tested in Fix15.CaIdentity)' } }); Reasons = @{} }; $script:MspkiOcspTestSerial = '01'
            $lead = Add-MspkiLead -Url $U -Kind OCSP -Source 'CA:Example-Sub-CA2:CertAiaOcspUrls' -Origin 'test' -RelatedCA 'Example-Sub-CA2' -Trust $T
            @((Test-MspkiLeadEndpoint -Lead $lead -Url $lead.Url -KnownCertificate $K).Findings)[0]
        }
    }
    $script:diag = { param($f) InModuleScope MspkiHealthCheck -Parameters @{ F = $f } { param($F) Get-MspkiFindingDiagnosis -Finding $F -Recompute } }
}
AfterAll { Stop-TestHttpServer -Server $script:server }

Describe 'F2-01: the OCSP request' {
    It 'is a DER OCSPRequest whose CertID holds SHA-1 of the issuer name and key and the serial number, with no nonce' {
        $sha1 = [Security.Cryptography.SHA1]::Create()
        $script:req.NameHashHex | Should -Be (([BitConverter]::ToString($sha1.ComputeHash($script:sub.Public.SubjectName.RawData))) -replace '-', '')
        $script:req.KeyHashHex | Should -Be (([BitConverter]::ToString($sha1.ComputeHash($script:sub.Public.PublicKey.EncodedKeyValue.RawData))) -replace '-', '')
        $b = $script:req.Bytes
        $b[0] | Should -Be 0x30
        $hex = ([BitConverter]::ToString($b)) -replace '-', ''
        $hex | Should -Match '300906052B0E03021A0500'
        $hex | Should -Match '020101$'
        $hex | Should -Not -Match '2B0601050507300102'   # id-pkix-ocsp-nonce
    }
    It 'encodes a serial number whose first byte has the high bit set as a positive INTEGER' {
        $q = InModuleScope MspkiHealthCheck -Parameters @{ I = $script:sub.Public } { param($I) New-MspkiOcspRequest -IssuerCertificate $I -SerialHex '80AB' }
        (([BitConverter]::ToString($q.Bytes)) -replace '-', '') | Should -Match '02030080AB$'
    }
    It 'uses the GET form: the responder URL, a slash and the URL-encoded Base64 of the request' {
        $u = InModuleScope MspkiHealthCheck -Parameters @{ Q = $script:req } { param($Q) Get-MspkiOcspGetUrl -ResponderUrl 'http://ocsp01.pki.example.test/ocsp/' -RequestBytes $Q.Bytes }
        $u | Should -BeExactly ('http://ocsp01.pki.example.test/ocsp/' + [Uri]::EscapeDataString([Convert]::ToBase64String($script:req.Bytes)))
    }
    It 'reads a successful basic response and an error status' {
        $r = InModuleScope MspkiHealthCheck -Parameters @{ B = $script:goodResponse } { param($B) ConvertFrom-MspkiOcspResponse -Bytes $B }
        $r.ResponseStatus | Should -Be 0
        @($r.Responses)[0].CertStatus | Should -Be 'good'
        @($r.Responses)[0].SerialHex | Should -Be '01'
        $e = InModuleScope MspkiHealthCheck { ConvertFrom-MspkiOcspResponse -Bytes ([byte[]](0x30, 0x03, 0x0A, 0x01, 0x06)) }
        $e.StatusName | Should -Be 'unauthorized'
    }
}

Describe 'F2-01: the responder check' {
    AfterEach { $script:routes.Clear() }
    It 'reports a responder that answers correctly as Pass, Confirmed, after one anonymous GET without credentials' {
        $script:routes[$script:path] = @{ Status = 200; Body = $script:goodResponse; Headers = @{ 'Content-Type' = 'application/ocsp-response' } }
        $before = $script:server.Log.Count
        $f = & $script:check
        $f.Status | Should -Be 'Pass'
        $f.Confidence | Should -Be 'Confirmed'
        $f.Message | Should -Match 'answers a valid OCSP request for Example-Sub-CA2 correctly'
        $sent = @($script:server.Log | Select-Object -Skip $before)
        $sent.Count | Should -Be 1
        $sent[0].Method | Should -Be 'GET'
        ($sent[0].Headers | Out-String) | Should -Not -Match 'Authorization'
    }
    It 'says when the answer came from the responder''s response cache (produced long before it was received), with its own topic' {
        $script:routes[$script:path] = @{ Status = 200; Body = $script:goodResponse; Headers = @{ 'Content-Type' = 'application/ocsp-response' } }
        $all = InModuleScope MspkiHealthCheck -Parameters @{ U = ($script:server.Base + '/ocsp'); K = @{ ($script:sub.Public.Thumbprint) = $script:sub.Public } } { param($U, $K)
            [void](Initialize-MspkiRun); Reset-MspkiLeadRegistry; Reset-MspkiProbeCache; Set-MspkiWebProbeOption; $script:MspkiOcspIssuerSet = [pscustomobject]@{ Eligible = @(@($K.Values) | ForEach-Object { [pscustomobject]@{ Certificate = $_; Names = @($_.GetNameInfo([System.Security.Cryptography.X509Certificates.X509NameType]::SimpleName, $false).ToLowerInvariant()); Basis = 'test: the CA''s current certificate, chain trusted (FIX-15 D59; selection tested in Fix15.CaIdentity)' } }); Reasons = @{} }; $script:MspkiOcspTestSerial = '01'
            $lead = Add-MspkiLead -Url $U -Kind OCSP -Source 'CA:Example-Sub-CA2:CertAiaOcspUrls' -Origin 'test' -RelatedCA 'Example-Sub-CA2' -Trust 'Authoritative'
            @((Test-MspkiLeadEndpoint -Lead $lead -Url $lead.Url -KnownCertificate $K).Findings) }
        $c = @($all | Where-Object { $_.StatusCode -eq 'STALE_DATA' })
        $c.Count | Should -Be 1
        $c[0].Status | Should -Be 'Information'
        $c[0].Message | Should -Match 'answered from its response cache'
        (& $script:diag $c[0]).Topic | Should -Be 'OCSP_CACHED_ANSWER'
    }
    It 'adds no cache note for an answer produced just now' {
        $fresh = & $script:mkResp ((Get-Date).ToUniversalTime().ToString('yyyyMMddHHmmss') + 'Z')
        $script:routes[$script:path] = @{ Status = 200; Body = $fresh; Headers = @{ 'Content-Type' = 'application/ocsp-response' } }
        $all = InModuleScope MspkiHealthCheck -Parameters @{ U = ($script:server.Base + '/ocsp'); K = @{ ($script:sub.Public.Thumbprint) = $script:sub.Public } } { param($U, $K)
            [void](Initialize-MspkiRun); Reset-MspkiLeadRegistry; Reset-MspkiProbeCache; Set-MspkiWebProbeOption; $script:MspkiOcspIssuerSet = [pscustomobject]@{ Eligible = @(@($K.Values) | ForEach-Object { [pscustomobject]@{ Certificate = $_; Names = @($_.GetNameInfo([System.Security.Cryptography.X509Certificates.X509NameType]::SimpleName, $false).ToLowerInvariant()); Basis = 'test: the CA''s current certificate, chain trusted (FIX-15 D59; selection tested in Fix15.CaIdentity)' } }); Reasons = @{} }; $script:MspkiOcspTestSerial = '01'
            $lead = Add-MspkiLead -Url $U -Kind OCSP -Source 'CA:Example-Sub-CA2:CertAiaOcspUrls' -Origin 'test' -RelatedCA 'Example-Sub-CA2' -Trust 'Authoritative'
            @((Test-MspkiLeadEndpoint -Lead $lead -Url $lead.Url -KnownCertificate $K).Findings) }
        @($all | Where-Object { $_.StatusCode -eq 'STALE_DATA' }).Count | Should -Be 0
        @($all | Where-Object { $_.Status -eq 'Pass' }).Count | Should -Be 1
    }
    It 'asks about a serial number unique to the run, so a cached answer for the fixed test number cannot hide a stopped responder' {
        # Only the fixed number 01 has an answer (as a response cache would); the run's own request must not get it.
        $script:routes[$script:path] = @{ Status = 200; Body = $script:goodResponse; Headers = @{ 'Content-Type' = 'application/ocsp-response' } }
        $before = $script:server.Log.Count
        $f = InModuleScope MspkiHealthCheck -Parameters @{ U = ($script:server.Base + '/ocsp'); K = @{ ($script:sub.Public.Thumbprint) = $script:sub.Public } } { param($U, $K)
            [void](Initialize-MspkiRun); Reset-MspkiLeadRegistry; Reset-MspkiProbeCache; Set-MspkiWebProbeOption; $script:MspkiOcspIssuerSet = [pscustomobject]@{ Eligible = @(@($K.Values) | ForEach-Object { [pscustomobject]@{ Certificate = $_; Names = @($_.GetNameInfo([System.Security.Cryptography.X509Certificates.X509NameType]::SimpleName, $false).ToLowerInvariant()); Basis = 'test: the CA''s current certificate, chain trusted (FIX-15 D59; selection tested in Fix15.CaIdentity)' } }); Reasons = @{} }; $script:MspkiOcspTestSerial = ''
            $lead = Add-MspkiLead -Url $U -Kind OCSP -Source 'CA:Example-Sub-CA2:CertAiaOcspUrls' -Origin 'test' -RelatedCA 'Example-Sub-CA2' -Trust 'Authoritative'
            @((Test-MspkiLeadEndpoint -Lead $lead -Url $lead.Url -KnownCertificate $K).Findings)[0] }
        $f.Status | Should -Be 'Fail'
        ($f.Evidence -join "`n") | Should -Match 'test serial number 7E\d{14} \(unique to this run'
        @($script:server.Log | Select-Object -Skip $before | Where-Object { $_.Path -eq $script:path }).Count | Should -Be 0
    }
    It 'reports an empty HTTP 200 answer (seen live with the responder service stopped) as Fail with "service stopped" first' {
        $script:routes[$script:path] = @{ Status = 200; Body = [byte[]]@(); Headers = @{ 'Content-Type' = 'application/ocsp-response' } }
        $f = & $script:check
        $f.Status | Should -Be 'Fail'
        $f.Message | Should -Match 'empty answer'
        $d = & $script:diag $f
        $d.Topic | Should -Be 'OCSP_ERROR_STATUS'
        @($d.Causes)[0].Id | Should -Be 'service-stopped'
    }
    It 'reports an "unauthorized" answer as Fail with "no revocation configuration for this CA" first' {
        $script:routes[$script:path] = @{ Status = 200; Body = [byte[]](0x30, 0x03, 0x0A, 0x01, 0x06); Headers = @{ 'Content-Type' = 'application/ocsp-response' } }
        $f = & $script:check
        $f.Status | Should -Be 'Fail'
        $f.Message | Should -Match 'unauthorized'
        $d = & $script:diag $f
        $d.Topic | Should -Be 'OCSP_ERROR_STATUS'
        @($d.Causes)[0].Id | Should -Be 'no-revocation-config'
    }
    It 'reports HTTP 500 as Fail; "service stopped" is first only when the run read the service as stopped (AUDIT-6B A6B-21)' {
        $script:routes[$script:path] = @{ Status = 500; Body = [Text.Encoding]::ASCII.GetBytes('error'); Headers = @{} }
        $f = & $script:check
        $f.Status | Should -Be 'Fail'
        $f.Message | Should -Match 'returns an error to a valid OCSP request'
        # An HTTP status is not evidence of a service state: no cause is "most likely" on it alone.
        $c = @((& $script:diag $f).Causes)
        @($c | Where-Object { $_.Supported }).Count | Should -Be 0
        $c[0].Likelihood | Should -Not -Be 'Most likely'
        # The service state read on the host in this run decides.
        $f.Evidence = [string[]](@($f.Evidence) + 'Online Responder service (OCSPSvc) on ocsp.corp.example.test: Stopped (read from the host''s service manager in this run).')
        $c = @((& $script:diag $f).Causes)
        $c[0].Id | Should -Be 'service-stopped'
        $c[0].Likelihood | Should -Be 'Most likely'
        $f.Evidence = [string[]](@($f.Evidence | Where-Object { $_ -notmatch 'OCSPSvc' }) + 'Online Responder service (OCSPSvc) on ocsp.corp.example.test: Running (read from the host''s service manager in this run).')
        $c = @((& $script:diag $f).Causes)
        $c[0].Id | Should -Not -Be 'service-stopped'
    }
    It 'reports HTTP 503 with the "service unavailable" topic' {
        $script:routes[$script:path] = @{ Status = 503; Body = [Text.Encoding]::ASCII.GetBytes('unavailable'); Headers = @{} }
        (& $script:diag (& $script:check)).Topic | Should -Be 'OCSP_UNAVAILABLE'
    }
    It 'does not read an answer larger than 64 KB' {
        $big = New-Object byte[] 70000; $big[0] = 0x30
        $script:routes[$script:path] = @{ Status = 200; Body = $big; Headers = @{ 'Content-Type' = 'application/ocsp-response' } }
        $f = & $script:check
        $f.Status | Should -Be 'Fail'
        $f.StatusCode | Should -Be 'SIZE_LIMIT'
    }
    It 'sends nothing to an address that is not from CA configuration or a verified certificate' {
        $before = $script:server.Log.Count
        $f = & $script:check 'Unverified'
        $f.Status | Should -Be 'Information'
        $f.Message | Should -Match 'No OCSP request was sent'
        @($script:server.Log | Select-Object -Skip $before | Where-Object { $_.Path -like '/ocsp/*' }).Count | Should -Be 0
    }
    It 'sends nothing when no trusted certificate of the CA is known, and says why' {
        $f = & $script:check 'Authoritative' $false
        $f.Status | Should -Be 'Information'
        $f.Message | Should -Match 'could not name its issuer'
    }
}

Describe 'FIX-6 (AUDIT-6B A6B-28): the answer is checked as a client checks it' {
    BeforeAll {
        $script:ocspGood = New-TestCertificate -Subject 'CN=Example-OCSP-Signer' -Signer $script:sub.Full -Eku @('1.3.6.1.5.5.7.3.9')
        $script:ocspOld = New-TestCertificate -Subject 'CN=Example-OCSP-Signer' -Signer $script:sub.Full -Eku @('1.3.6.1.5.5.7.3.9') -DaysBefore 40 -DaysValid -10
        $script:ocspNoEku = New-TestCertificate -Subject 'CN=Example-OCSP-Signer' -Signer $script:sub.Full -Eku @('1.3.6.1.5.5.7.3.1')
        $script:ocspForeign = New-TestCertificate -Subject 'CN=Example-OCSP-Signer' -Signer $script:root.Full -Eku @('1.3.6.1.5.5.7.3.9')
        $script:serve = { param([byte[]]$Body) $script:routes[$script:path] = @{ Status = 200; Body = $Body; Headers = @{ 'Content-Type' = 'application/ocsp-response' } } }
        $script:now = (Get-Date).ToUniversalTime().ToString('yyyyMMddHHmmss') + 'Z'
    }
    AfterEach { $script:routes.Clear() }
    It 'signed by the CA itself: Pass, "correctly", and says who signed it' {
        & $script:serve (& $script:mkResp $script:now)
        $f = & $script:check
        $f.Status | Should -Be 'Pass'
        $f.Message | Should -Match 'correctly: a successful response signed by the CA itself'
    }
    It 'signed by a delegated OCSP signing certificate of the CA that it carries: Pass, naming the certificate' {
        & $script:serve (& $script:mkResp $script:now -Signer $script:ocspGood.Full -Include @($script:ocspGood.Public))
        $f = & $script:check
        $f.Status | Should -Be 'Pass'
        $f.Message | Should -Match 'signed by its OCSP signing certificate CN=Example-OCSP-Signer'
    }
    It 'an expired signing certificate: Fail, OBJECT_EXPIRED, its own topic with "signing certificate expired" first' {
        & $script:serve (& $script:mkResp $script:now -Signer $script:ocspOld.Full -Include @($script:ocspOld.Public))
        $f = & $script:check
        $f.Status | Should -Be 'Fail'
        $f.StatusCode | Should -Be 'OBJECT_EXPIRED'
        $f.Message | Should -Match 'clients reject the answer: its signing certificate .* expired on'
        $d = & $script:diag $f
        $d.Topic | Should -Be 'OCSP_ANSWER_REJECTED'
        @($d.Causes)[0].Id | Should -Be 'signing-cert-expired'
    }
    It 'a signing certificate without the OCSP Signing purpose, or not issued by the CA: Fail, SIGNATURE_INVALID' {
        & $script:serve (& $script:mkResp $script:now -Signer $script:ocspNoEku.Full -Include @($script:ocspNoEku.Public))
        $f = & $script:check
        $f.Status | Should -Be 'Fail'; $f.StatusCode | Should -Be 'SIGNATURE_INVALID'
        $f.Message | Should -Match 'does not hold the OCSP Signing purpose'
        @((& $script:diag $f).Causes)[0].Id | Should -Be 'wrong-signing-cert'
        & $script:serve (& $script:mkResp $script:now -Signer $script:ocspForeign.Full -Include @($script:ocspForeign.Public))
        $f = & $script:check
        $f.Status | Should -Be 'Fail'
        $f.Message | Should -Match 'was not issued by CN=Example-Sub-CA2'
    }
    It 'revocation data past its next update: Fail, STALE_DATA, "CRL not refreshed" first' {
        & $script:serve (& $script:mkResp $script:now -Next '20261101120000Z')
        $f = & $script:check
        $f.Status | Should -Be 'Fail'; $f.StatusCode | Should -Be 'STALE_DATA'
        $f.Message | Should -Match 'revocation data for Example-Sub-CA2 expired on 2026-11-01'
        $d = & $script:diag $f
        $d.Topic | Should -Be 'OCSP_ANSWER_REJECTED'
        @($d.Causes)[0].Id | Should -Be 'crl-not-refreshed'
    }
    It 'a signature no known key verifies: Warning, the signer could not be identified' {
        & $script:serve (& $script:mkResp $script:now -Signer $script:ocspGood.Full)
        $f = & $script:check
        $f.Status | Should -Be 'Warning'; $f.StatusCode | Should -Be 'SIGNATURE_INVALID'
        $f.Message | Should -Match 'signer could not be identified'
        @((& $script:diag $f).Causes)[0].Id | Should -Be 'signer-not-sent'
    }
    It 'an algorithm this computer cannot check: information that says so, never a Pass and never "correctly"' {
        & $script:serve (& $script:mkResp $script:now -OidDer '300B0609608648016503040302')
        $f = & $script:check
        $f.Status | Should -Be 'Information'; $f.Confidence | Should -Be 'Referenced'
        $f.Message | Should -Not -Match 'correctly'
        $f.Message | Should -Match 'signature could not be checked'
    }
}

Describe 'FIX-6 (AUDIT-6B A6B-46, ruling G4): every CA behind one responder address is asked about' {
    BeforeAll {
        $script:sub3 = New-TestCertificate -Subject 'CN=Example-Sub-CA3' -Signer $script:root.Full
        $script:req3 = InModuleScope MspkiHealthCheck -Parameters @{ I = $script:sub3.Public } { param($I) New-MspkiOcspRequest -IssuerCertificate $I -SerialHex '01' }
        $script:path3 = InModuleScope MspkiHealthCheck -Parameters @{ Q = $script:req3 } { param($Q) ([Uri](Get-MspkiOcspGetUrl -ResponderUrl 'http://x/ocsp' -RequestBytes $Q.Bytes)).PathAndQuery }
        $script:two = {
            InModuleScope MspkiHealthCheck -Parameters @{ U = ($script:server.Base + '/ocsp'); K = @{ ($script:sub.Public.Thumbprint) = $script:sub.Public; ($script:sub3.Public.Thumbprint) = $script:sub3.Public } } { param($U, $K)
                [void](Initialize-MspkiRun); Reset-MspkiLeadRegistry; Reset-MspkiProbeCache; Set-MspkiWebProbeOption; $script:MspkiOcspIssuerSet = [pscustomobject]@{ Eligible = @(@($K.Values) | ForEach-Object { [pscustomobject]@{ Certificate = $_; Names = @($_.GetNameInfo([System.Security.Cryptography.X509Certificates.X509NameType]::SimpleName, $false).ToLowerInvariant()); Basis = 'test: the CA''s current certificate, chain trusted (FIX-15 D59; selection tested in Fix15.CaIdentity)' } }); Reasons = @{} }; $script:MspkiOcspTestSerial = '01'
                $lead = Add-MspkiLead -Url $U -Kind OCSP -Source 'CA:Example-Sub-CA2:CertAiaOcspUrls' -Origin 'test' -RelatedCA 'Example-Sub-CA2' -Trust 'Authoritative'
                $lead = Add-MspkiLead -Url $U -Kind OCSP -Source 'CA:Example-Sub-CA3:CertAiaOcspUrls' -Origin 'test' -RelatedCA 'Example-Sub-CA3' -Trust 'Authoritative'
                @((Test-MspkiLeadEndpoint -Lead $lead -Url $lead.Url -KnownCertificate $K).Findings)
            }
        }
    }
    AfterEach { $script:routes.Clear() }
    It 'sends one request per CA and gives one finding per CA, each naming its CA' {
        $script:routes[$script:path] = @{ Status = 200; Body = (& $script:mkResp ((Get-Date).ToUniversalTime().ToString('yyyyMMddHHmmss') + 'Z')); Headers = @{ 'Content-Type' = 'application/ocsp-response' } }
        $script:routes[$script:path3] = @{ Status = 500; Body = [Text.Encoding]::ASCII.GetBytes('error'); Headers = @{} }
        $before = $script:server.Log.Count
        $all = @(& $script:two | Where-Object { $_.StatusCode -ne 'STALE_DATA' })
        $all.Count | Should -Be 2
        $a = @($all | Where-Object { $_.Message -match 'Example-Sub-CA2' })[0]; $b = @($all | Where-Object { $_.Message -match 'Example-Sub-CA3' })[0]
        $a.Status | Should -Be 'Pass'; $a.RelatedCA | Should -Be 'Example-Sub-CA2'
        $b.Status | Should -Be 'Fail'; $b.RelatedCA | Should -Be 'Example-Sub-CA3'
        $sent = @($script:server.Log | Select-Object -Skip $before)
        @($sent | Where-Object { $_.Path -eq $script:path3 }).Count | Should -Be 1
        # The cache question (the fixed number) is asked once per address, not once per CA.
        $sent.Count | Should -BeLessOrEqual 3
    }
}
