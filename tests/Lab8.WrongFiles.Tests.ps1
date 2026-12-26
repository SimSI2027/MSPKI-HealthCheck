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
    $script:routes['/503.crl'] = @{ Status = 503; Body = @() }
    $script:routes['/loop.crl'] = @{ Status = 302; Body = @(); Headers = @{ Location = '/loop.crl' } }
    $script:routes['/drip.crl'] = @{ Status = 200; Body = $crl; Headers = $type; DripMs = 60 }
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
        @{ Name = 'HTTP 401'; Path = '/401.crl'; Code = 'HTTP_401_403'; Cause = 'anonymous-blocked'; End = 'SeveralFit'; Says = 'HTTP 401' }
        @{ Name = 'HTTP 403'; Path = '/403.crl'; Code = 'HTTP_401_403'; Cause = 'ssl-required'; End = 'SeveralFit'; Says = 'HTTP 403' }
        @{ Name = 'HTTP 500'; Path = '/500.crl'; Code = 'HTTP_500'; Cause = 'folder-configuration'; End = 'OneLeft'; Says = 'HTTP 500' }
        @{ Name = 'HTTP 503'; Path = '/503.crl'; Code = 'HTTP_500'; Cause = 'service-unavailable'; Says = 'HTTP 503' }
        @{ Name = 'a redirect that leads back to itself'; Path = '/loop.crl'; Code = 'HTTP_REDIRECT'; Cause = 'redirect-loop'; Says = 'More than 5 redirect' }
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
        # D114: the first cause is called the cause only where the answer itself proves it.
        $end = $(if ($End) { $End } else { 'Known' })
        $f[0].Diagnosis.Conclusion | Should -Be $end
        $f[0].Diagnosis.Causes[0].Supported | Should -Be ($end -eq 'Known')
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

Describe 'A server that sends its answer one byte at a time' {
    # The time-out of .NET counts for each read alone: in the lab such a server held a run for a quarter of an hour for one small CRL.
    It 'the whole answer has a time limit; what arrived is said, and the code is a time-out' {
        $x = InModuleScope MspkiHealthCheck -Parameters @{ U = $script:server.Base + '/drip.crl' } {
            param($U)
            [void](Initialize-MspkiRun)
            $req = [System.Net.WebRequest]::Create($U); $req.Proxy = $null; $req.KeepAlive = $false; $req.ReadWriteTimeout = 5000
            $resp = $req.GetResponse()
            try { $b = Read-MspkiResponseBody -Response $resp -MaxBytes 1048576 -TimeLimitMs 1000 } finally { $req.Abort(); $resp.Close() }
            [pscustomobject]@{ Body = $b }
        }
        $x.Body.Bytes | Should -BeNullOrEmpty
        $x.Body.Late | Should -Match '^the answer did not finish within 1 s: \d+ of \d+ bytes arrived$'
        # It stopped long before the end: the reading did not wait for the whole file.
        $n = [regex]::Match($x.Body.Late, '(\d+) of (\d+) bytes'); ([int]$n.Groups[1].Value * 4) | Should -BeLessThan ([int]$n.Groups[2].Value)
    }
    It 'a late answer is a time-out of that address, with the status the server gave, and is graded like any failed download' {
        Mock -ModuleName MspkiHealthCheck Read-MspkiResponseBody { [pscustomobject]@{ Bytes = $null; TooLarge = $false; Late = 'the answer did not finish within 15 s: 21 of 1211 bytes arrived' } }
        $f = @(& $script:bad (& $script:check '/good.crl'))
        $f.Count | Should -Be 1
        $f[0].Status | Should -Be 'Fail'
        $f[0].StatusCode | Should -Be 'TIMEOUT'
        $f[0].Message | Should -Match 'HTTP 200 the answer did not finish within 15 s: 21 of 1211 bytes arrived'
        $f[0].Diagnosis.Causes[0].Id | Should -Be 'slow-server'
    }
}

Describe 'All addresses of one web host, read together' {
    BeforeAll {
        # The three addresses of one CA on one host, probed by the product, then linked and explained as a run does it.
        $script:host3 = {
            param([string[]]$Paths = @('/gone/Example-Sub-CA.crl', '/gone/Example-Sub-CA+.crl', '/gone/Example-Sub-CA.crt'), [string]$Tcp = '')
            if ($Tcp) {
                $answer = InModuleScope MspkiHealthCheck -Parameters @{ S = $Tcp } { param($S)
                    $r = New-MspkiProbeResult -Probe 'TCP' -Target '127.0.0.1:80'; $r.Status = $S
                    if ($S -eq 'Timeout') { $r.StatusCode = 'TIMEOUT'; $r.Error = 'No TCP connection within 5000 ms.' } else { $r.StatusCode = 'TCP_FAIL'; $r.Error = 'No connection could be made because the target machine actively refused it 127.0.0.1:80'; $r | Add-Member -NotePropertyName Refused -NotePropertyValue $true -Force }
                    $r }
                Mock -ModuleName MspkiHealthCheck Test-MspkiTcpPort { $answer }.GetNewClosure()
            }
            InModuleScope MspkiHealthCheck -Parameters @{ B = $script:server.Base; P = $Paths; Sub = $script:sub.Public } {
                param($B, $P, $Sub)
                [void](Initialize-MspkiRun); Reset-MspkiLeadRegistry -LocalDomains @('corp.example.test')
                $f = @(foreach ($x in $P) {
                        $lead = Add-MspkiLead -Url ($B + $x) -Kind $(if ($x -like '*.crt') { 'AIA' } else { 'CDP' }) -Source 'test:source' -Origin 'test'
                        (Test-MspkiLeadEndpoint -Lead $lead -Url ($B + $x) -ExpectedIssuer @($Sub.Subject) -KnownCertificate @{ $Sub.Thumbprint = $Sub }).Findings })
                [void](Add-MspkiFindingCorrelation -Findings $f)
                [void](Add-MspkiFindingDiagnosis -Findings $f)
                $f
            }
        }
    }
    It 'every file of the host answers 404: the wrong server or a missing folder comes first, also for the delta CRL with its plus sign' {
        $f = @(& $script:bad (& $script:host3))
        $f.Count | Should -Be 3
        @($f | ForEach-Object StatusCode | Select-Object -Unique) | Should -Be @('HTTP_404')
        @($f | ForEach-Object { $_.Diagnosis.Causes[0].Id } | Select-Object -Unique) | Should -Be @('wrong-virtual-dir')
    }
    It 'one other file of the host arrives: the missing one is a lost file, and a missing delta CRL is still about its plus sign' {
        $f = @(& $script:bad (& $script:host3 @('/good.crl', '/gone/Example-Sub-CA+.crl', '/gone/Example-Sub-CA.crt')))
        $f.Count | Should -Be 2
        ($f | Where-Object Endpoint -like '*+.crl').Diagnosis.Causes[0].Id | Should -Be 'double-escaping'
        ($f | Where-Object Endpoint -like '*.crt').Diagnosis.Causes[0].Id | Should -Not -Be 'wrong-virtual-dir'
    }
    It 'nothing answers at the address of the host: the server that is off, or an old DNS record, comes before a firewall' {
        $f = @(& $script:bad (& $script:host3 -Tcp 'Timeout'))
        $f.Count | Should -Be 3
        @($f | ForEach-Object { $_.Diagnosis.Causes[0].Id } | Select-Object -Unique) | Should -Be @('host-off')
        ($f[0].Evidence -join "`n") | Should -Match 'Linked: nothing answered at 127\.0\.0\.1 in this run \(tried: TCP \d+\)\.'
    }
    It 'a refused connection is an answer: the computer is there' {
        $f = @(& $script:bad (& $script:host3 -Tcp 'Fail'))
        ($f | ForEach-Object { $_.Evidence }) -join "`n" | Should -Not -Match 'nothing answered at'
    }
}
