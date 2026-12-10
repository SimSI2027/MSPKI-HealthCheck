# FIX-5 B2 (F4-05, owner decision D20): a responder that still answers "good" for a certificate its CA has revoked. When the run holds a
# CRL of the same CA key whose signature verified and that lists revoked serial numbers, it asks the responder (one more anonymous
# request, D15) about the most recent revocation. "good" is a finding: Fail when the responder has already loaded that CRL (its response
# cache, proven in the lab: playbook RP-25), Warning when it has not loaded it yet. Fake responder on the loopback server only.
# Red on the old behaviour (the product asked only about a serial number unique to each run), then green.
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:root = New-TestCertificate -Subject 'CN=Example-Root-CA2'
    $script:sub = New-TestCertificate -Subject 'CN=Example-Sub-CA2' -Signer $script:root.Full
    $script:other = New-TestCertificate -Subject 'CN=Example-Sub-CA2'
    $script:routes = [hashtable]::Synchronized(@{})
    $script:server = Start-TestHttpServer -Routes $script:routes
    $script:hex = { param([string]$h) if ($h.Length % 2) { $h = '0' + $h }; [byte[]]@(for ($i = 0; $i -lt $h.Length; $i += 2) { [Convert]::ToByte($h.Substring($i, 2), 16) }) }
    $script:gt = { param([DateTime]$d) $d.ToUniversalTime().ToString('yyyyMMddHHmmss') + 'Z' }
    # A BasicOCSPResponse signed by the CA's in-memory test key: one SingleResponse for the request's CertID.
    $script:mkResp = {
        param([string]$Serial, [string]$Status, [DateTime]$ThisUpdate, [DateTime]$Produced)
        $q = InModuleScope MspkiHealthCheck -Parameters @{ I = $script:sub.Public; S = $Serial } { param($I, $S) New-MspkiOcspRequest -IssuerCertificate $I -SerialHex $S }
        InModuleScope MspkiHealthCheck -Parameters @{ K = $script:sub.Full; Sg = { param($d, $k) New-TestOcspBasicResponse -ResponseData $d -Signer $k }; Q = $q; St = $Status; Tu = (& $script:gt $ThisUpdate); Pr = (& $script:gt $Produced); Nu = (& $script:gt $ThisUpdate.AddDays(7)); Rv = (& $script:gt $ThisUpdate.AddHours(-1)) } {
            param($K, $Sg, $Q, $St, $Tu, $Pr, $Nu, $Rv)
            $t = { param([int]$tag, [byte[]]$c) New-MspkiDerTlv -Tag $tag -Content $c }
            $time = { param([string]$s) New-MspkiDerTlv -Tag 0x18 -Content ([Text.Encoding]::ASCII.GetBytes($s)) }
            $hx = { param([string]$h) [byte[]]@(for ($i = 0; $i -lt $h.Length; $i += 2) { [Convert]::ToByte($h.Substring($i, 2), 16) }) }
            $alg = [byte[]](0x30, 0x09, 0x06, 0x05, 0x2B, 0x0E, 0x03, 0x02, 0x1A, 0x05, 0x00)
            $serial = ConvertFrom-MspkiSerialHex -SerialHex $Q.SerialHex
            $certId = & $t 0x30 (Join-MspkiBytes @($alg, (& $t 0x04 (& $hx $Q.NameHashHex)), (& $t 0x04 (& $hx $Q.KeyHashHex)), (& $t 0x02 $serial)))
            $cs = switch ($St) { 'good' { [byte[]](0x80, 0x00) } 'unknown' { [byte[]](0x82, 0x00) } default { & $t 0xA1 (& $time $Rv) } }
            $single = & $t 0x30 (Join-MspkiBytes @($certId, $cs, (& $time $Tu), (& $t 0xA0 (& $time $Nu))))
            $rd = & $t 0x30 (Join-MspkiBytes @((& $t 0xA1 ([byte[]](0x30, 0x00))), (& $time $Pr), (& $t 0x30 $single)))
            # FIX-6 (A6B-28): signed with the CA's in-memory test key, as a working responder signs (the product checks the signer).
            $basic = & $Sg $rd $K
            $oid = [byte[]](0x06, 0x09, 0x2B, 0x06, 0x01, 0x05, 0x05, 0x07, 0x30, 0x01, 0x01)
            & $t 0x30 (Join-MspkiBytes @(([byte[]](0x0A, 0x01, 0x00)), (& $t 0xA0 (& $t 0x30 (Join-MspkiBytes @($oid, (& $t 0x04 $basic)))))))
        }
    }
    $script:pathFor = { param([string]$Serial)
        InModuleScope MspkiHealthCheck -Parameters @{ I = $script:sub.Public; S = $Serial } { param($I, $S)
            $q = New-MspkiOcspRequest -IssuerCertificate $I -SerialHex $S
            ([Uri](Get-MspkiOcspGetUrl -ResponderUrl 'http://x/ocsp' -RequestBytes $q.Bytes)).PathAndQuery } }
    $script:route = { param([string]$Serial, [byte[]]$Body) $script:routes[(& $script:pathFor $Serial)] = @{ Status = 200; Body = $Body; Headers = @{ 'Content-Type' = 'application/ocsp-response' } } }
    # The CRL record shape of the endpoint stage: { Url; Crl }.
    $script:crlRec = { param([byte[]]$Bytes, [string]$Url = 'http://pki.example.test/pki/Example-Sub-CA2.crl')
        $c = InModuleScope MspkiHealthCheck -Parameters @{ B = $Bytes } { param($B) ConvertFrom-MspkiCrl -Bytes $B }
        [pscustomobject]@{ Url = $Url; Crl = $c } }
    # One responder check, then the revoked-serial question, as the endpoint stage runs them. Returns @{ Pass; Found; Log }.
    $script:run = {
        param([object[]]$Records)
        $before = $script:server.Log.Count
        $r = InModuleScope MspkiHealthCheck -Parameters @{ U = ($script:server.Base + '/ocsp'); K = @{ ($script:sub.Public.Thumbprint) = $script:sub.Public }; R = $Records } {
            param($U, $K, $R)
            [void](Initialize-MspkiRun); Reset-MspkiLeadRegistry; Reset-MspkiProbeCache; Set-MspkiWebProbeOption; $script:MspkiOcspIssuerSet = [pscustomobject]@{ Eligible = @(@($K.Values) | ForEach-Object { [pscustomobject]@{ Certificate = $_; Names = @($_.GetNameInfo([System.Security.Cryptography.X509Certificates.X509NameType]::SimpleName, $false).ToLowerInvariant()); Basis = 'test: the CA''s current certificate, chain trusted (FIX-15 D59; selection tested in Fix15.CaIdentity)' } }); Reasons = @{} }; $script:MspkiOcspTestSerial = '01'
            $script:MspkiOcspAnswered = New-Object System.Collections.ArrayList
            $lead = Add-MspkiLead -Url $U -Kind OCSP -Source 'CA:Example-Sub-CA2:CertAiaOcspUrls' -Origin 'test' -RelatedCA 'Example-Sub-CA2' -Trust 'Authoritative'
            $pass = @((Test-MspkiLeadEndpoint -Lead $lead -Url $lead.Url -KnownCertificate $K).Findings)[0]
            $found = @(foreach ($a in @($script:MspkiOcspAnswered)) { Test-MspkiOcspRevokedAnswer -Answered $a -Records $R })
            $script:MspkiOcspAnswered = $null
            [pscustomobject]@{ Pass = $pass; Found = @($found | Where-Object { $null -ne $_ }) }
        }
        $r | Add-Member -NotePropertyName Log -NotePropertyValue @($script:server.Log | Select-Object -Skip $before) -PassThru
    }
    $script:diag = { param($f) InModuleScope MspkiHealthCheck -Parameters @{ F = $f } { param($F) Get-MspkiFindingDiagnosis -Finding $F -Recompute } }
    $script:now = [DateTime]::UtcNow
    # The responder's answer for the run's test number: produced now, revocation data from one hour ago (newer than the CRLs below).
    $script:freshLoaded = & $script:mkResp '01' 'good' $script:now.AddHours(-1) $script:now
    # Revocation data from two days ago: older than the CRLs below (which were made 24 h ago).
    $script:freshOld = & $script:mkResp '01' 'good' $script:now.AddHours(-48) $script:now
    $script:baseCrl = New-TestCrl -Issuer $script:sub -Number 5 -Revoked @(@{ Serial = '1A2B3C'; HoursAgo = 300; Reason = 1 }, @{ Serial = '55000000AB'; HoursAgo = 30; Reason = 4 })
    $script:deltaCrl = New-TestCrl -Issuer $script:sub -Number 6 -Delta -BaseNumber 5 -HoursBefore 2 -Revoked @(@{ Serial = '6600FF'; HoursAgo = 3; Reason = -1 }, @{ Serial = '7700EE'; HoursAgo = 2.5; Reason = 8 })
}
AfterAll { Stop-TestHttpServer -Server $script:server }

Describe 'F4-05: the revoked entries of a CRL' {
    It 'are read with serial number, revocation date and reason code' {
        $e = InModuleScope MspkiHealthCheck -Parameters @{ B = $script:baseCrl } { param($B) Get-MspkiCrlRevokedEntry -Crl (ConvertFrom-MspkiCrl -Bytes $B) }
        $e.Total | Should -Be 2
        @($e.Entries).Count | Should -Be 2
        @($e.Entries)[0].SerialHex | Should -Be '1A2B3C'
        @($e.Entries)[0].Reason | Should -Be 1
        @($e.Entries)[1].SerialHex | Should -Be '55000000AB'
        ([DateTime]::UtcNow - @($e.Entries)[1].RevocationDate).TotalHours | Should -BeGreaterThan 29
    }
    It 'stop at the cap and say so' {
        $e = InModuleScope MspkiHealthCheck -Parameters @{ B = $script:baseCrl } { param($B) Get-MspkiCrlRevokedEntry -Crl (ConvertFrom-MspkiCrl -Bytes $B) -MaxEntries 1 }
        @($e.Entries).Count | Should -Be 1
        $e.Truncated | Should -BeTrue
    }
}

Describe 'F4-05: a responder that still answers "good" for a revoked certificate' {
    AfterEach { $script:routes.Clear() }
    It 'is a Fail with the response cache ranked first when the responder already holds the CRL that revokes it (the lab fault)' {
        & $script:route '01' $script:freshLoaded
        & $script:route '55000000AB' (& $script:mkResp '55000000AB' 'good' $script:now.AddHours(-40) $script:now.AddHours(-35))
        $r = & $script:run @((& $script:crlRec $script:baseCrl))
        $r.Pass.Status | Should -Be 'Pass'
        @($r.Found).Count | Should -Be 1
        $f = $r.Found[0]
        $f.Status | Should -Be 'Fail'
        $f.Severity | Should -Be 'High'
        $f.StatusCode | Should -Be 'STALE_DATA'
        $f.Confidence | Should -Be 'Confirmed'
        $f.Category | Should -Be 'OCSP'
        $f.Message | Should -Match 'answers "good" for serial number 55000000AB of Example-Sub-CA2'
        $f.Message | Should -Match 'lists as revoked since'
        $f.Message | Should -Match 'comes from its response cache'
        $d = & $script:diag $f
        $d.Topic | Should -Be 'OCSP_REVOKED_ANSWERED_GOOD'
        @($d.Causes)[0].Id | Should -Be 'response-cache'
        # FIX-6 (RP-25, D23): the run's own answers confirm the cache: the responder holds the CRL, yet answers "good" for its revocation.
        @($f.ConfirmedCauses | ForEach-Object Cause) | Should -Contain 'ocsp-response-cache-stale'
        @($r.Log | Where-Object { $_.Path -eq (& $script:pathFor '55000000AB') }).Count | Should -Be 1
        ($r.Log | ForEach-Object { $_.Headers } | Out-String) | Should -Not -Match 'Authorization'
    }
    It 'is a Warning with "not loaded yet" first when the responder''s revocation data is older than that CRL' {
        & $script:route '01' $script:freshOld
        & $script:route '55000000AB' (& $script:mkResp '55000000AB' 'good' $script:now.AddHours(-48) $script:now)
        $r = & $script:run @((& $script:crlRec $script:baseCrl))
        $f = @($r.Found)[0]
        $f.Status | Should -Be 'Warning'
        $f.StatusCode | Should -Be 'STALE_DATA'
        @($f.ConfirmedCauses | Where-Object { $null -ne $_ }).Count | Should -Be 0   # not loaded yet: the cache is not the cause
        $f.Message | Should -Match 'has not loaded the CRL yet'
        @((& $script:diag $f).Causes)[0].Id | Should -Be 'crl-not-loaded'
    }
    It 'asks about the most recent revocation, delta CRL first, and skips an entry removed from the CRL' {
        & $script:route '01' $script:freshLoaded
        & $script:route '6600FF' (& $script:mkResp '6600FF' 'good' $script:now.AddHours(-30) $script:now.AddHours(-30))
        $r = & $script:run @((& $script:crlRec $script:baseCrl), (& $script:crlRec $script:deltaCrl 'http://pki.example.test/pki/Example-Sub-CA2+.crl'))
        @($r.Found)[0].Message | Should -Match 'serial number 6600FF'
        @($r.Found)[0].Message | Should -Match 'delta CRL number 0x06'
        @($r.Log | Where-Object { $_.Path -eq (& $script:pathFor '7700EE') }).Count | Should -Be 0
    }
    It '"revoked" is no finding: the responder''s Pass carries the revocation check as evidence' {
        & $script:route '01' $script:freshLoaded
        & $script:route '55000000AB' (& $script:mkResp '55000000AB' 'revoked' $script:now.AddHours(-1) $script:now)
        $r = & $script:run @((& $script:crlRec $script:baseCrl))
        @($r.Found).Count | Should -Be 0
        ($r.Pass.Evidence -join "`n") | Should -Match 'Revocation check: .*serial number 55000000AB.*Answer: revoked'
    }
    It '"unknown" for a revoked serial is a Warning in the same topic' {
        & $script:route '01' $script:freshLoaded
        & $script:route '55000000AB' (& $script:mkResp '55000000AB' 'unknown' $script:now.AddHours(-1) $script:now)
        $f = @((& $script:run @((& $script:crlRec $script:baseCrl))).Found)[0]
        $f.Status | Should -Be 'Warning'
        $f.StatusCode | Should -Be 'CONTENT_MISMATCH'
        (& $script:diag $f).Topic | Should -Be 'OCSP_REVOKED_ANSWERED_GOOD'
    }
    It 'uses no CRL whose signature does not verify with the CA certificate the request is built from (nothing is asked)' {
        & $script:route '01' $script:freshLoaded
        $forged = New-TestCrl -Issuer $script:other -Number 9 -Revoked @(@{ Serial = '99'; HoursAgo = 1; Reason = -1 })
        $r = & $script:run @((& $script:crlRec $forged))
        @($r.Found).Count | Should -Be 0
        @($r.Log).Count | Should -Be 1   # only the test number (here 01, the same request as the fixed number: the probe cache answers it)
    }
    It 'asks nothing more when the CRL lists no revoked certificate' {
        & $script:route '01' $script:freshLoaded
        $r = & $script:run @((& $script:crlRec (New-TestCrl -Issuer $script:sub -Number 7)))
        @($r.Found).Count | Should -Be 0
        @($r.Log).Count | Should -Be 1
    }
    It 'the endpoint stage runs the question after the CRLs are read' {
        $body = (Get-Command -Module MspkiHealthCheck -Name Invoke-MspkiEndpointAnalysis -ErrorAction SilentlyContinue)
        if ($null -eq $body) { $body = InModuleScope MspkiHealthCheck { Get-Command Invoke-MspkiEndpointAnalysis } }
        $text = $body.ScriptBlock.ToString()
        $text | Should -Match 'Test-MspkiOcspRevokedAnswer'
        $text.IndexOf('Test-MspkiOcspRevokedAnswer') | Should -BeGreaterThan $text.IndexOf('Test-MspkiCrlConsistency')
    }
}
