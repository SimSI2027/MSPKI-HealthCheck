# FIX-7 V1-25: a normal user must not see a healthy Enterprise CA as "Could not check". The CA answered; only the administrator-only
# CA-side settings were not read (owner decisions D19 and D27: "needs rights"). The CA's own state is shown, with a "needs rights" note,
# the same way on the CA card (Overview), in the hierarchy (CAs and templates) and on the Objects page. Fails on the old behaviour.
# Example names only (example.test).

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    foreach ($f in @('GuiModel.ps1', 'GuiView.ps1', 'GuiEntity.ps1', 'GuiMap.ps1', 'GuiMission.ps1', 'GuiSummary.ps1', 'GuiPki.ps1')) { . (Join-Path $script:RepoRoot ('src\Gui\' + $f)) }
    $script:CaId = 'ca:sub-ca02.corp.example.test\example-sub-ca2'
    $script:Graph = [pscustomobject]@{
        Entities     = @([pscustomobject]@{ Id = $script:CaId; Type = 'CA'; Name = 'Example-Sub-CA2'; Properties = [pscustomobject]@{ Config = 'sub-ca02.corp.example.test\Example-Sub-CA2' } })
        Observations = @(); Relations = @()
    }
    $script:Mk = {
        param([string]$Id, [string]$Status, [string]$Code, [string[]]$Sources, [string]$Msg = 'x')
        [pscustomobject]@{ Id = $Id; Category = 'CA'; Status = $Status; Severity = 'None'; StatusCode = $Code; Target = 'Example-Sub-CA2'; Message = $Msg; Sources = $Sources
            Evidence = @(); Confidence = 'Confirmed'; EntityIds = @($script:CaId); Notes = ''; Role = ''; Endpoint = ''; RelatedCA = 'Example-Sub-CA2' }
    }
    # What a normal user's run holds for a healthy Enterprise CA: the CA answered (a pass, notes), the CA-side settings need rights,
    # and the optional read of the CA database was not made.
    $script:Fs = @(
        (& $script:Mk 'C1' 'Pass' 'OK' @('CA:ICertRequest'))
        (& $script:Mk 'C2' 'Information' 'OK' @('CA:ICertRequest'))
        (& $script:Mk 'C3' 'Information' 'OK' @('AD:EnrollmentServices'))
        (& $script:Mk 'C4' 'Skipped' 'PERMISSION_DENIED' @('CAHost:WMI:StdRegProv') 'Needs rights: the CA-side settings of Example-Sub-CA2 (auditing; ESC6, ESC7, ESC11, ESC16) were not read.')
        (& $script:Mk 'C5' 'Skipped' 'UNSUPPORTED' @('CA:CertificateAuthority.View'))
    )
    $script:Ix = New-MspkiGuiGraphIndex -Graph $script:Graph -Findings $script:Fs
    $script:Rows = @{}; foreach ($row in (ConvertTo-MspkiGuiRowList -Findings $script:Fs)) { $script:Rows[[string]$row.Id] = $row }
    $script:Ca = [pscustomobject]@{ Name = 'Example-Sub-CA2'; CommonName = 'Example-Sub-CA2'; DnsHostName = 'sub-ca02.corp.example.test'; Config = 'sub-ca02.corp.example.test\Example-Sub-CA2'
        Properties = [pscustomobject]@{ CATypeName = 'EnterpriseSubordinateCA'; SigningCertificates = @() }; Templates = @('Example-UserAuth'); EnrollmentServers = @() }
}

Describe 'V1-25: a healthy Enterprise CA whose CA-side settings need rights' {
    It 'the CA card (Overview and hierarchy) reads "Healthy" with the notes and a note that names the right it needs (GUI-8, D69), never "Could not check"' {
        $card = Get-MspkiGuiCaCard -CA $script:Ca -Findings $script:Fs
        $card.StatusPill.Text | Should -Match '^Healthy'
        $card.StatusPill.Text | Should -Match '2 notes'
        $card.StatusPill.Text | Should -Match 'needs local Administrators on sub-ca02\.corp\.example\.test'
        $card.StatusPill.Text | Should -Not -Match 'Could not check'
        $card.StatusPill.Tone | Should -Be 'Good'
        $card.Status | Should -Not -Be 'CouldNotCheck'
    }
    It 'the Objects page says the same: "healthy, 2 notes" and the right it needs by name, every finding counted, nothing to attend to' {
        $row = @(Get-MspkiGuiObjectList -Index $script:Ix -RowById $script:Rows | Where-Object { $_.Id -eq $script:CaId })[0]
        $row.FindingCount | Should -Be 5
        $row.WorstStatus | Should -Not -Be 'CouldNotCheck'
        $row.FindingPill.Tone | Should -Be 'Good'
        $row.SubText | Should -Match 'healthy'
        $row.SubText | Should -Match 'needs local Administrators on sub-ca02\.corp\.example\.test'
        $row.SubText | Should -Not -Match 'could not check'
        $row.NeedsAttention | Should -BeFalse
    }
    It 'the map colours the CA by its own checks too' {
        (Get-MspkiGuiOptionalReadMark -Findings $script:Fs).ContainsKey('#opt:C4') | Should -BeTrue
    }
    It 'a real problem still wins over the note' {
        $fs = @($script:Fs) + @((& $script:Mk 'C6' 'Warning' 'CONFIG_RISK' @('CA:ICertRequest')))
        $card = Get-MspkiGuiCaCard -CA $script:Ca -Findings $fs
        $card.Status | Should -Be 'Warning'
        $rows = @{}; foreach ($row in (ConvertTo-MspkiGuiRowList -Findings $fs)) { $rows[[string]$row.Id] = $row }
        $row = @(Get-MspkiGuiObjectList -Index (New-MspkiGuiGraphIndex -Graph $script:Graph -Findings $fs) -RowById $rows | Where-Object { $_.Id -eq $script:CaId })[0]
        $row.WorstStatus | Should -Be 'Warning'
        $row.NeedsAttention | Should -BeTrue
    }
    It 'a CA the account could not read at all is still "Could not check" (the CA read itself was refused)' {
        $fs = @((& $script:Mk 'R1' 'Skipped' 'PERMISSION_DENIED' @('CA:ICertRequest') 'The CA host turned down this account''s request to read the CA.'))
        (Get-MspkiGuiCaCard -CA $script:Ca -Findings $fs).Status | Should -Be 'CouldNotCheck'
    }
    It 'an administrator whose CA-side read was refused by another domain''s CA host sees the same note with the right it needs' {
        $fs = @((& $script:Mk 'A1' 'Pass' 'OK' @('CA:ICertRequest')), (& $script:Mk 'A2' 'Skipped' 'PERMISSION_DENIED' @('CAHost:WMI:StdRegProv')))
        $card = Get-MspkiGuiCaCard -CA $script:Ca -Findings $fs
        $card.StatusPill.Text | Should -Match '^Healthy'
        $card.StatusPill.Text | Should -Match 'needs local Administrators on sub-ca02\.corp\.example\.test'
    }
}
