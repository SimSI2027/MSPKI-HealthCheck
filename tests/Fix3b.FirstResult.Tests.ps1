# FIX-3B, finding C3B-20: the first result of a window held it for about 1.9 s. The window's background worker had not loaded the engine
# module when its first job (the Overview) ran, so that job failed, its answer was thrown away and the whole Overview was worked out again on
# the window's thread. Every later result was quick, because the job after it loads the module. Each job is run here in a fresh worker,
# started with the window's own start-up text. No window is opened.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:GuiFolder = Join-Path $script:RepoRoot 'src\Gui'
    foreach ($f in 'GuiModel.ps1', 'GuiView.ps1', 'GuiMap.ps1', 'GuiLifecycle.ps1', 'GuiMission.ps1', 'GuiHistory.ps1', 'GuiPalette.ps1', 'GuiPki.ps1', 'GuiFix.ps1', 'GuiEntity.ps1') { . (Join-Path $script:GuiFolder $f) }
    . (Join-Path $PSScriptRoot 'GuiMapFixture.ps1')
    $doc = New-MspkiTestLargeResults -CaCount 6 -EndpointCount 24 -ObjectCount 40 -WithUnreadCa
    $script:Data = [pscustomobject]@{ RunInfo = $doc.RunInfo; Inventory = $doc.Inventory; Findings = @($doc.Findings); ExitCode = 1; Graph = $doc.Graph; Coverage = $null; ResultsPath = ''; OutputFolder = ''; ReportPath = ''; LogPath = '' }
    $rows = [object[]](ConvertTo-MspkiGuiRowList -Findings $script:Data.Findings).ToArray()
    $byId = @{}; foreach ($r in $rows) { $byId[[string]$r.Id] = $r }
    $ix = New-MspkiGuiGraphIndex -Graph $script:Data.Graph -Findings $script:Data.Findings
    $script:Options = @{
        Overview = @{ Data = $script:Data }
        Findings = @{ Findings = $script:Data.Findings }
        Tree     = @{ Findings = $script:Data.Findings; Inventory = $script:Data.Inventory; RunInfo = $script:Data.RunInfo }
        Objects  = @{ Index = $ix; RowById = $byId; Rows = $rows }
        Services = @{ Index = $ix; Rows = $rows; AdRead = $true; AdIssue = '' }
    }
    # The worker's start-up text, read from Start-MspkiGuiMapWorker itself, so this test follows it.
    $ast = [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $script:GuiFolder 'GuiMapPage.ps1'), [ref]$null, [ref]$null)
    $fn = $ast.Find({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Start-MspkiGuiMapWorker' }, $true)
    $script:Init = [string]@($fn.FindAll({ param($n) $n -is [System.Management.Automation.Language.StringConstantExpressionAst] -and $n.Value -like 'param($Folder, $ModulePath)*' }, $true))[0].Value
    $script:FirstJob = {
        param([string]$Stage)
        $rs = [runspacefactory]::CreateRunspace(); $rs.Open()
        $ps = [powershell]::Create(); $ps.Runspace = $rs
        try {
            [void]$ps.AddScript($script:Init).AddArgument($script:GuiFolder).AddArgument($script:ModulePath); [void]$ps.Invoke(); $ps.Commands.Clear(); $ps.Streams.Error.Clear()
            $opt = $script:Options[$Stage].Clone(); $opt.Stage = $Stage; $opt.ShowGen = 1
            [void]$ps.AddScript('param($Req) Invoke-MspkiGuiMapJob -Request $Req -Index $null -Status @{} -Cache $global:MspkiMapCache').AddArgument(@{ Kind = 'Stage'; Gen = 1; Width = 0; Options = $opt })
            $err = ''; $out = @()
            try { $out = @($ps.Invoke()) } catch { $err = [string]$_ }
            if ($ps.Streams.Error.Count -gt 0) { $err = (@($ps.Streams.Error | ForEach-Object { [string]$_ }) -join ' | ') }
            [pscustomobject]@{ Error = $err; Out = $(if ($out.Count -gt 0) { $out[-1] } else { $null }) }
        }
        finally { $ps.Dispose(); $rs.Dispose() }
    }
}

Describe 'C3B-20: the first answer of the background worker is used, not thrown away' {
    It 'finds the start-up text of the window''s worker' { $script:Init | Should -Match 'GuiView\.ps1' }
    It '<_> as the first job of a fresh worker gives an answer and no error (an error makes the window do the work again itself)' -ForEach @('Overview', 'Findings', 'Tree', 'Objects', 'Services') {
        $r = & $script:FirstJob $_
        $r.Error | Should -BeNullOrEmpty
        $r.Out | Should -Not -BeNullOrEmpty
        $r.Out.Stage | Should -Be $_
    }
    It 'the Overview of a fresh worker is the one the window would work out itself' {
        $o = (& $script:FirstJob 'Overview').Out
        $here = (Invoke-MspkiGuiStageJob -Request @{ Kind = 'Stage'; Gen = 1; Options = @{ Stage = 'Overview'; ShowGen = 1; Data = $script:Data } })
        $o.Summary.Health.Title | Should -BeExactly $here.Summary.Health.Title
        $o.Summary.Health.Text | Should -BeExactly $here.Summary.Health.Text
        $o.Mission.Score.Score | Should -Be $here.Mission.Score.Score
    }
}