# FIX-4C (CHECK-4B C4B-05): wherever an offline-root import is shown, the user is told plainly that a file forged consistently cannot be
# detected, and what that means for trusting it. The files are written by the product's own functions (tests\MigrationRealFiles.ps1); the
# plan is built, written and read with the product's own planner and writers. example.test names only.
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    . (Join-Path $PSScriptRoot 'MigrationFixture.ps1')
    . (Join-Path $PSScriptRoot 'MigrationRealFiles.ps1')
    $script:Run = & $script:RealRunOf
    # The two halves of the sentence: what cannot be detected, and what that means for trusting the file.
    $script:Cannot = '(?i)forged with care, consistently in every place, cannot be told from a genuine one'
    $script:Means = '(?i)only as trustworthy as the file'
    $script:Plain = { param([string]$t) ($t -replace '<[^>]+>', ' ' -replace '&#39;|&apos;', "'" -replace '\s+', ' ') }
    $script:Ev = InModuleScope MspkiHealthCheck -Parameters @{ P = (& $script:FileOf); R = $script:Run; N = $script:Now } { param($P, $R, $N) Import-MspkiOfflineRootEvidence -Path $P -Results $R -Now $N }
    $script:PlanOf = { param($Evidence, [string]$Server = 'Example Root CA')
        InModuleScope MspkiHealthCheck -Parameters @{ R = $script:Run; S = $Server; E = $Evidence; N = $script:Now } { param($R, $S, $E, $N) New-MspkiMigrationPlan -Results $R -Server $S -OfflineRootEvidence $E -Now $N } }
    $script:Plan = & $script:PlanOf $script:Ev
    $script:Folder = Join-Path $TestDrive 'plan'
    New-Item -ItemType Directory -Force $script:Folder | Out-Null
    InModuleScope MspkiHealthCheck -Parameters @{ F = $script:Folder; P = $script:Plan } { param($F, $P) Set-MspkiOutputFolder -Path $F; [void](Write-MspkiMigrationExport -Folder $F -Plan $P) }
}

Describe 'C4B-05: the limit of the offline-root import is said wherever the import is shown' {
    It 'the import result carries it (the data the window shows)' {
        $script:Ev.State | Should -Be 'Accepted' -Because $script:Ev.Reason
        $script:Ev.Limit | Should -Match $script:Cannot
        $script:Ev.Limit | Should -Match $script:Means
    }
    It 'the plan''s evidence line carries it, next to the label' {
        $s = $script:Plan.OfflineRootEvidence
        $s.Limit | Should -Match $script:Cannot
        $s.Note | Should -Match $script:Cannot
        $s.Note | Should -Match $script:Means
    }
    It 'the facts taken from the file say it: the computer the key lives on and the evidence itself' {
        $h = @($script:Plan.Plans[0].Facts | Where-Object Id -eq 'ca.host')[0]
        $h.State | Should -Be 'Confirmed'
        $h.Reason | Should -Match $script:Cannot
        $ev = @($script:Plan.Plans[0].Facts | Where-Object Id -eq 'root.evidence')[0]
        $ev.Reason | Should -Match $script:Cannot
        $ev.Value.Limit | Should -Match $script:Means
    }
    It '<File> says it' -ForEach @(@{ File = 'migration-plan.json' }, @{ File = 'migration-plan.md' }, @{ File = 'migration-plan.html' }) {
        $t = & $script:Plain ([IO.File]::ReadAllText((Join-Path $script:Folder $File), [Text.Encoding]::UTF8))
        $t | Should -Match $script:Cannot
        $t | Should -Match $script:Means
    }
    It 'stale evidence says it too' {
        $e = InModuleScope MspkiHealthCheck -Parameters @{ P = (& $script:FileOf -AgeDays 45); R = $script:Run; N = $script:Now } { param($P, $R, $N) Import-MspkiOfflineRootEvidence -Path $P -Results $R -Now $N }
        $plan = & $script:PlanOf $e
        $h = @($plan.Plans[0].Facts | Where-Object Id -eq 'ca.host')[0]
        $h.State | Should -Be 'Inferred'; $h.Reason | Should -Match 'stale'; $h.Reason | Should -Match $script:Cannot
        $plan.OfflineRootEvidence.Note | Should -Match $script:Cannot
    }
    It 'a file that was not used does not claim anything from it' {
        $e = InModuleScope MspkiHealthCheck -Parameters @{ P = (& $script:FileOf -My @($script:cSelf.Public) -Computer 'WS01'); R = $script:Run; N = $script:Now } { param($P, $R, $N) Import-MspkiOfflineRootEvidence -Path $P -Results $R -Now $N }
        $plan = & $script:PlanOf $e
        $plan.OfflineRootEvidence.Note | Should -Match '^Not used'
        @($plan.Plans[0].Facts | Where-Object Id -eq 'root.evidence').Count | Should -Be 0
    }
    It 'the help of the parameter says it, in <Script>' -ForEach @(@{ Script = 'Invoke-MspkiHealthCheck.ps1' }, @{ Script = 'src\Start-MspkiHealthCheck.ps1' }) {
        $t = [IO.File]::ReadAllText((Join-Path $script:RepoRoot $Script), [Text.Encoding]::UTF8)
        $m = [regex]::Match($t, '(?s)\.PARAMETER MigrationOfflineRootEvidence(.*?)\.(PARAMETER|EXAMPLE)')
        $m.Success | Should -BeTrue
        $h = $m.Groups[1].Value -replace '\s+', ' '
        $h | Should -Match $script:Cannot
        $h | Should -Match $script:Means
    }
    It 'the console and the run log say it when the file is used' {
        $inv = [IO.File]::ReadAllText((Join-Path $script:RepoRoot 'Invoke-MspkiHealthCheck.ps1'), [Text.Encoding]::UTF8)
        $inv | Should -Match '\$mp\.OfflineRootEvidence\.Limit'
        $eng = [IO.File]::ReadAllText((Join-Path $script:RepoRoot 'src\Start-MspkiHealthCheck.ps1'), [Text.Encoding]::UTF8)
        $eng | Should -Match 'Write-MspkiLog[^\r\n]*\$ore\.Limit'
    }
}
