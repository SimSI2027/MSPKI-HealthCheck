# LAB-9 (L8-28): the first look at History after a large results file was opened. The worker has just read that file; it keeps the one line
# History needs, so the page does not read 20 to 80 MB a second time.
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    foreach ($f in 'GuiModel.ps1', 'GuiView.ps1', 'GuiEntity.ps1', 'GuiMission.ps1', 'GuiLifecycle.ps1', 'GuiHistory.ps1', 'GuiMap.ps1') { . (Join-Path $script:RepoRoot ('src\Gui\' + $f)) }
    $script:Root = Join-Path $TestDrive 'out'; $script:File = Join-Path $script:Root 'run1\results.json'
    [void][System.IO.Directory]::CreateDirectory((Split-Path -Parent $script:File))
    [System.IO.File]::Copy((Join-Path $script:FixturePath 'demo-results-v2.json'), $script:File)
    $script:Open = { param($cache) Invoke-MspkiGuiMapJob -Request @{ Kind = 'Open'; Gen = 1; Options = @{ Seq = 1; Path = $script:File } } -Index $null -Cache $cache }
    $script:Hist = { param($cache) Invoke-MspkiGuiMapJob -Request @{ Kind = 'History'; Gen = 1; Options = @{ Root = $script:Root; BudgetMs = 5000 } } -Index $null -Cache $cache }
}
Describe 'History after a results file was opened' {
    It 'takes the line of that file from the worker: the file is not read again, and the line is the same' {
        $plain = @((& $script:Hist @{}).Runs)[0]
        $cache = @{}; (& $script:Open $cache).Error | Should -Be ''
        Mock Read-MspkiGuiResults { throw 'the file was read a second time' }
        $kept = @((& $script:Hist $cache).Runs)[0]
        $kept.Error | Should -BeNullOrEmpty
        ($kept | ConvertTo-Json -Depth 6) | Should -Be ($plain | ConvertTo-Json -Depth 6)
    }
    It 'a file that changed since is read again' {
        $cache = @{}; [void](& $script:Open $cache)
        [System.IO.File]::SetLastWriteTimeUtc($script:File, [datetime]::UtcNow.AddMinutes(5))
        Mock Read-MspkiGuiResults { throw 'read again' }
        @((& $script:Hist $cache).Runs)[0].Error | Should -Match 'read again'
    }
}
