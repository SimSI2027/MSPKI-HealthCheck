# FIX-3 Part A (REVIEW-GUI-1): honesty on the "CAs and templates" page and the Overview CA cards. Each test failed on the behaviour the
# independent round found (D1, D2, D3, D7, D8, D23, owner decision A7) before its fix. Example names only.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    foreach ($f in 'GuiModel.ps1', 'GuiView.ps1', 'GuiEntity.ps1', 'GuiMission.ps1', 'GuiLifecycle.ps1', 'GuiPki.ps1') { . (Join-Path $script:RepoRoot ('src\Gui\' + $f)) }
    $script:Mk = {
        param([string]$Id, [string]$Cat, [string]$Status, [string]$Code, [string]$Target, [string]$RelatedCA, [string[]]$EntityIds = @())
        [pscustomobject]@{ Id = $Id; Category = $Cat; Status = $Status; Severity = 'None'; StatusCode = $Code; Target = $Target; Message = 'x'; Sources = @('t'); Evidence = @(); Confidence = 'Confirmed'
            EntityIds = $EntityIds; Notes = ''; Role = ''; Endpoint = ''; RelatedCA = $RelatedCA }
    }
    $script:Root = [pscustomobject]@{ Name = 'Example Root CA'; CommonName = 'Example Root CA'; DnsHostName = 'root-ca01.corp.example.test'; Config = 'root-ca01.corp.example.test\Example Root CA'; Properties = [pscustomobject]@{ CATypeName = 'EnterpriseRoot'; SigningCertificates = @() }; Templates = @('WebServer'); EnrollmentServers = @() }
    $script:Sub = [pscustomobject]@{ Name = 'Example Issuing CA'; CommonName = 'Example Issuing CA'; DnsHostName = 'sub-ca01.corp.example.test'; Config = 'sub-ca01.corp.example.test\Example Issuing CA'; Properties = $null; Templates = @('User'); EnrollmentServers = @() }
    $script:Inv = [pscustomobject]@{ EnterpriseCAs = @($script:Root, $script:Sub); CACertificates = @() }
    # The estate shape of D1: the subordinate was not read; the root's CRL findings name both CAs (RelatedCA) because the root's CRL covers both.
    $script:Findings = @(
        (& $script:Mk 'R1' 'CRL' 'Pass' 'OK' 'CN=Example Root CA, DC=corp, DC=example, DC=test' 'Example Root CA, Example Issuing CA' @('ca:root-ca01.corp.example.test\example root ca', 'ca:sub-ca01.corp.example.test\example issuing ca')),
        (& $script:Mk 'R2' 'CRL' 'Pass' 'OK' 'CN=Example Root CA, DC=corp, DC=example, DC=test' 'Example Issuing CA'),
        (& $script:Mk 'S1' 'CA' 'Warning' 'CA_NO_ANSWER' 'Example Issuing CA' 'Example Issuing CA'),
        (& $script:Mk 'S2' 'Hierarchy' 'Fail' 'CHAIN_BROKEN' 'CN=Example Issuing CA, DC=corp, DC=example, DC=test (C0DEEA160BC28FAE15F9E2FDC2148A25CAC6E7DE)' 'Example Root CA, Example Issuing CA'),
        (& $script:Mk 'R3' 'CA' 'Pass' 'OK' 'Example Root CA' 'Example Root CA'))
}

Describe 'A1 (D1): a CA card uses only that CA''s own findings' {
    It 'never shows a healthy CRL for a CA the run could not read, when only its root''s CRLs were checked' {
        $card = Get-MspkiGuiCaCard -CA $script:Sub -Findings $script:Findings -Inventory $script:Inv
        $card.CrlPill.Text | Should -Be 'CRLs not checked'
        $card.CrlPill.Tone | Should -Be 'Neutral'
        Get-MspkiGuiPkiCrlCell -Pill $card.CrlPill | ForEach-Object { $_.Text } | Should -Be 'Not checked'
    }
    It 'does not count the root''s findings as the subordinate''s, nor the subordinate''s as the root''s' {
        $sub = Get-MspkiGuiCaCard -CA $script:Sub -Findings $script:Findings -Inventory $script:Inv
        $sub.Findings | Should -Be 2      # S1 and S2: its own; never R1 or R2
        $root = Get-MspkiGuiCaCard -CA $script:Root -Findings $script:Findings -Inventory $script:Inv
        $root.Findings | Should -Be 2     # R1 and R3: never S2 (the subordinate's chain)
        $root.Status | Should -Be 'Pass'
        $root.CrlPill.Text | Should -Be 'CRL healthy'
    }
}
