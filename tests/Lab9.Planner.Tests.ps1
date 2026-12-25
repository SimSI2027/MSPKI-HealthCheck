# LAB-9: more of what the real move of a CA showed (docs\LAB-9.md): services behind an alias with an address record of its own, the comparison of the
# runs before and after, a page that said "everything was read", and a CA that is gone but was still counted under its root.
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    . (Join-Path $PSScriptRoot 'MigrationFixture.ps1')
    foreach ($f in 'GuiModel.ps1', 'GuiView.ps1', 'GuiMigration.ps1') { . (Join-Path $script:RepoRoot ('src\Gui\' + $f)) }
    # As in the lab: CES and CEP on the CA's server belong to ANOTHER CA; their address uses an alias that has an address record of its own.
    $script:Ces = 'https://enroll.corp.example.test/Example%20Other%20CA_CES_Kerberos/service.svc/CES'
    $script:Alias = { param($r)
        $r.Graph.Entities = @($r.Graph.Entities) + @(
            [pscustomobject]@{ Id = 'host:enroll.corp.example.test'; Type = 'Host'; Name = 'enroll.corp.example.test'; Properties = [pscustomobject]@{ Addresses = @('192.0.2.11'); DnsLookup = 'Found' } }
            [pscustomobject]@{ Id = 'service:ces:other'; Type = 'Service'; Name = 'CES'; Properties = [pscustomobject]@{ Kind = 'CES'; Url = $script:Ces } })
        $r.Graph | Add-Member -NotePropertyName Relations -NotePropertyValue @([pscustomobject]@{ Type = 'enrollsVia'; From = 'service:ces:other'; To = 'ca:ca02.corp.example.test\Example Other CA' }) -Force
        $r.Inventory.EnterpriseCAs[1] | Add-Member -NotePropertyName EnrollmentServers -NotePropertyValue @([pscustomobject]@{ Url = $script:Ces; AuthName = 'Kerberos'; RenewalOnly = $false; KeyBasedRenewal = $false })
        $r.Inventory | Add-Member -NotePropertyName MigrationIis -NotePropertyValue @([pscustomobject]@{ HostName = 'ca01.corp.example.test'; Read = $true; Sites = @([pscustomobject]@{ Name = 'Default Web Site'; State = 'Started'; Apps = @([pscustomobject]@{ Path = '/Example Other CA_CES_Kerberos'; Pool = 'WSEnrollmentServer' }) }) }) -Force }
}
Describe 'enrolment services behind an alias that has an address record of its own' {
    It 'their addresses, their CA and their sign-in type are in the plan when IIS on this server shows them' {
        $p = & $script:Plan (& $script:NewRun $script:Alias) 'ca01.corp.example.test' 'ca03.corp.example.test'
        $s = @($p.Plans[0].Runbook.Steps | Where-Object Id -eq 'X-23')[0]
        $s.What | Should -Match ([regex]::Escape($script:Ces)); $s.What | Should -Match 'Kerberos'; $s.What | Should -Not -Match 'UNRESOLVED'
        $s.Command | Should -Match ([regex]::Escape('-CAConfig "ca02.corp.example.test\Example Other CA"'))
        ($s.What + ' ' + $s.Why) | Should -Match 'belong to another CA: Example Other CA'
    }
    It 'services of this server''s own CA are not called another CA''s' {
        $p = & $script:Plan (& $script:NewRun { param($r) & $script:Alias $r; $r.Graph.Relations[0].To = 'ca:ca01.corp.example.test\Example Issuing CA' }) 'ca01.corp.example.test' 'ca03.corp.example.test'
        $s = @($p.Plans[0].Runbook.Steps | Where-Object Id -eq 'X-23')[0]
        ($s.What + $s.Why) | Should -Not -Match 'another CA:'
    }
    It 'an alias with the same address alone proves nothing: without the IIS read its services are not put on this server' {
        $p = & $script:Plan (& $script:NewRun { param($r) & $script:Alias $r; $r.Inventory.MigrationIis = @() }) 'ca01.corp.example.test' 'ca03.corp.example.test'
        @($p.Plans[0].Runbook.Steps | Where-Object Id -eq 'X-23').Count | Should -Be 0
    }
}
Describe 'before and after' {
    It 'the directory folder that is named after the new server is an expected change; a CA that still has only the old one is not known' {
        $moved = & $script:NewRun { param($r)
            $r.Inventory.EnterpriseCAs[0].DnsHostName = 'ca03.corp.example.test'; $r.Inventory.EnterpriseCAs[0].Config = 'ca03.corp.example.test\Example Issuing CA'; $r.Inventory.Hierarchy.Hierarchies[0].Nodes[1].Host = 'ca03.corp.example.test'
            $r.Inventory.CdpObjects = @([pscustomobject]@{ CAName = 'Example Issuing CA'; HostName = 'CA01'; KeyIndex = 0 }, [pscustomobject]@{ CAName = 'Example Issuing CA'; HostName = 'CA03'; KeyIndex = 0 }) }
        $cmp = { param($A) $c = InModuleScope MspkiHealthCheck -Parameters @{ B = (& $script:NewRun); A = $A } { param($B, $A) Compare-MspkiMigrationRun -Before $B -After $A -CAName 'Example Issuing CA' }; @($c.Items | Where-Object Check -like 'CDP host containers*')[0] }
        $i = & $cmp $moved; $i.Result | Should -Be 'Moved'; $i.Ok | Should -BeTrue; $i.Detail | Should -Not -Match 'MR-\d'
        $moved.Inventory.CdpObjects = @($moved.Inventory.CdpObjects[0]); (& $cmp $moved).Ok | Should -BeNullOrEmpty
    }
}
Describe 'what was read' {
    It 'the page does not say that everything was read when steps still have a value to fill in' {
        $p = & $script:Plan (& $script:NewRun $script:Alias) 'ca01.corp.example.test'
        $src = [IO.File]::ReadAllText((Join-Path $script:RepoRoot 'src\Gui\GuiMigration.ps1'))
        $src | Should -Not -Match 'Everything the planner looks at was read'
        Get-MspkiGuiMigrationAllReadText -FillCount 3 | Should -Be 'All the planned reads of this server worked. 3 steps still have a value that this run could not find: each is marked in the runbook.'
        Get-MspkiGuiMigrationAllReadText -FillCount 0 | Should -Be 'All the planned reads of this server worked.'
    }
}
Describe 'the policy web service (CEP), which only the web server itself shows' {
    It 'is said to be not known when the web server was not read, with the right that unlocks it, and the verdict stays; "none" only when it was read' {
        $n = & $script:Rule (& $script:Plan (& $script:NewRun)) 'MR-09'
        $n.Result | Should -Be 'Info'; $n.Message | Should -Match 'CEP\) runs here is not known'; $n.Message | Should -Match 'local Administrators on ca01\.corp\.example\.test'
        $read = & $script:Rule (& $script:Plan (& $script:NewRun { param($r) $r.Inventory | Add-Member -NotePropertyName MigrationIis -NotePropertyValue @([pscustomobject]@{ HostName = 'ca01.corp.example.test'; Read = $true; Sites = @([pscustomobject]@{ Name = 'Default Web Site'; State = 'Started'; Apps = @() }) }) -Force })) 'MR-09'
        $read.Result | Should -Be 'NotApplicable'
    }
}
Describe 'a CA host that refuses an ordinary account' {
    It 'the first check is the quick one: the group members decide between the two DCOM causes' {
        $kb = Import-PowerShellDataFile -LiteralPath (Join-Path $script:RepoRoot 'src\Knowledge\Diagnosis.Topics.Directory.psd1')
        $topic = $null; foreach ($k in $kb.Keys) { if ($kb[$k] -is [hashtable] -and $kb[$k].ContainsKey('RPC_ACCESS_DENIED')) { $topic = $kb[$k]['RPC_ACCESS_DENIED'] } }
        if ($null -eq $topic) { $topic = $kb['RPC_ACCESS_DENIED'] }
        $first = @($topic.Causes)[0]; $first.Id | Should -Be 'com-security-limits'
        @($first.Confirm)[0] | Should -Match 'lusrmgr\.msc.*Authenticated Users'; @($first.Confirm)[0] | Should -Match 'next cause'
    }
}
