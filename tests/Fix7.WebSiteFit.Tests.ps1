# FIX-7 V1-22: "port 80 refused while another port of the same address accepted" fits a stopped web site, but no IIS, a binding moved to
# another port and a role moved to another computer look the same. The run cannot read the site's state (it reads no IIS setting on any
# host, D11 covers CA-side settings on proven CA hosts only), so the cause web-site-stopped is no longer stamped (D23): the observation
# stays in the evidence, named as a fit with its other readings, and RP-24 is not offered from it. Fails on the old behaviour.
# FIX-8 (D31): the site's state may now be read on the web server (tests/Fix8.IisRead.Tests.ps1); the fit alone still confirms nothing.
# Example names only (example.test).

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:Run = {
        param([string]$OtherKey = 'tcp|ca01.corp.example.test|135')
        InModuleScope MspkiHealthCheck -Parameters @{ K = $OtherKey } { param($K)
            Reset-MspkiProbeCache
            $h = 'ca01.corp.example.test'; $u = 'http://ca01.corp.example.test/CertEnroll/Example-CA.crl'
            Set-MspkiProbeCacheEntry -Key ('dns|{0}' -f $h) -Value ([pscustomobject]@{ Status = 'Pass'; StatusCode = 'OK'; Addresses = @('192.0.2.10'); Error = '' })
            Set-MspkiProbeCacheEntry -Key ('tcp|{0}|80' -f $h) -Value ([pscustomobject]@{ Target = ('{0}:80' -f $h); Status = 'Fail'; StatusCode = 'TCP_FAIL'; Refused = $true; Error = 'refused' })
            if ($K) { $oh = ($K -split '\|')[1]; Set-MspkiProbeCacheEntry -Key $K -Value ([pscustomobject]@{ Target = ('{0}:{1}' -f $oh, ($K -split '\|')[2]); Status = 'Pass'; StatusCode = 'OK'; Error = '' }) }
            $f = New-MspkiFinding -Stage 'Probe' -Category 'CDP' -Role 'CDPEndpoint' -Target $h -Endpoint $u -RelatedCA 'Example-CA' -Status 'Fail' -StatusCode 'TCP_FAIL' -Confidence 'Confirmed' `
                -Sources @('Cert:CDP') -Message ('CDP endpoint {0} does not accept connections on TCP 80.' -f $h)
            $n = Add-MspkiWebSiteStoppedCause -Findings @($f)
            $views = @(Get-MspkiFixScriptView -Finding $f | Where-Object { $null -ne $_ })
            [pscustomobject]@{ N = $n; Finding = $f; Causes = @(@($f.ConfirmedCauses) | Where-Object { $_ } | ForEach-Object { [string]$_.Cause }); Views = $views }
        }
    }
}

Describe 'V1-22: a refused web port is a fit for a stopped site, not a confirmation' {
    It 'stamps no web-site-stopped cause, even with another port of the same host accepted' {
        $r = & $script:Run
        @($r.Causes).Count | Should -Be 0
        @($r.Causes) | Should -Not -Contain 'web-site-stopped'
    }
    It 'keeps the observation in the evidence and names the other readings' {
        $r = & $script:Run
        $ev = (@($r.Finding.Evidence) -join "`n")
        $ev | Should -Match 'refused the connection on TCP 80'
        $ev | Should -Match 'accepted a connection on TCP 135'
        $ev | Should -Match 'no web server'
        $ev | Should -Match 'another port'
        $ev | Should -Match 'another computer'
        $ev | Should -Match 'confirms no cause'
    }
    It 'offers no fix script (RP-24) for it' {
        $r = & $script:Run
        @($r.Views | Where-Object { [string]$_.Id -eq 'RP-24' }).Count | Should -Be 0
    }
    It 'adds nothing when no other port of the host was seen' {
        $r = & $script:Run -OtherKey ''
        $r.N | Should -Be 0
        (@($r.Finding.Evidence) -join "`n") | Should -Not -Match 'accepted a connection'
    }
}
