# FIX-4 of 2026-12-14 (CHECK-4 C4-01): every list, tree, table and drop-down of the window shows where the keyboard is, in the light and the
# dark theme and in every Windows contrast theme, with 3:1 or more. Measured on frames of the real window: each row is drawn twice, with the
# keyboard on it and with the keyboard elsewhere, everything else the same. What differs is what shows the keyboard, whatever draws it; its
# colour is measured against what was there before and against the pixel next to it. A key stroke is put through WPF's own message path
# first, so that WPF takes the keyboard for the last device used and draws its focus rings as it does for a person. Runs off-screen.
# It stands with the GUI-9 tests, after the matrix timings of Gui1.PkiWindow: it opens a drop-down, and from then on every window of the
# process is slower (ROADMAP F4B-1).
$ErrorActionPreference = 'Stop'

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    . (Join-Path $PSScriptRoot 'Gui9.Shared.ps1')
    $script:GuiFolder = Join-Path $script:RepoRoot 'src\Gui'
    $outRoot = Join-Path $TestDrive 'out'
    # Three runs of the same estate: the History page lists them.
    $runFile = New-Gui9EstateFile -Folder (Join-Path $outRoot 'run1') -Certificates
    [System.IO.File]::WriteAllLines((Join-Path $outRoot 'run1\run.log'), [string[]]@('2026-11-20T08:00:00Z [INFO] The run started.', '2026-11-20T08:00:05Z [WARNING] One address did not answer.'))
    foreach ($n in 2, 3) {
        $day = '2026-11-0{0}T08:00:00Z' -f $n
        [void](New-Gui9EstateFile -Folder (Join-Path $outRoot ('run' + $n)) -Certificates -Change ([scriptblock]::Create("param(`$doc) `$doc.RunInfo.StartedUtc = '$day'")))
    }
    $body = {
        try { $g.ThemeTimer.Stop() } catch { $null = $_ }
        $rows = New-Object System.Collections.ArrayList
        $missing = New-Object System.Collections.ArrayList
        # A key stroke no control acts on (F24), as the message Windows would send, through WPF's own message path: after it the keyboard is
        # the last input device, so WPF draws its focus rings.
        $key = {
            $m = New-Object System.Windows.Interop.MSG
            $m.hwnd = [System.Windows.PresentationSource]::FromVisual($win).Handle; $m.message = 0x100; $m.wParam = [IntPtr]0x87; $m.lParam = [IntPtr]1
            [void][System.Windows.Interop.ComponentDispatcher]::RaiseThreadMessage([ref]$m)
            if ($null -eq [System.Windows.Input.InputManager]::Current.MostRecentInputDevice) { [void]$missing.Add('the key stroke did not arrive') }
        }
        # The pixels of $el as the window (or the drop-down's own small window) draws them: a function that gives a colour by x, y.
        $frame = {
            param($el)
            $root = $el; while ($null -ne [System.Windows.Media.VisualTreeHelper]::GetParent($root)) { $root = [System.Windows.Media.VisualTreeHelper]::GetParent($root) }
            $box = $el.TransformToAncestor($root).TransformBounds([System.Windows.Rect]::new(0, 0, $el.ActualWidth, $el.ActualHeight))
            $w = [int][math]::Ceiling($root.RenderSize.Width); $h = [int][math]::Ceiling($root.RenderSize.Height)
            $bmp = New-Object System.Windows.Media.Imaging.RenderTargetBitmap($w, $h, 96, 96, [System.Windows.Media.PixelFormats]::Pbgra32)
            $bmp.Render($root)
            $px = New-Object 'byte[]' ($w * $h * 4); $bmp.CopyPixels($px, $w * 4, 0)
            [pscustomobject]@{ W = $w; H = $h; Px = $px; Box = $box; Bmp = $bmp }
        }
        $at = { param($f, [int]$x, [int]$y) $i = ($y * $f.W + $x) * 4; '#{0:X2}{1:X2}{2:X2}' -f $f.Px[$i + 2], $f.Px[$i + 1], $f.Px[$i] }
        $known = @{}
        $contrast = {
            param([string]$a, [string]$b)
            if ($a -eq $b) { return 1.0 }
            $k = $a + $b
            if (-not $known.ContainsKey($k)) { $known[$k] = [double](Get-MspkiGuiContrastRatio -Foreground $a -Background $b) }
            $known[$k]
        }
        # One edge of the box, from outside in: the best pixel that came with the keyboard (contrast against what was there and against
        # the next pixel further in). 0 = nothing changed at this edge.
        $edge = {
            param($on, $off, [int]$x, [int]$y, [int]$dx, [int]$dy)
            $best = 0.0; $col = ''
            for ($s = 0; $s -lt 7; $s++) {
                $px = $x + $s * $dx; $py = $y + $s * $dy
                if ($px -lt 0 -or $py -lt 0 -or $px -ge $on.W -or $py -ge $on.H) { continue }
                $new = & $at $on $px $py; $old = & $at $off $px $py
                if ($new -eq $old) { continue }
                # What lies next to it, further in: the line is 2 px wide and its inner edge may be one blended pixel (a rounded corner),
                # so the pixel that stands out most within the next four.
                $next = $new; $side = 1.0
                for ($n = 1; $n -le 4; $n++) { $qx = $px + $n * $dx; $qy = $py + $n * $dy; if ($qx -ge 0 -and $qy -ge 0 -and $qx -lt $on.W -and $qy -lt $on.H) { $c = & $at $on $qx $qy; $cr = & $contrast $new $c; if ($cr -gt $side) { $next = $c; $side = $cr } } }
                $r = [math]::Min((& $contrast $new $old), $side)
                if ($r -gt $best) { $best = $r; $col = '{0} on {1}' -f $new, $next }
            }
            [pscustomobject]@{ Ratio = $best; Colors = $col }
        }
        $findIn = {
            param($root, [scriptblock]$test)
            $q = New-Object System.Collections.Queue; $q.Enqueue($root)
            while ($q.Count -gt 0) { $v = $q.Dequeue(); if (& $test $v) { return $v }; for ($i = 0; $i -lt [System.Windows.Media.VisualTreeHelper]::GetChildrenCount($v); $i++) { $q.Enqueue([System.Windows.Media.VisualTreeHelper]::GetChild($v, $i)) } }
            return $null
        }
        $look = {
            param([string]$theme, [string]$place, $row, $part, $viewport)
            if ($null -eq $row) { [void]$missing.Add("$theme, ${place}: no row"); return }
            & $key
            [void][System.Windows.Input.Keyboard]::Focus($row); & $settle; $win.UpdateLayout()
            $has = [bool]$row.IsKeyboardFocused
            $sel = $(if ($row -is [System.Windows.Controls.DataGridCell]) { [bool][System.Windows.Controls.DataGridRow]::GetRowContainingElement($row).IsSelected } else { [bool]$row.IsSelected })
            if ($null -eq $part) { $part = $row }
            $on = & $frame $part
            # The keyboard goes elsewhere; the row stays as it is. (A drop-down closes without it: there the first row takes it.)
            if ($null -ne $viewport.Away) { [void][System.Windows.Input.Keyboard]::Focus($viewport.Away) } else { [void][System.Windows.Input.Keyboard]::Focus($ui.BtnOpenResults) }
            & $settle; $win.UpdateLayout()
            $off = & $frame $part
            $b = $on.Box; $o = [System.Windows.Rect]::new(0, 0, $on.W, $on.H)
            if ($null -ne $viewport.List) { $v = & $findIn $viewport.List { param($e) $e -is [System.Windows.Controls.ScrollContentPresenter] }; if ($null -eq $v) { $v = $viewport.List }; $o = $v.TransformToAncestor($win).TransformBounds([System.Windows.Rect]::new(0, 0, $v.ActualWidth, $v.ActualHeight)) }
            $l = [int][math]::Round($b.Left); $t = [int][math]::Round($b.Top); $r = [int][math]::Round($b.Right) - 1; $d = [int][math]::Round($b.Bottom) - 1
            # A side that is scrolled out of view cannot be read (a wide line of the tree or of the run log).
            $right = ($r -le $o.Right + 1); $left = ($l -ge $o.Left - 1)
            $mx = [int](($l + [math]::Min($r, $o.Right)) / 2); $my = [int](($t + $d) / 2)
            # (The left side is read near the top of the row: half-way down, the mark of a selected row lies over it.)
            $sides = @((& $edge $on $off $mx $t 0 1), (& $edge $on $off $mx $d 0 -1)) + $(if ($left) { @(& $edge $on $off $l ($t + 5) 1 0) }) + $(if ($right) { @(& $edge $on $off $r $my -1 0) })
            $worst = @($sides | Sort-Object Ratio)[0]
            [void]$rows.Add([pscustomobject]@{ Theme = $theme; Place = $place; Selected = $sel; Focused = $has; Same = ($on.Box -eq $off.Box); Sides = $sides.Count; Ratio = [math]::Round($worst.Ratio, 2); Colors = [string]$worst.Colors })
            # Developer aid: the frames behind the numbers.
            $to = [string]$env:MSPKI_GUI9_DUMP
            if ($to -and (Test-Path -LiteralPath $to)) {
                $cut = [System.Windows.Int32Rect]::new([math]::Max(0, $l - 4), [math]::Max(0, $t - 4), [math]::Min($on.W - [math]::Max(0, $l - 4), [math]::Min(700, $r - $l + 9)), [math]::Min($on.H - [math]::Max(0, $t - 4), $d - $t + 9))
                if ($cut.Width -gt 0 -and $cut.Height -gt 0) {
                    $enc = New-Object System.Windows.Media.Imaging.PngBitmapEncoder
                    $enc.Frames.Add([System.Windows.Media.Imaging.BitmapFrame]::Create((New-Object System.Windows.Media.Imaging.CroppedBitmap($on.Bmp, $cut))))
                    $fs = [System.IO.File]::Create((Join-Path $to (('focus {0} {1} {2}.png' -f $theme, $place, $(if ($sel) { 'selected' } else { 'other' })) -replace '[^\w. -]', '')))
                    try { $enc.Save($fs) } finally { $fs.Dispose() }
                }
            }
        }
        # A list: the keyboard on a row that is not selected (Tab lands there), and on the selected one.
        $list = {
            param([string]$theme, [string]$name)
            $l = $ui[$name]
            if (-not $l.IsVisible -or $l.Items.Count -lt 1) { [void]$missing.Add(('{0}, {1}: visible {2}, rows {3}' -f $theme, $name, $l.IsVisible, $l.Items.Count)); return }
            $view = @{ List = $l; Away = $null }
            $l.SelectedIndex = -1; $l.ScrollIntoView($l.Items[0]); & $settle
            & $look $theme $name $l.ItemContainerGenerator.ContainerFromItem($l.Items[0]) $null $view
            $l.SelectedIndex = 0; $l.ScrollIntoView($l.Items[0]); & $settle
            & $look $theme $name $l.ItemContainerGenerator.ContainerFromItem($l.Items[0]) $null $view
            $l.SelectedIndex = -1; & $settle
        }
        $table = {
            param([string]$theme, [string]$name)
            $t = $ui[$name]
            if (-not $t.IsVisible -or $t.Items.Count -lt 1) { [void]$missing.Add(('{0}, {1}: visible {2}, rows {3}' -f $theme, $name, $t.IsVisible, $t.Items.Count)); return }
            foreach ($selected in $false, $true) {
                $t.SelectedItem = $(if ($selected) { $t.Items[0] } else { $null }); $t.ScrollIntoView($t.Items[0]); & $settle
                $row = $t.ItemContainerGenerator.ContainerFromIndex(0)
                $cell = & $findIn $row { param($e) $e -is [System.Windows.Controls.DataGridCell] -and $e.IsVisible -and $e.ActualWidth -gt 20 }
                & $look $theme $name $cell $null @{ List = $t; Away = $null }
            }
        }
        $places = @(
            @{ Open = { Select-MspkiGuiTab -Index 1 }; Tables = @('FindingsGrid') }
            @{ Open = { $ui.Tabs.SelectedItem = $ui.TabTimeline; foreach ($n in 1..200) { & $settle; if ($ui.TlList.Items.Count -gt 1 -and $ui.TlList.IsVisible) { break }; Start-Sleep -Milliseconds 50 } }; Lists = @('TlList') }
            @{ Open = { $ui.Tabs.SelectedItem = $ui.TabObjects }; Lists = @('ObjList') }
            @{ Open = { $ui.Tabs.SelectedItem = $ui.TabHistory; foreach ($n in 1..400) { & $settle; if ($null -ne $g.HistRuns -and $g.HistPending -le 0 -and $ui.HistList.Items.Count -gt 1) { break }; Start-Sleep -Milliseconds 50 } }; Lists = @('HistList') }
            @{ Open = { $ui.Tabs.SelectedItem = $ui.TabLog; & $settle }; Lists = @('LogList') }
            @{ Open = { $ui.Tabs.SelectedItem = $ui.TabLearn }; Lists = @('LearnList') }
            @{ Open = { Select-MspkiGuiTab -Index 9; Set-MspkiGuiPkiView -Mode Hierarchy }; Lists = @('PkiHierList') }
            @{ Open = { Set-MspkiGuiPkiView -Mode Templates }; Tables = @('PkiGrid') }
            @{ Open = { Set-MspkiGuiPkiView -Mode Issued }; Tables = @('PkiIssuedGrid') }
            @{ Open = { Set-MspkiGuiPkiView -Mode Addresses }; Tables = @('PkiAddrGrid') }
            @{ Open = { Set-MspkiGuiPkiView -Mode Watch }; Lists = @('PkiWatchList') }
            @{ Open = { Set-MspkiGuiPkiView -Mode Local }; Lists = @('PkiLocalList') }
            @{ Open = { $ui.Tabs.SelectedItem = $ui.TabQuantum; $ui.QrGrid.BringIntoView() }; Tables = @('QrGrid') }
        )
        $themes = @('Light', 'Dark') + @($script:MspkiGuiContrastThemes.Keys | Sort-Object)
        $set = { param([string]$name) if ($name -in 'Light', 'Dark') { Set-MspkiGuiTheme -Mode $name -Force } else { Set-MspkiGuiPalette -Window $win -Theme HighContrast -Colors $script:MspkiGuiContrastThemes[$name] }; & $settle }
        foreach ($p in $places) {
            . $p.Open; & $settle
            foreach ($name in $themes) {
                & $set $name
                foreach ($l in @($p.Lists)) { if ($l) { & $list $name $l } }
                foreach ($t in @($p.Tables)) { if ($t) { & $table $name $t } }
            }
            & $mark ('done: ' + (@($p.Lists) + @($p.Tables) -join ' '))
        }
        # The page list, the map as a tree, an open drop-down and the results of the command palette.
        Select-MspkiGuiTab -Index 1; & $settle
        foreach ($name in $themes) {
            & $set $name
            & $look $name 'NavList' $ui.NavList.ItemContainerGenerator.ContainerFromIndex(0) $null @{ List = $ui.NavList; Away = $null }
            & $look $name 'NavList' $ui.NavList.ItemContainerGenerator.ContainerFromItem($ui.NavList.SelectedItem) $null @{ List = $ui.NavList; Away = $null }
            $ui.FltSeverity.IsDropDownOpen = $true; & $settle
            $first = $ui.FltSeverity.ItemContainerGenerator.ContainerFromIndex(0); $second = $ui.FltSeverity.ItemContainerGenerator.ContainerFromIndex(1)
            & $look $name 'a drop-down' $second $null @{ List = $null; Away = $first }
            & $look $name 'a drop-down' $first $null @{ List = $null; Away = $second }
            $ui.FltSeverity.IsDropDownOpen = $false; & $settle
        }
        Select-MspkiGuiTab -Index 2; & $settle; Set-MspkiGuiMapViewMode -Mode Tree; & $settle
        foreach ($name in $themes) {
            & $set $name
            $node = $ui.MapTree.ItemContainerGenerator.ContainerFromIndex(0)
            if (-not $ui.MapTree.IsVisible -or $null -eq $node) { [void]$missing.Add("$name, MapTree"); continue }
            & $look $name 'MapTree' $node $node.Template.FindName('Bd', $node) @{ List = $ui.MapTree; Away = $null }
        }
        Open-MspkiGuiPalette; & $settle
        $marks = New-Object System.Collections.ArrayList
        foreach ($name in $themes) {
            & $set $name
            $ui.PaletteList.SelectedIndex = 0; & $settle
            # The keyboard stays in the search box while the arrow keys move the choice: the chosen row is marked by itself.
            $row = $ui.PaletteList.ItemContainerGenerator.ContainerFromIndex(0); $bd = $row.Template.FindName('Bd', $row)
            $with = & $frame $bd; $ui.PaletteList.SelectedIndex = 1; & $settle; $without = & $frame $bd
            $e = & $edge $with $without ([int][math]::Round($with.Box.Left)) ([int](($with.Box.Top + $with.Box.Bottom) / 2)) 1 0
            [void]$marks.Add([pscustomobject]@{ Theme = $name; Ratio = [math]::Round($e.Ratio, 2); Colors = $e.Colors })
            $away = @{ List = $ui.PaletteList; Away = $ui.PaletteText }
            & $look $name 'PaletteList' $row $null $away
            $row = $ui.PaletteList.ItemContainerGenerator.ContainerFromIndex(1)
            & $look $name 'PaletteList' $row $null $away
        }
        Close-MspkiGuiPalette -NoReturn; & $settle
        $win.Close(); try { Stop-MspkiGuiWatchCheck } catch { $null = $_ }
        [pscustomobject]@{ Rows = $rows.ToArray(); Missing = $missing.ToArray(); Marks = $marks.ToArray() }
    }.ToString()
    $script:R = Invoke-Gui9Sta -Arguments @($script:GuiFolder, $script:ModulePath, $runFile, $outRoot) -Script ($script:Gui9Open + "`n" + $body) | Select-Object -Last 1
    Save-Gui9Dump -Name 'Gui9.ListFocus' -Value $script:R
    $script:Say = { param($rows) (@($rows | ForEach-Object { '{0}, {1} ({2}): {3}:1 {4}' -f $_.Theme, $_.Place, $(if ($_.Selected) { 'selected' } else { 'not selected' }), $_.Ratio, $_.Colors }) -join "`n") }
    $script:Lists = @('NavList', 'TlList', 'ObjList', 'HistList', 'LogList', 'LearnList', 'PkiHierList', 'PkiWatchList', 'PkiLocalList', 'PaletteList', 'a drop-down', 'FindingsGrid', 'PkiGrid', 'PkiIssuedGrid', 'PkiAddrGrid', 'QrGrid')
}

Describe 'C4-01: every list shows where the keyboard is' {
    It 'is measured for every list, tree and table, with the row selected and not, and the keyboard really on the row' {
        (@($script:R.Missing) -join "`n") | Should -Be ''
        foreach ($theme in 'Light', 'Dark', 'Aquatic', 'Desert', 'Dusk', 'NightSky') {
            foreach ($place in $script:Lists) {
                @($script:R.Rows | Where-Object { $_.Theme -eq $theme -and $_.Place -eq $place -and $_.Selected }).Count | Should -BeGreaterThan 0 -Because "$theme, $place, selected"
                @($script:R.Rows | Where-Object { $_.Theme -eq $theme -and $_.Place -eq $place -and -not $_.Selected }).Count | Should -BeGreaterThan 0 -Because "$theme, $place, not selected"
            }
            @($script:R.Rows | Where-Object { $_.Theme -eq $theme -and $_.Place -eq 'MapTree' }).Count | Should -Be 1
        }
        (& $script:Say @($script:R.Rows | Where-Object { -not $_.Focused -or -not $_.Same -or $_.Sides -lt $(if ($_.Place -eq 'MapTree') { 2 } else { 3 }) })) | Should -Be ''
    }
    It 'in <_> with 3:1 or more on every side of the row' -ForEach @('Light', 'Dark', 'Aquatic', 'Desert', 'Dusk', 'NightSky') {
        $theme = [string]$_
        (& $script:Say @($script:R.Rows | Where-Object { $_.Theme -eq $theme -and $_.Ratio -lt 3.0 })) | Should -Be ''
    }
    It 'the chosen row of the command palette is marked with 3:1 or more while the keyboard stays in the search box' {
        @($script:R.Marks).Count | Should -Be 6
        (@($script:R.Marks | Where-Object { $_.Ratio -lt 3.0 } | ForEach-Object { '{0}: {1}:1 {2}' -f $_.Theme, $_.Ratio, $_.Colors }) -join "`n") | Should -Be ''
    }
}
