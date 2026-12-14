# GUI-9 item 3, the named cases (CHECK-3B C3B-08 and the window part of C3B-10; rubric lines A3, A5, A10). The whole-window audit
# (tests\Gui9.CutText.Tests.ps1) looks at 20 places; the cases CHECK-3B named need a state those places do not hold, so each has its
# own check here, in the real window, off-screen:
#   1. Timeline, "Runs out first": the countdown ("Expires in 11 months") is never cut; a long name ends in an ellipsis instead.
#   2. Findings, the card of a removal script: the warning that you confirm in words wraps; it never ends in the middle of a word.
#   3. Timeline at the minimum height: more than one list row (the strip above and the legend below step aside in a short window).
#   4. The legends of the Timeline and of the two maps: no two marks differ by colour alone.
#   5. Quantum inventory without its "Found at" column: every row still says where it was found.
# And the pure column plans behind two findings of the audit.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    . (Join-Path $PSScriptRoot 'Gui9.Shared.ps1')
    $script:GuiFolder = Join-Path $script:RepoRoot 'src\Gui'
    . (Join-Path $script:GuiFolder 'GuiModel.ps1'); . (Join-Path $script:GuiFolder 'GuiView.ps1')

    # A finding with a removal script, as a live run holds it (the same test data as tests\Gui2.FixWindow.Tests.ps1).
    $withRemoval = {
        param($doc)
        $extra = & (Get-Module MspkiHealthCheck) {
            $common = @{ Sources = @('Test'); Confidence = 'Confirmed'; Stage = 'Analysis'; Evidence = @('Test data (example names).') }
            $rm = New-MspkiFinding @common -Category 'Hierarchy' -Target '0A1B2C3D4E5F60718293A4B5C6D7E8F901234567' -RelatedCA 'Example Issuing CA 01' -Status 'Warning' -StatusCode 'CONFIG_MISMATCH' -Message 'A certificate with the name of Example Issuing CA 01 (valid to 2027-01-01) that the CA itself does not list is in NTAuth but not in the AIA container: a leftover of an earlier installation that is still trusted for logon.'
            $proof = Get-MspkiCaRetirementProof -Kind InstallationRetired -Subject 'Example Issuing CA 01' -CaAnswered $true -CaListsCertificate $false -InAia $false -Thumbprint '0A1B2C3D4E5F60718293A4B5C6D7E8F901234567'
            Add-MspkiConfirmedCause -Finding $rm -Cause 'ca-installation-retired' -Evidence $proof.Evidence -Proof $proof
            $rm.Id = 'F9501'; $rm | Add-Member -NotePropertyName EntityIds -NotePropertyValue @() -Force
            [void](Set-MspkiFindingKey -Findings @($rm))
            @($rm)
        }
        $doc.Findings = @($doc.Findings) + @($extra)
    }
    $runFile = New-Gui9EstateFile -Folder (Join-Path $TestDrive 'out\estate') -Change $withRemoval

    $body = {
        $r = [ordered]@{}
        $minSize = Get-MspkiGuiSnapshotMinimumSize -Window $win
        $size = { param([double]$w, [double]$h) Set-MspkiGuiSnapshotLayout -Window $win -Width $w -Height $h; & $settle }
        $tabOf = { param($tab) Select-MspkiGuiTab -Index ([int]$ui.Tabs.Items.IndexOf($tab)); & $settle }
        $boxIn = { param($el, $in) $el.TransformToAncestor($in).TransformBounds([System.Windows.Rect]::new(0, 0, $el.ActualWidth, $el.ActualHeight)) }
        $textsOf = {
            param($root)
            $list = New-Object System.Collections.ArrayList; $st = New-Object System.Collections.Stack; $st.Push($root)
            while ($st.Count -gt 0) {
                $e = $st.Pop()
                if ($e -is [System.Windows.UIElement] -and -not $e.IsVisible) { continue }
                if ($e -is [System.Windows.Controls.TextBlock]) { [void]$list.Add($e) }
                if ($e -is [System.Windows.Media.Visual]) { for ($i = [System.Windows.Media.VisualTreeHelper]::GetChildrenCount($e) - 1; $i -ge 0; $i--) { $st.Push([System.Windows.Media.VisualTreeHelper]::GetChild($e, $i)) } }
            }
            $list.ToArray()
        }
        $rowsWait = { foreach ($n in 1..200) { & $settle; if ($ui.TlList.Items.Count -gt 0 -and $ui.TlList.IsVisible) { break }; Start-Sleep -Milliseconds 50 } }
        # The rows of a view come from a background worker: wait for them, then for the layout.
        $viewOf = { param([string]$mode) if ($mode -eq 'Crls') { $ui.RbTlCrls.IsChecked = $true } else { $ui.RbTlCerts.IsChecked = $true }; foreach ($n in 1..6) { & $settle; Start-Sleep -Milliseconds 40 }; & $rowsWait; $win.UpdateLayout() }

        # ---- 1. "Runs out first": the product's own lines, then three long ones in the product's own template ------------------------
        Set-MspkiGuiTheme -Mode Light -Force; & $settle
        & $size 1280 720
        & $tabOf $ui.TabTimeline; & $viewOf 'Certificates'
        $own = @($ui.TlNext.ItemsSource)
        $r.NextOwn = $own.Count
        $r.NextTipHoldsLine = @($own | Where-Object { -not (([string]$_.Tip).Contains([string]$_.Title) -and ([string]$_.Tip).Contains([string]$_.Text)) } | ForEach-Object { '{0} | {1}' -f $_.Title, $_.Tip })
        $long = @(
            [pscustomobject]@{ Title = 'web01.emea.corp.example.test · This computer · ends 3 Feb 2027'; Text = 'Expires in 54 days'; Tone = 'Good'; Glyph = $script:MspkiGuiToneGlyph['Good']; Tag = ''; Shown = $true; Tip = 'web01.emea.corp.example.test · This computer · ends 3 Feb 2027 · Expires in 54 days. Select to show it.' }
            [pscustomobject]@{ Title = 'Example Operations Signing · This computer'; Text = 'Expires in 11 months'; Tone = 'Good'; Glyph = $script:MspkiGuiToneGlyph['Good']; Tag = ''; Shown = $true; Tip = 'Example Operations Signing · This computer · Expires in 11 months. Select to show it.' }
            [pscustomobject]@{ Title = 'web01.emea.corp.example.test · This computer · ends 30 Nov 2027'; Text = 'Expires in 11 months'; Tone = 'Warn'; Glyph = $script:MspkiGuiToneGlyph['Warn']; Tag = ''; Shown = $true; Tip = 'web01.emea.corp.example.test · This computer · ends 30 Nov 2027 · Expires in 11 months. Select to show it.' })
        $ui.TlNext.ItemsSource = $long
        $r.Next = New-Object System.Collections.ArrayList
        foreach ($sz in @(@('s150', 1280, 720), @('min', $minSize.Width, $minSize.Height), @('fhd', 1920, 1080))) {
            & $size $sz[1] $sz[2]
            # In a short window the strip shows its first line until "Show all" is pressed: all three are judged here.
            if ($null -ne $ui.BtnTlNextMore -and $ui.BtnTlNextMore.IsVisible -and -not [bool]$ui.BtnTlNextMore.IsChecked) { $ui.BtnTlNextMore.IsChecked = $true; & $settle }
            $before = $cutHard.Count
            & $cutAudit ('{0} Light timeline-runs-out-first' -f $sz[0]) $ui.TlNextBar
            $due = @(& $textsOf $ui.TlNext | Where-Object { [string]$_.Text -like 'Expires in*' })
            $worst = 0.0
            foreach ($t in $due) { $b = & $boxIn $t $ui.TlNextBar; $over = $b.Right - ($ui.TlNextBar.ActualWidth - $ui.TlNextBar.Padding.Right); if ($over -gt $worst) { $worst = $over } }
            [void]$r.Next.Add([pscustomobject]@{ Size = $sz[0]; Due = $due.Count; DueOver = [math]::Round($worst, 1); Hard = @($cutHard | Select-Object -Skip $before) })
            if ($null -ne $ui.BtnTlNextMore -and [bool]$ui.BtnTlNextMore.IsChecked) { $ui.BtnTlNextMore.IsChecked = $false; & $settle }
        }
        & $viewOf 'Crls'; & $viewOf 'Certificates'   # the product's own lines again

        # ---- 3. the Timeline's list at the minimum height, and what stepped aside ---------------------------------------------------
        $r.Rows = New-Object System.Collections.ArrayList
        foreach ($sz in @(@('min', $minSize.Width, $minSize.Height), @('fhd', 1920, 1080))) {
            & $size $sz[1] $sz[2]
            foreach ($mode in 'Certificates', 'Crls') {
                & $viewOf $mode
                $ui.TlList.UpdateLayout()
                $whole = 0; $any = 0
                for ($i = 0; $i -lt $ui.TlList.Items.Count; $i++) {
                    $c = $ui.TlList.ItemContainerGenerator.ContainerFromIndex($i)
                    if ($null -eq $c -or -not $c.IsVisible) { continue }
                    $b = & $boxIn $c $ui.TlList
                    if ($b.Bottom -gt 0.5 -and $b.Top -lt $ui.TlList.ActualHeight - 0.5) { $any++ }
                    if ($b.Top -ge -0.5 -and $b.Bottom -le $ui.TlList.ActualHeight + 0.5) { $whole++ }
                }
                $nextShown = @(& $textsOf $ui.TlNext | Where-Object { [string]$_.FontWeight -eq 'SemiBold' -and [string]$_.FontFamily -notmatch 'Segoe (Fluent Icons|MDL2 Assets)' }).Count
                [void]$r.Rows.Add([pscustomobject]@{ Size = $sz[0]; Mode = $mode; ListHeight = [math]::Round($ui.TlList.ActualHeight); Whole = $whole; Any = $any; Items = [int]$ui.TlList.Items.Count
                        NextItems = @($ui.TlNext.ItemsSource).Count; NextShown = $nextShown
                        MoreVisible = [bool]($null -ne $ui.BtnTlNextMore -and $ui.BtnTlNextMore.IsVisible); MoreText = $(if ($null -ne $ui.BtnTlNextMore) { [string]([System.Windows.Automation.Peers.UIElementAutomationPeer]::CreatePeerForElement($ui.BtnTlNextMore)).GetName() } else { '' })
                        Empty = [bool]$ui.TlEmptyPanel.IsVisible; ToolbarHeight = [math]::Round($ui.FltTlSpan.Parent.ActualHeight); LegendVisible = [bool]$ui.TlLegend.IsVisible; LegendButton = [bool]($null -ne $ui.BtnTlLegend -and $ui.BtnTlLegend.IsVisible); Stats = [bool]$ui.TxtTlStats.IsVisible; AsOf = [bool]$ui.TxtTlAsOf.IsVisible -or [bool]($null -ne $ui.TxtTlAsOfTop -and $ui.TxtTlAsOfTop.IsVisible) })
            }
        }
        # In the short window the two buttons bring back what stepped aside (and the keyboard reaches them).
        & $size $minSize.Width $minSize.Height; & $viewOf 'Certificates'
        $r.Toggle = [ordered]@{ HasButtons = [bool]($null -ne $ui.BtnTlNextMore -and $null -ne $ui.BtnTlLegend) }
        if ($r.Toggle.HasButtons) {
            $r.Toggle.Focusable = [bool]($ui.BtnTlNextMore.Focusable -and $ui.BtnTlNextMore.IsTabStop -and $ui.BtnTlLegend.Focusable -and $ui.BtnTlLegend.IsTabStop)
            $ui.BtnTlNextMore.IsChecked = $true; & $settle
            $r.Toggle.NextShownOpen = @(& $textsOf $ui.TlNext | Where-Object { [string]$_.FontWeight -eq 'SemiBold' -and [string]$_.FontFamily -notmatch 'Segoe (Fluent Icons|MDL2 Assets)' }).Count
            $r.Toggle.MoreNameOpen = [string]([System.Windows.Automation.Peers.UIElementAutomationPeer]::CreatePeerForElement($ui.BtnTlNextMore)).GetName()
            $ui.BtnTlNextMore.IsChecked = $false; & $settle
            $ui.BtnTlLegend.IsChecked = $true; & $settle
            $r.Toggle.LegendOpen = [bool]$ui.TlLegend.IsVisible
            $r.Toggle.LegendNameOpen = [string]([System.Windows.Automation.Peers.UIElementAutomationPeer]::CreatePeerForElement($ui.BtnTlLegend)).GetName()
            $before = $cutHard.Count
            & $cutAudit 'min Light timeline-legend-open' $ui.TabTimeline.Content
            $r.Toggle.LegendOpenHard = @($cutHard | Select-Object -Skip $before)
            $ui.BtnTlLegend.IsChecked = $false; & $settle
            $r.Toggle.LegendClosed = [bool](-not $ui.TlLegend.IsVisible)
        }

        # ---- 4. the legends: the mark of every entry, as its shape and its sign (never its colour) --------------------------------------
        $r.Legends = New-Object System.Collections.ArrayList
        foreach ($legendName in 'TlLegend', 'MapLegend', 'MapPageLegend') {
            $legend = $ui[$legendName]
            $marks = New-Object System.Collections.ArrayList
            foreach ($entry in @($legend.Children)) {
                $shape = ''; $sign = ''; $word = ''
                $st = New-Object System.Collections.Queue; $st.Enqueue($entry)
                while ($st.Count -gt 0) {
                    $e = $st.Dequeue()
                    if ($e -is [System.Windows.Controls.TextBlock]) {
                        if ([string]$e.FontFamily -match 'Segoe (Fluent Icons|MDL2 Assets)') { $sign = 'U+{0:X4}' -f [int][char]([string]$e.Text)[0] } else { $word = [string]$e.Text }
                    }
                    elseif (($e -is [System.Windows.Shapes.Shape] -or $e -is [System.Windows.Controls.Border]) -and -not $shape -and -not [double]::IsNaN($e.Width)) {
                        $shape = '{0} {1}x{2}' -f $e.GetType().Name, $e.Width, $e.Height
                        if ($e -is [System.Windows.Controls.Border]) { $shape += ' r' + [string]$e.CornerRadius + ' b' + [string]$e.BorderThickness }
                    }
                    if ($e -is [System.Windows.DependencyObject]) { foreach ($k in [System.Windows.LogicalTreeHelper]::GetChildren($e)) { if ($k -is [System.Windows.DependencyObject]) { $st.Enqueue($k) } } }
                }
                [void]$marks.Add(('{0} | {1} {2}' -f $word, $shape, $sign).Trim())
            }
            $sigs = @($marks | ForEach-Object { ($_ -split ' \| ', 2)[1] })
            [void]$r.Legends.Add([pscustomobject]@{ Name = $legendName; Entries = $marks.Count; Alike = @($sigs | Group-Object | Where-Object { $_.Count -gt 1 } | ForEach-Object { '{0} x {1}' -f $_.Count, $_.Name }); Marks = $marks.ToArray() })
        }

        # ---- 5. the Quantum inventory with and without its "Found at" column ----------------------------------------------------------
        $r.Quantum = New-Object System.Collections.ArrayList
        & $tabOf $ui.TabQuantum
        foreach ($sz in @(@('min', $minSize.Width, $minSize.Height), @('s125', 1536, 864), @('fhd', 1920, 1080))) {
            & $size $sz[1] $sz[2]
            $ui.QrGrid.BringIntoView(); & $settle; $ui.QrGrid.UpdateLayout()
            $rowsSeen = 0; $rowsPlace = 0; $sample = ''
            for ($i = 0; $i -lt $ui.QrGrid.Items.Count; $i++) {
                $c = $ui.QrGrid.ItemContainerGenerator.ContainerFromIndex($i)
                if ($null -eq $c -or -not $c.IsVisible) { continue }
                $rowsSeen++
                $place = [string]$ui.QrGrid.Items[$i].Touchpoint
                $hit = @(& $textsOf $c | Where-Object { ([string]$_.Text).ToLowerInvariant().Contains($place.ToLowerInvariant()) -and $_.ActualWidth -gt 0 })
                if ($hit.Count -gt 0) { $rowsPlace++; if (-not $sample) { $sample = [string]$hit[0].Text } }
            }
            $before = $cutHard.Count; $beforeSoft = $cutSoft.Count
            & $cutAudit ('{0} Light quantum-inventory' -f $sz[0]) $ui.QrGrid
            [void]$r.Quantum.Add([pscustomobject]@{ Size = $sz[0]; Column = [bool]($ui.ColQrTouchpoint.Visibility -eq 'Visible'); Rows = $rowsSeen; RowsWithPlace = $rowsPlace; Sample = $sample
                    Hard = @($cutHard | Select-Object -Skip $before); Soft = @($cutSoft | Select-Object -Skip $beforeSoft) })
        }

        # ---- 2. the card of a removal script, in a live run (scripts are offered for a live run only) -----------------------------------
        & (Get-Module MspkiHealthCheck) { foreach ($e in @(Get-MspkiFixScriptCatalog)) { if ([string]$e.Id -eq 'RP-04') { $e['State'] = 'Offerable' } } }
        $d = Read-MspkiGuiResults -Path $results
        Show-MspkiGuiRunResult -Result ([pscustomobject]@{ RunInfo = $d.RunInfo; Inventory = $d.Inventory; Findings = @($d.Findings); ExitCode = $d.ExitCode; OutputFolder = (Split-Path -Parent $results); ResultsPath = $results; ReportPath = '' })
        & $settle
        $rid = ''
        foreach ($n in 1..100) { $rid = [string](@($g.FixMap.Keys | Sort-Object | Where-Object { [int]$g.FixMap[$_] -eq 1 -and [bool]@($g.FixStates[$_].Views)[0].IsRemoval }) | Select-Object -First 1); if ($rid) { break }; & $settle; Start-Sleep -Milliseconds 50 }
        $r.Removal = New-Object System.Collections.ArrayList
        $r.RemovalId = $rid
        if ($rid) {
            foreach ($sz in @(@('fhd', 1920, 1080), @('min', $minSize.Width, $minSize.Height), @('s150', 1280, 720))) {
                & $size $sz[1] $sz[2]
                Show-MspkiGuiFinding -Id $rid; & $settle
                $warn = @(& $textsOf $ui.FindingHost | Where-Object { [string]$_.Text -like 'Removal script: you confirm in words*' })
                $before = $cutHard.Count
                & $cutAudit ('{0} Light finding-removal-card' -f $sz[0]) $ui.FindingHost
                $lines = 0; $over = 0.0
                if ($warn.Count -gt 0) {
                    $lines = [int][math]::Round($warn[0].ActualHeight / 16.0)
                    $card = $warn[0]; while ($null -ne $card -and -not ($card -is [System.Windows.Controls.Border] -and $card.Padding.Left -ge 12)) { $card = [System.Windows.Media.VisualTreeHelper]::GetParent($card) }
                    if ($null -ne $card) { $b = & $boxIn $warn[0] $card; $over = $b.Right - ($card.ActualWidth - $card.Padding.Right) }
                }
                [void]$r.Removal.Add([pscustomobject]@{ Size = $sz[0]; Found = $warn.Count; Lines = $lines; Over = [math]::Round($over, 1); Hard = @($cutHard | Select-Object -Skip $before) })
            }
        }
        $win.Close(); Stop-MspkiGuiWatchCheck
        [pscustomobject]$r
    }.ToString()
    $script:R = Invoke-Gui9Sta -Arguments @($script:GuiFolder, $script:ModulePath, $runFile, (Join-Path $TestDrive 'out')) -Script ($script:Gui9Open + "`n" + $script:Gui9Measure + "`n" + $script:Gui9CutAudit + "`n" + $body) | Select-Object -Last 1
    Save-Gui9Dump -Name 'Gui9.SmallPoints' -Value $script:R
}

Describe 'GUI-9 item 3: Timeline, "Runs out first": the countdown is never cut' {
    It 'the tooltip (and with it the accessible name) of each line holds the whole line' {
        $script:R.NextOwn | Should -BeGreaterThan 0
        (@($script:R.NextTipHoldsLine) -join "`n") | Should -Be ''
    }
    It 'with long names the countdown stands whole and nothing is cut without an ellipsis: <_>' -ForEach @('s150', 'min', 'fhd') {
        $want = [string]$_
        $at = @($script:R.Next | Where-Object { $_.Size -eq $want })[0]
        $at.Due | Should -Be 3
        $at.DueOver | Should -BeLessOrEqual 0.5 -Because 'a countdown ("Expires in 11 months") ends inside the strip'
        (@($at.Hard) -join "`n") | Should -Be ''
    }
}

Describe 'GUI-9 item 3: Findings, the card of a removal script: the warning wraps' {
    It 'the run offers the removal script' { $script:R.RemovalId | Should -Not -BeNullOrEmpty }
    It 'the warning ends inside the card and nothing is cut: <_>' -ForEach @('fhd', 'min', 's150') {
        $want = [string]$_
        $at = @($script:R.Removal | Where-Object { $_.Size -eq $want })[0]
        $at.Found | Should -Be 1
        $at.Over | Should -BeLessOrEqual 0.5
        (@($at.Hard) -join "`n") | Should -Be ''
    }
    It 'at the narrowest pane the warning takes more than one line (it wraps)' {
        @($script:R.Removal | Where-Object Size -eq 'min')[0].Lines | Should -BeGreaterThan 1
    }
}

Describe 'GUI-9 item 3: the Timeline at the minimum height shows more than one list row' {
    It 'at the minimum size the list has room for rows: <_>' -ForEach @('Certificates') {
        $want = [string]$_
        $at = @($script:R.Rows | Where-Object { $_.Size -eq 'min' -and $_.Mode -eq $want })[0]
        $at.Items | Should -BeGreaterThan 3
        $at.ListHeight | Should -BeGreaterOrEqual 150 -Because 'CHECK-3B saw one row (about 60 px in the CRL view, 95 px in the certificate view)'
        $at.Whole | Should -BeGreaterOrEqual 2 -Because 'whole rows on show'
        $at.Any | Should -BeGreaterOrEqual 3
    }
    It 'in the short window the strip shows the first to run out, a button names the rest, the legend is behind a button, the counts and the time of the run stay' {
        foreach ($at in @($script:R.Rows | Where-Object { $_.Size -eq 'min' -and -not $_.Empty })) {
            $at.NextItems | Should -BeGreaterThan 1
            $at.NextShown | Should -Be 1
            $at.MoreVisible | Should -BeTrue
            $at.MoreText | Should -Match ('^Show all {0} that run out first$' -f $at.NextItems)
            $at.LegendVisible | Should -BeFalse; $at.LegendButton | Should -BeTrue
            $at.Stats | Should -BeTrue; $at.AsOf | Should -BeTrue
        }
    }
    It 'in the CRL view the toolbar (range, copies) stays on one line at the minimum size: the time of the run stands beside the view switch' {
        # (The test estate holds no CRL, so its CRL view has no rows to count; the review frames show the rows of a real run.)
        $at = @($script:R.Rows | Where-Object { $_.Size -eq 'min' -and $_.Mode -eq 'Crls' })[0]
        $at.ToolbarHeight | Should -BeLessOrEqual 44
        $at.AsOf | Should -BeTrue
    }
    It 'at 1920 x 1080 nothing stepped aside' {
        foreach ($at in @($script:R.Rows | Where-Object { $_.Size -eq 'fhd' -and -not $_.Empty })) {
            $at.NextShown | Should -Be $at.NextItems
            $at.MoreVisible | Should -BeFalse; $at.LegendVisible | Should -BeTrue; $at.LegendButton | Should -BeFalse; $at.Stats | Should -BeTrue; $at.AsOf | Should -BeTrue
        }
    }
    It 'the two buttons bring back what stepped aside, say what they do, and nothing is cut with the legend open' {
        $t = $script:R.Toggle
        $t.HasButtons | Should -BeTrue
        $t.Focusable | Should -BeTrue
        $t.NextShownOpen | Should -BeGreaterThan 1
        $t.MoreNameOpen | Should -Be 'Show only the first that runs out'
        $t.LegendOpen | Should -BeTrue; $t.LegendClosed | Should -BeTrue
        $t.LegendNameOpen | Should -Be 'Hide the legend of the timeline'
        (@($t.LegendOpenHard) -join "`n") | Should -Be ''
    }
}

Describe 'GUI-9 item 3: legend marks differ by more than colour' {
    It 'no two marks of the legend have the same shape and sign: <_>' -ForEach @('TlLegend', 'MapLegend', 'MapPageLegend') {
        $want = [string]$_
        $at = @($script:R.Legends | Where-Object { $_.Name -eq $want })[0]
        $at.Entries | Should -BeGreaterOrEqual 5
        (@($at.Alike) -join '; ') | Should -Be '' -Because ($at.Marks -join ' // ')
    }
}

Describe 'GUI-9 item 3: the Quantum inventory says where each row was found, with or without the column' {
    It 'the rows of the inventory hold the place and its words' {
        . (Join-Path $script:GuiFolder 'GuiQuantum.ps1')
        . (Join-Path $PSScriptRoot 'Gui8.QuantumEstate.ps1')
        $model = (& $script:Analyze (& $script:Estate -StandardUser)).Model
        $rows = @((Get-MspkiGuiQuantumInventory -Model $model).Rows)
        $rows.Count | Should -BeGreaterThan 3
        foreach ($row in $rows) {
            $row.PlaceLine | Should -Be ('Found at: ' + $row.Touchpoint)
            $row.KindPlaceLine | Should -Be ('{1} · {0}' -f $row.ItemText, $row.Touchpoint)
            $row.KindPlaceTip | Should -Be ('Found at: {1} · {0}' -f $row.ItemText, $row.Touchpoint)
        }
    }
    It 'every row on show names its place: <_>' -ForEach @('min', 's125', 'fhd') {
        $want = [string]$_
        $at = @($script:R.Quantum | Where-Object { $_.Size -eq $want })[0]
        $at.Rows | Should -BeGreaterThan 2
        $at.RowsWithPlace | Should -Be $at.Rows -Because ('column on show: {0}; sample: {1}' -f $at.Column, $at.Sample)
        (@($at.Hard) -join "`n") | Should -Be ''
        (@($at.Soft) -join "`n") | Should -Be ''
    }
    It 'the column itself is on show only where it fits (unchanged)' {
        @($script:R.Quantum | Where-Object Size -eq 'min')[0].Column | Should -BeFalse
        @($script:R.Quantum | Where-Object Size -eq 'fhd')[0].Column | Should -BeTrue
    }
}

Describe 'GUI-9 item 3: column plans keep room for what the audit found cut' {
    It 'the class column of the Quantum inventory holds its longest badge ("Quantum-vulnerable") at every width' {
        . (Join-Path $script:GuiFolder 'GuiQuantum.ps1')
        foreach ($w in 974, 998, 1180, 1254, 1640) { (Get-MspkiGuiQuantumColumnPlan -Width $w).ClassOrder | Should -BeGreaterOrEqual 160 -Because "width $w" }
    }
    It 'the date column of the Quantum inventory holds its widest date at every width (REL-2D, C3C-13)' {
        . (Join-Path $script:GuiFolder 'GuiQuantum.ps1')
        Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
        # Two digits, the widest month name and the widest digits: measured over every month of 30 years, as the table draws it (13 px).
        $face = New-Object System.Windows.Media.Typeface('Segoe UI'); $en = [System.Globalization.CultureInfo]::InvariantCulture; $widest = 0.0
        foreach ($year in 2026..2055) {
            foreach ($month in 1..12) {
                $text = Format-MspkiGuiQuantumDay -Value ('{0}-{1:00}-20T00:00:00Z' -f $year, $month)
                $ft = New-Object System.Windows.Media.FormattedText($text, $en, [System.Windows.FlowDirection]::LeftToRight, $face, 13, [System.Windows.Media.Brushes]::Black, (New-Object System.Windows.Media.NumberSubstitution), [System.Windows.Media.TextFormattingMode]::Display)
                if ($ft.Width -gt $widest) { $widest = $ft.Width }
            }
        }
        $widest | Should -BeGreaterThan 60
        # A cell's padding is 12 px before and 8 px after its text.
        foreach ($w in 974, 998, 1180, 1254, 1640) { (Get-MspkiGuiQuantumColumnPlan -Width $w).ValidTo | Should -BeGreaterOrEqual ($widest + 20) -Because "width $w" }
    }
    It 'the requester column of the issued table is as wide as its header, which names the shared domain' {
        . (Join-Path $script:GuiFolder 'GuiPki.ps1')
        foreach ($w in 640, 1080, 1400) {
            $plan = Get-MspkiGuiIssuedColumnPlan -Width $w -Chars @{ CA = 14; Template = 16; Requester = 8; CommonName = 22; Serial = 38; RequesterDomain = 'CORP' } -CaCount 2 -Choice @{ Requester = $true }
            $req = @($plan.Columns | Where-Object Name -eq 'Requester')[0]
            # "Requester (CORP)": 16 letters of the header's 12 px semi-bold text and the header's padding.
            $req.Width | Should -BeGreaterOrEqual 124 -Because "width $w"
            @($plan.Columns | Where-Object Name -eq 'CommonName')[0].Width | Should -BeGreaterOrEqual 108 -Because "width ${w}: the header 'Common name'"
        }
    }
}
