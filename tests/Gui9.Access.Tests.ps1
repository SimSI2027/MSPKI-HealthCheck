# GUI-9 item 8: the accessibility pass on everything GUI-9 changed (rubric lines A9, A10 and B5). In the real window, off-screen:
#   1. Run options (item 4): the nine stops in reading order, forward and back, at the standard and at the minimum size; each one is
#      on show when the keyboard reaches it (the options scroll in a short window), has a focus mark and a name; the scrolling list
#      itself is no stop.
#   2. Timeline (item 3): the two buttons a short window got ("Show all" and "Legend") come where they stand on screen: the lines
#      that run out first, then "Show all"; the rows, then "Legend". Each line's accessible name is the whole line.
#   3. Hierarchy (item 2): what a screen reader hears for a CA whose settings were not read names the CA and the exact right.
#   4. Selected rows (item 1): in every palette the focus ring stands out from what it is drawn on, and in a Windows contrast theme
#      the selected row (the keyboard's place in a list) stands out from the rows around it.
#   5. The first Overview (item 6): showing a result in steps leaves the keyboard where it was, and the page's Tab order is the same
#      as when the result is shown in one piece.
# The shortened labels of the map (item 5) have their check in tests\Gui9.Map.Tests.ps1 (tooltip and accessible name keep the name).

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    . (Join-Path $PSScriptRoot 'Gui9.Shared.ps1')
    $script:GuiFolder = Join-Path $script:RepoRoot 'src\Gui'
    $runFile = New-Gui9EstateFile -Folder (Join-Path $TestDrive 'out\estate') -Change $script:Gui9NeedsRights

    $body = {
        $r = [ordered]@{}
        $minSize = Get-MspkiGuiSnapshotMinimumSize -Window $win
        $size = { param([double]$w, [double]$h) Set-MspkiGuiSnapshotLayout -Window $win -Width $w -Height $h; & $settle }
        $tabOf = { param($tab) Select-MspkiGuiTab -Index ([int]$ui.Tabs.Items.IndexOf($tab)); & $settle }
        $parentOf = {
            param($p)
            $n = $null
            if ($p -is [System.Windows.Media.Visual] -or $p -is [System.Windows.Media.Media3D.Visual3D]) { $n = [System.Windows.Media.VisualTreeHelper]::GetParent($p) }
            if ($null -eq $n -and $p -is [System.Windows.FrameworkElement]) { $n = $p.Parent }
            if ($null -eq $n -and $p -is [System.Windows.FrameworkContentElement]) { $n = $p.Parent }
            return $n
        }
        # The named element a stop is, or is part of.
        $token = {
            param($el)
            $q = $el
            while ($null -ne $q) {
                if ($q -is [System.Windows.FrameworkElement] -and [string]$q.Name -and [object]::ReferenceEquals($win.FindName([string]$q.Name), $q)) { return [string]$q.Name }
                $q = & $parentOf $q
            }
            return '?'
        }
        # What a screen reader is given as the name.
        $nameOf = {
            param($el)
            $n = ''
            if ($el -is [System.Windows.UIElement]) { $p = [System.Windows.Automation.Peers.UIElementAutomationPeer]::CreatePeerForElement($el); if ($null -ne $p) { $n = [string]$p.GetName() } }
            return $n
        }
        # On show inside the nearest list that scrolls: all of it (a pixel of rounding allowed).
        $inView = {
            param($el)
            if ($el -isnot [System.Windows.FrameworkElement]) { return $true }
            $q = & $parentOf $el
            while ($null -ne $q -and $q -isnot [System.Windows.Controls.ScrollViewer]) { $q = & $parentOf $q }
            if ($null -eq $q) { return $true }
            $b = $el.TransformToAncestor($q).TransformBounds([System.Windows.Rect]::new(0, 0, $el.ActualWidth, $el.ActualHeight))
            return (($b.Top -ge -1.0 -and $b.Bottom -le ($q.ActualHeight + 1.0)) -or $b.Height -gt $q.ActualHeight)
        }
        # The stops that Tab (or Shift+Tab) reaches from an element, in order, until the walk is back where it began.
        $stops = {
            param($start, [int]$max = 80, [bool]$back = $false)
            $list = New-Object System.Collections.ArrayList
            [void]$start.Focus(); Wait-MspkiGuiIdle -Rounds 1
            $first = [System.Windows.Input.Keyboard]::FocusedElement
            $dir = $(if ($back) { [System.Windows.Input.FocusNavigationDirection]::Previous } else { [System.Windows.Input.FocusNavigationDirection]::Next })
            for ($i = 0; $i -lt $max; $i++) {
                $f = [System.Windows.Input.Keyboard]::FocusedElement
                if ($null -eq $f) { break }
                [void]$f.MoveFocus([System.Windows.Input.TraversalRequest]::new($dir))
                Wait-MspkiGuiIdle -Rounds 1
                $n = [System.Windows.Input.Keyboard]::FocusedElement
                if ($null -eq $n -or [object]::ReferenceEquals($n, $first)) { break }
                [void]$list.Add([pscustomobject]@{ Token = [string](& $token $n); Type = [string]$n.GetType().Name; Name = [string](& $nameOf $n)
                        Ring = [bool]($n -is [System.Windows.FrameworkElement] -and $null -ne $n.FocusVisualStyle); InView = [bool](& $inView $n) })
            }
            $list.ToArray()
        }
        # The same named element several times in a row (the lines of a list) is said once.
        $once = {
            param($tokens)
            $out = New-Object System.Collections.ArrayList; $last = ''
            foreach ($t in @($tokens)) { if ([string]$t -ne $last) { [void]$out.Add([string]$t); $last = [string]$t } }
            $out.ToArray()
        }

        # ---- 1. Run options --------------------------------------------------------------------------------------------------------
        Set-MspkiGuiTheme -Mode Light -Force; & $settle
        $r.Options = @(foreach ($case in @(@('standard', 1360.0, 860.0), @('minimum', [double]$minSize.Width, [double]$minSize.Height))) {
                & $size $case[1] $case[2]; & $tabOf $ui.TabSummary
                $ui.ExpOptions.IsExpanded = $true; & $settle
                $fwd = @(& $stops $ui.ExpOptions 16)
                $bwd = @(& $stops $ui.BtnOptionsClose 8 $true)
                [pscustomobject]@{ Where = [string]$case[0]; Forward = $fwd; Back = $bwd
                    ScrollIsStop = [bool]($null -ne $ui.OptionsScroll -and $ui.OptionsScroll.Focusable)
                    ScrollName = $(if ($null -ne $ui.OptionsScroll) { [string][System.Windows.Automation.AutomationProperties]::GetName($ui.OptionsScroll) } else { '' })
                    Scrolls = [bool]($null -ne $ui.OptionsScroll -and $ui.OptionsScroll.ScrollableHeight -gt 0) }
                $ui.ExpOptions.IsExpanded = $false; & $settle
            })
        & $mark 'run options walked'

        # ---- 2. Timeline -----------------------------------------------------------------------------------------------------------
        $rowsWait = { foreach ($n in 1..200) { & $settle; if ($ui.TlList.Items.Count -gt 0 -and $ui.TlList.IsVisible) { break }; Start-Sleep -Milliseconds 50 } }
        $timeline = {
            param([string]$where)
            $fwd = @(& $stops $ui.RbTlChain 40)
            $cut = New-Object System.Collections.ArrayList
            foreach ($s in $fwd) { [void]$cut.Add($s); if ($s.Token -eq 'TimelineHost') { break } }
            $tips = @($ui.TlNext.ItemsSource | ForEach-Object { [string]$_.Tip })
            $lines = @($cut | Where-Object { $_.Token -eq 'TlNext' })
            $backLegend = ''; $backMore = ''
            if ($ui.BtnTlLegend.IsVisible) { $b = @(& $stops $ui.BtnTlLegend 1 $true); if ($b.Count -gt 0) { $backLegend = [string]$b[0].Token } }
            if ($ui.BtnTlNextMore.IsVisible) { $b = @(& $stops $ui.BtnTlNextMore 1 $true); if ($b.Count -gt 0) { $backMore = [string]$b[0].Token } }
            [pscustomobject]@{ Where = $where; Short = [string]$win.FindName('RootBorder').Tag; Order = @(& $once @($cut | ForEach-Object { $_.Token }))
                Lines = $lines.Count; LinesInSource = $tips.Count
                LineNamesNotTheWholeLine = @($lines | Where-Object { $tips -notcontains [string]$_.Name } | ForEach-Object { [string]$_.Name })
                New = @($cut | Where-Object { $_.Token -in @('TlNext', 'BtnTlNextMore', 'BtnTlLegend') })
                MoreName = [string](& $nameOf $ui.BtnTlNextMore); LegendName = [string](& $nameOf $ui.BtnTlLegend)
                BackFromLegend = $backLegend; BackFromMore = $backMore }
        }
        $tlAt = {
            param([string]$where, [double]$w, [double]$h)
            & $size $w $h; & $tabOf $ui.TabTimeline
            $ui.RbTlCerts.IsChecked = $true; foreach ($n in 1..6) { & $settle; Start-Sleep -Milliseconds 40 }; & $rowsWait; $win.UpdateLayout()
            if ($ui.TlList.SelectedIndex -lt 0) { $ui.TlList.SelectedIndex = 0; & $settle }
        }
        $tl = New-Object System.Collections.ArrayList
        & $tlAt 'standard' 1360.0 860.0
        [void]$tl.Add((& $timeline 'standard'))
        & $tlAt 'minimum' ([double]$minSize.Width) ([double]$minSize.Height)
        [void]$tl.Add((& $timeline 'minimum'))
        if ($ui.BtnTlNextMore.IsVisible) { $ui.BtnTlNextMore.IsChecked = $true; & $settle; [void]$tl.Add((& $timeline 'minimum, all lines')); $ui.BtnTlNextMore.IsChecked = $false; & $settle }
        if ($ui.BtnTlLegend.IsVisible) { $ui.BtnTlLegend.IsChecked = $true; & $settle; [void]$tl.Add((& $timeline 'minimum, legend open')); $ui.BtnTlLegend.IsChecked = $false; & $settle }
        $r.Timeline = $tl.ToArray()
        & $mark 'timeline walked'

        # ---- 3. Hierarchy ----------------------------------------------------------------------------------------------------------
        & $size 1360.0 860.0; & $tabOf $ui.TabPki
        Set-MspkiGuiPkiView -Mode Hierarchy; & $settle
        $r.Hierarchy = @(foreach ($it in @($ui.PkiHierList.Items)) {
                if ($null -eq $it -or $null -eq $it.PSObject.Properties['RightsText']) { continue }
                $c = $ui.PkiHierList.ItemContainerGenerator.ContainerFromItem($it)
                if ($null -eq $c) { $ui.PkiHierList.ScrollIntoView($it); & $settle; $c = $ui.PkiHierList.ItemContainerGenerator.ContainerFromItem($it) }
                [pscustomobject]@{ Label = [string]$it.Label; HasRights = [bool]$it.HasRights; RightsText = [string]$it.RightsText; Name = $(if ($null -ne $c) { [string](& $nameOf $c) } else { '' }) }
            })
        & $mark 'hierarchy read'

        # ---- 4. The focus ring and the selected row, per palette -------------------------------------------------------------------
        $colOf = { param([string]$key) $b = $win.TryFindResource($key); if ($b -is [System.Windows.Media.SolidColorBrush]) { '#{0:X2}{1:X2}{2:X2}' -f $b.Color.R, $b.Color.G, $b.Color.B } else { '' } }
        $ratio = { param([string]$a, [string]$b) if ($a -and $b) { [math]::Round([double](Get-MspkiGuiContrastRatio -Foreground $a -Background $b), 2) } else { 0.0 } }
        $palette = {
            param([string]$name, [bool]$contrast)
            $c = @{}; foreach ($k in 'FocusRing', 'Card', 'Window', 'Select', 'GridAlt') { $c[$k] = [string](& $colOf ('B.' + $k)) }
            [pscustomobject]@{ Palette = $name; Contrast = $contrast; Colours = ('ring {0}, card {1}, window {2}, selected {3}' -f $c.FocusRing, $c.Card, $c.Window, $c.Select)
                RingOnCard = (& $ratio $c.FocusRing $c.Card); RingOnWindow = (& $ratio $c.FocusRing $c.Window); RingOnSelected = (& $ratio $c.FocusRing $c.Select)
                SelectedOnCard = (& $ratio $c.Select $c.Card); SelectedOnAlt = (& $ratio $c.Select $c.GridAlt) }
        }
        $pal = New-Object System.Collections.ArrayList
        foreach ($mode in 'Light', 'Dark') { Set-MspkiGuiTheme -Mode $mode -Force; & $settle; [void]$pal.Add((& $palette $mode $false)) }
        foreach ($name in @($script:MspkiGuiContrastThemes.Keys | Sort-Object)) {
            Set-MspkiGuiPalette -Window $win -Theme HighContrast -Colors $script:MspkiGuiContrastThemes[$name]; & $settle
            [void]$pal.Add((& $palette ('Contrast ' + [string]$name) $true))
        }
        $r.Palettes = $pal.ToArray()
        Set-MspkiGuiTheme -Mode Light -Force; & $settle
        & $mark 'palettes measured'

        # ---- 5. A result shown in steps: the keyboard stays where it was, the order is the same --------------------------------------
        & $size 1360.0 860.0; & $tabOf $ui.TabSummary
        # (Not compared: the read-only bar of a file from disk, the notice that offers the tour, and "Open report", which the run
        # shown here does not have.)
        $skip = @('BtnReadOnlyRun', 'ToastHost', 'BtnOpenReport')
        $r.OverviewOnePiece = @(@(& $stops $ui.BtnRun 120) | Where-Object { $skip -notcontains $_.Token } | ForEach-Object { $_.Token })
        [void]$ui.BtnOpenFolder.Focus(); Wait-MspkiGuiIdle -Rounds 1
        $r.FocusBeforeShow = [string](& $token ([System.Windows.Input.Keyboard]::FocusedElement))
        $d = Read-MspkiGuiResults -Path $results
        Show-MspkiGuiRunResult -Result ([pscustomobject]@{ RunInfo = $d.RunInfo; Inventory = $d.Inventory; Findings = @($d.Findings); ExitCode = $d.ExitCode; OutputFolder = (Split-Path -Parent $results); ResultsPath = $results; ReportPath = '' }) -Defer
        foreach ($n in 1..200) { & $settle; if ([int]$g.ShowGeneration -gt 0 -and [int]$g.ShowDone -eq [int]$g.ShowGeneration) { break }; Start-Sleep -Milliseconds 50 }
        & $settle
        $r.ShowSteps = @(@($g.StageSteps) | ForEach-Object { ([string]$_ -split ':')[0] } | Where-Object { $_ -like 'Overview*' })
        $r.FocusAfterShow = [string](& $token ([System.Windows.Input.Keyboard]::FocusedElement))
        $r.OverviewInSteps = @(@(& $stops $ui.BtnRun 120) | Where-Object { $skip -notcontains $_.Token } | ForEach-Object { $_.Token })
        & $mark 'shown in steps'

        $win.Close(); try { Stop-MspkiGuiWatchCheck } catch { $null = $_ }
        Wait-MspkiGuiIdle -Rounds 2
        [pscustomobject]$r
    }.ToString()

    $script:R = Invoke-Gui9Sta -Arguments @($script:GuiFolder, $script:ModulePath, $runFile, (Join-Path $TestDrive 'out')) -Script ($script:Gui9Open + "`n" + $body) | Select-Object -Last 1
    Save-Gui9Dump -Name 'Gui9.Access' -Value $script:R
    $script:Nine = @('TxtTimeout', 'ChkSkipNetwork', 'ChkProxy', 'ChkNdesAdmin', 'ChkIssued', 'BtnThresholds', 'TxtOutput', 'BtnOptionsRun', 'BtnOptionsClose')
    $script:OptionsAt = { param([string]$where) @($script:R.Options | Where-Object { $_.Where -eq $where })[0] }
    $script:TimelineAt = { param([string]$where) @($script:R.Timeline | Where-Object { $_.Where -eq $where })[0] }
    # The nine stops of the run options, as the walk met them.
    $script:NineOf = { param($o) $i = [array]::IndexOf(@($o.Forward | ForEach-Object { $_.Token }), 'TxtTimeout'); if ($i -lt 0) { @() } else { @($o.Forward | Select-Object -Skip $i -First 9) } }
}

Describe 'GUI-9 item 8: the run options by keyboard' {
    It 'walks the nine stops in reading order with Tab, at the <_> size' -ForEach @('standard', 'minimum') {
        $o = & $script:OptionsAt $_
        (@(& $script:NineOf $o | ForEach-Object { $_.Token }) -join ' ') | Should -Be ($script:Nine -join ' ')
    }
    It 'walks them back in the same order with Shift+Tab, at the <_> size' -ForEach @('standard', 'minimum') {
        $o = & $script:OptionsAt $_
        (@($o.Back | Select-Object -First 8 | ForEach-Object { $_.Token }) -join ' ') | Should -Be ((@($script:Nine[7..0])) -join ' ')
    }
    It 'shows each stop when the keyboard reaches it, with a focus mark and a name, at the <_> size' -ForEach @('standard', 'minimum') {
        $o = & $script:OptionsAt $_
        $nine = @(& $script:NineOf $o)
        $nine.Count | Should -Be 9
        (@($nine | Where-Object { -not $_.InView } | ForEach-Object { $_.Token }) -join ', ') | Should -Be ''
        # A box shows the keyboard's place with its own line and caret; every other stop has the focus ring.
        (@($nine | Where-Object { -not $_.Ring -and $_.Type -ne 'TextBox' } | ForEach-Object { $_.Token }) -join ', ') | Should -Be ''
        (@($nine | Where-Object { -not ([string]$_.Name).Trim() } | ForEach-Object { $_.Token }) -join ', ') | Should -Be ''
    }
    It 'scrolls the options in the minimum window, and the scrolling list itself is no stop but has a name' {
        (& $script:OptionsAt 'minimum').Scrolls | Should -BeTrue
        foreach ($o in $script:R.Options) { $o.ScrollIsStop | Should -BeFalse -Because $o.Where; $o.ScrollName | Should -Not -BeNullOrEmpty -Because $o.Where }
    }
}

Describe 'GUI-9 item 8: the Timeline by keyboard' {
    It 'at the standard size: three lines that run out first, then the rows; no button that is not on show is a stop' {
        $t = & $script:TimelineAt 'standard'
        $t.Short | Should -Not -Be 'Short'
        $t.Lines | Should -Be $t.LinesInSource
        $t.Order | Should -Not -Contain 'BtnTlNextMore'
        $t.Order | Should -Not -Contain 'BtnTlLegend'
        [array]::IndexOf($t.Order, 'TlNext') | Should -BeLessThan ([array]::IndexOf($t.Order, 'TlList'))
    }
    It 'in a short window: the first line, then "Show all", then the rows, then "Legend", then the details' {
        $t = & $script:TimelineAt 'minimum'
        $t.Short | Should -Be 'Short'
        $t.Lines | Should -Be 1
        $want = @('TlNext', 'BtnTlNextMore', 'TlList', 'BtnTlLegend', 'TimelineHost')
        (@($t.Order | Where-Object { $want -contains $_ }) -join ' ') | Should -Be ($want -join ' ')
        $t.BackFromMore | Should -Be 'TlNext'
        $t.BackFromLegend | Should -Be 'TlList'
    }
    It 'with all lines on show: every line, then the button that hides them again' {
        $t = & $script:TimelineAt 'minimum, all lines'
        $t.Lines | Should -Be $t.LinesInSource
        $t.Lines | Should -BeGreaterThan 1
        $want = @('TlNext', 'BtnTlNextMore', 'TlList', 'BtnTlLegend', 'TimelineHost')
        (@($t.Order | Where-Object { $want -contains $_ }) -join ' ') | Should -Be ($want -join ' ')
        $t.BackFromMore | Should -Be 'TlNext'
    }
    It 'names each line by the whole line, and the two buttons by what they do now' {
        foreach ($t in $script:R.Timeline) { ($t.LineNamesNotTheWholeLine -join ' | ') | Should -Be '' -Because $t.Where }
        (& $script:TimelineAt 'minimum').MoreName | Should -Match '^Show all \d+ that run out first$'
        (& $script:TimelineAt 'minimum, all lines').MoreName | Should -Be 'Show only the first that runs out'
        (& $script:TimelineAt 'minimum').LegendName | Should -Be 'Show the legend of the timeline'
        (& $script:TimelineAt 'minimum, legend open').LegendName | Should -Be 'Hide the legend of the timeline'
    }
    It 'gives every new stop a focus ring and shows it when the keyboard reaches it' {
        foreach ($t in $script:R.Timeline) {
            (@($t.New | Where-Object { -not $_.Ring } | ForEach-Object { $_.Token }) -join ', ') | Should -Be '' -Because $t.Where
            (@($t.New | Where-Object { -not $_.InView } | ForEach-Object { $_.Token }) -join ', ') | Should -Be '' -Because $t.Where
        }
    }
}

Describe 'GUI-9 item 8: the Hierarchy to a screen reader' {
    It 'has CAs whose settings were not read, and CAs that were' {
        @($script:R.Hierarchy | Where-Object { $_.HasRights }).Count | Should -BeGreaterThan 0
        @($script:R.Hierarchy).Count | Should -BeGreaterThan 1
    }
    It 'says the CA name in every row, and for a CA that was not read the exact right and where' {
        foreach ($h in $script:R.Hierarchy) {
            $h.Name | Should -Match ([regex]::Escape($h.Label)) -Because $h.Label
            if ($h.HasRights) {
                $h.RightsText | Should -Match ' on ' -Because $h.Label
                $h.Name | Should -Match ([regex]::Escape($h.RightsText)) -Because $h.Label
            }
        }
    }
}

Describe 'GUI-9 item 8: the focus ring and the selected row in every palette' {
    It 'measured the light and the dark palette and the four contrast themes Windows ships' {
        @($script:R.Palettes).Count | Should -Be 6
        @($script:R.Palettes | Where-Object { $_.Contrast }).Count | Should -Be 4
    }
    It 'draws the focus ring with 3:1 or more against a card and the window, where the buttons stand (<_>)' -ForEach @(0..5) {
        $p = @($script:R.Palettes)[$_]
        $p.RingOnCard | Should -BeGreaterOrEqual 3 -Because ($p.Palette + ': ' + $p.Colours)
        $p.RingOnWindow | Should -BeGreaterOrEqual 3 -Because ($p.Palette + ': ' + $p.Colours)
    }
    It 'in the light and the dark palette the ring also stands out on a selected row' {
        # In a Windows contrast theme the ring on a selected row is the text colour on the highlight (measured 1.4:1 to 1.9:1, the
        # same as before GUI-9): there the highlight itself marks the keyboard's row (the next test).
        foreach ($p in @($script:R.Palettes | Where-Object { -not $_.Contrast })) { $p.RingOnSelected | Should -BeGreaterOrEqual 3 -Because ($p.Palette + ': ' + $p.Colours) }
    }
    It 'in a contrast theme the selected row stands out from the rows around it with 3:1 or more' {
        foreach ($p in @($script:R.Palettes | Where-Object { $_.Contrast })) {
            $p.SelectedOnCard | Should -BeGreaterOrEqual 3 -Because ($p.Palette + ': ' + $p.Colours)
            $p.SelectedOnAlt | Should -BeGreaterOrEqual 3 -Because ($p.Palette + ': ' + $p.Colours)
        }
    }
}

Describe 'GUI-9 item 8: a result shown in steps and the keyboard' {
    It 'showed the result in steps' {
        ($script:R.ShowSteps -join ' ') | Should -Be 'Overview Overview/score Overview/mission Overview/offer Overview/finish'
    }
    It 'leaves the keyboard on the button it was on' {
        $script:R.FocusBeforeShow | Should -Be 'BtnOpenFolder'
        $script:R.FocusAfterShow | Should -Be 'BtnOpenFolder'
    }
    It 'gives the Overview the same Tab order as a result shown in one piece' {
        @($script:R.OverviewOnePiece).Count | Should -BeGreaterThan 30
        ($script:R.OverviewInSteps -join ' ') | Should -Be ($script:R.OverviewOnePiece -join ' ')
    }
}
