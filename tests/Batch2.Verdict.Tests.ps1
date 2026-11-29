# Batch 2 item 6: every "What to do next" action carries one verdict (Act now, Plan a fix, Accept and document, Ask the PKI owner) with a
# one-line reason, on the Overview and in the executive summary. The round-0 lab's actions get the verdicts a PKI owner would give.
# example.test only.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    foreach ($f in @('GuiModel.ps1', 'GuiView.ps1', 'GuiEntity.ps1', 'GuiMap.ps1', 'GuiMission.ps1', 'GuiSummary.ps1')) { . (Join-Path $script:RepoRoot ('src\Gui\' + $f)) }
    $script:F = {
        param([string]$Id, [string]$Cat, [string]$Status, [string]$Code, [string]$Msg, [string]$Sev = 'Medium', [string]$Target = '')
        [pscustomobject]@{ Id = $Id; Category = $Cat; Status = $Status; Severity = $Sev; StatusCode = $Code; Target = $Target; Message = $Msg; Sources = @('t')
            Evidence = @(); Confidence = 'Referenced'; EntityIds = @(); Notes = ''; Role = ''; Endpoint = ''; RelatedCA = '' }
    }
    # The actions of the round-0 lab (messages as the engine words them, names generic).
    $script:Lab = @(
        (& $script:F 'A1' 'NDES' 'Fail' 'SERVICE_FAILING' 'NDES on ndes01.corp.example.test is failing: it answers every SCEP request with a server error (GetCACaps HTTP 500, GetCACert HTTP 500), so devices cannot get certificates through it.')
        (& $script:F 'A2' 'CDP' 'Warning' 'CONFIG_RISK' 'Example Root CA publishes its CRL (CDP) only over LDAP (1 address, no HTTP address). Only computers that can query this forest''s directory can fetch it.')
        (& $script:F 'A3' 'Hierarchy' 'Warning' 'CONFIG_MISMATCH' 'A generation of Example Issuing CA (valid to 2028-07-09) is in NTAuth but not in the AIA container.')
        (& $script:F 'A4' 'WebEnrollment' 'Warning' 'HTTP_401_403' 'Web Enrollment (/certsrv/) is installed on ca01.corp.example.test but not usable: HTTP refuses anonymous access (403), and the HTTPS connection fails (TLS handshake: closed).')
        (& $script:F 'A5' 'Hierarchy' 'Warning' 'DNS_FAIL' 'The certificate CN=web01.corp.example.test (LocalMachine\My on this computer) names alias.corp.example.test, which has no DNS record.')
    )
}

Describe 'Item 6: a verdict and a one-line reason for every action' {
    It 'gives every action one of the four verdicts with a reason' {
        $a = Get-MspkiGuiNextAction -Findings $script:Lab -Max 10
        $a.Total | Should -Be 5
        foreach ($i in $a.Items) {
            $i.Verdict | Should -BeIn @('Act now', 'Plan a fix', 'Accept and document', 'Ask the PKI owner') -Because $i.Title
            [string]$i.VerdictWhy | Should -Not -BeNullOrEmpty -Because $i.Title
            ([string]$i.VerdictWhy).Split([char]10).Count | Should -Be 1
            $i.VerdictPill.Text | Should -Be $i.Verdict
            $i.AccessibleName | Should -Match ([regex]::Escape($i.Verdict + ': '))
            if ($i.Cause) { $i.RowTip | Should -Match ([regex]::Escape([string]$i.Cause)) -Because 'the probable cause moved from the row into its tooltip' }
        }
    }

    It 'gives the round-0 lab actions the verdict a PKI owner would give' {
        $a = Get-MspkiGuiNextAction -Findings $script:Lab -Max 10
        $by = @{}; foreach ($i in $a.Items) { $by[[string]$i.Tag] = $i }
        $by['A1'].Verdict | Should -Be 'Act now'
        $by['A1'].VerdictWhy | Should -Match 'devices cannot get or renew certificates'
        $by['A2'].Verdict | Should -Be 'Accept and document'
        $by['A2'].VerdictWhy | Should -Match 'domain member'
        $by['A3'].Verdict | Should -Be 'Ask the PKI owner'
        $by['A4'].Verdict | Should -Be 'Plan a fix'
        $by['A5'].Verdict | Should -Be 'Plan a fix'
        # The most urgent action is the one that fails now.
        @($a.Items)[0].Verdict | Should -Be 'Act now'
    }

    It 'falls back on the status when the topic has no verdict of its own' {
        (Get-MspkiGuiActionVerdict -Finding (& $script:F 'X' 'CRL' 'Fail' 'EXPIRED' 'x')).Verdict | Should -Be 'Act now'
        (Get-MspkiGuiActionVerdict -Finding (& $script:F 'X' 'CRL' 'Error' 'ERROR' 'x')).Verdict | Should -Be 'Ask the PKI owner'
        (Get-MspkiGuiActionVerdict -Finding (& $script:F 'X' 'Template' 'Warning' 'CONFIG_RISK' 'x')).Verdict | Should -Be 'Ask the PKI owner'
        (Get-MspkiGuiActionVerdict -Finding (& $script:F 'X' 'AIA' 'Warning' 'TIMEOUT' 'x')).Verdict | Should -Be 'Plan a fix'
    }

    It 'gives the topic''s verdict also for a results file whose stored diagnosis was written before verdicts existed' {
        $f = & $script:F 'O1' 'CDP' 'Warning' 'CONFIG_RISK' 'Example Root CA publishes its CRL (CDP) only over LDAP (1 address, no HTTP address).'
        $f | Add-Member -NotePropertyName Diagnosis -NotePropertyValue ([pscustomobject]@{ Topic = 'CDP_LDAP_ONLY'; Title = 'Revocation and CA certificate data is published only over LDAP'; Causes = @() })
        $a = Get-MspkiGuiNextAction -Findings @($f)
        @($a.Items)[0].Verdict | Should -Be 'Accept and document'
    }

    It 'prints the verdict and its reason for each action in the executive summary' {
        $a = Get-MspkiGuiNextAction -Findings $script:Lab -Max 10
        $s = Get-MspkiGuiHealthScore -Findings $script:Lab
        $html = ConvertTo-MspkiGuiExecutiveSummaryHtml -Score $s -Actions $a -Findings $script:Lab
        foreach ($i in @($a.Items | Select-Object -First 3)) {
            $html | Should -Match ('<div class="verdict"><span class="band \w+">{0}</span> {1}</div>' -f [regex]::Escape($i.Verdict), [regex]::Escape((ConvertTo-MspkiGuiHtmlText $i.VerdictWhy)))
        }
    }
}
