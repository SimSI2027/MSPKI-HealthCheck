# REL-2D (CHECK-3C C3C-12, rubric line A5): how many CAs the Hierarchy list shows whole. At the minimum size it showed three. In a short
# window its rows, its group lines and its two header lines are lower now; at every other height nothing changed. Measured in the real
# window, off-screen (TESTING.md), with a results file open (its read-only bar takes 30 px of the list), as an administrator sees the
# estate and as a normal user does (one more line under each CA whose settings were not read).
$ErrorActionPreference = 'Stop'

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    . (Join-Path $PSScriptRoot 'Gui9.Shared.ps1')
    $script:GuiFolder = Join-Path $script:RepoRoot 'src\Gui'
    $files = @{ admin = (New-Gui9EstateFile -Folder (Join-Path $TestDrive 'admin')); user = (New-Gui9EstateFile -Folder (Join-Path $TestDrive 'user') -Change $script:Gui9NeedsRights) }
    $body = {
        $all = { param($root, [type]$type) $out = New-Object System.Collections.ArrayList; $q = New-Object System.Collections.Queue; $q.Enqueue($root)
            while ($q.Count -gt 0) { $e = $q.Dequeue(); if ($e -is $type) { [void]$out.Add($e) }; for ($i = 0; $i -lt [System.Windows.Media.VisualTreeHelper]::GetChildrenCount($e); $i++) { $q.Enqueue([System.Windows.Media.VisualTreeHelper]::GetChild($e, $i)) } }
            $out.ToArray() }
        $minSize = Get-MspkiGuiSnapshotMinimumSize -Window $win
        $ui.Tabs.SelectedItem = $ui.TabPki; Set-MspkiGuiPkiView -Mode Hierarchy; & $settle
        $sizes = [ordered]@{ min = @([double]$minSize.Width, [double]$minSize.Height); w150 = @(1280.0, 672.0); std = @(1360.0, 860.0); fhd = @(1920.0, 1080.0) }
        $r = New-Object System.Collections.ArrayList
        foreach ($sz in $sizes.Keys) {
            Set-MspkiGuiSnapshotLayout -Window $win -Width $sizes[$sz][0] -Height $sizes[$sz][1]; & $settle
            $list = $ui.PkiHierList
            $scroll = @(& $all $list ([System.Windows.Controls.ScrollViewer]))[0]; $scroll.ScrollToTop(); & $settle; $win.UpdateLayout()
            $view = $scroll.TransformToAncestor($list).TransformBounds((New-Object System.Windows.Rect(0, 0, $scroll.ActualWidth, $scroll.ActualHeight)))
            $whole = 0; $heights = @(); $spill = @(); $hooks = @(); $gaps = @()
            foreach ($row in @(& $all $list ([System.Windows.Controls.ListBoxItem]))) {
                $at = $row.TransformToAncestor($list).TransformBounds((New-Object System.Windows.Rect(0, 0, $row.ActualWidth, $row.ActualHeight)))
                if ($at.Top -ge $view.Top - 0.6 -and $at.Bottom -le $view.Bottom + 0.6) { $whole++ }
                # The height of the cells (the first grid of the row), without the line about a missing right.
                $grid = @(& $all $row ([System.Windows.Controls.Grid]))[0]
                $heights += [math]::Round($grid.ActualHeight, 1)
                foreach ($t in @(& $all $grid ([System.Windows.Controls.TextBlock]))) {
                    if (-not $t.IsVisible -or -not $t.Text) { continue }
                    $tb = $t.TransformToAncestor($grid).TransformBounds((New-Object System.Windows.Rect(0, 0, $t.ActualWidth, $t.ActualHeight)))
                    if ($tb.Top -lt -0.6 -or $tb.Bottom -gt $grid.ActualHeight + 0.6 -or $t.DesiredSize.Height - $t.Margin.Top - $t.Margin.Bottom -gt $t.ActualHeight + 0.6) { $spill += ('"{0}"' -f $t.Text) }
                }
                # The line about a missing right stands under the last line of the CA's name, not on it.
                $right = @(& $all $row ([System.Windows.Controls.TextBlock]) | Where-Object { $_.IsVisible -and [string]$_.Text -like '*needs local Administrators on*' })[0]
                if ($null -ne $right) {
                    $low = (@(& $all (@(& $all $grid ([System.Windows.Controls.StackPanel]))[0]) ([System.Windows.Controls.TextBlock]) | Where-Object { $_.IsVisible } | ForEach-Object { $_.TranslatePoint((New-Object System.Windows.Point(0, $_.ActualHeight)), $row).Y }) | Measure-Object -Maximum).Maximum
                    $gaps += [math]::Round($right.TranslatePoint((New-Object System.Windows.Point(0, 0)), $row).Y - $low, 1)
                }
                foreach ($p in @(& $all $grid ([System.Windows.Shapes.Path]))) { if ($p.IsVisible) { $hooks += [math]::Abs($p.Data.Bounds.Bottom - $grid.ActualHeight / 2) } }
            }
            [void]$r.Add([pscustomobject]@{ Size = $sz; Short = ([string]$win.FindName('RootBorder').Tag -eq 'Short'); Whole = $whole; Rows = $list.Items.Count; Heights = @($heights | Select-Object -Unique); Spill = $spill; Gaps = $gaps; Hook = $(if ($hooks.Count) { ($hooks | Measure-Object -Maximum).Maximum } else { -1 }) })
        }
        $win.Close(); try { Stop-MspkiGuiWatchCheck } catch { $null = $_ }
        [pscustomobject]@{ Sizes = $r.ToArray() }
    }.ToString()
    $script:R = @{}
    foreach ($who in 'admin', 'user') {
        $script:R[$who] = Invoke-Gui9Sta -Arguments @($script:GuiFolder, $script:ModulePath, $files[$who], (Join-Path $TestDrive ('out-' + $who))) -Script ($script:Gui9Open + "`n" + $body) | Select-Object -Last 1
        Save-Gui9Dump -Name ('Rel2d.HierarchyShort-' + $who) -Value $script:R[$who]
    }
    $script:At = { param([string]$who, [string]$size) @($script:R[$who].Sizes | Where-Object { $_.Size -eq $size })[0] }
}

Describe 'REL-2D (C3C-12): the Hierarchy list in a short window' {
    It 'shows four CAs whole at the minimum size with a results file open, seen by the <_>' -ForEach @('admin', 'user') {
        $at = & $script:At $_ 'min'
        $at.Short | Should -BeTrue
        $at.Whole | Should -BeGreaterOrEqual 4
    }
    It 'cuts no text of a row and keeps the line to the issuer at the middle of the row, at <_>' -ForEach @('min', 'w150', 'std', 'fhd') {
        foreach ($who in 'admin', 'user') {
            $at = & $script:At $who $_
            (@($at.Spill) -join ', ') | Should -Be ''
            $at.Hook | Should -BeGreaterOrEqual 0 -Because 'the estate has a CA under another one'
            $at.Hook | Should -BeLessThan 0.6
        }
    }
    It 'keeps the line about a missing right clear of the line above it, at <_>' -ForEach @('min', 'w150', 'std', 'fhd') {
        $at = & $script:At 'user' $_
        @($at.Gaps).Count | Should -BeGreaterThan 0
        (@($at.Gaps) | Measure-Object -Minimum).Minimum | Should -BeGreaterOrEqual 0
    }
    It 'changes nothing in a taller window: the rows stay 52 px high, and every CA is on show at 1920 x 1080' {
        foreach ($who in 'admin', 'user') {
            foreach ($size in 'std', 'fhd') { $at = & $script:At $who $size; $at.Short | Should -BeFalse; (@($at.Heights) -join ' ') | Should -Be '52' }
        }
        $at = & $script:At 'admin' 'fhd'; $at.Whole | Should -Be $at.Rows
    }
}
