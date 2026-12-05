# FINISH-1 B2 (AUDIT-6A A6A-03, High): the Overview map card is a picture of the PKI on the first page of a run, so it may not draw a
# link that ends at an empty point. The audit's frames: the new sub CA had no node and no label (the card scrolled the map so that
# the first CA sat exactly on the line under the captions and was hidden), but its 11 links started from that point; links left the
# card through its top edge; the last address was cut under "Open the whole map". The rule now: the card shows a subset of the map in
# which every drawn link ends at a drawn node, no node is cut at either edge, and the button says how much of the map is on the card.
# Pure plan (Get-MspkiGuiMapCardPlan) and the window. Runs are written to TestDrive only (example names only).

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:GuiFolder = Join-Path $script:RepoRoot 'src\Gui'
    foreach ($f in 'GuiModel.ps1', 'GuiView.ps1', 'GuiEntity.ps1', 'GuiMission.ps1', 'GuiState.ps1') { . (Join-Path $script:GuiFolder $f) }
    . (Join-Path $PSScriptRoot 'GuiMapFixture.ps1')
    # A generated estate whose map is taller than the card (example.test only).
    $folder = Join-Path $TestDrive 'out\large'
    [void][System.IO.Directory]::CreateDirectory($folder)
    $script:Run = Join-Path $folder 'results.json'
    [System.IO.File]::WriteAllText($script:Run, ((New-MspkiTestLargeResults -CaCount 8 -EndpointCount 60 -ObjectCount 300 -WithUnreadCa) | ConvertTo-Json -Depth 12), (New-Object System.Text.UTF8Encoding($false)))

    $rs = [System.Management.Automation.Runspaces.RunspaceFactory]::CreateRunspace()
    $rs.ApartmentState = [System.Threading.ApartmentState]::STA
    $rs.ThreadOptions = [System.Management.Automation.Runspaces.PSThreadOptions]::ReuseThread
    $rs.Open()
    $ps = [System.Management.Automation.PowerShell]::Create(); $ps.Runspace = $rs
    [void]$ps.AddScript({
            param($folder, $module, $outRoot, $run)
            Import-Module $module -Force
            . (Join-Path $folder 'GuiModel.ps1'); . (Join-Path $folder 'GuiView.ps1'); . (Join-Path $folder 'GuiEntity.ps1'); . (Join-Path $folder 'GuiApp.ps1'); . (Join-Path $folder 'GuiSnapshot.ps1')
            Import-MspkiGuiAssembly
            function Show-MspkiGuiMessage { param($Text, $Title, $Icon) Write-Output ('MESSAGEBOX: ' + $Text) }
            $win = Initialize-MspkiGuiApplication -ModulePath $module -XamlPath (Join-Path $folder 'MainWindow.xaml') -OutputPath $outRoot -OpenResults $run
            $g = $script:MspkiGui; $ui = $g.Ui
            $win.WindowStartupLocation = 'Manual'; $win.Left = -32000; $win.Top = 0; $win.Width = 1360; $win.Height = 860; $win.Show(); [void]$win.Activate()
            $settle = { Wait-MspkiGuiIdle -Rounds 3; Wait-MspkiGuiMapIdle -TimeoutMs 60000; Wait-MspkiGuiIdle -Rounds 3 }
            & $settle
            $d = $g.MapDrawn
            $off = [double]$g.MapCardOffset
            $head = [double]$script:MspkiGuiMapHeaderHeight
            $more = ([string]$ui.MapMoreStrip.Visibility -eq 'Visible')
            $on = { param($el) ($null -ne $el -and [string]$el.Visibility -eq 'Visible') }
            $r = [ordered]@{ Offset = $off; More = $more; Nodes = @($d.Nodes).Count; Links = @($d.Links).Count; MoreText = [string]$ui.TxtMapMore.Text; Total = [int]$g.MapModel.Total }
            $shown = 0; $casInBandHidden = 0; $cutTop = 0; $cutBottom = 0
            $bottom = $off + 560 - $(if ($more) { 72 } else { 0 })
            foreach ($v in @($d.Nodes)) {
                $y = [double]$v.Node.Y + $head
                $vis = (& $on $v.Body)
                if ($vis) {
                    $shown++
                    if ($off -gt 0 -and ($y - 20) -lt ($off + $head)) { $cutTop++ }
                    if ($more -and ($y + 20) -gt $bottom) { $cutBottom++ }
                }
                elseif ([string]$v.Node.Kind -in @('CA', 'Unknown') -and ($y - 20) -ge ($off + $head + 2) -and ($y + 20) -le $bottom) { $casInBandHidden++ }
            }
            $dangling = 0; $linksShown = 0
            foreach ($l in @($d.Links)) {
                if (-not (& $on $l.Path)) { continue }
                $linksShown++
                $a = $d.ById[[string]$l.Link.From]; $b = $d.ById[[string]$l.Link.To]
                if (-not ((& $on $a.Body) -and (& $on $b.Body))) { $dangling++ }
            }
            # The first CA of the map: the card never scrolls so far that it is hidden.
            $firstCa = @($d.Nodes | Where-Object { [string]$_.Node.Kind -in @('CA', 'Unknown') } | Sort-Object { [double]$_.Node.Y })[0]
            $r.FirstCaShown = $(if ($null -ne $firstCa) { (& $on $firstCa.Body) } else { $true })
            $r.Shown = $shown; $r.LinksShown = $linksShown; $r.Dangling = $dangling; $r.CutTop = $cutTop; $r.CutBottom = $cutBottom; $r.CasInBandHidden = $casInBandHidden

            # --- A6A-15: the Discovery map page at the minimum size opens on the CAs, not on empty CA columns ---------------------
            $min = Get-MspkiGuiSnapshotMinimumSize -Window $win
            Set-MspkiGuiSnapshotLayout -Window $win -Width $min.Width -Height $min.Height
            & $settle
            $ui.Tabs.SelectedItem = $ui.TabMap
            & $settle
            $pm = $g.MapPageModel
            $zoom = [double]$g.MapZoom; $oy = [double]$g.MapOffY
            $vh = [double]$ui.MapViewport.ActualHeight - 52
            $cas = @($pm.Nodes | Where-Object { [string]$_.Kind -in @('CA', 'Unknown') } | Sort-Object { [double]$_.Y })
            $inView = 0
            foreach ($n in $cas) { $cy = $oy + ([double]$n.Y + 36) * $zoom; if (($cy - 20 * $zoom) -ge 0 -and ($cy + 20 * $zoom) -le $vh) { $inView++ } }
            $r.PageZoom = $zoom; $r.PageOffY = $oy; $r.PageViewHeight = $vh; $r.PageMapHeight = [double]$g.MapPageCanvas.Height * $zoom
            $r.PageCas = $cas.Count; $r.PageCasInView = $inView
            $r.PageFirstCaY = $(if ($cas.Count -gt 0) { $oy + ([double]$cas[0].Y + 36) * $zoom } else { -1 })
            $win.Close()
            [pscustomobject]$r
        }).AddArgument($script:GuiFolder).AddArgument($script:ModulePath).AddArgument((Join-Path $TestDrive 'out')).AddArgument($script:Run)
    try {
        $out = @((Invoke-TestStaWindow -PowerShell $ps))
        if ($ps.Streams.Error.Count -gt 0) { throw (($ps.Streams.Error | ForEach-Object { '{0} [line {1}]' -f $_.ToString(), $_.InvocationInfo.ScriptLineNumber }) -join '; ') }
    }
    finally { [void](Close-TestStaRunspace -PowerShell $ps); $ps.Dispose(); $rs.Dispose() }
    $script:W = @($out | Where-Object { $_ -isnot [string] })[-1]
    $script:Msg = @($out | Where-Object { $_ -is [string] })
    ($script:W | Format-List | Out-String -Width 300).Trim() -replace '\s*\r?\n\s*', '; ' | Write-Host

    # A small map for the pure plan: a root above the card, a sub CA on the card, addresses on the card and below it.
    $script:N = { param($id, $kind, $y) [pscustomobject]@{ Id = $id; Kind = $kind; Y = [double]$y } }
    $script:L = { param($f, $t) [pscustomobject]@{ From = $f; To = $t } }
}

Describe 'A6A-03: the Overview map card draws no link without both of its ends (window)' {
    It 'opened without a Windows message box, on a map that is larger than the card' {
        $script:Msg.Count | Should -Be 0
        $script:W.More | Should -BeTrue
        $script:W.Links | Should -BeGreaterThan 0
    }
    It 'every link on show ends at two nodes on show' {
        $script:W.LinksShown | Should -BeGreaterThan 0
        $script:W.Dangling | Should -Be 0
    }
    It 'no node on show is cut by the line under the captions or by the strip of "Open the whole map"' {
        $script:W.CutTop | Should -Be 0
        $script:W.CutBottom | Should -Be 0
    }
    It 'the first CA of the map is on the card, and no CA inside the card is hidden' {
        $script:W.FirstCaShown | Should -BeTrue
        $script:W.CasInBandHidden | Should -Be 0
    }
    It 'the button says how much of the map is on the card' {
        $script:W.Shown | Should -BeLessThan $script:W.Total
        $script:W.MoreText | Should -Be ('Open the whole map ({0} of {1} objects are on this card)' -f $script:W.Shown, $script:W.Total)
    }
}

Describe 'A6A-15: the Discovery map at the minimum size opens on the CAs' {
    It 'the map is taller than the view, and the first CA is whole inside it (window)' {
        $script:W.PageMapHeight | Should -BeGreaterThan $script:W.PageViewHeight
        $script:W.PageCas | Should -BeGreaterThan 0
        $script:W.PageFirstCaY | Should -BeGreaterOrEqual 20
        $script:W.PageFirstCaY | Should -BeLessOrEqual ($script:W.PageViewHeight - 20)
        $script:W.PageCasInView | Should -BeGreaterThan 0
    }
    It 'a map that is taller than the view stays at its top while every CA is on show from there (pure)' {
        $m = [pscustomobject]@{ Nodes = @((& $script:N 'ca1' 'CA' 100), (& $script:N 'ca2' 'CA' 300), (& $script:N 'a' 'Endpoint' 1800)) }
        Get-MspkiGuiMapOpenY -Model $m -Scale 0.84 -ViewHeight 480 -ContentHeight 2000 -Top 36 | Should -Be 8
    }
    It 'otherwise it opens centred on the CAs, never with the first CA above the view and never past the end of the map (pure)' {
        $m = [pscustomobject]@{ Nodes = @((& $script:N 'ca1' 'CA' 900), (& $script:N 'ca2' 'CA' 1100), (& $script:N 'a' 'Endpoint' 40), (& $script:N 'b' 'Endpoint' 1900)) }
        $y = Get-MspkiGuiMapOpenY -Model $m -Scale 0.84 -ViewHeight 480 -ContentHeight 2000 -Top 36
        # The middle of the CAs (1000 + 36) at 84 % is in the middle of the view.
        [math]::Abs(($y + 1036 * 0.84) - 240) | Should -BeLessThan 2
        # CAs that span more than the view: the first one is at the top, whole.
        $tall = [pscustomobject]@{ Nodes = @((& $script:N 'ca1' 'CA' 600), (& $script:N 'ca2' 'CA' 1900)) }
        $y2 = Get-MspkiGuiMapOpenY -Model $tall -Scale 0.84 -ViewHeight 480 -ContentHeight 2000 -Top 36
        ($y2 + (636 - 30) * 0.84) | Should -BeGreaterOrEqual 7
        ($y2 + (636 + 30) * 0.84) | Should -BeLessOrEqual 480
        # No CA at all: the top.
        Get-MspkiGuiMapOpenY -Model ([pscustomobject]@{ Nodes = @((& $script:N 'a' 'Endpoint' 900)) }) -Scale 0.84 -ViewHeight 480 -ContentHeight 2000 -Top 36 | Should -Be 8
    }
}

Describe 'A6A-03: the plan of the card (pure)' {
    It 'a map that fits shows everything' {
        $nodes = @((& $script:N 'ca' 'CA' 60), (& $script:N 'a' 'Endpoint' 100))
        $p = Get-MspkiGuiMapCardPlan -Nodes $nodes -Links @((& $script:L 'ca' 'a')) -Top 28 -Offset 0 -ViewHeight 560 -HeaderHeight 28 -BottomReserve 0
        $p.ShownCount | Should -Be 2
        $p.Total | Should -Be 2
        $p.Links[0] | Should -BeTrue
        $p.Partial | Should -BeFalse
    }
    It 'hides a link when one of its ends is above the card, cut by an edge or below the card' {
        # The card scrolled 400 px: the line under the captions is at 428, the strip starts at 400 + 560 - 72 = 888.
        $nodes = @(
            (& $script:N 'root' 'CA' 100)        # far above
            (& $script:N 'sub' 'CA' 430)         # on the card (canvas 458: whole below 428 + 2)
            (& $script:N 'cutTop' 'Endpoint' 410) # canvas 438: its circle crosses the line
            (& $script:N 'in1' 'Endpoint' 500)
            (& $script:N 'cutBottom' 'Endpoint' 850) # canvas 878 + 20 is under the strip
            (& $script:N 'below' 'Endpoint' 1200)
        )
        $links = @((& $script:L 'root' 'sub'), (& $script:L 'sub' 'cutTop'), (& $script:L 'sub' 'in1'), (& $script:L 'sub' 'cutBottom'), (& $script:L 'sub' 'below'))
        $p = Get-MspkiGuiMapCardPlan -Nodes $nodes -Links $links -Top 28 -Offset 400 -ViewHeight 560 -HeaderHeight 28 -BottomReserve 72
        $p.Shown['sub'] | Should -BeTrue
        $p.Shown['in1'] | Should -BeTrue
        foreach ($id in 'root', 'cutTop', 'cutBottom', 'below') { $p.Shown[$id] | Should -BeFalse -Because $id }
        @($p.Links) | Should -Be @($false, $false, $true, $false, $false)
        $p.ShownCount | Should -Be 2
        $p.Partial | Should -BeTrue
    }
    It 'does not leave an address on the card that lost every link to the cut, and keeps a CA and an object that never had a link' {
        $nodes = @(
            (& $script:N 'root' 'CA' 100)
            (& $script:N 'sub' 'CA' 500)
            (& $script:N 'orphan' 'Endpoint' 540)   # its only link goes to the root above the card
            (& $script:N 'alone' 'Endpoint' 600)    # never had a link
        )
        $links = @((& $script:L 'root' 'sub'), (& $script:L 'root' 'orphan'))
        $p = Get-MspkiGuiMapCardPlan -Nodes $nodes -Links $links -Top 28 -Offset 400 -ViewHeight 560 -HeaderHeight 28 -BottomReserve 72
        $p.Shown['sub'] | Should -BeTrue        # a CA stays, even when its issuer is above the card
        $p.Shown['orphan'] | Should -BeFalse
        $p.Shown['alone'] | Should -BeTrue
        @($p.Links) | Should -Be @($false, $false)
    }
    It 'the card never scrolls so far that the first CA is hidden' {
        $m = [pscustomobject]@{ Height = 2000; Nodes = @((& $script:N 'ca1' 'CA' 900), (& $script:N 'ca2' 'CA' 1500)) }
        $off = Get-MspkiGuiMapCardOffset -Model $m -ViewHeight 560 -HeaderHeight 28
        $p = Get-MspkiGuiMapCardPlan -Nodes $m.Nodes -Links @() -Top 28 -Offset $off -ViewHeight 560 -HeaderHeight 28 -BottomReserve 72
        $p.Shown['ca1'] | Should -BeTrue
    }
    It 'words for the button' {
        Get-MspkiGuiMapCardMoreText -Shown 12 -Total 40 | Should -Be 'Open the whole map (12 of 40 objects are on this card)'
        Get-MspkiGuiMapCardMoreText -Shown 40 -Total 40 | Should -Be 'Open the whole map (40 objects)'
        Get-MspkiGuiMapCardMoreText -Shown 1 -Total 1 | Should -Be 'Open the whole map (1 object)'
    }
}
