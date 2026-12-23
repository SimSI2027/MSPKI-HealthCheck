# FIX-4 of 2026-12-14 (CHECK-4 C4-05; owner decision D105): the order in which the migration runbook removes or replaces a role follows
# Microsoft's published guide (https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/migrate-certification-authority):
# the CA role is removed from the old server before it is installed on the new one, or, when it stays, Certificate Services is disabled and the old
# server is off before the installation, and the role is never removed from it afterwards (that deletes what the new CA needs in the directory).
# Read from real plans (the planner over the shared synthetic run), not from the data file alone.
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    . (Join-Path $PSScriptRoot 'MigrationFixture.ps1')
    $script:Guide = 'https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/migrate-certification-authority'
    $script:Url = [regex]::Escape($script:Guide)
    $script:Plans = [ordered]@{
        'enterprise CA' = @((& $script:Plan (& $script:NewRun)).Plans[0].Runbook.Steps)
        'offline root'  = @((& $script:Plan (& $script:NewRun) 'Example Root CA').Plans[0].Runbook.Steps)
        'CA with other roles' = @((& $script:Plan (& $script:NewRun { param($r) $r.Graph.Entities = @($r.Graph.Entities) + [pscustomobject]@{ Id = 'service:ocsp:ca01'; Type = 'Service'; Name = 'OCSP'; Properties = [pscustomobject]@{ Kind = 'OCSP'; Url = 'http://ca01.corp.example.test/ocsp'; HostName = 'ca01.corp.example.test' } } })).Plans[0].Runbook.Steps)
    }
    $script:At = { param($Steps, [string]$Id) $s = @($Steps | Where-Object Id -eq $Id)[0]; if ($null -eq $s) { 0 } else { [int]$s.Number } }
    $script:InstallAt = { param($Steps) @($Steps | Where-Object { $_.Command -match '(?i)\bInstall-AdcsCertificationAuthority\b' } | ForEach-Object { [int]$_.Number })[0] }
}

Describe 'C4-05: the CA role and Microsoft''s order' {
    It 'no step after the installation on the target removes the CA role from the source (the old order did, in D-02)' {
        foreach ($k in $script:Plans.Keys) {
            $steps = $script:Plans[$k]; $install = & $script:InstallAt $steps
            $install | Should -BeGreaterThan 0 -Because $k
            foreach ($s in @($steps | Where-Object { [int]$_.Number -gt $install -and $_.Machine -eq 'Source' })) {
                $s.Command | Should -Not -Match '(?i)Uninstall-AdcsCertificationAuthority|(Uninstall|Remove)-WindowsFeature[^;]*ADCS-Cert-Authority' -Because ('{0}: {1}' -f $k, $s.Id)
                $s.What | Should -Not -Match '(?i)^\s*(uninstall|remove) the (CA|certification authority) role' -Because ('{0}: {1}' -f $k, $s.Id)
            }
        }
    }
    It 'before the installation on the target the old CA is stopped and disabled, and the old server is off' {
        foreach ($k in $script:Plans.Keys) {
            $steps = $script:Plans[$k]; $install = & $script:InstallAt $steps
            $stop = @($steps | Where-Object { $_.Machine -eq 'Source' -and $_.Phase -eq 'Cutover' -and $_.Command -match 'Set-Service CertSvc -StartupType Disabled' })
            $off = @($steps | Where-Object { $_.Machine -eq 'Source' -and $_.Phase -eq 'Cutover' -and $_.Command -match 'Stop-Computer' })
            $stop.Count | Should -BeGreaterThan 0 -Because $k; $off.Count | Should -Be 1 -Because $k
            [int]$stop[0].Number | Should -BeLessThan ([int]$off[0].Number) -Because $k
            [int]$off[0].Number | Should -BeLessThan $install -Because $k
        }
    }
    It 'the step that switches the source off says what Microsoft recommends, that keeping the role is the exception, and what follows from it' {
        foreach ($k in $script:Plans.Keys) {
            $x = @($script:Plans[$k] | Where-Object Id -eq 'X-05')[0]
            $x.Why | Should -Match 'Microsoft recommends removing the CA role service from the source before'
            $x.Why | Should -Match 'not the recommended way'
            $x.Why | Should -Match '(?i)never remove the role from the source (after|once)'
            $x.Why | Should -Match $script:Url
        }
    }
    It 'the source is retired without starting it on the network and without removing the role, in every plan of a CA, and the step cites the guide' {
        foreach ($k in $script:Plans.Keys) {
            $d = @($script:Plans[$k] | Where-Object Id -eq 'D-02'); $d.Count | Should -Be 1 -Because $k
            $d[0].Phase | Should -Be 'Decommission'
            ($d[0].What + ' ' + $d[0].Why) | Should -Match '(?i)do not (remove|uninstall) the CA role' -Because $k
            ($d[0].What + ' ' + $d[0].Why) | Should -Match '(?i)(off|without) (the|a) network|never start it on the network' -Because $k
            $d[0].Why | Should -Match $script:Url -Because $k
            $d[0].What | Should -Match '(?i)wipe|destroy' -Because $k
        }
    }
    It 'nothing in the decommission phase of a server with a CA starts the old server again to run a command on it' {
        foreach ($k in $script:Plans.Keys) { foreach ($s in @($script:Plans[$k] | Where-Object { $_.Phase -eq 'Decommission' -and $_.Machine -eq 'Source' })) { [string]$s.Command | Should -BeNullOrEmpty -Because ('{0}: {1}' -f $k, $s.Id) } }
        # The other roles of that server go with it: no separate step that logs on to it.
        @($script:Plans['CA with other roles'] | Where-Object Id -eq 'X-21').Count | Should -Be 1 -Because 'this plan does have another role'
        @($script:Plans['CA with other roles'] | Where-Object Id -eq 'D-20').Count | Should -Be 0
    }
    It 'every step that installs, removes or retires a role cites the Microsoft page it follows (D105)' {
        $all = @((Import-PowerShellDataFile -LiteralPath (Join-Path $script:RepoRoot 'src\Knowledge\MigrationRunbook.psd1')).Steps)
        $role = @($all | Where-Object { [string]$_.Command -match '(?i)\b(Install|Uninstall)-Adcs|-WindowsFeature ADCS' -or $_.Id -in @('X-05', 'D-02', 'D-20') })
        $role.Count | Should -BeGreaterThan 9
        foreach ($s in $role) { [string]$s.Why | Should -Match 'https://learn\.microsoft\.com/en-us/(windows-server/identity/ad-cs/migrate-certification-authority|powershell/module/adcsdeployment/(un)?install-adcs[a-z]+)' -Because $s.Id }
    }
    It 'the design says the same: no removal after validation' {
        $t = [System.IO.File]::ReadAllText((Join-Path $script:RepoRoot 'docs\MIGRATION-DESIGN.md'))
        $t | Should -Not -Match 'removes the role in D-02 after\s+validation'
        $t | Should -Match '(?s)X-05, the order of removal.{0,900}never'
    }
}

# LAB-7 (F4B-2): a server without a CA keeps serving until its roles run on the target; only then do its names move.
Describe 'A server without a CA: the names move after the roles' {
    BeforeAll {
        $script:NoCa = & $script:Plan (& $script:NewRun { param($r) $r.Inventory.Leads = @($r.Inventory.Leads) + @([pscustomobject]@{ Kind = 'CDP'; UrlType = 'Http'; Url = 'http://cdn.corp.example.test/pki/b.crl'; Host = 'cdn.corp.example.test'; Sources = @('CA:Example Issuing CA:CertCdpUrls') }) }) 'web01.corp.example.test'
        $script:Order = { param($P) @($P.Plans[0].Runbook.Steps | Where-Object { $_.Phase -eq 'Cutover' } | ForEach-Object { $_.Id }) }
    }
    It 'the roles are installed first, then the alias and the old name move, in the plan and in the list beside the map' {
        $o = & $script:Order $script:NoCa
        $o | Should -Contain 'X-10'; $o | Should -Contain 'X-16'; $o | Should -Contain 'X-27'
        foreach ($name in 'X-10', 'X-16') { [array]::IndexOf($o, $name) | Should -BeGreaterThan ([array]::IndexOf($o, 'X-27')) -Because $name }
        @($script:NoCa.Plans[0].View.Sequence | Where-Object { $_.Phase -eq 'Cutover' } | ForEach-Object { $_.Id }) | Should -Be $o
        $n = @($script:NoCa.Plans[0].Runbook.Steps | ForEach-Object { $_.Number }); $n | Should -Be @(1..$n.Count)
    }
    It 'a server with a CA keeps its order: its own addresses come back as soon as the CA runs, before the other roles' {
        $svc = [pscustomobject]@{ Id = 'service:ocsp:ca01.corp.example.test'; Type = 'Service'; Name = 'OCSP'; Properties = [pscustomobject]@{ Kind = 'OCSP'; Url = 'http://ca01.corp.example.test/ocsp'; HostName = 'ca01.corp.example.test' } }
        $o = & $script:Order (& $script:Plan (& $script:NewRun { param($r) $r.Graph.Entities = @($r.Graph.Entities) + @($svc) }.GetNewClosure()))
        [array]::IndexOf($o, 'X-10') | Should -BeGreaterThan ([array]::IndexOf($o, 'X-06'))
        [array]::IndexOf($o, 'X-21') | Should -BeGreaterThan ([array]::IndexOf($o, 'X-10'))
    }
    It 'the moves say that the target already answers' {
        foreach ($s in @($script:NoCa.Plans[0].Runbook.Steps | Where-Object { $_.Id -in @('X-10', 'X-16') })) { $s.Why | Should -Match 'the target already runs the roles' -Because $s.Id }
    }
}
