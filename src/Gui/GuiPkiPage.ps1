# "CAs and templates" page (GUI-1; docs/GUI-DESIGN.md section 11), window side. The hierarchy rows, the matrix table and the issued-
# certificate table are computed in the background worker (Invoke-MspkiGuiPkiJob, pure, in GuiPki.ps1); this file only hands finished
# data to the lists and grids, so the window's thread never works on more than what is on screen. Nothing is written except the two
# exports the user asks for (CSV files in the run's own folder). Loaded by GuiApp.ps1.

$script:MspkiGuiPkiIssuedColumns = @('CA', 'RequestId', 'Template', 'Requester', 'CommonName', 'ValidFrom', 'ValidTo', 'Serial', 'Status')
# FINISH-1 Part C: the columns of the Addresses table as Copy and Export CSV write them (the values as recorded, not the words on screen).
$script:MspkiGuiPkiAddrColumns = @('Url', 'KindText', 'ResultText', 'Contacted', 'Dns', 'Tcp', 'Tls', 'Http', 'Content', 'StatusCode', 'FoundIn', 'CAs', 'FindingIds')
$script:MspkiGuiPkiAddrHead = @('Address', 'Kind', 'Result', 'Contacted', 'DNS', 'TCP', 'TLS', 'HTTP', 'Content', 'Status code', 'Found in', 'CA', 'Findings')

function Reset-MspkiGuiPkiPage {
    # Forgets what the page showed (a new run starts, or another results file is about to be shown) and shows the empty state.
    [CmdletBinding()]
    param([string]$Text = '')
    $g = $script:MspkiGui
    $ui = $g.Ui
    if ($null -eq $ui -or $null -eq $ui.PkiHierList) { return }
    $g.Pki = $null; $g.PkiPalette = $null
    $g.PkiIssued = @{ Text = ''; Ca = ''; Quick = ''; Sort = 'RequestId ASC'; SortPath = 'RequestId'; SortDesc = $false; Seq = 0; Loaded = $false; Loading = $false; Rows = 0; Shown = 0; Error = ''; Chars = @{}; CaCount = 1 }
    $g.PkiBack = New-Object System.Collections.Stack
    $g.PkiSilent = $true
    try {
        $ui.PkiHierList.ItemsSource = $null
        $ui.PkiGrid.ItemsSource = $null
        $ui.PkiIssuedGrid.ItemsSource = $null
        $ui.PkiAddrGrid.ItemsSource = $null; $ui.FltPkiAddr.Text = ''; $ui.ChipPkiAddrNot.IsChecked = $false; $ui.TxtPkiAddrSummary.Text = ''; $ui.TxtPkiAddrShowing.Text = ''
        while ($ui.PkiGrid.Columns.Count -gt 2) { $ui.PkiGrid.Columns.RemoveAt($ui.PkiGrid.Columns.Count - 1) }
        foreach ($n in 'PkiTileList', 'PkiNoticeList', 'PkiIssuedStateCaList') { $ui[$n].ItemsSource = $null }
        $ui.FltPki.Text = ''; $ui.FltPkiIssued.Text = ''
        foreach ($n in 'FltPkiCa', 'FltPkiPurpose', 'FltPkiIssuedCa') { $ui[$n].ItemsSource = @('All'); $ui[$n].SelectedIndex = 0 }
        foreach ($n in 'ChipPkiPub', 'ChipPkiNone', 'ChipPkiDis', 'ChipPkiRisk') { $ui[$n].IsChecked = $false }
        $ui.ChipPkiAll.IsChecked = $true
        foreach ($n in 'RunPkiAll', 'RunPkiPub', 'RunPkiNone', 'RunPkiDis', 'RunPkiRisk') { $ui[$n].Text = '' }
    }
    finally { $g.PkiSilent = $false }
    $ui.TxtPkiHierSummary.Text = ''; $ui.TxtPkiTplShowing.Text = ''; $ui.TxtPkiIssuedShowing.Text = ''
    $ui.PkiQuickChip.Visibility = 'Collapsed'
    # GUI-10: without its own text the page says what every waiting page says (and that a run is going on when one is).
    $ui.TxtPkiEmpty.Text = $(if ($Text) { $Text } else { Get-MspkiGuiWaitText -What 'the CAs and their templates' -Running ($null -ne $g.Run) -Arriving ([bool]$g.WaitArriving) })
    $ui.BtnPkiRun.Visibility = $(if (-not $Text -and ($null -ne $g.Run -or [bool]$g.WaitArriving)) { 'Collapsed' } else { 'Visible' })
    $ui.PkiEmptyPanel.Visibility = 'Visible'
    $ui.PkiHost.Content = Get-MspkiGuiEmptyPane -Text 'Select a CA or a template to see its details.'
    # GUI-7 Priority 3: the watch-list keeps the user's addresses (their results of the old run go); 'This computer' empties.
    try { Reset-MspkiGuiCertsPage } catch { $null = $_ }
}

function Update-MspkiGuiPkiData {
    <#
    .SYNOPSIS
    A run is on show: asks the background worker for the hierarchy, the matrix table and the issued-certificate summary. The page fills
    in when they arrive (Complete-MspkiGuiPkiJob).
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Data)
    $g = $script:MspkiGui
    $ui = $g.Ui
    $ui.TxtPkiEmpty.Text = 'Building the hierarchy and the template matrix...'
    $ui.BtnPkiRun.Visibility = 'Collapsed'
    $ui.PkiEmptyPanel.Visibility = 'Visible'
    Request-MspkiGuiMapJob -Kind Pki -Options @{ Inventory = $Data.Inventory; Findings = @($Data.Findings | Where-Object { $null -ne $_ }); RunInfo = $Data.RunInfo; OutputFolder = [string]$Data.OutputFolder }
    # GUI-7 Priority 3: the watch-list and this computer's certificates of the run on show (small lists, built here).
    try { Update-MspkiGuiCertsData -Data $Data } catch { $null = $_ }
}

function Get-MspkiGuiPkiMode {
    $ui = $script:MspkiGui.Ui
    if ([bool]$ui.RbPkiTpl.IsChecked) { return 'Templates' }
    if ([bool]$ui.RbPkiIssued.IsChecked) { return 'Issued' }
    if ([bool]$ui.RbPkiAddr.IsChecked) { return 'Addresses' }
    # GUI-7 Priority 3: the user's watch-list and this computer's certificates.
    if ([bool]$ui.RbPkiWatch.IsChecked) { return 'Watch' }
    if ([bool]$ui.RbPkiLocal.IsChecked) { return 'Local' }
    return 'Hierarchy'
}

function Set-MspkiGuiPkiView {
    <#
    .SYNOPSIS
    Shows one of the page's three views. The issued-certificate rows are read the first time their view is shown.
    #>
    [CmdletBinding()]
    param([ValidateSet('Hierarchy', 'Templates', 'Issued', 'Addresses', 'Watch', 'Local', '')][string]$Mode = '')
    $g = $script:MspkiGui
    $ui = $g.Ui
    if ($Mode -eq 'Hierarchy') { $ui.RbPkiHier.IsChecked = $true } elseif ($Mode -eq 'Templates') { $ui.RbPkiTpl.IsChecked = $true } elseif ($Mode -eq 'Issued') { $ui.RbPkiIssued.IsChecked = $true } elseif ($Mode -eq 'Addresses') { $ui.RbPkiAddr.IsChecked = $true }
    elseif ($Mode -eq 'Watch') { $ui.RbPkiWatch.IsChecked = $true } elseif ($Mode -eq 'Local') { $ui.RbPkiLocal.IsChecked = $true }
    $m = Get-MspkiGuiPkiMode
    $ui.PkiHierPanel.Visibility = $(if ($m -eq 'Hierarchy') { 'Visible' } else { 'Collapsed' })
    $ui.PkiTplPanel.Visibility = $(if ($m -eq 'Templates') { 'Visible' } else { 'Collapsed' })
    $ui.PkiIssuedPanel.Visibility = $(if ($m -eq 'Issued') { 'Visible' } else { 'Collapsed' })
    $ui.PkiAddrPanel.Visibility = $(if ($m -eq 'Addresses') { 'Visible' } else { 'Collapsed' })
    $ui.PkiWatchPanel.Visibility = $(if ($m -eq 'Watch') { 'Visible' } else { 'Collapsed' })
    $ui.PkiLocalPanel.Visibility = $(if ($m -eq 'Local') { 'Visible' } else { 'Collapsed' })
    # GUI-7 Priority 3a: the watch-list is the user's own list, so it is there before any run (the other views need results).
    if ($null -eq $g.Pki) {
        if ($m -eq 'Watch') { Update-MspkiGuiWatchPane } else { $ui.PkiHost.Content = Get-MspkiGuiEmptyPane -Text 'Select a CA or a template to see its details.' }
        return
    }
    if ($m -eq 'Issued') { Request-MspkiGuiPkiIssuedLoad; Update-MspkiGuiPkiIssuedColumns }
    # The pane follows the view when the view changes; coming back to the page keeps what the pane showed.
    $c = $ui.PkiHost.Content
    if ([string]$g.Pki.Mode -ne $m -or $null -eq $c -or $null -eq $c.PSObject.Properties['Kind'] -or [string]$c.Kind -notin @('Pki', 'Finding', 'Entity')) { $g.Pki.Mode = $m; Update-MspkiGuiPkiPaneForView }
    Request-MspkiGuiExplainUpdate
}

function Update-MspkiGuiPkiPaneForView {
    <#
    .SYNOPSIS
    The details pane belongs to the view on show: the selected CA in Hierarchy, the selected template (or the CA chosen in the CA filter)
    in Templates, and in Issued certificates the certificate that is selected, else the summary (by CA, top templates, top requesters).
    #>
    [CmdletBinding()]
    param()
    $g = $script:MspkiGui
    $ui = $g.Ui
    if ($null -eq $g.Pki) { return }
    $g.PkiBack = New-Object System.Collections.Stack
    switch (Get-MspkiGuiPkiMode) {
        'Hierarchy' {
            $row = $ui.PkiHierList.SelectedItem
            if ($null -ne $row) { Show-MspkiGuiPkiPane -Tag ([string]$row.Tag) } else { $ui.PkiHost.Content = Get-MspkiGuiEmptyPane -Text 'Select a CA to see what it serves.' }
        }
        'Templates' {
            $rv = $ui.PkiGrid.SelectedItem
            $i = [int]$ui.FltPkiCa.SelectedIndex - 1
            if ($rv -is [System.Data.DataRowView]) { Show-MspkiGuiPkiPane -Tag ('tpl:' + [string]$rv['Name']) }
            elseif ($i -ge 0 -and $i -lt @($g.Pki.Matrix.Columns).Count) { Show-MspkiGuiPkiPane -Tag ('pkica:' + [string]@($g.Pki.Matrix.Columns)[$i].Key) }
            else { $ui.PkiHost.Content = Get-MspkiGuiEmptyPane -Text 'Select a template to see what it issues, who may request it and where it is published.' }
        }
        'Issued' {
            $rv = $ui.PkiIssuedGrid.SelectedItem
            if ($g.Pki.Issued.HasRows -and $rv -is [System.Data.DataRowView]) { Show-MspkiGuiPkiIssuedRow -Row $rv }
            elseif ($g.Pki.Issued.HasRows) { Set-MspkiGuiPkiPaneContent -Pane (Get-MspkiGuiIssuedSummaryPane -View $g.Pki.Issued -Labels $g.Pki.View.Labels) }
            # GUI-2 A3: a "no rows" state uses the pane: the result for each CA, what the option reads, what to do.
            else { $ui.PkiHost.Content = Get-MspkiGuiIssuedStatePane -View $g.Pki.Issued -Labels $g.Pki.View.Labels }
        }
        'Addresses' {
            $rv = $ui.PkiAddrGrid.SelectedItem
            if ($rv -is [System.Data.DataRowView]) { Show-MspkiGuiPkiPane -Tag ('addr:' + [string]$rv['Url']) }
            else { $ui.PkiHost.Content = Get-MspkiGuiEmptyPane -Text 'Select an address to see where the run found it and what each check saw.' }
        }
        'Watch' { Update-MspkiGuiWatchPane }
        'Local' { Update-MspkiGuiLocalPane }
    }
}

function Set-MspkiGuiPkiAddressData {
    <#
    .SYNOPSIS
    FINISH-1 Part C: hands the Addresses view of a run (Get-MspkiGuiAddressView, made by the background worker) to the page: the
    table, the two filter lists, the summary line and the state when there is no row.
    #>
    [CmdletBinding()]
    param([AllowNull()]$View)
    $g = $script:MspkiGui
    $ui = $g.Ui
    $old = $g.PkiSilent; $g.PkiSilent = $true
    try {
        $ui.FltPkiAddr.Text = ''; $ui.ChipPkiAddrNot.IsChecked = $false
        $ui.FltPkiAddrKind.ItemsSource = $(if ($null -ne $View) { @($View.Kinds) } else { @('All') }); $ui.FltPkiAddrKind.SelectedIndex = 0
        $ui.FltPkiAddrResult.ItemsSource = $(if ($null -ne $View) { @($View.Results) } else { @('All') }); $ui.FltPkiAddrResult.SelectedIndex = 0
        if ($null -ne $View) { $View.View.RowFilter = '' }
        foreach ($c in $ui.PkiAddrGrid.Columns) { $c.SortDirection = $null }
        # (Not through $( ): a subexpression would unroll the view into a fixed array of rows, and the filter would never reach the grid.)
        if ($null -ne $View) { $ui.PkiAddrGrid.ItemsSource = $View.View } else { $ui.PkiAddrGrid.ItemsSource = $null }
    }
    finally { $g.PkiSilent = $old }
    $ui.TxtPkiAddrSummary.Text = $(if ($null -ne $View -and [string]$View.State -eq 'Populated') { [string]$View.Summary } else { 'Addresses' })
    Update-MspkiGuiPkiAddressFilter
}

function Update-MspkiGuiPkiAddressFilter {
    <#
    .SYNOPSIS
    Applies the search, the two lists and the "Not contacted" chip to the Addresses table (a native row filter), and keeps the
    "Showing" line, the buttons and the empty state true to the rows on show.
    #>
    [CmdletBinding()]
    param()
    $g = $script:MspkiGui
    $ui = $g.Ui
    $v = $(if ($null -ne $g.Pki) { $g.Pki.Addresses } else { $null })
    $populated = ($null -ne $v -and [string]$v.State -eq 'Populated')
    $shown = 0; $filter = ''
    if ($populated) {
        $kind = $(if ([int]$ui.FltPkiAddrKind.SelectedIndex -gt 0) { [string]$ui.FltPkiAddrKind.SelectedItem } else { '' })
        $res = $(if ([int]$ui.FltPkiAddrResult.SelectedIndex -gt 0) { [string]$ui.FltPkiAddrResult.SelectedItem } else { '' })
        $filter = Get-MspkiGuiAddressFilter -Text ([string]$ui.FltPkiAddr.Text) -Kind $kind -Result $res -NotContacted ([bool]$ui.ChipPkiAddrNot.IsChecked)
        if ([string]$v.View.RowFilter -ne $filter) { $v.View.RowFilter = $filter }
        $shown = [int]$v.View.Count
    }
    $total = $(if ($populated) { [int]$v.Counts.Addresses } else { 0 })
    $ui.TxtPkiAddrShowing.Text = $(if (-not $populated) { '' } elseif ($shown -eq $total) { 'Showing all {0}' -f (Format-MspkiGuiCount -Count $total -Singular 'address' -Plural 'addresses') } else { 'Showing {0} of {1}' -f $shown, (Format-MspkiGuiCount -Count $total -Singular 'address' -Plural 'addresses') })
    foreach ($n in 'BtnPkiAddrExport', 'BtnPkiAddrCopy') { $ui[$n].IsEnabled = ($shown -gt 0) }
    $ui.BtnPkiAddrClear.IsEnabled = [bool]$filter
    $ui.PkiAddrFilters.Visibility = $(if ($populated) { 'Visible' } else { 'Collapsed' })
    $ui.PkiAddrFooter.Visibility = $(if ($populated) { 'Visible' } else { 'Collapsed' })
    if ($populated -and $shown -gt 0) { $ui.PkiAddrEmpty.Visibility = 'Collapsed' }
    else {
        if ($populated) { $ui.TxtPkiAddrEmptyTitle.Text = 'No address matches'; $ui.TxtPkiAddrEmptyText.Text = 'No address of this run matches the search and the filters.'; $ui.BtnPkiAddrEmptyClear.Visibility = 'Visible' }
        else {
            $running = ($null -ne $g.Run)
            $ui.TxtPkiAddrEmptyTitle.Text = $(if ($null -ne $v) { [string]$v.EmptyTitle } elseif ($running) { 'The run is in progress' } else { 'No results yet' })
            $ui.TxtPkiAddrEmptyText.Text = $(if ($null -ne $v) { [string]$v.EmptyText } elseif ($running) { 'This view shows every address of the run when it finishes; the Overview shows the run live.' } else { 'Run the health check, or open an earlier run, to see every address the run found.' })
            $ui.BtnPkiAddrEmptyClear.Visibility = 'Collapsed'
        }
        $ui.PkiAddrEmpty.Visibility = 'Visible'
    }
    # The pane never shows an address that the table does not show: when the filters took the selected row away, the pane goes back
    # to the hint of the view (found from the frames, FINISH-1 D2).
    if ((Get-MspkiGuiPkiMode) -eq 'Addresses' -and $null -eq $ui.PkiAddrGrid.SelectedItem) {
        $c = $ui.PkiHost.Content
        if ($null -ne $c -and $null -ne $c.PSObject.Properties['Sub'] -and [string]$c.Sub -eq 'Address') { Update-MspkiGuiPkiPaneForView }
    }
    Update-MspkiGuiPkiAddressFilterMode
}

function Update-MspkiGuiPkiAddressFilterMode {
    <#
    .SYNOPSIS
    GUI-7 W-13: on a short window the kind and result filters of the Addresses view are behind the "Filters" button (the rule and the
    button of the Findings page), so the table shows two rows more; the button says how many filters are on.
    #>
    [CmdletBinding()]
    param()
    $g = $script:MspkiGui
    if ($null -eq $g) { return }
    $ui = $g.Ui
    if ($null -eq $ui.BtnPkiAddrFilters -or $null -eq $ui.PkiAddrFilterBlock -or $null -eq $ui.PkiAddrPanel) { return }
    $compact = Test-MspkiGuiFindingsCompact -PanelHeight ([double]$ui.PkiAddrPanel.ActualHeight)
    $btn = $(if ($compact) { 'Visible' } else { 'Collapsed' })
    $block = $(if (-not $compact -or [bool]$ui.BtnPkiAddrFilters.IsChecked) { 'Visible' } else { 'Collapsed' })
    if ([string]$ui.BtnPkiAddrFilters.Visibility -ne $btn) { $ui.BtnPkiAddrFilters.Visibility = $btn }
    if ([string]$ui.PkiAddrFilterBlock.Visibility -ne $block) { $ui.PkiAddrFilterBlock.Visibility = $block }
    $n = 0
    foreach ($c in @('FltPkiAddrKind', 'FltPkiAddrResult')) { if ([int]$ui[$c].SelectedIndex -gt 0) { $n++ } }
    if ([bool]$ui.ChipPkiAddrNot.IsChecked) { $n++ }
    $t = Get-MspkiGuiFilterButtonText -Count $n
    if ([string]$ui.TxtPkiAddrFiltersBtn.Text -ne [string]$t.Text) {
        $ui.TxtPkiAddrFiltersBtn.Text = [string]$t.Text
        [System.Windows.Automation.AutomationProperties]::SetName($ui.BtnPkiAddrFilters, [string]$t.Name)
    }
}

function Update-MspkiGuiPkiAddressColumns {
    # The Addresses table shows the columns that fit its width (Get-MspkiGuiAddressColumnPlan), so it never needs a horizontal scroll
    # bar; what does not fit is in the row's details pane.
    $ui = $script:MspkiGui.Ui
    $w = [double]$ui.PkiAddrGrid.ActualWidth
    if ($w -le 0) { return }
    $plan = Get-MspkiGuiAddressColumnPlan -Width $w
    $vis = { param([bool]$on) if ($on) { [System.Windows.Visibility]::Visible } else { [System.Windows.Visibility]::Collapsed } }
    foreach ($n in 'ColAddrDns', 'ColAddrTcp', 'ColAddrTls', 'ColAddrHttp', 'ColAddrContent') { $v = (& $vis ([bool]$plan.Layers)); if ($ui[$n].Visibility -ne $v) { $ui[$n].Visibility = $v } }
    $v = (& $vis ([bool]$plan.Found)); if ($ui.ColAddrFound.Visibility -ne $v) { $ui.ColAddrFound.Visibility = $v }
    $kw = New-Object System.Windows.Controls.DataGridLength([double]$plan.KindWidth)
    if ([double]$ui.ColAddrKind.Width.Value -ne [double]$plan.KindWidth) { $ui.ColAddrKind.Width = $kw }
}

function Clear-MspkiGuiPkiAddressFilter {
    # Removes the search and the filters of the Addresses view (one refresh of the table).
    $g = $script:MspkiGui
    $ui = $g.Ui
    $g.PkiSilent = $true
    try { $ui.FltPkiAddr.Text = ''; $ui.FltPkiAddrKind.SelectedIndex = 0; $ui.FltPkiAddrResult.SelectedIndex = 0; $ui.ChipPkiAddrNot.IsChecked = $false } finally { $g.PkiSilent = $false }
    Update-MspkiGuiPkiAddressFilter
}

function Set-MspkiGuiPkiAddressQuick {
    <#
    .SYNOPSIS
    The Addresses view with one quick filter: all, failing, or not contacted (from the palette).
    #>
    [CmdletBinding()]
    param([ValidateSet('all', 'failing', 'notcontacted')][string]$What = 'all')
    $g = $script:MspkiGui
    $ui = $g.Ui
    Set-MspkiGuiPkiView -Mode Addresses
    if ($null -eq $g.Pki) { return }
    $g.PkiSilent = $true
    try {
        $ui.FltPkiAddr.Text = ''; $ui.FltPkiAddrKind.SelectedIndex = 0; $ui.FltPkiAddrResult.SelectedIndex = 0; $ui.ChipPkiAddrNot.IsChecked = ($What -eq 'notcontacted')
        if ($What -eq 'failing') { $i = [array]::IndexOf(@($ui.FltPkiAddrResult.ItemsSource), 'Failing'); if ($i -ge 0) { $ui.FltPkiAddrResult.SelectedIndex = $i } }
    }
    finally { $g.PkiSilent = $false }
    Update-MspkiGuiPkiAddressFilter
}

function Show-MspkiGuiPkiIssuedRow {
    # One issued certificate in the details pane, with links to its template and its CA on this page.
    param([Parameter(Mandatory = $true)]$Row)
    $g = $script:MspkiGui
    if ($null -eq $g.Pki) { return }
    $h = @{}
    foreach ($c in 'CA', 'RequestText', 'Template', 'Requester', 'CommonName', 'ValidFrom', 'ValidTo', 'Serial', 'Status', 'Unpublished') { $v = $Row[$c]; if ($v -is [System.DBNull]) { $v = $null }; $h[$c] = $v }
    # Template names by lower-case name (the CA records a version 1 template by its name), and CA rows by name.
    $names = @{}; foreach ($k in $g.Pki.Matrix.ByName.Keys) { $names[([string]$k).ToLowerInvariant()] = [string]$k }
    $keys = @{}; foreach ($r in @($g.Pki.View.Rows)) { if ($r.Enterprise) { $keys[[string]$r.CAName] = [string]$r.Key } }
    $g.PkiBack = New-Object System.Collections.Stack
    $g.Ui.PkiHost.Content = Get-MspkiGuiIssuedRowPane -Row $h -AsOf (Get-MspkiGuiPkiAsOf) -TemplateNames $names -CaKeys $keys
}

function Update-MspkiGuiPkiIssuedColumns {
    # The issued table shows what fits, whole (GUI-2 A1 and C1; REVIEW-GUI-1 D13): the plan is pure (Get-MspkiGuiIssuedColumnPlan), from
    # the table's width, the longest value of each column and the user's choice in the column chooser. Applied only when it changed.
    $g = $script:MspkiGui
    $ui = $g.Ui
    $w = [double]$ui.PkiIssuedGrid.ActualWidth
    if ($w -le 0) { return }
    # Seven summary tiles need about 110 px each for their full labels; below that they carry the short ones.
    $ui.PkiTileList.Tag = $(if ($w -lt 790) { 'Narrow' } else { '' })
    $st = $g.PkiIssued
    if ($null -eq $g.PkiIssuedChoice) { $g.PkiIssuedChoice = @{} }
    $plan = Get-MspkiGuiIssuedColumnPlan -Width $w -Chars $st.Chars -CaCount ([int]$st.CaCount) -Choice $g.PkiIssuedChoice
    $sig = (@($plan.Columns | ForEach-Object { '{0}:{1}:{2}' -f $_.Name, [int]$_.Visible, [int]$_.Width }) -join '|')
    if ([string]$g.PkiIssuedPlanSig -eq $sig) { return }
    # A guard (GUI-2): a table whose own width followed its columns once made this run for ever (the container was sized to its content;
    # fixed in the markup). Should a width ever follow the columns again, the plan on show stays after six changes within two seconds.
    $now = [DateTime]::UtcNow
    $recent = New-Object 'System.Collections.Generic.List[datetime]'
    foreach ($t in @($g.PkiIssuedPlanTimes)) { if ($null -ne $t -and ($now - $t).TotalSeconds -lt 2) { $recent.Add($t) } }
    if ($recent.Count -ge 6) { return }
    $recent.Add($now); $g.PkiIssuedPlanTimes = $recent
    $g.PkiIssuedPlanSig = $sig
    $map = @{ CA = 'ColIssCa'; Request = 'ColIssRequest'; Template = 'ColIssTemplate'; Requester = 'ColIssRequester'; CommonName = 'ColIssCommonName'; ValidFrom = 'ColIssFrom'; ValidTo = 'ColIssTo'; Serial = 'ColIssSerial'; Status = 'ColIssStatus' }
    foreach ($c in $plan.Columns) {
        $col = $ui[$map[[string]$c.Name]]
        if ($null -eq $col) { continue }
        $col.Visibility = $(if ($c.Visible) { 'Visible' } else { 'Collapsed' })
        # The star column takes what is left; every other column has the width its longest value needs.
        if ($c.Star) { $col.Width = New-Object System.Windows.Controls.DataGridLength(1, [System.Windows.Controls.DataGridLengthUnitType]::Star) }
        else { $col.Width = New-Object System.Windows.Controls.DataGridLength([double]$c.Width) }
    }
    $ui.PkiColumnList.ItemsSource = @($plan.Choices)
    # GUI-7 W-24: where the names do not fit whole, a name takes a second line before it is cut (the style reads the table's Tag).
    $ui.PkiIssuedGrid.Tag = $(if ([bool]$plan.Cut) { 'Wrap' } else { '' })
    # The domain every requester shares is said once, in the column header, and left out of the rows (the tooltip has the whole account).
    $dom = ''; if ($st.Chars.ContainsKey('RequesterDomain')) { $dom = [string]$st.Chars.RequesterDomain }
    $ui.ColIssRequester.Header = $(if ($dom) { 'Requester ({0})' -f $dom } else { 'Requester' })
}

function Set-MspkiGuiPkiIssuedColumn {
    # The column chooser: one column on or off by the user (-Name ''  with -Reset forgets every choice and shows what fits again).
    param([string]$Name = '', [bool]$Show = $true, [switch]$Reset)
    $g = $script:MspkiGui
    if ($null -eq $g.PkiIssuedChoice -or $Reset) { $g.PkiIssuedChoice = @{} }
    if (-not $Reset -and $Name) { $g.PkiIssuedChoice[$Name] = $Show }
    $g.PkiIssuedPlanSig = ''; $g.PkiIssuedPlanTimes = $null
    Update-MspkiGuiPkiIssuedColumns
}

function New-MspkiGuiPkiCaColumn {
    # One CA column of the matrix: header = the CA and its hierarchy; cell = the icon (in its tone) and the word of the cell state.
    # The cell template is fixed markup with the column's number in its three bindings (the row's W, G and T columns of that CA).
    param([Parameter(Mandatory = $true)]$Column)
    $ui = $script:MspkiGui.Ui
    $i = [int]$Column.Index
    # GUI-2: the template of column i is the same for every run. It is built once, from element factories (no markup is parsed: parsing
    # twenty templates took most of the time a new run needs to appear), and kept. A glyph in its tone, then the word of the cell, side
    # by side in a dock panel. LAB-7: both are drawn only (styles PkiCellIcon and PkiCellWord), so that a filter, a chip or a sort of a
    # large matrix is quick in a used window too: Windows' accessibility service is told of every text of a cell by itself, and the cell
    # already says its template, its CA and its state in words. Without the file of the window's font the word is a text, as before.
    if ($null -eq $script:MspkiGuiPkiCellTemplates) { $script:MspkiGuiPkiCellTemplates = @{} }
    if (-not $script:MspkiGuiPkiCellTemplates.ContainsKey($i)) {
        $tbType = [System.Windows.Controls.TextBlock]; $drawn = [System.Windows.Documents.Glyphs]
        $panel = New-Object System.Windows.FrameworkElementFactory([System.Windows.Controls.DockPanel])
        $glyph = New-Object System.Windows.FrameworkElementFactory($drawn)
        $glyph.SetResourceReference([System.Windows.FrameworkElement]::StyleProperty, 'PkiCellIcon')
        $glyph.SetBinding([System.Windows.FrameworkElement]::TagProperty, (New-Object System.Windows.Data.Binding(('[T{0}]' -f $i))))
        $glyph.SetBinding($drawn::UnicodeStringProperty, (New-Object System.Windows.Data.Binding(('[G{0}]' -f $i))))
        if ($null -ne $ui.TabPki.TryFindResource('F.TextFile')) {
            $word = New-Object System.Windows.FrameworkElementFactory($drawn)
            $word.SetResourceReference([System.Windows.FrameworkElement]::StyleProperty, 'PkiCellWord')
            $word.SetBinding($drawn::UnicodeStringProperty, (New-Object System.Windows.Data.Binding(('[W{0}]' -f $i))))
        }
        else {
            # (The word needs no style of its own: the cell centres its content, and the glyph centres itself beside the word.)
            $word = New-Object System.Windows.FrameworkElementFactory($tbType)
            $word.SetBinding($tbType::TextProperty, (New-Object System.Windows.Data.Binding(('[W{0}]' -f $i))))
        }
        $panel.AppendChild($glyph); $panel.AppendChild($word)
        # Nothing is built in an empty cell (most cells of a large matrix are empty): the content appears only with a word to show.
        $ctl = [System.Windows.Controls.Control]
        $inner = New-Object System.Windows.Controls.ControlTemplate($ctl)
        # (The two styles are looked up in the cell's own template first, so no cell walks up the window for them.)
        foreach ($n in 'PkiCellIcon', 'PkiCellWord') { $s = $ui.TabPki.TryFindResource($n); if ($null -ne $s) { $inner.Resources.Add($n, $s) } }
        $inner.VisualTree = $panel
        $inner.Seal()
        $show = New-Object System.Windows.Style($ctl)
        $show.Setters.Add((New-Object System.Windows.Setter([System.Windows.UIElement]::FocusableProperty, $false)))
        $show.Setters.Add((New-Object System.Windows.Setter($ctl::TemplateProperty, $inner)))
        $none = New-Object System.Windows.DataTrigger
        $none.Binding = New-Object System.Windows.Data.Binding(('[W{0}]' -f $i)); $none.Value = ''
        $none.Setters.Add((New-Object System.Windows.Setter($ctl::TemplateProperty, $null)))
        $show.Triggers.Add($none)
        $cell = New-Object System.Windows.FrameworkElementFactory($ctl)
        $cell.SetResourceReference([System.Windows.FrameworkElement]::StyleProperty, 'PkiCell')
        $dt = New-Object System.Windows.DataTemplate
        $dt.Resources.Add('PkiCell', $show)
        $dt.VisualTree = $cell
        $dt.Seal()
        $script:MspkiGuiPkiCellTemplates[$i] = $dt
    }
    $col = New-Object System.Windows.Controls.DataGridTemplateColumn
    $col.CellTemplate = $script:MspkiGuiPkiCellTemplates[$i]
    # A name too long for one line of the default column width takes both header lines (the page code updates it when the width changes).
    if ($null -eq $Column.PSObject.Properties['TwoLine']) { $Column | Add-Member -NotePropertyName TwoLine -NotePropertyValue ((([string]$Column.Label).Length * 6.8) -gt (118 - 22)) -Force }
    # The three resources every column shares are looked up once per window.
    if ($null -eq $script:MspkiGui.PkiColumnParts) { $script:MspkiGui.PkiColumnParts = @{ Header = $ui.TabPki.FindResource('PkiCaHeader'); HeaderStyle = $ui.TabPki.FindResource('PkiHeader'); CellStyle = $ui.TabPki.FindResource('PkiCell') } }
    $parts = $script:MspkiGui.PkiColumnParts
    $col.Header = $Column
    $col.HeaderTemplate = $parts.Header
    # FIX-3 B1 (REVIEW-GUI-1 D5): a screen reader hears the CA's name for the header (not the header object's text) and, for each cell,
    # the template, the CA and the cell's state in words (the row's A<i> column; "not published" for an empty cell).
    $hs = New-Object System.Windows.Style([System.Windows.Controls.Primitives.DataGridColumnHeader], $parts.HeaderStyle)
    $hs.Setters.Add((New-Object System.Windows.Setter([System.Windows.Automation.AutomationProperties]::NameProperty, [string]$Column.Name)))
    $col.HeaderStyle = $hs
    $cs = New-Object System.Windows.Style([System.Windows.Controls.DataGridCell], $parts.CellStyle)
    $cs.Setters.Add((New-Object System.Windows.Setter([System.Windows.Automation.AutomationProperties]::NameProperty, (New-Object System.Windows.Data.Binding(('[A{0}]' -f $i))))))
    $col.CellStyle = $cs
    $col.SortMemberPath = 'R{0}' -f $i
    $col.Width = New-Object System.Windows.Controls.DataGridLength(118)
    $col.MinWidth = 96
    return $col
}

function Set-MspkiGuiCaCardPlace {
    # B1: the Overview's CA cards follow the hierarchy (root first, hierarchy by hierarchy) and each says where its CA sits.
    param([AllowNull()]$Hierarchy)
    $ui = $script:MspkiGui.Ui
    $cards = @($ui.CaList.ItemsSource | Where-Object { $null -ne $_ })
    $ui.BtnOpenHierarchy.Visibility = $(if ($cards.Count -gt 0 -and $null -ne $Hierarchy) { 'Visible' } else { 'Collapsed' })
    if ($cards.Count -eq 0 -or $null -eq $Hierarchy) { return }
    $byName = @{}; foreach ($c in $cards) { $byName[[string]$c.Name] = $c }
    $sorted = New-Object System.Collections.ArrayList
    foreach ($pl in @(Get-MspkiGuiCaCardPlace -Hierarchy $Hierarchy -Names ([string[]]@($cards | ForEach-Object { [string]$_.Name })))) {
        if (-not $byName.ContainsKey([string]$pl.Name)) { continue }
        $c = $byName[[string]$pl.Name]
        $c | Add-Member -NotePropertyName Place -NotePropertyValue ([string]$pl.Place) -Force
        [void]$sorted.Add($c)
    }
    if ($sorted.Count -eq $cards.Count) { $ui.CaList.ItemsSource = $sorted.ToArray() }
}
function Complete-MspkiGuiPkiJob {
    # A job of this page came back from the worker: the page's data (Pki), or the issued-certificate rows or a view of them.
    param([Parameter(Mandatory = $true)]$Result)
    $g = $script:MspkiGui
    $ui = $g.Ui
    if ($Result.Kind -in @('Issued', 'IssuedView')) { Complete-MspkiGuiPkiIssuedJob -Result $Result; return }
    if ($null -ne $Result.PSObject.Properties['Error'] -and $Result.Error) { Reset-MspkiGuiPkiPage -Text ('The hierarchy and the template matrix could not be built: {0}' -f $Result.Error); $ui.BtnPkiRun.Visibility = 'Collapsed'; return }
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $view = $Result.View
    $table = $Result.Matrix
    $g.Pki = @{ View = $view; Matrix = $table; HasMatrix = [bool]$Result.HasMatrix; Issued = $Result.Issued; MatrixView = $null; Chip = 'All'; Mode = ''; BuildMs = [int]$Result.Ms }
    $g.PkiBack = New-Object System.Collections.Stack
    $g.Pki.Addresses = $(if ($null -ne $Result.PSObject.Properties['Addresses']) { $Result.Addresses } else { $null })
    $g.PkiSilent = $true
    try {
        # Hierarchy
        $rows = @($view.Rows)
        $ui.PkiHierList.ItemsSource = $rows
        # GUI-2 C2: what the rows add up to, for a small estate on a tall window (shown only when it fits: Update-MspkiGuiPkiWideMode).
        $ui.PkiGlanceList.ItemsSource = @(Get-MspkiGuiPkiGlance -View $view -TemplateCount $(if ([bool]$Result.HasMatrix -and $null -ne $table -and $null -ne $table.Table) { [int]$table.Table.Rows.Count } else { -1 }))
        # The Overview's CA cards follow the hierarchy: in a short step of their own (the Overview is not the page on show here).
        $hierModel = $view.Model
        [void]$g.Window.Dispatcher.BeginInvoke([System.Windows.Threading.DispatcherPriority]::Background, [System.Action]{ try { $q = $script:MspkiGui; if ($null -ne $q.Pki -and $null -ne $q.Pki.View) { Set-MspkiGuiCaCardPlace -Hierarchy $q.Pki.View.Model } } catch { $null = $_ } })
        $null = $hierModel
        $cv = [System.Windows.Data.CollectionViewSource]::GetDefaultView($ui.PkiHierList.ItemsSource)
        if ($null -ne $cv) { $cv.GroupDescriptions.Clear(); [void]$cv.GroupDescriptions.Add((New-Object System.Windows.Data.PropertyGroupDescription('Group'))) }
        $ui.TxtPkiHierSummary.Text = [string]$view.Summary
        # Matrix: one column per CA in hierarchy order, the rows as a native view (published first, then by name).
        while ($ui.PkiGrid.Columns.Count -gt 2) { $ui.PkiGrid.Columns.RemoveAt($ui.PkiGrid.Columns.Count - 1) }
        foreach ($c in @($table.Columns)) { $ui.PkiGrid.Columns.Add((New-MspkiGuiPkiCaColumn -Column $c)) }
        $g.PkiGridSized = $false
        foreach ($c in $ui.PkiGrid.Columns) { $c.SortDirection = $null }
        $dv = $Result.MatrixView
        $g.Pki.MatrixView = $dv
        $ui.PkiGrid.ItemsSource = $dv
        if ($dv.Count -gt 0) { $ui.PkiGrid.SelectedIndex = 0 }
        $k = $table.Counts
        $ui.RunPkiAll.Text = [string]$k.Templates; $ui.RunPkiPub.Text = [string]$k.Published; $ui.RunPkiNone.Text = [string]$k.Nowhere; $ui.RunPkiDis.Text = [string]$k.Disagree; $ui.RunPkiRisk.Text = [string]$k.WithRisks
        foreach ($n in 'ChipPkiPub', 'ChipPkiNone', 'ChipPkiDis', 'ChipPkiRisk') { $ui[$n].IsChecked = $false }
        $ui.ChipPkiAll.IsChecked = $true
        $ui.FltPki.Text = ''
        # The box shows the short CA names of the column headers (GUI-1 round 2: a full name was cut inside the box); it selects by position.
        $ui.FltPkiCa.ItemsSource = @('All') + @($table.Columns | ForEach-Object { $(if ([string]$_.Label) { [string]$_.Label } else { [string]$_.Name }) }); $ui.FltPkiCa.SelectedIndex = 0
        $ui.FltPkiPurpose.ItemsSource = @('All') + @($table.Purposes); $ui.FltPkiPurpose.SelectedIndex = 0
        if (@($table.NotRead).Count -gt 0) {
            # GUI-2 A3 (D9): one line on screen, names first; the whole sentence is the line's tooltip and its accessible name (its Tag).
            $note = Get-MspkiGuiPkiNotReadNote -Names @($table.NotRead) -Labels $view.Labels
            $ui.TxtPkiTplNote.Text = [string]$note.Short
            $ui.TxtPkiTplNote.Tag = [string]$note.Full
            $ui.PkiTplNote.Visibility = 'Visible'
        }
        else { $ui.PkiTplNote.Visibility = 'Collapsed' }
        # Issued certificates: the state of the run; the rows are read when the view is first shown.
        Show-MspkiGuiPkiIssuedState
        # FINISH-1 Part C: the Addresses view (its table was made by the worker).
        Set-MspkiGuiPkiAddressData -View $g.Pki.Addresses
    }
    finally { $g.PkiSilent = $false }
    Update-MspkiGuiPkiMatrixFilter
    # The page's own empty states.
    if ($rows.Count -eq 0) {
        $d = $g.Data
        $ui.TxtPkiEmpty.Text = $(if ($null -ne $d -and -not (Test-MspkiGuiAdRead -Data $d)) { Get-MspkiGuiAdNotReadText -Data $d -WithAdvice } else { 'No CA was found in this run: Active Directory lists no Enterprise CA and holds no CA certificate.' })
        $ui.BtnPkiRun.Visibility = 'Collapsed'
        $ui.PkiEmptyPanel.Visibility = 'Visible'
        $ui.PkiHost.Content = Get-MspkiGuiEmptyPane -Text 'There is no CA to show.'
    }
    else {
        $ui.PkiEmptyPanel.Visibility = 'Collapsed'
        $ui.PkiHierList.SelectedIndex = 0
    }
    Set-MspkiGuiPkiView
    Update-MspkiGuiPkiWideMode
    # The palette finds every CA and every template of this page by name.
    try { $g.PkiPalette = @($Result.Palette); Add-MspkiGuiPkiPalette } catch { $null = $_ }
    $g.Pki.ApplyMs = [int]$sw.ElapsedMilliseconds
}

function Update-MspkiGuiPkiWideMode {
    # Wide screens get one more column in the hierarchy (key and signature); narrow ones keep the five that matter.
    $ui = $script:MspkiGui.Ui
    $w = [double]$ui.PkiHierList.ActualWidth
    if ($script:MspkiGui.SnapshotMode -and $w -le 0) { return }
    $wide = ($w -ge 1020)
    $ui.PkiHierList.Tag = $(if ($wide) { 'Wide' } else { '' })
    $ui.TxtPkiHierHostHead.Visibility = $(if ($wide) { 'Visible' } else { 'Collapsed' })
    $ui.TxtPkiHierKeyHead.Visibility = $(if ($w -ge 1240) { 'Visible' } else { 'Collapsed' })
    # The Issued column is there only when the run read what at least one CA issued.
    $g = $script:MspkiGui
    # ...and when there is room for it (at the minimum size the count is in the CA's pane and on the Issued certificates view).
    # GUI-9: room means the five columns before it at their widest badges plus its own 92 (measured: 728 to 754). At 650 the column
    # was switched on in a 1280-wide window (a 1920 x 1080 screen at 150 %) and then stood outside the list, where nobody saw it.
    $ui.TxtPkiHierIssuedHead.Visibility = $(if ($null -ne $g.Pki -and ([bool]$g.Pki.View.AnyIssued -or [bool]$g.Pki.View.IssuedAsked) -and ($w -ge 760 -or $w -le 0)) { 'Visible' } else { 'Collapsed' })
    # GUI-2 C2: the "At a glance" cards under the rows, only when the rows leave room for them. The height asked is the whole panel's,
    # which does not change when the cards come or go, so showing them cannot start a layout loop.
    if ($null -ne $g.Pki -and $null -ne $g.Pki.View) {
        $fit = Test-MspkiGuiPkiGlanceFit -PanelHeight ([double]$ui.PkiHierPanel.ActualHeight) -Rows (@($g.Pki.View.Rows).Count) -Groups ([int]$g.Pki.View.Hierarchies) -RightsRows (@($g.Pki.View.Rows | Where-Object { $null -ne $_.PSObject.Properties['HasRights'] -and [bool]$_.HasRights }).Count)
        $want = $(if ($fit -and $w -ge 900) { 'Visible' } else { 'Collapsed' })
        if ([string]$ui.PkiGlance.Visibility -ne $want) { $ui.PkiGlance.Visibility = $want }
    }
    # The matrix: three layouts by width. Narrow keeps three CA columns on screen at the minimum size; wide shows the template's own name
    # beside its display name.
    $gw = [double]$ui.PkiGrid.ActualWidth
    if ($gw -gt 0) {
        $mode = $(if ($gw -ge 940) { 'Wide' } elseif ($gw -lt 660) { 'Narrow' } else { '' })
        if ([string]$ui.PkiGrid.Tag -ne $mode -or -not $g.PkiGridSized) {
            $g.PkiGridSized = $true
            $ui.PkiGrid.Tag = $mode
            $nameW = 212; $riskW = 118; $caW = 118
            if ($mode -eq 'Wide') {
                # GUI-2 A1 (D12): the name column is as wide as its longest row needs (display name and, in grey, the template's own name),
                # within 320 to 560 px, so that neither ends in an ellipsis where there is room.
                $caW = 150
                $need = 400; if ($null -ne $g.Pki -and $null -ne $g.Pki.Matrix -and $null -ne $g.Pki.Matrix.PSObject.Properties['NameWidth']) { $need = [int]$g.Pki.Matrix.NameWidth }
                # (30 px are kept for the vertical scroll bar and the grid's own edges.)
                $room = [math]::Floor($gw - 30 - $riskW - ([math]::Max(1, $ui.PkiGrid.Columns.Count - 2) * $caW))
                $nameW = Get-MspkiGuiPkiNameWidth -Need $need -Room $room
            }
            elseif ($mode -eq 'Narrow') {
                # GUI-1 round 1: at the minimum size the template name takes what three CA columns leave (names were cut at 184 px).
                # (GUI-2: 102 px a CA column, so that "AD says so" is whole. 44 px are kept for the vertical scroll bar and the grid's own
                # edges: with less, three CA columns bring a horizontal scroll bar, which costs a row.)
                $riskW = 84; $caW = 102
                $shownCas = [math]::Min(3, [math]::Max(1, $ui.PkiGrid.Columns.Count - 2))
                $nameW = [math]::Max(176, [math]::Min(320, [math]::Floor($gw - 44 - $riskW - ($shownCas * $caW))))
            }
            $ui.ColPkiName.Width = New-Object System.Windows.Controls.DataGridLength($nameW)
            $ui.ColPkiRisk.Width = New-Object System.Windows.Controls.DataGridLength($riskW)
            # A CA name that does not fit one line of its header takes both lines; the hierarchy then stays in the tooltip and the
            # accessible name (GUI-2 A3: the header is 44 px at every size).
            $tpl = $(if ($null -ne $g.PkiColumnParts) { $g.PkiColumnParts.Header } else { $ui.TabPki.FindResource('PkiCaHeader') })
            for ($i = 2; $i -lt $ui.PkiGrid.Columns.Count; $i++) {
                $col = $ui.PkiGrid.Columns[$i]
                $col.Width = New-Object System.Windows.Controls.DataGridLength($caW)
                $h = $col.Header
                if ($null -ne $h -and $null -ne $h.PSObject.Properties['Label']) {
                    # From the letter count (about 6.8 px a letter in the header's type): no text is measured, and a header is drawn again
                    # only when its answer changes.
                    $two = ((([string]$h.Label).Length * 6.8) -gt ($caW - 22))
                    if ($null -eq $h.PSObject.Properties['TwoLine']) { $h | Add-Member -NotePropertyName TwoLine -NotePropertyValue $two -Force }
                    elseif ([bool]$h.TwoLine -ne $two) { $h.TwoLine = $two; $col.HeaderTemplate = $null; $col.HeaderTemplate = $tpl }
                }
            }
            # The legend is one line under the grid where it fits (about 700 px); below that it is behind the Legend button.
            $inline = ($gw -ge 700)
            $ui.PkiTplLegend.Visibility = $(if ($inline) { 'Visible' } else { 'Collapsed' })
            $ui.BtnPkiLegend.Visibility = $(if ($inline) { 'Collapsed' } else { 'Visible' })
            if ($inline) { $ui.PopPkiLegend.IsOpen = $false }
        }
    }
}

function Update-MspkiGuiPkiMatrixFilter {
    <#
    .SYNOPSIS
    Applies the search, the chip, the CA and the purpose to the matrix (a native row filter: no PowerShell runs per row), and says how
    many templates are on show. Choosing a CA also opens that CA in the details pane: what it serves.
    #>
    [CmdletBinding()]
    param()
    $g = $script:MspkiGui
    $ui = $g.Ui
    if ($g.PkiSilent -or $null -eq $g.Pki -or $null -eq $g.Pki.MatrixView) { return }
    $dv = $g.Pki.MatrixView
    $caIndex = [int]$ui.FltPkiCa.SelectedIndex - 1
    # FINISH-1 B2 (AUDIT-6A A6A-21): the chosen CA's column is the first CA column (it was the fourth, off-screen at the minimum size).
    $caCols = $ui.PkiGrid.Columns
    $order = Get-MspkiGuiPkiColumnOrder -Count ($caCols.Count - 2) -First $caIndex
    for ($k = 0; $k -lt $order.Length; $k++) { $col = $caCols[2 + [int]$order[$k]]; if ([int]$col.DisplayIndex -ne (2 + $k)) { $col.DisplayIndex = 2 + $k } }
    $purpose = ''; if ([int]$ui.FltPkiPurpose.SelectedIndex -gt 0) { $purpose = [string]$ui.FltPkiPurpose.SelectedItem }
    $filter = Get-MspkiGuiPkiMatrixFilter -Text ([string]$ui.FltPki.Text) -Chip ([string]$g.Pki.Chip) -CaIndex $caIndex -Purpose $purpose
    if ([string]$dv.RowFilter -ne $filter) { $dv.RowFilter = $filter }
    $total = [int]$g.Pki.Matrix.Counts.Templates
    $shown = [int]$dv.Count
    $ui.TxtPkiTplShowing.Text = $(if ($total -eq 0) { '' } elseif ($shown -eq $total) { 'Showing all {0}' -f (Format-MspkiGuiCount -Count $total -Singular 'template') } else { 'Showing {0} of {1}' -f $shown, (Format-MspkiGuiCount -Count $total -Singular 'template') })
    if ($total -eq 0) {
        $ui.TxtPkiTplEmpty.Text = $(if (-not $g.Pki.HasMatrix) { 'This results file has no template matrix: it was written by an older version of the tool. Run the health check again to see which CA publishes which template.' } else { 'No certificate template was read in this run. Templates are read from Active Directory (Certificate Templates container).' })
        $ui.BtnPkiTplEmptyClear.Visibility = 'Collapsed'; $ui.PkiTplEmpty.Visibility = 'Visible'
    }
    elseif ($shown -eq 0) { $ui.TxtPkiTplEmpty.Text = 'No template matches the search and the filters.'; $ui.BtnPkiTplEmptyClear.Visibility = 'Visible'; $ui.PkiTplEmpty.Visibility = 'Visible' }
    else { $ui.PkiTplEmpty.Visibility = 'Collapsed' }
    # GUI-2 (D24): nothing on show, nothing to copy or export.
    $ui.BtnPkiTplExport.IsEnabled = ($shown -gt 0)
    $ui.BtnPkiTplCopy.IsEnabled = ($shown -gt 0)
    # GUI-2 (D11): the pane never keeps a template that is no longer in the list. With nothing on show it says so.
    if ($shown -eq 0 -and $total -gt 0 -and (Get-MspkiGuiPkiMode) -eq 'Templates') {
        $pc = $ui.PkiHost.Content
        if ($null -ne $pc -and $null -ne $pc.PSObject.Properties['Kind'] -and [string]$pc.Kind -eq 'Pki' -and [string]$pc.Sub -eq 'Template') {
            $g.PkiBack = New-Object System.Collections.Stack
            $ui.PkiHost.Content = Get-MspkiGuiEmptyPane -Text 'No template is on show. Clear the search or the filters to see the templates again.'
        }
    }
    # A filter that removed the selected row selects the first row on show, so the arrow keys and the pane always have a row.
    if ($shown -gt 0 -and $null -eq $ui.PkiGrid.SelectedItem) { $ui.PkiGrid.SelectedIndex = 0 }
}

function Set-MspkiGuiPkiChip {
    # One chip is on at a time (All, Published, On no CA, AD and CA disagree, With findings).
    param([string]$Chip)
    $g = $script:MspkiGui
    $ui = $g.Ui
    if ($null -eq $g.Pki) { return }
    $g.Pki.Chip = $Chip
    $g.PkiSilent = $true
    try { foreach ($n in 'ChipPkiAll', 'ChipPkiPub', 'ChipPkiNone', 'ChipPkiDis', 'ChipPkiRisk') { $ui[$n].IsChecked = ([string]$ui[$n].Tag -eq $Chip) } } finally { $g.PkiSilent = $false }
    Update-MspkiGuiPkiMatrixFilter
}

function Clear-MspkiGuiPkiMatrixFilter {
    $g = $script:MspkiGui
    $ui = $g.Ui
    if ($null -eq $g.Pki) { return }
    $g.PkiSilent = $true
    try { $ui.FltPki.Text = ''; $ui.FltPkiCa.SelectedIndex = 0; $ui.FltPkiPurpose.SelectedIndex = 0 } finally { $g.PkiSilent = $false }
    Set-MspkiGuiPkiChip -Chip 'All'
}

function Invoke-MspkiGuiPkiMatrixSort {
    # A column header was clicked: published or "with findings" first on the first click of those columns; the template name breaks ties.
    param($Column)
    $g = $script:MspkiGui
    if ($null -eq $g.Pki -or $null -eq $g.Pki.MatrixView -or $null -eq $Column) { return }
    $path = [string]$Column.SortMemberPath
    if (-not $path) { return }
    $firstDesc = ($path -ne 'Title')
    $dir = $Column.SortDirection
    $new = [System.ComponentModel.ListSortDirection]::Ascending
    if ($null -eq $dir) { if ($firstDesc) { $new = [System.ComponentModel.ListSortDirection]::Descending } }
    elseif ($dir -eq [System.ComponentModel.ListSortDirection]::Ascending) { $new = [System.ComponentModel.ListSortDirection]::Descending }
    foreach ($c in $g.Ui.PkiGrid.Columns) { $c.SortDirection = $null }
    $Column.SortDirection = $new
    $word = $(if ($new -eq [System.ComponentModel.ListSortDirection]::Descending) { 'DESC' } else { 'ASC' })
    $g.Pki.MatrixView.Sort = $(if ($path -eq 'Title') { 'Title {0}' -f $word } else { '{0} {1}, Title ASC' -f $path, $word })
}

function Show-MspkiGuiPkiPane {
    <#
    .SYNOPSIS
    Shows a template ("tpl:<name>") or a CA ("pkica:<key>") in the page's details pane. -Push keeps the pane on show for Back (a link
    inside the pane was followed); without it the selection in the list changed and the trail starts again.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$Tag, [switch]$Push)
    $g = $script:MspkiGui
    $ui = $g.Ui
    if ($null -eq $g.Pki) { return }
    $cur = $ui.PkiHost.Content
    if ($Push -and $null -ne $cur -and [string]$cur.Kind -eq 'Pki') { if ([string]$cur.Key -eq $Tag) { return }; $g.PkiBack.Push($cur) }
    elseif (-not $Push) { $g.PkiBack = New-Object System.Collections.Stack; Reset-MspkiGuiPaneNav -HostName 'PkiHost' }
    $canBack = ($g.PkiBack.Count -gt 0)
    $backText = 'Back'; if ($canBack) { $backText = 'Back to {0}' -f $g.PkiBack.Peek().Title }
    $pane = $null
    if ($Tag.StartsWith('tpl:')) {
        $name = $Tag.Substring(4)
        if ($g.Pki.Matrix.ByName.ContainsKey($name)) { $pane = Get-MspkiGuiPkiTemplatePane -Template $g.Pki.Matrix.ByName[$name] -Columns @($g.Pki.Matrix.Columns) -RowById $g.RowById -CanGoBack $canBack -BackText $backText }
    }
    elseif ($Tag.StartsWith('pkica:')) {
        $key = $Tag.Substring(6)
        $row = @($g.Pki.View.Rows | Where-Object { [string]$_.Key -eq $key })[0]
        if ($null -ne $row) {
            $ent = ''
            if ($row.Enterprise) { $ent = [string](@(Find-MspkiGuiEntityId -Index $g.Index -Name ([string]$row.CAName) -Type 'CA') | Select-Object -First 1) }
            elseif ($row.Node.Thumbprint -and $null -ne $g.Index -and $g.Index.Entities.ContainsKey(('cacert:' + ([string]$row.Node.Thumbprint).ToLowerInvariant()))) { $ent = 'cacert:' + ([string]$row.Node.Thumbprint).ToLowerInvariant() }
            $matrix = $null; if ($null -ne $g.Data -and $null -ne $g.Data.Inventory -and $null -ne $g.Data.Inventory.PSObject.Properties['TemplateMatrix']) { $matrix = $g.Data.Inventory.TemplateMatrix }
            $ci = -1; foreach ($c in @($g.Pki.Matrix.Columns)) { if ([string]$c.Name -eq [string]$row.CAName) { $ci = [int]$c.Index; break } }
            $pane = Get-MspkiGuiPkiCaPane -Row $row -View $g.Pki.View -Matrix $matrix -Inventory $g.Data.Inventory -EntityId $ent -CanGoBack $canBack -BackText $backText -Table $g.Pki.Matrix.Table -ColumnIndex $ci
        }
    }
    elseif ($Tag.StartsWith('addr:')) {
        # FINISH-1 Part C: one address of the Addresses view.
        $v = $g.Pki.Addresses
        if ($null -ne $v -and $null -ne $v.Table) {
            $hit = @($v.Table.Select(("Url = '{0}'" -f (ConvertTo-MspkiGuiFilterLiteral -Text $Tag.Substring(5)))))
            if ($hit.Count -gt 0) { $pane = Get-MspkiGuiAddressPane -Row $hit[0] -RowById $g.RowById -CanGoBack $canBack -BackText $backText }
        }
    }
    elseif ($Tag.StartsWith('pkiretire:')) {
        # FINISH-1 Part C: "Can I retire this CA?" (the Decommission readiness view; pure model, from what the run wrote).
        $key = $Tag.Substring(10)
        $row = @($g.Pki.View.Rows | Where-Object { [string]$_.Key -eq $key })[0]
        if ($null -ne $row -and [string]$row.Kind -ne 'UnknownIssuer') {
            $rd = $null
            if ($null -ne $g.Data -and $null -ne $g.Data.Inventory -and $null -ne $g.Data.Inventory.PSObject.Properties['DecommissionReadiness']) { $rd = $g.Data.Inventory.DecommissionReadiness }
            $pane = Get-MspkiGuiRetirePane -Row $row -Readiness $rd -View $g.Pki.View -TemplateByName $g.Pki.Matrix.ByName -RowById $g.RowById -Knowledge (Get-MspkiGuiRetireKnowledge) -CanGoBack $canBack -BackText $backText
        }
    }
    if ($null -eq $pane) { if ($Push -and $g.PkiBack.Count -gt 0) { [void]$g.PkiBack.Pop() }; return }
    Set-MspkiGuiPkiPaneContent -Pane $pane
}

function Get-MspkiGuiRetireKnowledge {
    # The titles and advice of the decommission readiness (src/Knowledge/Decommission.psd1: data only, read once, never run).
    $g = $script:MspkiGui
    if ($null -eq $g.RetireKnowledge) {
        try { $g.RetireKnowledge = Import-PowerShellDataFile -LiteralPath (Join-Path (Split-Path -Parent ([string]$g.ModulePath)) 'Knowledge\Decommission.psd1') }
        catch { $g.RetireKnowledge = @{ Kinds = @{}; Verdicts = @{} } }
    }
    return $g.RetireKnowledge
}

function Open-MspkiGuiPkiRetire {
    <#
    .SYNOPSIS
    FINISH-1 Part C: opens the "CAs and templates" page on one CA and shows its Decommission readiness ("Can I retire this CA?"). From
    the palette. Two short steps of the window's thread: the CA is selected in the hierarchy (its own pane follows), then the readiness
    view is shown on top of it, so Back returns to the CA.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$Key)
    $g = $script:MspkiGui
    Open-MspkiGuiPkiItem -What ('pkica:' + $Key)
    if ($null -eq $g.Pki) { return }
    $g.PkiRetireLater = $Key
    [void]$g.Window.Dispatcher.BeginInvoke([System.Windows.Threading.DispatcherPriority]::Background, [System.Action]{
            try {
                $q = $script:MspkiGui; $k = [string]$q.PkiRetireLater; $q.PkiRetireLater = ''
                if (-not $k -or $null -eq $q.Pki) { return }
                # The CA's own pane first when the selection did not change (it was already selected, or its pane was replaced).
                $cur = $q.Ui.PkiHost.Content
                if ($null -eq $cur -or [string]$cur.Kind -ne 'Pki' -or [string]$cur.Key -ne ('pkica:' + $k)) { Show-MspkiGuiPkiPane -Tag ('pkica:' + $k) }
                Show-MspkiGuiPkiPane -Tag ('pkiretire:' + $k) -Push
            }
            catch { $null = $_ }
        })
}

function Set-MspkiGuiPkiPaneContent {
    <#
    .SYNOPSIS
    Shows a pane of this page. GUI-2 A1 (REVIEW-GUI-1 D17): a pane no longer holds a list with a scroll bar of its own, so a long list of
    links is part of the pane's one scroll. To keep the window's thread free, a list of more than ten links shows its first ten at once
    and gets the rest in short later steps (ten at a time, at background priority); each step stays far below 50 ms.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Pane, [int]$First = 10)
    $g = $script:MspkiGui
    $later = New-Object System.Collections.ArrayList
    foreach ($s in @($Pane.Sections)) {
        if ($null -eq $s -or $null -eq $s.PSObject.Properties['Links']) { continue }
        $all = @($s.Links)
        if ($all.Count -le $First) { continue }
        # FINISH-1 Part C: the collection is made without a PowerShell wrapper. A wrapped one (New-Object) reached the binding as an
        # object that is not a list, so a list of more than ten links showed NO link at all (found with the Decommission readiness
        # view; the CA pane's "What it serves" had the same fault for a CA with more than ten templates).
        $oc = [System.Collections.ObjectModel.ObservableCollection[object]]::new()
        for ($i = 0; $i -lt $First; $i++) { $oc.Add($all[$i]) }
        $s.Links = $oc
        [void]$later.Add(@{ List = $oc; Rest = $all; At = $First })
    }
    $g.Ui.PkiHost.Content = $Pane
    if ($later.Count -eq 0) { return }
    $g.PkiPaneFill = @{ Pane = $Pane; Parts = $later.ToArray(); Step = $First }
    Request-MspkiGuiPkiPaneFill
}

function Request-MspkiGuiPkiPaneFill {
    # One step of filling the long lists of the pane on show; it asks for the next step until every list is whole. A pane that was
    # replaced meanwhile is left alone.
    $g = $script:MspkiGui
    [void]$g.Window.Dispatcher.BeginInvoke([System.Windows.Threading.DispatcherPriority]::Background, [System.Action]{
            $q = $script:MspkiGui
            $f = $q.PkiPaneFill
            if ($null -eq $f -or -not [object]::ReferenceEquals($q.Ui.PkiHost.Content, $f.Pane)) { $q.PkiPaneFill = $null; return }
            # One step: the next ten links of the first list that is not whole yet.
            foreach ($part in $f.Parts) {
                if ($part.At -ge $part.Rest.Count) { continue }
                $end = [math]::Min($part.Rest.Count, $part.At + $f.Step)
                for ($i = $part.At; $i -lt $end; $i++) { $part.List.Add($part.Rest[$i]) }
                $part.At = $end
                break
            }
            if (@($f.Parts | Where-Object { $_.At -lt $_.Rest.Count }).Count -gt 0) { Request-MspkiGuiPkiPaneFill } else { $q.PkiPaneFill = $null }
        })
}

function Request-MspkiGuiPkiPane {
    <#
    .SYNOPSIS
    Shows a pane in the next short step of the window's thread: the selection (a row lights up, a filter is applied) is one step, building
    its details is the next, so neither holds the thread for long. The latest request wins. -Row: an issued-certificate row instead of a tag.
    #>
    [CmdletBinding()]
    param([string]$Tag = '', $Row = $null)
    $g = $script:MspkiGui
    $first = ($null -eq $g.PkiPendingPane)
    # The view it was asked from: a request that arrives after the user moved to another view is dropped (the pane belongs to the view on show).
    $g.PkiPendingPane = @{ Tag = $Tag; Row = $Row; Mode = (Get-MspkiGuiPkiMode) }
    if (-not $first) { return }
    [void]$g.Window.Dispatcher.BeginInvoke([System.Windows.Threading.DispatcherPriority]::Background, [System.Action]{
            $q = $script:MspkiGui
            $p = $q.PkiPendingPane; $q.PkiPendingPane = $null
            if ($null -eq $p -or $null -eq $q.Pki -or [string]$p.Mode -ne (Get-MspkiGuiPkiMode)) { return }
            try { if ($null -ne $p.Row) { Show-MspkiGuiPkiIssuedRow -Row $p.Row } elseif ($p.Tag) { Show-MspkiGuiPkiPane -Tag ([string]$p.Tag) } } catch { $null = $_ }
        })
}

function Invoke-MspkiGuiPkiPaneCommand {
    # A click inside the page's details pane: a template, a CA, Back along this page's own trail; everything else (Copy, a finding, the CA
    # object and its breadcrumbs) is the window's shared pane behaviour.
    param([AllowEmptyString()][string]$Tag)
    $g = $script:MspkiGui
    $ui = $g.Ui
    if (-not $Tag) { return }
    $c = $ui.PkiHost.Content
    if ($Tag.StartsWith('tpl:') -or $Tag.StartsWith('pkica:') -or $Tag.StartsWith('pkiretire:')) { Show-MspkiGuiPkiPane -Tag $Tag -Push; return }
    # GUI-7 Priority 3e: the CA certificate sheet of the CA on show.
    if ($Tag.StartsWith('pkicert:')) { [void](Open-MspkiGuiCaCertSheet -Thumbprint $Tag.Substring(8)); return }
    # FINISH-1 Part C: from the Decommission readiness view: the issued certificates of one CA (the table, filtered to it).
    if ($Tag.StartsWith('pkiiss:')) {
        Clear-MspkiGuiPkiIssuedFilter
        Set-MspkiGuiPkiView -Mode Issued
        $i = [array]::IndexOf(@($ui.FltPkiIssuedCa.ItemsSource), $Tag.Substring(7)); if ($i -ge 0) { $ui.FltPkiIssuedCa.SelectedIndex = $i }
        Set-MspkiGuiFocusLater -Element $ui.PkiIssuedGrid
        return
    }
    # GUI-2 C4: "Show on the map".
    if ($Tag.StartsWith('pkimap:')) { [void](Show-MspkiGuiPkiOnMap -EntityId $Tag.Substring(7)); return }
    # "Show all N in the Templates view": the matrix filtered to one CA.
    if ($Tag.StartsWith('pkiserve:')) {
        $key = $Tag.Substring(9); $i = 0
        foreach ($col in @($g.Pki.Matrix.Columns)) { $i++; if ([string]$col.Key -eq $key) { Clear-MspkiGuiPkiMatrixFilter; Set-MspkiGuiPkiView -Mode Templates; $ui.FltPkiCa.SelectedIndex = $i; Set-MspkiGuiFocusLater -Element $ui.PkiGrid; break } }
        return
    }
    # A line of the issued-certificate summary filters the table: one CA, one template or one requester.
    if ($Tag.StartsWith('qc:')) { $i = [array]::IndexOf(@($ui.FltPkiIssuedCa.ItemsSource), $Tag.Substring(3)); if ($i -ge 0) { $ui.FltPkiIssuedCa.SelectedIndex = $i }; return }
    if ($Tag.StartsWith('qt:') -or $Tag.StartsWith('qr:')) { Set-MspkiGuiPkiIssuedQuick -Tag $Tag; return }
    if ($Tag -eq 'Back' -and $null -ne $c -and [string]$c.Kind -eq 'Pki') {
        if ($g.PkiBack.Count -gt 0) { $ui.PkiHost.Content = $g.PkiBack.Pop() }
        elseif ([string]$c.Sub -eq 'Issued') { $g.PkiSilent = $true; try { $ui.PkiIssuedGrid.SelectedItem = $null } finally { $g.PkiSilent = $false }; Set-MspkiGuiPkiPaneContent -Pane (Get-MspkiGuiIssuedSummaryPane -View $g.Pki.Issued -Labels $g.Pki.View.Labels) }
        return
    }
    Invoke-MspkiGuiPaneCommand -HostName 'PkiHost' -Tag $Tag
}

function Show-MspkiGuiPkiOnMap {
    <#
    .SYNOPSIS
    GUI-2 C4: opens the Discovery map on one CA of the hierarchy, selected and in view, with its details in the map's pane. Filters of the
    map that would hide it are cleared first. When the map of this run does not hold the CA, the window says so and stays where it is.
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][string]$EntityId = '')
    $g = $script:MspkiGui
    $id = ''
    if ($EntityId -and $null -ne $g.MapBase) { $id = Get-MspkiGuiMapNodeOfEntity -Nodes @($g.MapBase.Nodes) -EntityId $EntityId }
    if (-not $id) { [void](Show-MspkiGuiToast -Text 'This CA is not on the Discovery map of this run.' -Tone Info); return $false }
    # Two short steps of the window's thread (the 50 ms rule): the map page comes on show first, then the CA is selected, brought into
    # view and opened in the map's pane. A filter of the map is cleared only when it hides the CA.
    $ui = $g.Ui
    if ($null -ne $g.MapPageDrawn -and -not $g.MapPageDrawn.ById.ContainsKey($id)) { try { Clear-MspkiGuiMapFilter } catch { $null = $_ } }
    $ui.RbMapCanvas.IsChecked = $true
    $ui.Tabs.SelectedItem = $ui.TabMap
    $g.PkiMapLater = $id
    [void]$g.Window.Dispatcher.BeginInvoke([System.Windows.Threading.DispatcherPriority]::Background, [System.Action]{
            try { $q = $script:MspkiGui; $later = [string]$q.PkiMapLater; $q.PkiMapLater = ''; if ($later -and $q.Ui.Tabs.SelectedItem -eq $q.Ui.TabMap) { Open-MspkiGuiMapPageAt -Id $later } } catch { $null = $_ }
        })
    return $true
}

function Update-MspkiGuiPkiTileMark {
    # GUI-2 (REVIEW-GUI-1 D19): the summary tile that is the filter on show is marked (the TileButton style draws it) and says "Selected"
    # to a screen reader. Only the item status of the seven buttons changes: the list is not bound again, so the keyboard stays put.
    $g = $script:MspkiGui
    $ui = $g.Ui
    if ($null -eq $g.PkiIssued -or $null -eq $ui.PkiTileList) { return }
    $mark = Get-MspkiGuiIssuedTileMark -Quick ([string]$g.PkiIssued.Quick)
    $gen = $ui.PkiTileList.ItemContainerGenerator
    foreach ($it in @($ui.PkiTileList.Items)) {
        $c = $gen.ContainerFromItem($it)
        if ($null -eq $c -or [System.Windows.Media.VisualTreeHelper]::GetChildrenCount($c) -eq 0) { continue }
        $b = [System.Windows.Media.VisualTreeHelper]::GetChild($c, 0)
        if ($b -is [System.Windows.Controls.Button]) { [System.Windows.Automation.AutomationProperties]::SetItemStatus($b, $(if ($mark -and [string]$it.Tag -eq $mark) { 'Selected' } else { '' })) }
    }
}

function Open-MspkiGuiPkiItem {
    <#
    .SYNOPSIS
    Opens the page on one CA ("ca:<key>") or one template ("tpl:<name>"): from the palette, a CA card or another page. The row is selected
    in its view so the list and the pane agree.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$What)
    $g = $script:MspkiGui
    $ui = $g.Ui
    $ui.Tabs.SelectedItem = $ui.TabPki
    if ($null -eq $g.Pki) { return }
    if ($What.StartsWith('tpl:')) {
        $name = $What.Substring(4)
        Clear-MspkiGuiPkiMatrixFilter
        Set-MspkiGuiPkiView -Mode Templates
        foreach ($rv in $g.Pki.MatrixView) { if ([string]$rv['Name'] -eq $name) { $ui.PkiGrid.SelectedItem = $rv; $ui.PkiGrid.ScrollIntoView($rv); break } }
        Set-MspkiGuiFocusLater -Element $ui.PkiGrid
        return
    }
    $key = $What -replace '^(pki)?ca:', ''
    if ($What.StartsWith('ca:ca:') -or $What.StartsWith('ca:dn:') -or $What.StartsWith('ca:unknown:')) { $key = $What.Substring(3) }
    Set-MspkiGuiPkiView -Mode Hierarchy
    $row = @($g.Pki.View.Rows | Where-Object { [string]$_.Key -eq $key })[0]
    if ($null -ne $row) { $ui.PkiHierList.SelectedItem = $row; $ui.PkiHierList.ScrollIntoView($row) }
    Set-MspkiGuiFocusLater -Element $ui.PkiHierList
}

function Get-MspkiGuiPkiSelectedText {
    # The selected rows of the grid on show as tab-separated text with a header line (what Copy and Ctrl+C put on the clipboard).
    param([ValidateSet('Templates', 'Issued', 'Addresses')][string]$Grid)
    $g = $script:MspkiGui
    $ui = $g.Ui
    $clean = { param($v) ([string]$v) -replace '[\t\r\n]+', ' ' }
    $lines = New-Object System.Collections.ArrayList
    if ($Grid -eq 'Addresses') {
        # One row copies as the address alone ("Copy address"); several as a table with a header line.
        $sel = @($ui.PkiAddrGrid.SelectedItems | Where-Object { $_ -is [System.Data.DataRowView] })
        if ($sel.Count -eq 0) { return '' }
        if ($sel.Count -eq 1) { return [string]$sel[0]['Url'] }
        [void]$lines.Add(($script:MspkiGuiPkiAddrHead -join "`t"))
        foreach ($r in $sel) { [void]$lines.Add((@($script:MspkiGuiPkiAddrColumns | ForEach-Object { & $clean $r[$_] }) -join "`t")) }
        return ($lines -join "`r`n")
    }
    if ($Grid -eq 'Templates') {
        if ($null -eq $g.Pki) { return '' }
        $sel = @($ui.PkiGrid.SelectedItems | Where-Object { $_ -is [System.Data.DataRowView] })
        if ($sel.Count -eq 0) { return '' }
        $x = Get-MspkiGuiPkiMatrixExport -Rows $sel -Columns @($g.Pki.Matrix.Columns) -ByName $g.Pki.Matrix.ByName
        [void]$lines.Add((@($x.Head) -join "`t"))
        foreach ($r in $x.Rows) { [void]$lines.Add((@($r | ForEach-Object { & $clean $_ }) -join "`t")) }
    }
    else {
        $sel = @($ui.PkiIssuedGrid.SelectedItems | Where-Object { $_ -is [System.Data.DataRowView] })
        if ($sel.Count -eq 0) { return '' }
        [void]$lines.Add((@('CA', 'Request id', 'Template', 'Requester', 'Common name', 'Valid from', 'Valid to', 'Serial number', 'Status') -join "`t"))
        foreach ($r in $sel) { [void]$lines.Add((@($script:MspkiGuiPkiIssuedColumns | ForEach-Object { $v = $r[$_]; if ($v -is [datetime]) { $v.ToString('yyyy-MM-ddTHH:mm:ssZ', [System.Globalization.CultureInfo]::InvariantCulture) } else { & $clean $v } }) -join "`t")) }
    }
    return ($lines -join "`r`n")
}

function Export-MspkiGuiPkiView {
    <#
    .SYNOPSIS
    Writes the rows on show (the matrix, or the issued certificates) to a CSV file in the run's output folder (never anywhere else), with
    the same quoting and formula neutralising as findings.csv. Returns the path, or '' when nothing was written.
    #>
    [CmdletBinding()]
    param([ValidateSet('Templates', 'Issued', 'Addresses')][string]$Grid = 'Templates')
    $g = $script:MspkiGui
    $ui = $g.Ui
    if ($null -eq $g.Pki) { return '' }
    $head = @(); $rows = @(); $what = 'template'; $file = 'templates-view'
    if ($Grid -eq 'Templates') {
        $x = Get-MspkiGuiPkiMatrixExport -Rows @($g.Pki.MatrixView) -Columns @($g.Pki.Matrix.Columns) -ByName $g.Pki.Matrix.ByName
        $head = @($x.Head); $rows = @($x.Rows)
    }
    elseif ($Grid -eq 'Addresses') {
        $what = 'address'; $file = 'addresses-view'
        $view = $ui.PkiAddrGrid.ItemsSource
        if ($null -eq $view) { return '' }
        $head = @($script:MspkiGuiPkiAddrHead)
        $rows = @(foreach ($r in $view) { , @($script:MspkiGuiPkiAddrColumns | ForEach-Object { [string]$r[$_] }) })
    }
    else {
        $what = 'certificate'; $file = 'issued-certificates-view'
        $view = $ui.PkiIssuedGrid.ItemsSource
        if ($null -eq $view) { return '' }
        $head = @('CA', 'Request id', 'Template', 'Requester', 'Common name', 'Valid from', 'Valid to', 'Serial number', 'Status')
        $rows = @(foreach ($r in $view) { , @($script:MspkiGuiPkiIssuedColumns | ForEach-Object { $v = $r[$_]; if ($v -is [datetime]) { $v.ToString('yyyy-MM-ddTHH:mm:ssZ', [System.Globalization.CultureInfo]::InvariantCulture) } else { [string]$v } }) })
    }
    if ($rows.Count -eq 0) { [void](Show-MspkiGuiToast -Text 'Nothing is on show, so there is nothing to export.' -Tone Info); return '' }
    $folder = ''
    if ($null -ne $g.Data -and $g.Data.OutputFolder) { $folder = [string]$g.Data.OutputFolder }
    $rootFull = [System.IO.Path]::GetFullPath($g.OutputRoot).TrimEnd('\') + '\'
    if (-not $folder -or -not ([System.IO.Path]::GetFullPath($folder).TrimEnd('\') + '\').StartsWith($rootFull, [System.StringComparison]::OrdinalIgnoreCase)) { $folder = $g.OutputRoot }
    $path = Join-Path $folder ('{0}-{1}.csv' -f $file, [DateTime]::Now.ToString('yyyyMMdd-HHmmss'))
    try {
        $mod = Get-Module -Name MspkiHealthCheck
        & $mod {
            param($p, $h, $r, $v)
            $sb = New-Object System.Text.StringBuilder
            [void]$sb.Append((($h | ForEach-Object { ConvertTo-MspkiCsvField $_ }) -join ',')).Append("`r`n")
            foreach ($line in $r) { [void]$sb.Append((($line | ForEach-Object { ConvertTo-MspkiCsvField $_ }) -join ',')).Append("`r`n") }
            [void](Use-MspkiOutputFolder -Path (Split-Path -Parent $p))
            Write-MspkiOutputFile -Path $p -Content (Add-MspkiCsvToolVersion -Csv $sb.ToString() -ToolVersion $v) -Bom
        } $path $head $rows $(if ($null -ne $g.Data -and $null -ne $g.Data.RunInfo) { [string]$g.Data.RunInfo.ToolVersion } else { '' })
        $g.LastExport = $path
        $n = Format-MspkiGuiCount -Count $rows.Count -Singular $what
        Set-MspkiGuiState -Text ('Exported {0} to {1}' -f $n, (Split-Path -Leaf $path)) -State Done
        if (-not (Show-MspkiGuiToast -Title 'Export finished' -Text ('{0} written to {1}' -f $n, $path) -Tone Good)) { Show-MspkiGuiMessage -Text ('Exported {0} to:{1}{2}' -f $n, [Environment]::NewLine, $path) -Title 'Export finished' }
        return $path
    }
    catch { Show-MspkiGuiMessage -Text ('The export failed: {0}' -f $_.Exception.Message) -Title 'Export' -Icon 'Warning'; return '' }
}

# ----- Issued certificates ---------------------------------------------------------------------------------------------------------------

function Show-MspkiGuiPkiIssuedState {
    # Shows the state of the issued certificates of the run on show: the tiles and lists when rows were read, else the reason and what to do.
    $g = $script:MspkiGui
    $ui = $g.Ui
    if ($null -eq $g.Pki) { return }
    $v = $g.Pki.Issued
    if ($v.HasRows) {
        $ui.PkiTileList.ItemsSource = @($v.Tiles)
        # (The tiles exist once the list is laid out: the tile on show is marked then.)
        [void]$g.Window.Dispatcher.BeginInvoke([System.Windows.Threading.DispatcherPriority]::Loaded, [System.Action]{ try { Update-MspkiGuiPkiTileMark } catch { $null = $_ } })
        $ui.PkiNoticeList.ItemsSource = @($v.Notices)
        $ui.FltPkiIssuedCa.ItemsSource = @('All') + @($v.CaRows | Where-Object { $_.Rows -gt 0 } | ForEach-Object { [string]$_.Name }); $ui.FltPkiIssuedCa.SelectedIndex = 0
        # GUI-2 (D20): several CAs issued, so the rows are ordered by CA first (the request ids then do not look repeated).
        $caCount = @($v.CaRows | Where-Object { $_.Rows -gt 0 }).Count
        $g.PkiIssued.CaCount = $caCount
        $g.PkiIssued.Sort = Get-MspkiGuiIssuedDefaultSort -CaCount $caCount
        $g.PkiIssued.SortPath = $(if ($caCount -gt 1) { 'CA' } else { 'RequestId' }); $g.PkiIssued.SortDesc = $false
        $g.PkiIssuedPlanSig = ''
        $ui.FltPkiIssued.Text = ''
        $ui.PkiIssuedState.Visibility = 'Collapsed'; $ui.PkiIssuedData.Visibility = 'Visible'
        $ui.TxtPkiIssuedShowing.Text = ''
        $ui.PkiIssuedGridEmpty.Visibility = 'Collapsed'
        return
    }
    $ui.GlyphPkiIssuedState.Text = [string]$v.Glyph
    $ui.TxtPkiIssuedTitle.Text = [string]$v.Title
    $ui.TxtPkiIssuedText.Text = [string]$v.Text
    # GUI-2 round 1: why, and what to do, are in the details pane beside this card (Get-MspkiGuiIssuedStatePane); the card keeps what
    # happened and the one action.
    $ui.TxtPkiIssuedWhy.Text = [string]$v.Why; $ui.TxtPkiIssuedWhy.Visibility = 'Collapsed'
    $ui.TxtPkiIssuedAction.Text = [string]$v.ActionText
    $ui.BtnPkiIssuedAction.Tag = [string]$v.ActionTag
    [System.Windows.Automation.AutomationProperties]::SetName($ui.BtnPkiIssuedAction, [string]$v.ActionText)
    $ui.BtnPkiIssuedAction.Visibility = $(if ($v.ActionText) { 'Visible' } else { 'Collapsed' })
    # GUI-2 A3: the result for each CA is in the details pane (Get-MspkiGuiIssuedStatePane), where there is room for the reasons.
    $ui.PkiIssuedStateCaList.ItemsSource = $null
    $ui.PkiIssuedStateCas.Visibility = 'Collapsed'
    $ui.PkiIssuedData.Visibility = 'Collapsed'; $ui.PkiIssuedState.Visibility = 'Visible'
}

function Set-MspkiGuiPkiIssuedBusy {
    param([bool]$Busy)
    $ui = $script:MspkiGui.Ui
    $ui.PkiIssuedBusy.Visibility = $(if ($Busy) { 'Visible' } else { 'Collapsed' })
    # Reduced motion: a still bar and the words; no moving stripe.
    $ui.PkiIssuedBusy.IsIndeterminate = ($Busy -and -not (Test-MspkiGuiReducedMotion))
}

function Request-MspkiGuiPkiIssuedLoad {
    # The first time the Issued view is shown for a run that has rows: read issued-certificates.csv in the background worker.
    $g = $script:MspkiGui
    $ui = $g.Ui
    if ($null -eq $g.Pki -or -not $g.Pki.Issued.HasRows) { return }
    $st = $g.PkiIssued
    if ($st.Loaded -or $st.Loading) { return }
    $v = $g.Pki.Issued
    if (-not $v.RowsFileFound) {
        $st.Error = 'The rows are in issued-certificates.csv, which is not beside this results file. The summary above comes from results.json; open the results from the run''s own folder to see the table.'
        $ui.TxtPkiIssuedGridEmpty.Text = $st.Error; $ui.PkiIssuedGridEmpty.Visibility = 'Visible'
        foreach ($n in 'BtnPkiIssuedExport', 'BtnPkiIssuedCopy') { $ui[$n].IsEnabled = $false }
        return
    }
    $st.Loading = $true
    $ui.TxtPkiIssuedShowing.Text = 'Reading issued-certificates.csv ({0} rows)...' -f ([int]$v.Total).ToString('N0', [System.Globalization.CultureInfo]::InvariantCulture)
    Set-MspkiGuiPkiIssuedBusy -Busy $true
    $unpub = @()
    $ic = $g.Data.Inventory.IssuedCertificates
    foreach ($c in @($ic.CAs)) { if ($null -ne $c -and $null -ne $c.PSObject.Properties['Summary'] -and $null -ne $c.Summary -and $null -ne $c.Summary.FromUnpublishedTemplates) { $unpub += @($c.Summary.FromUnpublishedTemplates.Templates) } }
    $st.Seq = 1 + [int]$st.Seq
    $labels = @{}; if ($null -ne $g.Pki.View -and $g.Pki.View.Labels -is [hashtable]) { $labels = $g.Pki.View.Labels }
    # FINISH-1 B2 (AUDIT-6A A6A-35): the load carries the search, the CA and the quick filter that are on show now (a tile chosen from
    # the palette before the rows were ever loaded), so the first rows the table gets are the ones its label names.
    Request-MspkiGuiMapJob -Kind Issued -Options @{ Path = [string]$v.RowsPath; Unpublished = @($unpub | Where-Object { $_ }); Filter = (Get-MspkiGuiPkiIssuedWantedFilter); Sort = [string]$st.Sort; Seq = [int]$st.Seq; AsOf = (Get-MspkiGuiPkiAsOf); Labels = $labels }
}

function Get-MspkiGuiPkiIssuedWantedFilter {
    # The row filter for what is on show now: the search box, the chosen CA and the quick filter (tile, template or requester). It also
    # records the search and the CA in the page state, as every request does.
    $g = $script:MspkiGui
    $ui = $g.Ui
    $st = $g.PkiIssued
    $st.Text = [string]$ui.FltPkiIssued.Text
    $st.Ca = ''; if ([int]$ui.FltPkiIssuedCa.SelectedIndex -gt 0) { $st.Ca = [string]$ui.FltPkiIssuedCa.SelectedItem }
    return [string](Get-MspkiGuiIssuedFilter -Text $st.Text -Ca $st.Ca -Quick ([string]$st.Quick) -AsOf (Get-MspkiGuiPkiAsOf))
}

function Get-MspkiGuiPkiAsOf {
    # The time of the run on show: "expires within 30 days" counts from it.
    $d = $script:MspkiGui.Data
    $t = $null
    if ($null -ne $d -and $null -ne $d.RunInfo) { $t = ConvertTo-MspkiGuiDateTime -Value $d.RunInfo.StartedUtc }
    if ($null -eq $t) { return [DateTime]::UtcNow }
    return $t.ToUniversalTime()
}

function Request-MspkiGuiPkiIssuedView {
    # The search, the CA, the quick filter or the sort changed: the worker filters and sorts; the grid gets the finished view.
    $g = $script:MspkiGui
    $ui = $g.Ui
    if ($g.PkiSilent -or $null -eq $g.Pki -or -not $g.PkiIssued.Loaded) { return }
    $st = $g.PkiIssued
    $filter = Get-MspkiGuiPkiIssuedWantedFilter
    $st.Seq = 1 + [int]$st.Seq
    Set-MspkiGuiPkiIssuedBusy -Busy $true
    Request-MspkiGuiMapJob -Kind IssuedView -Options @{ Path = [string]$g.Pki.Issued.RowsPath; Filter = $filter; Sort = [string]$st.Sort; Seq = [int]$st.Seq }
}

function Complete-MspkiGuiPkiIssuedJob {
    # Rows (or a filtered, sorted view of them) arrived from the worker: hand the view to the grid. An older answer is dropped.
    param([Parameter(Mandatory = $true)]$Result)
    $g = $script:MspkiGui
    $ui = $g.Ui
    if ($null -eq $g.Pki) { return }
    $st = $g.PkiIssued
    $st.Loading = $false
    if ($null -ne $Result.PSObject.Properties['Seq'] -and $null -ne $Result.Seq -and [int]$Result.Seq -ne [int]$st.Seq) { return }
    Set-MspkiGuiPkiIssuedBusy -Busy $false
    if ($Result.Error) {
        $st.Error = [string]$Result.Error
        $ui.PkiIssuedGrid.ItemsSource = $null
        $ui.TxtPkiIssuedGridEmpty.Text = $st.Error; $ui.PkiIssuedGridEmpty.Visibility = 'Visible'
        $ui.TxtPkiIssuedShowing.Text = ''
        return
    }
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $st.Loaded = $true; $st.Rows = [int]$Result.Rows
    # The columns get their widths before the rows are bound (the grid is then laid out once, not twice).
    if ($null -ne $Result.PSObject.Properties['Chars'] -and $Result.Chars -is [hashtable] -and $st.Chars.Count -eq 0) { $st.Chars = $Result.Chars; $g.PkiIssuedPlanSig = ''; Update-MspkiGuiPkiIssuedColumns }
    # FINISH-1 B2 (AUDIT-6A A6A-35): an answer is put on show only when it was made with the filter that is on show now. A tile, a
    # search or a CA chosen while the rows were loading asks again with it; the table never holds rows its own label does not name.
    $answered = ''; if ($null -ne $Result.PSObject.Properties['Filter']) { $answered = [string]$Result.Filter }
    if (-not $g.PkiSilent -and $answered -ne (Get-MspkiGuiPkiIssuedWantedFilter)) { Request-MspkiGuiPkiIssuedView; return }
    $st.Shown = [int]$Result.Shown
    $ui.PkiIssuedGrid.ItemsSource = $Result.View
    Set-MspkiGuiPkiIssuedSortMark
    $fmt = { param([int]$n) $n.ToString('N0', [System.Globalization.CultureInfo]::InvariantCulture) }
    $ui.TxtPkiIssuedShowing.Text = $(if ($st.Shown -eq $st.Rows) { 'Showing all {0} certificates' -f (& $fmt $st.Rows) } else { 'Showing {0} of {1} certificates' -f (& $fmt $st.Shown), (& $fmt $st.Rows) })
    if ($st.Shown -eq 0) { $ui.TxtPkiIssuedGridEmpty.Text = 'No certificate matches the search and the filters.'; $ui.PkiIssuedGridEmpty.Visibility = 'Visible' } else { $ui.PkiIssuedGridEmpty.Visibility = 'Collapsed' }
    $ui.BtnPkiIssuedExport.IsEnabled = ($st.Shown -gt 0)
    $ui.BtnPkiIssuedCopy.IsEnabled = ($st.Shown -gt 0)
    $label = Get-MspkiGuiIssuedQuickLabel -Quick ([string]$st.Quick)
    $ui.TxtPkiQuick.Text = $label
    $ui.PkiQuickChip.Visibility = $(if ($label) { 'Visible' } else { 'Collapsed' })
    Update-MspkiGuiPkiTileMark
    $st.LastWorkerMs = [int]$Result.Ms; $st.LastApplyMs = [int]$sw.ElapsedMilliseconds
}

function Set-MspkiGuiPkiIssuedQuick {
    # A summary tile, a template or a requester was chosen ("q:all" removes the quick filter).
    param([AllowEmptyString()][string]$Tag)
    $g = $script:MspkiGui
    if ($null -eq $g.Pki) { return }
    $g.PkiIssued.Quick = $(if ($Tag -eq 'q:all') { '' } else { $Tag })
    Update-MspkiGuiPkiTileMark
    if (-not $g.PkiIssued.Loaded) { Request-MspkiGuiPkiIssuedLoad; return }
    Request-MspkiGuiPkiIssuedView
}

function Clear-MspkiGuiPkiIssuedFilter {
    $g = $script:MspkiGui
    $ui = $g.Ui
    if ($null -eq $g.Pki) { return }
    $g.PkiSilent = $true
    try { $ui.FltPkiIssued.Text = ''; $ui.FltPkiIssuedCa.SelectedIndex = 0 } finally { $g.PkiSilent = $false }
    $g.PkiIssued.Quick = ''
    Request-MspkiGuiPkiIssuedView
}


function Add-MspkiGuiPkiPalette {
    # Puts the page's CAs and templates into the palette's index, whichever arrived first (the index of findings and objects, or these).
    $g = $script:MspkiGui
    if ($null -eq $g.PkiPalette -or @($g.PkiPalette).Count -eq 0) { return }
    $list = New-Object 'System.Collections.Generic.List[object]'
    foreach ($i in @($g.PaletteItems)) { if ($null -ne $i -and -not ([string]$i.Action).StartsWith('pki:')) { $list.Add($i) } }
    foreach ($i in @($g.PkiPalette)) { if ($null -ne $i) { $list.Add($i) } }
    $g.PaletteItems = $list.ToArray()
}

function Invoke-MspkiGuiPkiIssuedSort {
    # A header of the issued table was clicked: the worker sorts; the request id breaks ties so the order is stable. The page keeps the
    # column and direction itself, because the grid forgets its arrows each time it is given a new view.
    param($Column)
    $g = $script:MspkiGui
    if ($null -eq $g.Pki -or $null -eq $Column -or -not $g.PkiIssued.Loaded) { return }
    $path = [string]$Column.SortMemberPath
    if (-not $path) { return }
    $st = $g.PkiIssued
    $desc = ([string]$st.SortPath -eq $path -and -not [bool]$st.SortDesc)
    $st.SortPath = $path; $st.SortDesc = $desc
    $word = $(if ($desc) { 'DESC' } else { 'ASC' })
    $st.Sort = $(if ($path -eq 'RequestId') { 'RequestId {0}' -f $word } else { '{0} {1}, RequestId ASC' -f $path, $word })
    Request-MspkiGuiPkiIssuedView
}

function Set-MspkiGuiPkiIssuedSortMark {
    # The arrow in the header of the column the table is sorted by.
    $g = $script:MspkiGui
    $st = $g.PkiIssued
    foreach ($c in $g.Ui.PkiIssuedGrid.Columns) {
        if ([string]$st.SortPath -and [string]$c.SortMemberPath -eq [string]$st.SortPath) { $c.SortDirection = $(if ($st.SortDesc) { [System.ComponentModel.ListSortDirection]::Descending } else { [System.ComponentModel.ListSortDirection]::Ascending }) }
        else { $c.SortDirection = $null }
    }
}

function Invoke-MspkiGuiPkiIssuedAction {
    # The button of a "rows are not there" state: open the run options on the switch, or the findings that say why.
    param([AllowEmptyString()][string]$Tag)
    $ui = $script:MspkiGui.Ui
    if ($Tag -eq 'options') { $ui.ExpOptions.IsExpanded = $true; Set-MspkiGuiFocusLater -Element $ui.ChkIssued; return }
    if ($Tag -eq 'findings') { Clear-MspkiGuiFilter; Select-MspkiGuiTab -Index 1; $ui.FltText.Text = 'issued'; Set-MspkiGuiFocusLater -Element $ui.FindingsGrid }
}

function Initialize-MspkiGuiPkiPage {
    <#
    .SYNOPSIS
    Wires the page: view switch, hierarchy selection, matrix filters, sorting, copy and export, the issued-certificate tiles, search and
    sort, and the details pane.
    #>
    [CmdletBinding()]
    param()
    $g = $script:MspkiGui
    $ui = $g.Ui
    $g.Pki = $null; $g.PkiSilent = $false
    $g.PkiIssued = @{ Text = ''; Ca = ''; Quick = ''; Sort = 'RequestId ASC'; SortPath = 'RequestId'; SortDesc = $false; Seq = 0; Loaded = $false; Loading = $false; Rows = 0; Shown = 0; Error = ''; Chars = @{}; CaCount = 1 }
    $g.PkiBack = New-Object System.Collections.Stack
    # B1: the Overview's link to the hierarchy does what the palette command does.
    $ui.BtnOpenHierarchy.Add_Click({ Invoke-MspkiGuiCommand -Name 'pkihier' })
    $btnClick = [System.Windows.Controls.Primitives.ButtonBase]::ClickEvent
    foreach ($n in 'RbPkiHier', 'RbPkiTpl', 'RbPkiIssued', 'RbPkiAddr', 'RbPkiWatch', 'RbPkiLocal') { $ui[$n].Add_Checked({ try { Set-MspkiGuiPkiView } catch { $null = $_ } }) }
    $ui.BtnPkiRun.Add_Click({ Start-MspkiGuiRun })

    # Hierarchy: a row opens its CA in the pane; Enter moves the focus to the pane.
    $ui.PkiHierList.Add_SelectionChanged({
        $s = $script:MspkiGui
        if ($s.PkiSilent) { return }
        $row = $s.Ui.PkiHierList.SelectedItem
        if ($null -ne $row) { Request-MspkiGuiPkiPane -Tag ([string]$row.Tag) }
    })
    $ui.PkiHierList.Add_SizeChanged({ try { Update-MspkiGuiPkiWideMode } catch { $null = $_ } })
    $ui.PkiGrid.Add_SizeChanged({ try { Update-MspkiGuiPkiWideMode } catch { $null = $_ } })
    $toPane = {
        param($sender, $e)
        if ($e.Key -eq [System.Windows.Input.Key]::Return) { $h = $script:MspkiGui.Ui.PkiHost; if ($null -ne $h.Content -and [string]$h.Content.Kind -ne 'None') { [void]$h.MoveFocus((New-Object System.Windows.Input.TraversalRequest([System.Windows.Input.FocusNavigationDirection]::First))); $e.Handled = $true } }
    }
    $ui.PkiHierList.Add_PreviewKeyDown($toPane)
    # GUI-2 C4: M on a row of the hierarchy shows that CA on the Discovery map (the pane has the same step as a link).
    $ui.PkiHierList.Add_PreviewKeyDown({
        param($sender, $e)
        if ($e.Key -ne [System.Windows.Input.Key]::M -or [System.Windows.Input.Keyboard]::Modifiers -ne [System.Windows.Input.ModifierKeys]::None) { return }
        $c = $script:MspkiGui.Ui.PkiHost.Content
        if ($null -ne $c -and $null -ne $c.PSObject.Properties['MapTag'] -and [string]$c.MapTag) { $e.Handled = $true; try { [void](Show-MspkiGuiPkiOnMap -EntityId ([string]$c.MapTag).Substring(7)) } catch { $null = $_ } }
    })
    # GUI-2 C2: a card of "At a glance" selects the CA it names, or opens the view it counts.
    $ui.PkiGlanceList.AddHandler($btnClick, [System.Windows.RoutedEventHandler]{
        param($s, $e)
        $t = (& $script:MspkiGuiTagOf $e)
        if (-not $t) { return }
        try { if ($t.StartsWith('pkiview:')) { Set-MspkiGuiPkiView -Mode $t.Substring(8) } elseif ($t.StartsWith('pkica:')) { Open-MspkiGuiPkiItem -What $t } } catch { $null = $_ }
    })

    # Matrix: chips, search, filters, selection, sorting, copy, export.
    # FIX-3 B3 (REVIEW-GUI-1 D6): the chips answer the change of their state, not the click, so UI Automation's Toggle pattern (which
    # changes the state without a click) filters exactly as Space and the mouse do. Turning the chip that is on off turns it on again.
    foreach ($n in 'ChipPkiAll', 'ChipPkiPub', 'ChipPkiNone', 'ChipPkiDis', 'ChipPkiRisk') {
        $ui[$n].Add_Checked({ param($sender, $e) if (-not $script:MspkiGui.PkiSilent) { Set-MspkiGuiPkiChip -Chip ([string]$sender.Tag) } })
        $ui[$n].Add_Unchecked({ param($sender, $e) if (-not $script:MspkiGui.PkiSilent) { Set-MspkiGuiPkiChip -Chip ([string]$sender.Tag) } })
    }
    $ui.FltPki.Add_TextChanged({ Update-MspkiGuiPkiMatrixFilter })
    $ui.FltPkiPurpose.Add_SelectionChanged({ Update-MspkiGuiPkiMatrixFilter })
    $ui.FltPkiCa.Add_SelectionChanged({
        $s = $script:MspkiGui
        if ($s.PkiSilent -or $null -eq $s.Pki) { return }
        Update-MspkiGuiPkiMatrixFilter
        # Selecting a CA shows what it serves: the grid keeps only its templates and the pane opens the CA.
        $i = [int]$s.Ui.FltPkiCa.SelectedIndex - 1
        if ($i -lt 0 -or $i -ge @($s.Pki.Matrix.Columns).Count) { return }
        # In its own short step after the grid has been filtered (the latest request wins: the CA, not the first row of its list).
        Request-MspkiGuiPkiPane -Tag ('pkica:' + [string]@($s.Pki.Matrix.Columns)[$i].Key)
    })
    $ui.BtnPkiTplClear.Add_Click({ Clear-MspkiGuiPkiMatrixFilter })
    $ui.BtnPkiTplEmptyClear.Add_Click({ Clear-MspkiGuiPkiMatrixFilter })
    $ui.PkiGrid.Add_SelectionChanged({
        $s = $script:MspkiGui
        if ($s.PkiSilent) { return }
        $rv = $s.Ui.PkiGrid.SelectedItem
        if ($rv -is [System.Data.DataRowView]) { Request-MspkiGuiPkiPane -Tag ('tpl:' + [string]$rv['Name']) }
    })
    $ui.PkiGrid.Add_Sorting({ param($sender, $e) $e.Handled = $true; try { Invoke-MspkiGuiPkiMatrixSort -Column $e.Column } catch { $null = $_ } })
    $copyTpl = { $t = Get-MspkiGuiPkiSelectedText -Grid Templates; if ($t -and (Set-MspkiGuiClipboard -Text $t)) { [void](Show-MspkiGuiToast -Text 'The selected templates are on the clipboard.' -Tone Good) } }
    $script:MspkiGuiPkiCopyTpl = $copyTpl
    $ui.PkiGrid.Add_PreviewKeyDown({
        param($sender, $e)
        if ($e.Key -eq [System.Windows.Input.Key]::C -and ([System.Windows.Input.Keyboard]::Modifiers -band [System.Windows.Input.ModifierKeys]::Control)) { & $script:MspkiGuiPkiCopyTpl; $e.Handled = $true; return }
        if ($e.Key -eq [System.Windows.Input.Key]::Return) { $h = $script:MspkiGui.Ui.PkiHost; [void]$h.MoveFocus((New-Object System.Windows.Input.TraversalRequest([System.Windows.Input.FocusNavigationDirection]::First))); $e.Handled = $true }
    })
    $ui.BtnPkiTplCopy.Add_Click({ & $script:MspkiGuiPkiCopyTpl })
    $ui.MenuPkiCopyRows.Add_Click({ & $script:MspkiGuiPkiCopyTpl })
    $ui.MenuPkiCopyName.Add_Click({ $rv = $script:MspkiGui.Ui.PkiGrid.SelectedItem; if ($rv -is [System.Data.DataRowView]) { [void](Set-MspkiGuiClipboard -Text ([string]$rv['Name'])) } })
    $ui.BtnPkiTplExport.Add_Click({ [void](Export-MspkiGuiPkiView -Grid Templates) })
    $rightSelect = {
        param($sender, $e)
        $d = $e.OriginalSource -as [System.Windows.DependencyObject]
        while ($null -ne $d -and $d -isnot [System.Windows.Controls.DataGridRow]) { $d = [System.Windows.Media.VisualTreeHelper]::GetParent($d) }
        if ($null -ne $d -and -not $d.IsSelected) { $sender.SelectedItems.Clear(); $d.IsSelected = $true }
    }
    $ui.PkiGrid.Add_PreviewMouseRightButtonDown($rightSelect)
    $ui.PkiIssuedGrid.Add_PreviewMouseRightButtonDown($rightSelect)

    # Issued certificates: tiles and top lists filter; search is debounced; sorting and filtering happen in the worker.
    $quick = [System.Windows.RoutedEventHandler]{ param($s, $e) $t = (& $script:MspkiGuiTagOf $e); if ($t) { Set-MspkiGuiPkiIssuedQuick -Tag $t } }
    $ui.PkiTileList.AddHandler($btnClick, $quick)
    $ui.PkiIssuedGrid.Add_SizeChanged({ try { Update-MspkiGuiPkiIssuedColumns } catch { $null = $_ } })
    $ui.PkiIssuedGrid.Add_SelectionChanged({
        $s = $script:MspkiGui
        if ($s.PkiSilent -or $null -eq $s.Pki) { return }
        $rv = $s.Ui.PkiIssuedGrid.SelectedItem
        if ($rv -is [System.Data.DataRowView]) { Request-MspkiGuiPkiPane -Row $rv }
    })
    $ui.BtnPkiQuickClear.Add_Click({ Set-MspkiGuiPkiIssuedQuick -Tag 'q:all' })
    $g.PkiSearchTimer = New-Object System.Windows.Threading.DispatcherTimer
    $g.PkiSearchTimer.Interval = [TimeSpan]::FromMilliseconds(220)
    $g.PkiSearchTimer.Add_Tick({ $script:MspkiGui.PkiSearchTimer.Stop(); try { Request-MspkiGuiPkiIssuedView } catch { $null = $_ } })
    $ui.FltPkiIssued.Add_TextChanged({ $s = $script:MspkiGui; if ($s.PkiSilent) { return }; $s.PkiSearchTimer.Stop(); $s.PkiSearchTimer.Start() })
    $ui.FltPkiIssuedCa.Add_SelectionChanged({ Request-MspkiGuiPkiIssuedView })
    $ui.BtnPkiIssuedClear.Add_Click({ Clear-MspkiGuiPkiIssuedFilter })
    $ui.PkiIssuedGrid.Add_Sorting({ param($sender, $e) $e.Handled = $true; try { Invoke-MspkiGuiPkiIssuedSort -Column $e.Column } catch { $null = $_ } })
    $copyIss = { $t = Get-MspkiGuiPkiSelectedText -Grid Issued; if ($t -and (Set-MspkiGuiClipboard -Text $t)) { [void](Show-MspkiGuiToast -Text 'The selected certificates are on the clipboard.' -Tone Good) } }
    $script:MspkiGuiPkiCopyIss = $copyIss
    $ui.PkiIssuedGrid.Add_PreviewKeyDown({ param($sender, $e) if ($e.Key -eq [System.Windows.Input.Key]::C -and ([System.Windows.Input.Keyboard]::Modifiers -band [System.Windows.Input.ModifierKeys]::Control)) { & $script:MspkiGuiPkiCopyIss; $e.Handled = $true } })
    $ui.BtnPkiIssuedCopy.Add_Click({ & $script:MspkiGuiPkiCopyIss })
    $ui.MenuPkiIssuedCopy.Add_Click({ & $script:MspkiGuiPkiCopyIss })
    $ui.BtnPkiIssuedExport.Add_Click({ [void](Export-MspkiGuiPkiView -Grid Issued) })
    # FINISH-1 Part C: the Addresses view. The filter is native, so it is applied at once (no script runs per row).
    $addrFilter = { $s = $script:MspkiGui; if ($s.PkiSilent) { return }; try { Update-MspkiGuiPkiAddressFilter } catch { $null = $_ } }
    $ui.FltPkiAddr.Add_TextChanged($addrFilter)
    $ui.FltPkiAddrKind.Add_SelectionChanged($addrFilter)
    $ui.FltPkiAddrResult.Add_SelectionChanged($addrFilter)
    foreach ($ev in 'Checked', 'Unchecked') { $ui.ChipPkiAddrNot."Add_$ev"($addrFilter) }
    $ui.BtnPkiAddrClear.Add_Click({ Clear-MspkiGuiPkiAddressFilter })
    foreach ($ev in 'Checked', 'Unchecked') { $ui.BtnPkiAddrFilters."Add_$ev"({ try { Update-MspkiGuiPkiAddressFilterMode } catch { $null = $_ } }) }
    $ui.PkiAddrPanel.Add_SizeChanged({ param($s, $e) if ($e.HeightChanged) { try { Update-MspkiGuiPkiAddressFilterMode } catch { $null = $_ } } })
    $ui.PkiAddrGrid.Add_SizeChanged({ try { Update-MspkiGuiPkiAddressColumns } catch { $null = $_ } })
    $ui.BtnPkiAddrEmptyClear.Add_Click({ Clear-MspkiGuiPkiAddressFilter; Set-MspkiGuiFocusLater -Element $script:MspkiGui.Ui.FltPkiAddr })
    $ui.PkiAddrGrid.Add_SelectionChanged({
            $s = $script:MspkiGui
            if ($s.PkiSilent) { return }
            $rv = $s.Ui.PkiAddrGrid.SelectedItem
            if ($rv -is [System.Data.DataRowView]) { Request-MspkiGuiPkiPane -Tag ('addr:' + [string]$rv['Url']) }
        })
    $ui.PkiAddrGrid.Add_PreviewMouseRightButtonDown($rightSelect)
    $copyAddr = { $t = Get-MspkiGuiPkiSelectedText -Grid Addresses; if ($t -and (Set-MspkiGuiClipboard -Text $t)) { [void](Show-MspkiGuiToast -Text $(if ($t.Contains("`n")) { 'The selected addresses are on the clipboard.' } else { 'The address is on the clipboard.' }) -Tone Good) } }
    $script:MspkiGuiPkiCopyAddr = $copyAddr
    $ui.PkiAddrGrid.Add_PreviewKeyDown({ param($sender, $e) if ($e.Key -eq [System.Windows.Input.Key]::C -and ([System.Windows.Input.Keyboard]::Modifiers -band [System.Windows.Input.ModifierKeys]::Control)) { & $script:MspkiGuiPkiCopyAddr; $e.Handled = $true } })
    $ui.BtnPkiAddrCopy.Add_Click({ & $script:MspkiGuiPkiCopyAddr })
    $ui.MenuPkiAddrCopy.Add_Click({ & $script:MspkiGuiPkiCopyAddr })
    $ui.BtnPkiAddrExport.Add_Click({ [void](Export-MspkiGuiPkiView -Grid Addresses) })
    $ui.BtnPkiIssuedAction.Add_Click({ param($sender, $e) Invoke-MspkiGuiPkiIssuedAction -Tag ([string]$sender.Tag) })
    # GUI-2: the legend of the matrix (a popup at the minimum size) and the column chooser of the issued table. Both are in-window cards;
    # Esc or a click elsewhere closes them (Close-MspkiGuiPopup).
    $ui.BtnPkiLegend.Add_Click({ $p = $script:MspkiGui.Ui.PopPkiLegend; $p.IsOpen = (-not $p.IsOpen) })
    $ui.BtnPkiColumns.Add_Click({
        $u = $script:MspkiGui.Ui
        $u.PopPkiColumns.IsOpen = (-not $u.PopPkiColumns.IsOpen)
        if ($u.PopPkiColumns.IsOpen) { [void]$u.PkiColumnList.Dispatcher.BeginInvoke([System.Windows.Threading.DispatcherPriority]::Input, [System.Action]{ [void]$script:MspkiGui.Ui.PkiColumnList.MoveFocus((New-Object System.Windows.Input.TraversalRequest([System.Windows.Input.FocusNavigationDirection]::First))) }) }
    })
    $colToggle = [System.Windows.RoutedEventHandler]{
        param($s, $e)
        $cb = $e.OriginalSource -as [System.Windows.Controls.CheckBox]
        if ($null -eq $cb -or -not [string]$cb.Tag) { return }
        try { Set-MspkiGuiPkiIssuedColumn -Name ([string]$cb.Tag) -Show ([bool]$cb.IsChecked) } catch { $null = $_ }
    }
    $ui.PkiColumnList.AddHandler($btnClick, $colToggle)
    $ui.BtnPkiColumnsReset.Add_Click({ try { Set-MspkiGuiPkiIssuedColumn -Reset } catch { $null = $_ } })

    # The details pane of this page.
    $ui.PkiHost.AddHandler($btnClick, [System.Windows.RoutedEventHandler]{ param($s, $e) Invoke-MspkiGuiPkiPaneCommand -Tag (& $script:MspkiGuiTagOf $e) })
    Reset-MspkiGuiPkiPage
}
