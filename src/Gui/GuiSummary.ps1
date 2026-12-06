# GX10 executive summary: one printable HTML page for a manager or an auditor (journey J6), built from the same helpers as the Overview
# (score, areas, "What to do next", coverage) so the page and the window always agree. ConvertTo-MspkiGuiExecutiveSummaryHtml is pure
# (text in, text out; every value HTML-encoded, no script, no external resource); the file is written by Save-MspkiGuiExecutiveSummary
# in GuiState.ps1, inside the output folder only.

function ConvertTo-MspkiGuiHtmlText {
    param([AllowNull()][AllowEmptyString()][string]$Text)
    if ($null -eq $Text) { return '' }
    return [System.Net.WebUtility]::HtmlEncode($Text)
}

function Get-MspkiGuiTrendSvg {
    <#
    .SYNOPSIS
    The score over time as a small inline SVG (oldest left), with the 60 and 90 band lines; '' below two scored runs.
    #>
    [CmdletBinding()]
    param([AllowEmptyCollection()][object[]]$Trend = @(), [int]$Width = 300, [int]$Height = 64)
    $pts = @($Trend | Where-Object { $null -ne $_ -and $null -ne $_.Score })
    if ($pts.Count -lt 2) { return '' }
    $c = [System.Globalization.CultureInfo]::InvariantCulture
    $step = ($Width - 16) / [double]($pts.Count - 1)
    $y = { param($s) (6 + ($Height - 12) * (1 - ([double]$s / 100.0))).ToString('0.0', $c) }
    $line = (@(for ($i = 0; $i -lt $pts.Count; $i++) { '{0},{1}' -f (8 + $i * $step).ToString('0.0', $c), (& $y $pts[$i].Score) }) -join ' ')
    $dots = (@(for ($i = 0; $i -lt $pts.Count; $i++) { '<circle cx="{0}" cy="{1}" r="3"/>' -f (8 + $i * $step).ToString('0.0', $c), (& $y $pts[$i].Score) }) -join '')
    return ('<svg class="trend" viewBox="0 0 {0} {1}" width="{0}" height="{1}" role="img" aria-label="Score over the last {2} runs, from {3} to {4}"><line x1="0" x2="{0}" y1="{5}" y2="{5}" class="band"/><line x1="0" x2="{0}" y1="{6}" y2="{6}" class="band"/><polyline points="{7}"/>{8}</svg>' -f
        $Width, $Height, $pts.Count, $pts[0].Score, $pts[$pts.Count - 1].Score, (& $y 90), (& $y 60), $line, $dots)
}

function Get-MspkiGuiSummaryHeadline {
    <#
    .SYNOPSIS
    The window's headline without its "As of <when>: " prefix (the summary shows the time on its own line), starting with a capital.
    Audit 4 M-3: the time holds colons ("09:00 UTC"), so the prefix ends at the first colon that is not followed by a digit. Pure.
    #>
    param([string]$Headline, [string]$AsOf = '')
    if (-not $Headline) { return '' }
    $h = $Headline
    $exact = 'As of {0}:' -f $AsOf
    if ($AsOf -and $h.StartsWith($exact, [System.StringComparison]::Ordinal)) { $h = $h.Substring($exact.Length).TrimStart() }
    elseif ($h -match '^As of (?:[^:]|:(?=\d))+:\s*') { $h = $h.Substring($Matches[0].Length) }
    if ($h.Length -gt 0) { $h = $h.Substring(0, 1).ToUpperInvariant() + $h.Substring(1) }
    return $h
}

function ConvertTo-MspkiGuiExecutiveSummaryHtml {
    <#
    .SYNOPSIS
    The executive summary page: when the run was (an earlier run says so prominently), the score with its band and what holds it down, the
    areas, the top three actions in plain words with their most common or most likely cause, the score over time when history exists, and
    what this run could not check. Honest by construction: the cause wording is the knowledge base's own, a partial score says so, and the
    page says it is not a certification.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]$Score,
        $Actions = $null,
        $Health = $null,
        $Coverage = $null,
        [string]$Forest = '',
        [string]$AsOf = '',
        [bool]$IsEarlierRun = $false,
        [AllowEmptyCollection()][object[]]$Trend = @(),
        # FIX-7 V1-05: how many scored runs the window left out of -Trend (another account, other checks read).
        [int]$TrendLeftOut = 0,
        [AllowEmptyCollection()][string[]]$Limits = @(),
        [string]$ToolVersion = '',
        [string]$Generated = '',
        [string]$Headline = '',
        [AllowEmptyCollection()][object[]]$Findings = @(),
        $RunCoverage = $null,
        # GUI-1 (B4): what exists, in one line (hierarchies, CAs, offline roots), as the "CAs and templates" page says it.
        [string]$Estate = '',
        # GUI-2 (B6), FINISH-1: how many findings are offered a fix script (a cause their run confirmed); -1 = not known (the line is then left out, never guessed).
        [int]$FixScripts = -1
    )
    $e = { param($t) ConvertTo-MspkiGuiHtmlText $t }
    $sb = New-Object System.Text.StringBuilder
    $title = $(if ($Forest) { 'PKI health summary: {0}' -f $Forest } else { 'PKI health summary' })
    [void]$sb.Append('<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">')
    [void]$sb.AppendFormat('<title>{0}</title><style>', (& $e $title))
    [void]$sb.Append('@page{size:A4;margin:12mm}body{font-family:"Segoe UI",system-ui,sans-serif;color:#242424;margin:0 auto;max-width:760px;padding:24px;font-size:13px;line-height:1.45}')
    [void]$sb.Append('h1{font-size:22px;margin:0 0 4px}.headline{font-size:16px;font-weight:600;margin:14px 0 0}h2{font-size:14px;margin:22px 0 8px;color:#424242;text-transform:none}.sub{color:#616161}')
    [void]$sb.Append('.asof{display:inline-block;margin-top:10px;padding:4px 10px;border:1px solid #B4D6FA;background:#EBF3FC;color:#0F548C;border-radius:4px;font-weight:600}')
    [void]$sb.Append('.earlier{margin-top:10px;padding:10px 12px;border:1px solid #F2CF7A;background:#FFF8E6;color:#7A4F00;border-radius:6px;font-weight:600}')
    [void]$sb.Append('.hero{display:flex;gap:24px;align-items:center;margin-top:18px;padding:16px;border:1px solid #E0E0E0;border-radius:8px}.score{font-size:44px;font-weight:600;line-height:1}.of{color:#616161;white-space:nowrap}.hero>div:first-child{min-width:96px;text-align:center}')
    [void]$sb.Append('.band{font-weight:600;padding:2px 8px;border-radius:4px;border:1px solid #D1D1D1}.Good{color:#0E700E;background:#F1FAF1;border-color:#9FD89F}.Warn{color:#7A4F00;background:#FFF8E6;border-color:#F2CF7A}.Bad{color:#B10E1C;background:#FDF3F4;border-color:#EEACB2}.Neutral{color:#424242;background:#F5F5F5}')
    [void]$sb.Append('table{border-collapse:collapse;width:100%}td{padding:5px 6px;border-bottom:1px solid #EEE;vertical-align:top}.bar{background:#EEE;height:6px;border-radius:3px;width:160px}.fill{height:6px;border-radius:3px}')
    [void]$sb.Append('.fGood{background:#107C10}.fWarn{background:#C27C0E}.fBad{background:#D13438}.num{text-align:right;font-weight:600;width:70px}.muted{color:#616161}.cov{color:#616161;font-size:11.5px;margin-top:2px}.verdict{margin:3px 0 2px}.verdict .band{font-size:11.5px;padding:0 6px}.Info{color:#0F548C;background:#EBF3FC;border-color:#B4D6FA}.Admin{color:#5C2E91;background:#F7F4FB;border-color:#C6B1DE}.fAdmin{background:#8764B8}')
    [void]$sb.Append('ol{padding-left:20px;margin:0}li{margin:0 0 10px}.cause{color:#424242}.trend polyline{fill:none;stroke:#0F6CBD;stroke-width:2}.trend circle{fill:#0F6CBD}.trend .band{stroke:#D1D1D1;stroke-dasharray:3 3}')
    [void]$sb.Append('footer{margin-top:26px;padding-top:10px;border-top:1px solid #E0E0E0;color:#616161;font-size:11px}@media print{body{padding:0;font-size:11.5px;line-height:1.35}h1{font-size:19px}.headline{font-size:14px;margin-top:8px}h2{margin:12px 0 5px}.hero{break-inside:avoid;margin-top:10px;padding:10px 12px}.score{font-size:36px}li{break-inside:avoid;margin:0 0 5px}footer{margin-top:12px;padding-top:6px}td{padding:3px 5px}.cov{font-size:10px}.hero p{margin:4px 0}.cause,.bt,.hero p.muted{display:none}ul{margin:4px 0}.beyond li{display:inline;margin-right:14px}.beyond{padding-left:0}}')
    [void]$sb.Append('</style></head><body>')
    [void]$sb.AppendFormat('<h1>{0}</h1><div class="sub">Microsoft Active Directory Certificate Services, as one read-only health check saw it.</div>', (& $e $title))
    if ($AsOf) { [void]$sb.AppendFormat('<div class="asof">As of {0}</div>', (& $e $AsOf)) }
    if ($IsEarlierRun) { [void]$sb.Append('<div class="earlier">This summary is of an earlier run opened from disk. Nothing was scanned for it: it shows what that run saw on the date above.</div>') }
    # F-01: the same one-sentence answer as the window's headline, first.
    if ($Headline) { [void]$sb.AppendFormat('<p class="headline">{0}</p>', (& $e (Get-MspkiGuiSummaryHeadline -Headline $Headline -AsOf $AsOf))) }
    # Score
    [void]$sb.Append('<div class="hero">')
    if ($Score.HasScore) {
        # FINISH-1 B1 (D27): "or lower, out of 100" when administrator-only checks were not read; what was not read follows below.
        $ofText = $(if ($null -ne $Score.PSObject.Properties['OfText'] -and [string]$Score.OfText) { [string]$Score.OfText } else { 'out of 100' })
        $orLower = ($null -ne $Score.PSObject.Properties['OrLower'] -and [bool]$Score.OrLower)
        [void]$sb.AppendFormat('<div><div class="score">{0}</div><div class="of">{1}</div></div><div>', (& $e ([string]$Score.Overall)), (& $e $ofText))
        [void]$sb.AppendFormat('<span class="band {0}">{1}</span>', (& $e ([string]$Score.Tone)), (& $e ([string]$Score.Band)))
        # Batch 2 item 2: why the band is not "Healthy", in words, before anything else.
        if ($null -ne $Score.PSObject.Properties['BandReason'] -and [string]$Score.BandReason) { [void]$sb.AppendFormat('<p><b>{0}</b></p>', (& $e ([string]$Score.BandReason))) }
        if ($Score.HeldText) { [void]$sb.AppendFormat('<p>{0}. {1}</p>', (& $e ([string]$Score.HeldText)), (& $e ([string]$Score.HeldTip))) }
        # Batch 2 item 1: how much the score rests on, from the run's coverage model.
        if ($null -ne $RunCoverage -and [string]$RunCoverage.State -ne 'Full' -and [string]$RunCoverage.Text) { [void]$sb.AppendFormat('<p class="cov">Coverage: {0}</p>', (& $e ([string]$RunCoverage.Text))) }
        if ($Score.Partial -and $Score.PartialText -and ([string]$Score.Band -ne 'Partial' -or $orLower)) { [void]$sb.AppendFormat('<p><b>Partial score.</b> {0}</p>', (& $e (([string]$Score.PartialText) -replace '^Partial:\s*', ''))) }
        # M6 (test round 0): a printed page cannot point to a section of the window.
        if ($null -ne $Health -and $Health.Text) { [void]$sb.AppendFormat('<p class="muted">{0}</p>', (& $e (([string]$Health.Text).Replace(' (see Discovery coverage)', ' (listed under "What this run did not check" below)')))) }
        [void]$sb.Append('</div>')
    }
    else { [void]$sb.AppendFormat('<div><b>Not scored.</b> {0}</div>', (& $e ([string]$Score.Reason))) }
    [void]$sb.Append('</div>')
    if ($Estate) { [void]$sb.AppendFormat('<p class="estate"><b>What exists:</b> {0}</p>', (& $e $Estate)) }
    # Areas
    [void]$sb.Append('<h2>By area</h2><table>')
    foreach ($a in @($Score.Areas)) {
        if ($null -ne $a.Score) {
            $cls = $(switch ([string]$a.Tone) { 'Good' { 'fGood' } 'Bad' { 'fBad' } 'Admin' { 'fAdmin' } default { 'fWarn' } })
            $bw = $(if ($null -ne $a.PSObject.Properties['BarValue'] -and $null -ne $a.BarValue) { [int]$a.BarValue } else { [int]$a.Score })
            [void]$sb.AppendFormat('<tr><td>{0}</td><td><div class="bar"><div class="fill {1}" style="width:{2}%"></div></div></td><td class="num">{3}</td><td class="muted">{4}{5}</td></tr>', (& $e ([string]$a.Name)), $cls, $bw, (& $e ([string]$a.ScoreText)), (& $e ([string]$a.Detail)), $(Get-MspkiGuiSummaryCoverageCell -Area $a))
        }
        else { [void]$sb.AppendFormat('<tr><td>{0}</td><td></td><td class="num muted">not scored</td><td class="muted">{1}.{2}</td></tr>', (& $e ([string]$a.Name)), (& $e ([string]$a.Detail)), $(Get-MspkiGuiSummaryCoverageCell -Area $a)) }
    }
    [void]$sb.Append('</table>')
    # Top three actions
    [void]$sb.Append('<h2>What to do first</h2>')
    if ($FixScripts -ge 0) {
        [void]$sb.AppendFormat('<p class="fixline">{0}</p>', (& $e $(if ($FixScripts -eq 0) { 'No finding of this run has a fix script: a script is offered only for a cause that the run itself confirmed.' }
                    elseif ($FixScripts -eq 1) { '1 finding has a fix script for a cause this run confirmed: a repair proven in a lab, shown in the tool for the PKI owner to read and run. The tool never runs it.' }
                    else { '{0} findings have a fix script for a cause this run confirmed: repairs proven in a lab, shown in the tool for the PKI owner to read and run. The tool never runs them.' -f $FixScripts })))
    }
    $items = @(); if ($null -ne $Actions) { $items = @($Actions.Items | Select-Object -First 3) }
    if ($items.Count -eq 0) { [void]$sb.Append('<p>Nothing this run could check needs attention.</p>') }
    else {
        [void]$sb.Append('<ol>')
        foreach ($i in $items) {
            [void]$sb.AppendFormat('<li><b>{0}</b> <span class="muted">({1}; {2})</span>', (& $e ([string]$i.Title)), (& $e ([string]$i.CountText)), (& $e ([string]$i.AreaName)))
            # Batch 2 item 6: the verdict and its reason, before the probable cause.
            if ($null -ne $i.PSObject.Properties['Verdict'] -and [string]$i.Verdict) { [void]$sb.AppendFormat('<div class="verdict"><span class="band {0}">{1}</span> {2}</div>', (& $e ([string]$i.VerdictPill.Tone)), (& $e ([string]$i.Verdict)), (& $e ([string]$i.VerdictWhy))) }
            if ($i.Cause) { [void]$sb.AppendFormat('<div class="cause">{0}</div>', (& $e ([string]$i.Cause))) }
            [void]$sb.Append('</li>')
        }
        [void]$sb.Append('</ol>')
        if ([int]$Actions.Total -gt 3) { [void]$sb.AppendFormat('<p class="muted">{0} more in the window (Overview, What to do next).</p>', ([int]$Actions.Total - 3)) }
    }
    # Trend. FIX-7 V1-05 (D27): only runs by one account that read the same administrator-only checks are one line. The window passes
    # them already chosen (Get-MspkiGuiTrendLike, the run on show as anchor); a trend from elsewhere keeps the newest point's like, and
    # the text says whose runs they are, marks "or lower" scores and counts the runs left out.
    $tIn = @($Trend | Where-Object { $null -ne $_ -and $null -ne $_.Score })
    $tWho = ''; $tKey = ''; $tOut = 0
    if ($tIn.Count -gt 0) {
        $lastP = $tIn[$tIn.Count - 1]
        if ($null -ne $lastP.PSObject.Properties['Who']) { $tWho = [string]$lastP.Who }
        $keyOf = { param($p) '{0}|{1}' -f $(if ($null -ne $p.PSObject.Properties['Who']) { ([string]$p.Who).ToLowerInvariant() } else { '' }), $(if ($null -ne $p.PSObject.Properties['OrLower']) { [bool]$p.OrLower } else { $false }) }
        $tKey = & $keyOf $lastP
        $kept = @($tIn | Where-Object { (& $keyOf $_) -eq $tKey })
        $tOut = $tIn.Count - $kept.Count
        $tIn = $kept
    }
    if ($null -ne $TrendLeftOut -and [int]$TrendLeftOut -gt 0) { $tOut += [int]$TrendLeftOut }
    $svg = Get-MspkiGuiTrendSvg -Trend $tIn
    if ($svg) {
        $tp = $tIn
        $le = $(if ($null -ne $tp[0].PSObject.Properties['OrLower'] -and [bool]$tp[0].OrLower) { [string][char]0x2264 } else { '' })
        $by = $(if ($tWho) { ' by ' + $tWho } else { '' })
        # M7 (test round 0): two or three runs are not a trend yet; say so instead of "from 92 to 92".
        $tt = $(if ($tp.Count -lt 4) { '{0} runs of this forest{4} so far, from {1}{2} to {1}{3}: too few for a trend yet.' -f $tp.Count, $le, [int]$tp[0].Score, [int]$tp[$tp.Count - 1].Score, $by } else { '{0} runs of this forest{4}, oldest first: from {1}{2} to {1}{3}.' -f $tp.Count, $le, [int]$tp[0].Score, [int]$tp[$tp.Count - 1].Score, $by })
        if ($le) { $tt += ' Each score is "or lower": these runs did not read the administrator-only checks.' }
        if ($tOut -gt 0) { $tt += ' {0} by another account or that read other checks {1} left out: not comparable by score.' -f (Format-MspkiGuiCount -Count $tOut -Singular 'run'), $(if ($tOut -eq 1) { 'is' } else { 'are' }) }
        [void]$sb.AppendFormat('<h2>Score over time</h2>{0}<div class="muted">{1} Dashed lines: 90 (healthy) and 60 (at risk below).</div>', $svg, (& $e $tt))
    }
    # Not checked
    $gaps = New-Object System.Collections.ArrayList
    $linked = @{}
    $beyond = New-Object System.Collections.ArrayList
    # Batch 2 item 1: every check of the coverage model that did not fully run, by area, and what this tool never checks.
    if ($null -ne $RunCoverage) {
        # Checks that did not run because a CA could not be read share one line with the reason (one printed page, J6).
        $caIds = @('hierarchy.caread', 'revocation.caside', 'publication.caurls', 'security.catemplates', 'directory.stale')
        $byCa = New-Object System.Collections.ArrayList
        $unreadCa = @($RunCoverage.Cas | Where-Object { $null -ne $_ -and -not (ConvertTo-MspkiGuiFlag $_.Read) })
        foreach ($ar in @($RunCoverage.Areas)) {
            foreach ($c in @($ar.Checks | Where-Object { $null -ne $_ -and [string]$_.State -in @('Partial', 'Refused', 'Failed', 'NotAttempted') })) {
                if ($unreadCa.Count -gt 0 -and ($caIds -contains [string]$c.Id -or ([string]$c.Id -eq 'services.ndesdb' -and [string]$c.Detail -match 'the CA itself could not be read'))) {
                    $w = [string]$c.What
                    # Lower-case the first letter only for a word, never for an acronym ("CRL numbers", "NDES requests").
                    if ($w.Length -gt 1 -and [char]::IsLower($w[1])) { $w = $w.Substring(0, 1).ToLowerInvariant() + $w.Substring(1) }
                    if (-not $byCa.Contains($w)) { [void]$byCa.Add($w) }; continue
                }
                $t = '{0}: {1}' -f [string]$ar.Name, $(if ([string]$c.Detail) { [string]$c.Detail } else { [string]$c.What })
                if (-not $gaps.Contains($t)) { [void]$gaps.Add($t) }
            }
            foreach ($b in @($ar.Beyond | Where-Object { $null -ne $_ })) { $t = '{0}|{1}' -f [string]$b.Short, [string]$b.Text; if (-not $beyond.Contains($t)) { [void]$beyond.Add($t) } }
        }
        if ($byCa.Count -gt 0) {
            $lead = ([string]@($RunCoverage.Reasons | Where-Object { [string]$_ -match ' could not be read' })[0]).TrimEnd('.')
            if (-not $lead) { $lead = 'A CA could not be read' }
            $gaps.Insert(0, ('{0}{1}. So these were not checked: {2}.' -f $lead.Substring(0, 1).ToUpperInvariant(), $lead.Substring(1), ($byCa -join '; ')))
        }
        # The discovery methods and skipped findings that the coverage model already explains are not listed twice.
        foreach ($f in @($Findings | Where-Object { $null -ne $_ })) {
            $src = @($f.Sources | ForEach-Object { [string]$_ })
            if ($src -contains 'CA:GetCAProperty' -or $src -contains 'CA:CertificateAuthority.View' -or ([string]$f.Status -eq 'Skipped' -and ([string]$f.StatusCode -eq 'UNSUPPORTED' -or ([string]$f.StatusCode -eq 'NOT_APPLICABLE' -and [string]$f.Category -eq 'IntuneConnector')))) { $linked[[string]$f.Id] = $true }
        }
    }
    if ($null -ne $Coverage -and $null -eq $RunCoverage) { foreach ($c in @($Coverage.Attention)) { $t = [string]$c.Reason; if ($t -notlike ([string]$c.MethodText + '*')) { $t = '{0}: {1}' -f $c.MethodText, $t }; [void]$gaps.Add($t); if ($c.FindingTag) { $linked[[string]$c.FindingTag] = $true } } }
    # F-19: every check that could not run is listed, not only the discovery methods (a healthy run counts 2 and now lists 2).
    foreach ($f in @($Findings | Where-Object { $null -ne $_ -and [string]$_.Status -in @('Skipped', 'Error') -and [string]$_.StatusCode -ne 'NOT_APPLICABLE' -and -not $linked.ContainsKey([string]$_.Id) })) {
        [void]$gaps.Add(('{0}: {1}' -f (Get-MspkiGuiFindingTitle -Finding $f), (Format-MspkiGuiTextTimes -Text (Get-MspkiGuiReadableName -Name ([string]$f.Message)))))
    }
    # F-19: the technical limits stay in the HTML report; a manager gets one sentence.
    if (@($Limits | Where-Object { $_ }).Count -gt 0) { [void]$gaps.Add('Some checks have technical limits; the full HTML report lists them.') }
    [void]$sb.Append('<h2>What this run did not check</h2>')
    if ($gaps.Count -eq 0) { [void]$sb.Append('<p>Every discovery method succeeded.</p>') }
    else { [void]$sb.Append('<ul>'); foreach ($x in $gaps) { [void]$sb.AppendFormat('<li>{0}</li>', (& $e $x)) }; [void]$sb.Append('</ul>') }
    # On paper only the short name of each item (one printed page, J6); the screen shows why.
    if ($beyond.Count -gt 0) { [void]$sb.Append('<h2>Not covered by this tool</h2><ul class="beyond">'); foreach ($x in $beyond) { $p = $x -split '\|', 2; [void]$sb.AppendFormat('<li><b>{0}</b><span class="bt">: {1}</span></li>', (& $e $p[0]), (& $e $p[1])) }; [void]$sb.Append('</ul>') }
    [void]$sb.AppendFormat('<footer>Generated {0} by MSPKI Health Check {1}. The tool only reads: it changed nothing in Active Directory, on a CA or on any server. The score summarises the findings; it is not a certification. Causes are probable, never proven: the full findings, evidence and read-only checks are in the window and the HTML report.</footer>', (& $e $Generated), (& $e $ToolVersion))
    [void]$sb.Append('</body></html>')
    return $sb.ToString()
}

function Get-MspkiGuiSummaryCoverageCell {
    # The coverage line under an area's detail in the summary's area table (HTML, encoded), or '' without coverage.
    param($Area)
    if ($null -eq $Area -or $null -eq $Area.PSObject.Properties['CoverageShort'] -or -not [string]$Area.CoverageShort) { return '' }
    $t = [string]$Area.CoverageShort
    # The detail already says how many checks ran: the coverage line then only names what was not checked.
    if ([string]$Area.Detail -match '\d+ of \d+ checks') { $t = $t -replace '^\d+ of \d+ checks ran; ', 'Not checked: ' }
    if ($t -match '^(All \d+ checks ran|The 1 check ran)$') { return '' }
    return ('<div class="cov">{0}</div>' -f (ConvertTo-MspkiGuiHtmlText $t))
}

function Invoke-MspkiGuiExecutiveSummary {
    <#
    .SYNOPSIS
    J6: writes the executive summary of the run on show (executive-summary.html in the run's folder inside the output folder, else in the
    output folder itself) and opens it. -NoOpen for tests and snapshots. Returns the path or ''.
    #>
    [CmdletBinding()]
    param([switch]$NoOpen)
    $g = $script:MspkiGui
    if ($null -eq $g.Data -or $null -eq $g.Score) { [void](Show-MspkiGuiToast -Title 'No results yet' -Text 'Run the health check or open an earlier run first.' -Tone Info); return '' }
    $cov = $null; if ($null -ne $g.Summary -and $null -ne $g.Summary.PSObject.Properties['Coverage']) { $cov = $g.Summary.Coverage }
    $trend = @(); if ($null -ne $g.HistView -and $null -ne $g.HistView.PSObject.Properties['Trend']) { $trend = @($g.HistView.Trend) }
    $trendOut = 0; if ($null -ne $g.HistView -and $null -ne $g.HistView.PSObject.Properties['TrendLeftOut']) { $trendOut = [int]$g.HistView.TrendLeftOut }
    $limits = @(); if ($null -ne $g.Summary -and $null -ne $g.Summary.PSObject.Properties['Limits']) { $limits = @($g.Summary.Limits) }
    $asOf = [string]$g.ShownAsOf
    if (-not $asOf -and $null -ne $g.Data.RunInfo) { $d = ConvertTo-MspkiGuiDateTime -Value $g.Data.RunInfo.StartedUtc; if ($null -ne $d) { $asOf = Format-MspkiGuiTime -Value $d } }
    $forest = ''; if ($null -ne $g.Summary -and $null -ne $g.Summary.PSObject.Properties['Forest']) { $forest = [string]$g.Summary.Forest }
    $html = ConvertTo-MspkiGuiExecutiveSummaryHtml -Score $g.Score -Actions $g.Actions -Health $(if ($null -ne $g.Summary) { $g.Summary.Health } else { $null }) -Coverage $cov `
        -Forest $forest -AsOf $asOf -IsEarlierRun ([bool]$g.ShownAsOf) -Trend $trend -TrendLeftOut $trendOut -Limits $limits -ToolVersion ([string]$g.Ui.HdrVersion.Text) -Generated (Format-MspkiGuiTime -Value ([datetime]::UtcNow)) -Headline ([string]$g.HeadlineText) -FixScripts $(if ($null -ne $g.FixStates) { [int]$g.FixMap.Count } else { -1 }) -Estate $(if ($null -ne $g.Pki -and $null -ne $g.Pki.View) { [string]$g.Pki.View.Summary } else { '' }) -Findings @($g.Data.Findings) -RunCoverage (Get-MspkiGuiCoverageOf -Data $g.Data)
    $folder = [string]$g.Data.OutputFolder
    if (-not $folder -or -not (Test-MspkiGuiPathInside -Path (Join-Path $folder 'x') -Root ([string]$g.OutputRoot))) { $folder = [string]$g.OutputRoot }
    $path = Join-Path $folder 'executive-summary.html'
    if (-not (Save-MspkiGuiExecutiveSummary -Html $html -Path $path -AllowedRoot ([string]$g.OutputRoot))) {
        [void](Show-MspkiGuiToast -Title 'The summary was not written' -Text 'It can only be written inside the output folder.' -Tone Warn); return ''
    }
    if (-not $NoOpen) { Open-MspkiGuiPath -Path $path -What 'executive summary' }
    [void](Show-MspkiGuiToast -Title 'Executive summary written' -Text ('{0} (one printable page; it opens in your browser).' -f $path) -Tone Good)
    return $path
}
