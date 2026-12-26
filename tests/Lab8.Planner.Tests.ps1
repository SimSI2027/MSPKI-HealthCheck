# LAB-7, the planner on every PKI server of the lab: a CA's plan names the services on OTHER servers that work with it (MR-21), with steps to set
# them to the new server, their rollback and the CES delegation; the plan of a server without a CA uses what the run knows (the CA its services
# work with, the authentication types, the service name) and reads right without a CA. Shapes as in real results: the graph's "enrollsVia"
# relations, the CA's EnrollmentServers, the OCSP leads. example.test names only.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    . (Join-Path $PSScriptRoot 'MigrationFixture.ps1')
    $script:Step = { param($Plan, [string]$Id) @($Plan.Plans[0].Runbook.Steps | Where-Object { $_.Id -eq $Id })[0] }
    $script:HostE = { param([string]$Name, [string]$Ip) [pscustomobject]@{ Id = 'host:' + $Name; Type = 'Host'; Name = $Name; Properties = [pscustomobject]@{ Addresses = @($Ip); DnsLookup = 'Found' } } }
    # Three CES addresses on enroll01 and NDES on ndes01 work with Example Issuing CA (ca01); the Online Responder of its certificates is resp01.
    $script:Estate = {
        param([scriptblock]$More = $null)
        & $script:NewRun {
            param($r)
            $ca = $r.Inventory.EnterpriseCAs[0]
            $mk = { param($a, $n, $ro) [pscustomobject]@{ Priority = 1; AuthName = $a; RenewalOnly = $ro; KeyBasedRenewal = $ro; Url = ('https://enroll01.corp.example.test/Example%20Issuing%20CA_CES_{0}/service.svc/CES' -f $n) } }
            $ca | Add-Member -NotePropertyName EnrollmentServers -NotePropertyValue @((& $mk 'Kerberos' 'Kerberos' $false), (& $mk 'UserName' 'UsernamePassword' $false), (& $mk 'Certificate' 'Certificate' $true)) -Force
            $caId = 'ca:' + ([string]$ca.Config).ToLowerInvariant(); $rel = @()
            $r.Graph.Entities = @($r.Graph.Entities) + @((& $script:HostE 'enroll01.corp.example.test' '192.0.2.50'), (& $script:HostE 'ndes01.corp.example.test' '192.0.2.40'), (& $script:HostE 'resp01.corp.example.test' '192.0.2.60'))
            foreach ($s in $ca.EnrollmentServers) {
                $id = 'service:ces:endpoint:web:' + ($s.Url -replace '^https:', '').ToLowerInvariant()
                $r.Graph.Entities += [pscustomobject]@{ Id = $id; Type = 'Service'; Name = 'CES'; Properties = [pscustomobject]@{ Kind = 'CES'; Url = $s.Url; HostName = 'enroll01.corp.example.test' } }
                $rel += [pscustomobject]@{ From = $id; To = $caId; Type = 'enrollsVia' }
            }
            $r.Graph.Entities += [pscustomobject]@{ Id = 'service:ndes:ndes01.corp.example.test'; Type = 'Service'; Name = 'NDES'; Properties = [pscustomobject]@{ Kind = 'NDES'; Url = 'http://ndes01.corp.example.test/certsrv/mscep/mscep.dll'; HostName = 'ndes01.corp.example.test' } }
            $rel += [pscustomobject]@{ From = 'service:ndes:ndes01.corp.example.test'; To = $caId; Type = 'enrollsVia' }
            $r.Graph | Add-Member -NotePropertyName Relations -NotePropertyValue $rel -Force
            $r.Inventory.Leads = @($r.Inventory.Leads) + @([pscustomobject]@{ Kind = 'OCSP'; UrlType = 'Http'; Url = 'http://resp01.corp.example.test/ocsp'; Host = 'resp01.corp.example.test'; Sources = @('CA:Example Issuing CA:CertAiaOcspUrls') })
            if ($null -ne $More) { & $More $r }
        }
    }
    $script:CaPlan = & $script:Plan (& $script:Estate) 'ca01.corp.example.test' 'ca09.corp.example.test' 'Windows Server 2025'
    $script:NewCfg = 'ca09.corp.example.test\Example Issuing CA'; $script:OldCfg = 'ca01.corp.example.test\Example Issuing CA'
}

Describe 'A CA plan names the services on other servers that work with the CA' {
    It 'MR-21 is a prerequisite that names CES, NDES and the Online Responder with their servers, never a blocker' {
        $r = & $script:Rule $script:CaPlan 'MR-21'
        $r.Result | Should -Be 'Prerequisite'
        $r.Message | Should -Match 'enroll01\.corp\.example\.test'
        $r.Message | Should -Match 'ndes01\.corp\.example\.test'
        $r.Message | Should -Match 'resp01\.corp\.example\.test'
        @($r.Cases) | Should -Be @('CES', 'Delegation', 'NDES', 'OCSP')
        $script:CaPlan.Plans[0].Verdict.Overall | Should -Not -Be 'Blocked'
    }
    It 'has a step per service on that service''s own server, with the old and the new configuration string, a rollback and the delegation' {
        $ids = & $script:Steps $script:CaPlan
        foreach ($id in 'P-24', 'P-26', 'P-27', 'X-29', 'X-30', 'X-31', 'X-34', 'R-07', 'D-07') { $ids | Should -Contain $id }
        $ids | Should -Not -Contain 'X-35'
        $c = & $script:Step $script:CaPlan 'X-29'
        $c.MachineText | Should -Be 'enroll01.corp.example.test'
        $c.What | Should -Match 'Kerberos; UserName'
        $c.What | Should -Match 'Certificate with -RenewalOnly -AllowKeyBasedRenewal'
        $c.Command | Should -Match ([regex]::Escape('Uninstall-AdcsEnrollmentWebService -CAConfig "' + $script:OldCfg + '"'))
        $c.Command | Should -Match ([regex]::Escape('Install-AdcsEnrollmentWebService -CAConfig "' + $script:NewCfg + '"'))
        (& $script:Step $script:CaPlan 'X-30').MachineText | Should -Be 'ndes01.corp.example.test'
        (& $script:Step $script:CaPlan 'X-30').Command | Should -Match ([regex]::Escape($script:NewCfg))
        (& $script:Step $script:CaPlan 'X-31').MachineText | Should -Be 'resp01.corp.example.test'
        (& $script:Step $script:CaPlan 'X-34').What | Should -Match 'RPCSS/ca09\.corp\.example\.test'
        (& $script:Step $script:CaPlan 'R-07').ByHand | Should -Match ([regex]::Escape($script:OldCfg))
        foreach ($id in 'P-24', 'P-26', 'P-27', 'X-29', 'X-30', 'X-31', 'X-34', 'R-07', 'D-07') { $s = & $script:Step $script:CaPlan $id; @($s.Rights | Where-Object { $_.Right -and $_.Where }).Count | Should -BeGreaterThan 0 -Because $id; ('{0}{1}{2}{3}' -f $s.What, $s.Why, $s.Command, $s.ByHand) | Should -Not -Match '\{(if:|\w+\})' -Because $id }
    }
    It 'comes after the CA runs on its new server' {
        (& $script:Step $script:CaPlan 'X-29').Number | Should -BeGreaterThan (& $script:Step $script:CaPlan 'X-09').Number
        (& $script:Step $script:CaPlan 'X-29').Number | Should -BeLessThan (& $script:Step $script:CaPlan 'V-01').Number
    }
    It 'shows each service as a node of the Migration view, with its steps and its link to the CA' {
        $n = @($script:CaPlan.Plans[0].View.Nodes | Where-Object { $_.Id -eq 'role:ces:enroll01.corp.example.test' })[0]
        $n | Should -Not -BeNullOrEmpty
        @($n.Steps) | Should -Contain (& $script:Step $script:CaPlan 'X-29').Number
        @($n.Rules) | Should -Contain 'MR-21'
        @($script:CaPlan.Plans[0].View.Edges | Where-Object { $_.From -eq $n.Id -and $_.Type -eq 'enrollsThrough' }).Count | Should -Be 1
    }
    It 'a service on the CA''s own server is not a service on another server' {
        $p = & $script:Plan (& $script:Estate { param($r) foreach ($e in $r.Graph.Entities) { if ($e.Type -eq 'Service') { $e.Properties.HostName = 'ca01.corp.example.test' } }; $r.Inventory.Leads = @($r.Inventory.Leads | Where-Object { $_.Kind -ne 'OCSP' }) }) 'ca01.corp.example.test'
        (& $script:Rule $p 'MR-21').Result | Should -Be 'Info'
        (& $script:Steps $p) | Should -Not -Contain 'X-29'
    }
    It 'a CA that nothing works with, and an offline root, get no such step' {
        $p = & $script:Plan (& $script:Estate) 'ca02.corp.example.test'
        (& $script:Rule $p 'MR-21').Result | Should -Be 'Info'
        (& $script:Steps $p) | Should -Not -Contain 'P-24'
        $o = & $script:Plan (& $script:Estate) 'Example Root CA'
        (& $script:Rule $o 'MR-21').Result | Should -Be 'NotApplicable'
        (& $script:Steps $o) | Should -Not -Contain 'P-24'
    }
}

Describe 'The plan of a server without a CA fits that server' {
    BeforeAll {
        $script:CesPlan = & $script:Plan (& $script:Estate) 'enroll01.corp.example.test' 'enroll09.corp.example.test' 'Windows Server 2025'
        $script:NdesPlan = & $script:Plan (& $script:Estate) 'ndes01.corp.example.test' 'ndes09.corp.example.test' 'Windows Server 2025'
        $script:WebPlan = & $script:Plan (& $script:NewRun) 'web01.corp.example.test' 'web09.corp.example.test' 'Windows Server 2025'
        $script:Md = { param($P) InModuleScope MspkiHealthCheck -Parameters @{ P = $P } { param($P) ConvertTo-MspkiMigrationMarkdown -Plan $P } }
        $script:Html = { param($P) InModuleScope MspkiHealthCheck -Parameters @{ P = $P } { param($P) ConvertTo-MspkiMigrationHtml -Plan $P } }
    }
    It 'names the CA that the services work with and their authentication types' {
        $s = & $script:Step $script:CesPlan 'X-23'
        $s.Command | Should -Match ([regex]::Escape('-CAConfig "' + $script:OldCfg + '"'))
        $s.What | Should -Match 'Kerberos; UserName; Certificate with -RenewalOnly -AllowKeyBasedRenewal'
        (& $script:Step $script:NdesPlan 'X-25').Command | Should -Match ([regex]::Escape('-CAConfig "' + $script:OldCfg + '"'))
    }
    It 'makes the name in the enrolment addresses lead to the target, after the roles run there, with a rollback' {
        $s = & $script:Step $script:CesPlan 'X-32'
        $s.What | Should -Match 'enroll01\.corp\.example\.test'
        $s.Number | Should -BeGreaterThan (& $script:Step $script:CesPlan 'X-23').Number
        (& $script:Steps $script:CesPlan) | Should -Contain 'R-08'
        (& $script:Steps $script:NdesPlan) | Should -Not -Contain 'X-32'
    }
    It 'carries the NDES template names over' {
        (& $script:Step $script:NdesPlan 'P-25').What | Should -Match 'EncryptionTemplate'
        (& $script:Step $script:NdesPlan 'X-33').Number | Should -BeGreaterThan (& $script:Step $script:NdesPlan 'X-25').Number
        (& $script:Steps $script:CesPlan) | Should -Not -Contain 'X-33'
    }
    It 'removes only the roles that are there' {
        (& $script:Step $script:CesPlan 'D-20').Command | Should -Be 'Uninstall-AdcsEnrollmentWebService -AllEnrollmentServices'
        (& $script:Step $script:WebPlan 'D-20').Command | Should -Not -Match 'Uninstall-Adcs'
    }
    It 'says nothing about a CA key, a CA name or a setting that this server does not have' {
        foreach ($p in $script:CesPlan, $script:NdesPlan, $script:WebPlan) {
            (& $script:Step $p 'P-01').Expected | Should -Match ('lists ' + [regex]::Escape($p.Subject.Host))
            (& $script:Step $p 'S-01').Why | Should -Not -Match 'UNRESOLVED|MR-16'
            (& $script:Step $p 'S-02').Why | Should -Not -Match 'enterprise CA'
            $t = & $script:Md $p; $h = & $script:Html $p
            foreach ($x in $t, $h) {
                $x | Should -Match 'No CA runs on this server'
                $x | Should -Not -Match 'move the key and database'
                $x | Should -Match 'Nothing to do in this phase'
            }
        }
        (& $script:Md $script:CaPlan) | Should -Match 'move the key and database'
    }
    It 'warns that the plus sign of a delta CRL needs double escaping' {
        (& $script:Step $script:WebPlan 'X-27').Command | Should -Match 'allowDoubleEscaping'
    }
}

Describe 'A target or an account that does not fit' {
    It 'a target with an older Windows than the source is a prerequisite, the same or a newer one is not' {
        $r = & $script:Rule (& $script:Plan (& $script:Estate) 'ca01.corp.example.test' 'ca09.corp.example.test' 'Windows Server 2019') 'MR-16'
        $r.Result | Should -Be 'Prerequisite'
        $r.Message | Should -Match 'older than the Windows of this server \(Windows Server 2025\)'
        foreach ($os in 'Windows Server 2025', 'Windows Server 2028', '') { (& $script:Rule (& $script:Plan (& $script:Estate) 'ca01.corp.example.test' 'ca09.corp.example.test' $os) 'MR-16').Result | Should -Be 'Info' -Because "target '$os'" }
        $n = & $script:Plan (& $script:Estate { param($r) $r.Inventory.CaSettings = @() }) 'ca01.corp.example.test' 'ca09.corp.example.test' 'Windows Server 2019'
        (& $script:Rule $n 'MR-16').Result | Should -Be 'Info' -Because 'the Windows of the source was not read, so nothing is claimed'
    }
    It 'NDES with a group managed service account gets a command without a password prompt' {
        $gm = { param($r) $r.Graph.Entities += [pscustomobject]@{ Id = 'account:gmsa-ndes$'; Type = 'Account'; Name = 'gmsa-ndes$'; Properties = [pscustomobject]@{ SamAccountName = 'gmsa-ndes$'; Spns = @('HTTP/ndes01.corp.example.test') } }
            $r.Graph.Relations = @($r.Graph.Relations) + @([pscustomobject]@{ From = 'account:gmsa-ndes$'; To = 'host:ndes01.corp.example.test'; Type = 'identifies' }) }
        $c = (& $script:Step (& $script:Plan (& $script:Estate $gm) 'ndes01.corp.example.test') 'X-25').Command
        $c | Should -Match 'gmsa-ndes'
        $c | Should -Match '-ApplicationPoolIdentity'
        $c | Should -Not -Match 'Read-Host|ServiceAccountPassword'
    }
}
