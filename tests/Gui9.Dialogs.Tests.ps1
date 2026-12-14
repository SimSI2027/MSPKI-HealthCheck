# GUI-9 item 4 (CHECK-3B C3B-06; rubric line A10): at the minimum height the run options keep "Run with these options" and "Close"
# fully on show: the options scroll above a fixed row of buttons. And the same for every dialog of the window (the three sheets, the
# fix-script screen with a repair and with a removal script, the command palette, the four stops of the tour): its buttons are
# whole at the minimum size (1080 x 600), at 1280 x 672 (a 1920 x 1080 screen at 150 %, maximised) and at 1280 x 720.
# The real window, off-screen. "Whole" means: on show, inside the window, and cut by nothing above it.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    . (Join-Path $PSScriptRoot 'Gui9.Shared.ps1')
    $script:GuiFolder = Join-Path $script:RepoRoot 'src\Gui'

    # A live run with one repair script and one removal script (the same test data as tests\Gui2.FixWindow.Tests.ps1).
    $withScripts = {
        param($doc)
        $extra = & (Get-Module MspkiHealthCheck) {
            $common = @{ Sources = @('Test'); Confidence = 'Confirmed'; Stage = 'Analysis'; Evidence = @('Test data (example names).') }
            $one = New-MspkiFinding @common -Category 'CA' -Target 'Example-Sub-CA2' -RelatedCA 'Example-Sub-CA2' -Status 'Fail' -StatusCode 'SERVICE_STOPPED' -Message 'Certificate Services on sub-ca02.corp.example.test is stopped.'
            Add-MspkiConfirmedCause -Finding $one -Cause 'ca-service-stopped' -Evidence 'The state of Certificate Services was read on the CA host sub-ca02.corp.example.test in this run: Stopped.'
            $rm = New-MspkiFinding @common -Category 'Hierarchy' -Target '0A1B2C3D4E5F60718293A4B5C6D7E8F901234567' -RelatedCA 'Example Issuing CA 01' -Status 'Warning' -StatusCode 'CONFIG_MISMATCH' -Message 'A certificate with the name of Example Issuing CA 01 (valid to 2027-01-01) that the CA itself does not list is in NTAuth but not in the AIA container: a leftover of an earlier installation that is still trusted for logon.'
            $proof = Get-MspkiCaRetirementProof -Kind InstallationRetired -Subject 'Example Issuing CA 01' -CaAnswered $true -CaListsCertificate $false -InAia $false -Thumbprint '0A1B2C3D4E5F60718293A4B5C6D7E8F901234567'
            Add-MspkiConfirmedCause -Finding $rm -Cause 'ca-installation-retired' -Evidence $proof.Evidence -Proof $proof
            $n = 0
            foreach ($f in @($one, $rm)) { $n++; $f.Id = 'F95{0:00}' -f $n; $f | Add-Member -NotePropertyName EntityIds -NotePropertyValue @() -Force }
            [void](Set-MspkiFindingKey -Findings @($one, $rm))
            @($one, $rm)
        }
        $doc.Findings = @($doc.Findings) + @($extra)
    }
    $runFile = New-Gui9EstateFile -Folder (Join-Path $TestDrive 'out\estate') -Change $withScripts

    $body = {
        $r = [ordered]@{}
        $minSize = Get-MspkiGuiSnapshotMinimumSize -Window $win
        $size = { param([double]$w, [double]$h) Set-MspkiGuiSnapshotLayout -Window $win -Width $w -Height $h; & $settle }
        $root = $win.Content
        # '' when the element is whole; otherwise why it is not.
        $wholeOf = {
            param($el)
            if ($null -eq $el) { return 'missing' }
            if (-not $el.IsVisible) { return 'not on show' }
            $rect = [System.Windows.Rect]::new(0, 0, $el.ActualWidth, $el.ActualHeight)
            $v = [System.Windows.Media.VisualTreeHelper]::GetParent($el)
            while ($null -ne $v -and -not [object]::ReferenceEquals($v, $root)) {
                $clip = [System.Windows.Media.VisualTreeHelper]::GetClip($v)
                if ($null -ne $clip) {
                    $b = $el.TransformToAncestor($v).TransformBounds($rect); $cb = $clip.Bounds
                    $over = [math]::Max([math]::Max($b.Right - $cb.Right, $cb.Left - $b.Left), [math]::Max($b.Bottom - $cb.Bottom, $cb.Top - $b.Top))
                    if ($over -gt 0.6) { return ('{0:N0} px cut off by {1} {2}' -f $over, $v.GetType().Name, [string]$v.Name).Trim() }
                }
                $v = [System.Windows.Media.VisualTreeHelper]::GetParent($v)
            }
            $b = $el.TransformToAncestor($root).TransformBounds($rect)
            $out = [math]::Max([math]::Max($b.Right - $root.ActualWidth, -$b.Left), [math]::Max($b.Bottom - $root.ActualHeight, -$b.Top))
            if ($out -gt 0.6) { return ('{0:N0} px outside the window' -f $out) }
            ''
        }
        $insideOf = { param($el, $scroll) $p = $el; while ($null -ne $p) { if ([object]::ReferenceEquals($p, $scroll)) { return $true }; $p = [System.Windows.Media.VisualTreeHelper]::GetParent($p) }; $false }
        $buttonsOf = {
            param([string]$dialog, [string[]]$names)
            foreach ($n in $names) {
                $b = $ui[$n]
                if ($null -ne $b -and $b.Visibility -ne 'Visible') { continue }   # a button the dialog does not use now
                $why = & $wholeOf $b
                if ($why) { '{0}: {1} is {2}' -f $dialog, $n, $why }
            }
        }
        $sizes = @(@('min', $minSize.Width, $minSize.Height), @('w150', 1280, 672), @('s150', 1280, 720))
        Set-MspkiGuiTheme -Mode Light -Force; & $settle

        # ---- the run options ---------------------------------------------------------------------------------------------------------
        $r.Options = New-Object System.Collections.ArrayList
        foreach ($sz in ($sizes + , @('fhd', 1920, 1080))) {
            & $size $sz[1] $sz[2]
            Select-MspkiGuiTab -Index 0; & $settle
            $ui.ExpOptions.IsExpanded = $true; & $settle; $win.UpdateLayout()
            $scroll = $ui.OptionsScroll
            # REL-2D (C3C-10): the read-only bar of an open results file keeps its place under the options.
            $bar = $ui.ReadOnlyBar; $ui.ExpOptions.IsExpanded = $false; & $settle; $win.UpdateLayout(); $barClosed = [double]$bar.ActualHeight
            $ui.ExpOptions.IsExpanded = $true; & $settle; $win.UpdateLayout()
            $barWhy = & $wholeOf $bar; $barOpen = [double]$bar.ActualHeight
            $barTop = [double]$bar.TranslatePoint((New-Object System.Windows.Point(0, 0)), $root).Y; $optTop = [double]$ui.ExpOptions.TranslatePoint((New-Object System.Windows.Point(0, 0)), $root).Y
            $bad = @(& $buttonsOf 'run options' @('BtnOptionsRun', 'BtnOptionsClose'))
            $before = $cutHard.Count
            & $cutAudit ('{0} Light run-options' -f $sz[0]) $ui.ExpOptions
            # Every option can be brought on show with the scroll bar (the last one is the output folder).
            $reach = ''
            if ($null -ne $scroll) { $scroll.ScrollToBottom(); & $settle; $reach = & $wholeOf $ui.TxtOutput; $badAfter = @(& $buttonsOf 'run options, scrolled to the end' @('BtnOptionsRun', 'BtnOptionsClose')); $scroll.ScrollToTop(); & $settle } else { $reach = & $wholeOf $ui.TxtOutput; $badAfter = @() }
            $status = $ui.StatusIcon
            [void]$r.Options.Add([pscustomobject]@{ Size = $sz[0]; Bar = [string]$barWhy; BarClosed = $barClosed; BarOpen = $barOpen; BarBelow = ($barTop -gt $optTop); BarRun = [string](& $wholeOf $ui.BtnReadOnlyRun); Bad = @($bad) + @($badAfter); HasScroll = [bool]($null -ne $scroll)
                    Scrolls = [bool]($null -ne $scroll -and $scroll.ScrollableHeight -gt 0.5)
                    ButtonsFixed = [bool]($null -ne $scroll -and -not (& $insideOf $ui.BtnOptionsRun $scroll) -and -not (& $insideOf $ui.BtnOptionsClose $scroll))
                    LastOptionReached = [string]$reach; StatusBar = $(if ($null -ne $status) { [string](& $wholeOf $status) } else { '' })
                    TabStops = [bool]($ui.BtnOptionsRun.IsTabStop -and $ui.BtnOptionsClose.IsTabStop -and $ui.TxtTimeout.IsTabStop)
                    Hard = @($cutHard | Select-Object -Skip $before) })
            $ui.ExpOptions.IsExpanded = $false; & $settle
        }
        # Keyboard: Tab from the last option goes to the buttons; a focused option is scrolled into view.
        & $size $minSize.Width $minSize.Height
        $ui.ExpOptions.IsExpanded = $true; & $settle
        [void]$ui.TxtOutput.Focus(); & $settle
        $r.FocusBringsIntoView = [string](& $wholeOf $ui.TxtOutput)
        $next = $ui.TxtOutput.PredictFocus([System.Windows.Input.FocusNavigationDirection]::Down)
        $moved = $ui.TxtOutput.MoveFocus((New-Object System.Windows.Input.TraversalRequest([System.Windows.Input.FocusNavigationDirection]::Next))); & $settle
        $r.TabAfterLastOption = [string]([System.Windows.Input.Keyboard]::FocusedElement).Name
        [void]$ui.BtnOptionsClose.Focus(); [void]$ui.BtnOptionsClose.MoveFocus((New-Object System.Windows.Input.TraversalRequest([System.Windows.Input.FocusNavigationDirection]::Next))); & $settle
        $r.TabAfterClose = [string]([System.Windows.Input.Keyboard]::FocusedElement).Name
        $ui.ExpOptions.IsExpanded = $false; & $settle

        # ---- the three sheets, the palette, the tour ---------------------------------------------------------------------------------------
        $r.Dialogs = New-Object System.Collections.ArrayList
        $seen = New-Object System.Collections.ArrayList
        $sheetButtons = @('BtnSheetClose', 'BtnSheetPrimary', 'BtnSheetSecond', 'BtnSheetCopy', 'BtnSheetDone')
        foreach ($sz in $sizes) {
            & $size $sz[1] $sz[2]
            Select-MspkiGuiTab -Index 0; & $settle
            if (Open-MspkiGuiRightsSheet) { & $settle; [void]$seen.Add($sz[0] + ' rights'); foreach ($x in @(& $buttonsOf ($sz[0] + ' rights sheet') $sheetButtons)) { [void]$r.Dialogs.Add($x) }; [void](Close-MspkiGuiSheet); & $settle }
            [void](Open-MspkiGuiThresholdSheet); & $settle
            if ($ui.SheetLayer.Visibility -eq 'Visible') { [void]$seen.Add($sz[0] + ' thresholds'); foreach ($x in @(& $buttonsOf ($sz[0] + ' thresholds sheet') $sheetButtons)) { [void]$r.Dialogs.Add($x) }; [void](Close-MspkiGuiSheet); & $settle }
            foreach ($tp in @($g.Data.Inventory.CACertificates | ForEach-Object { [string]$_.Thumbprint } | Where-Object { $_ })) {
                if (Open-MspkiGuiCaCertSheet -Thumbprint $tp) { & $settle; [void]$seen.Add($sz[0] + ' certificate'); foreach ($x in @(& $buttonsOf ($sz[0] + ' certificate sheet') $sheetButtons)) { [void]$r.Dialogs.Add($x) }; [void](Close-MspkiGuiSheet); & $settle; break }
            }
            Open-MspkiGuiPalette; & $settle
            [void]$seen.Add($sz[0] + ' palette')
            foreach ($x in @(& $buttonsOf ($sz[0] + ' palette') @('PaletteText', 'PaletteCard'))) { [void]$r.Dialogs.Add($x) }
            Close-MspkiGuiPalette -NoReturn; & $settle
            Start-MspkiGuiTour; & $settle
            if ($ui.TourLayer.Visibility -eq 'Visible') {
                foreach ($stop in 1..@($g.TourStops).Count) {
                    [void]$seen.Add(('{0} tour {1}' -f $sz[0], $stop))
                    foreach ($x in @(& $buttonsOf ('{0} tour stop {1}' -f $sz[0], $stop) @('BtnTourSkip', 'BtnTourBack', 'BtnTourNext', 'TourCard'))) { [void]$r.Dialogs.Add($x) }
                    if ($stop -lt @($g.TourStops).Count) { Step-MspkiGuiTour -By 1; & $settle }
                }
                Stop-MspkiGuiTour; & $settle
            }
        }

        # ---- the fix-script screen, in a live run: a repair script, then a removal script (locked, then confirmed) --------------------------
        & (Get-Module MspkiHealthCheck) { foreach ($e in @(Get-MspkiFixScriptCatalog)) { if ([string]$e.Id -eq 'RP-04') { $e['State'] = 'Offerable' } } }
        $d = Read-MspkiGuiResults -Path $results
        Show-MspkiGuiRunResult -Result ([pscustomobject]@{ RunInfo = $d.RunInfo; Inventory = $d.Inventory; Findings = @($d.Findings); ExitCode = $d.ExitCode; OutputFolder = (Split-Path -Parent $results); ResultsPath = $results; ReportPath = '' })
        & $settle
        $fid = ''; $rid = ''
        foreach ($n in 1..100) {
            $ids = @($g.FixMap.Keys | Sort-Object | Where-Object { [int]$g.FixMap[$_] -eq 1 })
            $fid = [string](@($ids | Where-Object { -not [bool]@($g.FixStates[$_].Views)[0].IsRemoval }) | Select-Object -First 1)
            $rid = [string](@($ids | Where-Object { [bool]@($g.FixStates[$_].Views)[0].IsRemoval }) | Select-Object -First 1)
            if ($fid -and $rid) { break }; & $settle; Start-Sleep -Milliseconds 50
        }
        $r.FixId = $fid; $r.RemovalId = $rid
        $fixButtons = @('BtnFixClose', 'BtnFixCopy', 'BtnFixCopyVerify', 'BtnFixCopyUndo', 'BtnFixSave')
        foreach ($sz in $sizes) {
            & $size $sz[1] $sz[2]
            foreach ($id in @($fid, $rid) | Where-Object { $_ }) {
                $finding = @($g.Data.Findings | Where-Object { [string]$_.Id -eq $id })[0]
                if ($null -ne $finding -and (Open-MspkiGuiFixSheet -Finding $finding)) {
                    & $settle
                    $what = $(if ($id -eq $rid) { 'removal script' } else { 'fix script' })
                    [void]$seen.Add($sz[0] + ' ' + $what)
                    foreach ($x in @(& $buttonsOf ($sz[0] + ' ' + $what) $fixButtons)) { [void]$r.Dialogs.Add($x) }
                    [void](Close-MspkiGuiFixSheet); & $settle
                }
            }
        }
        $r.Seen = $seen.ToArray()
        $win.Close(); Stop-MspkiGuiWatchCheck
        [pscustomobject]$r
    }.ToString()
    $script:R = Invoke-Gui9Sta -Arguments @($script:GuiFolder, $script:ModulePath, $runFile, (Join-Path $TestDrive 'out')) -Script ($script:Gui9Open + "`n" + $script:Gui9Measure + "`n" + $script:Gui9CutAudit + "`n" + $body) | Select-Object -Last 1
    Save-Gui9Dump -Name 'Gui9.Dialogs' -Value $script:R
}

Describe 'GUI-9 item 4: the run options keep their buttons on show' {
    It 'at <_> "Run with these options" and "Close" are whole, before and after scrolling to the last option' -ForEach @('min', 'w150', 's150', 'fhd') {
        $want = [string]$_
        $at = @($script:R.Options | Where-Object { $_.Size -eq $want })[0]
        (@($at.Bad) -join "`n") | Should -Be ''
    }
    It 'at <_> the options scroll above a fixed row of buttons, and every option can be reached' -ForEach @('min', 'w150', 's150') {
        $want = [string]$_
        $at = @($script:R.Options | Where-Object { $_.Size -eq $want })[0]
        $at.HasScroll | Should -BeTrue
        $at.ButtonsFixed | Should -BeTrue -Because 'the buttons are not inside the part that scrolls'
        $at.LastOptionReached | Should -Be '' -Because 'the output folder, the last option, comes on show at the end of the scroll bar'
        $at.StatusBar | Should -Be ''
        (@($at.Hard) -join "`n") | Should -Be ''
    }
    It 'at <_> the read-only bar of an open results file is as high as with the options closed, whole, and under the options (REL-2D, C3C-10)' -ForEach @('min', 'w150', 's150', 'fhd') {
        $want = [string]$_
        $at = @($script:R.Options | Where-Object { $_.Size -eq $want })[0]
        $at.BarClosed | Should -BeGreaterThan 20 -Because 'a results file is open'
        $at.Bar | Should -Be ''; $at.BarRun | Should -Be ''
        [math]::Abs($at.BarOpen - $at.BarClosed) | Should -BeLessThan 0.6
        $at.BarBelow | Should -BeTrue
    }
    It 'keyboard: after the options Tab goes to the bar''s "Run the check now", as before' { $script:R.TabAfterClose | Should -Be 'BtnReadOnlyRun' }
    It 'at the minimum height there is something to scroll; at 1920 x 1080 there is not' {
        @($script:R.Options | Where-Object { $_.Size -eq 'min' })[0].Scrolls | Should -BeTrue
        @($script:R.Options | Where-Object { $_.Size -eq 'fhd' })[0].Scrolls | Should -BeFalse
    }
    It 'keyboard: an option that takes the focus is scrolled into view, and Tab after the last option reaches the Run button' {
        $script:R.FocusBringsIntoView | Should -Be ''
        $script:R.TabAfterLastOption | Should -Be 'BtnOptionsRun'
        foreach ($at in @($script:R.Options)) { $at.TabStops | Should -BeTrue }
    }
}

Describe 'GUI-9 item 4: every dialog keeps its buttons on show at the minimum height and at 150 %' {
    It 'looked at the sheets, the palette, the tour and the fix-script screen at each size' {
        foreach ($sz in 'min', 'w150', 's150') {
            foreach ($d in 'rights', 'thresholds', 'certificate', 'palette', 'tour 1', 'tour 4', 'fix script', 'removal script') { $script:R.Seen | Should -Contain ($sz + ' ' + $d) }
        }
    }
    It 'no button of a dialog is cut or outside the window' {
        (@($script:R.Dialogs) -join "`n") | Should -Be ''
    }
}
