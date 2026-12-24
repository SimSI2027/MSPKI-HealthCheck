# GUI-9 item 1 (CHECK-3B C3B-05, rubric line A4): the selected row in Windows' contrast themes.
# CHECK-3B measured the row's text colour against the highlight colour with the colours of the four contrast themes Windows 11 ships:
# 1.91:1, 1.78:1, 1.46:1 and 1.44:1, where 4.5:1 is needed. Measured here the same way, but on the real window (off-screen), not
# from the palette alone: for each of the four themes (and this computer's own system colours) every list, table and tree that selects
# rows gets a selected row, and every text inside that row is measured against what is drawn behind it. Unfocused and focused.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    . (Join-Path $PSScriptRoot 'Gui9.Shared.ps1')
    $script:GuiFolder = Join-Path $script:RepoRoot 'src\Gui'
    . (Join-Path $script:GuiFolder 'GuiTheme.ps1')
    $runFile = New-Gui9EstateFile -Folder (Join-Path $TestDrive 'out\estate')

    $body = {
        $themes = [ordered]@{}
        foreach ($k in $script:MspkiGuiContrastThemes.Keys) { $themes[$k] = $script:MspkiGuiContrastThemes[$k] }
        $themes['System'] = $null      # Windows' own SystemColors, as this computer has them now
        $low = New-Object System.Collections.ArrayList
        $seen = New-Object 'System.Collections.Generic.HashSet[string]'
        $measured = @{}                 # theme -> number of texts measured in selected rows
        $minRatio = @{}                 # theme -> lowest ratio of body text seen
        $controls = New-Object 'System.Collections.Generic.HashSet[string]'
        $rowFacts = New-Object System.Collections.ArrayList
        $isRow = { param($el) ($el -is [System.Windows.Controls.ListBoxItem]) -or ($el -is [System.Windows.Controls.DataGridRow]) -or ($el -is [System.Windows.Controls.TreeViewItem]) }

        # Every text inside a selected row under $root. $ctx: the selected row the walk is inside (or $null).
        $audit = {
            param([string]$theme, [string]$where, $root, $ctx)
            $walk = New-Object System.Collections.Stack
            $walk.Push(@($root, $ctx))
            while ($walk.Count -gt 0) {
                $pair = $walk.Pop(); $el = $pair[0]; $in = $pair[1]
                if ($el -is [System.Windows.UIElement] -and (-not $el.IsVisible -or $el.Opacity -le 0.01)) { continue }
                if (& $isRow $el) { $in = $(if ($el.IsSelected) { $el } else { $null }) }
                if ($null -ne $in -and $el -is [System.Windows.Controls.TextBlock] -and $el.ActualWidth -gt 0 -and $el.ActualHeight -gt 0 -and $el.IsEnabled) {
                    $glyph = ([string]$el.FontFamily -match 'Segoe (Fluent Icons|MDL2 Assets)')
                    $parts = New-Object System.Collections.ArrayList
                    $runs = @($el.Inlines | Where-Object { $_ -is [System.Windows.Documents.Run] })
                    if ($runs.Count -gt 0 -and $el.Inlines.Count -gt 1) { foreach ($run in $runs) { [void]$parts.Add(@([string]$run.Text, $run.Foreground)) } }
                    else { [void]$parts.Add(@([string]$el.Text, $el.Foreground)) }
                    foreach ($part in $parts) {
                        $text = [string]$part[0]
                        if (-not $text.Trim()) { continue }
                        $m = & $ratioOf $el $part[1]
                        if ($null -eq $m) { continue }
                        $measured[$theme] = [int]$measured[$theme] + 1
                        $large = ($el.FontSize -ge 24) -or ($el.FontSize -ge 18.5 -and $el.FontWeight.ToOpenTypeWeight() -ge 600)
                        $floor = $(if ($glyph -or $large) { 3.0 } else { 4.5 })
                        if (-not $glyph -and (-not $minRatio.ContainsKey($theme) -or $m.Ratio -lt $minRatio[$theme])) { $minRatio[$theme] = $m.Ratio }
                        if ($m.Ratio -lt $floor) {
                            $show = $text.Trim(); if ($show.Length -gt 30) { $show = $show.Substring(0, 30) }
                            if ($glyph) { $show = 'icon U+{0:X4}' -f [int][char]$show[0] }
                            $k = '{0}|{1}|{2}|{3}|{4}' -f $theme, $where, $show, $m.Fore, $m.Back
                            if ($seen.Add($k)) { [void]$low.Add(('{0}, {1}: "{2}" {3} on {4} = {5:0.00} (needs {6:0.0}) in {7}' -f $theme, $where, $show, $m.Fore, $m.Back, $m.Ratio, $floor, (& $whereIs $el))) }
                        }
                    }
                }
                # REL-2D: an icon that is drawn only (theme styles Icon and ToneIcon) is measured as an icon text is.
                if ($null -ne $in -and $el -is [System.Windows.Documents.Glyphs] -and $el.ActualWidth -gt 0 -and $el.IsEnabled) {
                    $m = & $ratioOf $el $el.Fill
                    if ($null -ne $m) {
                        $measured[$theme] = [int]$measured[$theme] + 1
                        $show = 'icon U+{0:X4}' -f [int][char]$el.UnicodeString[0]
                        if ($m.Ratio -lt 3.0 -and $seen.Add(('{0}|{1}|{2}|{3}|{4}' -f $theme, $where, $show, $m.Fore, $m.Back))) { [void]$low.Add(('{0}, {1}: "{2}" {3} on {4} = {5:0.00} (needs 3.0) in {6}' -f $theme, $where, $show, $m.Fore, $m.Back, $m.Ratio, (& $whereIs $el))) }
                    }
                }
                if ($el -is [System.Windows.Media.Visual]) {
                    $c = [System.Windows.Media.VisualTreeHelper]::GetChildrenCount($el)
                    for ($i = 0; $i -lt $c; $i++) { $walk.Push(@([System.Windows.Media.VisualTreeHelper]::GetChild($el, $i), $in)) }
                }
            }
        }
        # Every visible list, table and tree under the window's content that selects rows; one without a selected row gets its first.
        $selectRows = {
            $found = New-Object System.Collections.ArrayList
            $walk = New-Object System.Collections.Stack
            $walk.Push($win.Content)
            while ($walk.Count -gt 0) {
                $el = $walk.Pop()
                if ($el -is [System.Windows.UIElement] -and -not $el.IsVisible) { continue }
                if (($el -is [System.Windows.Controls.ListBox] -or $el -is [System.Windows.Controls.DataGrid]) -and $el.Items.Count -gt 0) {
                    if ($el.SelectedIndex -lt 0) { $el.SelectedIndex = 0 }
                    [void]$found.Add($el)
                }
                elseif ($el -is [System.Windows.Controls.TreeView] -and $el.Items.Count -gt 0) {
                    if ($null -eq $el.SelectedItem) { $c = $el.ItemContainerGenerator.ContainerFromIndex(0); if ($null -ne $c) { $c.IsSelected = $true } }
                    [void]$found.Add($el)
                }
                if ($el -is [System.Windows.Media.Visual]) {
                    $c = [System.Windows.Media.VisualTreeHelper]::GetChildrenCount($el)
                    for ($i = 0; $i -lt $c; $i++) { $walk.Push([System.Windows.Media.VisualTreeHelper]::GetChild($el, $i)) }
                }
            }
            return $found.ToArray()
        }
        $rowOf = {
            param($ctl)
            if ($ctl -is [System.Windows.Controls.TreeView]) {
                $q = New-Object System.Collections.Queue; $q.Enqueue($ctl)
                while ($q.Count -gt 0) {
                    $v = $q.Dequeue()
                    if ($v -is [System.Windows.Controls.TreeViewItem] -and $v.IsSelected) { return $v }
                    $c = [System.Windows.Media.VisualTreeHelper]::GetChildrenCount($v)
                    for ($i = 0; $i -lt $c; $i++) { $q.Enqueue([System.Windows.Media.VisualTreeHelper]::GetChild($v, $i)) }
                }
                return $null
            }
            return $ctl.ItemContainerGenerator.ContainerFromIndex($ctl.SelectedIndex)
        }
        # One place under one theme: the lists there (found once, kept for the next theme) and the texts of their selected rows.
        $found = @{}
        $place = {
            param([string]$theme, [string]$where, [bool]$focus)
            & $mark ($theme + ' ' + $where + ': shown')
            if (-not $found.ContainsKey($where)) {
                $found[$where] = @(& $selectRows)
                & $mark ($theme + ' ' + $where + ': lists found')
                & $settle
                foreach ($c in $found[$where]) { if ([string]$c.Name) { [void]$controls.Add([string]$c.Name) } }
                & $mark ($theme + ' ' + $where + ': rows selected')
            }
            foreach ($c in $found[$where]) { & $audit $theme $where $c $null; & $mark ($theme + ' ' + $where + ': measured ' + [string]$c.Name) }
            # The table of findings: the row itself is the highlight colour and its first text the highlight's text colour.
            if ($where -eq 'TabFindings' -and $null -ne $themes[$theme]) {
                $row = $ui.FindingsGrid.ItemContainerGenerator.ContainerFromIndex($ui.FindingsGrid.SelectedIndex)
                $bd = $row.Template.FindName('DGR_Border', $row)
                $cell = $null; $q = New-Object System.Collections.Queue; $q.Enqueue($row)
                while ($q.Count -gt 0 -and $null -eq $cell) {
                    $v = $q.Dequeue()
                    if ($v -is [System.Windows.Controls.TextBlock] -and ([string]$v.Text).Trim() -and ([string]$v.FontFamily -notmatch 'Segoe (Fluent Icons|MDL2 Assets)')) { $cell = $v; break }
                    $n = [System.Windows.Media.VisualTreeHelper]::GetChildrenCount($v)
                    for ($i = 0; $i -lt $n; $i++) { $q.Enqueue([System.Windows.Media.VisualTreeHelper]::GetChild($v, $i)) }
                }
                [void]$rowFacts.Add([pscustomobject]@{ Theme = $theme; Back = (& $hex $bd.Background.Color); Fore = $(if ($null -ne $cell) { & $hex $cell.Foreground.Color } else { '' }); Highlight = [string]$themes[$theme].Highlight; HighlightText = [string]$themes[$theme].HighlightText })
            }
            # Focused: the keyboard focus on each selected row in turn.
            if ($focus) {
                foreach ($c in $found[$where]) {
                    $row = & $rowOf $c
                    if ($null -eq $row) { continue }
                    [void]$row.Focus(); Wait-MspkiGuiIdle -Rounds 2
                    & $audit $theme ($where + ' (focused ' + [string]$c.Name + ')') $c $null
                }
            }
        }
        # The run log is empty when results are opened from a file: two lines, so its list has a row to select.
        Add-MspkiGuiLogRow -Row (New-MspkiGuiLogRow -Text 'INFO A line of the run log' -Level 'Info')
        Add-MspkiGuiLogRow -Row (New-MspkiGuiLogRow -Text 'WARNING A warning of the run log' -Level 'Warning')
        Update-MspkiGuiLogView
        $timing = New-Object System.Collections.ArrayList
        $first = @($themes.Keys)[0]
        foreach ($t in $themes.Keys) {
            $sw = [System.Diagnostics.Stopwatch]::StartNew()
            # The palette is swapped once per theme, the way the window swaps it; the pages are then visited in that theme.
            & $mark ($t + ': palette swap starts')
            Set-MspkiGuiPalette -Window $win -Theme HighContrast -Colors $themes[$t]; & $settle
            & $mark ($t + ': palette swapped')
            $focus = ($t -eq $first)
            foreach ($i in 0..10) {
                Select-MspkiGuiTab -Index $i; & $settle
                & $place $t ([string]$ui.Tabs.SelectedItem.Name) $focus
            }
            # MIG-GUI: the planner, with a plan on show: the five steps of its page and the Migration view of the map.
            foreach ($pl in Get-MspkiGuiSnapshotMigrationPlace) { if (Show-MspkiGuiSnapshotMigrationPlace -Place $pl) { & $settle; & $place $t $pl $focus } }
            [void](Show-MspkiGuiSnapshotMigrationPlace -Place 'Reset')
            # The map's text alternative: a tree, whose rows hold their children.
            Select-MspkiGuiTab -Index 2; & $settle
            Set-MspkiGuiMapViewMode -Mode Tree; & $settle
            & $place $t 'TabMap-Tree' $focus
            Set-MspkiGuiMapViewMode -Mode Map; & $settle
            Select-MspkiGuiTab -Index 9; & $settle
            foreach ($mode in 'Hierarchy', 'Templates', 'Addresses', 'Issued', 'Watch', 'Local') { Set-MspkiGuiPkiView -Mode $mode; & $settle; & $place $t ('TabPki-' + $mode) $focus }
            Set-MspkiGuiPkiView -Mode Hierarchy; & $settle
            # A filter's open list: its selected entry.
            Select-MspkiGuiTab -Index 1; & $settle
            $ui.FltSeverity.IsDropDownOpen = $true; & $settle
            $entry = $ui.FltSeverity.ItemContainerGenerator.ContainerFromIndex([math]::Max(0, $ui.FltSeverity.SelectedIndex))
            if ($null -ne $entry) { [void]$controls.Add('FltSeverity'); & $audit $t 'FltSeverity open' $entry $(if ($entry.IsSelected) { $entry } else { $null }) }
            $ui.FltSeverity.IsDropDownOpen = $false; & $settle
            # The command palette's list.
            Select-MspkiGuiTab -Index 0; & $settle
            Open-MspkiGuiPalette; & $settle
            $found.Remove('palette')
            & $place $t 'palette' $focus
            Close-MspkiGuiPalette -NoReturn; & $settle
            [void]$timing.Add(('{0}={1:0}s' -f $t, $sw.Elapsed.TotalSeconds))
        }

        # Back in the light theme nothing of the contrast colours stays on a selected row.
        Set-MspkiGuiTheme -Mode Light -Force; & $settle
        Select-MspkiGuiTab -Index 1; & $settle
        $row = $ui.FindingsGrid.ItemContainerGenerator.ContainerFromIndex($ui.FindingsGrid.SelectedIndex)
        $bd = $row.Template.FindName('DGR_Border', $row)
        $lightBack = (& $hex $bd.Background.Color)
        $lightSelect = (& $hex $win.FindResource('B.Select').Color)

        $win.Close(); Stop-MspkiGuiWatchCheck
        [pscustomobject]@{
            Low = $low.ToArray(); Controls = (@($controls) | Sort-Object) -join ' '; RowFacts = $rowFacts.ToArray()
            Measured = (@($themes.Keys) | ForEach-Object { '{0}={1}' -f $_, [int]$measured[$_] }) -join ' '
            MeasuredMin = [int]((@($themes.Keys) | ForEach-Object { [int]$measured[$_] } | Measure-Object -Minimum).Minimum)
            MinRatio = (@($themes.Keys) | ForEach-Object { '{0}={1:0.00}' -f $_, [double]$minRatio[$_] }) -join ' '
            LightBack = $lightBack; LightSelect = $lightSelect; Timing = ($timing.ToArray() -join ' ')
            # Whether Windows is in a contrast theme now, and the pair its SystemColors give a selected item.
            SystemContrast = [bool][System.Windows.SystemParameters]::HighContrast
            SystemPair = ('{0} on {1}' -f (& $hex ([System.Windows.SystemColors]::HighlightTextColor)), (& $hex ([System.Windows.SystemColors]::HighlightColor)))
        }
    }.ToString()

    $script:R = Invoke-Gui9Sta -Arguments @($script:GuiFolder, $script:ModulePath, $runFile, (Join-Path $TestDrive 'out')) -Script ($script:Gui9Open + "`n" + $script:Gui9Measure + "`n" + $body) | Select-Object -Last 1
    Save-Gui9Dump -Name 'Gui9.Selection' -Value $script:R
}

Describe 'GUI-9 item 1 (C3B-05): the selected row in Windows contrast themes' {
    It 'the four themes'' own colours give about 7:1 or more for the highlight''s text colour, and under 2:1 for the normal text colour' {
        # The numbers CHECK-3B reported (1.44 to 1.91, and 7.0 to 8.0): the colour table is the one it measured with.
        foreach ($k in $script:MspkiGuiContrastThemes.Keys) {
            $c = $script:MspkiGuiContrastThemes[$k]
            (Get-MspkiGuiContrastRatio -Foreground $c.WindowText -Background $c.Highlight) | Should -BeLessThan 2.0 -Because $k
            (Get-MspkiGuiContrastRatio -Foreground $c.HighlightText -Background $c.Highlight) | Should -BeGreaterThan 6.9 -Because $k
        }
    }
    It 'looked at every list, table and tree that selects rows' {
        # (The Watch-list and "This computer" have no rows in this estate; their lists use the same row style as the Learn list.)
        foreach ($name in 'NavList', 'FindingsGrid', 'MapTree', 'TlList', 'ObjList', 'HistList', 'LogList', 'LearnList', 'PkiHierList', 'PkiGrid', 'PkiAddrGrid', 'PkiIssuedGrid', 'QrGrid', 'PaletteList', 'FltSeverity') {
            (' ' + $script:R.Controls + ' ') | Should -Match (' ' + $name + ' ') -Because $script:R.Controls
        }
        $script:R.MeasuredMin | Should -BeGreaterThan 100 -Because ($script:R.Measured + ' / ' + $script:R.Timing)
    }
    It 'every text in a selected row has 4.5:1 or more (icons and large text 3:1), in each theme, unfocused and focused' {
        $low = @($script:R.Low)
        # "System" is this desktop's own SystemColors. When Windows is not in a contrast theme they are no contrast theme (the default
        # highlight blue under white is 4.499:1 on one desktop and 4.53:1 on the next), so their ratio is Windows' matter; what the
        # window owes is the pair Windows itself gives a selected item, the highlight's text colour on the highlight. Anything else
        # in a "System" row still fails here.
        if (-not $script:R.SystemContrast) { $low = @($low | Where-Object { -not ($_ -like 'System,*' -and $_ -like ('*" ' + $script:R.SystemPair + ' = *')) }) }
        ($low -join "`n") | Should -Be '' -Because ('lowest ratio per theme: ' + $script:R.MinRatio)
    }
    It 'the selected row uses the system highlight colour and its text the highlight''s text colour' {
        @($script:R.RowFacts).Count | Should -Be 4
        foreach ($f in @($script:R.RowFacts)) {
            $f.Back | Should -Be $f.Highlight -Because $f.Theme
            $f.Fore | Should -Be $f.HighlightText -Because $f.Theme
        }
    }
    It 'the light theme keeps its own selection colour' {
        $script:R.LightBack | Should -Be $script:R.LightSelect
    }
}
