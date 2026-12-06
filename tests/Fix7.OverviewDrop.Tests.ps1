# FIX-7 V1-06 (and V1-07, an untested path): after a live run the window says "Working out the results..." while the background worker
# works out the Overview. When that answer was dropped, nothing replaced the line, and when the map generation moved on before the answer
# came back, the show never finished at all. Now an answer that is still awaited is asked for again, and a dropped answer with nothing
# else waiting resets the line. Driven in the real window (off screen, closed by the test). Fails on the old behaviour.
# Example names only (example.test).

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:GuiFolder = Join-Path $script:RepoRoot 'src\Gui'
    . (Join-Path $PSScriptRoot 'GuiMapFixture.ps1')
    $folder = Join-Path $TestDrive 'out\small'
    [void][System.IO.Directory]::CreateDirectory($folder)
    $script:Run = Join-Path $folder 'results.json'
    [System.IO.File]::WriteAllText($script:Run, ((New-MspkiTestLargeResults -CaCount 2 -EndpointCount 12 -ObjectCount 12) | ConvertTo-Json -Depth 12), (New-Object System.Text.UTF8Encoding($false)))

    $rs = [System.Management.Automation.Runspaces.RunspaceFactory]::CreateRunspace()
    $rs.ApartmentState = [System.Threading.ApartmentState]::STA
    $rs.ThreadOptions = [System.Management.Automation.Runspaces.PSThreadOptions]::ReuseThread
    $rs.Open()
    $ps = [System.Management.Automation.PowerShell]::Create(); $ps.Runspace = $rs
    [void]$ps.AddScript({
        param($folder, $module, $results, $outRoot)
        Import-Module $module -Force
        . (Join-Path $folder 'GuiModel.ps1'); . (Join-Path $folder 'GuiView.ps1'); . (Join-Path $folder 'GuiEntity.ps1'); . (Join-Path $folder 'GuiApp.ps1'); . (Join-Path $folder 'GuiSnapshot.ps1')
        Import-MspkiGuiAssembly
        $win = Initialize-MspkiGuiApplication -ModulePath $module -XamlPath (Join-Path $folder 'MainWindow.xaml') -OutputPath $outRoot
        $g = $script:MspkiGui; $ui = $g.Ui
        $win.WindowStartupLocation = 'Manual'; $win.Left = -32000; $win.Top = 0; $win.Width = 1360; $win.Height = 860; $win.Show()
        Wait-MspkiGuiIdle -Rounds 4
        $d = Read-MspkiGuiResults -Path $results
        $r = [ordered]@{}
        # Warm up once (the worker starts).
        Show-MspkiGuiResult -Data $d -Defer; [void](Wait-MspkiGuiResultShown); Wait-MspkiGuiIdle -Rounds 3

        # 1. The map generation moves on while the Overview's answer is out: the show still finishes.
        Set-MspkiGuiState -Text 'Working out the results...' -State Running
        Show-MspkiGuiResult -Data $d -Defer
        $g.MapGen = [int]$g.MapGen + 1
        $r.FinishedAfterGenMove = [bool](Wait-MspkiGuiResultShown -TimeoutMs 30000)
        $r.PendingAfterGenMove = ($null -ne $g.ShowPending)

        # 2. A show made directly supersedes the one still waiting; its late answer is dropped and the line does not stay.
        Set-MspkiGuiState -Text 'Working out the results...' -State Running
        Show-MspkiGuiResult -Data $d -Defer
        Show-MspkiGuiResult -Data $d
        Wait-MspkiGuiMapIdle -TimeoutMs 60000; Wait-MspkiGuiIdle -Rounds 4
        $r.LineAfterDrop = [string]$ui.TxtStage.Text
        $r.PendingAfterDrop = ($null -ne $g.ShowPending)
        $r.HasData = ($null -ne $g.Data)

        # 3. The worker fails on the Overview's job: the window works the answer out itself, and the show finishes (V1-07).
        Wait-MspkiGuiMapIdle -TimeoutMs 60000; Wait-MspkiGuiIdle -Rounds 2
        $g.ShowGeneration = 1 + [int]$g.ShowGeneration
        $gen = [int]$g.ShowGeneration
        $g.ShowPending = @{ Gen = $gen; Data = $d; Banner = ''; After = $null }
        $req = @{ Kind = 'Stage'; Gen = [int]$g.MapGen; Width = 0; Options = @{ Stage = 'Overview'; ShowGen = $gen; Data = $d }; Asked = [DateTime]::Now }
        $bad = [powershell]::Create(); $bad.Runspace = $g.MapWorker
        [void]$bad.AddScript('throw "worker failure (test)"')
        $g.MapJob = @{ PS = $bad; Async = $bad.BeginInvoke(); Request = $req; Started = [DateTime]::Now }
        $g.MapTimer.Start()
        $r.FinishedAfterWorkerFailure = [bool](Wait-MspkiGuiResultShown -TimeoutMs 30000)
        $r.GenAfterWorkerFailure = ([int]$g.ShowDone -eq $gen)

        $win.Close(); Wait-MspkiGuiIdle -Rounds 2
        [pscustomobject]$r
    }).AddArgument($script:GuiFolder).AddArgument($script:ModulePath).AddArgument($script:Run).AddArgument((Join-Path $TestDrive 'out-drop'))
    try {
        $out = @((Invoke-TestStaWindow -PowerShell $ps))
        if ($ps.Streams.Error.Count -gt 0) { throw (($ps.Streams.Error | ForEach-Object { '{0} [line {1}]' -f $_.ToString(), $_.InvocationInfo.ScriptLineNumber }) -join '; ') }
    }
    finally { [void](Close-TestStaRunspace -PowerShell $ps); $ps.Dispose(); $rs.Dispose() }
    $script:T = @($out | Where-Object { $_ -isnot [string] })[-1]
}

Describe 'V1-06: a dropped or delayed Overview answer' {
    It 'the show finishes when the map generation moved on while the answer was out (it is asked for again)' {
        $script:T.FinishedAfterGenMove | Should -BeTrue
        $script:T.PendingAfterGenMove | Should -BeFalse
    }
    It 'a direct show supersedes the waiting one, and "Working out the results..." does not stay' {
        $script:T.PendingAfterDrop | Should -BeFalse
        $script:T.HasData | Should -BeTrue
        $script:T.LineAfterDrop | Should -Not -Be 'Working out the results...'
    }
    It 'a worker that fails on the Overview''s job: the window works it out itself and the show finishes (V1-07)' {
        $script:T.FinishedAfterWorkerFailure | Should -BeTrue
        $script:T.GenAfterWorkerFailure | Should -BeTrue
    }
}
