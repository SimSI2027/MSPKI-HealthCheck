# GUI-1 (SCENARIOS B2-02): a healthy CA must not read "Skipped" or "Could not check" only because an OPTIONAL read of its database was not
# made (the issued-certificate inventory, the NDES rows): that read is an inventory, not a health check of the CA. Before this fix the CA
# card, the hierarchy row, the map node and the discovery tree all took their headline from that finding. Example names only.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    foreach ($f in 'GuiModel.ps1', 'GuiView.ps1', 'GuiEntity.ps1', 'GuiMap.ps1', 'GuiMission.ps1', 'GuiLifecycle.ps1', 'GuiPki.ps1') { . (Join-Path $script:RepoRoot ('src\Gui\' + $f)) }
    $script:f = {
        param([string]$Id, [string]$Category, [string]$Status, [string]$Code, [string[]]$Sources, [string]$Target = 'Example-Sub-CA')
        [pscustomobject]@{ Id = $Id; Category = $Category; Status = $Status; StatusCode = $Code; Target = $Target; RelatedCA = 'Example-Sub-CA'; Endpoint = ''; Sources = $Sources; Severity = 'None'
            Confidence = 'Confirmed'; Message = "$Category $Status"; EntityIds = @('ca:sub-ca01.pki.example.test\example-sub-ca') }
    }
    $script:ca = [pscustomobject]@{ Name = 'Example-Sub-CA'; CommonName = 'Example-Sub-CA'; DnsHostName = 'sub-ca01.pki.example.test'; Config = 'sub-ca01.pki.example.test\Example-Sub-CA'; Templates = @('User')
        EnrollmentServers = @(); Properties = [pscustomobject]@{ CATypeName = 'EnterpriseSubordinate'; SigningCertificates = @() } }
    $script:healthy = @(
        (& $script:f 'F1' 'CA' 'Pass' 'OK' @('AD:EnrollmentServices', 'CA:GetCAProperty')),
        (& $script:f 'F2' 'CA' 'Skipped' 'UNSUPPORTED' @('CA:CertificateAuthority.View')),
        (& $script:f 'F3' 'NDES' 'Skipped' 'NOT_APPLICABLE' @('CA:CertificateAuthority.View', 'AD:EnrollmentServices')))
}

Describe 'A CA''s headline status ignores optional database reads that were not made (B2-02)' {
    It 'tells an optional read apart from a check of the CA' {
        Test-MspkiGuiOptionalRead -Finding $script:healthy[1] | Should -BeTrue
        Test-MspkiGuiOptionalRead -Finding $script:healthy[2] | Should -BeTrue
        Test-MspkiGuiOptionalRead -Finding $script:healthy[0] | Should -BeFalse
        # A refused read of the CA itself is a real "could not check": it stays the headline.
        Test-MspkiGuiOptionalRead -Finding (& $script:f 'F9' 'CA' 'Skipped' 'PERMISSION_DENIED' @('CA:GetCAProperty')) | Should -BeFalse
        # A database read that failed for a reason other than "not made" (an Error) is not hidden either.
        Test-MspkiGuiOptionalRead -Finding (& $script:f 'F8' 'CA' 'Error' 'INTERNAL_ERROR' @('CA:CertificateAuthority.View')) | Should -BeFalse
    }

    It 'the CA card of a healthy CA says Pass, and still counts every finding' {
        $c = Get-MspkiGuiCaCard -CA $script:ca -Findings $script:healthy
        $c.Status | Should -Be 'Pass'
        $c.StatusPill.Text | Should -BeLike 'Healthy*'   # FIX-3 A7: the healthy status, with its notes
    }

    It 'the CA card keeps "could not check" when the CA itself refused the read' {
        $refused = @($script:healthy) + @((& $script:f 'F9' 'CA' 'Skipped' 'PERMISSION_DENIED' @('CA:GetCAProperty')))
        (Get-MspkiGuiCaCard -CA $script:ca -Findings $refused).Status | Should -Be 'CouldNotCheck'
    }

    It 'the discovery tree gives the CA its own status and lists the reads that were not made under it' {
        $inv = [pscustomobject]@{ EnterpriseCAs = @($script:ca); CACertificates = @() }
        $tree = Get-MspkiDiscoveryTree -Inventory $inv -Findings $script:healthy
        $node = @($tree.Children | Where-Object { $_.Type -eq 'CA' })[0]
        $node.Status | Should -Be 'Pass'
        $opt = @($node.Children | Where-Object { $_.Label -like 'Optional reads of the CA database that were not made*' })[0]
        $opt | Should -Not -BeNullOrEmpty
        @($opt.FindingIds) | Should -Contain 'F2'
    }

    It 'the map marks which findings are optional reads, so a CA node stays healthy' {
        $marks = Get-MspkiGuiOptionalReadMark -Findings $script:healthy
        $marks.ContainsKey('#opt:F2') | Should -BeTrue
        $marks.ContainsKey('#opt:F3') | Should -BeTrue
        $marks.ContainsKey('#opt:F1') | Should -BeFalse
        Get-MspkiGuiNodeHealth -Statuses @('Pass', 'Skipped') | Should -Be 'Neutral'
        Get-MspkiGuiNodeHealth -Statuses @('Pass') | Should -Be 'Good'
    }
}
