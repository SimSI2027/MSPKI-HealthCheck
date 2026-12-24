# Seen live: behind the Windows firewall a stopped web service does not refuse a connection, it stays silent, exactly like a blocked port. The run read the state of the
# web site only after a refusal, so the two were never told apart. It now reads it after silence too, and tries the other web port of the same server.
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    # $Open: the ports that answer; $Site and $Service: what the server says about itself; $Read: whether this account may read it.
    $script:run = {
        param([string]$Url = 'https://ces01.corp.example.test/Example-Sub-CA_CES_Kerberos/service.svc/CES', [string]$Category = 'CES', [int[]]$Open = @(5985), [string]$Site = 'Started', [string]$Service = 'Running', [bool]$Read = $true, [string[]]$Ca = @('sub-ca01.corp.example.test'))
        InModuleScope MspkiHealthCheck -Parameters @{ Url = $Url; Cat = $Category; Open = $Open; Site = $Site; Svc = $Service; Read = $Read; Ca = $Ca } {
            param($Url, $Cat, $Open, $Site, $Svc, $Read, $Ca)
            Reset-MspkiProbeCache; Reset-MspkiLeadRegistry -LocalDomains @('corp.example.test')
            $null = Add-MspkiLead -Url $Url -Kind $Cat -Source 'AD:test' -Origin 'test' -Depth 0 -Trust 'Authoritative'
            $u = [Uri]$Url; $script:l8Reads = 0
            Mock Test-MspkiTcpPort { $ok = $Open -contains $Port; [pscustomobject]@{ Target = "${HostName}:$Port"; Status = $(if ($ok) { 'Pass' } else { 'Timeout' }); StatusCode = $(if ($ok) { 'OK' } else { 'TIMEOUT' }); Refused = $false; Error = '' } }
            Mock Get-MspkiWebHostReadTarget { [pscustomobject]@{ HostName = $HostName; Local = $false; Allowed = $true; Why = ''; Addresses = @('192.0.2.30') } }
            Mock Get-MspkiWebHostState {
                $script:l8Reads++
                $sites = @(@{ Name = 'Default Web Site'; State = $Site; Bindings = @(@{ Protocol = $u.Scheme; Info = ('*:{0}:' -f $u.Port) }); RootPool = 'P'; Apps = @(@{ Path = '/'; Pool = 'P' }) })
                [pscustomobject]@{ Read = $Read; Service = $(if ($Read) { $Svc } else { '' }); ServiceError = ''; Sites = $(if ($Read) { $sites } else { @() }); Pools = @{ P = 'Started' }; Detail = $(if ($Read) { '' } else { 'Access is denied.' }) }
            }
            $f = New-MspkiFinding -Stage 'Probe' -Category $Cat -Target $u.Host -Endpoint $Url -Status 'Fail' -StatusCode 'TIMEOUT' -Confidence 'Referenced' -Sources @('AD:EnrollmentServices') -Layers @{ DnsStatus = 'Pass'; TcpStatus = 'Timeout' } `
                -Message ('{0} does not accept connections on TCP {1}.' -f $u.Host, $u.Port) -Evidence @('TCP: Timeout No TCP connection within 5000 ms.')
            $inv = [pscustomobject]@{ EnterpriseCAs = @($Ca | ForEach-Object { [pscustomobject]@{ Name = 'Example-Sub-CA'; DnsHostName = $_ } }); AdContext = [pscustomobject]@{ ForestDomains = @('corp.example.test') } }
            $null = Add-MspkiWebSiteStateEvidence -Findings @($f) -Inventory $inv -TimeoutSeconds 5
            [void](Add-MspkiFindingDiagnosis -Findings @($f)); [void](Add-MspkiFindingFixScript -Findings @($f))
            [pscustomobject]@{ F = $f; Reads = $script:l8Reads; First = [string]$f.Diagnosis.Causes[0].Id; Text = (@($f.Evidence) -join "`n"); Scripts = @(Get-MspkiFixScriptView -Finding $f | ForEach-Object { [string]$_.Id }) }
        }
    }
}

Describe 'an enrolment service that does not answer on its port' {
    It 'the web service is stopped, and an administrator runs the check: that is what it says' {
        $r = & $script:run -Service 'Stopped' -Site 'Unknown'
        $r.Text | Should -Match 'the web service \(W3SVC\) is Stopped, so no web site of this server answers'
        $r.First | Should -Be 'service-down'
        $r.F.Diagnosis.Causes[0].Likelihood | Should -Be 'Most likely'
        @($r.Scripts) | Should -Not -Contain 'RP-24'
    }
    It 'the web site runs, and an administrator runs the check: the port is blocked, the server is not called stopped' {
        $r = & $script:run
        $r.Text | Should -Match "'Default Web Site' is Started"
        $r.First | Should -Be 'port-closed'
    }
    It 'a normal user: another web port of the same server answers, so only this port is closed' {
        $r = & $script:run -Open @(80, 5985) -Read $false
        $r.Text | Should -Match 'port 80 of ces01.corp.example.test accepted a connection in this run, port 443 did not answer'
        $r.Text | Should -Match 'Could not check'
        $r.First | Should -Be 'port-closed'
    }
    It 'a normal user and no other port answers: the server or its web service is down comes first' {
        (& $script:run -Read $false).First | Should -Be 'service-down'
    }
    It 'a server without remote management is not waited for' {
        $r = & $script:run -Open @()
        $r.Reads | Should -Be 0
        $r.Text | Should -Match 'Could not check the state of the web site'
    }
}

Describe 'a CRL address that does not answer on its port' {
    It 'the web site is stopped, read by an administrator: first cause, confirmed, with the script that starts it' {
        $r = & $script:run -Url 'http://pki.corp.example.test/pki/Example-CA.crl' -Category 'CDP' -Site 'Stopped'
        $r.First | Should -Be 'web-stopped'
        @($r.F.ConfirmedCauses)[0].Cause | Should -Be 'web-site-stopped'
        $r.Scripts | Should -Contain 'RP-24'
    }
    It 'the web site runs: a firewall stays the first cause and no script is offered' {
        $r = & $script:run -Url 'http://pki.corp.example.test/pki/Example-CA.crl' -Category 'CDP'
        $r.First | Should -Be 'firewall-drop'
        @($r.Scripts).Count | Should -Be 0
    }
    It 'a CA host is still never read' {
        (& $script:run -Url 'http://sub-ca01.corp.example.test/pki/Example-CA.crl' -Category 'CDP' -Site 'Stopped').Reads | Should -Be 0
    }
}
# Seen live with a blocked port and with a stopped web service on an enrolment server: the state of the web server was read for CRL and CA certificate addresses only. The tests
# above call the function itself, so they never saw that the step that checks the enrolment services does not use it.
Describe 'the check of the enrolment services uses what the web server says about itself' {
    BeforeAll {
        $script:step = {
            param([int[]]$Open = @(5985), [string]$Site = 'Started', [string]$Service = 'Running', [bool]$Read = $true, [switch]$SkipNetwork)
            InModuleScope MspkiHealthCheck -Parameters @{ Open = $Open; Site = $Site; Svc = $Service; Read = $Read; Skip = [bool]$SkipNetwork } {
                param($Open, $Site, $Svc, $Read, $Skip)
                Reset-MspkiProbeCache; Reset-MspkiLeadRegistry -LocalDomains @('corp.example.test'); $script:l8Reads = 0
                Mock Resolve-MspkiDnsName { [pscustomobject]@{ Status = 'Pass'; StatusCode = 'OK'; Addresses = @('192.0.2.30'); ElapsedMs = 1; Error = '' } }
                Mock Test-MspkiTcpPort { $ok = $Open -contains $Port; [pscustomobject]@{ Target = ('{0}:{1}' -f $HostName, $Port); Status = $(if ($ok) { 'Pass' } else { 'Timeout' }); StatusCode = $(if ($ok) { 'OK' } else { 'TIMEOUT' }); Refused = $false; ElapsedMs = 1; Error = '' } }
                Mock Get-MspkiWebHostReadTarget { [pscustomobject]@{ HostName = 'web01.corp.example.test'; Local = $false; Allowed = $true; Why = ''; Addresses = @('192.0.2.30') } }
                Mock Test-MspkiCesServiceAccount { @() }
                Mock Get-MspkiWebHostState {
                    $script:l8Reads++
                    $sites = @(@{ Name = 'Default Web Site'; State = $Site; Bindings = @(@{ Protocol = 'https'; Info = '*:443:' }); RootPool = 'P'; Apps = @(@{ Path = '/'; Pool = 'P' }) })
                    [pscustomobject]@{ Read = $Read; Service = $(if ($Read) { $Svc } else { '' }); ServiceError = ''; Sites = $(if ($Read) { $sites } else { @() }); Pools = @{ P = 'Started' }; Detail = $(if ($Read) { '' } else { 'Access is denied.' }) }
                }
                $url = 'https://enroll.corp.example.test/Example-Sub-CA2_CES_Kerberos/service.svc/CES'
                $inv = [pscustomobject]@{ CepPolicies = @(); AdContext = [pscustomobject]@{ ForestDomains = @('corp.example.test') }; EnterpriseCAs = @([pscustomobject]@{ Name = 'Example-Sub-CA2'; DnsHostName = 'sub-ca02.corp.example.test'
                            EnrollmentServers = @([pscustomobject]@{ Url = $url; AuthName = 'Kerberos'; AuthType = 2; Priority = 1; RenewalOnly = $false }) }) }
                $null = Add-MspkiLead -Url $url -Kind 'CES' -Source 'AD:EnrollmentServices:msPKI-Enrollment-Servers' -Origin 'x' -RelatedCA 'Example-Sub-CA2' -Trust 'Authoritative'
                $all = @(@(Invoke-MspkiEnrollmentServiceAnalysis -Discovery ([pscustomobject]@{ Inventory = $inv }) -TimeoutSeconds 2 -SkipNetwork:$Skip) | ForEach-Object { $_ })
                [void](Add-MspkiFindingDiagnosis -Findings $all)
                $f = @($all | Where-Object { $_.Category -eq 'CES' -and [string]$_.Endpoint -eq $url })
                [pscustomobject]@{ Bad = @($f | Where-Object Status -eq 'Fail'); Reads = $script:l8Reads; Causes = @($f | Where-Object Status -eq 'Fail' | Select-Object -First 1 | ForEach-Object { $_.Diagnosis.Causes }); Text = (@($f | ForEach-Object { $_.Evidence }) -join "`n") }
            }
        }
    }
    It 'an administrator, the web service is stopped: that is the first cause, with the reading as its reason' {
        $r = & $script:step -Service 'Stopped' -Site 'Unknown'
        $r.Bad.Count | Should -Be 1
        $r.Text | Should -Match 'the web service \(W3SVC\) is Stopped, so no web site of this server answers'
        [string]$r.Causes[0].Id | Should -Be 'service-down'
        (@($r.Causes[0].Because) -join ' ') | Should -Match 'read as stopped on the server in this run'
    }
    It 'an administrator, the web site runs: the port is blocked, and the server is not called stopped' {
        $r = & $script:step
        $r.Text | Should -Match "'Default Web Site' is Started"
        [string]$r.Causes[0].Id | Should -Be 'port-closed'
    }
    It 'a normal user, and no web port answers: the first cause says that a blocked port looks the same, and the blocked port is the second' {
        $r = & $script:step -Read $false
        [string]$r.Causes[0].Id | Should -Be 'service-down'
        [string]$r.Causes[0].Cause | Should -Match 'firewall'
        [string]$r.Causes[1].Id | Should -Be 'port-closed'
    }
    It 'without the network nothing is read' {
        (& $script:step -SkipNetwork).Reads | Should -Be 0
    }
}