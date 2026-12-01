# FIX-4 C1: the coverage table in docs/FIX-MODE.md section 11 lists every diagnosis topic exactly once, and its "Offerable fix script"
# rows are true: each named entry is offerable and a recorded lab finding with that topic maps to it (tests/fixtures/fix-findings.json).

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $fm = [System.IO.File]::ReadAllText((Join-Path $script:RepoRoot 'docs\FIX-MODE.md'), [System.Text.Encoding]::UTF8)
    $i = $fm.IndexOf('## 11. Coverage of the fix catalog')
    $script:Section = $(if ($i -ge 0) { $fm.Substring($i) } else { '' })
    $script:Rows = @([regex]::Matches($script:Section, '(?m)^\| `([A-Z0-9_]+)` \| ([^|]+) \| ([^\r\n]*) \|\s*$') | ForEach-Object {
            [pscustomobject]@{ Topic = $_.Groups[1].Value; Coverage = $_.Groups[2].Value.Trim(); Detail = $_.Groups[3].Value.Trim() } })
    $script:Topics = @(Get-ChildItem -LiteralPath (Join-Path $script:RepoRoot 'src\Knowledge') -Filter 'Diagnosis.Topics.*.psd1' | ForEach-Object { @((Import-PowerShellDataFile $_.FullName).Keys) })
    $script:Catalog = @(& (Get-Module MspkiHealthCheck) { Get-MspkiFixScriptCatalog -Reload })
    $script:Recorded = @((Get-Content -LiteralPath (Join-Path $script:RepoRoot 'tests\fixtures\fix-findings.json') -Raw -Encoding UTF8 | ConvertFrom-Json) | ForEach-Object { $_ })
}

Describe 'C1: the fix coverage table' {
    It 'lists every diagnosis topic exactly once, and nothing else' {
        $script:Rows.Count | Should -BeGreaterThan 100
        @($script:Rows | Group-Object Topic | Where-Object { $_.Count -gt 1 } | ForEach-Object Name) | Should -BeNullOrEmpty
        @($script:Topics | Where-Object { @($script:Rows.Topic) -notcontains $_ }) | Should -BeNullOrEmpty
        @($script:Rows.Topic | Where-Object { $script:Topics -notcontains $_ }) | Should -BeNullOrEmpty
    }
    It 'uses the four coverage classes, says why for every row that is not offerable, and counts them right' {
        foreach ($r in $script:Rows) {
            $r.Coverage | Should -BeIn @('Offerable fix script', 'Guided steps only', 'Nothing yet', 'Nothing to repair')
            if ($r.Coverage -ne 'Offerable fix script') { $r.Detail | Should -Not -BeNullOrEmpty -Because $r.Topic }
        }
        $m = [regex]::Match($script:Section, 'Counts: (\d+) topics; offerable fix script (\d+); guided steps only (\d+); nothing yet (\d+); nothing to repair (\d+)\.')
        $m.Success | Should -BeTrue
        [int]$m.Groups[1].Value | Should -Be $script:Rows.Count
        [int]$m.Groups[2].Value | Should -Be @($script:Rows | Where-Object Coverage -eq 'Offerable fix script').Count
        [int]$m.Groups[3].Value | Should -Be @($script:Rows | Where-Object Coverage -eq 'Guided steps only').Count
        [int]$m.Groups[4].Value | Should -Be @($script:Rows | Where-Object Coverage -eq 'Nothing yet').Count
        [int]$m.Groups[5].Value | Should -Be @($script:Rows | Where-Object Coverage -eq 'Nothing to repair').Count
    }
    It 'names, for each offerable row, only offerable entries that a recorded lab finding with that topic maps to' {
        foreach ($r in @($script:Rows | Where-Object Coverage -eq 'Offerable fix script')) {
            $ids = @([regex]::Matches($r.Detail, 'RP-\d\d') | ForEach-Object Value | Select-Object -Unique)
            $ids.Count | Should -BeGreaterThan 0 -Because $r.Topic
            foreach ($id in $ids) {
                $e = @($script:Catalog | Where-Object { $_.Id -eq $id })[0]
                $e.Offerable | Should -BeTrue -Because ('{0} ({1})' -f $id, $r.Topic)
                @($script:Recorded | Where-Object { $_.Entry -eq $id -and $_.Topic -eq $r.Topic }).Count | Should -BeGreaterThan 0 -Because ('{0} is mapped to {1} by a recorded finding' -f $id, $r.Topic)
            }
        }
    }
    It 'classes every topic that a recorded finding maps to an offerable entry as offerable' {
        $off = @($script:Catalog | Where-Object { $_.Offerable } | ForEach-Object Id)
        foreach ($t in @($script:Recorded | Where-Object { $off -contains $_.Entry } | ForEach-Object Topic | Select-Object -Unique)) {
            @($script:Rows | Where-Object { $_.Topic -eq $t })[0].Coverage | Should -Be 'Offerable fix script' -Because $t
        }
    }
}
