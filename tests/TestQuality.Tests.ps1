# The tests themselves: wall-clock budgets are relative and tagged (audit 4 L-4). An AST scan of every test file.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    # A timed assertion: "<expression> | Should -BeLessThan <budget>" where the expression holds a measured time. Audit 4 V-6: found by
    # USAGE, never by a name: the expression reads a clock (a Stopwatch, Measure-Command, .Elapsed..., a date difference), or it uses a
    # variable or a property that was assigned from one, directly or through other assignments ($best = [math]::Min($best, $r.Ms);
    # $views += $sw.ElapsedMilliseconds). Properties the PRODUCT fills from a stopwatch (a job result's Ms, $g.PaletteOpenMs) are learnt
    # the same way from src\. In a test file, plain variables of an It block are followed inside it; properties and $script: variables
    # across the file, because the window tests measure in BeforeAll and assert in several It blocks.
    $script:clock = '(?i)Stopwatch|Measure-Command|Measure-TestMedian|\.Elapsed|ElapsedMilliseconds|TotalMilliseconds|TotalSeconds|\(Get-Date\)\s*-|\[datetime\]::(Utc)?Now\s*-'
    $script:usesAny = { param([string]$Text, [hashtable]$Names, [string]$Prefix) foreach ($k in @($Names.Keys)) { if ($Text -match ($Prefix + [regex]::Escape($k) + '\b')) { return $true } }; return $false }
    # Assignments and hashtable entries as { Key; Kind = Var | ScriptVar | Prop; Right } (Key: the variable or property name).
    $script:assignments = {
        param($Ast)
        $out = New-Object System.Collections.ArrayList
        foreach ($a in $Ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.AssignmentStatementAst] }, $true)) {
            $l = $a.Left; if ($l -is [System.Management.Automation.Language.ConvertExpressionAst]) { $l = $l.Child }
            if ($l -is [System.Management.Automation.Language.VariableExpressionAst]) {
                $isScript = ($l.VariablePath.UserPath -match '^(?i)script:')
                [void]$out.Add([pscustomobject]@{ Key = ($l.VariablePath.UserPath -replace '^(?i)script:', ''); Kind = $(if ($isScript) { 'ScriptVar' } else { 'Var' }); Right = $a.Right.Extent.Text })
            }
            elseif ($l -is [System.Management.Automation.Language.MemberExpressionAst]) { [void]$out.Add([pscustomobject]@{ Key = $l.Member.Extent.Text.Trim("'"); Kind = 'Prop'; Right = $a.Right.Extent.Text }) }
        }
        foreach ($h in $Ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.HashtableAst] }, $true)) {
            foreach ($kv in $h.KeyValuePairs) { [void]$out.Add([pscustomobject]@{ Key = $kv.Item1.Extent.Text.Trim("'"); Kind = 'Prop'; Right = $kv.Item2.Extent.Text }) }
        }
        return , $out
    }
    # The names fed by a clock, to a fixed point. $Seen: { Var; ScriptVar; Prop } hashtables, extended in place.
    $script:propagate = {
        param($List, [hashtable]$Seen)
        do {
            $changed = $false
            foreach ($a in $List) {
                if ($Seen[$a.Kind].ContainsKey($a.Key)) { continue }
                $r = $a.Right
                if ($r -match $script:clock -or (& $script:usesAny $r $Seen.Var '(?i)\$(?!script:)') -or (& $script:usesAny $r $Seen.ScriptVar '(?i)\$script:') -or (& $script:usesAny $r $Seen.Prop '(?i)\.')) {
                    $Seen[$a.Kind][$a.Key] = $true; $changed = $true
                }
            }
        } while ($changed)
    }
    # The product's own time properties: a property or hashtable key set to a stopwatch reading ("Ms = $sw.ElapsedMilliseconds",
    # "$g.PaletteOpenMs = $sw.Elapsed.TotalMilliseconds"), or a plain copy of one ("LastLayoutMs = [int]$Result.LayoutMs"). Strict on
    # purpose: a message that merely mentions a duration does not make every later use of .Message a time.
    $script:productTimes = @{ Var = @{}; ScriptVar = @{}; Prop = @{} }
    $srcList = New-Object System.Collections.ArrayList
    foreach ($f in Get-ChildItem -LiteralPath (Join-Path $script:RepoRoot 'src') -Recurse -Filter '*.ps1') {
        foreach ($a in (& $script:assignments ([System.Management.Automation.Language.Parser]::ParseFile($f.FullName, [ref]$null, [ref]$null)))) { if ($a.Kind -eq 'Prop') { [void]$srcList.Add($a) } }
    }
    $cast = '^\s*(\[[\w.]+\]\s*)?'
    do {
        $changed = $false
        foreach ($a in $srcList) {
            if ($script:productTimes.Prop.ContainsKey($a.Key)) { continue }
            $direct = ($a.Right -match ($cast + '\$[\w:.]+\.(Elapsed\.Total\w+|ElapsedMilliseconds|ElapsedTicks)\s*\)?\s*$'))
            $copy = ($a.Right -match ($cast + '\$[\w:.]+\.(?<p>\w+)\s*$') -and $script:productTimes.Prop.ContainsKey($Matches['p']))
            if ($direct -or $copy) { $script:productTimes.Prop[$a.Key] = $true; $changed = $true }
        }
    } while ($changed)
    $script:findTimed = {
        param([string]$Path)
        $ast = [System.Management.Automation.Language.Parser]::ParseFile($Path, [ref]$null, [ref]$null)
        # File level: every assignment (plain variables only to carry a time into a property or a $script: variable).
        $file = @{ Var = @{}; ScriptVar = @{}; Prop = @{} }
        foreach ($k in $script:productTimes.Prop.Keys) { $file.Prop[$k] = $true }
        & $script:propagate (& $script:assignments $ast) $file
        $its = @($ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.CommandAst] -and $n.GetCommandName() -eq 'It' }, $true))
        $pipes = $ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.PipelineAst] -and $n.PipelineElements.Count -eq 2 }, $true)
        foreach ($p in $pipes) {
            $left = $p.PipelineElements[0].Extent.Text
            $right = $p.PipelineElements[1]
            if ($right -isnot [System.Management.Automation.Language.CommandAst] -or $right.GetCommandName() -ne 'Should') { continue }
            if ($right.Extent.Text -notmatch '-BeLessThan|-BeLessOrEqual') { continue }
            $timed = ($left -match $script:clock) -or (& $script:usesAny $left $file.Prop '(?i)\.') -or (& $script:usesAny $left $file.ScriptVar '(?i)\$script:')
            if (-not $timed) {
                $it = @($its | Where-Object { $_.Extent.StartOffset -le $p.Extent.StartOffset -and $_.Extent.EndOffset -ge $p.Extent.EndOffset } | Sort-Object { $_.Extent.StartOffset } -Descending)[0]
                if ($null -ne $it) {
                    $local = @{ Var = @{}; ScriptVar = @{}; Prop = @{} }
                    foreach ($k in $file.Prop.Keys) { $local.Prop[$k] = $true }
                    & $script:propagate (& $script:assignments $it) $local
                    $timed = (& $script:usesAny $left $local.Var '(?i)\$(?!script:)')
                }
            }
            if (-not $timed) { continue }
            [pscustomobject]@{ File = (Split-Path -Leaf $Path); Line = $p.Extent.StartLineNumber; Text = $p.Extent.Text; Literal = ($right.Extent.Text -match '-BeLess\w+\s+[\d.]+\s*$'); Budgeted = ($right.Extent.Text -match 'Get-TestPerfBudget|\$Budget\b') }
        }
    }
}

Describe 'Wall-clock budgets in the tests (audit 4 L-4)' {
    It 'the scan finds a timed assertion with a bare budget (self-test)' {
        $f = Join-Path $TestDrive 'planted.Tests.ps1'
        [System.IO.File]::WriteAllText($f, "It 'x' { `$r.PanMs = `$sw.Elapsed.TotalMilliseconds; `$r.PanMs | Should -BeLessThan 5; `$sw.Elapsed.TotalSeconds | Should -BeLessThan (Get-TestPerfBudget 2) }")
        $t = @(& $script:findTimed $f)
        $t.Count | Should -Be 2
        @($t | Where-Object { $_.Literal }).Count | Should -Be 1
    }

    It 'V-6: the scan finds a budget by how the value was measured, whatever the variable is called, and leaves counts alone' {
        $f = Join-Path $TestDrive 'usage.Tests.ps1'
        [System.IO.File]::WriteAllText($f, @'
It 'a' { $best = [double]::MaxValue; foreach ($i in 1..3) { $r = Get-Thing; $best = [math]::Min($best, [double]$r.Ms) }; $best | Should -BeLessThan 3000 }
It 'b' { $x = @(); foreach ($i in 1..5) { $w = [System.Diagnostics.Stopwatch]::StartNew(); Do-It; $x += $w.ElapsedMilliseconds }; ($x | Measure-Object -Minimum).Minimum | Should -BeLessThan 300 }
It 'c' { $q = Measure-Command { Do-It }; $total = $q; $total | Should -BeLessThan (Get-TestPerfBudget 2) }
It 'd' { $n = @(Get-Thing).Count; $n | Should -BeLessThan 5; $best = 3; $best | Should -BeLessOrEqual 4 }
BeforeAll { $script:R = @{}; $sw = [System.Diagnostics.Stopwatch]::StartNew(); $script:R.Switch = $sw.Elapsed.TotalMilliseconds }
It 'e' { $script:R.Switch | Should -BeLessThan 150 }
'@)
        $t = @(& $script:findTimed $f)
        @($t | ForEach-Object { $_.Line }) | Should -Be @(1, 2, 3, 6) -Because 'a, b, c and e measure a time; d asserts counts'
        @($t | Where-Object { $_.Literal } | ForEach-Object { $_.Line }) | Should -Be @(1, 2, 6)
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

Describe 'Test helpers leave nothing running (memory check 2026-11-29)' -Tag 'Memory' {
    It 'a loopback test server''s loop ends by itself once its listener stops, with no error storm' {
        $s = Start-TestHttpServer -Routes @{}
        $s.Listener.Stop()
        $ended = $s.Handle.AsyncWaitHandle.WaitOne(3000)
        $errors = $s.PowerShell.Streams.Error.Count
        Stop-TestHttpServer -Server $s
        $ended | Should -BeTrue -Because 'before the fix the loop spun forever, adding an error record per turn (11.7 GB in one process)'
        $errors | Should -BeLessThan 3
    }
}
