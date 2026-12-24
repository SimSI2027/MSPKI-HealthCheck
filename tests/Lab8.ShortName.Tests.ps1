# Seen in the lab: run on a server of the other domain of the forest, the product said that the short name in a web server's certificate "has no DNS record" and blamed an alias that was never
# created. Windows finds a short name only together with a DNS suffix; the same certificate holds the full name, and that one has its record.
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:San = {
        param([string[]]$Names, [string[]]$Missing = @())
        InModuleScope MspkiHealthCheck -Parameters @{ Names = $Names; Missing = $Missing } {
            param($Names, $Missing)
            $dns = @{}; foreach ($n in $Names) { $r = New-MspkiProbeResult -Probe 'DNS' -Target $n; if ($Missing -contains $n) { $r.Status = 'Fail'; $r.StatusCode = 'DNS_FAIL'; $r.Error = 'No such host is known' } else { $r.Status = 'Pass'; $r.StatusCode = 'OK'; $r.Addresses = @('192.0.2.50') }; $dns[$n] = $r }
            @(Test-MspkiSanDnsName -Subject 'CN=web01.corp.example.test' -Thumbprint ('A' * 40) -Where 'served by web01.corp.example.test:443' -Names $Names -Dns $dns -ForestDomains @('corp.example.test', 'child.example.test') | ForEach-Object { $_ })
        }
    }
}
Describe 'a short name in a certificate, seen from another domain' {
    It 'is covered by the full name beside it, when that name has its record' {
        $f = @(& $script:San -Names 'web01.corp.example.test', 'web01' -Missing 'web01')
        "$($f.Count) $($f[0].Status)" | Should -Be '1 Pass'; ($f[0].Evidence -join "`n") | Should -Match 'web01: a short name.*web01\.corp\.example\.test'
    }
    It 'is still a warning when <Case>' -TestCases @(
        @{ Case = 'the full name has no record either'; Names = @('web01.corp.example.test', 'web01'); Missing = @('web01.corp.example.test', 'web01'); Count = 2 }
        @{ Case = 'the certificate holds no full form of it'; Names = @('web02.corp.example.test', 'web01'); Missing = @('web01'); Count = 1 }
        @{ Case = 'it is a full name without a record'; Names = @('web01.corp.example.test', 'pki.corp.example.test'); Missing = @('pki.corp.example.test'); Count = 1 }
    ) { param($Names, $Missing, $Count) $f = @(& $script:San -Names $Names -Missing $Missing); @($f | Where-Object { $_.Status -eq 'Warning' }).Count | Should -Be $Count; @($f | Where-Object { $_.Status -eq 'Pass' }).Count | Should -Be 0 }
}