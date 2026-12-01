# FIX-5 B7: the issued-certificates table shows the CA column by default when the run holds more than one CA (REVIEW-GUI-1 D20 rest):
# at every width, also the minimum size, unless the user hid it with the column chooser. One CA: no CA column (it would say the same on
# every row). Red on the GUI-2 rule (the CA column joined only when every name stayed whole), then green.
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    foreach ($f in 'GuiModel.ps1', 'GuiView.ps1', 'GuiPki.ps1') { . (Join-Path $script:RepoRoot ('src\Gui\' + $f)) }
    $script:Chars = @{ CA = 19; Template = 24; Requester = 22; CommonName = 20; Serial = 38 }
    $script:Col = { param([double]$w, [int]$cas, [hashtable]$choice = @{}) @((Get-MspkiGuiIssuedColumnPlan -Width $w -Chars $script:Chars -CaCount $cas -Choice $choice).Columns | Where-Object { $_.Name -eq 'CA' })[0] }
    $script:Sum = { param([double]$w, [int]$cas) $s = 0.0; foreach ($c in @((Get-MspkiGuiIssuedColumnPlan -Width $w -Chars $script:Chars -CaCount $cas).Columns | Where-Object { $_.Visible })) { $s += [double]$c.Width }; $s }
}

Describe 'B7: the CA column of the issued-certificates table' {
    It 'is shown by default with two or more CAs, at the minimum size and at 1920' {
        foreach ($w in 606, 800, 1066, 1500) { (& $script:Col $w 2).Visible | Should -BeTrue -Because ('width {0}' -f $w) }
        (& $script:Col 606 3).Visible | Should -BeTrue
    }
    It 'brings no sideways scroll bar at the minimum size (the name columns share the room)' {
        (& $script:Sum 606 2) | Should -BeLessOrEqual (606 - 20)
    }
    It 'is not shown with one CA' {
        foreach ($w in 606, 1500) { (& $script:Col $w 1).Visible | Should -BeFalse }
    }
    It 'stays hidden when the user hid it with the column chooser' {
        (& $script:Col 1500 2 @{ CA = $false }).Visible | Should -BeFalse
    }
}
