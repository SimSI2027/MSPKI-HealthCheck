# The "Plan a migration" page and the Migration view of the Discovery map, window side (MIG-GUI; design: docs/MIG-GUI.md). The view
# model is GuiMigration.ps1; the engine's work (the servers of the run, a plan, an import, a comparison, the export) runs in the window's
# background worker (Invoke-MspkiGuiMigrationJob). The page plans and never acts: it runs no command, changes nothing and never changes
# the PKI score or the exit code. Its only writes are the reader's own ticks (with the run, like the marks of the guided checks) and the
# export of the plan, into the run's output folder. A results file opened from disk gives a plan for reading: no copy, no export.

$script:MspkiGuiMigSteps = @('Choose', 'Answer', 'Depends', 'Runbook', 'Prove')
$script:MspkiGuiMigTargetOs = @('Not decided yet', 'Windows Server 2025', 'Windows Server 2022', 'Windows Server 2019', 'Windows Server 2016')

function Get-MspkiGuiMigrationState {
    # The page's own state, created on first use.
    $g = $script:MspkiGui
    if ($null -eq $g.Migration) {
        $g.Migration = @{
            Stale = $true; Loaded = $false; Seq = 0; Asked = @{}; ListReady = $false; ListError = ''; Knowledge = $null; Servers = @(); Runs = @(); Pending = $false; StoredPlan = $false
            Selected = ''; Plan = $null; View = $null; Busy = ''; Step = 'Choose'; PhaseId = ''; StepId = ''; Evidence = $null; EvidenceFor = ''
            Compare = $null; ComparePath = ''; ExportFolder = ''; Ticks = @{}; Silent = $false
            MapState = 'Now'; MapNode = ''; MapLit = @(); MapZoom = 0.0; MapAuto = $true; MapFor = $null; MapSeq = @()
        }
    }
    return $g.Migration
}

function Get-MspkiGuiMigrationTick {
    # The reader's ticks, by plan: the marks kept with the run when there are any, else the marks of this window.
    $g = $script:MspkiGui
    if ($null -ne $g.CheckState) { return $g.CheckState.Checked }
    return (Get-MspkiGuiMigrationState).Ticks
}

function Find-MspkiGuiMigrationRadio {
    # The radio button of a card list (the servers, the phases) whose Tag is -Tag, or $null before the list has been laid out.
    param($List, [string]$Tag)
    if ($null -eq $List) { return $null }
    for ($i = 0; $i -lt $List.Items.Count; $i++) {
        $c = $List.ItemContainerGenerator.ContainerFromIndex($i)
        if ($null -eq $c -or [System.Windows.Media.VisualTreeHelper]::GetChildrenCount($c) -eq 0) { continue }
        $rb = [System.Windows.Media.VisualTreeHelper]::GetChild($c, 0)
        if ($rb -is [System.Windows.Controls.RadioButton] -and [string]$rb.Tag -eq $Tag) { return $rb }
    }
    return $null
}

function Set-MspkiGuiMigrationInline {
    <#
    .SYNOPSIS
    Puts a text of a runbook step into a text block; a value the reader must fill in (<NEW SERVER>, <UNRESOLVED: ...>) stands out:
    bold, on a tinted ground and underlined (three marks, so it shows in every theme).
    #>
    param($Block, [AllowEmptyString()][AllowNull()][string]$Text)
    if ($null -eq $Block) { return }
    $Block.Inlines.Clear()
    foreach ($part in @(Split-MspkiGuiMigrationText -Text $Text)) {
        $run = New-Object System.Windows.Documents.Run([string]$part.Text)
        if ($part.Fill) {
            $run.FontWeight = [System.Windows.FontWeights]::Bold
            $run.TextDecorations = [System.Windows.TextDecorations]::Underline
            $run.SetResourceReference([System.Windows.Documents.TextElement]::BackgroundProperty, 'B.WarnBack')
        }
        [void]$Block.Inlines.Add($run)
    }
}

function Show-MspkiGuiMigrationEmpty {
    # The page's body, or what it says when there is nothing to plan from.
    $g = $script:MspkiGui
    $ui = $g.Ui
    $m = Get-MspkiGuiMigrationState
    $empty = Get-MspkiGuiMigrationEmptyState -HasData ($null -ne $g.Data) -Running ($null -ne $g.Run) -ListReady ([bool]$m.ListReady) -Servers (@($m.Servers).Count) -Error ([string]$m.ListError)
    if ($null -eq $empty) { $ui.MgEmpty.Visibility = 'Collapsed'; $ui.MgBody.Visibility = 'Visible'; return }
    $ui.TxtMgEmptyTitle.Text = [string]$empty.Title; $ui.TxtMgEmptyText.Text = [string]$empty.Text
    $ui.BtnMgEmptyRun.Visibility = $(if ([string]$empty.Action -eq 'Run') { 'Visible' } else { 'Collapsed' })
    $ui.MgEmpty.Visibility = 'Visible'; $ui.MgBody.Visibility = 'Collapsed'
}

function Reset-MspkiGuiMigrationPage {
    <#
    .SYNOPSIS
    Empties the page and the Migration view (a new run starts, or other results are about to be shown).
    #>
    [CmdletBinding()]
    param()
    $g = $script:MspkiGui
    $ui = $g.Ui
    if ($null -eq $ui.TabMigration) { return }
    $m = Get-MspkiGuiMigrationState
    $m.Stale = $false; $m.ListReady = $false; $m.ListError = ''; $m.Servers = @(); $m.Runs = @(); $m.Selected = ''; $m.Plan = $null; $m.View = $null; $m.Busy = ''; $m.Pending = $false; $m.StoredPlan = $false
    $m.Step = 'Choose'; $m.PhaseId = ''; $m.StepId = ''; $m.Evidence = $null; $m.EvidenceFor = ''; $m.Compare = $null; $m.ComparePath = ''; $m.ExportFolder = ''; $m.Ticks = @{}
    $m.MapState = 'Now'; $m.MapNode = ''; $m.MapLit = @(); $m.MapAuto = $true; $m.MapFor = $null; $m.MapSeq = @(); $m.Asked = @{}
    $m.Silent = $true
    try {
        $ui.MgServers.ItemsSource = $null
        foreach ($host1 in @($ui.MgAnswer, $ui.MgDepends, $ui.MgStepPane, $ui.MgRail, $ui.MgImportResult, $ui.MgCompareHead)) { $host1.DataContext = $null }
        $ui.MgPhases.ItemsSource = $null; $ui.MgSteps.ItemsSource = $null; $ui.MgCompareRows.ItemsSource = $null; $ui.CmbMgBefore.ItemsSource = $null
        $ui.MgRootCard.Visibility = 'Collapsed'; $ui.MgImportResult.Visibility = 'Collapsed'; $ui.BtnMgImportClear.Visibility = 'Collapsed'
        $ui.MgCompareCard.Visibility = 'Collapsed'; $ui.TxtMgExported.Visibility = 'Collapsed'; $ui.BtnMgCopyFolder.Visibility = 'Collapsed'
        $ui.MgReadOnly.Visibility = 'Collapsed'
        $ui.BtnMgPlan.IsEnabled = $false; $ui.TxtMgPlanHint.Text = 'Choose a server first.'
        $ui.BtnMgExport.IsEnabled = $false; $ui.BtnMgExport2.IsEnabled = $false; $ui.BtnMgCompare.IsEnabled = $false
        $ui.TxtMgBeforeHint.Text = ''
    }
    finally { $m.Silent = $false }
    Set-MspkiGuiMigrationStep -Step Choose
    Show-MspkiGuiMigrationEmpty
    try { Update-MspkiGuiMigrationMap } catch { $null = $_ }
}

function Set-MspkiGuiMigrationStale {
    <#
    .SYNOPSIS
    Other results are about to be shown: the page is emptied and marked. The servers of these results are asked for in the background
    by the last step of the show (Invoke-MspkiGuiResultStage, with the rows of the Timeline and of "CAs and templates"), so that the
    page opens with them; not here, because the show starts a new generation of background work after this and drops what was asked
    before. If the page is opened before that step, it asks for itself.
    #>
    [CmdletBinding()]
    param([switch]$Loaded)
    $g = $script:MspkiGui
    $ui = $g.Ui
    if ($null -eq $ui.TabMigration) { return }
    Reset-MspkiGuiMigrationPage
    $m = Get-MspkiGuiMigrationState
    $m.Stale = $true; $m.Loaded = [bool]$Loaded
}

function Request-MspkiGuiMigrationJob {
    # One request to the background worker; the answer to an older request of the same kind is dropped.
    param([Parameter(Mandatory = $true)][string]$Kind, [hashtable]$Options = @{})
    $g = $script:MspkiGui
    $m = Get-MspkiGuiMigrationState
    $m.Seq = [int]$m.Seq + 1
    $m.Asked[$Kind] = [int]$m.Seq
    $Options.Seq = [int]$m.Seq
    if (-not $Options.ContainsKey('Data')) { $Options.Data = $g.Data }
    $Options.Done = Get-MspkiGuiMigrationTick
    $Options.ReadOnly = [bool]$m.Loaded
    Request-MspkiGuiMapJob -Kind $Kind -Options $Options
}

function Update-MspkiGuiMigrationPage {
    <#
    .SYNOPSIS
    Shows the page for the results on show: the servers of the run are read in the background (and a plan the run itself made is shown
    at once). Asked when results are shown and, if that could not be done then (a run was in progress), when the page is opened. Does
    nothing when the page already shows these results.
    #>
    [CmdletBinding()]
    param([switch]$Force)
    $g = $script:MspkiGui
    $ui = $g.Ui
    if ($null -eq $ui.TabMigration) { return }
    $m = Get-MspkiGuiMigrationState
    if ($m.Pending) { Show-MspkiGuiMigrationList }
    if (-not $m.Stale -and -not $Force) { return }
    Show-MspkiGuiMigrationEmpty
    if ($null -eq $g.Data) { $m.Stale = $false; return }
    # A run in progress: the page stays stale and asks again when it is opened or when the run's results are shown.
    if ($null -ne $g.Run) { return }
    $m.Stale = $false
    $cur = ''; if ($null -ne $g.Data.PSObject.Properties['ResultsPath'] -and $g.Data.ResultsPath) { $cur = [string]$g.Data.ResultsPath }
    Request-MspkiGuiMigrationJob -Kind MigList -Options @{ Root = [string]$g.OutputRoot; Current = $cur }
}

function Show-MspkiGuiMigrationList {
    <#
    .SYNOPSIS
    Puts the servers of the run on the page, and the plan the run itself made when there is one. The background answer is kept until the
    page (or the Migration view of the map) is on show: this is called when the answer arrives there, else when the page is opened.
    #>
    [CmdletBinding()]
    param()
    $m = Get-MspkiGuiMigrationState
    if (-not $m.Pending) { return }
    $m.Pending = $false
    if (-not $m.ListError) {
        Show-MspkiGuiMigrationChoice
        if ($m.StoredPlan -and $null -ne $m.View) { $m.StoredPlan = $false; Show-MspkiGuiMigrationPlan; Set-MspkiGuiMigrationStep -Step Answer }
    }
    Show-MspkiGuiMigrationEmpty
}

function Complete-MspkiGuiMigrationJob {
    <#
    .SYNOPSIS
    An answer of the background worker arrives: the servers of the run, a plan, an import, a comparison or the export.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Result)
    $g = $script:MspkiGui
    $ui = $g.Ui
    $m = Get-MspkiGuiMigrationState
    $kind = [string]$Result.Kind
    # The answer to an older request of the same kind is dropped (an answer that names no request is the worker's own failure notice).
    if ($null -ne $Result.PSObject.Properties['Seq'] -and $null -ne $Result.Seq -and -not ($m.Asked.ContainsKey($kind) -and [int]$m.Asked[$kind] -eq [int]$Result.Seq)) { return }
    $err = $(if ($null -ne $Result.PSObject.Properties['Error']) { [string]$Result.Error } else { '' })
    switch ($kind) {
        'MigList' {
            $m.ListReady = $true; $m.ListError = $err
            if (-not $err) {
                $m.Knowledge = $Result.Knowledge; $m.Servers = @($Result.Servers); $m.Runs = @($Result.Runs)
                if ($null -ne $Result.PSObject.Properties['Stored'] -and $null -ne $Result.Stored -and $null -ne $Result.View -and [string]$Result.View.State -eq 'Ready') {
                    $m.Plan = $Result.Stored; $m.View = $Result.View; $m.Selected = [string]$Result.View.SubjectId; $m.StoredPlan = $true
                }
            }
            # The answer is kept; the cards are built when the page (or the Migration view of the map) is on show. An answer that arrives
            # while another page is read costs the window's thread nothing (it arrives during the first show of every result).
            $m.Pending = $true
            if ([object]::ReferenceEquals($ui.Tabs.SelectedItem, $ui.TabMigration) -or ($null -ne $ui.MapMigPanel -and $ui.MapMigPanel.IsVisible)) { Show-MspkiGuiMigrationList }
        }
        { $_ -in @('MigPlan', 'MigView') } {
            $m.Busy = ''
            if ($err -or $null -eq $Result.View -or [string]$Result.View.State -ne 'Ready') {
                $why = $(if ($err) { $err } elseif ($null -ne $Result.View -and [string]$Result.View.Error) { [string]$Result.View.Error } else { 'The engine returned no plan.' })
                $ui.TxtMgPlanHint.Text = ('The plan could not be made: {0}' -f $why)
                Update-MspkiGuiMigrationPlanButton
                [void](Show-MspkiGuiToast -Title 'The plan could not be made' -Text $why -Tone Warn)
                return
            }
            $fresh = ($kind -eq 'MigPlan')
            $m.Plan = $Result.Plan; $m.View = $Result.View
            if ($fresh) { $m.PhaseId = ''; $m.StepId = ''; $m.Compare = $null; $m.ComparePath = ''; $m.ExportFolder = ''; $m.MapState = 'Now'; $m.MapNode = ''; $m.MapLit = @(); $m.MapAuto = $true }
            Show-MspkiGuiMigrationPlan
            Update-MspkiGuiMigrationPlanButton
            if ($fresh) { Set-MspkiGuiMigrationStep -Step Answer -Focus }
        }
        'MigImport' {
            $m.Busy = ''
            if ($err) { $m.Evidence = [pscustomobject]@{ State = 'Unreadable'; Reason = ('The file could not be read: {0}' -f $err); Label = ''; Stale = $true; File = '' } }
            else { $m.Evidence = $Result.Evidence }
            $m.EvidenceFor = [string]$m.Selected
            Show-MspkiGuiMigrationImport
            Update-MspkiGuiMigrationPlanButton
        }
        'MigCompare' {
            $m.Busy = ''
            $m.Compare = $(if ($err) { [pscustomobject]@{ Comparison = $null; Note = [pscustomobject]@{ State = 'Unreadable'; File = ''; Reason = ('The two runs could not be compared: {0}' -f $err) } } } else { $Result.Compare })
            Show-MspkiGuiMigrationCompare
        }
        'MigExport' {
            $m.Busy = ''
            Update-MspkiGuiMigrationExportButton
            if ($err -or @($Result.Files).Count -eq 0) {
                $why = $(if ($err) { $err } else { 'Nothing was written.' })
                if (-not (Show-MspkiGuiToast -Title 'Export failed' -Text ('The plan could not be written: {0}' -f $why) -Tone Bad)) { Show-MspkiGuiMessage -Text ('The plan could not be written: {0}' -f $why) -Title 'Export failed' }
                return
            }
            $m.ExportFolder = [string]$Result.Folder
            $g.LastExport = [string]$Result.Folder
            $names = (@($Result.Files | ForEach-Object { Split-Path -Leaf ([string]$_) }) -join ', ')
            $ui.TxtMgExported.Text = ('Written: {0}, in {1}' -f $names, [string]$Result.Folder)
            $ui.TxtMgExported.Visibility = 'Visible'; $ui.BtnMgCopyFolder.Visibility = 'Visible'
            Set-MspkiGuiState -Text ('Plan exported to {0}' -f (Split-Path -Leaf ([string]$Result.Folder))) -State Done
            if (-not (Show-MspkiGuiToast -Title 'Plan exported' -Text ('{0} written to {1}. The files are for reading: no script was made.' -f (Format-MspkiGuiCount -Count @($Result.Files).Count -Singular 'file'), [string]$Result.Folder) -Tone Good)) { Show-MspkiGuiMessage -Text ('The plan was written to:{0}{1}' -f [Environment]::NewLine, [string]$Result.Folder) -Title 'Plan exported' }
        }
    }
}

# ===== Step 1: choose a server =====

function Show-MspkiGuiMigrationChoice {
    # The servers of the run as cards, the learning cards, the Windows versions to choose from and the earlier runs.
    $g = $script:MspkiGui
    $ui = $g.Ui
    $m = Get-MspkiGuiMigrationState
    $m.Silent = $true
    try {
        $ui.MgServers.ItemsSource = @($m.Servers)
        Set-MspkiGuiMigrationCardWidth
        $n = @($m.Servers).Count
        $ui.TxtMgChooseLead.Text = ('This run found {0} to plan for. Choose one: the plan covers every CA and role on it. A reason to move a server is shown only where the run itself read one.' -f (Format-MspkiGuiCount -Count $n -Singular 'PKI server'))
        $cards = Get-MspkiGuiMigrationProp $m.Knowledge 'Cards'
        $ui.MgLearn1.ItemsSource = @(Get-MspkiGuiMigrationCard -Cards $cards)
        $ui.MgLearn4.ItemsSource = @(Get-MspkiGuiMigrationCard -Cards $cards -Id @('one-key', 'aliases'))
        $ui.MgLearn5.ItemsSource = @(Get-MspkiGuiMigrationCard -Cards $cards -Id @('addresses-live', 'ca-name'))
        $ui.TxtMgImportLimit.Text = [string](Get-MspkiGuiMigrationProp $m.Knowledge 'Limit')
        if ($ui.CmbMgTargetOs.Items.Count -eq 0) { $ui.CmbMgTargetOs.ItemsSource = [string[]]$script:MspkiGuiMigTargetOs; $ui.CmbMgTargetOs.SelectedIndex = 0 }
        $runs = @($m.Runs)
        $ui.CmbMgBefore.ItemsSource = [string[]]@($runs | ForEach-Object { [string]$_.Text })
        if ($runs.Count -gt 0) { $ui.CmbMgBefore.SelectedIndex = 0 }
        $ui.TxtMgBeforeHint.Text = $(if ($runs.Count -eq 0) { 'No earlier run is kept in the output folder. Choose a results file of a run made before the move.' } else { '{0} in the output folder, the newest first.' -f (Format-MspkiGuiCount -Count $runs.Count -Singular 'earlier run') })
        Set-MspkiGuiMigrationReadOnlyBar
    }
    finally { $m.Silent = $false }
    Set-MspkiGuiMigrationColumn
    Update-MspkiGuiMigrationRail
    Update-MspkiGuiMigrationPlanButton
}

function Get-MspkiGuiMigrationSelected {
    # The server card that is chosen, or $null.
    $m = Get-MspkiGuiMigrationState
    if (-not $m.Selected) { return $null }
    return @($m.Servers | Where-Object { $_.Id -eq $m.Selected })[0]
}

function Set-MspkiGuiMigrationCardWidth {
    # The cards of the servers stand two in a row where the page is wide enough for two readable columns (one under the other where it is
    # not): each gets half of the list's width, or all of it. The list's panel wraps, so a row is as tall as its taller card and no taller.
    $ui = $script:MspkiGui.Ui
    $w = [double]$ui.MgServers.ActualWidth
    if ($w -le 0) { return }
    $p = $ui.MgServers
    for ($i = 0; $i -lt 4 -and $null -ne $p -and $p -isnot [System.Windows.Controls.WrapPanel]; $i++) {
        if ([System.Windows.Media.VisualTreeHelper]::GetChildrenCount($p) -eq 0) { $p = $null } else { $p = [System.Windows.Media.VisualTreeHelper]::GetChild($p, 0) }
    }
    if ($p -isnot [System.Windows.Controls.WrapPanel]) { return }
    $one = [math]::Floor($(if ([double]$ui.MgBody.ActualWidth -ge 900) { $w / 2 } else { $w }))
    if ([double]::IsNaN($p.ItemWidth) -or [math]::Abs($p.ItemWidth - $one) -ge 1) { $p.ItemWidth = $one }
}

function Select-MspkiGuiMigrationServer {
    <#
    .SYNOPSIS
    Chooses a server of the run by its id (as a click on its card does): the "Make the plan" button and the offline-root card follow.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$Id)
    $ui = $script:MspkiGui.Ui
    $m = Get-MspkiGuiMigrationState
    if (@($m.Servers | Where-Object { $_.Id -eq $Id }).Count -eq 0) { return $false }
    $m.Selected = $Id
    $ui.MgServers.UpdateLayout()
    $rb = Find-MspkiGuiMigrationRadio -List $ui.MgServers -Tag $Id
    if ($null -ne $rb -and -not $rb.IsChecked) { $m.Silent = $true; try { $rb.IsChecked = $true } finally { $m.Silent = $false } }
    $s = Get-MspkiGuiMigrationSelected
    $ui.MgRootCard.Visibility = $(if ($null -ne $s -and $s.IsOfflineRoot) { 'Visible' } else { 'Collapsed' })
    if ($m.EvidenceFor -and $m.EvidenceFor -ne $Id) { $m.Evidence = $null; $m.EvidenceFor = ''; Show-MspkiGuiMigrationImport }
    Update-MspkiGuiMigrationPlanButton
    Update-MspkiGuiMigrationRail
    return $true
}

function Update-MspkiGuiMigrationPlanButton {
    # "Make the plan": on when a server is chosen and nothing is being built; the line beside it says what will happen.
    $ui = $script:MspkiGui.Ui
    $m = Get-MspkiGuiMigrationState
    $s = Get-MspkiGuiMigrationSelected
    $ui.BtnMgPlan.IsEnabled = ($null -ne $s -and -not $m.Busy)
    if ($m.Busy -eq 'Plan') { $ui.TxtMgPlanHint.Text = 'Building the plan from what this run read...'; return }
    if ($m.Busy -eq 'Import') { $ui.TxtMgPlanHint.Text = 'Reading the file...'; return }
    if ($null -eq $s) { $ui.TxtMgPlanHint.Text = 'Choose a server first.'; return }
    $has = ($null -ne $m.View -and [string]$m.View.SubjectId -eq [string]$s.Id)
    $text = $(if ($has) { 'The plan on show is for {0}. Make it again after you change the new server''s details.' -f $s.Name } else { 'A plan for {0}: it takes a moment, contacts nothing and changes nothing.' -f $s.Name })
    # The card for the root's own file stands under the list, which may be out of view: the line beside the button says that it is there.
    if ($s.IsOfflineRoot -and -not ($null -ne $m.Evidence -and [string]$m.EvidenceFor -eq [string]$s.Id)) { $text += ' This is an offline root: further down this step you can first add a results file made on the root itself.' }
    $ui.TxtMgPlanHint.Text = $text
}

function Request-MspkiGuiMigrationPlan {
    <#
    .SYNOPSIS
    Asks the engine for the plan of the chosen server (in the background), with the new server's details when they were given and the
    offline root's own file when one was accepted for this root.
    #>
    [CmdletBinding()]
    param()
    $ui = $script:MspkiGui.Ui
    $m = Get-MspkiGuiMigrationState
    $s = Get-MspkiGuiMigrationSelected
    if ($null -eq $s -or $m.Busy) { return $false }
    $os = ''
    if ($ui.CmbMgTargetOs.SelectedIndex -gt 0) { $os = [string]$ui.CmbMgTargetOs.SelectedItem }
    $ev = $null
    if ($s.IsOfflineRoot -and $null -ne $m.Evidence -and $m.EvidenceFor -eq $s.Id) { $ev = $m.Evidence }
    $m.Busy = 'Plan'
    Update-MspkiGuiMigrationPlanButton
    # The engine finds the server by its name: the host name of a server, the CA name of an offline root.
    $name = ([string]$s.Id -replace '^(server|offlineroot):', '')
    Request-MspkiGuiMigrationJob -Kind MigPlan -Options @{ Server = $name; TargetHost = ([string]$ui.TxtMgTargetHost.Text).Trim(); TargetOS = $os; Evidence = $ev }
    return $true
}

function Request-MspkiGuiMigrationImport {
    <#
    .SYNOPSIS
    Reads a results file made on the offline root (in the background, read-only): the engine accepts or refuses it and says why.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$Path)
    $m = Get-MspkiGuiMigrationState
    if ($m.Busy) { return $false }
    $m.Busy = 'Import'
    Update-MspkiGuiMigrationPlanButton
    Request-MspkiGuiMigrationJob -Kind MigImport -Options @{ Path = $Path }
    return $true
}

function Show-MspkiGuiMigrationImport {
    # The result of the import: accepted (with its label and the sentence about forged files) or refused (the reason and the next step).
    $ui = $script:MspkiGui.Ui
    $m = Get-MspkiGuiMigrationState
    if ($null -eq $m.Evidence) { $ui.MgImportResult.DataContext = $null; $ui.MgImportResult.Visibility = 'Collapsed'; $ui.BtnMgImportClear.Visibility = 'Collapsed'; return }
    $v = Get-MspkiGuiMigrationEvidenceView -Evidence $m.Evidence
    $ui.MgImportResult.DataContext = $v
    $ui.TxtMgImportLabel.Visibility = $(if ($v.HasLabel) { 'Visible' } else { 'Collapsed' })
    $ui.TxtMgImportReason.Visibility = $(if ($v.HasReason) { 'Visible' } else { 'Collapsed' })
    $ui.TxtMgImportNext.Visibility = $(if ([string]$v.Next) { 'Visible' } else { 'Collapsed' })
    $ui.MgImportResult.Visibility = 'Visible'; $ui.BtnMgImportClear.Visibility = 'Visible'
}

# ===== The five steps =====

function Update-MspkiGuiMigrationRail {
    # The one line of state under each of the five steps.
    $ui = $script:MspkiGui.Ui
    $m = Get-MspkiGuiMigrationState
    $s = Get-MspkiGuiMigrationSelected
    $v = $m.View
    $has = ($null -ne $v)
    $prove = 'Compare two runs'
    if ($null -ne $m.Compare) { $cv = Get-MspkiGuiMigrationCompareView -Result $m.Compare -Words (Get-MspkiGuiMigrationProp $m.Knowledge 'Words'); if ($cv.State -eq 'Compared') { $prove = [string]$cv.Title } }
    $ui.MgRail.DataContext = [pscustomobject]@{
        Choose = $(if ($has) { [string]$v.Rail.Choose } elseif ($null -ne $s) { [string]$s.Name } else { Format-MspkiGuiCount -Count @($m.Servers).Count -Singular 'server' })
        Answer = $(if ($has) { [string]$v.Rail.Answer } else { 'After you make the plan' })
        Depends = $(if ($has) { [string]$v.Rail.Depends } else { 'After you make the plan' })
        Runbook = $(if ($has) { [string]$v.Rail.Runbook } else { 'After you make the plan' })
        Prove = $(if ($has) { $prove } else { 'After the move' })
    }
}

function Set-MspkiGuiMigrationStep {
    <#
    .SYNOPSIS
    Shows one of the five steps of the journey: Choose, Answer, Depends, Runbook or Prove. Steps 2 to 5 need a plan; without one they say
    so and lead back to step 1. -Focus puts the keyboard on the step's first control.
    #>
    [CmdletBinding()]
    param([ValidateSet('Choose', 'Answer', 'Depends', 'Runbook', 'Prove')][string]$Step = 'Choose', [switch]$Focus)
    $ui = $script:MspkiGui.Ui
    $m = Get-MspkiGuiMigrationState
    $m.Step = $Step
    $radio = @{ Choose = $ui.RbMgChoose; Answer = $ui.RbMgAnswer; Depends = $ui.RbMgDepends; Runbook = $ui.RbMgRunbook; Prove = $ui.RbMgProve }
    $panel = @{ Choose = $ui.MgChoose; Answer = $ui.MgAnswer; Depends = $ui.MgDepends; Runbook = $ui.MgRunbook; Prove = $ui.MgProve }
    $m.Silent = $true
    try { if (-not $radio[$Step].IsChecked) { $radio[$Step].IsChecked = $true } } finally { $m.Silent = $false }
    $noPlan = ($Step -ne 'Choose' -and $null -eq $m.View)
    foreach ($k in $script:MspkiGuiMigSteps) { $panel[$k].Visibility = $(if ($k -eq $Step -and -not $noPlan) { 'Visible' } else { 'Collapsed' }) }
    $ui.MgNoPlan.Visibility = $(if ($noPlan) { 'Visible' } else { 'Collapsed' })
    if ($noPlan) {
        $ui.TxtMgNoPlanTitle.Text = $(if ($m.Busy -eq 'Plan') { 'Building the plan' } else { 'No plan yet' })
        $ui.TxtMgNoPlanText.Text = $(if ($m.Busy -eq 'Plan') { 'One moment: the plan is being built from what this run read.' } else { 'This step shows a part of the plan. Choose a server in step 1 and make the plan: it takes a moment and changes nothing.' })
        if ($Focus) { Set-MspkiGuiFocusLater -Element $ui.BtnMgNoPlanChoose }
        return
    }
    if ($Step -eq 'Runbook') { Sync-MspkiGuiMigrationPhase }
    if ($Step -eq 'Choose' -and $m.Selected) { $ui.MgServers.UpdateLayout(); $rb = Find-MspkiGuiMigrationRadio -List $ui.MgServers -Tag ([string]$m.Selected); if ($null -ne $rb -and -not $rb.IsChecked) { $m.Silent = $true; try { $rb.IsChecked = $true } finally { $m.Silent = $false } } }
    Set-MspkiGuiMigrationColumn
    # The keyboard goes to the step's own place on the rail: a screen reader says which step is on show, and Tab leads into it.
    if ($Focus) {
        if ($Step -eq 'Answer') { $ui.MgAnswer.ScrollToTop() }
        Set-MspkiGuiFocusLater -Element $radio[$Step]
    }
}

function Set-MspkiGuiMigrationColumn {
    <#
    .SYNOPSIS
    The cards of a step stand side by side where the page is wide enough for two readable columns, and under each other where it is not
    (the minimum window, 150 % scaling).
    #>
    [CmdletBinding()]
    param()
    $ui = $script:MspkiGui.Ui
    $w = [double]$ui.MgBody.ActualWidth
    if ($w -le 0) { return }
    $cols = $(if ($w -ge 900) { 2 } else { 1 })
    if ($ui.MgAnswerCols.Columns -ne $cols) { $ui.MgAnswerCols.Columns = $cols }
    Set-MspkiGuiMigrationCardWidth
    # Seven phases side by side: a narrow window sets their titles one size smaller, so no title breaks inside a word.
    $size = $(if ($w -lt 1000) { 12.0 } else { 14.0 })
    if ([System.Windows.Documents.TextElement]::GetFontSize($ui.MgPhases) -ne $size) { [System.Windows.Documents.TextElement]::SetFontSize($ui.MgPhases, $size) }
    Set-MspkiGuiMigrationRunNote
}

# ===== Steps 2 and 3: the answer and what depends on it =====

function Show-MspkiGuiMigrationPlan {
    <#
    .SYNOPSIS
    Puts the plan on the page: the answer, the list of what depends on the server, the runbook and the Migration view of the map.
    #>
    [CmdletBinding()]
    param()
    $g = $script:MspkiGui
    $ui = $g.Ui
    $m = Get-MspkiGuiMigrationState
    $v = $m.View
    if ($null -eq $v) { return }
    $m.Silent = $true
    try {
        $ui.MgAnswer.DataContext = $v; $ui.MgDepends.DataContext = $v
        $ui.TxtMgRoute.Text = ('{0}. {1}' -f [string]$v.Route, [string]$v.TargetNote)
        $ui.TxtMgFromRun.Text = [string]$v.FromRun
        $ui.MgCaChoice.Visibility = $(if ($v.HasCaChoice) { 'Visible' } else { 'Collapsed' })
        $ui.CmbMgCa.ItemsSource = [string[]]@($v.CaChoices | ForEach-Object { [string]$_.Text }); $ui.CmbMgCa.SelectedIndex = [int]$v.PlanIndex
        $ui.MgDrivers.Visibility = $(if ($v.Complexity.HasDrivers) { 'Visible' } else { 'Collapsed' })
        $ui.TxtMgNoDrivers.Visibility = $(if ($v.Complexity.HasDrivers) { 'Collapsed' } else { 'Visible' })
        $ui.MgDriversUnknown.Visibility = $(if ($v.Complexity.HasNotKnown) { 'Visible' } else { 'Collapsed' })
        $ui.MgNotReadSome.Visibility = $(if ($v.NotRead.Has) { 'Visible' } else { 'Collapsed' })
        $ui.MgNotReadNone.Visibility = $(if ($v.NotRead.Has) { 'Collapsed' } else { 'Visible' })
        $loud = @($v.Groups | Where-Object { -not $_.Quiet }); $quiet = @($v.Groups | Where-Object { $_.Quiet })
        $ui.MgGroups.ItemsSource = $loud
        $ui.TxtMgNoGroups.Visibility = $(if ($loud.Count -eq 0) { 'Visible' } else { 'Collapsed' })
        if ($quiet.Count -gt 0) {
            # What needs nothing done (for information, or it does not apply to this server) is listed too, folded: nothing is left out.
            $quietRules = @($quiet | ForEach-Object { $_.Rules })
            $ui.TxtMgInfoHead.Text = ('For information: {0} looked at, nothing to do' -f (Format-MspkiGuiCount -Count $quietRules.Count -Singular 'thing'))
            $ui.MgInfoRules.ItemsSource = $quietRules; $ui.ExpMgInfo.IsExpanded = $false; $ui.ExpMgInfo.Visibility = 'Visible'
        }
        else { $ui.MgInfoRules.ItemsSource = $null; $ui.ExpMgInfo.Visibility = 'Collapsed' }
        $ui.MgEvidenceCard.Visibility = $(if ($v.Evidence.Shown) { 'Visible' } else { 'Collapsed' })
        $ui.MgCoex.Visibility = $(if ($v.HasCoexistence) { 'Visible' } else { 'Collapsed' })
        $ui.TxtMgNoCoex.Visibility = $(if ($v.HasCoexistence) { 'Collapsed' } else { 'Visible' })
        $ui.MgAnswer.ScrollToTop()
        # The runbook: the phases as stages; the first phase that has a step is on show.
        $ui.MgPhases.ItemsSource = @($v.Runbook.Phases)
        if (-not $m.PhaseId -or @($v.Runbook.Phases | Where-Object { $_.Id -eq $m.PhaseId }).Count -eq 0) {
            $first = @($v.Runbook.Phases | Where-Object { -not $_.Empty })[0]
            $m.PhaseId = $(if ($null -ne $first) { [string]$first.Id } elseif (@($v.Runbook.Phases).Count -gt 0) { [string]$v.Runbook.Phases[0].Id } else { '' })
            $m.StepId = ''
        }
        Set-MspkiGuiMigrationReadOnlyBar
        $ui.MgCompareCard.Visibility = 'Collapsed'; $ui.TxtMgExported.Visibility = 'Collapsed'; $ui.BtnMgCopyFolder.Visibility = 'Collapsed'
    }
    finally { $m.Silent = $false }
    Show-MspkiGuiMigrationPhase
    Update-MspkiGuiMigrationRail
    Update-MspkiGuiMigrationExportButton
    Update-MspkiGuiMigrationCompareButton
    if ($null -ne $m.Compare) { Show-MspkiGuiMigrationCompare }
    try { Update-MspkiGuiMigrationMap } catch { $null = $_ }
}

function Update-MspkiGuiMigrationExportButton {
    # Export is for a plan of a live run that is not being written right now.
    $ui = $script:MspkiGui.Ui
    $m = Get-MspkiGuiMigrationState
    $on = ($null -ne $m.View -and -not $m.Loaded -and $m.Busy -ne 'Export')
    $ui.BtnMgExport.IsEnabled = $on; $ui.BtnMgExport2.IsEnabled = $on
}

# ===== Step 4: the runbook =====

function Set-MspkiGuiMigrationRunNote {
    # The line over the steps: who runs them (the reader; this page runs nothing). Where the window is low it is one short sentence, so the
    # step itself keeps its room; the long form is then the tooltip.
    $ui = $script:MspkiGui.Ui
    $m = Get-MspkiGuiMigrationState
    $fill = $(if ($null -ne $m.View -and $m.View.Runbook.HasFillNote) { ' ' + [string]$m.View.Runbook.FillNote } else { '' })
    $long = ('Read every command before you run it yourself, where and as whom the step says. This page copies one step at a time and runs nothing; a tick is your own mark and proves nothing.{0}' -f $fill)
    # Measured without the room that the low layout itself gives back (the gap under the heading): else the two would take turns for ever.
    $tall = [double]$ui.MgBody.ActualHeight + [double]$ui.MgHead.Margin.Bottom - 12
    $low = ([double]$ui.MgBody.ActualHeight -gt 0 -and $tall -lt 470)
    $ui.TxtMgRunNote.Text = $(if ($low) { 'This page runs nothing: you run each step yourself.' } else { $long })
    $ui.TxtMgRunNote.ToolTip = $(if ($low) { $long } else { $null })
    $ui.TxtMgPhaseWhat.Visibility = $(if ($low) { 'Collapsed' } else { 'Visible' })
    Set-MspkiGuiMigrationLow -Low $low
}

function Set-MspkiGuiMigrationReadOnlyBar {
    # The bar that says why nothing can be copied from a file. In a low window it gives its room to the table of step 3, where there is
    # nothing to copy: the bar over the page says there that these results are a read-only report.
    param([AllowNull()]$Low = $null)
    $ui = $script:MspkiGui.Ui; $m = Get-MspkiGuiMigrationState
    if ($null -eq $Low) { $Low = ($ui.MgBody.Tag -is [bool] -and [bool]$ui.MgBody.Tag) }
    $want = $(if ($m.Loaded -and -not ($Low -and $ui.RbMgDepends.IsChecked)) { 'Visible' } else { 'Collapsed' })
    if ([string]$ui.MgReadOnly.Visibility -ne $want) { $ui.MgReadOnly.Visibility = $want }
}

function Set-MspkiGuiMigrationLow {
    <#
    .SYNOPSIS
    C5-25: in a low window what stands above and below the work gives way, so that "What depends on it" shows rows and the runbook shows the
    step: one line of heading, a smaller card below, and smaller gaps. The bar about a results file says in one line what the bar of the
    window above it does not say (nothing can be copied or exported); that bar has the button.
    #>
    [CmdletBinding()]
    param([bool]$Low)
    $g = $script:MspkiGui; $ui = $g.Ui
    Set-MspkiGuiMigrationReadOnlyBar -Low $Low
    if ($ui.MgBody.Tag -is [bool] -and [bool]$ui.MgBody.Tag -eq $Low) { return }
    $ui.MgBody.Tag = $Low
    $t = { param($l, $tp, $r, $b) New-Object System.Windows.Thickness($l, $tp, $r, $b) }
    $gap = $(if ($Low) { 6 } else { 12 })
    $ui.MgHead.Margin = & $t 0 0 0 $(if ($Low) { 4 } else { 12 }); $ui.MgRail.Margin = & $t 0 0 0 $gap; $ui.MgReadOnly.Margin = & $t 0 0 0 $gap
    $ui.MgReadOnly.Padding = $(if ($Low) { & $t 14 3 14 3 } else { & $t 14 8 14 8 })
    $ui.BtnMgReadOnlyRun.Visibility = $(if ($Low) { 'Collapsed' } else { 'Visible' })
    $long = 'These results were opened from a file, so the plan is for reading: nothing can be copied or exported from it. Run the health check now to work with a plan of your own run.'
    $ui.TxtMgReadOnly.Text = $(if ($Low) { 'Opened from a file: the plan is for reading, and nothing can be copied or exported from it.' } else { $long })
    $ui.TxtMgReadOnly.ToolTip = $(if ($Low) { $long } else { $null })
    $ui.MgDependHead.Margin = & $t 0 0 0 $gap; $ui.MgDependHead.Padding = $(if ($Low) { & $t 16 6 16 6 } else { & $t 20 16 20 16 })
    $ui.MgDependMore.Visibility = $(if ($Low) { 'Collapsed' } else { 'Visible' })
    $ui.MgCoexCard.Margin = & $t 0 $gap 0 0; $ui.MgCoexCard.Padding = $(if ($Low) { & $t 16 6 16 6 } else { & $t 20 16 20 16 }); $ui.MgCoexCard.MaxHeight = $(if ($Low) { 64 } else { 260 })
    $ui.MgRunNoteRow.Margin = $(if ($Low) { & $t 16 4 16 4 } else { & $t 16 8 16 10 })
    $ui.MgRunbookWork.Margin = & $t 0 $gap 0 0
    $ui.MgStepFoot.Padding = $(if ($Low) { & $t 16 3 16 3 } else { & $t 16 8 16 8 })
    $ui.MgStepText.Margin = $(if ($Low) { & $t 16 8 16 12 } else { & $t 20 16 20 16 })
}

function Sync-MspkiGuiMigrationPhase {
    # The stage of the phase on show is the checked one (the stages are made when the runbook is first laid out).
    $ui = $script:MspkiGui.Ui
    $m = Get-MspkiGuiMigrationState
    if ($null -eq $m.View) { return }
    $ph = @($m.View.Runbook.Phases | Where-Object { $_.Id -eq $m.PhaseId })[0]
    if ($null -eq $ph) { return }
    $ui.MgPhases.UpdateLayout()
    $rb = Find-MspkiGuiMigrationRadio -List $ui.MgPhases -Tag ([string]$ph.Number)
    if ($null -ne $rb -and -not $rb.IsChecked) { $m.Silent = $true; try { $rb.IsChecked = $true } finally { $m.Silent = $false } }
}

function Show-MspkiGuiMigrationPhase {
    <#
    .SYNOPSIS
    Shows the steps of one phase of the runbook (the one on show when no -Id is given) and opens a step of it: -StepId, else the step
    that was open, else its first.
    #>
    [CmdletBinding()]
    param([string]$Id = '', [string]$StepId = '')
    $ui = $script:MspkiGui.Ui
    $m = Get-MspkiGuiMigrationState
    if ($null -eq $m.View) { return }
    if ($Id) { $m.PhaseId = $Id }
    $ph = @($m.View.Runbook.Phases | Where-Object { $_.Id -eq $m.PhaseId })[0]
    if ($null -eq $ph) { return }
    $ui.TxtMgPhaseWhat.Text = ('{0}: {1}' -f [string]$ph.Title, [string]$ph.What)
    $ui.TxtMgProgress.Text = [string]$m.View.Runbook.Progress
    Set-MspkiGuiMigrationRunNote
    $m.Silent = $true
    try {
        $ui.MgSteps.ItemsSource = @($ph.Steps)
        $ui.TxtMgNoSteps.Visibility = $(if ($ph.Empty) { 'Visible' } else { 'Collapsed' })
        $want = $(if ($StepId) { $StepId } else { [string]$m.StepId })
        $pick = @($ph.Steps | Where-Object { $_.Id -eq $want })[0]
        if ($null -eq $pick) { $pick = @($ph.Steps)[0] }
        $ui.MgSteps.SelectedItem = $pick
    }
    finally { $m.Silent = $false }
    if ($ui.MgRunbook.IsVisible) { Sync-MspkiGuiMigrationPhase }
    Show-MspkiGuiMigrationStep
}

function Show-MspkiGuiMigrationStep {
    <#
    .SYNOPSIS
    Shows the step that is selected in the list: machine, account, rights, why, command, expected result, how to check and its way
    back. A value the reader must fill in stands out in every text.
    #>
    [CmdletBinding()]
    param()
    $ui = $script:MspkiGui.Ui
    $m = Get-MspkiGuiMigrationState
    $s = $ui.MgSteps.SelectedItem
    if ($null -eq $s) { $ui.MgStepPane.DataContext = $null; $ui.MgStepPane.Visibility = 'Hidden'; $m.StepId = ''; return }
    $m.StepId = [string]$s.Id
    $ui.MgStepPane.Visibility = 'Visible'
    $ui.MgStepPane.DataContext = $s
    Set-MspkiGuiMigrationInline -Block $ui.TxtMgStepWhat -Text ([string]$s.What)
    Set-MspkiGuiMigrationInline -Block $ui.TxtMgStepWhy -Text ([string]$s.Why)
    Set-MspkiGuiMigrationInline -Block $ui.TxtMgCommand -Text $(if ($s.HasCommand) { [string]$s.Command } else { [string]$s.NoCommand })
    Set-MspkiGuiMigrationInline -Block $ui.TxtMgStepExpected -Text ([string]$s.Expected)
    Set-MspkiGuiMigrationInline -Block $ui.TxtMgStepCheck -Text ([string]$s.Check)
    Set-MspkiGuiMigrationInline -Block $ui.TxtMgStepRollback -Text ([string]$s.Rollback)
    $ui.MgFillPanel.Visibility = $(if ($s.HasFill) { 'Visible' } else { 'Collapsed' })
    $live = (-not $m.Loaded)
    # A step done by hand has no command to copy, so it has no button for it.
    $ui.BtnMgCopyCommand.Visibility = $(if ($s.HasCommand) { 'Visible' } else { 'Collapsed' })
    $ui.BtnMgCopyCommand.IsEnabled = ($live -and [bool]$s.HasCommand)
    $ui.BtnMgCopyStep.IsEnabled = $live
    $ui.BtnMgCopyCommand.ToolTip = $(if (-not $live) { 'Off: these results were opened from a file. Run the health check to copy from a plan of your own run.' } elseif ($s.HasCommand) { 'Copy the command of this one step. Nothing is run.' } else { 'This step has no command: it is done by hand.' })
    $ui.BtnMgCopyStep.ToolTip = $(if ($live) { 'Copy this one step with its reason, check and way back. Nothing is run.' } else { 'Off: these results were opened from a file. Run the health check to copy from a plan of your own run.' })
    $m.Silent = $true
    try { $ui.ChkMgDone.IsChecked = [bool]$s.Done } finally { $m.Silent = $false }
    $ui.BtnMgPrev.IsEnabled = ([int]$s.Number -gt 1)
    $ui.BtnMgNext.IsEnabled = ([int]$s.Number -lt [int]$m.View.Runbook.Total)
    $ui.MgStepScroll.ScrollToTop()
}

function Open-MspkiGuiMigrationStep {
    <#
    .SYNOPSIS
    Opens one step of the runbook by its number (from the map, from "Previous" and "Next"): its phase is shown and the step is selected.
    -Page also brings the page and its step 4 on show.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][int]$Number, [switch]$Page)
    $ui = $script:MspkiGui.Ui
    $m = Get-MspkiGuiMigrationState
    if ($null -eq $m.View) { return $false }
    $s = @($m.View.Runbook.Steps | Where-Object { [int]$_.Number -eq $Number })[0]
    if ($null -eq $s) { return $false }
    if ($Page) { $ui.Tabs.SelectedItem = $ui.TabMigration; Set-MspkiGuiMigrationStep -Step Runbook }
    Show-MspkiGuiMigrationPhase -Id ([string]$s.Phase) -StepId ([string]$s.Id)
    if ($Page) { Sync-MspkiGuiMigrationPhase; Set-MspkiGuiFocusLater -Element $ui.MgSteps }
    return $true
}

function Set-MspkiGuiMigrationDone {
    <#
    .SYNOPSIS
    The reader's tick on the step on show: kept with the run (the marks file of the guided checks) and shown in the list, on the phase
    and on the rail. It marks, and nothing else: the page never says that the product did or checked a step.
    #>
    [CmdletBinding()]
    param([bool]$Done = $true)
    $g = $script:MspkiGui
    $ui = $g.Ui
    $m = Get-MspkiGuiMigrationState
    $s = $ui.MgSteps.SelectedItem
    if ($null -eq $s -or $null -eq $m.View) { return }
    if ([bool]$s.Done -eq $Done) { return }
    $key = Get-MspkiGuiMigrationDoneKey -SubjectId ([string]$m.View.SubjectId) -CA ([string]$m.View.CA)
    if ($null -ne $g.CheckState) { [void](Switch-MspkiGuiCheckedKey -State $g.CheckState -FindingId $key -Key ([string]$s.Id) -AllowedRoot $g.OutputRoot) }
    else { $cur = @($m.Ticks[$key]); $m.Ticks[$key] = $(if ($Done) { @($cur + [string]$s.Id) } else { @($cur | Where-Object { $_ -ne [string]$s.Id }) }) }
    [void](Set-MspkiGuiMigrationStepDone -View $m.View -StepId ([string]$s.Id) -Done $Done)
    $m.Silent = $true
    try {
        $keep = $ui.MgSteps.SelectedItem
        $ui.MgSteps.Items.Refresh(); $ui.MgSteps.SelectedItem = $keep
        $ui.MgPhases.Items.Refresh()
    }
    finally { $m.Silent = $false }
    Sync-MspkiGuiMigrationPhase
    $ui.TxtMgProgress.Text = [string]$m.View.Runbook.Progress
    Update-MspkiGuiMigrationRail
}

function Copy-MspkiGuiMigrationStep {
    <#
    .SYNOPSIS
    Copies the step on show: its command, or the whole step as text. One step at a time; nothing is run and no script is put together.
    A plan from a results file opened from disk copies nothing.
    #>
    [CmdletBinding()]
    param([switch]$CommandOnly)
    $ui = $script:MspkiGui.Ui
    $m = Get-MspkiGuiMigrationState
    $s = $ui.MgSteps.SelectedItem
    if ($null -eq $s) { return $false }
    if ($m.Loaded) { [void](Show-MspkiGuiToast -Text 'These results were opened from a file, so the plan is for reading. Run the health check to copy from a plan of your own run.' -Tone Info); return $false }
    if ($CommandOnly -and -not $s.HasCommand) { return $false }
    $text = $(if ($CommandOnly) { [string]$s.Command } else { [string]$s.CopyText })
    if (-not (Set-MspkiGuiClipboard -Text $text)) { return $false }
    $note = $(if ($s.HasFill) { ' Fill in {0} before you run it.' -f ((@($s.Fill)) -join ', ') } else { '' })
    [void](Show-MspkiGuiToast -Text ('{0} of step {1} copied. Read it, then run it yourself where the step says.{2}' -f $(if ($CommandOnly) { 'The command' } else { 'The text' }), $s.Number, $note) -Tone Good)
    return $true
}

# ===== Step 5: before and after, and the export =====

function Update-MspkiGuiMigrationCompareButton {
    $ui = $script:MspkiGui.Ui
    $m = Get-MspkiGuiMigrationState
    $ui.BtnMgCompare.IsEnabled = ($null -ne $m.View -and $ui.CmbMgBefore.SelectedIndex -ge 0 -and -not $m.Busy)
    $ui.BtnMgBeforeFile.IsEnabled = ($null -ne $m.View -and -not $m.Busy)
}

function Request-MspkiGuiMigrationCompare {
    <#
    .SYNOPSIS
    Compares the run made before the move (-Path: its results.json; without it, the run chosen in the list) with the run on show, in the
    background. Both runs are only read.
    #>
    [CmdletBinding()]
    param([string]$Path = '')
    $ui = $script:MspkiGui.Ui
    $m = Get-MspkiGuiMigrationState
    if ($null -eq $m.Plan -or $m.Busy) { return $false }
    if (-not $Path) { $i = [int]$ui.CmbMgBefore.SelectedIndex; if ($i -lt 0 -or $i -ge @($m.Runs).Count) { return $false }; $Path = [string]$m.Runs[$i].Path }
    $m.Busy = 'Compare'; $m.ComparePath = $Path
    Update-MspkiGuiMigrationCompareButton
    $ui.TxtMgBeforeHint.Text = 'Comparing the two runs...'
    Request-MspkiGuiMigrationJob -Kind MigCompare -Options @{ Path = $Path; Plan = $m.Plan }
    return $true
}

function Show-MspkiGuiMigrationCompare {
    # The comparison: one line that counts, then every item (or only what changed).
    $ui = $script:MspkiGui.Ui
    $m = Get-MspkiGuiMigrationState
    Update-MspkiGuiMigrationCompareButton
    if ($null -eq $m.Compare) { $ui.MgCompareCard.Visibility = 'Collapsed'; return }
    $cv = Get-MspkiGuiMigrationCompareView -Result $m.Compare -Words (Get-MspkiGuiMigrationProp $m.Knowledge 'Words') -OnlyChanged:([bool]$ui.ChkMgOnlyChanged.IsChecked)
    $ui.MgCompareHead.DataContext = $cv
    $compared = ($cv.State -eq 'Compared')
    $ui.TxtMgCompareNext.Visibility = $(if ($compared) { 'Collapsed' } else { 'Visible' })
    $ui.MgCompareBar.Visibility = $(if ($compared) { 'Visible' } else { 'Collapsed' })
    $ui.MgCompareRows.ItemsSource = $(if ($compared) { @($cv.Rows) } else { $null })
    $ui.TxtMgCompareShowing.Text = $(if ($compared) { [string]$cv.Showing } else { '' })
    $none = ($compared -and [int]$cv.Shown -eq 0)
    $ui.TxtMgCompareNone.Text = $(if ($none) { [string]$cv.NoneLeft } else { '' }); $ui.TxtMgCompareNone.Visibility = $(if ($none) { 'Visible' } else { 'Collapsed' })
    $ui.MgCompareCard.Visibility = 'Visible'
    $ui.TxtMgBeforeHint.Text = $(if ($compared) { 'Compared with {0}.' -f (Split-Path -Leaf (Split-Path -Parent ([string]$m.ComparePath))) } else { '' })
    Update-MspkiGuiMigrationRail
}

function Export-MspkiGuiMigrationPlan {
    <#
    .SYNOPSIS
    Writes the plan on show as Markdown, HTML and JSON (with the comparison, when one is on show) into a folder of its own inside the
    run's output folder, with the engine's own writer, in the background. The files are for reading: no script is made. A plan from a
    results file opened from disk is not exported.
    #>
    [CmdletBinding()]
    param()
    $g = $script:MspkiGui
    $m = Get-MspkiGuiMigrationState
    if ($null -eq $m.Plan -or $null -eq $m.View) { [void](Show-MspkiGuiToast -Text 'There is no plan to export yet.' -Tone Info); return $false }
    if ($m.Loaded) { [void](Show-MspkiGuiToast -Text 'These results were opened from a file, so the plan is for reading. Run the health check to export a plan of your own run.' -Tone Info); return $false }
    if ($m.Busy) { return $false }
    $run = ''; if ($null -ne $g.Data -and $g.Data.OutputFolder) { $run = [string]$g.Data.OutputFolder }
    $folder = Get-MspkiGuiMigrationExportFolder -RunFolder $run -AllowedRoot ([string]$g.OutputRoot) -Server ([string]$m.View.SubjectId)
    if (-not $folder) { [void](Show-MspkiGuiToast -Title 'Export failed' -Text 'The plan can only be written inside the output folder.' -Tone Bad); return $false }
    $cmp = $null; if ($null -ne $m.Compare -and $null -ne $m.Compare.Comparison) { $cmp = $m.Compare.Comparison }
    $m.Busy = 'Export'
    Update-MspkiGuiMigrationExportButton
    Request-MspkiGuiMigrationJob -Kind MigExport -Options @{ Folder = $folder; Plan = $m.Plan; Comparison = $cmp }
    return $true
}

# ===== The Migration view of the Discovery map =====

function Show-MspkiGuiMigrationMapView {
    <#
    .SYNOPSIS
    Shows the Migration view on the Discovery map page (the third view beside Map and Tree): the map and the tree step aside.
    #>
    [CmdletBinding()]
    param()
    $g = $script:MspkiGui
    $ui = $g.Ui
    if ($null -eq $ui.MapMigPanel) { return }
    $ui.MapCanvasPanel.Visibility = 'Collapsed'; $ui.MapTreePanel.Visibility = 'Collapsed'
    $ui.MapPanePanel.Visibility = 'Collapsed'; $ui.MapSplitter.Visibility = 'Collapsed'
    $ui.BtnMapReplay.IsEnabled = $false; $ui.BtnMapExport.IsEnabled = $false
    $ui.MapMigPanel.Visibility = 'Visible'
    # The servers of the run are read when the view is opened before the planner's page ever was.
    try { Update-MspkiGuiMigrationPage } catch { $null = $_ }
    Update-MspkiGuiMigrationMap -Fit
}

function Update-MspkiGuiMigrationMap {
    <#
    .SYNOPSIS
    Draws the Migration view for the plan on show in the state on show (Now, During cutover, After): the same objects at the same places,
    with the sentence and look of that state and the links of that state. -From names the state shown before, so that what changes
    moves once (never with Windows animations off). -Fit fits the plan to the space.
    #>
    [CmdletBinding()]
    param([string]$From = '', [switch]$Fit)
    $g = $script:MspkiGui
    $ui = $g.Ui
    if ($null -eq $ui.MapMigPanel) { return }
    $m = Get-MspkiGuiMigrationState
    $v = $m.View
    if ($null -eq $v -or $null -eq $v.Map -or $v.Map.Empty) {
        $ui.MapMigNodes.ItemsSource = $null; $ui.MapMigLinks.ItemsSource = $null; $ui.MapMigCaptions.ItemsSource = $null; $ui.MapMigSeq.ItemsSource = $null
        $ui.MapMigBody.Visibility = 'Collapsed'; $ui.MapMigEmpty.Visibility = 'Visible'; $m.MapFor = $null
        $ui.TxtMapMigEmpty.Text = $(if ($null -ne $v) { 'The plan on show has nothing to draw.' } else { 'The Migration view draws the plan of a move: what a PKI server holds now, during the cutover and after. Make a plan first: choose a server on the Plan a migration page. It plans and never acts.' })
        return
    }
    $ui.MapMigEmpty.Visibility = 'Collapsed'; $ui.MapMigBody.Visibility = 'Visible'
    $map = $v.Map
    $new = (-not [object]::ReferenceEquals($m.MapFor, $map))
    $hadFocus = $false
    $m.Silent = $true
    try {
        if ($new) {
            $m.MapFor = $map
            $ui.MapMigWorld.Width = [double]$map.Width; $ui.MapMigWorld.Height = [double]$map.Height
            $ui.MapMigCaptions.ItemsSource = @($map.Captions)
            $m.MapSeq = @(Get-MspkiGuiMigrationSequence -Map $map -Phases @($v.Runbook.Phases))
            $ui.MapMigSeq.ItemsSource = $m.MapSeq
            $ui.TxtMapMigTitle.Text = ('The plan: {0}{1}' -f [string]$v.Route, $(if ($v.HasCa) { ' (CA: ' + [string]$v.CA + ')' } else { '' }))
            $radio = @{ Now = $ui.RbMigNow; During = $ui.RbMigDuring; After = $ui.RbMigAfter }[[string]$m.MapState]
            if ($null -ne $radio -and -not $radio.IsChecked) { $radio.IsChecked = $true }
        }
        $still = ((Test-MspkiGuiReducedMotion) -or -not $From)
        $st = Get-MspkiGuiMigrationMapState -Map $map -State ([string]$m.MapState) -From $(if ($still) { '' } else { $From }) -NoMotion:$still -Selected ([string]$m.MapNode) -Lit @($m.MapLit)
        $hadFocus = [bool]$ui.MapMigNodes.IsKeyboardFocusWithin
        $ui.MapMigLinks.ItemsSource = @($st.Links)
        $ui.MapMigNodes.ItemsSource = @($st.Nodes)
        $ui.TxtMapMigState.Text = Get-MspkiGuiMigrationStateLine -State ([string]$m.MapState)
        if ($m.MapNode) { $sel = @($st.Nodes | Where-Object { $_.Id -eq $m.MapNode })[0]; $ui.MapMigNodes.SelectedItem = $sel }
    }
    finally { $m.Silent = $false }
    if ($hadFocus -and $null -ne $ui.MapMigNodes.SelectedItem) { Set-MspkiGuiFocusLater -Element $ui.MapMigNodes }
    Show-MspkiGuiMigrationNode
    if ($Fit -or $new) { $m.MapAuto = $true }
    if ($m.MapAuto) { Set-MspkiGuiMigrationZoom -Mode Fit }
}

function Set-MspkiGuiMigrationMapState {
    <#
    .SYNOPSIS
    Shows the plan in another of its three states: Now, During (the cutover) or After.
    #>
    [CmdletBinding()]
    param([ValidateSet('Now', 'During', 'After')][string]$State = 'Now')
    $ui = $script:MspkiGui.Ui
    $m = Get-MspkiGuiMigrationState
    $from = [string]$m.MapState
    $m.MapState = $State
    $radio = @{ Now = $ui.RbMigNow; During = $ui.RbMigDuring; After = $ui.RbMigAfter }[$State]
    if (-not $radio.IsChecked) { $m.Silent = $true; try { $radio.IsChecked = $true } finally { $m.Silent = $false } }
    if ($from -ne $State) { Update-MspkiGuiMigrationMap -From $from }
}

function Set-MspkiGuiMigrationZoom {
    <#
    .SYNOPSIS
    The zoom of the Migration view: Fit (the whole plan in the space, never larger than 100 %), In or Out.
    #>
    [CmdletBinding()]
    param([ValidateSet('Fit', 'In', 'Out')][string]$Mode = 'Fit')
    $ui = $script:MspkiGui.Ui
    $m = Get-MspkiGuiMigrationState
    if ($null -eq $m.MapFor) { return }
    $cur = [double]$m.MapZoom; if ($cur -le 0) { $cur = 1.0 }
    $vw = [double]$ui.MapMigScroll.ActualWidth - 26; $vh = [double]$ui.MapMigScroll.ActualHeight - 22
    $z = Get-MspkiGuiMigrationZoom -MapWidth ([double]$m.MapFor.Width) -MapHeight ([double]$m.MapFor.Height) -ViewWidth $vw -ViewHeight $vh -Current $cur -Mode $Mode
    $m.MapAuto = ($Mode -eq 'Fit')
    $m.MapZoom = $z
    $ui.MapMigScale.ScaleX = $z; $ui.MapMigScale.ScaleY = $z
    $ui.TxtMigZoom.Text = ('{0} %' -f [int][math]::Round($z * 100))
}

function Select-MspkiGuiMigrationNode {
    <#
    .SYNOPSIS
    Selects an object of the Migration view by its id (as a click or the arrow keys do); '' selects none and shows the steps again.
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][string]$Id = '')
    $ui = $script:MspkiGui.Ui
    $m = Get-MspkiGuiMigrationState
    $m.MapNode = $Id
    $m.Silent = $true
    try {
        if (-not $Id) { $ui.MapMigNodes.SelectedItem = $null }
        else { $ui.MapMigNodes.SelectedItem = @($ui.MapMigNodes.Items | Where-Object { $_.Id -eq $Id })[0] }
    }
    finally { $m.Silent = $false }
    Show-MspkiGuiMigrationNode
}

function Show-MspkiGuiMigrationNode {
    # Beside the map: the object that is selected (its three states, evidence, remedy, links, rules and steps), or the steps in order.
    $ui = $script:MspkiGui.Ui
    $m = Get-MspkiGuiMigrationState
    $v = $m.View
    $pane = $null
    if ($m.MapNode -and $null -ne $v) {
        $rules = @()
        $plans = @(Get-MspkiGuiMigrationProp $m.Plan 'Plans' | Where-Object { $null -ne $_ })
        if ([int]$v.PlanIndex -lt $plans.Count) { $rules = @(Get-MspkiGuiMigrationProp $plans[[int]$v.PlanIndex] 'Rules') }
        $pane = Get-MspkiGuiMigrationNodePane -Map $v.Map -Id ([string]$m.MapNode) -State ([string]$m.MapState) -Words (Get-MspkiGuiMigrationProp $m.Knowledge 'Words') -Rules $rules -Steps @($v.Runbook.Steps)
    }
    if ($null -eq $pane) {
        $ui.MapMigNodePane.DataContext = $null
        $ui.MapMigNodePane.Visibility = 'Collapsed'; $ui.MapMigSeqPane.Visibility = 'Visible'
        return
    }
    $ui.MapMigNodePane.DataContext = $pane
    $ui.TxtMapMigOrder.Visibility = $(if ($pane.HasOrder) { 'Visible' } else { 'Collapsed' })
    $ui.TxtMapMigBlocker.Visibility = $(if ($pane.Blocker) { 'Visible' } else { 'Collapsed' })
    $ui.MapMigCoex.Visibility = $(if ($pane.HasCoexistence) { 'Visible' } else { 'Collapsed' })
    $ui.MapMigEvidence.Visibility = $(if ($pane.HasEvidenceLines) { 'Visible' } else { 'Collapsed' })
    $ui.MapMigLinkPart.Visibility = $(if ($pane.HasLinks) { 'Visible' } else { 'Collapsed' })
    $ui.MapMigRulePart.Visibility = $(if ($pane.HasRules) { 'Visible' } else { 'Collapsed' })
    $ui.TxtMapMigNoSteps.Visibility = $(if ($pane.HasSteps) { 'Collapsed' } else { 'Visible' })
    $ui.MapMigSeqPane.Visibility = 'Collapsed'; $ui.MapMigNodePane.Visibility = 'Visible'
    $ui.MapMigNodeScroll.ScrollToTop()
}

function Open-MspkiGuiMigrationMap {
    <#
    .SYNOPSIS
    Opens the Discovery map page in its Migration view (from the planner's step 3 and from the command palette).
    #>
    [CmdletBinding()]
    param()
    $ui = $script:MspkiGui.Ui
    $ui.Tabs.SelectedItem = $ui.TabMap
    if (-not $ui.RbMapMigration.IsChecked) { $ui.RbMapMigration.IsChecked = $true } else { Show-MspkiGuiMigrationMapView }
    Set-MspkiGuiFocusLater -Element $(if ($ui.MapMigBody.Visibility -eq 'Visible') { $ui.RbMigNow } else { $ui.BtnMapMigPlan })
}

function Invoke-MspkiGuiMigrationCommand {
    <#
    .SYNOPSIS
    The planner's commands of the command palette: a step of the journey, the Migration view, the export.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][ValidateSet('migchoose', 'miganswer', 'migdepends', 'migmap', 'migrunbook', 'migprove', 'migexport')][string]$Name)
    $ui = $script:MspkiGui.Ui
    $step = @{ migchoose = 'Choose'; miganswer = 'Answer'; migdepends = 'Depends'; migrunbook = 'Runbook'; migprove = 'Prove' }
    if ($step.ContainsKey($Name)) { $ui.Tabs.SelectedItem = $ui.TabMigration; Update-MspkiGuiMigrationPage; Set-MspkiGuiMigrationStep -Step $step[$Name] -Focus; return }
    if ($Name -eq 'migmap') { Open-MspkiGuiMigrationMap; return }
    if ($Name -eq 'migexport') { $ui.Tabs.SelectedItem = $ui.TabMigration; [void](Export-MspkiGuiMigrationPlan) }
}

function Invoke-MspkiGuiMigrationFileDialog {
    # The file dialog of the page (the offline root's file, the run made before the move): the results.json of a run of this product.
    param([string]$Title)
    $dlg = New-Object Microsoft.Win32.OpenFileDialog
    $dlg.Title = $Title
    $dlg.Filter = 'results.json|results.json|JSON files (*.json)|*.json'
    $root = $script:MspkiGui.OutputRoot
    if (Test-Path -LiteralPath $root -PathType Container) { $dlg.InitialDirectory = $root }
    if ($dlg.ShowDialog($script:MspkiGui.Window)) { return [string]$dlg.FileName }
    return ''
}

function Initialize-MspkiGuiMigrationPage {
    <#
    .SYNOPSIS
    Wires the "Plan a migration" page (the five steps, the server cards, the plan, the runbook, the import, the comparison, the export)
    and the Migration view of the Discovery map (the three states, the objects, the steps beside the map, the zoom).
    #>
    [CmdletBinding()]
    param()
    $g = $script:MspkiGui
    $ui = $g.Ui
    if ($null -eq $ui.TabMigration) { return }
    [void](Get-MspkiGuiMigrationState)
    $btnClick = [System.Windows.Controls.Primitives.ButtonBase]::ClickEvent
    $checked = [System.Windows.Controls.Primitives.ToggleButton]::CheckedEvent

    # The rail: five steps, free to visit in any order (a step's radio button is named after it: RbMgChoose is the step Choose).
    foreach ($k in @('RbMgChoose', 'RbMgAnswer', 'RbMgDepends', 'RbMgRunbook', 'RbMgProve')) {
        $ui[$k].Add_Checked({ param($s, $e) if ((Get-MspkiGuiMigrationState).Silent) { return }; try { Set-MspkiGuiMigrationStep -Step ([string]$s.Name -replace '^RbMg', '') } catch { $null = $_ } })
    }
    $ui.BtnMgNoPlanChoose.Add_Click({ try { Set-MspkiGuiMigrationStep -Step Choose -Focus } catch { $null = $_ } })
    $ui.BtnMgToDepends.Add_Click({ try { Set-MspkiGuiMigrationStep -Step Depends -Focus } catch { $null = $_ } })
    $run = { try { if ($script:MspkiGui.Ui.BtnRun.IsEnabled) { Start-MspkiGuiRun } } catch { $null = $_ } }
    $ui.BtnMgEmptyRun.Add_Click($run); $ui.BtnMgReadOnlyRun.Add_Click($run)

    # Step 1: a server card, the offline root's file, the plan.
    $ui.MgServers.AddHandler($checked, [System.Windows.RoutedEventHandler]{
            param($s, $e)
            if ([bool](Get-MspkiGuiMigrationState).Silent) { return }
            try { $id = [string]$e.OriginalSource.Tag; if ($id) { [void](Select-MspkiGuiMigrationServer -Id $id) } } catch { $null = $_ }
        })
    $ui.BtnMgPlan.Add_Click({ try { [void](Request-MspkiGuiMigrationPlan) } catch { $null = $_ } })
    $ui.MgServers.Add_SizeChanged({ try { Set-MspkiGuiMigrationCardWidth } catch { $null = $_ } })
    $ui.BtnMgImport.Add_Click({ try { $p = Invoke-MspkiGuiMigrationFileDialog -Title 'Choose the results.json made on the offline root'; if ($p) { [void](Request-MspkiGuiMigrationImport -Path $p) } } catch { $null = $_ } })
    $ui.BtnMgImportClear.Add_Click({ try { $x = Get-MspkiGuiMigrationState; $x.Evidence = $null; $x.EvidenceFor = ''; Show-MspkiGuiMigrationImport; Update-MspkiGuiMigrationPlanButton; [void]$script:MspkiGui.Ui.BtnMgImport.Focus() } catch { $null = $_ } })
    $ui.TxtMgTargetHost.Add_TextChanged({ try { if (-not (Get-MspkiGuiMigrationState).Silent) { Update-MspkiGuiMigrationPlanButton } } catch { $null = $_ } })
    $ui.MgBody.Add_SizeChanged({ try { Set-MspkiGuiMigrationColumn } catch { $null = $_ } })

    # Step 2: another CA of the server; a source copies its address (the window opens no browser).
    $ui.CmbMgCa.Add_SelectionChanged({
            $x = Get-MspkiGuiMigrationState
            if ($x.Silent -or $null -eq $x.View) { return }
            $i = [int]$script:MspkiGui.Ui.CmbMgCa.SelectedIndex
            if ($i -lt 0 -or $i -eq [int]$x.View.PlanIndex) { return }
            try { $x.PhaseId = ''; $x.StepId = ''; $x.MapNode = ''; $x.MapLit = @(); Request-MspkiGuiMigrationJob -Kind MigView -Options @{ Plan = $x.Plan; PlanIndex = $i } } catch { $null = $_ }
        })
    $ui.MgRights.AddHandler($btnClick, [System.Windows.RoutedEventHandler]{
            param($s, $e)
            try { $tag = [string](& $script:MspkiGuiTagOf $e); if ($tag -match '^(?i)https?://' -and (Set-MspkiGuiClipboard -Text $tag)) { [void](Show-MspkiGuiToast -Text ('Address copied: {0}' -f $tag) -Tone Info) } } catch { $null = $_ }
            $e.Handled = $true
        })

    # Step 3: the same objects on the map.
    $ui.BtnMgOpenMap.Add_Click({ try { Open-MspkiGuiMigrationMap } catch { $null = $_ } })
    Set-MspkiGuiGridTabStop -Grid $ui.MgDependGrid

    # Step 4: the phases, the steps, the tick, copy one step.
    $ui.MgPhases.AddHandler($checked, [System.Windows.RoutedEventHandler]{
            param($s, $e)
            $x = Get-MspkiGuiMigrationState
            if ($x.Silent -or $null -eq $x.View) { return }
            try { $ph = @($x.View.Runbook.Phases | Where-Object { [string]$_.Number -eq [string]$e.OriginalSource.Tag })[0]; if ($null -ne $ph) { Show-MspkiGuiMigrationPhase -Id ([string]$ph.Id) } } catch { $null = $_ }
        })
    $ui.MgSteps.Add_SelectionChanged({ if (-not (Get-MspkiGuiMigrationState).Silent) { try { Show-MspkiGuiMigrationStep } catch { $null = $_ } } })
    $ui.ChkMgDone.Add_Click({ if (-not (Get-MspkiGuiMigrationState).Silent) { try { Set-MspkiGuiMigrationDone -Done ([bool]$script:MspkiGui.Ui.ChkMgDone.IsChecked) } catch { $null = $_ } } })
    $ui.BtnMgCopyCommand.Add_Click({ try { [void](Copy-MspkiGuiMigrationStep -CommandOnly) } catch { $null = $_ } })
    $ui.BtnMgCopyStep.Add_Click({ try { [void](Copy-MspkiGuiMigrationStep) } catch { $null = $_ } })
    $ui.BtnMgPrev.Add_Click({ try { $s = $script:MspkiGui.Ui.MgSteps.SelectedItem; if ($null -ne $s) { [void](Open-MspkiGuiMigrationStep -Number ([int]$s.Number - 1)) } } catch { $null = $_ } })
    $ui.BtnMgNext.Add_Click({ try { $s = $script:MspkiGui.Ui.MgSteps.SelectedItem; if ($null -ne $s) { [void](Open-MspkiGuiMigrationStep -Number ([int]$s.Number + 1)) } } catch { $null = $_ } })

    # Step 5: before and after, and the export.
    $ui.CmbMgBefore.Add_SelectionChanged({ if (-not (Get-MspkiGuiMigrationState).Silent) { try { Update-MspkiGuiMigrationCompareButton } catch { $null = $_ } } })
    $ui.BtnMgCompare.Add_Click({ try { [void](Request-MspkiGuiMigrationCompare) } catch { $null = $_ } })
    $ui.BtnMgBeforeFile.Add_Click({ try { $p = Invoke-MspkiGuiMigrationFileDialog -Title 'Choose the results.json of the run made before the move'; if ($p) { [void](Request-MspkiGuiMigrationCompare -Path $p) } } catch { $null = $_ } })
    $ui.ChkMgOnlyChanged.Add_Click({ try { Show-MspkiGuiMigrationCompare } catch { $null = $_ } })
    $export = { try { [void](Export-MspkiGuiMigrationPlan) } catch { $null = $_ } }
    $ui.BtnMgExport.Add_Click($export); $ui.BtnMgExport2.Add_Click($export)
    $ui.BtnMgCopyFolder.Add_Click({ try { $f = [string](Get-MspkiGuiMigrationState).ExportFolder; if ($f -and (Set-MspkiGuiClipboard -Text $f)) { [void](Show-MspkiGuiToast -Text ('Path copied: {0}' -f $f) -Tone Info) } } catch { $null = $_ } })

    # The Migration view of the Discovery map.
    $ui.RbMapMigration.Add_Checked({ try { Show-MspkiGuiMigrationMapView } catch { $null = $_ } })
    $ui.BtnMapMigPlan.Add_Click({ try { Select-MspkiGuiTab -Index 11 } catch { $null = $_ } })
    $ui.RbMigNow.Add_Checked({ if (-not (Get-MspkiGuiMigrationState).Silent) { try { Set-MspkiGuiMigrationMapState -State Now } catch { $null = $_ } } })
    $ui.RbMigDuring.Add_Checked({ if (-not (Get-MspkiGuiMigrationState).Silent) { try { Set-MspkiGuiMigrationMapState -State During } catch { $null = $_ } } })
    $ui.RbMigAfter.Add_Checked({ if (-not (Get-MspkiGuiMigrationState).Silent) { try { Set-MspkiGuiMigrationMapState -State After } catch { $null = $_ } } })
    $ui.BtnMigZoomIn.Add_Click({ try { Set-MspkiGuiMigrationZoom -Mode In } catch { $null = $_ } })
    $ui.BtnMigZoomOut.Add_Click({ try { Set-MspkiGuiMigrationZoom -Mode Out } catch { $null = $_ } })
    $ui.BtnMigZoomFit.Add_Click({ try { Set-MspkiGuiMigrationZoom -Mode Fit } catch { $null = $_ } })
    # A low window: the key to the marks steps aside (every mark is also said in words on its object) and the map keeps the room.
    $ui.MapMigPanel.Add_SizeChanged({ try { $u = $script:MspkiGui.Ui; $h = [double]$u.MapMigPanel.ActualHeight; $want = $(if ($h -gt 0 -and $h -lt 420) { 'Collapsed' } else { 'Visible' }); if ([string]$u.MapMigLegend.Visibility -ne $want) { $u.MapMigLegend.Visibility = $want } } catch { $null = $_ } })
    $ui.MapMigScroll.Add_SizeChanged({ try { if ((Get-MspkiGuiMigrationState).MapAuto) { Set-MspkiGuiMigrationZoom -Mode Fit } } catch { $null = $_ } })
    $ui.MapMigNodes.Add_SelectionChanged({
            $x = Get-MspkiGuiMigrationState
            if ($x.Silent) { return }
            try { $it = $script:MspkiGui.Ui.MapMigNodes.SelectedItem; $x.MapNode = $(if ($null -ne $it) { [string]$it.Id } else { '' }); Show-MspkiGuiMigrationNode } catch { $null = $_ }
        })
    $ui.MapMigNodes.Add_PreviewKeyDown({
            param($s, $e)
            try {
                $K = [System.Windows.Input.Key]
                if ($e.Key -eq $K::Return) { $u = $script:MspkiGui.Ui; if ($u.MapMigNodePane.Visibility -eq 'Visible') { $e.Handled = $true; Set-MspkiGuiFocusLater -Element $u.BtnMapMigBack } }
                elseif ($e.Key -eq $K::Escape -and (Get-MspkiGuiMigrationState).MapNode) { $e.Handled = $true; Select-MspkiGuiMigrationNode -Id '' }
            }
            catch { $null = $_ }
        })
    $ui.BtnMapMigBack.Add_Click({ try { Select-MspkiGuiMigrationNode -Id ''; Set-MspkiGuiFocusLater -Element $script:MspkiGui.Ui.MapMigSeq } catch { $null = $_ } })
    $ui.MapMigSeq.Add_SelectionChanged({
            $x = Get-MspkiGuiMigrationState
            if ($x.Silent) { return }
            try {
                $u = $script:MspkiGui.Ui
                $it = $u.MapMigSeq.SelectedItem
                $x.MapLit = $(if ($null -ne $it) { @($it.Nodes) } else { @() })
                $u.BtnMapMigOpenStep.IsEnabled = ($null -ne $it)
                Update-MspkiGuiMigrationMap
            }
            catch { $null = $_ }
        })
    $ui.BtnMapMigOpenStep.Add_Click({ try { $it = $script:MspkiGui.Ui.MapMigSeq.SelectedItem; if ($null -ne $it) { [void](Open-MspkiGuiMigrationStep -Number ([int]$it.Number) -Page) } } catch { $null = $_ } })
    $ui.MapMigNodeSteps.AddHandler($btnClick, [System.Windows.RoutedEventHandler]{
            param($s, $e)
            try { $tag = [string](& $script:MspkiGuiTagOf $e); if ($tag -match '^\d+$') { [void](Open-MspkiGuiMigrationStep -Number ([int]$tag) -Page) } } catch { $null = $_ }
            $e.Handled = $true
        })
    Reset-MspkiGuiMigrationPage
}
