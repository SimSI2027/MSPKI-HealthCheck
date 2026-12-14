<#
.SYNOPSIS
DEVELOPER-ONLY (tools\dev, never shipped, never referenced by the product). Renders the frames of "Copy fix script" that a results file
can never show (GUI-7, VERIFY-1 V1-28): the card of one script, the list to choose from when several scripts fit (owner decision D24),
the fix-script screen, and the removal confirmation locked and unlocked (D25).

.DESCRIPTION
Fix scripts are offered only for a check that the window ran live (owner decision D28), so the review set, which opens results files,
has no such frame. This tool does what tests\Gui2.FixWindow.Tests.ps1 does: it builds the example.test fixture with three findings whose
causes are stamped by the product's own writer (one repair script, one removal script with its retirement proof, one finding with two
confirmed causes), hands it to the window as a finished live run hands it over (Show-MspkiGuiRunResult, the product's one path), and
renders the frames off-screen with the window's own snapshot functions (RenderTargetBitmap, never a screen capture). Nothing is scanned,
nothing is copied to the clipboard, no script is run or saved.

The removal confirmation is that of RP-04, which the catalog offers. A frame that cannot be drawn (an entry no longer offered, a message or a
word on screen that changed) fails the run and is named: the review set must not miss one in silence.

Example names only (example.test). Everything is written under out\ (anything else is refused).

.PARAMETER Output
Folder under out\ for the frames.

.PARAMETER Theme
Light or Dark.

.PARAMETER Minimum
Render at the window's minimum size instead of -Width x -Height.

.EXAMPLE
powershell -NoProfile -STA -File tools\dev\Render-MspkiFixFrames.ps1 -Output out\review-set\fix-light-min -Minimum
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$Output,
    [ValidateSet('Light', 'Dark')][string]$Theme = 'Light',
    [ValidateRange(900, 4000)][int]$Width = 1920,
    [ValidateRange(560, 3000)][int]$Height = 1080,
    [switch]$Minimum
)
$ErrorActionPreference = 'Stop'
if ([System.Threading.Thread]::CurrentThread.GetApartmentState() -ne [System.Threading.ApartmentState]::STA) { throw 'Start this script with powershell.exe -STA (the window needs a single-threaded apartment).' }
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$repo = Split-Path (Split-Path $here)
$outRoot = [System.IO.Path]::GetFullPath((Join-Path $repo 'out')) + '\'
$outFull = [System.IO.Path]::GetFullPath($Output)
if (-not ($outFull + '\').StartsWith($outRoot, [StringComparison]::OrdinalIgnoreCase)) { throw ('The frames are written only under {0}' -f $outRoot) }
[void][System.IO.Directory]::CreateDirectory($outFull)
$module = Join-Path $repo 'src\MspkiHealthCheck.psd1'
$gui = Join-Path $repo 'src\Gui'
Import-Module $module -Force
. (Join-Path $here 'demo-site\EstateSample.ps1')

# The run: the example.test fixture as an estate, plus three findings with confirmed causes (as tests\Gui2.FixWindow.Tests.ps1 builds them).
$work = Join-Path $outFull 'run'
[void][System.IO.Directory]::CreateDirectory($work)
$doc = ConvertFrom-MspkiJson -Text ([System.IO.File]::ReadAllText((Join-Path $repo 'tests\fixtures\demo-results-v2.json'), [System.Text.Encoding]::UTF8))
$doc = Add-MspkiEstateSample -Document $doc -World Example -Folder $work -IssuedRows 100 -Certificates
$extra = & (Get-Module MspkiHealthCheck) {
    $common = @{ Sources = @('Test'); Confidence = 'Confirmed'; Stage = 'Analysis'; Evidence = @('Test data (example names).') }
    $one = New-MspkiFinding @common -Category 'CA' -Target 'Example-Sub-CA2' -RelatedCA 'Example-Sub-CA2' -Status 'Fail' -StatusCode 'SERVICE_STOPPED' -Message 'Certificate Services on sub-ca02.corp.example.test is stopped.'
    Add-MspkiConfirmedCause -Finding $one -Cause 'ca-service-stopped' -Evidence 'The state of Certificate Services was read on the CA host sub-ca02.corp.example.test in this run: Stopped.'
    $rm = New-MspkiFinding @common -Category 'Hierarchy' -Target '0A1B2C3D4E5F60718293A4B5C6D7E8F901234567' -RelatedCA 'Example Issuing CA 01' -Status 'Warning' -StatusCode 'CONFIG_MISMATCH' -Message 'A certificate with the name of Example Issuing CA 01 (valid to 2027-01-01) that the CA itself does not list is in NTAuth but not in the AIA container: a leftover of an earlier installation that is still trusted for logon.'
    $proof = Get-MspkiCaRetirementProof -Kind InstallationRetired -Subject 'Example Issuing CA 01' -CaAnswered $true -CaListsCertificate $false -InAia $false -Thumbprint '0A1B2C3D4E5F60718293A4B5C6D7E8F901234567'
    Add-MspkiConfirmedCause -Finding $rm -Cause 'ca-installation-retired' -Evidence $proof.Evidence -Proof $proof
    $two = New-MspkiFinding @common -Category 'CA' -Target 'Example-Sub-CA2' -RelatedCA 'Example-Sub-CA2' -Status 'Warning' -StatusCode 'CONFIG_MISMATCH' -Message 'Example-Sub-CA2 has two confirmed faults (test data).'
    Add-MspkiConfirmedCause -Finding $two -Cause 'ca-service-stopped' -Evidence 'The state of Certificate Services was read on the CA host in this run: Stopped.'
    Add-MspkiConfirmedCause -Finding $two -Cause 'ca-not-in-cert-publishers' -Evidence 'The direct members of the Cert Publishers group and the computer account of the CA were read in this run: the account is not among them.'
    $n = 0
    foreach ($f in @($one, $rm, $two)) { $n++; $f.Id = 'F95{0:00}' -f $n; $f | Add-Member -NotePropertyName EntityIds -NotePropertyValue @() -Force }
    [void](Set-MspkiFindingKey -Findings @($one, $rm, $two))
    @($one, $rm, $two)
}
$doc.Findings = @($doc.Findings) + @($extra)
$run = Join-Path $work 'results.json'
[System.IO.File]::WriteAllText($run, ($doc | ConvertTo-Json -Depth 40 -Compress), (New-Object System.Text.UTF8Encoding($false)))

. (Join-Path $gui 'GuiModel.ps1'); . (Join-Path $gui 'GuiView.ps1'); . (Join-Path $gui 'GuiEntity.ps1'); . (Join-Path $gui 'GuiApp.ps1'); . (Join-Path $gui 'GuiSnapshot.ps1')
Import-MspkiGuiAssembly
$win = Initialize-MspkiGuiApplication -ModulePath $module -XamlPath (Join-Path $gui 'MainWindow.xaml') -OutputPath (Join-Path $outFull 'run-out') -Theme $Theme -SnapshotMode
$files = New-Object System.Collections.Generic.List[string]
try {
    $g = $script:MspkiGui; $ui = $g.Ui
    $g.MapSync = $true
    # The window itself gets the frame's size, as the snapshot helper does: a window smaller than the frame clips its content
    # (GUI-7 finish: the 1920 x 1080 frames showed a 1360 x 860 window in the corner of the canvas).
    $winW = 1360.0; $winH = 860.0
    if (-not $Minimum) { $winW = [double]$Width; $winH = [double]$Height }
    $win.WindowStartupLocation = 'Manual'; $win.Left = -32000; $win.Top = 0; $win.Width = $winW; $win.Height = $winH; $win.Show()
    $settle = { Wait-MspkiGuiIdle -Rounds 3; Wait-MspkiGuiMapIdle -TimeoutMs 60000; Wait-MspkiGuiIdle -Rounds 3 }
    & $settle
    $w = [double]$Width; $h = [double]$Height
    if ($Minimum) { $sz = Get-MspkiGuiSnapshotMinimumSize -Window $win; $w = [double]$sz.Width; $h = [double]$sz.Height }
    Set-MspkiGuiSnapshotLayout -Window $win -Width $w -Height $h
    $d = Read-MspkiGuiResults -Path $run
    Show-MspkiGuiRunResult -Result ([pscustomobject]@{ RunInfo = $d.RunInfo; Inventory = $d.Inventory; Findings = @($d.Findings); ExitCode = $d.ExitCode; OutputFolder = (Split-Path -Parent $run); ResultsPath = $run; ReportPath = '' })
    & $settle
    # The status bar as the end of a run leaves it (the run's own completion step writes this line).
    if ($null -ne $g.Summary -and $null -ne $g.Summary.Health) { Set-MspkiGuiState -Text ('Finished: {0}' -f $g.Summary.Health.Title) -State Done }
    $shot = {
        param([string]$Name)
        & $settle
        $p = Join-Path $outFull ($Name + '.png')
        [void](Save-MspkiGuiSnapshotImage -Window $win -Path $p -Width $w -Height $h -KeepLayout)
        $files.Add($p)
    }
    $scrollToText = {
        param([string]$Text)
        $lbl = Find-MspkiGuiSnapshotVisual -Root $ui.FixCard -Test { param($v) $v -is [System.Windows.Controls.TextBlock] -and $v.Text -eq $Text }.GetNewClosure()
        if ($null -ne $lbl) { $lbl.BringIntoView(); Wait-MspkiGuiIdle -Rounds 3 }
    }
    $ids = @($g.FixMap.Keys | Sort-Object)
    $oneId = [string](@($ids | Where-Object { [int]$g.FixMap[$_] -eq 1 -and -not [bool]@($g.FixStates[$_].Views)[0].IsRemoval }) | Select-Object -First 1)
    $rmId = [string](@($ids | Where-Object { [int]$g.FixMap[$_] -eq 1 -and [bool]@($g.FixStates[$_].Views)[0].IsRemoval }) | Select-Object -First 1)
    $twoId = [string](@($ids | Where-Object { [int]$g.FixMap[$_] -gt 1 }) | Select-Object -First 1)
    & $shot 'fix-00-overview'
    Set-MspkiGuiFixFilter -On $true
    & $shot 'fix-01-findings-with-a-script'
    if ($oneId) {
        Show-MspkiGuiFinding -Id $oneId
        & $shot 'fix-10-card-one-script'
        if (Open-MspkiGuiFixFinding -FindingId $oneId) {
            & $shot 'fix-11-sheet-top'
            & $scrollToText 'Rights needed'; & $shot 'fix-12-sheet-values'
            & $scrollToText 'Run it like this'; & $shot 'fix-13-sheet-script'
            $ui.FixScroll.ScrollToEnd(); & $shot 'fix-14-sheet-end'
            [void](Close-MspkiGuiFixSheet)
        }
    }
    if ($twoId) {
        Show-MspkiGuiFinding -Id $twoId
        & $shot 'fix-20-chooser-card'
        # The second script of the list, so that both are on show.
        $secondTag = 'fix:' + [string](@($g.FixStates[$twoId].Views)[1].Id)
        $fixCard = Find-MspkiGuiSnapshotVisual -Root $ui.FindingHost -Test { param($v) $v -is [System.Windows.Controls.Button] -and [string]$v.Tag -eq $secondTag }.GetNewClosure()
        if ($null -ne $fixCard) { $fixCard.BringIntoView(); Wait-MspkiGuiIdle -Rounds 3; & $shot 'fix-21-chooser-list' }
        $second = [string](@($g.FixStates[$twoId].Views)[1].Id)
        if ($second -and (Open-MspkiGuiFixFinding -FindingId $twoId -EntryId $second)) { & $shot 'fix-22-chooser-second-script'; [void](Close-MspkiGuiFixSheet) }
    }
    if ($rmId) {
        Show-MspkiGuiFinding -Id $rmId
        & $shot 'fix-30-removal-card'
        if (Open-MspkiGuiFixFinding -FindingId $rmId) {
            & $shot 'fix-31-removal-locked'
            $ui.TxtFixConfirm.Text = 'Example Issuing CA 0'
            & $shot 'fix-32-removal-wrong-name'
            $ui.TxtFixConfirm.Text = [string]$g.FixSheet.ConfirmName
            & $shot 'fix-33-removal-confirmed'
            & $scrollToText 'Run it like this'; & $shot 'fix-34-removal-script'
            [void](Close-MspkiGuiFixSheet)
        }
    }
}
finally {
    try { Clear-MspkiGuiSnapshotLayout -Window $win } catch { $null = $_ }
    try { $win.Close() } catch { $null = $_ }
    try { [System.Windows.Threading.Dispatcher]::CurrentDispatcher.InvokeShutdown() } catch { $null = $_ }
}
$index = @(
    ('Fix-script frames rendered {0:yyyy-MM-dd HH:mm} (local time), theme {1}, {2} x {3}.' -f (Get-Date), $Theme, [int]$w, [int]$h),
    'Data: the example.test fixture with three findings whose causes were stamped by the product''s own writer; handed to the window as a finished live run.',
    ('{0} frames: {1}' -f $files.Count, ((@($files | ForEach-Object { [System.IO.Path]::GetFileName($_) })) -join ', '))
)
[System.IO.File]::WriteAllLines((Join-Path $outFull 'fix-frames.txt'), [string[]]$index, (New-Object System.Text.UTF8Encoding($false)))
Write-Output ('Fix-script frames: {0} in {1}' -f $files.Count, $outFull)
$promised = @('fix-00-overview', 'fix-01-findings-with-a-script', 'fix-10-card-one-script', 'fix-11-sheet-top', 'fix-12-sheet-values', 'fix-13-sheet-script', 'fix-14-sheet-end',
    'fix-20-chooser-card', 'fix-21-chooser-list', 'fix-22-chooser-second-script', 'fix-30-removal-card', 'fix-31-removal-locked', 'fix-32-removal-wrong-name', 'fix-33-removal-confirmed', 'fix-34-removal-script')
$drawn = @($files | ForEach-Object { [System.IO.Path]::GetFileNameWithoutExtension($_) })
$missing = @($promised | Where-Object { $drawn -notcontains $_ })
if ($missing.Count -gt 0) { throw ('Frames not drawn: {0}' -f ($missing -join ', ')) }
