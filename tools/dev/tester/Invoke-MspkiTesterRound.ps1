<#
.SYNOPSIS
Developer-only automated tester (test round 0): drives the real MSPKI Health Check window through TESTING.md steps.

.DESCRIPTION
Starts the window as a normal user would (Windows PowerShell 5.1, STA) with its output under out\test-round-0\runs, runs the chosen step
scenarios in one window session, closes the window and appends checks, timings and accessibility notes to the evidence pack
(out\test-round-0, never committed: it holds real names). Never referenced by src\ or the entry scripts; never shipped.
Run it with: powershell.exe -NoProfile -STA -File tools\dev\tester\Invoke-MspkiTesterRound.ps1 -Steps 0,1,2
#>
param(
    [string[]]$Steps = @('0', '1', '2'),
    [ValidateSet('Auto', 'Light', 'Dark')][string]$Theme = 'Auto',
    [string]$Scenario = '',
    [string]$OpenResults = '',
    [string]$Evidence = ''
)
$ErrorActionPreference = 'Continue'
$Steps = @($Steps | ForEach-Object { $_ -split ',' } | ForEach-Object { $_.Trim() } | Where-Object { $_ })
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..\..')).Path
if (-not $Evidence) { $Evidence = Join-Path $repo 'out\test-round-0' }
if (-not $Scenario) { $Scenario = 'steps-' + ($Steps -join '-') + $(if ($Theme -ne 'Auto') { "-$Theme" } else { '' }) }
. (Join-Path $PSScriptRoot 'TesterUia.ps1')
. (Join-Path $PSScriptRoot 'TesterSteps.ps1')
. (Join-Path $PSScriptRoot 'TesterSteps2.ps1')
foreach ($extra in @(Get-ChildItem -LiteralPath $PSScriptRoot -Filter 'TesterSteps*.ps1' | Where-Object { $_.Name -match '^TesterSteps[3-9].ps1$' })) { . $extra.FullName }
Initialize-TesterSession -Repo $repo -Evidence $Evidence
$script:TesterState.ShotCount = @(Get-ChildItem -LiteralPath (Join-Path $Evidence 'shots') -Filter *.png -ErrorAction SilentlyContinue).Count
Set-TesterStep "start $Scenario"
$all = @{}
try {
    [void](Start-TesterApp -Theme $Theme -OpenResults $OpenResults)
    foreach ($s in $Steps) {
        $fn = "Invoke-TesterStep$($s -replace '[^\w]', '')"
        if (-not (Get-Command $fn -ErrorAction SilentlyContinue)) { Write-TesterLog "No scenario $fn"; continue }
        try { $all[$s] = & $fn }
        catch { Write-TesterLog ("HARNESS ERROR in step {0}: {1} at {2}" -f $s, $_.Exception.Message, $_.InvocationInfo.PositionMessage) }
        if ($script:TesterState.Process.HasExited) { Write-TesterLog 'The window process has ended'; break }
    }
} catch {
    Write-TesterLog ("HARNESS ERROR: {0}" -f $_.Exception.Message)
} finally {
    Set-TesterStep "end $Scenario"
    $ms = Stop-TesterApp
    Add-TesterTiming -What 'Window close (X until the process ended)' -Ms $ms
    Save-TesterResults -Scenario $Scenario
    Write-TesterLog "Scenario $Scenario done"
}
