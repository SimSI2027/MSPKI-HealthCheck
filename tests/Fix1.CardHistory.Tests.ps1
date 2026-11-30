# FIX-1 item 1.4 (AUDIT-5 A5-05, A5-08). A CA card states the CA's own health: a different service that depends on the CA and fails (the
# lab: NDES answering HTTP 500) is named on the card as a dependent service, it does not turn the CA "Failing". History never shows 100
# for an area the Overview calls "partial", and a run that did not finish has no score there.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    foreach ($f in 'GuiModel.ps1', 'GuiView.ps1', 'GuiEntity.ps1', 'GuiMission.ps1', 'GuiLifecycle.ps1', 'GuiSummary.ps1', 'GuiHistory.ps1') { . (Join-Path $script:RepoRoot ('src\Gui\' + $f)) }
    . (Join-Path $PSScriptRoot 'Batch2Fixture.ps1')
    $script:Ca = [pscustomobject]@{ Name = 'Example-Sub-CA'; CommonName = 'Example-Sub-CA'; DnsHostName = 'sub-ca01.corp.example.test'; Config = 'sub-ca01.corp.example.test\Example-Sub-CA'; Properties = $null; Templates = @(); EnrollmentServers = @() }
    $script:Mk = {
        param([string]$Id, [string]$Cat, [string]$Status, [string]$Code, [string]$Target, [string]$RelatedCA = 'Example-Sub-CA', [string]$Msg = 'x')
        [pscustomobject]@{ Id = $Id; Category = $Cat; Status = $Status; Severity = 'None'; StatusCode = $Code; Target = $Target; Message = $Msg; Sources = @('t'); Evidence = @(); Confidence = 'Confirmed'
            EntityIds = @(); Notes = ''; Role = ''; Endpoint = ''; RelatedCA = $RelatedCA }
    }
    $script:OwnOk = { @(
            (& $script:Mk 'F1' 'CA' 'Information' 'OK' 'Example-Sub-CA' -Msg 'Enterprise CA Example-Sub-CA')
            (& $script:Mk 'F2' 'CRL' 'Pass' 'OK' 'CN=Example-Sub-CA, DC=corp, DC=example, DC=test')
            (& $script:Mk 'F3' 'Hierarchy' 'Pass' 'OK' 'Example-Sub-CA' -Msg 'Chain of Example-Sub-CA is complete and every signature verifies.')) }
    $script:NdesFail = { & $script:Mk 'F9' 'NDES' 'Fail' 'SERVICE_FAILING' 'ndes01.corp.example.test' -Msg 'NDES on ndes01.corp.example.test is failing: it answers every SCEP request with a server error (GetCACaps HTTP 500, GetCACert HTTP 500), so devices cannot get certificates through it.' }
}

Describe 'Item 1.4 (A5-05): a CA card is about the CA, not about the services that depend on it' {
    It 'is not "Failing" when only a dependent service (NDES) fails' {
        $card = Get-MspkiGuiCaCard -CA $script:Ca -Findings (@(& $script:OwnOk) + @(& $script:NdesFail))
        $card.Status | Should -Not -Be 'Fail'
        $card.Status | Should -BeIn @('Pass', 'Information')
        $card.StatusPill.Tone | Should -Not -Be 'Bad'
    }

    It 'still names the failing dependent service on the card, as its own fact' {
        $card = Get-MspkiGuiCaCard -CA $script:Ca -Findings (@(& $script:OwnOk) + @(& $script:NdesFail))
        $card.DependentText | Should -Match '1 dependent service failing'
        $card.DependentText | Should -Match 'NDES'
        $card.Facts | Should -Match '1 dependent service failing'
        $card.DependentWorst | Should -Be 'Fail'
    }

    It 'counts only the CA''s own findings as the CA''s findings' {
        $card = Get-MspkiGuiCaCard -CA $script:Ca -Findings (@(& $script:OwnOk) + @(& $script:NdesFail))
        $card.Findings | Should -Be 3
        (Get-MspkiGuiCaCard -CA $script:Ca -Findings @(& $script:OwnOk)).DependentText | Should -Be ''
    }

    It 'is failing when the CA itself fails (its service is not running), with or without a failing dependent service' {
        $stopped = & $script:Mk 'F5' 'CA' 'Fail' 'SERVICE_STOPPED' 'Example-Sub-CA' -Msg 'Certificate Services on the CA host sub-ca01.corp.example.test is not running.'
        (Get-MspkiGuiCaCard -CA $script:Ca -Findings (@(& $script:OwnOk) + @($stopped))).Status | Should -Be 'Fail'
        (Get-MspkiGuiCaCard -CA $script:Ca -Findings (@(& $script:OwnOk) + @($stopped) + @(& $script:NdesFail))).Status | Should -Be 'Fail'
    }

    It 'treats Web Enrollment, CES, CEP and the Intune connector the same way' {
        foreach ($cat in @('WebEnrollment', 'CES', 'CEP', 'IntuneConnector')) {
            $dep = & $script:Mk 'F8' $cat 'Fail' 'HTTP_500' 'svc.corp.example.test'
            (Get-MspkiGuiCaCard -CA $script:Ca -Findings (@(& $script:OwnOk) + @($dep))).Status | Should -BeIn @('Pass', 'Information') -Because $cat
        }
    }
}

Describe 'Item 1.4 (A5-08): History agrees with the Overview about partly checked areas and unfinished runs' {
    BeforeAll {
        $script:Data = {
            param([bool]$Completed = $true, $Findings = (& $script:LabFindings))
            [pscustomobject]@{ ResultsPath = 'C:\out\r\results.json'; Graph = $null; Findings = @($Findings); Inventory = (& $script:Inv)
                RunInfo = ((& $script:RunInfo $Completed) | Add-Member -NotePropertyName StartedUtc -NotePropertyValue '2026-11-29T22:51:00Z' -PassThru | Add-Member -NotePropertyName Forest -NotePropertyValue 'corp.example.test' -PassThru) }
        }
    }

    It 'carries the Overview''s own area text: "partial" where the Overview says partial, never 100' {
        $d = & $script:Data
        $overview = Get-MspkiGuiHealthScore -Findings @($d.Findings) -Coverage (Get-MspkiGuiCoverageOf -Data $d)
        $partial = @($overview.Areas | Where-Object { $_.ScoreText -eq 'partial' })
        $partial.Count | Should -BeGreaterThan 0 -Because 'the lab shape has partly checked areas'
        $sum = Get-MspkiGuiRunSummary -Path 'C:\out\r\results.json' -Data $d
        foreach ($a in $partial) {
            $h = @($sum.Areas | Where-Object { $_.Key -eq $a.Key })[0]
            $h.ScoreText | Should -Be 'partial' -Because $a.Name
        }
    }

    It 'shows "partial" in the comparison of two runs, and no change in points for such an area' {
        $old = & $script:Data; $new = & $script:Data
        $view = Get-MspkiGuiCompareView -Compare (Compare-MspkiGuiRun -Old $old -New $new)
        $sec = @($view.Areas | Where-Object { $_.Name -eq 'Enrollment security' })[0]
        $sec.ScoresText | Should -Not -Match '100'
        $sec.ScoresText | Should -Match 'partial'
        $sec.Tip | Should -Match 'partly checked'
    }

    It 'gives a run that did not finish no score, and keeps it out of the trend' {
        $d = & $script:Data -Completed $false -Findings (& $script:FullFindings)
        $sum = Get-MspkiGuiRunSummary -Path 'C:\out\r\results.json' -Data $d
        $sum.Score | Should -BeNullOrEmpty
        $sum.Band | Should -Match 'did not finish'
        @($sum.Areas | Where-Object { $null -ne $_.Score }).Count | Should -Be 0
        $full = Get-MspkiGuiRunSummary -Path 'C:\out\q\results.json' -Data (& $script:Data -Findings (& $script:FullFindings))
        $full.Score | Should -Not -BeNullOrEmpty
        $rows = Get-MspkiGuiHistoryRow -Runs @($sum, $full) -Forest 'corp.example.test'
        @($rows.Trend).Count | Should -Be 1
        @($rows.Rows | Where-Object { $_.Partial })[0].ScoreText | Should -Not -Match '^\d+$'
    }
}
