# FINISH-1 B4 (AUDIT-6A A6A-34): the 50 ms rule on a results file of real size, on every show. The older stage test
# (tests/TestRound0.Window.Tests.ps1, B-9) uses a small fixture (about 60 findings) and keeps the best of three shows, so it could not
# see what the audit measured on real files: Findings 112 to 158 ms, Services 106 to 160 ms, Objects 66 to 91 ms, on every show.
# This test shows a generated estate of real size (more than 200 findings, several hundred objects; example.test only) five times after
# a warm-up and times every step that ran on the window's thread. Each step is judged on the MEDIAN of its five shows (FIX-14, ROADMAP
# F13-3: the worst of every sample failed now and then on one pause); a stage is as slow as its slowest step.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:GuiFolder = Join-Path $script:RepoRoot 'src\Gui'
    . (Join-Path $PSScriptRoot 'GuiMapFixture.ps1')
    $folder = Join-Path $TestDrive 'out\large'
    [void][System.IO.Directory]::CreateDirectory($folder)
    $script:Run = Join-Path $folder 'results.json'
    [System.IO.File]::WriteAllText($script:Run, ((New-MspkiTestLargeResults -CaCount 6 -EndpointCount 240 -ObjectCount 300 -WithUnreadCa) | ConvertTo-Json -Depth 12), (New-Object System.Text.UTF8Encoding($false)))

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
        # Warm up twice (first use of every template and style), then five deferred shows; every step of every show is kept.
        foreach ($i in 1..2) { Show-MspkiGuiResult -Data $d -Defer; [void](Wait-MspkiGuiResultShown); Wait-MspkiGuiIdle -Rounds 3 }
        $all = New-Object System.Collections.ArrayList
        $sync = New-Object System.Collections.ArrayList
        . (Join-Path $folder '..\..\tests\TestTiming.ps1')
        foreach ($i in 1..5) {
            Clear-TestTimingMemory
            $sw = [Diagnostics.Stopwatch]::StartNew()
            Show-MspkiGuiResult -Data $d -Defer
            [void]$sync.Add([double]$sw.Elapsed.TotalMilliseconds)
            [void](Wait-MspkiGuiResultShown); Wait-MspkiGuiIdle -Rounds 3
            foreach ($s in @($g.StageSteps)) { [void]$all.Add(('{0}|{1}' -f $i, [string]$s)) }
        }
        $r.Rows = [int]$g.Rows.Count; $r.Obj = @($g.ObjRows).Count; $r.Svc = @($ui.SvcList.ItemsSource).Count
        $r.Steps = $all.ToArray()
        $r.SyncMs = $sync.ToArray()
        $win.Close(); Wait-MspkiGuiIdle -Rounds 2
        [pscustomobject]$r
    }).AddArgument($script:GuiFolder).AddArgument($script:ModulePath).AddArgument($script:Run).AddArgument((Join-Path $TestDrive 'out-stage'))
    try {
        $out = @((Invoke-TestStaWindow -PowerShell $ps))
        if ($ps.Streams.Error.Count -gt 0) { throw (($ps.Streams.Error | ForEach-Object { '{0} [line {1}]' -f $_.ToString(), $_.InvocationInfo.ScriptLineNumber }) -join '; ') }
    }
    finally { [void](Close-TestStaRunspace -PowerShell $ps); $ps.Dispose(); $rs.Dispose() }
    $script:T = @($out | Where-Object { $_ -isnot [string] })[-1]
    # Per step: its longest time in each show, then the median of the five shows. Per stage: the slowest of its steps' medians.
    $script:Slowest = @{}; $script:Samples = @{}; $byStep = @{}
    foreach ($entry in @($script:T.Steps)) {
        $show, $s = $entry -split '\|', 2
        $i = $s.LastIndexOf(':'); $step = $s.Substring(0, $i); $ms = [double]::Parse($s.Substring($i + 1), [System.Globalization.CultureInfo]::InvariantCulture)
        # "Objects/select" is a named step of the stage "Objects": the rule is per stage, the report per step.
        $name = ($step -split '/', 2)[0]
        if (-not $script:Samples.ContainsKey($name)) { $script:Samples[$name] = New-Object System.Collections.ArrayList }
        [void]$script:Samples[$name].Add($ms)
        if (-not $byStep.ContainsKey($step)) { $byStep[$step] = @{} }
        if (-not $byStep[$step].ContainsKey($show) -or $ms -gt $byStep[$step][$show]) { $byStep[$step][$show] = $ms }
    }
    foreach ($step in ($byStep.Keys | Sort-Object)) {
        $v = [double[]]@($byStep[$step].Values)
        $median = Get-TestMedian -Sample $v
        $name = ($step -split '/', 2)[0]
        if (-not $script:Slowest.ContainsKey($name) -or $median -gt $script:Slowest[$name]) { $script:Slowest[$name] = $median }
        ('step {0}: {1} shows, median {2:N1} ms, worst {3:N1} ms' -f $step, $v.Count, $median, ($v | Measure-Object -Maximum).Maximum) | Write-Host
    }
    ('rows {0}, objects {1}, services {2}' -f $script:T.Rows, $script:T.Obj, $script:T.Svc) | Write-Host
    $script:SyncMedian = Get-TestMedian -Sample ([double[]]@($script:T.SyncMs))
    ('show (synchronous part): median {0:N1} ms, worst {1:N1} ms' -f $script:SyncMedian, (($script:T.SyncMs | Measure-Object -Maximum).Maximum)) | Write-Host
}
Describe 'A6A-34: the 50 ms rule on a results file of real size, on every show' {
    It 'the file is of real size and every page was filled' {
        $script:T.Rows | Should -BeGreaterThan 200
        $script:T.Obj | Should -BeGreaterThan 200
        $script:T.Svc | Should -Be 6
    }
    It 'every stage ran on each of the five shows' {
        foreach ($s in 'Findings', 'Tree', 'Objects', 'Services', 'Timeline', 'Pki') { $script:Samples.ContainsKey($s) | Should -BeTrue -Because $s; @($script:Samples[$s]).Count | Should -BeGreaterOrEqual 5 -Because $s }
        @($script:T.SyncMs).Count | Should -Be 5
    }
    It 'no step of <_> held the window''s thread for more than 50 ms (median of five shows after a warm-up)' -Tag 'Perf' -ForEach @('Findings', 'Tree', 'Objects', 'Services', 'Timeline', 'Pki') {
        [double]$script:Slowest[$_] | Should -BeLessThan (Get-TestPerfBudget 50) -Because ('{0}: its slowest step, median of five shows' -f $_)
    }
    It 'FIX-6 D5: the synchronous part of a deferred show is under the 50 ms rule (the Overview is worked out by the worker)' -Tag 'Perf' {
        # FINISH-1 found the graph index, the summary, the score and the actions worked out on the window's thread at the moment the
        # results appear (about 1.4 s for this estate). They run in the background worker now; the show itself only asks for them.
        $script:SyncMedian | Should -BeLessThan (Get-TestPerfBudget 50)
    }
    It 'FIX-6 D5: applying the Overview''s answer on the window''s thread is measured and bounded' -Tag 'Perf' {
        # Putting the computed Overview on screen (lists, banner, the map request) is one step on the window's thread; it is kept from
        # growing unseen. The 50 ms rule is for the steps of the pages above; this one step is the stated exception (REQUIREMENTS
        # section 11.11). FIX-7 V1-30: measured at a median of 46 to 48 ms and a worst of 57 to 58 ms on the real lab files
        # (VERIFY-1 E5) and a median of 53 ms, worst 61 ms, on this estate (FIX-7), so it is bounded at 150 ms, near the rule; the old
        # bound of 600 ms would not have seen it grow.
        $script:Samples.ContainsKey('Overview') | Should -BeTrue
        [double]$script:Slowest['Overview'] | Should -BeLessThan (Get-TestPerfBudget 150)
    }
    It 'the Findings and Objects views carry no row predicate while no filter is on (pure rule)' {
        . (Join-Path $script:GuiFolder 'GuiModel.ps1')
        Test-MspkiGuiRowFilterActive | Should -BeFalse
        Test-MspkiGuiRowFilterActive -Text '  ' -Status @() -Category 'All' -Confidence '' -Severity 'All' | Should -BeFalse
        Test-MspkiGuiRowFilterActive -Text 'crl' | Should -BeTrue
        Test-MspkiGuiRowFilterActive -Status @('Warning') | Should -BeTrue
        Test-MspkiGuiRowFilterActive -Severity 'High' | Should -BeTrue
        Test-MspkiGuiRowFilterActive -FixOnly $true | Should -BeTrue
        Test-MspkiGuiRowFilterActive -Area $true | Should -BeTrue
    }
}

Describe 'One wording for "how many rows are on show" (FINISH-1 D2, control consistency)' {
    It 'says "Showing all N" when nothing is filtered out and "Showing n of N" otherwise' {
        . (Join-Path $script:RepoRoot 'src\Gui\GuiModel.ps1')
        Get-MspkiGuiShowingText -Shown 223 -Total 223 -Singular 'finding' | Should -Be 'Showing all 223 findings'
        Get-MspkiGuiShowingText -Shown 6 -Total 30 -Singular 'finding' | Should -Be 'Showing 6 of 30 findings'
        Get-MspkiGuiShowingText -Shown 0 -Total 30 -Singular 'object' | Should -Be 'Showing 0 of 30 objects'
        Get-MspkiGuiShowingText -Shown 1 -Total 1 -Singular 'address' -Plural 'addresses' | Should -Be 'Showing all 1 address'
        Get-MspkiGuiShowingText -Shown 0 -Total 0 -Singular 'finding' | Should -Be 'Showing 0 of 0 findings'
    }
}
