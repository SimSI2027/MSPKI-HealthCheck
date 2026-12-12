# FIX-3 C1 (REVIEW-GUI-1 recommendation 7): one call renders the frame set an honest review needs. Developer tool only
# (tools\dev\Render-MspkiReviewSet.ps1). These checks are static or stop before anything is rendered; the full set is rendered by hand.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    $script:Tool = Join-Path $script:RepoRoot 'tools\dev\Render-MspkiReviewSet.ps1'
    $script:Text = $(if (Test-Path -LiteralPath $script:Tool) { [System.IO.File]::ReadAllText($script:Tool) } else { '' })
    $script:Run = {
        param([bool]$UserIsAdmin, [bool]$AdminIsAdmin, [string]$Output = '')
        $u = Join-Path $TestDrive 'u.json'; $a = Join-Path $TestDrive 'a.json'
        [System.IO.File]::WriteAllText($u, ('{{"RunInfo":{{"IsAdmin":{0}}}}}' -f $UserIsAdmin.ToString().ToLowerInvariant()))
        [System.IO.File]::WriteAllText($a, ('{{"RunInfo":{{"IsAdmin":{0}}}}}' -f $AdminIsAdmin.ToString().ToLowerInvariant()))
        $args2 = @('-NoProfile', '-File', $script:Tool, '-UserResults', $u, '-AdminResults', $a)
        if ($Output) { $args2 += @('-Output', $Output) }
        $o = & powershell.exe @args2 2>&1 | Out-String
        return [pscustomobject]@{ Code = $LASTEXITCODE; Text = $o }
    }
}

Describe 'C1: the review-set renderer' {
    It 'exists and parses' {
        Test-Path -LiteralPath $script:Tool | Should -BeTrue
        $e = $null; [void][System.Management.Automation.Language.Parser]::ParseFile($script:Tool, [ref]$null, [ref]$e); @($e).Count | Should -Be 0
    }
    It 'renders a normal-user run, an administrator run, the simulator sample and every issued-certificate state, light and dark, at both sizes' {
        foreach ($s in "'user'", "'admin'", "'sample'", "IssuedState Read", "'NotRequested', 'ComponentMissing', 'Denied', 'Capped', 'Partial'", "@('Light', 'Dark')", "@('min', 'fhd')", '-SnapshotMinimum', "'1920', '-SnapshotHeight', '1080'") {
            $script:Text | Should -Match ([regex]::Escape($s))
        }
    }
    It 'renders the sample with a watch-list and the sets at 125 % and 150 % scaling too (GUI-7)' {
        foreach ($s in "-Name 'certs'", "Name = 'certs'", "'s125', '1536', '864', '1.25'", "'s150', '1280', '720', '1.5'", '-SnapshotScale') {
            $script:Text | Should -Match ([regex]::Escape($s))
        }
    }
    It 'writes the commit and the size of the desktop into the index, the size as the test harness measures it (GUI-9)' {
        $script:Text | Should -Match ([regex]::Escape('rev-parse --short HEAD'))
        $script:Text | Should -Match ([regex]::Escape("tests\Invoke-MspkiTestSuite.ps1') -CheckOnly"))
        $script:Text | Should -Match ([regex]::Escape("-like 'Desktop:*'"))
        $script:Text | Should -Match ([regex]::Escape('Desktop: not measured'))
    }
    It 'refuses a "normal-user" run made by an administrator, and an "administrator" run that is not one' {
        $r = & $script:Run $true $true
        $r.Code | Should -Not -Be 0; $r.Text | Should -Match 'UserResults is an administrator run'
        $r = & $script:Run $false $false
        $r.Code | Should -Not -Be 0; $r.Text | Should -Match 'AdminResults is not an administrator run'
    }
    It 'writes only under out\' {
        $r = & $script:Run $false $true (Join-Path $TestDrive 'elsewhere')
        $r.Code | Should -Not -Be 0; $r.Text | Should -Match 'written only under'
    }
    It 'is never referenced by the product' {
        foreach ($f in @(Get-ChildItem -Path (Join-Path $script:RepoRoot 'src') -Recurse -File) + @(Get-Item (Join-Path $script:RepoRoot 'Start-MspkiHealthCheckGui.ps1'), (Join-Path $script:RepoRoot 'Invoke-MspkiHealthCheck.ps1'))) {
            [System.IO.File]::ReadAllText($f.FullName) | Should -Not -Match 'Render-MspkiReviewSet' -Because $f.Name
        }
    }
}
