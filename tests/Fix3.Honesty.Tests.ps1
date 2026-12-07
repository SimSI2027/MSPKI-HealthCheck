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

Describe 'A2 (D2): the certificate pane shows the same valid-from and valid-to as the data and the table' {
    It 'keeps a UTC value from issued-certificates.csv as UTC, so the pane does not shift it again' {
        $p = Join-Path $TestDrive 'issued-certificates.csv'
        [System.IO.File]::WriteAllLines($p, @(
                '"CA","Request id","Template","Requester","Common name","Valid from","Valid to","Serial number","Status"',
                '"Example-Sub-CA","7","Example-WebServer","CORP\std-user","web01.corp.example.test","2026-04-10T21:32:00Z","2027-04-10T21:32:00Z","61000000070A","Issued"'), (New-Object System.Text.UTF8Encoding($true)))
        $tb = (ConvertFrom-MspkiGuiIssuedCsv -Path $p).Table
        $r = $tb.Rows[0]
        ([datetime]$r['ValidTo']).Kind | Should -Be ([DateTimeKind]::Utc)
        # The pane gets the row as the window builds it (Show-MspkiGuiPkiIssuedRow: each column's value from the grid's row).
        $h = @{}; foreach ($c in 'CA', 'RequestText', 'Template', 'Requester', 'CommonName', 'ValidFrom', 'ValidTo', 'Serial', 'Status', 'Unpublished') { $h[$c] = $r[$c] }
        $pane = Get-MspkiGuiIssuedRowPane -Row $h -AsOf ([DateTime]::new(2026, 11, 20, 0, 0, 0, [DateTimeKind]::Utc))
        $facts = @{}; foreach ($f in $pane.Sections[0].Facts) { $facts[$f.Name] = $f.Value }
        $facts['Valid from'] | Should -Be '10 Apr 2026, 21:32 UTC'
        $facts['Valid to'] | Should -BeLike '10 Apr 2027, 21:32 UTC (*'
    }
}

Describe 'A3 (D3): an expired certificate is shown as expired, a revoked one as revoked, never with the green issued mark' {
    BeforeAll {
        $script:AsOf = [DateTime]::new(2026, 11, 20, 0, 0, 0, [DateTimeKind]::Utc)
        $p = Join-Path $TestDrive 'issued-a3.csv'
        [System.IO.File]::WriteAllLines($p, @(
                '"CA","Request id","Template","Requester","Common name","Valid from","Valid to","Serial number","Status"',
                '"Example-Sub-CA","1","Example-WebServer","CORP\std-user","old.corp.example.test","2025-01-10T10:00:00Z","2026-01-10T10:00:00Z","6100000001","Issued"',
                '"Example-Sub-CA","2","Example-WebServer","CORP\std-user","web01.corp.example.test","2026-04-10T10:00:00Z","2027-04-10T10:00:00Z","6100000002","Issued"',
                '"Example-Sub-CA","3","Example-WebServer","CORP\std-user","gone.corp.example.test","2026-04-10T10:00:00Z","2027-04-10T10:00:00Z","6100000003","Revoked"'), (New-Object System.Text.UTF8Encoding($true)))
        $script:Tb = (ConvertFrom-MspkiGuiIssuedCsv -Path $p -AsOf $script:AsOf).Table
    }
    It 'gives each table row the status word the grid shows: Expired, Issued, Revoked' {
        @($script:Tb.Rows | ForEach-Object { [string]$_['Shown'] }) | Should -Be @('Expired', 'Issued', 'Revoked')
        # The CA's own value stays in Status (the quick filters and the export use it).
        [string]$script:Tb.Rows[0]['Status'] | Should -Be 'Issued'
    }
    It 'shows the word, not the CA''s disposition, in the grid, and a green tick only for an issued certificate' {
        $xaml = [System.IO.File]::ReadAllText((Join-Path $script:RepoRoot 'src\Gui\MainWindow.xaml'))
        $i = $xaml.IndexOf('<DataGridTemplateColumn x:Name="ColIssStatus" Header="Status" SortMemberPath="Shown"')
        $i | Should -BeGreaterThan 0
        $col = $xaml.Substring($i, $xaml.IndexOf('</DataGridTemplateColumn>', $i) - $i)
        $col | Should -Match 'Binding="\{Binding \[Shown\]\}" Value="Expired"'
        $col | Should -Match 'Binding="\{Binding \[Shown\]\}" Value="Revoked"'
        $col | Should -Match 'Text="\{Binding \[Shown\]\}"'
    }
    It 'says Expired in the pane''s status for an expired certificate and has no green pill' {
        $h = @{}; foreach ($c in 'CA', 'RequestText', 'Template', 'Requester', 'CommonName', 'ValidFrom', 'ValidTo', 'Serial', 'Status', 'Unpublished') { $h[$c] = $script:Tb.Rows[0][$c] }
        $pane = Get-MspkiGuiIssuedRowPane -Row $h -AsOf $script:AsOf
        $facts = @{}; foreach ($f in $pane.Sections[0].Facts) { $facts[$f.Name] = $f.Value }
        $facts['Status'] | Should -Be 'Expired'
        @($pane.Pills | Where-Object { $_.Tone -eq 'Good' }).Count | Should -Be 0
        @($pane.Pills | ForEach-Object { $_.Text }) | Should -Contain 'Expired'
    }
}

Describe 'A4 and A5 (D7, D8): "component not present" says this view has no data, why, and what is needed, with the neutral mark' {
    BeforeAll {
        $inv = [pscustomobject]@{ IssuedCertificates = [pscustomobject]@{ Requested = $true; MaxRows = 50000; CAs = @(
                    [pscustomobject]@{ CA = 'Example Issuing CA'; Status = 'Unsupported'; Rows = 0 },
                    [pscustomobject]@{ CA = 'Example-Sub-CA2'; Status = 'Unsupported'; Rows = 0 }) } }
        $script:Cm = Get-MspkiGuiIssuedView -Inventory $inv
    }
    It 'does not comment on the health of the CAs' {
        $script:Cm.State | Should -Be 'ComponentMissing'
        $all = ($script:Cm.Title, $script:Cm.Text, $script:Cm.Why, (@($script:Cm.CaRows | ForEach-Object { $_.Text }) -join ' ')) -join ' '
        $all | Should -Not -Match 'wrong with the CA|CAs are (fine|healthy)|not a fault of the CA'
        $script:Cm.Text | Should -Match 'no data'
        $script:Cm.Text | Should -Match 'component'
        $script:Cm.Why | Should -Match 'AD CS management tools'
    }
    It 'uses the neutral "not available" mark, not the needs-rights lock' {
        # GUI-7 W-17: "a component is not on this computer" has one mark everywhere (the component glyph E950), never the lock.
        $script:Cm.Tone | Should -Be 'Neutral'
        $script:Cm.Glyph | Should -Be ([string][char]0xE950)
        foreach ($r in $script:Cm.CaRows) {
            $r.StatusPill.Tone | Should -Be 'Neutral'
            $r.StatusPill.Glyph | Should -Be ([string][char]0xE950)
            $r.StatusPill.Text | Should -Not -Be 'Could not check'
        }
    }
}

Describe 'A6 (D23): "normal for the built-in templates" only for a built-in template' {
    BeforeAll {
        $script:OnNoCa = { param([string]$Name, $Version)
            $t = [pscustomobject]@{ Name = $Name; ObjectFound = $true; DisplayName = $Name; SchemaVersion = $Version; Oid = '1.3.6.1.4.1.311.21.8.1.2.3'; Purposes = 'Server Authentication'; Validity = '1 year'; Renewal = '6 weeks'
                SubjectFrom = 'built from Active Directory'; ManagerApproval = $false; RaSignatures = 0; MinimalKeySize = 2048; Enroll = 'Domain Computers'; AutoEnroll = ''; AclRead = $true; PublishedOn = 0; Cells = @(); Risks = @() }
            $p = Get-MspkiGuiPkiTemplatePane -Template $t -Columns @()
            [string](@($p.Sections | Where-Object { $_.Title -eq 'Published on (0)' })[0]).Text }
    }
    It 'says it for a schema version 1 template (only Windows itself ships those)' {
        & $script:OnNoCa 'WebServer' 1 | Should -BeLike '*normal for the built-in templates*'
    }
    It 'does not say it for a template that may be custom (schema version 2 or later, or unknown)' {
        foreach ($v in 2, 4, $null) {
            $text = & $script:OnNoCa 'Example-CustomWebServer' $v
            $text | Should -BeLike 'No CA publishes this template*' -Because "schema version $v"
            $text | Should -Not -BeLike '*built-in*' -Because "schema version $v"
        }
    }
}

Describe 'A7 (owner decision): a CA whose findings are all Pass or Information shows the healthy status with its number of notes' {
    It 'shows "Healthy" and the count of notes, never "Information", on the CA card' {
        $f = @((& $script:Mk 'P1' 'CA' 'Pass' 'OK' 'Example Root CA' 'Example Root CA'),
            (& $script:Mk 'I1' 'CA' 'Information' 'OK' 'Example Root CA' 'Example Root CA'),
            (& $script:Mk 'I2' 'StaleRef' 'Information' 'OK' 'Example Root CA' 'Example Root CA'))
        $card = Get-MspkiGuiCaCard -CA $script:Root -Findings $f -Inventory $script:Inv
        $card.StatusPill.Text | Should -Be ('Healthy' + $script:MspkiGuiDot + '2 notes')
        $card.StatusPill.Tone | Should -Be 'Good'
        $one = Get-MspkiGuiCaCard -CA $script:Root -Findings @($f[0], $f[1]) -Inventory $script:Inv
        $one.StatusPill.Text | Should -Be ('Healthy' + $script:MspkiGuiDot + '1 note')
        (Get-MspkiGuiCaCard -CA $script:Root -Findings @($f[0]) -Inventory $script:Inv).StatusPill.Text | Should -Be 'Healthy'
    }
    It 'keeps a real problem as it is' {
        $f = @((& $script:Mk 'I1' 'CA' 'Information' 'OK' 'Example Root CA' 'Example Root CA'), (& $script:Mk 'W1' 'CA' 'Warning' 'X' 'Example Root CA' 'Example Root CA'))
        (Get-MspkiGuiCaCard -CA $script:Root -Findings $f -Inventory $script:Inv).StatusPill.Text | Should -Be 'Warning'
    }
    It 'shows the same for a CA known only by its certificate (an offline root) in the hierarchy' {
        $f = @((& $script:Mk 'I1' 'Hierarchy' 'Information' 'OK' 'Example Offline Root' ''), (& $script:Mk 'P1' 'Hierarchy' 'Pass' 'OK' 'Example Offline Root' ''))
        $pill = Get-MspkiGuiCaStatusPill -Findings $f
        $pill.Text | Should -Be ('Healthy' + $script:MspkiGuiDot + '1 note')
        $pill.Tone | Should -Be 'Good'
    }
}
