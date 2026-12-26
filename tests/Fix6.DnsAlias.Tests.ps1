# FIX-6 Part C (ROADMAP engine gap dns-alias-missing, RP-03): a CDP or AIA address whose name did not resolve on this computer is a
# missing alias only when the DNS servers of this forest, asked directly, say the name does not exist and the name lies in a DNS domain of
# this forest. A lookup that fails on this computer alone, a name outside the forest, an answer that is not "no such name", and a run
# made with -SkipNetwork stamp nothing (D23).

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:Run = {
        param([string]$State = 'NoSuchName', [string]$Url = 'http://pki.corp.example.test/pki/Example-CA.crl', [string]$Category = 'CDP', [switch]$SkipNetwork, [string]$Code = 'DNS_FAIL')
        InModuleScope MspkiHealthCheck -Parameters @{ S = $State; U = $Url; C = $Category; K = [bool]$SkipNetwork; D = $Code } { param($S, $U, $C, $K, $D)
            $script:asked = New-Object System.Collections.ArrayList
            Mock Get-MspkiForestDnsAnswer { [void]$script:asked.Add($HostName); [pscustomobject]@{ HostName = $HostName; Zone = 'corp.example.test'; State = $S; Servers = @('dc01.corp.example.test'); Answers = @([pscustomobject]@{ Server = 'dc01.corp.example.test'; State = $S; Detail = 'NXDOMAIN (authoritative for corp.example.test)' }); Detail = 'asked dc01.corp.example.test' } }
            $inv = [pscustomobject]@{ AdContext = [pscustomobject]@{ DomainController = 'dc01.corp.example.test'; ForestDomains = @('corp.example.test') } }
            $h = ([uri]$U).Host
            $f = New-MspkiFinding -Stage 'Probe' -Category $C -Role 'CDPEndpoint' -Target $h -Endpoint $U -RelatedCA 'Example-CA' -Status 'Fail' -StatusCode $D -Confidence 'Referenced' `
                -Sources @('Cert:CDP') -Message ('CDP endpoint: {0} does not resolve in DNS (Unreachable).' -f $h)
            # A second address of the run names the same host, so a typing error in one address is ruled out (D114).
            $g = New-MspkiFinding -Stage 'Probe' -Category $C -Role 'CDPEndpoint' -Target $h -Endpoint ($U -replace '[^/]+$', 'Example-CA(1).crl') -Status 'Pass' -StatusCode 'OK' -Sources @('Cert:CDP') -Message 'x'
            $n = Add-MspkiDnsAliasMissingCause -Findings @($f, $g) -Inventory $inv -TimeoutSeconds 2 -SkipNetwork:$K
            [pscustomobject]@{ N = $n; Finding = $f; Asked = @($script:asked); Causes = @(@($f.ConfirmedCauses) | Where-Object { $_ } | ForEach-Object { [string]$_.Cause }) }
        }
    }
}

Describe 'dns-alias-missing: the forest''s own DNS servers say the name does not exist' {
    It 'stamps the cause, makes the finding Confirmed and keeps what the servers said' {
        $r = & $script:Run
        $r.N | Should -Be 1
        $r.Causes | Should -Be @('dns-alias-missing')
        $r.Finding.Confidence | Should -Be 'Confirmed'
        (@($r.Finding.ConfirmedCauses)[0].Evidence) | Should -Match 'dc01\.corp\.example\.test'
        ($r.Finding.Evidence -join "`n") | Should -Match 'NXDOMAIN'
    }
    It 'stamps nothing when the servers answer otherwise, or were not asked' {
        foreach ($s in 'Resolves', 'Mixed', 'NoAnswer', 'NotAsked') {
            $r = & $script:Run -State $s
            $r.Causes.Count | Should -Be 0 -Because $s
            $r.Finding.Confidence | Should -Be 'Referenced' -Because $s
        }
    }
    It 'asks nothing for a name outside the forest, with -SkipNetwork, for another failure or another kind of address' {
        $r = & $script:Run -Url 'http://pki.example.test/pki/Example-CA.crl'
        $r.Asked.Count | Should -Be 0; $r.Causes.Count | Should -Be 0
        $r = & $script:Run -SkipNetwork
        $r.Asked.Count | Should -Be 0; $r.Causes.Count | Should -Be 0
        $r = & $script:Run -Code 'TCP_FAIL'
        $r.Asked.Count | Should -Be 0
        $r = & $script:Run -Category 'OCSP'
        $r.Asked.Count | Should -Be 0
    }
    It 'asks once per name' {
        $r = InModuleScope MspkiHealthCheck {
            $script:asked = New-Object System.Collections.ArrayList
            Mock Get-MspkiForestDnsAnswer { [void]$script:asked.Add($HostName); [pscustomobject]@{ HostName = $HostName; State = 'NoSuchName'; Servers = @('dc01.corp.example.test'); Answers = @(); Detail = 'asked dc01.corp.example.test' } }
            $inv = [pscustomobject]@{ AdContext = [pscustomobject]@{ DomainController = 'dc01.corp.example.test'; ForestDomains = @('corp.example.test') } }
            $fs = foreach ($x in 'a.crl', 'b.crt') { New-MspkiFinding -Stage 'Probe' -Category $(if ($x -like '*.crl') { 'CDP' } else { 'AIA' }) -Target 'pki.corp.example.test' -Endpoint ('http://pki.corp.example.test/pki/' + $x) -Status 'Fail' -StatusCode 'DNS_FAIL' -Confidence 'Referenced' -Sources @('Cert:CDP') -Message 'does not resolve' }
            $n = Add-MspkiDnsAliasMissingCause -Findings @($fs) -Inventory $inv -TimeoutSeconds 2
            [pscustomobject]@{ N = $n; Asked = @($script:asked) }
        }
        $r.N | Should -Be 2
        $r.Asked.Count | Should -Be 1
    }
}
