<#
.SYNOPSIS
Runs the Pester suite (or part of it) in its own child process with a time limit, then checks that nothing was left running.
.DESCRIPTION
Developer and session harness (RECOVER-1, 2026-12-02). The tests run in a separate powershell.exe so that every window they create
belongs to that process: when it ends, its windows end with it. If the run passes the time limit, or this script is interrupted (Ctrl+C,
a stopped pipeline), the child and everything it started are ended (taskkill /T). Afterwards the leftover check (Get-TestLeftover in
tests\TestHelpers.ps1) looks for any process or window of the product or its tests on this desktop and fails the run if one is found.
With -CheckOnly it runs only that check (use it at the start and at the end of every session). -CloseLeftovers closes what the check
finds that belongs to tests or the product (never another program's window, such as a browser: those are reported for the owner).
-CheckOnly also reports the desktop size. A full suite refuses to start on a desktop smaller than 1920 x 1080 (LAB-5): one line, exit
code 4, no test run. Exit codes: 0 passed and clean, 1 failures, 2 time limit, 3 leftovers, 4 refused (desktop too small, or no git).

Git: the release and history tests need git. The harness looks for it on the path and in its usual places (Git for Windows, a portable
copy in a "tools" folder beside the repository) and puts the folder it found on the path of the test process. A full suite without git,
or with a git that cannot read this repository, is refused within seconds: one line, exit code 4, no test run. -CheckOnly says where git is.
Needs Pester 5.7.1 on the developer machine only; the product itself has no dependency on it.
.EXAMPLE
powershell.exe -NoProfile -File .\tests\Invoke-MspkiTestSuite.ps1 -ResultFile C:\temp\suite.txt
.EXAMPLE
powershell.exe -NoProfile -File .\tests\Invoke-MspkiTestSuite.ps1 -CheckOnly -CloseLeftovers
#>
[CmdletBinding()]
param(
    # Test files or folders (default: the whole tests folder). One string with commas is split (powershell.exe -File passes one string).
    [string[]]$Path = @(),
    [ValidateRange(1, 600)][int]$TimeoutMinutes = 90,
    # Where the one-line summary and the failures are written (default: next to the run, under out\).
    [string]$ResultFile = '',
    [switch]$CheckOnly,
    [switch]$CloseLeftovers,
    # For the harness's own tests only (tests\Lab5.Harness.Tests.ps1): use this size, e.g. 1366x768, instead of measuring the desktop.
    [ValidatePattern('^\d+x\d+$')][string]$AssumeDesktopSize = '',
    # For the harness's own tests only (tests\Gui10.HarnessGit.Tests.ps1): look for git in these folders instead of its usual places.
    [string[]]$AssumeGitPlaces = @(),
    # Internal: the child process that runs Pester.
    [switch]$Child
)
$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
$Path = @($Path | ForEach-Object { $_ -split ',' } | Where-Object { $_ })
if ($Path.Count -eq 0) { $Path = @(Join-Path $repo 'tests') }
if (-not $ResultFile) { $ResultFile = Join-Path $repo ('out\test-suite\suite-{0:yyyyMMdd-HHmmss}.txt' -f (Get-Date)) }

if ($Child) {
    # Tests run with PowerShell's default preference, as in an ordinary window: under 'Stop' a test that captures a native program's
    # stderr (2>&1) gets a terminating error instead of the text (RECOVER-1 B5: two review-set tests failed that way).
    $ErrorActionPreference = 'Continue'
    Set-Location -LiteralPath $repo
    Import-Module Pester -RequiredVersion 5.7.1
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $cfg = New-PesterConfiguration
    $cfg.Run.Path = $Path; $cfg.Run.PassThru = $true; $cfg.Output.Verbosity = 'None'
    $r = Invoke-Pester -Configuration $cfg
    $lines = New-Object System.Collections.ArrayList
    [void]$lines.Add(('Suite: run {0}, passed {1}, failed {2}, skipped {3}, {4} min {5} s' -f $r.TotalCount, $r.PassedCount, $r.FailedCount, $r.SkippedCount, [int][Math]::Floor($sw.Elapsed.TotalMinutes), [int]($sw.Elapsed.TotalSeconds % 60)))
    foreach ($f in @($r.Failed)) { [void]$lines.Add(('FAIL {0} :: {1}' -f $f.ExpandedPath, ((($f.ErrorRecord | Select-Object -First 1).Exception.Message -split "`n")[0]))) }
    foreach ($c in @($r.Containers | Where-Object { $_.Result -eq 'Failed' -and $_.ErrorRecord })) { [void]$lines.Add(('FAIL (container) {0} :: {1}' -f $c.Item, (($c.ErrorRecord | Select-Object -First 1).Exception.Message -split "`n")[0])) }
    [System.IO.File]::WriteAllLines($ResultFile, [string[]]$lines.ToArray(), (New-Object System.Text.UTF8Encoding($false)))
    if ($r.FailedCount -gt 0 -or $r.Result -ne 'Passed') { exit 1 }
    exit 0
}

. (Join-Path $PSScriptRoot 'TestHelpers.ps1')
$code = 0
# LAB-5 step 0: the desktop size. The wide-screen GUI checks size their window to 1920 x 1080 and Windows limits a window to the desktop,
# so a FULL suite on a smaller desktop would report failures that come from the environment (FIX-8 section 7). It refuses to start
# instead: one line, exit code 4, no test run (nothing counted as failed). A partial run (-Path naming files) is never refused.
if ($AssumeDesktopSize) { $wh = $AssumeDesktopSize -split 'x'; $desk = [pscustomobject]@{ Width = [int]$wh[0]; Height = [int]$wh[1] } }
else { $desk = Get-TestDesktopSize }
$deskOk = Test-TestDesktopLargeEnough -Width $desk.Width -Height $desk.Height
if ($CheckOnly) {
    $verdict = 'too small for a full suite (needs at least 1920 x 1080)'; if ($deskOk) { $verdict = 'large enough for a full suite' }
    Write-Output ('Desktop: {0} x {1} ({2}).' -f $desk.Width, $desk.Height, $verdict)
}
elseif (-not $deskOk -and (Test-TestFullSuitePath -Path $Path -TestsFolder $PSScriptRoot)) {
    Write-Output ('Full suite refused: the desktop is {0} x {1}; the wide-screen GUI checks need at least 1920 x 1080. No test was run (nothing failed); enlarge the desktop and start again.' -f $desk.Width, $desk.Height)
    exit 4
}
# Git: the release and history tests need it. Several sessions started a full suite from a shell without git and learned it an hour later.
# The harness looks on the path and in git's usual places, puts the folder it found on the path of the test process (this process only;
# nothing on the computer is changed), and refuses a FULL suite within seconds when there is no git or git cannot read this repository.
$gitPlaces = @(Get-TestGitPlace -RepoRoot $repo)
$AssumeGitPlaces = @($AssumeGitPlaces | ForEach-Object { $_ -split ',' } | Where-Object { $_ })
if ($AssumeGitPlaces.Count -gt 0) { $gitPlaces = $AssumeGitPlaces }
$git = Find-TestGit -Places $gitPlaces
$gitProblem = ''
function Invoke-HarnessGit {
    # Starts git with a time limit and returns its exit code and the first line of what it said. Read-only questions only.
    param([string]$Exe, [string]$Arguments)
    $gi = New-Object System.Diagnostics.ProcessStartInfo
    $gi.FileName = $Exe; $gi.Arguments = $Arguments; $gi.UseShellExecute = $false; $gi.CreateNoWindow = $true
    $gi.RedirectStandardOutput = $true; $gi.RedirectStandardError = $true
    $gp = [System.Diagnostics.Process]::Start($gi)
    $errTask = $gp.StandardError.ReadToEndAsync(); $outTask = $gp.StandardOutput.ReadToEndAsync()
    if (-not $gp.WaitForExit(15000)) { try { $gp.Kill() } catch { }; return [pscustomobject]@{ Code = -1; Said = 'git did not answer within 15 seconds' } }
    $said = @(("$($errTask.Result)`n$($outTask.Result)") -split "`r?`n" | Where-Object { $_.Trim() }) | Select-Object -First 1
    return [pscustomobject]@{ Code = $gp.ExitCode; Said = "$said" }
}
if ($git) {
    if (-not $git.OnPath) { $env:PATH = $git.Folder + ';' + $env:PATH }
    if (Test-Path -LiteralPath (Join-Path $repo '.git')) {
        $gitExe = Join-Path $git.Folder 'git.exe'
        $ask = Invoke-HarnessGit -Exe $gitExe -Arguments ('-C "{0}" rev-parse --is-inside-work-tree' -f $repo)
        if ($ask.Code -ne 0 -and $ask.Said -match 'dubious ownership|safe\.directory' -and -not $env:GIT_CONFIG_COUNT) {
            # The folder belongs to another account. Trust it for this process and the test process only (no git configuration is written).
            $env:GIT_CONFIG_COUNT = '1'; $env:GIT_CONFIG_KEY_0 = 'safe.directory'; $env:GIT_CONFIG_VALUE_0 = ($repo -replace '\\', '/')
            $ask = Invoke-HarnessGit -Exe $gitExe -Arguments ('-C "{0}" rev-parse --is-inside-work-tree' -f $repo)
        }
        if ($ask.Code -ne 0) { $gitProblem = $ask.Said }
    }
}
$fullSuite = Test-TestFullSuitePath -Path $Path -TestsFolder $PSScriptRoot
if ($CheckOnly) {
    if (-not $git) { Write-Output ('Git: not found on the path or in its usual places ({0}). A full suite needs it and will refuse to start.' -f ($gitPlaces -join '; ')) }
    elseif ($gitProblem) { Write-Output ('Git: found in {0}, but it cannot read this repository: {1}' -f $git.Folder, $gitProblem) }
    elseif ($git.OnPath) { Write-Output ('Git: on the path ({0}).' -f $git.Folder) }
    else { Write-Output ('Git: found in {0} (not on the path; a run puts it on the path of its test process).' -f $git.Folder) }
}
elseif (-not $git) {
    if ($fullSuite) {
        Write-Output ('Full suite refused: git was not found on the path or in its usual places ({0}). The release and history tests need it. No test was run (nothing failed); put git on the path and start again.' -f ($gitPlaces -join '; '))
        exit 4
    }
}
elseif ($gitProblem) {
    if ($fullSuite) {
        Write-Output ('Full suite refused: git was found in {0}, but it cannot read this repository: {1} No test was run (nothing failed); repair that and start again.' -f $git.Folder, $gitProblem)
        exit 4
    }
}
elseif (-not $git.OnPath) { Write-Output ('Git: found in {0}; it is on the path of the test process for this run.' -f $git.Folder) }
if (-not $CheckOnly) {
    [void][System.IO.Directory]::CreateDirectory((Split-Path -Parent $ResultFile))
    if (Test-Path -LiteralPath $ResultFile) { Remove-Item -LiteralPath $ResultFile -Force }
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $psi.Arguments = ('-NoProfile -NonInteractive -File "{0}" -Child -Path "{1}" -ResultFile "{2}"' -f $PSCommandPath, ($Path -join ','), $ResultFile)
    $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $proc = [System.Diagnostics.Process]::Start($psi)
    $ended = $false
    try {
        $ended = $proc.WaitForExit($TimeoutMinutes * 60000)
        if ($ended) { $proc.WaitForExit() }
    }
    finally {
        # Time limit passed or this script was interrupted: end the test process and everything it started.
        if (-not $proc.HasExited) {
            & (Join-Path $env:SystemRoot 'System32\taskkill.exe') /PID $proc.Id /T /F | Out-Null
            Write-Output ('The test process did not finish within {0} min (or this run was interrupted): it and its child processes were ended.' -f $TimeoutMinutes)
        }
    }
    if (-not $ended) { $code = 2 }
    elseif ($proc.ExitCode -ne 0) { $code = 1 }
    if (Test-Path -LiteralPath $ResultFile) { Get-Content -LiteralPath $ResultFile -Encoding UTF8 | Write-Output }
    else { Write-Output 'No result file: the test process ended before it wrote one.'; if ($code -eq 0) { $code = 1 } }
    Write-Output ('Elapsed {0} min {1} s' -f [int][Math]::Floor($sw.Elapsed.TotalMinutes), [int]($sw.Elapsed.TotalSeconds % 60))
}

# The leftover check: nothing of the product or its tests may be running or on the desktop now.
$left = @()
$sw2 = [System.Diagnostics.Stopwatch]::StartNew()
do { $left = @(Get-TestLeftover); if ($left.Count -eq 0) { break }; Start-Sleep -Milliseconds 500 } while ($sw2.Elapsed.TotalSeconds -lt 10)
if ($left.Count -eq 0) { Write-Output 'Leftover check: clean (no process or window of the product or its tests).' }
else {
    Write-Output ('Leftover check: {0} found' -f $left.Count)
    $left | ForEach-Object { Write-Output ('  ' + $_.What) }
    if ($CloseLeftovers) {
        Close-TestLeftover -Leftover $left | ForEach-Object { Write-Output ('  ' + $_) }
        Start-Sleep -Seconds 2
        $after = @(Get-TestLeftover)
        Write-Output ('Leftover check after closing: {0} left' -f $after.Count)
        $after | ForEach-Object { Write-Output ('  still there (close by hand, docs\TESTING.md): ' + $_.What) }
        if ($after.Count -gt 0 -and $code -eq 0) { $code = 3 }
    }
    elseif ($code -eq 0) { $code = 3 }
}
exit $code
