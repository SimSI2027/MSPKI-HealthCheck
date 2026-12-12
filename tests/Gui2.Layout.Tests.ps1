# GUI-2 Part A (REVIEW-GUI-1 D14, D15, D17, D18, D21, O2, O3): the pure side of "nothing cut, nothing overlapping". Break hints for host
# names, distinguished names and OIDs (a value wraps at dots and commas, never inside a label), one status pill per CA in its pane, no
# nested scrolling list in a pane, no "(s)" plural, the headline detail as short sentences, and the service title in words. Example
# names only; the window side is in tests\Gui2.Window.Tests.ps1.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    foreach ($f in 'GuiModel.ps1', 'GuiView.ps1', 'GuiEntity.ps1', 'GuiMission.ps1', 'GuiLifecycle.ps1', 'GuiPki.ps1', 'GuiMap.ps1') { . (Join-Path $script:RepoRoot ('src\Gui\' + $f)) }
    . (Join-Path $script:RepoRoot 'tools\dev\demo-site\EstateSample.ps1')
    $doc = ConvertFrom-MspkiJson -Text ([System.IO.File]::ReadAllText((Join-Path $script:FixturePath 'demo-results-v2.json'), [System.Text.Encoding]::UTF8))
    $folder = Join-Path $TestDrive 'estate'
    [void][System.IO.Directory]::CreateDirectory($folder)
    $doc = Add-MspkiEstateSample -Document $doc -World Example -Folder $folder -IssuedRows 400
    $p = Join-Path $folder 'results.json'
    [System.IO.File]::WriteAllText($p, ($doc | ConvertTo-Json -Depth 40 -Compress), (New-Object System.Text.UTF8Encoding($false)))
    $script:Estate = Read-MspkiGuiResults -Path $p
    $script:View = Get-MspkiGuiPkiHierarchyView -Inventory $script:Estate.Inventory -Findings @($script:Estate.Findings) -RunInfo $script:Estate.RunInfo
    $script:Zw = [string][char]0x200B; $script:Wj = [string][char]0x2060
}

Describe 'D14, D21: a host name, a distinguished name and an OID wrap at dots and commas only' {
    It 'adds an invisible break after each dot and comma and joins the text around a hyphen' {
        $t = Format-MspkiGuiBreakText -Text 'sub-ca01.corp.example.test'
        $t | Should -Be ('sub-' + $script:Wj + 'ca01.' + $script:Zw + 'corp.' + $script:Zw + 'example.' + $script:Zw + 'test')
        (Format-MspkiGuiBreakText -Text 'CN=Example-Sub-CA2,DC=corp,DC=example,DC=test') | Should -Be ('CN=Example-' + $script:Wj + 'Sub-' + $script:Wj + 'CA2,' + $script:Zw + 'DC=corp,' + $script:Zw + 'DC=example,' + $script:Zw + 'DC=test')
        (Format-MspkiGuiBreakText -Text '1.3.6.1.4.1.311.21.8.1') | Should -Match ('^1\.' + $script:Zw + '3\.' + $script:Zw)
    }
    It 'leaves a sentence, a short value and an empty value as they are' {
        Format-MspkiGuiBreakText -Text 'RSA 4096, sha256RSA' | Should -Be 'RSA 4096, sha256RSA'
        Format-MspkiGuiBreakText -Text 'Not required: requests are issued at once' | Should -Be 'Not required: requests are issued at once'
        Format-MspkiGuiBreakText -Text '' | Should -Be ''
        Format-MspkiGuiBreakText -Text 'web01' | Should -Be 'web01'
    }
    It 'groups a long serial number in blocks of eight, so that no single digit is left on a line' {
        $s = Format-MspkiGuiBreakText -Text '61000000A5B3C7D9E0F1A2B3C4D5E6F708192A' -Serial
        ($s -split $script:Zw).Count | Should -Be 5
        @($s -split $script:Zw | Select-Object -First 4 | ForEach-Object { $_.Length } | Select-Object -Unique) | Should -Be @(8)
    }
    It 'gives the text back unchanged when the hints are removed (what is copied never carries them)' {
        foreach ($v in 'sub-ca01.corp.example.test', 'CN=Example-Sub-CA2,DC=corp,DC=example,DC=test', '1.3.6.1.4.1.311') {
            Remove-MspkiGuiBreakHint -Text (Format-MspkiGuiBreakText -Text $v) | Should -BeExactly $v
        }
        Remove-MspkiGuiBreakHint -Text (Format-MspkiGuiBreakText -Text '61000000A5B3C7D9E0F1' -Serial) | Should -BeExactly '61000000A5B3C7D9E0F1'
    }
    It 'shows the facts of a CA pane with the hints and keeps the plain value for copying and for screen readers' {
        $row = @($script:View.Rows | Where-Object { $_.Name -eq 'Example-Sub-CA2' })[0]
        $pane = Get-MspkiGuiPkiCaPane -Row $row -View $script:View -Matrix $script:Estate.Inventory.TemplateMatrix -Inventory $script:Estate.Inventory
        $hostFact = @($pane.Sections[0].Facts | Where-Object { $_.Name -eq 'Host' })[0]
        $hostFact.Value | Should -Not -Match ('[' + $script:Zw + $script:Wj + ']')
        $hostFact.Shown | Should -Match $script:Zw
        Remove-MspkiGuiBreakHint -Text $hostFact.Shown | Should -BeExactly $hostFact.Value
        $pane.CopyText | Should -Not -Match ('[' + $script:Zw + $script:Wj + ']')
        Remove-MspkiGuiBreakHint -Text $pane.SubTitleShown | Should -BeExactly $pane.SubTitle
    }
}

Describe 'D15: one status in the pane of a CA' {
    It 'shows an offline root with the one pill "Expected to be off"; its notes and its CRL state are facts below' {
        $row = @($script:View.Rows | Where-Object { $_.ExpectedOff -and $_.Status -notin @('Warning', 'Fail', 'Critical', 'Error') })[0]
        $row | Should -Not -BeNullOrEmpty
        $pane = Get-MspkiGuiPkiCaPane -Row $row -View $script:View -Matrix $script:Estate.Inventory.TemplateMatrix -Inventory $script:Estate.Inventory
        @($pane.Pills).Count | Should -Be 1
        $pane.Pills[0].Text | Should -Be 'Expected to be off'
        $facts = @($pane.Sections[0].Facts)
        (@($facts | Where-Object { $_.Name -eq 'Findings' })[0]).Value | Should -Be ([string]$row.StatusPill.Text)
        (@($facts | Where-Object { $_.Name -eq 'CRL' })[0]).Value | Should -Be ([string]$row.CrlCell.Text)
    }
    It 'shows every other CA with the one pill of its row' {
        foreach ($row in @($script:View.Rows | Where-Object { -not $_.ExpectedOff -and $_.Kind -ne 'UnknownIssuer' })) {
            $pane = Get-MspkiGuiPkiCaPane -Row $row -View $script:View -Matrix $script:Estate.Inventory.TemplateMatrix -Inventory $script:Estate.Inventory
            @($pane.Pills).Count | Should -Be 1 -Because $row.Name
            $pane.Pills[0].Text | Should -Be ([string]$row.ShownPill.Text)
        }
    }
}

Describe 'D17: a pane never holds a list that scrolls inside the scrolling pane' {
    It 'lists at most 25 templates a CA serves, then one line that opens them all in the Templates view' {
        $big = ConvertFrom-MspkiJson -Text ([System.IO.File]::ReadAllText((Join-Path $script:FixturePath 'demo-results-v2.json'), [System.Text.Encoding]::UTF8))
        $bf = Join-Path $TestDrive 'big'; [void][System.IO.Directory]::CreateDirectory($bf)
        $big = Add-MspkiEstateSample -Document $big -World Example -Folder $bf -ExtraTemplates 400 -ExtraCas 2 -IssuedState NotRequested
        $bp = Join-Path $bf 'results.json'
        [System.IO.File]::WriteAllText($bp, ($big | ConvertTo-Json -Depth 40 -Compress), (New-Object System.Text.UTF8Encoding($false)))
        $d = Read-MspkiGuiResults -Path $bp
        $v = Get-MspkiGuiPkiHierarchyView -Inventory $d.Inventory -Findings @($d.Findings) -RunInfo $d.RunInfo
        $busy = @($v.Rows | Where-Object { $_.Enterprise } | Sort-Object TemplateCount -Descending)[0]
        $busy.TemplateCount | Should -BeGreaterThan 25
        $pane = Get-MspkiGuiPkiCaPane -Row $busy -View $v -Matrix $d.Inventory.TemplateMatrix -Inventory $d.Inventory
        $serves = @($pane.Sections | Where-Object { $_.Title -like 'What it serves*' })[0]
        @($serves.Links).Count | Should -Be 26
        $serves.Links[25].Tag | Should -BeLike 'pkiserve:*'
        $serves.More | Should -BeLike 'The first 25 of *'
    }
    It 'has no list with a height limit of its own in the pane markup' {
        $x = [System.IO.File]::ReadAllText((Join-Path $script:RepoRoot 'src\Gui\MainWindow.xaml'))
        $m = [regex]::Match($x, '(?s)<DataTemplate x:Key="PkiPane">.*?</DataTemplate>\s*<!-- The pane host')
        $m.Success | Should -BeTrue
        $m.Value | Should -Not -Match 'MaxHeight="408"'
        $m.Value | Should -Not -Match 'ItemsSource="\{Binding Links\}"[^>]*MaxHeight'
    }
}

Describe 'D18: no "(s)" on screen' {
    It 'says "1 issued or revoked certificate" and "900 issued or revoked certificates"' {
        $inv = [pscustomobject]@{ IssuedCertificates = [pscustomobject]@{ Requested = $true; CAs = @([pscustomobject]@{ CA = 'A'; Status = 'Read'; Rows = 1 }, [pscustomobject]@{ CA = 'B'; Status = 'Read'; Rows = 900 }) } }
        (Get-MspkiGuiIssuedCaFact -Inventory $inv -CaName 'A').Tip | Should -Be '1 issued or revoked certificate read from the CA database.'
        (Get-MspkiGuiIssuedCaFact -Inventory $inv -CaName 'B').Tip | Should -Be '900 issued or revoked certificates read from the CA database.'
    }
    It 'has no "(s)" in any text the window code or markup can show' {
        foreach ($f in @(Get-ChildItem -LiteralPath (Join-Path $script:RepoRoot 'src\Gui') -File | Where-Object { $_.Extension -in @('.ps1', '.xaml') })) {
            $hits = @([System.IO.File]::ReadAllLines($f.FullName) | Where-Object { $_ -match '[a-z]\(s\)' -and $_ -notmatch '^\s*#' -and $_ -notmatch "-replace|-match|\[regex\]|'\\\(s\\\)'" })
            $hits.Count | Should -Be 0 -Because ('{0}: {1}' -f $f.Name, ($hits | Select-Object -First 1))
        }
    }
}

Describe 'A3 (D9, D12): the Templates view at the minimum size' {
    It 'says which CAs were not read on one short line, with the whole sentence for the tooltip' {
        $one = Get-MspkiGuiPkiNotReadNote -Names @('Example Issuing CA 02') -Labels @{ 'Example Issuing CA 02' = 'Issuing CA 02' }
        $one.Short | Should -Be 'Not read in this run: Issuing CA 02. Its column shows what Active Directory lists.'
        $one.Full | Should -Be 'One CA was not read in this run: Example Issuing CA 02. Its column is from Active Directory only ("AD says so"); the CA''s own list could not confirm it.'
        $two = Get-MspkiGuiPkiNotReadNote -Names @('A CA', 'B CA')
        $two.Short | Should -Be 'Not read in this run: A CA, B CA. Their columns show what Active Directory lists.'
        $two.Full | Should -BeLike '2 CAs were not read in this run: A CA, B CA. Their columns are from Active Directory only*confirm them.'
    }
    It 'tells the grid how wide the longest template name is, so the wide layout can show it whole' {
        $tb = New-MspkiGuiPkiMatrixTable -Matrix $script:Estate.Inventory.TemplateMatrix -Hierarchy $script:View.Model
        $tb.NameWidth | Should -BeGreaterThan 150
        $longest = @($tb.Table.Rows | Sort-Object { ([string]$_['Title']).Length + ([string]$_['NameShown']).Length } -Descending)[0]
        # About 7.7 px per letter of the name in bold, 6.6 px per letter of the grey name, and the cell's own padding.
        $tb.NameWidth | Should -BeGreaterOrEqual ([int](([string]$longest['Title']).Length * 7.7))
    }
}

Describe 'D13, D20, C1: the issued-certificates table shows what fits, whole' {
    BeforeAll {
        $script:Csv = Join-Path $TestDrive 'estate\issued-certificates.csv'
        $script:Labels = @{ 'Example Issuing CA 01' = 'Issuing CA 01'; 'Example-Sub-CA2' = 'Sub-CA2' }
        $script:Issued = ConvertFrom-MspkiGuiIssuedCsv -Path $script:Csv -Labels $script:Labels
        $script:Chars = @{ CA = 19; Template = 24; Requester = 22; CommonName = 20; Serial = 38 }
        $script:Plan = { param([double]$w, [int]$cas = 2, [hashtable]$choice = @{}) $p = Get-MspkiGuiIssuedColumnPlan -Width $w -Chars $script:Chars -CaCount $cas -Choice $choice; $h = @{}; foreach ($c in $p.Columns) { $h[$c.Name] = $c }; [pscustomobject]@{ By = $h; Plan = $p } }
    }
    It 'reads a short CA name beside the full one, and how long the longest value of each text column is' {
        $script:Issued.Error | Should -BeNullOrEmpty
        $script:Issued.Table.Columns.Contains('CaShown') | Should -BeTrue
        $row = @($script:Issued.Table.Select("CA = 'Example-Sub-CA2'"))[0]
        [string]$row['CaShown'] | Should -Be 'Sub-CA2'
        foreach ($k in 'CA', 'Template', 'Requester', 'CommonName', 'Serial') { [int]$script:Issued.Chars[$k] | Should -BeGreaterThan 0 -Because $k }
        [int]$script:Issued.Chars.CA | Should -Be (@($script:Issued.Table.Rows | ForEach-Object { ([string]$_['CaShown']).Length } | Measure-Object -Maximum).Maximum)
    }
    It 'says the domain every requester shares once (in the header) and shows the account names alone' {
        $dom = [string]$script:Issued.Chars.RequesterDomain
        $dom | Should -Not -BeNullOrEmpty
        $row = $script:Issued.Table.Rows[0]
        [string]$row['Requester'] | Should -BeLike ($dom + '\*')
        [string]$row['RequesterShown'] | Should -Be ([string]$row['Requester']).Substring($dom.Length + 1)
        # Two domains among the requesters: nothing is left out.
        $mixed = Join-Path $TestDrive 'mixed.csv'
        $lines = @([System.IO.File]::ReadAllLines($script:Csv) | Select-Object -First 4)
        $lines[2] = $lines[2].Replace(($dom + '\'), 'OTHER\')
        [System.IO.File]::WriteAllLines($mixed, $lines)
        $m = ConvertFrom-MspkiGuiIssuedCsv -Path $mixed
        [string]$m.Chars.RequesterDomain | Should -BeNullOrEmpty
        [string]$m.Table.Rows[0]['RequesterShown'] | Should -Be ([string]$m.Table.Rows[0]['Requester'])
    }
    It 'at 1920 x 1080 shows the CA and every name whole; Valid from and the serial number join when there is room after the names' {
        $x = & $script:Plan 1066
        foreach ($n in 'CA', 'Request', 'Template', 'Requester', 'CommonName', 'ValidTo', 'Status') { $x.By[$n].Visible | Should -BeTrue -Because $n }
        $x.By['Serial'].Visible | Should -BeFalse
        $x.By['CommonName'].Width | Should -BeGreaterOrEqual (20 * 7.2 + 24)
        (& $script:Plan 1160).By['ValidFrom'].Visible | Should -BeTrue
        (& $script:Plan 1160).Plan.Cut | Should -BeFalse
        # Each text column is at least as wide as its longest value needs (about 7.2 px a letter and the cell's padding).
        $x.By['Template'].Width | Should -BeGreaterOrEqual (24 * 7.2 + 24)
        $x.By['Requester'].Width | Should -BeGreaterOrEqual (22 * 7.2 + 24)
        $x.By['CA'].Width | Should -BeGreaterOrEqual (19 * 7.2 + 24)
        $x.Plan.Cut | Should -BeFalse
    }
    It 'shows the serial number whole as soon as the table is wide enough for it' {
        $x = & $script:Plan 1500
        $x.By['Serial'].Visible | Should -BeTrue
        $x.By['Serial'].Width | Should -BeGreaterOrEqual (38 * 6.7 + 24)
    }
    It 'at the minimum size keeps request, template, common name, valid to and status, and never a horizontal scroll bar' {
        $x = & $script:Plan 606
        foreach ($n in 'Request', 'Template', 'CommonName', 'ValidTo', 'Status') { $x.By[$n].Visible | Should -BeTrue -Because $n }
        # The requester joins as soon as the names on show keep their whole width (it is in the details pane and the column chooser).
        foreach ($n in 'Requester', 'ValidFrom', 'Serial') { $x.By[$n].Visible | Should -BeFalse -Because $n }
        $x.By['CA'].Visible | Should -BeTrue -Because 'FIX-5 B7: with two CAs the CA column is shown by default'
        # The name columns (now with the CA, FIX-5 B7) share the room in proportion; none goes below its minimum (the tooltip has it whole).
        # How to give the names more room at this size is left for the GUI polish session.
        # GUI-9: "Common name" is never narrower than its header (108 px, it had 100); the 3 px come from the template column, which
        # still has more than its own minimum (100).
        $x.By['Template'].Width | Should -BeGreaterOrEqual 106
        $x.By['CommonName'].Width | Should -BeGreaterOrEqual 108
        (@($x.Plan.Columns | Where-Object { $_.Visible } | ForEach-Object { $_.Width } | Measure-Object -Sum).Sum) | Should -BeLessOrEqual 606
    }
    It 'leaves the CA column out when one CA issued everything (it would say the same in every row)' {
        (& $script:Plan 1066 1).By['CA'].Visible | Should -BeFalse
    }
    It 'follows the column chooser: a column the user turned on is shown, one turned off is hidden; request and template always stay' {
        $x = & $script:Plan 1066 2 @{ Serial = $true; Requester = $false; Request = $false; Template = $false }
        $x.By['Serial'].Visible | Should -BeTrue
        $x.By['Requester'].Visible | Should -BeFalse
        $x.By['Request'].Visible | Should -BeTrue
        $x.By['Template'].Visible | Should -BeTrue
        @($x.Plan.Choices | ForEach-Object { $_.Name }) | Should -Be @('CA', 'Requester', 'CommonName', 'ValidFrom', 'ValidTo', 'Serial', 'Status')
        (@($x.Plan.Choices | Where-Object { $_.Name -eq 'Serial' })[0]).Checked | Should -BeTrue
        (@($x.Plan.Choices | Where-Object { $_.Name -eq 'Serial' })[0]).Label | Should -Be 'Serial number'
    }
    It 'orders the rows by CA first when several CAs issued, so that request ids do not look repeated (D20)' {
        Get-MspkiGuiIssuedDefaultSort -CaCount 2 | Should -Be 'CA ASC, RequestId ASC'
        Get-MspkiGuiIssuedDefaultSort -CaCount 1 | Should -Be 'RequestId ASC'
    }
}

Describe 'A3: a "no rows" state of the issued certificates uses the details pane' {
    It 'lists the result for each CA in the pane when the component is missing, with what to do' {
        $inv = [pscustomobject]@{ IssuedCertificates = [pscustomobject]@{ Requested = $true; MaxRows = 50000; CAs = @([pscustomobject]@{ CA = 'Example Issuing CA 01'; Status = 'Unsupported'; Rows = 0 }, [pscustomobject]@{ CA = 'Example-Sub-CA2'; Status = 'Unsupported'; Rows = 0 }) } }
        $v = Get-MspkiGuiIssuedView -Inventory $inv
        $v.State | Should -Be 'ComponentMissing'
        $p = Get-MspkiGuiIssuedStatePane -View $v -Labels @{ 'Example Issuing CA 01' = 'Issuing CA 01' }
        $p.Kind | Should -Be 'Pki'
        $p.Title | Should -Be $v.Title
        $by = @($p.Sections | Where-Object { $_.Title -eq 'Result for each CA (2)' })[0]
        $by | Should -Not -BeNullOrEmpty
        @($by.Facts | ForEach-Object { $_.Name }) | Should -Be @('Issuing CA 01', 'Example-Sub-CA2')
        $by.Facts[0].Value | Should -Be 'Not read: the component is not on this computer'
        (@($p.Sections | Where-Object { $_.Title -eq 'What to do' })[0]).Text | Should -BeLike '*from a computer that has the AD CS management tools*'
        (@($p.Sections | Where-Object { $_.Title -eq 'What the option reads' })[0]).Text | Should -BeLike '*never reads a certificate, a request or a key*'
        $p.CopyText | Should -BeLike '*Example Issuing CA 01: Not read: the component is not on this computer*'
    }
    It 'says why the option is off and how to turn it on when the run did not ask for it' {
        $v = Get-MspkiGuiIssuedView -Inventory ([pscustomobject]@{ IssuedCertificates = [pscustomobject]@{ Requested = $false; CAs = @() } })
        $p = Get-MspkiGuiIssuedStatePane -View $v
        @($p.Sections | ForEach-Object { $_.Title }) | Should -Be @('What the option reads', 'Why it is off by default', 'How to turn it on')
        (@($p.Sections | Where-Object { $_.Title -eq 'How to turn it on' })[0]).Text | Should -BeLike '*Run options*Also read what each CA has issued*'
    }
}

Describe 'O2: the detail under the Overview headline is short sentences with the right verb' {
    BeforeAll {
        $script:Cov = {
            param([bool]$Crl, [bool]$Cert, [string[]]$Reasons = @())
            [pscustomobject]@{ State = 'Partial'; Reasons = $Reasons; Cas = @([pscustomobject]@{ Name = 'Example Issuing CA 02'; Read = $false; WhyText = 'the CA did not answer and the cause is not known'; CrlChecked = $Crl; CertChecked = $Cert }) }
        }
    }
    It 'says "its CA certificate was checked where it publishes it" for one certificate, and ends every fact with a full stop' {
        $t = Get-MspkiGuiCoverageHeadlinePart -Coverage (& $script:Cov $false $true)
        $t | Should -Be ' Example Issuing CA 02 could not be read: the CA did not answer and the cause is not known. Its CA certificate was checked where it publishes it. Its own settings were not checked. No CRL of Example Issuing CA 02 was found to check.'
        $t | Should -Not -Match ';'
    }
    It 'says "were checked ... them" for CRLs, alone or with the certificate' {
        (Get-MspkiGuiCoverageHeadlinePart -Coverage (& $script:Cov $true $true)) | Should -BeLike '* Its CRLs and its CA certificate were checked where it publishes them. Its own settings were not checked.'
        (Get-MspkiGuiCoverageHeadlinePart -Coverage (& $script:Cov $true $false)) | Should -BeLike '* Its CRLs were checked where it publishes them. Its own settings were not checked.'
    }
    It 'does not say twice that no CRL of an unread CA was found' {
        $c = & $script:Cov $false $true @('Example Issuing CA 02 could not be read: the CA did not answer', 'No CRL checked for Example Issuing CA 02: no CRL of it was found where it publishes them', 'The CA database was not read for NDES requests')
        Get-MspkiGuiCoverageGapPart -Coverage $c | Should -Be ' Also not checked: the CA database was not read for NDES requests.'
        $only = & $script:Cov $false $true @('No CRL checked for Example Issuing CA 02: no CRL of it was found where it publishes them')
        Get-MspkiGuiCoverageGapPart -Coverage $only | Should -Be ''
        # A CA that WAS read and has no CRL is still named here: nothing else says it.
        $read = [pscustomobject]@{ State = 'Partial'; Reasons = @('No CRL checked for Example Issuing CA 01: no CRL of it was found where it publishes them'); Cas = @([pscustomobject]@{ Name = 'Example Issuing CA 01'; Read = $true; WhyText = ''; CrlChecked = $false; CertChecked = $true }) }
        Get-MspkiGuiCoverageGapPart -Coverage $read | Should -BeLike ' Also not checked: no CRL checked for Example Issuing CA 01*'
    }
}

Describe 'O3: the pane of a service says its kind in words and never "Usable: Yes" for an address that only answers' {
    BeforeAll {
        $script:SvcIndex = {
            param($usable)
            $e = [pscustomobject]@{ Id = 'svc:webenrollment:http://ca01.corp.example.test/certsrv/'; Type = 'Service'; Name = 'WebEnrollment on ca01.corp.example.test'
                Properties = [pscustomobject]@{ Kind = 'WebEnrollment'; Url = 'http://ca01.corp.example.test/certsrv/'; Usable = $usable; Answers = 'http://ca01.corp.example.test/certsrv/: HTTP 403' }; Parents = @() }
            New-MspkiGuiGraphIndex -Graph ([pscustomobject]@{ Entities = @($e); Relations = @(); Observations = @() }) -Findings @()
        }
    }
    It 'titles it "Web Enrollment on ca01"' {
        $ix = & $script:SvcIndex $true
        $p = Get-MspkiGuiEntityPane -Index $ix -Id 'svc:webenrollment:http://ca01.corp.example.test/certsrv/' -RowById @{}
        $p.Title | Should -Be 'Web Enrollment on ca01'
    }
    It 'leaves the Usable flag out when it is true, and shows "No" when the service was proven unusable' {
        $p = Get-MspkiGuiEntityPane -Index (& $script:SvcIndex $true) -Id 'svc:webenrollment:http://ca01.corp.example.test/certsrv/' -RowById @{}
        @($p.Facts | ForEach-Object { $_.Name }) | Should -Not -Contain 'Usable'
        @($p.Facts | ForEach-Object { $_.Name }) | Should -Contain 'Answers'
        $q = Get-MspkiGuiEntityPane -Index (& $script:SvcIndex $false) -Id 'svc:webenrollment:http://ca01.corp.example.test/certsrv/' -RowById @{}
        (@($q.Facts | Where-Object { $_.Name -eq 'Usable' })[0]).Value | Should -Be 'No'
    }
}

Describe 'O1: the Overview map card never shows a node cut by its top edge' {
    It 'hides a node whose circle or label crosses the line under the captions, and only when the card scrolled the map' {
        # The card scrolled the map by 100 px; the captions are 28 px high, so the edge is at 128. (FINISH-1: the rule is part of
        # Get-MspkiGuiMapCardPlan, which also leaves out what is above the card, and every link without both ends.)
        $on = { param([double]$y, [double]$off) (Get-MspkiGuiMapCardPlan -Nodes @([pscustomobject]@{ Id = 'n'; Kind = 'Endpoint'; Y = $y }) -Top 0 -Offset $off -HeaderHeight 28).Shown['n'] }
        & $on 130 100 | Should -BeFalse    # half above, half below
        & $on 145 100 | Should -BeFalse    # its label starts 3 px above the edge
        & $on 151 100 | Should -BeTrue     # whole, just below the edge
        & $on 60 100 | Should -BeFalse     # far above: not on the card
        & $on 30 0 | Should -BeTrue        # a map that fits: nothing is hidden
    }
    It 'no longer lays a fade over the first rows of the card' {
        $src = [System.IO.File]::ReadAllText((Join-Path $script:RepoRoot 'src\Gui\GuiMapPage.ps1'))
        $src | Should -Match "MapTopStrip\.Visibility = 'Collapsed'"
        $src | Should -Not -Match "MapTopStrip\.Visibility = \$\(if"
    }
}

Describe 'A5-31: the full-page map uses a wide screen and never cuts the "Candidates" label' {
    BeforeAll {
        $ix = New-MspkiGuiGraphIndex -Graph $script:Estate.Graph -Findings @($script:Estate.Findings)
        $st = @{}; foreach ($x in @($script:Estate.Findings)) { $st[[string]$x.Id] = [string]$x.Status }
        $script:MapIx = $ix; $script:MapSt = $st
        function New-TestMapModel { Get-MspkiGuiMapView -Model (Get-MspkiGuiMapModel -Index $script:MapIx -FindingStatus $script:MapSt) }
    }
    It 'spreads the columns of a narrow map over the width of the view, at most 260 px more between two columns' {
        $m1 = New-TestMapModel
        $h1 = Set-MspkiGuiMapLayout -Model $m1 -Natural -LabelWidth 240 -Gap 46
        $w1 = [double]$m1.Width
        $m2 = New-TestMapModel
        [void](Set-MspkiGuiMapLayout -Model $m2 -Natural -LabelWidth 240 -Gap 46 -FillWidth ($w1 + 300))
        [double]$m2.Width | Should -BeGreaterThan ($w1 + 200)
        [double]$m2.Width | Should -BeLessOrEqual ($w1 + 300)
        $m3 = New-TestMapModel
        [void](Set-MspkiGuiMapLayout -Model $m3 -Natural -LabelWidth 240 -Gap 46 -FillWidth ($w1 + 5000))
        [double]$m3.Width | Should -BeLessOrEqual ($w1 + 260 * ([int]$m3.Layers - 1))
        # A view narrower than the map changes nothing.
        $m4 = New-TestMapModel
        [void](Set-MspkiGuiMapLayout -Model $m4 -Natural -LabelWidth 240 -Gap 46 -FillWidth 200)
        [double]$m4.Width | Should -Be $w1
    }
}

Describe 'A5-31: the map is laid out again when the view gets another width' {
    It 'asks for a new layout only for a change of more than 120 px, and never for a view without a width' {
        Test-MspkiGuiMapRelayout -LaidOutFor 0 -ViewWidth 1600 | Should -BeTrue      # laid out before the page was ever shown
        Test-MspkiGuiMapRelayout -LaidOutFor 1600 -ViewWidth 1560 | Should -BeFalse
        Test-MspkiGuiMapRelayout -LaidOutFor 1600 -ViewWidth 900 | Should -BeTrue
        Test-MspkiGuiMapRelayout -LaidOutFor 900 -ViewWidth 0 | Should -BeFalse
    }
}
