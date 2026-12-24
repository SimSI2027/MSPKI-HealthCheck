# GUI-7 Priority 3 (docs/GUI-DESIGN.md section 16), window side: the Watch-list and "This computer" views of the "CAs and templates"
# page, the shared sheet (CA certificate, thresholds, rights) and the read-only bar of a results file opened from disk. The models are
# pure (GuiCerts.ps1). Nothing here changes anything outside this window, except:
#   - the user's watch-list in gui-settings.json under the output folder (Save-MspkiGuiSettings, the guarded writer), and
#   - "Check again": ONE TLS handshake with ONE address the user listed and selected, made by the engine's own watch-list stage
#     (Invoke-MspkiWatchListAnalysis) in a background runspace. No sign-in is sent; an address with a user name or password never
#     reaches the list. It is the same request a run makes for that address (CLAUDE.md rule 4: the address is the user's instruction).
# Loaded by GuiApp.ps1.

function Get-MspkiGuiRunExtra {
    <#
    .SYNOPSIS
    The optional parameters a run gets from this window beyond the Run options switches: -WatchAddress (the user's list, when it holds
    an address) and the thresholds that differ from the defaults. An empty hashtable when there is neither.
    #>
    [CmdletBinding()]
    param()
    $g = $script:MspkiGui
    $extra = @{}
    $list = @()
    if ($null -ne $g.Settings -and $null -ne $g.Settings.PSObject.Properties['WatchAddresses']) { $list = @($g.Settings.WatchAddresses | Where-Object { $_ }) }
    if ($list.Count -gt 0) { $extra['WatchAddress'] = [string[]]$list }
    if ($g.Thresholds -is [hashtable]) {
        foreach ($f in $script:MspkiGuiThresholdFields) { if ($g.Thresholds.ContainsKey($f.Key) -and [int]$g.Thresholds[$f.Key] -ne [int]$f.Default) { $extra[$f.Key] = [int]$g.Thresholds[$f.Key] } }
    }
    return $extra
}

# ------------------------------------------------------------------------------------------------------------- Watch-list view

function Get-MspkiGuiShownInventory {
    # The inventory of the results on show, or $null.
    $g = $script:MspkiGui
    if ($null -ne $g.Data -and $null -ne $g.Data.PSObject.Properties['Inventory']) { return $g.Data.Inventory }
    return $null
}

function Update-MspkiGuiWatchView {
    <#
    .SYNOPSIS
    Builds the Watch-list rows again (the user's list, the results on show, what "Check again" saw) and keeps the selection by key.
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][string]$SelectKey = '')
    $g = $script:MspkiGui
    $ui = $g.Ui
    if ($null -eq $ui -or $null -eq $ui.PkiWatchList) { return }
    $saved = @(); if ($null -ne $g.Settings -and $null -ne $g.Settings.PSObject.Properties['WatchAddresses']) { $saved = @($g.Settings.WatchAddresses | Where-Object { $_ }) }
    $key = $SelectKey
    if (-not $key -and $null -ne $ui.PkiWatchList.SelectedItem) { $key = [string]$ui.PkiWatchList.SelectedItem.Key }
    $view = Get-MspkiGuiWatchView -Saved ([string[]]$saved) -Inventory (Get-MspkiGuiShownInventory) -Fresh $g.WatchFresh -BusyKey ([string]$g.WatchBusyKey)
    $g.WatchView = $view
    $g.CertsSilent = $true
    try {
        $ui.PkiWatchList.ItemsSource = @($view.Rows)
        $sel = $null
        if ($key) { $sel = @($view.Rows | Where-Object { [string]$_.Key -eq $key })[0] }
        $ui.PkiWatchList.SelectedItem = $sel
    }
    finally { $g.CertsSilent = $false }
    $ui.TxtPkiWatchSummary.Text = $(if ($view.HasRows) { 'Your watch-list' + $script:MspkiGuiDot + [string]$view.Summary } else { 'Your watch-list' })
    $ui.TxtPkiWatchShowing.Text = $(if ($view.HasRows) { 'Select an address for its certificate. Delete removes it from your list.' } else { '' })
    $ui.PkiWatchEmpty.Visibility = $(if ($view.HasRows) { 'Collapsed' } else { 'Visible' })
    $ui.TxtPkiWatchEmptyTitle.Text = [string]$view.EmptyTitle
    $ui.TxtPkiWatchEmptyText.Text = [string]$view.EmptyText
    Update-MspkiGuiWatchButton
    if ((Get-MspkiGuiPkiMode) -eq 'Watch') { Update-MspkiGuiWatchPane }
}

function Update-MspkiGuiWatchButton {
    # The footer buttons follow the selected row: what can be done with it, and why not.
    $g = $script:MspkiGui
    $ui = $g.Ui
    $row = $ui.PkiWatchList.SelectedItem
    $busy = [bool]$g.WatchBusyKey
    $ui.BtnPkiWatchCheck.IsEnabled = ($null -ne $row -and [bool]$row.CanCheck -and -not $busy -and $null -eq $g.Run)
    $ui.BtnPkiWatchRemove.IsEnabled = ($null -ne $row -and [bool]$row.CanRemove)
    $ui.BtnPkiWatchCopy.IsEnabled = ($null -ne $row)
    $ui.BtnPkiWatchKeep.Visibility = $(if ($null -ne $row -and [bool]$row.CanAdd) { 'Visible' } else { 'Collapsed' })
    $why = 'Read the certificate of the selected address again, now, from this computer (one TLS handshake, no sign-in)'
    if ($null -eq $row) { $why = 'Select an address first' }
    elseif ($null -ne $g.Run) { $why = 'A health check is running; it reads every address on your list' }
    elseif ($busy) { $why = 'An address is being checked; wait for it to finish' }
    elseif (-not [bool]$row.Saved) { $why = 'This address is not on your list. "Add to my list" first.' }
    elseif (-not [bool]$row.Valid) { $why = 'This address has no certificate to read (it is not a TLS address)' }
    $ui.BtnPkiWatchCheck.ToolTip = $why
}

function Update-MspkiGuiWatchPane {
    # The details pane of the Watch-list view: the selected address, or one sentence that says what to do.
    $g = $script:MspkiGui
    $ui = $g.Ui
    $row = $ui.PkiWatchList.SelectedItem
    if ($null -eq $row) {
        $has = ($null -ne $g.WatchView -and [bool]$g.WatchView.HasRows)
        $ui.PkiHost.Content = Get-MspkiGuiEmptyPane -Text $(if ($has) { 'Select an address to see the certificate it presents.' } else { 'Add an address to your watch-list to see the certificate it presents.' })
        return
    }
    $byId = @{}; if ($g.RowById -is [hashtable]) { $byId = $g.RowById }
    $th = @{}; if ($g.Thresholds -is [hashtable]) { $th = $g.Thresholds }
    $ui.PkiHost.Content = Get-MspkiGuiWatchPane -Row $row -RowById $byId -Thresholds $th
}

function Set-MspkiGuiWatchMessage {
    # The line under the "Add" box (why an address was refused); '' hides it. A screen reader hears it (polite live region).
    param([AllowEmptyString()][string]$Text = '')
    $ui = $script:MspkiGui.Ui
    $ui.TxtPkiWatchMsg.Text = $Text
    $ui.TxtPkiWatchMsg.Visibility = $(if ($Text) { 'Visible' } else { 'Collapsed' })
    if ($Text) {
        try { $peer = [System.Windows.Automation.Peers.UIElementAutomationPeer]::FromElement($ui.TxtPkiWatchMsg); if ($null -ne $peer) { $peer.RaiseAutomationEvent([System.Windows.Automation.Peers.AutomationEvents]::LiveRegionChanged) } } catch { $null = $_ }
    }
}

function Add-MspkiGuiWatchEntry {
    <#
    .SYNOPSIS
    Adds an address to the user's watch-list and saves the list (gui-settings.json under the output folder). Returns the result of
    Add-MspkiGuiWatchAddress. An address a run would not read is refused with the reason under the box; the box keeps the text so it
    can be corrected, except for an address that held a user name or password, which is cleared at once.
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][string]$Address, [switch]$FromBox)
    $g = $script:MspkiGui
    $ui = $g.Ui
    $list = @(); if ($null -ne $g.Settings) { $list = @($g.Settings.WatchAddresses | Where-Object { $_ }) }
    $r = Add-MspkiGuiWatchAddress -List ([string[]]$list) -Address $Address
    if (-not $r.Added) {
        Set-MspkiGuiWatchMessage -Text ([string]$r.Reason)
        # Rule 7: a password typed into the box does not stay on screen.
        if ($FromBox -and [string]$r.Address -match '\(removed\)@') { $ui.TxtPkiWatchAdd.Text = '' }
        return $r
    }
    $g.Settings.WatchAddresses = [string[]]@($r.List)
    $saved = Save-MspkiGuiSettings -Settings $g.Settings -AllowedRoot ([string]$g.OutputRoot)
    Set-MspkiGuiWatchMessage -Text $(if ($saved) { '' } else { 'Added for this window, but the list could not be saved: {0}' -f [string]$g.Settings.SaveError })
    if ($FromBox) { $ui.TxtPkiWatchAdd.Text = '' }
    Update-MspkiGuiWatchView -SelectKey ([string]$r.Key)
    return $r
}

function Remove-MspkiGuiWatchEntry {
    # Takes the selected address off the user's list, saves the list and says so (the notice offers nothing to run).
    [CmdletBinding()]
    param()
    $g = $script:MspkiGui
    $ui = $g.Ui
    $row = $ui.PkiWatchList.SelectedItem
    if ($null -eq $row -or -not [bool]$row.CanRemove) { return $false }
    $index = [int]$ui.PkiWatchList.SelectedIndex
    $g.Settings.WatchAddresses = [string[]]@(Remove-MspkiGuiWatchAddress -List ([string[]]@($g.Settings.WatchAddresses)) -Key ([string]$row.Key))
    [void](Save-MspkiGuiSettings -Settings $g.Settings -AllowedRoot ([string]$g.OutputRoot))
    if ($g.WatchFresh.ContainsKey([string]$row.Key)) { $g.WatchFresh.Remove([string]$row.Key) }
    Set-MspkiGuiWatchMessage -Text ''
    Update-MspkiGuiWatchView
    # The keyboard stays in the list, on the row that took the removed one's place.
    $n = @($ui.PkiWatchList.Items).Count
    if ($n -gt 0) { $ui.PkiWatchList.SelectedIndex = [math]::Min($index, $n - 1); Set-MspkiGuiFocusLater -Element $ui.PkiWatchList } else { Set-MspkiGuiFocusLater -Element $ui.TxtPkiWatchAdd }
    [void](Show-MspkiGuiToast -Text ('{0} is off your watch-list.' -f [string]$row.Address) -Tone Info)
    return $true
}

function Show-MspkiGuiWatchList {
    # Opens the "CAs and templates" page on the Watch-list view, with the keyboard in the list (or in the "Add" box when it is empty).
    [CmdletBinding()]
    param()
    $g = $script:MspkiGui
    $ui = $g.Ui
    Select-MspkiGuiTab -Index 9
    Set-MspkiGuiPkiView -Mode Watch
    if (@($ui.PkiWatchList.Items).Count -gt 0) { Set-MspkiGuiFocusLater -Element $ui.PkiWatchList } else { Set-MspkiGuiFocusLater -Element $ui.TxtPkiWatchAdd }
}

function Start-MspkiGuiWatchCheck {
    <#
    .SYNOPSIS
    "Check again" for the selected address: the engine's watch-list stage for that ONE address, in a background runspace (the window
    never waits). Only an address on the user's own list; not while a health check runs, not while "Skip network" is on. Returns
    $true when the check was started.
    #>
    [CmdletBinding()]
    param()
    $g = $script:MspkiGui
    $ui = $g.Ui
    $row = $ui.PkiWatchList.SelectedItem
    if ($null -eq $row -or -not [bool]$row.CanCheck -or [bool]$g.WatchBusyKey -or $null -ne $g.Run) { return $false }
    if ([bool]$ui.ChkSkipNetwork.IsChecked) {
        [void](Show-MspkiGuiToast -Text '"Skip network" is on in the run options, so nothing is contacted. Turn it off to check an address.' -Tone Info)
        return $false
    }
    $timeout = Test-MspkiGuiTimeout -Text ([string]$ui.TxtTimeout.Text)
    if ($null -eq $timeout) { $timeout = 5 }
    $th = @{}; if ($g.Thresholds -is [hashtable]) { foreach ($k in @($g.Thresholds.Keys)) { $th[$k] = $g.Thresholds[$k] } }
    $rs = [System.Management.Automation.Runspaces.RunspaceFactory]::CreateRunspace()
    $rs.ApartmentState = [System.Threading.ApartmentState]::MTA
    $rs.Open()
    $ps = [System.Management.Automation.PowerShell]::Create()
    $ps.Runspace = $rs
    $script = {
        param($modulePath, $address, $override, $timeoutSeconds)
        Import-Module -Name $modulePath -Force -ErrorAction Stop
        Invoke-MspkiWatchListAnalysis -Address @($address) -Thresholds (Get-MspkiThreshold -Override $override) -TimeoutSeconds $timeoutSeconds
    }
    [void]$ps.AddScript($script.ToString(), $true)
    [void]$ps.AddArgument([string]$g.ModulePath)
    [void]$ps.AddArgument([string]$row.Address)
    [void]$ps.AddArgument($th)
    [void]$ps.AddArgument([int]$timeout)
    $g.WatchCheck = [pscustomobject]@{ PowerShell = $ps; Runspace = $rs; Handle = $ps.BeginInvoke(); Key = [string]$row.Key; Address = [string]$row.Address }
    $g.WatchBusyKey = [string]$row.Key
    if ($null -eq $g.WatchTimer) {
        $g.WatchTimer = New-Object System.Windows.Threading.DispatcherTimer
        $g.WatchTimer.Interval = [TimeSpan]::FromMilliseconds(150)
        $g.WatchTimer.Add_Tick({ try { Complete-MspkiGuiWatchCheck } catch { $null = $_ } })
    }
    $g.WatchTimer.Start()
    Update-MspkiGuiWatchView -SelectKey ([string]$row.Key)
    return $true
}

function Complete-MspkiGuiWatchCheck {
    # Timer tick: when the background check has ended, its row replaces the address's row and the runspace is released.
    [CmdletBinding()]
    param()
    $g = $script:MspkiGui
    $c = $g.WatchCheck
    if ($null -eq $c) { if ($null -ne $g.WatchTimer) { $g.WatchTimer.Stop() }; return }
    if (-not $c.Handle.IsCompleted) { return }
    $g.WatchTimer.Stop()
    $g.WatchCheck = $null
    $g.WatchBusyKey = ''
    $result = $null; $err = ''
    try { $result = @($c.PowerShell.EndInvoke($c.Handle)) | Select-Object -Last 1 } catch { $err = $_.Exception.Message }
    if (-not $err -and $c.PowerShell.HadErrors -and $null -eq $result) { $err = [string](@($c.PowerShell.Streams.Error) | Select-Object -First 1) }
    try { $c.PowerShell.Dispose() } catch { $null = $_ }
    try { $c.Runspace.Dispose() } catch { $null = $_ }
    $row = $null
    if ($null -ne $result -and $null -ne $result.PSObject.Properties['Rows']) { $row = @($result.Rows | Where-Object { $null -ne $_ })[0] }
    if ($null -ne $row) {
        $g.WatchFresh[[string]$c.Key] = [pscustomobject]@{ Row = $row; At = [DateTime]::Now.ToString('HH:mm', [System.Globalization.CultureInfo]::InvariantCulture) }
        Update-MspkiGuiWatchView -SelectKey ([string]$c.Key)
        $shown = @($g.WatchView.Rows | Where-Object { [string]$_.Key -eq [string]$c.Key })[0]
        if ($null -ne $shown) { [void](Show-MspkiGuiToast -Text ('{0}: {1}. {2}' -f [string]$c.Address, [string]$shown.StatusPill.Text, [string]$shown.Line) -Tone $(switch ([string]$shown.StatusPill.Tone) { 'Good' { 'Good' } 'Bad' { 'Bad' } 'Warn' { 'Warn' } default { 'Info' } })) }
    }
    else {
        Update-MspkiGuiWatchView -SelectKey ([string]$c.Key)
        [void](Show-MspkiGuiToast -Text ('{0} could not be checked{1}' -f [string]$c.Address, $(if ($err) { ': ' + $err } else { '.' })) -Tone Warn)
    }
}

function Stop-MspkiGuiWatchCheck {
    # Ends a "Check again" that is still going (the window closes): leave nothing running.
    [CmdletBinding()]
    param()
    $g = $script:MspkiGui
    if ($null -eq $g) { return }
    if ($null -ne $g.WatchTimer) { try { $g.WatchTimer.Stop() } catch { $null = $_ } }
    $c = $g.WatchCheck
    $g.WatchCheck = $null; $g.WatchBusyKey = ''
    if ($null -eq $c) { return }
    try { [void]$c.PowerShell.BeginStop($null, $null) } catch { $null = $_ }
    try { $c.Runspace.Dispose() } catch { $null = $_ }
}

# ---------------------------------------------------------------------------------------------------------- This computer view

function Update-MspkiGuiLocalView {
    # Hands the certificates of this computer (of the results on show) to the list, with the summary line and the empty state.
    [CmdletBinding()]
    param()
    $g = $script:MspkiGui
    $ui = $g.Ui
    if ($null -eq $ui -or $null -eq $ui.PkiLocalList) { return }
    $view = Get-MspkiGuiLocalCertView -Inventory (Get-MspkiGuiShownInventory)
    $g.LocalView = $view
    $g.CertsSilent = $true
    try { $ui.PkiLocalList.ItemsSource = @($view.Rows); $ui.PkiLocalList.SelectedItem = $null } finally { $g.CertsSilent = $false }
    $ui.TxtPkiLocalSummary.Text = $(if ($view.HasRows) { 'This computer' + $script:MspkiGuiDot + [string]$view.Summary } else { 'This computer''s certificates' })
    $ui.PkiLocalEmpty.Visibility = $(if ($view.HasRows) { 'Collapsed' } else { 'Visible' })
    $ui.TxtPkiLocalEmptyTitle.Text = [string]$view.EmptyTitle
    $ui.TxtPkiLocalEmptyText.Text = [string]$view.EmptyText
    $ui.BtnPkiLocalCopy.IsEnabled = $false
}

function Update-MspkiGuiLocalPane {
    # The details pane of the "This computer" view: the selected certificate, or one sentence.
    $g = $script:MspkiGui
    $ui = $g.Ui
    $row = $ui.PkiLocalList.SelectedItem
    $ui.BtnPkiLocalCopy.IsEnabled = ($null -ne $row)
    if ($null -eq $row) { $ui.PkiHost.Content = Get-MspkiGuiEmptyPane -Text 'Select a certificate to see who issued it, when it expires and where it is stored.'; return }
    $ui.PkiHost.Content = Get-MspkiGuiLocalCertPane -Row $row
}

function Reset-MspkiGuiCertsPage {
    # The results on show went away: the watch-list keeps the user's addresses (not their old results); "This computer" empties.
    [CmdletBinding()]
    param()
    $g = $script:MspkiGui
    if ($null -eq $g -or $null -eq $g.Ui -or $null -eq $g.Ui.PkiWatchList -or -not ($g.WatchFresh -is [hashtable])) { return }
    $g.Ui.PkiLocalList.ItemsSource = $null
    $g.LocalView = $null
    Update-MspkiGuiWatchView
}

function Update-MspkiGuiCertsData {
    # New results are on show: their watch-list rows are newer than anything "Check again" saw before, so those are dropped.
    [CmdletBinding()]
    param([AllowNull()]$Data)
    $g = $script:MspkiGui
    if ($null -eq $g -or -not ($g.WatchFresh -is [hashtable])) { return }
    $g.WatchFresh = @{}
    Update-MspkiGuiWatchView
    Update-MspkiGuiLocalView
}

# ------------------------------------------------------------------------------------------------------------------ The sheet

function Set-MspkiGuiSheetStatus {
    # The line in the foot of the sheet (a polite live region): what just happened, or the standing sentence of the sheet.
    param([AllowEmptyString()][string]$Text = '', [ValidateSet('Muted', 'Good', 'Warn')][string]$Tone = 'Muted')
    $ui = $script:MspkiGui.Ui
    $ui.TxtSheetStatus.Text = $Text
    $ui.TxtSheetStatus.SetResourceReference([System.Windows.Controls.TextBlock]::ForegroundProperty, $(switch ($Tone) { 'Good' { 'B.GoodFore' } 'Warn' { 'B.BadFore' } default { 'B.Muted' } }))
    try { $peer = [System.Windows.Automation.Peers.UIElementAutomationPeer]::FromElement($ui.TxtSheetStatus); if ($null -ne $peer) { $peer.RaiseAutomationEvent([System.Windows.Automation.Peers.AutomationEvents]::LiveRegionChanged) } } catch { $null = $_ }
}

function Open-MspkiGuiSheet {
    <#
    .SYNOPSIS
    Shows a sheet (a model of New-MspkiGuiSheet) over the window. The keyboard goes to its first box (thresholds) or to its body, and
    stays inside; Esc or Close puts it back where it was. Returns $true.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Sheet, [switch]$Keep)
    $g = $script:MspkiGui
    $ui = $g.Ui
    if ($ui.SheetLayer.Visibility -ne 'Visible') { $g.SheetReturn = [System.Windows.Input.Keyboard]::FocusedElement }
    $g.Sheet = $Sheet
    $ui.SheetCard.DataContext = $Sheet
    if (-not $Keep) { Set-MspkiGuiSheetStatus -Text ([string]$Sheet.Status); $ui.SheetScroll.ScrollToVerticalOffset(0) }
    $ui.SheetLayer.Visibility = 'Visible'
    if (-not $Keep) {
        $ui.SheetCard.UpdateLayout()
        $first = $null
        if ([bool]$Sheet.HasFields -and -not [bool]$Sheet.ReadOnly) { $first = Get-MspkiGuiSheetBox | Select-Object -First 1 }
        if ($null -eq $first) { $first = $ui.SheetScroll }
        [void]$first.Focus()
        Set-MspkiGuiFocusLater -Element $first
    }
    return $true
}

function Close-MspkiGuiSheet {
    # Closes the sheet and puts the keyboard back where it was. Returns $true when it was open.
    [CmdletBinding()]
    param()
    $g = $script:MspkiGui
    $ui = $g.Ui
    if ($null -eq $ui.SheetLayer -or $ui.SheetLayer.Visibility -ne 'Visible') { return $false }
    $ui.SheetLayer.Visibility = 'Collapsed'
    $ui.SheetCard.DataContext = $null
    $g.Sheet = $null
    $back = $g.SheetReturn; $g.SheetReturn = $null
    if ($null -ne $back -and $back -is [System.Windows.UIElement] -and $back.IsVisible) { try { [void]$back.Focus() } catch { $null = $_ } }
    return $true
}

function Get-MspkiGuiSheetBox {
    # The number boxes of the threshold sheet, in their order on screen (each carries its key in Tag).
    $ui = $script:MspkiGui.Ui
    $out = New-Object System.Collections.ArrayList
    $walk = {
        param($el)
        $n = [System.Windows.Media.VisualTreeHelper]::GetChildrenCount($el)
        for ($i = 0; $i -lt $n; $i++) {
            $c = [System.Windows.Media.VisualTreeHelper]::GetChild($el, $i)
            if ($c -is [System.Windows.Controls.TextBox] -and [string]$c.Tag -and $c.IsVisible) { [void]$out.Add($c) } else { & $walk $c }
        }
    }
    & $walk $ui.SheetFields
    return $out.ToArray()
}

function Open-MspkiGuiCaCertSheet {
    # The CA certificate sheet of one CA of the results on show. A notice, and $false, when the run holds no certificate for it.
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$Thumbprint)
    $g = $script:MspkiGui
    $folder = ''; if ($null -ne $g.Data -and $g.Data.OutputFolder) { $folder = [string]$g.Data.OutputFolder }
    $sheet = Get-MspkiGuiCaCertSheet -Inventory (Get-MspkiGuiShownInventory) -Thumbprint $Thumbprint -OutputFolder $folder
    if ($null -eq $sheet) { [void](Show-MspkiGuiToast -Text 'The run on show does not hold this CA certificate.' -Tone Info); return $false }
    return (Open-MspkiGuiSheet -Sheet $sheet)
}

function Open-MspkiGuiThresholdSheet {
    <#
    .SYNOPSIS
    The threshold sheet. Default: the values the next run of this window will use, to change (never saved; nothing on a server is
    changed). -OfRun: the values the run on show used, to read.
    #>
    [CmdletBinding()]
    param([switch]$OfRun)
    $g = $script:MspkiGui
    if ($OfRun) {
        $p = $null
        if ($null -ne $g.Data -and $null -ne $g.Data.RunInfo -and $null -ne $g.Data.RunInfo.PSObject.Properties['Parameters']) { $p = $g.Data.RunInfo.Parameters }
        if ($null -eq $p) { [void](Show-MspkiGuiToast -Text 'There is no run on show, so there are no thresholds of a run to read.' -Tone Info); return $false }
        return (Open-MspkiGuiSheet -Sheet (Get-MspkiGuiThresholdSheet -ReadOnly -RunValues $p))
    }
    $vals = @{}; if ($g.Thresholds -is [hashtable]) { $vals = $g.Thresholds }
    return (Open-MspkiGuiSheet -Sheet (Get-MspkiGuiThresholdSheet -Values $vals))
}

function Open-MspkiGuiRightsSheet {
    # The sheet "Which right unlocks which check", from the rights table of the report (the checks' own required-rights data).
    [CmdletBinding()]
    param()
    $g = $script:MspkiGui
    $has = ($null -ne $g.Data -and $null -ne $g.Data.RunInfo)
    $rows = @()
    try {
        if ($has) { $rows = @(Get-MspkiRightsTable -Findings @($g.Data.Findings | Where-Object { $null -ne $_ }) -RunInfo $g.Data.RunInfo -Inventory $g.Data.Inventory) }
        else { $rows = @(Get-MspkiRightsTable) }
    }
    catch { [void](Show-MspkiGuiToast -Text ('The rights table could not be built: {0}' -f $_.Exception.Message) -Tone Warn); return $false }
    return (Open-MspkiGuiSheet -Sheet (Get-MspkiGuiRightsSheet -Rows $rows -HasRun $has))
}

function Update-MspkiGuiThresholdSummary {
    # The line beside "Thresholds" in the run options: the defaults, or what this window changed.
    $g = $script:MspkiGui
    $vals = @{}; if ($g.Thresholds -is [hashtable]) { $vals = $g.Thresholds }
    $g.Ui.TxtThresholdSummary.Text = Get-MspkiGuiThresholdSummary -Values $vals
}

function Invoke-MspkiGuiSheetAction {
    <#
    .SYNOPSIS
    A button of the sheet. Copy: the sheet as text. Primary and Second exist only on the threshold sheet: "Use these values" checks
    what was typed (a refused value is marked with its reason and nothing is taken) and keeps the values for the runs of this window;
    "Back to the defaults" puts the defaults into the boxes.
    #>
    [CmdletBinding()]
    param([ValidateSet('Copy', 'Primary', 'Second')][string]$What)
    $g = $script:MspkiGui
    $sheet = $g.Sheet
    if ($null -eq $sheet) { return }
    if ($What -eq 'Copy') {
        if (Set-MspkiGuiClipboard -Text ([string]$sheet.CopyText)) { Set-MspkiGuiSheetStatus -Text 'Copied to the clipboard.' -Tone Good } else { Set-MspkiGuiSheetStatus -Text 'The clipboard is busy; it is tried again for a moment.' -Tone Warn }
        return
    }
    if ([string]$sheet.Kind -ne 'Thresholds' -or [bool]$sheet.ReadOnly) { return }
    if ($What -eq 'Second') {
        [void](Open-MspkiGuiSheet -Sheet (Get-MspkiGuiThresholdSheet -Values @{}) -Keep)
        Set-MspkiGuiSheetStatus -Text 'The defaults are in the boxes. Choose "Use these values" to take them.'
        $b = Get-MspkiGuiSheetBox | Select-Object -First 1; if ($null -ne $b) { [void]$b.Focus() }
        return
    }
    $typed = @{}
    foreach ($f in @($sheet.Fields)) { $typed[[string]$f.Key] = [string]$f.Text }
    $check = Test-MspkiGuiThresholdInput -Text $typed
    if (-not $check.Ok) {
        [void](Open-MspkiGuiSheet -Sheet (Get-MspkiGuiThresholdSheet -Typed $typed -Errors $check.Errors) -Keep)
        $n = $check.Errors.Count
        Set-MspkiGuiSheetStatus -Text ('Nothing was taken: {0}. Each is marked below.' -f $(if ($n -eq 1) { '1 value needs a correction' } else { '{0} values need a correction' -f $n })) -Tone Warn
        $g.Ui.SheetCard.UpdateLayout()
        $bad = @(Get-MspkiGuiSheetBox | Where-Object { $check.Errors.ContainsKey([string]$_.Tag) }) | Select-Object -First 1
        if ($null -ne $bad) { [void]$bad.Focus(); $bad.SelectAll(); $bad.BringIntoView() }
        return
    }
    $g.Thresholds = @{}
    foreach ($k in @($check.Values.Keys)) { $g.Thresholds[$k] = [int]$check.Values[$k] }
    Update-MspkiGuiThresholdSummary
    [void](Close-MspkiGuiSheet)
    [void](Show-MspkiGuiToast -Text $(if (@($check.Changed).Count -eq 0) { 'The thresholds are the defaults. The next run uses them.' } else { 'The next run of this window uses your thresholds. They are not saved.' }) -Tone Good)
    try { if ((Get-MspkiGuiPkiMode) -eq 'Watch') { Update-MspkiGuiWatchPane } } catch { $null = $_ }
}

# ---------------------------------------------------------------------------------------------------------- Read-only bar

function Update-MspkiGuiReadOnlyBar {
    # Owner decisions D27 and D28: the bar over every page while a results file opened from disk is on show.
    [CmdletBinding()]
    param([bool]$Loaded = $false, [AllowNull()]$RunInfo = $null)
    $ui = $script:MspkiGui.Ui
    if ($null -eq $ui.ReadOnlyBar) { return }
    if (-not $Loaded) { $ui.ReadOnlyBar.Visibility = 'Collapsed'; Set-MspkiGuiPageMargin -Tight $false; return }
    $when = ''
    if ($null -ne $RunInfo) { $d = ConvertTo-MspkiGuiDateTime -Value $RunInfo.StartedUtc; if ($null -ne $d) { $when = Format-MspkiGuiTime -Value $d } }
    $m = Get-MspkiGuiReadOnlyBar -When $when
    $ui.TxtReadOnlyTitle.Text = [string]$m.Title
    $ui.TxtReadOnlyWhen.Text = [string]$m.When
    $ui.TxtReadOnlyText.Text = [string]$m.Text
    $ui.ReadOnlyBar.ToolTip = [string]$m.Name
    [System.Windows.Automation.AutomationProperties]::SetName($ui.ReadOnlyBar, [string]$m.Name)
    $ui.ReadOnlyBar.Visibility = 'Visible'
    Update-MspkiGuiReadOnlyWhen
    Set-MspkiGuiPageMargin -Tight $true
}

function Update-MspkiGuiReadOnlyWhen {
    # Priority 4: in a low window the bar keeps to one line (Test-MspkiGuiReadOnlyBarShort); otherwise the style decides (it hides the
    # date with the compact page list).
    $g = $script:MspkiGui
    if ($null -eq $g -or $null -eq $g.Ui.TxtReadOnlyWhen -or $null -eq $g.Window) { return }
    $root = $g.Window.Content
    $h = 0.0
    if ($root -is [System.Windows.FrameworkElement]) { $h = [double]$root.ActualHeight }
    $t = $g.Ui.TxtReadOnlyWhen
    if (Test-MspkiGuiReadOnlyBarShort -ViewHeight $h) { if ([string]$t.Visibility -ne 'Collapsed') { $t.Visibility = 'Collapsed' } }
    elseif ($t.ReadLocalValue([System.Windows.UIElement]::VisibilityProperty) -ne [System.Windows.DependencyProperty]::UnsetValue) { $t.ClearValue([System.Windows.UIElement]::VisibilityProperty) }
}

function Set-MspkiGuiPageMargin {
    # While the read-only bar is on show, each page gives back 20 px (10 above its title, 10 below its content), so that the bar costs
    # a page 8 px: at the minimum window size the Findings page keeps its eight rows (AUDIT-6A A6A-11). The margins come back with a
    # live run. A page whose margins are smaller than the standard (the Overview scrolls) is left alone.
    # GUI-8 (G7-6): a short window (lower than 740 px) shrinks them further (Get-MspkiGuiPageMargin); both states are kept, so either
    # caller may leave its own out.
    param([AllowNull()][object]$Tight = $null, [AllowNull()][object]$Short = $null)
    $g = $script:MspkiGui
    $ui = $g.Ui
    if (-not ($g.PageMargins -is [hashtable])) { $g.PageMargins = @{} }
    if ($null -ne $Tight) { $g.PageTight = [bool]$Tight }
    if ($null -ne $Short) { $g.PageShort = [bool]$Short }
    $tightNow = [bool]$g.PageTight; $shortNow = [bool]$g.PageShort
    foreach ($tab in @($ui.TabSummary, $ui.TabFindings, $ui.TabMap, $ui.TabTimeline, $ui.TabObjects, $ui.TabServices, $ui.TabHistory, $ui.TabLog, $ui.TabLearn, $ui.TabPki, $ui.TabQuantum, $ui.TabMigration)) {
        if ($null -eq $tab) { continue }
        $c = $tab.Content
        if (-not ($c -is [System.Windows.FrameworkElement])) { continue }
        $key = [string]$tab.Name
        if (-not $g.PageMargins.ContainsKey($key)) { $g.PageMargins[$key] = $c.Margin }
        $m = $g.PageMargins[$key]
        $v = Get-MspkiGuiPageMargin -Top $m.Top -Bottom $m.Bottom -Tight $tightNow -Short $shortNow
        $want = New-Object System.Windows.Thickness($m.Left, [double]$v.Top, $m.Right, [double]$v.Bottom)
        if ($c.Margin -ne $want) { $c.Margin = $want }
    }
}

function Update-MspkiGuiShortMode {
    <#
    .SYNOPSIS
    GUI-8 (G7-6): follows the height of the window's content. In a short window (Test-MspkiGuiShortWindow) the root is tagged "Short"
    (the page subtitles and the map's legend follow the tag in the XAML) and the page margins shrink. Cheap: it acts only on a change.
    #>
    [CmdletBinding()]
    param()
    $g = $script:MspkiGui
    if ($null -eq $g -or $null -eq $g.Window) { return }
    $root = $g.Window.Content
    if (-not ($root -is [System.Windows.FrameworkElement])) { return }
    $short = Test-MspkiGuiShortWindow -ViewHeight ([double]$root.ActualHeight)
    if ($g.ContainsKey('PageShort') -and [bool]$g.PageShort -eq $short -and ([string]$root.Tag -eq 'Short') -eq $short) { return }
    $root.Tag = $(if ($short) { 'Short' } else { '' })
    Set-MspkiGuiPageMargin -Short $short
    try { Update-MspkiGuiNavMode } catch { $null = $_ }
    try { Update-MspkiGuiMapLegendMode } catch { $null = $_ }
    try { Update-MspkiGuiTimelineShortMode } catch { $null = $_ }
}

# ------------------------------------------------------------------------------------------------------------- Keyboard order

function Set-MspkiGuiGridTabStop {
    <#
    .SYNOPSIS
    GUI-7 Priority 4: makes a table ONE Tab stop. Arrow keys move inside it; Tab and Shift+Tab leave it (WPF's default walks every cell
    of every row first: hundreds of key presses on the Findings page). The table and its rows are "Once" in the theme; the panel that
    holds the cells of a row is a Tab group that WPF sets in code, so it is set here, for the row the keyboard is in, when Tab is
    pressed. The key itself is left to the table. Ctrl+Tab is WPF's own way out and is not touched.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Grid)
    $Grid.Add_PreviewKeyDown({
            param($s, $e)
            if ($e.Key -ne [System.Windows.Input.Key]::Tab) { return }
            try {
                $p = $e.OriginalSource
                while ($null -ne $p -and -not ($p -is [System.Windows.Controls.DataGridCell])) { $p = $(if ($p -is [System.Windows.Media.Visual]) { [System.Windows.Media.VisualTreeHelper]::GetParent($p) } else { $null }) }
                if ($null -eq $p) { return }
                $panel = [System.Windows.Media.VisualTreeHelper]::GetParent($p)
                if ($null -ne $panel -and [System.Windows.Input.KeyboardNavigation]::GetTabNavigation($panel) -ne [System.Windows.Input.KeyboardNavigationMode]::Once) {
                    [System.Windows.Input.KeyboardNavigation]::SetTabNavigation($panel, [System.Windows.Input.KeyboardNavigationMode]::Once)
                }
            }
            catch { $null = $_ }
        })
}

# ------------------------------------------------------------------------------------------------------------------ Wiring

function Initialize-MspkiGuiCertsPage {
    <#
    .SYNOPSIS
    Wires the Watch-list and "This computer" views, the sheet and the read-only bar. The user's list is read from the settings and
    every address is checked again with the engine's own reader before it is used.
    #>
    [CmdletBinding()]
    param()
    $g = $script:MspkiGui
    $ui = $g.Ui
    $g.Thresholds = @{}; $g.WatchFresh = @{}; $g.WatchBusyKey = ''; $g.WatchCheck = $null; $g.WatchTimer = $null; $g.WatchView = $null; $g.LocalView = $null
    $g.Sheet = $null; $g.SheetReturn = $null; $g.CertsSilent = $false
    if ($null -eq $g.Settings) { $g.Settings = Read-MspkiGuiSettings -OutputRoot ([string]$g.OutputRoot) }
    if ($null -eq $g.Settings.PSObject.Properties['WatchAddresses']) { $g.Settings | Add-Member -NotePropertyName WatchAddresses -NotePropertyValue @() }
    $g.Settings.WatchAddresses = [string[]]@(ConvertTo-MspkiGuiWatchList -Value @($g.Settings.WatchAddresses))

    # Watch-list: add (button, Enter), select, remove (button, Delete), check again, copy (button, Ctrl+C).
    $ui.BtnPkiWatchAdd.Add_Click({ try { [void](Add-MspkiGuiWatchEntry -Address ([string]$script:MspkiGui.Ui.TxtPkiWatchAdd.Text) -FromBox) } catch { Set-MspkiGuiWatchMessage -Text ('That did not work: {0}' -f $_.Exception.Message) } })
    $ui.TxtPkiWatchAdd.Add_PreviewKeyDown({
            param($s, $e)
            if ($e.Key -ne [System.Windows.Input.Key]::Enter -and $e.Key -ne [System.Windows.Input.Key]::Return) { return }
            $e.Handled = $true
            try { [void](Add-MspkiGuiWatchEntry -Address ([string]$script:MspkiGui.Ui.TxtPkiWatchAdd.Text) -FromBox) } catch { Set-MspkiGuiWatchMessage -Text ('That did not work: {0}' -f $_.Exception.Message) }
        })
    $ui.PkiWatchList.Add_SelectionChanged({
            $s = $script:MspkiGui
            if ($s.CertsSilent) { return }
            try { Update-MspkiGuiWatchButton; if ((Get-MspkiGuiPkiMode) -eq 'Watch') { Update-MspkiGuiWatchPane } } catch { $null = $_ }
        })
    $copyWatch = { $c = $script:MspkiGui.Ui.PkiHost.Content; if ($null -ne $c -and $null -ne $c.PSObject.Properties['CopyText'] -and [string]$c.CopyText -and (Set-MspkiGuiClipboard -Text ([string]$c.CopyText))) { [void](Show-MspkiGuiToast -Text 'Copied to the clipboard.' -Tone Good) } }
    $ui.PkiWatchList.Add_PreviewKeyDown({
            param($s, $e)
            try {
                if ($e.Key -eq [System.Windows.Input.Key]::Delete) { if (Remove-MspkiGuiWatchEntry) { $e.Handled = $true } }
                elseif ($e.Key -eq [System.Windows.Input.Key]::C -and ([System.Windows.Input.Keyboard]::Modifiers -band [System.Windows.Input.ModifierKeys]::Control)) { $script:MspkiGui.Ui.BtnPkiWatchCopy.RaiseEvent((New-Object System.Windows.RoutedEventArgs([System.Windows.Controls.Primitives.ButtonBase]::ClickEvent))); $e.Handled = $true }
            }
            catch { $null = $_ }
        })
    $ui.BtnPkiWatchCheck.Add_Click({ try { [void](Start-MspkiGuiWatchCheck) } catch { [void](Show-MspkiGuiToast -Text ('The address could not be checked: {0}' -f $_.Exception.Message) -Tone Warn) } })
    $ui.BtnPkiWatchRemove.Add_Click({ try { [void](Remove-MspkiGuiWatchEntry) } catch { $null = $_ } })
    $ui.BtnPkiWatchKeep.Add_Click({ try { $r = $script:MspkiGui.Ui.PkiWatchList.SelectedItem; if ($null -ne $r) { [void](Add-MspkiGuiWatchEntry -Address ([string]$r.Address)) } } catch { $null = $_ } })
    $ui.BtnPkiWatchCopy.Add_Click($copyWatch)

    # This computer: select, copy.
    $ui.PkiLocalList.Add_SelectionChanged({
            $s = $script:MspkiGui
            if ($s.CertsSilent) { return }
            try { if ((Get-MspkiGuiPkiMode) -eq 'Local') { Update-MspkiGuiLocalPane } } catch { $null = $_ }
        })
    $ui.PkiLocalList.Add_PreviewKeyDown({
            param($s, $e)
            if ($e.Key -eq [System.Windows.Input.Key]::C -and ([System.Windows.Input.Keyboard]::Modifiers -band [System.Windows.Input.ModifierKeys]::Control)) { try { $script:MspkiGui.Ui.BtnPkiLocalCopy.RaiseEvent((New-Object System.Windows.RoutedEventArgs([System.Windows.Controls.Primitives.ButtonBase]::ClickEvent))) } catch { $null = $_ }; $e.Handled = $true }
        })
    $ui.BtnPkiLocalCopy.Add_Click($copyWatch)

    # The sheet.
    $ui.BtnSheetClose.Add_Click({ [void](Close-MspkiGuiSheet) })
    $ui.BtnSheetDone.Add_Click({ [void](Close-MspkiGuiSheet) })
    $ui.SheetScrim.Add_MouseLeftButtonDown({ [void](Close-MspkiGuiSheet) })
    $ui.BtnSheetCopy.Add_Click({ try { Invoke-MspkiGuiSheetAction -What Copy } catch { Set-MspkiGuiSheetStatus -Text ('That did not work: {0}' -f $_.Exception.Message) -Tone Warn } })
    $ui.BtnSheetPrimary.Add_Click({ try { Invoke-MspkiGuiSheetAction -What Primary } catch { Set-MspkiGuiSheetStatus -Text ('That did not work: {0}' -f $_.Exception.Message) -Tone Warn } })
    $ui.BtnSheetSecond.Add_Click({ try { Invoke-MspkiGuiSheetAction -What Second } catch { Set-MspkiGuiSheetStatus -Text ('That did not work: {0}' -f $_.Exception.Message) -Tone Warn } })
    # Enter in a number box is "Use these values".
    $ui.SheetFields.Add_PreviewKeyDown({
            param($s, $e)
            if ($e.Key -ne [System.Windows.Input.Key]::Enter -and $e.Key -ne [System.Windows.Input.Key]::Return) { return }
            if (-not ($e.OriginalSource -is [System.Windows.Controls.TextBox])) { return }
            $e.Handled = $true
            try { Invoke-MspkiGuiSheetAction -What Primary } catch { Set-MspkiGuiSheetStatus -Text ('That did not work: {0}' -f $_.Exception.Message) -Tone Warn }
        })

    # Run options: the thresholds; Overview: the rights table and the thresholds of the run on show; the read-only bar.
    $ui.BtnThresholds.Add_Click({ try { [void](Open-MspkiGuiThresholdSheet) } catch { $null = $_ } })
    if ($null -ne $ui.BtnRights) { $ui.BtnRights.Add_Click({ try { [void](Open-MspkiGuiRightsSheet) } catch { $null = $_ } }) }
    if ($null -ne $ui.BtnRunThresholds) { $ui.BtnRunThresholds.Add_Click({ try { [void](Open-MspkiGuiThresholdSheet -OfRun) } catch { $null = $_ } }) }
    $ui.BtnReadOnlyRun.Add_Click({ Start-MspkiGuiRun })
    if ($g.Window.Content -is [System.Windows.FrameworkElement]) { $g.Window.Content.Add_SizeChanged({ try { Update-MspkiGuiReadOnlyWhen; Update-MspkiGuiShortMode } catch { $null = $_ } }) }
    # Priority 4: each table is one Tab stop.
    foreach ($n in 'FindingsGrid', 'PkiGrid', 'PkiIssuedGrid', 'PkiAddrGrid') { if ($null -ne $ui[$n]) { Set-MspkiGuiGridTabStop -Grid $ui[$n] } }
    # Grouped by category, the Findings table is a list of groups: Tab stops on each group's header (to fold it) and once in its rows.
    if ($null -ne $ui.ChkGroup -and $null -ne $ui.FindingsGrid) {
        $groupTab = {
            $u = $script:MspkiGui.Ui
            $mode = [System.Windows.Input.KeyboardNavigationMode]::Once
            # "Local": the table stays one group in the order of its panel (after the filters, before the footer), with its own stops inside.
            if ([bool]$u.ChkGroup.IsChecked) { $mode = [System.Windows.Input.KeyboardNavigationMode]::Local }
            [System.Windows.Input.KeyboardNavigation]::SetTabNavigation($u.FindingsGrid, $mode)
        }
        $ui.ChkGroup.Add_Checked($groupTab); $ui.ChkGroup.Add_Unchecked($groupTab)
        & $groupTab
    }
    Update-MspkiGuiThresholdSummary
    Update-MspkiGuiWatchView
    Update-MspkiGuiLocalView
}
