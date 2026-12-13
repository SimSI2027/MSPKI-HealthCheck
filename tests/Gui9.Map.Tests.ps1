# GUI-9 item 5 (CHECK-3B C3B-03; rubric lines A9 and A10): the full-page map never opens with its first address under the filter bar.
# GUI-8's rule looked for an offset near the cut node and found none in a dense column (a row every 46 units), so a real estate opened
# with a node cut by the top edge of the view at every size. The test sample was too sparse to show it. Here:
#   the pure side   the offset is exact (the gaps between what the nodes really cover), whatever the columns; a map a little wider
#                   than its view opens centred on its objects; the last column's labels give way with an ellipsis;
#   the real window a generated estate as dense as a real one (36 addresses in one column), at the minimum size, both 150 % sizes,
#                   125 %, 1360 x 860 and 1920 x 1080: the drawn circle, badge and label of every node are measured against the view.
# Example names only.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    . (Join-Path $PSScriptRoot 'Gui9.Shared.ps1')
    . (Join-Path $PSScriptRoot 'GuiMapFixture.ps1')
    $script:GuiFolder = Join-Path $script:RepoRoot 'src\Gui'
    Import-Module $script:ModulePath -Force
    foreach ($f in 'GuiModel.ps1', 'GuiView.ps1', 'GuiEntity.ps1', 'GuiMission.ps1') { . (Join-Path $script:GuiFolder $f) }

    # The nodes the top edge of the view cuts at an offset: top above the edge and bottom below it.
    $script:CutAt = {
        param([double]$y, [double]$s, [double[]]$c, [double[]]$up, [double[]]$down)
        $n = 0
        for ($i = 0; $i -lt $c.Count; $i++) { if (($y + ($c[$i] - $up[$i]) * $s) -lt 0 -and ($y + ($c[$i] + $down[$i]) * $s) -gt 0) { $n++ } }
        $n
    }
    # A map like a real estate's: 36 addresses every 46 units (every fifth with a badge), four CAs, nine hosts at uneven heights.
    $c = New-Object System.Collections.ArrayList; $up = New-Object System.Collections.ArrayList; $down = New-Object System.Collections.ArrayList
    foreach ($k in 0..35) { [void]$c.Add(60.0 + 46 * $k); [void]$up.Add($(if ($k % 5 -eq 2) { 24.0 } else { 19.0 })); [void]$down.Add(17.0) }
    foreach ($y in 336, 497, 820, 1310) { [void]$c.Add([double]$y); [void]$up.Add(24.0); [void]$down.Add(17.0) }
    foreach ($y in 131, 240, 286, 517, 701, 747, 1020, 1380, 1611) { [void]$c.Add([double]$y); [void]$up.Add(19.0); [void]$down.Add(17.0) }
    $script:Centers = [double[]]$c.ToArray(); $script:Up = [double[]]$up.ToArray(); $script:Down = [double[]]$down.ToArray()

    # ---- the real window ----
    $doc = New-MspkiTestLargeResults -CaCount 4 -EndpointCount 36 -ObjectCount 60
    $script:W_Doc = $doc
    $folder = Join-Path $TestDrive 'out\dense'
    [void][System.IO.Directory]::CreateDirectory($folder)
    $runFile = Join-Path $folder 'results.json'
    [System.IO.File]::WriteAllText($runFile, ($doc | ConvertTo-Json -Depth 40 -Compress), (New-Object System.Text.UTF8Encoding($false)))
    $body = {
        $r = [ordered]@{}
        $min = Get-MspkiGuiSnapshotMinimumSize -Window $win
        # Lets the window's own short wait after a change of size run out (the map is laid out or fitted again after it).
        $pause = { foreach ($i in 1..9) { Start-Sleep -Milliseconds 50; Wait-MspkiGuiIdle -Rounds 2 }; & $settle }
        $measure = {
            $win.UpdateLayout()
            $drawn = $g.MapPageDrawn; $vp = $ui.MapViewport
            $o = [ordered]@{ ViewW = [double]$vp.ActualWidth; ViewH = [double]$vp.ActualHeight; Scale = [double]$g.MapZoom; OffX = [double]$g.MapOffX; OffY = [double]$g.MapOffY
                Canvas = [double]$g.MapPageCanvas.Width; CanvasH = [double]$g.MapPageCanvas.Height; Nodes = 0; CutTop = 0; CutRight = 0; CutLeft = 0; InView = 0; Trimmed = 0; TrimmedNoTip = 0; FirstTop = 99999.0; Rows = 0 }
            foreach ($d in $drawn.Nodes) {
                if ($null -eq $d -or $null -eq $d.Node) { continue }
                $o.Nodes++
                $t = [double]::MaxValue; $b = [double]::MinValue; $rt = [double]::MinValue; $l = [double]::MaxValue
                foreach ($el in @($d.Body, $d.Mark, $d.Label)) {
                    if ($null -eq $el -or -not $el.IsVisible) { continue }
                    $bb = $el.TransformToAncestor($vp).TransformBounds([System.Windows.Rect]::new(0, 0, $el.ActualWidth, $el.ActualHeight))
                    $t = [math]::Min($t, $bb.Top); $b = [math]::Max($b, $bb.Bottom); $rt = [math]::Max($rt, $bb.Right); $l = [math]::Min($l, $bb.Left)
                }
                if ($t -lt -0.5 -and $b -gt 0.5) { $o.CutTop++ }
                $rowOnShow = ($b -gt 0 -and $t -lt $vp.ActualHeight)
                if ($rowOnShow -and $l -lt $vp.ActualWidth -and $rt -gt ($vp.ActualWidth + 0.5)) { $o.CutRight++ }
                if ($rowOnShow -and $rt -gt 0 -and $l -lt -0.5) { $o.CutLeft++ }
                if ($t -ge -0.5 -and $b -le ($vp.ActualHeight + 0.5)) { $o.InView++; if ($t -lt $o.FirstTop) { $o.FirstTop = [double]$t } }
                # A label that gave way: its first line is narrower than its words; then the tooltip and the accessible name hold them.
                $line = $d.Label.Child.Children[0]
                $line.Measure([System.Windows.Size]::new([double]::PositiveInfinity, [double]::PositiveInfinity))
                if ($line.DesiredSize.Width -gt ($line.ActualWidth + 0.6)) {
                    $o.Trimmed++
                    $name = [string]$d.Node.Label
                    if (-not ([string]$d.Label.ToolTip).Contains([string]$d.Node.FullName) -or -not ([string][System.Windows.Automation.AutomationProperties]::GetName($d.Label)).Contains($name)) { $o.TrimmedNoTip++ }
                }
                $line.InvalidateMeasure()
            }
            [pscustomobject]$o
        }
        Set-MspkiGuiTheme -Mode Light -Force; & $settle
        $sizes = @(@('min', $min.Width, $min.Height), @('w150', 1280, 640), @('s150', 1280, 720), @('s125', 1536, 864), @('std', 1360, 860), @('fhd', 1920, 1080))
        foreach ($sz in $sizes) {
            Set-MspkiGuiSnapshotLayout -Window $win -Width $sz[1] -Height $sz[2]; & $settle
            Select-MspkiGuiTab -Index 2; & $settle
            & $pause
            Set-MspkiGuiMapFit -Readable; & $settle
            $r[$sz[0]] = & $measure
        }
        # The window gets a little narrower (less than a new layout asks for): the map, still where it was fitted, is fitted again.
        Set-MspkiGuiSnapshotLayout -Window $win -Width 1360 -Height 860; & $settle; & $pause
        Set-MspkiGuiMapFit -Readable; & $settle
        $r.BeforeShrink = & $measure
        Set-MspkiGuiSnapshotLayout -Window $win -Width 1290 -Height 860; & $settle; & $pause
        $r.AfterShrink = & $measure
        # After the user zoomed, a change of size leaves the map where the user put it.
        Step-MspkiGuiMapZoomBy -Direction In; & $settle
        $zoomed = '{0}|{1}|{2}' -f $g.MapZoom, $g.MapOffX, $g.MapOffY
        Set-MspkiGuiSnapshotLayout -Window $win -Width 1340 -Height 860; & $settle; & $pause
        $r.UserViewKept = ($zoomed -eq ('{0}|{1}|{2}' -f $g.MapZoom, $g.MapOffX, $g.MapOffY))
        $win.Close(); Stop-MspkiGuiWatchCheck
        [pscustomobject]$r
    }.ToString()
    $script:W = Invoke-Gui9Sta -Arguments @($script:GuiFolder, $script:ModulePath, $runFile, (Join-Path $TestDrive 'out')) -Script ($script:Gui9Open + "`n" + $body) | Select-Object -Last 1
    Save-Gui9Dump -Name 'Gui9.Map' -Value $script:W
}

Describe 'GUI-9 item 5: the offset the map opens at cuts no node, whatever the columns (pure)' {
    It 'finds the gap between two rows of a dense column from every start, at 84 % and at 100 %' {
        foreach ($s in 0.84, 1.0) {
            foreach ($start in -1400..-40 | Where-Object { $_ % 7 -eq 0 }) {
                $y = Get-MspkiGuiMapSnapY -Y $start -Scale $s -Centers $script:Centers -Above $script:Up -Below $script:Down
                (& $script:CutAt $y $s $script:Centers $script:Up $script:Down) | Should -Be 0 -Because "start $start at scale $s gave $y"
                $y | Should -Be ([math]::Round($y)) -Because 'the window rounds the offset, so the answer is a whole pixel'
                $y | Should -BeLessOrEqual 8
                [math]::Abs($y - $start) | Should -BeLessOrEqual 100 -Because "a gap is never far away: two rows at most (start $start, scale $s)"
            }
        }
    }
    It 'leaves alone an offset that cuts nothing' {
        $clean = Get-MspkiGuiMapSnapY -Y -300 -Scale 0.84 -Centers $script:Centers -Above $script:Up -Below $script:Down
        Get-MspkiGuiMapSnapY -Y $clean -Scale 0.84 -Centers $script:Centers -Above $script:Up -Below $script:Down | Should -Be $clean
    }
    It 'still answers with a clean offset when the nodes leave no gap at all between them (the old count: 52 high, a row every 46)' {
        # GUI-8's version answered with an offset that still cut a node here. The only clean offsets are above the first node and
        # below the last one; the nearer one is taken.
        $c = [double[]]@(0..35 | ForEach-Object { 100.0 + 46 * $_ })
        $cut = { param([double]$y) @($c | Where-Object { ($y + ($_ - 26)) -lt 0 -and ($y + ($_ + 26)) -gt 0 }).Count }
        foreach ($start in -400, -900, -1500) {
            $y = Get-MspkiGuiMapSnapY -Y $start -Scale 1 -Centers $c
            (& $cut $y) | Should -Be 0 -Because "start $start gave $y"
            $y | Should -BeLessOrEqual 8
        }
        Get-MspkiGuiMapSnapY -Y -400 -Scale 1 -Centers $c | Should -BeGreaterOrEqual -74     # the map's own top: the first node whole
    }
    It 'keeps the first CA in view when a clean offset does so, and gives that up when none does' {
        # Clean offsets near the start exist on both sides; the one that would move the CA (top at 150) above the view is not taken.
        $y = Get-MspkiGuiMapSnapY -Y -100 -Scale 1 -Centers ([double[]]@(124, 176, 300)) -KeepTop 150
        ($y + 150) | Should -BeGreaterOrEqual 0
        # No gap keeps the CA at 800 in view (the column is solid from 100 to 1736): the answer is clean all the same.
        $c = [double[]]@(0..35 | ForEach-Object { 100.0 + 46 * $_ })
        $y2 = Get-MspkiGuiMapSnapY -Y -700 -Scale 1 -Centers $c -KeepTop 1760
        @($c | Where-Object { ($y2 + ($_ - 26)) -lt 0 -and ($y2 + ($_ + 26)) -gt 0 }).Count | Should -Be 0
    }
    It 'knows what a node covers: its label from 18 above to 16 below, a badge from 23 above, one unit of air' {
        $plain = Get-MspkiGuiMapNodeReach -Node ([pscustomobject]@{ Tone = 'Good' })
        $plain.Above | Should -Be 19; $plain.Below | Should -Be 17
        foreach ($tone in 'Bad', 'Warn', 'Admin') { (Get-MspkiGuiMapNodeReach -Node ([pscustomobject]@{ Tone = $tone })).Above | Should -Be 24 }
        (Get-MspkiGuiMapNodeReach -Node ([pscustomobject]@{ Tone = 'Good' }) -LabelHeight 40).Below | Should -Be 23
        # Two rows of the page's map (46 apart) leave a gap between a node and the badge of the next one.
        ($plain.Below + 24) | Should -BeLessThan 46
    }
}

Describe 'GUI-9 item 5: a map a little wider than its view cuts no label on the right (pure)' {
    It 'centres a map that fits, centres the objects of a map that is a little too wide, and opens a wider one at its left edge' {
        Get-MspkiGuiMapOpenX -ContentWidth 900 -Scale 0.84 -ViewWidth 1000 | Should -Be 122           # fits with its margins: centred
        # 1170 wide at 84 % is 983 px: with 16 px margins it does not fit a view of 972, but its objects (18 .. 1165) are 963.5 px.
        $x = Get-MspkiGuiMapOpenX -ContentWidth 1170 -Scale 0.84 -ViewWidth 972
        ($x + 18 * 0.84) | Should -BeGreaterOrEqual 4
        ($x + 1165 * 0.84) | Should -BeLessOrEqual (972 - 4)
        Get-MspkiGuiMapOpenX -ContentWidth 1196 -Scale 0.84 -ViewWidth 972 | Should -Be 16            # objects wider than the view: as before
        Get-MspkiGuiMapOpenX -ContentWidth 0 -Scale 0.84 -ViewWidth 972 | Should -Be 16
    }
    It 'shortens the labels of the last column by what is missing, never below 72, and only when that is enough' {
        $ix = New-MspkiGuiGraphIndex -Graph $script:W_Doc.Graph -Findings @($script:W_Doc.Findings)
        $st = @{}; foreach ($x in @($script:W_Doc.Findings)) { $st[[string]$x.Id] = [string]$x.Status }
        $new = { Get-MspkiGuiMapView -Model (Get-MspkiGuiMapModel -Index $ix -FindingStatus $st) }
        $m0 = & $new; [void](Set-MspkiGuiMapLayout -Model $m0 -Natural -LabelWidth 240 -Gap 46)
        $w0 = [double]$m0.Width
        $lastLayer = [int]$m0.Layers - 1
        $label0 = [double](@($m0.Nodes | Where-Object { [int]$_.Layer -eq $lastLayer })[0].LabelWidth)
        # A view that holds the map's objects: nothing changes.
        $fits = [math]::Ceiling(($w0 - 23) * 0.84 + 8 - 32)
        $m1 = & $new; [void](Set-MspkiGuiMapLayout -Model $m1 -Natural -LabelWidth 240 -Gap 46 -FillWidth $fits -FloorScale 0.84)
        [double]$m1.Width | Should -Be $w0
        # 20 px less: the last column's labels give 20 px at 84 % (24 units), and the objects fit the view again.
        $m2 = & $new; [void](Set-MspkiGuiMapLayout -Model $m2 -Natural -LabelWidth 240 -Gap 46 -FillWidth ($fits - 20) -FloorScale 0.84)
        $label2 = [double](@($m2.Nodes | Where-Object { [int]$_.Layer -eq $lastLayer })[0].LabelWidth)
        $label2 | Should -BeLessThan $label0
        $label2 | Should -BeGreaterOrEqual 72
        (([double]$m2.Width - 23) * 0.84) | Should -BeLessOrEqual ($fits - 20 + 32 - 8)
        @($m2.Nodes | Where-Object { [int]$_.Layer -ne $lastLayer } | ForEach-Object { [double]$_.X }) | Should -Be @($m0.Nodes | Where-Object { [int]$_.Layer -ne $lastLayer } | ForEach-Object { [double]$_.X })
        # Far too narrow (the labels would fall below 72): the map stays as it is and is panned.
        $m3 = & $new; [void](Set-MspkiGuiMapLayout -Model $m3 -Natural -LabelWidth 240 -Gap 46 -FillWidth 300 -FloorScale 0.84)
        [double]$m3.Width | Should -Be $w0
        # Without the floor scale (every other caller): as before.
        $m4 = & $new; [void](Set-MspkiGuiMapLayout -Model $m4 -Natural -LabelWidth 240 -Gap 46 -FillWidth ($fits - 20))
        [double]$m4.Width | Should -Be $w0
    }
    It 'lays the map out again when a view that held its objects no longer does, also below 120 px of change' {
        # Laid out for 1044 (a view of 1076): 1196 wide, objects 985 px. A view of 972 (940) no longer holds them.
        Test-MspkiGuiMapRelayout -LaidOutFor 1044 -ViewWidth 940 -ContentWidth 1196 -Scale 0.84 | Should -BeTrue
        Test-MspkiGuiMapRelayout -LaidOutFor 1044 -ViewWidth 940 | Should -BeFalse                                    # the old rule alone
        Test-MspkiGuiMapRelayout -LaidOutFor 1044 -ViewWidth 1000 -ContentWidth 1196 -Scale 0.84 | Should -BeFalse     # still holds them
        Test-MspkiGuiMapRelayout -LaidOutFor 940 -ViewWidth 900 -ContentWidth 1400 -Scale 0.84 | Should -BeFalse       # never held them: no use
        Test-MspkiGuiMapRelayout -LaidOutFor 940 -ViewWidth 1000 -ContentWidth 1170 -Scale 0.84 | Should -BeFalse      # wider, by less than 120
        Test-MspkiGuiMapRelayout -LaidOutFor 940 -ViewWidth 1100 -ContentWidth 1170 -Scale 0.84 | Should -BeTrue       # the 120 px rule
    }
}

Describe 'GUI-9 item 5: the real window on an estate as dense as a real one' {
    It 'is a dense map: one column with 36 addresses, higher than the view at every size' {
        $script:W.min.Nodes | Should -BeGreaterOrEqual 44
        foreach ($sz in 'min', 'w150', 's150', 's125', 'std', 'fhd') { ($script:W.$sz.CanvasH * $script:W.$sz.Scale) | Should -BeGreaterThan $script:W.$sz.ViewH -Because $sz }
    }
    It 'opens with no node cut by the top edge of the view at <_>' -ForEach @('min', 'w150', 's150', 's125', 'std', 'fhd') {
        $at = $script:W.$_
        $at.CutTop | Should -Be 0
        $at.InView | Should -BeGreaterThan 0
        $at.FirstTop | Should -BeGreaterOrEqual -0.5
    }
    It 'opens with no label cut by the right or the left edge of the view at <_>' -ForEach @('min', 'w150', 's150', 's125', 'std', 'fhd') {
        $at = $script:W.$_
        $at.CutRight | Should -Be 0
        $at.CutLeft | Should -Be 0
    }
    It 'keeps the labels readable (84 % or more) and a shortened label keeps its whole name in the tooltip and the accessible name' {
        foreach ($sz in 'min', 'w150', 's150', 's125', 'std', 'fhd') {
            $script:W.$sz.Scale | Should -BeGreaterOrEqual 0.84 -Because $sz
            $script:W.$sz.TrimmedNoTip | Should -Be 0 -Because $sz
        }
    }
    It 'fits the map again when the window gets a little narrower, and leaves a map the user zoomed where it is' {
        $script:W.BeforeShrink.CutRight | Should -Be 0
        $script:W.AfterShrink.ViewW | Should -BeLessThan $script:W.BeforeShrink.ViewW
        $script:W.AfterShrink.CutRight | Should -Be 0
        $script:W.AfterShrink.CutTop | Should -Be 0
        $script:W.UserViewKept | Should -BeTrue
    }
}
