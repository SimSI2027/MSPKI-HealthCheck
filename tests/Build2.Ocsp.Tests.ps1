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
    # A fake BasicOCSPResponse for the request above (the signature is not verified by the product, so its bytes are arbitrary).
    $script:mkResp = { param([string]$Produced) InModuleScope MspkiHealthCheck -Parameters @{ Q = $script:req; P = $Produced } { param($Q, $P)
        $t = { param([int]$tag, [byte[]]$c) New-MspkiDerTlv -Tag $tag -Content $c }
        $time = { param([string]$s) New-MspkiDerTlv -Tag 0x18 -Content ([Text.Encoding]::ASCII.GetBytes($s)) }
        $hex = { param([string]$h) [byte[]]@(for ($i = 0; $i -lt $h.Length; $i += 2) { [Convert]::ToByte($h.Substring($i, 2), 16) }) }
        $alg = [byte[]](0x30, 0x09, 0x06, 0x05, 0x2B, 0x0E, 0x03, 0x02, 0x1A, 0x05, 0x00)
        $certId = & $t 0x30 (Join-MspkiBytes @($alg, (& $t 0x04 (& $hex $Q.NameHashHex)), (& $t 0x04 (& $hex $Q.KeyHashHex)), (& $t 0x02 ([byte[]](0x01)))))
        $single = & $t 0x30 (Join-MspkiBytes @($certId, ([byte[]](0x80, 0x00)), (& $time '20261130120000Z'), (& $t 0xA0 (& $time '20261207120000Z'))))
        $rd = & $t 0x30 (Join-MspkiBytes @((& $t 0xA1 ([byte[]](0x30, 0x00))), (& $time $P), (& $t 0x30 $single)))
        $sigAlg = [byte[]](0x30, 0x0D, 0x06, 0x09, 0x2A, 0x86, 0x48, 0x86, 0xF7, 0x0D, 0x01, 0x01, 0x0B, 0x05, 0x00)
        $basic = & $t 0x30 (Join-MspkiBytes @($rd, $sigAlg, (& $t 0x03 ([byte[]](@(0) + @(1..16))))))
        $oid = [byte[]](0x06, 0x09, 0x2B, 0x06, 0x01, 0x05, 0x05, 0x07, 0x30, 0x01, 0x01)
        & $t 0x30 (Join-MspkiBytes @(([byte[]](0x0A, 0x01, 0x00)), (& $t 0xA0 (& $t 0x30 (Join-MspkiBytes @($oid, (& $t 0x04 $basic)))))))
    } }
    $script:goodResponse = & $script:mkResp '20261130121500Z'
    $script:path = InModuleScope MspkiHealthCheck -Parameters @{ Q = $script:req } { param($Q) ([Uri](Get-MspkiOcspGetUrl -ResponderUrl 'http://x/ocsp' -RequestBytes $Q.Bytes)).PathAndQuery }
    $script:check = {
        param([string]$Trust = 'Authoritative', [bool]$WithIssuer = $true)
        InModuleScope MspkiHealthCheck -Parameters @{ U = ($script:server.Base + '/ocsp'); T = $Trust; K = $(if ($WithIssuer) { @{ ($script:sub.Public.Thumbprint) = $script:sub.Public } } else { @{} }) } {
            param($U, $T, $K)
            [void](Initialize-MspkiRun); Reset-MspkiLeadRegistry; Reset-MspkiProbeCache; Set-MspkiWebProbeOption; $script:MspkiOcspTestSerial = '01'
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
            [void](Initialize-MspkiRun); Reset-MspkiLeadRegistry; Reset-MspkiProbeCache; Set-MspkiWebProbeOption; $script:MspkiOcspTestSerial = '01'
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
            [void](Initialize-MspkiRun); Reset-MspkiLeadRegistry; Reset-MspkiProbeCache; Set-MspkiWebProbeOption; $script:MspkiOcspTestSerial = '01'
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
            [void](Initialize-MspkiRun); Reset-MspkiLeadRegistry; Reset-MspkiProbeCache; Set-MspkiWebProbeOption; $script:MspkiOcspTestSerial = ''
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
