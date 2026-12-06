# "Copy fix script" in the window, window side (GUI-2; docs/GUI-DESIGN.md section 12). Opens and closes the fix-script screen (a sheet
# over the window), copies its texts and saves the script as a file under the run folder, and answers each action in the sheet itself.
# THE PRODUCT NEVER RUNS A FIX SCRIPT (hard rule 1): this file puts script text on the clipboard or into a file, and does nothing else
# with it. It does not start a process, open the saved file, or pass the text to anything that could run it
# (tests/Fix3.FixScripts.Tests.ps1 checks this file's code and its behaviour). Loaded by GuiApp.ps1.

function Test-MspkiGuiLiveShown {
    <#
    .SYNOPSIS
    Owner decision D28 (FIX-7, VERIFY-1 V1-01): whether the run on show is the check this window ran live on this computer. Only then
    are fix scripts offered. True only when the results on show are the very object the window built from its own finished run
    (Show-MspkiGuiRunResult); results opened from a file (Open results, -OpenResults, History, even this tool's own earlier save) are a
    read-only report. Nothing in a file can make this true: the answer is the window's own memory, not the file's content.
    #>
    [CmdletBinding()]
    [OutputType([bool])]
    param()
    $g = $script:MspkiGui
    if ($null -eq $g -or -not ($g -is [hashtable]) -or -not $g.ContainsKey('LiveData')) { return $false }
    return ($null -ne $g.LiveData -and $null -ne $g.Data -and [object]::ReferenceEquals($g.Data, $g.LiveData))
}

function Get-MspkiGuiSavedReportText {
    # D28: the one plain line said wherever a fix script would be reached from a report opened from a file. Pure.
    return 'This is a report opened from a file, so it offers no fix scripts: they are offered only for causes confirmed by a check run in this window on this computer. Run the check now (F5) to see what can be fixed.'
}

function Set-MspkiGuiFixStatus {
    <#
    .SYNOPSIS
    The confirmation line in the foot of the fix-script screen: a mark and one sentence, in the window (never a system notice). A
    screen reader hears it (the text block is a polite live region). -Reset puts the standing sentence back.
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][string]$Text = '', [ValidateSet('Good', 'Warn', 'Info')][string]$Tone = 'Good', [switch]$Reset)
    $ui = $script:MspkiGui.Ui
    if ($Reset) {
        $ui.FixStatusGlyph.Visibility = 'Collapsed'
        $ui.TxtFixStatus.Text = 'This tool never runs a script: read it, copy it or save it, and run it yourself where it belongs.'
        $ui.TxtFixStatus.SetResourceReference([System.Windows.Controls.TextBlock]::ForegroundProperty, 'B.Muted')
        return
    }
    $ui.FixStatusGlyph.Text = [string][char]$(switch ($Tone) { 'Good' { 0xE73E } 'Warn' { 0xE7BA } default { 0xE946 } })
    $ui.FixStatusGlyph.SetResourceReference([System.Windows.Controls.TextBlock]::ForegroundProperty, (Get-MspkiGuiToneKey -Tone $Tone))
    $ui.FixStatusGlyph.Visibility = 'Visible'
    $ui.TxtFixStatus.SetResourceReference([System.Windows.Controls.TextBlock]::ForegroundProperty, 'B.Text')
    $ui.TxtFixStatus.Text = $Text
    # UI Automation clients are told that the live region changed.
    try {
        $peer = [System.Windows.Automation.Peers.UIElementAutomationPeer]::FromElement($ui.TxtFixStatus)
        if ($null -eq $peer) { $peer = [System.Windows.Automation.Peers.UIElementAutomationPeer]::CreatePeerForElement($ui.TxtFixStatus) }
        if ($null -ne $peer) { $peer.RaiseAutomationEvent([System.Windows.Automation.Peers.AutomationEvents]::LiveRegionChanged) }
    }
    catch { $null = $_ }
}

function Open-MspkiGuiFixSheet {
    <#
    .SYNOPSIS
    Opens the fix-script screen on one finding and one catalog entry. Without an entry it opens only when exactly one script is offered:
    with several the user chooses by the cause each repairs, in the finding's details (owner decision D24), and a notice says so.
    Returns $true when it is open; $false, with a notice, when nothing is offered. Nothing is run: the screen shows text.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Finding, [string]$EntryId = '')
    $g = $script:MspkiGui
    $ui = $g.Ui
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    # D28 (FIX-7 V1-01): a report opened from a file offers no fix script, by any path (card, palette, Findings chip, Overview line).
    if (-not (Test-MspkiGuiLiveShown)) {
        [void](Show-MspkiGuiToast -Text (Get-MspkiGuiSavedReportText) -Tone Info)
        return $false
    }
    # The views were worked out by the background job; the sheet only wraps them (no catalog work on the window's thread).
    $views = @()
    if ($null -ne $g.FixStates -and $g.FixStates.ContainsKey([string]$Finding.Id)) { $views = @($g.FixStates[[string]$Finding.Id].Views) }
    $vm = Get-MspkiGuiFixSheet -Finding $Finding -EntryId $EntryId -FindingTitle (Get-MspkiGuiFindingTitle -Finding $Finding) -Views $views -SavedReport:(-not (Test-MspkiGuiLiveShown))
    if ($null -eq $vm) {
        $text = $(if (-not $EntryId -and $views.Count -gt 1) { 'This finding has {0} fix scripts. Choose one by the cause it repairs, in the details of the finding.' -f $views.Count } else { 'No fix script is offered for this finding.' })
        [void](Show-MspkiGuiToast -Text $text -Tone Info)
        return $false
    }
    if ($ui.FixLayer.Visibility -ne 'Visible') { $g.FixReturn = [System.Windows.Input.Keyboard]::FocusedElement }
    $g.FixSheet = $vm
    # What the confirmation box needs to build the sheet again as the user types (a removal script; owner decision D25).
    $g.FixSheetSource = [pscustomobject]@{ Finding = $Finding; Views = $views; Title = (Get-MspkiGuiFindingTitle -Finding $Finding) }
    # A confirmation is never carried over: the box is empty every time the screen opens.
    $g.FixConfirmQuiet = $true
    try { $ui.TxtFixConfirm.Text = '' } finally { $g.FixConfirmQuiet = $false }
    $ui.FixCard.DataContext = $vm
    Set-MspkiGuiFixStatus -Reset
    $ui.FixScroll.ScrollToVerticalOffset(0)
    $ui.FixLayer.Visibility = 'Visible'
    # The keyboard starts on the sheet's primary button, or, for a removal script (Copy is off), on the confirmation box. Tab stays
    # inside the sheet.
    $first = $(if ([bool]$vm.Locked) { $ui.TxtFixConfirm } else { $ui.BtnFixCopy })
    [void]$first.Focus()
    Set-MspkiGuiFocusLater -Element $first
    $g.FixOpenMs = [double]$sw.Elapsed.TotalMilliseconds
    return $true
}

function Close-MspkiGuiFixSheet {
    # Closes the fix-script screen and puts the keyboard back where it was (the button that opened it). Returns $true when it was open.
    [CmdletBinding()]
    param()
    $g = $script:MspkiGui
    $ui = $g.Ui
    if ($null -eq $ui.FixLayer -or $ui.FixLayer.Visibility -ne 'Visible') { return $false }
    $ui.FixLayer.Visibility = 'Collapsed'
    $ui.FixCard.DataContext = $null
    $g.FixSheet = $null; $g.FixSheetSource = $null
    $g.FixConfirmQuiet = $true
    try { $ui.TxtFixConfirm.Text = '' } finally { $g.FixConfirmQuiet = $false }
    $back = $g.FixReturn; $g.FixReturn = $null
    if ($null -ne $back -and $back -is [System.Windows.UIElement] -and $back.IsVisible) { try { [void]$back.Focus() } catch { $null = $_ } }
    return $true
}

function Update-MspkiGuiFixConfirm {
    <#
    .SYNOPSIS
    The confirmation box of a removal script changed (owner decision D25): the sheet is built again with what was typed. Only when
    that is the name of the CA does the new sheet hold the script, the copy text and the command line; until then, and again as soon
    as the text is changed, it holds none. The line in the foot says when Copy and Save start to work. Nothing is run.
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][string]$Typed = '')
    $g = $script:MspkiGui
    $ui = $g.Ui
    $old = $g.FixSheet
    $src = $g.FixSheetSource
    if ($null -eq $old -or $null -eq $src -or -not [bool]$old.NeedsConfirm) { return }
    if (-not (Test-MspkiGuiLiveShown)) { [void](Close-MspkiGuiFixSheet); return }
    $vm = Get-MspkiGuiFixSheet -Finding $src.Finding -EntryId ([string]$old.Id) -FindingTitle ([string]$src.Title) -Views $src.Views -Typed $Typed -SavedReport:(-not (Test-MspkiGuiLiveShown))
    if ($null -eq $vm) { return }
    $g.FixSheet = $vm
    $ui.FixCard.DataContext = $vm
    if ([bool]$old.Locked -and -not [bool]$vm.Locked) { Set-MspkiGuiFixStatus -Text (Get-MspkiGuiFixDoneText -What Confirmed -View $vm) -Tone Good }
    elseif (-not [bool]$old.Locked -and [bool]$vm.Locked) { Set-MspkiGuiFixStatus -Reset }
}

# (Save-MspkiGuiFixScript, the one place a fix script is written to disk, is in GuiState.ps1 with the window's other guarded writers.)

function Invoke-MspkiGuiFixAction {
    <#
    .SYNOPSIS
    One action of the fix-script screen: copy the script, the verify steps, the undo steps or the command line, or save the script as a
    file. The answer is the sentence in the sheet's foot. The text is only copied or written; it is never run.
    #>
    [CmdletBinding()]
    param([ValidateSet('script', 'verify', 'undo', 'command', 'save')][string]$What)
    $g = $script:MspkiGui
    $vm = $g.FixSheet
    if ($null -eq $vm) { return }
    # D28 (FIX-7 V1-01): the run on show changed to a report opened from a file while the sheet was open: nothing is handed out.
    if (-not (Test-MspkiGuiLiveShown)) {
        [void](Close-MspkiGuiFixSheet)
        [void](Show-MspkiGuiToast -Text (Get-MspkiGuiSavedReportText) -Tone Info)
        return
    }
    # A removal script stays locked until the name of the retired CA is typed (owner decision D25): the locked sheet holds no script
    # text, and the three actions that would hand the script out say why instead.
    if ($What -in @('script', 'command', 'save') -and $null -ne $vm.PSObject.Properties['Locked'] -and [bool]$vm.Locked) {
        Set-MspkiGuiFixStatus -Text (Get-MspkiGuiFixDoneText -What NeedsConfirm -View $vm) -Tone Warn
        return
    }
    if ($What -eq 'save') {
        $folder = ''; if ($null -ne $g.Data -and $g.Data.OutputFolder) { $folder = [string]$g.Data.OutputFolder }
        $r = Save-MspkiGuiFixScript -View $vm -OutputRoot ([string]$g.OutputRoot) -RunFolder $folder
        if ($r.Path) { $g.LastFixSave = [string]$r.Path; Set-MspkiGuiFixStatus -Text (Get-MspkiGuiFixDoneText -What Saved -View $vm -Path ([string]$r.Path)) -Tone Good }
        else { Set-MspkiGuiFixStatus -Text (Get-MspkiGuiFixDoneText -What NotSaved -Reason ([string]$r.Error)) -Tone Warn }
        return
    }
    $text = $(switch ($What) { 'script' { [string]$vm.CopyScript } 'verify' { [string]$vm.CopyVerify } 'undo' { [string]$vm.CopyUndo } default { [string]$vm.Command } })
    $done = $(switch ($What) { 'script' { 'Script' } 'verify' { 'Verify' } 'undo' { 'Undo' } default { 'Command' } })
    if (Set-MspkiGuiClipboard -Text $text) { Set-MspkiGuiFixStatus -Text (Get-MspkiGuiFixDoneText -What $done -View $vm) -Tone Good }
    else { Set-MspkiGuiFixStatus -Text (Get-MspkiGuiFixDoneText -What NotCopied) -Tone Warn }
}

function Add-MspkiGuiFixPalette {
    # Puts the "Fix script: ..." entries into the palette's index, whichever arrived first (the index of findings and objects, or the fix job).
    $g = $script:MspkiGui
    if ($null -eq $g.FixMap -or $g.FixMap.Count -eq 0 -or $null -eq $g.Rows -or @($g.PaletteItems).Count -eq 0) { return }
    $list = New-Object 'System.Collections.Generic.List[object]'
    foreach ($i in @($g.PaletteItems)) { if ($null -ne $i -and -not ([string]$i.Action).StartsWith('fix:')) { $list.Add($i) } }
    foreach ($i in @(Get-MspkiGuiFixPaletteItem -Rows ($g.Rows.ToArray()) -Map $g.FixMap)) { if ($null -ne $i) { $list.Add($i) } }
    $g.PaletteItems = $list.ToArray()
}

function Complete-MspkiGuiFixJob {
    <#
    .SYNOPSIS
    The fix states of the run on show arrived from the background worker: the Findings rows get their wrench and the chip its count, the
    Overview's actions their "Fix script" pill and the line under them, the palette its entries, and the finding on show its fix card.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Result)
    $g = $script:MspkiGui
    $ui = $g.Ui
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    # D28 (FIX-7 V1-01): an answer worked out for a live run is dropped when a report opened from a file is on show by now.
    if (-not [bool]$Result.SavedReport -and -not (Test-MspkiGuiLiveShown)) { return }
    $g.FixStates = $(if ($Result.States -is [hashtable]) { $Result.States } else { @{} })
    $g.FixMap = $(if ($Result.Map -is [hashtable]) { $Result.Map } else { @{} })
    if ([string]$Result.Error) { try { Add-MspkiGuiLogRow -Row (New-MspkiGuiLogRow -Text ('Fix scripts could not be matched: {0}' -f [string]$Result.Error) -Level 'Warning') } catch { $null = $_ } }
    # Findings page: the wrench on the rows, the chip with its count.
    if ($null -ne $g.RowById -and $g.RowById.Count -gt 0) {
        foreach ($fid in @($g.FixMap.Keys)) { if ($g.RowById.ContainsKey($fid)) { Set-MspkiGuiRowFix -Row $g.RowById[$fid] -Count ([int]$g.FixMap[$fid]) } }
        try { $ui.FindingsGrid.Items.Refresh() } catch { $null = $_ }
    }
    $ui.RunChipFix.Text = [string]$g.FixMap.Count
    $ui.ChipFix.Visibility = $(if ($g.FixMap.Count -gt 0) { 'Visible' } else { 'Collapsed' })
    # Overview: the pill on the actions and the line under them.
    if ($null -ne $g.Actions) {
        foreach ($a in @($g.Actions.Items)) { if ($null -ne $a -and $null -ne $a.PSObject.Properties['FindingIds']) { $a.HasFix = (@($a.FindingIds | Where-Object { $g.FixMap.ContainsKey([string]$_) }).Count -gt 0) } }
        try { Update-MspkiGuiActionView -Actions $g.Actions -Expanded:([bool]$g.ActionsExpanded) } catch { $null = $_ }
    }
    try { Add-MspkiGuiFixPalette } catch { $null = $_ }
    # The finding on show in the Findings page gets its card now.
    try {
        $c = $ui.FindingHost.Content
        if ($null -ne $c -and $null -ne $c.PSObject.Properties['Kind'] -and [string]$c.Kind -eq 'Finding' -and $g.FixStates.ContainsKey([string]$c.Id) -and $g.RowById.ContainsKey([string]$c.Id)) {
            $c.Fix = Get-MspkiGuiFixCard -Finding $g.RowById[[string]$c.Id].Finding -State $g.FixStates[[string]$c.Id]
            $ui.FindingHost.Content = $null; $ui.FindingHost.Content = $c
        }
    }
    catch { $null = $_ }
    $g.FixApplyMs = [double]$sw.Elapsed.TotalMilliseconds; $g.FixJobMs = [int]$Result.Ms
}

function Open-MspkiGuiFixFinding {
    # Opens the fix-script screen for a finding id of the run on show ("fix:<finding id>:<entry id>" from the palette). $false when the
    # finding is not in this run.
    [CmdletBinding()]
    param([string]$FindingId, [string]$EntryId = '')
    $g = $script:MspkiGui
    if (-not $FindingId -or $null -eq $g.RowById -or -not $g.RowById.ContainsKey($FindingId)) { return $false }
    return (Open-MspkiGuiFixSheet -Finding $g.RowById[$FindingId].Finding -EntryId $EntryId)
}

function Set-MspkiGuiFixFilter {
    # Shows the Findings page with only the findings that are offered a fix script (the "Fix script" chip), or removes that filter.
    [CmdletBinding()]
    param([bool]$On = $true)
    $g = $script:MspkiGui
    $ui = $g.Ui
    if ($On) { Clear-MspkiGuiFilter }
    $ui.ChipFix.IsChecked = $On
    Update-MspkiGuiFilter
    if ($On) { Select-MspkiGuiTab -Index 1; Set-MspkiGuiFocusLater -Element $ui.FindingsGrid }
}

function Initialize-MspkiGuiFixPage {
    <#
    .SYNOPSIS
    Wires the fix-script screen: its buttons (by their Tag "fixcopy:<what>"), Close, the scrim, the confirmation box of a removal
    script, the mouse wheel over the script box (the sheet has one scroll bar), and the "Fix script" chip of the Findings page.
    #>
    [CmdletBinding()]
    param()
    $g = $script:MspkiGui
    $ui = $g.Ui
    $g.FixSheet = $null; $g.FixSheetSource = $null; $g.FixConfirmQuiet = $false; $g.FixReturn = $null; $g.FixMap = @{}; $g.FixOpenMs = 0
    # D28: the results of the window's own live run (Show-MspkiGuiRunResult); nothing else sets it.
    $g.LiveData = $null
    $click = [System.Windows.Controls.Primitives.ButtonBase]::ClickEvent
    $ui.FixCard.AddHandler($click, [System.Windows.RoutedEventHandler]{
            param($s, $e)
            $b = $e.OriginalSource -as [System.Windows.Controls.Primitives.ButtonBase]
            if ($null -eq $b) { return }
            $tag = [string]$b.Tag
            if ($tag.StartsWith('fixcopy:')) { try { Invoke-MspkiGuiFixAction -What $tag.Substring(8) } catch { Set-MspkiGuiFixStatus -Text ('That did not work: {0}' -f $_.Exception.Message) -Tone Warn }; $e.Handled = $true }
        })
    $ui.BtnFixClose.Add_Click({ [void](Close-MspkiGuiFixSheet) })
    $ui.FixScrim.Add_MouseLeftButtonDown({ [void](Close-MspkiGuiFixSheet) })
    # The confirmation box: every change of its text builds the sheet again (locked until the text is the CA's name).
    $ui.TxtFixConfirm.Add_TextChanged({
            if ([bool]$script:MspkiGui.FixConfirmQuiet) { return }
            try { Update-MspkiGuiFixConfirm -Typed ([string]$script:MspkiGui.Ui.TxtFixConfirm.Text) } catch { Set-MspkiGuiFixStatus -Text ('That did not work: {0}' -f $_.Exception.Message) -Tone Warn }
        })
    # FIX-6 D5: Enter in the confirmation box moves the keyboard to "Copy script" once the name is right (19 Tab presses before).
    $ui.TxtFixConfirm.Add_PreviewKeyDown({
            param($s, $e)
            if ($e.Key -ne [System.Windows.Input.Key]::Enter -and $e.Key -ne [System.Windows.Input.Key]::Return) { return }
            $e.Handled = $true
            try {
                $sheet = $script:MspkiGui.FixSheet
                $d = Get-MspkiGuiFixConfirmEnter -Locked $(if ($null -ne $sheet) { [bool]$sheet.Locked } else { $true })
                if ($d.Target -eq 'Copy') { [void]$script:MspkiGui.Ui.BtnFixCopy.Focus() } else { Set-MspkiGuiFixStatus -Text $d.Text -Tone Warn }
            }
            catch { Set-MspkiGuiFixStatus -Text ('That did not work: {0}' -f $_.Exception.Message) -Tone Warn }
        })
    # The script box and the command box take the wheel for themselves; the sheet scrolls instead (one scroll bar).
    $wheel = {
        param($s, $e)
        $sv = $script:MspkiGui.Ui.FixScroll
        $sv.ScrollToVerticalOffset($sv.VerticalOffset - ($e.Delta / 120.0 * 48.0))
        $e.Handled = $true
    }
    $ui.TxtFixScript.Add_PreviewMouseWheel($wheel)
    $ui.TxtFixCommand.Add_PreviewMouseWheel($wheel)
    # The chip answers the change of its state, so UI Automation's Toggle pattern filters as Space and the mouse do.
    $ui.ChipFix.Add_Checked({ try { Update-MspkiGuiFilter } catch { $null = $_ } })
    $ui.ChipFix.Add_Unchecked({ try { Update-MspkiGuiFilter } catch { $null = $_ } })
    # The Overview's line "n findings have a fix script for a cause this run confirmed" opens the Findings page with only them.
    $ui.BtnFixFindings.Add_Click({ try { Set-MspkiGuiFixFilter -On $true } catch { $null = $_ } })
}
