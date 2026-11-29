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
            $out = @($ps.Invoke())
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
        $win.Close(); Wait-MspkiGuiIdle -Rounds 2
        [pscustomobject]$r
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
    It 'gives every text its own content back when Explain mode is turned off' {
        $script:Win.RestoredText | Should -BeTrue
    }
}

Describe 'B-2: the window opens on the Overview with content' {
    It 'selects the Overview page and the navigation item' {
        $script:Win.StartTab | Should -Be 0
        $script:Win.StartNav | Should -Be 0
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
