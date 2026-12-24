# Seen in the lab with a name server that answers only after seven seconds: a watched address was reported as "no answer on port 443 in time", although that port was never asked.
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:Watch = {
        param([string]$Dns, [string]$Address = 'https://portal.example.test/')
        InModuleScope MspkiHealthCheck -Parameters @{ Dns = $Dns; Address = $Address } {
            param($Dns, $Address)
            Reset-MspkiProbeCache; $script:lab8Dns = $Dns; $script:lab8Port = 0; $script:lab8Name = 0
            Mock Resolve-MspkiDnsName { $script:lab8Name++; $r = New-MspkiProbeResult -Probe 'DNS' -Target $HostName; $r.Status = $script:lab8Dns; $r.StatusCode = $(if ($script:lab8Dns -eq 'Pass') { 'OK' } else { 'TIMEOUT' }); if ($script:lab8Dns -ne 'Pass') { $r.Error = 'No DNS answer within 5000 ms.' } else { $r.Addresses = @('192.0.2.40') }; $r }
            Mock Test-MspkiTcpPort { $script:lab8Port++; $r = New-MspkiProbeResult -Probe 'TCP' -Target $HostName; $r.Status = 'Timeout'; $r.StatusCode = 'TIMEOUT'; $r.Error = 'No TCP connection within 5000 ms.'; $r }
            $o = Invoke-MspkiWatchListAnalysis -Address $Address -Thresholds (Get-MspkiThreshold) -TimeoutSeconds 5
            [pscustomobject]@{ Finding = @($o.Findings)[0]; Port = $script:lab8Port; Name = $script:lab8Name }
        }
    }
}
Describe 'a watched address behind a slow name server' {
    It 'says that the name server was too slow, and does not blame the port' {
        $r = & $script:Watch -Dns 'Timeout'
        "$($r.Finding.Status) $($r.Finding.StatusCode)" | Should -Be 'Warning TIMEOUT'
        $r.Finding.Message | Should -Match 'the name server did not answer for portal\.example\.test in time'; $r.Finding.Message | Should -Not -Match 'port 443'
        $r.Finding.DnsStatus | Should -Be 'Timeout'; $r.Port | Should -Be 0
    }
    It 'a silent port is still a silent port' { $r = & $script:Watch -Dns 'Pass'; $r.Finding.Message | Should -Match 'no answer on port 443 in time'; $r.Port | Should -Be 1 }
}