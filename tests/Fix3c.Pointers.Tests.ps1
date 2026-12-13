# FIX-3C item 5 (CHECK-3C C3C-04): advice points only to things the user has. Every document that a text of the product names is in the
# release zip (the list of tools\dev\New-MspkiRelease.ps1), and every fix script it names is one the catalog offers (State Offerable).
# The texts come from the files themselves (tests\UserWords.ps1), so a new text is covered the day it is written.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    . (Join-Path $PSScriptRoot 'UserWords.ps1')
    # The zip's files, read from the release script as strings (nothing of it is run): what it packs, and what it requires.
    $ast = [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $script:RepoRoot 'tools\dev\New-MspkiRelease.ps1'), [ref]$null, [ref]$null)
    $script:Shipped = @(foreach ($a in $ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.AssignmentStatementAst] -and $n.Left -is [System.Management.Automation.Language.VariableExpressionAst] }, $true)) {
            if ($a.Left.VariablePath.UserPath -in 'linkedDocs', 'linkedMedia', 'paths') {
                $a.Right.FindAll({ param($n) $n -is [System.Management.Automation.Language.StringConstantExpressionAst] }, $true) | ForEach-Object { $_.Value }
            }
        }) | Sort-Object -Unique
    $script:Entries = @(foreach ($f in Get-ChildItem -LiteralPath (Join-Path $script:RepoRoot 'src\Knowledge') -Filter 'FixScripts.*.psd1') { (Import-PowerShellDataFile -LiteralPath $f.FullName).Entries })
    $script:Offered = @($script:Entries | Where-Object { $_.State -ceq 'Offerable' } | ForEach-Object { [string]$_.Id })
    # A document that is named by words and not by its file name.
    $script:ByWords = [ordered]@{ '(?i)\bplaybook\b' = 'docs/REMEDIATION-PLAYBOOK.md'; '(?i)\buser guide\b' = 'docs/USER-GUIDE.md'; '(?i)\bchangelog\b' = 'docs/CHANGELOG.md' }
    # What is wrong with one text: a document that does not ship, a script that is not offered. Nothing when it is fine.
    $script:Wrong = {
        param([string]$Text, [switch]$IdsOnly)
        if (-not $IdsOnly) {
            foreach ($m in [regex]::Matches($Text, '(?i)(?<![\w*])((?:[\w-]+[\\/])*[\w-]+\.md)\b')) {
                $d = $m.Groups[1].Value -replace '\\', '/'
                # The Migration Planner writes these two itself, beside the results: the user has them, the zip does not ship them.
                if ($d -cin 'migration-plan.md', 'migration-compare.md') { continue }
                if (@($script:Shipped | Where-Object { $_ -eq $d -or $_ -like ('*/' + $d) }).Count -eq 0) { 'names {0}, which is not in the release zip' -f $d }
            }
            foreach ($k in $script:ByWords.Keys) { if ($Text -match $k -and $script:Shipped -notcontains $script:ByWords[$k]) { 'names the {0} ({1}), which is not in the release zip' -f $Matches[0], $script:ByWords[$k] } }
        }
        foreach ($m in [regex]::Matches($Text, '\bRP-\d{2}\b')) { if ($script:Offered -notcontains $m.Value) { 'names {0}, which the catalog does not offer' -f $m.Value } }
    }
    $script:Hits = { param([string]$File, $Texts, [switch]$IdsOnly) foreach ($t in @($Texts)) { foreach ($w in @(& $script:Wrong $t.Text -IdsOnly:$IdsOnly)) { '{0}:{1} {2}' -f $File, $t.Line, $w } } }
}

Describe 'The scan finds what it must find' {
    It 'reads the file list of the release script and the states of the catalog' {
        foreach ($d in 'README.md', 'docs/USER-GUIDE.md', 'docs/TESTING.md', 'docs/HOWTO/watch-list.md', 'docs/HOWTO/quantum-readiness.md') { $script:Shipped | Should -Contain $d }
        $script:Shipped | Should -Not -Contain 'docs/REMEDIATION-PLAYBOOK.md'
        $script:Entries.Count | Should -Be 44
        $script:Offered.Count | Should -BeGreaterThan 20
    }
    It '"<Text>": <Count> wrong' -ForEach @(
        @{ Text = 'a tested script is in the remediation playbook'; Count = 1 }
        @{ Text = 'see docs\FIX-MODE.md'; Count = 1 }
        @{ Text = 'the fix script RP-33 does this'; Count = 1 }
        @{ Text = 'see docs/USER-GUIDE.md and the user guide'; Count = 0 }
        @{ Text = 'TESTING.md walks you through'; Count = 0 }
        @{ Text = 'the plan is in migration-plan.md'; Count = 0 }
        @{ Text = 'see docs/migration-plan.md'; Count = 1 }
        @{ Text = 'the fix script RP-21 does this'; Count = 0 }
    ) { @(& $script:Wrong $Text).Count | Should -Be $Count }
}

Describe 'C3C-04: advice points only to what the user has' {
    It 'the engine, the window code, the reporters and the knowledge files' {
        $files = @(Get-ChildItem -LiteralPath (Join-Path $script:RepoRoot 'src') -Recurse -File | Where-Object { $_.Extension -in @('.ps1', '.psm1', '.psd1') -and $_.Name -notlike 'FixScripts.*.psd1' -and $_.Name -ne 'FixCoverage.psd1' })
        $files.Count | Should -BeGreaterThan 100
        $hits = @(foreach ($f in $files) { & $script:Hits $f.Name @(Get-MspkiCodeText -Path $f.FullName) })
        $hits | Should -BeNullOrEmpty -Because ("`n" + ($hits -join "`n"))
    }
    It 'the reasons of the coverage table that are shown (a topic with "NothingYet" shows a fixed sentence instead)' {
        $c = Import-PowerShellDataFile -LiteralPath (Join-Path $script:RepoRoot 'src\Knowledge\FixCoverage.psd1')
        $table = $(if ($c.ContainsKey('Topics')) { $c.Topics } else { $c })
        $shown = @($table.Keys | Where-Object { $table[$_] -is [System.Collections.IDictionary] -and [string]$table[$_].Coverage -ne 'NothingYet' })
        $shown.Count | Should -BeGreaterThan 20
        $hits = @(foreach ($k in $shown) { & $script:Hits ('FixCoverage ' + $k) @([pscustomobject]@{ Line = 0; Text = [string]$table[$k].Why }) })
        $hits | Should -BeNullOrEmpty -Because ("`n" + ($hits -join "`n"))
    }
    It 'the XAML files, the two entry scripts with their help, and the example data' {
        $hits = @(
            foreach ($f in Get-ChildItem -LiteralPath (Join-Path $script:RepoRoot 'src\Gui') -Filter '*.xaml' -File) { & $script:Hits $f.Name @(Get-MspkiXamlText -Path $f.FullName) }
            foreach ($n in 'Invoke-MspkiHealthCheck.ps1', 'Start-MspkiHealthCheckGui.ps1') { & $script:Hits $n @(Get-MspkiCodeText -Path (Join-Path $script:RepoRoot $n) -Help) }
            $demo = [System.IO.File]::ReadAllText((Join-Path $script:RepoRoot 'tests\fixtures\demo-results.json'), [System.Text.Encoding]::UTF8)
            & $script:Hits 'demo-results.json' @([pscustomobject]@{ Line = 0; Text = $demo })
        )
        $hits | Should -BeNullOrEmpty -Because ("`n" + ($hits -join "`n"))
    }
    It 'an offered fix script names no script that is not offered' {
        $hits = @(foreach ($e in $script:Entries) { if ($e.State -ceq 'Offerable') { & $script:Hits ('catalog ' + $e.Id) @(Get-MspkiDataText -Data $e -Skip @('Proof')) -IdsOnly } })
        $hits | Should -BeNullOrEmpty -Because ("`n" + ($hits -join "`n"))
    }
}