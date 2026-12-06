# FIX-6 Part C (ROADMAP engine gap web-site-stopped, RP-24): a refused connection on the port of a CDP or AIA address is a stopped web
# site only with a second fact from this run: the same host, or an address it resolved to, accepted a connection on another port, so the
# computer is up and reachable and only that port has no listener. A timeout (a firewall drops), a refusal with no other port seen, and
# an OCSP or CES address stay symptoms (D23). The TCP probe records whether the connection was refused.
# FIX-7 V1-22: even with the second fact it is a fit, not a confirmation: the observation goes into the evidence, no cause is stamped.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:Run = {
        param([string]$Category = 'CDP', [bool]$Refused = $true, [string]$OtherKey = 'tcp|ca01.corp.example.test|135', [string]$OtherStatus = 'Pass', [string[]]$OtherAddresses = @(), [string]$Url = 'http://ca01.corp.example.test/CertEnroll/Example-CA.crl')
        InModuleScope MspkiHealthCheck -Parameters @{ C = $Category; R = $Refused; K = $OtherKey; S = $OtherStatus; A = $OtherAddresses; U = $Url } { param($C, $R, $K, $S, $A, $U)
            Reset-MspkiProbeCache
            $h = ([uri]$U).Host
            Set-MspkiProbeCacheEntry -Key ('dns|{0}' -f $h) -Value ([pscustomobject]@{ Status = 'Pass'; StatusCode = 'OK'; Addresses = @('192.0.2.10'); Error = '' })
            Set-MspkiProbeCacheEntry -Key ('tcp|{0}|80' -f $h) -Value ([pscustomobject]@{ Target = ('{0}:80' -f $h); Status = 'Fail'; StatusCode = 'TCP_FAIL'; Refused = $R; Error = 'No connection could be made because the target machine actively refused it' })
            if ($K) {
                $oh = ($K -split '\|')[1]
                if ($A.Count -gt 0) { Set-MspkiProbeCacheEntry -Key ('dns|{0}' -f $oh) -Value ([pscustomobject]@{ Status = 'Pass'; StatusCode = 'OK'; Addresses = $A; Error = '' }) }
                Set-MspkiProbeCacheEntry -Key $K -Value ([pscustomobject]@{ Target = ('{0}:{1}' -f $oh, ($K -split '\|')[2]); Status = $S; StatusCode = $(if ($S -eq 'Pass') { 'OK' } else { 'TIMEOUT' }); Error = '' })
            }
            $f = New-MspkiFinding -Stage 'Probe' -Category $C -Role 'CDPEndpoint' -Target $h -Endpoint $U -RelatedCA 'Example-CA' -Status 'Fail' -StatusCode 'TCP_FAIL' -Confidence 'Confirmed' `
                -Sources @('Cert:CDP') -Message ('CDP endpoint {0} does not accept connections on TCP 80.' -f $h)
            $n = Add-MspkiWebSiteStoppedCause -Findings @($f)
            [pscustomobject]@{ N = $n; Finding = $f; Causes = @(@($f.ConfirmedCauses) | Where-Object { $_ } | ForEach-Object { [string]$_.Cause }) }
        }
    }
}

Describe 'web-site-stopped: a refused port plus another port that accepted in this run (FIX-7 V1-22: an observation, no cause)' {
    It 'records the observation when the same host accepted another port (the RPC port of a CA host), with both facts in the evidence, and stamps no cause' {
        $r = & $script:Run
        $r.N | Should -Be 1
        @($r.Causes).Count | Should -Be 0
        $ev = (@($r.Finding.Evidence) -join ' ')
        $ev | Should -Match 'refused'
        $ev | Should -Match '135'
    }
    It 'records it when another host name that resolved to the same address accepted another port' {
        $r = & $script:Run -OtherKey 'tcp|pki-alias.corp.example.test|443' -OtherAddresses @('192.0.2.10')
        $r.N | Should -Be 1
        @($r.Causes).Count | Should -Be 0
    }
    It 'records nothing for a timeout, for a refusal with no other port seen, for another port that failed, or for another address' {
        @((& $script:Run -Refused $false).Causes).Count | Should -Be 0
        @((& $script:Run -OtherKey '').Causes).Count | Should -Be 0
        @((& $script:Run -OtherStatus 'Timeout').Causes).Count | Should -Be 0
        @((& $script:Run -OtherKey 'tcp|other.corp.example.test|443' -OtherAddresses @('192.0.2.99')).Causes).Count | Should -Be 0
    }
    It 'stamps nothing on an OCSP or CES address (the cause is about the site of the publication folder)' {
        @((& $script:Run -Category 'OCSP').Causes).Count | Should -Be 0
        @((& $script:Run -Category 'CES').Causes).Count | Should -Be 0
    }
}

Describe 'Test-MspkiTcpPort records a refused connection' {
    # Windows retries a refused connection for about two seconds before it reports it, so the time limit here is longer.
    It 'sets Refused on a port with no listener, and not on a port that accepts' {
        $l = New-Object System.Net.Sockets.TcpListener ([System.Net.IPAddress]::Loopback, 0)
        $l.Start()
        $open = ([System.Net.IPEndPoint]$l.LocalEndpoint).Port
        $l2 = New-Object System.Net.Sockets.TcpListener ([System.Net.IPAddress]::Loopback, 0)
        $l2.Start(); $closed = ([System.Net.IPEndPoint]$l2.LocalEndpoint).Port; $l2.Stop()
        try {
            $r = InModuleScope MspkiHealthCheck -Parameters @{ O = $open; C = $closed } { param($O, $C)
                Reset-MspkiProbeCache
                @((Test-MspkiTcpPort -HostName '127.0.0.1' -Port $O -TimeoutMs 2000), (Test-MspkiTcpPort -HostName '127.0.0.1' -Port $C -TimeoutMs 8000))
            }
            $r[0].Status | Should -Be 'Pass'
            $r[0].Refused | Should -BeFalse
            $r[1].StatusCode | Should -Be 'TCP_FAIL'
            $r[1].Refused | Should -BeTrue
        }
        finally { $l.Stop() }
    }
}
