# LAB-5 step 0: the test harness (tests\Invoke-MspkiTestSuite.ps1) reports the desktop size with -CheckOnly, and a FULL suite refuses to
# start on a desktop smaller than 1920 x 1080 (the wide-screen GUI checks size their window to 1920 x 1080, and Windows limits a window to
# the desktop: FIX-8 section 7). The refusal is one clear line and a distinct exit code (4); it runs no test, so nothing counts as failed.
# A partial run (-Path naming files) is never refused.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    $script:Harness = Join-Path $PSScriptRoot 'Invoke-MspkiTestSuite.ps1'
    $script:PsExe = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
}

Describe 'Desktop size helpers (TestHelpers.ps1)' {
    It 'measures the desktop as two positive whole numbers' {
        $d = Get-TestDesktopSize
        $d.Width | Should -BeGreaterThan 0
        $d.Height | Should -BeGreaterThan 0
        $d.Width | Should -BeOfType [int]
    }
    It 'accepts 1920 x 1080 and larger, and refuses anything narrower or lower' {
        Test-TestDesktopLargeEnough -Width 1920 -Height 1080 | Should -BeTrue
        Test-TestDesktopLargeEnough -Width 3840 -Height 1080 | Should -BeTrue
        Test-TestDesktopLargeEnough -Width 1919 -Height 1080 | Should -BeFalse
        Test-TestDesktopLargeEnough -Width 1920 -Height 1079 | Should -BeFalse
        Test-TestDesktopLargeEnough -Width 1366 -Height 768 | Should -BeFalse
    }
    It 'treats no path, or the tests folder itself, as a full suite, and named files as a partial run' {
        $tests = $PSScriptRoot
        Test-TestFullSuitePath -Path @() -TestsFolder $tests | Should -BeTrue
        Test-TestFullSuitePath -Path @($tests) -TestsFolder $tests | Should -BeTrue
        Test-TestFullSuitePath -Path @($tests + '\') -TestsFolder $tests | Should -BeTrue
        Test-TestFullSuitePath -Path @((Join-Path $tests 'Hygiene.Tests.ps1')) -TestsFolder $tests | Should -BeFalse
    }
}

Describe 'The harness' {
    It '-CheckOnly reports the desktop size on one line' {
        $out = & $script:PsExe -NoProfile -NonInteractive -File $script:Harness -CheckOnly
        @($out | Where-Object { $_ -match '^Desktop: \d+ x \d+' }).Count | Should -Be 1
    }
    It 'refuses a full suite below 1920 x 1080 with one clear line and exit code 4, and runs no test' {
        $result = Join-Path $TestDrive 'refused.txt'
        $out = @(& $script:PsExe -NoProfile -NonInteractive -File $script:Harness -AssumeDesktopSize 1366x768 -ResultFile $result)
        $code = $LASTEXITCODE
        $code | Should -Be 4
        @($out | Where-Object { $_ -match '^Full suite refused: the desktop is 1366 x 768' }).Count | Should -Be 1
        @($out | Where-Object { $_ -match '^Suite: ' }).Count | Should -Be 0
        Test-Path -LiteralPath $result | Should -BeFalse
    }
}
