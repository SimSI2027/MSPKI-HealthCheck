# FINISH-1 B1 (owner decision D27; AUDIT-6B A6B-43, ruling G2): the same PKI must never look healthier to the account that saw less.
# The fixture is the audit's example: one PKI, two accounts. The administrator read the CA-side settings and got two auditing warnings:
# score 72. The normal user was refused those settings ("needs rights"), so the warnings cost nothing: score 82. Same band for both.
# The number is not bent (the formula stays the one of docs/GUI-EXPERIENCE.md section 6). What changes is what stands beside it,
# everywhere the score is shown: "82 or lower", what was not read, a headline that ends with how many checks need an administrator,
# and "not comparable" in History when two runs did not read the same administrator-only checks.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    foreach ($f in 'GuiModel.ps1', 'GuiView.ps1', 'GuiEntity.ps1', 'GuiMission.ps1', 'GuiLifecycle.ps1', 'GuiSummary.ps1', 'GuiHistory.ps1') { . (Join-Path $script:RepoRoot ('src\Gui\' + $f)) }
    $script:CaNames = @('Example-Root-CA', 'Example-Sub-CA', 'Example-Sub-CA2', 'Example-Sub-CA3')
    $script:Mk = {
        param([string]$Id, [string]$Cat, [string]$Status, [string]$Code, [string]$Target, [string]$Msg = 'x', [string[]]$Sources = @('t'))
        [pscustomobject]@{ Id = $Id; Key = $Id; Category = $Cat; Status = $Status; Severity = 'None'; StatusCode = $Code; Target = $Target; Message = $Msg; Sources = $Sources; Evidence = @()
            Confidence = 'Confirmed'; EntityIds = @(); Notes = ''; Role = ''; Endpoint = ''; RelatedCA = '' }
    }
    # What both accounts see: the CA hierarchy is the weakest area (one failure, three warnings), every other area is clean.
    $script:Common = {
        @(
            (& $script:Mk 'H1' 'Hierarchy' 'Fail' 'CHAIN_BROKEN' 'Example-Sub-CA3' 'Chain of Example-Sub-CA3 is broken.')
            (& $script:Mk 'H2' 'Hierarchy' 'Warning' 'EXPIRING' 'Example-Sub-CA' 'Chain of Example-Sub-CA: a certificate expires soon.')
            (& $script:Mk 'H3' 'Hierarchy' 'Warning' 'EXPIRING' 'Example-Sub-CA2' 'Chain of Example-Sub-CA2: a certificate expires soon.')
            (& $script:Mk 'H4' 'Hierarchy' 'Warning' 'CONFIG_RISK' 'Example-Root-CA' 'Chain of Example-Root-CA: weak signature.')
            (& $script:Mk 'R1' 'CRL' 'Pass' 'OK' 'CN=Example-Sub-CA')
            (& $script:Mk 'P1' 'AIA' 'Pass' 'OK' 'http://pki.example.test/a.crt')
            (& $script:Mk 'S1' 'Template' 'Pass' 'OK' 'Certificate Templates' 'Reviewed 12 templates.')
            (& $script:Mk 'E1' 'CES' 'Pass' 'OK' 'https://ces.corp.example.test/')
            (& $script:Mk 'D1' 'ADContainer' 'Pass' 'OK' 'CN=AIA')
        )
    }
    $script:Reg = @('CAHost:WMI:StdRegProv')
    # The administrator: the CA-side settings were read on all four CAs; auditing is off on two.
    $script:AdminFindings = {
        @(& $script:Common) + @(
            (& $script:Mk 'A1' 'CA' 'Warning' 'NOT_CONFIGURED' 'Example-Sub-CA' 'CA auditing is off on Example-Sub-CA.' $script:Reg)
            (& $script:Mk 'A2' 'CA' 'Warning' 'NOT_CONFIGURED' 'Example-Sub-CA2' 'CA auditing is off on Example-Sub-CA2.' $script:Reg)
            (& $script:Mk 'A3' 'CA' 'Pass' 'OK' 'Example-Root-CA' 'The CA-side settings of Example-Root-CA are as expected.' $script:Reg)
            (& $script:Mk 'A4' 'CA' 'Pass' 'OK' 'Example-Sub-CA3' 'The CA-side settings of Example-Sub-CA3 are as expected.' $script:Reg)
        )
    }
    # The normal user: every CA host turned the account down for those settings. Nothing judged.
    $script:UserFindings = {
        param([string]$Code = 'PERMISSION_DENIED')
        @(& $script:Common) + @(foreach ($i in 0..3) { & $script:Mk ('U' + $i) 'CA' 'Skipped' $Code $script:CaNames[$i] ('Needs rights: the CA-side settings of {0} were not read.' -f $script:CaNames[$i]) $script:Reg })
    }
    $script:Data = {
        param($Findings, [string]$User, [string]$Started)
        [pscustomobject]@{
            RunInfo   = [pscustomobject]@{ StartedUtc = $Started; Forest = 'example.test'; Domain = 'corp.example.test'; UserContext = $User; ComputerName = 'PC01'; ToolVersion = '0.1.0'; Completed = $true
                Parameters = [pscustomobject]@{ SkipNetwork = $false }; Methods = @() }
            Inventory = [pscustomobject]@{ AdRead = $true; EnterpriseCAs = @($script:CaNames | ForEach-Object { [pscustomobject]@{ Name = $_; CommonName = $_; DnsHostName = 'ca.corp.example.test' } }) }
            Findings  = @($Findings); Graph = $null; ResultsPath = ''
        }
    }
    $script:ScoreOf = {
        param($Data)
        Get-MspkiGuiHealthScore -Findings @($Data.Findings) -Completed $true -HasCa $true -AdRead $true -Coverage (Get-MspkiGuiCoverageOf -Data $Data)
    }
    $script:Admin = & $script:Data (& $script:AdminFindings) 'CORP\admin' '2026-12-05T09:00:00Z'
    $script:User = & $script:Data (& $script:UserFindings) 'CORP\user' '2026-12-05T10:00:00Z'
    $script:AdminScore = & $script:ScoreOf $script:Admin
    $script:UserScore = & $script:ScoreOf $script:User
    $script:Le = [string][char]0x2264
}

Describe 'The audit''s example: the same PKI, an administrator and a normal user' {
    It 'is the case the audit found: 72 for the administrator, 82 for the normal user, the same band' {
        $script:AdminScore.Overall | Should -Be 72
        $script:UserScore.Overall | Should -Be 82
        $script:AdminScore.Band | Should -Be 'Needs attention'
        $script:UserScore.Band | Should -Be 'Needs attention'
    }
    It 'names the administrator-only checks that were not read (the model, from the findings)' {
        $g = Get-MspkiAdminOnlyGap -Findings @($script:User.Findings)
        $g.NotRead | Should -Be 1
        $g.NeedsRights | Should -Be 1
        @($g.Items)[0].Key | Should -Be 'caside'
        @(@($g.Items)[0].Cas).Count | Should -Be 4
        $g.Text | Should -Be 'Not read: the CA-side settings of 4 CAs (needs local Administrators on each of these hosts: the CA host of Example-Root-CA, the CA host of Example-Sub-CA, the CA host of Example-Sub-CA2, the CA host of Example-Sub-CA3).'
        $g.HeadlineTail | Should -Be '1 check was refused to this account: the CA-side settings of 4 CAs.'
        $a = Get-MspkiAdminOnlyGap -Findings @($script:Admin.Findings)
        $a.NotRead | Should -Be 0
        $a.Text | Should -BeNullOrEmpty
        $a.HeadlineTail | Should -BeNullOrEmpty
    }
    It 'puts the same facts into the coverage model of results.json' {
        (Get-MspkiRunCoverage -Findings @($script:User.Findings) -RunInfo $script:User.RunInfo -Inventory $script:User.Inventory).AdminOnly.NotRead | Should -Be 1
        (Get-MspkiRunCoverage -Findings @($script:Admin.Findings) -RunInfo $script:Admin.RunInfo -Inventory $script:Admin.Inventory).AdminOnly.NotRead | Should -Be 0
    }
    It 'never shows the normal user a plain higher number: the score reads "82 or lower" and says what was not read' {
        $u = $script:UserScore
        $u.OrLower | Should -BeTrue
        $u.OverallLabel | Should -Be '82 or lower'
        $u.OfText | Should -Be 'or lower, out of 100'
        $u.Partial | Should -BeTrue
        $u.PartialText | Should -Match 'the CA-side settings of 4 CAs \(needs local Administrators on each of these hosts: the CA host of Example-Root-CA'
        $u.PartialText | Should -Match 'can only lower the score: with them it is 82 or lower'
        (Get-MspkiGuiScoreReasonLine -Score $u -Short) | Should -Match 'Not read: the CA-side settings of 4 CAs'
        (Get-MspkiGuiScoreReasonLine -Score $u) | Should -Match 'Not read: the CA-side settings of 4 CAs \(needs local Administrators on each of these hosts: the CA host of Example-Root-CA'
    }
    It 'leaves the administrator''s score a plain number' {
        $a = $script:AdminScore
        $a.OrLower | Should -BeFalse
        $a.OverallLabel | Should -Be '72'
        $a.OfText | Should -Be 'out of 100'
        [string]$a.PartialText | Should -Not -Match 'or lower|administrator'
    }
    It 'works for a results file whose stored coverage has no such field (written before FINISH-1)' {
        $cov = Get-MspkiRunCoverage -Findings @($script:User.Findings) -RunInfo $script:User.RunInfo -Inventory $script:User.Inventory
        $old = $cov | Select-Object -Property * -ExcludeProperty AdminOnly
        $old.PSObject.Properties['AdminOnly'] | Should -BeNullOrEmpty
        $s = Get-MspkiGuiHealthScore -Findings @($script:User.Findings) -Completed $true -HasCa $true -AdRead $true -Coverage $old
        $s.OverallLabel | Should -Be '82 or lower'
    }
    It 'says "not read" without "needs local Administrators" when the reason is not rights (network checks off)' {
        $d = & $script:Data (& $script:UserFindings -Code 'NOT_APPLICABLE') 'CORP\user' '2026-12-05T11:00:00Z'
        $g = Get-MspkiAdminOnlyGap -Findings @($d.Findings)
        $g.NotRead | Should -Be 1
        $g.NeedsRights | Should -Be 0
        $g.Text | Should -Be 'Not read: the CA-side settings of 4 CAs.'
        $g.HeadlineTail | Should -BeNullOrEmpty
        (& $script:ScoreOf $d).OverallLabel | Should -Be '82 or lower'
    }
    It 'counts the CA database as the second administrator-only check, and names one CA by its name' {
        $f = @(& $script:UserFindings) + @(& $script:Mk 'N1' 'NDES' 'Skipped' 'PERMISSION_DENIED' 'Example-Sub-CA2' 'The CA database of Example-Sub-CA2 was not read for NDES requests: this account may not read it.' @('CA:CertificateAuthority.View'))
        $g = Get-MspkiAdminOnlyGap -Findings $f
        $g.NotRead | Should -Be 2
        $g.NeedsRights | Should -Be 2
        $g.Text | Should -Be 'Not read: the CA-side settings of 4 CAs (needs local Administrators on each of these hosts: the CA host of Example-Root-CA, the CA host of Example-Sub-CA, the CA host of Example-Sub-CA2, the CA host of Example-Sub-CA3); the CA database of Example-Sub-CA2 (needs the Read permission on the CA Example-Sub-CA2).'
        $g.HeadlineTail | Should -Be '2 checks were refused to this account: the CA-side settings of 4 CAs; the CA database of Example-Sub-CA2.'
    }
}

Describe 'The headline ends with how many checks were refused to this account (FIX-7 V1-23 wording)' {
    BeforeAll {
        $script:Actions = [pscustomobject]@{ Total = 2; Items = @([pscustomobject]@{ Title = 'Repair the chain of Example-Sub-CA3' }, [pscustomobject]@{ Title = 'Renew a certificate' }) }
        $script:HeadOf = { param($Data, $Score, $Actions) Get-MspkiGuiHeadline -Actions $Actions -Score $Score -Completed $true -HasCa $true -AdRead $true -Coverage (Get-MspkiGuiCoverageOf -Data $Data) }
    }
    It 'with actions to name' {
        $h = & $script:HeadOf $script:User $script:UserScore $script:Actions
        $h | Should -Match '^2 actions need attention\. Most urgent: Repair the chain of Example-Sub-CA3\.'
        $h | Should -Match ' 1 check was refused to this account: the CA-side settings of 4 CAs\.$'
        # Said once: the general "also not checked" note does not repeat it.
        ([regex]::Matches($h, 'CA-side settings')).Count | Should -Be 1
    }
    It 'with nothing to do' {
        $clean = & $script:Data (@(& $script:UserFindings) | Where-Object { $_.Status -notin @('Fail', 'Warning') }) 'CORP\user' '2026-12-05T10:00:00Z'
        $h = & $script:HeadOf $clean (& $script:ScoreOf $clean) $null
        $h | Should -Match 'not enough was checked to call it healthy'
        $h | Should -Match ' 1 check was refused to this account: the CA-side settings of 4 CAs\.$'
    }
    It 'not for the administrator, and it stays in the detail line of the Overview' {
        (& $script:HeadOf $script:Admin $script:AdminScore $script:Actions) | Should -Not -Match 'administrator'
        $parts = Split-MspkiGuiHeadline -Text (& $script:HeadOf $script:User $script:UserScore $script:Actions)
        $parts.Title | Should -Be '2 actions need attention. Most urgent: Repair the chain of Example-Sub-CA3.'
        $parts.Detail | Should -Match '1 check was refused to this account'
    }
}

Describe 'History and compare: runs that did not read the same administrator-only checks are not comparable' {
    BeforeAll {
        $script:SumAdmin = Get-MspkiGuiRunSummary -Path 'C:\x\run-admin\results.json' -Data $script:Admin
        $script:SumUser = Get-MspkiGuiRunSummary -Path 'C:\x\run-user\results.json' -Data $script:User
        $script:Rows = (Get-MspkiGuiHistoryRow -Runs @($script:SumAdmin, $script:SumUser) -Forest 'example.test').Rows
        $script:RowUser = @($script:Rows | Where-Object { $_.Path -like '*run-user*' })[0]
        $script:RowAdmin = @($script:Rows | Where-Object { $_.Path -like '*run-admin*' })[0]
    }
    It 'marks the run in the list: the pill, the words beside it and the name a screen reader hears' {
        $script:RowUser.Score | Should -Be 82
        $script:RowUser.ScoreText | Should -Be ($script:Le + '82')
        $script:RowUser.Band | Should -Be 'Needs attention: 82 or lower'
        $script:RowUser.Counts | Should -Match 'administrator-only checks not read'
        $script:RowUser.AutomationName | Should -Match 'score 82 or lower'
        $script:RowUser.AutomationName | Should -Match 'the CA-side settings of 4 CAs'
        $script:RowAdmin.ScoreText | Should -Be '72'
        $script:RowAdmin.Band | Should -Be 'Needs attention'
        $script:RowAdmin.Counts | Should -Not -Match 'administrator'
    }
    It 'does not compare the points of the two runs, and says why' {
        $c = Compare-MspkiGuiRun -Old $script:Admin -New $script:User -OldSummary $script:SumAdmin -NewSummary $script:SumUser
        $c.Comparable | Should -BeFalse
        $c.ScoreDelta | Should -BeNullOrEmpty
        (@($c.Notes) -join ' ') | Should -Match 'not comparable by score'
        (@($c.Notes) -join ' ') | Should -Match 'the CA-side settings of 4 CAs'
        # The area that holds those checks has no points to compare either.
        @($c.Areas | Where-Object { $_.Key -eq 'Hierarchy' })[0].Delta | Should -BeNullOrEmpty
        $v = Get-MspkiGuiCompareView -Compare $c
        $v.DeltaText | Should -Be 'not comparable'
        $v.Scores | Should -Be ('72 {0} 82 or lower' -f [char]0x2192)
        $v.AutomationName | Should -Match 'Health score 72 then, 82 or lower now; not comparable'
        $v.Tone | Should -Be 'Admin'
    }
    It 'still compares two runs that read the same checks' {
        $again = & $script:Data (& $script:UserFindings) 'CORP\user' '2026-12-05T12:00:00Z'
        $c = Compare-MspkiGuiRun -Old $script:User -New $again -OldSummary $script:SumUser -NewSummary (Get-MspkiGuiRunSummary -Path 'C:\x\run-user2\results.json' -Data $again)
        $c.Comparable | Should -BeTrue
        $c.ScoreDelta | Should -Be 0
        (@($c.Notes) -join ' ') | Should -Not -Match 'not comparable'
        (Get-MspkiGuiCompareView -Compare $c).Scores | Should -Be ('82 or lower {0} 82 or lower' -f [char]0x2192)
    }
}

Describe 'The executive summary and report.html say the same' {
    It 'executive summary: "82 or lower", what was not read, for the normal user only' {
        $html = ConvertTo-MspkiGuiExecutiveSummaryHtml -Score $script:UserScore -RunCoverage (Get-MspkiGuiCoverageOf -Data $script:User) -Forest 'example.test'
        $html | Should -Match '<div class="score">82</div><div class="of">or lower, out of 100</div>'
        $html | Should -Match 'the CA-side settings of 4 CAs \(needs local Administrators on each of these hosts: the CA host of Example-Root-CA'
        $html | Should -Match 'with them it is 82 or lower'
        $adm = ConvertTo-MspkiGuiExecutiveSummaryHtml -Score $script:AdminScore -RunCoverage (Get-MspkiGuiCoverageOf -Data $script:Admin) -Forest 'example.test'
        $adm | Should -Match '<div class="score">72</div><div class="of">out of 100</div>'
        $adm | Should -Not -Match 'or lower'
    }
    It 'report.html: the coverage section names the administrator-only checks that were not read' {
        $cov = Get-MspkiRunCoverage -Findings @($script:User.Findings) -RunInfo $script:User.RunInfo -Inventory $script:User.Inventory
        $html = InModuleScope MspkiHealthCheck -Parameters @{ C = $cov } { param($C) New-MspkiHtmlCoverage -Coverage $C }
        $html | Should -Match 'Administrator-only checks not read'
        $html | Should -Match 'the CA-side settings of 4 CAs \(needs local Administrators on each of these hosts: the CA host of Example-Root-CA'
        $html | Should -Match 'can only be the same or lower'
        $covA = Get-MspkiRunCoverage -Findings @($script:Admin.Findings) -RunInfo $script:Admin.RunInfo -Inventory $script:Admin.Inventory
        (InModuleScope MspkiHealthCheck -Parameters @{ C = $covA } { param($C) New-MspkiHtmlCoverage -Coverage $C }) | Should -Not -Match 'Administrator-only checks not read'
    }
}

Describe 'The note under the score ring is made of whole sentences (FINISH-1 D2)' {
    It 'ends "Held down by ..." with a full stop before the next sentence' {
        . (Join-Path $script:RepoRoot 'src\Gui\GuiModel.ps1'); . (Join-Path $script:RepoRoot 'src\Gui\GuiMission.ps1')
        $s = [pscustomobject]@{ HasScore = $true; Reason = ''; BandReason = ''; HeldText = 'Held down by Revocation (20)'; OrLower = $true
            AdminGap = [pscustomobject]@{ Short = 'Not read: the CA database of 2 CAs. 12 of 20 checks ran.'; Text = 'Not read: the CA database of 2 CAs. 12 of 20 checks ran.' }; CoverageState = 'Full'; CoverageText = '' }
        Get-MspkiGuiScoreReasonLine -Score $s -Short | Should -Be 'Held down by Revocation (20). Not read: the CA database of 2 CAs. 12 of 20 checks ran.'
        $alone = [pscustomobject]@{ HasScore = $true; Reason = ''; BandReason = ''; HeldText = 'Held down by Revocation (20)'; OrLower = $false; AdminGap = $null; CoverageState = 'Full'; CoverageText = '' }
        Get-MspkiGuiScoreReasonLine -Score $alone | Should -Be 'Held down by Revocation (20)'
    }
}
