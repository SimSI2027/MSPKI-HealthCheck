# LAB-5 step 2: the watch-list. The user lists addresses (-WatchAddress); for each one the engine reads the certificate the address
# presents (one TLS handshake, read-only, the connection is never rejected so the certificate can always be read) and reports the
# subject, the alternative names, the issuer chain, the expiry against the existing thresholds (30 days for the server certificate, as
# for this computer's own certificates; the CA thresholds for the CAs in the chain), the chain trust from this computer, and whether the
# name used matches. Example names only (example.test, 192.0.2.0/24); the live part uses 127.0.0.1 and nothing leaves this computer.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force

    $script:cleanup = New-Object System.Collections.ArrayList
    $script:root = New-TestCertificate -Subject 'CN=Example Root CA2, DC=example, DC=test' -DaysBefore 800 -DaysValid 3650
    $script:sub = New-TestCertificate -Subject 'CN=Example Sub CA2, DC=example, DC=test' -Signer $script:root.Full -DaysBefore 400 -DaysValid 3650
    $script:newLeaf = {
        param([int]$DaysBefore = 10, [int]$DaysValid = 365, [string[]]$Dns = @('router01.corp.example.test'), [string[]]$Ip = @('192.0.2.1'), $Signer = $script:sub.Full)
        $b = New-Object System.Security.Cryptography.X509Certificates.SubjectAlternativeNameBuilder
        foreach ($d in $Dns) { $b.AddDnsName($d) }
        foreach ($i in $Ip) { $b.AddIpAddress([System.Net.IPAddress]::Parse($i)) }
        (New-TestCertificate -Subject 'CN=router01.corp.example.test' -Signer $Signer -IsCA $false -DaysBefore $DaysBefore -DaysValid $DaysValid -Extensions @($b.Build($false))).Public
    }
    # A TLS probe result as Test-MspkiTlsEndpoint returns it.
    $script:fakeTls = {
        param($Leaf, [object[]]$Chain = @(), [string[]]$ChainErrors = @(), $NameMatch = $true, [string]$Code = 'OK', [string]$HostName = 'router01.corp.example.test')
        [pscustomobject]@{
            Probe = 'TLS'; Target = ('{0}:443' -f $HostName); Status = $(if ($Code -eq 'OK') { 'Pass' } else { 'Fail' }); Code = $Code; Protocol = 'Tls12'
            NameMatch = $NameMatch; ChainErrors = @($ChainErrors); Subject = $(if ($Leaf) { $Leaf.Subject } else { '' }); Issuer = ''; Thumbprint = $(if ($Leaf) { $Leaf.Thumbprint } else { '' })
            NotAfter = ''; Error = $(if ($Code -in 'TCP_FAIL', 'DNS_FAIL', 'TIMEOUT') { 'No TCP connection within 5000 ms.' } else { '' }); ElapsedMs = 12; FromCache = $false
            DnsNames = @(); ServerClosed = $false; ServerCertificate = $Leaf; OfferedProtocols = 'Tls12'
            ChainCertificates = @($Chain)
        }
    }
    $script:grade = {
        param($Address, $Tls, [hashtable]$Thresholds = $null)
        InModuleScope MspkiHealthCheck -Parameters @{ A = $Address; T = $Tls; Th = $Thresholds } {
            param($A, $T, $Th)
            if ($null -eq $Th) { $Th = Get-MspkiThreshold }
            $target = ConvertTo-MspkiWatchTarget -Address $A
            Get-MspkiWatchedCertificateResult -Target $target -Tls $T -Thresholds $Th -Now ([datetime]::UtcNow)
        }
    }
}

AfterAll {
    foreach ($c in @($script:cleanup)) { try { Remove-TestCertificateKey -Certificate $c } finally { } }
}

Describe 'Watch-list addresses (ConvertTo-MspkiWatchTarget)' {
    It 'reads <Address> as host <HostName>, port <Port>' -TestCases @(
        @{ Address = 'router01.corp.example.test'; HostName = 'router01.corp.example.test'; Port = 443; IsIp = $false }
        @{ Address = 'https://router01.corp.example.test'; HostName = 'router01.corp.example.test'; Port = 443; IsIp = $false }
        @{ Address = 'https://Router01.Corp.Example.Test:8443/some/path?x=1'; HostName = 'router01.corp.example.test'; Port = 8443; IsIp = $false }
        @{ Address = 'router01.corp.example.test:4443'; HostName = 'router01.corp.example.test'; Port = 4443; IsIp = $false }
        @{ Address = '192.0.2.1'; HostName = '192.0.2.1'; Port = 443; IsIp = $true }
        @{ Address = 'https://192.0.2.1:8443/'; HostName = '192.0.2.1'; Port = 8443; IsIp = $true }
        @{ Address = '[2001:db8::1]:444'; HostName = '2001:db8::1'; Port = 444; IsIp = $true }
        @{ Address = '  router01.corp.example.test  '; HostName = 'router01.corp.example.test'; Port = 443; IsIp = $false }
    ) {
        $t = InModuleScope MspkiHealthCheck -Parameters @{ A = $Address } { param($A) ConvertTo-MspkiWatchTarget -Address $A }
        $t.Valid | Should -BeTrue
        $t.Host | Should -Be $HostName
        $t.Port | Should -Be $Port
        $t.IsIp | Should -Be $IsIp
        $t.Address | Should -Be $Address.Trim()
    }
    It 'refuses <Address> with a reason and contacts nothing' -TestCases @(
        @{ Address = '' }, @{ Address = 'http://router01.corp.example.test/' }, @{ Address = 'ldap://dc01.corp.example.test/' },
        @{ Address = 'router01.corp.example.test:0' }, @{ Address = 'router01.corp.example.test:70000' }, @{ Address = 'bad host name' },
        @{ Address = 'https://user:secret@router01.corp.example.test/' }
    ) {
        $t = InModuleScope MspkiHealthCheck -Parameters @{ A = $Address } { param($A) ConvertTo-MspkiWatchTarget -Address $A }
        $t.Valid | Should -BeFalse
        $t.Reason | Should -Not -BeNullOrEmpty
    }
}

Describe 'IP addresses in the alternative names (Get-MspkiCertificateIpAddress)' {
    It 'reads IPv4 and IPv6 entries and ignores DNS names' {
        $leaf = & $script:newLeaf -Ip @('192.0.2.1', '198.51.100.7', '2001:db8::1')
        $ips = InModuleScope MspkiHealthCheck -Parameters @{ C = $leaf } { param($C) Get-MspkiCertificateIpAddress -Certificate $C }
        @($ips) | Should -Be @('192.0.2.1', '198.51.100.7', '2001:db8::1')
    }
}

Describe 'Grading one watched address (Get-MspkiWatchedCertificateResult)' {
    It 'passes a trusted, matching certificate with more than 30 days left and reports every fact the owner asked for' {
        $leaf = & $script:newLeaf -DaysValid 365
        $r = & $script:grade 'https://router01.corp.example.test' (& $script:fakeTls $leaf @($leaf, $script:sub.Public, $script:root.Public))
        $r.Finding.Status | Should -Be 'Pass'
        $r.Finding.StatusCode | Should -Be 'OK'
        $r.Finding.Category | Should -Be 'Identity'
        $r.Row.Subject | Should -Be 'CN=router01.corp.example.test'
        @($r.Row.DnsNames) | Should -Be @('router01.corp.example.test')
        @($r.Row.IpAddresses) | Should -Be @('192.0.2.1')
        @($r.Row.Chain | ForEach-Object { $_.Name }) | Should -Be @('router01.corp.example.test', 'Example Sub CA2', 'Example Root CA2')
        $r.Row.Chain[2].Role | Should -Be 'Root'
        $r.Row.ChainTrusted | Should -BeTrue
        $r.Row.NameMatch | Should -BeTrue
        $r.Row.NameUsed | Should -Be 'router01.corp.example.test'
        $r.Row.MatchedBy | Should -Be 'DNS name'
        $r.Row.DaysLeft | Should -BeGreaterThan 300
        $r.Row.Contacted | Should -BeTrue
        $r.Finding.Sources | Should -Contain 'User:WatchAddress'
    }
    It 'says an IP address matched an IP entry' {
        $leaf = & $script:newLeaf
        $r = & $script:grade '192.0.2.1' (& $script:fakeTls $leaf @($leaf, $script:sub.Public, $script:root.Public) -HostName '192.0.2.1')
        $r.Row.MatchedBy | Should -Be 'IP address'
        $r.Finding.Status | Should -Be 'Pass'
    }
    It 'warns 30 days or less before the server certificate expires, and not at 40' {
        $soon = & $script:newLeaf -DaysBefore 10 -DaysValid 20
        $r = & $script:grade 'router01.corp.example.test' (& $script:fakeTls $soon @($soon, $script:sub.Public, $script:root.Public))
        $r.Finding.Status | Should -Be 'Warning'
        $r.Finding.StatusCode | Should -Be 'OBJECT_EXPIRING'
        $r.Finding.Message | Should -Match 'expires in 19 day'
        $later = & $script:newLeaf -DaysBefore 10 -DaysValid 40
        (& $script:grade 'router01.corp.example.test' (& $script:fakeTls $later @($later, $script:sub.Public, $script:root.Public))).Finding.Status | Should -Be 'Pass'
    }
    It 'fails an expired server certificate' {
        $old = & $script:newLeaf -DaysBefore 400 -DaysValid -5
        $r = & $script:grade 'router01.corp.example.test' (& $script:fakeTls $old @($old, $script:sub.Public, $script:root.Public) -ChainErrors @('NotTimeValid') -Code 'OBJECT_EXPIRED')
        $r.Finding.Status | Should -Be 'Fail'
        $r.Finding.StatusCode | Should -Be 'OBJECT_EXPIRED'
    }
    It 'warns when a CA in the chain is inside the CA warning threshold, naming that CA' {
        $leaf = & $script:newLeaf
        $th = InModuleScope MspkiHealthCheck { Get-MspkiThreshold -Override @{ IssuingCaWarningDays = 5000 } }
        $r = & $script:grade 'router01.corp.example.test' (& $script:fakeTls $leaf @($leaf, $script:sub.Public, $script:root.Public)) $th
        $r.Finding.Status | Should -Be 'Warning'
        $r.Finding.StatusCode | Should -Be 'OBJECT_EXPIRING'
        $r.Finding.Message | Should -Match 'Example Sub CA2'
    }
    It 'fails a chain that does not build to a root this computer trusts (<Errors>)' -TestCases @(
        @{ Errors = 'UntrustedRoot'; Code = 'TLS_UNTRUSTED_ROOT' }, @{ Errors = 'PartialChain'; Code = 'TLS_PARTIAL_CHAIN' }, @{ Errors = 'Revoked'; Code = 'CHAIN_INVALID' }
    ) {
        $leaf = & $script:newLeaf
        $r = & $script:grade 'router01.corp.example.test' (& $script:fakeTls $leaf @($leaf, $script:sub.Public) -ChainErrors @($Errors) -Code $Code)
        $r.Finding.Status | Should -Be 'Fail'
        $r.Finding.StatusCode | Should -Be $Code
        $r.Row.ChainTrusted | Should -BeFalse
        @($r.Row.ChainErrors) | Should -Contain $Errors
    }
    It 'fails when the name used is not in the certificate, and says which name was used and which names it holds' {
        $leaf = & $script:newLeaf
        $r = & $script:grade 'https://other.corp.example.test' (& $script:fakeTls $leaf @($leaf, $script:sub.Public, $script:root.Public) -NameMatch $false -Code 'TLS_NAME_MISMATCH' -HostName 'other.corp.example.test')
        $r.Finding.Status | Should -Be 'Fail'
        $r.Finding.StatusCode | Should -Be 'TLS_NAME_MISMATCH'
        $r.Row.NameMatch | Should -BeFalse
        $r.Finding.Message | Should -Match 'other\.corp\.example\.test'
        $r.Finding.Message | Should -Match 'router01\.corp\.example\.test'
    }
    It 'reports every problem at once and grades by the worst' {
        $old = & $script:newLeaf -DaysBefore 400 -DaysValid -5
        $r = & $script:grade 'https://other.corp.example.test' (& $script:fakeTls $old @($old) -ChainErrors @('NotTimeValid', 'PartialChain') -NameMatch $false -Code 'TLS_PARTIAL_CHAIN' -HostName 'other.corp.example.test')
        $r.Finding.Status | Should -Be 'Fail'
        @($r.Row.Problems).Count | Should -BeGreaterOrEqual 3
    }
    It 'says when the certificate could not be read (<Code>), as a warning that changes nothing else' -TestCases @(
        @{ Code = 'TCP_FAIL' }, @{ Code = 'DNS_FAIL' }, @{ Code = 'TIMEOUT' }, @{ Code = 'TLS_HANDSHAKE_FAIL' }
    ) {
        $r = & $script:grade 'router01.corp.example.test' (& $script:fakeTls $null -Code $Code)
        $r.Finding.Status | Should -Be 'Warning'
        $r.Finding.StatusCode | Should -Be $Code
        $r.Row.Subject | Should -BeNullOrEmpty
        $r.Finding.Message | Should -Match 'could not be read'
    }
    It 'explains every non-passing result with its own topic' -TestCases @(
        @{ Case = 'expiring'; Topic = 'WATCHED_CERT_EXPIRY' }, @{ Case = 'untrusted'; Topic = 'WATCHED_CERT_UNTRUSTED' },
        @{ Case = 'name'; Topic = 'WATCHED_CERT_NAME' }, @{ Case = 'unread'; Topic = 'WATCHED_ADDRESS_UNREADABLE' }
    ) {
        $leaf = & $script:newLeaf; $soon = & $script:newLeaf -DaysBefore 10 -DaysValid 20
        $tls = switch ($Case) {
            'expiring' { & $script:fakeTls $soon @($soon, $script:sub.Public, $script:root.Public) }
            'untrusted' { & $script:fakeTls $leaf @($leaf, $script:sub.Public) -ChainErrors @('UntrustedRoot') -Code 'TLS_UNTRUSTED_ROOT' }
            'name' { & $script:fakeTls $leaf @($leaf, $script:sub.Public, $script:root.Public) -NameMatch $false -Code 'TLS_NAME_MISMATCH' -HostName 'other.corp.example.test' }
            'unread' { & $script:fakeTls $null -Code 'TCP_FAIL' }
        }
        $addr = $(if ($Case -eq 'name') { 'other.corp.example.test' } else { 'router01.corp.example.test' })
        $r = & $script:grade $addr $tls
        $d = InModuleScope MspkiHealthCheck -Parameters @{ F = $r.Finding } { param($F) Get-MspkiFindingDiagnosis -Finding $F }
        $d.Topic | Should -Be $Topic
        @($d.Causes).Count | Should -BeGreaterThan 0
    }
}

Describe 'The watch-list stage (Invoke-MspkiWatchListAnalysis)' {
    It 'contacts nothing with -SkipNetwork and says so for each address' {
        $r = InModuleScope MspkiHealthCheck {
            Reset-MspkiProbeCache
            Invoke-MspkiWatchListAnalysis -Address @('router01.corp.example.test', '192.0.2.1') -Thresholds (Get-MspkiThreshold) -TimeoutSeconds 2 -SkipNetwork
        }
        @($r.Findings).Count | Should -Be 2
        @($r.Findings | Where-Object { $_.Status -eq 'NotApplicable' }).Count | Should -Be 2
        @($r.Rows | Where-Object { $_.Contacted }).Count | Should -Be 0
        (InModuleScope MspkiHealthCheck { Get-MspkiProbeCacheCount }) | Should -Be 0
    }
    It 'lists a refused address once, contacts nothing for it, and keeps the others' {
        $r = InModuleScope MspkiHealthCheck {
            Reset-MspkiProbeCache
            Invoke-MspkiWatchListAnalysis -Address @('http://router01.corp.example.test/', 'router01.corp.example.test', 'ROUTER01.corp.example.test') -Thresholds (Get-MspkiThreshold) -TimeoutSeconds 2 -SkipNetwork
        }
        @($r.Rows).Count | Should -Be 2
        ($r.Rows | Where-Object { -not $_.Valid }).Reason | Should -Not -BeNullOrEmpty
        $r.Counts.Addresses | Should -Be 1
        $r.Counts.Refused | Should -Be 1
    }
    It 'returns nothing at all when no address is listed' {
        $r = InModuleScope MspkiHealthCheck { Invoke-MspkiWatchListAnalysis -Address @() -Thresholds (Get-MspkiThreshold) -TimeoutSeconds 2 }
        @($r.Findings).Count | Should -Be 0
        @($r.Rows).Count | Should -Be 0
    }
}

Describe 'Live read from a TLS listener on 127.0.0.1 (never rejects the connection to read it)' {
    It 'reads an untrusted self-signed certificate and reports it as untrusted, with the name check' {
        $c = New-TestCertificate -Subject 'CN=watch.example.test' -IsCA $false -DaysBefore 1 -DaysValid 30
        $pfx = $c.Full.Export([System.Security.Cryptography.X509Certificates.X509ContentType]::Pfx, 'test-only')
        $srv = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2($pfx, 'test-only', ([System.Security.Cryptography.X509Certificates.X509KeyStorageFlags]'Exportable,PersistKeySet,UserKeySet'))
        [void]$script:cleanup.Add($srv)
        $listener = New-Object System.Net.Sockets.TcpListener([System.Net.IPAddress]::Loopback, 0)
        $listener.Start()
        $ps = [System.Management.Automation.PowerShell]::Create()
        [void]$ps.AddScript({
            param($listener, $cert)
            while ($true) {
                try { $client = $listener.AcceptTcpClient() } catch { break }
                try { $ssl = New-Object System.Net.Security.SslStream($client.GetStream(), $false); $ssl.AuthenticateAsServer($cert, $false, [System.Security.Authentication.SslProtocols]'Tls12', $false) } catch { } finally { $client.Close() }
            }
        }).AddArgument($listener).AddArgument($srv)
        $h = $ps.BeginInvoke()
        try {
            $port = $listener.LocalEndpoint.Port
            $r = InModuleScope MspkiHealthCheck -Parameters @{ P = $port } {
                param($P)
                Reset-MspkiProbeCache
                Invoke-MspkiWatchListAnalysis -Address @(('127.0.0.1:{0}' -f $P)) -Thresholds (Get-MspkiThreshold) -TimeoutSeconds 5
            }
        }
        finally { try { $listener.Stop() } catch { }; Stop-TestBackgroundPowerShell -PowerShell $ps -Handle $h }
        $row = @($r.Rows)[0]
        $row.Contacted | Should -BeTrue
        $row.Subject | Should -Be 'CN=watch.example.test'
        $row.Thumbprint | Should -Be $c.Public.Thumbprint
        $row.ChainTrusted | Should -BeFalse
        $row.NameMatch | Should -BeFalse
        @($r.Findings)[0].Status | Should -Be 'Fail'
        @($r.Findings)[0].StatusCode | Should -BeIn @('TLS_UNTRUSTED_ROOT', 'TLS_PARTIAL_CHAIN')
    }
}

Describe 'Entry points and boundaries' {
    It 'both entry points take -WatchAddress (a list of strings, empty by default)' {
        $cmd = Get-Command (Join-Path $script:RepoRoot 'Invoke-MspkiHealthCheck.ps1')
        $cmd.Parameters.ContainsKey('WatchAddress') | Should -BeTrue
        $cmd.Parameters['WatchAddress'].ParameterType | Should -Be ([string[]])
        (Get-Command Start-MspkiHealthCheck).Parameters.ContainsKey('WatchAddress') | Should -BeTrue
    }
    It 'the watch-list code sends no web request and no credentials: one TLS handshake per address through the probe' {
        $text = Get-Content -Raw -LiteralPath (Join-Path $script:RepoRoot 'src\Analyzers\WatchList.ps1')
        $text | Should -Not -Match '(?i)WebRequest|WebClient|Invoke-RestMethod|Invoke-WebRequest|Credential|SslStream|TcpClient'
        $text | Should -Match 'Test-MspkiTlsEndpoint'
    }
}
