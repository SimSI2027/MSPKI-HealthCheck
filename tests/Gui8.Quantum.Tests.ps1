# GUI-8 Priority 2, the pure side (no window): the view model of the "Quantum Readiness" page (src\Gui\GuiQuantum.ps1), built from
# Inventory.QuantumReadiness as the engine produces it (PQC-1): the stage stepper and its one next step, the 2026 to 2040 timeline with
# the two NIST lines and one bar per CA certificate, the hierarchy cards with their chips and their one fact, the inventory with its
# filters and its sort, the plan and learning cards with sources, what the run read, and partial evidence said plainly. Nothing here
# changes the PKI score and nothing offers a fix script (owner decision D53). The window side is tests\Gui8.QuantumWindow.Tests.ps1.
# Fixtures: tests\fixtures\pqc (generic names).

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    $script:GuiFolder = Join-Path $script:RepoRoot 'src\Gui'
    Import-Module $script:ModulePath -Force
    foreach ($guiFile in 'GuiModel.ps1', 'GuiView.ps1', 'GuiQuantum.ps1') { . (Join-Path $script:GuiFolder $guiFile) }
    . (Join-Path $PSScriptRoot 'Gui8.QuantumEstate.ps1')
    # The model as the window gets it: through results.json (dates and flags are then text or JSON values, not .NET objects).
    $script:AsFile = { param($model) [pscustomobject]@{ Inventory = [pscustomobject]@{ QuantumReadiness = ($model | ConvertTo-Json -Depth 12 | ConvertFrom-Json) }; RunInfo = $null } }
    $script:AdminModel = (& $script:Analyze (& $script:Estate)).Model
    $script:UserModel = (& $script:Analyze (& $script:Estate -StandardUser)).Model
    $script:Admin = Get-MspkiGuiQuantumView -Data (& $script:AsFile $script:AdminModel)
    $script:User = Get-MspkiGuiQuantumView -Data (& $script:AsFile $script:UserModel)
    $script:Star = { param([string]$w) if ($w -eq '0') { 0.0 } else { [double]::Parse($w.TrimEnd('*'), [System.Globalization.CultureInfo]::InvariantCulture) } }

    # A hand-made model for the edges the fixtures do not hold (bars outside the axis, an unknown class, stage 0).
    $script:Bar = { param([string]$Id, [string]$Name, [string]$Class, [string]$From, [string]$To, $A30 = $false, $A35 = $false, [string]$Role = 'CA', [string]$Hier = 'Example-Root-CA', [string]$Key = 'RSA 2048')
        [pscustomobject]@{ Id = $Id; Name = $Name; Subject = 'CN=' + $Name; Hierarchy = $Hier; Role = $Role; Class = $Class; ClassLabel = $Class; KeyText = $Key; SignatureText = 'sha256WithRSAEncryption'; ValidFrom = $From; ValidTo = $To; After2030 = $A30; After2035 = $A35 } }
    $script:Hand = {
        param([object[]]$Bars = @(), [int]$Stage = 1, [object[]]$Rows = @())
        $crit = { param($t, $m, $e) [pscustomobject]@{ Text = $t; Met = $m; Evidence = $e } }
        [pscustomobject]@{
            Stage = [pscustomobject]@{ Number = $Stage; Name = $(if ($Stage -gt 0) { @('Know', 'Prepare', 'Pilot', 'Transition')[$Stage - 1] } else { 'Not started' }); Text = 'x'; Partial = $false; PartialReasons = @(); NextStep = 'Next: the next thing.' }
            Stages = @(
                [pscustomobject]@{ Number = 1; Name = 'Know'; Criteria = @((& $crit 'Every CA certificate found has a key and signature algorithm this product can name' ($Stage -ge 1) '6 CA certificate(s), 0 unknown')) }
                [pscustomobject]@{ Number = 2; Name = 'Prepare'; Criteria = @((& $crit 'At least one CA platform can issue ML-DSA' $null '3 could not be checked'), (& $crit 'At least one template can issue post-quantum certificates' $false '0 template(s)')) }
                [pscustomobject]@{ Number = 3; Name = 'Pilot'; Criteria = @((& $crit 'A post-quantum hierarchy with a complete, verified chain' $false '')) }
                [pscustomobject]@{ Number = 4; Name = 'Transition'; Criteria = @((& $crit 'Post-quantum certificates in use outside the pilot' $false '')) }
            )
            Timeline = [pscustomobject]@{ From = 2026; To = 2040; Lines = @([pscustomobject]@{ Year = 2030; Label = 'After 2030: quantum-vulnerable signatures deprecated (NIST IR 8547)' }, [pscustomobject]@{ Year = 2035; Label = 'After 2035: quantum-vulnerable signatures disallowed (NIST IR 8547)' }); Bars = $Bars }
            Hierarchies = @(); Inventory = [pscustomobject]@{ Columns = @(); Rows = $Rows }; Cards = @(); LearningCards = @(); Coverage = @()
            Classes = @(
                [pscustomobject]@{ Id = 'PostQuantum'; Label = 'Post-quantum'; Icon = 'ShieldCheck'; Meaning = 'm1' }, [pscustomobject]@{ Id = 'Composite'; Label = 'Composite'; Icon = 'ShieldHalf'; Meaning = 'm2' }
                [pscustomobject]@{ Id = 'QuantumVulnerable'; Label = 'Quantum-vulnerable'; Icon = 'Hourglass'; Meaning = 'm3' }, [pscustomobject]@{ Id = 'WeakToday'; Label = 'Weak today'; Icon = 'Warning'; Meaning = 'm4' }
                [pscustomobject]@{ Id = 'Unknown'; Label = 'Unknown'; Icon = 'Question'; Meaning = 'm5' })
            Counts = [pscustomobject]@{ CaCertificates = @($Bars).Count; CaQuantumVulnerable = 0; CaAfter2030 = 0; CaAfter2035 = 0; CaPostQuantum = 0 }
            RelyingPartiesScope = 'Covers only the PKI servers this run read and this computer.'
        }
    }
    $script:Row = { param([string]$Subject, [string]$Class, [string]$To, [string]$Touch = 'AD', [string]$Item = 'Certificate', [string]$Role = 'Leaf', [string]$KeyFamily = 'RSA', [string]$Hier = 'Example-Root-CA', [string]$Sig = 'sha256WithRSAEncryption', [string]$SigFamily = 'RSA')
        [pscustomobject]@{ Touchpoint = $Touch; Hierarchy = $Hier; Item = $Item; Role = $Role; Subject = $Subject; Issuer = 'CN=Example-Root-CA'; KeyFamily = $KeyFamily; KeyParameter = $(if ($KeyFamily) { $KeyFamily + ' 2048' } else { '' }); KeyClass = $Class
            SignatureFamily = $SigFamily; SignatureHash = 'SHA256'; SignatureAlgorithm = $Sig; SignatureClass = $Class; Class = $Class; ClassLabel = $Class; ValidFrom = '2026-01-01T00:00:00Z'; ValidTo = $To
            After2030 = ($To -ge '2031'); After2035 = ($To -ge '2036'); SourceAddress = 'ldap://example.test/x'; SizeBytes = 1000; KeyOid = ''; SignatureOid = ''; Thumbprint = ('AB' * 20); RelatedCA = '' } }
}

Describe 'The page is built from the engine''s model, and says what it is' {
    It 'is ready for results with the section, for both accounts' {
        $script:Admin.State | Should -Be 'Ready'
        $script:User.State | Should -Be 'Ready'
        $script:Admin.Model.Stage.Number | Should -Be $script:AdminModel.Stage.Number
    }
    It 'says before the first run what the page will show' {
        $v = Get-MspkiGuiQuantumView -Data $null
        $v.State | Should -Be 'NoRun'
        $v.EmptyTitle | Should -Be 'No results yet'
        $v.EmptyText | Should -Match '2030 and 2035'
    }
    It 'says plainly when the results have no section, and how to get one' {
        $old = [pscustomobject]@{ Inventory = [pscustomobject]@{ EnterpriseCAs = @() } }
        $live = Get-MspkiGuiQuantumView -Data $old
        $live.State | Should -Be 'NoSection'
        $live.EmptyText | Should -Match 'Run the health check again'
        $file = Get-MspkiGuiQuantumView -Data $old -ReadOnly
        $file.EmptyText | Should -Match 'older version'
        $file.EmptyText | Should -Match 'Run the check now'
        (Get-MspkiGuiQuantumView -Data ([pscustomobject]@{ Inventory = [pscustomobject]@{ QuantumReadiness = $null } })).State | Should -Be 'NoSection'
    }
    It 'says on the page that it is planning information: never the score, no fix scripts (D53)' {
        $script:Admin.Note | Should -Match 'never changes the PKI score or the exit code'
        $script:Admin.Note | Should -Match 'no fix scripts'
    }
    It 'sums the CA certificates up in one line from the engine''s own counts' {
        $c = $script:AdminModel.Counts
        $script:Admin.Summary | Should -Match ('^{0} CA certificates: {1} quantum-vulnerable, {2} valid after 2030, {3} valid after 2035, {4} post-quantum or composite\.$' -f $c.CaCertificates, $c.CaQuantumVulnerable, $c.CaAfter2030, $c.CaAfter2035, $c.CaPostQuantum)
    }
}

Describe 'Stage stepper with the next-step sentence' {
    It 'shows the four stages in order, exactly one of them "You are here"' {
        $s = $script:Admin.Stage
        @($s.Steps).Count | Should -Be 4
        @($s.Steps | ForEach-Object { $_.Number }) | Should -Be @(1, 2, 3, 4)
        @($s.Steps | Where-Object { $_.IsCurrent }).Count | Should -Be 1
        ($s.Steps | Where-Object { $_.IsCurrent }).Number | Should -Be $script:AdminModel.Stage.Number
        ($s.Steps | Where-Object { $_.IsCurrent }).StateText | Should -Be 'You are here'
        $s.Steps[-1].IsLast | Should -BeTrue
    }
    It 'gives every step a word and an icon for its state, never a colour alone' {
        foreach ($step in $script:Admin.Stage.Steps) {
            $step.StateText | Should -BeIn @('Reached', 'You are here', 'Next', 'Later')
            $step.Glyph | Should -Not -BeNullOrEmpty
            $step.AutomationName | Should -Be ('Stage {0}, {1}: {2}. {3}' -f $step.Number, $step.Name, $step.StateText, $step.Meaning)
        }
        $n = [int]$script:Admin.Stage.Number
        foreach ($step in $script:Admin.Stage.Steps) {
            $want = $(if ($step.Number -lt $n) { 'Reached' } elseif ($step.Number -eq $n) { 'Current' } elseif ($step.Number -eq $n + 1) { 'Next' } else { 'Later' })
            $step.State | Should -Be $want
        }
    }
    It 'has the headline "Stage N of 4: Name" and the engine''s one next step' {
        $script:Admin.Stage.Headline | Should -Match ('^Stage {0} of 4: {1}' -f $script:AdminModel.Stage.Number, [regex]::Escape($script:AdminModel.Stage.Name))
        $script:Admin.Stage.NextStep | Should -Be ([string]$script:AdminModel.Stage.NextStep)
        $script:Admin.Stage.NextStep | Should -Not -BeNullOrEmpty
    }
    It 'lists what the stage reached was judged on and what the next one needs, each line met, not met or could not check' {
        $v = Get-MspkiGuiQuantumView -Data (& $script:AsFile (& $script:Hand -Stage 1))
        $g = @($v.Stage.CriteriaGroups)
        $g.Count | Should -Be 2
        $g[0].Title | Should -Be 'Stage 1, Know, is reached because'
        $g[1].Title | Should -Be 'Stage 2, Prepare, needs'
        $g[0].Criteria[0].MetText | Should -Be 'Met'
        @($g[1].Criteria | ForEach-Object { $_.MetText }) | Should -Be @('Could not check', 'Not met')
        # A criterion the run could not check is not shown as "not met": its own word, icon and tone.
        $g[1].Criteria[0].Pill.Tone | Should -Be 'Admin'
        $g[1].Criteria[1].Pill.Tone | Should -Be 'Neutral'
        foreach ($c in $g[1].Criteria) { $c.Pill.Glyph | Should -Not -BeNullOrEmpty }
        $g[1].Criteria[0].EvidenceText | Should -Be '(3 could not be checked)'
        $g[0].Criteria[0].EvidenceText | Should -Be '(6 CA certificates, 0 unknown)'
    }
    It 'says "Stage 1 not reached yet" for stage 0 and lists what stage 1 needs' {
        $v = Get-MspkiGuiQuantumView -Data (& $script:AsFile (& $script:Hand -Stage 0))
        $v.Stage.Headline | Should -Be 'Stage 1 not reached yet'
        @($v.Stage.Steps | Where-Object { $_.IsCurrent }).Count | Should -Be 0
        $v.Stage.Steps[0].State | Should -Be 'Next'
        @($v.Stage.CriteriaGroups)[0].Title | Should -Be 'Stage 1, Know, needs'
    }
}

Describe 'Partial evidence is shown honestly (normal user)' {
    It 'marks the stage as partial in the headline and with a badge' {
        $script:UserModel.Stage.Partial | Should -BeTrue
        $script:User.Stage.Partial | Should -BeTrue
        $script:User.Stage.Headline | Should -Match '\(partial\)$'
        $script:User.Stage.Pill.Text | Should -Be 'Partial evidence'
        $script:User.Stage.PartialTitle | Should -Match 'could not read everything'
    }
    It 'names what was not read and the exact right that unlocks it, on the host it applies to (D69)' {
        $text = (@($script:User.Stage.PartialReasons) -join ' ')
        $text | Should -Match 'local Administrators on ca01\.corp\.example\.test'
        $text | Should -Match 'local Administrators on pqc-sub01\.corp\.example\.test'
        $text | Should -Not -Match '\(s\)'
        $text | Should -Match '^[A-Z]'
    }
    It 'does not mark the administrator''s page as partial for the same PKI' {
        $script:Admin.Stage.Partial | Should -BeFalse
        $script:Admin.Stage.Headline | Should -Not -Match 'partial'
        $script:Admin.Stage.Pill | Should -BeNullOrEmpty
    }
    It 'lists every place the page reads with its state in words, and says how many were not read' {
        $cov = $script:User.Coverage
        @($cov.Rows).Count | Should -Be @($script:UserModel.Coverage).Count
        $cov.Partial | Should -BeTrue
        $need = @($cov.Rows | Where-Object { $_.State -eq 'NeedsRights' })
        $need.Count | Should -BeGreaterThan 0
        $need[0].Pill.Text | Should -Be 'Needs rights'
        $need[0].Pill.Tone | Should -Be 'Admin'
        $cov.Summary | Should -Match '^\d+ of \d+ places were read; \d+ places? (was|were) not read in this run\.$'
        foreach ($r in $cov.Rows) { $r.Pill.Text | Should -BeIn @('Read', 'Not read', 'Needs rights', 'Not used', 'Not built yet'); $r.Pill.Glyph | Should -Not -BeNullOrEmpty; $r.Detail | Should -Not -Match '\(s\)|\(ies\)' }
    }
    It 'says what the page covers and what it does not (no computers of the forest are listed, D54)' {
        $script:User.Coverage.Scope | Should -Be ([string]$script:UserModel.RelyingPartiesScope)
        $script:User.Coverage.Scope | Should -Not -BeNullOrEmpty
    }
}

Describe 'Timeline 2026 to 2040 with the 2030 and 2035 lines and one bar per CA certificate' {
    It 'has the years 2026 to 2040 and the two lines, after the 2030 and the 2035 column' {
        $t = $script:Admin.Timeline
        @($t.Years | ForEach-Object { $_.Year }) | Should -Be @(2026..2040)
        @($t.Years | Where-Object { $_.LineAfter } | ForEach-Object { $_.Year }) | Should -Be @(2030, 2035)
        @($t.Lines | ForEach-Object { $_.Year }) | Should -Be @(2030, 2035)
        $t.Lines[0].Label | Should -Match 'deprecated'
        $t.Lines[1].Label | Should -Match 'disallowed'
        $t.Title | Should -Be 'CA certificates, 2026 to 2040'
    }
    It 'places the lines at the end of 2030 and of 2035 on the axis (a third and two thirds of fifteen years)' {
        $t = $script:Admin.Timeline
        $a = & $script:Star $t.ZoneA; $b = & $script:Star $t.ZoneB; $c = & $script:Star $t.ZoneC
        ($a + $b + $c) | Should -BeGreaterThan 999.9
        ($a + $b + $c) | Should -BeLessThan 1000.1
        # 2026-01-01 to 2031-01-01 is 1826 of 5479 days; to 2036-01-01 is 3652.
        [math]::Abs($a - (1826 / 5479 * 1000)) | Should -BeLessThan 0.02
        [math]::Abs(($a + $b) - (3652 / 5479 * 1000)) | Should -BeLessThan 0.02
    }
    It 'has one bar per CA certificate of the model, with the certificate''s thumbprint as its key' {
        $rows = @($script:Admin.Timeline.Rows)
        $rows.Count | Should -Be @($script:AdminModel.Timeline.Bars).Count
        $rows.Count | Should -Be 4
        @($rows | ForEach-Object { $_.Id }) | Should -Be @($script:AdminModel.Timeline.Bars | ForEach-Object { [string]$_.Id })
        foreach ($r in $rows) { $r.Id | Should -Match '^[0-9A-F]{40}$' }
    }
    It 'gives every bar widths that fill the axis exactly, written for any regional setting' {
        foreach ($r in $script:Admin.Timeline.Rows) {
            foreach ($w in $r.W0, $r.WA, $r.WB, $r.WC, $r.W4) { $w | Should -Match '^(0|\d+(\.\d+)?\*)$' }
            if ($r.HasBar) { $sum = 0.0; foreach ($w in $r.W0, $r.WA, $r.WB, $r.WC, $r.W4) { $sum += (& $script:Star $w) }; [math]::Abs($sum - 1000) | Should -BeLessThan 0.1 }
        }
    }
    It 'says the class of every bar in words with an icon, and the key (D51: a post-quantum key shows its level, never a size of 0)' {
        foreach ($r in $script:Admin.Timeline.Rows) {
            $r.ClassPill.Text | Should -BeIn @('Post-quantum', 'Composite', 'Quantum-vulnerable', 'Weak today', 'Unknown')
            $r.ClassPill.Glyph | Should -Not -BeNullOrEmpty
            $r.CryptoText | Should -Not -BeNullOrEmpty
            $r.CryptoText | Should -Not -Match '(^|\s)0 bits?'
            $r.AutomationName | Should -Match ([regex]::Escape($r.ClassPill.Text))
        }
        @($script:Admin.Timeline.Rows | Where-Object { $_.Class -eq 'PostQuantum' } | ForEach-Object { $_.CryptoText }) -join ' ' | Should -Match 'ML-DSA-\d\d'
    }
    It 'marks a quantum-vulnerable certificate that outlives 2035 in words, and splits its bar at the two lines' {
        $rsa = @($script:Admin.Timeline.Rows | Where-Object { $_.Class -eq 'QuantumVulnerable' })
        $rsa.Count | Should -BeGreaterThan 0
        $late = @($rsa | Where-Object { $_.HasAfterPill })[0]
        $late | Should -Not -BeNullOrEmpty
        $late.AfterPill.Text | Should -Be 'Valid after 2035'
        $late.AfterPill.Tone | Should -Be 'Bad'
        @($late.ToneA, $late.ToneB, $late.ToneC) | Should -Be @('Warn', 'Warn', 'Bad')
        $late.QuietA | Should -BeTrue
        (& $script:Star $late.WC) | Should -BeGreaterThan 0
        $late.AutomationName | Should -Match 'valid after 2035'
    }
    It 'does not mark a post-quantum certificate against the two dates: they are about quantum-vulnerable signatures' {
        $pq = @($script:Admin.Timeline.Rows | Where-Object { $_.Class -eq 'PostQuantum' })
        $pq.Count | Should -BeGreaterThan 0
        foreach ($r in $pq) { $r.HasAfterPill | Should -BeFalse; @($r.ToneA, $r.ToneB, $r.ToneC) | Should -Be @('Good', 'Good', 'Good'); $r.QuietA | Should -BeFalse }
    }
    It 'groups the bars by hierarchy: the name of a hierarchy stands over its first bar only' {
        $rows = @($script:Admin.Timeline.Rows)
        $heads = @($rows | Where-Object { $_.ShowHierarchy })
        $heads.Count | Should -Be @($rows | ForEach-Object { $_.Hierarchy } | Select-Object -Unique).Count
        $heads[0].HierarchyText | Should -Match '^Hierarchy of '
    }
    It 'splits a bar exactly at 1 January 2031 and 1 January 2036' {
        $bars = @(
            (& $script:Bar ('A1' * 20) 'Ends with 2030' 'QuantumVulnerable' '2026-01-01T00:00:00Z' '2031-01-01T00:00:00Z'),
            (& $script:Bar ('A2' * 20) 'Through both lines' 'QuantumVulnerable' '2028-01-01T00:00:00Z' '2038-01-01T00:00:00Z' $true $true),
            (& $script:Bar ('A3' * 20) 'Between the lines' 'QuantumVulnerable' '2032-01-01T00:00:00Z' '2034-01-01T00:00:00Z' $true $false)
        )
        $rows = @((Get-MspkiGuiQuantumView -Data (& $script:AsFile (& $script:Hand -Bars $bars))).Timeline.Rows)
        $rows[0].W0 | Should -Be '0'; $rows[0].WB | Should -Be '0'; $rows[0].WC | Should -Be '0'; (& $script:Star $rows[0].WA) | Should -BeGreaterThan 333
        $rows[0].HasAfterPill | Should -BeFalse
        foreach ($w in $rows[1].W0, $rows[1].WA, $rows[1].WB, $rows[1].WC, $rows[1].W4) { (& $script:Star $w) | Should -BeGreaterThan 0 }
        [math]::Abs((& $script:Star $rows[1].WB) - (1826 / 5479 * 1000)) | Should -BeLessThan 0.02
        $rows[1].AfterPill.Text | Should -Be 'Valid after 2035'
        $rows[2].WA | Should -Be '0'; $rows[2].WC | Should -Be '0'; (& $script:Star $rows[2].WB) | Should -BeGreaterThan 0
        $rows[2].AfterPill.Text | Should -Be 'Valid after 2030'; $rows[2].AfterPill.Tone | Should -Be 'Warn'
    }
    It 'says so when a certificate starts before the axis, ends after it, lies outside it or has no dates: never a wrong bar' {
        $bars = @(
            (& $script:Bar ('B1' * 20) 'Started earlier' 'QuantumVulnerable' '2020-01-01T00:00:00Z' '2028-01-01T00:00:00Z'),
            (& $script:Bar ('B2' * 20) 'Ends later' 'QuantumVulnerable' '2027-01-01T00:00:00Z' '2046-01-01T00:00:00Z' $true $true),
            (& $script:Bar ('B3' * 20) 'Long gone' 'WeakToday' '2010-01-01T00:00:00Z' '2020-01-01T00:00:00Z'),
            (& $script:Bar ('B4' * 20) 'Not yet' 'PostQuantum' '2050-01-01T00:00:00Z' '2060-01-01T00:00:00Z'),
            (& $script:Bar ('B5' * 20) 'No dates' 'Unknown' '' '')
        )
        $rows = @((Get-MspkiGuiQuantumView -Data (& $script:AsFile (& $script:Hand -Bars $bars))).Timeline.Rows)
        $rows[0].StartsBefore | Should -BeTrue; $rows[0].W0 | Should -Be '0'; $rows[0].HasBar | Should -BeTrue
        $rows[1].EndsAfter | Should -BeTrue; $rows[1].W4 | Should -Be '0'; $rows[1].SpanText | Should -Be 'valid until 1 Jan 2046 (beyond 2040)'
        $rows[2].HasBar | Should -BeFalse; $rows[2].SpanText | Should -Be 'ended 1 Jan 2020, before the timeline starts'
        $rows[3].HasBar | Should -BeFalse; $rows[3].SpanText | Should -Be 'starts 1 Jan 2050, after the timeline ends'
        $rows[4].HasBar | Should -BeFalse; $rows[4].SpanText | Should -Be 'its dates were not read'
        $rows[4].ClassPill.Text | Should -Be 'Unknown'
    }
    It 'says so when the run found no CA certificate' {
        $t = (Get-MspkiGuiQuantumView -Data (& $script:AsFile (& $script:Hand))).Timeline
        $t.HasRows | Should -BeFalse
        $t.EmptyText | Should -Be 'This run found no CA certificate to draw.'
    }
    It 'explains its colours in words under the timeline' {
        $legend = @($script:Admin.Timeline.Legend)
        $legend.Count | Should -Be 4
        ($legend | ForEach-Object { $_.Text }) -join '|' | Should -Match 'deprecated.*disallowed.*Post-quantum'
    }
}

Describe 'Hierarchy cards with algorithm chips and their Classical / Mixed / Post-quantum fact' {
    It 'has one card per hierarchy with the engine''s fact, in words with an icon' {
        $cards = @($script:Admin.Hierarchies)
        $cards.Count | Should -Be @($script:AdminModel.Hierarchies).Count
        $cards.Count | Should -Be 2
        $word = @{ Classical = 'Classical'; Mixed = 'Mixed'; PostQuantum = 'Post-quantum'; Unclassified = 'Not classified' }
        for ($i = 0; $i -lt $cards.Count; $i++) {
            $cards[$i].Fact | Should -Be ([string]$script:AdminModel.Hierarchies[$i].Fact)
            $cards[$i].FactPill.Text | Should -Be $word[[string]$script:AdminModel.Hierarchies[$i].Fact]
            $cards[$i].FactPill.Glyph | Should -Not -BeNullOrEmpty
            $cards[$i].Meaning | Should -Not -BeNullOrEmpty
            $cards[$i].Title | Should -Be ('Hierarchy of ' + [string]$script:AdminModel.Hierarchies[$i].Root)
        }
        @($cards | ForEach-Object { $_.Fact }) | Should -Contain 'Mixed'
        @($cards | ForEach-Object { $_.Fact }) | Should -Contain 'PostQuantum'
    }
    It 'names the weakest link of a mixed chain (a post-quantum sub under a classical root is not post-quantum)' {
        $mixed = @($script:Admin.Hierarchies | Where-Object { $_.Fact -eq 'Mixed' })[0]
        $mixed.HasWeakestLink | Should -BeTrue
        $mixed.WeakestLink | Should -Match '^Weakest link: .+\.$'
        $mixed.FactPill.Tone | Should -Not -Be 'Good'
        $mixed.Meaning | Should -Match 'quantum-vulnerable signature above it decides'
    }
    It 'shows the chain as chips from the root down: name, role, key and signature, and the class in words with an icon' {
        for ($i = 0; $i -lt 2; $i++) {
            $chips = @($script:Admin.Hierarchies[$i].Chips); $chain = @($script:AdminModel.Hierarchies[$i].Chain)
            $chips.Count | Should -Be $chain.Count
            $chips[0].IsRoot | Should -BeTrue; $chips[0].Indent | Should -Be 0; $chips[0].IndentMargin | Should -Be '0,0,0,6'
            $chips[-1].Indent | Should -BeGreaterThan 0; $chips[-1].IndentMargin | Should -Be '24,0,0,6'
            foreach ($c in $chips) {
                $c.Text | Should -Match ' / '
                $c.ClassPill.Text | Should -Not -BeNullOrEmpty; $c.Glyph | Should -Not -BeNullOrEmpty
                $c.Thumbprint | Should -Match '^[0-9A-F]{40}$'
                $c.AutomationName | Should -Match 'Open the certificate\.$'
            }
        }
        $pq = @($script:Admin.Hierarchies | Where-Object { $_.Fact -eq 'PostQuantum' })[0]
        @($pq.Chips | ForEach-Object { $_.ClassPill.Text } | Select-Object -Unique) | Should -Be @('Post-quantum')
    }
    It 'says which CRLs of the hierarchy were read and how they are signed, or that none was read' {
        $pq = @($script:Admin.Hierarchies | Where-Object { $_.Fact -eq 'PostQuantum' })[0]
        $pq.CrlText | Should -Match '^1 CRL read in this run, signed with '
        $mixed = @($script:Admin.Hierarchies | Where-Object { $_.Fact -eq 'Mixed' })[0]
        $mixed.CrlText | Should -Be 'No CRL of this hierarchy was read in this run.'
    }
}

Describe 'Inventory table: rows, filters and sort' {
    BeforeAll {
        $script:HandRows = @(
            (& $script:Row 'CN=web01.corp.example.test' 'QuantumVulnerable' '2027-06-01T00:00:00Z' 'TLS' 'Certificate' 'TLS (CA host)'),
            (& $script:Row 'CN=Example-PQC-Sub-CA' 'PostQuantum' '2036-06-01T00:00:00Z' 'AD' 'Certificate' 'CA' 'ML-DSA' 'Example-PQC-Root-CA' 'ML-DSA-87' 'ML-DSA'),
            (& $script:Row 'CN=Example-Old-CA' 'WeakToday' '2029-06-01T00:00:00Z' 'AIA' 'Certificate' 'CA' 'RSA' 'Example-Root-CA' 'sha1WithRSAEncryption'),
            (& $script:Row 'CN=Example-Root-CA' 'QuantumVulnerable' '2041-06-01T00:00:00Z' 'CDP' 'CRL' 'CRL' '' 'Example-Root-CA'),
            (& $script:Row 'CN=Strange' 'SomethingNew' '2030-06-01T00:00:00Z' 'ThisComputer' 'Certificate' 'Leaf' 'ECDSA' '' 'ecdsa-with-SHA256' 'ECDSA')
        )
        $script:Inv = (Get-MspkiGuiQuantumView -Data (& $script:AsFile (& $script:Hand -Rows $script:HandRows))).Inventory
    }
    It 'has one row per certificate and CRL of the engine''s inventory' {
        $script:Admin.Inventory.Total | Should -Be @($script:AdminModel.Inventory.Rows).Count
        $script:Admin.Inventory.Total | Should -BeGreaterThan 4
        $script:Admin.CanExport | Should -BeTrue
    }
    It 'names each row by its certificate or CRL, says what it is and where it was found in words' {
        $r = @($script:Inv.Rows)
        $r[0].Name | Should -Be 'web01.corp.example.test'; $r[0].ItemText | Should -Be 'TLS server certificate'; $r[0].Touchpoint | Should -Be 'TLS server'
        $r[1].ItemText | Should -Be 'CA certificate'; $r[1].Touchpoint | Should -Be 'Active Directory'; $r[1].IsCaCertificate | Should -BeTrue
        $r[2].Touchpoint | Should -Be 'CA certificate address (AIA)'
        $r[3].ItemText | Should -Be 'CRL'; $r[3].Touchpoint | Should -Be 'CRL address (CDP)'; $r[3].IsCaCertificate | Should -BeFalse
        $r[4].Touchpoint | Should -Be 'This computer'; $r[4].ItemText | Should -Be 'Certificate'
        $r[0].TouchpointId | Should -Be 'TLS'
    }
    It 'names a row by its own subject, not by the CA it was found for (a root downloaded from a sub CA''s AIA address is the root)' {
        $r = & $script:Row 'CN=Example-Root-CA, DC=example, DC=test' 'QuantumVulnerable' '2041-06-01T00:00:00Z' 'AIA' 'Certificate' 'CA'
        $r.RelatedCA = 'Example-Sub-CA2'
        $row = @((Get-MspkiGuiQuantumView -Data (& $script:AsFile (& $script:Hand -Rows @($r)))).Inventory.Rows)[0]
        $row.Name | Should -Be 'Example-Root-CA'
        $row.Say | Should -Match '^Example-Root-CA, CA certificate'
    }
    It 'writes the class of a row in words with an icon; a class the window does not know is "Unknown", never guessed' {
        @($script:Inv.Rows | ForEach-Object { $_.ClassLabel }) | Should -Be @('Quantum-vulnerable', 'Post-quantum', 'Weak today', 'Quantum-vulnerable', 'Unknown')
        foreach ($r in $script:Inv.Rows) { $r.ClassGlyph | Should -Not -BeNullOrEmpty; $r.ClassTone | Should -BeIn @('Good', 'Info', 'Warn', 'Bad', 'Neutral') }
        @($script:Inv.Rows | ForEach-Object { $_.ClassGlyph } | Select-Object -Unique).Count | Should -Be 4
    }
    It 'says in words what the end date means against 2030 and 2035, and "not affected" for a post-quantum item' {
        @($script:Inv.Rows | ForEach-Object { $_.AfterText }) | Should -Be @('ends before 2031', 'not affected', 'ends before 2031', 'valid after 2035', 'ends before 2031')
        $script:Inv.Rows[0].ValidToText | Should -Be '1 Jun 2027'
    }
    It 'gives a row one sentence for a screen reader' {
        $script:Inv.Rows[1].Say | Should -Be 'Example-PQC-Sub-CA, CA certificate, Post-quantum, key ML-DSA 2048, signature ML-DSA-87, hierarchy Example-PQC-Root-CA, found at Active Directory, valid to 1 Jun 2036, not affected by the 2030 and 2035 dates'
    }
    It 'offers four filters, each with "all" first and only values that occur' {
        $script:Inv.Classes | Should -Be @('All classes', 'Post-quantum', 'Quantum-vulnerable', 'Unknown', 'Weak today')
        $script:Inv.Families | Should -Be @('All families', 'ECDSA', 'ML-DSA', 'RSA')
        $script:Inv.Hierarchies | Should -Be @('All hierarchies', 'Example-PQC-Root-CA', 'Example-Root-CA')
        $script:Inv.Touchpoints[0] | Should -Be 'Everywhere'
        @($script:Inv.Touchpoints).Count | Should -Be 6
    }
    It 'filters by class, family, hierarchy and place, and by every word of the search' {
        $rows = @($script:Inv.Rows)
        @(Select-MspkiGuiQuantumRow -Rows $rows).Count | Should -Be 5
        @(Select-MspkiGuiQuantumRow -Rows $rows -Class 'All classes' -Family 'All families' -Hierarchy 'All hierarchies' -Touchpoint 'Everywhere').Count | Should -Be 5
        @(Select-MspkiGuiQuantumRow -Rows $rows -Class 'Quantum-vulnerable').Count | Should -Be 2
        @(Select-MspkiGuiQuantumRow -Rows $rows -Family 'ML-DSA' | ForEach-Object { $_.Name }) | Should -Be @('Example-PQC-Sub-CA')
        @(Select-MspkiGuiQuantumRow -Rows $rows -Hierarchy 'Example-Root-CA').Count | Should -Be 3
        @(Select-MspkiGuiQuantumRow -Rows $rows -Touchpoint 'CRL address (CDP)' | ForEach-Object { $_.ItemText }) | Should -Be @('CRL')
        @(Select-MspkiGuiQuantumRow -Rows $rows -Search 'EXAMPLE  sha1' | ForEach-Object { $_.Name }) | Should -Be @('Example-Old-CA')
        @(Select-MspkiGuiQuantumRow -Rows $rows -Class 'Quantum-vulnerable' -Search 'crl' | ForEach-Object { $_.ItemText }) | Should -Be @('CRL')
        @(Select-MspkiGuiQuantumRow -Rows $rows -Search 'nothing-like-this').Count | Should -Be 0
    }
    It 'sorts by a column, both ways; "Valid to" as a date and "Class" in the order of the classes' {
        $rows = @($script:Inv.Rows)
        @(Select-MspkiGuiQuantumRow -Rows $rows -SortBy 'ValidTo' | ForEach-Object { $_.ValidToText }) | Should -Be @('1 Jun 2027', '1 Jun 2029', '1 Jun 2030', '1 Jun 2036', '1 Jun 2041')
        @(Select-MspkiGuiQuantumRow -Rows $rows -SortBy 'ValidTo' -Descending | ForEach-Object { $_.ValidToText }) | Should -Be @('1 Jun 2041', '1 Jun 2036', '1 Jun 2030', '1 Jun 2029', '1 Jun 2027')
        @(Select-MspkiGuiQuantumRow -Rows $rows -SortBy 'ValidToText' | ForEach-Object { $_.ValidToText })[0] | Should -Be '1 Jun 2027'
        @(Select-MspkiGuiQuantumRow -Rows $rows -SortBy 'ClassOrder' | ForEach-Object { $_.ClassLabel }) | Should -Be @('Post-quantum', 'Quantum-vulnerable', 'Quantum-vulnerable', 'Unknown', 'Weak today')
        @(Select-MspkiGuiQuantumRow -Rows $rows -SortBy 'Name' | ForEach-Object { $_.Name })[0] | Should -Be 'Example-Old-CA'
        @(Select-MspkiGuiQuantumRow -Rows $rows -SortBy 'Name' -Descending | ForEach-Object { $_.Name })[0] | Should -Be 'web01.corp.example.test'
        # Rows that are equal in the sorted column keep the order the run listed them in.
        @(Select-MspkiGuiQuantumRow -Rows $rows -SortBy 'ClassOrder' | Where-Object { $_.ClassLabel -eq 'Quantum-vulnerable' } | ForEach-Object { $_.Seq }) | Should -Be @(1, 4)
        @(Select-MspkiGuiQuantumRow -Rows $rows -SortBy 'NoSuchColumn').Count | Should -Be 5
    }
    It 'has a heading for every column of the table' {
        @($script:Inv.Columns | ForEach-Object { $_.Head }) | Should -Be @('Certificate or CRL', 'Item', 'Class', 'Key', 'Signature', 'Hierarchy', 'Found at', 'Valid to', '2030 and 2035')
    }
}

Describe 'Plan cards and learning cards with sources' {
    It 'has one plan card per Quantum Readiness finding: what was found, why it matters, what to plan' {
        $plan = @($script:Admin.Cards.Plan)
        $plan.Count | Should -Be @($script:AdminModel.Cards).Count
        $plan.Count | Should -BeGreaterThan 0
        foreach ($c in $plan) {
            $c.Id | Should -Match '^PQ-\d\d$'
            $c.FindingId | Should -Not -BeNullOrEmpty
            $c.Title | Should -Not -BeNullOrEmpty; $c.WhatWasFound | Should -Not -BeNullOrEmpty; $c.WhyItMatters | Should -Not -BeNullOrEmpty; $c.WhatToPlan | Should -Not -BeNullOrEmpty
            $c.WhatWasFound | Should -Not -Match '\(s\)|\d{4}-\d\d-\d\dT'
            foreach ($i in $c.Items) { $i | Should -Not -Match '\d{4}-\d\d-\d\dT' }
        }
    }
    It 'gives every plan card its sources with title, publisher and address' {
        foreach ($c in $script:Admin.Cards.Plan) {
            $c.HasSources | Should -BeTrue -Because $c.Id
            foreach ($s in $c.Sources) { $s.Url | Should -Match '^https://'; $s.Text | Should -Match '\(.+\)$'; $s.AutomationName | Should -Match '^Copy the address of the source: ' }
        }
    }
    It 'shows the first six items of a long list and says how many more there are' {
        $m = & $script:Hand
        $m.Cards = @([pscustomobject]@{ FindingId = 'F0001'; Id = 'PQ-03'; Title = 'Weak today'; Target = 'Weak today'; WhatWasFound = '9 certificate(s) are weak.'; WhyItMatters = 'w'; WhatToPlan = 'p'; Items = @(1..9 | ForEach-Object { 'item {0}' -f $_ }); Sources = @() })
        $c = @((Get-MspkiGuiQuantumView -Data (& $script:AsFile $m)).Cards.Plan)[0]
        @($c.Items).Count | Should -Be 6
        $c.MoreItems | Should -Be 'and 3 more: open the finding to see them all'
        $c.WhatWasFound | Should -Be '9 certificates are weak.'
        $c.HasSources | Should -BeFalse
    }
    It 'has the learning cards of the engine''s knowledge file, each with text and sources' {
        $learn = @($script:Admin.Cards.Learning)
        $learn.Count | Should -Be @($script:AdminModel.LearningCards).Count
        $learn.Count | Should -BeGreaterOrEqual 5
        foreach ($l in $learn) { $l.Title | Should -Not -BeNullOrEmpty; $l.Text | Should -Not -BeNullOrEmpty; $l.HasSources | Should -BeTrue -Because $l.Title; foreach ($s in $l.Sources) { $s.Url | Should -Match '^https://' } }
    }
    It 'says so when the run produced no Quantum Readiness finding' {
        $c = (Get-MspkiGuiQuantumView -Data (& $script:AsFile (& $script:Hand))).Cards
        $c.HasPlan | Should -BeFalse
        $c.PlanEmptyText | Should -Be 'This run produced no Quantum Readiness finding.'
    }
}

Describe 'Colour never carries meaning alone' {
    It 'gives the five classes five different words and five different icons, with the engine''s meaning of each' {
        $classes = @($script:Admin.Classes)
        @($classes | ForEach-Object { $_.Id }) | Should -Be @('PostQuantum', 'Composite', 'QuantumVulnerable', 'WeakToday', 'Unknown')
        @($classes | ForEach-Object { $_.Label } | Select-Object -Unique).Count | Should -Be 5
        @($classes | ForEach-Object { $_.Glyph } | Select-Object -Unique).Count | Should -Be 5
        foreach ($c in $classes) { $c.Meaning | Should -Not -BeNullOrEmpty }
    }
    It 'uses the engine''s label for a class and falls back to plain words without it' {
        (Get-MspkiGuiQuantumClassPill -Class 'PostQuantum' -Classes @([pscustomobject]@{ Id = 'PostQuantum'; Label = 'Post-quantum (PQC)' })).Text | Should -Be 'Post-quantum (PQC)'
        (Get-MspkiGuiQuantumClassPill -Class 'WeakToday').Text | Should -Be 'Weak today'
        (Get-MspkiGuiQuantumClassPill -Class 'NotAClass').Text | Should -Be 'Unknown'
        (Get-MspkiGuiQuantumClassPill -Class '').Text | Should -Be 'Unknown'
    }
}

Describe 'Engine text is written for people (display only)' {
    It 'writes "<Text>" as "<Want>"' -TestCases @(
        @{ Text = 'the build and key provider of 3 of 3 CA host(s) were not read'; Want = 'the build and key provider of 3 of 3 CA hosts were not read' }
        @{ Text = '1 CA certificate(s), 0 unknown'; Want = '1 CA certificate, 0 unknown' }
        @{ Text = '0 template(s)'; Want = '0 templates' }
        @{ Text = '8 CA certificate copy(ies) downloaded'; Want = '8 CA certificate copies downloaded' }
        @{ Text = '1 CA certificate copy(ies) downloaded'; Want = '1 CA certificate copy downloaded' }
        @{ Text = '1 OCSP answer(s) and responder certificate(s)'; Want = '1 OCSP answer and responder certificates' }
        @{ Text = 'valid until 2045-01-10T09:00:00Z'; Want = 'valid until 10 Jan 2045, 09:00 UTC' }
        @{ Text = 'Nothing to change here.'; Want = 'Nothing to change here.' }
        @{ Text = ''; Want = '' }
    ) {
        Format-MspkiGuiQuantumText -Text $Text | Should -Be $Want
    }
}

Describe 'The Overview''s Quantum Readiness line' {
    It 'gives the stage, the count of quantum-vulnerable CA certificates and the next step' {
        $line = Get-MspkiGuiQuantumOverviewLine -Data (& $script:AsFile $script:UserModel)
        $line.Title | Should -Be 'Quantum Readiness'
        $line.Headline | Should -Be $script:User.Stage.Headline
        $line.Partial | Should -BeTrue
        $c = $script:UserModel.Counts
        $line.Text | Should -Be ('{0} of {1} CA certificates are quantum-vulnerable; {2} valid after 2035.' -f $c.CaQuantumVulnerable, $c.CaCertificates, $(if ([int]$c.CaAfter2035 -eq 1) { '1 stays' } else { '{0} stay' -f $c.CaAfter2035 }))
        $line.NextStep | Should -Be ([string]$script:UserModel.Stage.NextStep)
        $line.Note | Should -Match 'never changes the PKI score'
    }
    It 'is not there for results without the section' {
        Get-MspkiGuiQuantumOverviewLine -Data ([pscustomobject]@{ Inventory = [pscustomobject]@{ EnterpriseCAs = @() } }) | Should -BeNullOrEmpty
        Get-MspkiGuiQuantumOverviewLine -Data $null | Should -BeNullOrEmpty
    }
}

Describe 'Layout rule and the limits of the page' {
    It 'puts the cards in two columns from 892 px and in one below' {
        Get-MspkiGuiQuantumColumnCount -Width 891 | Should -Be 1
        Get-MspkiGuiQuantumColumnCount -Width 892 | Should -Be 2
        Get-MspkiGuiQuantumColumnCount -Width 0 | Should -Be 1
    }
    It 'fits the inventory''s columns to the page: the least needed leave first, and the name keeps 170 px or more' {
        $fixed = { param($p) ($p.PSObject.Properties | ForEach-Object { [double]$_.Value } | Measure-Object -Sum).Sum }
        $wide = Get-MspkiGuiQuantumColumnPlan -Width 1640
        @($wide.PSObject.Properties | Where-Object { [double]$_.Value -le 0 }).Count | Should -Be 0
        $w125 = Get-MspkiGuiQuantumColumnPlan -Width 1254
        $w125.Touchpoint | Should -Be 0; $w125.Hierarchy | Should -BeGreaterThan 0; $w125.ItemText | Should -BeGreaterThan 0
        $w150 = Get-MspkiGuiQuantumColumnPlan -Width 998
        $w150.Touchpoint | Should -Be 0; $w150.Hierarchy | Should -Be 0; $w150.ItemText | Should -BeGreaterThan 0
        foreach ($w in 974, 998, 1180, 1254, 1330, 1540, 1640, 2400) { ($w - 28 - (& $fixed (Get-MspkiGuiQuantumColumnPlan -Width $w))) | Should -BeGreaterOrEqual 170 -Because "width $w" }
        # The keys are the sort paths of the table's columns.
        @($wide.PSObject.Properties | ForEach-Object { $_.Name }) | Should -Be @('ItemText', 'ClassOrder', 'KeyText', 'SignatureText', 'Hierarchy', 'Touchpoint', 'ValidTo', 'AfterText')
    }
    It 'gives a post-quantum key and signature their whole text (D51), and lets the item column go first for it on a narrow page' {
        $long = 'ML-DSA-87 . NIST category 5'.Length
        $classic = Get-MspkiGuiQuantumColumnPlan -Width 974 -KeyChars 8 -SignatureChars 23
        $pq = Get-MspkiGuiQuantumColumnPlan -Width 974 -KeyChars $long -SignatureChars $long
        $pq.KeyText | Should -BeGreaterOrEqual 190; $pq.SignatureText | Should -BeGreaterOrEqual 190
        $pq.KeyText | Should -BeGreaterThan $classic.KeyText
        $classic.ItemText | Should -BeGreaterThan 0
        $pq.ItemText | Should -Be 0; $pq.ClassOrder | Should -BeGreaterThan 0; $pq.ValidTo | Should -BeGreaterThan 0; $pq.AfterText | Should -BeGreaterThan 0
        $fixed = { param($p) ($p.PSObject.Properties | ForEach-Object { [double]$_.Value } | Measure-Object -Sum).Sum }
        foreach ($w in 974, 998, 1254, 1640) { ($w - 28 - (& $fixed (Get-MspkiGuiQuantumColumnPlan -Width $w -KeyChars $long -SignatureChars $long))) | Should -BeGreaterOrEqual 170 -Because "width $w" }
        # The inventory says how long its longest key and signature are.
        $script:Admin.Inventory.KeyChars | Should -BeGreaterOrEqual 'ML-DSA-65'.Length
        $script:Admin.Inventory.SignatureChars | Should -BeGreaterThan 0
    }
    It 'keeps the view model pure: no window type, no file, no network, nothing run' {
        $src = [System.IO.File]::ReadAllText((Join-Path $script:GuiFolder 'GuiQuantum.ps1'))
        $src | Should -Not -Match '\[System\.Windows\.'
        $src | Should -Not -Match '\[System\.(IO|Net)\.'
        $src | Should -Not -Match '(?i)Start-Process|Invoke-Item|Invoke-Expression|Invoke-WebRequest'
    }
    It 'offers no fix script on the page and runs nothing (D53; the product never runs a script)' {
        foreach ($name in 'GuiQuantum.ps1', 'GuiQuantumPage.ps1') {
            $src = [System.IO.File]::ReadAllText((Join-Path $script:GuiFolder $name))
            $src | Should -Not -Match '(?i)FixScript|Open-MspkiGuiFixSheet|Copy fix script' -Because $name
            $src | Should -Not -Match '(?i)Start-Process|Invoke-Item|Invoke-Expression|\biex\b' -Because $name
        }
    }
}
