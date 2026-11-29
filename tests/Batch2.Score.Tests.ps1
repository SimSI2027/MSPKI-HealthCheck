# Batch 2 item 2 (B-5): score and band honesty. The band is never "Healthy" when an area was not fully checked or when anything fails; an
# area that was not fully checked never shows 100 or "All checks passed". Every combination of coverage (full, partial, stopped run,
# Active Directory not read) and problems (none, a warning, a failure, critical failures) is tested. example.test only.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    . (Join-Path $PSScriptRoot 'Batch2Fixture.ps1')
    Import-Module $script:ModulePath -Force
    $gui = Join-Path $script:RepoRoot 'src\Gui'
    foreach ($f in @('GuiModel.ps1', 'GuiView.ps1', 'GuiEntity.ps1', 'GuiMap.ps1', 'GuiMission.ps1', 'GuiSummary.ps1')) { . (Join-Path $gui $f) }
    $script:Case = {
        param([string]$Coverage, [string]$Problem)
        $base = $(if ($Coverage -eq 'Partial') { @(& $script:LabFindings) } else { @(& $script:FullFindings) })
        $extra = switch ($Problem) {
            'Warning' { @((& $script:F 'PW' 'AIA' 'Warning' 'CONFIG_RISK')) }
            'Fail' { @((& $script:F 'PF' 'NDES' 'Fail' 'SERVICE_FAILING')) }
            'Critical' { @(foreach ($c in @('CRL', 'AIA', 'Hierarchy')) { foreach ($i in 1, 2) { & $script:F ('K{0}{1}' -f $c, $i) $c 'Critical' 'EXPIRED' -Sev 'High' } }) }
            default { @() }
        }
        $f = @($base) + @($extra)
        $ri = & $script:RunInfo -Completed ($Coverage -ne 'Stopped')
        $c = & $script:Cov $f $ri
        $s = Get-MspkiGuiHealthScore -Findings $f -Completed ($Coverage -ne 'Stopped') -Coverage $c
        [pscustomobject]@{ Findings = $f; Coverage = $c; Score = $s }
    }
}

Describe 'Item 2: the band, for every combination of coverage and problems' {
    It 'is <Band> for coverage <Coverage> with <Problem>' -ForEach @(
        @{ Coverage = 'Full'; Problem = 'None'; Band = 'Healthy' }
        @{ Coverage = 'Full'; Problem = 'Warning'; Band = 'Healthy' }
        @{ Coverage = 'Full'; Problem = 'Fail'; Band = 'Needs attention' }
        @{ Coverage = 'Full'; Problem = 'Critical'; Band = 'At risk' }
        @{ Coverage = 'Partial'; Problem = 'None'; Band = 'Partial' }
        @{ Coverage = 'Partial'; Problem = 'Warning'; Band = 'Partial' }
        @{ Coverage = 'Partial'; Problem = 'Fail'; Band = 'Needs attention' }
        @{ Coverage = 'Partial'; Problem = 'Critical'; Band = 'At risk' }
        @{ Coverage = 'Stopped'; Problem = 'None'; Band = 'Partial' }
        @{ Coverage = 'Stopped'; Problem = 'Warning'; Band = 'Partial' }
        @{ Coverage = 'Stopped'; Problem = 'Fail'; Band = 'Needs attention' }
    ) {
        $r = & $script:Case $Coverage $Problem
        $r.Score.HasScore | Should -BeTrue
        $r.Score.Band | Should -Be $Band
        if ($Band -ne 'Healthy') { $r.Score.Band | Should -Not -Be 'Healthy' }
        if ($Band -eq 'Partial') {
            $r.Score.Tone | Should -Be 'Admin'
            $r.Score.BandReason | Should -Match '^Partial: not enough was checked to call it healthy\. '
            $r.Score.BandReason | Should -Match ([regex]::Escape(([string]@($r.Coverage.Reasons)[0]).Substring(0, 1).ToUpperInvariant() + ([string]@($r.Coverage.Reasons)[0]).Substring(1)))
            $r.Score.Quiet | Should -BeFalse
        }
        if ($Problem -eq 'Fail' -and [int]$r.Score.Overall -ge 90) { $r.Score.BandReason | Should -Match 'fails' }
        # The headline and the printed summary say the same.
        $a = Get-MspkiGuiNextAction -Findings $r.Findings
        $h = Get-MspkiGuiHeadline -Actions $a -Score $r.Score -Coverage $r.Coverage -Completed ($Coverage -ne 'Stopped')
        if ($Band -ne 'Healthy') { $h | Should -Not -Match 'Everything checked is healthy' }
        else { if ($a.Total -eq 0) { $h | Should -Be 'Everything checked is healthy.' } }
        $html = ConvertTo-MspkiGuiExecutiveSummaryHtml -Score $r.Score -Actions $a -Findings $r.Findings -RunCoverage $r.Coverage
        $html | Should -Match ('<span class="band \w+">{0}</span>' -f [regex]::Escape($Band))
    }

    It 'has no score and no band when Active Directory was not read' {
        $inv = & $script:Inv; $inv.AdRead = $false
        $c = & $script:Cov @() (& $script:RunInfo) $inv
        $s = Get-MspkiGuiHealthScore -Findings @() -AdRead $false -HasCa $false -Coverage $c
        $s.HasScore | Should -BeFalse
        $s.Band | Should -Be ''
    }

    It 'keeps the old bands for callers that pass no coverage, except that a failure is never Healthy' {
        $f = @(& $script:FullFindings) + @((& $script:F 'PF' 'NDES' 'Fail' 'SERVICE_FAILING'))
        (Get-MspkiGuiHealthScore -Findings $f).Band | Should -Be 'Needs attention'
        (Get-MspkiGuiHealthScore -Findings @(& $script:FullFindings)).Band | Should -Be 'Healthy'
    }

    It 'never says "Healthy" in the status bar while the band says "Partial"' {
        $f = & $script:LabFindings
        $s = Get-MspkiGuiSummary -RunInfo (& $script:RunInfo) -Inventory (& $script:Inv) -Findings $f
        $s.Health.Title | Should -Not -Be 'Healthy'
        $s.Health.Title | Should -Be 'Partly checked'
        $full = Get-MspkiGuiSummary -RunInfo (& $script:RunInfo) -Inventory (& $script:Inv) -Findings @(& $script:FullFindings)
        $full.Health.Title | Should -Be 'Healthy'
    }
}

Describe 'Item 2: an area that was not fully checked never shows 100 or "All checks passed"' {
    It 'says "No problems found in what was checked (X of Y checks)" for every partly checked area without problems' {
        $r = & $script:Case 'Partial' 'None'
        foreach ($a in $r.Score.Areas) {
            $ca = & $script:AreaOf $r.Coverage $a.Key
            $a.ScoreText | Should -Not -Be '100' -Because $a.Name
            $a.Detail | Should -Not -Match 'All checks passed' -Because $a.Name
            $a.Detail | Should -Be ('No problems found in what was checked ({0} of {1} checks)' -f $ca.Ran, $ca.Total) -Because $a.Name
            $a.Tone | Should -Be 'Admin' -Because $a.Name
            $a.Partial | Should -BeTrue -Because $a.Name
            [int]$a.BarValue | Should -Be ([int][math]::Round(100.0 * $ca.Ran / $ca.Total)) -Because 'the bar shows how much was checked'
            $a.AccessibleName | Should -Match 'partly checked' -Because $a.Name
        }
    }

    It 'names the problems and the coverage for a partly checked area with a warning, and never shows 100' {
        $r = & $script:Case 'Partial' 'Warning'
        $pub = @($r.Score.Areas | Where-Object { $_.Key -eq 'Publication' })[0]
        $pub.Detail | Should -Be '1 warning; 2 of 3 checks ran'
        [int]$pub.ScoreText | Should -BeLessThan 100
    }

    It 'shows 100 and "All checks passed" only for an area whose every check ran' {
        $r = & $script:Case 'Full' 'None'
        foreach ($a in $r.Score.Areas) { $a.ScoreText | Should -Be '100'; $a.Detail | Should -Be 'All checks passed'; $a.Partial | Should -BeFalse }
    }

    It 'never shows 100 for any area of the round-0 lab shape (both CAs refused, NDES failing)' {
        $r = & $script:Case 'Partial' 'Fail'
        foreach ($a in $r.Score.Areas) { $a.ScoreText | Should -Not -Be '100' -Because $a.Name; $a.Detail | Should -Not -Match 'All checks passed' -Because $a.Name }
        $r.Score.Band | Should -Not -Be 'Healthy'
    }

    It 'prints the same area words in the executive summary' {
        $r = & $script:Case 'Partial' 'None'
        $html = ConvertTo-MspkiGuiExecutiveSummaryHtml -Score $r.Score -Findings $r.Findings -RunCoverage $r.Coverage
        $html | Should -Not -Match 'All checks passed'
        $html | Should -Match 'No problems found in what was checked \(1 of 2 checks\)'
        $html | Should -Not -Match '<td class="num">100</td>'
        $html | Should -Match 'Partial: not enough was checked to call it healthy'
    }
}
