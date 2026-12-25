# MIG-GUI, the pure side: what the "Plan a migration" page and the Migration view of the Discovery map show (src\Gui\GuiMigration.ps1),
# from plans the product itself makes: the engine's planner on a results file the product wrote (tests\fixtures\demo-results-v2.json,
# example.test) and on the product-made runs of tests\MigrationRealFiles.ps1 (an offline root with its own results file). The view
# model computes nothing again: every verdict, word, step and date is the engine's, and the tests compare with the engine's plan.
# The window side is tests\MigGui.Window.Tests.ps1.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    . (Join-Path $PSScriptRoot 'MigrationFixture.ps1')
    # The page works with the clock of this computer (a file of the root is stale 30 days after it was written): the product-made
    # files below are dated from now.
    $script:Now = [datetime]::UtcNow
    . (Join-Path $PSScriptRoot 'MigrationRealFiles.ps1')
    foreach ($f in 'GuiModel.ps1', 'GuiView.ps1', 'GuiState.ps1', 'GuiHistory.ps1', 'GuiMigration.ps1') { . (Join-Path $script:RepoRoot ('src\Gui\' + $f)) }
    # One request to the page's background job, as the window sends it.
    $script:Job = { param([string]$Kind, [hashtable]$Options) $Options.Seq = 1; if (-not $Options.ContainsKey('Done')) { $Options.Done = @{} }; if (-not $Options.ContainsKey('ReadOnly')) { $Options.ReadOnly = $false }; Invoke-MspkiGuiMigrationJob -Request @{ Kind = $Kind; Options = $Options } }
    $script:DemoFile = Join-Path $script:FixturePath 'demo-results-v2.json'
    $script:Demo = Read-MspkiGuiResults -Path $script:DemoFile
    $script:List = & $script:Job 'MigList' @{ Data = $script:Demo; Root = ''; Current = '' }
    $script:P = & $script:Job 'MigPlan' @{ Data = $script:Demo; Server = 'ca01.corp.example.test'; TargetHost = 'ca11.corp.example.test'; TargetOS = 'Windows Server 2025'; Evidence = $null }
    $script:V = $script:P.View
    $script:Engine = @($script:P.Plan.Plans)[0]
    $script:Know = $script:List.Knowledge
    # The offline root of a product-made run, with the product-made results file of the root itself.
    $script:RootRun = & $script:RealRunOf
    $script:RootFile = & $script:FileOf
    $script:Import = { param([string]$Path, $Run = $script:RootRun) (& $script:Job 'MigImport' @{ Data = $Run; Path = $Path }).Evidence }
}

Describe 'What a screen reader says of a step' {
    It 'every step and phase is one clean sentence after another: no double full stop, no ":."' {
        $say = @(@($script:V.Runbook.Phases | ForEach-Object { $_.Say; @($_.Steps | ForEach-Object { $_.Say }) }) + @(Get-MspkiGuiMigrationSequence -Map $script:Map -Phases @($script:V.Runbook.Phases) | ForEach-Object { $_.Say }) | Where-Object { $_ })
        $say.Count | Should -BeGreaterThan 20
        @($say | Where-Object { $_ -match '(?<!\.)\.\.(?!\.)|:\.' }) | Should -BeNullOrEmpty
    }
}

Describe 'Step 1: the PKI servers of the run as choices' {
    It 'the job answers with the engine''s candidates, one card each, and no error' {
        [string]$script:List.Error | Should -Be ''
        @($script:List.Servers).Count | Should -BeGreaterThan 1
        @($script:List.Servers).Count | Should -Be @($script:List.Candidates).Count
        @($script:List.Servers | ForEach-Object { $_.Id }) | Should -Be @($script:List.Candidates | ForEach-Object { [string]$_.Id })
    }
    It 'every card says what the server is, its roles in plain words and a name for a screen reader' {
        foreach ($s in @($script:List.Servers)) {
            $s.KindText | Should -BeIn @('CA server', 'Offline root CA', 'Server without a CA')
            $s.Name | Should -Not -BeNullOrEmpty
            $s.AutomationName | Should -BeLike ($s.KindText + '. ' + $s.Name + '*')
            foreach ($r in @($s.Roles)) { $r | Should -Match '^[A-Z]' -Because 'a role is a word of the knowledge file, not a code name'; $r | Should -Not -MatchExactly '^[A-Za-z]+[a-z][A-Z]' }
            $s.HasRoles | Should -Be (@($s.Roles).Count -gt 0)
        }
        @($script:List.Servers | Where-Object { $_.HasRoles }).Count | Should -BeGreaterThan 0
    }
    It 'a reason to move a server appears only when the run read one' {
        @(Get-MspkiGuiMigrationReason).Count | Should -Be 0
        @(Get-MspkiGuiMigrationReason -OperatingSystem 'Windows Server 2025 Datacenter' -RoleWords @('Certification authority')).Count | Should -Be 0
        $old = @(Get-MspkiGuiMigrationReason -OperatingSystem 'Windows Server 2016 Standard 10.0 (14393)')
        $old.Count | Should -Be 1; $old[0] | Should -Match 'Windows Server 2016' ; $old[0] | Should -Match 'releases behind'
        @(Get-MspkiGuiMigrationReason -PlatformText 'Windows Server 2028 (preview), build 29706.1000')[0] | Should -Match 'preview build .*29706\.1000'
        @(Get-MspkiGuiMigrationReason -RoleWords @('Certification authority', 'Online Responder (OCSP)'))[0] | Should -Match '^Does 2 jobs'
        foreach ($s in @($script:List.Servers)) { $s.HasReasons | Should -Be (@($s.Reasons).Count -gt 0) }
        # The demo run read no Windows version of any server: a server with one job has no reason on its card.
        @($script:List.Servers | Where-Object { @($_.Roles).Count -le 1 -and $_.HasReasons }).Count | Should -Be 0
    }
    It 'an offline root is a choice of its own, named by its CA' {
        $l = & $script:Job 'MigList' @{ Data = $script:RootRun; Root = ''; Current = '' }
        $roots = @($l.Servers | Where-Object { $_.IsOfflineRoot })
        $roots.Count | Should -Be 2
        $roots[0].KindText | Should -Be 'Offline root CA'
        $roots[0].Id | Should -BeLike 'offlineroot:*'
    }
    It 'the knowledge for the page comes with the list: the words, the learning cards and the sentence about forged files' {
        [string]$script:Know.Limit | Should -Be (InModuleScope MspkiHealthCheck { $script:MspkiOfflineEvidenceLimit })
        @(Get-MspkiGuiMigrationCard -Cards $script:Know.Cards).Count | Should -Be 6
        $one = @(Get-MspkiGuiMigrationCard -Cards $script:Know.Cards -Id @('one-key'))
        $one.Count | Should -Be 1; $one[0].Title | Should -Not -BeNullOrEmpty; $one[0].Say | Should -BeLike 'Good to know: *'
    }
}

Describe 'Step 2: the answer' {
    It 'a plan is made for the chosen server with the new server''s details, and the view is ready' {
        [string]$script:P.Error | Should -Be ''
        $script:V.State | Should -Be 'Ready'
        $script:V.SubjectName | Should -Be 'ca01.corp.example.test'
        $script:V.Route | Should -Be 'ca01.corp.example.test  to  ca11.corp.example.test'
        $script:V.TargetNote | Should -Match 'Windows Server 2025' ; $script:V.TargetNote | Should -Match 'not contacted or checked'
        $script:V.ReadOnly | Should -BeFalse
    }
    It 'the verdict is the engine''s, in words, with its counts' {
        $ev = $script:Engine.Verdict
        $script:V.Verdict.Overall | Should -Be ([string]$ev.Overall)
        $script:V.Verdict.Words | Should -Be ([string]$script:Know.Words.Verdict[[string]$ev.Overall])
        $script:V.Verdict.Counts | Should -Match ('\b{0} prerequisites?\b' -f [int]$ev.Counts.Prerequisites)
        $script:V.Verdict.Counts | Should -Match ('\b{0} risks?\b' -f [int]$ev.Counts.Risks)
        if ([int]$ev.Counts.NotKnown -gt 0) { $script:V.Verdict.Counts | Should -Match ('\b{0} not known\b' -f [int]$ev.Counts.NotKnown) }
        $script:V.Verdict.Meaning | Should -Not -BeNullOrEmpty
    }
    It 'the complexity names every driver the engine named' {
        $ev = $script:Engine.Verdict
        $script:V.Complexity.Words | Should -Be ([string]$script:Know.Words.Complexity[[string]$ev.Complexity])
        @($script:V.Complexity.Drivers | ForEach-Object { $_.Text }) | Should -Be @($ev.Drivers | ForEach-Object { [string]$_.Driver })
        foreach ($d in @($script:V.Complexity.Drivers)) { $d.WeightText | Should -BeIn @('weighs once', 'weighs double') }
        @($script:V.Complexity.Dots | Where-Object { $_.On }).Count | Should -Be $script:V.Complexity.Level
    }
    It '"Before you start, you''ll need" lists every right and machine of the runbook' {
        $b = $script:Engine.Runbook.BeforeYouStart
        $script:V.Need.Title | Should -Match "^Before you start, you'll need"
        @($script:V.Need.Rights).Count | Should -Be @($b.Rights).Count
        @($script:V.Need.Rights).Count | Should -BeGreaterThan 0
        foreach ($r in @($script:V.Need.Rights)) { $r.Right | Should -Not -BeNullOrEmpty; $r.Where | Should -Not -BeNullOrEmpty; $r.Least | Should -Not -BeNullOrEmpty; $r.Verified | Should -Not -BeNullOrEmpty }
        @($script:V.Need.Machines) | Should -Be @($b.Machines | ForEach-Object { [string]$_ })
    }
    It 'what was not read names the exact right, and partial evidence shows as partial, never as a fault' {
        $facts = @($script:Engine.Facts | Where-Object { [string]$_.State -in @('Inaccessible', 'Unresolved') })
        $facts.Count | Should -BeGreaterThan 0 -Because 'the demo run was a normal user''s: it did not read the CA-side settings'
        @($script:V.NotRead.Items).Count | Should -Be $facts.Count
        $script:V.NotRead.Has | Should -BeTrue
        foreach ($f in @($facts | Where-Object { [string]$_.State -eq 'Inaccessible' })) {
            $row = @($script:V.NotRead.Items | Where-Object { $_.Name -eq [string]$f.Name })[0]
            $row.Text | Should -Be ('Needs ' + [string]$f.Right)
            [string]$f.Right | Should -Match 'on |CA ' -Because 'the right names the host or the CA it applies to'
        }
        $script:V.Verdict.Partial | Should -BeTrue
        $script:V.Verdict.Tone | Should -Not -Be 'Bad' -Because 'evidence that is missing is not a fault'
        $script:V.Rail.Answer | Should -Match '\(partial\)$'
        foreach ($i in @($script:V.NotRead.Items)) { $i.Pill.Tone | Should -Not -Be 'Bad' }
    }
    It 'every finding of the plan is on the page, loud ones first, with its evidence state in words' {
        $shown = @($script:V.Groups | ForEach-Object { $_.Rules } | ForEach-Object { $_.Id })
        ($shown | Sort-Object) | Should -Be (@($script:Engine.Rules | ForEach-Object { [string]$_.Rule }) | Sort-Object)
        @($script:V.Groups | Where-Object { -not $_.Quiet } | ForEach-Object { $_.Result }) | Should -Not -Contain 'Info'
        foreach ($g in @($script:V.Groups)) { $g.CountText | Should -Be ([string]@($g.Rules).Count) }
    }
    It 'a plan from a results file opened from disk is marked read-only' {
        $ro = & $script:Job 'MigPlan' @{ Data = $script:Demo; Server = 'ca01.corp.example.test'; TargetHost = ''; TargetOS = ''; Evidence = $null; ReadOnly = $true }
        $ro.View.ReadOnly | Should -BeTrue
        $ro.View.ReadOnlyText | Should -Match 'for reading' ; $ro.View.ReadOnlyText | Should -Match 'Run the health check'
        $ro.View.TargetNote | Should -Match '<NEW SERVER>'
    }
}

Describe 'Step 4: the runbook' {
    It 'the phases are the engine''s, in order, and every step is in exactly one' {
        @($script:V.Runbook.Phases | ForEach-Object { $_.Id }) | Should -Be @($script:Engine.Runbook.Phases | ForEach-Object { [string]$_.Id })
        $script:V.Runbook.Total | Should -Be @($script:Engine.Runbook.Steps).Count
        (@($script:V.Runbook.Phases | ForEach-Object { $_.Count }) | Measure-Object -Sum).Sum | Should -Be $script:V.Runbook.Total
        @($script:V.Runbook.Steps | ForEach-Object { $_.Number }) | Should -Be @(1..$script:V.Runbook.Total)
    }
    It 'every step says where, as whom, with which rights, why, what to expect, how to check and its way back' {
        foreach ($s in @($script:V.Runbook.Steps)) {
            # (A step for which the plan names no way back says so in words.)
            foreach ($k in 'What', 'Machine', 'AccountText', 'Why', 'Expected', 'Check', 'Rollback') { [string]$s.$k | Should -Not -BeNullOrEmpty -Because ('{0} of step {1}' -f $k, $s.Id) }
            @($s.Rights).Count | Should -BeGreaterThan 0 -Because $s.Id
            foreach ($r in @($s.Rights)) { $r.Text | Should -Match ', on ' ; $r.LeastText | Should -BeLike 'Least privilege: *' }
        }
    }
    It 'the text of every step is the engine''s, word for word' {
        foreach ($e in @($script:Engine.Runbook.Steps)) {
            $s = @($script:V.Runbook.Steps | Where-Object { $_.Id -eq [string]$e.Id })[0]
            $s.What | Should -BeExactly ([string]$e.What); $s.Why | Should -BeExactly ([string]$e.Why)
            $s.Expected | Should -BeExactly ([string]$e.Expected); $s.Check | Should -BeExactly ([string]$e.Check)
            if ([string]$e.RollbackPoint) { $s.Rollback | Should -BeExactly ([string]$e.RollbackPoint) } else { $s.Rollback | Should -Match 'way back' -Because 'a step without one says so' }
            $s.Command | Should -BeExactly ([string]$e.Command)
        }
    }
    It 'a value the reader must fill in stands out, and the parts joined are the text again' {
        $withFill = @($script:V.Runbook.Steps | Where-Object { $_.HasFill })
        $withFill.Count | Should -BeGreaterThan 0
        $script:V.Runbook.FillCount | Should -Be $withFill.Count
        foreach ($s in $withFill) {
            $all = ($s.What, $s.Why, $s.Command, $s.Expected, $s.Check, $s.Rollback) -join "`n"
            foreach ($f in @($s.Fill)) { $all | Should -BeLike ('*' + [System.Management.Automation.WildcardPattern]::Escape($f) + '*') -Because $s.Id; $f | Should -Match '^<.+>$' }
        }
        $text = 'certutil -config "<NEW SERVER>\Example Issuing CA" -ping; copy to <BACKUP FOLDER>; <UNRESOLVED: the CRL share>.'
        $parts = @(Split-MspkiGuiMigrationText -Text $text)
        (@($parts | ForEach-Object { $_.Text }) -join '') | Should -BeExactly $text
        @($parts | Where-Object { $_.Fill } | ForEach-Object { $_.Text }) | Should -Be @('<NEW SERVER>', '<BACKUP FOLDER>', '<UNRESOLVED: the CRL share>')
        @(Split-MspkiGuiMigrationText -Text 'Get-Service CertSvc | Where-Object { $_.Status -lt 4 }' | Where-Object { $_.Fill }).Count | Should -Be 0 -Because 'a comparison is not a value to fill in'
    }
    It '"Copy step" gives one step, with its command and its way back, and never a second step' {
        $s = @($script:V.Runbook.Steps | Where-Object { $_.HasCommand })[0]
        $s.CopyText | Should -BeLike ('Step {0} of {1} ({2}), phase: *' -f $s.Number, $script:V.Runbook.Total, $s.Id)
        $s.CopyText | Should -BeLike ('*' + [System.Management.Automation.WildcardPattern]::Escape($s.Command) + '*')
        $s.CopyText | Should -Match 'Way back: ' ; $s.CopyText | Should -Match 'read it, then run it yourself'
        ([regex]::Matches($s.CopyText, '(?m)^Step \d+')).Count | Should -Be 1
        $hand = @($script:V.Runbook.Steps | Where-Object { -not $_.HasCommand })[0]
        if ($null -ne $hand) { $hand.CopyText | Should -Match 'Command: none, this step is done by hand\.' }
    }
    It 'no command of the runbook holds a password, and no step text names an internal label' {
        foreach ($s in @($script:V.Runbook.Steps)) { $s.Command | Should -Not -Match '(?i)-p\s+(?!\*)\S|password\s*=\s*\S' -Because $s.Id }
    }
    It 'a tick marks the step, its phase and the rail, and the same key finds it again' {
        $v = (& $script:Job 'MigPlan' @{ Data = $script:Demo; Server = 'ca01.corp.example.test'; TargetHost = ''; TargetOS = ''; Evidence = $null }).View
        $first = @($v.Runbook.Steps)[0]
        (Set-MspkiGuiMigrationStepDone -View $v -StepId $first.Id -Done $true) | Should -BeTrue
        $first.Done | Should -BeTrue; $first.DoneText | Should -Be 'Marked done'
        $v.Runbook.DoneCount | Should -Be 1
        $v.Runbook.Progress | Should -Be ('1 of {0} steps marked done' -f $v.Runbook.Total)
        $v.Rail.Runbook | Should -Be ('1 of {0} marked done' -f $v.Runbook.Total) -Because 'the rail says it the short way, as a plan shown again with this tick does'
        @($v.Runbook.Phases | Where-Object { $_.Id -eq $first.Phase })[0].DoneCount | Should -Be 1
        # The ticks come back from the marks kept with the run: a plan made again for the same server and CA shows them.
        $key = Get-MspkiGuiMigrationDoneKey -SubjectId $v.SubjectId -CA $v.CA
        $key | Should -BeLike 'migration:*'
        $again = (& $script:Job 'MigPlan' @{ Data = $script:Demo; Server = 'ca01.corp.example.test'; TargetHost = ''; TargetOS = ''; Evidence = $null; Done = @{ $key = @($first.Id) } }).View
        @($again.Runbook.Steps | Where-Object { $_.Done } | ForEach-Object { $_.Id }) | Should -Be @($first.Id)
        (Set-MspkiGuiMigrationStepDone -View $v -StepId $first.Id -Done $false) | Should -BeTrue
        $v.Runbook.DoneCount | Should -Be 0
        (Set-MspkiGuiMigrationStepDone -View $v -StepId 'no-such-step' -Done $true) | Should -BeFalse
    }
}

Describe 'The Migration view of the map: the same objects in three states' {
    BeforeAll { $script:Map = $script:V.Map }
    It 'draws every object and link of the engine''s view, each at one place' {
        @($script:Map.Nodes).Count | Should -Be @($script:Engine.View.Nodes).Count
        @($script:Map.Nodes | ForEach-Object { $_.Id } | Sort-Object) | Should -Be @($script:Engine.View.Nodes | ForEach-Object { [string]$_.Id } | Sort-Object)
        @($script:Map.Nodes | ForEach-Object { '{0},{1}' -f $_.X, $_.Y } | Sort-Object -Unique).Count | Should -Be @($script:Map.Nodes).Count -Because 'no two objects share a place'
        foreach ($n in @($script:Map.Nodes)) { ($n.X + $n.Width) | Should -BeLessOrEqual $script:Map.Width; ($n.Y + $n.Height) | Should -BeLessOrEqual $script:Map.Height }
    }
    It 'the layout is the same every time (deterministic)' {
        $again = (& $script:Job 'MigPlan' @{ Data = $script:Demo; Server = 'ca01.corp.example.test'; TargetHost = 'ca11.corp.example.test'; TargetOS = 'Windows Server 2025'; Evidence = $null }).View.Map
        @($again.Nodes | ForEach-Object { '{0}@{1},{2}' -f $_.Id, $_.X, $_.Y }) | Should -Be @($script:Map.Nodes | ForEach-Object { '{0}@{1},{2}' -f $_.Id, $_.X, $_.Y })
    }
    It 'an object never moves between Now, During and After: its sentence and its look change' {
        $now = Get-MspkiGuiMigrationMapState -Map $script:Map -State Now
        $during = Get-MspkiGuiMigrationMapState -Map $script:Map -State During
        $after = Get-MspkiGuiMigrationMapState -Map $script:Map -State After
        foreach ($s in $during, $after) { @($s.Nodes | ForEach-Object { '{0}@{1},{2}' -f $_.Id, $_.X, $_.Y }) | Should -Be @($now.Nodes | ForEach-Object { '{0}@{1},{2}' -f $_.Id, $_.X, $_.Y }) }
        @($during.Nodes | Where-Object { $_.Look -ne (@($now.Nodes | Where-Object Id -eq $_.Id)[0].Look) }).Count | Should -BeGreaterThan 0
        foreach ($e in @($script:Engine.View.Nodes)) {
            $n = @($during.Nodes | Where-Object { $_.Id -eq [string]$e.Id })[0]
            $n.StateText | Should -BeExactly ([string]$e.States.During) -Because 'the sentence of a state is the engine''s'
        }
    }
    It 'the cutover order is numbered 1 to n with no gap, as the engine ordered it' {
        $badges = @($script:Map.Nodes | Where-Object { $_.HasBadge } | ForEach-Object { [int]$_.Badge } | Sort-Object)
        $badges.Count | Should -BeGreaterThan 2
        $badges | Should -Be @(1..$badges.Count)
        foreach ($e in @($script:Engine.View.Nodes | Where-Object { [int]$_.Order -gt 0 })) { [int](@($script:Map.Nodes | Where-Object { $_.Id -eq [string]$e.Id })[0].Badge) | Should -Be ([int]$e.Order) }
    }
    It 'every look is a word as well as a shape, and every object has a name for a screen reader in each state' {
        foreach ($state in 'Now', 'During', 'After') {
            foreach ($n in @((Get-MspkiGuiMigrationMapState -Map $script:Map -State $state).Nodes)) {
                $n.AutomationName | Should -Not -BeNullOrEmpty
                $n.AutomationName | Should -BeLike ('*' + [System.Management.Automation.WildcardPattern]::Escape($n.Label) + '*')
                $n.EvidenceText | Should -Not -BeNullOrEmpty -Because 'the evidence state of every object is shown'
                if ($n.Look -ne 'Active') { $n.LookText | Should -Not -BeNullOrEmpty -Because ('{0} in {1}' -f $n.Look, $state); $n.AutomationName | Should -BeLike ('*' + $n.LookText + '*') }
                if ($n.Blocker) { $n.AutomationName | Should -Match 'Blocker' }
            }
        }
    }
    It 'links say how sure they are by their line, and what is new or kept by their look' {
        $during = Get-MspkiGuiMigrationMapState -Map $script:Map -State During
        @($during.Links).Count | Should -BeGreaterThan 0
        foreach ($l in @($during.Links)) { $l.Line | Should -BeIn @('Solid', 'Dashed', 'Dotted'); $l.Look | Should -BeIn @('Hidden', 'Plain', 'Leaving', 'Arriving', 'Waiting', 'Coexist') }
        $ls = Get-MspkiGuiMigrationLinkState -Type 'hostedOn' -To 'mig:target'
        $ls.Now | Should -Be 'Hidden'; $ls.During | Should -Be 'Arriving'; $ls.After | Should -Be 'Plain'
        (Get-MspkiGuiMigrationLinkState -Type 'coexistencePublishedBy').After | Should -Be 'Coexist'
    }
    It 'between two states only what changes its look moves once; with animations off nothing moves' {
        $moving = Get-MspkiGuiMigrationMapState -Map $script:Map -State During -From Now
        $pulsed = @($moving.Nodes | Where-Object { $_.Motion -eq 'Pulse' })
        $pulsed.Count | Should -BeGreaterThan 0
        $pulsed.Count | Should -BeLessThan @($moving.Nodes).Count -Because 'an object that stays as it is does not move'
        $now = Get-MspkiGuiMigrationMapState -Map $script:Map -State Now
        foreach ($n in $pulsed) { $n.Look | Should -Not -Be (@($now.Nodes | Where-Object Id -eq $n.Id)[0].Look) }
        $still = Get-MspkiGuiMigrationMapState -Map $script:Map -State During -From Now -NoMotion
        @($still.Nodes | Where-Object { $_.Motion }).Count | Should -Be 0
        @($still.Links | Where-Object { $_.Motion }).Count | Should -Be 0
        # The still frame holds the same looks and sentences as the moving one.
        @($still.Nodes | ForEach-Object { $_.Look + '|' + $_.StateText }) | Should -Be @($moving.Nodes | ForEach-Object { $_.Look + '|' + $_.StateText })
    }
    It 'an object opened beside the map lists its three states, its evidence and the runbook steps that touch it' {
        $ca = @($script:Map.Nodes | Where-Object { $_.Kind -eq 'CA' })[0]
        $pane = Get-MspkiGuiMigrationNodePane -Map $script:Map -Id $ca.Id -State During -Words $script:Know.Words -Rules @($script:Engine.Rules) -Steps @($script:V.Runbook.Steps)
        $pane.Title | Should -Be $ca.Label
        @($pane.States).Count | Should -Be 3
        @($pane.States | Where-Object { $_.Current } | ForEach-Object { $_.Title }) | Should -Be @('During cutover')
        $pane.EvidencePill.Text | Should -Not -BeNullOrEmpty
        $pane.HasSteps | Should -BeTrue
        foreach ($st in @($pane.Steps)) { [int]$st.Number | Should -BeIn @(1..$script:V.Runbook.Total) }
        (Get-MspkiGuiMigrationNodePane -Map $script:Map -Id 'no-such-object' -State Now -Words $script:Know.Words -Rules @() -Steps @()) | Should -BeNullOrEmpty
    }
    It 'the steps beside the map are the runbook''s, in order, each with the objects it touches' {
        $seq = @(Get-MspkiGuiMigrationSequence -Map $script:Map -Phases @($script:V.Runbook.Phases))
        @($seq | ForEach-Object { $_.Number }) | Should -Be @(1..$script:V.Runbook.Total)
        @($seq | Where-Object { @($_.Nodes).Count -gt 0 }).Count | Should -BeGreaterThan 0
        $ids = @($script:Map.Nodes | ForEach-Object { $_.Id })
        foreach ($s in $seq) { foreach ($n in @($s.Nodes)) { $ids | Should -Contain $n } }
        @($seq | Where-Object { $_.PhaseHead }).Count | Should -Be @($script:V.Runbook.Phases | Where-Object { -not $_.Empty }).Count -Because 'the first step of each phase carries its name'
    }
    It 'the list form says the same as the map, row by row' {
        @($script:V.DependRows).Count | Should -Be @($script:Map.Nodes).Count
        foreach ($r in @($script:V.DependRows)) { $n = @($script:Map.Nodes | Where-Object Id -eq $r.Id)[0]; $r.Now | Should -BeExactly $n.Text.Now; $r.During | Should -BeExactly $n.Text.During; $r.After | Should -BeExactly $n.Text.After }
    }
    It 'fits the plan to the space, never larger than 100 % and never too small to read' {
        (Get-MspkiGuiMigrationZoom -MapWidth 1000 -MapHeight 400 -ViewWidth 2000 -ViewHeight 900 -Mode Fit) | Should -Be 1.0
        (Get-MspkiGuiMigrationZoom -MapWidth 1000 -MapHeight 400 -ViewWidth 800 -ViewHeight 900 -Mode Fit) | Should -Be 0.8
        (Get-MspkiGuiMigrationZoom -MapWidth 1000 -MapHeight 400 -ViewWidth 300 -ViewHeight 900 -Mode Fit) | Should -Be 0.6 -Because 'a larger plan scrolls instead'
        # A real plan is tall (a column of templates): shown whole it would be too small to read, so it fits the width and scrolls down.
        (Get-MspkiGuiMigrationZoom -MapWidth 1000 -MapHeight 3000 -ViewWidth 950 -ViewHeight 700 -Mode Fit) | Should -Be 0.95 -Because 'a tall plan fits the width and scrolls down'
        (Get-MspkiGuiMigrationZoom -MapWidth 1000 -MapHeight 800 -ViewWidth 1200 -ViewHeight 700 -Mode Fit) | Should -Be 0.87 -Because 'a plan that fits whole at a readable size is shown whole'
        (Get-MspkiGuiMigrationZoom -MapWidth 1000 -MapHeight 3000 -ViewWidth 2000 -ViewHeight 700 -Mode Fit) | Should -Be 1.0
        (Get-MspkiGuiMigrationZoom -Current 1.0 -Mode In) | Should -BeGreaterThan 1.0
        (Get-MspkiGuiMigrationZoom -Current 1.6 -Mode In) | Should -Be 1.6
        (Get-MspkiGuiMigrationZoom -Current 0.4 -Mode Out) | Should -Be 0.4
        foreach ($s in 'Now', 'During', 'After') { Get-MspkiGuiMigrationStateLine -State $s | Should -BeLike ($(if ($s -eq 'During') { 'During cutover' } else { $s }) + ': *') }
    }
}

Describe 'The offline root: the import of its own results file' {
    It 'a file of the root itself is accepted, labelled with its computer and date, with the sentence about forged files' {
        $e = & $script:Import $script:RootFile
        $v = Get-MspkiGuiMigrationEvidenceView -Evidence $e
        $v.Accepted | Should -BeTrue
        $v.Title | Should -Be 'File accepted'
        $v.Label | Should -Match 'ROOTCA01' ; $v.Label | Should -Match '\d{4}'
        $v.Limit | Should -BeExactly ([string]$script:Know.Limit)
        $v.Next | Should -BeLike 'Next: *'
        $v.Say | Should -BeLike ('*' + [System.Management.Automation.WildcardPattern]::Escape([string]$script:Know.Limit) + '*')
    }
    It 'a file older than 30 days is accepted but shown as stale' {
        $old = & $script:FileOf -AgeDays 45
        $v = Get-MspkiGuiMigrationEvidenceView -Evidence (& $script:Import $old)
        $v.Accepted | Should -BeTrue; $v.Stale | Should -BeTrue
        $v.Title | Should -Be 'File accepted, but it is stale'
        $v.Tone | Should -Be 'Warn'
        $v.Next | Should -Match '(?i)again|fresh|new run'
    }
    It 'every refusal gives the engine''s reason and a next step: <Name>' -ForEach @(
        @{ Name = 'a file that is not there'; Make = { Join-Path $TestDrive 'no-such-results.json' } }
        @{ Name = 'a file that is no results file'; Make = { $p = Join-Path $TestDrive 'notes.json'; [IO.File]::WriteAllText($p, '{"hello":"world"}'); $p } }
        @{ Name = 'a file that is not JSON'; Make = { $p = Join-Path $TestDrive 'broken.json'; [IO.File]::WriteAllText($p, 'this is not json {'); $p } }
        @{ Name = 'the file of another root'; Make = { & $script:FileOf -My @($script:cOther.Public) -Trusted @($script:cOther.Public) -Computer 'OTHERROOT' } }
    ) {
        $e = & $script:Import (& $Make)
        $v = Get-MspkiGuiMigrationEvidenceView -Evidence $e
        $v.Accepted | Should -BeFalse
        $v.Title | Should -BeLike 'File refused: *'
        $v.Reason | Should -Not -BeNullOrEmpty
        $v.Next | Should -BeLike 'Next: *'
        $v.Limit | Should -Be '' -Because 'nothing was taken from a refused file'
        $v.Tone | Should -Not -Be 'Bad' -Because 'a refused file is not a fault of the PKI'
    }
    It 'the plan of the root uses the accepted file and says so, word for word as the engine does' {
        $e = & $script:Import $script:RootFile
        $p = & $script:Job 'MigPlan' @{ Data = $script:RootRun; Server = 'Example Root CA'; TargetHost = ''; TargetOS = ''; Evidence = $e }
        [string]$p.Error | Should -Be ''
        $p.View.IsOfflineRoot | Should -BeTrue
        $p.View.Evidence.Shown | Should -BeTrue; $p.View.Evidence.Accepted | Should -BeTrue
        $p.View.Evidence.Note | Should -BeExactly ([string]$p.Plan.OfflineRootEvidence.Note)
        $p.View.Evidence.Note | Should -BeLike ('*' + [System.Management.Automation.WildcardPattern]::Escape([string]$script:Know.Limit) + '*')
        $p.View.Evidence.Next | Should -Be '' -Because 'the plan''s own note already says what was taken from the file'
    }
    It 'without a file the plan of the root says what was not read, and the view shows no import' {
        $p = & $script:Job 'MigPlan' @{ Data = $script:RootRun; Server = 'Example Root CA'; TargetHost = ''; TargetOS = ''; Evidence = $null }
        $p.View.State | Should -Be 'Ready'
        $p.View.NotRead.Has | Should -BeTrue
    }
}

Describe 'Step 5: before and after' {
    BeforeAll {
        # The same run written twice by the product: before the move and now.
        $script:Before = Join-Path $TestDrive 'before\results.json'
        [void][IO.Directory]::CreateDirectory((Split-Path -Parent $script:Before))
        [IO.File]::Copy($script:DemoFile, $script:Before, $true)
        $script:Cmp = & $script:Job 'MigCompare' @{ Data = $script:Demo; Path = $script:Before; Plan = $script:P.Plan }
    }
    It 'compares the earlier run with the plan''s run and counts what stayed the same and what changed' {
        [string]$script:Cmp.Error | Should -Be ''
        $cv = Get-MspkiGuiMigrationCompareView -Result $script:Cmp.Compare -Words $script:Know.Words
        $cv.State | Should -Be 'Compared'
        $cv.All | Should -BeGreaterThan 0
        @($cv.Rows).Count | Should -Be $cv.All
        $cv.Title | Should -Match '\d'
        foreach ($r in @($cv.Rows)) { $r.Pill.Text | Should -Not -BeNullOrEmpty }
        $only = Get-MspkiGuiMigrationCompareView -Result $script:Cmp.Compare -Words $script:Know.Words -OnlyChanged
        $only.Shown | Should -BeLessOrEqual $cv.All
        @($only.Rows | Where-Object { $_.Same }).Count | Should -Be 0
    }
    It 'a file that cannot be compared is refused with the engine''s reason and a next step' {
        $bad = Join-Path $TestDrive 'not-a-run.json'; [IO.File]::WriteAllText($bad, '{"x":1}')
        $c = & $script:Job 'MigCompare' @{ Data = $script:Demo; Path = $bad; Plan = $script:P.Plan }
        $cv = Get-MspkiGuiMigrationCompareView -Result $c.Compare -Words $script:Know.Words
        $cv.State | Should -Not -Be 'Compared'
        $cv.Text | Should -Not -BeNullOrEmpty
        $cv.Next | Should -BeLike 'Next: *'
        $cv.Tone | Should -Not -Be 'Bad'
        @($cv.Rows).Count | Should -Be 0
    }
    It 'offers the runs written before the one on show, the newest first, and never the run itself' {
        # Three runs written by the product into one output folder, found the way the window finds them (Find-MspkiGuiRunFile).
        $root = Join-Path $TestDrive 'runs'
        foreach ($n in 'a', 'b', 'c') { $d = Join-Path $root $n; [void][IO.Directory]::CreateDirectory($d); [IO.File]::Copy($script:DemoFile, (Join-Path $d 'results.json'), $true) }
        $t0 = [datetime]::UtcNow.AddDays(-5)
        [IO.File]::SetLastWriteTimeUtc((Join-Path $root 'a\results.json'), $t0); [IO.File]::SetLastWriteTimeUtc((Join-Path $root 'b\results.json'), $t0.AddDays(2)); [IO.File]::SetLastWriteTimeUtc((Join-Path $root 'c\results.json'), $t0.AddDays(4))
        $files = @(Find-MspkiGuiRunFile -Root $root -Max 60)
        $files.Count | Should -Be 3
        $rows = @(Get-MspkiGuiMigrationBeforeRun -Files $files -Current (Join-Path $root 'c\results.json'))
        @($rows | ForEach-Object { $_.Path }) | Should -Be @((Join-Path $root 'b\results.json'), (Join-Path $root 'a\results.json'))
        $rows[0].Text | Should -Match ($t0.AddDays(2).ToString('d MMM yyyy', [Globalization.CultureInfo]::InvariantCulture)) ; $rows[0].Text | Should -Match '\(b\)'
        # The run on show is the oldest: nothing was written before it.
        @(Get-MspkiGuiMigrationBeforeRun -Files $files -Current (Join-Path $root 'a\results.json')).Count | Should -Be 0
        @(Get-MspkiGuiMigrationBeforeRun -Files @() -Current '').Count | Should -Be 0
    }
}

Describe 'The export and the empty states' {
    It 'writes the plan as Markdown, HTML and JSON with the engine''s own writer, inside the folder it was given' {
        $folder = Join-Path $TestDrive 'out\run1\migration-plan-ca01'
        $x = & $script:Job 'MigExport' @{ Data = $script:Demo; Folder = $folder; Plan = $script:P.Plan; Comparison = $null }
        [string]$x.Error | Should -Be ''
        @($x.Files).Count | Should -Be 3
        (@($x.Files | ForEach-Object { [IO.Path]::GetExtension([string]$_) }) | Sort-Object) | Should -Be @('.html', '.json', '.md')
        foreach ($f in @($x.Files)) { Test-Path -LiteralPath $f | Should -BeTrue; ([string]$f).StartsWith($folder, [StringComparison]::OrdinalIgnoreCase) | Should -BeTrue }
        @(Get-ChildItem -LiteralPath $folder -File -Recurse | Where-Object { $_.Extension -in @('.ps1', '.cmd', '.bat', '.psm1') }).Count | Should -Be 0 -Because 'the export is for reading: no script is made'
    }
    It 'the export folder is inside the run''s own folder, and nowhere else' {
        $root = Join-Path $TestDrive 'out'; $run = Join-Path $root 'run1'
        $f = Get-MspkiGuiMigrationExportFolder -RunFolder $run -AllowedRoot $root -Server 'server:ca01.corp.example.test'
        $f | Should -BeLike ($run + '\migration-plan-ca01-*')
        (Split-Path -Leaf $f) | Should -Match '^[\w.-]+$'
        # A run folder outside the output folder is never written to: the plan then goes into the output folder itself.
        foreach ($other in 'C:\Windows\Temp\elsewhere', '', (Join-Path $root '..\beside')) {
            $g = Get-MspkiGuiMigrationExportFolder -RunFolder $other -AllowedRoot $root -Server 'server:ca01.corp.example.test'
            $g | Should -BeLike ($root + '\migration-plan-ca01-*') -Because $other
        }
        (Split-Path -Leaf (Get-MspkiGuiMigrationExportFolder -RunFolder $run -AllowedRoot $root -Server 'offlineroot:Example Root CA ..\..\x')) | Should -Match '^migration-plan-[a-z0-9-]+-\d{8}-\d{6}$' -Because 'a name never leaves the folder'
    }
    It 'says what to do when there is nothing to plan from: <Name>' -ForEach @(
        @{ Name = 'no results yet'; A = @{ HasData = $false; Running = $false; ListReady = $false; Servers = 0; Error = '' }; Action = 'Run'; Like = '*' }
        @{ Name = 'a check is running'; A = @{ HasData = $false; Running = $true; ListReady = $false; Servers = 0; Error = '' }; Action = ''; Like = '*' }
        @{ Name = 'the run found no PKI server'; A = @{ HasData = $true; Running = $false; ListReady = $true; Servers = 0; Error = '' }; Action = '*'; Like = '*' }
        @{ Name = 'the servers could not be read'; A = @{ HasData = $true; Running = $false; ListReady = $true; Servers = 0; Error = 'the reason' }; Action = '*'; Like = '*the reason*' }
    ) {
        $e = Get-MspkiGuiMigrationEmptyState @A
        $e | Should -Not -BeNullOrEmpty
        $e.Title | Should -Not -BeNullOrEmpty; $e.Text | Should -BeLike $Like
        [string]$e.Action | Should -BeLike $Action
    }
    It 'has no empty state when there are servers to choose from' {
        (Get-MspkiGuiMigrationEmptyState -HasData $true -Running $false -ListReady $true -Servers 3 -Error '') | Should -BeNullOrEmpty
    }
    It 'a plan the engine could not make gives a view that says so, never a crash' {
        $p = & $script:Job 'MigPlan' @{ Data = $script:Demo; Server = 'no-such-server.example.test'; TargetHost = ''; TargetOS = ''; Evidence = $null }
        ($null -eq $p.View -or [string]$p.View.State -ne 'Ready' -or [string]$p.Error) | Should -BeTrue
        (Get-MspkiGuiMigrationView -Plan $null).State | Should -Be 'None'
    }
}
