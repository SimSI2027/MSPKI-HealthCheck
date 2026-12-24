#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.0.0' }
# What an address returned instead of the CRL or the CA certificate, and the FIRST cause a user reads for it. Each case was planted live on a lab web server first; the
# findings here come from the product's own endpoint check against a loopback web server, with real CRLs and certificates.
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:root = New-TestCertificate -Subject 'CN=Example Root CA, DC=example, DC=test' -DaysBefore 800 -DaysValid 3650
    $script:sub = New-TestCertificate -Subject 'CN=Example Issuing CA, DC=corp, DC=example, DC=test' -Signer $script:root.Full -DaysValid 900
    $script:routes = [hashtable]::Synchronized(@{})
    $script:server = Start-TestHttpServer -Routes $script:routes
    $b = $script:server.Base
    $crl = [byte[]](New-TestCrl -Issuer $script:sub -Number 3)
    $type = @{ 'Content-Type' = 'application/pkix-crl' }
    $script:routes['/good.crl'] = @{ Status = 200; Body = $crl; Headers = $type }
    $script:routes['/cut.crl'] = @{ Status = 200; Body = [byte[]]$crl[0..([int]($crl.Length / 2))]; Headers = $type }
    $script:routes['/empty.crl'] = @{ Status = 200; Body = [byte[]]@(); Headers = $type }
    $script:routes['/page.crl'] = @{ Status = 200; Body = [Text.Encoding]::ASCII.GetBytes('<html><head><title>Sign in</title></head><body>Please sign in to continue.</body></html>'); Headers = @{ 'Content-Type' = 'text/html' } }
    $script:routes['/other.crl'] = @{ Status = 200; Body = [byte[]](New-TestCrl -Issuer $script:root -Number 7); Headers = $type }
    $script:routes['/401.crl'] = @{ Status = 401; Body = @() }
    $script:routes['/403.crl'] = @{ Status = 403; Body = @() }
    $script:routes['/500.crl'] = @{ Status = 500; Body = @() }
    $script:routes['/moved.crl'] = @{ Status = 302; Body = @(); Headers = @{ Location = $b.Replace('http://', 'https://') + '/moved.crl' } }
    $script:routes['/cut.crt'] = @{ Status = 200; Body = [byte[]]$script:sub.Public.RawData[0..300] }
    $script:routes['/other.crt'] = @{ Status = 200; Body = $script:root.Public.RawData }

    # The findings of one address, as the product makes them, with the diagnosis the window and the report show.
    $script:check = {
        param([string]$Path, [string]$Kind = 'CDP')
        InModuleScope MspkiHealthCheck -Parameters @{ U = ($script:server.Base + $Path); K = $Kind; Sub = $script:sub.Public; Root = $script:root.Public } {
            param($U, $K, $Sub, $Root)
            [void](Initialize-MspkiRun); Reset-MspkiLeadRegistry -LocalDomains @('corp.example.test')
            $lead = Add-MspkiLead -Url $U -Kind $K -Source 'test:source' -Origin 'test'
            $r = Test-MspkiLeadEndpoint -Lead $lead -Url $U -ExpectedIssuer @($Sub.Subject) -KnownCertificate @{ $Sub.Thumbprint = $Sub; $Root.Thumbprint = $Root }
            $f = @($r.Findings)
            if ($null -ne $r.Crl) { $f += Test-MspkiCrlHealth -Record ([pscustomobject]@{ Url = $U; Lead = $lead; Crl = $r.Crl; ExpectedIssuer = @($Sub.Subject) }) -Certificates @($Sub, $Root) }
            [void](Add-MspkiFindingDiagnosis -Findings $f)
            $f
        }
    }
    $script:bad = { param($Findings) @($Findings | Where-Object { $_.Status -notin 'Pass', 'Information' }) }
}
AfterAll { Stop-TestHttpServer -Server $script:server }

Describe 'The first cause of a CRL address that does not serve the CRL' {
    It '<Name>: <Code>, first cause <Cause>' -ForEach @(
        @{ Name = 'a file that was cut off'; Path = '/cut.crl'; Code = 'CONTENT_WRONG_TYPE'; Cause = 'file-damaged'; Says = 'the file is cut off: it says that it is \d+ bytes long, and \d+ bytes arrived' }
        @{ Name = 'an empty file'; Path = '/empty.crl'; Code = 'CONTENT_WRONG_TYPE'; Cause = 'file-damaged'; Says = 'the file is empty \(0 bytes\)' }
        @{ Name = 'a web page'; Path = '/page.crl'; Code = 'CONTENT_WRONG_TYPE'; Cause = 'error-page'; Says = 'the answer is a web page' }
        @{ Name = 'the CRL of another CA'; Path = '/other.crl'; Code = 'CONTENT_MISMATCH'; Cause = 'other-ca-file'; Says = 'is issued by CN=Example Root CA, .*not by the expected CA' }
        @{ Name = 'HTTP 401'; Path = '/401.crl'; Code = 'HTTP_401_403'; Cause = 'anonymous-blocked'; Says = 'HTTP 401' }
        @{ Name = 'HTTP 403'; Path = '/403.crl'; Code = 'HTTP_401_403'; Cause = 'ssl-required'; Says = 'HTTP 403' }
        @{ Name = 'HTTP 500'; Path = '/500.crl'; Code = 'HTTP_500'; Cause = 'folder-configuration'; Says = 'HTTP 500' }
        @{ Name = 'a redirect to HTTPS that fails there'; Path = '/moved.crl'; Code = 'HTTP_REDIRECT'; Cause = 'http-to-https'; Says = 'redirects to https://.*, and the download failed there' }
    ) {
        $f = @(& $script:bad (& $script:check $Path))
        $f.Count | Should -Be 1
        $f[0].Status | Should -Be 'Fail'
        $f[0].Severity | Should -Be 'Medium'
        $f[0].StatusCode | Should -Be $Code
        $f[0].Message | Should -Match $Says
        $f[0].Message | Should -Not -Match 'HTTP 0\b'
        $f[0].Diagnosis.Causes[0].Id | Should -Be $Cause
        $f[0].Diagnosis.Causes[0].Supported | Should -BeTrue
    }
    It 'the good CRL gives no such finding' {
        @(& $script:bad (& $script:check '/good.crl')).Count | Should -Be 0
    }
}

Describe 'The first cause of a CA certificate address that does not serve the certificate' {
    It '<Name>: first cause <Cause>' -ForEach @(
        @{ Name = 'a file that was cut off'; Path = '/cut.crt'; Code = 'CONTENT_WRONG_TYPE'; Cause = 'file-damaged' }
        @{ Name = 'the certificate of another CA'; Path = '/other.crt'; Code = 'CONTENT_MISMATCH'; Cause = 'other-ca-file' }
    ) {
        $f = @(& $script:bad (& $script:check $Path 'AIA'))
        $f.Count | Should -Be 1
        $f[0].Status | Should -Be 'Fail'
        $f[0].StatusCode | Should -Be $Code
        $f[0].Diagnosis.Causes[0].Id | Should -Be $Cause
    }
}

Describe 'A cause this run confirmed comes before every guess' {
    It 'a missing base CRL whose evidence names the delta file next to it is not blamed on the plus sign' {
        $d = InModuleScope MspkiHealthCheck {
            $f = New-MspkiFinding -Stage 'Probe' -Category 'CDP' -Role 'CDPEndpoint' -Target 'pki.example.test' -Endpoint 'http://pki.example.test/pki/Example-Sub-CA.crl' -Status 'Fail' -StatusCode 'HTTP_404' -Confidence 'Confirmed' -Sources @('test:source') `
                -Message 'The CRL could not be downloaded: HTTP 404' -Evidence @('http://pki.example.test/pki/Example-Sub-CA.crl answered HTTP 404 in this run while the same folder served http://pki.example.test/pki/Example-Sub-CA+.crl')
            Add-MspkiConfirmedCause -Finding $f -Cause 'crl-file-missing-on-web' -Evidence 'The same folder served http://pki.example.test/pki/Example-Sub-CA+.crl: the CRL file is missing from that web folder.'
            Get-MspkiFindingDiagnosis -Finding $f
        }
        $d.Causes[0].Id | Should -Be 'not-published'
        $d.Causes[0].Likelihood | Should -Be 'Most likely'
        $d.Causes[0].Because[0] | Should -Match 'confirmed'
    }
    It 'every ConfirmedBy names a cause of the registry, and a topic uses each only once' {
        InModuleScope MspkiHealthCheck {
            $kb = Get-MspkiDiagnosisKnowledge; $n = 0
            foreach ($t in $kb.Topics.Keys) {
                $ids = @($kb.Topics[$t].Causes | Where-Object { $_.ContainsKey('ConfirmedBy') } | ForEach-Object { $_.ConfirmedBy }); $n += $ids.Count
                foreach ($i in $ids) { (Get-MspkiFixCause -Id $i) | Should -Not -BeNullOrEmpty -Because "$t names $i" }
                @($ids | Select-Object -Unique).Count | Should -Be $ids.Count -Because $t
            }
            $n | Should -BeGreaterThan 1
        }
    }
}
