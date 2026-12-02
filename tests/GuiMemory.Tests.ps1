# Memory (2026-11-29): a closed window leaves nothing behind, and repeated runs, opened results and page switches in one window do not
# keep growing. Before the fix, two process-wide registrations (AppDomain.UnhandledException and DependencyPropertyDescriptor
# .AddValueChanged) kept every closed window, its session and its results alive: about 22 MB per window test, 11.6 GB over a full suite.
# The runs use a stand-in engine that replays the demo world's results (nothing is contacted). example.test / demo data only.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    $script:GuiFolder = Join-Path $script:RepoRoot 'src\Gui'
    $script:Results = Join-Path $script:RepoRoot 'demo\world\alcyone-mixed-results.json'
    $script:Managed = { foreach ($i in 1..3) { [GC]::Collect(); [GC]::WaitForPendingFinalizers() }; [GC]::GetTotalMemory($true) / 1MB }
    # One window in a fresh STA runspace: built, shown off-screen, a results file opened, closed; then the runspace is closed.
    $script:OneWindow = {
        $rs = [System.Management.Automation.Runspaces.RunspaceFactory]::CreateRunspace()
        $rs.ApartmentState = 'STA'; $rs.ThreadOptions = 'ReuseThread'; $rs.Open()
        $ps = [System.Management.Automation.PowerShell]::Create(); $ps.Runspace = $rs
        [void]$ps.AddScript({
                param($gui, $mod, $res, $out)
                Import-Module $mod -Force
                foreach ($f in 'GuiModel.ps1', 'GuiView.ps1', 'GuiEntity.ps1', 'GuiApp.ps1', 'GuiSnapshot.ps1') { . (Join-Path $gui $f) }
                Import-MspkiGuiAssembly
                function Show-MspkiGuiMessage { param($Text, $Title, $Icon) }
                $win = Initialize-MspkiGuiApplication -ModulePath $mod -XamlPath (Join-Path $gui 'MainWindow.xaml') -OutputPath $out -OpenResults $res
                $win.WindowStartupLocation = 'Manual'; $win.Left = -32000; $win.Width = 1360; $win.Height = 860; $win.ShowActivated = $false; $win.Show()
                Wait-MspkiGuiIdle -Rounds 4
                $win.Close()
            }.ToString())
        foreach ($a in @($script:GuiFolder, $script:ModulePath, $script:Results, (Join-Path $TestDrive 'out-windows'))) { [void]$ps.AddArgument($a) }
        try { [void](Invoke-TestStaWindow -PowerShell $ps) } finally { [void](Close-TestStaRunspace -PowerShell $ps); $ps.Dispose(); $rs.Dispose() }
    }
}

Describe 'Memory: closed windows and repeated work (2026-11-29)' -Tag 'Memory' {
    It 'a closed window, with the results it showed, is released: windows 3 to 5 add almost nothing' {
        & $script:OneWindow; & $script:OneWindow
        $base = & $script:Managed
        & $script:OneWindow; & $script:OneWindow; & $script:OneWindow
        $grow = (& $script:Managed) - $base
        Write-Host ('    three more windows: {0:N1} MB managed kept' -f $grow)
        $grow | Should -BeLessThan 6 -Because 'each closed window kept about 11 MB (more with larger results) before the fix'
    }

    It 'every process-wide registration of the window is removed when it closes (source check)' {
        $app = [System.IO.File]::ReadAllText((Join-Path $script:GuiFolder 'GuiApp.ps1'))
        foreach ($pair in @(@('CurrentDomain.add_UnhandledException', 'CurrentDomain.remove_UnhandledException'), @('.AddValueChanged(', '.RemoveValueChanged('))) {
            $adds = ([regex]::Matches($app, [regex]::Escape($pair[0]))).Count
            $removes = ([regex]::Matches($app, [regex]::Escape($pair[1]))).Count
            $removes | Should -Be $adds -Because ('every {0} needs its {1}' -f $pair[0], $pair[1])
        }
        foreach ($f in Get-ChildItem $script:GuiFolder -Filter '*.ps1') {
            $t = [System.IO.File]::ReadAllText($f.FullName)
            if ($f.Name -ne 'GuiApp.ps1') { $t | Should -Not -Match '(?i)CurrentDomain\.add_|AddValueChanged\(|SystemEvents\]::' -Because "$($f.Name) must not register process-wide handlers" }
        }
    }

    It 'five runs, five opened results and twenty page switches with the palette do not keep growing in one window' {
        $stub = Join-Path $TestDrive 'StubEngine.psm1'
        [System.IO.File]::WriteAllText($stub, @'
function Start-MspkiHealthCheck {
    param([string]$OutputPath, [int]$TimeoutSeconds = 5, [switch]$SkipNetwork, [switch]$UseSystemProxy, [switch]$IncludeNdesAdminProbe, $Control)
    $src = $env:MSPKI_TEST_STUB_SOURCE
    $q = $Control['Queue']
    $doc = [IO.File]::ReadAllText($src) | ConvertFrom-Json
    $q.Enqueue([pscustomobject]@{ Kind = 'StageStart'; Text = 'Discovery:AD'; Level = 'Info'; Time = [datetime]::Now })
    foreach ($e in @($doc.Graph.Entities)) { $q.Enqueue([pscustomobject]@{ Kind = 'Entity'; Text = [string]$e.Name; Level = 'Info'; Time = [datetime]::Now; Id = [string]$e.Id; Type = [string]$e.Type; Name = [string]$e.Name; Parents = @(); Props = @{} }) }
    foreach ($r in @($doc.Graph.Relations)) { $q.Enqueue([pscustomobject]@{ Kind = 'Relation'; Text = 'rel'; Level = 'Info'; Time = [datetime]::Now; From = [string]$r.From; Type = [string]$r.Type; To = [string]$r.To }) }
    $q.Enqueue([pscustomobject]@{ Kind = 'StageEnd'; Text = 'Discovery:AD'; Level = 'Info'; Time = [datetime]::Now })
    Start-Sleep -Milliseconds 300
    $dir = Join-Path $OutputPath ('stub-{0}' -f [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $dir | Out-Null
    $res = Join-Path $dir 'results.json'
    Copy-Item -LiteralPath $src -Destination $res
    [IO.File]::WriteAllText((Join-Path $dir 'run.log'), "stand-in run`r`n")
    return [pscustomobject]@{ RunInfo = $doc.RunInfo; Inventory = $doc.Inventory; Findings = @($doc.Findings); ExitCode = 3; OutputFolder = $dir; ResultsPath = $res; ReportPath = '' }
}
Export-ModuleMember -Function Start-MspkiHealthCheck
'@)
        $env:MSPKI_TEST_STUB_SOURCE = $script:Results
        $rs = [System.Management.Automation.Runspaces.RunspaceFactory]::CreateRunspace()
        $rs.ApartmentState = 'STA'; $rs.ThreadOptions = 'ReuseThread'; $rs.Open()
        $ps = [System.Management.Automation.PowerShell]::Create(); $ps.Runspace = $rs
        [void]$ps.AddScript({
                param($gui, $mod, $stub, $out, $files)
                Import-Module $mod -Force
                foreach ($f in 'GuiModel.ps1', 'GuiView.ps1', 'GuiEntity.ps1', 'GuiApp.ps1', 'GuiSnapshot.ps1') { . (Join-Path $gui $f) }
                Import-MspkiGuiAssembly
                function Show-MspkiGuiMessage { param($Text, $Title, $Icon) Write-Output ('MESSAGEBOX: ' + $Text) }
                $win = Initialize-MspkiGuiApplication -ModulePath $mod -XamlPath (Join-Path $gui 'MainWindow.xaml') -OutputPath $out
                $g = $script:MspkiGui; $ui = $g.Ui
                $g.ModulePath = $stub
                $win.WindowStartupLocation = 'Manual'; $win.Left = -32000; $win.Width = 1360; $win.Height = 860; $win.ShowActivated = $false; $win.Show()
                Wait-MspkiGuiIdle -Rounds 4
                $mb = { Wait-MspkiGuiIdle -Rounds 2; foreach ($i in 1..3) { [GC]::Collect(); [GC]::WaitForPendingFinalizers() }; [GC]::GetTotalMemory($true) / 1MB }
                $idle = { if (Get-Command Wait-MspkiGuiMapIdle -ErrorAction SilentlyContinue) { Wait-MspkiGuiMapIdle } }
                $r = [ordered]@{ Runs = @(); Opens = @(); Switches = @(); Runspaces = @() }
                foreach ($k in 1..5) {
                    Start-MspkiGuiRun
                    $sw = [Diagnostics.Stopwatch]::StartNew()
                    while ($null -ne $g.Run -and $sw.Elapsed.TotalSeconds -lt 120) { Wait-MspkiGuiIdle -Rounds 1; Start-Sleep -Milliseconds 20 }
                    & $idle; $r.Runs += (& $mb); $r.Runspaces += @(Get-Runspace).Count
                }
                foreach ($k in 0..4) { Open-MspkiGuiResultsFile -Path $files[$k % $files.Count]; & $idle; $r.Opens += (& $mb) }
                $tabs = @($ui.TabSummary, $ui.TabFindings, $ui.TabMap, $ui.TabTimeline, $ui.TabObjects, $ui.TabServices, $ui.TabHistory, $ui.TabLog, $ui.TabLearn)
                foreach ($k in 1..20) {
                    $ui.Tabs.SelectedItem = $tabs[$k % $tabs.Count]; Wait-MspkiGuiIdle -Rounds 2
                    Open-MspkiGuiPalette; Wait-MspkiGuiIdle -Rounds 1; Close-MspkiGuiPalette
                    if ($k % 10 -eq 0) { & $idle; $r.Switches += (& $mb) }
                }
                $win.Close()
                [pscustomobject]$r
            }.ToString())
        $files = @((Join-Path $script:RepoRoot 'tests\fixtures\demo-results.json'), $script:Results, (Join-Path $script:RepoRoot 'demo\world\alcyone-expired-crl-results.json'))
        foreach ($a in @($script:GuiFolder, $script:ModulePath, $stub, (Join-Path $TestDrive 'out-runs'), $files)) { [void]$ps.AddArgument($a) }
        try { $o = @((Invoke-TestStaWindow -PowerShell $ps)); $errs = @($ps.Streams.Error | ForEach-Object { $_.ToString() }) } finally { [void](Close-TestStaRunspace -PowerShell $ps); $ps.Dispose(); $rs.Dispose() }
        $errs | Should -BeNullOrEmpty
        @($o | Where-Object { $_ -is [string] -and $_ -like 'MESSAGEBOX*' }) | Should -BeNullOrEmpty
        $m = @($o | Where-Object { $_ -isnot [string] })[0]
        Write-Host ('    runs: {0}; opens: {1}; switches: {2} (MB managed)' -f (($m.Runs | ForEach-Object { '{0:N1}' -f $_ }) -join ', '), (($m.Opens | ForEach-Object { '{0:N1}' -f $_ }) -join ', '), (($m.Switches | ForEach-Object { '{0:N1}' -f $_ }) -join ', '))
        $m.Runspaces[4] | Should -Be $m.Runspaces[0] -Because 'every run''s background runspace is disposed'
        ($m.Runs[4] - $m.Runs[1]) | Should -BeLessThan 8 -Because 'runs 3 to 5 may add only what History keeps per run folder'
        ($m.Opens[4] - $m.Opens[1]) | Should -BeLessThan 8
        ($m.Switches[1] - $m.Switches[0]) | Should -BeLessThan 5
    }
}
