# NIGHT-3 Part 0 item 1: the rights DAY-3 left marked "verify" (template permissions, CES install, NDES install, SPN write, a single DNS
# record) state the requirement Microsoft documents, with the source; where Microsoft documents no delegated alternative the text says exactly
# "Microsoft documents no delegated alternative" (docs/MIGRATION-DESIGN.md sections 18 and 19).

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    $script:Kb = Import-PowerShellDataFile -LiteralPath (Join-Path $script:RepoRoot 'src\Knowledge\Migration.psd1')
    $script:Design = [System.IO.File]::ReadAllText((Join-Path $script:RepoRoot 'docs\MIGRATION-DESIGN.md'))
    $script:NoAlt = 'Microsoft documents no delegated alternative'
}

Describe 'No right is left "verify"' {
    It 'every right is Verified = yes and no least-privilege text asks the reader to verify' {
        foreach ($k in $script:Kb.Rights.Keys) {
            $r = $script:Kb.Rights[$k]
            $r.Verified | Should -Be 'yes' -Because $k
            $r.LeastPrivilege | Should -Not -Match '\bverify\b' -Because $k
            $r.Source | Should -Match '^(https://learn\.microsoft\.com/|docs/)' -Because $k
        }
    }
    It 'design section 19 lists no right as "verify" and section 18 no longer says "Still \"verify\""' {
        $script:Design | Should -Not -Match '\|\s*verify\s*\|'
        $script:Design | Should -Not -Match 'Still "verify"'
    }
}

Describe 'The requirement Microsoft documents, per right' {
    It 'NDES configuration: Domain Admins with an enterprise CA, from the cmdlet reference; no delegated alternative documented' {
        $r = $script:Kb.Rights.NdesInstall
        $r.Name | Should -Match 'Domain Admins'
        $r.Name | Should -Match 'standalone CA'
        $r.Source | Should -Match 'install-adcsnetworkdeviceenrollmentservice'
        $r.LeastPrivilege | Should -Match ([regex]::Escape($script:NoAlt))
    }
    It 'CES installation: Enterprise Admins and Request Certificates on the CA; no delegated alternative documented' {
        $r = $script:Kb.Rights.EnrollServicesInstall
        $r.Name | Should -Match 'Enterprise Admins'
        $r.Name | Should -Match 'Request Certificates'
        $r.Source | Should -Match 'configure-certificate-enrollment-web-service'
        $r.LeastPrivilege | Should -Match ([regex]::Escape($script:NoAlt))
    }
    It 'template permissions: Domain Admins or equivalent delegated permissions (documented), from the template management page' {
        $r = $script:Kb.Rights.TemplateAcl
        $r.Name | Should -Match 'Domain Admins'
        $r.Name | Should -Match 'equivalent delegated permissions'
        $r.Source | Should -Match 'manage-certificate-templates'
        $r.LeastPrivilege | Should -Not -Match ([regex]::Escape($script:NoAlt))
    }
    It 'SPN write: delegated read and write of servicePrincipalName is documented (SPN configuration page and setspn)' {
        $r = $script:Kb.Rights.SpnWrite
        $r.LeastPrivilege | Should -Match 'Validated write to service principal name'
        $r.Source | Should -Match 'how-to-configure-spn'
        $r.Source | Should -Match 'setspn'
    }
    It 'a single DNS record: no delegated alternative documented (zone-level delegation is)' {
        $script:Kb.Rights.DnsZone.LeastPrivilege | Should -Match ([regex]::Escape($script:NoAlt))
    }
    It 'the target''s write on the old AIA and CDP objects follows the migration guide (Full Control for its computer account)' {
        $script:Kb.Rights.PksContainers.LeastPrivilege | Should -Match 'Full Control'
        $script:Kb.Rights.PksContainers.Source | Should -Match 'migrate-certification-authority'
    }
}
