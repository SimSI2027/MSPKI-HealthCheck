# GUI-2 Part C (the weak categories of REVIEW-GUI-1): the pure side. One type ramp; the palette ranks the entries of the page it was
# opened on first; a CA of the hierarchy opens on the map; the hierarchy says more when it has room; PKI services use two columns when
# they have room; the issued tiles keep one label at every width and one is marked as chosen; "years left" reads the same on the Overview
# and in the hierarchy; a template fact that the run does not hold says so. Example names only; the window side is in
# tests\Gui2.PolishWindow.Tests.ps1.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    foreach ($f in 'GuiModel.ps1', 'GuiView.ps1', 'GuiEntity.ps1', 'GuiMission.ps1', 'GuiLifecycle.ps1', 'GuiPki.ps1', 'GuiMap.ps1', 'GuiPalette.ps1') { . (Join-Path $script:RepoRoot ('src\Gui\' + $f)) }
    . (Join-Path $script:RepoRoot 'tools\dev\demo-site\EstateSample.ps1')
    $doc = ConvertFrom-MspkiJson -Text ([System.IO.File]::ReadAllText((Join-Path $script:FixturePath 'demo-results-v2.json'), [System.Text.Encoding]::UTF8))
    $folder = Join-Path $TestDrive 'estate'
    [void][System.IO.Directory]::CreateDirectory($folder)
    $doc = Add-MspkiEstateSample -Document $doc -World Example -Folder $folder -IssuedRows 400
    $p = Join-Path $folder 'results.json'
    [System.IO.File]::WriteAllText($p, ($doc | ConvertTo-Json -Depth 40 -Compress), (New-Object System.Text.UTF8Encoding($false)))
    $script:Estate = Read-MspkiGuiResults -Path $p
    $script:View = Get-MspkiGuiPkiHierarchyView -Inventory $script:Estate.Inventory -Findings @($script:Estate.Findings) -RunInfo $script:Estate.RunInfo
    $script:Table = New-MspkiGuiPkiMatrixTable -Matrix $script:Estate.Inventory.TemplateMatrix -Hierarchy $script:View.Model
}

Describe 'C1: one type ramp' {
    It 'uses only the sizes of the ramp for text (11, 12, 13, 14, 16, 18, 20, 24, 28 and the one display size 40)' {
        # docs/GUI-DESIGN.md section 3. Icons (the Glyph styles) are sized to the text beside them and are not text.
        $ramp = @(11, 12, 13, 14, 16, 18, 20, 24, 28, 40)
        $bad = New-Object System.Collections.ArrayList
        foreach ($file in 'MainWindow.xaml', 'Theme.xaml') {
            $n = 0
            foreach ($line in [System.IO.File]::ReadAllLines((Join-Path $script:RepoRoot ('src\Gui\' + $file)))) {
                $n++
                foreach ($m in [regex]::Matches($line, '<(TextBlock|TextBox|Run|Button|CheckBox|RadioButton|Label|ComboBox)\b[^>]*?\bFontSize="([0-9.]+)"[^>]*>')) {
                    if ($m.Value -match 'Style="\{StaticResource (Tone)?Glyph\}"|FontFamily="(Segoe (MDL2|Fluent)|\{StaticResource F\.Icons\})') { continue }
                    if ($ramp -notcontains [double]$m.Groups[2].Value) { [void]$bad.Add(('{0}:{1} FontSize {2}' -f $file, $n, $m.Groups[2].Value)) }
                }
                foreach ($m in [regex]::Matches($line, 'Property="FontSize" Value="([0-9.]+)"')) { if ($ramp -notcontains [double]$m.Groups[1].Value -and $line -notmatch 'Glyph') { [void]$bad.Add(('{0}:{1} FontSize {2} (setter)' -f $file, $n, $m.Groups[1].Value)) } }
            }
        }
        ($bad -join "`n") | Should -BeNullOrEmpty
    }
    It 'uses one weight for emphasis (SemiBold): no bold text' {
        foreach ($file in 'MainWindow.xaml', 'Theme.xaml') {
            $t = [System.IO.File]::ReadAllText((Join-Path $script:RepoRoot ('src\Gui\' + $file)))
            @([regex]::Matches($t, '<TextBlock\b[^>]*FontWeight="Bold"[^>]*>') | Where-Object { $_.Value -notmatch 'Glyph' }).Count | Should -Be 0 -Because $file
        }
    }
}

Describe 'C4: the palette ranks the entries of the page it was opened on first' {
    BeforeAll {
        $script:Items = @(
            (New-MspkiGuiPaletteEntry -Kind Object -Title 'Example Issuing CA 01' -Action 'ent:ca:1' -Seq 5),
            (New-MspkiGuiPaletteEntry -Kind Object -Title 'Example Issuing CA 01: what it serves' -MatchTitle 'Example Issuing CA 01' -Action 'pki:ca:k1' -Seq 6 -Boost 0),
            (New-MspkiGuiPaletteEntry -Kind Finding -Title 'Example Issuing CA 01 could not be read' -Action 'finding:F0007' -Seq 7),
            (New-MspkiGuiPaletteEntry -Kind Finding -Title 'Fix script: Example Issuing CA 01 could not be read' -MatchTitle 'Example Issuing CA 01 could not be read' -Action 'fix:F0007' -Seq 8)
        )
        $script:Fixed = @(Get-MspkiGuiPaletteCommand) + @(Get-MspkiGuiPalettePage)
        $script:First = { param([string]$q, [string]$page) [string]@(Find-MspkiGuiPaletteItem -Query $q -Fixed $script:Fixed -Items $script:Items -Page $page)[0].Action }
    }
    It 'knows the page an entry belongs to' {
        (Get-MspkiGuiPaletteHome -Action 'finding:F0001') | Should -Be 'TabFindings'
        (Get-MspkiGuiPaletteHome -Action 'fix:F0001') | Should -Be 'TabFindings'
        (Get-MspkiGuiPaletteHome -Action 'pki:tpl:WebServer') | Should -Be 'TabPki'
        (Get-MspkiGuiPaletteHome -Action 'cmd:pkiexport') | Should -Be 'TabPki'
        (Get-MspkiGuiPaletteHome -Action 'cmd:mapfit') | Should -Be 'TabMap'
        (Get-MspkiGuiPaletteHome -Action 'cmd:tlcrls') | Should -Be 'TabTimeline'
        (Get-MspkiGuiPaletteHome -Action 'cmd:histprev') | Should -Be 'TabHistory'
        (Get-MspkiGuiPaletteHome -Action 'cmd:copylog') | Should -Be 'TabLog'
        (Get-MspkiGuiPaletteHome -Action 'cmd:export') | Should -Be 'TabFindings'
        @(Get-MspkiGuiPaletteHome -Action 'ent:ca:1') | Should -Contain 'TabObjects'
        @(Get-MspkiGuiPaletteHome -Action 'ent:ca:1') | Should -Contain 'TabMap'
        # A command of the whole window belongs to no page.
        @(Get-MspkiGuiPaletteHome -Action 'cmd:run').Count | Should -Be 0
        @(Get-MspkiGuiPaletteHome -Action 'page:3').Count | Should -Be 0
    }
    It 'puts the object first on Objects and on the map, the CA''s own entry first on CAs and templates, and the finding first on Findings' {
        & $script:First 'example issuing ca 01' 'TabObjects' | Should -Be 'ent:ca:1'
        & $script:First 'example issuing ca 01' 'TabMap' | Should -Be 'ent:ca:1'
        & $script:First 'example issuing ca 01' 'TabPki' | Should -Be 'pki:ca:k1'
        & $script:First 'example issuing ca 01' 'TabFindings' | Should -Be 'finding:F0007'
    }
    It 'keeps the order it had on a page with no entries of its own, and without a page' {
        # (Objects come before findings, and the CA's own entry before the generic object: FIX-3 B4.)
        & $script:First 'example issuing ca 01' 'TabSummary' | Should -Be 'pki:ca:k1'
        [string]@(Find-MspkiGuiPaletteItem -Query 'example issuing ca 01' -Fixed $script:Fixed -Items $script:Items)[0].Action | Should -Be 'pki:ca:k1'
    }
    It 'never ranks a command of the window behind an entry of the page ("run" is the run, also on a page with a finding that starts with "run")' {
        $items = @($script:Items) + @((New-MspkiGuiPaletteEntry -Kind Finding -Title 'Run as account could not be read' -Action 'finding:F0099' -Seq 1))
        [string]@(Find-MspkiGuiPaletteItem -Query 'run' -Fixed $script:Fixed -Items $items -Page 'TabFindings')[0].Action | Should -Be 'cmd:run'
    }
    It 'never lets the page beat a better match: a title that starts with the words still comes first' {
        & $script:First 'run' 'TabPki' | Should -Be 'cmd:run'
        & $script:First 'findings' 'TabPki' | Should -BeLike 'page:*'
    }
    It 'shows the page''s own commands first before anything is typed, and Run first on the Overview' {
        $pki = @(Find-MspkiGuiPaletteItem -Query '' -Fixed $script:Fixed -Page 'TabPki')
        (@($pki | Select-Object -First 5 | ForEach-Object { [string]$_.Action }) -join ',') | Should -Be 'cmd:pkihier,cmd:pkitpl,cmd:pkiissued,cmd:pkiexport,cmd:pkiissuedexport'
        $pki.Count | Should -Be $script:Fixed.Count
        @($pki | ForEach-Object { [string]$_.Action } | Select-Object -Unique).Count | Should -Be $script:Fixed.Count
        [string]@(Find-MspkiGuiPaletteItem -Query '' -Fixed $script:Fixed -Page 'TabSummary')[0].Action | Should -Be 'cmd:run'
        [string]@(Find-MspkiGuiPaletteItem -Query '' -Fixed $script:Fixed)[0].Action | Should -Be 'cmd:run'
    }
}

Describe 'C4: a CA of the hierarchy opens on the map' {
    It 'finds the map object of a CA by the id of its object, and nothing for an id the map does not hold' {
        $nodes = @([pscustomobject]@{ Id = 'n1'; EntityId = 'ca:a'; Kind = 'CA' }, [pscustomobject]@{ Id = 'n2'; EntityId = 'host:b'; Kind = 'Host' }, [pscustomobject]@{ Id = 'g1'; EntityId = ''; Kind = 'Cluster' })
        Get-MspkiGuiMapNodeOfEntity -Nodes $nodes -EntityId 'ca:a' | Should -Be 'n1'
        Get-MspkiGuiMapNodeOfEntity -Nodes $nodes -EntityId 'ca:zz' | Should -BeNullOrEmpty
        Get-MspkiGuiMapNodeOfEntity -Nodes $nodes -EntityId '' | Should -BeNullOrEmpty
        Get-MspkiGuiMapNodeOfEntity -Nodes @() -EntityId 'ca:a' | Should -BeNullOrEmpty
    }
    It 'gives the pane of a CA a "Show on the map" link when the CA has an object, and none without' {
        $row = @($script:View.Rows | Where-Object { $_.Enterprise })[0]
        $p = Get-MspkiGuiPkiCaPane -Row $row -View $script:View -Matrix $script:Estate.Inventory.TemplateMatrix -Inventory $script:Estate.Inventory -EntityId 'ca:x'
        $p.HasMap | Should -BeTrue
        $p.MapTag | Should -Be 'pkimap:ca:x'
        $q = Get-MspkiGuiPkiCaPane -Row $row -View $script:View -Matrix $script:Estate.Inventory.TemplateMatrix -Inventory $script:Estate.Inventory
        $q.HasMap | Should -BeFalse
    }
}

Describe 'C2: the hierarchy says more when it has room' {
    BeforeAll { $script:Glance = @(Get-MspkiGuiPkiGlance -View $script:View -TemplateCount $script:Table.Table.Rows.Count) }
    It 'gives four cards: the CA certificate that runs out first, the CAs that need attention, the CRLs, the templates' {
        (@($script:Glance | ForEach-Object { $_.Title }) -join '|') | Should -Be 'Runs out first|Need attention|CRLs|Templates'
        foreach ($c in $script:Glance) { $c.Value | Should -Not -BeNullOrEmpty; $c.Say | Should -BeLike ($c.Title + ': *'); $c.Tag | Should -Match '^(pkica:|pkiview:)'; $c.Tone | Should -BeIn 'Good', 'Warn', 'Bad', 'Info', 'Neutral' }
    }
    It 'names the CA whose certificate ends first, with the date and the time left, and selects that CA' {
        $known = @($script:View.Rows | Where-Object { $_.Kind -ne 'UnknownIssuer' -and $null -ne $_.Node.DaysLeft -and '' -ne [string]$_.Node.DaysLeft })
        $first = @($known | Sort-Object { [double]$_.Node.DaysLeft })[0]
        $c = $script:Glance[0]
        $c.Value | Should -Be $first.Label
        $c.Line | Should -Be ('{0} {1} {2}' -f $first.ValidDate, [char]0x00B7, $first.ValidLeft)
        $c.Tag | Should -Be $first.Tag
        $c.Tone | Should -Be $(if ([string]$first.ValidTone -eq 'Neutral') { 'Good' } else { [string]$first.ValidTone })
    }
    It 'counts the CAs that need attention from the rows themselves (an offline root that is fine is not one of them)' {
        $need = @($script:View.Rows | Where-Object { $_.Kind -ne 'UnknownIssuer' -and $_.Status -in @('Warning', 'Fail', 'Critical', 'Error') })
        $all = @($script:View.Rows | Where-Object { $_.Kind -ne 'UnknownIssuer' })
        $script:Glance[1].Value | Should -Be ('{0} of {1} CAs' -f $need.Count, $all.Count)
        if ($need.Count -gt 0) { $script:Glance[1].Tag | Should -BeIn @($need | ForEach-Object { $_.Tag }) }
    }
    It 'says "None" in green when no CA needs attention, and never counts a CRL that was not checked as healthy' {
        $rows = @($script:View.Rows | Where-Object { $_.Kind -ne 'UnknownIssuer' } | ForEach-Object { $r = $_.PSObject.Copy(); $r.Status = 'Pass'; $r.CrlCell = [pscustomobject]@{ Text = 'Not checked'; Tone = 'Neutral'; Glyph = '' }; $r })
        $v = [pscustomobject]@{ Rows = $rows }
        $g = @(Get-MspkiGuiPkiGlance -View $v -TemplateCount 0)
        $g[1].Value | Should -Be 'None'; $g[1].Tone | Should -Be 'Good'
        $g[2].Value | Should -Be ('0 of {0} healthy' -f $rows.Count); $g[2].Tone | Should -Be 'Neutral'
        $g[2].Line | Should -BeLike ('{0} not checked*' -f $rows.Count)
    }
    It 'gives nothing for an empty hierarchy' {
        @(Get-MspkiGuiPkiGlance -View ([pscustomobject]@{ Rows = @() })).Count | Should -Be 0
    }
    It 'says whether the cards fit: only when the rows leave room for them' {
        Test-MspkiGuiPkiGlanceFit -PanelHeight 770 -Rows 5 -Groups 2 | Should -BeTrue
        Test-MspkiGuiPkiGlanceFit -PanelHeight 420 -Rows 5 -Groups 2 | Should -BeFalse
        Test-MspkiGuiPkiGlanceFit -PanelHeight 770 -Rows 11 -Groups 3 | Should -BeFalse
        Test-MspkiGuiPkiGlanceFit -PanelHeight 0 -Rows 0 -Groups 0 | Should -BeFalse
    }
}

Describe 'C2: PKI services use two columns when they have room' {
    BeforeAll {
        $script:Cards = @(foreach ($w in @(@('A', 1, 1), @('B', 4, 6), @('C', 0, 1), @('D', 2, 2), @('E', 0, 1), @('F', 1, 3))) { [pscustomobject]@{ Title = $w[0]; Instances = @(1..9 | Select-Object -First $w[1]); Findings = @(1..9 | Select-Object -First $w[2]) } })
    }
    It 'keeps one column below 900 pixels, and for one card' {
        $s = Split-MspkiGuiServiceColumn -Cards $script:Cards -Width 700
        $s.Columns | Should -Be 1; @($s.Left).Count | Should -Be 6; @($s.Right).Count | Should -Be 0
        (Split-MspkiGuiServiceColumn -Cards @($script:Cards[0]) -Width 1400).Columns | Should -Be 1
    }
    It 'fills two columns in reading order, the left one first, and balances them by what each card holds' {
        $s = Split-MspkiGuiServiceColumn -Cards $script:Cards -Width 1000
        $s.Columns | Should -Be 2
        (@($s.Left | ForEach-Object { $_.Title }) + @($s.Right | ForEach-Object { $_.Title })) -join '' | Should -Be 'ABCDEF'
        @($s.Left).Count | Should -BeGreaterThan 0; @($s.Right).Count | Should -BeGreaterThan 0
        # The first card always opens the left column, and the columns differ by less than the heaviest card.
        $s.Left[0].Title | Should -Be 'A'
        $weight = { param($c) 4 + 2 * @($c.Instances).Count + 2 * @($c.Findings).Count }
        $l = 0; foreach ($c in @($s.Left)) { $l += (& $weight $c) }; $r = 0; foreach ($c in @($s.Right)) { $r += (& $weight $c) }
        [math]::Abs($l - $r) | Should -BeLessOrEqual (& $weight $script:Cards[1])
    }
}

Describe 'C3 (D19): the issued tiles' {
    BeforeAll { $script:Issued = Get-MspkiGuiIssuedView -Inventory $script:Estate.Inventory -OutputFolder $script:Estate.OutputFolder }
    It 'carry one label at every width, and the expiry tiles say that each one includes the one before' {
        (@($script:Issued.Tiles | ForEach-Object { $_.Label }) -join ',') | Should -Be 'All,Next 30 days,Next 60 days,Next 90 days,On no CA,Revoked,Expired'
        foreach ($t in @($script:Issued.Tiles)) { $t.Short | Should -Be $t.Label }
        (@($script:Issued.Tiles | ForEach-Object { $_.Say }) -join '|') | Should -BeLike 'All certificates: *|Expire within 30 days of the run: *|Expire within 60 days of the run: *|Expire within 90 days of the run: *|From a template that is on no CA now: *|Revoked: *|Expired before the run: *'
        @($script:Issued.Tiles)[2].Tip | Should -BeLike '*includes the 30-day ones*'
    }
    It 'say which tile is the one chosen: "All" without a filter, none for a template or requester filter' {
        Get-MspkiGuiIssuedTileMark -Quick '' | Should -Be 'q:all'
        Get-MspkiGuiIssuedTileMark -Quick 'q:exp60' | Should -Be 'q:exp60'
        Get-MspkiGuiIssuedTileMark -Quick 'q:unpub' | Should -Be 'q:unpub'
        Get-MspkiGuiIssuedTileMark -Quick 'qt:WebServer' | Should -BeNullOrEmpty
        Get-MspkiGuiIssuedTileMark -Quick 'qr:CORP\svc' | Should -BeNullOrEmpty
    }
}

Describe 'C3 (D22, D26): the same words for the same thing' {
    It 'says the time a CA certificate has left on the Overview card as the hierarchy does ("2 years left", not "912 days left")' {
        $ca = @($script:Estate.Inventory.EnterpriseCAs | Where-Object { $_ })[0]
        $card = Get-MspkiGuiCaCard -CA $ca -Findings @($script:Estate.Findings) -Inventory $script:Estate.Inventory -RunInfo $script:Estate.RunInfo
        $row = @($script:View.Rows | Where-Object { $_.CAName -eq [string]$ca.Name })[0]
        if ($row.ValidLeft) { $card.ExpiryPill.Text | Should -Be $row.ValidLeft }
        $card.ExpiryPill.Text | Should -Not -Match '^\d{3,} days'
    }
    It 'says "Not in this run''s data" for a template fact the results do not hold, never a bare dash' {
        $t = $script:Table.ByName[@($script:Table.ByName.Keys | Sort-Object)[0]]
        $copy = $t.PSObject.Copy(); $copy.Validity = ''; $copy.MinimalKeySize = $null
        $p = Get-MspkiGuiPkiTemplatePane -Template $copy -Columns $script:Table.Columns
        $facts = @{}; foreach ($s in @($p.Sections)) { foreach ($f in @($s.Facts)) { if ($null -ne $f) { $facts[[string]$f.Name] = [string]$f.Value } } }
        $facts['Validity'] | Should -Be 'Not in this run''s data'
        $facts['Minimum key size'] | Should -Be 'Not in this run''s data'
    }
}

Describe 'Round 1 of the quality loop: what the frames showed' {
    It 'keeps an abbreviation as it is written when a sentence goes on with it ("Also not checked: CA-side settings", never "cA-side")' {
        $cov = [pscustomobject]@{ State = 'Partial'; Reasons = @('CA-side settings not read for Example-Sub-CA2: needs rights on the CA host.'); Cas = @() }
        Get-MspkiGuiCoverageGapPart -Coverage $cov | Should -MatchExactly '^ Also not checked: CA-side settings not read for Example-Sub-CA2: needs rights on the CA host\.$'
        $cov2 = [pscustomobject]@{ State = 'Partial'; Reasons = @('No CRL was checked for Example-Sub-CA2.'); Cas = @() }
        Get-MspkiGuiCoverageGapPart -Coverage $cov2 | Should -MatchExactly '^ Also not checked: no CRL was checked for Example-Sub-CA2\.$'
    }
    It 'says under the score only that it is partial and how much was checked: the reason is in the headline beside it and in the tooltip' {
        $s = [pscustomobject]@{ HasScore = $true; Reason = ''; BandReason = 'Partial: not enough was checked to call it healthy. CA-side settings not read for Example-Sub-CA2: needs rights on the CA host.'; HeldText = ''; CoverageState = 'Partial'; CoverageText = '18 of 20 checks ran.' }
        Get-MspkiGuiScoreReasonLine -Score $s -Short | Should -Be 'Partial: not enough was checked to call it healthy. 18 of 20 checks ran.'
        Get-MspkiGuiScoreReasonLine -Score $s | Should -Be 'Partial: not enough was checked to call it healthy. CA-side settings not read for Example-Sub-CA2: needs rights on the CA host. 18 of 20 checks ran.'
        # Any other reason stays whole (it is one short sentence).
        $t = [pscustomobject]@{ HasScore = $true; Reason = ''; BandReason = 'Needs attention: 1 check fails, so it cannot be called healthy.'; HeldText = ''; CoverageState = 'Full'; CoverageText = '' }
        Get-MspkiGuiScoreReasonLine -Score $t -Short | Should -Be 'Needs attention: 1 check fails, so it cannot be called healthy.'
    }
    It 'never makes the template name column wider than the room three CA columns leave (no sideways scroll bar on a wide window)' {
        Get-MspkiGuiPkiNameWidth -Need 520 -Room 474 | Should -Be 474
        Get-MspkiGuiPkiNameWidth -Need 300 -Room 600 | Should -Be 320
        Get-MspkiGuiPkiNameWidth -Need 700 -Room 900 | Should -Be 560
        # With many CAs the columns scroll sideways anyway: the name keeps what it needs.
        Get-MspkiGuiPkiNameWidth -Need 520 -Room 100 | Should -Be 520
        Get-MspkiGuiPkiNameWidth -Need 200 -Room 100 | Should -Be 320
    }
    It 'calls the fact "Signatures" in the template pane, so the label stays on one line' {
        $t = $script:Table.ByName[@($script:Table.ByName.Keys | Sort-Object)[0]]
        $p = Get-MspkiGuiPkiTemplatePane -Template $t -Columns $script:Table.Columns
        $names = @(foreach ($s in @($p.Sections)) { foreach ($f in @($s.Facts)) { if ($null -ne $f) { [string]$f.Name } } })
        $names | Should -Contain 'Signatures'
        $names | Should -Not -Contain 'Authorised signatures'
        @($names | Where-Object { $_.Length -gt 18 }).Count | Should -Be 0
    }
}

Describe 'C3 (D25): the hierarchy says when issued certificates were asked for and not read' {
    BeforeAll {
        $script:ViewOf = {
            param([string]$State)
            $doc = ConvertFrom-MspkiJson -Text ([System.IO.File]::ReadAllText((Join-Path $script:FixturePath 'demo-results-v2.json'), [System.Text.Encoding]::UTF8))
            $folder = Join-Path $TestDrive ('d25-' + $State)
            [void][System.IO.Directory]::CreateDirectory($folder)
            $doc = Add-MspkiEstateSample -Document $doc -World Example -Folder $folder -IssuedRows 30 -IssuedState $State
            $p = Join-Path $folder 'results.json'
            [System.IO.File]::WriteAllText($p, ($doc | ConvertTo-Json -Depth 40 -Compress), (New-Object System.Text.UTF8Encoding($false)))
            $d = Read-MspkiGuiResults -Path $p
            Get-MspkiGuiPkiHierarchyView -Inventory $d.Inventory -Findings @($d.Findings) -RunInfo $d.RunInfo
        }
    }
    It 'asks for the Issued column when the option was on and every CA refused: each Enterprise CA then reads "Not read", with the reason' {
        $v = & $script:ViewOf 'Denied'
        $v.AnyIssued | Should -BeFalse
        $v.IssuedAsked | Should -BeTrue
        $ent = @($v.Rows | Where-Object { $_.Enterprise })
        $ent.Count | Should -BeGreaterThan 0
        foreach ($r in $ent) { $r.IssuedText | Should -Be 'Not read'; $r.IssuedTip | Should -Match 'refused|component|did not|no issued-certificate result' }
    }
    It 'does not ask for it when the option was off (the third view says how to turn it on)' {
        $v = & $script:ViewOf 'NotRequested'
        $v.IssuedAsked | Should -BeFalse
        $v.AnyIssued | Should -BeFalse
    }
    It 'asks for it when certificates were read' { $script:View.IssuedAsked | Should -BeTrue }
}

Describe 'Round 2 of the quality loop: what the frames showed' {
    It 'says the next expiry on the Overview tile in the words of the hierarchy ("in 2 years", never "in 912 days")' {
        $s = Get-MspkiGuiSummary -RunInfo $script:Estate.RunInfo -Inventory $script:Estate.Inventory -Findings @($script:Estate.Findings) -ExitCode 0
        $tile = @($s.Kpis | Where-Object { [string]$_.Label -eq 'CA certificates' })[0]
        $tile | Should -Not -BeNullOrEmpty
        [string]$tile.Sub | Should -Not -Match '\d{3,} days'
        if ([string]$tile.Sub -match 'next expiry') { [string]$tile.Sub | Should -Match 'next expiry in \d+ (year|month|day|hour)s?$' }
    }
}
