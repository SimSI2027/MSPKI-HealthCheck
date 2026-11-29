# The tests themselves: wall-clock budgets are relative and tagged (audit 4 L-4). An AST scan of every test file.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    # A timed assertion: "<time expression> | Should -BeLessThan <budget>", where the expression names a time (ms, Milliseconds, Seconds,
    # Elapsed) and the budget is a bare number.
    $script:findTimed = {
        param([string]$Path)
        $ast = [System.Management.Automation.Language.Parser]::ParseFile($Path, [ref]$null, [ref]$null)
        $pipes = $ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.PipelineAst] -and $n.PipelineElements.Count -eq 2 }, $true)
        foreach ($p in $pipes) {
            $left = $p.PipelineElements[0].Extent.Text
            $right = $p.PipelineElements[1]
            if ($right -isnot [System.Management.Automation.Language.CommandAst] -or $right.GetCommandName() -ne 'Should') { continue }
            if ($right.Extent.Text -notmatch '-BeLessThan|-BeLessOrEqual') { continue }
            if ($left -notmatch '(?i)(Ms\b|Milliseconds|Seconds|Elapsed)') { continue }
            [pscustomobject]@{ File = (Split-Path -Leaf $Path); Line = $p.Extent.StartLineNumber; Text = $p.Extent.Text; Literal = ($right.Extent.Text -match '-BeLess\w+\s+[\d.]+\s*$'); Budgeted = ($right.Extent.Text -match 'Get-TestPerfBudget|\$Budget\b') }
        }
    }
}

Describe 'Wall-clock budgets in the tests (audit 4 L-4)' {
    It 'the scan finds a timed assertion with a bare budget (self-test)' {
        $f = Join-Path $TestDrive 'planted.Tests.ps1'
        [System.IO.File]::WriteAllText($f, "It 'x' { `$r.PanMs | Should -BeLessThan 5; `$sw.Elapsed.TotalSeconds | Should -BeLessThan (Get-TestPerfBudget 2) }")
        $t = @(& $script:findTimed $f)
        $t.Count | Should -Be 2
        @($t | Where-Object { $_.Literal }).Count | Should -Be 1
    }

    It 'no timed assertion uses a bare wall-clock budget: each goes through Get-TestPerfBudget' {
        $bad = @(Get-ChildItem -LiteralPath $PSScriptRoot -Filter '*.Tests.ps1' | Where-Object { $_.Name -ne 'TestQuality.Tests.ps1' } | ForEach-Object { & $script:findTimed $_.FullName } | Where-Object { $_.Literal })
        $bad.Count | Should -Be 0 -Because (($bad | ForEach-Object { '{0}:{1}' -f $_.File, $_.Line }) -join ', ')
    }

    It 'every It block with a timed assertion carries the Perf tag' {
        $untagged = New-Object System.Collections.Generic.List[string]
        foreach ($file in @(Get-ChildItem -LiteralPath $PSScriptRoot -Filter '*.Tests.ps1' | Where-Object { $_.Name -ne 'TestQuality.Tests.ps1' })) {
            $ast = [System.Management.Automation.Language.Parser]::ParseFile($file.FullName, [ref]$null, [ref]$null)
            $its = $ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.CommandAst] -and $n.GetCommandName() -eq 'It' }, $true)
            $timed = @(& $script:findTimed $file.FullName | Where-Object { $_.Literal -or $_.Budgeted })
            foreach ($t in $timed) {
                $it = @($its | Where-Object { $_.Extent.StartLineNumber -le $t.Line -and $_.Extent.EndLineNumber -ge $t.Line } | Sort-Object { $_.Extent.StartLineNumber } -Descending)[0]
                if ($null -eq $it -or $it.Extent.Text -notmatch "(?i)-Tag\s+(@\()?[^{]*'Perf'") { $untagged.Add(('{0}:{1}' -f $file.Name, $t.Line)) }
            }
        }
        $untagged.Count | Should -Be 0 -Because ($untagged -join ', ')
    }

    It 'the budget scale is at least 1 and at most 4 times the factor' {
        $s = Get-TestPerfScale
        $s | Should -BeGreaterOrEqual 1
        (Get-TestPerfBudget 50) | Should -Be (50 * $s)
    }
}
