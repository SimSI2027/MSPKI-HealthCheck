# Batch 2 item 4: the headline, the Timeline, the Findings filter and the executive summary come from the same coverage facts. The round-0
# contradiction (the headline said an unread CA's CRLs were not checked while the Timeline showed them checked) cannot come back: every
# statement the headline makes about a CA is checked against the coverage model and the Timeline's rows. Demo world results (fictional).

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    foreach ($f in 'GuiModel.ps1', 'GuiView.ps1', 'GuiEntity.ps1', 'GuiMission.ps1', 'GuiLifecycle.ps1', 'GuiSummary.ps1') { . (Join-Path $script:RepoRoot ('src\Gui\' + $f)) }
    $script:Load = {
        param([string[]]$MarkUnread = @())
        $d = Read-MspkiGuiResults -Path (Join-Path $script:RepoRoot 'demo\world\alcyone-mixed-results.json')
        # Optionally make a CA unread the way the engine records it: a refused CA:GetCAProperty finding and PropertiesRead false.
        foreach ($name in $MarkUnread) {
            $d.Findings = @($d.Findings) + @([pscustomobject]@{ Id = 'U-' + $name; Category = 'CA'; Status = 'Skipped'; StatusCode = 'PERMISSION_DENIED'; Severity = 'None'; Target = $name
                    Message = 'The CA host turned down this account.'; Sources = @('AD:EnrollmentServices', 'CA:GetCAProperty'); Confidence = 'Inferred'; EntityIds = @(); Evidence = @(); Notes = '' })
            foreach ($e in @($d.Graph.Entities)) { if ([string]$e.Type -eq 'CA' -and [string]$e.Name -eq $name) { $e.Properties.PropertiesRead = $false } }
        }
        if ($null -ne $d.PSObject.Properties['Coverage']) { $d.Coverage = $null }
        $cov = Get-MspkiGuiCoverageOf -Data $d
        $ix = New-MspkiGuiGraphIndex -Graph $d.Graph -Findings $d.Findings
        $st = @{}; foreach ($f in $d.Findings) { $st[[string]$f.Id] = [string]$f.Status }
        $m = Get-MspkiGuiLifecycleModel -Index $ix -FindingStatus $st -Now (ConvertTo-MspkiGuiDateTime -Value $d.RunInfo.StartedUtc) -RunInfo $d.RunInfo -Coverage $cov
        [pscustomobject]@{ Data = $d; Coverage = $cov; Model = $m; Headline = (Get-MspkiGuiCoverageHeadlinePart -Coverage $cov) }
    }
    # Every claim the headline makes about each unread CA, checked against the coverage facts and the Timeline.
    $script:AssertSame = {
        param($r)
        $unread = @($r.Coverage.Cas | Where-Object { -not (ConvertTo-MspkiGuiFlag $_.Read) })
        foreach ($ca in $r.Coverage.Cas) {
            $gp = @($r.Model.Groups | Where-Object { [string]$_.Name -eq [string]$ca.Name })[0]
            $gp | Should -Not -BeNullOrEmpty -Because ('the Timeline has a group for ' + $ca.Name)
            $gp.Unread | Should -Be (-not (ConvertTo-MspkiGuiFlag $ca.Read)) -Because ('Timeline and coverage agree whether {0} was read' -f $ca.Name)
            (@($gp.Crls).Count -gt 0) | Should -Be (ConvertTo-MspkiGuiFlag $ca.CrlChecked) -Because ('Timeline and coverage agree whether the CRLs of {0} were checked' -f $ca.Name)
        }
        if ($unread.Count -eq 0) { $r.Headline | Should -Be ''; return }
        foreach ($ca in $unread) {
            $r.Headline | Should -Match ([regex]::Escape([string]$ca.Name))
            $saysNoCrl = ($r.Headline -match ('no CRL of [^.;]*' + [regex]::Escape([string]$ca.Name)))
            $saysNoCrl | Should -Be (-not (ConvertTo-MspkiGuiFlag $ca.CrlChecked)) -Because ('the headline says "no CRL" for {0} only when none was checked' -f $ca.Name)
            $gp = @($r.Model.Groups | Where-Object { [string]$_.Name -eq [string]$ca.Name })[0]
            if ($saysNoCrl) { $gp.CrlSummary | Should -Be 'CRLs not checked' } else { $gp.CrlSummary | Should -Not -Match 'not checked|not read' }
        }
        if (@($unread | Where-Object { ConvertTo-MspkiGuiFlag $_.CrlChecked }).Count -gt 0) { $r.Headline | Should -Match 'CRLs[^.]* were checked where' }
        else { $r.Headline | Should -Not -Match 'CRLs[^.]* were checked' }
        $r.Headline | Should -Not -Match 'CRLs and certificates were not checked'
    }
}

Describe 'Item 4: headline, Timeline and summary state the same coverage facts' {
    It 'agree for a CA that could not be read and whose CRLs were not found' {
        $r = & $script:Load
        @($r.Coverage.Cas | Where-Object { -not $_.Read }).Count | Should -Be 1
        & $script:AssertSame $r
        $r.Headline | Should -Match 'no CRL of Alcyone Zenith Issuing CA was found to check'
    }

    It 'agree for a CA that could not be read but whose CRLs were checked where it publishes them (the round-0 contradiction)' {
        $r = & $script:Load @('Alcyone Meridian Issuing CA')
        $m = @($r.Coverage.Cas | Where-Object { $_.Name -eq 'Alcyone Meridian Issuing CA' })[0]
        $m.Read | Should -BeFalse
        $m.CrlChecked | Should -BeTrue
        & $script:AssertSame $r
        $gp = @($r.Model.Groups | Where-Object { $_.Name -eq 'Alcyone Meridian Issuing CA' })[0]
        $gp.CrlSummary | Should -Match '^Base CRL: '
    }

    It 'gives the reason the coverage model gives, on the Timeline note of a CA without CRLs' {
        $r = & $script:Load
        $gp = @($r.Model.Groups | Where-Object { $_.Name -eq 'Alcyone Zenith Issuing CA' })[0]
        $items = Get-MspkiGuiTimelineItemList -Model $r.Model -View Crls -Range (Get-MspkiGuiTimelineRange -Rows @() -Now $r.Model.Now -SpanDays 30 -MinDays 2 -FocusDays 31) -Copies $false
        $note = @($items | Where-Object { [string]$_.Kind -eq 'Note' -and [string]$_.Group -eq [string]$gp.Key })[0]
        $note | Should -Not -BeNullOrEmpty
        $note.Tip | Should -Match 'the CA host turned down this account'
        $note.Tip | Should -Match 'its CRLs were not checked'
    }

    It 'names the same gaps in the executive summary as the coverage model' {
        $r = & $script:Load
        $f = @($r.Data.Findings)
        $s = Get-MspkiGuiHealthScore -Findings $f -Coverage $r.Coverage
        $html = ConvertTo-MspkiGuiExecutiveSummaryHtml -Score $s -Findings $f -RunCoverage $r.Coverage -Headline ('1 action needs attention. Most urgent: x.' + $r.Headline)
        foreach ($a in @($r.Coverage.Areas)) {
            foreach ($c in @($a.Checks | Where-Object { $_.State -in @('Partial', 'Refused', 'NotAttempted') })) {
                $w = ([string]$c.What).Substring(0, 1).ToLowerInvariant() + ([string]$c.What).Substring(1)
                $html | Should -Match ('(' + [regex]::Escape((ConvertTo-MspkiGuiHtmlText ('{0}: {1}' -f $a.Name, $c.Detail))) + '|' + [regex]::Escape((ConvertTo-MspkiGuiHtmlText $w)) + ')')
            }
        }
    }

    It 'shows the area''s coverage next to the area filter on the Findings page' {
        $r = & $script:Load
        $s = Get-MspkiGuiHealthScore -Findings @($r.Data.Findings) -Coverage $r.Coverage
        $t = Get-MspkiGuiAreaFilterText -AreaKey 'Security' -Score $s
        $t | Should -Match '^area: Enrollment security \('
        $t | Should -Match ([regex]::Escape([string](@($r.Coverage.Areas | Where-Object { $_.Key -eq 'Security' })[0].Short)))
    }

    It 'never shows "CRL not ..." on a CA card while the coverage says its CRLs were checked' {
        $r = & $script:Load @('Alcyone Meridian Issuing CA')
        foreach ($ca in @($r.Data.Inventory.EnterpriseCAs)) {
            $ca.Properties = $null
            $card = Get-MspkiGuiCaCard -CA $ca -Findings @($r.Data.Findings) -Inventory $r.Data.Inventory -RunInfo $r.Data.RunInfo
            $fact = @($r.Coverage.Cas | Where-Object { $_.Name -eq [string]$ca.Name })[0]
            if (ConvertTo-MspkiGuiFlag $fact.CrlChecked) { $card.CrlPill.Text | Should -Not -Match 'not (read|checked)' -Because $ca.Name }
            else { $card.CrlPill.Text | Should -Match 'not checked' -Because $ca.Name }
        }
    }
}
