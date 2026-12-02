# Runs last (Pester runs the files of a folder in name order; after zzz-KeyStoreLeftovers). RECOVER-1 (2026-12-02): the suite must leave
# nothing running and nothing on the desktop. Fails when any test tried to show a dialog or hand a file to the shell (the GUI seam refused
# it), when a window script ran over its time limit, or when this test process still has a window or a child process, or another
# process or window of the product or its tests is still there. tests\Invoke-MspkiTestSuite.ps1 repeats the desktop check after the
# test process has ended. How to close leftovers by hand: docs\TESTING.md ("Leave nothing running").

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
}

Describe 'The suite leaves nothing running' {
    It 'no test tried to show a message box or file dialog, or to hand a file to the shell' {
        $g = @([System.AppDomain]::CurrentDomain.GetData('MspkiTestDialogGuard'))
        $g.Count | Should -Be 0 -Because ('refused during the suite: ' + ($g -join ' | '))
    }

    It 'no window script ran over its time limit' {
        $t = @([System.AppDomain]::CurrentDomain.GetData('MspkiTestWindowTimeouts'))
        $t.Count | Should -Be 0 -Because ($t -join ' | ')
    }

    It 'no window, child process, or other process of the product or its tests is left' {
        $left = @()
        # Windows close asynchronously: allow a few seconds before calling something a leftover.
        $sw = [System.Diagnostics.Stopwatch]::StartNew()
        do {
            $left = @(Get-TestLeftover)
            if ($left.Count -eq 0) { break }
            Start-Sleep -Milliseconds 500
        } while ($sw.Elapsed.TotalSeconds -lt 10)
        $left.Count | Should -Be 0 -Because ('left: ' + (@($left | ForEach-Object { $_.What }) -join ' | '))
    }
}
