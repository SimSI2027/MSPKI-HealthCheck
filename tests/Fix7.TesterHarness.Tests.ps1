# FIX-7 V1-31: the developer tester harness (tools\dev\tester, never shipped) has its own chooser step and a live-run step, and looks
# for a saved fix script where the window's status line says it was saved, not next to the results file on show. Since D28 only a
# check run live in the window offers fix scripts, so the fix-script steps take their expectation from the live run, and on a file
# opened from disk they check the read-only report instead. Fails on the old harness. Example paths only.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    $script:Steps6 = Join-Path $script:RepoRoot 'tools\dev\tester\TesterSteps6.ps1'
    $script:Text6 = [System.IO.File]::ReadAllText($script:Steps6)
    # Function definitions only: dot-sourcing the file starts nothing (the window is started by the round runner).
    $script:TesterState = [pscustomobject]@{ Shown = 'C:\nowhere\opened\results.json'; LiveResults = ''; RunsRoot = 'C:\nowhere\runs' }
    . $script:Steps6
}

Describe 'V1-31: the tester harness' {
    It 'has a chooser step and a live-run step' {
        Get-Command Invoke-TesterStepCHOOSER -ErrorAction SilentlyContinue | Should -Not -BeNullOrEmpty
        Get-Command Invoke-TesterStepLIVE -ErrorAction SilentlyContinue | Should -Not -BeNullOrEmpty
    }
    It 'needs no private step: no script under the private folder is named (its expectation DATA file may be, it holds real names)' {
        foreach ($f in @(Get-ChildItem -LiteralPath (Join-Path $script:RepoRoot 'tools\dev\tester') -Filter '*.ps1')) {
            [System.IO.File]::ReadAllText($f.FullName) | Should -Not -Match '(?i)\\private\\[^''"\s]*\.ps1' -Because $f.Name
        }
        $script:Text6 | Should -Not -Match 'Invoke-ChooserDrive'
    }
    It 'reads the saved file from the status line, and only from a "Saved to" line that names a .ps1 that exists' {
        $dir = Join-Path $TestDrive 'out\runs\fix-scripts'; [void][System.IO.Directory]::CreateDirectory($dir)
        $file = Join-Path $dir 'fix-F0001-RP-24.ps1'; [System.IO.File]::WriteAllText($file, '# x')
        Get-TesterSavedFile -Status ('Saved to {0}. It was not opened and not run.' -f $file) | Should -Be $file
        Get-TesterSavedFile -Status ('Saved to {0}. It was not opened and not run. 2 left.' -f $file) | Should -Be $file
        Get-TesterSavedFile -Status ('Saved to {0}. It was not opened and not run.' -f (Join-Path $dir 'missing.ps1')) | Should -Be ''
        Get-TesterSavedFile -Status 'Copied the script to the clipboard.' | Should -Be ''
        Get-TesterSavedFile -Status '' | Should -Be ''
    }
    It 'takes the offers from the live run when there is one, else from the file on show' {
        Get-TesterFixSource | Should -Be 'C:\nowhere\opened\results.json'
        $script:TesterState.LiveResults = 'C:\nowhere\runs\20261206-120000\results.json'
        try { Get-TesterFixSource | Should -Be 'C:\nowhere\runs\20261206-120000\results.json' } finally { $script:TesterState.LiveResults = '' }
    }
    It 'no longer builds the save folder from the results file on show' {
        $script:Text6 | Should -Not -Match "Split-Path -Parent \(\[string\]\`$script:TesterState\.Shown\)\) 'fix-scripts'"
    }
    It 'checks the read-only report (D28) when the fix-script step runs on a file opened from disk' {
        $script:Text6 | Should -Match "F\.0-file"
        $script:Text6 | Should -Match 'offers no fix scripts'
    }
    It 'the harness defines LiveResults in its state' {
        [System.IO.File]::ReadAllText((Join-Path $script:RepoRoot 'tools\dev\tester\TesterUia.ps1')) | Should -Match 'LiveResults\s*='
    }
}
