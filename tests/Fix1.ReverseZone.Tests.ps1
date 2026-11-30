# FIX-1 item 2.4 (PD-7): "no reverse zone" is said only with evidence for it; otherwise the missing PTR records are reported as before.
# The lab shape (generic names): five PKI hosts in one subnet had no PTR record because the DNS server held no reverse lookup zone for
# that subnet. The product reported five separate findings and never the common cause. Evidence that is available in-box: a DNS query
# for the SOA record of the reverse zone names of the subnet (/24, /16, /8): "name does not exist" for all three = no such zone.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force

    # Runs the identity stage for three hosts of one subnet that have no PTR record. $Zone says what the DNS server answers for the
    # SOA queries: 'None' (name does not exist at every level), 'Exists' (the /24 zone answers), 'Unknown' (the queries time out).
    $script:Run = {
        param([string]$Zone, [string[]]$Hosts = @('root-ca01.corp.example.test', 'sub-ca01.corp.example.test', 'ndes01.corp.example.test'))
        InModuleScope MspkiHealthCheck -Parameters @{ Zone = $Zone; Hosts = $Hosts } {
            param($Zone, $Hosts)
            [void](Initialize-MspkiRun); Reset-MspkiProbeCache; Reset-MspkiEntityGraph
            $script:Fix1Zone = $Zone; $script:Fix1Hosts = $Hosts; $script:Fix1SoaAsked = New-Object System.Collections.ArrayList
            foreach ($h in $Hosts) { [void](Add-MspkiHostEntity -HostName $h) }
            Mock Resolve-MspkiDnsIdentity {
                $i = 10
                foreach ($h in $HostName) {
                    $i++
                    [pscustomobject]@{ Target = $h; QueryName = $h; Chain = @($h); A = @("192.0.2.$i"); AAAA = @(); Lookup = 'Found'; Method = 'DnsClient'; Error = ''; FromCache = $false
                        Ptr = @([pscustomobject]@{ Address = "192.0.2.$i"; Lookup = 'NoRecord'; Names = @(); Error = '' }) }
                }
            }
            # The only time-limited script the stage may start here is the reverse-zone query: zone names in, one state per zone out.
            Mock Invoke-MspkiTimeLimitedScript {
                $zones = @($ArgumentList[0])
                foreach ($z in $zones) { [void]$script:Fix1SoaAsked.Add([string]$z) }
                if ($script:Fix1Zone -eq 'Unknown') { return [pscustomobject]@{ Completed = $false; TimedOut = $true; ElapsedMs = 9000; Errors = @(); Output = @() } }
                $out = foreach ($z in $zones) {
                    if ($script:Fix1Zone -eq 'Exists' -and $z -eq '2.0.192.in-addr.arpa') { @{ Zone = $z; State = 'Exists'; SoaName = $z; ErrorCode = 0; Error = '' } }
                    else { @{ Zone = $z; State = 'NameError'; SoaName = ''; ErrorCode = 9003; Error = 'DNS name does not exist' } }
                }
                [pscustomobject]@{ Completed = $true; TimedOut = $false; ElapsedMs = 20; Errors = @(); Output = @($out) }
            }
            $f = @(Invoke-MspkiEndpointIdentityAnalysis -Inventory ([pscustomobject]@{ AdContext = $null; EnterpriseCAs = @() }) -TimeoutSeconds 3)
            [pscustomobject]@{ Findings = $f; Asked = @($script:Fix1SoaAsked) }
        }
    }
    $script:PtrOf = { param($r) @($r.Findings | Where-Object { $_.Category -eq 'Identity' -and $_.StatusCode -eq 'NOT_CONFIGURED' }) }
}

Describe 'Item 2.4 (PD-7): missing PTR records and the reverse lookup zone' {
    It 'states the common cause once when the DNS server has no reverse zone for the subnet: one finding that names the subnet, the hosts and the evidence' {
        $r = & $script:Run 'None'
        $p = @(& $script:PtrOf $r)
        $p.Count | Should -Be 1 -Because 'three hosts, one cause'
        $p[0].Status | Should -Be 'Information'
        $p[0].Confidence | Should -Be 'Confirmed'
        $p[0].Message | Should -Match 'no reverse lookup zone'
        $p[0].Message | Should -Match '192\.0\.2\.'
        foreach ($h in 'root-ca01', 'sub-ca01', 'ndes01') { $p[0].Message | Should -Match $h }
        $ev = (@($p[0].Evidence) -join "`n")
        $ev | Should -Match '2\.0\.192\.in-addr\.arpa'
        $ev | Should -Match '0\.192\.in-addr\.arpa'
        $ev | Should -Match '192\.in-addr\.arpa'
        $ev | Should -Match 'does not exist'
        @($p[0].EntityIds).Count | Should -Be 3
        $p[0].Target | Should -Match '192\.0\.2'
    }

    It 'asks only for the reverse zone names of subnets that have a host without a PTR record (three names per subnet, once)' {
        $r = & $script:Run 'None'
        @($r.Asked | Sort-Object) | Should -Be @('0.192.in-addr.arpa', '192.in-addr.arpa', '2.0.192.in-addr.arpa')
    }

    It 'reports the missing PTR records per host, as before, when the reverse zone exists (only the records are missing)' {
        $r = & $script:Run 'Exists'
        $p = @(& $script:PtrOf $r)
        $p.Count | Should -Be 3
        foreach ($f in $p) { $f.Message | Should -Match '^No reverse DNS \(PTR\) record for ' ; $f.Message | Should -Not -Match 'no reverse lookup zone' }
        (@($p[0].Evidence) -join "`n") | Should -Match 'reverse lookup zone 2\.0\.192\.in-addr\.arpa exists'
    }

    It 'reports the missing PTR records per host, as before, and claims nothing about the zone when the question got no answer' {
        $r = & $script:Run 'Unknown'
        $p = @(& $script:PtrOf $r)
        $p.Count | Should -Be 3
        foreach ($f in $p) { ($f.Message + ' ' + (@($f.Evidence) -join ' ')) | Should -Not -Match 'no reverse lookup zone' }
    }

    It 'gives the zone finding its own topic with the repair as an action for the DNS owner' {
        $r = & $script:Run 'None'
        $d = Get-MspkiFindingDiagnosis -Finding @(& $script:PtrOf $r)[0]
        $d.Topic | Should -Be 'REVERSE_ZONE_MISSING'
        (@($d.Causes | ForEach-Object { $_.Fix }) -join ' ') | Should -Match 'reverse lookup zone'
        @($d.Causes)[0].FixOwner | Should -Match 'DNS'
    }

    It 'is not asked at all with -SkipNetwork' {
        $n = InModuleScope MspkiHealthCheck {
            [void](Initialize-MspkiRun); Reset-MspkiProbeCache; Reset-MspkiEntityGraph
            [void](Add-MspkiHostEntity -HostName 'root-ca01.corp.example.test')
            Mock Invoke-MspkiTimeLimitedScript { throw 'no DNS query with -SkipNetwork' }
            Mock Resolve-MspkiDnsIdentity { throw 'no DNS query with -SkipNetwork' }
            @(Invoke-MspkiEndpointIdentityAnalysis -Inventory ([pscustomobject]@{ AdContext = $null; EnterpriseCAs = @() }) -TimeoutSeconds 3 -SkipNetwork).Count
        }
        $n | Should -BeGreaterOrEqual 0
    }
}
