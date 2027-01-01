# FIX-14: the shared timing helper (tests\TestTiming.ps1). The "times" here are given, not measured, so the result is exact.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
}

Describe 'Measure-TestMedianOfFive: the median of five after one warm-up' {
    It 'passes with one slow outlier in the five samples' -Tag 'Perf' {
        $times = @(10, 10, 10, 100000, 10, 10)
        $medianMs = Measure-TestMedianOfFive { param($run) $times[$run] }
        $medianMs | Should -Be 10
        $medianMs | Should -BeLessThan (Get-TestPerfBudget 50)
    }
    It 'fails with three slow samples in the five' -Tag 'Perf' {
        $times = @(10, 100000, 10, 100000, 10, 100000)
        $medianMs = Measure-TestMedianOfFive { param($run) $times[$run] }
        $medianMs | Should -Be 100000
        { $medianMs | Should -BeLessThan (Get-TestPerfBudget 50) } | Should -Throw
    }
    It 'runs six times and does not count the warm-up' {
        $seen = New-Object System.Collections.ArrayList
        $m = Measure-TestMedianOfFive { param($run) [void]$seen.Add($run); if ($run -eq 0) { 100000 } else { $run } }
        ($seen -join ',') | Should -Be '0,1,2,3,4,5'
        $m | Should -Be 3
    }
    It 'refuses a block that writes anything besides its one time' {
        { Measure-TestMedianOfFive { 'stray'; 5 } } | Should -Throw '*wrote 2 values*'
        { Measure-TestMedianOfFive { } } | Should -Throw '*wrote 0 values*'
    }
    It 'Get-TestMedian takes the middle value, or the mean of the two middle ones' {
        Get-TestMedian -Sample 3, 1, 2 | Should -Be 2
        Get-TestMedian -Sample 4, 1, 3, 2 | Should -Be 2.5
    }
}

Describe 'D115: every speed test measures one way' {
    BeforeAll { $script:PerfFiles = @(Get-ChildItem -LiteralPath $PSScriptRoot -Filter '*.Tests.ps1' | Where-Object { [IO.File]::ReadAllText($_.FullName) -match "-Tag 'Perf'" }) }
    It 'clears memory before the warm-up and before each of the five samples' {
        Mock Clear-TestTimingMemory { }
        [void](Measure-TestMedianOfFive { 1 })
        Should -Invoke Clear-TestTimingMemory -Times 6 -Exactly
    }
    It 'every file with a speed test uses the shared measurement, or clears memory with the shared function before its own samples' {
        $script:PerfFiles.Count | Should -BeGreaterThan 15
        # Model.Tests.ps1 and the like measure inside InModuleScope with the same function.
        @($script:PerfFiles | Where-Object { [IO.File]::ReadAllText($_.FullName) -notmatch 'Measure-TestMedianOfFive|Clear-TestTimingMemory' } | ForEach-Object { $_.Name }) | Should -BeNullOrEmpty
    }
    It 'no speed test takes the best of some samples, a median of another number, or clears memory in a way of its own' {
        $odd = foreach ($f in $script:PerfFiles) {
            $t = [IO.File]::ReadAllText($f.FullName)
            if ($f.Name -eq 'Fix14.Timing.Tests.ps1') { continue }
            if ($t -match 'best of \d|\$best = \[double\]::MaxValue|Measure-TestMedian \{') { '{0}: best of some samples' -f $f.Name }
            if ($t -match '\[GC\]::Collect\(\); \[GC\]::WaitForPendingFinalizers\(\); (Wait-MspkiGuiIdle[^;]*; )?(\$c\.n\+\+; )?\$sw') { '{0}: its own clearing' -f $f.Name }
        }
        @($odd) | Should -BeNullOrEmpty
    }
}
