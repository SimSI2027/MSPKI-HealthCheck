# FINISH-1 B2 (AUDIT-6A, the layout Mediums a customer notices on the main pages), measured in the real window at the minimum size
# and at 1920 x 1080:
#   A6A-11  the Findings page at the minimum size showed four findings: the filters took three or four rows. Now the filters are
#           behind one button there, and at least eight rows are on show.
#   A6A-12  the Severity column cut "Review required" with no ellipsis and no tooltip. Now it is whole where there is room, and
#           where there is none it ends in an ellipsis and the whole word is in the tooltip.
#   A6A-18  the read-only value boxes are Tab stops and had no focus visual.
#   A6A-21  with one CA chosen in the template matrix, that CA's column was off-screen. Now it is the first CA column.
# Runs are written to TestDrive only (example names only).

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:GuiFolder = Join-Path $script:RepoRoot 'src\Gui'
    foreach ($f in 'GuiModel.ps1', 'GuiView.ps1', 'GuiEntity.ps1', 'GuiMap.ps1', 'GuiMission.ps1', 'GuiSummary.ps1', 'GuiPki.ps1') { . (Join-Path $script:GuiFolder $f) }
    . (Join-Path $script:RepoRoot 'tools\dev\demo-site\EstateSample.ps1')
    $folder = Join-Path $TestDrive 'out\estate'
    [void][System.IO.Directory]::CreateDirectory($folder)
    $doc = ConvertFrom-MspkiJson -Text ([System.IO.File]::ReadAllText((Join-Path $script:FixturePath 'demo-results-v2.json'), [System.Text.Encoding]::UTF8))
    $doc = Add-MspkiEstateSample -Document $doc -World Example -Folder $folder -IssuedRows 40
    # One finding with the longest severity word the window has ("Review required").
    $first = @($doc.Findings | Where-Object { [string]$_.Status -eq 'Warning' })[0]
    $first.Severity = 'ReviewRequired'
    $script:LongId = [string]$first.Id
    $script:Run = Join-Path $folder 'results.json'
    [System.IO.File]::WriteAllText($script:Run, ($doc | ConvertTo-Json -Depth 40 -Compress), (New-Object System.Text.UTF8Encoding($false)))

    $rs = [System.Management.Automation.Runspaces.RunspaceFactory]::CreateRunspace()
    $rs.ApartmentState = [System.Threading.ApartmentState]::STA
    $rs.ThreadOptions = [System.Management.Automation.Runspaces.PSThreadOptions]::ReuseThread
    $rs.Open()
    $ps = [System.Management.Automation.PowerShell]::Create(); $ps.Runspace = $rs
    [void]$ps.AddScript({
            param($folder, $module, $outRoot, $run, $longId)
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
            $key = { param([string]$k, [bool]$ctrl = $false) [void](Invoke-MspkiGuiShortcut -Key $k -Ctrl $ctrl -Alt $false -Shift $false); & $settle }
            $inf = New-Object System.Windows.Size([double]::PositiveInfinity, [double]::PositiveInfinity)
            $on = { param($el) ($null -ne $el -and [string]$el.Visibility -eq 'Visible' -and $el.IsVisible) }
            # Rows of the Findings grid that are whole inside it.
            $rowsOn = {
                $ui.FindingsGrid.UpdateLayout()
                $n = 0
                $host0 = $ui.FindingsGrid
                $sp = $null
                $walk = New-Object System.Collections.Stack; $walk.Push($host0)
                while ($walk.Count -gt 0 -and $null -eq $sp) {
                    $el = $walk.Pop()
                    if ($el -is [System.Windows.Controls.ScrollContentPresenter]) { $sp = $el; break }
                    $c = [System.Windows.Media.VisualTreeHelper]::GetChildrenCount($el)
                    for ($i = 0; $i -lt $c; $i++) { $walk.Push([System.Windows.Media.VisualTreeHelper]::GetChild($el, $i)) }
                }
                if ($null -eq $sp) { return -1 }
                for ($i = 0; $i -lt $ui.FindingsGrid.Items.Count; $i++) {
                    $row = $ui.FindingsGrid.ItemContainerGenerator.ContainerFromIndex($i)
                    if ($null -eq $row -or -not $row.IsVisible) { continue }
                    $top = $row.TransformToAncestor($sp).Transform((New-Object System.Windows.Point(0, 0))).Y
                    if ($top -ge -0.5 -and ($top + $row.ActualHeight) -le ($sp.ActualHeight + 0.5)) { $n++ }
                }
                $n
            }
            # The Severity cell of the finding with the long word: its text block, whether it is cut, and its tooltip.
            $sevCell = {
                $item = $null
                foreach ($it in $ui.FindingsGrid.Items) { if ([string]$it.Id -eq $longId) { $item = $it; break } }
                if ($null -eq $item) { return [pscustomobject]@{ Found = $false } }
                $ui.FindingsGrid.ScrollIntoView($item); $ui.FindingsGrid.UpdateLayout(); Wait-MspkiGuiIdle -Rounds 2
                $o = [ordered]@{ Found = $true; Text = [string]$item.SeverityText; Shown = ([string]$ui.ColSeverity.Visibility -eq 'Visible'); Cut = $false; Trims = $false; Tip = ''; Width = [double]$ui.ColSeverity.ActualWidth }
                if ($o.Shown) {
                    $row = $ui.FindingsGrid.ItemContainerGenerator.ContainerFromItem($item)
                    $tb = $ui.ColSeverity.GetCellContent($row)
                    if ($tb -is [System.Windows.Controls.TextBlock]) {
                        $o.Trims = ($tb.TextTrimming -ne [System.Windows.TextTrimming]::None)
                        $w = [double]$tb.ActualWidth
                        $tb.Measure($inf); $o.Cut = ($tb.DesiredSize.Width -gt $w + 0.6); $tb.InvalidateMeasure(); $ui.FindingsGrid.UpdateLayout()
                        $o.Tip = [string]$tb.ToolTip
                    }
                }
                [pscustomobject]$o
            }
            # GUI-8 (G7-6): the minimum height went from 700 to 600 so that the window fits a 1920 x 1080 screen at 150 % with the taskbar.
            # "h700" is the size the eight-rows rule was written for (the old minimum; a short window too since GUI-8); at the new minimum fewer rows fit and the list scrolls.
            $minSize = Get-MspkiGuiSnapshotMinimumSize -Window $win
            $sizes = [ordered]@{ min = $minSize; h700 = (New-Object System.Windows.Size($minSize.Width, ($minSize.Height + 100))); fhd = (New-Object System.Windows.Size(1920, 1080)) }
            foreach ($sz in $sizes.Keys) {
                Set-MspkiGuiSnapshotLayout -Window $win -Width $sizes[$sz].Width -Height $sizes[$sz].Height
                & $settle
                & $key 'D2' $true
                $r[('Tab_' + $sz)] = [string]$ui.Tabs.SelectedItem.Name
                $r[('Rows_' + $sz)] = (& $rowsOn)
                $r[('Total_' + $sz)] = [int]$ui.FindingsGrid.Items.Count
                $r[('FiltersButton_' + $sz)] = (& $on $ui.BtnFilters)
                $r[('FilterBlock_' + $sz)] = (& $on $ui.FilterBlock)
                $r[('Search_' + $sz)] = (& $on $ui.FltText)
                $r[('Sev_' + $sz)] = (& $sevCell)
            }
            # --- A6A-11 at the minimum size: the button opens the filters, and says how many are on while they are out of sight --------
            Set-MspkiGuiSnapshotLayout -Window $win -Width $sizes['min'].Width -Height $sizes['min'].Height
            & $settle
            $r.ButtonText0 = [string]$ui.TxtFiltersBtn.Text
            $r.ButtonName0 = [string][System.Windows.Automation.AutomationProperties]::GetName($ui.BtnFilters)
            $ui.BtnFilters.IsChecked = $true; & $settle
            $r.BlockAfterOpen = (& $on $ui.FilterBlock)
            $chip = @($g.Chips | Where-Object { [string]$_.Tag -eq 'Warning' })[0]
            if ($null -ne $chip) { $chip.IsChecked = $true; Update-MspkiGuiFilter }
            if ($ui.FltSeverity.Items.Count -gt 1) { $ui.FltSeverity.SelectedIndex = 1 }
            & $settle
            $ui.BtnFilters.IsChecked = $false; & $settle
            $r.BlockAfterClose = (& $on $ui.FilterBlock)
            $r.ButtonText2 = [string]$ui.TxtFiltersBtn.Text
            $r.ButtonName2 = [string][System.Windows.Automation.AutomationProperties]::GetName($ui.BtnFilters)
            $r.ShowingFiltered = [string]$ui.TxtShowing.Text
            Clear-MspkiGuiFilter; & $settle
            $r.ButtonText3 = [string]$ui.TxtFiltersBtn.Text

            # --- A6A-18: the read-only value boxes have a focus visual --------------------------------------------------------------
            $style = $win.FindResource('ValueText')
            $fv = @($style.Setters | Where-Object { $_ -is [System.Windows.Setter] -and $_.Property.Name -eq 'FocusVisualStyle' })
            $r.ValueTextFocus = ($fv.Count -eq 0 -or $null -ne $fv[0].Value)
            $r.ValueTextTabStop = $true
            foreach ($s in @($style.Setters | Where-Object { $_ -is [System.Windows.Setter] -and $_.Property.Name -eq 'IsTabStop' })) { $r.ValueTextTabStop = [bool]$s.Value }

            # --- A6A-21: the chosen CA's column comes first in the template matrix ---------------------------------------------------
            & $key 'D3' $true
            Invoke-MspkiGuiCommand -Name 'pkitpl'; & $settle
            $cols = $ui.PkiGrid.Columns
            $r.CaColumns = $cols.Count - 2
            $natural = { (@(for ($i = 2; $i -lt $cols.Count; $i++) { [int]$cols[$i].DisplayIndex }) -join ',') }
            $r.OrderAll = (& $natural)
            $last = $ui.FltPkiCa.Items.Count - 1
            $ui.FltPkiCa.SelectedIndex = $last; & $settle
            $r.ChosenDisplayIndex = [int]$cols[2 + ($last - 1)].DisplayIndex
            $r.OrderChosen = (& $natural)
            # Is the chosen column inside the grid's width (not scrolled out)?
            $hdrX = -1.0
            $ui.PkiGrid.UpdateLayout()
            $x = 0.0; foreach ($c in @($cols | Sort-Object DisplayIndex)) { if ($c -eq $cols[2 + ($last - 1)]) { $hdrX = $x + [double]$c.ActualWidth; break }; $x += [double]$c.ActualWidth }
            $r.ChosenRightEdge = $hdrX; $r.GridWidth = [double]$ui.PkiGrid.ActualWidth
            $ui.FltPkiCa.SelectedIndex = 0; & $settle
            $r.OrderBack = (& $natural)

            # --- A6A-37: the template chips are in the palette ----------------------------------------------------------------------
            $r.PaletteChipActions = (@($g.PaletteItems | Where-Object { ([string]$_.Action).StartsWith('pki:c:') } | ForEach-Object { [string]$_.Action }) -join ',')
            & $key 'D1' $true
            Invoke-MspkiGuiPaletteAction -Action 'pki:c:Nowhere'; & $settle
            $r.ChipTab = [string]$ui.Tabs.SelectedItem.Name
            $r.ChipNoneOn = [bool]$ui.ChipPkiNone.IsChecked
            $r.ChipShowing = [string]$ui.TxtPkiTplShowing.Text
            $r.ChipRows = [int]$ui.PkiGrid.Items.Count
            $r.ChipNoneCount = [string]$ui.RunPkiNone.Text
            Set-MspkiGuiPkiChip -Chip 'All'; & $settle

            # --- A6A-36: F6 from the Findings grid lands on a control of the details pane, not on its unnamed host -------------------
            Clear-MspkiGuiSnapshotLayout -Window $win; & $settle
            & $key 'D2' $true
            $ui.FindingsGrid.SelectedIndex = 0; & $settle
            [void](Set-MspkiGuiItemFocus -Element $ui.FindingsGrid); & $settle
            $r.F6GridHadFocus = [bool]$ui.FindingsGrid.IsKeyboardFocusWithin
            Move-MspkiGuiRegionFocus; & $settle
            $fe = [System.Windows.Input.Keyboard]::FocusedElement
            $r.F6InPane = [bool]$ui.FindingHost.IsKeyboardFocusWithin
            $r.F6OnHost = ($fe -eq $ui.FindingHost)
            $r.F6Type = $(if ($null -ne $fe) { $fe.GetType().Name } else { '' })
            $r.F6Name = $(if ($fe -is [System.Windows.DependencyObject]) { [string][System.Windows.Automation.AutomationProperties]::GetName($fe) } else { '' })
            $r.HostName = [string][System.Windows.Automation.AutomationProperties]::GetName($ui.FindingHost)

            $win.Close()
            [pscustomobject]$r
        }).AddArgument($script:GuiFolder).AddArgument($script:ModulePath).AddArgument((Join-Path $TestDrive 'out')).AddArgument($script:Run).AddArgument($script:LongId)
    try {
        $out = @((Invoke-TestStaWindow -PowerShell $ps))
        if ($ps.Streams.Error.Count -gt 0) { throw (($ps.Streams.Error | ForEach-Object { '{0} [line {1}]' -f $_.ToString(), $_.InvocationInfo.ScriptLineNumber }) -join '; ') }
    }
    finally { [void](Close-TestStaRunspace -PowerShell $ps); $ps.Dispose(); $rs.Dispose() }
    $script:W = @($out | Where-Object { $_ -isnot [string] })[-1]
    $script:Msg = @($out | Where-Object { $_ -is [string] })
    ($script:W | Format-List | Out-String -Width 300).Trim() -replace '\s*\r?\n\s*', '; ' | Write-Host
    foreach ($k in 'Sev_min', 'Sev_fhd') { '{0}: {1}' -f $k, (($script:W.$k | Format-List | Out-String -Width 300).Trim() -replace '\s*\r?\n\s*', '; ') | Write-Host }
}

Describe 'A6A-11: the Findings page shows at least eight findings at the minimum size' {
    It 'opened without a Windows message box, on the Findings page' {
        $script:Msg.Count | Should -Be 0
        $script:W.Tab_min | Should -Be 'TabFindings'
        $script:W.Total_min | Should -BeGreaterThan 12
    }
    It 'at 700 px of height the filters are behind one button and eight rows or more are whole' {
        $script:W.FiltersButton_h700 | Should -BeTrue
        $script:W.FilterBlock_h700 | Should -BeFalse
        $script:W.Search_h700 | Should -BeTrue
        $script:W.Rows_h700 | Should -BeGreaterOrEqual 8
    }
    It 'at the minimum size (600 px, GUI-8) five rows or more are whole and the rest scroll' {
        $script:W.FiltersButton_min | Should -BeTrue
        $script:W.FilterBlock_min | Should -BeFalse
        $script:W.Search_min | Should -BeTrue
        $script:W.Rows_min | Should -BeGreaterOrEqual 5
        $script:W.Total_min | Should -BeGreaterThan $script:W.Rows_min
    }
    It 'at 1920 x 1080 the filters are on the page as before, with no button' {
        $script:W.FiltersButton_fhd | Should -BeFalse
        $script:W.FilterBlock_fhd | Should -BeTrue
        $script:W.Rows_fhd | Should -BeGreaterOrEqual 12
    }
    It 'the button opens the filters, and says how many are on while they are out of sight' {
        $script:W.ButtonText0 | Should -Be 'Filters'
        $script:W.ButtonName0 | Should -Be 'Show the filters'
        $script:W.BlockAfterOpen | Should -BeTrue
        $script:W.BlockAfterClose | Should -BeFalse
        $script:W.ButtonText2 | Should -Be 'Filters (2 on)'
        $script:W.ButtonName2 | Should -Be 'Show the filters, 2 filters are on'
        $script:W.ShowingFiltered | Should -Match '^Showing \d+ of '
        $script:W.ButtonText3 | Should -Be 'Filters'
    }
    It 'the rule is one function: compact below the height at which the open filters leave fewer than eight rows' {
        Test-MspkiGuiFindingsCompact -PanelHeight 430 | Should -BeTrue
        Test-MspkiGuiFindingsCompact -PanelHeight 900 | Should -BeFalse
        Test-MspkiGuiFindingsCompact -PanelHeight 0 | Should -BeFalse
    }
}

Describe 'A6A-12: the Severity column never cuts a word without saying so' {
    It 'at 1920 x 1080 "Review required" is whole' {
        $s = $script:W.Sev_fhd
        $s.Found | Should -BeTrue
        $s.Text | Should -Be 'Review required'
        $s.Shown | Should -BeTrue
        $s.Cut | Should -BeFalse
    }
    It 'where the column is narrower than the word, the cell ends in an ellipsis and the tooltip has the whole word' {
        $s = $script:W.Sev_min
        $s.Found | Should -BeTrue
        if ($s.Shown) {
            $s.Trims | Should -BeTrue
            if ($s.Cut) { $s.Tip | Should -Be 'Review required' }
        }
    }
    It 'the plan gives the column the room of its longest word wherever the message keeps its own' {
        (Get-MspkiGuiGridColumnPlan -Width 1500).Severity | Should -BeGreaterOrEqual 116
        (Get-MspkiGuiGridColumnPlan -Width 920).Severity | Should -BeGreaterOrEqual 116
        $xaml = [IO.File]::ReadAllText((Join-Path $script:RepoRoot 'src\Gui\MainWindow.xaml'))
        $xaml | Should -Match '(?s)x:Name="ColSeverity".{0,400}?TextTrimming" Value="CharacterEllipsis".{0,200}?ToolTip" Value="\{Binding SeverityText\}"'
    }
}

Describe 'A6A-37: the template chips can be reached from the palette' {
    It 'has an entry for "On no CA", "AD and the CA disagree" and "With findings"' {
        $script:W.PaletteChipActions | Should -Be 'pki:c:Nowhere,pki:c:Disagree,pki:c:Risks'
    }
    It 'the entry opens the template matrix with that chip on, and the rows are filtered' {
        $script:W.ChipTab | Should -Be 'TabPki'
        $script:W.ChipNoneOn | Should -BeTrue
        $script:W.ChipRows | Should -Be ([int]$script:W.ChipNoneCount)
        $script:W.ChipShowing | Should -Match ('^Showing {0} of ' -f $script:W.ChipNoneCount)
    }
}

Describe 'A6A-36: F6 from a grid row lands on something a screen reader can announce' {
    It 'the focus is inside the details pane, on a control of it (or the pane has a name)' {
        $script:W.F6GridHadFocus | Should -BeTrue
        $script:W.F6InPane | Should -BeTrue
        ((-not $script:W.F6OnHost) -or [bool]$script:W.F6Name) | Should -BeTrue
        $script:W.HostName | Should -Be 'Details'
    }
}

Describe 'A6A-18: a read-only value box that is a Tab stop shows where the keyboard focus is' {
    It 'has a focus visual (or is not a Tab stop)' {
        ($script:W.ValueTextFocus -or -not $script:W.ValueTextTabStop) | Should -BeTrue
    }
}

Describe 'A6A-21: with one CA chosen, its column is the first CA column of the template matrix' {
    It 'the sample has several CA columns in their own order' {
        $script:W.CaColumns | Should -BeGreaterThan 2
        $script:W.OrderAll | Should -Be ((2..($script:W.CaColumns + 1)) -join ',')
    }
    It 'the chosen CA (the last one) moves to the first CA column and is inside the grid' {
        $script:W.ChosenDisplayIndex | Should -Be 2
        $script:W.ChosenRightEdge | Should -BeLessOrEqual $script:W.GridWidth
    }
    It 'choosing "All" puts the columns back in their own order' {
        $script:W.OrderBack | Should -Be $script:W.OrderAll
    }
    It 'the order is one pure rule' {
        ((Get-MspkiGuiPkiColumnOrder -Count 4 -First 2) -join ',') | Should -Be '2,0,1,3'
        ((Get-MspkiGuiPkiColumnOrder -Count 4 -First -1) -join ',') | Should -Be '0,1,2,3'
        ((Get-MspkiGuiPkiColumnOrder -Count 3 -First 9) -join ',') | Should -Be '0,1,2'
        (Get-MspkiGuiPkiColumnOrder -Count 0 -First 0).Length | Should -Be 0
    }
}
