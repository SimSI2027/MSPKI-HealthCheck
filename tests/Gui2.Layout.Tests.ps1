# GUI-2 Part A (REVIEW-GUI-1 D14, D15, D17, D18, D21, O2, O3): the pure side of "nothing cut, nothing overlapping". Break hints for host
# names, distinguished names and OIDs (a value wraps at dots and commas, never inside a label), one status pill per CA in its pane, no
# nested scrolling list in a pane, no "(s)" plural, the headline detail as short sentences, and the service title in words. Example
# names only; the window side is in tests\Gui2.Window.Tests.ps1.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    foreach ($f in 'GuiModel.ps1', 'GuiView.ps1', 'GuiEntity.ps1', 'GuiMission.ps1', 'GuiLifecycle.ps1', 'GuiPki.ps1') { . (Join-Path $script:RepoRoot ('src\Gui\' + $f)) }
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
