# GUI-8 Priority 1, the window side: the real window, off-screen, with the example.test fixture as an estate. V2-03 (the Administrator
# badge in high contrast), G7-6 (a minimum height of 600 or less; in a short window nothing is cut and lists scroll) and V2-09 (the
# map at 125 %, at 150 % and at the minimum size: no node cut by the top edge, the minimap over no object, the legend behind a button
# in a short window). Each test fails on the window before GUI-8. The pure side is tests\Gui8.Defects.Tests.ps1.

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
    . (Join-Path $script:RepoRoot 'tools\dev\demo-site\EstateSample.ps1')
    $estate = Join-Path $TestDrive 'out\estate'
    [void][System.IO.Directory]::CreateDirectory($estate)
    $doc = ConvertFrom-MspkiJson -Text ([System.IO.File]::ReadAllText((Join-Path $script:FixturePath 'demo-results-v2.json'), [System.Text.Encoding]::UTF8))
    $doc = Add-MspkiEstateSample -Document $doc -World Example -Folder $estate -IssuedRows 40
    $run = Join-Path $estate 'results.json'
    [System.IO.File]::WriteAllText($run, ($doc | ConvertTo-Json -Depth 40 -Compress), (New-Object System.Text.UTF8Encoding($false)))

    $script:R = Invoke-InStaRunspace -Arguments @($script:GuiFolder, $script:ModulePath, $run, (Join-Path $TestDrive 'out')) -Script {
        param($folder, $module, $results, $outRoot)
        Import-Module $module -Force
        . (Join-Path $folder 'GuiModel.ps1'); . (Join-Path $folder 'GuiView.ps1'); . (Join-Path $folder 'GuiEntity.ps1'); . (Join-Path $folder 'GuiApp.ps1'); . (Join-Path $folder 'GuiSnapshot.ps1')
        Import-MspkiGuiAssembly
        function Set-MspkiGuiClipboard { param([string]$Text) return $true }
        $win = Initialize-MspkiGuiApplication -ModulePath $module -XamlPath (Join-Path $folder 'MainWindow.xaml') -OutputPath $outRoot -OpenResults $results
        $g = $script:MspkiGui; $ui = $g.Ui
        $g.MapSync = $true
        $win.WindowStartupLocation = 'Manual'; $win.Left = -32000; $win.Top = 0; $win.Width = 1360; $win.Height = 860; $win.Show(); [void]$win.Activate()
        $settle = { Wait-MspkiGuiIdle -Rounds 3; Wait-MspkiGuiMapIdle -TimeoutMs 60000; Wait-MspkiGuiIdle -Rounds 3 }
        & $settle
        $root = $win.Content
        $r = [ordered]@{}
        $token = { param($el) $n = ''; if ($el -is [System.Windows.FrameworkElement]) { $n = [string]$el.Name }; if ($n) { $n } else { $el.GetType().Name } }

        # ------------------------------------------------------------------ V2-03: the Administrator badge in high contrast
        $sys = New-Object 'System.Collections.Generic.HashSet[string]'
        foreach ($pi in [System.Windows.SystemColors].GetProperties([System.Reflection.BindingFlags]'Public,Static')) { if ($pi.PropertyType -eq [System.Windows.Media.Color]) { [void]$sys.Add($pi.GetValue($null, $null).ToString()) } }
        $ui.HdrBadge.Content = [pscustomobject]@{ Text = 'Administrator'; Glyph = [string][char]0xE7EF; Tone = 'Admin' }
        $badge = {
            $win.UpdateLayout(); Wait-MspkiGuiIdle -Rounds 2
            $bd = Find-MspkiGuiSnapshotVisual -Root $ui.HdrBadge -Test { param($v) $v -is [System.Windows.Controls.Border] -and [string]$v.Name -eq 'Bd' }
            $o = [ordered]@{ Found = ($null -ne $bd); Back = ''; Line = ''; Word = ''; Glyph = ''; WordText = '' }
            if ($null -ne $bd) {
                if ($bd.Background -is [System.Windows.Media.SolidColorBrush]) { $o.Back = $bd.Background.Color.ToString() }
                if ($bd.BorderBrush -is [System.Windows.Media.SolidColorBrush]) { $o.Line = $bd.BorderBrush.Color.ToString() }
                $t = Find-MspkiGuiSnapshotVisual -Root $bd -Test { param($v) $v -is [System.Windows.Controls.TextBlock] -and [string]$v.Name -eq 'T' }
                $gl = Find-MspkiGuiSnapshotVisual -Root $bd -Test { param($v) $v -is [System.Windows.Controls.TextBlock] -and [string]$v.Name -eq 'G' }
                if ($null -ne $t) { $o.Word = $t.Foreground.Color.ToString(); $o.WordText = [string]$t.Text }
                if ($null -ne $gl) { $o.Glyph = $gl.Foreground.Color.ToString() }
            }
            [pscustomobject]$o
        }
        $ratio = { param([string]$a, [string]$b) if (-not $a -or -not $b) { return 0.0 }; [double](Get-MspkiGuiContrastRatio -Foreground ('#' + $a.Substring(3)) -Background ('#' + $b.Substring(3))) }
        $light = & $badge
        $r.BadgeLight = $light
        Set-MspkiGuiPalette -Window $win -Theme HighContrast
        & $settle
        $hc = & $badge
        $r.BadgeHc = $hc
        $r.BadgeHcSystem = [bool]($hc.Back -and $sys.Contains($hc.Back) -and $sys.Contains($hc.Line) -and $sys.Contains($hc.Word) -and $sys.Contains($hc.Glyph))
        $r.BadgeHcWord = (& $ratio $hc.Word $hc.Back); $r.BadgeHcGlyph = (& $ratio $hc.Glyph $hc.Back)
        $r.BadgeLightWord = (& $ratio $light.Word $light.Back)
        $win.Resources.MergedDictionaries[0] = (Import-MspkiGuiPalette -Theme Light)
        & $settle

        # ------------------------------------------------------------------ G7-6: the minimum height, and a short window
        $r.MinHeight = [double]$win.MinHeight; $r.MinWidth = [double]$win.MinWidth
        $min = Get-MspkiGuiSnapshotMinimumSize -Window $win
        $r.MinClient = ('{0:0}x{1:0}' -f $min.Width, $min.Height)
        # Nothing is cut: every command and field on show is inside the window (or inside a list that scrolls), and nothing outside a
        # scrolling list is clipped by its place in height.
        $cut = New-Object System.Collections.ArrayList
        $audit = {
            param([string]$where)
            $win.UpdateLayout(); Wait-MspkiGuiIdle -Rounds 2
            $walk = New-Object System.Collections.Stack; $walk.Push($root)
            while ($walk.Count -gt 0) {
                $el = $walk.Pop()
                if ($el -is [System.Windows.UIElement] -and -not $el.IsVisible) { continue }
                if ($el -is [System.Windows.Controls.ScrollViewer] -and ($el.ScrollableHeight -gt 0.5 -or $el.ScrollableWidth -gt 0.5)) { continue }
                if ([object]::ReferenceEquals($el, $ui.MapViewport)) { continue }
                if ($el -is [System.Windows.FrameworkElement] -and $el.ActualWidth -gt 0 -and $el.ActualHeight -gt 0) {
                    if ($el -is [System.Windows.Controls.Primitives.ButtonBase] -or $el -is [System.Windows.Controls.Primitives.TextBoxBase] -or $el -is [System.Windows.Controls.ComboBox]) {
                        $b = $el.TransformToAncestor($root).TransformBounds((New-Object System.Windows.Rect(0, 0, $el.ActualWidth, $el.ActualHeight)))
                        if ($b.Left -lt -0.5 -or $b.Top -lt -0.5 -or $b.Right -gt ($root.ActualWidth + 0.5) -or $b.Bottom -gt ($root.ActualHeight + 0.5)) { [void]$cut.Add(('{0}: {1} is outside the window ({2:0},{3:0} to {4:0},{5:0})' -f $where, (& $token $el), $b.Left, $b.Top, $b.Right, $b.Bottom)) }
                    }
                    $clip = [System.Windows.Controls.Primitives.LayoutInformation]::GetLayoutClip($el)
                    if ($null -ne $clip -and ($el.RenderSize.Height - $clip.Bounds.Height) -gt 1.5 -and -not ($el -is [System.Windows.Controls.Primitives.ScrollBar])) {
                        $words = ''; if ($el -is [System.Windows.Controls.TextBlock]) { $words = [string]$el.Text; if ($words.Length -gt 40) { $words = $words.Substring(0, 40) } }
                        [void]$cut.Add(('{0}: {1} {2} is cut in height ({3:0} of {4:0} px)' -f $where, (& $token $el), $words, $clip.Bounds.Height, $el.RenderSize.Height))
                    }
                }
                if ($el -is [System.Windows.Media.Visual] -or $el -is [System.Windows.Media.Media3D.Visual3D]) {
                    $c = [System.Windows.Media.VisualTreeHelper]::GetChildrenCount($el)
                    for ($i = 0; $i -lt $c; $i++) { $walk.Push([System.Windows.Media.VisualTreeHelper]::GetChild($el, $i)) }
                }
            }
        }
        $rowsOf = {
            param($grid)
            $grid.UpdateLayout(); $n = 0
            for ($i = 0; $i -lt $grid.Items.Count; $i++) {
                $row = $grid.ItemContainerGenerator.ContainerFromIndex($i)
                if ($null -eq $row -or -not $row.IsVisible) { continue }
                $top = $row.TransformToAncestor($grid).Transform((New-Object System.Windows.Point(0, 0))).Y
                if ($top -ge 0 -and ($top + $row.ActualHeight) -le ($grid.ActualHeight + 0.5)) { $n++ }
            }
            $n
        }
        $pages = {
            param([string]$tag)
            foreach ($i in 0..10) {
                Select-MspkiGuiTab -Index $i; & $settle
                & $audit ('{0} {1}' -f $tag, [string]$ui.Tabs.SelectedItem.Name)
            }
            # MIG-GUI: the planner, with a plan on show: the five steps of its page and the Migration view of the map.
            foreach ($pl in Get-MspkiGuiSnapshotMigrationPlace) { if (Show-MspkiGuiSnapshotMigrationPlace -Place $pl) { & $settle; & $audit ('{0} {1}' -f $tag, $pl) } }
            [void](Show-MspkiGuiSnapshotMigrationPlace -Place 'Reset')
            Select-MspkiGuiTab -Index 9; & $settle
            foreach ($mode in 'Hierarchy', 'Templates', 'Addresses', 'Issued', 'Watch', 'Local') { Set-MspkiGuiPkiView -Mode $mode; & $settle; & $audit ('{0} TabPki-{1}' -f $tag, $mode) }
            Set-MspkiGuiPkiView -Mode Hierarchy; & $settle
        }
        # The map as it opens at a size: the nodes the top edge cuts, and the objects under the minimap.
        $mapAt = {
            Select-MspkiGuiTab -Index 2; & $settle
            Set-MspkiGuiMapFit -Readable; & $settle
            $o = [ordered]@{ Scale = [double]$g.MapZoom; OffY = [double]$g.MapOffY; ViewH = [double]$ui.MapViewport.ActualHeight; ViewW = [double]$ui.MapViewport.ActualWidth; Nodes = 0; CutTop = 0; MiniMap = [bool]$ui.MiniMap.IsVisible; Under = 0; Corner = ''
                Legend = [bool]$ui.MapPageLegend.IsVisible; LegendButton = $false }
            if ($null -ne $ui.BtnMapLegend) { $o.LegendButton = [bool]$ui.BtnMapLegend.IsVisible }
            $drawn = $g.MapPageDrawn
            if ($null -ne $drawn) {
                $top = 0.0; if ($null -ne $drawn.Top) { $top = [double]$drawn.Top }
                $s = [double]$g.MapZoom
                $mm = $null
                if ($ui.MiniMap.IsVisible) { $mm = $ui.MiniMap.TransformToAncestor($ui.MapViewport).TransformBounds((New-Object System.Windows.Rect(0, 0, $ui.MiniMap.ActualWidth, $ui.MiniMap.ActualHeight))); $o.Corner = ('{0}{1}' -f [string]$ui.MiniMap.VerticalAlignment, [string]$ui.MiniMap.HorizontalAlignment) }
                foreach ($d in $drawn.Nodes) {
                    if ($null -eq $d -or $null -eq $d.Node) { continue }
                    $o.Nodes++
                    $cy = [double]$d.Node.Y + $top
                    $t = $g.MapOffY + ($cy - 24) * $s; $b = $g.MapOffY + ($cy + 24) * $s
                    # Cut by the top edge: what the node really draws (GUI-9: its circle, its badge when it has one, its label box),
                    # not a band of 24 px each way, which called a node "cut" whose drawing starts under the edge or ends above it.
                    $reach = Get-MspkiGuiMapNodeReach -Node $d.Node
                    $ct = $g.MapOffY + ($cy - [double]$reach.Above) * $s; $cb = $g.MapOffY + ($cy + [double]$reach.Below) * $s
                    if ($ct -lt -0.5 -and $cb -gt 0.5) { $o.CutTop++ }
                    if ($null -ne $mm) {
                        $l = $g.MapOffX + ([double]$d.Node.X - 24) * $s; $rt = $g.MapOffX + [double]$d.LabelEnd * $s
                        if ($l -lt $mm.Right -and $rt -gt $mm.Left -and $t -lt $mm.Bottom -and $b -gt $mm.Top) { $o.Under++ }
                    }
                }
            }
            [pscustomobject]$o
        }

        # The minimum size.
        Set-MspkiGuiSnapshotLayout -Window $win -Width $min.Width -Height $min.Height; & $settle
        $r.MinTag = [string]$root.Tag
        Select-MspkiGuiTab -Index 1; & $settle
        $r.MinFindingRows = (& $rowsOf $ui.FindingsGrid); $r.MinFindingTotal = [int]$ui.FindingsGrid.Items.Count
        $sub = Find-MspkiGuiSnapshotVisual -Root $ui.TabFindings.Content -Test { param($v) $v -is [System.Windows.Controls.TextBlock] -and $v.IsVisible -and [string]$v.Text -match '^Every result of this run|^Everything this run' }
        $r.MinSubtitleShown = ($null -ne $sub)
        $r.MinMarginTop = [double]$ui.TabFindings.Content.Margin.Top
        & $pages 'min'
        $r.MapMin = & $mapAt
        # The legend of the map is one press away in a short window, and the press shows it.
        if ($null -ne $ui.BtnMapLegend -and $ui.BtnMapLegend.IsVisible) {
            $ui.BtnMapLegend.IsChecked = $true
            $ui.BtnMapLegend.RaiseEvent((New-Object System.Windows.RoutedEventArgs([System.Windows.Controls.Primitives.ButtonBase]::ClickEvent))); & $settle
            $r.LegendAfterPress = [bool]$ui.MapPageLegend.IsVisible
            $r.LegendButtonName = [string][System.Windows.Automation.AutomationProperties]::GetName($ui.BtnMapLegend)
            & $audit 'min TabMap with its legend'
            $ui.BtnMapLegend.IsChecked = $false
            $ui.BtnMapLegend.RaiseEvent((New-Object System.Windows.RoutedEventArgs([System.Windows.Controls.Primitives.ButtonBase]::ClickEvent))); & $settle
            $r.LegendAfterSecondPress = [bool]$ui.MapPageLegend.IsVisible
        }

        # A maximised window on a 1920 x 1080 screen at 150 % with the taskbar: a work area of 1280 x 672, less the title bar.
        Set-MspkiGuiSnapshotLayout -Window $win -Width 1280 -Height 640; & $settle
        $r.W150Tag = [string]$root.Tag
        Select-MspkiGuiTab -Index 1; & $settle
        $r.W150FindingRows = (& $rowsOf $ui.FindingsGrid)
        # The page list (wide at 1280 px): its last page ends inside the pane.
        $navPane = $ui.NavList.Parent.Parent
        $lastItem = $ui.NavList.ItemContainerGenerator.ContainerFromIndex($ui.NavList.Items.Count - 1)
        $lastBottom = $lastItem.TransformToAncestor($navPane).Transform((New-Object System.Windows.Point(0, $lastItem.ActualHeight))).Y
        $envTop = $navPane.ActualHeight
        foreach ($env in @($ui.NavEnv, $ui.NavEnvCompact)) { if ($env.IsVisible) { $envTop = [math]::Min($envTop, $env.TransformToAncestor($navPane).Transform((New-Object System.Windows.Point(0, 0))).Y) } }
        $r.W150NavNeeds = [double]$lastBottom; $r.W150NavHas = [double]$envTop
        $r.W150NavWhole = ($lastBottom -le ($envTop + 0.5))
        $r.W150EnvLine = ([bool]$ui.NavEnvCompact.IsVisible -and -not [bool]$ui.NavEnv.IsVisible)
        & $pages 'w150'
        $r.MapW150 = & $mapAt

        # The frame sizes of 150 % and 125 % (the review set), and the old minimum height.
        Set-MspkiGuiSnapshotLayout -Window $win -Width 1280 -Height 720; & $settle
        $r.S150Tag = [string]$root.Tag
        Select-MspkiGuiTab -Index 1; & $settle
        $r.S150FindingRows = (& $rowsOf $ui.FindingsGrid)
        & $pages 's150'
        $r.MapS150 = & $mapAt
        Set-MspkiGuiSnapshotLayout -Window $win -Width 1536 -Height 864; & $settle
        $r.MapS125 = & $mapAt
        $r.S125Legend = [bool]$ui.MapPageLegend.IsVisible
        # The map zoomed in and moved in steps (as a user drags it): wherever it stops, the minimap covers no object.
        $pan = New-Object System.Collections.ArrayList
        $under = {
            param([string]$step)
            Wait-MspkiGuiIdle -Rounds 2
            $o = [ordered]@{ Step = $step; MiniMap = [bool]$ui.MiniMap.IsVisible; Corner = ''; Under = 0 }
            if ($ui.MiniMap.IsVisible) {
                $o.Corner = ('{0}{1}' -f [string]$ui.MiniMap.VerticalAlignment, [string]$ui.MiniMap.HorizontalAlignment)
                $mm = $ui.MiniMap.TransformToAncestor($ui.MapViewport).TransformBounds((New-Object System.Windows.Rect(0, 0, $ui.MiniMap.ActualWidth, $ui.MiniMap.ActualHeight)))
                $s = [double]$g.MapZoom; $top = 0.0; if ($null -ne $g.MapPageDrawn.Top) { $top = [double]$g.MapPageDrawn.Top }
                foreach ($d in $g.MapPageDrawn.Nodes) {
                    if ($null -eq $d -or $null -eq $d.Node) { continue }
                    $cy = [double]$d.Node.Y + $top
                    $t = $g.MapOffY + ($cy - 24) * $s; $b = $g.MapOffY + ($cy + 24) * $s
                    $l = $g.MapOffX + ([double]$d.Node.X - 24) * $s; $rt = $g.MapOffX + [double]$d.LabelEnd * $s
                    if ($l -lt $mm.Right -and $rt -gt $mm.Left -and $t -lt $mm.Bottom -and $b -gt $mm.Top) { $o.Under++ }
                }
            }
            [void]$pan.Add([pscustomobject]$o)
        }
        Set-MspkiGuiMapTransform -Scale 1.5 -X 16 -Y 8; & $under 'zoom'
        foreach ($i in 1..8) { Move-MspkiGuiMapPan -DX -90 -DY -45; & $under ('pan' + $i) }
        $r.Pan = @($pan)
        Set-MspkiGuiMapFit -Readable; & $settle
        $r.S125Tag = [string]$root.Tag
        $r.S125EnvFull = ([bool]$ui.NavEnv.IsVisible -and -not [bool]$ui.NavEnvCompact.IsVisible)
        Select-MspkiGuiTab -Index 1; & $settle
        $r.S125MarginTop = [double]$ui.TabFindings.Content.Margin.Top
        Clear-MspkiGuiSnapshotLayout -Window $win; & $settle
        $r.Cut = @($cut | Sort-Object -Unique)

        $win.Close(); Stop-MspkiGuiWatchCheck
        [pscustomobject]$r
    }
    $script:Msg = @($script:R | Where-Object { $_ -is [string] -and $_ -like 'MESSAGEBOX:*' })
    $script:W = @($script:R | Where-Object { $_ -isnot [string] })[-1]
}

Describe 'V2-03: the Administrator badge in the real window' {
    It 'opened without a Windows message box' {
        $script:Msg.Count | Should -Be 0
        $script:W | Should -Not -BeNullOrEmpty
    }
    It 'draws the badge in high contrast with system colours only, the word and the glyph readable on it' {
        $script:W.BadgeHc.Found | Should -BeTrue
        $script:W.BadgeHc.WordText | Should -Be 'Administrator'
        $script:W.BadgeHcSystem | Should -BeTrue -Because ('back {0}, line {1}, word {2}, glyph {3}' -f $script:W.BadgeHc.Back, $script:W.BadgeHc.Line, $script:W.BadgeHc.Word, $script:W.BadgeHc.Glyph)
        $script:W.BadgeHcWord | Should -BeGreaterOrEqual 4.5
        $script:W.BadgeHcGlyph | Should -BeGreaterOrEqual 4.5
    }
    It 'keeps the badge as it was in the light theme (the word at 4.5:1 or more on its own colour)' {
        $script:W.BadgeLight.Back | Should -Be '#FF3A2D57'
        $script:W.BadgeLightWord | Should -BeGreaterOrEqual 4.5
    }
}

Describe 'G7-6: the window fits a 1920 x 1080 screen at 150 % with the taskbar' {
    It 'has a minimum height of 600 or less' {
        $script:W.MinHeight | Should -BeLessOrEqual 600
        $script:W.MinWidth | Should -BeLessOrEqual 1280
    }
    It 'is in its short layout at the minimum size and at 150 %, and in its usual layout at 125 % (1536 x 864)' {
        $script:W.MinTag | Should -Be 'Short'
        $script:W.W150Tag | Should -Be 'Short'
        $script:W.S150Tag | Should -Be 'Short'
        $script:W.S125Tag | Should -Not -Be 'Short'
        $script:W.MinSubtitleShown | Should -BeFalse
        $script:W.MinMarginTop | Should -BeLessThan $script:W.S125MarginTop
    }
    It 'shows five findings or more at the minimum size, six or more in a maximised window at 150 % and eight or more at 1280 x 720; the rest scroll' {
        $script:W.MinFindingRows | Should -BeGreaterOrEqual 5
        $script:W.MinFindingTotal | Should -BeGreaterThan $script:W.MinFindingRows
        $script:W.W150FindingRows | Should -BeGreaterOrEqual 6
        $script:W.S150FindingRows | Should -BeGreaterOrEqual 8
    }
    It 'keeps every page of the page list whole in a maximised window at 150 %: the environment is one line there' {
        $script:W.W150NavWhole | Should -BeTrue -Because ('the list needs {0:0} px and has {1:0}' -f $script:W.W150NavNeeds, $script:W.W150NavHas)
        $script:W.W150EnvLine | Should -BeTrue
        $script:W.S125EnvFull | Should -BeTrue
    }
    It 'cuts nothing on any page at the minimum size, in a maximised window at 150 % or at 1280 x 720' {
        (@($script:W.Cut) -join "`n") | Should -BeNullOrEmpty
    }
}

Describe 'V2-09: the map at 125 %, at 150 % and at the minimum size' {
    It 'opens with no node cut by the top edge at <Name>' -ForEach @(@{ Name = 'MapS125' }, @{ Name = 'MapS150' }, @{ Name = 'MapW150' }, @{ Name = 'MapMin' }) {
        $m = $script:W.$Name
        $m.Nodes | Should -BeGreaterThan 10
        $m.Scale | Should -BeGreaterOrEqual 0.84
        $m.CutTop | Should -Be 0 -Because ('offset {0:0.0} at scale {1:0.00}, view {2:0} x {3:0}' -f $m.OffY, $m.Scale, $m.ViewW, $m.ViewH)
    }
    It 'never lays the minimap over an object at <Name>' -ForEach @(@{ Name = 'MapS125' }, @{ Name = 'MapS150' }, @{ Name = 'MapW150' }, @{ Name = 'MapMin' }) {
        $m = $script:W.$Name
        $m.Under | Should -Be 0 -Because ('minimap shown: {0}, corner {1}' -f $m.MiniMap, $m.Corner)
    }
    It 'moves the minimap out of the way when the map is moved under it, and never shows it over an object' {
        $script:W.Pan.Count | Should -BeGreaterThan 3
        @($script:W.Pan | Where-Object { $_.Under -gt 0 }).Count | Should -Be 0 -Because (($script:W.Pan | ForEach-Object { '{0}:{1}/{2}' -f $_.Step, $_.Corner, $_.Under }) -join ' ')
        @($script:W.Pan | Where-Object { $_.MiniMap }).Count | Should -BeGreaterThan 0
    }
    It 'keeps the legend on the page in a window of the usual height, and behind the "Legend" button in a short window' {
        $script:W.S125Legend | Should -BeTrue
        $script:W.MapS125.LegendButton | Should -BeFalse
        $script:W.MapS150.Legend | Should -BeFalse
        $script:W.MapS150.LegendButton | Should -BeTrue
        $script:W.MapMin.Legend | Should -BeFalse
        $script:W.MapMin.LegendButton | Should -BeTrue
        $script:W.LegendAfterPress | Should -BeTrue
        $script:W.LegendButtonName | Should -Be 'Hide the legend of the map'
        $script:W.LegendAfterSecondPress | Should -BeFalse
    }
}
