# GUI-1: the "CAs and templates" page, pure side (src/Gui/GuiPki.ps1): the hierarchy rows, the template and CA matrix as a table, the
# template and CA panes, and the issued-certificate states. Before GUI-1 the window had none of this (REQUIREMENTS CT-01, CT-02, IC-04 were
# engine-only). Example names only; the estate fixture is the example.test results fixture extended by the developer sample core.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    foreach ($f in 'GuiModel.ps1', 'GuiView.ps1', 'GuiEntity.ps1', 'GuiMission.ps1', 'GuiLifecycle.ps1', 'GuiPki.ps1') { . (Join-Path $script:RepoRoot ('src\Gui\' + $f)) }
    . (Join-Path $script:RepoRoot 'tools\dev\demo-site\EstateSample.ps1')
    $script:NewEstate = {
        param([string]$Folder, [hashtable]$Options = @{})
        $doc = ConvertFrom-MspkiJson -Text ([System.IO.File]::ReadAllText((Join-Path $script:FixturePath 'demo-results-v2.json'), [System.Text.Encoding]::UTF8))
        [void][System.IO.Directory]::CreateDirectory($Folder)
        $doc = Add-MspkiEstateSample -Document $doc -World Example -Folder $Folder @Options
        $p = Join-Path $Folder 'results.json'
        [System.IO.File]::WriteAllText($p, ($doc | ConvertTo-Json -Depth 40 -Compress), (New-Object System.Text.UTF8Encoding($false)))
        return (Read-MspkiGuiResults -Path $p)
    }
    $script:Estate = & $script:NewEstate (Join-Path $TestDrive 'estate') @{ IssuedRows = 400 }
    $script:View = Get-MspkiGuiPkiHierarchyView -Inventory $script:Estate.Inventory -Findings @($script:Estate.Findings) -RunInfo $script:Estate.RunInfo
    $script:Table = New-MspkiGuiPkiMatrixTable -Matrix $script:Estate.Inventory.TemplateMatrix -Hierarchy $script:View.Model
    $script:Shown = { param([string]$Filter) @((New-Object System.Data.DataView($script:Table.Table, $Filter, 'Order ASC, Title ASC', 'CurrentRows')) | ForEach-Object { [string]$_['Name'] }) }
}

Describe 'Hierarchy view (B1)' {
    It 'lists every CA under its root, hierarchy by hierarchy, with the offline root at the top of its own' {
        # The fixture has three blocks: two roots, and one CA whose own certificate was never read (so nobody knows its issuer).
        $script:View.Hierarchies | Should -Be 3
        $script:View.OfflineRoots | Should -Be 2
        $rows = @($script:View.Rows)
        $line = @($rows | ForEach-Object { '{0}:{1}' -f $_.Depth, $_.Name }) -join '|'
        $line | Should -BeLike '*0:Example Root CA|1:Example Issuing CA 01*'
        $line | Should -BeLike '*0:Example-Root-CA2|1:Example-Sub-CA2*'
        $line | Should -BeLike '*0:Issuer not known|1:Example Issuing CA 02*'
        $sub = @($rows | Where-Object { $_.Name -eq 'Example-Sub-CA2' })[0]
        $sub.Group | Should -BeLike 'Hierarchy * of 3*Example-Root-CA2*1 CA under it'
        $sub.HasParent | Should -BeTrue
        $sub.NotConfirmed | Should -BeFalse
        (@($rows | Where-Object { $_.Name -eq 'Issuer not known' })[0]).Sub | Should -BeLike 'The certificate of the CA below was not read*'
        (@($rows | Where-Object { $_.Name -eq 'Issuer not known' })[0]).ExpectedOff | Should -BeFalse
    }

    It 'shows an offline root as expected to be off, never as failing or as "could not check"' {
        $root = @($script:View.Rows | Where-Object { $_.Name -eq 'Example-Root-CA2' })[0]
        $root.KindText | Should -Be 'Offline root CA'
        $root.OffPill.Text | Should -Be 'Expected to be off'
        $root.OffPill.Tone | Should -Be 'Neutral'
        $root.ShownPill.Text | Should -Be 'Expected off'
        $root.Sub | Should -Be 'Offline root CA'
        $root.StatusPill.Tone | Should -Not -BeIn @('Bad', 'Admin')
        $root.CrlPill.Text | Should -Be 'CRL healthy'
        $root.TemplatesText | Should -Be ([string][char]0x2014)
        $root.Say | Should -BeLike 'Example-Root-CA2, Offline root CA, expected to be off, valid until *'
    }

    It 'gives each CA its type, validity with the time left, CRL state, templates served and issued count' {
        $sub = @($script:View.Rows | Where-Object { $_.Name -eq 'Example-Sub-CA2' })[0]
        $sub.Sub | Should -Be 'Enterprise subordinate CA'
        $sub.Host | Should -Be 'sub-ca02.pki.example.test'
        $sub.Label | Should -Be 'Sub-CA2'
        $sub.ValidDate | Should -Match '^\d{1,2} [A-Z][a-z]{2} 20\d\d$'
        $sub.ValidLeft | Should -Be '9 years left'
        $sub.CrlPill.Text | Should -Be 'CRL healthy'
        $sub.TemplatesText | Should -Be '2'
        $sub.TemplatesTip | Should -BeLike "2 on the CA's own list (3 listed in Active Directory)*"
        $sub.IssuedKnown | Should -BeTrue
        [int]($sub.IssuedText -replace '\D', '') | Should -BeGreaterThan 0
        $sub.Say | Should -BeLike 'Example-Sub-CA2, Enterprise subordinate CA under Example-Root-CA2, status: *, valid until *, CRL healthy, 2 templates, * issued certificates read'
        $sub.Tag | Should -Be 'pkica:ca:example-sub-ca2'
    }

    It 'marks the validity of a CA close to its end with the run''s thresholds and words, not colour alone' {
        $v = Get-MspkiGuiPkiValidity -NotAfter '2027-01-10T00:00:00Z' -DaysLeft 41 -IsRoot $false -RunInfo $null
        $v.Tone | Should -Be 'Bad'; $v.Left | Should -Be '41 days left'; $v.Glyph | Should -Not -BeNullOrEmpty
        (Get-MspkiGuiPkiValidity -NotAfter '2027-05-10T00:00:00Z' -DaysLeft 150 -IsRoot $false).Tone | Should -Be 'Warn'
        (Get-MspkiGuiPkiValidity -NotAfter '2027-05-10T00:00:00Z' -DaysLeft 150 -IsRoot $true).Tone | Should -Be 'Bad'
        (Get-MspkiGuiPkiValidity -NotAfter '2020-05-10T00:00:00Z' -DaysLeft -30 -IsRoot $false).Left | Should -Be 'Expired 30 days ago'
        (Get-MspkiGuiPkiValidity -NotAfter '2036-05-10T00:00:00Z' -DaysLeft 3000 -IsRoot $false -RunInfo ([pscustomobject]@{ Parameters = [pscustomobject]@{ IssuingCaWarningDays = 4000; IssuingCaCriticalDays = 90 } })).Tone | Should -Be 'Warn'
        (Get-MspkiGuiPkiValidity -NotAfter '' -DaysLeft $null -IsRoot $false).Date | Should -Be 'Not read'
    }

    It 'says "not read" with the reason when the run did not read what a CA issued' {
        $inv = [pscustomobject]@{ EnterpriseCAs = @() }
        (Get-MspkiGuiIssuedCaFact -Inventory $inv -CaName 'Example-Sub-CA').Text | Should -Be 'Not read'
        (Get-MspkiGuiIssuedCaFact -Inventory $inv -CaName 'Example-Sub-CA').Tip | Should -BeLike '*off by default*'
        $inv2 = [pscustomobject]@{ IssuedCertificates = [pscustomobject]@{ Requested = $true; CAs = @([pscustomobject]@{ CA = 'A'; Status = 'Unsupported'; Rows = 0 }, [pscustomobject]@{ CA = 'B'; Status = 'Truncated'; Rows = 50000 }, [pscustomobject]@{ CA = 'C'; Status = 'PermissionDenied'; Rows = 0 }) } }
        (Get-MspkiGuiIssuedCaFact -Inventory $inv2 -CaName 'A').Tip | Should -BeLike '*does not have the CA administration component*'
        (Get-MspkiGuiIssuedCaFact -Inventory $inv2 -CaName 'B').Text | Should -Be '50,000+'
        (Get-MspkiGuiIssuedCaFact -Inventory $inv2 -CaName 'C').Tip | Should -BeLike '*refused this account*'
        (Get-MspkiGuiIssuedCaFact -Inventory $inv2 -CaName 'A' -Enterprise $false).Text | Should -Be ([string][char]0x2014)
    }

    It 'rebuilds the hierarchy for a results file written before it was stored' {
        $inv = $script:Estate.Inventory | Select-Object *
        $inv.PSObject.Properties.Remove('Hierarchy')
        (Get-MspkiGuiPkiHierarchyView -Inventory $inv -Findings @($script:Estate.Findings) -RunInfo $script:Estate.RunInfo).Hierarchies | Should -Be 3
        (Get-MspkiGuiPkiHierarchyView -Inventory $null).Rows.Count | Should -Be 0
    }
}

Describe 'Template and CA matrix (B2)' {
    It 'orders the CA columns by hierarchy and says under which root each CA sits' {
        @($script:Table.Columns | ForEach-Object { $_.Name }) | Should -Be @('Example Issuing CA 01', 'Example-Sub-CA2', 'Example Issuing CA 02')
        $script:Table.Columns[1].Under | Should -Be 'Under Example-Root-CA2'
        $script:Table.Columns[1].Label | Should -Be 'Sub-CA2'
        $script:Table.Columns[1].UnderShort | Should -BeLike 'Hierarchy *'
        $script:Table.Columns[1].Read | Should -BeTrue
        $script:Table.Columns[2].Read | Should -BeFalse
        $script:Table.NotRead | Should -Be @('Example Issuing CA 02')
        $script:Table.Columns[1].Tip | Should -BeLike '*Serves 2 templates (its own list)*'
    }

    It 'gives every cell state an icon and a word (never colour alone)' {
        foreach ($s in 'Confirmed', 'Referenced', 'AdOnly', 'CaOnly') {
            $i = Get-MspkiGuiPkiCellInfo -State $s
            $i.Word | Should -Not -BeNullOrEmpty
            $i.Glyph | Should -Not -BeNullOrEmpty
            $i.Say | Should -Not -BeNullOrEmpty
        }
        (Get-MspkiGuiPkiCellInfo -State 'Confirmed').Word | Should -Be 'Published'
        (Get-MspkiGuiPkiCellInfo -State 'Referenced').Word | Should -Be 'AD says so'
        (Get-MspkiGuiPkiCellInfo -State 'AdOnly').Tone | Should -Be 'Warn'
        (Get-MspkiGuiPkiCellInfo -State 'None').Say | Should -Be 'not published'
        (Get-MspkiGuiPkiCellInfo -State '').Word | Should -Be ''
    }

    It 'fills one row per template with the cell of each CA, and flags AD and the CA disagreeing' {
        $t = $script:Table.Table
        $t.Rows.Count | Should -Be $script:Estate.Inventory.TemplateMatrix.Counts.Templates
        $row = @($t.Select("Name = 'Example-UserAuth'"))[0]
        $row['W1'] | Should -Be 'AD only'
        $row['T1'] | Should -Be 'Warn'
        $row['Disagree'] | Should -Be 1
        $row['Say'] | Should -BeLike '*Example-Sub-CA2: Active Directory and the CA disagree*'
        $ok = @($t.Select("Name = 'Example-ComputerAuth'"))[0]
        $ok['W1'] | Should -Be 'Published'; $ok['G1'] | Should -Be ([string][char]0xE73E); $ok['W0'] | Should -Be ''
        $ref = @($t.Select('R2 > 0'))[0]
        $ref['W2'] | Should -Be 'AD says so'
        $script:Table.Counts.Disagree | Should -Be 1
        $script:Table.Counts.WithRisks | Should -Be 1
        $script:Table.Counts.Nowhere | Should -BeGreaterThan 0
        ($script:Table.Counts.Published + $script:Table.Counts.Nowhere) | Should -Be $script:Table.Counts.Templates
    }

    It 'names a template published nowhere and one with findings in the Findings column' {
        $t = $script:Table.Table
        @($t.Select("Name = 'SmartcardLogon'"))[0]['RiskText'] | Should -Be 'On no CA'
        $risk = @($t.Select("Name = 'Example-TLSWebServer'"))[0]
        $risk['RiskText'] | Should -Be '1 finding'; $risk['RiskTone'] | Should -Be 'Warn'
    }

    It 'filters by chip, CA, purpose and search words, and sorts published templates first' {
        (& $script:Shown (Get-MspkiGuiPkiMatrixFilter -Chip Nowhere)).Count | Should -Be $script:Table.Counts.Nowhere
        (& $script:Shown (Get-MspkiGuiPkiMatrixFilter -Chip Published)).Count | Should -Be $script:Table.Counts.Published
        (& $script:Shown (Get-MspkiGuiPkiMatrixFilter -Chip Disagree)) | Should -Be @('Example-UserAuth')
        (& $script:Shown (Get-MspkiGuiPkiMatrixFilter -Chip Risks)) | Should -Be @('Example-TLSWebServer')
        (& $script:Shown (Get-MspkiGuiPkiMatrixFilter -CaIndex 1)) | Sort-Object | Should -Be @('Example-ComputerAuth', 'Example-TLSWebServer', 'Example-UserAuth')
        (& $script:Shown (Get-MspkiGuiPkiMatrixFilter -Text 'tls web')) | Should -Be @('Example-TLSWebServer')
        (& $script:Shown (Get-MspkiGuiPkiMatrixFilter -Purpose 'Secure Email')) | Should -Contain 'Example-UserAuth'
        (& $script:Shown (Get-MspkiGuiPkiMatrixFilter -Purpose 'Secure Email')) | Should -Not -Contain 'Example-TLSWebServer'
        $all = & $script:Shown ''
        $on = @($all | ForEach-Object { [int]@($script:Table.Table.Select(("Name = '{0}'" -f $_)))[0]['PublishedOn'] })
        $firstNowhere = [array]::IndexOf($on, 0)
        $firstNowhere | Should -BeGreaterThan 0
        @($on[$firstNowhere..($on.Count - 1)] | Where-Object { $_ -gt 0 }).Count | Should -Be 0
    }

    It 'treats search text as text, never as filter syntax' {
        { & $script:Shown (Get-MspkiGuiPkiMatrixFilter -Text "o'brien [x] 100% * OR 1=1") } | Should -Not -Throw
        (& $script:Shown (Get-MspkiGuiPkiMatrixFilter -Text "' OR Name LIKE '%")).Count | Should -Be 0
        ConvertTo-MspkiGuiFilterLiteral -Text "a'b[c]%*" -Like | Should -Be "a''b[[]c[]][%][*]"
        ConvertTo-MspkiGuiFilterLiteral -Text "a'b[c]" | Should -Be "a''b[c]"
    }

    It 'exports the rows on show with one column per CA and the cell words in full' {
        $dv = New-Object System.Data.DataView($script:Table.Table, (Get-MspkiGuiPkiMatrixFilter -CaIndex 1), 'Title ASC', 'CurrentRows')
        $x = Get-MspkiGuiPkiMatrixExport -Rows @($dv) -Columns $script:Table.Columns -ByName $script:Table.ByName
        $x.Head[0] | Should -Be 'Template'
        @($x.Head | Where-Object { $_ -like 'CA: *' }) | Should -Be @('CA: Example Issuing CA 01', 'CA: Example-Sub-CA2', 'CA: Example Issuing CA 02')
        $x.Rows.Count | Should -Be 3
        $line = @($x.Rows | Where-Object { $_[0] -eq 'Example-UserAuth' })[0]
        $line[$x.Head.IndexOf('CA: Example-Sub-CA2')] | Should -Be 'AD lists it, the CA does not offer it'
        $line[$x.Head.IndexOf('May enroll')] | Should -BeLike 'Domain Users*'
    }

    It 'builds 500 templates x 20 CAs and filters them natively in a few milliseconds' -Tag 'Perf' {
        $big = & $script:NewEstate (Join-Path $TestDrive 'big') @{ ExtraTemplates = 490; ExtraCas = 17; IssuedState = 'NotRequested' }
        $h = Get-MspkiGuiPkiHierarchy -Inventory $big.Inventory
        $tb = New-MspkiGuiPkiMatrixTable -Matrix $big.Inventory.TemplateMatrix -Hierarchy $h
        $tb.Counts.Templates | Should -BeGreaterOrEqual 500
        $tb.Counts.CAs | Should -Be 20
        # BUILD-4 E5: one warm-up, then the median of 5 with a full garbage collection before each, so full-suite load does not decide it.
        $filter = Get-MspkiGuiPkiMatrixFilter -Text 'app 1' -Chip Published -CaIndex 7
        $n = (New-Object System.Data.DataView($tb.Table, $filter, 'R7 DESC, Title ASC', 'CurrentRows')).Count
        $ms = @(foreach ($i in 1..5) { [GC]::Collect(); [GC]::WaitForPendingFinalizers(); $sw = [Diagnostics.Stopwatch]::StartNew(); $dv = New-Object System.Data.DataView($tb.Table, $filter, 'R7 DESC, Title ASC', 'CurrentRows'); [void]$dv.Count; $sw.Elapsed.TotalMilliseconds })
        $n | Should -BeGreaterThan 0
        @($ms | Sort-Object)[2] | Should -BeLessThan (Get-TestPerfBudget 25)
    }
}

Describe 'Template and CA panes' {
    It 'shows what a template issues, who may request it, where it is published and its risk findings' {
        $t = $script:Table.ByName['Example-TLSWebServer']
        $rowById = @{}; foreach ($f in @($script:Estate.Findings)) { $rowById[[string]$f.Id] = [pscustomobject]@{ Finding = $f } }
        $p = Get-MspkiGuiPkiTemplatePane -Template $t -Columns $script:Table.Columns -RowById $rowById
        $p.Kind | Should -Be 'Pki'; $p.Sub | Should -Be 'Template'
        $p.Title | Should -Be 'Example TLSWebServer'
        $facts = @{}; foreach ($s in $p.Sections) { foreach ($f in $s.Facts) { $facts[$f.Name] = $f.Value } }
        $facts['Purposes'] | Should -BeLike 'Server Authentication*'
        $facts['Validity'] | Should -Be '2 years (renewal opens 6 weeks before the end)'
        $facts['Subject comes from'] | Should -BeLike 'the request*'
        $facts['Manager approval'] | Should -BeLike 'Required*'
        $facts['Signatures'] | Should -Be 'None required'
        $facts['Minimum key size'] | Should -Be '2048 bits'
        $facts['May enrol'] | Should -Be '2 other accounts or groups'
        $facts['May auto-enrol'] | Should -Not -BeNullOrEmpty
        $pub = @($p.Sections | Where-Object { $_.Title -like 'Published on*' })[0]
        @($pub.Links | ForEach-Object { $_.Name }) | Should -Be @('Sub-CA2')
        $pub.Links[0].Tag | Should -Be 'pkica:ca:example-sub-ca2'
        $pub.Links[0].Pill.Text | Should -Be 'Published'
        $risk = @($p.Sections | Where-Object { $_.Title -like 'Risk findings*' })[0]
        $risk.Findings.Count | Should -Be 1
        $rowById.ContainsKey([string]$risk.Findings[0].Id) | Should -BeTrue
        $risk.Findings[0].StatusPill.Text | Should -Be 'Warning'
        $p.CopyText | Should -BeLike '*May enrol:*'
    }

    It 'says so when a template is on no CA, and when a published name has no template object' {
        $p = Get-MspkiGuiPkiTemplatePane -Template $script:Table.ByName['SmartcardLogon'] -Columns $script:Table.Columns
        @($p.Pills | ForEach-Object { $_.Text }) | Should -Contain 'On no CA'
        (@($p.Sections | Where-Object { $_.Title -eq 'Published on (0)' })[0]).Text | Should -BeLike 'No CA publishes this template*'
        $ghost = [pscustomobject]@{ Name = 'Example-Gone'; ObjectFound = $false; DisplayName = ''; Cells = @([pscustomobject]@{ CA = 'Example-Sub-CA2'; State = 'Confirmed' }); Risks = @() }
        $g = Get-MspkiGuiPkiTemplatePane -Template $ghost -Columns $script:Table.Columns
        @($g.Pills | ForEach-Object { $_.Text }) | Should -Contain 'No object in AD'
        $g.Sections[0].Text | Should -BeLike '*no certificate template object with this name*'
    }

    It 'shows what a CA serves, each template a link, and its place in the hierarchy' {
        $row = @($script:View.Rows | Where-Object { $_.Name -eq 'Example-Sub-CA2' })[0]
        $p = Get-MspkiGuiPkiCaPane -Row $row -View $script:View -Matrix $script:Estate.Inventory.TemplateMatrix -Inventory $script:Estate.Inventory -EntityId 'ca:x'
        $p.Title | Should -Be 'Example-Sub-CA2'
        $serves = @($p.Sections | Where-Object { $_.Title -like 'What it serves*' })[0]
        $serves.Title | Should -Be 'What it serves (3 templates)'
        @($serves.Links | ForEach-Object { $_.Tag }) | Sort-Object | Should -Be @('tpl:Example-ComputerAuth', 'tpl:Example-TLSWebServer', 'tpl:Example-UserAuth')
        (@($serves.Links | Where-Object { $_.Tag -eq 'tpl:Example-UserAuth' })[0]).Pill.Text | Should -Be 'AD only'
        $place = @($p.Sections | Where-Object { $_.Title -eq 'Place in the hierarchy' })[0]
        $place.Links[0].Name | Should -Be 'Root-CA2'
        $place.Links[0].Sub | Should -Be 'Signed this CA'
        $place.Links[0].Pill.Text | Should -Be 'Expected off' -Because 'the offline root reads here as it does in the Hierarchy list, not as "Pass" (GUI-1 round 2)'
        $p.HasEntity | Should -BeTrue; $p.EntityTag | Should -Be 'ent:ca:x'
    }

    It 'explains an offline root in its pane and lists the CA it signed' {
        $row = @($script:View.Rows | Where-Object { $_.Name -eq 'Example-Root-CA2' })[0]
        $p = Get-MspkiGuiPkiCaPane -Row $row -View $script:View -Matrix $script:Estate.Inventory.TemplateMatrix -Inventory $script:Estate.Inventory
        $p.HasNote | Should -BeTrue
        $p.Note | Should -BeLike 'A standalone root is normally kept switched off*This run never contacts it*'
        @($p.Pills | ForEach-Object { $_.Text }) | Should -Contain 'Expected to be off'
        (@($p.Sections | Where-Object { $_.Title -eq 'Place in the hierarchy' })[0]).Links[0].Name | Should -Be 'Sub-CA2'
        (@($p.Sections | Where-Object { $_.Title -eq 'What it serves' })[0]).Text | Should -BeLike 'Not an Enterprise CA*'
    }

    It 'caps a very long served list and says how to see the rest' {
        $big = & $script:NewEstate (Join-Path $TestDrive 'cap') @{ ExtraTemplates = 400; ExtraCas = 2; IssuedState = 'NotRequested' }
        $v = Get-MspkiGuiPkiHierarchyView -Inventory $big.Inventory -Findings @($big.Findings) -RunInfo $big.RunInfo
        $row = @($v.Rows | Where-Object { $_.Enterprise -and $_.TemplateCount -gt 60 })[0]
        $tb = New-MspkiGuiPkiMatrixTable -Matrix $big.Inventory.TemplateMatrix -Hierarchy $v.Model
        $ci = [int](@($tb.Columns | Where-Object { $_.Name -eq $row.CAName })[0]).Index
        $p = Get-MspkiGuiPkiCaPane -Row $row -View $v -Matrix $big.Inventory.TemplateMatrix -Inventory $big.Inventory -Table $tb.Table -ColumnIndex $ci -MaxTemplates 30
        $slow = Get-MspkiGuiPkiCaPane -Row $row -View $v -Matrix $big.Inventory.TemplateMatrix -Inventory $big.Inventory -MaxTemplates 30
        $s = @($p.Sections | Where-Object { $_.Title -like 'What it serves*' })[0]
        # 30 templates and one line that opens them all in the Templates view; the table and the matrix give the same list.
        $s.Links.Count | Should -Be 31
        $s.Links[30].Tag | Should -Be ('pkiserve:' + $row.Key)
        $s2 = @($slow.Sections | Where-Object { $_.Title -like 'What it serves*' })[0]
        $s2.Title | Should -Be $s.Title
        @($s2.Links | ForEach-Object { $_.Tag } | Sort-Object) | Should -Be @($s.Links | ForEach-Object { $_.Tag } | Sort-Object)
        $s.More | Should -BeLike 'The first 30 of *, by name.'
    }
}

Describe 'Readable labels' {
    It 'names well-known purposes and leaves an unknown OID as it is' {
        Get-MspkiGuiPkiPurposeText -Purposes '1.3.6.1.4.1.311.10.3.4, 1.3.6.1.5.5.7.3.4, Client Authentication (1.3.6.1.5.5.7.3.2), 1.2.3.4.5' |
            Should -Be 'Encrypting File System (1.3.6.1.4.1.311.10.3.4), Secure Email (1.3.6.1.5.5.7.3.4), Client Authentication (1.3.6.1.5.5.7.3.2), 1.2.3.4.5'
        Get-MspkiGuiPkiPurposeText -Purposes 'any purpose (the template has no EKU)' | Should -Be 'any purpose (the template has no EKU)'
        Get-MspkiGuiPkiPurposeText -Purposes '' | Should -Be ''
        Get-MspkiGuiPkiPurposeList -Purposes 'Secure Email (1.3.6.1.5.5.7.3.4), Client Authentication (1.3.6.1.5.5.7.3.2)' | Should -Be @('Secure Email', 'Client Authentication')
    }

    It 'says who may enrol in plain words (B2-04: no "account(s) or group(s)")' {
        Get-MspkiGuiPkiRightText -Text 'Domain Computers, 3 other account(s) or group(s)' | Should -Be 'Domain Computers, 3 other accounts or groups'
        Get-MspkiGuiPkiRightText -Text '1 other account(s) or group(s)' | Should -Be '1 other account or group'
        Get-MspkiGuiPkiRightText -Text 'nobody (no Allow entry grants it)' | Should -Be 'nobody (no Allow entry grants it)'
    }

    It 'drops the word every name shares, and only then' {
        $m = Get-MspkiGuiPkiShortName -Names @('Example Root CA', 'Example Issuing CA 01', 'Example-Sub-CA2')
        $m['Example Issuing CA 01'] | Should -Be 'Issuing CA 01'; $m['Example-Sub-CA2'] | Should -Be 'Sub-CA2'
        (Get-MspkiGuiPkiShortName -Names @('Example Root CA', 'Other Issuing CA'))['Other Issuing CA'] | Should -Be 'Other Issuing CA'
        (Get-MspkiGuiPkiShortName -Names @('Example Root CA'))['Example Root CA'] | Should -Be 'Example Root CA'
        (Get-MspkiGuiPkiShortName -Names @('RootCA', 'SubCA'))['SubCA'] | Should -Be 'SubCA'
    }

    It 'shortens the CRL pill for the CRL column and keeps its icon and tone' {
        $c = Get-MspkiGuiPkiCrlCell -Pill (New-MspkiGuiPill -Text 'New CRL overdue' -Tone Warn -Code 0xE7BA)
        $c.Text | Should -Be 'Overdue'; $c.Tone | Should -Be 'Warn'; $c.Glyph | Should -Be ([string][char]0xE7BA)
        (Get-MspkiGuiPkiCrlCell -Pill (New-MspkiGuiPill -Text 'CRL healthy' -Tone Good)).Text | Should -Be 'Healthy'
        (Get-MspkiGuiPkiCrlCell -Pill (New-MspkiGuiPill -Text 'CRL not checked: none found where the CA publishes them')).Text | Should -Be 'Not checked'
        (Get-MspkiGuiPkiCrlCell -Pill (New-MspkiGuiPill -Text 'CRL could not be checked' -Tone Admin)).Text | Should -Be 'Could not check'
    }
}

Describe 'Issued certificates: the details pane' {
    It 'sums the run up: each CA, the templates and the requesters, every line a filter' {
        $v = Get-MspkiGuiIssuedView -Inventory $script:Estate.Inventory -OutputFolder $script:Estate.OutputFolder
        $p = Get-MspkiGuiIssuedSummaryPane -View $v -Labels $script:View.Labels
        $p.Kind | Should -Be 'Pki'; $p.Sub | Should -Be 'IssuedSummary'
        $p.Title | Should -Match '^[\d,]+ certificates from \d CAs$'
        $byCa = $p.Sections[0]
        $byCa.Title | Should -BeLike 'By CA (*'
        (@($byCa.Links | Where-Object { $_.Name -eq 'Sub-CA2' })[0]).Tag | Should -Be 'qc:Example-Sub-CA2'
        # A CA that was not read has no rows to show: its line says why and filters nothing.
        (@($byCa.Links | Where-Object { $_.Name -eq 'Issuing CA 02' })[0]).Tag | Should -Be ''
        @($p.Pills | ForEach-Object { $_.Text }) | Should -Contain 'Some CAs were not read'
        $req = @($p.Sections | Where-Object { $_.Title -eq 'Top requesters' })[0]
        $req.Links[0].Tag | Should -BeLike 'qr:CORP\*'
        $req.Links[0].Name | Should -Not -BeLike 'CORP\*'
        $req.Links[0].Sub | Should -Be 'Requester in CORP'
    }

    It 'shows one certificate with the time it has left as of the run and links to its template and CA' {
        $asOf = [DateTime]::new(2026, 11, 20, 0, 0, 0, [DateTimeKind]::Utc)
        $row = @{ CA = 'Example-Sub-CA2'; RequestText = '7'; Template = 'Example-TLSWebServer'; Requester = 'CORP\std-user'; CommonName = 'web01.corp.example.test'
            ValidFrom = $asOf.AddDays(-300); ValidTo = $asOf.AddDays(12); Serial = '61000007'; Status = 'Issued'; Unpublished = $false }
        $p = Get-MspkiGuiIssuedRowPane -Row $row -AsOf $asOf -TemplateNames @{ 'example-tlswebserver' = 'Example-TLSWebServer' } -CaKeys @{ 'Example-Sub-CA2' = 'ca:example-sub-ca2' }
        $p.Title | Should -Be 'web01.corp.example.test'
        @($p.Pills | ForEach-Object { $_.Text }) | Should -Contain 'Expires in 12 days'
        $facts = @{}; foreach ($f in $p.Sections[0].Facts) { $facts[$f.Name] = $f.Value }
        $facts['Valid to'] | Should -BeLike '2 Dec 2026, 00:00 UTC (12 days left, as of the run)'
        $facts['Serial number'] | Should -Be '61000007'
        @($p.Sections[1].Links | ForEach-Object { $_.Tag }) | Should -Be @('tpl:Example-TLSWebServer', 'pkica:ca:example-sub-ca2')
        $p.CanGoBack | Should -BeTrue; $p.BackText | Should -Be 'Back to the summary'
        # A revoked certificate from a template that no longer exists says both.
        $row.Status = 'Revoked'; $row.Template = 'Example-Old'; $row.Unpublished = $true
        $q = Get-MspkiGuiIssuedRowPane -Row $row -AsOf $asOf
        @($q.Pills | ForEach-Object { $_.Text }) | Should -Contain 'Revoked'
        @($q.Pills | ForEach-Object { $_.Text }) | Should -Contain 'Template not published'
        $q.Sections[1].More | Should -BeLike 'Template "Example-Old" is not among the templates this run read*'
    }
}

Describe 'Issued certificates (B3)' {
    It 'summarises a run that read them: tiles that filter, top templates and requesters, the rows file' {
        $v = Get-MspkiGuiIssuedView -Inventory $script:Estate.Inventory -OutputFolder $script:Estate.OutputFolder
        $v.State | Should -Be 'Read'; $v.HasRows | Should -BeTrue
        $v.RowsFileFound | Should -BeTrue
        @($v.Tiles | ForEach-Object { $_.Tag }) | Should -Be @('q:all', 'q:exp30', 'q:exp60', 'q:exp90', 'q:unpub', 'q:revoked', 'q:expired')
        # GUI-2 (REVIEW-GUI-1 D19): one label at every width, short enough for the minimum size (about 80 px a tile; the window test
        # checks that none is cut); the tooltip and the accessible name say it in full.
        (@($v.Tiles | ForEach-Object { $_.Short }) -join ',') | Should -Be 'All,Next 30 days,Next 60 days,Next 90 days,On no CA,Revoked,Expired'
        @($v.Tiles | Where-Object { ([string]$_.Short).Length -gt 12 }).Count | Should -Be 0
        $t = @{}; foreach ($x in $v.Tiles) { $t[$x.Tag] = $x.Count }
        $t['q:all'] | Should -Be $v.Total
        $t['q:exp30'] | Should -BeLessOrEqual $t['q:exp60']
        $t['q:exp60'] | Should -BeLessOrEqual $t['q:exp90']
        $t['q:unpub'] | Should -BeGreaterThan 0
        $v.ByTemplate.Count | Should -BeGreaterThan 0; $v.ByTemplate.Count | Should -BeLessOrEqual 10
        $v.ByTemplate[0].Tag | Should -BeLike 'qt:*'; $v.ByTemplate[0].Share | Should -Be 100
        $v.TopRequesters[0].Tag | Should -BeLike 'qr:CORP\*'
        # One CA of the fixture was not read by the run: the view is partial and says which.
        $v.Partial | Should -BeTrue
        (@($v.CaRows | Where-Object { $_.Name -eq 'Example Issuing CA 02' })[0]).Text | Should -BeLike '*refused this account*'
    }

    It 'has one honest state for each reason the rows are not there' {
        $state = { param([string]$s) $d = & $script:NewEstate (Join-Path $TestDrive ('st-' + $s)) @{ IssuedState = $s; IssuedRows = 30 }; Get-MspkiGuiIssuedView -Inventory $d.Inventory -OutputFolder $d.OutputFolder }
        $nr = & $state 'NotRequested'
        $nr.State | Should -Be 'NotRequested'
        $nr.Text | Should -BeLike '*off by default*never reads a certificate, a request or a key*'
        $nr.Why | Should -BeLike 'Why it is off by default:*'
        $nr.ActionTag | Should -Be 'options'
        $cm = & $state 'ComponentMissing'
        $cm.State | Should -Be 'ComponentMissing'
        $cm.Text | Should -BeLike '*does not have the CA administration component*'
        $cm.Why | Should -BeLike '*This tool installs nothing.'
        $cm.HasRows | Should -BeFalse
        $dn = & $state 'Denied'
        $dn.State | Should -Be 'NeedsRights'
        $dn.Why | Should -BeLike '*Read permission on the CA*'
        $nr.Title | Should -Not -Be $cm.Title; $cm.Title | Should -Not -Be $dn.Title
    }

    It 'says clearly when a list was capped' {
        $d = & $script:NewEstate (Join-Path $TestDrive 'capped') @{ IssuedState = 'Capped'; IssuedRows = 120 }
        $v = Get-MspkiGuiIssuedView -Inventory $d.Inventory -OutputFolder $d.OutputFolder
        $v.Notices.Count | Should -Be 1
        $v.Notices[0] | Should -BeLike 'Capped: the first 120 rows of Example-Sub-CA2 (lowest request ids). The CA holds more*'
        (@($v.CaRows | Where-Object { $_.Name -eq 'Example-Sub-CA2' })[0]).StatusPill.Text | Should -Be 'Capped'
    }

    It 'reads issued-certificates.csv into a table with real dates, and un-escapes what the CSV writer escaped' {
        $p = Join-Path $TestDrive 'issued-certificates.csv'
        $lines = @(
            '"CA","Request id","Template","Requester","Common name","Valid from","Valid to","Serial number","Status"',
            '"Example-Sub-CA","7","Example-WebServer","CORP\std-user","web01.corp.example.test","2026-01-01T10:00:00Z","2027-01-01T10:00:00Z","61000000070A","Issued"',
            '"Example-Sub-CA","8","Old ""quoted"", template","CORP\svc-app","''=cmd","2026-02-01T10:00:00Z","2026-12-15T10:00:00Z","61000000080B","Revoked"')
        [System.IO.File]::WriteAllLines($p, $lines, (New-Object System.Text.UTF8Encoding($true)))
        $r = ConvertFrom-MspkiGuiIssuedCsv -Path $p -Unpublished @{ 'old "quoted", template' = $true }
        $r.Error | Should -Be ''; $r.Rows | Should -Be 2
        $a = $r.Table.Rows[0]; $b = $r.Table.Rows[1]
        $a['RequestId'] | Should -Be 7
        $a['ValidTo'] | Should -Be ([DateTime]::new(2027, 1, 1, 10, 0, 0, [DateTimeKind]::Utc))
        $a['Unpublished'] | Should -BeFalse
        $b['Template'] | Should -Be 'Old "quoted", template'
        $b['CommonName'] | Should -Be '=cmd'
        $b['Unpublished'] | Should -BeTrue
        (ConvertFrom-MspkiGuiIssuedCsv -Path (Join-Path $TestDrive 'missing.csv')).Error | Should -BeLike '*not beside this results file*'
    }

    It 'filters the table by search words, CA and the quick filters, counted from the time of the run' {
        $csv = Join-Path $script:Estate.OutputFolder 'issued-certificates.csv'
        $tb = (ConvertFrom-MspkiGuiIssuedCsv -Path $csv -Unpublished @{ 'exampleapp999' = $true }).Table
        $asOf = [DateTime]::Parse([string]$script:Estate.RunInfo.StartedUtc, [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]'AdjustToUniversal, AssumeUniversal')
        $count = { param([string]$f) (New-Object System.Data.DataView($tb, $f, '', 'CurrentRows')).Count }
        $v = Get-MspkiGuiIssuedView -Inventory $script:Estate.Inventory -OutputFolder $script:Estate.OutputFolder
        $t = @{}; foreach ($x in $v.Tiles) { $t[$x.Tag] = $x.Count }
        (& $count '') | Should -Be $t['q:all']
        foreach ($q in 'q:exp30', 'q:exp60', 'q:exp90', 'q:unpub', 'q:revoked', 'q:expired') { (& $count (Get-MspkiGuiIssuedFilter -Quick $q -AsOf $asOf)) | Should -Be $t[$q] -Because $q }
        (& $count (Get-MspkiGuiIssuedFilter -Ca 'Example-Sub-CA2')) | Should -Be (@($v.CaRows | Where-Object { $_.Name -eq 'Example-Sub-CA2' })[0]).Rows
        (& $count (Get-MspkiGuiIssuedFilter -Quick $v.ByTemplate[0].Tag)) | Should -Be $v.ByTemplate[0].Count
        (& $count (Get-MspkiGuiIssuedFilter -Text "std-user o'x")) | Should -Be 0
        (& $count (Get-MspkiGuiIssuedFilter -Text 'CORP\std-user')) | Should -BeGreaterThan 0
        Get-MspkiGuiIssuedQuickLabel -Quick 'q:exp30' | Should -Be 'Expire within 30 days of the run'
        Get-MspkiGuiIssuedQuickLabel -Quick 'qr:CORP\std-user' | Should -Be 'Requester: CORP\std-user'
    }

    It 'the worker job caches the table and returns a filtered, sorted view' {
        $cache = @{}
        $csv = Join-Path $script:Estate.OutputFolder 'issued-certificates.csv'
        $r = Invoke-MspkiGuiPkiJob -Request @{ Kind = 'Issued'; Gen = 3; Options = @{ Path = $csv; Unpublished = @('ExampleApp999'); Seq = 1 } } -Cache $cache
        $r.Error | Should -Be ''; $r.Shown | Should -Be $r.Rows; $r.Gen | Should -Be 3
        $r2 = Invoke-MspkiGuiPkiJob -Request @{ Kind = 'IssuedView'; Gen = 3; Options = @{ Path = $csv; Filter = (Get-MspkiGuiIssuedFilter -Quick 'q:revoked'); Sort = 'ValidTo DESC'; Seq = 2 } } -Cache $cache
        $r2.Shown | Should -BeLessThan $r.Rows; $r2.Seq | Should -Be 2
        [object]::ReferenceEquals($r2.View.Table, $r.View.Table) | Should -BeTrue
        $r2.View[0]['ValidTo'] | Should -BeGreaterOrEqual $r2.View[$r2.View.Count - 1]['ValidTo']
        (Invoke-MspkiGuiPkiJob -Request @{ Kind = 'Issued'; Gen = 3; Options = @{ Path = (Join-Path $TestDrive 'none.csv') } } -Cache @{}).Error | Should -BeLike '*not beside*'
    }

    It 'the page job returns the hierarchy, the matrix and the issued state in one go' {
        $r = Invoke-MspkiGuiPkiJob -Request @{ Kind = 'Pki'; Gen = 1; Options = @{ Inventory = $script:Estate.Inventory; Findings = @($script:Estate.Findings); RunInfo = $script:Estate.RunInfo; OutputFolder = $script:Estate.OutputFolder } } -Cache @{}
        $r.View.Hierarchies | Should -Be 3
        $r.HasMatrix | Should -BeTrue
        $r.Matrix.Table.Rows.Count | Should -BeGreaterThan 0
        $r.Issued.State | Should -Be 'Read'
    }
}
