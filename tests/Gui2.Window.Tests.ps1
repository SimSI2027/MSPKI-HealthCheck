# GUI-2 Part A in the real window (REVIEW-GUI-1 D4, D9, D10, D11, D12, D24 and the rule A2): laid out at the window's minimum size and at
# 1920 x 1080, every page is walked and every text that is cut (an ellipsis, or a two-line limit) must be readable in full: a tooltip on
# it or around it that holds the whole text. Status pills in the hierarchy are never cut at all. The Templates view shows eight rows at
# the minimum size. Runs are written to TestDrive only, from the example.test fixture (example names only).

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:GuiFolder = Join-Path $script:RepoRoot 'src\Gui'
    . (Join-Path $script:RepoRoot 'tools\dev\demo-site\EstateSample.ps1')
    $folder = Join-Path $TestDrive 'out\estate'
    [void][System.IO.Directory]::CreateDirectory($folder)
    $doc = ConvertFrom-MspkiJson -Text ([System.IO.File]::ReadAllText((Join-Path $script:FixturePath 'demo-results-v2.json'), [System.Text.Encoding]::UTF8))
    $doc = Add-MspkiEstateSample -Document $doc -World Example -Folder $folder -IssuedRows 400
    $script:Run = Join-Path $folder 'results.json'
    [System.IO.File]::WriteAllText($script:Run, ($doc | ConvertTo-Json -Depth 40 -Compress), (New-Object System.Text.UTF8Encoding($false)))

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
            $r = [ordered]@{}
            $cut = New-Object System.Collections.ArrayList
            $inf = New-Object System.Windows.Size([double]::PositiveInfinity, [double]::PositiveInfinity)
            $plain = { param([string]$s) (Remove-MspkiGuiBreakHint -Text $s).Trim() }
            # The tooltip on an element or on the nearest ancestor that has one, as text.
            $tipOf = {
                param($el)
                $d = $el; $n = 0
                while ($null -ne $d -and $n -lt 14) {
                    if ($d -is [System.Windows.FrameworkElement] -and $null -ne $d.ToolTip) {
                        $t = $d.ToolTip
                        if ($t -is [System.Windows.Controls.ToolTip]) { $t = $t.Content }
                        if ($t -is [string]) { return [string]$t }
                        if ($t -is [System.Windows.Controls.TextBlock]) { return [string]$t.Text }
                        return [string]$t
                    }
                    $d = [System.Windows.Media.VisualTreeHelper]::GetParent($d); $n++
                }
                return $null
            }
            # Every visible text block that can be cut: is it cut, and can its whole text be read?
            $audit = {
                param([string]$page)
                $win.UpdateLayout(); Wait-MspkiGuiIdle -Rounds 2
                $walk = New-Object System.Collections.Stack; $walk.Push($win)
                $seen = 0; $measured = New-Object System.Collections.ArrayList
                while ($walk.Count -gt 0) {
                    $el = $walk.Pop()
                    if ($el -is [System.Windows.UIElement] -and -not $el.IsVisible) { continue }
                    if ($el -is [System.Windows.Controls.TextBlock] -and $el.TextTrimming -ne [System.Windows.TextTrimming]::None -and [string]$el.Text -and $el.ActualWidth -gt 0) {
                        $seen++
                        $w = [double]$el.ActualWidth; $h = [double]$el.ActualHeight
                        $isCut = $false
                        # (A measured size includes the margin; the size on screen does not.)
                        $mw = [double]$el.Margin.Left + [double]$el.Margin.Right; $mhh = [double]$el.Margin.Top + [double]$el.Margin.Bottom
                        if ($el.TextWrapping -eq [System.Windows.TextWrapping]::NoWrap) { $el.Measure($inf); $isCut = (($el.DesiredSize.Width - $mw) -gt $w + 0.6) }
                        else { $mh = $el.MaxHeight; $el.MaxHeight = [double]::PositiveInfinity; $el.Measure((New-Object System.Windows.Size(($w + $mw), [double]::PositiveInfinity))); $isCut = (($el.DesiredSize.Height - $mhh) -gt $h + 0.6); $el.MaxHeight = $mh }
                        [void]$measured.Add($el)
                        if ($isCut) {
                            $full = & $plain ([string]$el.Text)
                            $tip = & $tipOf $el
                            $ok = ($null -ne $tip -and (& $plain ([string]$tip)).Contains($full))
                            if (-not $ok) { [void]$cut.Add(('{0} | {1} | {2} | tip: {3}' -f $page, $(if ($el.Name) { $el.Name } else { '(no name)' }), $(if ($full.Length -gt 60) { $full.Substring(0, 60) } else { $full }), $(if ($null -eq $tip) { '(none)' } elseif ($tip.Length -gt 40) { $tip.Substring(0, 40) } else { $tip }))) }
                        }
                    }
                    if ($el -is [System.Windows.Media.Visual] -or $el -is [System.Windows.Media.Media3D.Visual3D]) {
                        $c = [System.Windows.Media.VisualTreeHelper]::GetChildrenCount($el)
                        for ($i = 0; $i -lt $c; $i++) { $walk.Push([System.Windows.Media.VisualTreeHelper]::GetChild($el, $i)) }
                    }
                }
                foreach ($m in $measured) { $m.InvalidateMeasure() }
                $win.UpdateLayout()
                $r[('Texts_' + $page)] = $seen
            }
            $key = { param([string]$k, [bool]$ctrl = $false) [void](Invoke-MspkiGuiShortcut -Key $k -Ctrl $ctrl -Alt $false -Shift $false); & $settle }
            # GUI-8 (G7-6): the minimum height went from 700 to 600 so that the window fits a 1920 x 1080 screen at 150 % with the taskbar.
            # "h700" is the size the eight-rows rule was written for (the old minimum; a short window too since GUI-8); at the new minimum fewer rows fit and the list scrolls.
            $minSize = Get-MspkiGuiSnapshotMinimumSize -Window $win
            $sizes = [ordered]@{ min = $minSize; h700 = (New-Object System.Windows.Size($minSize.Width, ($minSize.Height + 100))); fhd = (New-Object System.Windows.Size(1920, 1080)) }
            foreach ($sz in $sizes.Keys) {
                Set-MspkiGuiSnapshotLayout -Window $win -Width $sizes[$sz].Width -Height $sizes[$sz].Height
                & $settle
                foreach ($k in 1..9) { & $key ('D{0}' -f $k) $true; & $audit ('{0}:{1}' -f $sz, [string]$ui.Tabs.SelectedItem.Name) }
                & $key 'F1'; & $audit ('{0}:TabLearn' -f $sz)
                & $key 'D3' $true
                Invoke-MspkiGuiCommand -Name 'pkitpl'; & $settle; & $audit ('{0}:TabPki-Templates' -f $sz)
                # --- A3 (D9): rows on show in the Templates view; D12: the name column ------------------------------------------------
                $ui.PkiGrid.UpdateLayout()
                $rowsOn = 0; $rowH = New-Object System.Collections.ArrayList
                $host0 = $ui.PkiGrid
                for ($i = 0; $i -lt $ui.PkiGrid.Items.Count; $i++) {
                    $row = $ui.PkiGrid.ItemContainerGenerator.ContainerFromIndex($i)
                    if ($null -eq $row -or -not $row.IsVisible) { continue }
                    $top = $row.TransformToAncestor($host0).Transform((New-Object System.Windows.Point(0, 0))).Y
                    # A row counts when all of it is inside the grid (above the footer, and above a horizontal scroll bar if there is one).
                    if ($top -ge 0 -and ($top + $row.ActualHeight) -le ($host0.ActualHeight + 0.5)) { $rowsOn++; [void]$rowH.Add([int]$row.ActualHeight) }
                }
                $r[('TplRows_' + $sz)] = $rowsOn
                $r[('TplRowHeights_' + $sz)] = (@($rowH | Select-Object -Unique) -join ',')
                $r[('TplMode_' + $sz)] = [string]$ui.PkiGrid.Tag
                $sv = $null; $st = New-Object System.Collections.Stack; $st.Push($ui.PkiGrid)
                while ($st.Count -gt 0 -and $null -eq $sv) { $e = $st.Pop(); if ($e -is [System.Windows.Controls.ScrollViewer]) { $sv = $e; break }; for ($i = 0; $i -lt [System.Windows.Media.VisualTreeHelper]::GetChildrenCount($e); $i++) { $st.Push([System.Windows.Media.VisualTreeHelper]::GetChild($e, $i)) } }
                $r[('TplHScroll_' + $sz)] = $(if ($null -ne $sv) { [string]$sv.ComputedHorizontalScrollBarVisibility } else { '?' })
                $r[('TplLegendInline_' + $sz)] = [bool]$ui.PkiTplLegend.IsVisible
                $r[('TplLegendButton_' + $sz)] = [bool]$ui.BtnPkiLegend.IsVisible
                $r[('TplNote_' + $sz)] = '{0}|{1}' -f [int]$ui.PkiTplNote.ActualHeight, [bool]$ui.PkiTplNote.IsVisible
                # --- D10, D11, D24: nothing matches -------------------------------------------------------------------------------------
                $ui.FltPki.Text = 'no-such-template-xyz'; & $settle
                $hdrBottom = 0.0
                $hp = $null; $st = New-Object System.Collections.Stack; $st.Push($ui.PkiGrid)
                while ($st.Count -gt 0) { $e = $st.Pop(); if ($e -is [System.Windows.Controls.Primitives.DataGridColumnHeadersPresenter]) { $hp = $e; break }; for ($i = 0; $i -lt [System.Windows.Media.VisualTreeHelper]::GetChildrenCount($e); $i++) { $st.Push([System.Windows.Media.VisualTreeHelper]::GetChild($e, $i)) } }
                if ($null -ne $hp) { $hdrBottom = $hp.TransformToAncestor($ui.PkiGrid).Transform((New-Object System.Windows.Point(0, $hp.ActualHeight))).Y }
                $emptyTop = $ui.PkiTplEmpty.TransformToAncestor($ui.PkiGrid.Parent).Transform((New-Object System.Windows.Point(0, 0))).Y
                $r[('EmptyBelowHeader_' + $sz)] = '{0}>={1}' -f [int]$emptyTop, [int]$hdrBottom
                $r[('EmptyOk_' + $sz)] = ($ui.PkiTplEmpty.IsVisible -and $emptyTop -ge $hdrBottom)
                $pc = $ui.PkiHost.Content
                $r[('EmptyPane_' + $sz)] = $(if ($null -ne $pc -and $null -ne $pc.PSObject.Properties['Kind']) { '{0}/{1}' -f [string]$pc.Kind, $(if ($null -ne $pc.PSObject.Properties['Text']) { [string]$pc.Text } else { [string]$pc.Title }) } else { '' })
                $r[('EmptyCopyEnabled_' + $sz)] = [bool]$ui.BtnPkiTplCopy.IsEnabled
                & $audit ('{0}:TabPki-Templates-nomatch' -f $sz)
                $ui.FltPki.Text = ''; & $settle
                $r[('AfterClearPane_' + $sz)] = [string]$ui.PkiHost.Content.Sub
                $r[('AfterClearCopy_' + $sz)] = [bool]$ui.BtnPkiTplCopy.IsEnabled
                Invoke-MspkiGuiCommand -Name 'pkiissued'; & $settle; & $audit ('{0}:TabPki-Issued' -f $sz)
                $r[('IssuedCols_' + $sz)] = (@($ui.PkiIssuedGrid.Columns | Where-Object { $_.Visibility -eq 'Visible' } | ForEach-Object { [string]$_.Header }) -join ',')
                $svi = $null; $st = New-Object System.Collections.Stack; $st.Push($ui.PkiIssuedGrid)
                while ($st.Count -gt 0 -and $null -eq $svi) { $e = $st.Pop(); if ($e -is [System.Windows.Controls.ScrollViewer]) { $svi = $e; break }; for ($i = 0; $i -lt [System.Windows.Media.VisualTreeHelper]::GetChildrenCount($e); $i++) { $st.Push([System.Windows.Media.VisualTreeHelper]::GetChild($e, $i)) } }
                $r[('IssuedHScroll_' + $sz)] = $(if ($null -ne $svi) { [string]$svi.ComputedHorizontalScrollBarVisibility } else { '?' })
                # --- D4 and the two FIX-3 cuts: the longest pills in the hierarchy are whole ---------------------------------------------
                Invoke-MspkiGuiCommand -Name 'pkihier'; & $settle
                $rows = @($ui.PkiHierList.ItemsSource)
                $long = @('Could not check', ('Healthy{0}12 notes' -f $script:MspkiGuiPkiSep), 'Check failed')
                for ($i = 0; $i -lt $rows.Count -and $i -lt $long.Count; $i++) { $rows[$i].ShownPill = (New-MspkiGuiPill -Text $long[$i] -Tone Admin -Code 0xE72E); $rows[$i].CrlCell = [pscustomobject]@{ Text = $(if ($i -eq 0) { 'Could not check' } else { 'Not checked' }); Tone = 'Neutral'; Glyph = [string][char]0xE738 } }
                $ui.PkiHierList.ItemsSource = $null; $ui.PkiHierList.ItemsSource = $rows
                $cv = [System.Windows.Data.CollectionViewSource]::GetDefaultView($ui.PkiHierList.ItemsSource)
                if ($null -ne $cv) { $cv.GroupDescriptions.Clear(); [void]$cv.GroupDescriptions.Add((New-Object System.Windows.Data.PropertyGroupDescription('Group'))) }
                & $settle
                $pillCut = New-Object System.Collections.ArrayList
                $st = New-Object System.Collections.Stack; $st.Push($ui.PkiHierList)
                while ($st.Count -gt 0) {
                    $e = $st.Pop()
                    if ($e -is [System.Windows.UIElement] -and -not $e.IsVisible) { continue }
                    if ($e -is [System.Windows.Controls.TextBlock] -and [string]$e.Text -in @($long + @('Not checked'))) { $e.Measure($inf); if (($e.DesiredSize.Width - $e.Margin.Left - $e.Margin.Right) -gt $e.ActualWidth + 0.6) { [void]$pillCut.Add(('{0} ({1:N0} of {2:N0} px)' -f $e.Text, $e.ActualWidth, $e.DesiredSize.Width)) }; $e.InvalidateMeasure() }
                    for ($i = 0; $i -lt [System.Windows.Media.VisualTreeHelper]::GetChildrenCount($e); $i++) { $st.Push([System.Windows.Media.VisualTreeHelper]::GetChild($e, $i)) }
                }
                $r[('PillCut_' + $sz)] = @($pillCut)
                & $audit ('{0}:TabPki-Hierarchy-long' -f $sz)
                # Put the real rows back for the next size.
                Show-MspkiGuiResult -Data $g.Data; & $settle
            }
            $r.Cut = @($cut)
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
    $script:W | Format-List | Out-String -Width 400 | Write-Host
    @($script:W.Cut) | ForEach-Object { 'CUT: ' + $_ } | Write-Host
}

Describe 'A2: no text is cut without a way to read it in full' {
    It 'opened without a Windows message box' { $script:Msg.Count | Should -Be 0 }
    It 'walked every page at the minimum size and at 1920 x 1080' {
        foreach ($sz in 'min', 'fhd') { foreach ($p in 'TabSummary', 'TabFindings', 'TabPki', 'TabMap', 'TabTimeline', 'TabObjects', 'TabServices', 'TabHistory', 'TabLog', 'TabLearn', 'TabPki-Templates', 'TabPki-Issued') { $script:W.('Texts_{0}:{1}' -f $sz, $p) | Should -BeGreaterThan 0 -Because ('{0} {1}' -f $sz, $p) } }
    }
    It 'finds no cut text whose whole text is not in a tooltip on it or around it' {
        @($script:W.Cut) -join "`n" | Should -BeNullOrEmpty
    }
    It 'never cuts a status pill of the hierarchy: "Could not check", "Healthy with notes", "Not checked" (D4 and the cuts FIX-3 reported)' {
        @($script:W.PillCut_min) -join '; ' | Should -BeNullOrEmpty
        @($script:W.PillCut_fhd) -join '; ' | Should -BeNullOrEmpty
    }
}

Describe 'A3 (D9, D10, D11, D12, D24): the Templates view' {
    It 'shows at least eight template rows at 700 px of height, and five or more at the minimum size (600 px, GUI-8), where the rest scroll' {
        $script:W.TplMode_h700 | Should -Be 'Narrow'
        $script:W.TplRows_h700 | Should -BeGreaterOrEqual 8
        $script:W.TplRows_min | Should -BeGreaterOrEqual 5
    }
    It 'shows the templates at the minimum size with the "not read" notice on one line and no horizontal scroll bar' {
        $script:W.TplMode_min | Should -Be 'Narrow'
        $script:W.TplHScroll_min | Should -Be 'Collapsed'
        ([string]$script:W.TplNote_min) | Should -Match '^(2\d|3[0-2])\|True$'
        $script:W.TplLegendButton_min | Should -BeTrue
        $script:W.TplLegendInline_min | Should -BeFalse
    }
    It 'shows the legend as one line under the grid at 1920 x 1080, and more rows than at the minimum size' {
        $script:W.TplLegendInline_fhd | Should -BeTrue
        $script:W.TplLegendButton_fhd | Should -BeFalse
        $script:W.TplRows_fhd | Should -BeGreaterOrEqual $script:W.TplRows_min
    }
    It 'puts the "nothing matches" state below the column headers, empties the pane and turns Copy off' {
        foreach ($sz in 'min', 'fhd') {
            $script:W.('EmptyOk_' + $sz) | Should -BeTrue -Because ('{0}: {1}' -f $sz, $script:W.('EmptyBelowHeader_' + $sz))
            $script:W.('EmptyPane_' + $sz) | Should -BeLike '*No template is on show*'
            $script:W.('EmptyCopyEnabled_' + $sz) | Should -BeFalse
            $script:W.('AfterClearPane_' + $sz) | Should -Be 'Template'
            $script:W.('AfterClearCopy_' + $sz) | Should -BeTrue
        }
    }
}

Describe 'D13, D20: the issued-certificates table in the window' {
    It 'has no horizontal scroll bar at either size, and shows the CA and the requester at 1920 x 1080' {
        $script:W.IssuedHScroll_min | Should -Be 'Collapsed'
        $script:W.IssuedHScroll_fhd | Should -Be 'Collapsed'
        # FIX-5 B7: with several CAs the CA column is on show by default, also at the minimum size.
        $script:W.IssuedCols_min | Should -Match '^CA,Request,Template,Common name,Valid to,Status$'
        $script:W.IssuedCols_fhd | Should -Match '^CA,Request,Template,Requester'
    }
}
