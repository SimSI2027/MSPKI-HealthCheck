# GUI-10, work item 7: quality for everything this session touched, where the tests of each item do not already hold it.
#   - The sizes a 1,920 x 1,080 screen has at 125 % and at 150 % scaling (1,536 x 864 and 1,280 x 720), and the maximised window at 150 %
#     with the taskbar on show (1,280 x 672): nothing of the cause card, the two lines under the headline, the learning path or the list
#     of keys is cut, and each stays inside its place.
#   - Speed: the learning path (first open on a run, a stop, the next stop), the list of keys and the cause card are on show within
#     120 ms (median of five after a warm-up, measured the way every speed test measures: TestTiming.ps1).
#   - Windows animations off: nothing that was added moves, so there is nothing to switch off.
#   - Keyboard: every button that was added is a Tab stop with a name and a focus mark.
# (Keyboard order, names, the three themes and the smallest size of each part: Gui10.WayIn, Gui10.CauseCard, Gui10.LearningPath,
# Gui10.KeysAndWidth.) Data from the product's own fixture and functions (example.test names only).

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    $script:GuiFolder = Join-Path $script:RepoRoot 'src\Gui'
    Import-Module $script:ModulePath -Force
    foreach ($f in 'GuiModel', 'GuiView') { . (Join-Path $script:GuiFolder ($f + '.ps1')) }
    $script:Fixture = Join-Path $script:FixturePath 'demo-results-v2.json'
    $script:Data = Read-MspkiGuiResults -Path $script:Fixture
    # A finding for which several causes fit, and one whose cause the run found, by the engine's own conclusion.
    $script:IdOpen = ''; $script:IdFound = ''
    foreach ($f in @($script:Data.Findings | Where-Object { $null -ne $_ -and [string]$_.Status -in @('Critical', 'Fail', 'Error', 'Warning') })) {
        $dg = Get-MspkiFindingDiagnosis -Finding $f
        if ($null -eq $dg -or $null -eq $dg.PSObject.Properties['Conclusion']) { continue }
        if (-not $script:IdOpen -and [string]$dg.Conclusion -eq 'SeveralFit' -and [string]$dg.QuickLook) { $script:IdOpen = [string]$f.Id }
        if (-not $script:IdFound -and [string]$dg.Conclusion -eq 'Known') { $script:IdFound = [string]$f.Id }
    }

    function Invoke-InStaRunspace {
        param([string]$Script, [object[]]$Arguments = @())
        $rs = [System.Management.Automation.Runspaces.RunspaceFactory]::CreateRunspace()
        $rs.ApartmentState = [System.Threading.ApartmentState]::STA; $rs.ThreadOptions = [System.Management.Automation.Runspaces.PSThreadOptions]::ReuseThread; $rs.Open()
        $ps = [System.Management.Automation.PowerShell]::Create(); $ps.Runspace = $rs
        [void]$ps.AddScript($Script); foreach ($a in $Arguments) { [void]$ps.AddArgument($a) }
        try {
            $out = @((Invoke-TestStaWindow -PowerShell $ps))
            if ($ps.Streams.Error.Count -gt 0) { throw ($ps.Streams.Error | ForEach-Object { $_.ToString() }) -join '; ' }
            return $out
        }
        finally { [void](Close-TestStaRunspace -PowerShell $ps); $ps.Dispose(); $rs.Dispose() }
    }

    $script:Out = Join-Path $TestDrive 'out'
    $script:Run = Join-Path $script:Out 'run-now\results.json'
    [void][IO.Directory]::CreateDirectory((Split-Path -Parent $script:Run)); [IO.File]::Copy($script:Fixture, $script:Run, $true)
    $script:W = (Invoke-InStaRunspace -Arguments @($script:GuiFolder, $script:ModulePath, $script:Run, $script:Out, $script:IdOpen, $script:IdFound, (Join-Path $PSScriptRoot 'TestTiming.ps1')) -Script {
            param($folder, $module, $run, $outRoot, $idOpen, $idFound, $timing)
            Import-Module $module -Force
            . (Join-Path $folder 'GuiModel.ps1'); . (Join-Path $folder 'GuiView.ps1'); . (Join-Path $folder 'GuiEntity.ps1'); . (Join-Path $folder 'GuiApp.ps1'); . (Join-Path $folder 'GuiSnapshot.ps1')
            . $timing
            Import-MspkiGuiAssembly
            function Show-MspkiGuiMessage { param([string]$Text, [string]$Title, [string]$Icon) }
            function Set-MspkiGuiClipboard { param([string]$Text) return $true }
            $win = Initialize-MspkiGuiApplication -ModulePath $module -XamlPath (Join-Path $folder 'MainWindow.xaml') -OutputPath $outRoot
            $g = $script:MspkiGui; $ui = $g.Ui
            $win.WindowStartupLocation = 'Manual'; $win.Left = -32000; $win.Top = 0; $win.Width = 1360; $win.Height = 860; $win.ShowInTaskbar = $false; $win.Show(); [void]$win.Activate()
            Wait-MspkiGuiIdle -Rounds 3
            $r = [ordered]@{}
            $d = Read-MspkiGuiResults -Path $run
            $g.MapSync = $true
            Show-MspkiGuiRunResult -Result ([pscustomobject]@{ RunInfo = $d.RunInfo; Inventory = $d.Inventory; Findings = @($d.Findings); ExitCode = $d.ExitCode; OutputFolder = (Split-Path -Parent $run); ResultsPath = $run; ReportPath = ''; LogPath = '' })
            [void](Wait-MspkiGuiMapIdle); Wait-MspkiGuiIdle -Rounds 4
            $below = { param($root) $list = New-Object System.Collections.ArrayList; $stack = New-Object System.Collections.Stack; $stack.Push($root)
                while ($stack.Count -gt 0) { $n = $stack.Pop(); [void]$list.Add($n); $count = 0; try { $count = [System.Windows.Media.VisualTreeHelper]::GetChildrenCount($n) } catch { $count = 0 }
                    for ($i = $count - 1; $i -ge 0; $i--) { $stack.Push([System.Windows.Media.VisualTreeHelper]::GetChild($n, $i)) } }
                , $list }
            # A wrapping text that does not show all of its lines (one pixel of rounding allowed). Lines shortened on purpose, with an
            # ellipsis and a tooltip, are held by tests\Gui9.CutText.Tests.ps1.
            $whole = { param($t) $one = New-Object System.Windows.Controls.TextBlock; $one.Text = $t.Text; $one.FontSize = $t.FontSize; $one.FontFamily = $t.FontFamily; $one.FontWeight = $t.FontWeight; $one.TextWrapping = 'Wrap'; $one.Measure((New-Object System.Windows.Size(($t.ActualWidth + 1), 100000))); ($one.DesiredSize.Height -le $t.ActualHeight + 1) }
            $cutIn = { param($root) @((& $below $root) | Where-Object { $_ -is [System.Windows.Controls.TextBlock] -and $_.IsVisible -and [string]$_.Text -and $_.TextWrapping -ne 'NoWrap' -and $_.TextTrimming -eq 'None' -and -not (& $whole $_) } | ForEach-Object { [string]$_.Text }) }
            $inside = { param($el, $frame) $p = $el.TransformToAncestor($frame).Transform((New-Object System.Windows.Point(0, 0))); ($p.X -ge -1 -and $p.X + $el.ActualWidth -le $frame.ActualWidth + 1) }

            # ----- The sizes of 125 % and 150 % scaling -----
            foreach ($size in @(@('S125', 1536, 864), @('S150', 1280, 720), @('W150', 1280, 672))) {
                $k = [string]$size[0]; $bad = New-Object System.Collections.ArrayList
                Set-MspkiGuiSnapshotLayout -Window $win -Width ([double]$size[1]) -Height ([double]$size[2]); Wait-MspkiGuiIdle -Rounds 4
                # The Overview: the headline and the two lines under it, the actions.
                Select-MspkiGuiTab -Index 0; Wait-MspkiGuiIdle -Rounds 5
                foreach ($c in @(& $cutIn $ui.PanelResults)) { [void]$bad.Add('Overview cut: ' + $c) }
                if (-not (& $inside $ui.PanelResults $win.Content)) { [void]$bad.Add('Overview outside the window') }
                # The cause card of a finding for which several causes fit, and of one whose cause was found.
                foreach ($id in @($idOpen, $idFound)) {
                    Show-MspkiGuiFinding -Id $id -ToCauses; Wait-MspkiGuiIdle -Rounds 4
                    $card = @((& $below $ui.FindingHost) | Where-Object { $_ -is [System.Windows.FrameworkElement] -and [string]$_.Tag -eq 'CauseGuide' })[0]
                    if ($null -eq $card -or -not $card.IsVisible) { [void]$bad.Add('no cause card for ' + $id); continue }
                    foreach ($c in @(& $cutIn $card)) { [void]$bad.Add('cause card cut: ' + $c) }
                    $sv = [System.Windows.Media.VisualTreeHelper]::GetParent($card)
                    while ($null -ne $sv -and $sv -isnot [System.Windows.Controls.ScrollViewer]) { $sv = [System.Windows.Media.VisualTreeHelper]::GetParent($sv) }
                    if ($null -ne $sv) { $p = $card.TransformToAncestor($sv).Transform((New-Object System.Windows.Point(0, 0))); if ($p.X -lt 0 -or $p.X + $card.ActualWidth -gt $sv.ViewportWidth + 1) { [void]$bad.Add('cause card wider than its pane') } }
                }
                # The learning path: the longest stop.
                Select-MspkiGuiTab -Index 8; Wait-MspkiGuiIdle -Rounds 3
                [void](Show-MspkiGuiLearningStop -Key 'crl'); Wait-MspkiGuiIdle -Rounds 3
                foreach ($c in @(& $cutIn $ui.LearnPathPanel)) { [void]$bad.Add('learning path cut: ' + $c) }
                $sv = $ui.LearnDetailScroll; $p = $ui.LearnPathPanel.TransformToAncestor($sv).Transform((New-Object System.Windows.Point(0, 0)))
                if ($p.X -lt 0 -or $p.X + $ui.LearnPathPanel.ActualWidth -gt $sv.ViewportWidth + 1) { [void]$bad.Add('learning path wider than its card') }
                foreach ($b in @((& $below $ui.LearnPathPanel) | Where-Object { $_ -is [System.Windows.Controls.Button] -and $_.IsVisible })) { $q = $b.TransformToAncestor($sv).Transform((New-Object System.Windows.Point(0, 0))); if ($q.X + $b.ActualWidth -gt $sv.ViewportWidth + 1) { [void]$bad.Add('a button of the learning path is outside its card') } }
                if (-not (& $inside $ui.BtnLearnKeys $ui.TabLearn.Content)) { [void]$bad.Add('the "All keys" button is outside the page') }
                Close-MspkiGuiLearningPath; Wait-MspkiGuiIdle -Rounds 2
                # The list of keys.
                [void](Open-MspkiGuiKeySheet); Wait-MspkiGuiIdle -Rounds 3
                foreach ($c in @(& $cutIn $ui.SheetCard)) { [void]$bad.Add('keys cut: ' + $c) }
                $p = $ui.SheetCard.TransformToAncestor($win.Content).Transform((New-Object System.Windows.Point(0, 0)))
                if ($p.X -lt 0 -or $p.Y -lt 0 -or $p.X + $ui.SheetCard.ActualWidth -gt [double]$size[1] + 1 -or $p.Y + $ui.SheetCard.ActualHeight -gt [double]$size[2] + 1) { [void]$bad.Add('the list of keys is outside the window') }
                [void](Close-MspkiGuiSheet); Wait-MspkiGuiIdle -Rounds 2
                $r[$k + 'Bad'] = ($bad -join ' || '); $r[$k + 'Checked'] = $true
            }
            Clear-MspkiGuiSnapshotLayout -Window $win; Wait-MspkiGuiIdle -Rounds 3

            # ----- Speed (median of five after a warm-up; the wait for the page to be at rest is inside the time) -----
            $sw = New-Object System.Diagnostics.Stopwatch
            Select-MspkiGuiTab -Index 8; Wait-MspkiGuiIdle -Rounds 4
            # The first open on a run: the facts of the run are read for the stops (once for each run: the window keeps them).
            $r.PathFirstMs = Measure-TestMedianOfFive {
                Close-MspkiGuiLearningPath; $g.LearnFacts = $null; $g.LearnFactsFor = $null; Wait-MspkiGuiIdle -Rounds 2
                $sw.Restart(); [void](Show-MspkiGuiLearningStop -Index 0); Wait-MspkiGuiIdle -Rounds 2; $sw.Elapsed.TotalMilliseconds
            }
            $r.PathFromRun = [bool]$ui.LearnPathPanel.DataContext.FromRun
            $r.PathStopMs = Measure-TestMedianOfFive {
                [void](Show-MspkiGuiLearningStop -Index 0); Wait-MspkiGuiIdle -Rounds 2
                $sw.Restart(); [void](Show-MspkiGuiLearningStop -Key 'crl'); Wait-MspkiGuiIdle -Rounds 2; $sw.Elapsed.TotalMilliseconds
            }
            $r.PathNextMs = Measure-TestMedianOfFive {
                [void](Show-MspkiGuiLearningStop -Index 0); Wait-MspkiGuiIdle -Rounds 2
                $sw.Restart(); Step-MspkiGuiLearningPath -By 1; Wait-MspkiGuiIdle -Rounds 2; $sw.Elapsed.TotalMilliseconds
            }
            $r.PathNextKey = [string]$ui.LearnPathPanel.DataContext.Key
            Close-MspkiGuiLearningPath; Wait-MspkiGuiIdle -Rounds 2
            $r.KeysMs = Measure-TestMedianOfFive {
                $sw.Restart(); [void](Open-MspkiGuiKeySheet); Wait-MspkiGuiIdle -Rounds 2; $ms = $sw.Elapsed.TotalMilliseconds
                [void](Close-MspkiGuiSheet); Wait-MspkiGuiIdle -Rounds 2
                $ms
            }
            Select-MspkiGuiTab -Index 1; Wait-MspkiGuiIdle -Rounds 4
            $r.CauseMs = Measure-TestMedianOfFive {
                Show-MspkiGuiFinding -Id $idFound -ToCauses; Wait-MspkiGuiIdle -Rounds 2
                $sw.Restart(); Show-MspkiGuiFinding -Id $idOpen -ToCauses; Wait-MspkiGuiIdle -Rounds 2; $sw.Elapsed.TotalMilliseconds
            }
            $r.CauseShown = [bool](@((& $below $ui.FindingHost) | Where-Object { $_ -is [System.Windows.FrameworkElement] -and [string]$_.Tag -eq 'CauseGuide' -and $_.IsVisible }).Count)

            # ----- Keyboard: every button that was added -----
            Select-MspkiGuiTab -Index 8; Wait-MspkiGuiIdle -Rounds 3
            [void](Show-MspkiGuiLearningStop -Index 1); Wait-MspkiGuiIdle -Rounds 3
            $buttons = New-Object System.Collections.ArrayList
            foreach ($n in 'BtnLearnPath', 'BtnLearnKeys', 'BtnLearnPathClose', 'BtnLearnPathBack', 'BtnLearnPathSkip', 'BtnLearnPathNext', 'BtnLearnPathShow', 'BtnWelcomeLearn', 'BtnTheme') {
                $b = $ui[$n]
                [void]$buttons.Add(('{0}:{1}:{2}:{3}' -f $n, [bool]$b.IsTabStop, [bool][System.Windows.Automation.AutomationProperties]::GetName($b), ($null -ne $b.FocusVisualStyle)))
            }
            $r.Buttons = ($buttons -join ' ')
            $win.Close()
            [pscustomobject]$r
        })[-1]
}

Describe 'The sizes of 125 % and 150 % scaling' {
    It 'the fixture holds a finding of each kind, so both shapes of the cause card are looked at' {
        $script:IdOpen | Should -Not -BeNullOrEmpty
        $script:IdFound | Should -Not -BeNullOrEmpty
    }

    It 'at <_> nothing of what this session touched is cut or outside its place' -ForEach 'S125', 'S150', 'W150' {
        $script:W.($_ + 'Checked') | Should -BeTrue
        $script:W.($_ + 'Bad') | Should -BeNullOrEmpty
    }
}

Describe 'Speed of what was added' {
    It 'the learning path is on show within 120 ms: the first open on a run, a stop, the next stop' -Tag 'Perf' {
        Write-Host ('    learning path: first open on a run {0:0} ms, a stop {1:0} ms, the next stop {2:0} ms; list of keys {3:0} ms; cause card {4:0} ms (medians of five)' -f $script:W.PathFirstMs, $script:W.PathStopMs, $script:W.PathNextMs, $script:W.KeysMs, $script:W.CauseMs)
        $script:W.PathFromRun | Should -BeTrue
        $script:W.PathNextKey | Should -Be 'trust'
        $script:W.PathFirstMs | Should -BeLessOrEqual (Get-TestPerfBudget 120)
        $script:W.PathStopMs | Should -BeLessOrEqual (Get-TestPerfBudget 120)
        $script:W.PathNextMs | Should -BeLessOrEqual (Get-TestPerfBudget 120)
    }

    It 'the list of keys is on show within 120 ms' -Tag 'Perf' {
        $script:W.KeysMs | Should -BeLessOrEqual (Get-TestPerfBudget 120)
    }

    It 'a finding with its cause card is on show within 120 ms' -Tag 'Perf' {
        $script:W.CauseShown | Should -BeTrue
        $script:W.CauseMs | Should -BeLessOrEqual (Get-TestPerfBudget 120)
    }
}

Describe 'Windows animations off' {
    It 'nothing that was added moves: the window has the animations it had, all of the map' {
        $xaml = [IO.File]::ReadAllLines((Join-Path $script:GuiFolder 'MainWindow.xaml'))
        $moving = @(0..($xaml.Count - 1) | Where-Object { $xaml[$_] -match '<(Storyboard|DoubleAnimation|ColorAnimation|ThicknessAnimation|BeginStoryboard)\b' })
        $moving.Count | Should -Be 4
        # All four are inside the map page (the Migration view's marks), which follows the Windows setting.
        $from = (0..($xaml.Count - 1) | Where-Object { $xaml[$_] -match '<TabItem x:Name="TabMap"' })[0]
        $to = (0..($xaml.Count - 1) | Where-Object { $_ -gt $from -and $xaml[$_] -match '<TabItem x:Name="' })[0]
        @($moving | Where-Object { $_ -lt $from -or $_ -gt $to }) | Should -BeNullOrEmpty
        @([IO.File]::ReadAllLines((Join-Path $script:GuiFolder 'Theme.xaml')) | Where-Object { $_ -match '<(Storyboard|DoubleAnimation|ColorAnimation|BeginStoryboard)\b' }).Count | Should -Be 0
    }

    It 'the code of the learning path, the list of keys and the two voice functions starts no animation' {
        $page = [IO.File]::ReadAllText((Join-Path $script:GuiFolder 'GuiLearnPage.ps1'))
        $at = $page.IndexOf('function Get-MspkiGuiLearningModel')
        $at | Should -BeGreaterThan 0
        $page.Substring($at) | Should -Not -Match 'Animation|Storyboard|DispatcherTimer'
        $learn = [IO.File]::ReadAllText((Join-Path $script:GuiFolder 'GuiLearn.ps1'))
        $at = $learn.IndexOf('function Get-MspkiGuiLearningData')
        $at | Should -BeGreaterThan 0
        $learn.Substring($at) | Should -Not -Match 'Animation|Storyboard|DispatcherTimer'
    }
}

Describe 'Keyboard: the buttons that were added' {
    It 'each is a Tab stop, has a name for a screen reader and a focus mark' {
        $parts = @($script:W.Buttons -split ' ')
        $parts.Count | Should -Be 9
        foreach ($p in $parts) { $p | Should -Match ':True:True:True$' }
    }
}
