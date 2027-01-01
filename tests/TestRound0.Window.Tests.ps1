# Test round 0 fixes, the real window (off-screen, STA runspace): A-1 (page content reachable by UI Automation) and B-2 (opens on the
# Overview with content). Fixture: tests\fixtures\demo-results-v2.json (example.test only).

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

    $script:Win = Invoke-InStaRunspace -Arguments @($script:GuiFolder, $script:ModulePath, (Join-Path $script:FixturePath 'demo-results-v2.json'), $TestDrive) -Script {
        param($folder, $module, $results, $outRoot)
        Import-Module $module -Force
        . (Join-Path $folder 'GuiModel.ps1'); . (Join-Path $folder 'GuiView.ps1'); . (Join-Path $folder 'GuiEntity.ps1'); . (Join-Path $folder 'GuiApp.ps1'); . (Join-Path $folder 'GuiSnapshot.ps1')
        Import-MspkiGuiAssembly
        $r = [ordered]@{}
        $names = {
            param($peer, [int]$depth)
            $acc = New-Object System.Collections.Generic.List[string]
            $queue = New-Object System.Collections.Generic.Queue[object]
            $queue.Enqueue(@($peer, 0))
            while ($queue.Count -gt 0) {
                $item = $queue.Dequeue(); $p = $item[0]; $d = $item[1]
                $n = $p.GetName(); if ($n) { $acc.Add($n) }
                if ($d -ge $depth) { continue }
                $p.ResetChildrenCache(); $kids = $p.GetChildren()
                if ($null -ne $kids) { foreach ($k in $kids) { $queue.Enqueue(@($k, ($d + 1))) } }
            }
            $acc.ToArray()
        }

        # B-2: a fresh window with no results file.
        $win = Initialize-MspkiGuiApplication -ModulePath $module -XamlPath (Join-Path $folder 'MainWindow.xaml') -OutputPath $outRoot
        $ui = $script:MspkiGui.Ui
        $win.WindowStartupLocation = 'Manual'; $win.Left = -32000; $win.Top = 0; $win.Width = 1360; $win.Height = 860; $win.Show()
        Wait-MspkiGuiIdle -Rounds 4
        $r.StartTab = $ui.Tabs.SelectedIndex
        $r.StartNav = $ui.NavList.SelectedIndex
        $r.WelcomeShown = $ui.PanelWelcome.IsVisible
        $r.WelcomeRunShown = $ui.BtnWelcomeRun.IsVisible
        # B-13: the Run options header has an accessible name.
        $hd = $ui.ExpOptions.Template.FindName('Hd', $ui.ExpOptions)
        $r.OptionsName = [System.Windows.Automation.Peers.UIElementAutomationPeer]::CreatePeerForElement($hd).GetName()
        $tabsPeer = [System.Windows.Automation.Peers.UIElementAutomationPeer]::CreatePeerForElement($ui.Tabs)
        $r.StartUiaNames = @(& $names $tabsPeer 14)
        $win.Close(); Wait-MspkiGuiIdle -Rounds 2

        # A-1: with results, every page's controls are found by name through UI Automation.
        $win = Initialize-MspkiGuiApplication -ModulePath $module -XamlPath (Join-Path $folder 'MainWindow.xaml') -OutputPath $outRoot -OpenResults $results
        $ui = $script:MspkiGui.Ui
        $win.WindowStartupLocation = 'Manual'; $win.Left = -32000; $win.Top = 0; $win.Width = 1360; $win.Height = 860; $win.Show()
        Wait-MspkiGuiIdle -Rounds 4
        $pages = [ordered]@{}
        for ($i = 0; $i -lt $ui.Tabs.Items.Count; $i++) {
            $ui.Tabs.SelectedIndex = $i; Wait-MspkiGuiIdle -Rounds 3
            $peer = [System.Windows.Automation.Peers.UIElementAutomationPeer]::CreatePeerForElement($ui.Tabs)
            $pages[[string]$ui.Tabs.Items[$i].Name] = @(& $names $peer 16)
        }
        $r.Pages = $pages

        # B-10 / item 6: Explain mode on the Overview underlines terms inside sentences, and the keyboard reaches each one with its tip.
        $ui.Tabs.SelectedIndex = 0; Wait-MspkiGuiIdle -Rounds 3
        $ui.TglExplain.IsChecked = $true
        $r.ExplainCount = Update-MspkiGuiExplain
        Wait-MspkiGuiIdle -Rounds 2
        $blocks = @($script:MspkiGui.ExplainSaved.Keys)
        $long = @($blocks | Where-Object { ([string]$script:MspkiGui.ExplainSaved[$_].Text).Length -gt 48 })
        $r.InSentence = $long.Count
        $link = @($blocks | ForEach-Object { @($_.Inlines | Where-Object { $_ -is [System.Windows.Documents.Hyperlink] }) } | Where-Object { $_.IsEnabled })[0]
        $r.LinkFocusable = [bool]$link.Focusable
        $r.LinkHelp = [System.Windows.Automation.AutomationProperties]::GetHelpText($link)
        [void][System.Windows.Input.Keyboard]::Focus($link); Wait-MspkiGuiIdle -Rounds 3
        $r.LinkFocused = [bool]$link.IsKeyboardFocused
        $r.TipOpenOnFocus = [bool]$link.ToolTip.IsOpen
        [void][System.Windows.Input.Keyboard]::Focus($ui.NavList); Wait-MspkiGuiIdle -Rounds 2
        $r.TipClosedOnBlur = -not [bool]$link.ToolTip.IsOpen
        $sample = $long[0]; $orig = [string]$script:MspkiGui.ExplainSaved[$sample].Text
        $ui.TglExplain.IsChecked = $false; [void](Update-MspkiGuiExplain)
        $r.RestoredText = ([string]$sample.Text -eq $orig) -and (@($sample.Inlines | Where-Object { $_ -is [System.Windows.Documents.Hyperlink] }).Count -eq 0)
        # B-14: the Learn search puts the exact term first.
        $ui.Tabs.SelectedIndex = 8; Wait-MspkiGuiIdle -Rounds 2
        $ui.FltLearn.Text = 'CRL'; Update-MspkiGuiLearnFilter; Wait-MspkiGuiIdle -Rounds 2
        $r.LearnFirst = [string]@($ui.LearnList.Items)[0].Title
        $r.LearnSelected = [string]$ui.LearnList.SelectedItem.Title
        $ui.FltLearn.Text = ''; Update-MspkiGuiLearnFilter
        $win.Close(); Wait-MspkiGuiIdle -Rounds 2
        [pscustomobject]$r
    }
}

Describe 'B-9: the end of a run does not block the window' {
    BeforeAll {
        $script:Defer = Invoke-InStaRunspace -Arguments @($script:GuiFolder, $script:ModulePath, (Join-Path $script:FixturePath 'demo-results-v2.json'), (Join-Path $TestDrive 'out-defer')) -Script {
            param($folder, $module, $results, $outRoot)
            Import-Module $module -Force
            . (Join-Path $folder 'GuiModel.ps1'); . (Join-Path $folder 'GuiView.ps1'); . (Join-Path $folder 'GuiEntity.ps1'); . (Join-Path $folder 'GuiApp.ps1'); . (Join-Path $folder 'GuiSnapshot.ps1')
            Import-MspkiGuiAssembly
            $win = Initialize-MspkiGuiApplication -ModulePath $module -XamlPath (Join-Path $folder 'MainWindow.xaml') -OutputPath $outRoot
            $g = $script:MspkiGui; $ui = $g.Ui
            $win.WindowStartupLocation = 'Manual'; $win.Left = -32000; $win.Top = 0; $win.Width = 1360; $win.Height = 860; $win.Show()
            Wait-MspkiGuiIdle -Rounds 4
            $d = Read-MspkiGuiResults -Path $results
            $r = [ordered]@{}
            # Warm up once, then compare the synchronous part of a full show with a deferred one.
            Show-MspkiGuiResult -Data $d; Wait-MspkiGuiIdle -Rounds 4
            . (Join-Path $folder '..\..\tests\TestTiming.ps1')
            $full = @(foreach ($i in 1..3) { Clear-TestTimingMemory; $sw = [Diagnostics.Stopwatch]::StartNew(); Show-MspkiGuiResult -Data $d; $sw.ElapsedMilliseconds; Wait-MspkiGuiIdle -Rounds 4 })
            $sync = @(foreach ($i in 1..3) { Clear-TestTimingMemory; $sw = [Diagnostics.Stopwatch]::StartNew(); Show-MspkiGuiResult -Data $d -Defer; $sw.ElapsedMilliseconds; [void](Wait-MspkiGuiResultShown) })
            $r.FullMs = ($full | Measure-Object -Minimum).Minimum
            $r.SyncMs = ($sync | Measure-Object -Minimum).Minimum
            # Right after a deferred show nothing is built yet (FIX-6 D5: even the Overview is worked out by the background worker);
            # once idle every page is.
            # (What was on screen stays until the worker's answer is applied: the rows are emptied here so that "nothing built" shows.)
            $g.Rows = (New-Object 'System.Collections.Generic.List[object]')
            Show-MspkiGuiResult -Data $d -Defer
            $r.RowsAtOnce = $g.Rows.Count
            [void](Wait-MspkiGuiResultShown)   # FIX-5 B5: part of each page is computed by the background worker
            $r.Headline = [string]$g.Summary.Health.Title
            $r.Rows = $g.Rows.Count; $r.Obj = @($g.ObjRows).Count; $r.Svc = @($ui.SvcList.ItemsSource).Count; $r.Palette = @($g.PaletteItems).Count
            # AUDIT-5 A5-28: how long each stage held the window's thread (the best of three deferred shows), for an absolute budget.
            $stageBest = @{}
            foreach ($i in 1..3) {
                Show-MspkiGuiResult -Data $d -Defer; [void](Wait-MspkiGuiResultShown)
                foreach ($k in @($g.StageMs.Keys)) { if (-not $stageBest.ContainsKey($k) -or [double]$g.StageMs[$k] -lt [double]$stageBest[$k]) { $stageBest[$k] = [double]$g.StageMs[$k] } }
            }
            $r.StageMs = $stageBest
            # A newer result cancels the steps still queued for the older one.
            Show-MspkiGuiResult -Data $d -Defer
            $g.Data = $null; $g.ShowGeneration = 1 + [int]$g.ShowGeneration; $g.Rows = (New-Object 'System.Collections.Generic.List[object]')
            Wait-MspkiGuiIdle -Rounds 8
            $r.StaleSkipped = ($g.Rows.Count -eq 0)
            # B-16: the words of a "What to do next" action title find its finding in the command palette.
            Show-MspkiGuiResult -Data $d; Wait-MspkiGuiIdle -Rounds 4
            $act = @($ui.ActionList.ItemsSource)[0]
            $r.ActionTitle = [string]$act.Title
            $hits = @(Find-MspkiGuiPaletteItem -Query ([string]$act.Title) -Items $g.PaletteItems)
            $r.PaletteFindsAction = (@($hits | Where-Object { [string]$_.Action -eq ('finding:' + [string]$act.Tag) }).Count -gt 0)
            # B-18: Ctrl+O while a cancelled run is still saving says so and is remembered (never ignored without a word).
            $script:toasts = New-Object System.Collections.ArrayList
            function Show-MspkiGuiToast { param([string]$Title, [string]$Text, [string]$Tone) [void]$script:toasts.Add($Text); return $true }
            $g.Run = [pscustomobject]@{ CancelRequested = [DateTime]::Now }; $ui.BtnOpenResults.IsEnabled = $false
            $r.CtrlOHandled = [bool](Invoke-MspkiGuiShortcut -Key 'O' -Ctrl $true -Alt $false -Shift $false)
            $r.OpenQueued = [bool]$g.OpenAfterRun
            $r.OpenToast = ($script:toasts -join '|')
            $g.Run = $null; $g.OpenAfterRun = $false; $ui.BtnOpenResults.IsEnabled = $true
            # B-7 / B-8: the score explanation closes with Esc, and it holds no mouse capture that could swallow a system close.
            Show-MspkiGuiResult -Data $d; Wait-MspkiGuiIdle -Rounds 4
            $ui.Tabs.SelectedIndex = 0; Wait-MspkiGuiIdle -Rounds 2
            $ui.BtnScoreHow.RaiseEvent((New-Object System.Windows.RoutedEventArgs([System.Windows.Controls.Primitives.ButtonBase]::ClickEvent))); Wait-MspkiGuiIdle -Rounds 2
            $r.ScoreOpen = [bool]$ui.PopScore.IsOpen
            $r.EscHandled = [bool](Invoke-MspkiGuiShortcut -Key 'Escape' -Ctrl $false -Alt $false -Shift $false); Wait-MspkiGuiIdle -Rounds 2
            $r.ScoreClosedByEsc = -not [bool]$ui.PopScore.IsOpen
            $r.StaysOpenControlled = [bool]$ui.PopScore.StaysOpen
            $ui.BtnScoreHow.RaiseEvent((New-Object System.Windows.RoutedEventArgs([System.Windows.Controls.Primitives.ButtonBase]::ClickEvent))); Wait-MspkiGuiIdle -Rounds 2
            $r.CaptureWhileOpen = ($null -ne [System.Windows.Input.Mouse]::Captured)
            $win.Close(); Wait-MspkiGuiIdle -Rounds 2
            [pscustomobject]$r
        }
    }
    It 'builds only the Overview at once (well under the time of the whole show)' {
        $script:Defer.SyncMs | Should -BeLessThan (0.75 * $script:Defer.FullMs)
        $script:Defer.RowsAtOnce | Should -Be 0
        $script:Defer.Headline | Should -Not -BeNullOrEmpty
    }
    It 'keeps every step of filling the pages under the 50 ms rule (AUDIT-5 A5-28, FIX-5 B5)' -Tag 'Perf' {
        # Each page is filled after the Overview, once, when the results of a run appear; StageMs keeps the longest single step of each
        # stage on the window's thread. Measured on the development computer (this fixture, best of three):
        #   GUI-2 (one step per page): Findings 156 ms, Objects 163 ms, Tree 91 ms, Services 31 ms, Timeline 2 ms, Pki 0 ms.
        #   FIX-5 B5 (rows, discovery tree, object list and palette index computed by the background worker; applied in short steps):
        #   Findings 34 ms (its longest step selects the first row and builds its details pane), Objects 21 ms, Tree 4 ms.
        $ms = $script:Defer.StageMs
        foreach ($s in 'Findings', 'Tree', 'Objects', 'Services', 'Timeline', 'Pki') { $ms.ContainsKey($s) | Should -BeTrue -Because $s }
        ($ms.GetEnumerator() | ForEach-Object { '{0}={1:N0}' -f $_.Key, $_.Value }) -join ' ' | Write-Host
        foreach ($s in 'Findings', 'Tree', 'Objects', 'Services', 'Timeline', 'Pki') { [double]$ms[$s] | Should -BeLessThan (Get-TestPerfBudget 50) -Because $s }
    }
    It 'fills every page once the window is idle' {
        $script:Defer.Rows | Should -BeGreaterThan 0
        $script:Defer.Obj | Should -BeGreaterThan 0
        $script:Defer.Svc | Should -Be 6
        $script:Defer.Palette | Should -BeGreaterThan 0
    }
    It 'B-7 / B-8: the score explanation closes with Esc and captures no mouse (a system close is not swallowed)' {
        $script:Defer.ScoreOpen | Should -BeTrue
        $script:Defer.EscHandled | Should -BeTrue
        $script:Defer.ScoreClosedByEsc | Should -BeTrue
        $script:Defer.StaysOpenControlled | Should -BeTrue
        $script:Defer.CaptureWhileOpen | Should -BeFalse
    }
    It 'B-16: the command palette finds the finding of a "What to do next" action by the action title' {
        $script:Defer.ActionTitle | Should -Not -BeNullOrEmpty
        $script:Defer.PaletteFindsAction | Should -BeTrue
    }
    It 'B-18: Ctrl+O while a cancelled run is still saving says why and opens the dialog when the run has finished' {
        $script:Defer.CtrlOHandled | Should -BeTrue
        $script:Defer.OpenQueued | Should -BeTrue
        $script:Defer.OpenToast | Should -Match 'still saving its partial results'
    }
    It 'drops the queued steps of an older result' {
        $script:Defer.StaleSkipped | Should -BeTrue
    }
}

Describe 'P9: a map search brings its first match into view' {
    BeforeAll {
        . (Join-Path $PSScriptRoot 'GuiMapFixture.ps1')
        $doc = New-MspkiTestLargeResults -CaCount 6 -EndpointCount 60 -ObjectCount 80
        $outRoot = Join-Path $TestDrive 'out-map'
        $runDir = Join-Path $outRoot 'large-run'
        New-Item -ItemType Directory -Path $runDir -Force | Out-Null
        $res = Join-Path $runDir 'results.json'
        [IO.File]::WriteAllText($res, ($doc | ConvertTo-Json -Depth 12), (New-Object Text.UTF8Encoding $false))
        $script:MapSearch = Invoke-InStaRunspace -Arguments @($script:GuiFolder, $script:ModulePath, $res, $outRoot) -Script {
            param($folder, $module, $results, $outRoot)
            Import-Module $module -Force
            . (Join-Path $folder 'GuiModel.ps1'); . (Join-Path $folder 'GuiView.ps1'); . (Join-Path $folder 'GuiEntity.ps1'); . (Join-Path $folder 'GuiApp.ps1'); . (Join-Path $folder 'GuiSnapshot.ps1')
            Import-MspkiGuiAssembly
            $win = Initialize-MspkiGuiApplication -ModulePath $module -XamlPath (Join-Path $folder 'MainWindow.xaml') -OutputPath $outRoot -OpenResults $results
            $g = $script:MspkiGui; $ui = $g.Ui
            $win.WindowStartupLocation = 'Manual'; $win.Left = -32000; $win.Top = 0; $win.Width = 1360; $win.Height = 860; $win.Show()
            Wait-MspkiGuiIdle -Rounds 4; Wait-MspkiGuiMapIdle
            $ui.Tabs.SelectedItem = $ui.TabMap; Wait-MspkiGuiIdle -Rounds 2; Wait-MspkiGuiMapIdle; Wait-MspkiGuiIdle -Rounds 2
            $inView = {
                param($d)
                $y = ([double]$d.Node.Y + [double]$g.MapPageDrawn.Top) * $g.MapZoom + $g.MapOffY
                ($y -ge 0 -and $y -le $ui.MapViewport.ActualHeight)
            }
            $last = @($g.MapPageDrawn.Nodes | Where-Object { $_.Node.Kind -eq 'Endpoint' } | Sort-Object { [double]$_.Node.Y } -Descending)[0]
            $r = [ordered]@{ Label = [string]$last.Node.Label; VisibleBefore = (& $inView $last) }
            $ui.FltMap.Text = [string]$last.Node.Label
            $g.MapSearchTimer.Stop(); Update-MspkiGuiMapPage; Wait-MspkiGuiMapIdle; Wait-MspkiGuiIdle -Rounds 3
            $hit = @($g.MapPageDrawn.Nodes | Where-Object { $_.Node.Match -and [string]$_.Node.Label -eq $r.Label } | Sort-Object { [double]$_.Node.Y })[0]
            $r.Stats = $ui.TxtMapPageStats.Text
            $r.VisibleAfter = (& $inView $hit)
            $win.Close(); Wait-MspkiGuiIdle -Rounds 2
            [pscustomobject]$r
        }
    }
    It 'scrolls the first match into view (it started below the fold)' {
        $script:MapSearch.VisibleBefore | Should -BeFalse
        $script:MapSearch.Stats | Should -Match 'match'
        $script:MapSearch.VisibleAfter | Should -BeTrue
    }
}

Describe 'B-10 / item 6: Explain mode on the Overview, by keyboard' {
    It 'underlines PKI terms on the Overview, including terms inside sentences' {
        $script:Win.ExplainCount | Should -BeGreaterThan 5
        $script:Win.InSentence | Should -BeGreaterThan 0
    }
    It 'lets the keyboard reach a term and shows its explanation on focus (and tells screen readers)' {
        $script:Win.LinkFocusable | Should -BeTrue
        $script:Win.LinkFocused | Should -BeTrue
        $script:Win.TipOpenOnFocus | Should -BeTrue
        $script:Win.TipClosedOnBlur | Should -BeTrue
        $script:Win.LinkHelp | Should -Match 'Learn page'
    }
    It 'B-14: the Learn search for "CRL" shows the term CRL first and selects it' {
        $script:Win.LearnFirst | Should -Be 'CRL'
        $script:Win.LearnSelected | Should -Be 'CRL'
    }
    It 'gives every text its own content back when Explain mode is turned off' {
        $script:Win.RestoredText | Should -BeTrue
    }
}

Describe 'B-2: the window opens on the Overview with content' {
    It 'selects the Overview page and the navigation item' {
        $script:Win.StartTab | Should -Be 0
        $script:Win.StartNav | Should -Be 0
    }
    It 'B-13: names the Run options header for assistive technology' {
        $script:Win.OptionsName | Should -Be 'Run options'
    }
    It 'shows the welcome card with its Run button' {
        $script:Win.WelcomeShown | Should -BeTrue
        $script:Win.WelcomeRunShown | Should -BeTrue
    }
}

Describe 'A-1: page content is exposed to UI Automation' {
    It 'exposes the welcome buttons by name before any run' {
        $script:Win.StartUiaNames | Should -Contain 'Run health check'
        $script:Win.StartUiaNames | Should -Contain 'Open an earlier results.json'
    }
    It 'exposes named controls inside every page' {
        foreach ($k in $script:Win.Pages.Keys) {
            $n = @($script:Win.Pages[$k])
            # The page itself plus at least a few named controls inside it.
            $n.Count | Should -BeGreaterThan 3 -Because "page $k must expose its content"
        }
    }
    It 'exposes known controls of the Overview and the Findings page' {
        ($script:Win.Pages['TabSummary'] -join '|') | Should -Match 'How is this scored'
        ($script:Win.Pages['TabFindings'] -join '|') | Should -Match 'Search'
    }
}
