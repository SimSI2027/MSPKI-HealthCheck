# Batch 2 (test round 0 follow-up): the coverage model (item 1), score and band honesty (item 2) and headline consistency (item 4).
# Pure helpers of the engine and the window; example.test only. The fixture is the lab shape of round 0: two Enterprise CAs that refused this
# account, their CRLs checked in Active Directory, the template review done, NDES evidence from the CA database not read.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    . (Join-Path $PSScriptRoot 'Batch2Fixture.ps1')
    Import-Module $script:ModulePath -Force
    $gui = Join-Path $script:RepoRoot 'src\Gui'
    foreach ($f in @('GuiModel.ps1', 'GuiView.ps1', 'GuiEntity.ps1', 'GuiMap.ps1', 'GuiMission.ps1', 'GuiSummary.ps1')) { . (Join-Path $gui $f) }
}

Describe 'Item 1: the coverage model (results.json "Coverage")' {
    It 'is Full with every check of every area Ran when the run read everything' {
        $c = & $script:Cov (& $script:FullFindings)
        $c.State | Should -Be 'Full'
        foreach ($a in $c.Areas) { $a.State | Should -Be 'Full' -Because $a.Name; $a.Ran | Should -Be $a.Total -Because $a.Name }
        @($c.Areas).Count | Should -Be 6
        @($c.Areas | ForEach-Object { $_.Key }) | Should -Be @('Hierarchy', 'Revocation', 'Publication', 'Security', 'Services', 'Directory')
    }

    It 'says, for the lab shape, what was checked, what was refused and what this tool never checks' {
        $c = & $script:Cov (& $script:LabFindings)
        $c.State | Should -Be 'Partial'
        foreach ($a in $c.Areas) { $a.State | Should -Be 'Partial' -Because $a.Name }
        $sec = & $script:AreaOf $c 'Security'
        $sec.Ran | Should -Be 1; $sec.Total | Should -Be 2
        $sec.Text | Should -Match '6 template patterns checked \(ESC1, ESC2, ESC3, ESC4, ESC9, ESC13\)'
        $sec.Text | Should -Match 'the CAs'' own template lists not read \(the CA hosts turned down this account\)'
        $sec.Text | Should -Match 'not covered by this tool: AD object permissions \(ESC5\)'
        @($sec.Beyond).Count | Should -Be 4   # FIX-1 (A5-12): ESC10/12 and ESC14/15 are listed as not covered too; FIX-2 B1: plus the Windows audit policy on the CA hosts
        # FINISH-1 B2 (AUDIT-6A A6A-04): the CA-side settings line is with the area that scores those findings, "CA hierarchy".
        $hier = & $script:AreaOf $c 'Hierarchy'
        $hier.Text | Should -Match 'not covered by this tool: CA-side settings \(ESC6, ESC7, ESC11, ESC16\)'
        @($hier.Beyond).Count | Should -Be 1
        @($sec.Checks | Where-Object { $_.Id -eq 'security.catemplates' })[0].State | Should -Be 'Refused'
        (& $script:AreaOf $c 'Services').Short | Should -Match '^4 of 5 checks ran; CA databases not read for NDES'
        @($c.Reasons)[0] | Should -Be '2 CAs could not be read (Example Root CA, Example Issuing CA): the CA hosts turned down this account'
        $c.Text | Should -Match '^\d+ of \d+ checks ran\.$'
        foreach ($x in $c.Cas) { $x.Read | Should -BeFalse; $x.CrlChecked | Should -BeTrue; $x.CertChecked | Should -BeTrue }
    }

    It 'records a refused check, a check not attempted and one beyond the tool separately' {
        $f = @(& $script:FullFindings | Where-Object { $_.Category -notin @('OCSP', 'IntuneConnector') }) + @((& $script:F 'IR' 'IntuneConnector' 'Skipped' 'UNSUPPORTED'))
        $c = & $script:Cov $f (& $script:RunInfo -Skip 'True')
        $rev = & $script:AreaOf $c 'Revocation'
        @($rev.Checks | Where-Object { $_.Id -eq 'revocation.ocsp' })[0].State | Should -Be 'NotAttempted'
        @($rev.Checks | Where-Object { $_.Id -eq 'revocation.ocsp' })[0].Detail | Should -Match 'network checks were turned off'
        $svc = & $script:AreaOf $c 'Services'
        @($svc.Checks | Where-Object { $_.Id -eq 'services.intune' })[0].State | Should -Be 'Beyond'
        $svc.State | Should -Be 'Full' -Because 'a check beyond this tool is listed but does not make the area partial'
        @($c.Reasons) | Should -Contain 'network checks were turned off'
    }

    It 'treats the text "False" from results.json as false (run parameters are written as text)' {
        (& $script:Cov (& $script:FullFindings) (& $script:RunInfo -Skip 'False')).State | Should -Be 'Full'
    }

    It 'says nothing was checked when Active Directory was not read' {
        $inv = & $script:Inv; $inv.AdRead = $false; $inv.AdReadIssue = 'Unreachable'
        $c = & $script:Cov @() (& $script:RunInfo) $inv
        $c.State | Should -Be 'NotChecked'
        foreach ($a in $c.Areas) { $a.State | Should -Be 'NotChecked' }
        @($c.Reasons) | Should -Be @('Active Directory could not be read')
    }

    It 'is written to results.json by the engine and rebuilt for a results file written before it existed' {
        $dir = Join-Path $TestDrive 'cov'; [void](New-Item -ItemType Directory -Path $dir -Force)
        $p = Join-Path $dir 'results.json'
        InModuleScope MspkiHealthCheck -Parameters @{ P = $p; F = @(& $script:LabFindings); R = (& $script:RunInfo); I = (& $script:Inv) } {
            param($P, $F, $R, $I)
            Set-MspkiOutputFolder -Path (Split-Path -Parent $P)
            [void](Export-MspkiJson -Path $P -RunInfo $R -Inventory $I -Findings $F -ExitCode 6)
        }
        $doc = Read-MspkiResultsJson -Path $p
        $doc.Coverage | Should -Not -BeNullOrEmpty
        $doc.Coverage.State | Should -Be 'Partial'
        @($doc.Coverage.Areas).Count | Should -Be 6
        # The same document without the field (an older file) gets the same model from the adapter.
        $old = $doc.PSObject.Copy(); $old.PSObject.Properties.Remove('Coverage')
        $a = ConvertFrom-MspkiResultsDocument -Document $old
        $a.Coverage.State | Should -Be 'Partial'
        (& $script:AreaOf $a.Coverage 'Security').Text | Should -Be (& $script:AreaOf $doc.Coverage 'Security').Text
    }
}

Describe 'Item 1: the window and the summary show the coverage' {
    It 'puts each area''s coverage on its score row and the overall coverage under the score' {
        $f = & $script:LabFindings
        $c = & $script:Cov $f
        $s = Get-MspkiGuiHealthScore -Findings $f -Coverage $c
        $sec = @($s.Areas | Where-Object { $_.Key -eq 'Security' })[0]
        $sec.CoverageShort | Should -Match '^1 of 2 checks ran; the CAs'' own template lists not read'
        $sec.AccessibleName | Should -Match '1 of 2 checks ran'
        Get-MspkiGuiScoreReasonLine -Score $s | Should -Match ('{0} of {1} checks ran\.' -f $c.ChecksRan, $c.ChecksTotal)
    }

    It 'names the unread CAs in the headline from the coverage facts, and what was still checked' {
        $f = & $script:LabFindings
        $c = & $script:Cov $f
        $a = [pscustomobject]@{ Total = 1; Items = @([pscustomobject]@{ Title = 'NDES on ndes01 is failing' }) }
        $h = Get-MspkiGuiHeadline -Actions $a -Score (Get-MspkiGuiHealthScore -Findings $f -Coverage $c) -Coverage $c
        $h | Should -Match '2 CAs could not be read \(Example Root CA, Example Issuing CA\): the CA hosts turned down this account\.'
        $h | Should -Match 'Their CRLs and their CA certificates were checked where they publish them\. Their own settings were not checked\.'
    }

    It 'lists every check that did not fully run, by area, and what this tool does not cover, in the executive summary' {
        $f = & $script:LabFindings
        $c = & $script:Cov $f
        $s = Get-MspkiGuiHealthScore -Findings $f -Coverage $c
        $html = ConvertTo-MspkiGuiExecutiveSummaryHtml -Score $s -Findings $f -RunCoverage $c
        $html | Should -Match 'Coverage: \d+ of \d+ checks ran\.'
        $html | Should -Match '2 CAs could not be read \(Example Root CA, Example Issuing CA\): the CA hosts turned down this account\. So these were not checked: [^<]*which templates each CA really offers'
        $gapPart = $html.Substring($html.IndexOf('<h2>What this run did not check</h2>'))
        ([regex]::Matches($gapPart, 'turned down this account')).Count | Should -Be 1 -Because 'the reason is said once, not once per check'
        $html | Should -Match '<h2>Not covered by this tool</h2>'
        $html | Should -Match '<li><b>CA-side settings \(ESC6, ESC7, ESC11, ESC16\)</b><span class="bt">'
        $html | Should -Match 'CRL numbers compared with what each CA itself reports' -Because 'an acronym keeps its capitals ("cRL" was printed in the lab run)'
        $html | Should -Not -MatchExactly 'cRL|nDES'
        $html | Should -Match 'Not checked: the CAs'' own template lists not read|Not checked: the CAs&#39; own template lists not read' -Because 'the detail already counts the checks, so the coverage line does not repeat it'
        # One printed page (J6): on paper the causes, the long "not covered" texts and the repeated counts are left out.
        $html | Should -Match '@media print\{[^}]*\}*[^@]*\.cause,\.bt,\.hero p\.muted\{display:none\}'
    }
}
