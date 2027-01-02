# GUI-8 Priority 2 (docs/PQC-DESIGN.md section 8; docs/GUI-DESIGN.md section 18), window side: the "Quantum Readiness" page. The view
# model is built by GuiQuantum.ps1 from Inventory.QuantumReadiness (nothing is computed again and nothing is contacted). The page has
# no fix scripts and never changes the PKI score (owner decision D53); its only writes are the two exports, into the run's folder.

function Get-MspkiGuiQuantumState {
    # The page's own state (the view on show, the filters, the sort), created on first use.
    $g = $script:MspkiGui
    if ($null -eq $g.Quantum) { $g.Quantum = @{ View = $null; Stale = $true; Silent = $false; SortBy = 'ClassOrder'; Descending = $false; Shown = @(); Loaded = $false } }
    return $g.Quantum
}

function Reset-MspkiGuiQuantumPage {
    <#
    .SYNOPSIS
    Empties the page (a new run starts, or other results are about to be shown) and shows its "no results yet" state.
    #>
    [CmdletBinding()]
    param()
    $g = $script:MspkiGui
    $ui = $g.Ui
    if ($null -eq $ui.TabQuantum) { return }
    $q = Get-MspkiGuiQuantumState
    $q.View = $null; $q.Stale = $false; $q.Shown = @(); $q.Loaded = $false
    $empty = Get-MspkiGuiQuantumView -Data $null
    $ui.TabQuantum.DataContext = $null
    $ui.QrGrid.ItemsSource = $null
    $ui.TxtQrEmptyTitle.Text = [string]$empty.EmptyTitle; $ui.TxtQrEmptyText.Text = [string]$empty.EmptyText
    $ui.QrEmpty.Visibility = 'Visible'; $ui.QrScroll.Visibility = 'Collapsed'
    if ($null -ne $ui.OvQuantum) { $ui.OvQuantum.Visibility = 'Collapsed' }
}

function Set-MspkiGuiQuantumStale {
    <#
    .SYNOPSIS
    Other results are on show: the page is built again the next time it is opened (at once when it is the page on show), and the
    Overview's Quantum Readiness line follows now (it is one cheap read of the stage).
    #>
    [CmdletBinding()]
    param([switch]$Loaded)
    $g = $script:MspkiGui
    $ui = $g.Ui
    if ($null -eq $ui.TabQuantum) { return }
    $q = Get-MspkiGuiQuantumState
    $q.Stale = $true; $q.Loaded = [bool]$Loaded
    try { Update-MspkiGuiQuantumOverview } catch { $null = $_ }
    if ($ui.Tabs.SelectedItem -eq $ui.TabQuantum) { Update-MspkiGuiQuantumPage }
}

function Update-MspkiGuiQuantumOverview {
    # The Overview's Quantum Readiness line: the stage in a few words and the way to the page. Hidden when the results have no section.
    $g = $script:MspkiGui
    $ui = $g.Ui
    if ($null -eq $ui.OvQuantum) { return }
    $line = Get-MspkiGuiQuantumOverviewLine -Data $g.Data
    if ($null -eq $line) { $ui.OvQuantum.Visibility = 'Collapsed'; $ui.OvQuantum.DataContext = $null; return }
    $ui.OvQuantum.DataContext = $line
    $ui.OvQuantum.Visibility = 'Visible'
}

function Update-MspkiGuiQuantumPage {
    <#
    .SYNOPSIS
    Puts the Quantum Readiness of the results on show on the page: the stage, the timeline, the hierarchies, the inventory, the plan
    and learning cards and what the run read. Does nothing when the page already shows these results (-Force builds it again).
    #>
    [CmdletBinding()]
    param([switch]$Force)
    $g = $script:MspkiGui
    $ui = $g.Ui
    if ($null -eq $ui.TabQuantum) { return }
    $q = Get-MspkiGuiQuantumState
    if (-not $q.Stale -and -not $Force) { return }
    $q.Stale = $false
    $view = Get-MspkiGuiQuantumView -Data $g.Data -ReadOnly:([bool]$q.Loaded)
    $q.View = $view
    if ($view.State -ne 'Ready') {
        $ui.TabQuantum.DataContext = $null; $ui.QrGrid.ItemsSource = $null; $q.Shown = @()
        $ui.TxtQrEmptyTitle.Text = [string]$view.EmptyTitle; $ui.TxtQrEmptyText.Text = [string]$view.EmptyText
        $ui.QrEmpty.Visibility = 'Visible'; $ui.QrScroll.Visibility = 'Collapsed'
        return
    }
    $ui.TabQuantum.DataContext = $view
    $ui.QrEmpty.Visibility = 'Collapsed'; $ui.QrScroll.Visibility = 'Visible'
    $ui.QrScroll.ScrollToTop()
    # The two NIST lines in the engine's own words (the key under the timeline).
    $lines = @($view.Timeline.Lines)
    $ui.TxtQrLine1.Text = $(if ($lines.Count -gt 0) { [string]$lines[0].Label } else { '' })
    $ui.TxtQrLine2.Text = $(if ($lines.Count -gt 1) { [string]$lines[1].Label } else { '' })
    $ui.TxtQrNoHierarchy.Visibility = $(if (@($view.Hierarchies).Count -eq 0) { 'Visible' } else { 'Collapsed' })
    $ui.QrHierarchies.Visibility = $(if (@($view.Hierarchies).Count -eq 0) { 'Collapsed' } else { 'Visible' })
    $ui.TxtQrNoPlan.Visibility = $(if ($view.Cards.HasPlan) { 'Collapsed' } else { 'Visible' })
    $ui.TxtQrScope.Visibility = $(if ([string]$view.Coverage.Scope) { 'Visible' } else { 'Collapsed' })
    try { Set-MspkiGuiQuantumColumn } catch { $null = $_ }
    # The filters start on "All"; the table starts by class (post-quantum first), as the classes are listed.
    $q.Silent = $true
    try {
        $inv = $view.Inventory
        $ui.FltQr.Text = ''
        $ui.CmbQrClass.ItemsSource = [string[]]@($inv.Classes); $ui.CmbQrClass.SelectedIndex = 0
        $ui.CmbQrFamily.ItemsSource = [string[]]@($inv.Families); $ui.CmbQrFamily.SelectedIndex = 0
        $ui.CmbQrHierarchy.ItemsSource = [string[]]@($inv.Hierarchies); $ui.CmbQrHierarchy.SelectedIndex = 0
        $ui.CmbQrTouchpoint.ItemsSource = [string[]]@($inv.Touchpoints); $ui.CmbQrTouchpoint.SelectedIndex = 0
        $ui.CmbQrSort.ItemsSource = [string[]]@($ui.QrGrid.Columns | ForEach-Object { [string]$_.Header })
        $q.SortBy = 'ClassOrder'; $q.Descending = $false
        $ui.CmbQrSort.SelectedIndex = 2
        $ui.BtnQrSortDir.IsChecked = $false
    }
    finally { $q.Silent = $false }
    $ui.BtnQrExportCsv.IsEnabled = [bool]$view.CanExport; $ui.BtnQrExportJson.IsEnabled = [bool]$view.CanExport
    Update-MspkiGuiQuantumGrid
}

function Set-MspkiGuiQuantumColumn {
    <#
    .SYNOPSIS
    The hierarchy and learning cards stand side by side where the page is wide enough for two readable columns, and under each other
    where it is not (the minimum window, 150 % scaling).
    #>
    [CmdletBinding()]
    param()
    $ui = $script:MspkiGui.Ui
    $w = [double]$ui.QrScroll.ActualWidth
    if ($w -le 0) { return }
    $cols = Get-MspkiGuiQuantumColumnCount -Width $w
    foreach ($list in @($ui.QrHierarchies, $ui.QrLearn)) {
        $panel = Find-MspkiGuiQuantumPanel -List $list
        if ($null -ne $panel -and $panel.Columns -ne $cols) { $panel.Columns = $cols }
    }
    # The inventory's columns for this width: no sideways scrolling; the least needed columns leave first (GuiQuantum.ps1).
    $q = Get-MspkiGuiQuantumState
    $kc = 8; $sc = 23
    if ($null -ne $q.View -and $q.View.State -eq 'Ready') { $kc = [math]::Max(8, [int]$q.View.Inventory.KeyChars); $sc = [math]::Max(8, [int]$q.View.Inventory.SignatureChars) }
    $plan = Get-MspkiGuiQuantumColumnPlan -Width $w -KeyChars $kc -SignatureChars $sc
    foreach ($col in $ui.QrGrid.Columns) {
        $key = [string]$col.SortMemberPath
        if ($null -eq $plan.PSObject.Properties[$key]) { continue }
        $cw = [double]$plan.$key
        $vis = $(if ($cw -gt 0) { [System.Windows.Visibility]::Visible } else { [System.Windows.Visibility]::Collapsed })
        if ($col.Visibility -ne $vis) { $col.Visibility = $vis }
        if ($cw -gt 0 -and [math]::Abs($col.ActualWidth - $cw) -gt 0.5) { $col.Width = New-Object System.Windows.Controls.DataGridLength($cw) }
    }
    # Without the Item column the name cell says what kind of item the row is.
    # GUI-9: without the "Found at" column the name cell says where the row was found (alone, or after the kind of item).
    $ui.QrGrid.Tag = $(if ([double]$plan.ItemText -le 0) { 'NoItem' } elseif ([double]$plan.Touchpoint -le 0) { 'NoPlace' } else { '' })
    # The timeline's name and date columns give room to the bars on a narrow page.
    $narrow = ($w -lt 900)
    $ui.QrScroll.Tag = $(if ($narrow) { 'Narrow' } else { '' })
}

function Find-MspkiGuiQuantumPanel {
    # The UniformGrid that lays out a card list (the items panel of the list), or $null before the list has been laid out.
    param($List)
    if ($null -eq $List) { return $null }
    $todo = New-Object System.Collections.Queue
    $todo.Enqueue($List)
    $steps = 0
    while ($todo.Count -gt 0 -and $steps -lt 12) {
        $steps++
        $x = $todo.Dequeue()
        $n = [System.Windows.Media.VisualTreeHelper]::GetChildrenCount($x)
        for ($i = 0; $i -lt $n; $i++) {
            $c = [System.Windows.Media.VisualTreeHelper]::GetChild($x, $i)
            if ($c -is [System.Windows.Controls.Primitives.UniformGrid]) { return $c }
            $todo.Enqueue($c)
        }
    }
    return $null
}

function Update-MspkiGuiQuantumGrid {
    <#
    .SYNOPSIS
    The inventory rows that pass the search and the filters, in the chosen order, and the line that says how many are on show.
    #>
    [CmdletBinding()]
    param()
    $g = $script:MspkiGui
    $ui = $g.Ui
    $q = Get-MspkiGuiQuantumState
    if ($null -eq $q.View -or $q.View.State -ne 'Ready') { return }
    $inv = $q.View.Inventory
    $pick = { param($combo) if ($null -ne $combo.SelectedItem) { [string]$combo.SelectedItem } else { '' } }
    $rows = @(Select-MspkiGuiQuantumRow -Rows @($inv.Rows) -Class (& $pick $ui.CmbQrClass) -Family (& $pick $ui.CmbQrFamily) -Hierarchy (& $pick $ui.CmbQrHierarchy) `
            -Touchpoint (& $pick $ui.CmbQrTouchpoint) -Search ([string]$ui.FltQr.Text) -SortBy ([string]$q.SortBy) -Descending:([bool]$q.Descending))
    $q.Shown = $rows
    $ui.QrGrid.ItemsSource = $rows
    $dir = $(if ($q.Descending) { [System.ComponentModel.ListSortDirection]::Descending } else { [System.ComponentModel.ListSortDirection]::Ascending })
    foreach ($c in $ui.QrGrid.Columns) { $c.SortDirection = $(if ([string]$c.SortMemberPath -eq [string]$q.SortBy) { $dir } else { $null }) }
    $filtered = ($rows.Count -ne [int]$inv.Total)
    $ui.TxtQrShowing.Text = $(if ($filtered) { 'Showing {0} of {1}' -f $rows.Count, (Format-MspkiGuiCount -Count ([int]$inv.Total) -Singular 'item') } else { Format-MspkiGuiCount -Count ([int]$inv.Total) -Singular 'item' })
    $ui.BtnQrClear.IsEnabled = $filtered -or [bool][string]$ui.FltQr.Text
    $ui.TxtQrSortDir.Text = $(if ($q.Descending) { 'Descending' } else { 'Ascending' })
    if ($rows.Count -eq 0) {
        $ui.TxtQrGridEmpty.Text = $(if ([int]$inv.Total -eq 0) { Get-MspkiGuiNoneText -What 'certificate or CRL' } else { Get-MspkiGuiNoMatchText -What 'item' })
        $ui.BtnQrEmptyClear.Visibility = $(if ([int]$inv.Total -eq 0) { 'Collapsed' } else { 'Visible' })
        $ui.QrGridEmpty.Visibility = 'Visible'
    }
    else { $ui.QrGridEmpty.Visibility = 'Collapsed' }
}

function Clear-MspkiGuiQuantumFilter {
    # The search and the four filters back to "All" (the order stays).
    $ui = $script:MspkiGui.Ui
    $q = Get-MspkiGuiQuantumState
    $q.Silent = $true
    try { $ui.FltQr.Text = ''; foreach ($c in @($ui.CmbQrClass, $ui.CmbQrFamily, $ui.CmbQrHierarchy, $ui.CmbQrTouchpoint)) { if ($c.Items.Count -gt 0) { $c.SelectedIndex = 0 } } }
    finally { $q.Silent = $false }
    Update-MspkiGuiQuantumGrid
}

function Set-MspkiGuiQuantumSort {
    <#
    .SYNOPSIS
    Sorts the inventory by one column. -Toggle (a click on a column heading): the same column turns its order around, another column
    starts ascending. The "Sort by" box and the order button follow, so the keyboard and the mouse show the same thing.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$SortBy, [switch]$Descending, [switch]$Toggle)
    $ui = $script:MspkiGui.Ui
    $q = Get-MspkiGuiQuantumState
    $desc = [bool]$Descending
    if ($Toggle) { $desc = $(if ([string]$q.SortBy -eq $SortBy) { -not [bool]$q.Descending } else { $false }) }
    $q.SortBy = $SortBy; $q.Descending = $desc
    $q.Silent = $true
    try {
        $i = 0
        foreach ($c in $ui.QrGrid.Columns) { if ([string]$c.SortMemberPath -eq $SortBy) { $ui.CmbQrSort.SelectedIndex = $i; break }; $i++ }
        $ui.BtnQrSortDir.IsChecked = $desc
    }
    finally { $q.Silent = $false }
    Update-MspkiGuiQuantumGrid
}

function Open-MspkiGuiQuantumCertificate {
    # A bar of the timeline or a chip of a hierarchy: the CA certificate sheet of that certificate (a notice when the run holds none).
    param([AllowEmptyString()][string]$Thumbprint = '')
    if (-not $Thumbprint) { [void](Show-MspkiGuiToast -Text 'The run on show does not hold this CA certificate.' -Tone Info); return $false }
    return (Open-MspkiGuiCaCertSheet -Thumbprint $Thumbprint)
}

function Export-MspkiGuiQuantumInventory {
    <#
    .SYNOPSIS
    Writes the whole cryptographic inventory of the results on show to a file in the run's output folder (never anywhere else): CSV
    (one row per certificate or CRL) or JSON (the stage, the hierarchies, what was read and the rows), built by the engine's own
    converters, so the files are the same as the run's QuantumInventory files. Returns the path, or '' when nothing was written.
    #>
    [CmdletBinding()]
    param([ValidateSet('Csv', 'Json')][string]$Format = 'Csv')
    $g = $script:MspkiGui
    $q = Get-MspkiGuiQuantumState
    if ($null -eq $q.View -or $q.View.State -ne 'Ready' -or -not $q.View.CanExport) { [void](Show-MspkiGuiToast -Text 'There is no inventory to export.' -Tone Info); return '' }
    $folder = ''
    if ($null -ne $g.Data -and $g.Data.OutputFolder) { $folder = [string]$g.Data.OutputFolder }
    $rootFull = [System.IO.Path]::GetFullPath($g.OutputRoot).TrimEnd('\') + '\'
    if (-not $folder -or -not ([System.IO.Path]::GetFullPath($folder).TrimEnd('\') + '\').StartsWith($rootFull, [System.StringComparison]::OrdinalIgnoreCase)) { $folder = $g.OutputRoot }
    $ext = $(if ($Format -eq 'Csv') { 'csv' } else { 'json' })
    $path = Join-Path $folder ('QuantumInventory-{0}.{1}' -f [DateTime]::Now.ToString('yyyyMMdd-HHmmss'), $ext)
    try {
        $mod = Get-Module -Name MspkiHealthCheck
        $runInfo = $null; if ($null -ne $g.Data -and $null -ne $g.Data.PSObject.Properties['RunInfo']) { $runInfo = $g.Data.RunInfo }
        & $mod {
            param($p, $model, $csv, $info)
            [void](Use-MspkiOutputFolder -Path (Split-Path -Parent $p))
            if ($csv) { Write-MspkiOutputFile -Path $p -Content (Add-MspkiCsvToolVersion -Csv (ConvertTo-MspkiQuantumInventoryCsv -Model $model) -ToolVersion $(if ($null -ne $info) { [string]$info.ToolVersion } else { '' })) -Bom }
            else { Write-MspkiOutputFile -Path $p -Content (ConvertTo-MspkiQuantumInventoryJson -Model $model -RunInfo $info) }
        } $path $q.View.Model ($Format -eq 'Csv') $runInfo
        $g.LastExport = $path
        $n = Format-MspkiGuiCount -Count ([int]$q.View.Inventory.Total) -Singular 'item'
        Set-MspkiGuiState -Text ('Exported {0} to {1}' -f $n, (Split-Path -Leaf $path)) -State Done
        if (-not (Show-MspkiGuiToast -Title 'Export finished' -Text ('{0} written to {1}' -f $n, $path) -Tone Good)) { Show-MspkiGuiMessage -Text ('Exported {0} to:{1}{2}' -f $n, [Environment]::NewLine, $path) -Title 'Export finished' }
        return $path
    }
    catch {
        if (-not (Show-MspkiGuiToast -Title 'Export failed' -Text ('The file could not be written: {0}' -f $_.Exception.Message) -Tone Bad)) { Show-MspkiGuiMessage -Text ('The file could not be written: {0}' -f $_.Exception.Message) -Title 'Export failed' }
        return ''
    }
}

function Initialize-MspkiGuiQuantumPage {
    <#
    .SYNOPSIS
    Wires the Quantum Readiness page: the bars and chips (the CA certificate sheet), the cards (their finding, their sources), the
    inventory's search, filters, sort and exports, and the Overview's line that opens the page.
    #>
    [CmdletBinding()]
    param()
    $g = $script:MspkiGui
    $ui = $g.Ui
    if ($null -eq $ui.TabQuantum) { return }
    [void](Get-MspkiGuiQuantumState)
    $btnClick = [System.Windows.Controls.Primitives.ButtonBase]::ClickEvent

    # Timeline bars and hierarchy chips: the CA certificate sheet.
    $openCert = [System.Windows.RoutedEventHandler]{ param($s, $e) try { [void](Open-MspkiGuiQuantumCertificate -Thumbprint ([string](& $script:MspkiGuiTagOf $e))) } catch { $null = $_ }; $e.Handled = $true }
    $ui.QrBars.AddHandler($btnClick, $openCert)
    $ui.QrHierarchies.AddHandler($btnClick, $openCert)
    # Plan cards: "Open the finding" goes to the Findings page; a source copies its address (the window opens no browser).
    $cardClick = [System.Windows.RoutedEventHandler]{
        param($s, $e)
        try {
            $tag = [string](& $script:MspkiGuiTagOf $e)
            if (-not $tag) { return }
            if ($tag -match '^(?i)https?://') { if (Set-MspkiGuiClipboard -Text $tag) { [void](Show-MspkiGuiToast -Text ('Address copied: {0}' -f $tag) -Tone Info) } }
            else { Show-MspkiGuiFinding -Id $tag }
        }
        catch { $null = $_ }
        $e.Handled = $true
    }
    $ui.QrPlan.AddHandler($btnClick, $cardClick)
    $ui.QrLearn.AddHandler($btnClick, $cardClick)

    # Inventory: search, filters, sort (the box, the order button, a column heading), clear, exports.
    $refresh = { if (-not (Get-MspkiGuiQuantumState).Silent) { try { Update-MspkiGuiQuantumGrid } catch { $null = $_ } } }
    $ui.FltQr.Add_TextChanged($refresh)
    foreach ($c in @($ui.CmbQrClass, $ui.CmbQrFamily, $ui.CmbQrHierarchy, $ui.CmbQrTouchpoint)) { $c.Add_SelectionChanged($refresh) }
    $ui.CmbQrSort.Add_SelectionChanged({
            $s = Get-MspkiGuiQuantumState
            if ($s.Silent) { return }
            $u = $script:MspkiGui.Ui
            $i = [int]$u.CmbQrSort.SelectedIndex
            if ($i -lt 0 -or $i -ge $u.QrGrid.Columns.Count) { return }
            try { Set-MspkiGuiQuantumSort -SortBy ([string]$u.QrGrid.Columns[$i].SortMemberPath) -Descending:([bool]$s.Descending) } catch { $null = $_ }
        })
    $ui.BtnQrSortDir.Add_Click({
            $s = Get-MspkiGuiQuantumState
            try { Set-MspkiGuiQuantumSort -SortBy ([string]$s.SortBy) -Descending:([bool]$script:MspkiGui.Ui.BtnQrSortDir.IsChecked) } catch { $null = $_ }
        })
    $ui.QrGrid.Add_Sorting({
            param($s, $e)
            $e.Handled = $true
            try { Set-MspkiGuiQuantumSort -SortBy ([string]$e.Column.SortMemberPath) -Toggle } catch { $null = $_ }
        })
    $ui.BtnQrClear.Add_Click({ try { Clear-MspkiGuiQuantumFilter } catch { $null = $_ } })
    $ui.BtnQrEmptyClear.Add_Click({ try { Clear-MspkiGuiQuantumFilter; [void]$script:MspkiGui.Ui.FltQr.Focus() } catch { $null = $_ } })
    $ui.BtnQrExportCsv.Add_Click({ try { [void](Export-MspkiGuiQuantumInventory -Format Csv) } catch { $null = $_ } })
    $ui.BtnQrExportJson.Add_Click({ try { [void](Export-MspkiGuiQuantumInventory -Format Json) } catch { $null = $_ } })
    Set-MspkiGuiGridTabStop -Grid $ui.QrGrid
    # Enter on a row of a CA certificate opens its sheet (the same sheet as its bar).
    $ui.QrGrid.Add_PreviewKeyDown({
            param($s, $e)
            if ($e.Key -ne [System.Windows.Input.Key]::Enter -and $e.Key -ne [System.Windows.Input.Key]::Return) { return }
            $row = $s.SelectedItem
            if ($null -eq $row -or -not $row.IsCaCertificate) { return }
            $e.Handled = $true
            try { [void](Open-MspkiGuiQuantumCertificate -Thumbprint ([string]$row.Thumbprint)) } catch { $null = $_ }
        })
    $ui.QrGrid.Add_MouseDoubleClick({
            param($s, $e)
            $row = $s.SelectedItem
            if ($null -eq $row -or -not $row.IsCaCertificate) { return }
            try { [void](Open-MspkiGuiQuantumCertificate -Thumbprint ([string]$row.Thumbprint)) } catch { $null = $_ }
        })
    # The mouse wheel over the table scrolls the table while it can, and the page when the table is at its end (the table is inside
    # the page's own scroll area).
    $ui.QrGrid.Add_PreviewMouseWheel({
            param($s, $e)
            try {
                $sv = Find-MspkiGuiQuantumScroll -Root $s
                $atEnd = ($null -eq $sv) -or ($sv.ScrollableHeight -le 0) -or ($e.Delta -gt 0 -and $sv.VerticalOffset -le 0) -or ($e.Delta -lt 0 -and $sv.VerticalOffset -ge $sv.ScrollableHeight)
                if (-not $atEnd) { return }
                $e.Handled = $true
                $page = $script:MspkiGui.Ui.QrScroll
                $page.ScrollToVerticalOffset($page.VerticalOffset - $e.Delta)
            }
            catch { $null = $_ }
        })
    $ui.QrScroll.Add_SizeChanged({ try { Set-MspkiGuiQuantumColumn } catch { $null = $_ } })
    # The Overview's line.
    if ($null -ne $ui.BtnOvQuantum) { $ui.BtnOvQuantum.Add_Click({ try { Select-MspkiGuiTab -Index 10 } catch { $null = $_ } }) }
    Reset-MspkiGuiQuantumPage
}

function Find-MspkiGuiQuantumScroll {
    # The table's own scroll viewer (the first one under it), or $null.
    param($Root)
    if ($null -eq $Root) { return $null }
    $todo = New-Object System.Collections.Queue
    $todo.Enqueue($Root)
    $steps = 0
    while ($todo.Count -gt 0 -and $steps -lt 16) {
        $steps++
        $x = $todo.Dequeue()
        $n = [System.Windows.Media.VisualTreeHelper]::GetChildrenCount($x)
        for ($i = 0; $i -lt $n; $i++) {
            $c = [System.Windows.Media.VisualTreeHelper]::GetChild($x, $i)
            if ($c -is [System.Windows.Controls.ScrollViewer]) { return $c }
            $todo.Enqueue($c)
        }
    }
    return $null
}
