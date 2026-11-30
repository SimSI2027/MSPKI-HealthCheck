# FIX-1 item 3.1 (AUDIT-5 A5-07, test round 0B PR-1): every count of "what was checked" comes from the coverage model. The lab shape:
# the Overview said "13 of 19 checks ran" and, in the same box, "4 checks could not run": the second number counted findings, not checks.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    foreach ($f in 'GuiModel.ps1', 'GuiView.ps1', 'GuiEntity.ps1', 'GuiMission.ps1', 'GuiLifecycle.ps1', 'GuiSummary.ps1', 'GuiHistory.ps1') { . (Join-Path $script:RepoRoot ('src\Gui\' + $f)) }
    . (Join-Path $PSScriptRoot 'Batch2Fixture.ps1')
    $script:LabScore = {
        $f = & $script:LabFindings
        $cov = & $script:Cov $f
        [pscustomobject]@{ Findings = $f; Coverage = $cov; Score = (Get-MspkiGuiHealthScore -Findings $f -Coverage $cov) }
    }
}

Describe 'Item 3.1 (A5-07): one set of numbers for what was checked' {
    It 'the note under the score gives the coverage model''s numbers, not a count of skipped findings' {
        $r = & $script:LabScore
        $ran = [int]$r.Coverage.ChecksRan; $total = [int]$r.Coverage.ChecksTotal
        $total | Should -BeGreaterThan $ran
        $skipped = @($r.Findings | Where-Object { $_.Status -in @('Skipped', 'Error') }).Count
        $skipped | Should -Not -Be ($total - $ran) -Because 'the fixture must have the two numbers differ, as in the lab'
        $r.Score.PartialText | Should -Match ('{0} of {1} checks ran' -f $ran, $total)
        $r.Score.PartialText | Should -Not -Match ('\b{0} checks? could not run' -f $skipped)
    }

    It 'no area line counts "not checked" findings beside the coverage model''s "n of m checks ran"' {
        $r = & $script:LabScore
        foreach ($a in $r.Score.Areas) { $a.Detail | Should -Not -Match '\d+ not checked' -Because $a.Name }
    }

    It 'the executive summary carries no second count' {
        $r = & $script:LabScore
        $html = ConvertTo-MspkiGuiExecutiveSummaryHtml -Score $r.Score -Actions (Get-MspkiGuiNextAction -Findings $r.Findings) -Findings $r.Findings -RunCoverage $r.Coverage
        $html | Should -Match ('{0} of {1} checks ran' -f [int]$r.Coverage.ChecksRan, [int]$r.Coverage.ChecksTotal)
        $html | Should -Not -Match '\d+ checks? could not run'
        $html | Should -Not -Match '\d+ not checked'
    }

    It 'the History row says how many checks ran, from the same model' {
        $d = [pscustomobject]@{ ResultsPath = 'C:\out\r\results.json'; Graph = $null; Findings = @(& $script:LabFindings); Inventory = (& $script:Inv)
            RunInfo = ((& $script:RunInfo) | Add-Member -NotePropertyName StartedUtc -NotePropertyValue '2026-11-29T22:51:00Z' -PassThru | Add-Member -NotePropertyName Forest -NotePropertyValue 'corp.example.test' -PassThru) }
        $sum = Get-MspkiGuiRunSummary -Path 'C:\out\r\results.json' -Data $d
        $cov = & $script:Cov (& $script:LabFindings)
        $row = @((Get-MspkiGuiHistoryRow -Runs @($sum) -Forest 'corp.example.test').Rows)[0]
        $row.Counts | Should -Match ('{0} of {1} checks ran' -f [int]$cov.ChecksRan, [int]$cov.ChecksTotal)
        $row.Counts | Should -Not -Match '\d+ not checked'
    }
}
