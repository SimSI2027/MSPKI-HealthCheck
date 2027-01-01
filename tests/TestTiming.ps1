# FIX-14 (ROADMAP G7-10, F13-3): the shared way to time something in a test. One warm-up that is not counted, then five samples, and the
# MEDIAN of the five is held to the budget: one or two slow samples (a pause on a shared desktop, a garbage collection) do not decide the
# result, three slow samples do. The budgets themselves are in the tests and go through Get-TestPerfBudget.
# A file of its own, with no side effects, so that window tests (their own STA runspace) and InModuleScope blocks can dot-source it.

function Get-TestMedian {
    # The middle value of the samples (the mean of the two middle values for an even number).
    param([Parameter(Mandatory = $true)][double[]]$Sample)
    $sorted = @($Sample | Sort-Object)
    $half = [int][math]::Floor($sorted.Count / 2)
    if ($sorted.Count % 2) { return [double]$sorted[$half] }
    return ([double]$sorted[$half - 1] + [double]$sorted[$half]) / 2
}

function Clear-TestTimingMemory {
    # D115: every speed test measures one way. What earlier tests and samples left behind is collected before a sample, not inside it: a
    # collection in the middle of a sample measures the test computer, not the page. No limit is changed by it.
    [GC]::Collect(); [GC]::WaitForPendingFinalizers(); [GC]::Collect()
}

function Measure-TestMedianOfFive {
    # Runs the script block six times: the first is the warm-up. Each run must write exactly one value, the time it measured (setup that
    # is not to be timed goes in the block, outside the stopwatch). Returns the median of the last five. The block gets the run number
    # (0 = warm-up) as its argument. The odd variable names keep the block's own variables from being hidden by this function's.
    param([Parameter(Mandatory = $true)][scriptblock]$MspkiTimedBlock)
    $mspkiTimedValues = @(foreach ($mspkiTimedRun in 0..5) {
            Clear-TestTimingMemory
            $mspkiTimedOutput = @(& $MspkiTimedBlock $mspkiTimedRun)
            if ($mspkiTimedOutput.Count -ne 1) { throw ('Measure-TestMedianOfFive: the block wrote {0} values, expected one time' -f $mspkiTimedOutput.Count) }
            if ($mspkiTimedRun -gt 0) { [double]$mspkiTimedOutput[0] }
        })
    return (Get-TestMedian -Sample $mspkiTimedValues)
}
