# MIG-GUI, the window side: the real window, off-screen, on the "Plan a migration" page and on the Migration view of the Discovery
# map (docs\MIG-GUI.md). Results files written by the product: the example.test fixture (tests\fixtures\demo-results-v2.json) as a run
# of this window and as a file opened from disk, and the product-made run with two offline roots of tests\MigrationRealFiles.ps1 with
# the results file of a root itself. The journey from start to end: choose a server, the answer, what depends on it, the runbook, the
# map in three states, the offline root's file, before and after, the export. The page plans and never acts: it runs no command, it
# copies one step at a time, and a plan from a file opened from disk copies and exports nothing. The pure side is
# tests\MigGui.View.Tests.ps1.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    $script:GuiFolder = Join-Path $script:RepoRoot 'src\Gui'

    function Invoke-InStaRunspace {
        param([string]$Script, [object[]]$Arguments = @())
        $rs = [System.Management.Automation.Runspaces.RunspaceFactory]::CreateRunspace()
        $rs.ApartmentState = [System.Threading.ApartmentState]::STA
        $rs.ThreadOptions = [System.Management.Automation.Runspaces.PSThreadOptions]::ReuseThread
        $rs.Open()
        $ps = [System.Management.Automation.PowerShell]::Create()
        $ps.Runspace = $rs
        [void]$ps.AddScript($Script)
        foreach ($a in $Arguments) { [void]$ps.AddArgument($a) }
        try {
            $out = @((Invoke-TestStaWindow -PowerShell $ps))
            if ($ps.Streams.Error.Count -gt 0) { throw ($ps.Streams.Error | ForEach-Object { $_.ToString() }) -join '; ' }
            return $out
        }
        finally { [void](Close-TestStaRunspace -PowerShell $ps); $ps.Dispose(); $rs.Dispose() }
    }

    Import-Module $script:ModulePath -Force
    . (Join-Path $PSScriptRoot 'MigrationFixture.ps1')
    # The page works with the clock of this computer: the product-made files are dated from now.
    $script:Now = [datetime]::UtcNow
    . (Join-Path $PSScriptRoot 'MigrationRealFiles.ps1')
    $script:OutRoot = Join-Path $TestDrive 'out'
    $fixture = Join-Path $script:FixturePath 'demo-results-v2.json'
    # Two runs of the same estate in the output folder: the one made before the move, and the one on show.
    $script:BeforeRun = Join-Path $script:OutRoot 'run-before\results.json'
    $script:Run = Join-Path $script:OutRoot 'run-now\results.json'
    foreach ($p in $script:BeforeRun, $script:Run) { [void][IO.Directory]::CreateDirectory((Split-Path -Parent $p)); [IO.File]::Copy($fixture, $p, $true) }
    # (A copy keeps the date of the fixture: the run on show was written now, the one before the move three days ago.)
    [IO.File]::SetLastWriteTimeUtc($script:BeforeRun, [datetime]::UtcNow.AddDays(-3)); [IO.File]::SetLastWriteTimeUtc($script:Run, [datetime]::UtcNow)
    # The run with two offline roots (written by the product), and the results file of the first root itself: fresh, and one of a
    # root that is not in the run.
    # (Its CA hosts turned the read of their settings down: what the page says then, with the right and the host.)
    [void](& $script:RealRunOf -Refused)
    $made = @(Get-ChildItem -LiteralPath $TestDrive -Filter 'run-*.json' | Sort-Object LastWriteTimeUtc | Select-Object -Last 1)[0]
    $script:RootRun = Join-Path $TestDrive 'out-roots\run-roots\results.json'
    [void][IO.Directory]::CreateDirectory((Split-Path -Parent $script:RootRun)); [IO.File]::Copy($made.FullName, $script:RootRun, $true)
    $script:RootFile = & $script:FileOf
    $script:ForeignFile = & $script:FileOf -My @($script:cOther.Public) -Trusted @($script:cOther.Public) -Computer 'OTHERROOT'
    $script:Limit = InModuleScope MspkiHealthCheck { $script:MspkiOfflineEvidenceLimit }

    $script:W = (Invoke-InStaRunspace -Arguments @($script:GuiFolder, $script:ModulePath, $script:Run, $script:BeforeRun, $script:RootRun, $script:RootFile, $script:ForeignFile, $script:OutRoot) -Script {
            param($folder, $module, $run, $beforeRun, $rootRun, $rootFile, $foreignFile, $outRoot)
            Import-Module $module -Force
            . (Join-Path $folder 'GuiModel.ps1'); . (Join-Path $folder 'GuiView.ps1'); . (Join-Path $folder 'GuiEntity.ps1'); . (Join-Path $folder 'GuiApp.ps1'); . (Join-Path $folder 'GuiSnapshot.ps1')
            . (Join-Path $folder '..\..\tests\TestTiming.ps1')
            Import-MspkiGuiAssembly
            # Nothing leaves the test: the clipboard and a message box are recorded, a file dialog answers with the file the test names, and
            # "Windows animations off" is a switch of the test.
            $script:Copied = New-Object System.Collections.ArrayList
            $script:Messages = New-Object System.Collections.ArrayList
            $script:DialogFile = ''
            $script:Still = $false
            function Set-MspkiGuiClipboard { param([string]$Text) [void]$script:Copied.Add($Text); return $true }
            function Show-MspkiGuiMessage { param([string]$Text, [string]$Title) [void]$script:Messages.Add($Text) }
            function Invoke-MspkiGuiMigrationFileDialog { param([string]$Title) return [string]$script:DialogFile }
            function Test-MspkiGuiReducedMotion { return [bool]$script:Still }
            $win = Initialize-MspkiGuiApplication -ModulePath $module -XamlPath (Join-Path $folder 'MainWindow.xaml') -OutputPath $outRoot -OpenResults $run
            $g = $script:MspkiGui; $ui = $g.Ui
            $g.MapSync = $true
            $win.WindowStartupLocation = 'Manual'; $win.Left = -32000; $win.Top = 0; $win.Width = 1360; $win.Height = 860; $win.ShowInTaskbar = $false; $win.Show(); [void]$win.Activate()
            $settle = { [void](Wait-MspkiGuiMapIdle); Wait-MspkiGuiIdle -Rounds 3 }
            & $settle
            $r = [ordered]@{}
            $m = Get-MspkiGuiMigrationState

            # ----- helpers -----
            $all = {
                param($top, [scriptblock]$test)
                $out = New-Object System.Collections.ArrayList
                $st = New-Object System.Collections.Stack
                $st.Push($top)
                while ($st.Count -gt 0) {
                    $el = $st.Pop()
                    if ($el -is [System.Windows.UIElement] -and -not $el.IsVisible) { continue }
                    if (& $test $el) { [void]$out.Add($el) }
                    if ($el -is [System.Windows.Media.Visual]) { $c = [System.Windows.Media.VisualTreeHelper]::GetChildrenCount($el); for ($i = $c - 1; $i -ge 0; $i--) { $st.Push([System.Windows.Media.VisualTreeHelper]::GetChild($el, $i)) } }
                }
                $out.ToArray()
            }
            $words = { param($tb) if ($tb.Inlines.Count -gt 0) { (@($tb.Inlines | ForEach-Object { if ($_ -is [System.Windows.Documents.Run]) { $_.Text } }) -join '') } else { [string]$tb.Text } }
            $click = { param($b) $b.RaiseEvent((New-Object System.Windows.RoutedEventArgs([System.Windows.Controls.Primitives.ButtonBase]::ClickEvent))); & $settle }
            $nameOf = {
                param($el)
                $n = [string][System.Windows.Automation.AutomationProperties]::GetName($el)
                if (-not $n -and $el -is [System.Windows.Controls.ContentControl] -and $el.Content -is [string]) { $n = [string]$el.Content }
                if (-not $n) { $t = @(& $all $el { param($v) $v -is [System.Windows.Controls.TextBlock] -and [string]$v.Text })[0]; if ($null -ne $t) { $n = [string]$t.Text } }
                $n
            }
            $isControl = { param($v) ($v -is [System.Windows.Controls.Primitives.ButtonBase] -or $v -is [System.Windows.Controls.ComboBox] -or $v -is [System.Windows.Controls.TextBox] -or $v -is [System.Windows.Controls.ListBox] -or $v -is [System.Windows.Controls.DataGrid] -or $v -is [System.Windows.Controls.Expander]) -and $v.Focusable -and $v.IsEnabled }
            # Every control of the page that takes the keyboard, with the name a screen reader says; the ones without a name.
            $unnamed = { param($top) @(& $all $top $isControl | Where-Object { -not (& $nameOf $_) } | ForEach-Object { $_.GetType().Name + ':' + [string]$_.Name }) }
            # Tab from an element: the names of what takes the keyboard next, until it comes round or -Max.
            $tabFrom = {
                param($start, [int]$max = 30)
                [void]$start.Focus(); & $settle
                $seen = New-Object System.Collections.ArrayList
                for ($i = 0; $i -lt $max; $i++) {
                    $cur = [System.Windows.Input.Keyboard]::FocusedElement
                    if ($null -eq $cur) { break }
                    [void]$cur.MoveFocus((New-Object System.Windows.Input.TraversalRequest([System.Windows.Input.FocusNavigationDirection]::Next)))
                    $now = [System.Windows.Input.Keyboard]::FocusedElement
                    if ($null -eq $now -or [object]::ReferenceEquals($now, $cur)) { break }
                    $n = [string]$now.Name; if (-not $n) { $n = $now.GetType().Name }
                    [void]$seen.Add($n)
                }
                $seen.ToArray()
            }
            $liveOf = { param([string]$file) $d = Read-MspkiGuiResults -Path $file; [pscustomobject]@{ RunInfo = $d.RunInfo; Inventory = $d.Inventory; Findings = @($d.Findings); ExitCode = $d.ExitCode; OutputFolder = (Split-Path -Parent $file); ResultsPath = $file; ReportPath = '' } }
            $before = @(Get-ChildItem -LiteralPath $outRoot -Recurse -File | ForEach-Object { $_.FullName })

            # ===== The place of the page and its keys =====
            $r.Pages = [int]$ui.Tabs.Items.Count
            $r.NavTags = (@($ui.NavList.Items | ForEach-Object { [string]$_.Tag }) -join ',')
            [void](Invoke-MspkiGuiShortcut -Key 'M' -Ctrl $true -Alt $false -Shift $true); & $settle
            $r.KeyM = [string]$ui.Tabs.SelectedItem.Name; $r.KeyMNav = [string]$ui.NavList.SelectedItem.Tag
            [void](Invoke-MspkiGuiShortcut -Key 'Q' -Ctrl $true -Alt $false -Shift $true); & $settle
            $r.KeyQ = [string]$ui.Tabs.SelectedItem.Name
            [void](Invoke-MspkiGuiShortcut -Key 'M' -Ctrl $true -Alt $false -Shift $false); & $settle
            $r.CtrlMAlone = [string]$ui.Tabs.SelectedItem.Name
            $navItem = @($ui.NavList.Items | Where-Object { [string]$_.Tag -eq 'TabMigration' })[0]
            $r.NavTip = [string]$navItem.ToolTip
            $r.NavName = [string][System.Windows.Automation.AutomationProperties]::GetName($navItem)
            $r.PalettePage = (@(Get-MspkiGuiPalettePage | Where-Object { $_.Action -eq 'page:11' } | ForEach-Object { '{0}={1}' -f $_.Title, $_.Shortcut }) -join '|')
            $r.PaletteCommands = (@(Get-MspkiGuiPaletteCommand | Where-Object { $_.Action -like 'cmd:mig*' } | ForEach-Object { $_.Action }) -join ',')
            $r.PaletteNoPlan = (@(Get-MspkiGuiPaletteCommand -Available (Get-MspkiGuiCommandAvailability) | Where-Object { $_.Action -like 'cmd:mig*' } | ForEach-Object { $_.Action }) -join ',')

            # ===== A results file opened from disk: a plan for reading =====
            Select-MspkiGuiTab -Index 11; & $settle
            $r.SubText = [string]$ui.TxtMgSub.Text
            $r.RoServers = [int]$ui.MgServers.Items.Count
            $r.RoLoaded = [bool]$m.Loaded
            $r.RoBar = [string]$ui.MgReadOnly.Visibility; $r.RoBarText = [string]$ui.TxtMgReadOnly.Text
            $r.RoPlanButtonFirst = [bool]$ui.BtnMgPlan.IsEnabled; $r.RoHintFirst = [string]$ui.TxtMgPlanHint.Text
            [void](Select-MspkiGuiMigrationServer -Id 'server:ca01.corp.example.test'); & $click $ui.BtnMgPlan
            $r.RoStep = [string]$m.Step; $r.RoView = ($null -ne $m.View)
            Set-MspkiGuiMigrationStep -Step Runbook; & $settle
            $r.RoCopyStep = [bool]$ui.BtnMgCopyStep.IsEnabled; $r.RoCopyCommand = [bool]$ui.BtnMgCopyCommand.IsEnabled
            $r.RoCopyTip = [string]$ui.BtnMgCopyStep.ToolTip
            $r.RoCopyResult = [bool](Copy-MspkiGuiMigrationStep); $r.RoCopyCmdResult = [bool](Copy-MspkiGuiMigrationStep -CommandOnly)
            $r.RoExportButtons = ('{0}/{1}' -f [bool]$ui.BtnMgExport.IsEnabled, [bool]$ui.BtnMgExport2.IsEnabled)
            $r.RoExportResult = [bool](Export-MspkiGuiMigrationPlan); & $settle
            $r.RoCopied = [int]$script:Copied.Count
            $r.RoNewFiles = @(Get-ChildItem -LiteralPath $outRoot -Recurse -File | Where-Object { $before -notcontains $_.FullName -and $_.Name -ne 'gui-state.json' }).Count
            $r.RoPaletteExport = [bool](Get-MspkiGuiCommandAvailability).migexport

            # ===== A run of this window: the journey =====
            $live = & $liveOf $run
            Show-MspkiGuiRunResult -Result $live; & $settle
            [void](Invoke-MspkiGuiShortcut -Key 'M' -Ctrl $true -Alt $false -Shift $true); & $settle
            $r.LiveLoaded = [bool]$m.Loaded; $r.LiveBar = [string]$ui.MgReadOnly.Visibility
            $r.LiveStep = [string]$m.Step; $r.LiveEmpty = [string]$ui.MgEmpty.Visibility
            # Step 1.
            $r.ChooseLead = [string]$ui.TxtMgChooseLead.Text
            $ui.MgServers.UpdateLayout()
            $cards = @(& $all $ui.MgServers { param($v) $v -is [System.Windows.Controls.RadioButton] })
            $r.Cards = $cards.Count; $r.Servers = @($m.Servers).Count
            $r.CardNames = (@($cards | ForEach-Object { [string][System.Windows.Automation.AutomationProperties]::GetName($_) }) -join ' || ')
            $r.CardsWithoutFocusRing = @($cards | Where-Object { $null -eq $_.FocusVisualStyle }).Count
            $r.CardReasonShown = @(& $all $ui.MgServers { param($v) $v -is [System.Windows.Controls.TextBlock] -and (& $words $v) -like '*A reason to move it*' }).Count
            $r.ServersWithReason = @($m.Servers | Where-Object { $_.HasReasons }).Count
            $r.PlanButtonBefore = [bool]$ui.BtnMgPlan.IsEnabled; $r.HintBefore = [string]$ui.TxtMgPlanHint.Text
            # The cards stand two in a row; a row is as tall as its taller card, not as tall as the tallest card of the whole list.
            $rows = @{}
            foreach ($c in $cards) { $at = $c.TransformToAncestor($ui.MgServers).Transform((New-Object System.Windows.Point(0, 0))); $k = [string][int][math]::Round($at.Y); if (-not $rows.ContainsKey($k)) { $rows[$k] = New-Object System.Collections.ArrayList }; [void]$rows[$k].Add([pscustomobject]@{ X = [int][math]::Round($at.X); H = [int][math]::Round($c.ActualHeight); W = [int][math]::Round($c.ActualWidth) }) }
            $r.CardRows = $rows.Count
            $r.CardRowMost = [int](@($rows.Values | ForEach-Object { $_.Count }) | Measure-Object -Maximum).Maximum
            $r.CardRowsUneven = @($rows.Values | Where-Object { @($_ | ForEach-Object { $_.H } | Sort-Object -Unique).Count -gt 1 }).Count
            $r.CardHeights = (@($rows.Keys | Sort-Object { [int]$_ } | ForEach-Object { [string]@($rows[$_])[0].H }) -join ",")
            $r.CardWidths = (@($cards | ForEach-Object { [int][math]::Round($_.ActualWidth) } | Sort-Object -Unique) -join ",")
            $r.ServersWidth = [int]$ui.MgServers.ActualWidth
            $r.RootCardBefore = [string]$ui.MgRootCard.Visibility
            $r.TargetOsChoices = (@($ui.CmbMgTargetOs.Items) -join '|')
            $r.UnnamedChoose = (@(& $unnamed $ui.MgBody) -join ', ')
            $r.Learn1 = [int]$ui.MgLearn1.Items.Count
            # A card is chosen the way a click or the space bar chooses it; then the new server's details and the plan.
            $card = Find-MspkiGuiMigrationRadio -List $ui.MgServers -Tag 'server:ca01.corp.example.test'
            $card.IsChecked = $true; & $settle
            $r.Selected = [string]$m.Selected; $r.PlanButtonAfter = [bool]$ui.BtnMgPlan.IsEnabled; $r.HintAfter = [string]$ui.TxtMgPlanHint.Text
            # The button that makes the plan never scrolls away with the cards (a run with ten servers has two screens of them).
            $up = $ui.BtnMgPlan; $r.PlanButtonScrolls = $false
            while ($null -ne $up -and -not [object]::ReferenceEquals($up, $ui.MgBody)) { $up = [System.Windows.Media.VisualTreeHelper]::GetParent($up); if ($up -is [System.Windows.Controls.ScrollViewer]) { $r.PlanButtonScrolls = $true } }
            $at = $ui.BtnMgPlan.TransformToAncestor($ui.MgBody).Transform((New-Object System.Windows.Point(0, 0)))
            $r.PlanButtonInView = ([bool]$ui.BtnMgPlan.IsVisible -and $at.Y -ge 0 -and ($at.Y + $ui.BtnMgPlan.ActualHeight) -le ($ui.MgBody.ActualHeight + 0.5))
            $r.HintInView = ([bool]$ui.TxtMgPlanHint.IsVisible -and $ui.TxtMgPlanHint.TransformToAncestor($ui.MgBody).Transform((New-Object System.Windows.Point(0, 0))).Y -le $ui.MgBody.ActualHeight)
            $ui.TxtMgTargetHost.Text = 'ca11.corp.example.test'; $ui.CmbMgTargetOs.SelectedIndex = 1
            # One round: the walk ends where it began. How many notices (each with a Tab stop) are still on show depends on the time that passed.
            $round = New-Object System.Collections.ArrayList; foreach ($stop in @(& $tabFrom $ui.RbMgChoose 14)) { if ($stop -eq 'RbMgChoose') { break }; [void]$round.Add($stop) }
            $r.TabsChoose = ($round.ToArray() -join ',')
            & $click $ui.BtnMgPlan
            # Step 2.
            $r.StepAfterPlan = [string]$m.Step; $r.AnswerVisible = [string]$ui.MgAnswer.Visibility
            $r.Focus = [string]([System.Windows.Input.Keyboard]::FocusedElement).Name
            $v = $m.View
            $r.Verdict = (& $words $ui.TxtMgVerdict); $r.VerdictOfView = [string]$v.Verdict.Words
            $r.Counts = (& $words $ui.TxtMgCounts); $r.CountsOfView = [string]$v.Verdict.Counts
            $r.Route = [string]$ui.TxtMgRoute.Text; $r.FromRun = [string]$ui.TxtMgFromRun.Text
            $r.PartialPill = [string]$ui.MgPartialPill.Visibility; $r.Partial = [bool]$v.Verdict.Partial
            $r.Complexity = (& $words $ui.TxtMgComplexity)
            $r.Drivers = [int]$ui.MgDrivers.Items.Count; $r.DriversOfView = @($v.Complexity.Drivers).Count
            $r.NeedTitle = (& $words $ui.TxtMgNeed)
            $r.Rights = [int]$ui.MgRights.Items.Count; $r.RightsOfView = @($v.Need.Rights).Count
            $r.Machines = [int]$ui.MgMachines.Items.Count; $r.MachinesOfView = @($v.Need.Machines).Count
            $r.NotReadShown = [string]$ui.MgNotReadSome.Visibility; $r.NotRead = [int]$ui.MgNotReadList.Items.Count; $r.NotReadOfView = @($v.NotRead.Items).Count
            $nrTexts = @(& $all $ui.MgNotReadCard { param($x) $x -is [System.Windows.Controls.TextBlock] } | ForEach-Object { & $words $_ } | Where-Object { $_ })
            $r.NotReadMissing = (@($v.NotRead.Items | Where-Object { $nrTexts -notcontains [string]$_.Name -or $nrTexts -notcontains [string]$_.Text -or $nrTexts -notcontains [string]$_.Pill.Text } | ForEach-Object { [string]$_.Name }) -join ', ')
            $r.NotReadPills = (@($v.NotRead.Items | ForEach-Object { [string]$_.Pill.Text } | Sort-Object -Unique) -join ',')
            $r.NotReadLead = ($nrTexts -join ' | ')
            $r.Groups = [int]$ui.MgGroups.Items.Count; $r.InfoRules = [int]$ui.MgInfoRules.Items.Count
            $r.RulesOfView = @($v.Groups | ForEach-Object { $_.Rules }).Count
            $r.RulesShown = (@($ui.MgGroups.Items | ForEach-Object { @($_.Rules).Count }) | Measure-Object -Sum).Sum + [int]$ui.MgInfoRules.Items.Count
            $r.RailAnswer = [string]$ui.MgRail.DataContext.Answer; $r.RailRunbook = [string]$ui.MgRail.DataContext.Runbook
            $r.UnnamedAnswer = (@(& $unnamed $ui.MgBody) -join ', ')
            $r.PlanningWords = (@(& $all $ui.TabMigration.Content { param($x) $x -is [System.Windows.Controls.TextBlock] } | ForEach-Object { & $words $_ } | Where-Object { $_ -match 'never acts|runs no command|runs nothing' }).Count)
            # A source of a right copies its address; the window opens no browser.
            $src = @(& $all $ui.MgRights { param($x) $x -is [System.Windows.Controls.Primitives.ButtonBase] -and [string]$x.Tag -match '^https?://' })[0]
            $n0 = $script:Copied.Count
            if ($null -ne $src) { & $click $src; $r.SourceCopied = [string]$script:Copied[$script:Copied.Count - 1]; $r.SourceTag = [string]$src.Tag } else { $r.SourceCopied = ''; $r.SourceTag = 'none' }
            $r.SourceCopies = $script:Copied.Count - $n0
            # Step 3.
            & $click $ui.BtnMgToDepends
            $r.StepDepends = [string]$m.Step; $r.DependRows = [int]$ui.MgDependGrid.Items.Count; $r.NodesOfView = @($v.Map.Nodes).Count
            $r.UnnamedDepends = (@(& $unnamed $ui.MgBody) -join ', ')
            # Step 4, from the rail.
            $ui.RbMgRunbook.IsChecked = $true; & $settle
            $r.StepRunbook = [string]$m.Step; $r.RunbookVisible = [string]$ui.MgRunbook.Visibility
            $phases = @(& $all $ui.MgPhases { param($x) $x -is [System.Windows.Controls.RadioButton] })
            $r.Phases = $phases.Count
            $r.PhaseNumbers = (@($phases | ForEach-Object { $rb = $_; @(& $all $rb { param($x) $x -is [System.Windows.Controls.TextBlock] -and $x.Name -eq 'Num' })[0].Text }) -join ',')
            $r.PhaseNames = (@($phases | ForEach-Object { [string][System.Windows.Automation.AutomationProperties]::GetName($_) }) -join ' || ')
            $r.PhaseChecked = (@($phases | Where-Object { $_.IsChecked } | ForEach-Object { [string]$_.Tag }) -join ',')
            $r.FirstPhaseSteps = [int]$ui.MgSteps.Items.Count; $r.FirstPhaseOfView = [int]@($v.Runbook.Phases)[0].Count
            $r.Progress0 = [string]$ui.TxtMgProgress.Text
            $r.RunNote = [string]$ui.TxtMgRunNote.Text
            $step = $ui.MgSteps.SelectedItem
            $r.StepSelected = [string]$step.Id; $r.StepWhat = (& $words $ui.TxtMgStepWhat); $r.StepWhatOfView = [string]$step.What
            $paneTexts = @(& $all $ui.MgStepPane { param($x) $x -is [System.Windows.Controls.TextBlock] } | ForEach-Object { & $words $_ } | Where-Object { $_ })
            $r.StepFields = (@('Machine', 'AccountText', 'Why', 'Expected', 'Check', 'Rollback') | Where-Object { $paneTexts -notcontains [string]$step.$_ }) -join ','
            $r.StepRights = @($step.Rights | Where-Object { $paneTexts -notcontains [string]$_.Text }).Count
            $r.StepLabels = (@('Where', 'As', 'Rights', 'Why', 'Expected result', 'How to check', 'Way back') | Where-Object { $paneTexts -notcontains $_ }) -join ','
            $r.UnnamedRunbook = (@(& $unnamed $ui.MgBody) -join ', ')
            $r.TabsRunbook = (@(& $tabFrom $ui.RbMgRunbook 16) -join ',')
            # A step with a value to fill in: it stands out, in the list and in the command.
            $fill = @($v.Runbook.Steps | Where-Object { $_.HasFill -and $_.HasCommand })[0]
            [void](Open-MspkiGuiMigrationStep -Number ([int]$fill.Number)); & $settle
            $r.FillStep = [string]$ui.MgSteps.SelectedItem.Id; $r.FillStepWanted = [string]$fill.Id
            $r.FillPhaseChecked = (@(& $all $ui.MgPhases { param($x) $x -is [System.Windows.Controls.RadioButton] -and $x.IsChecked } | ForEach-Object { [string]$_.Tag }) -join ','); $r.FillPhaseWanted = [string](@($v.Runbook.Phases | Where-Object { $_.Id -eq $fill.Phase })[0].Number)
            $fillRuns = @($ui.TxtMgCommand.Inlines | Where-Object { $_ -is [System.Windows.Documents.Run] -and $_.FontWeight -eq [System.Windows.FontWeights]::Bold })
            $r.FillRuns = (@($fillRuns | ForEach-Object { $_.Text }) -join '|')
            $r.FillRunsMarked = @($fillRuns | Where-Object { $null -ne $_.TextDecorations -and $_.TextDecorations.Count -gt 0 -and $null -ne $_.Background }).Count
            $r.FillCommandOfView = [string]$fill.Command; $r.CommandShown = (& $words $ui.TxtMgCommand)
            $r.FillPanel = [string]$ui.MgFillPanel.Visibility; $r.FillList = [int]$ui.MgFillList.Items.Count; $r.FillOfView = @($fill.Fill).Count
            # Copy: the command of this one step, then the whole step; nothing else.
            $n0 = $script:Copied.Count
            & $click $ui.BtnMgCopyCommand
            $r.CopiedCommand = $(if ($script:Copied.Count -gt $n0) { [string]$script:Copied[$script:Copied.Count - 1] } else { '' })
            & $click $ui.BtnMgCopyStep
            $r.CopiedStep = $(if ($script:Copied.Count -gt $n0 + 1) { [string]$script:Copied[$script:Copied.Count - 1] } else { '' }); $r.CopyTextOfView = [string]$fill.CopyText
            $r.CopiesMade = $script:Copied.Count - $n0
            # A step done by hand says so and has no button for a command (FIX-5).
            $byHand = @($v.Runbook.Steps | Where-Object { -not $_.HasCommand })[0]; $r.CopyButtonOfCommand = [string]$ui.BtnMgCopyCommand.Visibility
            [void](Open-MspkiGuiMigrationStep -Number ([int]$byHand.Number)); & $settle
            $r.HandButton = [string]$ui.BtnMgCopyCommand.Visibility; $r.HandText = (& $words $ui.TxtMgCommand)
            # Previous and Next walk the steps across the phases.
            [void](Open-MspkiGuiMigrationStep -Number 1); & $settle
            $r.PrevAtFirst = [bool]$ui.BtnMgPrev.IsEnabled
            $walk = New-Object System.Collections.ArrayList
            for ($i = 0; $i -lt [int]$v.Runbook.Total + 2; $i++) { [void]$walk.Add([int]$ui.MgSteps.SelectedItem.Number); if (-not $ui.BtnMgNext.IsEnabled) { break }; & $click $ui.BtnMgNext }
            $r.Walk = ($walk -join ','); $r.Total = [int]$v.Runbook.Total
            $r.NextAtLast = [bool]$ui.BtnMgNext.IsEnabled
            # The tick: the reader's own mark, kept with the run.
            [void](Open-MspkiGuiMigrationStep -Number 2); & $settle
            $ticked = [string]$ui.MgSteps.SelectedItem.Id
            $ui.ChkMgDone.IsChecked = $true; & $click $ui.ChkMgDone
            $r.Progress1 = [string]$ui.TxtMgProgress.Text; $r.RailAfterTick = [string]$ui.MgRail.DataContext.Runbook
            $r.TickInList = [bool]$ui.MgSteps.SelectedItem.Done; $r.TickKept = [string]$ui.MgSteps.SelectedItem.Id
            $stateFile = Join-Path (Split-Path -Parent $run) 'gui-state.json'
            $r.StateFile = (Test-Path -LiteralPath $stateFile)
            $r.StateText = $(if ($r.StateFile) { [IO.File]::ReadAllText($stateFile) } else { '' }); $r.Ticked = $ticked
            # No control of the page runs anything: every button says what it does, and the only "run" is the health check itself.
            $buttons = New-Object System.Collections.ArrayList
            foreach ($st in 'Choose', 'Answer', 'Depends', 'Runbook', 'Prove') { Set-MspkiGuiMigrationStep -Step $st; & $settle; foreach ($b in @(& $all $ui.TabMigration.Content { param($x) $x -is [System.Windows.Controls.Primitives.ButtonBase] })) { [void]$buttons.Add((& $nameOf $b)) } }
            $r.RunButtons = (@($buttons | Sort-Object -Unique | Where-Object { $_ -match '(?i)^(run|execute|apply|start|install|fix|do|perform|restart|stop|remove|delete)\b' }) -join ' | ')
            $r.ButtonCount = @($buttons | Sort-Object -Unique).Count

            # ===== Step 5: before and after, and the export =====
            Set-MspkiGuiMigrationStep -Step Prove; & $settle
            $r.BeforeChoices = [int]$ui.CmbMgBefore.Items.Count; $r.BeforeHint = [string]$ui.TxtMgBeforeHint.Text; $r.BeforeFirst = [string]$ui.CmbMgBefore.SelectedItem
            $r.CompareCardBefore = [string]$ui.MgCompareCard.Visibility
            & $click $ui.BtnMgCompare
            $r.CompareCard = [string]$ui.MgCompareCard.Visibility; $r.CompareTitle = (& $words $ui.TxtMgCompareTitle)
            $r.CompareRows = [int]$ui.MgCompareRows.Items.Count; $r.CompareShowing = [string]$ui.TxtMgCompareShowing.Text
            $ui.ChkMgOnlyChanged.IsChecked = $true; & $click $ui.ChkMgOnlyChanged
            $r.CompareRowsChanged = [int]$ui.MgCompareRows.Items.Count; $r.CompareNone = [string]$ui.TxtMgCompareNone.Text
            $ui.ChkMgOnlyChanged.IsChecked = $false; & $click $ui.ChkMgOnlyChanged
            # "Choose a file": a file that is no run of this product is refused with the next step.
            $bad = Join-Path $outRoot 'notes.json'; [IO.File]::WriteAllText($bad, '{"hello":"world"}')
            $script:DialogFile = $bad; & $click $ui.BtnMgBeforeFile
            $r.CompareBadTitle = (& $words $ui.TxtMgCompareTitle); $r.CompareBadNext = [string]$ui.TxtMgCompareNext.Visibility; $r.CompareBadNextText = (& $words $ui.TxtMgCompareNext); $r.CompareBadRows = [int]$ui.MgCompareRows.Items.Count
            $script:DialogFile = $beforeRun; & $click $ui.BtnMgBeforeFile
            $r.CompareAgain = [int]$ui.MgCompareRows.Items.Count
            $r.UnnamedProve = (@(& $unnamed $ui.MgBody) -join ', ')
            $filesBefore = @(Get-ChildItem -LiteralPath $outRoot -Recurse -File | ForEach-Object { $_.FullName })
            & $click $ui.BtnMgExport
            $new = @(Get-ChildItem -LiteralPath $outRoot -Recurse -File | Where-Object { $filesBefore -notcontains $_.FullName })
            $r.ExportFiles = (@($new | ForEach-Object { $_.Extension } | Sort-Object) -join ','); $r.ExportNames = (@($new | ForEach-Object { $_.FullName.Substring($outRoot.Length) } | Sort-Object) -join ' | ')
            $r.ExportFolder = [string]$m.ExportFolder; $r.ExportInsideRun = ([string]$m.ExportFolder).StartsWith((Split-Path -Parent $run) + '\', [StringComparison]::OrdinalIgnoreCase)
            $r.ExportedLine = [string]$ui.TxtMgExported.Visibility; $r.ExportedText = [string]$ui.TxtMgExported.Text
            $md = @($new | Where-Object { $_.Name -eq 'migration-plan.md' })[0]
            $r.ExportMd = $(if ($null -ne $md) { [IO.File]::ReadAllText($md.FullName) } else { '' })
            $n0 = $script:Copied.Count; & $click $ui.BtnMgCopyFolder; $r.FolderCopied = $(if ($script:Copied.Count -gt $n0) { [string]$script:Copied[$script:Copied.Count - 1] } else { '' })
            $r.Messages = [int]$script:Messages.Count

            # ===== The Migration view of the Discovery map =====
            Set-MspkiGuiMigrationStep -Step Depends; & $settle
            & $click $ui.BtnMgOpenMap
            $r.MapTab = [string]$ui.Tabs.SelectedItem.Name; $r.MapMig = [string]$ui.MapMigPanel.Visibility; $r.MapCanvas = [string]$ui.MapCanvasPanel.Visibility; $r.MapTree = [string]$ui.MapTreePanel.Visibility
            $r.MapSegment = [bool]$ui.RbMapMigration.IsChecked; $r.MapOldPane = [string]$ui.MapPanePanel.Visibility
            $r.MapNodes = [int]$ui.MapMigNodes.Items.Count; $r.MapLinks = [int]$ui.MapMigLinks.Items.Count; $r.MapSeq = [int]$ui.MapMigSeq.Items.Count
            $r.MapTitle = [string]$ui.TxtMapMigTitle.Text; $r.MapStateNow = [string]$ui.TxtMapMigState.Text
            $ui.MapMigNodes.UpdateLayout()
            $place = { (@($ui.MapMigNodes.Items | ForEach-Object { $c = $ui.MapMigNodes.ItemContainerGenerator.ContainerFromItem($_); '{0}@{1:0},{2:0}' -f $_.Id, [System.Windows.Controls.Canvas]::GetLeft($c), [System.Windows.Controls.Canvas]::GetTop($c) }) -join ';') }
            $look = { (@($ui.MapMigNodes.Items | ForEach-Object { $_.Look }) -join ',') }
            $r.PlaceNow = & $place; $r.LookNow = & $look
            # With Windows animations on, what changes moves once; the states are chosen as a click chooses them.
            $script:Still = $false
            $ui.RbMigDuring.IsChecked = $true; & $settle
            $r.StateDuring = [string]$m.MapState; $r.MapStateDuring = [string]$ui.TxtMapMigState.Text
            $r.PlaceDuring = & $place; $r.LookDuring = & $look
            $r.MovedDuring = @($ui.MapMigNodes.Items | Where-Object { $_.Motion }).Count
            $r.NodeNames = (@($ui.MapMigNodes.Items | ForEach-Object { $c = $ui.MapMigNodes.ItemContainerGenerator.ContainerFromItem($_); [string][System.Windows.Automation.AutomationProperties]::GetName($c) }) -join ' || ')
            $r.NodesWithoutFocusRing = @($ui.MapMigNodes.Items | ForEach-Object { $ui.MapMigNodes.ItemContainerGenerator.ContainerFromItem($_) } | Where-Object { $null -eq $_.FocusVisualStyle }).Count
            # With Windows animations off, nothing moves: the same looks and sentences, no motion.
            $script:Still = $true
            $ui.RbMigAfter.IsChecked = $true; & $settle
            $r.StateAfter = [string]$m.MapState; $r.PlaceAfter = & $place
            $r.MovedAfterStill = @($ui.MapMigNodes.Items | Where-Object { $_.Motion }).Count + @($ui.MapMigLinks.Items | Where-Object { $_.Motion }).Count
            $ui.RbMigNow.IsChecked = $true; & $settle
            $r.MovedNowStill = @($ui.MapMigNodes.Items | Where-Object { $_.Motion }).Count + @($ui.MapMigLinks.Items | Where-Object { $_.Motion }).Count
            $script:Still = $false
            # A step lights the objects it touches; an object opens beside the map.
            $seqWith = @($ui.MapMigSeq.Items | Where-Object { @($_.Nodes).Count -gt 0 })[0]
            $r.OpenStepBefore = [bool]$ui.BtnMapMigOpenStep.IsEnabled
            $ui.MapMigSeq.SelectedItem = $seqWith; & $settle
            $r.Lit = @($ui.MapMigNodes.Items | Where-Object { $_.Mark -eq 'Lit' }).Count; $r.LitWanted = @($seqWith.Nodes).Count
            $r.OpenStepAfter = [bool]$ui.BtnMapMigOpenStep.IsEnabled
            $caNode = @($ui.MapMigNodes.Items | Where-Object { $_.KindText -eq 'CA' -or $_.Id -like 'ca:*' })[0]; if ($null -eq $caNode) { $caNode = @($ui.MapMigNodes.Items)[0] }
            $ui.MapMigNodes.SelectedItem = $caNode; & $settle
            $r.NodePane = [string]$ui.MapMigNodePane.Visibility; $r.SeqPane = [string]$ui.MapMigSeqPane.Visibility
            $r.NodeTitle = [string]$ui.TxtMapMigNodeTitle.Text; $r.NodeLabel = [string]$caNode.Label
            $paneWords = @(& $all $ui.MapMigNodePane { param($x) $x -is [System.Windows.Controls.TextBlock] } | ForEach-Object { & $words $_ } | Where-Object { $_ })
            $r.NodePaneStates = (@('Now', 'During cutover', 'After') | Where-Object { $paneWords -notcontains $_ }) -join ','
            $r.NodePaneEvidence = @($paneWords | Where-Object { $_ -in @('Confirmed', 'Inferred', 'Not known', 'Needs rights', 'Does not apply') }).Count
            $r.NodeSteps = [int]$ui.MapMigNodeSteps.Items.Count
            $r.UnnamedMap = (@(& $unnamed $ui.MapMigPanel) -join ', ')
            # Keys in the Migration view: Ctrl+0 fits, Ctrl+plus zooms, Esc closes the object.
            [void](Invoke-MspkiGuiShortcut -Key 'OemPlus' -Ctrl $true -Alt $false -Shift $false); & $settle; $r.ZoomIn = [string]$ui.TxtMigZoom.Text
            [void](Invoke-MspkiGuiShortcut -Key 'D0' -Ctrl $true -Alt $false -Shift $false); & $settle; $r.ZoomFit = [string]$ui.TxtMigZoom.Text
            $r.Ctrl0Tab = [string]$ui.Tabs.SelectedItem.Name
            $r.EscUsed = [bool](Invoke-MspkiGuiShortcut -Key 'Escape' -Ctrl $false -Alt $false -Shift $false); & $settle
            $r.NodePaneAfterEsc = [string]$ui.MapMigNodePane.Visibility
            # A step of an object opens the runbook at that step.
            $ui.MapMigNodes.SelectedItem = $caNode; & $settle
            $link = @(& $all $ui.MapMigNodeSteps { param($x) $x -is [System.Windows.Controls.Primitives.ButtonBase] })[0]
            $want = [string]$link.Tag
            & $click $link
            $r.LinkTab = [string]$ui.Tabs.SelectedItem.Name; $r.LinkStep = [string]$m.Step; $r.LinkNumber = [string]$ui.MgSteps.SelectedItem.Number; $r.LinkWanted = $want
            # Back on the map, the Map view takes its place again.
            Select-MspkiGuiTab -Index 2; & $settle
            $r.MigStillOn = [string]$ui.MapMigPanel.Visibility
            $ui.RbMapCanvas.IsChecked = $true; & $settle
            $r.MapBackMig = [string]$ui.MapMigPanel.Visibility; $r.MapBackCanvas = [string]$ui.MapCanvasPanel.Visibility
            $ui.RbMapTree.IsChecked = $true; & $settle
            $r.TreeBack = [string]$ui.MapTreePanel.Visibility
            $ui.RbMapCanvas.IsChecked = $true; & $settle

            # ===== The ticks come back with the run =====
            Show-MspkiGuiRunResult -Result (& $liveOf $run); & $settle
            Select-MspkiGuiTab -Index 11; & $settle
            $r.ReopenView = ($null -ne $m.View); $r.ReopenStep = [string]$m.Step
            [void](Select-MspkiGuiMigrationServer -Id 'server:ca01.corp.example.test'); & $click $ui.BtnMgPlan
            $r.ReopenDone = (@($m.View.Runbook.Steps | Where-Object { $_.Done } | ForEach-Object { $_.Id }) -join ',')
            $r.ReopenRail = [string]$ui.MgRail.DataContext.Runbook

            # ===== First display (from the key to the servers on show, the way tests\Rel2d.PageSpeed.Tests.ps1 times a page) and the steps
            # on the window's thread; medians of five after a warm-up =====
            $g.MapSync = $false
            $r.KeptUntilOpened = 0
            $r.ShowMs = [math]::Round((Measure-TestMedianOfFive {
                        # The run is shown while another page is read: the servers are read in the background and kept; the page builds its
                        # cards when it is opened (so the first show of a result pays nothing for a page nobody looks at).
                        Select-MspkiGuiTab -Index 0; [void](Wait-MspkiGuiMapIdle); Wait-MspkiGuiIdle -Rounds 2
                        Show-MspkiGuiRunResult -Result $live; [void](Wait-MspkiGuiMapIdle); Wait-MspkiGuiIdle -Rounds 2
                        if ($m.ListReady -and $m.Pending -and $ui.MgServers.Items.Count -eq 0) { $r.KeptUntilOpened++ }
                        $sw = [Diagnostics.Stopwatch]::StartNew()
                        [void](Invoke-MspkiGuiShortcut -Key 'M' -Ctrl $true -Alt $false -Shift $true)
                        [void](Wait-MspkiGuiMapIdle); Wait-MspkiGuiIdle -Rounds 2
                        $ms = $sw.Elapsed.TotalMilliseconds
                        if ($ui.Tabs.SelectedItem -ne $ui.TabMigration) { throw 'Ctrl+Shift+M did not open the page' }
                        if ($ui.MgServers.Items.Count -lt 2 -or -not $ui.MgServers.IsVisible) { throw 'the servers of the run were not on show' }
                        $ms
                    }), 1)
            $r.ShowServers = [int]$ui.MgServers.Items.Count
            # A run that finishes while the page is the one on show: the page follows it without being opened again.
            Show-MspkiGuiRunResult -Result $live; [void](Wait-MspkiGuiMapIdle); Wait-MspkiGuiIdle -Rounds 3
            $r.OnShowTab = [string]$ui.Tabs.SelectedItem.Name; $r.OnShowServers = [int]$ui.MgServers.Items.Count; $r.OnShowEmpty = [string]$ui.MgEmpty.Visibility
            # The answers of the background worker, applied on the window's thread: the list of servers and a plan.
            $listRes = Invoke-MspkiGuiMigrationJob -Request @{ Kind = 'MigList'; Options = @{ Seq = 9001; Data = $g.Data; Root = $outRoot; Current = $run; Done = @{}; ReadOnly = $false } }
            $planRes = Invoke-MspkiGuiMigrationJob -Request @{ Kind = 'MigPlan'; Options = @{ Seq = 9002; Data = $g.Data; Server = 'ca01.corp.example.test'; TargetHost = ''; TargetOS = ''; Evidence = $null; Done = @{}; ReadOnly = $false } }
            $r.ApplyListMs = [math]::Round((Measure-TestMedianOfFive { $m.Asked['MigList'] = 9001; $sw = [Diagnostics.Stopwatch]::StartNew(); Complete-MspkiGuiMigrationJob -Result $listRes; $ui.TabMigration.UpdateLayout(); $sw.Elapsed.TotalMilliseconds }), 1)
            $r.ApplyPlanMs = [math]::Round((Measure-TestMedianOfFive { Set-MspkiGuiMigrationStep -Step Choose; Wait-MspkiGuiIdle -Rounds 2; $m.Asked['MigPlan'] = 9002; $sw = [Diagnostics.Stopwatch]::StartNew(); Complete-MspkiGuiMigrationJob -Result $planRes; $ui.TabMigration.UpdateLayout(); $sw.Elapsed.TotalMilliseconds }), 1)
            $r.StateMs = [math]::Round((Measure-TestMedianOfFive { param($i) Open-MspkiGuiMigrationMap; Wait-MspkiGuiIdle -Rounds 2; Set-MspkiGuiMigrationMapState -State Now; Wait-MspkiGuiIdle -Rounds 2; $sw = [Diagnostics.Stopwatch]::StartNew(); Set-MspkiGuiMigrationMapState -State During; $ui.MapMigPanel.UpdateLayout(); $sw.Elapsed.TotalMilliseconds }), 1)
            $ui.RbMapCanvas.IsChecked = $true; [void](Wait-MspkiGuiMapIdle); Wait-MspkiGuiIdle -Rounds 2
            $g.MapSync = $true

            # ===== The offline root: its own results file =====
            Show-MspkiGuiRunResult -Result (& $liveOf $rootRun); & $settle
            Select-MspkiGuiTab -Index 11; & $settle
            $rootCard = @($m.Servers | Where-Object { $_.IsOfflineRoot })[0]
            $r.RootServers = @($m.Servers | Where-Object { $_.IsOfflineRoot }).Count
            $ui.MgServers.UpdateLayout()
            (Find-MspkiGuiMigrationRadio -List $ui.MgServers -Tag ([string]$rootCard.Id)).IsChecked = $true; & $settle
            $r.RootCard = [string]$ui.MgRootCard.Visibility; $r.ImportLimit = [string]$ui.TxtMgImportLimit.Text; $r.ImportLimitShown = [bool]$ui.TxtMgImportLimit.IsVisible
            $r.RootHint = [string]$ui.TxtMgPlanHint.Text
            $r.ImportResultBefore = [string]$ui.MgImportResult.Visibility
            $script:DialogFile = $foreignFile; & $click $ui.BtnMgImport
            $iv = $ui.MgImportResult.DataContext
            $r.ForeignShown = [string]$ui.MgImportResult.Visibility; $r.ForeignTitle = [string]$iv.Title; $r.ForeignReason = [string]$iv.Reason; $r.ForeignNext = [string]$iv.Next; $r.ForeignNextShown = [bool]$ui.TxtMgImportNext.IsVisible; $r.ForeignTone = [string]$iv.Tone
            $r.ForeignLimitStill = [bool]$ui.TxtMgImportLimit.IsVisible
            $script:DialogFile = $rootFile; & $click $ui.BtnMgImport
            $iv = $ui.MgImportResult.DataContext
            $r.RootTitle = [string]$iv.Title; $r.RootLabel = [string]$iv.Label; $r.RootLabelShown = [bool]$ui.TxtMgImportLabel.IsVisible; $r.RootNext = [string]$iv.Next
            $r.UnnamedRoot = (@(& $unnamed $ui.MgBody) -join ', ')
            & $click $ui.BtnMgPlan
            $r.RootPlanStep = [string]$m.Step; $r.RootEvidenceCard = [string]$ui.MgEvidenceCard.Visibility
            $r.RootEvidenceWords = (@(& $all $ui.MgEvidenceCard { param($x) $x -is [System.Windows.Controls.TextBlock] } | ForEach-Object { & $words $_ } | Where-Object { $_ }) -join ' | ')
            $r.RootPlanUsed = [string]$m.Plan.OfflineRootEvidence.State
            # Clearing the file: the next plan is made without it.
            Set-MspkiGuiMigrationStep -Step Choose; & $settle
            & $click $ui.BtnMgImportClear
            $r.ClearedResult = [string]$ui.MgImportResult.Visibility; $r.ClearedEvidence = ($null -eq $m.Evidence)
            # Another server is chosen: a file accepted for the root is not carried to it.
            $other = @($m.Servers | Where-Object { -not $_.IsOfflineRoot })[0]
            $script:DialogFile = $rootFile; & $click $ui.BtnMgImport
            (Find-MspkiGuiMigrationRadio -List $ui.MgServers -Tag ([string]$other.Id)).IsChecked = $true; & $settle
            $r.OtherRootCard = [string]$ui.MgRootCard.Visibility; $r.OtherEvidence = ($null -eq $m.Evidence)
            $r.OtherHost = ([string]$other.Id -replace '^server:', '')
            & $click $ui.BtnMgPlan
            $r.RefusedPills = (@($m.View.NotRead.Items | ForEach-Object { [string]$_.Pill.Text } | Sort-Object -Unique) -join ',')
            $r.RefusedOnShow = (@(& $all $ui.MgNotReadCard { param($x) $x -is [System.Windows.Controls.TextBlock] } | ForEach-Object { & $words $_ } | Where-Object { $_ }) -join ' | ')
            Set-MspkiGuiMigrationStep -Step Choose; & $settle

            # ===== Empty and first-use states =====
            Select-MspkiGuiTab -Index 0; & $settle
            Clear-MspkiGuiResult; & $settle
            try { Set-MspkiGuiMigrationStale } catch { $null = $_ }
            Select-MspkiGuiTab -Index 11; & $settle
            $r.EmptyShown = [string]$ui.MgEmpty.Visibility; $r.EmptyBody = [string]$ui.MgBody.Visibility
            $r.EmptyTitle = [string]$ui.TxtMgEmptyTitle.Text; $r.EmptyText = [string]$ui.TxtMgEmptyText.Text; $r.EmptyRun = [string]$ui.BtnMgEmptyRun.Visibility
            $r.EmptyExport = [bool]$ui.BtnMgExport.IsEnabled
            $r.EmptyPalette = (@(Get-MspkiGuiPaletteCommand -Available (Get-MspkiGuiCommandAvailability) | Where-Object { $_.Action -like 'cmd:mig*' } | ForEach-Object { $_.Action }) -join ',')
            Open-MspkiGuiMigrationMap; & $settle
            $r.EmptyMap = [string]$ui.MapMigEmpty.Visibility; $r.EmptyMapBody = [string]$ui.MapMigBody.Visibility; $r.EmptyMapText = [string]$ui.TxtMapMigEmpty.Text
            $r.EmptyMapFocus = [string]([System.Windows.Input.Keyboard]::FocusedElement).Name
            & $click $ui.BtnMapMigPlan
            $r.EmptyMapButton = [string]$ui.Tabs.SelectedItem.Name
            $ui.RbMapCanvas.IsChecked = $true
            $r.Problems = [int]$script:Messages.Count
            $win.Close()
            [pscustomobject]$r
        })[0]
    # Developer aid: when the environment variable MSPKI_GUI9_DUMP names a folder, what the window script measured is written there.
    if ([string]$env:MSPKI_GUI9_DUMP -and (Test-Path -LiteralPath ([string]$env:MSPKI_GUI9_DUMP))) { [IO.File]::WriteAllText((Join-Path ([string]$env:MSPKI_GUI9_DUMP) 'MigGui.Window.json'), ($script:W | ConvertTo-Json -Depth 3), (New-Object Text.UTF8Encoding($false))) }
}

Describe 'MIG-GUI: the place of the page and its keys' {
    It 'is the eleventh of twelve pages, before Learn' {
        $script:W.Pages | Should -Be 12
        $tags = $script:W.NavTags -split ','
        $tags.Count | Should -Be 12
        [array]::IndexOf($tags, 'TabMigration') | Should -Be 10
        $tags[-1] | Should -Be 'TabLearn'
    }
    It 'opens with Ctrl+Shift+M, and Quantum Readiness with Ctrl+Shift+Q; Ctrl+M alone is not a key' {
        $script:W.KeyM | Should -Be 'TabMigration'; $script:W.KeyMNav | Should -Be 'TabMigration'
        $script:W.KeyQ | Should -Be 'TabQuantum'
        $script:W.CtrlMAlone | Should -Be 'TabQuantum' -Because 'the page before stays on show'
    }
    It 'says its key in the navigation tooltip and in the command palette' {
        $script:W.NavTip | Should -Be 'Plan a migration (Ctrl+Shift+M)'
        $script:W.PalettePage | Should -Be 'Go to Plan a migration=Ctrl+Shift+M'
    }
    It 'has commands in the palette for its steps, its view of the map and its export, offered only when they can work' {
        foreach ($c in 'cmd:migchoose', 'cmd:miganswer', 'cmd:migdepends', 'cmd:migmap', 'cmd:migrunbook', 'cmd:migprove', 'cmd:migexport') { ($script:W.PaletteCommands -split ',') | Should -Contain $c }
        $script:W.PaletteNoPlan | Should -Be 'cmd:migchoose' -Because 'without a plan only "choose a server" can work'
        $script:W.EmptyPalette | Should -Be '' -Because 'without results there is nothing to plan from'
    }
    It 'says on the page that it plans and never acts' {
        $script:W.SubText | Should -Match 'plans and never acts'
        $script:W.SubText | Should -Match 'never changes the PKI score'
        $script:W.PlanningWords | Should -BeGreaterThan 0
    }
}

Describe 'MIG-GUI: a results file opened from disk gives a plan for reading' {
    It 'shows the servers and makes the plan' {
        $script:W.RoLoaded | Should -BeTrue
        $script:W.RoServers | Should -BeGreaterThan 1
        $script:W.RoPlanButtonFirst | Should -BeFalse; $script:W.RoHintFirst | Should -Be 'Choose a server first.'
        $script:W.RoView | Should -BeTrue; $script:W.RoStep | Should -Be 'Answer'
    }
    It 'says in one plain line why nothing can be copied, and offers to run the check' {
        $script:W.RoBar | Should -Be 'Visible'
        $script:W.RoBarText | Should -Match 'opened from a file'
        $script:W.RoCopyTip | Should -Match 'opened from a file'
    }
    It 'copies nothing and exports nothing' {
        $script:W.RoCopyStep | Should -BeFalse; $script:W.RoCopyCommand | Should -BeFalse
        $script:W.RoCopyResult | Should -BeFalse; $script:W.RoCopyCmdResult | Should -BeFalse
        $script:W.RoCopied | Should -Be 0
        $script:W.RoExportButtons | Should -Be 'False/False'
        $script:W.RoExportResult | Should -BeFalse
        $script:W.RoNewFiles | Should -Be 0
        $script:W.RoPaletteExport | Should -BeFalse
    }
}

Describe 'MIG-GUI step 1: choose a server' {
    It 'a run of this window is not read-only' { $script:W.LiveLoaded | Should -BeFalse; $script:W.LiveBar | Should -Be 'Collapsed'; $script:W.LiveEmpty | Should -Be 'Collapsed'; $script:W.LiveStep | Should -Be 'Choose' }
    It 'shows every PKI server of the run as one card that is a choice, with a name for a screen reader and a focus ring' {
        $script:W.Cards | Should -Be $script:W.Servers
        $script:W.Cards | Should -BeGreaterThan 1
        foreach ($n in ($script:W.CardNames -split ' \|\| ')) { $n | Should -Match '^(CA server|Offline root CA|Server without a CA)\. \S+' }
        $script:W.CardsWithoutFocusRing | Should -Be 0
        $script:W.ChooseLead | Should -Match ('This run found {0} PKI servers' -f $script:W.Servers)
    }
    It 'shows a reason to move a server only on the cards whose server has one' { $script:W.CardReasonShown | Should -Be $script:W.ServersWithReason }
    It 'has no dead button: the plan can be made only after a server is chosen, and the line beside the button says so' {
        $script:W.PlanButtonBefore | Should -BeFalse; $script:W.HintBefore | Should -Be 'Choose a server first.'
        $script:W.Selected | Should -Be 'server:ca01.corp.example.test'
        $script:W.PlanButtonAfter | Should -BeTrue; $script:W.HintAfter | Should -Match 'ca01\.corp\.example\.test.*changes nothing'
    }
    It 'the new server''s details are optional: "not decided yet" is the first choice of Windows version' {
        ($script:W.TargetOsChoices -split '\|')[0] | Should -Be 'Not decided yet'
        $script:W.TargetOsChoices | Should -Match 'Windows Server 2025'
    }
    It 'the offline-root card shows only for an offline root' { $script:W.RootCardBefore | Should -Be 'Collapsed' }
    It 'Tab walks from the step to the servers (one stop), the details and the plan button' {
        $t = $script:W.TabsChoose -split ','
        @($t | Where-Object { $_ -eq 'RadioButton' }).Count | Should -Be 1 -Because 'the cards are one Tab stop; the arrow keys move between them'
        $t | Should -Contain 'TxtMgTargetHost'; $t | Should -Contain 'CmbMgTargetOs'; $t | Should -Contain 'BtnMgPlan'
        [array]::IndexOf($t, 'TxtMgTargetHost') | Should -BeLessThan ([array]::IndexOf($t, 'BtnMgPlan'))
    }
    It 'lays the cards two in a row, each row as tall as its taller card' {
        $script:W.CardRowMost | Should -Be 2
        $script:W.CardRows | Should -Be ([math]::Ceiling($script:W.Servers / 2))
        $script:W.CardRowsUneven | Should -Be 0 -Because 'the two cards of a row have the same height'
        @($script:W.CardHeights -split ',' | Sort-Object -Unique).Count | Should -BeGreaterThan 1 -Because ('a row of short cards is not as tall as the tallest card of the list (row heights: {0})' -f $script:W.CardHeights)
        @($script:W.CardWidths -split ',').Count | Should -Be 1 -Because ('every card has the same width (widths: {0})' -f $script:W.CardWidths)
    }
    It 'keeps the button that makes the plan in view: it never scrolls away with the cards' {
        $script:W.PlanButtonScrolls | Should -BeFalse -Because 'the button and its line stand under the list, not at the end of it'
        $script:W.PlanButtonInView | Should -BeTrue; $script:W.HintInView | Should -BeTrue
    }
    It 'shows the learning cards' { $script:W.Learn1 | Should -Be 6 }
}

Describe 'MIG-GUI step 2: the answer' {
    It 'the plan opens on the answer and the keyboard is on its step' {
        $script:W.StepAfterPlan | Should -Be 'Answer'; $script:W.AnswerVisible | Should -Be 'Visible'; $script:W.Focus | Should -Be 'RbMgAnswer'
    }
    It 'says the verdict in words with its counts, the route and the run it came from' {
        $script:W.Verdict | Should -Be $script:W.VerdictOfView; $script:W.Verdict | Should -Not -BeNullOrEmpty
        $script:W.Counts | Should -Be $script:W.CountsOfView; $script:W.Counts | Should -Match '\d+ prerequisites?, \d+ risks?'
        $script:W.Route | Should -Match 'ca01\.corp\.example\.test  to  ca11\.corp\.example\.test'
        $script:W.Route | Should -Match 'Windows Server 2025'
        $script:W.FromRun | Should -Match '^From the run of \d+ \w+ \d{4}'
    }
    It 'names the complexity and what makes it so' {
        $script:W.Complexity | Should -Match '^Complexity: (Low|Medium|High|Very high)$'
        $script:W.Drivers | Should -Be $script:W.DriversOfView
    }
    It 'lists what you need before you start: every right and machine' {
        $script:W.NeedTitle | Should -Match "^Before you start, you'll need"
        $script:W.Rights | Should -Be $script:W.RightsOfView; $script:W.Rights | Should -BeGreaterThan 0
        $script:W.Machines | Should -Be $script:W.MachinesOfView; $script:W.Machines | Should -BeGreaterThan 0
    }
    It 'says what was not read, with the exact right, and marks the answer as partial' {
        $script:W.NotReadShown | Should -Be 'Visible'
        $script:W.NotRead | Should -Be $script:W.NotReadOfView; $script:W.NotRead | Should -BeGreaterThan 0
        $script:W.NotReadMissing | Should -Be '' -Because 'every line names the value, why it was not read and its state'
        foreach ($p in ($script:W.NotReadPills -split ',')) { $p | Should -BeIn @('Not known', 'Needs rights', 'Inferred') }
        $script:W.NotReadLead | Should -Match 'Not a fault'
        $script:W.Partial | Should -BeTrue; $script:W.PartialPill | Should -Be 'Visible'
        $script:W.RailAnswer | Should -Match '\(partial\)$'
    }
    It 'a CA whose host turned the read of its settings down: "Needs rights", with the exact right and the host' {
        $script:W.RefusedPills | Should -Match 'Needs rights'
        $script:W.RefusedOnShow | Should -Match 'Needs rights'
        $script:W.RefusedOnShow | Should -Match ('local Administrators on ' + [regex]::Escape($script:W.OtherHost))
    }
    It 'shows every finding of the plan' { $script:W.RulesShown | Should -Be $script:W.RulesOfView; $script:W.Groups | Should -BeGreaterThan 0 }
    It 'a source copies its address (the window opens no browser)' {
        if ($script:W.SourceTag -ne 'none') { $script:W.SourceCopied | Should -Be $script:W.SourceTag; $script:W.SourceCopies | Should -Be 1 }
    }
}

Describe 'MIG-GUI steps 3 and 4: what depends on it, and the runbook' {
    It 'lists every object of the plan in three states' { $script:W.StepDepends | Should -Be 'Depends'; $script:W.DependRows | Should -Be $script:W.NodesOfView }
    It 'shows the phases as numbered stages, each with a name for a screen reader, the first on show' {
        $script:W.StepRunbook | Should -Be 'Runbook'; $script:W.RunbookVisible | Should -Be 'Visible'
        $script:W.Phases | Should -Be 7
        $script:W.PhaseNumbers | Should -Be '1,2,3,4,5,6,7'
        foreach ($n in ($script:W.PhaseNames -split ' \|\| ')) { $n | Should -Match '^Phase \d of 7: .+\d+ steps?' }
        $script:W.PhaseChecked | Should -Be '1'
        $script:W.FirstPhaseSteps | Should -Be $script:W.FirstPhaseOfView
        $script:W.Progress0 | Should -Be ('{0} steps' -f $script:W.Total)
    }
    It 'says over the steps that the reader runs them and the page runs nothing' { $script:W.RunNote | Should -Match 'runs nothing' ; $script:W.RunNote | Should -Match 'run it yourself' }
    It 'a step shows its machine, account, rights, why, expected result, check and way back' {
        $script:W.StepWhat | Should -Be $script:W.StepWhatOfView
        $script:W.StepFields | Should -Be '' -Because 'every field of the step is on the page'
        $script:W.StepRights | Should -Be 0
        $script:W.StepLabels | Should -Be '' -Because 'every field has its label'
    }
    It 'a value to fill in stands out in the command: bold, underlined and on a tinted ground' {
        $script:W.FillStep | Should -Be $script:W.FillStepWanted
        $script:W.FillPhaseChecked | Should -Be $script:W.FillPhaseWanted -Because 'the stage of the step''s phase is the one on show'
        $script:W.CommandShown | Should -BeExactly $script:W.FillCommandOfView
        $script:W.FillRuns | Should -Match '^<.+>'
        $script:W.FillRunsMarked | Should -Be @($script:W.FillRuns -split '\|').Count
        $script:W.FillPanel | Should -Be 'Visible'; $script:W.FillList | Should -Be $script:W.FillOfView
    }
    It 'a step done by hand says so and has no button for a command' {
        $script:W.CopyButtonOfCommand | Should -Be 'Visible'; $script:W.HandButton | Should -Be 'Collapsed'; $script:W.HandText | Should -Match '^By hand \(this step has no command\): \S'
    }
    It 'copies one step at a time: its command, or the step as text' {
        $script:W.CopiedCommand | Should -BeExactly $script:W.FillCommandOfView
        $script:W.CopiedStep | Should -BeExactly $script:W.CopyTextOfView
        $script:W.CopiesMade | Should -Be 2
        ([regex]::Matches($script:W.CopiedStep, '(?m)^Step \d+')).Count | Should -Be 1
    }
    It 'Previous and Next walk every step once, across the phases' {
        $script:W.PrevAtFirst | Should -BeFalse
        $script:W.Walk | Should -Be ((1..$script:W.Total) -join ',')
        $script:W.NextAtLast | Should -BeFalse
    }
    It 'a tick is the reader''s own mark: shown in the list, counted, and kept with the run' {
        $script:W.TickInList | Should -BeTrue
        $script:W.Progress1 | Should -Be ('1 of {0} steps marked done' -f $script:W.Total)
        $script:W.RailAfterTick | Should -Be ('1 of {0} marked done' -f $script:W.Total)
        $script:W.StateFile | Should -BeTrue
        $script:W.StateText | Should -Match 'migration:'
        $script:W.StateText | Should -Match ([regex]::Escape($script:W.Ticked))
        $script:W.ReopenDone | Should -Be $script:W.Ticked -Because 'the run was shown again and the plan made again'
        $script:W.ReopenRail | Should -Be ('1 of {0} marked done' -f $script:W.Total)
    }
    It 'no control of the page runs anything: the only "run" is the health check itself' {
        $script:W.ButtonCount | Should -BeGreaterThan 15
        foreach ($b in @($script:W.RunButtons -split ' \| ' | Where-Object { $_ })) { $b | Should -Match '(?i)^Run the (health )?check' -Because 'a button that runs a step would break the page''s one promise' }
    }
    It 'Tab walks the runbook as it reads: the phases (one stop), the steps (one stop), next, the tick, then the two copies' {
        $t = $script:W.TabsRunbook -split ','
        ($t[0..5] -join ',') | Should -Be 'Ph,ListBoxItem,BtnMgNext,ChkMgDone,BtnMgCopyCommand,BtnMgCopyStep' -Because '"previous" is off on the first step'
    }
}

Describe 'MIG-GUI: every control has a name for a screen reader' {
    It 'on <_>' -ForEach @('UnnamedChoose', 'UnnamedAnswer', 'UnnamedDepends', 'UnnamedRunbook', 'UnnamedProve', 'UnnamedRoot', 'UnnamedMap') { $script:W.$_ | Should -Be '' }
}

Describe 'MIG-GUI step 5: before and after, and the export' {
    It 'offers the earlier runs of the output folder' {
        $script:W.BeforeChoices | Should -Be 1 -Because 'one run was written before the one on show'
        $script:W.BeforeFirst | Should -Match '\(run-before\)'
        $script:W.BeforeHint | Should -Match '^1 earlier run'
        $script:W.CompareCardBefore | Should -Be 'Collapsed'
    }
    It 'compares and says what stayed the same and what changed' {
        $script:W.CompareCard | Should -Be 'Visible'
        $script:W.CompareTitle | Should -Match '\d'
        $script:W.CompareRows | Should -BeGreaterThan 0
        $script:W.CompareRowsChanged | Should -BeLessOrEqual $script:W.CompareRows
        if ($script:W.CompareRowsChanged -eq 0) { $script:W.CompareNone | Should -Not -BeNullOrEmpty -Because 'an empty list says why it is empty' }
        $script:W.CompareAgain | Should -Be $script:W.CompareRows
    }
    It 'a file that is no run is refused with its next step' {
        $script:W.CompareBadRows | Should -Be 0
        $script:W.CompareBadNext | Should -Be 'Visible'; $script:W.CompareBadNextText | Should -Match '^Next: '
        $script:W.CompareBadTitle | Should -Not -BeNullOrEmpty
    }
    It 'exports the plan as Markdown, HTML and JSON into the run''s own folder, and says where' {
        $script:W.ExportFiles | Should -Be '.html,.json,.json,.md,.md' -Because 'the plan in three forms, and the comparison on show in two'
        @($script:W.ExportNames -split ' \| ' | ForEach-Object { Split-Path -Leaf $_ }) | Should -Be @('migration-compare.json', 'migration-compare.md', 'migration-plan.html', 'migration-plan.json', 'migration-plan.md')
        $script:W.ExportInsideRun | Should -BeTrue
        $script:W.ExportedLine | Should -Be 'Visible'; $script:W.ExportedText | Should -Match 'migration-plan-ca01-'
        $script:W.FolderCopied | Should -Be $script:W.ExportFolder
        $script:W.ExportMd | Should -Match 'ca01\.corp\.example\.test'
        $script:W.Messages | Should -Be 0 -Because 'nothing failed'
    }
}

Describe 'MIG-GUI: the Migration view of the Discovery map' {
    It 'is the third view of the map page: the map and the tree step aside' {
        $script:W.MapTab | Should -Be 'TabMap'; $script:W.MapSegment | Should -BeTrue
        $script:W.MapMig | Should -Be 'Visible'; $script:W.MapCanvas | Should -Be 'Collapsed'; $script:W.MapTree | Should -Be 'Collapsed'; $script:W.MapOldPane | Should -Be 'Collapsed'
        $script:W.MapTitle | Should -Match 'ca01\.corp\.example\.test  to  ca11\.corp\.example\.test'
    }
    It 'draws every object and the steps beside it' {
        $script:W.MapNodes | Should -Be $script:W.NodesOfView
        $script:W.MapLinks | Should -BeGreaterThan 0
        $script:W.MapSeq | Should -Be $script:W.Total
    }
    It 'the same objects stay at the same places in Now, During cutover and After; their looks change' {
        $script:W.StateDuring | Should -Be 'During'; $script:W.StateAfter | Should -Be 'After'
        $script:W.PlaceDuring | Should -Be $script:W.PlaceNow; $script:W.PlaceAfter | Should -Be $script:W.PlaceNow
        $script:W.LookDuring | Should -Not -Be $script:W.LookNow
        $script:W.MapStateNow | Should -Match '^Now: '; $script:W.MapStateDuring | Should -Match '^During cutover: '
    }
    It 'between states what changes moves once; with Windows animations off nothing moves' {
        $script:W.MovedDuring | Should -BeGreaterThan 0
        $script:W.MovedDuring | Should -BeLessThan $script:W.MapNodes
        $script:W.MovedAfterStill | Should -Be 0
        $script:W.MovedNowStill | Should -Be 0
    }
    It 'every object says its kind, name, state, evidence and marks to a screen reader, and has a focus ring' {
        $names = @($script:W.NodeNames -split ' \|\| ')
        $names.Count | Should -Be $script:W.MapNodes
        foreach ($n in $names) { $n | Should -Match '^.+: .+\. During cutover: .+ Evidence: .+\.' }
        @($names | Where-Object { $_ -match 'Cutover order \d+' }).Count | Should -BeGreaterThan 2
        @($names | Where-Object { $_ -match 'Stopped|Moves now|Being set up|Waits|Must keep answering|Check by hand' }).Count | Should -BeGreaterThan 2 -Because 'a look is a word as well as a shape'
        $script:W.NodesWithoutFocusRing | Should -Be 0
    }
    It 'a step lights the objects it touches and can be opened in the runbook' {
        $script:W.OpenStepBefore | Should -BeFalse
        $script:W.Lit | Should -Be $script:W.LitWanted; $script:W.Lit | Should -BeGreaterThan 0
        $script:W.OpenStepAfter | Should -BeTrue
    }
    It 'an object opens beside the map with its three states, its evidence and its steps' {
        $script:W.NodePane | Should -Be 'Visible'; $script:W.SeqPane | Should -Be 'Collapsed'
        $script:W.NodeTitle | Should -Be $script:W.NodeLabel
        $script:W.NodePaneStates | Should -Be ''
        $script:W.NodePaneEvidence | Should -BeGreaterThan 0
        $script:W.NodeSteps | Should -BeGreaterThan 0
    }
    It 'Ctrl+0 fits the plan, Ctrl+plus zooms, Esc closes the object' {
        $script:W.ZoomIn | Should -Not -Be $script:W.ZoomFit
        $script:W.ZoomFit | Should -Match '^\d+ %$'
        $script:W.Ctrl0Tab | Should -Be 'TabMap' -Because 'Ctrl+0 stays "fit" and opens no page'
        $script:W.EscUsed | Should -BeTrue; $script:W.NodePaneAfterEsc | Should -Be 'Collapsed'
    }
    It 'a step of an object opens the runbook at that step' {
        $script:W.LinkTab | Should -Be 'TabMigration'; $script:W.LinkStep | Should -Be 'Runbook'; $script:W.LinkNumber | Should -Be $script:W.LinkWanted
    }
    It 'stays the chosen view when the page is opened again, and gives way to Map and Tree' {
        $script:W.MigStillOn | Should -Be 'Visible'
        $script:W.MapBackMig | Should -Be 'Collapsed'; $script:W.MapBackCanvas | Should -Be 'Visible'
        $script:W.TreeBack | Should -Be 'Visible'
    }
}

Describe 'MIG-GUI: the offline root and its own results file' {
    It 'the import shows for an offline root, with the sentence about forged files' {
        $script:W.RootServers | Should -Be 2
        $script:W.RootCard | Should -Be 'Visible'
        $script:W.RootHint | Should -Match 'offline root' -Because 'the line beside the button says that a file made on the root can be added, and where'
        $script:W.RootHint | Should -Match 'further down'
        $script:W.ImportLimit | Should -BeExactly $script:Limit; $script:W.ImportLimitShown | Should -BeTrue
        $script:W.ImportResultBefore | Should -Be 'Collapsed'
    }
    It 'the file of another root is refused with the reason and the next step, and it is no fault' {
        $script:W.ForeignShown | Should -Be 'Visible'
        $script:W.ForeignTitle | Should -BeLike 'File refused: *'
        $script:W.ForeignReason | Should -Not -BeNullOrEmpty
        $script:W.ForeignNext | Should -BeLike 'Next: *'; $script:W.ForeignNextShown | Should -BeTrue
        $script:W.ForeignTone | Should -Not -Be 'Bad'
        $script:W.ForeignLimitStill | Should -BeTrue -Because 'the sentence about forged files is on show wherever an import is'
    }
    It 'the root''s own file is accepted and labelled with its computer and date' {
        $script:W.RootTitle | Should -Be 'File accepted'
        $script:W.RootLabel | Should -Match 'ROOTCA01'; $script:W.RootLabel | Should -Match '\d{4}'; $script:W.RootLabelShown | Should -BeTrue
    }
    It 'the plan uses the file and says what was taken from it, with the sentence about forged files' {
        $script:W.RootPlanStep | Should -Be 'Answer'; $script:W.RootPlanUsed | Should -Be 'Accepted'
        $script:W.RootEvidenceCard | Should -Be 'Visible'
        $script:W.RootEvidenceWords | Should -BeLike ('*' + [System.Management.Automation.WildcardPattern]::Escape($script:Limit) + '*')
        $script:W.RootEvidenceWords | Should -Match 'ROOTCA01'
    }
    It 'the file can be taken away, and is never carried to another server' {
        $script:W.ClearedResult | Should -Be 'Collapsed'; $script:W.ClearedEvidence | Should -BeTrue
        $script:W.OtherRootCard | Should -Be 'Collapsed'; $script:W.OtherEvidence | Should -BeTrue
    }
}

Describe 'MIG-GUI: empty and first-use states' {
    It 'without results the page says what to do and offers the health check' {
        $script:W.EmptyShown | Should -Be 'Visible'; $script:W.EmptyBody | Should -Be 'Collapsed'
        $script:W.EmptyTitle | Should -Not -BeNullOrEmpty; $script:W.EmptyText | Should -Match '(?i)health check'
        $script:W.EmptyRun | Should -Be 'Visible'
        $script:W.EmptyExport | Should -BeFalse
    }
    It 'without a plan the Migration view says so and leads to the page' {
        $script:W.EmptyMap | Should -Be 'Visible'; $script:W.EmptyMapBody | Should -Be 'Collapsed'
        $script:W.EmptyMapText | Should -Match 'plans and never acts'
        $script:W.EmptyMapFocus | Should -Be 'BtnMapMigPlan'
        $script:W.EmptyMapButton | Should -Be 'TabMigration'
    }
}

Describe 'MIG-GUI: the page follows the results on show' {
    It 'a run that finishes while the page is open fills it (with the background worker, as in use)' {
        $script:W.OnShowTab | Should -Be 'TabMigration'
        $script:W.OnShowServers | Should -Be $script:W.Servers
        $script:W.OnShowEmpty | Should -Be 'Collapsed'
    }
}

Describe 'MIG-GUI: speed' {
    It 'the page is on show with the servers of the run within 120 ms of its key (median of five after a warm-up, each on a freshly shown run)' -Tag 'Perf' {
        Write-Host ('    Plan a migration: on show with its servers in {0} ms; servers applied in {1} ms; a plan applied in {2} ms; a state of the map in {3} ms (medians of five)' -f $script:W.ShowMs, $script:W.ApplyListMs, $script:W.ApplyPlanMs, $script:W.StateMs)
        $script:W.ShowMs | Should -BeLessOrEqual 120 -Because 'the servers are read in the background when the results are shown, so the page opens with them'
        $script:W.ShowServers | Should -BeGreaterThan 1
    }
    It 'an answer that arrives while another page is read is kept, and the cards are built when the page is opened' {
        $script:W.KeptUntilOpened | Should -Be 6 -Because 'the warm-up and the five samples each showed a run with the Overview on show'
    }
    It 'the servers and a plan are applied on the window''s thread within the window''s limit (the engine''s work is in the background)' -Tag 'Perf' {
        $script:W.ApplyListMs | Should -BeLessOrEqual (Get-TestPerfBudget -Budget 150)
        $script:W.ApplyPlanMs | Should -BeLessOrEqual (Get-TestPerfBudget -Budget 150)
    }
    It 'another state of the map is shown within the window''s limit' -Tag 'Perf' { $script:W.StateMs | Should -BeLessOrEqual (Get-TestPerfBudget -Budget 150) }
}
