# GUI-9 item 6 (CHECK-3B C3B-20, rubric line B5): the FIRST result of a window. FIX-3B took the hold from about 1.9 s to about
# 0.3 s; what was left is the first use of the Overview's own parts (the score, the actions, the notice), about 280 ms in one step on
# the window's thread, where the suite bounds that step at 150 ms (tests\Finish1.StageTimes.Tests.ps1, which warms the window up
# first and so never sees a first result).
# Here every sample is a NEW window in a NEW PROCESS (the first use is paid once per process: a second window of the same process
# shows its first result in about 55 ms, so windows of one test process would measure nothing). Each shows the end of a run on the
# generated estate of real size (example.test only): one process that is not counted, then five, and the median of the five is held
# to the budget (tests\TestTiming.ps1). Each process is given 120 s and is ended if it takes longer.
#   - every step of the first Overview on the window's thread, as the window itself records it;
#   - the longest time the window took no input during the whole first show: a timer at input priority that is due every 4 ms, and
#     the longest silence between two of its ticks. A tick comes up to 16 ms late by Windows' timer, so a silence never reads
#     shorter than the hold inside it and up to 16 ms longer; the test allows for those 16 ms and no more.
# Also: a newer show that arrives between the steps leaves no "Working out the results..." behind.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    . (Join-Path $PSScriptRoot 'Gui9.Shared.ps1')
    Import-Module $script:ModulePath -Force
    $script:GuiFolder = Join-Path $script:RepoRoot 'src\Gui'
    . (Join-Path $PSScriptRoot 'GuiMapFixture.ps1')
    $folder = Join-Path $TestDrive 'out\large'
    [void][System.IO.Directory]::CreateDirectory($folder)
    $script:Run = Join-Path $folder 'results.json'
    [System.IO.File]::WriteAllText($script:Run, ((New-MspkiTestLargeResults -CaCount 6 -EndpointCount 240 -ObjectCount 300 -WithUnreadCa) | ConvertTo-Json -Depth 12), (New-Object System.Text.UTF8Encoding($false)))

    $body = {
        param([string]$folder, [string]$module, [string]$results, [string]$outRoot, [int]$alsoSuperseded = 0)
        $ErrorActionPreference = 'Stop'
        # The suite's guard against a dialog on the real desktop (TestHelpers.ps1 sets it in the test process; this is a process of its own).
        [System.AppDomain]::CurrentDomain.SetData('MspkiTestDialogGuard', [System.Collections.ArrayList]::Synchronized((New-Object System.Collections.ArrayList)))
        Import-Module $module -Force
        . (Join-Path $folder 'GuiModel.ps1'); . (Join-Path $folder 'GuiView.ps1'); . (Join-Path $folder 'GuiEntity.ps1'); . (Join-Path $folder 'GuiApp.ps1'); . (Join-Path $folder 'GuiSnapshot.ps1')
        Import-MspkiGuiAssembly
        $win = Initialize-MspkiGuiApplication -ModulePath $module -XamlPath (Join-Path $folder 'MainWindow.xaml') -OutputPath $outRoot
        $g = $script:MspkiGui; $ui = $g.Ui
        $win.WindowStartupLocation = 'Manual'; $win.Left = -32000; $win.Top = 0; $win.Width = 1360; $win.Height = 860; $win.Show()
        Wait-MspkiGuiIdle -Rounds 4
        # A window stands open for a moment before its first result arrives.
        foreach ($i in 1..5) { [System.Threading.Thread]::Sleep(60); Wait-MspkiGuiIdle -Rounds 2 }
        $d = Read-MspkiGuiResults -Path $results
        $r = [ordered]@{ TourDoneBefore = [bool]$g.Settings.TourDone }
        . (Join-Path $folder '..\..\tests\TestTiming.ps1'); Clear-TestTimingMemory

        # The heartbeat: due every 4 ms at input priority. It also ends the wait (no sleeping in between, which would read as a hold).
        $script:G9Beats = New-Object 'System.Collections.Generic.List[double]'
        $script:G9Clock = [System.Diagnostics.Stopwatch]::StartNew()
        $script:G9Frame = $null; $script:G9Quiet = 0
        $timer = [System.Windows.Threading.DispatcherTimer]::new([System.Windows.Threading.DispatcherPriority]::Input)
        $timer.Interval = [TimeSpan]::FromMilliseconds(4)
        $timer.Add_Tick({
                $script:G9Beats.Add($script:G9Clock.Elapsed.TotalMilliseconds)
                $gg = $script:MspkiGui
                if ($null -ne $script:G9Frame) {
                    if ([int]$gg.ShowDone -eq [int]$gg.ShowGeneration) { $script:G9Quiet++ } else { $script:G9Quiet = 0 }
                    if ($script:G9Quiet -ge 12 -or $script:G9Clock.Elapsed.TotalSeconds -gt 90) { $script:G9Frame.Continue = $false }
                }
            })
        $timer.Start()
        Wait-MspkiGuiIdle -Rounds 2
        # The end of a live run, as the window shows it: the status line says it is working the results out, then the deferred show.
        $ui.TxtStage.Text = 'Working out the results...'
        $from = $script:G9Clock.Elapsed.TotalMilliseconds
        Show-MspkiGuiResult -Data $d -Defer -After @{ Cancelled = $false; RunKey = 'gui9-first-result' }
        $script:G9Frame = [System.Windows.Threading.DispatcherFrame]::new()
        [System.Windows.Threading.Dispatcher]::PushFrame($script:G9Frame)
        $to = $script:G9Clock.Elapsed.TotalMilliseconds
        $timer.Stop(); $script:G9Frame = $null
        $r.Shown = ([int]$g.ShowDone -eq [int]$g.ShowGeneration)
        $r.ShowMs = [math]::Round($to - $from)
        $r.Steps = @($g.StageSteps | ForEach-Object { [string]$_ })
        # The longest silence between two ticks from the show on, and when it ended (ms after the show).
        $gap = 0.0; $gapAt = 0.0; $prev = $from; $ticks = 0
        foreach ($b in $script:G9Beats) {
            if ($b -lt $from) { continue }
            $ticks++
            if (($b - $prev) -gt $gap) { $gap = $b - $prev; $gapAt = $b - $from }
            $prev = $b
        }
        $r.LongestMs = [math]::Round($gap, 1); $r.LongestAt = [math]::Round($gapAt); $r.Ticks = $ticks
        $r.Rows = [int]$g.Rows.Count; $r.Objects = @($g.ObjRows).Count
        $r.TourDoneAfter = [bool]$g.Settings.TourDone
        $r.StatusLine = [string]$ui.TxtStage.Text
        $r.ScoreShown = [string]$ui.TxtScore.Text
        $r.Headline = [string]$g.Summary.Health.Title

        if ($alsoSuperseded) {
            # A newer show between the steps: the worker's answer is applied (its first step runs, the others are queued), and before
            # the queue runs a results file is opened. The earlier run's end is never said; the status line must not stay on
            # "Working out the results...".
            $gen = 1 + [int]$g.ShowGeneration; $g.ShowGeneration = $gen
            $prepared = Invoke-MspkiGuiStageJob -Request @{ Kind = 'Stage'; Gen = 1; Options = @{ Stage = 'Overview'; ShowGen = $gen; Data = $d } }
            $ui.TxtStage.Text = 'Working out the results...'
            Show-MspkiGuiResult -Data $d -Defer -After @{ Cancelled = $false; RunKey = 'gui9-superseded' } -Prepared $prepared -Generation $gen
            $r.QueuedLine = [string]$ui.TxtStage.Text
            Show-MspkiGuiResult -Data $d
            $r.SupersededLine = [string]$ui.TxtStage.Text
            Wait-MspkiGuiIdle -Rounds 4
            $r.SupersededLineLater = [string]$ui.TxtStage.Text
            $r.SupersededSteps = @($g.StageSteps | ForEach-Object { [string]$_ })
            $r.SupersededScore = [string]$ui.TxtScore.Text
        }
        $win.Close(); try { Stop-MspkiGuiWatchCheck } catch { $null = $_ }
        Wait-MspkiGuiIdle -Rounds 2
        'G9JSON ' + ([pscustomobject]$r | ConvertTo-Json -Depth 4 -Compress)
    }.ToString()
    $bodyFile = Join-Path $TestDrive 'first-result-window.ps1'
    [System.IO.File]::WriteAllText($bodyFile, $body, (New-Object System.Text.UTF8Encoding($true)))
    # The process of one window. Inside it the window script runs as every window test runs (RECOVER-1): in an STA runspace, through
    # Invoke-TestStaWindow with a time limit that closes its windows, and Close-TestStaRunspace in a finally block. The limit of the
    # process itself (120 s, below) stays as the second bound.
    $child = {
        param([string]$tests, [string]$bodyFile, [string]$folder, [string]$module, [string]$results, [string]$outRoot, [int]$alsoSuperseded = 0)
        $ErrorActionPreference = 'Stop'
        . (Join-Path $tests 'TestHelpers.ps1')
        $rs = [System.Management.Automation.Runspaces.RunspaceFactory]::CreateRunspace()
        $rs.ApartmentState = [System.Threading.ApartmentState]::STA
        $rs.ThreadOptions = [System.Management.Automation.Runspaces.PSThreadOptions]::ReuseThread
        $rs.Open()
        $ps = [System.Management.Automation.PowerShell]::Create()
        $ps.Runspace = $rs
        [void]$ps.AddScript([System.IO.File]::ReadAllText($bodyFile, [System.Text.Encoding]::UTF8))
        foreach ($a in @($folder, $module, $results, $outRoot, $alsoSuperseded)) { [void]$ps.AddArgument($a) }
        try {
            Invoke-TestStaWindow -PowerShell $ps -TimeoutSeconds 100
            if ($ps.Streams.Error.Count -gt 0) { throw (($ps.Streams.Error | ForEach-Object { $_.ToString() }) -join '; ') }
        }
        finally { [void](Close-TestStaRunspace -PowerShell $ps); $ps.Dispose(); $rs.Dispose() }
    }.ToString()
    $childFile = Join-Path $TestDrive 'first-result-child.ps1'
    [System.IO.File]::WriteAllText($childFile, $child, (New-Object System.Text.UTF8Encoding($true)))
    $script:TestsFolder = $PSScriptRoot
    $script:NewWindow = {
        param([int]$Number)
        $psi = New-Object System.Diagnostics.ProcessStartInfo
        $psi.FileName = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
        $psi.Arguments = ('-NoProfile -STA -NonInteractive -File "{0}" -tests "{6}" -bodyFile "{7}" -folder "{1}" -module "{2}" -results "{3}" -outRoot "{4}" -alsoSuperseded {5}' -f $childFile, $script:GuiFolder, $script:ModulePath, $script:Run, (Join-Path $TestDrive ('out-first-{0}' -f $Number)), [int]($Number -eq 0), $script:TestsFolder, $bodyFile)
        $psi.UseShellExecute = $false; $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true; $psi.CreateNoWindow = $true
        $proc = [System.Diagnostics.Process]::Start($psi)
        $so = $proc.StandardOutput.ReadToEndAsync(); $se = $proc.StandardError.ReadToEndAsync()
        if (-not $proc.WaitForExit(120000)) { try { $proc.Kill() } catch { $null = $_ }; [void]$proc.WaitForExit(5000); throw ('the process of window {0} did not end in 120 s and was ended' -f $Number) }
        $proc.WaitForExit()
        $line = @(([string]$so.Result -split "`r?`n") | Where-Object { $_ -like 'G9JSON *' })[-1]
        if (-not $line) { throw ('the process of window {0} gave no answer: {1}' -f $Number, ([string]$se.Result).Trim()) }
        $line.Substring(7) | ConvertFrom-Json
    }

    # Window 0 is the warm-up (and carries the "newer show" case); windows 1 to 5 are the samples.
    $script:Windows = @(foreach ($n in 0..5) { & $script:NewWindow $n })
    $script:Samples = @($script:Windows | Select-Object -Skip 1)
    $script:StepMs = {
        param($window, [string]$name)
        $hit = @($window.Steps | Where-Object { $_.Substring(0, $_.LastIndexOf(':')) -eq $name })
        if ($hit.Count -eq 0) { return -1.0 }
        (@($hit | ForEach-Object { [double]::Parse($_.Substring($_.LastIndexOf(':') + 1), [System.Globalization.CultureInfo]::InvariantCulture) }) | Measure-Object -Maximum).Maximum
    }
    $script:OverviewSteps = @('Overview', 'Overview/score', 'Overview/mission', 'Overview/offer', 'Overview/finish')
    foreach ($w in $script:Windows) {
        ('window: show {0} ms; longest time without input {1} ms (ended {2} ms after the show); {3}' -f $w.ShowMs, $w.LongestMs, $w.LongestAt, (@($w.Steps | Where-Object { $_ -like 'Overview*' }) -join '  ')) | Write-Host
    }
    Save-Gui9Dump -Name 'Gui9.FirstOverview' -Value $script:Windows
}

Describe 'GUI-9 item 6 (C3B-20): the first result of a new window' {
    It 'six new windows, each in a process of its own, showed the end of a run of real size: every page filled, the score and the status line said' {
        @($script:Windows).Count | Should -Be 6
        foreach ($w in $script:Windows) {
            $w.Shown | Should -BeTrue
            $w.Rows | Should -BeGreaterThan 200
            $w.Objects | Should -BeGreaterThan 200
            $w.ScoreShown | Should -Not -BeNullOrEmpty
            $w.StatusLine | Should -Be ('Finished: ' + $w.Headline)
            # The tour is offered with the first result of a window with new settings: its notice is part of what is timed.
            $w.TourDoneBefore | Should -BeFalse
            $w.TourDoneAfter | Should -BeTrue
        }
    }
    It 'the Overview is put on screen in five steps, in order, before the other pages' {
        foreach ($w in $script:Windows) {
            $names = @($w.Steps | ForEach-Object { $_.Substring(0, $_.LastIndexOf(':')) })
            @($names | Select-Object -First 5) | Should -Be $script:OverviewSteps
            @($names | Where-Object { $_ -like 'Overview*' }).Count | Should -Be 5
            ($names -join ' ') | Should -Match 'Findings/rows .*Timeline.*Pki.*Done'
        }
    }
    It 'the step <_> of the first Overview holds the window''s thread no longer than 150 ms (median of five new processes after one that is not counted)' -Tag 'Perf' -ForEach @('Overview', 'Overview/score', 'Overview/mission', 'Overview/offer', 'Overview/finish') {
        $name = $_
        $v = [double[]]@($script:Samples | ForEach-Object { & $script:StepMs $_ $name })
        @($v | Where-Object { $_ -lt 0 }).Count | Should -Be 0 -Because ('the step {0} ran in every window' -f $name)
        (Get-TestMedian -Sample $v) | Should -BeLessThan (Get-TestPerfBudget 150) -Because ('{0}: {1}' -f $name, (($v | ForEach-Object { '{0:N0}' -f $_ }) -join ', '))
    }
    It 'during the whole first show the window is never without input for longer than 150 ms (median of five new processes after one that is not counted)' -Tag 'Perf' {
        $v = [double[]]@($script:Samples | ForEach-Object { [double]$_.LongestMs })
        foreach ($w in $script:Samples) { $w.Ticks | Should -BeGreaterThan 20 }
        # A tick is up to 16 ms late (Windows' timer), so a silence reads up to 16 ms longer than the hold inside it.
        (Get-TestMedian -Sample $v) | Should -BeLessThan ((Get-TestPerfBudget 150) + 16) -Because ('longest silence per window: {0} ms; ended {1} ms after the show' -f (($v | ForEach-Object { '{0:N0}' -f $_ }) -join ', '), ((@($script:Samples | ForEach-Object { $_.LongestAt })) -join ', '))
    }
    It 'a newer show between the steps leaves no "Working out the results..." and never says the earlier run''s end' {
        $w = $script:Windows[0]
        $w.QueuedLine | Should -Be 'Working out the results...'
        $w.SupersededLine | Should -Be 'Ready. The results on screen were replaced before the earlier ones were shown.'
        $w.SupersededLineLater | Should -Be $w.SupersededLine
        # The newer show put everything on screen itself; none of the earlier show's queued steps ran after it.
        @($w.SupersededSteps | Where-Object { $_ -like 'Overview/*' }).Count | Should -Be 0
        $w.SupersededScore | Should -Not -BeNullOrEmpty
    }
}
