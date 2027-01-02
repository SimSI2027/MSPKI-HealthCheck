# Mission-control Overview: the health score, the "What to do next" actions and the discovery map model with its layout.
# Pure functions (no WPF types), so they are tested without a window. The score formula is docs/GUI-EXPERIENCE.md section 6;
# change both together. The map model only uses the results graph and the findings: nothing is invented.

$script:MspkiGuiScoreAreas = @(
    [pscustomobject]@{ Key = 'Hierarchy'; Name = 'CA hierarchy'; Categories = @('CA', 'Hierarchy'); Also = @{} }
    [pscustomobject]@{ Key = 'Revocation'; Name = 'Revocation'; Categories = @('CRL', 'CDP', 'OCSP'); Also = @{} }
    [pscustomobject]@{ Key = 'Publication'; Name = 'Publication'; Categories = @('AIA', 'Identity'); Also = @{} }
    [pscustomobject]@{ Key = 'Security'; Name = 'Enrollment security'; Categories = @('Template'); Also = @{} }
    # FINISH-1 B2 (AUDIT-6A A6A-09): an enrolment that failed on this computer is evidence about the enrolment services, so it is
    # scored and listed with them. Everything else this computer holds (its stores, its own certificates) stays outside the score.
    [pscustomobject]@{ Key = 'Services'; Name = 'Enrollment services'; Categories = @('WebEnrollment', 'CES', 'CEP', 'NDES', 'IntuneConnector'); Also = @{ LocalEvidence = @('ENROLLMENT_FAIL') } }
    [pscustomobject]@{ Key = 'Directory'; Name = 'Directory'; Categories = @('ADContainer', 'ADDependency', 'StaleRef'); Also = @{} }
)
$script:MspkiGuiScoreHalfLife = 40.0

# The discovery map model, its column order, layout, views and zoom arithmetic (GX6).
. (Join-Path $PSScriptRoot 'GuiMap.ps1')

function Get-MspkiGuiScoreAreaList {
    <#
    .SYNOPSIS
    The score areas in display order: Key, Name and the finding categories each one covers.
    #>
    [CmdletBinding()]
    param()
    return @($script:MspkiGuiScoreAreas)
}

function Test-MspkiGuiAreaMember {
    <#
    .SYNOPSIS
    Whether a finding belongs to a score area: by its category, or by its category and status code for the few findings an area takes
    from another category (the area's Also table). The one rule for the score, "What to do next" and the Findings filter. Pure.
    #>
    [CmdletBinding()]
    param($Area, [AllowEmptyString()][string]$Category = '', [AllowEmptyString()][string]$StatusCode = '')
    if ($null -eq $Area) { return $false }
    if (@($Area.Categories) -contains $Category) { return $true }
    if ($null -eq $Area.PSObject.Properties['Also'] -or -not ($Area.Also -is [hashtable]) -or -not $Area.Also.ContainsKey($Category)) { return $false }
    return (@($Area.Also[$Category]) -contains $StatusCode)
}

function Get-MspkiGuiAreaOfFinding {
    # The score area a finding belongs to (Test-MspkiGuiAreaMember), or nothing when it is in no area.
    [CmdletBinding()]
    param([AllowEmptyString()][string]$Category = '', [AllowEmptyString()][string]$StatusCode = '')
    foreach ($a in $script:MspkiGuiScoreAreas) { if (Test-MspkiGuiAreaMember -Area $a -Category $Category -StatusCode $StatusCode) { return $a } }
    return $null
}

function Get-MspkiGuiServiceSummaryText {
    <#
    .SYNOPSIS
    The line under the title of the PKI services page. FINISH-1 B2 (AUDIT-6A A6A-09): enrolments that failed on this computer are
    named here, so the page never reads "no service has a finding" beside them. Pure.
    #>
    [CmdletBinding()]
    param([int]$Found = 0, [int]$Total = 0, [int]$WithNotes = 0, [int]$EnrollmentProblems = 0)
    $dot = ' ' + [string][char]0x00B7 + ' '
    $t = '{0} of {1} service types confirmed in this run{2}{3}' -f $Found, $Total, $dot, $(if ($WithNotes -gt 0) { '{0} with findings that need attention' -f $WithNotes } else { 'no service has a finding that needs attention' })
    if ($EnrollmentProblems -gt 0) { $t += '{0}this computer reported {1} enrollment problem{2} (listed in Findings)' -f $dot, $EnrollmentProblems, $(if ($EnrollmentProblems -eq 1) { '' } else { 's' }) }
    return ($t + '.')
}

function Test-MspkiGuiWatchListResult {
    <#
    .SYNOPSIS
    Owner decision D41 (FIX-12): a watch-list result, a finding whose only sources are the user's list of addresses and the TLS handshake
    made for it (the engine's Test-MspkiWatchListFinding, the same rule). It keeps its status in Findings and on the watch-list, but it
    is not scored: listing a web site of your own never makes the PKI look less healthy. Pure.
    #>
    [CmdletBinding()]
    [OutputType([bool])]
    param($Finding)
    if ($null -eq $Finding) { return $false }
    $src = @(@($Finding.Sources) | Where-Object { $_ } | ForEach-Object { [string]$_ })
    if ($src -notcontains 'User:WatchAddress') { return $false }
    return (@($src | Where-Object { $_ -notin @('User:WatchAddress', 'TLS:Handshake') }).Count -eq 0)
}

function Get-MspkiGuiFindingPenalty {
    <#
    .SYNOPSIS
    Score points one finding costs: Critical 35, Fail 20, Warning 6, anything else 0; High severity x1.4, Low x0.6.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Finding)
    $base = 0.0
    switch ([string]$Finding.Status) { 'Critical' { $base = 35.0 } 'Fail' { $base = 20.0 } 'Warning' { $base = 6.0 } }
    $mult = 1.0
    switch ([string]$Finding.Severity) { 'High' { $mult = 1.4 } 'Low' { $mult = 0.6 } }
    return ($base * $mult)
}

function Get-MspkiGuiScoreBand {
    <#
    .SYNOPSIS
    Band, tone and icon of a score: 90-100 Healthy, 60-89 Needs attention, 0-59 At risk.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][int]$Score)
    if ($Score -ge 90) { return [pscustomobject]@{ Band = 'Healthy'; Tone = 'Good'; Glyph = [string][char]0xE73E } }
    if ($Score -ge 60) { return [pscustomobject]@{ Band = 'Needs attention'; Tone = 'Warn'; Glyph = [string][char]0xE7BA } }
    return [pscustomobject]@{ Band = 'At risk'; Tone = 'Bad'; Glyph = [string][char]0xEA39 }
}

function Get-MspkiGuiHealthScore {
    <#
    .SYNOPSIS
    The overall health score and one score per area, built only from the findings (docs/GUI-EXPERIENCE.md section 6).

    .DESCRIPTION
    Area score = round(100 x 0.5 ^ (penalties / 40)). Overall = the mean of the areas that have findings, capped at the worst area + 30.
    Error and Skipped findings cost nothing but mark the area "partial" (not checked). Run and LocalEvidence findings are not scored,
    except an enrolment that failed on this computer, which counts in "Enrollment services" (Test-MspkiGuiAreaMember).
    With no Enterprise CA there is no score (HasScore = $false) and Reason says why; -AdRead $false (Test-MspkiGuiAdRead) says that no
    domain controller answered, so the CAs were never looked for.
    #>
    [CmdletBinding()]
    param(
        [AllowEmptyCollection()][object[]]$Findings = @(),
        [bool]$Completed = $true,
        [bool]$HasCa = $true,
        [string]$AdIssue = '',
        [bool]$AdRead = $true,
        $Coverage = $null
    )
    # FIX-12 (owner decision D41, VERIFY-2 V2-04): watch-list results keep their own status and never change the score.
    $all = @($Findings | Where-Object { $null -ne $_ -and -not (Test-MspkiGuiWatchListResult -Finding $_) })
    $areas = New-Object System.Collections.ArrayList
    foreach ($a in $script:MspkiGuiScoreAreas) {
        $mine = @($all | Where-Object { Test-MspkiGuiAreaMember -Area $a -Category ([string]$_.Category) -StatusCode ([string]$_.StatusCode) })
        $pen = 0.0; $fail = 0; $warn = 0; $skip = 0; $expected = 0
        foreach ($f in $mine) {
            $pen += (Get-MspkiGuiFindingPenalty -Finding $f)
            switch ([string]$f.Status) { 'Critical' { $fail++ } 'Fail' { $fail++ } 'Warning' { $warn++ } 'Error' { $skip++ } 'Skipped' { $skip++ } }
            if (Test-MspkiGuiExpectedGap -Finding $f) { $expected++ }
        }
        $score = $null; $tone = 'Neutral'; $glyph = [string][char]0xE738; $detail = 'Nothing found to check'
        # F-01: an area that is not scored says why, and how many findings it still holds.
        $held = $(if ($mine.Count -gt 0) { ' ({0} listed in Findings)' -f (Format-MspkiGuiCount -Count $mine.Count -Singular 'finding') } else { '' })
        if (-not $AdRead) { $detail = 'Not scored: Active Directory was not read' + $held }
        elseif (-not $HasCa) { $detail = 'Not scored: no CA was found' + $held }
        elseif ($mine.Count -gt 0) {
            $score = [int][math]::Round(100.0 * [math]::Pow(0.5, $pen / $script:MspkiGuiScoreHalfLife))
            $b = Get-MspkiGuiScoreBand -Score $score
            $tone = $b.Tone; $glyph = $b.Glyph
            $parts = @()
            if ($fail -gt 0) { $parts += (Format-MspkiGuiCount -Count $fail -Singular 'failure') }
            if ($warn -gt 0) { $parts += (Format-MspkiGuiCount -Count $warn -Singular 'warning') }
            # GUI-8 (D69): the exact right each unread check needs, in its finding's own words.
            if ($skip -gt 0 -and $expected -eq $skip) { $parts += ('{0} not checked ({1})' -f $skip, (Get-MspkiGuiGapNeedText -Findings @($mine | Where-Object { Test-MspkiGuiExpectedGap -Finding $_ }))) }
            elseif ($skip -gt 0) { $parts += ('{0} not checked' -f $skip) }
            # F-06: "All checks passed" only when every check of the area ran; a stopped run never claims it.
            $detail = $(if ($parts.Count -gt 0) { $parts -join ', ' } elseif ($Completed) { 'All checks passed' } else { 'No problem in what was checked' })
            if (-not $Completed) { $detail += '; partial: the run stopped before all checks ran' }
        }
        # Batch 2 item 2 (B-5): with the run's coverage model, an area whose checks did not all run never claims 100 or "All checks passed".
        # It says what it found in what was checked and how much that was; without problems its bar shows the share of checks that ran,
        # in the "could not check" colour, and its number is the word "partial".
        $cov = $null
        if ($null -ne $Coverage) { $cov = @($Coverage.Areas | Where-Object { $null -ne $_ -and [string]$_.Key -eq $a.Key })[0] }
        $bar = $score; $scoreText = $(if ($null -eq $score) { [string][char]0x2014 } else { [string]$score }); $covPartial = $false
        if ($null -ne $cov -and [string]$cov.State -eq 'Full' -and $null -ne $score -and $fail + $warn -eq 0) { $detail = 'All checks passed' }
        if ($null -ne $cov -and $null -ne $score -and [string]$cov.State -in @('Partial', 'NotChecked')) {
            $covPartial = $true
            $probs = @()
            if ($fail -gt 0) { $probs += (Format-MspkiGuiCount -Count $fail -Singular 'failure') }
            if ($warn -gt 0) { $probs += (Format-MspkiGuiCount -Count $warn -Singular 'warning') }
            if ($probs.Count -gt 0) { $detail = '{0}; {1} of {2} checks ran' -f ($probs -join ', '), [int]$cov.Ran, [int]$cov.Total }
            else {
                $detail = 'No problems found in what was checked ({0} of {1} checks)' -f [int]$cov.Ran, [int]$cov.Total
                $tone = 'Admin'; $glyph = [string][char]0xE72E; $scoreText = 'partial'
                $bar = $(if ([int]$cov.Total -gt 0) { [int][math]::Round(100.0 * [int]$cov.Ran / [int]$cov.Total) } else { 0 })
            }
            if ($scoreText -eq '100') { $scoreText = 'partial' }
        }
        # AUDIT-5 A5-30: a green tick means "all good". An area with a warning or a failure, or one whose checks did not all run, never shows
        # it: the mark before its name is then the warning triangle (the bar still shows the score).
        $glyphTone = $tone
        if ($glyph -eq [string][char]0xE73E -and (($fail + $warn) -gt 0 -or $covPartial)) { $glyph = [string][char]0xE7BA; $glyphTone = 'Warn' }
        # Batch 2 item 1: what this area's checks covered, from the run's coverage model (results.json "Coverage").
        [void]$areas.Add([pscustomobject][ordered]@{
            Key = $a.Key; Name = $a.Name; Score = $score
            CoverageState = $(if ($null -ne $cov) { [string]$cov.State } else { '' }); CoverageShort = $(if ($null -ne $cov) { [string]$cov.Short } else { '' })
            CoverageText = $(if ($null -ne $cov) { [string]$cov.Text } else { '' })
            ChecksRan = $(if ($null -ne $cov) { [int]$cov.Ran } else { 0 }); ChecksTotal = $(if ($null -ne $cov) { [int]$cov.Total } else { 0 })
            ScoreText = $scoreText; BarValue = $bar; GlyphTone = $glyphTone
            Tone = $tone; Glyph = $glyph; Detail = $detail; Fail = $fail; Warn = $warn; NotChecked = $skip; ExpectedGaps = $expected; Count = $mine.Count
            Partial = $(if ($null -ne $cov) { $covPartial -or (-not $Completed -and $null -ne $score) } else { $skip -gt 0 -or (-not $Completed -and $null -ne $score) }); Tag = ('area:' + $a.Key)
            AccessibleName = ('{0}: {1}{2}' -f $a.Name, $(if ($null -eq $score) { 'not scored' } elseif ($scoreText -eq 'partial') { 'partly checked, ' + $detail } elseif ($covPartial) { '{0} of 100, partly checked, {1}' -f $score, $detail } else { '{0} of 100, {1}' -f $score, $detail }), $(if ($null -ne $cov -and [string]$cov.Short) { '. ' + [string]$cov.Short } else { '' }))
        })
    }
    $scored = @($areas | Where-Object { $null -ne $_.Score })
    $partial = (-not $Completed) -or (@($areas | Where-Object { $_.Partial }).Count -gt 0)
    $how = 'How it is scored: each area starts at 100. A failure costs 20 points, a critical finding 35 and a warning 6 (high severity x1.4, low x0.6); every 40 points halve the area''s score. The overall score is the average of the areas, at most 30 above the weakest one. Checks that could not run cost nothing but make the score partial: an area that was not fully checked never shows 100, and the band says "Partial" instead of "Healthy". Checks that only an administrator can run (the CA-side settings, the CA database) can only lower the score: when they were not read, the score reads "or lower" and names them. Anything failing makes it "Needs attention". It summarises the findings; it is not a certification.'
    $result = [ordered]@{
        HasScore = $false; Overall = $null; OverallText = [string][char]0x2014; Band = ''; Tone = 'Neutral'; Glyph = ''
        Partial = $partial; PartialText = ''; Reason = ''; Areas = @($areas); HowText = $how; HeldText = ''; HeldTip = ''; BandReason = ''
        NotChecked = 0; ExpectedGaps = 0; OnlyExpectedGaps = $false; Quiet = $false; GapNeed = ''
        # FINISH-1 B1 (D27): the administrator-only checks this run did not read, and how the number is read then ("82 or lower").
        AdminGap = $null; OrLower = $false; OverallLabel = [string][char]0x2014; OfText = 'no score'
        CoverageState = $(if ($null -ne $Coverage) { [string]$Coverage.State } else { '' }); CoverageText = $(if ($null -ne $Coverage) { [string]$Coverage.Text } else { '' })
        CoverageReasons = $(if ($null -ne $Coverage) { [string[]]@($Coverage.Reasons) } else { [string[]]@() })
    }
    if (-not $AdRead) { $result.Reason = '{0}, so the CAs were not checked and there is nothing to score.' -f (Get-MspkiGuiAdNotReadReason -Issue $AdIssue).Why }
    elseif (-not $HasCa) { $result.Reason = 'No Enterprise CA was found, so there is nothing to score.' }
    elseif ($scored.Count -eq 0) { $result.Reason = 'No finding in this run can be scored.' }
    else {
        $mean = (@($scored | ForEach-Object { [double]$_.Score }) | Measure-Object -Average).Average
        $min = (@($scored | ForEach-Object { [double]$_.Score }) | Measure-Object -Minimum).Minimum
        $overall = [int][math]::Round([math]::Min($mean, $min + 30.0))
        $b = Get-MspkiGuiScoreBand -Score $overall
        $result.HasScore = $true; $result.Overall = $overall; $result.OverallText = [string]$overall
        $result.Band = $b.Band; $result.Tone = $b.Tone; $result.Glyph = $b.Glyph
        # Batch 2 item 2 (B-5): "Healthy" only when nothing fails and every check ran. A failure makes it "Needs attention"; checks that
        # did not run (an unread CA, a stopped run, a refused read) make it "Partial", with the first reason (docs/GUI-EXPERIENCE.md section 6).
        $failing = [int](@($areas | ForEach-Object { $_.Fail }) | Measure-Object -Sum).Sum
        if ($b.Band -eq 'Healthy' -and $failing -gt 0) {
            $w = Get-MspkiGuiScoreBand -Score 89
            $result.Band = $w.Band; $result.Tone = $w.Tone; $result.Glyph = $w.Glyph
            $result.BandReason = ('Needs attention: {0}, so it cannot be called healthy.' -f $(if ($failing -eq 1) { '1 check fails' } else { '{0} checks fail' -f $failing }))
        }
        elseif ($b.Band -eq 'Healthy' -and (($null -ne $Coverage -and [string]$Coverage.State -ne 'Full') -or ($null -eq $Coverage -and -not $Completed))) {
            $first = $(if ($null -ne $Coverage) { ([string]@($Coverage.Reasons)[0]).Trim().TrimEnd('.') } else { 'the run did not finish' })
            if (-not $first) { $first = 'not every check ran' }
            $result.Band = 'Partial'; $result.Tone = 'Admin'; $result.Glyph = [string][char]0xE72E
            $result.BandReason = 'Partial: not enough was checked to call it healthy. {0}{1}.' -f $first.Substring(0, 1).ToUpperInvariant(), $first.Substring(1)
        }
        # D-24: the cap is the most confusing part of the number; name the area that holds the overall down.
        if ([math]::Round($mean) -gt $overall) {
            $weak = @($scored | Sort-Object -Property @{ Expression = { [double]$_.Score } }, Name)[0]
            $result.HeldText = ('Held down by {0} ({1})' -f $weak.Name, $weak.Score)
            $result.HeldTip = ('The overall score is at most the weakest area + 30, so {0} at {1} holds it at {2} (the average of the areas is {3}).' -f $weak.Name, $weak.Score, $overall, [int][math]::Round($mean))
        }
    }
    $nc = [int](@($areas | ForEach-Object { $_.NotChecked }) | Measure-Object -Sum).Sum
    $ex = [int](@($areas | ForEach-Object { $_.ExpectedGaps }) | Measure-Object -Sum).Sum
    $result.NotChecked = $nc; $result.ExpectedGaps = $ex
    # GUI-8 (D69): what the unread checks need, named exactly (the right and the host or CA), for every line that mentions them.
    $result.GapNeed = Get-MspkiGuiGapNeedText -Findings @($all | Where-Object { Test-MspkiGuiExpectedGap -Finding $_ })
    $result.OnlyExpectedGaps = ($Completed -and $nc -gt 0 -and $ex -eq $nc)
    # F-22: a run with no score has nothing for a "partial" note to qualify; the Reason says it all.
    if ($partial -and $result.HasScore) {
        $result.PartialText = $(if (-not $Completed) { 'Partial: the run did not finish, so the score covers only what was checked.' }
                                elseif ($result.OnlyExpectedGaps) { 'Partial: {0} not checked ({1}); everything else was checked.' -f (Format-MspkiGuiCount -Count $nc -Singular 'check'), $result.GapNeed }
                                else { 'Partial: {0} could not run, so the score covers only what was checked.' -f (Format-MspkiGuiCount -Count $nc -Singular 'check') })
    }
    # F-03: healthy with nothing to do, every area checked except gaps a standard user is expected to have.
    if ($null -ne $Coverage) {
        $result.Partial = ([string]$Coverage.State -ne 'Full')
        # FIX-1 item 3.1 (A5-07): with the coverage model, the note gives its numbers (checks, not findings), so one box never
        # says "13 of 19 checks ran" and "4 checks could not run".
        if (-not $result.Partial) { $result.PartialText = '' }
        elseif ($result.HasScore -and $Completed) {
            # FIX-6 (AUDIT-6B A6B-47): checks that ran for part of the PKI are named apart (a results file written before has no count).
            $partN = $(if ($null -ne $Coverage.PSObject.Properties['ChecksPartial']) { [int]$Coverage.ChecksPartial } else { 0 })
            $result.PartialText = 'Partial: {0} of {1} checks ran{2}, so the score covers only what was checked.' -f [int]$Coverage.ChecksRan, [int]$Coverage.ChecksTotal, $(if ($partN -gt 0) { ' and {0} more ran for part of the PKI' -f $partN } else { '' })
        }
    }
    if ($result.Partial -and $result.HasScore -and -not $result.PartialText -and $null -ne $Coverage) { $result.PartialText = 'Partial: {0}' -f ([string]$Coverage.Text).Substring(0, 1).ToLowerInvariant() + ([string]$Coverage.Text).Substring(1) }
    # FINISH-1 B1 (owner decision D27; AUDIT-6B A6B-43, ruling G2): the same PKI never looks healthier to the account that saw less.
    # The administrator-only checks (CA-side settings, CA database) can only add findings to an area that is already scored, so a
    # score computed without them is an upper limit. The number is not bent; it is read as "82 or lower", with what was not read.
    $gap = $null
    # With the run's coverage model only (the window, History and the summary always pass it): its own field, or, for a results file
    # written before the field existed, the same facts from the findings.
    if ($null -ne $Coverage -and $null -ne $Coverage.PSObject.Properties['AdminOnly'] -and $null -ne $Coverage.AdminOnly) { $gap = $Coverage.AdminOnly }
    elseif ($null -ne $Coverage) { $gap = Get-MspkiAdminOnlyGap -Findings $all }
    $result.AdminGap = $gap
    if ($result.HasScore) { $result.OverallLabel = [string]$result.Overall; $result.OfText = 'out of 100' }
    if ($result.HasScore -and $null -ne $gap -and [int]$gap.NotRead -gt 0) {
        $result.OrLower = $true; $result.Partial = $true
        $result.OverallLabel = '{0} or lower' -f $result.Overall
        $result.OfText = 'or lower, out of 100'
        $lead = ([string]$result.PartialText).Trim()
        if ($lead -match '^(Partial: \d+ of \d+ checks ran( and \d+ more ran for part of the PKI)?), so the score covers only what was checked\.$') { $lead = $Matches[1] + '.' }
        if (-not $lead) { $lead = 'Partial score.' }
        $result.PartialText = '{0} {1} Those checks can only lower the score: with them it is {2} or lower.' -f $lead, [string]$gap.Text, $result.Overall
    }
    $result.Quiet = ($result.HasScore -and $result.Band -eq 'Healthy' -and [int]$result.Overall -ge 90 -and $Completed -and ($null -eq $Coverage -or [string]$Coverage.State -eq 'Full') -and
        @($areas | Where-Object { $_.Fail -gt 0 -or $_.Warn -gt 0 }).Count -eq 0 -and ($nc -eq 0 -or $result.OnlyExpectedGaps))
    return [pscustomobject]$result
}

$script:MspkiGuiPlainNoun = @{
    AIA = @('AIA address', 'AIA addresses'); CDP = @('CRL address', 'CRL addresses'); OCSP = @('OCSP responder', 'OCSP responders'); CRL = @('CRL', 'CRLs')
    CA = @('CA', 'CAs'); Hierarchy = @('CA chain', 'CA chains'); Template = @('certificate template', 'certificate templates'); ADContainer = @('AD container', 'AD containers')
    CES = @('enrollment web service', 'enrollment web services'); CEP = @('enrollment policy service', 'enrollment policy services'); NDES = @('NDES service', 'NDES services')
}

function Get-MspkiGuiAdminGapShort {
    <#
    .SYNOPSIS
    GUI-7 W-09: what was not read, for the narrow column under the score ring. One check is named in full ("the CA-side settings of 4
    CAs"). Several are named without their "of ..." part, which made an eight-line paragraph and broke a host name in the middle; the
    headline beside the ring, the tooltip and the name a screen reader hears keep the whole text. A single long host name is left out too.
    #>
    [CmdletBinding()]
    param([AllowNull()]$Gap)
    if ($null -eq $Gap) { return '' }
    $items = @(); if ($null -ne $Gap.PSObject.Properties['Items']) { $items = @($Gap.Items | Where-Object { $null -ne $_ }) }
    if ($items.Count -eq 0) { return [string]$Gap.Short }
    if ($items.Count -eq 1) {
        $text = [string]$items[0].Text
        $of = [regex]::Match($text, ' of (\S{21,})$')
        if ($of.Success) { $text = [string]$items[0].Name }
        return ('Not read: {0}.' -f $text)
    }
    return ('Not read: {0}.' -f (@($items | ForEach-Object { [string]$_.Name }) -join '; '))
}

function Get-MspkiGuiGapNeedText {
    <#
    .SYNOPSIS
    GUI-8 (owner decision D69): what a set of checks that could not run needs, in a few words: the exact right of each refused read
    with its host or CA, from the findings' own words ("needed: local Administrators on <host>; the Read permission on the CA <CA>"),
    and how many are not supported on this computer. Never the vague "more rights". Pure.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param([AllowEmptyCollection()][object[]]$Findings = @())
    $rights = New-Object 'System.Collections.Generic.List[string]'
    $unnamed = 0; $unsupported = 0
    foreach ($f in @($Findings)) {
        if ($null -eq $f) { continue }
        if ([string]$f.StatusCode -eq 'UNSUPPORTED') { $unsupported++; continue }
        $r = Get-MspkiGuiRightFromFinding -Finding $f
        if ($r) { if (-not $rights.Contains($r)) { $rights.Add($r) } } else { $unnamed++ }
    }
    $parts = @()
    if ($rights.Count -gt 0) { $parts += ('needed: ' + ($rights -join '; ')) }
    if ($unnamed -gt 0) { $parts += $(if ($rights.Count -gt 0) { '{0} more: the finding says what it needs' -f $unnamed } elseif ($unnamed -eq 1) { 'its finding says what it needs' } else { 'each finding says what it needs' }) }
    if ($unsupported -gt 0) { $parts += ('{0} not supported on this computer' -f $unsupported) }
    if ($parts.Count -eq 0) { return 'each finding says what it needs' }
    return ($parts -join '; ')
}

function Get-MspkiGuiAdminGapHeadline {
    <#
    .SYNOPSIS
    GUI-7 W-08: the end of the headline about the administrator-only checks. When every check that was not read was refused to this
    account it is the model's sentence ("2 checks were refused to this account: ..."). When one more was not read for another reason
    (the CA database reader is not installed on this computer) the headline said "2 checks" beside a score column that listed 3: it
    now counts what the score column counts and says how many of them were refused.
    #>
    [CmdletBinding()]
    param([AllowNull()]$Gap)
    if ($null -eq $Gap) { return '' }
    $tail = ''; if ($null -ne $Gap.PSObject.Properties['HeadlineTail']) { $tail = [string]$Gap.HeadlineTail }
    $items = @(); if ($null -ne $Gap.PSObject.Properties['Items']) { $items = @($Gap.Items | Where-Object { $null -ne $_ }) }
    $rights = @($items | Where-Object { [bool]$_.NeedsRights })
    if (-not $tail -or $items.Count -le $rights.Count) { return $tail }
    return ('{0} checks were not read: {1}. {2} refused to this account.' -f $items.Count, (@($items | ForEach-Object { [string]$_.Text }) -join '; '), $(if ($rights.Count -eq 1) { '1 of them was' } else { '{0} of them were' -f $rights.Count }))
}

function Get-MspkiGuiScoreReasonLine {
    <#
    .SYNOPSIS
    The line under the score ring: why there is no score, what holds the score down, and (batch 2 item 1) how much of the run's checks it
    rests on when not every check ran. One sentence each, joined. Pure.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Score, [switch]$Short)
    if (-not $Score.HasScore) { return [string]$Score.Reason }
    $parts = @()
    # -Short (GUI-2, REVIEW-GUI-1 B1): under the ring, in a narrow column, "Partial" says only that not enough was checked; which
    # check is missing is in the headline beside it, in the tooltip of this line and in the name a screen reader hears.
    $band = ''; if ($null -ne $Score.PSObject.Properties['BandReason']) { $band = [string]$Score.BandReason }
    $lead = 'Partial: not enough was checked to call it healthy.'
    if ($Short -and $band.StartsWith($lead + ' ')) { $band = $lead }
    if ($band) { $parts += $band }
    if ([string]$Score.HeldText) { $parts += [string]$Score.HeldText }
    # FINISH-1 B1 (D27): what the number rests on less: the administrator-only checks that were not read, by name.
    if ($null -ne $Score.PSObject.Properties['OrLower'] -and [bool]$Score.OrLower -and $null -ne $Score.AdminGap) { $parts += $(if ($Short) { Get-MspkiGuiAdminGapShort -Gap $Score.AdminGap } else { [string]$Score.AdminGap.Text }) }
    if ($null -ne $Score.PSObject.Properties['CoverageState'] -and [string]$Score.CoverageState -and [string]$Score.CoverageState -ne 'Full' -and [string]$Score.CoverageText) { $parts += [string]$Score.CoverageText }
    # Whole sentences: a part that another part follows ends with a full stop ("Held down by Revocation (20). Not read: ...").
    for ($i = 0; $i -lt $parts.Count - 1; $i++) { if ([string]$parts[$i] -notmatch '[.!?:;]$') { $parts[$i] = [string]$parts[$i] + '.' } }
    return ($parts -join ' ')
}

function Get-MspkiGuiAreaFilterText {
    <#
    .SYNOPSIS
    The Findings page's note for an area filter (opened from an area bar): the area's name and, from the same coverage facts as the bar,
    how much of it was checked ("area: Enrollment security (1 of 2 checks ran; ...)"). Pure.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$AreaKey, $Score = $null)
    $area = @($script:MspkiGuiScoreAreas | Where-Object { $_.Key -eq $AreaKey })[0]
    if ($null -eq $area) { return '' }
    $short = ''
    if ($null -ne $Score -and $null -ne $Score.PSObject.Properties['Areas']) {
        $sa = @($Score.Areas | Where-Object { $null -ne $_ -and [string]$_.Key -eq $AreaKey })[0]
        if ($null -ne $sa -and $null -ne $sa.PSObject.Properties['CoverageShort'] -and [string]$sa.CoverageShort) { $short = [string]$sa.CoverageShort }
    }
    if ($short) { return ('area: {0} ({1})' -f $area.Name, $short) }
    return ('area: {0}' -f $area.Name)
}

function Get-MspkiGuiPlainActionTitle {
    <#
    .SYNOPSIS
    The title of an action for findings without a knowledge topic (D-21), in plain words: "22 AIA addresses failing", "1 CRL with a warning".
    A single finding keeps its own message when no noun is known for its category.
    #>
    [CmdletBinding()]
    param([string]$Category, [string]$Status, [int]$Count = 1, [string]$Message = '')
    $noun = $script:MspkiGuiPlainNoun[$Category]
    if ($null -eq $noun) {
        if ($Count -le 1 -and $Message) { return (Get-MspkiGuiReadableName -Name $Message) }
        $noun = @(('{0} finding' -f $Category), ('{0} findings' -f $Category))
    }
    $what = $(if ($Count -eq 1) { $noun[0] } else { $noun[1] })
    $state = switch ($Status) { 'Critical' { 'critical' } 'Fail' { 'failing' } 'Error' { 'where the check failed' } default { 'with a warning' } }
    if ($Status -eq 'Warning') { return ('{0} {1} {2}' -f $Count, $what, $state) }
    return ('{0} {1} {2}' -f $Count, $what, $state)
}

# Batch 2 item 6: the four verdicts of "What to do next", their tone and icon.
$script:MspkiGuiVerdictStyle = [ordered]@{
    'Act now'             = @('Bad', 0xEA39)
    'Plan a fix'          = @('Warn', 0xE787)
    'Accept and document' = @('Neutral', 0xE73E)
    'Ask the PKI owner'   = @('Info', 0xE77B)
}

function Get-MspkiGuiActionVerdict {
    <#
    .SYNOPSIS
    The verdict of one "What to do next" action, with a one-line reason (batch 2 item 6): "Act now", "Plan a fix", "Accept and document" or
    "Ask the PKI owner". The diagnosis topic's own verdict wins (src/Knowledge, data); otherwise the worst finding's status decides: a
    failure is "Act now", a check that could not finish or a template review item is "Ask the PKI owner", any other warning "Plan a fix". Pure.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Finding, $Diagnosis = $null)
    $v = ''; $why = ''
    if ($null -ne $Diagnosis -and $null -ne $Diagnosis.PSObject.Properties['Verdict'] -and $script:MspkiGuiVerdictStyle.Contains([string]$Diagnosis.Verdict)) {
        $v = [string]$Diagnosis.Verdict; $why = [string]$Diagnosis.VerdictWhy
    }
    if (-not $v) {
        $st = [string]$Finding.Status
        if ($st -in @('Critical', 'Fail')) { $v = 'Act now'; $why = 'It is failing now, so the people or devices that depend on it are affected.' }
        elseif ($st -eq 'Error') {
            # GUI-8 (D69): when the finding names the right the check needs, the reason names it too.
            $need = Get-MspkiGuiRightFromFinding -Finding $Finding
            $v = 'Ask the PKI owner'; $why = $(if ($need) { 'This run could not finish the check. It needs {0}; the PKI owner can run it with that right.' -f $need } else { 'This run could not finish the check; its details say why. The PKI owner can run it again.' })
        }
        elseif ([string]$Finding.Category -eq 'Template' -and [string]$Finding.StatusCode -eq 'CONFIG_RISK') { $v = 'Ask the PKI owner'; $why = 'Only the PKI owner can say whether this template is meant to allow it.' }
        # FINISH-1 B2 (AUDIT-6A A6A-08): a warning whose status code records a failure (an address that did not answer, an enrolment
        # that failed, something expired or invalid) is not "nothing is failing yet".
        # FIX-7 (VERIFY-1 V1-16): so is a warning whose own message states something that fails now ("it cannot publish ...").
        elseif ([string]$Finding.StatusCode -match '_FAIL$|FAILING$|EXPIRED$|INVALID$' -or [string]$Finding.Message -match '\b(cannot|can not|fails|failed|is failing)\b') { $v = 'Plan a fix'; $why = 'Part of this already fails, without stopping the service for everyone: fix it in a planned change before it becomes an outage.' }
        else { $v = 'Plan a fix'; $why = 'Nothing is failing yet: fix it in a planned change before it causes an outage.' }
    }
    if (-not $why) { $why = 'See the walkthrough for the checks and the fix.' }
    $s = $script:MspkiGuiVerdictStyle[$v]
    return [pscustomobject][ordered]@{ Verdict = $v; Why = $why; Pill = (New-MspkiGuiPill -Text $v -Tone $s[0] -Code $s[1]) }
}

function Get-MspkiGuiNextAction {
    <#
    .SYNOPSIS
    "What to do next": the non-passing findings grouped by their diagnosis topic, most urgent first, with the top probable cause.

    .DESCRIPTION
    A group's priority: its worst status (Critical 100, Fail 80, Error 50, Warning 30) + 4 x the severity rank + 2 per finding (at most 5).
    Each action opens its worst finding (Tag). One cause is named ("Most likely") only when this run found it (owner decision D114).
    Returns Total (all actions) and Items (the first -Max).
    #>
    [CmdletBinding()]
    param([AllowEmptyCollection()][object[]]$Findings = @(), [int]$Max = 5, [bool]$AdRead = $true,
        # GUI-2 B2: the ids of the findings that are offered a fix script (Get-MspkiGuiFixMap); an action with one of them says "Fix script".
        [hashtable]$FixIds = @{})
    $weight = @{ Critical = 100; Fail = 80; Error = 50; Warning = 30 }
    # F-37: when no domain controller answered, "no DC could be found" and "a DC did not answer" are one cause, and the run observed it.
    $noDc = @('DIRECTORY_UNAVAILABLE', 'DC_NOT_FOUND')
    $groups = [ordered]@{}
    # GUI-10: how many of these findings have a cause that this run found (the engine's conclusion), counted here because every
    # diagnosis is read here anyway; "How sure" on the Overview is built from this count (Get-MspkiGuiSureLine).
    $tNeed = 0; $tFound = 0; $tUnsaid = 0
    foreach ($f in @($Findings | Where-Object { $null -ne $_ })) {
        $st = [string]$f.Status
        if (-not $weight.ContainsKey($st)) { continue }
        $d = $null
        try { $d = Get-MspkiFindingDiagnosis -Finding $f } catch { $d = $null }
        $tNeed++
        if ($null -ne $d -and $null -eq $d.PSObject.Properties['Conclusion']) { $tUnsaid++ } elseif ($null -ne $d -and [string]$d.Conclusion -in @('Known', 'SeveralSeen')) { $tFound++ }
        # D-21: a finding without a knowledge topic joins the others of its category and status ("22 AIA addresses failing"), never one action each.
        $key = $(if ($null -ne $d -and $d.Topic) { 'topic:' + $d.Topic } else { 'plain:{0}:{1}' -f [string]$f.Category, $st })
        if (-not $AdRead -and $null -ne $d -and $noDc -contains [string]$d.Topic) { $key = 'topic:DIRECTORY_UNAVAILABLE' }
        if (-not $groups.Contains($key)) { $groups[$key] = [pscustomobject]@{ Diagnosis = $d; Findings = (New-Object System.Collections.ArrayList) } }
        elseif ($null -ne $d -and [string]$d.Topic -eq 'DIRECTORY_UNAVAILABLE') { $groups[$key].Diagnosis = $d }
        [void]$groups[$key].Findings.Add($f)
    }
    $actions = foreach ($k in $groups.Keys) {
        $gr = $groups[$k]
        $worst = @($gr.Findings | Sort-Object -Property @{ Expression = { Get-MspkiGuiRank -Kind Status -Value ([string]$_.Status) }; Descending = $true },
            @{ Expression = { Get-MspkiGuiRank -Kind Severity -Value ([string]$_.Severity) }; Descending = $true }, @{ Expression = { [string]$_.Id } })[0]
        $sevRank = [math]::Max(0, (Get-MspkiGuiRank -Kind Severity -Value ([string]$worst.Severity)))
        $n = $gr.Findings.Count
        $prio = $weight[[string]$worst.Status] + 4 * $sevRank + 2 * [math]::Min($n, 5)
        $d = $gr.Diagnosis
        $title = [string]$worst.Message
        if ($null -eq $d -and $k -like 'plain:*') { $title = Get-MspkiGuiPlainActionTitle -Category ([string]$worst.Category) -Status ([string]$worst.Status) -Count $gr.Findings.Count -Message ([string]$worst.Message) }
        $cause = ''; $observed = $false
        if ($null -ne $d) {
            if ($d.Title) { $title = [string]$d.Title }
            $top = @($d.Causes)[0]
            # One cause is named only when this run found it; otherwise the row says that several fit and names the look that decides.
            $end = $(if ($null -ne $d.PSObject.Properties['Conclusion']) { [string]$d.Conclusion } else { '' })
            $look = $(if ($null -ne $d.PSObject.Properties['QuickLook']) { [string]$d.QuickLook } else { '' })
            if ($null -ne $top) { $cause = '{0}: {1}' -f $top.Likelihood, $top.Cause }
            if ($end -eq 'SeveralFit' -and $look) { $cause = 'Several causes fit. One look decides: {0}' -f $look }
            elseif ($end -eq 'SeveralSeen') { $cause = 'More than one cause was seen: {0}' -f ((@($d.Causes) | Where-Object { Test-MspkiGuiCauseSupported -Cause $_ } | ForEach-Object { [string]$_.Cause }) -join ' And: ') }
            $observed = ($null -ne $top -and (Test-MspkiGuiCauseSupported -Cause $top))
        }
        # LAB-7: the server is named, so the first line of the Overview says which one to look at.
        if ($null -ne $d -and [string]$d.Topic -eq 'PKI_HOST_SILENT') {
            $hosts = @($gr.Findings | ForEach-Object { ([string]$_.Endpoint -split '\\')[0] } | Where-Object { $_ } | Select-Object -Unique)
            if ($hosts.Count -eq 1) { $title = 'The server {0} does not answer at all' -f $hosts[0] } elseif ($hosts.Count -gt 1) { $title = '{0} servers of the PKI do not answer at all' -f $hosts.Count }
        }
        if ($title.Length -gt 110) { $title = $title.Substring(0, 107) + '...' }
        $area = Get-MspkiGuiAreaOfFinding -Category ([string]$worst.Category) -StatusCode ([string]$worst.StatusCode)
        $pill = Get-MspkiGuiFindingPill -Finding $worst
        $vd = Get-MspkiGuiActionVerdict -Finding $worst -Diagnosis $d
        [pscustomobject][ordered]@{
            Priority = $prio; SeverityRank = $sevRank; Title = $title; Cause = $cause; HasCause = [bool]$cause; Observed = $observed
            Verdict = $vd.Verdict; VerdictWhy = $vd.Why; VerdictPill = $vd.Pill; AccessibleName = ('{0}. {1}: {2}' -f $title, $vd.Verdict, $vd.Why)
            # The row shows the title and the verdict; the probable cause is in its tooltip (and in full in the walkthrough), so the hero
            # and the top of the map still share the first screen.
            RowTip = $(if ($cause) { '{0}{1}{2}{1}Select to open the probable causes and the checks.' -f $cause, [Environment]::NewLine, '' } else { 'Select to open the probable causes and the checks.' })
            ObservedText = $(if ($observed) { 'Observed' } else { '' })
            Count = $n; CountText = (Format-MspkiGuiCount -Count $n -Singular 'finding')
            AreaName = $(if ($null -ne $area) { $area.Name } else { Get-MspkiGuiCategoryName -Category ([string]$worst.Category) })
            Tone = $pill.Tone; Glyph = $pill.Glyph; StatusText = $pill.Text; Tag = [string]$worst.Id
            HasFix = (@($gr.Findings | Where-Object { $FixIds.ContainsKey([string]$_.Id) }).Count -gt 0)
            FindingIds = [string[]]@($gr.Findings | ForEach-Object { [string]$_.Id })
        }
    }
    $list = @($actions | Where-Object { $_ })
    $roots = Get-MspkiGuiActionRoot -Actions $list -Findings $Findings
    # LAB-7: an action that explains others comes before all of them; the others keep their own order.
    foreach ($a in $list) {
        $mine = @($list | Where-Object { $roots.ContainsKey([string]$_.Tag) -and $roots[[string]$_.Tag] -eq [string]$a.Tag })
        $a | Add-Member -NotePropertyName Explains -NotePropertyValue $mine.Count -Force
        if ($mine.Count -gt 0) { $a.Priority = [math]::Max([int]$a.Priority, 1 + [int](@($mine | ForEach-Object { [int]$_.Priority }) | Measure-Object -Maximum).Maximum) }
    }
    # LAB-7: with equal points the more severe one comes first (a stopped CA before three findings about one web certificate).
    $sorted = @($list | Sort-Object -Property @{ Expression = 'Priority'; Descending = $true }, @{ Expression = 'SeverityRank'; Descending = $true }, @{ Expression = 'Title' })
    $i = 0
    foreach ($a in $sorted) { $i++; $a | Add-Member -NotePropertyName Rank -NotePropertyValue $i -Force; $a | Add-Member -NotePropertyName RankText -NotePropertyValue ([string]$i) -Force }
    foreach ($a in $sorted) {
        if (-not $roots.ContainsKey([string]$a.Tag)) { continue }
        $r = @($sorted | Where-Object { [string]$_.Tag -eq $roots[[string]$a.Tag] })[0]
        $note = ' (follows from action {0})' -f $r.Rank
        $short = $a.Title; if ($short.Length + $note.Length -gt 110) { $short = $short.Substring(0, 107 - $note.Length) + '...' }
        $a.Title = $short + $note
        $a.RowTip = 'It follows from "{0}". Repair action {1} first, then run the check again.{2}{3}' -f $r.Title, $r.Rank, [Environment]::NewLine, $a.RowTip
        $a.AccessibleName = '{0}. {1}: {2}' -f $a.Title, $a.Verdict, $a.VerdictWhy
    }
    return [pscustomobject]@{ Total = $sorted.Count; Items = @($sorted | Select-Object -First $Max); Sure = [pscustomobject]@{ Total = $tNeed; Found = $tFound; Unsaid = $tUnsaid } }
}

function Get-MspkiGuiActionRoot {
    <#
    .SYNOPSIS
    LAB-7: which actions exist only because of another one. Returns a table: the Tag of an action to the Tag of the action that explains it.
    An action follows from another one only when every finding of it does (FollowsFrom, followed up to the finding that follows from none),
    and all of them lead to the same action. Pure.
    #>
    [CmdletBinding()]
    [OutputType([hashtable])]
    param([AllowEmptyCollection()][object[]]$Actions = @(), [AllowEmptyCollection()][object[]]$Findings = @())
    $out = @{}
    $from = @{}
    foreach ($f in @($Findings)) { if ($null -ne $f -and $null -ne $f.PSObject.Properties['FollowsFrom'] -and [string]$f.FollowsFrom) { $from[[string]$f.Id] = [string]$f.FollowsFrom } }
    if ($from.Count -eq 0) { return $out }
    $actionOf = @{}
    foreach ($a in @($Actions)) { foreach ($id in @($a.FindingIds)) { $actionOf[[string]$id] = [string]$a.Tag } }
    foreach ($a in @($Actions)) {
        $target = ''; $all = $true
        foreach ($id in @($a.FindingIds)) {
            $x = [string]$id; $seen = @{}
            while ($from.ContainsKey($x) -and -not $seen.ContainsKey($x)) { $seen[$x] = $true; $x = $from[$x] }
            $t = $(if ($x -ne [string]$id -and $actionOf.ContainsKey($x)) { $actionOf[$x] } else { '' })
            if (-not $t -or $t -eq [string]$a.Tag -or ($target -and $target -ne $t)) { $all = $false; break }
            $target = $t
        }
        if ($all -and $target) { $out[[string]$a.Tag] = $target }
    }
    return $out
}

function Get-MspkiGuiMissionData {
    <#
    .SYNOPSIS
    FIX-6 D5: the pure part of the Overview's mission control for one results set: coverage, score, actions, the health of each finding for
    the map, and whether there is a map. Worked out in the window's background worker (Invoke-MspkiGuiStageJob, Stage Overview) or inline;
    Update-MspkiGuiMission only applies it. No window object is made here.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Data, $Index = $null)
    $findings = @($Data.Findings | Where-Object { $null -ne $_ })
    $completed = $true
    if ($null -ne $Data.RunInfo -and $null -ne $Data.RunInfo.PSObject.Properties['Completed']) { $completed = [bool]$Data.RunInfo.Completed }
    $hasCa = $false
    if ($null -ne $Data.Inventory -and $null -ne $Data.Inventory.PSObject.Properties['EnterpriseCAs']) { $hasCa = (@($Data.Inventory.EnterpriseCAs | Where-Object { $null -ne $_ }).Count -gt 0) }
    $adRead = Test-MspkiGuiAdRead -Data $Data
    $adIssue = Get-MspkiGuiAdReadIssue -Data $Data
    $coverage = Get-MspkiGuiCoverageOf -Data $Data
    $score = Get-MspkiGuiHealthScore -Findings $findings -Completed $completed -HasCa $hasCa -AdRead $adRead -AdIssue $adIssue -Coverage $coverage
    # GUI-2 B2: which findings are offered a fix script is worked out later by the Fix job; until then nothing is marked.
    $actions = Get-MspkiGuiNextAction -Findings $findings -Max 1000 -AdRead $adRead -FixIds @{}
    $status = @{}
    foreach ($f in $findings) { $status[[string]$f.Id] = [string]$f.Status }
    # SCENARIOS B2-02: optional reads of a CA database that were not made are marked, so a CA node leaves them out of its colour.
    $marks = Get-MspkiGuiOptionalReadMark -Findings $findings
    foreach ($k in $marks.Keys) { $status[$k] = $marks[$k] }
    $hasMap = $false
    if ($null -ne $Index) { foreach ($e in $Index.Entities.Values) { if ([string]$e.Type -in @('CA', 'CACertificate', 'Endpoint')) { $hasMap = $true; break } } }
    return [pscustomobject][ordered]@{
        Completed = $completed; HasCa = $hasCa; AdRead = $adRead; AdIssue = $adIssue; Coverage = $coverage; Score = $score; Actions = $actions
        Status = $status; HasMap = $hasMap; UnreadCa = (Get-MspkiGuiUnreadCa -Findings $findings); MapSubtitle = (Get-MspkiGuiMapSubtitle -Data $Data)
        # GUI-10: "How sure" and "Not checked", the two named lines under the headline.
        Sure = (Get-MspkiGuiSureLine -Findings $findings -Tally $(if ($null -ne $actions -and $null -ne $actions.PSObject.Properties['Sure']) { $actions.Sure } else { $null })); NotChecked = (Get-MspkiGuiNotCheckedLine -Score $score -Coverage $coverage -Completed $completed)
    }
}

function Get-MspkiGuiSureLine {
    <#
    .SYNOPSIS
    GUI-10: "How sure" on the Overview. Of the findings that need attention (the same ones "What to do next" counts), for how many the
    engine concluded that this run found the cause, and for how many it did not. It only counts the engine's conclusions; it decides
    nothing. Returns Total, Found, Open and the sentence. Pure.
    #>
    [CmdletBinding()]
    param([AllowEmptyCollection()][object[]]$Findings = @(),
        # The count that Get-MspkiGuiNextAction made while it read the same diagnoses (Total, Found, Unsaid): nothing is read twice.
        [AllowNull()]$Tally = $null)
    $need = 0; $found = 0; $unsaid = 0
    if ($null -ne $Tally) { $need = [int]$Tally.Total; $found = [int]$Tally.Found; $unsaid = [int]$Tally.Unsaid; $Findings = @() }
    foreach ($f in @($Findings)) {
        if ($null -eq $f -or [string]$f.Status -notin @('Critical', 'Fail', 'Error', 'Warning')) { continue }
        $need++
        $d = $null
        try { $d = Get-MspkiFindingDiagnosis -Finding $f } catch { $d = $null }
        if ($null -ne $d -and $null -eq $d.PSObject.Properties['Conclusion']) { $unsaid++; continue }
        if ($null -ne $d -and [string]$d.Conclusion -in @('Known', 'SeveralSeen')) { $found++ }
    }
    $open = $need - $found
    $text = ''
    if ($need -eq 0) { $text = 'No check of this run failed or warned, so there is no cause to find.' }
    elseif ($unsaid -eq $need) { $text = 'This results file was written by an older version: it lists probable causes, and does not say which of them a run proved.' }
    elseif ($open -eq 0) { $text = $(if ($need -eq 1) { 'This run found the cause of the one finding that needs attention.' } else { 'This run found the cause of all {0} findings that need attention.' -f $need }) }
    elseif ($found -eq 0) {
        $text = $(if ($need -eq 1) { 'Several causes fit for the one finding that needs attention, so no cause is proven yet. One quick look decides; the finding names it.' }
                  else { 'Several causes fit for each of the {0} findings that need attention, so no cause is proven yet. One quick look decides each; the finding names it.' -f $need })
    }
    else {
        $text = 'This run found the cause of {0} of the {1} findings that need attention. For the other {2} the cause is not proven: several causes fit, and one quick look decides{3}.' -f $found, $need, $open, $(if ($open -eq 1) { '' } else { ' each' })
    }
    return [pscustomobject][ordered]@{ Total = $need; Found = $found; Open = $open; Text = $text }
}

function Get-MspkiGuiNotCheckedLine {
    <#
    .SYNOPSIS
    GUI-10: "Not checked" on the Overview, when the headline itself does not name what was not read: "Nothing" only when the run's
    coverage says that every check ran; otherwise what the score already says about its gaps. Pure.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param($Score = $null, $Coverage = $null, [bool]$Completed = $true)
    if (-not $Completed) { return 'The run did not finish, so everything after the point where it stopped was not checked.' }
    if ($null -eq $Coverage) { return 'This results file does not say which checks ran.' }
    $orLower = ($null -ne $Score -and $null -ne $Score.PSObject.Properties['OrLower'] -and [bool]$Score.OrLower)
    if ([string]$Coverage.State -eq 'Full' -and -not $orLower) {
        $n = 0; if ($null -ne $Coverage.PSObject.Properties['ChecksTotal']) { $n = [int]$Coverage.ChecksTotal }
        if ($n -gt 0) { return ('Nothing: all {0} checks of this run ran.' -f $n) }
        return 'Nothing: every check of this run ran.'
    }
    $t = ''
    if ($null -ne $Score -and $null -ne $Score.PSObject.Properties['PartialText']) { $t = ([string]$Score.PartialText -replace '^Partial( score)?[:.]\s*', '').Trim() }
    if (-not $t -and $null -ne $Coverage.PSObject.Properties['Text']) { $t = ([string]$Coverage.Text).Trim() }
    if (-not $t) { return 'Not every check ran. Discovery coverage, further down, lists what was not read.' }
    return ($t.Substring(0, 1).ToUpperInvariant() + $t.Substring(1))
}

function Get-MspkiGuiUnreadCa {
    <#
    .SYNOPSIS
    The names of the CAs whose properties could not be read (a CA finding, Skipped or Error, from CA:GetCAProperty). Pure.
    #>
    [CmdletBinding()]
    param([AllowEmptyCollection()][object[]]$Findings = @())
    return [string[]]@($Findings | Where-Object {
            $null -ne $_ -and [string]$_.Category -eq 'CA' -and [string]$_.Status -in @('Skipped', 'Error') -and
            @($_.Sources | ForEach-Object { [string]$_ }) -contains 'CA:GetCAProperty' -and [string]$_.StatusCode -ne 'NOT_APPLICABLE'
        } | ForEach-Object { [string]$_.Target } | Where-Object { $_ } | Select-Object -Unique)
}

function Get-MspkiGuiHeadline {
    <#
    .SYNOPSIS
    The one sentence at the top of the Overview (journey J2: "Is my PKI healthy?" in 5 seconds): how many actions need attention and
    the most urgent one, or that everything checked is healthy.

    .DESCRIPTION
    -Health is the banner from Get-MspkiGuiHealth (its title is kept when there is no action to name); -Actions comes from
    Get-MspkiGuiNextAction; -Score from Get-MspkiGuiHealthScore. -AdRead is Test-MspkiGuiAdRead: when Active Directory could not be read at
    all, "no CA was found" would claim more than the run knows, so the sentence says that only this computer was checked instead.
    #>
    [CmdletBinding()]
    param($Health = $null, $Actions = $null, $Score = $null, [bool]$Completed = $true, [bool]$HasCa = $true, [string]$AsOf = '', [bool]$AdRead = $true,
        [AllowEmptyCollection()][string[]]$UnreadCa = @(), [string]$AdIssue = '', $Coverage = $null)
    # D-02: an earlier run on show says when it is from, first.
    if ($AsOf) { $h = Get-MspkiGuiHeadline -Health $Health -Actions $Actions -Score $Score -Completed $Completed -HasCa $HasCa -AdRead $AdRead -UnreadCa $UnreadCa -AdIssue $AdIssue -Coverage $Coverage; return ('As of {0}: {1}' -f $AsOf, ($h.Substring(0, 1).ToLowerInvariant() + $h.Substring(1))) }
    if (-not $AdRead) {
        # Audit 4 V-5: a refused read says so, with the reason, instead of sending the user to the domain network they are already on.
        $r = Get-MspkiGuiAdNotReadReason -Issue $AdIssue
        if ($Completed) { return ('Only this computer was checked: {0}. {1} to see the PKI.' -f $r.Why, $r.Advice) }
        return 'This run did not finish before Active Directory was read, so nothing can be said about the PKI.'
    }
    $total = $(if ($null -ne $Actions) { [int]$Actions.Total } else { 0 })
    $first = ''
    if ($total -gt 0) { $first = ([string]@($Actions.Items)[0].Title).Trim().TrimEnd('.') }
    $n = $(if ($total -eq 1) { '1 action needs attention' } else { '{0} actions need attention' -f $total })
    # F-21: a CA whose properties could not be read is named in the headline, not only in a small pill.
    $unread = @($UnreadCa | Where-Object { $_ } | Select-Object -Unique)
    $unreadText = ''
    # P3 (test round 0): an unread CA's CRLs and certificates are still checked where it publishes them (AD, its addresses); only its own
    # settings are not.
    if ($unread.Count -eq 1) { $unreadText = ' {0} could not be read, so only what it publishes (in Active Directory and at its addresses) was checked.' -f $unread[0] }
    elseif ($unread.Count -gt 1) { $unreadText = ' {0} CAs could not be read ({1}), so only what they publish (in Active Directory and at their addresses) was checked.' -f $unread.Count, ($unread -join ', ') }
    # Batch 2 items 1 and 4: with the run's coverage model the sentence is built from its per-CA facts, so it can only claim what the
    # Timeline and the findings show (a CRL is "checked" only when a CRL finding of that CA exists).
    $covGap = ''
    if ($null -ne $Coverage) { $unreadText = Get-MspkiGuiCoverageHeadlinePart -Coverage $Coverage; $covGap = Get-MspkiGuiCoverageGapPart -Coverage $Coverage }
    # FINISH-1 B1 (D27, ruling G2): the sentence ends with how many checks need an administrator, and which. Said once: the general
    # "also not checked" note does not repeat the same check.
    $tail = ''
    $gap = $null
    if ($null -ne $Score -and $null -ne $Score.PSObject.Properties['AdminGap']) { $gap = $Score.AdminGap }
    if ($null -eq $gap -and $null -ne $Coverage -and $null -ne $Coverage.PSObject.Properties['AdminOnly']) { $gap = $Coverage.AdminOnly }
    if ($null -ne $gap -and [string]$gap.HeadlineTail) { $tail = ' ' + (Get-MspkiGuiAdminGapHeadline -Gap $gap) }
    if ($tail -and $covGap -match 'CA-side settings|CA database') { $covGap = '' }
    if (-not $HasCa) {
        # F-20: no CA, but findings about published CRLs or addresses still need attention.
        if ($total -gt 0) { return ('No Enterprise CA was found in Active Directory; {0} still need{1} attention. Most urgent: {2}.' -f $(if ($total -eq 1) { '1 action' } else { '{0} actions' -f $total }), $(if ($total -eq 1) { 's' } else { '' }), $first) }
        return 'No Enterprise CA was found in Active Directory.'
    }
    if ($total -gt 0) {
        $s = '{0}. Most urgent: {1}.' -f $n, $first
        # LAB-7: when the first action explains others, say so: one thing to repair, not several.
        $top = @($Actions.Items)[0]
        if ($null -ne $top.PSObject.Properties['Explains'] -and [int]$top.Explains -gt 0) { $s += $(if ([int]$top.Explains -eq 1) { ' 1 of the others follows from it.' } else { ' {0} of the others follow from it.' -f [int]$top.Explains }) }
        if (-not $Completed) { $s = 'Partial run: ' + $s.Substring(0, 1).ToLowerInvariant() + $s.Substring(1) }
        return ($s + $unreadText + $covGap + $tail)
    }
    if (-not $Completed) { return 'The run stopped early: nothing it checked needs attention, but the rest was not checked.' }
    # Batch 2 item 2: with coverage known, "healthy" is said only when every check ran.
    if ($null -ne $Coverage -and [string]$Coverage.State -ne 'Full') {
        $why = ([string]@($Coverage.Reasons)[0]).Trim().TrimEnd('.')
        if ($unreadText) { return ('Nothing this run checked needs attention, but not enough was checked to call it healthy.' + $unreadText + $covGap + $tail) }
        # The reason is the administrator-only check itself: it is named once, by the ending.
        if ($tail -and $why -match 'CA-side settings|CA database') { $why = '' }
        return (('Nothing this run checked needs attention, but not enough was checked to call it healthy{0}.' -f $(if ($why) { ': ' + $why } else { '' })) + $tail)
    }
    if ($null -ne $Coverage -and $null -ne $Score -and $Score.HasScore -and [int]$Score.Overall -ge 90) { return 'Everything checked is healthy.' }
    # F-03: one status voice. With nothing to do the sentence says healthy, and names the gaps instead of "needs review".
    if ($null -ne $Score -and $Score.HasScore -and [int]$Score.Overall -ge 90) {
        $nc = 0; if ($null -ne $Score.PSObject.Properties['NotChecked']) { $nc = [int]$Score.NotChecked }
        if ($unreadText) { return ('Nothing this run could check needs attention.' + $unreadText) }
        if ($nc -le 0) { return 'Everything checked is healthy.' }
        # GUI-8 (D69): the unread checks say what they need, exactly (the right and the host or CA).
        $need = ''; if ($null -ne $Score.PSObject.Properties['GapNeed']) { $need = [string]$Score.GapNeed }
        if (-not $need) { $need = $(if ($nc -eq 1) { 'its finding says what it needs' } else { 'each finding says what it needs' }) }
        if ([bool]$Score.OnlyExpectedGaps) { return ('Everything checked is healthy; {0} not checked ({1}; see Discovery coverage).' -f (Format-MspkiGuiCount -Count $nc -Singular 'check'), $need) }
        return ('Everything checked is healthy; {0} could not run (see Discovery coverage).' -f (Format-MspkiGuiCount -Count $nc -Singular 'check'))
    }
    return 'Nothing this run could check needs attention.'
}

function Get-MspkiGuiAreaNote {
    <#
    .SYNOPSIS
    The note under an area bar (GUI-1 round 1): what fits in its two lines. A long note keeps what was and was not checked and leaves
    the reason in brackets to the tooltip, which always has the whole text. Pure.
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][AllowNull()][string]$Text, [int]$Max = 100)
    $t = ([string]$Text).Trim()
    if ($t.Length -le $Max) { return $t }
    $i = $t.IndexOf(' (')
    if ($i -gt 12) { return $t.Substring(0, $i).TrimEnd(' ', ';', ',') }
    return $t
}

# The patterns of Split-MspkiGuiHeadline, built once when the file is loaded (not during the first show of a result, where every
# millisecond on the window's thread counts).
$script:MspkiGuiHeadlineRx = @{
    AsOf    = New-Object System.Text.RegularExpressions.Regex('^(As of .+? UTC|As of [^:]+): (.+)$', [System.Text.RegularExpressions.RegexOptions]::Singleline)
    Urgent  = New-Object System.Text.RegularExpressions.Regex('^(.*?Most urgent: .*?\.)(?=\s+[A-Z0-9]|\s*$)\s*(.*)$', [System.Text.RegularExpressions.RegexOptions]::Singleline)
    First   = New-Object System.Text.RegularExpressions.Regex('^(.+?[.!?])(?=\s+[A-Z0-9])\s+(.*)$', [System.Text.RegularExpressions.RegexOptions]::Singleline)
    Follows = New-Object System.Text.RegularExpressions.Regex('^(\d+ of the others follows? from it\.)\s*(.*)$', [System.Text.RegularExpressions.RegexOptions]::Singleline)
}

function Split-MspkiGuiHeadline {
    <#
    .SYNOPSIS
    The Overview's headline in three parts (AUDIT-5 A5-14): AsOf ("As of <when>", for an earlier run: its own small line), Title (the
    short line in title type: "2 actions need attention. Most urgent: ...") and Detail (everything after it, in body type one line below).
    No word of Get-MspkiGuiHeadline is lost; a 55-word paragraph is simply no longer set in title type.
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][AllowNull()][string]$Text)
    $out = [ordered]@{ AsOf = ''; Title = ''; Follows = ''; Detail = '' }
    $t = ([string]$Text).Trim()
    if (-not $t) { return [pscustomobject]$out }
    $rx = $script:MspkiGuiHeadlineRx
    $m = $rx.AsOf.Match($t)
    if ($m.Success) { $out.AsOf = $m.Groups[1].Value; $t = $m.Groups[2].Value.Trim() }
    # The headline ends with the most urgent action; without one, with the first sentence.
    # A sentence may begin with a number ("1 check needs an administrator: ...").
    $m = $rx.Urgent.Match($t)
    if (-not $m.Success) { $m = $rx.First.Match($t) }
    if ($m.Success) { $out.Title = $m.Groups[1].Value.Trim(); $out.Detail = $m.Groups[2].Value.Trim() } else { $out.Title = $t }
    # GUI-10: "2 of the others follow from it." is about the most urgent action, not about what was not read: a part of its own
    # (Follows), shown on the line under the headline, so that the detail holds only what the run did not check.
    $fm = $rx.Follows.Match([string]$out.Detail)
    if ($fm.Success) { $out.Follows = $fm.Groups[1].Value; $out.Detail = $fm.Groups[2].Value.Trim() }
    if ($out.Title) { $out.Title = $out.Title.Substring(0, 1).ToUpperInvariant() + $out.Title.Substring(1) }
    return [pscustomobject]$out
}

function Get-MspkiGuiCoverageHeadlinePart {
    <#
    .SYNOPSIS
    The headline's sentence about CAs this run could not read, from the coverage model's per-CA facts only (batch 2 item 4): what was
    still checked (CRLs and certificates, where they publish them) and what was not. Empty when every CA was read. Pure.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Coverage)
    $unread = @($Coverage.Cas | Where-Object { $null -ne $_ -and -not (ConvertTo-MspkiGuiFlag $_.Read) })
    if ($unread.Count -eq 0) { return '' }
    $one = ($unread.Count -eq 1)
    $names = ($unread | ForEach-Object { [string]$_.Name }) -join ', '
    $whys = @($unread | ForEach-Object { [string]$_.WhyText } | Where-Object { $_ } | Select-Object -Unique)
    $why = $(if ($whys.Count -eq 1 -and -not $one) { $whys[0] -replace '^the CA host ', 'the CA hosts ' -replace '^the CA could', 'the CAs could' } else { $whys -join '; ' })
    $lead = $(if ($one) { '{0} could not be read' -f $names } else { '{0} CAs could not be read ({1})' -f $unread.Count, $names })
    if ($why) { $lead += (': {0}' -f $why) }
    $crlYes = @($unread | Where-Object { ConvertTo-MspkiGuiFlag $_.CrlChecked })
    $crlNo = @($unread | Where-Object { -not (ConvertTo-MspkiGuiFlag $_.CrlChecked) })
    $certYes = @($unread | Where-Object { ConvertTo-MspkiGuiFlag $_.CertChecked })
    $own = $(if ($one) { 'its' } else { 'their' })
    $checked = @()
    if ($crlYes.Count -eq $unread.Count) { $checked += ('{0} CRLs' -f $own) } elseif ($crlYes.Count -gt 0) { $checked += ('the CRLs of {0}' -f (($crlYes | ForEach-Object { $_.Name }) -join ', ')) }
    if ($certYes.Count -eq $unread.Count) { $checked += ('{0} CA certificate{1}' -f $own, $(if ($one) { '' } else { 's' })) } elseif ($certYes.Count -gt 0) { $checked += ('the CA certificates of {0}' -f (($certYes | ForEach-Object { $_.Name }) -join ', ')) }
    # GUI-2 A1 (REVIEW-GUI-1 O2): short sentences, one fact each, with the verb in the right number ("its CA certificate was checked").
    $s = ' {0}.' -f $lead
    if ($checked.Count -gt 0) {
        $c = ($checked -join ' and ')
        # One thing checked ("its CA certificate") takes "was ... it"; CRLs, or two things, take "were ... them".
        $single = ($checked.Count -eq 1 -and $c -match 'certificate$')
        $s += (' {0}{1} {2} checked where {3} publish{4} {5}.' -f $c.Substring(0, 1).ToUpperInvariant(), $c.Substring(1), $(if ($single) { 'was' } else { 'were' }), $(if ($one) { 'it' } else { 'they' }), $(if ($one) { 'es' } else { '' }), $(if ($single) { 'it' } else { 'them' }))
    }
    $s += (' {0} own settings were not checked.' -f $(if ($one) { 'Its' } else { 'Their' }))
    if ($crlNo.Count -gt 0) { $s += (' No CRL of {0} was found to check.' -f (($crlNo | ForEach-Object { $_.Name }) -join ', ')) }
    return $s
}

function Get-MspkiGuiCoverageGapPart {
    <#
    .SYNOPSIS
    The headline's note on what else the run could not check, beyond unread CAs (the first coverage reason that is not about them), or ''. Pure.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Coverage)
    if ([string]$Coverage.State -eq 'Full') { return '' }
    $other = @(@($Coverage.Reasons) | Where-Object { $_ -and [string]$_ -notmatch ' could not be read( \(|: )' })
    # GUI-2 (O2): "no CRL checked for <CA>" is already said by the sentence about that unread CA; it is not said twice.
    $saidNoCrl = @($Coverage.Cas | Where-Object { $null -ne $_ -and -not (ConvertTo-MspkiGuiFlag $_.Read) -and -not (ConvertTo-MspkiGuiFlag $_.CrlChecked) } | ForEach-Object { [string]$_.Name })
    if ($saidNoCrl.Count -gt 0) { $other = @($other | Where-Object { $r = [string]$_; -not ($r -match '^(?i)no CRL checked for ' -and @($saidNoCrl | Where-Object { $r.Contains($_) }).Count -gt 0) }) }
    if ($other.Count -eq 0) { return '' }
    $t = ([string]$other[0]).Trim().TrimEnd('.')
    # The sentence goes on in lower case, except when it goes on with an abbreviation ("CA-side settings", never "cA-side").
    $firstLetter = $t.Substring(0, 1)
    if ($t.Length -lt 2 -or -not [char]::IsUpper($t[1])) { $firstLetter = $firstLetter.ToLowerInvariant() }
    return (' Also not checked: {0}{1}.' -f $firstLetter, $t.Substring(1))
}


function New-MspkiGuiLiveState {
    <#
    .SYNOPSIS
    The window's picture of a run in progress, built from the engine's Entity, Relation and Probe items (GX1): the entities and relations
    announced so far, the probes running now and the worst outcome of each probed object.
    #>
    [CmdletBinding()]
    param()
    return [pscustomobject]@{
        Entities = [ordered]@{}; Relations = (New-Object System.Collections.ArrayList); RelKeys = @{}
        Probes = [ordered]@{}; Outcomes = @{}; Version = 0; DrawnVersion = -1; LastDraw = [DateTime]::MinValue; Shown = @{}
    }
}

function Add-MspkiGuiLiveItem {
    <#
    .SYNOPSIS
    Applies one queue item to the live state. Returns $true when the picture changed (a new entity, a new relation, a probe starting
    or ending); other kinds of items (stage, target, log) are not its business.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$State, [Parameter(Mandatory = $true)]$Item)
    switch ([string]$Item.Kind) {
        'Entity' {
            $id = [string]$Item.Id
            if (-not $id -or $State.Entities.Contains($id)) { return $false }
            $props = [ordered]@{}
            if ($null -ne $Item.PSObject.Properties['Props'] -and $null -ne $Item.Props) { foreach ($k in $Item.Props.Keys) { $props[[string]$k] = $Item.Props[$k] } }
            $State.Entities[$id] = [pscustomobject]@{ Id = $id; Type = [string]$Item.Type; Name = [string]$Item.Name; Properties = [pscustomobject]$props; Parents = @($Item.Parents | Where-Object { $_ }) }
            $State.Version++
            return $true
        }
        'Relation' {
            $k = ('{0}|{1}|{2}' -f $Item.From, $Item.Type, $Item.To).ToLowerInvariant()
            if ($State.RelKeys.ContainsKey($k)) { return $false }
            $State.RelKeys[$k] = $true
            [void]$State.Relations.Add([pscustomobject]@{ From = [string]$Item.From; Type = [string]$Item.Type; To = [string]$Item.To })
            $State.Version++
            return $true
        }
        'Probe' {
            $id = [string]$Item.Id
            if (-not $id) { return $false }
            if ([string]$Item.Phase -eq 'Start') { $State.Probes[$id] = $Item.Time }
            else {
                if ($State.Probes.Contains($id)) { $State.Probes.Remove($id) }
                $o = [string]$Item.Outcome
                # The worst outcome wins (a host that resolves but refuses TLS is not "answered"); a probe that was not sent says nothing.
                if ($o -and $o -ne 'NOT_APPLICABLE') {
                    if (-not $State.Outcomes.ContainsKey($id) -or $State.Outcomes[$id] -eq 'OK') { $State.Outcomes[$id] = $o }
                }
            }
            $State.Version++
            return $true
        }
    }
    return $false
}

function Get-MspkiGuiLiveMapModel {
    <#
    .SYNOPSIS
    The discovery map model for the live state, built by the same function as the finished map (Get-MspkiGuiMapModel). Health is not
    known until the run ends: an object that was probed shows "answered" (Info tone) or "did not answer" (Info tone, NoAnswer: a dashed ring); the rest stay neutral.
    Returns $null while there is nothing to draw.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$State)
    if ($State.Entities.Count -eq 0) { return $null }
    $graph = [pscustomobject]@{ Entities = @($State.Entities.Values); Relations = @($State.Relations); Observations = @() }
    $ix = New-MspkiGuiGraphIndex -Graph $graph -Findings @()
    $model = Get-MspkiGuiMapModel -Index $ix -FindingStatus @{} -Live
    if ($null -eq $model) { return $null }
    foreach ($n in $model.Nodes) {
        $eid = [string]$n.EntityId
        # F-24: amber means a warning everywhere else; during the run "did not answer" is the Info tone with a dashed ring.
        if ($State.Outcomes.ContainsKey($eid)) { $n.Tone = 'Info'; $n | Add-Member -NotePropertyName NoAnswer -NotePropertyValue ($State.Outcomes[$eid] -ne 'OK') -Force }
        elseif ($n.Kind -eq 'CA') { $n.Tone = 'Neutral' }
    }
    return $model
}

function Get-MspkiGuiLiveFoundText {
    <#
    .SYNOPSIS
    "2 CAs, 6 addresses and 4 hosts found so far" for the running hero; empty until something was found.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$State)
    $count = { param($t) @($State.Entities.Values | Where-Object { $_.Type -eq $t }).Count }
    $parts = @()
    $ca = & $count 'CA'; $ep = & $count 'Endpoint'; $hs = & $count 'Host'
    if ($ca -gt 0) { $parts += (Format-MspkiGuiCount -Count $ca -Singular 'CA') }
    if ($ep -gt 0) { $parts += (Format-MspkiGuiCount -Count $ep -Singular 'published address' -Plural 'published addresses') }
    if ($hs -gt 0) { $parts += (Format-MspkiGuiCount -Count $hs -Singular 'host') }
    if ($parts.Count -eq 0) { return '' }
    $text = $(if ($parts.Count -eq 1) { $parts[0] } else { (($parts | Select-Object -First ($parts.Count - 1)) -join ', ') + ' and ' + $parts[-1] })
    return ('{0} found so far' -f $text)
}
