# FIX-1 part 2 (PD-2, PD-12, PD-5, AUDIT-5 A5-09): what the knowledge base says about a refused CA and about LDAP-only publication.
# Lab truth (generic names): the root CA host refused ordinary accounts because its machine-wide DCOM limits had no entry for the group
# "Certificate Service DCOM Access", while the group itself was intact. The product had ranked "the group lacks Authenticated Users"
# first and marked it "Most likely / Observed" on the timing alone, which fits every cause in the list.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:Kb = InModuleScope MspkiHealthCheck { Get-MspkiDiagnosisKnowledge -Reload }
    # The refusal finding with the evidence lines the engine writes (service known to run, another CA answered the same account).
    $script:Refused = {
        New-MspkiFinding -Category 'CA' -Target 'Example-Root-CA' -Endpoint 'root-ca01.corp.example.test\Example-Root-CA' -RelatedCA 'Example-Root-CA' -Status 'Skipped' -StatusCode 'PERMISSION_DENIED' `
            -Confidence 'Inferred' -Sources @('AD:EnrollmentServices', 'CA:GetCAProperty', 'CAHost:ServiceState') -Layers @{ DiscoveryStatus = 'Pass'; DnsStatus = 'Pass'; TcpStatus = 'Pass'; ContentStatus = 'PermissionDenied' } `
            -Message 'The CA host root-ca01.corp.example.test turned down this account''s request to read the CA, so the CA was not read. Certificate Services is running on that host, so this points to a permission on the CA host for the account running the tool (the CA owner can check it).' `
            -Evidence @('DCOM reported "RPC server unavailable" (error 0x800706BA) after 22 ms, while TCP 135 on the CA host answered.', 'The failing call came back after 22 ms.',
                'Certificate Services service state on the CA host root-ca01.corp.example.test: Running (read from the host''s service manager in this run).',
                'Answered within 5000 ms after TCP 135 was reachable, and the service is running: a blocked dynamic RPC port would have taken many seconds (connection time-out). The refusal itself is inferred: the fault code is not visible to the tool.',
                'Other CA(s) answered the same account from this computer in this run: Example-Sub-CA. So this computer, the account and Kerberos work; the refusal is specific to this CA host.')
    }
}

Describe 'Item 2.1 (PD-2, PD-12, A5-09): the refused-CA advice' {
    It 'lists the cause proven in the lab first: the machine-wide DCOM limits lack the group''s entry while the group is intact' {
        $d = Get-MspkiFindingDiagnosis -Finding (& $script:Refused)
        $d.Topic | Should -Be 'RPC_ACCESS_DENIED'
        $first = @($d.Causes)[0]
        $first.Id | Should -Be 'com-security-limits'
        $first.Cause | Should -Match 'machine-wide'
        $first.Cause | Should -Match 'Certificate Service DCOM Access'
        $first.Cause | Should -Match 'group itself'
    }

    It 'does not call any cause "Most likely" or "Observed" on the timing and "another CA answered": they fit every cause in the list' {
        $d = Get-MspkiFindingDiagnosis -Finding (& $script:Refused)
        $d.Basis | Should -Be 'Typical'
        @($d.Causes | Where-Object { $_.Likelihood -in @('Most likely', 'Likely') -or $_.Supported }).Count | Should -Be 0
    }

    It 'gives safe confirm steps: compare the limits with a host that works, read the setup flag, check the group; no promise of events that are not written' {
        $first = @((Get-MspkiFindingDiagnosis -Finding (& $script:Refused)).Causes)[0]
        $confirm = ($first.Confirm -join "`n")
        $confirm | Should -Match 'Edit Limits'
        $confirm | Should -Match 'CA host that works|healthy'
        $confirm | Should -Match 'SetupStatus'
        $confirm | Should -Match 'Authenticated Users'
        $confirm | Should -Not -Match 'name the account and the reason'
        $confirm | Should -Not -Match '(?i)-setreg|reg (add|import)|Restart-Service|net stop'
    }

    It 'gives the repair that worked in the lab as an action for the owner of the CA host, with the backup first and the risk named' {
        $first = @((Get-MspkiFindingDiagnosis -Finding (& $script:Refused)).Causes)[0]
        $fix = ($first.Fix -join "`n")
        $fix | Should -Match 'SETUP_DCOM_SECURITY_UPDATED_FLAG'
        $fix | Should -Match '(?i)restart'
        $fix | Should -Match '(?i)back ?up|export'
        $fix | Should -Match '(?i)change window|machine-wide'
        $first.FixOwner | Should -Match 'owner'
    }

    It 'keeps "the group lacks Authenticated Users" as a cause, with the check that separates it' {
        $d = Get-MspkiFindingDiagnosis -Finding (& $script:Refused)
        $g = @($d.Causes | Where-Object { $_.Id -eq 'dcom-access-group' })[0]
        $g | Should -Not -BeNullOrEmpty
        $g.Rank | Should -BeGreaterThan 1
    }

    It 'cites its sources, and they are listed in docs/KNOWLEDGE-SOURCES.md' {
        $t = $script:Kb.Topics['RPC_ACCESS_DENIED']
        $ids = @($t.Sources) + @($t.Causes | ForEach-Object { if ($_.ContainsKey('Sources')) { $_.Sources } })
        $ids | Should -Contain 'S01'
        $ids | Should -Contain 'S45'
        $doc = [System.IO.File]::ReadAllText((Join-Path $script:RepoRoot 'docs\KNOWLEDGE-SOURCES.md'))
        $doc | Should -Match '\| S45 \|'
        $doc | Should -Match 'Lab Batch 1A'
    }
}

Describe 'Item 2.2 (PD-5): LDAP-only publication and the start of a subordinate CA' {
    It 'says that a CA whose own certificate names only LDAP CRL addresses needs a reachable directory to start' {
        $t = $script:Kb.Topics['CDP_LDAP_ONLY']
        $text = ([string]$t.What) + ' ' + ((@($t.Causes) | ForEach-Object { [string]$_.Cause + ' ' + (@($_.Fix) -join ' ') }) -join ' ')
        $text | Should -Match '(?i)start'
        $text | Should -Match '(?i)domain controller|directory'
        $text | Should -Match '(?i)its own (CA )?certificate'
        $text | Should -Match '0x80092013|revocation'
    }

    It 'shows it to the reader of an LDAP-only finding' {
        $f = New-MspkiFinding -Stage 'Analysis' -Category 'CDP' -Role 'CDPEndpoint' -Target 'Example-Root-CA' -RelatedCA 'Example-Root-CA' -Status 'Warning' -StatusCode 'CONFIG_RISK' -Severity 'Medium' -Confidence 'Confirmed' `
            -Sources @('Certificate:CDP') -Message 'Example-Root-CA publishes its CRL (CDP) only over LDAP (1 address, no HTTP address). Only computers that can query this forest''s Active Directory can fetch it.'
        $d = Get-MspkiFindingDiagnosis -Finding $f
        $d.Topic | Should -Be 'CDP_LDAP_ONLY'
        $d.Summary | Should -Match '(?i)start'
    }
}
