<#
.SYNOPSIS
DEVELOPER-ONLY (tools\dev, never shipped, never referenced by the product). Renders, in one call, the frame set an honest GUI review
needs (FIX-3 C1, REVIEW-GUI-1 recommendation 7): a normal-user run, an administrator run, the simulator's estate sample, and every
state of the issued-certificates view.

.DESCRIPTION
Sets rendered, each in the light and dark theme, at the window's minimum size and at 1920 x 1080, with the window's own snapshot mode
(Start-MspkiHealthCheckGui.ps1 -Snapshot, RenderTargetBitmap, never a screen capture):
  user        the normal-user run given with -UserResults (results.json says IsAdmin false; checked)
  admin       the administrator run given with -AdminResults (IsAdmin true; checked)
  sample      the simulator's two-hierarchy estate sample, issued certificates read (the "populated" state)
  certs       (GUI-7) a derived sample with a watch-list, certificates of this computer and a finding confirmed through a listed
              address; only the frames of the screens that need them are kept (10, 11, 20, 25h, 49*, 9x)
  issued-notrequested, issued-componentmissing, issued-denied, issued-capped, issued-partial
              the same sample with the issued-certificates view in that state (only the "CAs and templates" frames are kept)
  fix         (GUI-7, VERIFY-1 V1-28) the frames of "Copy fix script" that a results file can never show: one script, the list to choose
              from, the screen, the removal confirmation (tools\dev\Render-MspkiFixFrames.ps1; a staged live run, example names)
  scaled      (GUI-7 Priority 4) the user, admin and sample sets once more in the light theme at the sizes a 1920 x 1080 screen has
              at 125 % and 150 % scaling (1536 x 864 drawn at 1.25, 1280 x 720 drawn at 1.5): <set>-light-s125 and <set>-light-s150;
              (GUI-8) and as a maximised window at 150 % with the taskbar on show (1280 x 672 drawn at 1.5): <set>-light-w150
Every full set ends with the high-contrast frames (90 to 96: the palette of Windows system colours as this computer has them).
Every full set holds the Quantum Readiness page (GUI-8): frames 38 to 38i, and 95 and 96 in high contrast.
Since GUI-9 every full set also holds 94a and 94b (the two legends in high contrast) and, for each of the four contrast themes Windows
ships, 97 (a selected Findings row) and 98 (a selected Hierarchy row), drawn with that theme's own colours.
Samples are generated with tools\dev\demo-site\New-MspkiEstateSample.ps1 (fictional demo-world names). The two lab runs can hold real
names, so everything is written under out\ (anything else is refused) and never committed. An index (review-set.txt) names the commit
and the size of the desktop (GUI-9), and lists each set, its frame count, the time it took and any set that failed; the call fails when
a set rendered no frames.

.PARAMETER UserResults
results.json of a run made by a normal domain user (the owner makes it from a standard-account window; never simulated).

.PARAMETER AdminResults
results.json of a run made by an administrator.

.PARAMETER Output
Folder under out\ for the set (default out\review-set\<yyyyMMdd-HHmmss>).

.PARAMETER Quick
Light theme at the minimum size only (for a quick look while working; a review round renders the full set).

.EXAMPLE
powershell -NoProfile -File tools\dev\Render-MspkiReviewSet.ps1 -UserResults out\std\results.json -AdminResults out\admin\results.json
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$UserResults,
    [Parameter(Mandatory = $true)][string]$AdminResults,
    [string]$Output = '',
    [switch]$Quick
)
$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$repo = Split-Path (Split-Path $here)
$outRoot = [System.IO.Path]::GetFullPath((Join-Path $repo 'out')) + '\'
if (-not $Output) { $Output = Join-Path $repo ('out\review-set\{0:yyyyMMdd-HHmmss}' -f (Get-Date)) }
$outFull = [System.IO.Path]::GetFullPath($Output)
if (-not ($outFull + '\').StartsWith($outRoot, [StringComparison]::OrdinalIgnoreCase)) { throw ('The review set is written only under {0}' -f $outRoot) }

# The two runs must be what they say they are (a normal user is never simulated: CLAUDE.md D5).
Import-Module (Join-Path $repo 'src\MspkiHealthCheck.psd1') -Force
$isAdmin = {
    param([string]$Path)
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { throw ('Results file not found: {0}' -f $Path) }
    $d = ConvertFrom-MspkiJson -Text ([System.IO.File]::ReadAllText((Resolve-Path -LiteralPath $Path).Path, [System.Text.Encoding]::UTF8))
    if ($null -eq $d.RunInfo -or $null -eq $d.RunInfo.PSObject.Properties['IsAdmin']) { throw ('{0} has no RunInfo.IsAdmin' -f $Path) }
    return [bool]$d.RunInfo.IsAdmin
}
if (& $isAdmin $UserResults) { throw ('-UserResults is an administrator run (RunInfo.IsAdmin is true): {0}' -f $UserResults) }
if (-not (& $isAdmin $AdminResults)) { throw ('-AdminResults is not an administrator run (RunInfo.IsAdmin is false): {0}' -f $AdminResults) }
[void][System.IO.Directory]::CreateDirectory($outFull)

# The samples: the populated one first (it runs the simulator once), then each issued state from the same base run.
$samples = Join-Path $outFull 'samples'
$estate = Join-Path $here 'demo-site\New-MspkiEstateSample.ps1'
$sets = New-Object System.Collections.ArrayList
[void]$sets.Add([pscustomobject]@{ Name = 'user'; File = (Resolve-Path -LiteralPath $UserResults).Path; PkiOnly = $false; Keep = '' })
[void]$sets.Add([pscustomobject]@{ Name = 'admin'; File = (Resolve-Path -LiteralPath $AdminResults).Path; PkiOnly = $false; Keep = '' })
$first = @(& $estate -Output $samples -Name 'sample' -IssuedState Read)
# (FINISH-1: since FIX-5 D1 the populated sample is an engine run and the generator prints a sentence, not a path; it writes
# <samples>\sample\results.json. The base run for the issued states is made by the first state's call, then reused.)
$sampleFile = Join-Path (Join-Path $samples 'sample') 'results.json'
if (-not (Test-Path -LiteralPath $sampleFile -PathType Leaf)) { throw ('The estate sample was not written: {0}' -f $sampleFile) }
[void]$sets.Add([pscustomobject]@{ Name = 'sample'; File = $sampleFile; PkiOnly = $false; Keep = '' })
$base = ''
foreach ($st in 'NotRequested', 'ComponentMissing', 'Denied', 'Capped', 'Partial') {
    $n = 'issued-' + $st.ToLowerInvariant()
    $rows = $(if ($st -eq 'Capped') { 200 } else { 1800 })
    if ($base) { $null = @(& $estate -Output $samples -Name $n -BaseResults $base -IssuedState $st -IssuedRows $rows) }
    else {
        $null = @(& $estate -Output $samples -Name $n -IssuedState $st -IssuedRows $rows)
        $base = @(Get-ChildItem -LiteralPath (Join-Path $samples 'base') -Recurse -Filter 'results.json' | Select-Object -First 1)[0].FullName
    }
    $stateFile = Join-Path (Join-Path $samples $n) 'results.json'
    if (-not (Test-Path -LiteralPath $stateFile -PathType Leaf)) { throw ('The sample {0} was not written: {1}' -f $n, $stateFile) }
    # An issued-state set keeps only the frames of the "CAs and templates" page (the rest equals the populated sample).
    [void]$sets.Add([pscustomobject]@{ Name = $n; File = $stateFile; PkiOnly = $true; Keep = '^4[5-8]' })
}
# GUI-7 Priority 3: the screens that need a watch-list, certificates of this computer and a finding confirmed through an address the
# user listed. The engine sample has none of them, so one more DERIVED sample carries them (EstateSample.ps1 -Certificates). Kept: the
# Overview and Findings (the read-only bar), the D34 card, the two new views and the three sheets, and the high-contrast frames.
$null = @(& $estate -Output $samples -Name 'certs' -BaseResults $base -IssuedRows 200)
$certsFile = Join-Path (Join-Path $samples 'certs') 'results.json'
if (-not (Test-Path -LiteralPath $certsFile -PathType Leaf)) { throw ('The sample certs was not written: {0}' -f $certsFile) }
[void]$sets.Add([pscustomobject]@{ Name = 'certs'; File = $certsFile; PkiOnly = $false; Keep = '^(10|11|20|25h|49|9\d)' })

$themes = $(if ($Quick) { @('Light') } else { @('Light', 'Dark') })
$sizes = $(if ($Quick) { @('min') } else { @('min', 'fhd') })
$index = New-Object System.Collections.ArrayList
[void]$index.Add(('Review set rendered {0:yyyy-MM-dd HH:mm} (local time) from commit {1}' -f (Get-Date), $(try { (& git -C $repo rev-parse --short HEAD 2>$null) } catch { 'unknown' })))
# GUI-9: the index also says how large the desktop was, as the test harness measures it (Windows limits a window to the desktop, so a
# set rendered on a small desktop is not the same set). The harness's check only looks; it runs no test.
$desk = @(& powershell.exe -NoProfile -File (Join-Path $repo 'tests\Invoke-MspkiTestSuite.ps1') -CheckOnly | Where-Object { [string]$_ -like 'Desktop:*' } | Select-Object -First 1)
[void]$index.Add($(if ($desk.Count -gt 0) { [string]$desk[0] } else { 'Desktop: not measured' }))
$failed = 0
foreach ($s in $sets) {
    foreach ($theme in $themes) {
        foreach ($size in $sizes) {
            $dest = Join-Path $outFull ('{0}-{1}-{2}' -f $s.Name, $theme.ToLowerInvariant(), $size)
            $a = @('-NoProfile', '-STA', '-File', (Join-Path $repo 'Start-MspkiHealthCheckGui.ps1'), '-Snapshot', $dest, '-ResultsFile', $s.File, '-Theme', $theme)
            if ($size -eq 'min') { $a += '-SnapshotMinimum' } else { $a += @('-SnapshotWidth', '1920', '-SnapshotHeight', '1080') }
            $sw = [System.Diagnostics.Stopwatch]::StartNew()
            $p = Start-Process -FilePath 'powershell.exe' -ArgumentList $a -Wait -PassThru -NoNewWindow -RedirectStandardOutput ($dest + '.out.txt') -RedirectStandardError ($dest + '.err.txt')
            if ($s.Keep -and (Test-Path -LiteralPath $dest)) { Get-ChildItem -LiteralPath $dest -Filter '*.png' | Where-Object { $_.Name -notmatch $s.Keep } | Remove-Item -Force }
            $count = @(Get-ChildItem -LiteralPath $dest -Filter '*.png' -ErrorAction SilentlyContinue).Count
            if ($count -eq 0 -or $p.ExitCode -ne 0) { $failed++ }
            [void]$index.Add(('{0,-26} {1,-5} {2,-3}  exit {3}  {4,3} frames  {5,4:N0} s{6}' -f $s.Name, $theme, $size, $p.ExitCode, $count, $sw.Elapsed.TotalSeconds, $(if ($count -eq 0) { '  NO FRAMES' } else { '' })))
            Write-Output $index[$index.Count - 1]
        }
    }
}
# GUI-7 Priority 4: the same window as a 1920 x 1080 screen shows it at 125 % and 150 % scaling (fewer pixels to lay out in, each drawn larger).
if (-not $Quick) {
    foreach ($s in @($sets | Where-Object { -not $_.PkiOnly })) {
        foreach ($sc in @(@('s125', '1536', '864', '1.25'), @('s150', '1280', '720', '1.5'), @('w150', '1280', '672', '1.5'))) {
            $dest = Join-Path $outFull ('{0}-light-{1}' -f $s.Name, $sc[0])
            $a = @('-NoProfile', '-STA', '-File', (Join-Path $repo 'Start-MspkiHealthCheckGui.ps1'), '-Snapshot', $dest, '-ResultsFile', $s.File, '-Theme', 'Light', '-SnapshotWidth', $sc[1], '-SnapshotHeight', $sc[2], '-SnapshotScale', $sc[3])
            $sw = [System.Diagnostics.Stopwatch]::StartNew()
            $p = Start-Process -FilePath 'powershell.exe' -ArgumentList $a -Wait -PassThru -NoNewWindow -RedirectStandardOutput ($dest + '.out.txt') -RedirectStandardError ($dest + '.err.txt')
            if ($s.Keep -and (Test-Path -LiteralPath $dest)) { Get-ChildItem -LiteralPath $dest -Filter '*.png' | Where-Object { $_.Name -notmatch $s.Keep } | Remove-Item -Force }
            $count = @(Get-ChildItem -LiteralPath $dest -Filter '*.png' -ErrorAction SilentlyContinue).Count
            if ($count -eq 0 -or $p.ExitCode -ne 0) { $failed++ }
            [void]$index.Add(('{0,-26} {1,-5} {2,-4} exit {3}  {4,3} frames  {5,4:N0} s{6}' -f $s.Name, 'Light', $sc[0], $p.ExitCode, $count, $sw.Elapsed.TotalSeconds, $(if ($count -eq 0) { '  NO FRAMES' } else { '' })))
            Write-Output $index[$index.Count - 1]
        }
    }
}
# GUI-7 (VERIFY-1 V1-28): the frames a results file can never show (owner decision D28): the card of one fix script, the list to choose
# from, the fix-script screen and the removal confirmation, from a staged live run of the example.test fixture (Render-MspkiFixFrames.ps1).
foreach ($theme in $themes) {
    foreach ($size in $sizes) {
        $dest = Join-Path $outFull ('fix-{0}-{1}' -f $theme.ToLowerInvariant(), $size)
        $a = @('-NoProfile', '-STA', '-File', (Join-Path $here 'Render-MspkiFixFrames.ps1'), '-Output', $dest, '-Theme', $theme)
        if ($size -eq 'min') { $a += '-Minimum' }
        $sw = [System.Diagnostics.Stopwatch]::StartNew()
        $p = Start-Process -FilePath 'powershell.exe' -ArgumentList $a -Wait -PassThru -NoNewWindow -RedirectStandardOutput ($dest + '.out.txt') -RedirectStandardError ($dest + '.err.txt')
        $count = @(Get-ChildItem -LiteralPath $dest -Filter '*.png' -ErrorAction SilentlyContinue).Count
        if ($count -eq 0 -or $p.ExitCode -ne 0) { $failed++ }
        [void]$index.Add(('{0,-26} {1,-5} {2,-3}  exit {3}  {4,3} frames  {5,4:N0} s{6}' -f 'fix (staged live run)', $theme, $size, $p.ExitCode, $count, $sw.Elapsed.TotalSeconds, $(if ($count -eq 0) { '  NO FRAMES' } else { '' })))
        Write-Output $index[$index.Count - 1]
    }
}
[System.IO.File]::WriteAllLines((Join-Path $outFull 'review-set.txt'), [string[]]$index.ToArray(), (New-Object System.Text.UTF8Encoding($false)))
Write-Output ('Review set: {0}' -f $outFull)
if ($failed -gt 0) { throw ('{0} set(s) rendered no frames or failed; see review-set.txt' -f $failed) }
