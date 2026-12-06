# FIX-6 D2 (AUDIT-6A A6A-33): every Fail carries a severity. A Fail built without one gets Medium (the neutral weight of the score, so
# no score moves). History compares an older Fail with Severity None as Medium, so older runs still match.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    foreach ($f in 'GuiModel.ps1', 'GuiView.ps1', 'GuiEntity.ps1', 'GuiMission.ps1', 'GuiLifecycle.ps1', 'GuiSummary.ps1', 'GuiHistory.ps1') { . (Join-Path $script:RepoRoot ('src\Gui\' + $f)) }
}

Describe 'A6A-33: a severity on every Fail' {
    It 'a Fail without a severity gets Medium; a stated severity is kept; a Warning without one stays None' {
        (New-MspkiFinding -Category 'CA' -Target 'x' -Status 'Fail' -StatusCode 'CONFIG_MISMATCH' -Confidence 'Confirmed' -Sources 'x' -Message 'm').Severity | Should -Be 'Medium'
        (New-MspkiFinding -Category 'CA' -Target 'x' -Status 'Fail' -StatusCode 'CONFIG_MISMATCH' -Confidence 'Confirmed' -Sources 'x' -Message 'm' -Severity 'High').Severity | Should -Be 'High'
        (New-MspkiFinding -Category 'CA' -Target 'x' -Status 'Warning' -StatusCode 'CONFIG_MISMATCH' -Confidence 'Confirmed' -Sources 'x' -Message 'm').Severity | Should -Be 'None'
    }
    It 'History does not call a Fail "changed" when only an older run''s empty severity differs' {
        $old = [pscustomobject]@{ Key = 'CA|CONFIG_MISMATCH||x|'; Status = 'Fail'; StatusCode = 'CONFIG_MISMATCH'; Severity = 'None'; Message = 'm'; Category = 'CA'; Target = 'x'; Id = 'F1' }
        $new = [pscustomobject]@{ Key = 'CA|CONFIG_MISMATCH||x|'; Status = 'Fail'; StatusCode = 'CONFIG_MISMATCH'; Severity = 'Medium'; Message = 'm'; Category = 'CA'; Target = 'x'; Id = 'F1' }
        $src = [IO.File]::ReadAllText((Join-Path $script:RepoRoot 'src\Gui\GuiHistory.ps1'))
        $src | Should -Match 'FIX-6 \(AUDIT-6A A6A-33\)'
        (Get-MspkiGuiHistorySeverity -Finding $old) | Should -Be (Get-MspkiGuiHistorySeverity -Finding $new)
    }
}