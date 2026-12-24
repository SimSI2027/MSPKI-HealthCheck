# REL-2D: the Timeline and the Discovery map are shown quickly in a window that has been used (owner decision D97).
# The 150 ms tests (GuiTimeline, GuiMap) stayed at 50 to 75 ms alone and reached 150 to 180 ms in a full suite. The cause: the first
# list, menu or tooltip that opens connects Windows' accessibility service (UI Automation) to the process, and from then on WPF tells it
# about every text, button and scroll bar of each page that is shown, also a hidden or empty one (about 0.2 ms each on the dev VM). Every
# user is in that state within seconds, and a screen reader needs it, so it is the state measured here: a list is opened first.
# Target: a median of 120 ms (five displays after a warm-up, each on a freshly opened run), so normal variation stays under the 150 ms
# limit, which is unchanged. Beside the two timings: the facts that make the pages quick, which do not depend on the machine.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    foreach ($f in 'GuiModel.ps1', 'GuiView.ps1') { . (Join-Path $script:RepoRoot ('src\Gui\' + $f)) }
    . (Join-Path $PSScriptRoot 'GuiMapFixture.ps1')
    $outRoot = Join-Path $TestDrive 'out'
    New-Item -ItemType Directory -Path $outRoot -Force | Out-Null
    $large = Join-Path $outRoot 'large.json'
    [IO.File]::WriteAllText($large, ((New-MspkiTestLargeResults -CaCount 12 -EndpointCount 200 -ObjectCount 500 -WithUnreadCa) | ConvertTo-Json -Depth 12), (New-Object Text.UTF8Encoding $false))
    $rs = [System.Management.Automation.Runspaces.RunspaceFactory]::CreateRunspace()
    $rs.ApartmentState = [System.Threading.ApartmentState]::STA
    $rs.ThreadOptions = [System.Management.Automation.Runspaces.PSThreadOptions]::ReuseThread
    $rs.Open()
    $ps = [System.Management.Automation.PowerShell]::Create()
    $ps.Runspace = $rs
    [void]$ps.AddScript({
            param($folder, $module, $demo, $large, $outRoot, $timing)
            Import-Module $module -Force
            foreach ($f in 'GuiModel.ps1', 'GuiView.ps1', 'GuiEntity.ps1', 'GuiApp.ps1', 'GuiSnapshot.ps1') { . (Join-Path $folder $f) }
            . $timing
            Import-MspkiGuiAssembly
            function Show-MspkiGuiMessage { param($Text, $Title, $Icon) Write-Output ('MESSAGEBOX: ' + $Text) }
            $win = Initialize-MspkiGuiApplication -ModulePath $module -XamlPath (Join-Path $folder 'MainWindow.xaml') -OutputPath $outRoot -OpenResults $demo
            $g = $script:MspkiGui; $ui = $g.Ui
            $win.WindowStartupLocation = 'Manual'; $win.Left = -32000; $win.Top = 0; $win.Width = 1360; $win.Height = 860; $win.Show(); [void]$win.Activate()
            $settle = { [void](Wait-MspkiGuiIdle -Rounds 3); [void](Wait-MspkiGuiMapIdle); [void](Wait-MspkiGuiIdle -Rounds 2) }
            & $settle
            $r = [ordered]@{}
            # A window in use: a filter's list was opened once, and every page, the map's tree and a details pane were looked at.
            $ui.Tabs.SelectedItem = $ui.TabFindings; & $settle
            $ui.FltSeverity.IsDropDownOpen = $true; & $settle; $ui.FltSeverity.IsDropDownOpen = $false; & $settle
            $r.Connected = [System.Windows.Automation.Peers.AutomationPeer]::ListenerExists([System.Windows.Automation.Peers.AutomationEvents]::PropertyChanged)
            foreach ($i in 0..11) { Select-MspkiGuiTab -Index $i; & $settle }
            $sw = New-Object System.Diagnostics.Stopwatch

            # ----- Timeline (the same measurement as GuiTimeline.Tests.ps1)
            $key = { param([string]$k) $h = Invoke-MspkiGuiShortcut -Key $k -Ctrl $true -Alt $false -Shift $false; Wait-MspkiGuiMapIdle; Wait-MspkiGuiIdle -Rounds 2; $h }
            $r.TimelineMs = Measure-TestMedianOfFive {
                [void](Open-MspkiGuiResultsFile -Path $demo); [void](Wait-MspkiGuiMapIdle); [void](Wait-MspkiGuiIdle -Rounds 2)
                [void](& $key 'D1')
                $sw.Restart(); [void](& $key 'D5'); $ms = $sw.Elapsed.TotalMilliseconds
                if ($ui.Tabs.SelectedItem -ne $ui.TabTimeline) { throw 'Ctrl+5 did not open the Timeline' }
                $ms
            }
            # The axis: what was drawn when the rows arrived is what stands there after the page was shown (it is not drawn again).
            [void](Open-MspkiGuiResultsFile -Path $demo); & $settle; [void](& $key 'D1')
            $before = @($ui.TlAxisHost.Children)
            [void](& $key 'D5'); & $settle
            $after = @($ui.TlAxisHost.Children)
            $same = 0; foreach ($c in $after) { foreach ($b in $before) { if ([object]::ReferenceEquals($b, $c)) { $same++ } } }
            $r.AxisParts = $after.Count; $r.AxisKept = $same
            # ... and it lines up with the lanes of the rows, the scroll bar counted.
            $bar = 0.0; if ($null -ne $g.TlScroll -and $g.TlScroll.ComputedVerticalScrollBarVisibility -eq 'Visible') { $bar = $ui.TlList.ActualWidth - $g.TlScroll.ViewportWidth }
            $r.AxisBar = [math]::Round($bar, 1); $r.AxisRight = [math]::Round([double]$ui.TlAxisHost.Margin.Right, 1)
            # The selectable values of the details pane: no scroll viewer and no scroll bar of their own (they never scroll).
            $boxes = 0; $parts = 0
            $q = New-Object System.Collections.Queue; $q.Enqueue(@($ui.TimelineHost, $false))
            while ($q.Count -gt 0) {
                $x = $q.Dequeue(); $v = $x[0]; $in = $x[1]
                if ($v -is [System.Windows.Controls.TextBox]) { $boxes++; $in = $true }
                elseif ($in -and ($v -is [System.Windows.Controls.ScrollViewer] -or $v -is [System.Windows.Controls.Primitives.ScrollBar])) { $parts++ }
                $n = [System.Windows.Media.VisualTreeHelper]::GetChildrenCount($v)
                for ($i = 0; $i -lt $n; $i++) { $q.Enqueue(@([System.Windows.Media.VisualTreeHelper]::GetChild($v, $i), $in)) }
            }
            $r.ValueBoxes = $boxes; $r.ValueScrollParts = $parts
            # The rows: each has its icon; a part that a row does not show is not made.
            $r.RowsSeen = 0; $blankRow = New-Object System.Collections.ArrayList; $r.PartsHidden = 0; $r.PartsMade = 0
            for ($i = 0; $i -lt $ui.TlList.Items.Count; $i++) {
                $c = $ui.TlList.ItemContainerGenerator.ContainerFromIndex($i)
                if ($null -eq $c -or -not $c.IsVisible) { continue }
                $r.RowsSeen++
                $it = $ui.TlList.Items[$i]
                $gl = Find-MspkiGuiSnapshotVisual -Root $c -Test { param($v) $v -is [System.Windows.Documents.Glyphs] -and $null -ne $v.DataContext -and [string]$v.DataContext.Id -eq [string]$it.Id -and $v.HorizontalAlignment -eq 'Stretch' }
                if ($null -eq $gl -or $gl.ActualWidth -lt 8 -or [double]$gl.FontRenderingEmSize -ne 12 -or [string]$gl.UnicodeString -ne [string]$it.Glyph) { [void]$blankRow.Add([string]$it.Title) }
                $q = New-Object System.Collections.Queue; $q.Enqueue($c)
                while ($q.Count -gt 0) {
                    $v = $q.Dequeue()
                    if ($v -is [System.Windows.Controls.Border] -and $v.Visibility -ne 'Visible' -and $v.Child -is [System.Windows.Controls.ContentPresenter]) { $r.PartsHidden++; $r.PartsMade += [System.Windows.Media.VisualTreeHelper]::GetChildrenCount($v.Child) }
                    $n = [System.Windows.Media.VisualTreeHelper]::GetChildrenCount($v)
                    for ($k = 0; $k -lt $n; $k++) { $q.Enqueue([System.Windows.Media.VisualTreeHelper]::GetChild($v, $k)) }
                }
            }
            $r.RowsBlank = ($blankRow.ToArray() -join '; ')

            # ----- Map (the same measurement as GuiMap.Tests.ps1)
            [void](Open-MspkiGuiResultsFile -Path $large); & $settle
            $ui.Tabs.SelectedItem = $ui.TabMap; & $settle
            $ui.RbMapTree.IsChecked = $true; & $settle; $ui.RbMapCanvas.IsChecked = $true; & $settle
            $r.MapMs = Measure-TestMedianOfFive {
                $ui.Tabs.SelectedItem = $ui.TabSummary; [void](Wait-MspkiGuiIdle -Rounds 1)
                [void](Open-MspkiGuiResultsFile -Path $large); [void](Wait-MspkiGuiIdle -Rounds 4); [void](Wait-MspkiGuiMapIdle); [void](Wait-MspkiGuiIdle -Rounds 2)
                $sw.Restart(); $ui.Tabs.SelectedItem = $ui.TabMap; [void](Wait-MspkiGuiIdle -Rounds 1); $ms = $sw.Elapsed.TotalMilliseconds
                [void](Wait-MspkiGuiMapIdle); [void](Wait-MspkiGuiIdle -Rounds 2)
                $ms
            }
            # The tree, hidden while the map is on show: no parts are made for a new results file; shown, its first item is selected; after
            # a look at the map it still has its selection and its open branches.
            $r.TreeHiddenParts = [System.Windows.Media.VisualTreeHelper]::GetChildrenCount($ui.MapTree)
            $ui.RbMapTree.IsChecked = $true; & $settle
            $r.TreeFirst = [object]::ReferenceEquals($ui.MapTree.SelectedItem, $ui.MapTree.Items[0]) -and $ui.MapTree.ItemContainerGenerator.ContainerFromIndex(0).IsSelected
            $root = $ui.MapTree.ItemContainerGenerator.ContainerFromIndex(0)
            $root.IsExpanded = $true; & $settle
            $branch = $root.ItemContainerGenerator.ContainerFromIndex(0); $branch.IsExpanded = -not $branch.IsExpanded; $branch.IsSelected = $true; & $settle
            $open = $branch.IsExpanded; $chosen = $ui.MapTree.SelectedItem
            $ui.RbMapCanvas.IsChecked = $true; & $settle; $ui.RbMapTree.IsChecked = $true; & $settle
            $again = $ui.MapTree.ItemContainerGenerator.ContainerFromIndex(0).ItemContainerGenerator.ContainerFromIndex(0)
            $r.TreeKept = ([object]::ReferenceEquals($ui.MapTree.SelectedItem, $chosen) -and $again.IsSelected -and $again.IsExpanded -eq $open)
            # ... and a new results file while the map is on show starts the tree afresh.
            $ui.RbMapCanvas.IsChecked = $true; & $settle; [void](Open-MspkiGuiResultsFile -Path $large); & $settle
            $r.TreeCleared = ($null -eq $ui.MapTree.SelectedItem)
            $ui.Tabs.SelectedItem = $ui.TabMap; & $settle
            $ui.RbMapTree.IsChecked = $true; & $settle
            $r.TreeFresh = [object]::ReferenceEquals($ui.MapTree.SelectedItem, $ui.MapTree.Items[0]) -and $ui.MapTree.ItemContainerGenerator.ContainerFromIndex(0).IsSelected
            $ui.RbMapCanvas.IsChecked = $true; & $settle
            # What the accessibility service is told of the map: words only. An icon is a private-use character that no screen reader can
            # say; it is drawn without an accessible object of its own (its meaning is in the words beside it and in the status words).
            $icons = 0; $words = 0; $silent = 0; $drawn = 0; $unread = New-Object System.Collections.ArrayList
            $q = New-Object System.Collections.Queue; $q.Enqueue($g.MapPageCanvas)
            while ($q.Count -gt 0) {
                $v = $q.Dequeue()
                if ($v -is [System.Windows.Controls.TextBlock] -and $v.Text) { if ([int][char]$v.Text[0] -ge 0xE000 -and [int][char]$v.Text[0] -le 0xF8FF) { $icons++ } else { $words++ } }
                elseif ($v -is [System.Windows.Controls.TextBlock]) { if ([System.Windows.Automation.Peers.UIElementAutomationPeer]::CreatePeerForElement($v).GetName() -match '\w, \S') { $words++ } else { $silent++ } }
                elseif ($v -is [System.Windows.Documents.Glyphs]) { $drawn++; if ($v.ActualWidth -le 0 -or $null -eq $v.Fill) { [void]$unread.Add($v.UnicodeString) } }
                $n = [System.Windows.Media.VisualTreeHelper]::GetChildrenCount($v)
                for ($i = 0; $i -lt $n; $i++) { $q.Enqueue([System.Windows.Media.VisualTreeHelper]::GetChild($v, $i)) }
            }
            $r.MapIconTexts = $icons; $r.MapWords = $words; $r.MapSilent = $silent; $r.MapIcons = $drawn; $r.MapIconsBlank = $unread.Count
            $r.MapNodes = $g.MapPageDrawn.Nodes.Count

            # ----- Icons that are drawn only (theme styles Icon and ToneIcon): the icon font of this Windows has every icon of the window;
            # an icon without a character takes no room (Glyphs refuses it); the colour is the one the words beside it inherit.
            $r.IconFile = [string]$win.TryFindResource('F.IconFile')
            $face = @(Get-MspkiGuiIconFace -Window $win)[0]
            $codes = New-Object 'System.Collections.Generic.HashSet[int]'
            foreach ($f in @(Get-ChildItem -LiteralPath $folder -File)) {
                foreach ($m in [regex]::Matches([System.IO.File]::ReadAllText($f.FullName), '(?i)(?:&#x|0x)(E[0-9A-F]{3}|F[0-8][0-9A-F]{2})\b')) { [void]$codes.Add([Convert]::ToInt32($m.Groups[1].Value, 16)) }
            }
            $r.IconCodes = $codes.Count
            $r.IconsMissing = @($codes | Where-Object { -not $face.CharacterToGlyphMap.ContainsKey($_) } | ForEach-Object { 'U+{0:X4}' -f $_ }) -join ' '
            $pw = New-Object System.Windows.Window
            $pw.WindowStartupLocation = 'Manual'; $pw.Left = -32000; $pw.Width = 400; $pw.Height = 200; $pw.ShowInTaskbar = $false; $pw.ShowActivated = $false
            $pw.Resources = $win.Resources
            try {
                $sp = New-Object System.Windows.Controls.StackPanel; $pw.Content = $sp
                foreach ($c in @('', [string][char]0xE73E)) {
                    $pill = New-Object System.Windows.Controls.ContentPresenter
                    $pill.ContentTemplate = $win.FindResource('PillTemplate')
                    $pill.Content = [pscustomobject]@{ Text = 'Words'; Tone = 'Good'; Glyph = $c }
                    [void]$sp.Children.Add($pill)
                }
                $pw.Show(); [void](Wait-MspkiGuiIdle -Rounds 2)
                $drawnOnly = @(foreach ($p in $sp.Children) { Find-MspkiGuiSnapshotVisual -Root $p -Test { param($v) $v -is [System.Windows.Documents.Glyphs] } })
                $r.EmptyIcon = [string]$drawnOnly[0].Visibility; $r.PillIcon = [string]$drawnOnly[1].Visibility
                $r.PillFill = [string]$drawnOnly[1].Fill; $r.PillWanted = [string]$win.FindResource('B.GoodFore')
            }
            finally { $pw.Close() }
            $win.Close()
            [pscustomobject]$r
        }.ToString())
    foreach ($a in @((Join-Path $script:RepoRoot 'src\Gui'), $script:ModulePath, (Join-Path $script:RepoRoot 'demo\world\alcyone-expired-crl-results.json'), $large, $outRoot, (Join-Path $PSScriptRoot 'TestTiming.ps1'))) { [void]$ps.AddArgument($a) }
    try {
        $out = @((Invoke-TestStaWindow -PowerShell $ps))
        if ($ps.Streams.Error.Count -gt 0) { throw ($ps.Streams.Error | ForEach-Object { $_.ToString() }) -join '; ' }
    }
    finally { [void](Close-TestStaRunspace -PowerShell $ps); $ps.Dispose(); $rs.Dispose() }
    $script:R = @($out | Where-Object { $_ -isnot [string] })[-1]
}

Describe 'REL-2D: the Timeline and the Discovery map in a window that has been used (D97)' {
    It 'the Timeline is shown within 120 ms (median of five after a warm-up, after a list was opened once)' -Tag 'Perf' {
        Write-Host ('    used window (accessibility connected: {0}): Timeline {1:0} ms, map {2:0} ms (medians of five)' -f $script:R.Connected, $script:R.TimelineMs, $script:R.MapMs)
        $script:R.TimelineMs | Should -BeLessOrEqual (Get-TestPerfBudget 120)
    }
    It 'the Discovery map of a large estate is shown within 120 ms (median of five after a warm-up, after a list was opened once)' -Tag 'Perf' {
        $script:R.MapMs | Should -BeLessOrEqual (Get-TestPerfBudget 120)
    }
    It 'showing the Timeline does not draw its axis again, and the axis lines up with the rows beside the scroll bar' {
        $script:R.AxisParts | Should -BeGreaterThan 3
        $script:R.AxisKept | Should -Be $script:R.AxisParts
        $script:R.AxisRight | Should -Be (16 + $script:R.AxisBar)
    }
    It 'every Timeline row has its icon, and a part a row does not show is not made' {
        $script:R.RowsSeen | Should -BeGreaterThan 4
        $script:R.RowsBlank | Should -Be ''
        $script:R.PartsHidden | Should -BeGreaterThan 5
        $script:R.PartsMade | Should -Be 0
    }
    It 'the hidden tree of the map has no parts; shown, its first item is selected; its selection and open branches outlast a look at the map' {
        $script:R.TreeHiddenParts | Should -Be 0
        $script:R.TreeFirst | Should -BeTrue
        $script:R.TreeKept | Should -BeTrue
        $script:R.TreeCleared | Should -BeTrue
        $script:R.TreeFresh | Should -BeTrue
    }
    It 'a selectable value of a details pane has no scroll viewer and no scroll bar of its own' {
        $script:R.ValueBoxes | Should -BeGreaterThan 5
        $script:R.ValueScrollParts | Should -Be 0
    }
    It 'the map''s icons are drawn without an accessible object, and a node''s two lines are one text that says both' {
        $script:R.MapNodes | Should -BeGreaterThan 50
        $script:R.MapWords | Should -BeGreaterOrEqual $script:R.MapNodes
        $script:R.MapSilent | Should -Be 0
        $script:R.MapWords | Should -BeLessThan (1.5 * $script:R.MapNodes)
        $script:R.MapIconTexts | Should -Be 0
        $script:R.MapIcons | Should -BeGreaterThan 50
        $script:R.MapIconsBlank | Should -Be 0
    }
    It 'an icon that is drawn only: the icon font has every icon of the window, an empty one takes no room, its colour is the one of its words' {
        $script:R.IconFile | Should -Match '(?i)\.ttf$'
        $script:R.IconCodes | Should -BeGreaterThan 60
        $script:R.IconsMissing | Should -Be ''
        $script:R.EmptyIcon | Should -Be 'Collapsed'
        $script:R.PillIcon | Should -Be 'Visible'
        $script:R.PillFill | Should -Be $script:R.PillWanted
    }
}
