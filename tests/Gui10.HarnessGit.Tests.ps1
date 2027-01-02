# GUI-10 item 0b: the test harness and git. The release and history tests need git. A full suite that started without git lost an hour
# before it said so. Now the harness looks for git on the path and in its usual places, adds the folder it found to the path of the test
# process, and refuses a full suite within seconds, in plain words, when there is no git (exit code 4, no test run, nothing failed).

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    $script:Harness = Join-Path $PSScriptRoot 'Invoke-MspkiTestSuite.ps1'
    $script:PsExe = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $script:RepoRoot = Split-Path -Parent $PSScriptRoot
    # A path with Windows only: no git on it, whatever the session that runs the tests has.
    $script:BarePath = (Join-Path $env:SystemRoot 'System32') + ';' + $env:SystemRoot + ';' + (Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0')
    # The real git of this computer (the folder that holds git.exe), if it has one.
    $script:RealGit = ''
    $cmd = Get-Command git.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($cmd) { $script:RealGit = Split-Path -Parent $cmd.Source }
    else { $found = Find-TestGit -Places (Get-TestGitPlace -RepoRoot $script:RepoRoot); if ($found) { $script:RealGit = $found.Folder } }
    function Invoke-HarnessBare {
        # Runs the harness in its own process with the bare path and returns its output lines and exit code.
        param([string[]]$Arguments)
        $keep = $env:PATH
        try {
            $env:PATH = $script:BarePath
            $lines = @(& $script:PsExe -NoProfile -NonInteractive -File $script:Harness @Arguments)
            [pscustomobject]@{ Lines = $lines; Code = $LASTEXITCODE }
        }
        finally { $env:PATH = $keep }
    }
}

Describe 'Finding git (TestHelpers.ps1)' {
    It 'names the usual places: the Git for Windows folders and a portable copy beside the repository' {
        $places = @(Get-TestGitPlace -RepoRoot $script:RepoRoot)
        $places.Count | Should -BeGreaterThan 2
        @($places | Where-Object { $_ -like '*\Git\cmd' }).Count | Should -BeGreaterThan 0
        @($places | Where-Object { $_ -like '*\tools\PortableGit\cmd' }).Count | Should -BeGreaterThan 0
    }
    It 'finds nothing when git is neither on the path nor in a named place' {
        $empty = Join-Path $TestDrive 'empty'; [void][System.IO.Directory]::CreateDirectory($empty)
        Find-TestGit -Places @($empty) -SearchPath $script:BarePath | Should -BeNullOrEmpty
    }
    It 'finds git on the path first and says that nothing has to be added' {
        if (-not $script:RealGit) { Set-ItResult -Skipped -Because 'this computer has no git'; return }
        $g = Find-TestGit -Places @() -SearchPath ($script:BarePath + ';' + $script:RealGit)
        $g.Folder.TrimEnd('\') | Should -Be $script:RealGit.TrimEnd('\')
        $g.OnPath | Should -BeTrue
    }
    It 'finds git in a named place when the path has none' {
        if (-not $script:RealGit) { Set-ItResult -Skipped -Because 'this computer has no git'; return }
        $g = Find-TestGit -Places @((Join-Path $TestDrive 'nothing-here'), $script:RealGit) -SearchPath $script:BarePath
        $g.Folder.TrimEnd('\') | Should -Be $script:RealGit.TrimEnd('\')
        $g.OnPath | Should -BeFalse
    }
}

Describe 'The harness and git' {
    It 'refuses a full suite without git in one plain line, exit code 4, and runs no test' {
        $empty = Join-Path $TestDrive 'no-git'; [void][System.IO.Directory]::CreateDirectory($empty)
        $result = Join-Path $TestDrive 'refused-git.txt'
        # -TimeoutMinutes 1 is a safety net only: if the refusal were missing, a full suite would start inside this test.
        $r = Invoke-HarnessBare -Arguments @('-AssumeDesktopSize', '1920x1080', '-AssumeGitPlaces', $empty, '-TimeoutMinutes', '1', '-ResultFile', $result)
        $r.Code | Should -Be 4
        $line = @($r.Lines | Where-Object { $_ -match '^Full suite refused: git was not found' })
        $line.Count | Should -Be 1
        $line[0] | Should -Match 'No test was run \(nothing failed\)'
        $line[0] | Should -Match 'put git on the path'
        @($r.Lines | Where-Object { $_ -match '^Suite: ' }).Count | Should -Be 0
        Test-Path -LiteralPath $result | Should -BeFalse
    }
    It 'the refusal for a small desktop still comes first and is unchanged' {
        $empty = Join-Path $TestDrive 'no-git2'; [void][System.IO.Directory]::CreateDirectory($empty)
        $r = Invoke-HarnessBare -Arguments @('-AssumeDesktopSize', '1366x768', '-AssumeGitPlaces', $empty, '-TimeoutMinutes', '1', '-ResultFile', (Join-Path $TestDrive 'refused-both.txt'))
        $r.Code | Should -Be 4
        @($r.Lines | Where-Object { $_ -match '^Full suite refused: the desktop is 1366 x 768' }).Count | Should -Be 1
    }
    It '-CheckOnly says on one line whether git was found, and where' {
        $empty = Join-Path $TestDrive 'no-git3'; [void][System.IO.Directory]::CreateDirectory($empty)
        $r = Invoke-HarnessBare -Arguments @('-CheckOnly', '-AssumeGitPlaces', $empty)
        @($r.Lines | Where-Object { $_ -match '^Git: not found' }).Count | Should -Be 1
        if ($script:RealGit) {
            $r2 = Invoke-HarnessBare -Arguments @('-CheckOnly', '-AssumeGitPlaces', $script:RealGit)
            @($r2.Lines | Where-Object { $_ -match '^Git: found in ' }).Count | Should -Be 1
        }
    }
    It 'a run of named files gets the git it found on the path of the test process' {
        if (-not $script:RealGit) { Set-ItResult -Skipped -Because 'this computer has no git'; return }
        $folder = Join-Path $TestDrive 'one'; [void][System.IO.Directory]::CreateDirectory($folder)
        $file = Join-Path $folder 'SeesGit.Tests.ps1'
        $body = @'
Describe 'The test process' {
    It 'can start git and git can read the repository' {
        (Get-Command git.exe -CommandType Application -ErrorAction SilentlyContinue) | Should -Not -BeNullOrEmpty
        $top = & git.exe -C $env:MSPKI_TEST_REPO rev-parse --is-inside-work-tree
        $LASTEXITCODE | Should -Be 0
        "$top".Trim() | Should -Be 'true'
    }
}
'@
        [System.IO.File]::WriteAllText($file, $body, (New-Object System.Text.UTF8Encoding($false)))
        $keepRepo = $env:MSPKI_TEST_REPO
        try {
            $env:MSPKI_TEST_REPO = $script:RepoRoot
            $r = Invoke-HarnessBare -Arguments @('-Path', $file, '-AssumeGitPlaces', $script:RealGit, '-TimeoutMinutes', '3', '-ResultFile', (Join-Path $TestDrive 'one.txt'))
        }
        finally { $env:MSPKI_TEST_REPO = $keepRepo }
        @($r.Lines | Where-Object { $_ -match '^Git: found in ' }).Count | Should -Be 1
        @($r.Lines | Where-Object { $_ -match '^Suite: run 1, passed 1, failed 0' }).Count | Should -Be 1
    }
}
