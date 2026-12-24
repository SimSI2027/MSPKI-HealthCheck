# Seen in the lab: the address of an enrollment web service was a second DNS record of a server with another computer name. Remote management answers only to the computer's own name, so an
# administrator's run could not read the web server and named the wrong cause for a blocked port.
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:Target = {
        param([string[]]$Computers = @('web07.corp.example.test'), [string]$Reverse = 'web07.corp.example.test', [string[]]$Forward = @('192.0.2.30'), [string]$HostName = 'enroll.corp.example.test', [string]$Server = 'dc01.corp.example.test', [bool]$Visible = $true)
        InModuleScope MspkiHealthCheck -Parameters @{ Computers = $Computers; Reverse = $Reverse; Forward = $Forward; HostName = $HostName; Server = $Server; Visible = $Visible } {
            param($Computers, $Reverse, $Forward, $HostName, $Server, $Visible)
            Reset-MspkiProbeCache
            $script:lab8Known = $Computers; $script:lab8Rev = $Reverse; $script:lab8Fwd = $Forward; $script:lab8Visible = $Visible; $script:lab8Asked = 0
            Mock Resolve-MspkiDnsEntry {
                $r = New-MspkiProbeResult -Probe 'DNS' -Target $HostName; $r.Status = 'Pass'; $r.StatusCode = 'OK'
                if ($HostName -eq '192.0.2.30') { $r.CanonicalName = $script:lab8Rev; $r.Addresses = $script:lab8Fwd } else { $r.CanonicalName = $HostName; $r.Addresses = @('192.0.2.30') }
                $r
            }
            Mock Get-MspkiLdapObject {
                $script:lab8Asked++
                if (-not $script:lab8Visible) { return @() }
                @(@($script:lab8Known) + 'dc01.corp.example.test' | Where-Object { $Filter -like "*dNSHostName=$_)*" } | ForEach-Object { @{ distinguishedname = @("CN=$($_.Split('.')[0]),CN=Computers,DC=corp,DC=example,DC=test") } })
            }
            $a = @{ HostName = $HostName; ForestDomains = @('corp.example.test') }; if ((Get-Command Get-MspkiWebHostReadTarget).Parameters.ContainsKey('DomainController')) { $a.DomainController = $Server }
            $one = Get-MspkiWebHostReadTarget @a; $first = $script:lab8Asked; $null = Get-MspkiWebHostReadTarget @a
            [pscustomobject]@{ HostName = $one.HostName; Allowed = $one.Allowed; Asked = $first; AskedAgain = $script:lab8Asked - $first }
        }
    }
}
Describe 'the computer behind a web address' {
    It 'is read under its own name when the address is a second DNS record' { $r = & $script:Target; $r.HostName | Should -Be 'web07.corp.example.test'; $r.Allowed | Should -BeTrue }
    It 'the directory is asked once per run' { $r = & $script:Target; $r.Asked | Should -BeGreaterThan 0; $r.AskedAgain | Should -Be 0 }
    It 'a name with a computer account of its own is used as it is' { (& $script:Target -Computers 'enroll.corp.example.test', 'web07.corp.example.test').HostName | Should -Be 'enroll.corp.example.test' }
    It '<Case>: the address name stays' -TestCases @(
        @{ Case = 'the other name does not lead back to the address'; A = @{ Forward = @('192.0.2.77') } }
        @{ Case = 'the other name has no computer account'; A = @{ Computers = @() } }
        @{ Case = 'the other name is outside the forest'; A = @{ Reverse = 'web07.partner.example.test'; Computers = @('web07.partner.example.test') } }
        @{ Case = 'the other name is a short name'; A = @{ Reverse = 'web07'; Computers = @('web07') } }
        @{ Case = 'the address has no reverse record'; A = @{ Reverse = '192.0.2.30' } }
        @{ Case = 'this account cannot see computer accounts'; A = @{ Visible = $false } }
        @{ Case = 'no domain controller is selected'; A = @{ Server = '' } }
    ) { param($A) (& $script:Target @A).HostName | Should -Be 'enroll.corp.example.test' }
    It 'the check of a silent web address hands the domain controller over' {
        InModuleScope MspkiHealthCheck {
            Reset-MspkiProbeCache; Reset-MspkiLeadRegistry; $script:lab8Dc = ''; $null = Add-MspkiLead -Url 'https://enroll.corp.example.test/x/service.svc/CES' -Kind 'CES' -Source 'AD' -Trust 'Authoritative'
            Mock Get-MspkiWebHostReadTarget { $script:lab8Dc = $DomainController; [pscustomobject]@{ HostName = $HostName; Local = $false; Allowed = $false; Why = ''; Addresses = @() } }
            Mock Test-MspkiTcpPort { $r = New-MspkiProbeResult -Probe 'TCP' -Target $HostName; $r.Status = 'Timeout'; $r.StatusCode = 'TIMEOUT'; $r }
            $f = New-MspkiFinding -Stage 'Probe' -Category 'CES' -Target 'Example-Sub-CA' -Endpoint 'https://enroll.corp.example.test/x/service.svc/CES' -Status 'Fail' -StatusCode 'TIMEOUT' -Severity 'Medium' -Message 'enroll.corp.example.test does not accept connections on TCP 443 (Unreachable).' -Sources @('AD') -Confidence 'Referenced'
            $null = Add-MspkiWebSiteStateEvidence -Findings @($f) -Inventory ([pscustomobject]@{ AdContext = [pscustomobject]@{ ForestDomains = @('corp.example.test'); DomainController = 'dc01.corp.example.test' }; EnterpriseCAs = @() }) -TimeoutSeconds 1
            $script:lab8Dc | Should -Be 'dc01.corp.example.test'
        }
    }
}