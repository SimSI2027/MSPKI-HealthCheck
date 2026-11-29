# Developer-only: starts the window, saves its UI Automation tree and a screenshot of each page, closes it. Used to learn the names.
param([string]$Evidence = '', [string]$Label = 'probe', [string]$OpenResults = '', [string]$Theme = 'Auto', [switch]$AllPages)
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..\..')).Path
if (-not $Evidence) { $Evidence = Join-Path $repo 'out\test-round-0' }
. (Join-Path $PSScriptRoot 'TesterUia.ps1')
Initialize-TesterSession -Repo $repo -Evidence $Evidence
Set-TesterStep $Label
try {
    [void](Start-TesterApp -Theme $Theme -OpenResults $OpenResults)
    Start-Sleep -Seconds 8
    [void](Save-TesterShot -Label 'overview')
    [void](Save-TesterTree -Label "$Label-overview")
    if ($AllPages) {
        foreach ($n in 2..9) {
            [void](Show-TesterPage -Number $n)
            Start-Sleep -Seconds 1
            [void](Save-TesterShot -Label "page$n")
            [void](Save-TesterTree -Label "$Label-page$n")
        }
    }
} finally {
    $ms = Stop-TesterApp
    Write-TesterLog "closed in $ms ms"
    Save-TesterResults -Scenario $Label
}
