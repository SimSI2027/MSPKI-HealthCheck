# FIX-3 B4 (REVIEW-GUI-1 D16): in the command palette a CA's or a template's own entry on the "CAs and templates" page ranks above the
# generic object entries with the same name, and the issued-certificate summary tiles have palette entries. Example names only.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    foreach ($f in 'GuiModel.ps1', 'GuiView.ps1', 'GuiEntity.ps1', 'GuiMission.ps1', 'GuiLifecycle.ps1', 'GuiPalette.ps1', 'GuiPki.ps1') { . (Join-Path $script:RepoRoot ('src\Gui\' + $f)) }
    # The generic object entries the palette builds from the Objects page: two of the same name, as the judge saw them.
    $script:Generic = @(
        (New-MspkiGuiPaletteEntry -Kind Object -Title 'Example-TLSWebServer' -Detail 'Certificate template' -Action 'ent:template:example-tlswebserver' -Seq 4),
        (New-MspkiGuiPaletteEntry -Kind Object -Title 'Example-TLSWebServer' -Detail 'Template name' -Action 'ent:templatename:example-tlswebserver' -Seq 4),
        (New-MspkiGuiPaletteEntry -Kind Object -Title 'Example-Sub-CA2' -Detail 'Certification authority' -Action 'ent:ca:sub-ca02.corp.example.test\example-sub-ca2' -Seq 2),
        (New-MspkiGuiPaletteEntry -Kind Object -Title 'Example-Sub-CA2' -Detail 'CA certificate' -Action 'ent:cacert:0610d79110493a3c8b78a5edd72a722458d3ce23' -Seq 3))
    $view = [pscustomobject]@{ Rows = @([pscustomobject]@{ Kind = 'EnterpriseSubordinate'; Name = 'Example-Sub-CA2'; KindText = 'Enterprise subordinate CA'; Glyph = 'x'; Key = 'ca:example-sub-ca2' }) }
    $t = New-Object System.Data.DataTable; foreach ($c in 'Name', 'Title', 'Purposes') { [void]$t.Columns.Add($c, [string]) }; [void]$t.Columns.Add('PublishedOn', [int])
    $r = $t.NewRow(); $r['Name'] = 'Example-TLSWebServer'; $r['Title'] = 'Example TLSWebServer'; $r['Purposes'] = 'Server Authentication'; $r['PublishedOn'] = 1; $t.Rows.Add($r)
    $issued = [pscustomobject]@{ HasRows = $true; Tiles = @(
            [pscustomobject]@{ Label = 'Certificates'; Value = '1,800'; Count = 1800; Tag = 'q:all' },
            [pscustomobject]@{ Label = 'Next 30 days'; Full = 'Expire within 30 days of the run'; Value = '74'; Count = 74; Tag = 'q:exp30' },
            [pscustomobject]@{ Label = 'In 60 days'; Value = '120'; Count = 120; Tag = 'q:exp60' },
            [pscustomobject]@{ Label = 'Revoked'; Value = '8'; Count = 8; Tag = 'q:revoked' }) }
    $script:Pki = @(Get-MspkiGuiPkiPaletteItem -View $view -Matrix ([pscustomobject]@{ Table = $t }) -Issued $issued)
    $script:All = @($script:Generic) + @($script:Pki)
}

Describe 'B4 (D16): the page''s own entry ranks first' {
    It 'puts the template''s own entry above the generic objects of the same name' {
        $first = @(Find-MspkiGuiPaletteItem -Query 'Example-TLSWebServer' -Items $script:All)[0]
        $first.Action | Should -Be 'pki:tpl:Example-TLSWebServer'
    }
    It 'puts the CA''s own entry above the generic objects of the same name' {
        $first = @(Find-MspkiGuiPaletteItem -Query 'example-sub-ca2' -Items $script:All)[0]
        $first.Action | Should -Be 'pki:ca:ca:example-sub-ca2'
    }
}

Describe 'B4: palette entries for the issued-certificate summary tiles' {
    It 'has one entry per tile, which opens the issued view with that filter' {
        $tiles = @($script:Pki | Where-Object { ([string]$_.Action).StartsWith('pki:q:') })
        @($tiles | ForEach-Object { $_.Action }) | Should -Be @('pki:q:all', 'pki:q:exp30', 'pki:q:exp60', 'pki:q:revoked')
        (@($tiles | Where-Object { $_.Action -eq 'pki:q:exp30' })[0]).Title | Should -BeLike 'Issued certificates: expire within 30 days*'
    }
    It 'is found with the words a person would type' {
        @(Find-MspkiGuiPaletteItem -Query 'expiring 30' -Items $script:All)[0].Action | Should -Be 'pki:q:exp30'
        @(Find-MspkiGuiPaletteItem -Query 'revoked certificates' -Items $script:All)[0].Action | Should -Be 'pki:q:revoked'
    }
    It 'has no tile entries when the run read no issued certificates' {
        @(Get-MspkiGuiPkiPaletteItem -View ([pscustomobject]@{ Rows = @() }) -Matrix $null -Issued ([pscustomobject]@{ HasRows = $false; Tiles = @() }) | Where-Object { ([string]$_.Action).StartsWith('pki:q:') }).Count | Should -Be 0
    }
    It 'is handled by the palette (a "pki:q:" action opens the issued view with the quick filter)' {
        $src = [System.IO.File]::ReadAllText((Join-Path $script:RepoRoot 'src\Gui\GuiApp.ps1'))
        $src | Should -Match "\^pki:q:"
        $src | Should -Match 'Set-MspkiGuiPkiIssuedQuick'
    }
}
