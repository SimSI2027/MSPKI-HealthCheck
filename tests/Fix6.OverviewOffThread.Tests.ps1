# FIX-6 D5 (ROADMAP "FINISH-1 follow-ups", responsiveness): the Overview's computation (graph index, summary, score, actions) is pure and
# runs in the window's background worker; the window only applies the answer. This file holds the pure half; the window half is measured
# in tests/Finish1.StageTimes.Tests.ps1 (the synchronous part of a deferred show is under the 50 ms rule now).

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    foreach ($f in 'GuiModel.ps1', 'GuiView.ps1', 'GuiMap.ps1', 'GuiLifecycle.ps1', 'GuiMission.ps1', 'GuiHistory.ps1', 'GuiPalette.ps1', 'GuiPki.ps1', 'GuiFix.ps1', 'GuiEntity.ps1') { . (Join-Path $script:RepoRoot ('src\Gui\' + $f)) }
    . (Join-Path $PSScriptRoot 'GuiMapFixture.ps1')
    $doc = New-MspkiTestLargeResults -CaCount 6 -EndpointCount 24 -ObjectCount 40 -WithUnreadCa
    $script:Data = [pscustomobject]@{ RunInfo = $doc.RunInfo; Inventory = $doc.Inventory; Findings = @($doc.Findings); ExitCode = 1; Graph = $doc.Graph; Coverage = $null; ResultsPath = ''; OutputFolder = ''; ReportPath = ''; LogPath = '' }
}

Describe 'D5: the Overview is worked out by the background worker' {
    It 'the worker''s job gives the index, the summary with each CA card''s link, and the mission data, with no window object' {
        $r = Invoke-MspkiGuiStageJob -Request @{ Kind = 'Stage'; Gen = 3; Options = @{ Stage = 'Overview'; ShowGen = 7; Data = $script:Data } }
        $r.Stage | Should -Be 'Overview'
        $r.ShowGen | Should -Be 7
        $r.Index | Should -Not -BeNullOrEmpty
        $r.Summary.Health.Title | Should -Not -BeNullOrEmpty
        @($r.Summary.CAs).Count | Should -BeGreaterThan 0
        @($r.Summary.CAs | Where-Object { $null -eq $_.PSObject.Properties['Tag'] }).Count | Should -Be 0
        $r.Mission.Score | Should -Not -BeNullOrEmpty
        $r.Mission.Actions | Should -Not -BeNullOrEmpty
        $r.Mission.Status.Count | Should -BeGreaterThan 0
        $r.Mission.HasMap | Should -BeTrue
        $r.Mission.MapSubtitle | Should -Not -BeNullOrEmpty
    }
    It 'gives the same score and actions as the window''s own computation' {
        $m = Get-MspkiGuiMissionData -Data $script:Data -Index (New-MspkiGuiGraphIndex -Graph $script:Data.Graph -Findings @($script:Data.Findings))
        $direct = Get-MspkiGuiHealthScore -Findings @($script:Data.Findings) -Completed $true -HasCa $true -AdRead (Test-MspkiGuiAdRead -Data $script:Data) -AdIssue (Get-MspkiGuiAdReadIssue -Data $script:Data) -Coverage (Get-MspkiGuiCoverageOf -Data $script:Data)
        $m.Score.Score | Should -Be $direct.Score
        @($m.Actions).Count | Should -Be @(Get-MspkiGuiNextAction -Findings @($script:Data.Findings) -Max 1000 -AdRead (Test-MspkiGuiAdRead -Data $script:Data) -FixIds @{}).Count
    }
    # FIX-7 (VERIFY-1 V1-07): this test searched the source; it runs the worker's own entry point now. The window half (the answer applied,
    # a dropped answer, a worker that fails) is driven in tests/Fix7.OverviewDrop.Tests.ps1.
    It 'the worker''s entry point (Invoke-MspkiGuiMapJob, kind Stage) answers the Overview for the show that asked, with its generations' {
        $r = Invoke-MspkiGuiMapJob -Request @{ Kind = 'Stage'; Gen = 4; Width = 0; Options = @{ Stage = 'Overview'; ShowGen = 9; Data = $script:Data } } -Index $null -Status @{} -Cache @{}
        $r.Kind | Should -Be 'Stage'
        $r.Stage | Should -Be 'Overview'
        $r.Gen | Should -Be 4
        $r.ShowGen | Should -Be 9
        $r.Mission.Score.Score | Should -Be (Invoke-MspkiGuiStageJob -Request @{ Kind = 'Stage'; Gen = 4; Options = @{ Stage = 'Overview'; ShowGen = 9; Data = $script:Data } }).Mission.Score.Score
    }
}