# FIX-4 of 2026-12-14 (CHECK-4 C4-06, C4-07, C4-12, C4-13): what the migration runbook says, read from real plans of every kind the planner makes.
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    . (Join-Path $PSScriptRoot 'MigrationFixture.ps1')
    $svc = { param($Kind, $Url) [pscustomobject]@{ Id = ('service:{0}:{1}' -f $Kind.ToLowerInvariant(), ([Uri]$Url).Host); Type = 'Service'; Name = $Kind; Properties = [pscustomobject]@{ Kind = $Kind; Url = $Url; HostName = ([Uri]$Url).Host } } }
    $hst = { param($Name, $Ip) [pscustomobject]@{ Id = 'host:' + $Name; Type = 'Host'; Name = $Name; Properties = [pscustomobject]@{ Addresses = @($Ip); DnsLookup = 'Found' } } }
    $add = { param($r, $List) $r.Graph.Entities = @($r.Graph.Entities) + @($List) }
    $script:All = [ordered]@{
        'enterprise CA'             = & $script:Plan (& $script:NewRun)
        'enterprise CA with target' = & $script:Plan (& $script:NewRun) 'ca01.corp.example.test' 'ca03.corp.example.test'
        'offline root'              = & $script:Plan (& $script:NewRun) 'Example Root CA'
        'second CA, little known'   = & $script:Plan (& $script:NewRun) 'ca02.corp.example.test'
        'CA with every role'        = & $script:Plan (& $script:NewRun { param($r) & $add $r @((& $svc 'OCSP' 'http://ca01.corp.example.test/ocsp'), (& $svc 'WebEnrollment' 'https://ca01.corp.example.test/certsrv/'), (& $svc 'CES' 'https://ca01.corp.example.test/Example%20Issuing%20CA_CES_Kerberos/service.svc'), (& $svc 'CEP' 'https://ca01.corp.example.test/ADPolicyProvider_CEP_Kerberos/service.svc'), (& $svc 'NDES' 'http://ca01.corp.example.test/certsrv/mscep/mscep.dll')) })
        'web server'                = & $script:Plan (& $script:NewRun) 'web01.corp.example.test'
        'NDES server'               = & $script:Plan (& $script:NewRun { param($r) & $add $r @((& $hst 'ndes01.corp.example.test' '192.0.2.40'), (& $svc 'NDES' 'http://ndes01.corp.example.test/certsrv/mscep/mscep.dll')) }) 'ndes01.corp.example.test'
        'CEP and CES server'        = & $script:Plan (& $script:NewRun { param($r) & $add $r @((& $hst 'cepces01.corp.example.test' '192.0.2.50'), (& $svc 'CES' 'https://cepces01.corp.example.test/Example%20Issuing%20CA_CES_Kerberos/service.svc'), (& $svc 'CEP' 'https://cepces01.corp.example.test/ADPolicyProvider_CEP_Kerberos/service.svc')) }) 'cepces01.corp.example.test'
        'OCSP server'               = & $script:Plan (& $script:NewRun { param($r) & $add $r @((& $hst 'ocsp01.corp.example.test' '192.0.2.60'), (& $svc 'OCSP' 'http://ocsp01.corp.example.test/ocsp')) }) 'ocsp01.corp.example.test'
    }
    # Every text of a plan, with where it stands.
    $script:Texts = {
        param($Node, [string]$At)
        if ($null -eq $Node) { return }
        if ($Node -is [string]) { [pscustomobject]@{ At = $At; Text = $Node }; return }
        if ($Node -is [System.Collections.IDictionary]) { foreach ($k in @($Node.Keys)) { & $script:Texts $Node[$k] ($At + '.' + $k) }; return }
        if ($Node -is [System.Collections.IEnumerable]) { $i = 0; foreach ($x in $Node) { & $script:Texts $x ('{0}[{1}]' -f $At, $i); $i++ }; return }
        if ($Node -is [pscustomobject]) { foreach ($p in $Node.PSObject.Properties) { if ($p.Name -in @('Id', 'Steps') -and $p.Value -isnot [System.Collections.IEnumerable]) { continue }; & $script:Texts $p.Value ($At + '.' + $p.Name) } }
    }
    $script:StepOf = { param([string]$Kind, [string]$Id) @($script:All[$Kind].Plans[0].Runbook.Steps | Where-Object Id -eq $Id)[0] }
}

Describe 'C4-12: a plan names only steps it has' {
    It 'the plans tested are of different kinds' {
        $script:All['offline root'].Plans[0].Facts.Count | Should -BeGreaterThan 0
        foreach ($k in 'web server', 'NDES server', 'CEP and CES server', 'OCSP server') { [string]$script:All[$k].Plans[0].CA | Should -BeNullOrEmpty -Because $k }
        @($script:All['CA with every role'].Plans[0].Roles).Count | Should -BeGreaterThan 4
    }
    It 'every step id in any text of any plan is a step of that plan, with its number' {
        $miss = New-Object System.Collections.ArrayList
        foreach ($k in $script:All.Keys) {
            $ids = @($script:All[$k].Plans[0].Runbook.Steps | ForEach-Object { $_.Id })
            foreach ($t in @(& $script:Texts $script:All[$k] 'plan')) {
                foreach ($m in [regex]::Matches($t.Text, '(?<![\w-])[PSCXVRD]-\d\d(?![\w-])')) { if ($ids -notcontains $m.Value) { [void]$miss.Add(('{0}: {1} at {2}' -f $k, $m.Value, $t.At)) } }
            }
        }
        @($miss | Select-Object -Unique) | Should -BeNullOrEmpty
    }
    It 'no conditional mark is left in any text' {
        foreach ($k in $script:All.Keys) { foreach ($t in @(& $script:Texts $script:All[$k] 'plan')) { $t.Text | Should -Not -Match '\{if:' -Because ('{0} {1}' -f $k, $t.At) } }
    }
    It 'the step that configures the CA is the right one for each kind' {
        (& $script:StepOf 'enterprise CA' 'S-04').Why | Should -Match 'in step X-06 \(#\d+\)'
        (& $script:StepOf 'enterprise CA' 'C-01').Check | Should -Match 'step X-06 \(#\d+\)'
        (& $script:StepOf 'offline root' 'S-04').Why | Should -Match 'in step X-07 \(#\d+\)'
    }
    It 'a server without a CA has a way back, and every step that needs it names it' {
        foreach ($k in 'web server', 'NDES server', 'CEP and CES server', 'OCSP server') {
            $r = & $script:StepOf $k 'R-21'; $r | Should -Not -BeNullOrEmpty -Because $k; $r.Phase | Should -Be 'Rollback'
            foreach ($id in 'V-02', 'V-03', 'V-20') { (& $script:StepOf $k $id).RollbackPoint | Should -Match 'R-21 \(#\d+\)' -Because "$k $id" }
        }
        & $script:StepOf 'enterprise CA' 'R-21' | Should -BeNullOrEmpty
    }
}

Describe 'C4-06: the CA''s template list is written down and set again' {
    It 'an enterprise CA''s plan records the list before the CA stops, also when no template is published by this CA alone' {
        foreach ($k in 'enterprise CA', 'second CA, little known') {
            $p = & $script:StepOf $k 'P-11'; $p | Should -Not -BeNullOrEmpty -Because $k
            $p.Command | Should -Match 'certutil (-config "[^"]+" )?-catemplates > '
            $p.Why | Should -Match '(?i)not in the (database|backup)'
            $p.Why | Should -Match 'learn\.microsoft\.com/en-us/windows-server/identity/ad-cs/migrate-certification-authority'
            [int]$p.Number | Should -BeLessThan ([int](& $script:StepOf $k 'X-04').Number)
        }
    }
    It 'and sets it on the target after the CA runs there, before enrolment is tested' {
        foreach ($k in 'enterprise CA', 'second CA, little known') {
            $x = & $script:StepOf $k 'X-18'; $x | Should -Not -BeNullOrEmpty -Because $k
            $x.Command | Should -Match 'certutil -setcatemplates "\+'
            $x.Why | Should -Match 'P-11 \(#\d+\)'
            [int]$x.Number | Should -BeGreaterThan ([int](& $script:StepOf $k 'X-09').Number)
            [int]$x.Number | Should -BeLessThan ([int](& $script:StepOf $k 'V-01').Number)
            $x.Machine | Should -Be 'Target'
        }
    }
    It 'an offline root has no template list, so neither step' {
        foreach ($id in 'P-11', 'X-18') { & $script:StepOf 'offline root' $id | Should -BeNullOrEmpty }
    }
}

Describe 'C4-07: the rollback puts the directory back too' {
    It 'an enterprise CA: R-02 names the step that points the enrolment entry back, and that step names the object, the attribute and the old server' {
        $r = & $script:StepOf 'enterprise CA' 'R-02'
        ($r.What + ' ' + $r.Why) | Should -Match 'R-06 \(#\d+\)'
        $s = & $script:StepOf 'enterprise CA' 'R-06'
        $s.Phase | Should -Be 'Rollback'
        $s.Command | Should -Match 'Enrollment Services'; $s.Command | Should -Match 'CN=Example Issuing CA'; $s.Command | Should -Match 'dNSHostName'; $s.Command | Should -Match 'ca01\.corp\.example\.test'
        $s.Why | Should -Match '(?i)clients.*(switched off|server that is off)'
        $s.Why | Should -Match 'learn\.microsoft\.com'
        @($s.Rights | ForEach-Object Key) | Should -Be @('PksContainers')
        [int]$s.Number | Should -BeGreaterThan ([int]$r.Number)
    }
    It 'an offline root has no enrolment entry, so no such step' { & $script:StepOf 'offline root' 'R-06' | Should -BeNullOrEmpty }
}

Describe 'C4-13: no reader is sent to an internal paper' {
    It 'no text of any plan names a design section or an internal document' {
        foreach ($k in $script:All.Keys) { foreach ($t in @(& $script:Texts $script:All[$k] 'plan')) { $t.Text | Should -Not -Match '(?i)design section|\bsection \d+\b|MIGRATION-DESIGN|ROADMAP|\bD\d{2}\b(?!-)' -Because ('{0} {1}' -f $k, $t.At) } }
    }
}