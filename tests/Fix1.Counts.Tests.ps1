# FIX-1 item 3.1 (AUDIT-5 A5-07, test round 0B PR-1): every count of "what was checked" comes from the coverage model. The lab shape:
# the Overview said "13 of 19 checks ran" and, in the same box, "4 checks could not run": the second number counted findings, not checks.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    foreach ($f in 'GuiModel.ps1', 'GuiView.ps1', 'GuiEntity.ps1', 'GuiMission.ps1', 'GuiLifecycle.ps1', 'GuiSummary.ps1', 'GuiHistory.ps1') { . (Join-Path $script:RepoRoot ('src\Gui\' + $f)) }
    . (Join-Path $PSScriptRoot 'Batch2Fixture.ps1')
    $script:LabScore = {
        $f = & $script:LabFindings
        $cov = & $script:Cov $f
        [pscustomobject]@{ Findings = $f; Coverage = $cov; Score = (Get-MspkiGuiHealthScore -Findings $f -Coverage $cov) }
    }
}

Describe 'Item 3.1 (A5-07): one set of numbers for what was checked' {
    It 'the note under the score gives the coverage model''s numbers, not a count of skipped findings' {
        $r = & $script:LabScore
        $ran = [int]$r.Coverage.ChecksRan; $total = [int]$r.Coverage.ChecksTotal
        $total | Should -BeGreaterThan $ran
        $skipped = @($r.Findings | Where-Object { $_.Status -in @('Skipped', 'Error') }).Count
        $skipped | Should -Not -Be ($total - $ran) -Because 'the fixture must have the two numbers differ, as in the lab'
        $r.Score.PartialText | Should -Match ('{0} of {1} checks ran' -f $ran, $total)
        $r.Score.PartialText | Should -Not -Match ('\b{0} checks? could not run' -f $skipped)
    }

    It 'no area line counts "not checked" findings beside the coverage model''s "n of m checks ran"' {
        $r = & $script:LabScore
        foreach ($a in $r.Score.Areas) { $a.Detail | Should -Not -Match '\d+ not checked' -Because $a.Name }
    }

    It 'the executive summary carries no second count' {
        $r = & $script:LabScore
        $html = ConvertTo-MspkiGuiExecutiveSummaryHtml -Score $r.Score -Actions (Get-MspkiGuiNextAction -Findings $r.Findings) -Findings $r.Findings -RunCoverage $r.Coverage
        $html | Should -Match ('{0} of {1} checks ran' -f [int]$r.Coverage.ChecksRan, [int]$r.Coverage.ChecksTotal)
        $html | Should -Not -Match '\d+ checks? could not run'
        $html | Should -Not -Match '\d+ not checked'
    }

    It 'the History row says how many checks ran, from the same model' {
        $d = [pscustomobject]@{ ResultsPath = 'C:\out\r\results.json'; Graph = $null; Findings = @(& $script:LabFindings); Inventory = (& $script:Inv)
            RunInfo = ((& $script:RunInfo) | Add-Member -NotePropertyName StartedUtc -NotePropertyValue '2026-11-29T22:51:00Z' -PassThru | Add-Member -NotePropertyName Forest -NotePropertyValue 'corp.example.test' -PassThru) }
        $sum = Get-MspkiGuiRunSummary -Path 'C:\out\r\results.json' -Data $d
        $cov = & $script:Cov (& $script:LabFindings)
        $row = @((Get-MspkiGuiHistoryRow -Runs @($sum) -Forest 'corp.example.test').Rows)[0]
        $row.Counts | Should -Match ('{0} of {1} checks ran' -f [int]$cov.ChecksRan, [int]$cov.ChecksTotal)
        $row.Counts | Should -Not -Match '\d+ not checked'
    }
}

Describe 'Coverage reasons add up (found in the FIX-1 live runs)' {
    It 'gives the real reason when the CAs were read and only the CA database reader is missing on this computer, and lists it' {
        $msg = 'The CA database of Example Root CA was not read for NDES evidence: the CA database reader (CertificateAuthority.View) is not installed on this computer.'
        $f = @(& $script:FullFindings) + @(
            (& $script:F 'D1' 'NDES' 'Skipped' 'NOT_APPLICABLE' 'Example Root CA' $msg @('CA:CertificateAuthority.View', 'AD:EnrollmentServices'))
            (& $script:F 'D2' 'NDES' 'Skipped' 'NOT_APPLICABLE' 'Example Issuing CA' ($msg -replace 'Root', 'Issuing') @('CA:CertificateAuthority.View', 'AD:EnrollmentServices')))
        $cov = & $script:Cov $f
        $c = @((& $script:AreaOf $cov 'Services').Checks | Where-Object { $_.Id -eq 'services.ndesdb' })[0]
        $c.State | Should -Not -Be 'Ran'
        $c.Detail | Should -Match 'not installed on this computer'
        $c.Detail | Should -Not -Match 'the CA itself could not be read'
        (@($cov.Reasons) -join ' | ') | Should -Match 'not installed on this computer'
        # Every check that did not run has its reason in the list: the numbers and the reasons add up.
        ([int]$cov.ChecksTotal - [int]$cov.ChecksRan) | Should -Be @($cov.Reasons).Count
    }
}

Describe 'FIX-6 (AUDIT-6B A6B-47, A6B-42): one unreadable CA does not make whole checks look unchecked' {
    It 'a check that ran for 4 of 5 CAs says so, and its two halves do not contradict each other' {
        $c = InModuleScope MspkiHealthCheck {
            $cas = @(1..4 | ForEach-Object { [pscustomobject]@{ Name = "Example-CA$_"; Read = $true; Why = ''; WhyText = '' } }) + @([pscustomobject]@{ Name = 'Example-Old-CA'; Read = $false; Why = 'Unreachable'; WhyText = 'the CA could not be reached from this computer' })
            Get-MspkiCoverageCaCheck -Id 'x.y' -What 'Each CA''s own settings read' -Cas $cas -Done 'each CA''s own settings read' -Gap 'CA settings not read'
        }
        $c.State | Should -Be 'Partial'
        $c.Done | Should -Be 'each CA''s own settings read for 4 of 5 CAs'
        $c.Gap | Should -Match '^CA settings not read for Example-Old-CA \(the CA could not be reached'
    }
    It 'the run''s text counts checks that ran for some CAs apart from those that did not run at all' {
        $f = @(& $script:FullFindings)
        $cov = & $script:Cov $f
        $null -ne $cov.PSObject.Properties['ChecksPartial'] | Should -BeTrue
        if ([int]$cov.ChecksPartial -gt 0) { $cov.Text | Should -Match ('{0} more ran for part of the PKI' -f [int]$cov.ChecksPartial) }
    }
    It 'gives each reason of the NDES database check its own count, and keeps the reader reason in the run''s list' {
        $msg = 'The CA database of Example Root CA was not read for NDES evidence: the CA database reader (CertificateAuthority.View) is not installed on this computer.'
        $f = @(& $script:FullFindings) + @(
            (& $script:F 'D1' 'NDES' 'Skipped' 'NOT_APPLICABLE' 'Example Root CA' $msg @('CA:CertificateAuthority.View', 'AD:EnrollmentServices'))
            (& $script:F 'D2' 'NDES' 'Skipped' 'NOT_APPLICABLE' 'Example Issuing CA' 'The CA database of Example Issuing CA was not read for NDES evidence: the CA was not read.' @('CA:CertificateAuthority.View', 'AD:EnrollmentServices')))
        $cov = & $script:Cov $f
        $c = @((& $script:AreaOf $cov 'Services').Checks | Where-Object { $_.Id -eq 'services.ndesdb' })[0]
        $c.Detail | Should -Match '1 CA: the CA database reader is not installed on this computer'
        $c.Detail | Should -Match '1 CA: the CA itself could not be read'
        (@($cov.Reasons) -join ' | ') | Should -Match 'not installed on this computer'
    }
}
