# FIX-7 W-32: Failing rows from older results files never show a blank Severity. A Fail written before FIX-6 (Severity None or empty)
# shows the severity the engine gives a Fail now, Medium (A6A-33, the one History compares with); a failing finding whose severity
# cannot be derived shows "Not recorded". The finding itself is not changed. Fails on the old behaviour.
# Example names only (example.test).

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    foreach ($f in @('GuiModel.ps1', 'GuiView.ps1', 'GuiHistory.ps1')) { . (Join-Path $script:RepoRoot ('src\Gui\' + $f)) }
    $script:F = {
        param([string]$Status, [string]$Severity)
        [pscustomobject]@{ Id = 'F1'; Category = 'CDP'; Status = $Status; Severity = $Severity; StatusCode = 'HTTP_404'; Target = 'pki.example.test'; Message = 'x'; Sources = @('t')
            Evidence = @(); Confidence = 'Confirmed'; EntityIds = @(); Notes = ''; Role = ''; Endpoint = 'http://pki.example.test/x.crl'; RelatedCA = '' }
    }
}

Describe 'W-32: a failing row of an older results file has a severity' {
    It 'a Fail with severity None (older file) shows Medium, the same as History compares it' {
        $f = & $script:F 'Fail' 'None'
        $r = ConvertTo-MspkiGuiRow -Finding $f
        $r.SeverityText | Should -Be 'Medium'
        $r.Severity | Should -Be (Get-MspkiGuiHistorySeverity -Finding $f)
        $r.SeverityPill.Text | Should -Not -BeNullOrEmpty
        $f.Severity | Should -Be 'None'
    }
    It 'a Fail with no severity field value at all shows Medium too' {
        (ConvertTo-MspkiGuiRow -Finding (& $script:F 'Fail' '')).SeverityText | Should -Be 'Medium'
    }
    It 'a Critical without a severity says "Not recorded", never blank' {
        $r = ConvertTo-MspkiGuiRow -Finding (& $script:F 'Critical' 'None')
        $r.SeverityText | Should -Be 'Not recorded'
        $r.SeverityPill.Text | Should -Be 'Not recorded'
    }
    It 'a stated severity is kept, and a passing or warning row with None stays without one' {
        (ConvertTo-MspkiGuiRow -Finding (& $script:F 'Fail' 'High')).SeverityText | Should -Be 'High'
        (ConvertTo-MspkiGuiRow -Finding (& $script:F 'Warning' 'None')).SeverityText | Should -Be ''
        (ConvertTo-MspkiGuiRow -Finding (& $script:F 'Pass' 'None')).SeverityText | Should -Be ''
    }
    It 'every failing row of the pre-FIX-5 sample file has a severity' {
        $d = Read-MspkiGuiResults -Path (Join-Path $script:RepoRoot 'tests\fixtures\results-before-fix5.json')
        $rows = @((ConvertTo-MspkiGuiRowList -Findings @($d.Findings)).ToArray() | Where-Object { $_.Status -in @('Fail', 'Critical') })
        $rows.Count | Should -BeGreaterThan 0
        @($rows | Where-Object { -not [string]$_.SeverityText }).Count | Should -Be 0
    }
    It 'the Severity filter finds the derived value' {
        $rows = @((ConvertTo-MspkiGuiRowList -Findings @((& $script:F 'Fail' 'None'), (& $script:F 'Warning' 'Low'))).ToArray())
        (Get-MspkiGuiFilterChoice -Rows $rows -Field Severity) | Should -Contain 'Medium'
        @(Get-MspkiGuiFilteredRow -Rows $rows -Severity 'Medium').Count | Should -Be 1
    }
}
