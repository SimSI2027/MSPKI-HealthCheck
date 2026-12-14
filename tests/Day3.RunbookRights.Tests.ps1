# DAY-3 item 7: runbook step X-05 and the rights NIGHT-2 marked "verify" (Backup Operators, Cert Publishers), checked against Microsoft
# Learn (docs/MIGRATION-DESIGN.md section 18): Microsoft's order is followed or the reason for not following it is given with its source.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    . (Join-Path $PSScriptRoot 'MigrationFixture.ps1')
    $script:Kb = Import-PowerShellDataFile -LiteralPath (Join-Path $script:RepoRoot 'src\Knowledge\Migration.psd1')
    $script:Rb = Import-PowerShellDataFile -LiteralPath (Join-Path $script:RepoRoot 'src\Knowledge\MigrationRunbook.psd1')
    $script:StepOf = { param([string]$Id) @($script:Rb.Steps | Where-Object { $_.Id -eq $Id })[0] }
    $script:Design = [System.IO.File]::ReadAllText((Join-Path $script:RepoRoot 'docs\MIGRATION-DESIGN.md'))
}

Describe 'X-05 against Microsoft''s order' {
    It 'says Microsoft removes the role before installing on the target, why the plan keeps the documented alternative, and cites the page' {
        $x = & $script:StepOf 'X-05'
        $x.Why | Should -Match 'Microsoft recommends removing the CA role service from the source before'
        $x.Why | Should -Match 'not the recommended way'
        $x.Why | Should -Match 'rollback'
        $x.Why | Should -Match 'https://learn\.microsoft\.com/en-us/windows-server/identity/ad-cs/migrate-certification-authority'
        $x.Why | Should -Not -Match 'verify the order'
        $x.Command | Should -Match 'Set-Service CertSvc -StartupType Disabled'
        # FIX-4 of 2026-12-14 (C4-05): the role stays on the retired source; Microsoft's guide says never to remove it after the move.
        (& $script:StepOf 'D-02').What | Should -Match 'do not remove the CA role'
    }
    It 'publishes the last CRL with a longer validity first, as Microsoft''s procedure does, and sets the period back before the export' {
        $x = & $script:StepOf 'X-01'
        $x.Command | Should -Match 'CRLPeriodUnits'
        $x.Command | Should -Match 'certutil -crl'
        $x.Why | Should -Match 'X-03'
        @($x.Right) | Should -Contain 'LocalAdminSource'
    }
    It 'X-06 says when -OverwriteExistingCAinDS applies (a reused computer name only)' {
        (& $script:StepOf 'X-06').Why | Should -Match 'OverwriteExistingCAinDS'
        (& $script:StepOf 'X-06').Why | Should -Match 'same computer name'
    }
}

Describe 'Rights NIGHT-2 marked "verify"' {
    It 'Backup Operators is not offered: no Learn page says it can run the CA backup, and the migration guide needs a CA administrator' {
        $script:Kb.Rights.ContainsKey('BackupOperators') | Should -BeFalse
        foreach ($s in $script:Rb.Steps) { @($s.Right) | Should -Not -Contain 'BackupOperators' }
        $script:Design | Should -Match '(?s)Backup Operators.*not offered.*backup-caroleservice'
    }
    It 'Cert Publishers membership: delegated "Modify the membership of a group", verified with the Delegation of Control Wizard page' {
        $r = $script:Kb.Rights.CertPublishers
        $r.Verified | Should -Be 'yes'
        $r.LeastPrivilege | Should -Match 'Modify the membership of a group'
        $r.Source | Should -Match 'delegation-control-wizard'
    }
    It 'every right a step names exists, and any right still marked "verify" is explained in the design' {
        foreach ($s in $script:Rb.Steps) { foreach ($k in @($s.Right)) { $script:Kb.Rights.ContainsKey([string]$k) | Should -BeTrue -Because ('{0}: {1}' -f $s.Id, $k) } }
        foreach ($k in $script:Kb.Rights.Keys) { if ($script:Kb.Rights[$k].Verified -eq 'verify') { $script:Design | Should -Match ([regex]::Escape($script:Kb.Rights[$k].Name)) } }
    }
    It 'the plan''s "Before you start" shows the Learn source of the CDP change right (CA Administrator)' {
        $script:Kb.Rights.CaAdmin.Source | Should -Match 'operate-certificate-revocation-crl-cdp'
    }
}
