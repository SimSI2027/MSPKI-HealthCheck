<#
.SYNOPSIS
DEVELOPER-ONLY (tools\dev, never shipped, never referenced by the product). Renders the frames of the "Plan a migration" page and of the
Migration view of the Discovery map (MIG-GUI) as a run of the window shows them: with the steps of the runbook ready to copy.

.DESCRIPTION
The review set opens results files, and a plan made from a file opened from disk is for reading only (its copy and export are off). This
tool hands a results file to the window the way a finished run of the window hands its results over (Show-MspkiGuiRunResult, the
product's one path, as tools\dev\Render-MspkiFixFrames.ps1 does), chooses a server, makes the plan and renders every place of the planner
off-screen with the window's own snapshot functions (RenderTargetBitmap, never a screen capture). With -ReadOnly the file is opened as a
file instead, for the frames of the read-only plan. Nothing is scanned, nothing is copied to the clipboard, no step is run, and the plan
is not exported.

The results file may be a lab run with real names, so everything is written under out\ (anything else is refused) and never committed.
For documents use a sample of the fictional demo world (tools\dev\demo-site\New-MspkiEstateSample.ps1).

A frame that cannot be drawn fails the run and is named.

.PARAMETER Results
A results.json written by the product.

.PARAMETER Output
Folder under out\ for the frames.

.PARAMETER Theme
Light, Dark, or Contrast (the high-contrast palette with the colours of the Windows contrast theme named by -ContrastTheme).

.PARAMETER Server
The server to plan for, as the page names it (for example server:ca01.corp.example.test or offlineroot:<CA name>). Default: the first
CA server of the run, else the first server.

.PARAMETER Minimum
Render at the window's minimum size instead of -Width x -Height.

.PARAMETER Scale
Draws the frame larger (1.5 = what a screen at 150 % scaling shows for a window of -Width x -Height).

.PARAMETER ReadOnly
Open the results as a file (a plan for reading) instead of as a run of this window.

.EXAMPLE
powershell -NoProfile -STA -File tools\dev\Render-MspkiMigrationFrames.ps1 -Results out\sample\results.json -Output out\review-set\mig-gui\sample-light-fhd
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$Results,
    [Parameter(Mandatory = $true)][string]$Output,
    [ValidateSet('Light', 'Dark', 'Contrast')][string]$Theme = 'Light',
    [ValidateSet('Aquatic', 'Desert', 'Dusk', 'NightSky')][string]$ContrastTheme = 'NightSky',
    [string]$Server = '',
    [ValidateRange(900, 4000)][int]$Width = 1920,
    [ValidateRange(560, 3000)][int]$Height = 1080,
    [ValidateRange(1, 4)][double]$Scale = 1,
    [switch]$Minimum,
    [switch]$ReadOnly
)
$ErrorActionPreference = 'Stop'
if ([System.Threading.Thread]::CurrentThread.GetApartmentState() -ne [System.Threading.ApartmentState]::STA) { throw 'Start this script with powershell.exe -STA (the window needs a single-threaded apartment).' }
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$repo = Split-Path (Split-Path $here)
$outRoot = [System.IO.Path]::GetFullPath((Join-Path $repo 'out')) + '\'
$outFull = [System.IO.Path]::GetFullPath($Output)
if (-not ($outFull + '\').StartsWith($outRoot, [StringComparison]::OrdinalIgnoreCase)) { throw ('The frames are written only under {0}' -f $outRoot) }
if (-not (Test-Path -LiteralPath $Results -PathType Leaf)) { throw ('Results file not found: {0}' -f $Results) }
$run = (Resolve-Path -LiteralPath $Results).Path
[void][System.IO.Directory]::CreateDirectory($outFull)
$module = Join-Path $repo 'src\MspkiHealthCheck.psd1'
$gui = Join-Path $repo 'src\Gui'
Import-Module $module -Force
. (Join-Path $gui 'GuiModel.ps1'); . (Join-Path $gui 'GuiView.ps1'); . (Join-Path $gui 'GuiEntity.ps1'); . (Join-Path $gui 'GuiApp.ps1'); . (Join-Path $gui 'GuiSnapshot.ps1')
Import-MspkiGuiAssembly
# The window's own output folder is a folder of this tool (the ticks of the frames are not written beside the results file: the run is
# shown from a copy of it).
$work = Join-Path $outFull 'run'
[void][System.IO.Directory]::CreateDirectory($work)
$copy = Join-Path $work 'results.json'
[System.IO.File]::Copy($run, $copy, $true)
$startTheme = $(if ($Theme -eq 'Contrast') { 'Light' } else { $Theme })
$init = @{ ModulePath = $module; XamlPath = (Join-Path $gui 'MainWindow.xaml'); OutputPath = (Join-Path $outFull 'run-out'); Theme = $startTheme; SnapshotMode = $true }
if ($ReadOnly) { $init.OpenResults = $copy }
$win = Initialize-MspkiGuiApplication @init
$files = New-Object System.Collections.Generic.List[string]
$notes = New-Object System.Collections.Generic.List[string]
try {
    $g = $script:MspkiGui; $ui = $g.Ui
    $g.MapSync = $true
    $winW = 1360.0; $winH = 860.0
    if (-not $Minimum) { $winW = [double]$Width; $winH = [double]$Height }
    $win.WindowStartupLocation = 'Manual'; $win.Left = -32000; $win.Top = 0; $win.Width = $winW; $win.Height = $winH; $win.ShowInTaskbar = $false; $win.Show()
    $settle = { Wait-MspkiGuiIdle -Rounds 3; [void](Wait-MspkiGuiMapIdle -TimeoutMs 60000); Wait-MspkiGuiIdle -Rounds 3 }
    & $settle
    $w = [double]$Width; $h = [double]$Height
    if ($Minimum) { $sz = Get-MspkiGuiSnapshotMinimumSize -Window $win; $w = [double]$sz.Width; $h = [double]$sz.Height }
    Set-MspkiGuiSnapshotLayout -Window $win -Width $w -Height $h
    if (-not $ReadOnly) {
        $d = Read-MspkiGuiResults -Path $copy
        Show-MspkiGuiRunResult -Result ([pscustomobject]@{ RunInfo = $d.RunInfo; Inventory = $d.Inventory; Findings = @($d.Findings); ExitCode = $d.ExitCode; OutputFolder = $work; ResultsPath = $copy; ReportPath = '' })
        & $settle
        if ($null -ne $g.Summary -and $null -ne $g.Summary.Health) { Set-MspkiGuiState -Text ('Finished: {0}' -f $g.Summary.Health.Title) -State Done }
    }
    if ($Theme -eq 'Contrast') { Set-MspkiGuiPalette -Window $win -Theme HighContrast -Colors $script:MspkiGuiContrastThemes[$ContrastTheme]; & $settle }
    $shot = {
        param([string]$Name)
        & $settle
        $p = Join-Path $outFull ($Name + '.png')
        [void](Save-MspkiGuiSnapshotImage -Window $win -Path $p -Scale $Scale -Width $w -Height $h -KeepLayout)
        $files.Add($p)
    }
    $m = Get-MspkiGuiMigrationState
    # Step 1 with nothing chosen yet, as the page opens.
    $ui.Tabs.SelectedItem = $ui.TabMigration; Update-MspkiGuiMigrationPage; & $settle
    & $shot 'mig-10-choose'
    $pick = $Server
    if (-not $pick) {
        $first = @($m.Servers | Where-Object { $_.KindText -eq 'CA server' })[0]
        if ($null -eq $first) { $first = @($m.Servers)[0] }
        if ($null -ne $first) { $pick = [string]$first.Id }
    }
    if (-not $pick) { throw 'This run has no PKI server to plan for.' }
    if (-not (Select-MspkiGuiMigrationServer -Id $pick)) { throw ('The server {0} is not one of this run.' -f $pick) }
    & $shot 'mig-11-choose-server-chosen'
    # An offline root: the card for a results file made on the root itself stands under the list.
    if ($ui.MgRootCard.Visibility -eq 'Visible') { $ui.MgRootCard.BringIntoView(); & $shot 'mig-12-choose-offline-root'; $ui.MgChooseScroll.ScrollToTop() }
    if (-not (Show-MspkiGuiSnapshotMigrationPlace -Place 'TabMigration-Answer' -Server $pick)) { throw 'The plan could not be made.' }
    $v = $m.View
    $notes.Add(('Plan for {0}: {1} ({2}); {3} steps; {4} objects on the map.' -f $(if ($Server) { 'the server named' } else { 'the first CA server of the run' }), [string]$v.Verdict.Words, [string]$v.Verdict.Counts, [int]$v.Runbook.Total, @($v.Map.Nodes).Count))
    & $shot 'mig-20-answer'
    $ui.MgNeedCard.BringIntoView(); & $shot 'mig-21-answer-before-you-start'
    $ui.MgNotReadCard.BringIntoView(); & $shot 'mig-22-answer-not-read'
    $ui.MgGroups.BringIntoView(); & $shot 'mig-23-answer-findings'
    [void](Show-MspkiGuiSnapshotMigrationPlace -Place 'TabMigration-Depends'); & $shot 'mig-30-depends'
    [void](Show-MspkiGuiSnapshotMigrationPlace -Place 'TabMigration-Runbook'); & $shot 'mig-40-runbook'
    # A step with a command and values to fill in; then the cutover phase; then a step marked done (the mark is the reader's own).
    $fill = @($v.Runbook.Steps | Where-Object { $_.HasFill -and $_.HasCommand })[0]
    if ($null -ne $fill) { [void](Open-MspkiGuiMigrationStep -Number ([int]$fill.Number)); & $shot 'mig-41-runbook-fill-in' }
    $cut = @($v.Runbook.Phases | Where-Object { $_.Id -eq 'Cutover' -and -not $_.Empty })[0]
    if ($null -ne $cut) { Show-MspkiGuiMigrationPhase -Id 'Cutover'; & $shot 'mig-42-runbook-cutover' }
    if (-not $ReadOnly) {
        [void](Open-MspkiGuiMigrationStep -Number 1); Set-MspkiGuiMigrationDone -Done $true; & $shot 'mig-43-runbook-step-done'
        Set-MspkiGuiMigrationDone -Done $false
    }
    [void](Show-MspkiGuiSnapshotMigrationPlace -Place 'TabMigration-Prove'); & $shot 'mig-50-prove'
    # The Migration view: the three states, an object opened, a step that lights what it touches.
    if (-not (Show-MspkiGuiSnapshotMigrationPlace -Place 'TabMap-Migration')) { throw 'The Migration view has nothing to draw.' }
    Set-MspkiGuiMigrationMapState -State Now; & $shot 'mig-60-map-now'
    Set-MspkiGuiMigrationMapState -State During; & $shot 'mig-61-map-during'
    Set-MspkiGuiMigrationMapState -State After; & $shot 'mig-62-map-after'
    Set-MspkiGuiMigrationMapState -State During
    $seq = @($ui.MapMigSeq.Items | Where-Object { @($_.Nodes).Count -gt 0 })[0]
    if ($null -ne $seq) { $ui.MapMigSeq.SelectedItem = $seq; $ui.MapMigSeq.ScrollIntoView($seq); & $shot 'mig-63-map-step-lit' ; $ui.MapMigSeq.SelectedItem = $null }
    $node = @($ui.MapMigNodes.Items | Where-Object { $_.HasBadge })[0]; if ($null -eq $node) { $node = @($ui.MapMigNodes.Items)[0] }
    if ($null -ne $node) { [void](Select-MspkiGuiMigrationNode -Id ([string]$node.Id)); & $shot 'mig-64-map-object' }
    [void](Show-MspkiGuiSnapshotMigrationPlace -Place 'Reset')
}
finally {
    try { Clear-MspkiGuiSnapshotLayout -Window $win } catch { $null = $_ }
    try { $win.Close() } catch { $null = $_ }
    try { Stop-MspkiGuiMapWorker } catch { $null = $_ }
    try { [System.Windows.Threading.Dispatcher]::CurrentDispatcher.InvokeShutdown() } catch { $null = $_ }
}
$index = @(
    ('Planner frames rendered {0:yyyy-MM-dd HH:mm} (local time), palette {1}, {2} x {3}{4}, {5}.' -f (Get-Date), $(if ($Theme -eq 'Contrast') { 'Contrast (' + $ContrastTheme + ')' } else { $Theme }), [int]$w, [int]$h, $(if ($Scale -ne 1) { ' drawn at ' + $Scale } else { '' }), $(if ($ReadOnly) { 'results opened as a file (a plan for reading)' } else { 'results handed over as a run of the window' }))
) + @($notes) + @(('{0} frames: {1}' -f $files.Count, ((@($files | ForEach-Object { [System.IO.Path]::GetFileName($_) })) -join ', ')))
[System.IO.File]::WriteAllLines((Join-Path $outFull 'migration-frames.txt'), [string[]]$index, (New-Object System.Text.UTF8Encoding($false)))
Write-Output ('Planner frames: {0} in {1}' -f $files.Count, $outFull)
$promised = @('mig-10-choose', 'mig-11-choose-server-chosen', 'mig-20-answer', 'mig-21-answer-before-you-start', 'mig-22-answer-not-read', 'mig-23-answer-findings', 'mig-30-depends', 'mig-40-runbook', 'mig-50-prove',
    'mig-60-map-now', 'mig-61-map-during', 'mig-62-map-after')
$drawn = @($files | ForEach-Object { [System.IO.Path]::GetFileNameWithoutExtension($_) })
$missing = @($promised | Where-Object { $drawn -notcontains $_ })
if ($missing.Count -gt 0) { throw ('Frames not drawn: {0}' -f ($missing -join ', ')) }
