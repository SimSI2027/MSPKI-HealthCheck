# FIX-6 D5 (ROADMAP, keyboard run of FINISH-1 Part D): Enter in the removal confirmation box, once the CA's name is right, moves the
# keyboard to "Copy script" (it took 19 Tab presses past the read-only boxes); while the name is not right Enter stays in the box and
# the foot says why. Pure decision plus the handler's presence; nothing is run.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    foreach ($f in 'GuiModel.ps1', 'GuiView.ps1', 'GuiFix.ps1') { . (Join-Path $script:RepoRoot ('src\Gui\' + $f)) }
}

Describe 'D5: Enter in the removal confirmation' {
    It 'moves to Copy when the sheet is unlocked, and stays with a reason when it is locked' {
        (Get-MspkiGuiFixConfirmEnter -Locked $false).Target | Should -Be 'Copy'
        $l = Get-MspkiGuiFixConfirmEnter -Locked $true
        $l.Target | Should -Be ''
        $l.Text | Should -Match 'Type the name of the CA exactly'
    }
    It 'the confirmation box handles Enter with that decision' {
        $src = [IO.File]::ReadAllText((Join-Path $script:RepoRoot 'src\Gui\GuiFixPage.ps1'))
        $src | Should -Match 'TxtFixConfirm\.Add_PreviewKeyDown'
        $src | Should -Match 'Get-MspkiGuiFixConfirmEnter'
        $src | Should -Match 'BtnFixCopy\.Focus\(\)'
    }
}