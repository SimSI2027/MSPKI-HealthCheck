# report.html: one offline file. All CSS and JavaScript are inline; there is no external script, style, font,
# image or link. Every value that comes from the environment is HTML-encoded. A Content-Security-Policy
# meta tag blocks any network access from the page.

$script:MspkiKnownLimits = @(
    'NDES detection depends on read rights on the CA, or on references that exist in AD, policy or certificates.',
    'Intune Certificate Connector detection is local only (this computer).',
    'ESC9-style checks cannot be fully judged without domain controller registry settings.',
    'CEP URLs only appear when policy on this computer points to them.',
    'The tool is read-only: it never enrolls, requests, publishes or changes anything, so some conditions can only be flagged for review.',
    'Confidence is stated per finding: Confirmed (authoritative and validated), Referenced (named by a certificate, CRL, AD object or policy), Inferred (built from strong evidence, not validated), Unknown.'
)

function ConvertTo-MspkiHtmlText {
    <#
    .SYNOPSIS
    HTML-encodes a value (arrays are joined with commas). Null becomes an empty string.
    #>
    [CmdletBinding()]
    param([AllowNull()]$Value)
    if ($null -eq $Value) { return '' }
    if ($Value -is [System.Array] -or $Value -is [System.Collections.IList]) { $Value = (@($Value) | ForEach-Object { [string]$_ }) -join ', ' }
    return [System.Net.WebUtility]::HtmlEncode([string]$Value)
}

function New-MspkiHtmlStatusBadge {
    [CmdletBinding()]
    param([string]$Status)
    if (-not $Status) { return '' }
    $e = ConvertTo-MspkiHtmlText $Status
    return ('<span class="badge st-{0}">{0}</span>' -f $e)
}

function New-MspkiHtmlConfidenceBadge {
    [CmdletBinding()]
    param([string]$Confidence)
    if (-not $Confidence) { return '' }
    $e = ConvertTo-MspkiHtmlText $Confidence
    return ('<span class="badge cf-{0}" title="Confidence: {0}">{0}</span>' -f $e)
}

function ConvertTo-MspkiHtmlNode {
    <#
    .SYNOPSIS
    Renders one Discovery Map node (and its children) as nested details elements.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Node, [int]$Depth = 0)
    $worstRank = [math]::Max((Get-MspkiStatusRank $Node.Status), (Get-MspkiStatusRank $Node.WorstBelow))
    $problem = 0
    if ($worstRank -ge 4) { $problem = 1 }
    $open = ''
    if ($Depth -le 1 -or $problem -eq 1) { $open = ' open' }
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.AppendFormat('<li class="node t-{0}" data-problem="{1}"><details{2}><summary>', (ConvertTo-MspkiHtmlText $Node.Type), $problem, $open)
    [void]$sb.AppendFormat('<span class="ntype">{0}</span><span class="nlabel">{1}</span>', (ConvertTo-MspkiHtmlText $Node.Type), (ConvertTo-MspkiHtmlText $Node.Label))
    [void]$sb.Append((New-MspkiHtmlStatusBadge $Node.Status))
    [void]$sb.Append((New-MspkiHtmlConfidenceBadge $Node.Confidence))
    if ($Node.WorstBelow -and (Get-MspkiStatusRank $Node.WorstBelow) -ge 4) {
        [void]$sb.AppendFormat('<span class="below">worst below: {0}</span>', (ConvertTo-MspkiHtmlText $Node.WorstBelow))
    }
    [void]$sb.Append('</summary>')
    $hasBody = (@($Node.Detail).Count -gt 0 -or @($Node.Sources).Count -gt 0 -or @($Node.FindingIds).Count -gt 0)
    if ($hasBody) {
        [void]$sb.Append('<div class="nd">')
        foreach ($d in @($Node.Detail)) { [void]$sb.AppendFormat('<div>{0}</div>', (ConvertTo-MspkiHtmlText $d)) }
        if (@($Node.Sources).Count -gt 0) {
            [void]$sb.Append('<div>Sources: ')
            foreach ($s in @($Node.Sources)) { [void]$sb.AppendFormat('<span class="chip">{0}</span>', (ConvertTo-MspkiHtmlText $s)) }
            [void]$sb.Append('</div>')
        }
        if (@($Node.FindingIds).Count -gt 0) {
            [void]$sb.Append('<div>Findings: ')
            foreach ($id in @($Node.FindingIds | Select-Object -First 40)) { [void]$sb.AppendFormat('<a href="#{0}">{0}</a>', (ConvertTo-MspkiHtmlText $id)) }
            if (@($Node.FindingIds).Count -gt 40) { [void]$sb.AppendFormat('<span class="muted">+{0} more</span>', @($Node.FindingIds).Count - 40) }
            [void]$sb.Append('</div>')
        }
        [void]$sb.Append('</div>')
    }
    if ($Node.Children.Count -gt 0) {
        [void]$sb.Append('<ul>')
        foreach ($c in $Node.Children) { [void]$sb.Append((ConvertTo-MspkiHtmlNode -Node $c -Depth ($Depth + 1))) }
        [void]$sb.Append('</ul>')
    }
    [void]$sb.Append('</details></li>')
    return $sb.ToString()
}

function New-MspkiHtmlDiagnosis {
    <#
    .SYNOPSIS
    The "Probable causes and next steps" block of one finding (causes ranked, how to confirm, how to fix, sources). Source addresses are
    plain text, not links: the report is one offline file with no link in it.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Diagnosis)
    $d = $Diagnosis
    $e = { param($v) ConvertTo-MspkiHtmlText $v }
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.Append('<div class="dg"><h4>Probable causes and next steps</h4>')
    [void]$sb.AppendFormat('<p class="dgt">{0}</p><p>{1}</p>', (& $e $d.Title), (& $e $d.Summary))
    # How far this run got with the cause, laid out as in the window (Get-MspkiDiagnosisGuide): "Cause found" has a closed frame and a
    # check mark, "Not decided yet" a dashed frame and a question mark, so the two differ by more than colour. A results file of an older
    # version has no conclusion and keeps its one line.
    $guide = $null
    try { $guide = Get-MspkiDiagnosisGuide -Diagnosis $d } catch { $guide = $null }
    if ($null -eq $guide) { [void]$sb.AppendFormat('<p class="dgb">{0}</p>', (& $e $d.BasisNote)) }
    else {
        [void]$sb.AppendFormat('<div class="dgg {0}"><div class="dggh"><span class="dggm">{1} {2}</span> <b>{3}</b></div><p>{4}</p>', $(if ($guide.Decided) { 'dgg-found' } else { 'dgg-open' }), $(if ($guide.Decided) { '&#10003;' } else { '?' }), (& $e $guide.Mark), (& $e $guide.Heading), (& $e $guide.Lead))
        if ($guide.Decided -and @($guide.Found).Count -gt 0) {
            [void]$sb.AppendFormat('<div><span class="dgk">{0}</span><ul>', (& $e $guide.FoundLabel))
            foreach ($x in @($guide.Found)) { [void]$sb.AppendFormat('<li>{0}. {1}{2}</li>', [int]$x.Rank, (& $e $x.Cause), $(if (@($x.Evidence).Count -gt 0) { ' <span class="dgb">' + (& $e ((@($x.Evidence) | ForEach-Object { [string]$_ }) -join '; ')) + '</span>' } else { '' })) }
            [void]$sb.Append('</ul></div>')
        }
        if (-not $guide.Decided -and @($guide.Fits).Count -gt 0) {
            [void]$sb.AppendFormat('<div><span class="dgk">{0}</span><ul>', (& $e $guide.FitsLabel))
            foreach ($x in @($guide.Fits)) { [void]$sb.AppendFormat('<li>{0}. {1}</li>', [int]$x.Rank, (& $e $x.Cause)) }
            [void]$sb.Append('</ul></div>')
        }
        if (@($guide.RuledOut).Count -gt 0) {
            [void]$sb.AppendFormat('<div><span class="dgk">{0}</span><ul>', (& $e $guide.RuledOutLabel))
            foreach ($x in @($guide.RuledOut)) { [void]$sb.AppendFormat('<li>{0}. {1}{2}</li>', [int]$x.Rank, (& $e $x.Cause), $(if ($x.By) { ' <span class="dgb">Because: ' + (& $e $x.By) + '</span>' } else { '' })) }
            [void]$sb.Append('</ul></div>')
        }
        if ($guide.Look) {
            [void]$sb.AppendFormat('<div class="dggl"><span class="dgk">{0}</span><p>{1}</p>', (& $e $guide.LookLabel), (& $e $guide.Look))
            if (@($guide.Outcomes).Count -gt 0) {
                [void]$sb.AppendFormat('<span class="dgk">{0}</span><ul>', (& $e $guide.OutcomesLabel))
                foreach ($x in @($guide.Outcomes)) { [void]$sb.AppendFormat('<li>When you see: {0} <b>&#8594; {1}</b></li>', (& $e $x.If), (& $e $x.Then)) }
                [void]$sb.Append('</ul>')
            }
            [void]$sb.Append('</div>')
        }
        if ($guide.Then) { [void]$sb.AppendFormat('<p class="dggt">{0}</p>', (& $e $guide.Then)) }
        [void]$sb.Append('</div>')
    }
    [void]$sb.Append('<ol class="dgc">')
    # FIX-15 (D61, C3-03): a diagnosis from an edited or foreign results file may have no causes, or causes that are not objects.
    foreach ($c in @($d.Causes | Where-Object { $null -ne $_ })) {
        if ($c -is [string] -or $c -is [System.ValueType]) { [void]$sb.AppendFormat('<li><div class="dgh"><b>{0}</b></div></li>', (& $e ([string]$c))); continue }
        [void]$sb.AppendFormat('<li><div class="dgh"><b>{0}</b> <span class="dgl dgl-{1}">{2}</span></div>', (& $e $c.Cause), ((& $e $c.Likelihood) -replace '\s', ''), (& $e $c.Likelihood))
        $because = @($c.Because | Where-Object { $_ })
        # D-01: one rule with the GUI. "What this run observed" only when the cause is supported (>= 10 points); weaker facts are hints.
        $sup = $false
        $sp = $c.PSObject.Properties['Supported']
        if ($null -ne $sp -and $null -ne $sp.Value) { $sup = ([string]$sp.Value -eq 'True') } else { $sup = (@('Most likely', 'Likely') -contains [string]$c.Likelihood) }
        if ($because.Count -gt 0 -and -not $sup) {
            [void]$sb.AppendFormat('<div class="dgb">Hint: {0}</div>', (& $e (($because | ForEach-Object { [string]$_ }) -join '; ')))
        }
        elseif ($because.Count -gt 0) {
            [void]$sb.Append('<div class="dgo"><span class="dgk">What this run observed</span><ul>')
            foreach ($x in $because) { [void]$sb.AppendFormat('<li>{0}</li>', (& $e $x)) }
            [void]$sb.Append('</ul></div>')
        }
        $confirm = @($c.Confirm | Where-Object { $_ })
        if ($confirm.Count -gt 0) {
            [void]$sb.Append('<div><span class="dgk">How to confirm (read-only)</span><ul>')
            foreach ($x in $confirm) { [void]$sb.AppendFormat('<li>{0}</li>', (& $e $x)) }
            [void]$sb.Append('</ul></div>')
        }
        $fix = @($c.Fix | Where-Object { $_ })
        if ($fix.Count -gt 0) {
            [void]$sb.AppendFormat('<div><span class="dgk">How to fix (action for the {0}; this tool changes nothing)</span><ul>', (& $e $c.FixOwner))
            foreach ($x in $fix) { [void]$sb.AppendFormat('<li>{0}</li>', (& $e $x)) }
            [void]$sb.Append('</ul></div>')
        }
        [void]$sb.Append('</li>')
    }
    [void]$sb.Append('</ol>')
    $srcs = @($d.Sources | Where-Object { $null -ne $_ -and $_ -isnot [string] -and $_ -isnot [System.ValueType] })
    if ($srcs.Count -gt 0) {
        [void]$sb.Append('<div class="dgs"><span class="dgk">Sources</span><ul>')
        foreach ($s in $srcs) { [void]$sb.AppendFormat('<li>{0} ({1}): <code>{2}</code></li>', (& $e $s.Title), (& $e $s.Publisher), (& $e $s.Url)) }
        [void]$sb.Append('</ul></div>')
    }
    [void]$sb.Append('</div>')
    return $sb.ToString()
}

function Get-MspkiHtmlFixState {
    <#
    .SYNOPSIS
    What a finding offers for its repair, for the report (GUI-2 B6; FINISH-1): Get-MspkiFixScriptState on the finding with its diagnosis
    topic (the stored one, else the one the report itself works out for "Probable causes") and with the causes its run confirmed.
    State None for a pass, a note without an offer and when nothing is to be said. Only what the gate lets through is in Views.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Finding, [AllowNull()]$Diagnosis = $null, [switch]$SavedReport)
    $f = $Finding
    $none = [pscustomobject]@{ State = 'None'; Count = 0; Heading = ''; Text = ''; Why = ''; Views = @(); HasCard = $false; HasScript = $false }
    if ([string]$f.Status -in @('Pass', 'NotApplicable')) { return $none }
    $probe = $f
    $has = ($null -ne $f.PSObject.Properties['Diagnosis'] -and $null -ne $f.Diagnosis -and $null -ne $f.Diagnosis.PSObject.Properties['Topic'] -and [string]$f.Diagnosis.Topic)
    if (-not $has) {
        $topic = ''; if ($null -ne $Diagnosis -and $null -ne $Diagnosis.PSObject.Properties['Topic']) { $topic = [string]$Diagnosis.Topic }
        $causes = $null; if ($null -ne $f.PSObject.Properties['ConfirmedCauses']) { $causes = $f.ConfirmedCauses }
        $probe = [pscustomobject]@{ Id = [string]$f.Id; Status = [string]$f.Status; StatusCode = [string]$f.StatusCode; Category = [string]$f.Category; Target = [string]$f.Target
            Endpoint = [string]$f.Endpoint; RelatedCA = [string]$f.RelatedCA; Message = [string]$f.Message; Confidence = [string]$f.Confidence
            Diagnosis = $(if ($topic) { [pscustomobject]@{ Topic = $topic } } else { $null }); ConfirmedCauses = $causes }
    }
    # D28 (FIX-7 V1-01): a report rebuilt from a results file (Export-MspkiReportFromResults) prints no script.
    try { return (Get-MspkiFixScriptState -Finding $probe -SavedReport:$SavedReport) } catch { return $none }
}

function Get-MspkiHtmlFixView {
    <#
    .SYNOPSIS
    The fix scripts that are offered on a finding, for the report: the Views of Get-MspkiHtmlFixState. Empty for a pass and when the
    run confirmed no cause that an offerable script repairs.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Finding, [AllowNull()]$Diagnosis = $null, [switch]$SavedReport)
    return @((Get-MspkiHtmlFixState -Finding $Finding -Diagnosis $Diagnosis -SavedReport:$SavedReport).Views)
}

function New-MspkiHtmlFixNote {
    <#
    .SYNOPSIS
    The quiet line of report.html for a finding that is offered no script but has something honest to say: a proven script for this
    problem is being revised, or this run did not confirm the cause a script repairs. Encoded text only; '' for every other state.
    #>
    [CmdletBinding()]
    param([AllowNull()]$State)
    if ($null -eq $State -or [string]$State.State -notin @('UnderRevision', 'NotConfirmed', 'SavedReport')) { return '' }
    return ('<div class="fx fxq"><p><b>{0}</b> {1} {2}</p></div>' -f (ConvertTo-MspkiHtmlText $State.Heading), (ConvertTo-MspkiHtmlText $State.Why), (ConvertTo-MspkiHtmlText $State.Text))
}
function New-MspkiHtmlFixScript {
    <#
    .SYNOPSIS
    The fix-script block of one finding in report.html (GUI-2 B6; FINISH-1; docs/GUI-DESIGN.md section 12.6), in the order of the
    window's fix-script screen: the cause the script repairs and what this run observed for it, FIRST; then why it happens, why the fix
    works, what the script refuses to do, risk and restart impact, how to undo and what security software may report (all before the
    script), rights and place, the values and the command line, the script, how to verify, the lab proof and the honest line.
    Everything is encoded text: the report holds no button, link or code
    that could act on the script. A REMOVAL script is never printed here (owner decision D25): the report cannot take the typed
    confirmation that the CA is retired, so it shows the cause, the proof and the risk, and sends the reader to the window.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$View)
    $v = $View
    # (Every value goes through ConvertTo-MspkiHtmlText by name: this function holds no dynamic call, which a test checks.)
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.AppendFormat('<div class="fx"><h4>Fix script for a confirmed cause: {0} <span class="fxid">{1}</span></h4>', (ConvertTo-MspkiHtmlText $v.Title), (ConvertTo-MspkiHtmlText $v.Id))
    [void]$sb.AppendFormat('<p class="fxcause"><b>{0}</b><br>{1}</p>', (ConvertTo-MspkiHtmlText $v.RepairsLine), (ConvertTo-MspkiHtmlText $v.ConfirmedLine))
    if ([bool]$v.Optional) { [void]$sb.AppendFormat('<p class="dgb">{0}</p>', (ConvertTo-MspkiHtmlText $v.OptionalText)) }
    if ([bool]$v.IsRemoval) {
        [void]$sb.AppendFormat('<p class="fxrm"><b>Removal script.</b> {0}</p>', (ConvertTo-MspkiHtmlText $v.ConfirmWhy))
        [void]$sb.AppendFormat('<span class="dgk">Risk and impact</span><p><span class="fxp fxp-{0}">{1}</span> {2}</p><p><span class="fxp fxp-{3}">{4}</span> {5}</p>',
            (ConvertTo-MspkiHtmlText $v.RiskLevel), (ConvertTo-MspkiHtmlText $v.RiskPill), (ConvertTo-MspkiHtmlText $v.RiskWhy), (ConvertTo-MspkiHtmlText $v.RestartKind), (ConvertTo-MspkiHtmlText $v.RestartPill), (ConvertTo-MspkiHtmlText $v.RestartWhy))
        [void]$sb.AppendFormat('<p class="dgb">This report does not print a removal script. Open this finding ({0}) in the window: there you confirm in words that {1} is retired, and only then can the script be copied or saved. The tool never runs it.</p></div>', (ConvertTo-MspkiHtmlText $v.FindingId), (ConvertTo-MspkiHtmlText $v.RetiredWhat))
        return $sb.ToString()
    }
    [void]$sb.Append('<p class="dgb">This report shows the script as text. Nothing runs it: read it, then run it yourself where it belongs.</p>')
    [void]$sb.AppendFormat('<span class="dgk">Why it happens</span><p>{0}</p>', (ConvertTo-MspkiHtmlText $v.WhyItHappens))
    [void]$sb.AppendFormat('<span class="dgk">Why the fix works</span><p>{0}</p>', (ConvertTo-MspkiHtmlText $v.WhyTheFixWorks))
    if ([string]$v.Safety) { [void]$sb.AppendFormat('<span class="dgk">What the script refuses to do</span><p>{0}</p>', (ConvertTo-MspkiHtmlText $v.Safety)) }
    [void]$sb.AppendFormat('<span class="dgk">Risk and impact</span><p><span class="fxp fxp-{0}">{1}</span> {2}</p><p><span class="fxp fxp-{3}">{4}</span> {5}</p>',
        (ConvertTo-MspkiHtmlText $v.RiskLevel), (ConvertTo-MspkiHtmlText $v.RiskPill), (ConvertTo-MspkiHtmlText $v.RiskWhy), (ConvertTo-MspkiHtmlText $v.RestartKind), (ConvertTo-MspkiHtmlText $v.RestartPill), (ConvertTo-MspkiHtmlText $v.RestartWhy))
    [void]$sb.AppendFormat('<span class="dgk">How to undo</span><p>{0}</p>', (ConvertTo-MspkiHtmlText $v.HowToUndo))
    [void]$sb.AppendFormat('<span class="dgk">What your security software may report</span><p>{0}</p>', (ConvertTo-MspkiHtmlText $v.SecurityNote))
    [void]$sb.AppendFormat('<span class="dgk">Rights needed</span><p>{0}</p>', (ConvertTo-MspkiHtmlText $v.RightsNeeded))
    [void]$sb.AppendFormat('<span class="dgk">Where to run it</span><p>{0}{1}</p>', (ConvertTo-MspkiHtmlText $v.WhereToRun), $(if ([string]$v.HostInFinding) { ' <b>In this finding: {0}</b>' -f (ConvertTo-MspkiHtmlText $v.HostInFinding) } else { '' }))
    [void]$sb.AppendFormat('<span class="dgk">Values</span><p>{0}</p>', (ConvertTo-MspkiHtmlText $v.LeftText))
    if (@($v.Parameters).Count -gt 0) {
        [void]$sb.Append('<table class="fxv"><tr><th>Value</th><th>As shown</th><th>Where it comes from</th><th>What it is</th></tr>')
        foreach ($p in @($v.Parameters)) { [void]$sb.AppendFormat('<tr><td><code>{0}</code></td><td><code>{1}</code></td><td class="fxk-{2}">{3}</td><td>{4}</td></tr>', (ConvertTo-MspkiHtmlText $p.Name), (ConvertTo-MspkiHtmlText $p.Shown), (ConvertTo-MspkiHtmlText $p.Kind), (ConvertTo-MspkiHtmlText $p.KindText), (ConvertTo-MspkiHtmlText $p.Description)) }
        [void]$sb.Append('</table>')
    }
    [void]$sb.AppendFormat('<span class="dgk">Run it like this</span><pre class="fxr">{0}</pre>', (ConvertTo-MspkiHtmlText $v.Command))
    if ([int]$v.LeftToFill -gt 0) { [void]$sb.Append('<p class="dgb">A value written &lt;REPLACE-ME:Name&gt; is yours to fill: PowerShell refuses the line until every one is replaced.</p>') }
    [void]$sb.AppendFormat('<span class="dgk">The script ({0}, {1} lines)</span><pre class="fxs">{2}</pre>', (ConvertTo-MspkiHtmlText $v.ScriptName), [int]$v.ScriptLines, (ConvertTo-MspkiHtmlText $v.Script))
    [void]$sb.AppendFormat('<span class="dgk">How to verify</span><p>{0}</p>', (ConvertTo-MspkiHtmlText $v.HowToVerify))
    [void]$sb.AppendFormat('<p class="fxl"><b>{0}.</b> {1}</p><p class="fxh">{2}</p></div>', (ConvertTo-MspkiHtmlText $v.ProvenText), (ConvertTo-MspkiHtmlText $v.ProofLine), (ConvertTo-MspkiHtmlText $v.Honest))
    return $sb.ToString()
}

function ConvertTo-MspkiHtmlFinding {
    <#
    .SYNOPSIS
    Renders one finding: a summary row plus the details (fields, sources, layers, evidence, remediation, notes).
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Finding, [switch]$SavedReport)
    $f = $Finding
    $e = { param($v) ConvertTo-MspkiHtmlText $v }
    $search = ((@($f.Id, $f.Status, $f.StatusCode, $f.Category, $f.Role, $f.Target, $f.Endpoint, $f.RelatedCA, $f.Message, ($f.Sources -join ' '), ($f.Evidence -join ' ')) |
        ForEach-Object { [string]$_ }) -join ' ').ToLowerInvariant()
    if ($search.Length -gt 4000) { $search = $search.Substring(0, 4000) }
    # GUI-2 B6, FINISH-1: the fix scripts offered on this finding (a cause its run confirmed), or the honest line when none is.
    $dg = Get-MspkiFindingDiagnosis -Finding $f
    $fxState = Get-MspkiHtmlFixState -Finding $f -Diagnosis $dg -SavedReport:$SavedReport
    $fx = @($fxState.Views)
    if ($fx.Count -gt 0) { $search = 'fix script confirmed cause ' + $search; if ($search.Length -gt 4000) { $search = $search.Substring(0, 4000) } }
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.AppendFormat('<details class="f" id="{0}" data-status="{1}" data-category="{2}" data-confidence="{3}" data-scope="{4}" data-code="{5}" data-fix="{7}" data-search="{6}">',
        (& $e $f.Id), (& $e $f.Status), (& $e $f.Category), (& $e $f.Confidence), (& $e $f.Scope), (& $e $f.StatusCode), (& $e $search), $(if ($fx.Count -gt 0) { '1' } else { '0' }))
    [void]$sb.AppendFormat('<summary><span class="id">{0}</span>{1}<span class="code">{2}</span>{3}<span class="muted">{4}</span><span class="msg">{6}{5}</span></summary>',
        (& $e $f.Id), (New-MspkiHtmlStatusBadge $f.Status), (& $e $f.StatusCode), (New-MspkiHtmlConfidenceBadge $f.Confidence), (& $e $f.Category), (& $e $f.Message),
        $(if ($fx.Count -gt 0) { '<span class="chip fxc">Fix script</span> ' } else { '' }))
    [void]$sb.Append('<div class="fd"><dl>')
    foreach ($row in @(@('Target', $f.Target), @('Endpoint', $f.Endpoint), @('Related CA', $f.RelatedCA), @('Role', $f.Role), @('Scope', $f.Scope),
                       @('Stage', $f.Stage), @('Severity', $f.Severity), @('Time (UTC)', $f.Timestamp))) {
        if ($row[1]) { [void]$sb.AppendFormat('<dt>{0}</dt><dd>{1}</dd>', $row[0], (& $e $row[1])) }
    }
    [void]$sb.Append('</dl>')
    [void]$sb.Append('<h4>Sources</h4><div>')
    foreach ($s in @($f.Sources)) { [void]$sb.AppendFormat('<span class="chip">{0}</span>', (& $e $s)) }
    [void]$sb.AppendFormat('</div><h4>Confidence</h4><div>{0}</div>', (New-MspkiHtmlConfidenceBadge $f.Confidence))
    [void]$sb.Append('<h4>Layers</h4><div class="layers">')
    foreach ($l in @('DiscoveryStatus', 'DnsStatus', 'TcpStatus', 'HttpStatus', 'RedirectStatus', 'TlsStatus', 'ContentStatus', 'ChainStatus')) {
        $v = [string]$f.$l
        if (-not $v) { $v = 'NotTested' }
        [void]$sb.AppendFormat('<span class="l-{0}">{1}: {0}</span>', (& $e $v), ($l -replace 'Status$', ''))
    }
    [void]$sb.Append('</div>')
    if (@($f.Evidence).Count -gt 0) {
        [void]$sb.Append('<h4>Evidence</h4><ul>')
        foreach ($x in @($f.Evidence)) { [void]$sb.AppendFormat('<li>{0}</li>', (& $e $x)) }
        [void]$sb.Append('</ul>')
    }
    # The fix scripts for confirmed causes first (with several, each names the cause it repairs: the reader chooses), or the honest
    # line; then the probable causes and the guided steps.
    if ($fx.Count -gt 1) { [void]$sb.AppendFormat('<p class="dgb"><b>{0}.</b> {1}</p>', (& $e $fxState.Heading), (& $e $fxState.Text)) }
    foreach ($v in $fx) { [void]$sb.Append((New-MspkiHtmlFixScript -View $v)) }
    if ($fx.Count -eq 0) { [void]$sb.Append((New-MspkiHtmlFixNote -State $fxState)) }
    if ($null -ne $dg) { [void]$sb.Append((New-MspkiHtmlDiagnosis -Diagnosis $dg)) }
    if ($f.Remediation) { [void]$sb.AppendFormat('<h4>Remediation</h4><div>{0}</div>', (& $e $f.Remediation)) }
    if ($f.Notes) { [void]$sb.AppendFormat('<h4>Notes</h4><div>{0}</div>', (& $e $f.Notes)) }
    [void]$sb.Append('</div></details>')
    return $sb.ToString()
}

function New-MspkiHtmlCoverage {
    <#
    .SYNOPSIS
    The "What this run checked" part of the report summary, from the coverage model (Get-MspkiRunCoverage): how many checks ran, why
    not all, per area the checks that did not fully run with their state in words (refused, could not be done, not attempted, partly),
    and what this tool never checks. Refused, skipped and not applicable stay apart.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Coverage)
    $e = { param($v) ConvertTo-MspkiHtmlText $v }
    $word = @{ Partial = 'Partly'; Refused = 'Refused'; Failed = 'Could not be done'; NotAttempted = 'Not attempted' }
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.Append('<h3 id="coverage">What this run checked</h3><div class="card" style="overflow-x:auto">')
    [void]$sb.AppendFormat('<p><b>{0}</b>', (& $e ([string]$Coverage.Text)))
    $reasons = @($Coverage.Reasons | Where-Object { $_ })
    if ([string]$Coverage.State -ne 'Full' -and $reasons.Count -gt 0) {
        [void]$sb.Append(' Not everything was checked:</p><ul>')
        foreach ($r in $reasons) { $t = ([string]$r).TrimEnd('.'); [void]$sb.AppendFormat('<li>{0}.</li>', (& $e ($t.Substring(0, 1).ToUpperInvariant() + $t.Substring(1)))) }
        [void]$sb.Append('</ul>')
    }
    else { [void]$sb.Append('</p>') }
    # FINISH-1 B1 (owner decision D27): the administrator-only checks that were not read, by name. A health score or a verdict that
    # rests on this run is partial: those checks can only add findings.
    $gap = $null
    if ($null -ne $Coverage.PSObject.Properties['AdminOnly']) { $gap = $Coverage.AdminOnly }
    if ($null -ne $gap -and [int]$gap.NotRead -gt 0) {
        [void]$sb.AppendFormat('<p><b>Administrator-only checks not read.</b> {0} These checks can only add findings: the health of this PKI, and a score computed from this run, can only be the same or lower when they are read.</p>', (& $e ([string]$gap.Text)))
    }
    [void]$sb.Append('<table><thead><tr><th>Area</th><th class="n">Checks ran</th><th>Not fully checked</th></tr></thead><tbody>')
    foreach ($a in @($Coverage.Areas | Where-Object { $null -ne $_ })) {
        $gaps = New-Object System.Text.StringBuilder
        foreach ($c in @($a.Checks | Where-Object { $null -ne $_ -and $word.ContainsKey([string]$_.State) })) {
            [void]$gaps.AppendFormat('<div><b>{0}</b>: {1}.{2}</div>', (& $e $word[[string]$c.State]), (& $e ([string]$c.What).TrimEnd('.')), $(if ([string]$c.Detail) { ' ' + (& $e ([string]$c.Detail)) } else { '' }))
        }
        $ranText = $(if ([string]$a.State -eq 'NotApplicable') { 'nothing to check' } else { '{0} of {1}' -f [int]$a.Ran, [int]$a.Total })
        [void]$sb.AppendFormat('<tr><td>{0}</td><td class="n">{1}</td><td>{2}</td></tr>', (& $e ([string]$a.Name)), (& $e $ranText), $(if ($gaps.Length -gt 0) { $gaps.ToString() } elseif ([string]$a.State -eq 'NotApplicable') { '<span class="muted">not applicable</span>' } else { '<span class="muted">every check ran</span>' }))
    }
    [void]$sb.Append('</tbody></table>')
    $beyond = New-Object System.Collections.ArrayList
    foreach ($a in @($Coverage.Areas | Where-Object { $null -ne $_ })) { foreach ($b in @($a.Beyond | Where-Object { $null -ne $_ })) { $t = '{0}|{1}' -f [string]$b.Short, [string]$b.Text; if (-not $beyond.Contains($t)) { [void]$beyond.Add($t) } } }
    if ($beyond.Count -gt 0) {
        [void]$sb.Append('<h4>Not covered by this tool</h4><ul>')
        foreach ($x in $beyond) { $p = $x -split '\|', 2; [void]$sb.AppendFormat('<li><b>{0}</b>: {1}</li>', (& $e $p[0]), (& $e $p[1])) }
        [void]$sb.Append('</ul>')
    }
    [void]$sb.Append('<div class="small muted">Refused = the account running the tool was turned down. Could not be done = tried and did not work (unreachable, a service not running, cause not known, HTTPS broken). Not attempted = not tried in this run. Partly = for some CAs or hosts only. "Not applicable" (nothing to check) and "not covered by this tool" are not counted as checks.</div></div>')
    return $sb.ToString()
}

function New-MspkiHtmlOptions {
    [CmdletBinding()]
    param([string[]]$Values, [string]$AllLabel)
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.AppendFormat('<option value="">{0}</option>', (ConvertTo-MspkiHtmlText $AllLabel))
    foreach ($v in @($Values | Where-Object { $_ } | Sort-Object -Unique)) { [void]$sb.AppendFormat('<option value="{0}">{0}</option>', (ConvertTo-MspkiHtmlText $v)) }
    return $sb.ToString()
}

function ConvertTo-MspkiReportInput {
    <#
    .SYNOPSIS
    FIX-15 (owner decision D61, CHECK-3A C3-03): makes the data of a results file that was edited or is partly unreadable safe to report.
    Keeps everything readable; drops what is not (an entry of the findings list that is not a finding, a diagnosis that is not one, run
    details that are missing) and names it in plain words. Values that should be one text but are not (a status that is a list) are
    shown as text and named. Copies; never changes the caller's objects. Pure.
    .OUTPUTS
    { RunInfo; Inventory; Findings; Unread (plain phrases, empty when everything was readable) }
    #>
    [CmdletBinding()]
    param([AllowNull()]$RunInfo, [AllowNull()]$Inventory, [AllowNull()][AllowEmptyCollection()][object[]]$Findings = @())
    $unread = New-Object System.Collections.ArrayList
    $isObject = { param($o) $null -ne $o -and $o -isnot [string] -and $o -isnot [System.ValueType] -and $o -isnot [System.Array] }
    if (-not (& $isObject $RunInfo)) {
        [void]$unread.Add('the run details')
        $RunInfo = [pscustomobject]@{ Tool = $script:MspkiToolName; ToolVersion = ''; StartedUtc = 'not known'; Completed = $null; Methods = @(); StageTimings = @(); Limits = @() }
    }
    if ($null -ne $Inventory -and -not (& $isObject $Inventory)) { [void]$unread.Add('the inventory (CAs, certificates and addresses)'); $Inventory = $null }
    $known = @('Critical', 'Fail', 'Error', 'Warning', 'Information', 'Pass', 'Skipped', 'NotApplicable')
    $texts = @('Id', 'Status', 'StatusCode', 'Category', 'Confidence', 'Scope', 'Role', 'Target', 'Endpoint', 'RelatedCA', 'Message', 'Stage', 'Severity', 'Timestamp', 'Remediation', 'Notes')
    $notFinding = 0
    $out = New-Object System.Collections.ArrayList
    foreach ($f in @($Findings)) {
        if ($null -eq $f) { continue }
        if ($f -is [System.Collections.IDictionary]) { $f = [pscustomobject]$f }
        if (-not (& $isObject $f) -or ($null -eq $f.PSObject.Properties['Message'] -and $null -eq $f.PSObject.Properties['Status'])) { $notFinding++; continue }
        $o = [ordered]@{}
        foreach ($p in $f.PSObject.Properties) { $o[$p.Name] = $p.Value }
        $bad = New-Object System.Collections.ArrayList
        foreach ($n in $texts) {
            if (-not $o.Contains($n) -or $null -eq $o[$n] -or $o[$n] -is [string]) { continue }
            if ($o[$n] -is [System.ValueType]) { $o[$n] = [string]$o[$n]; continue }
            $o[$n] = (@($o[$n]) | ForEach-Object { [string]$_ }) -join ', '
            [void]$bad.Add($(if ($n -eq 'Status') { 'its status' } else { 'its ' + $n.ToLowerInvariant() }))
        }
        if ([string]$o['Status'] -and $known -notcontains [string]$o['Status'] -and $bad -notcontains 'its status') { [void]$bad.Add('its status') }
        foreach ($n in @('Evidence', 'Sources')) { if ($o.Contains($n) -and $null -ne $o[$n]) { $o[$n] = [string[]]@(@($o[$n]) | Where-Object { $null -ne $_ } | ForEach-Object { [string]$_ }) } }
        if ($o.Contains('Diagnosis') -and $null -ne $o['Diagnosis'] -and -not (& $isObject $o['Diagnosis'])) { $o['Diagnosis'] = $null; [void]$bad.Add('its probable causes') }
        $g = [pscustomobject]$o
        if ($bad.Count -gt 0) { [void]$unread.Add(('{0} ({1})' -f $(if ([string]$g.Id) { 'finding ' + [string]$g.Id } else { 'a finding without an id' }), ($bad -join ', '))) }
        [void]$out.Add($g)
    }
    if ($notFinding -gt 0) { [void]$unread.Insert(0, ('{0} {1} in the findings list that {2} not findings' -f $notFinding, $(if ($notFinding -eq 1) { 'entry' } else { 'entries' }), $(if ($notFinding -eq 1) { 'is' } else { 'are' }))) }
    return [pscustomobject]@{ RunInfo = $RunInfo; Inventory = $Inventory; Findings = @($out); Unread = @($unread) }
}

function New-MspkiHtmlFindingFallback {
    # FIX-15 (D61): a finding whose full details could not be shown: its id, status, code, category, message and evidence as text.
    param($Finding)
    $f = $Finding
    $e = { param($v) ConvertTo-MspkiHtmlText $v }
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.AppendFormat('<details class="f" id="{0}" data-status="{1}" data-category="{2}" data-code="{3}" data-fix="0" data-search="{4}"><summary><span class="id">{0}</span><span class="badge">{1}</span><span class="code">{3}</span><span class="muted">{2}</span><span class="msg">{5}</span></summary>',
        (& $e $f.Id), (& $e $f.Status), (& $e $f.Category), (& $e $f.StatusCode), (& $e ([string]$f.Message).ToLowerInvariant()), (& $e $f.Message))
    [void]$sb.Append('<div class="fd"><p class="dgb">Part of this finding could not be read from the results file; what could be read is shown.</p>')
    $ev = @($f.Evidence | Where-Object { $null -ne $_ })
    if ($ev.Count -gt 0) { [void]$sb.Append('<h4>Evidence</h4><ul>'); foreach ($x in $ev) { [void]$sb.AppendFormat('<li>{0}</li>', (& $e ([string]$x))) }; [void]$sb.Append('</ul>') }
    [void]$sb.Append('</div></details>')
    return $sb.ToString()
}

function Get-MspkiReportHtml {
    <#
    .SYNOPSIS
    Builds the complete report.html text from run info, inventory, findings and the exit code. -SavedReport: the findings come from a
    results file, not from the run that is writing the report: no fix script is printed (owner decision D28, FIX-7 V1-01). FIX-15 (D61):
    a results file that was edited or is partly unreadable still gets a report of everything readable, with one plain line that names
    what could not be read.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][AllowNull()]$RunInfo,
        [AllowNull()]$Inventory = $null,
        [AllowNull()][AllowEmptyCollection()][object[]]$Findings = @(),
        [int]$ExitCode = 0,
        [switch]$SavedReport
    )
    $unread = New-Object System.Collections.ArrayList
    if ($SavedReport -or $null -eq $RunInfo) {
        $safe = ConvertTo-MspkiReportInput -RunInfo $RunInfo -Inventory $Inventory -Findings $Findings
        $RunInfo = $safe.RunInfo; $Inventory = $safe.Inventory; $Findings = @($safe.Findings)
        foreach ($u in @($safe.Unread)) { [void]$unread.Add($u) }
    }
    $all = @($Findings | Where-Object { $null -ne $_ })
    $e = { param($v) ConvertTo-MspkiHtmlText $v }
    $sum = Get-MspkiFindingSummary -Findings $all
    $completed = $true
    if ($null -ne $RunInfo.Completed) { $completed = [bool]$RunInfo.Completed }
    $exit = Get-MspkiExitCodeInfo -Code $ExitCode -Findings $all -Completed $completed
    $tree = Get-MspkiDiscoveryTree -Inventory $Inventory -Findings $all -RunInfo $RunInfo
    $forest = [string]$RunInfo.Forest
    if (-not $forest -and $null -ne $Inventory -and $null -ne $Inventory.AdContext) { $forest = [string]$Inventory.AdContext.Forest }
    $domain = [string]$RunInfo.Domain

    $sb = New-Object System.Text.StringBuilder
    [void]$sb.Append("<!DOCTYPE html>`n<html lang=""en""><head><meta charset=""utf-8"">`n")
    [void]$sb.Append("<meta name=""viewport"" content=""width=device-width,initial-scale=1"">`n")
    [void]$sb.Append("<meta http-equiv=""Content-Security-Policy"" content=""default-src 'none'; style-src 'unsafe-inline'; script-src 'unsafe-inline'; img-src data:"">`n")
    [void]$sb.AppendFormat("<title>MSPKI Health Check{0}</title>`n", $(if ($forest) { ' - ' + (& $e $forest) } else { '' }))
    [void]$sb.Append("<style>`n").Append((Get-MspkiReportCss)).Append("`n</style></head><body>`n")

    # --- header
    [void]$sb.Append('<header class="top"><div class="wrap"><div>')
    [void]$sb.AppendFormat('<h1>MSPKI Health Check</h1><div class="sub">{0}{1}{2} &middot; run started {3} UTC &middot; {4} {5}</div>',
        $(if ($forest) { 'Forest ' + (& $e $forest) } else { 'Forest not discovered' }), $(if ($domain) { ' &middot; domain ' + (& $e $domain) } else { '' }), '',
        (& $e $RunInfo.StartedUtc), (& $e $RunInfo.Tool), (& $e $RunInfo.ToolVersion))
    [void]$sb.Append('</div><div><button class="btn" id="theme" type="button" title="Switch light or dark">Light / dark</button></div></div>')
    [void]$sb.Append('<nav class="tabs" aria-label="Report sections"><a href="#summary">Summary</a><a href="#map">Discovery Map</a><a href="#template-matrix">CAs and templates</a><a href="#endpoints">Addresses</a><a href="#local-certificates">This computer</a><a href="#rights">Rights</a><a href="#quantum">Quantum Readiness</a><a href="#findings">Findings and evidence</a><a href="#run">Run details</a></nav></header>')
    [void]$sb.Append('<main>')

    # --- summary
    [void]$sb.Append('<section id="summary"><h2>Summary</h2>')
    # FIX-15 (D61): the one plain line that names what could not be read is inserted here at the end (findings are read further down).
    # Only the position is kept: no marker text that loaded data could ever imitate, and no random id (the demo's simulation boundary).
    $unreadAt = $sb.Length
    if (-not $completed) {
        [void]$sb.Append('<div class="warnbox"><b>This run did not finish.</b> The results below are partial.</div>')
    }
    $st = $sum.ByStatus
    $tile = { param($cls, $n, $label, $filter, $code = '', $notCode = '')
        '<button type="button" class="tile {0}" data-filter="{1}"{4}{5}><b>{2}</b><span>{3}</span></button>' -f $cls, $filter, $n, $label,
            $(if ($code) { ' data-code="{0}"' -f $code } else { '' }), $(if ($notCode) { ' data-notcode="{0}"' -f $notCode } else { '' }) }
    [void]$sb.Append('<div class="tiles">')
    [void]$sb.Append((& $tile '' $sum.Total 'All findings' ''))
    [void]$sb.Append((& $tile 's-crit' ([int]$st.Critical + [int]$st.Fail) 'Critical / Fail' 'Critical,Fail'))
    [void]$sb.Append((& $tile 's-warn' $st.Warning 'Warning' 'Warning'))
    [void]$sb.Append((& $tile '' $st.Error 'Error' 'Error'))
    [void]$sb.Append((& $tile 's-info' $st.Information 'Information' 'Information'))
    [void]$sb.Append((& $tile 's-pass' $st.Pass 'Pass' 'Pass'))
    # FIX-1 item 3.2 (A5-06): a read that was refused, a check that was skipped or could not be made, and "not applicable" are three
    # different things and get a tile each (they were one number, "Skipped / N/A").
    $refusedCount = @($all | Where-Object { [string]$_.StatusCode -eq 'PERMISSION_DENIED' -and [string]$_.Status -eq 'Skipped' }).Count
    [void]$sb.Append((& $tile '' $refusedCount 'Refused (no permission)' 'Skipped' 'PERMISSION_DENIED'))
    [void]$sb.Append((& $tile '' ([int]$st.Skipped - $refusedCount) 'Skipped or could not check' 'Skipped' '' 'PERMISSION_DENIED'))
    [void]$sb.Append((& $tile '' ([int]$st.NotApplicable) 'Not applicable' 'NotApplicable'))
    [void]$sb.Append('</div>')
    # GUI-2 B6, FINISH-1: how many findings are offered a fix script, that is, their run confirmed a cause an offerable script repairs (each shows it under "Findings and evidence"; searching "fix script" lists them). Nothing else is counted.
    $fixCount = 0
    foreach ($x in $all) { try { if (@(Get-MspkiHtmlFixView -Finding $x -Diagnosis $(if ([string]$x.Status -in @('Pass', 'NotApplicable')) { $null } else { Get-MspkiFindingDiagnosis -Finding $x }) -SavedReport:$SavedReport).Count -gt 0) { $fixCount++ } } catch { $null = $_ } }
    [void]$sb.AppendFormat('<p class="fxsum">{0}</p>', $(if ($SavedReport) { 'This report was rebuilt from a results file, so it shows no fix script: scripts are offered only for causes confirmed by a check run live on this computer.' } elseif ($fixCount -eq 0) { 'No finding of this run has a fix script: a script is offered only for a cause that the run itself confirmed.' }
            elseif ($fixCount -eq 1) { '1 finding has a fix script for a cause this run confirmed: a script proven in a lab that you can read here and run yourself. Search the findings for "fix script".' }
            else { '{0} findings have a fix script for a cause this run confirmed: scripts proven in a lab that you can read here and run yourself. Search the findings for "fix script".' -f $fixCount }))

    # PQC-1 (docs/PQC-DESIGN.md section 9): the one Quantum Readiness line of the executive summary (never part of the score).
    $qrLine = ''; try { $qrLine = Get-MspkiQuantumExecutiveLine -Inventory $Inventory } catch { $qrLine = '' }
    if ($qrLine) { [void]$sb.AppendFormat('<p><a href="#quantum">{0}</a></p>', (& $e $qrLine)) }
    [void]$sb.Append('<div class="grid g2" style="margin-top:14px">')
    # exit code
    [void]$sb.AppendFormat('<div class="card exit exit-{0}"><div class="code">{0}</div><div><b>{1}</b><div class="muted">{2}</div>', $exit.Code, (& $e $exit.Name), (& $e $exit.Meaning))
    if ($exit.Note) { [void]$sb.AppendFormat('<div class="small">{0}</div>', (& $e $exit.Note)) }
    if ($exit.DriverCount -gt 0) {
        [void]$sb.AppendFormat('<div class="small">Decided by {0} finding(s): ', $exit.DriverCount)
        foreach ($id in @($exit.DriverIds | Select-Object -First 12)) { [void]$sb.AppendFormat('<a href="#{0}">{0}</a> ', (& $e $id)) }
        [void]$sb.Append('</div>')
    }
    [void]$sb.Append('</div></div>')
    # confidence
    $tot = [math]::Max(1, [int]$sum.Total)
    [void]$sb.Append('<div class="card"><b>Confidence</b><div class="bar" role="img" aria-label="Findings by confidence">')
    foreach ($c in @('Confirmed', 'Referenced', 'Inferred', 'Unknown')) {
        $n = [int]$sum.ByConfidence.$c
        if ($n -gt 0) { [void]$sb.AppendFormat('<i class="c-{0}" style="width:{1}%" title="{0}: {2}"></i>', $c, [math]::Round(100.0 * $n / $tot, 2).ToString([System.Globalization.CultureInfo]::InvariantCulture), $n) }
    }
    [void]$sb.Append('</div><div class="legend small">')
    foreach ($c in @('Confirmed', 'Referenced', 'Inferred', 'Unknown')) {
        [void]$sb.AppendFormat('<span><i class="dot c-{0}" style="background:var(--{1})"></i>{0} {2}</span>', $c, $(switch ($c) { 'Confirmed' { 'pass' } 'Referenced' { 'info' } 'Inferred' { 'warn' } default { 'skip' } }), [int]$sum.ByConfidence.$c)
    }
    [void]$sb.Append('</div><div class="small muted" style="margin-top:6px">Confirmed = authoritative and validated. Referenced = named by a certificate, CRL, AD object or policy. Inferred = strong evidence, not validated.</div></div>')
    [void]$sb.Append('</div>')

    # FIX-1 item 3.2 (A5-06): what this run checked, from the same coverage model as results.json, the window and the summary.
    $cov = $null
    try { $cov = Get-MspkiRunCoverage -Findings $all -RunInfo $RunInfo -Inventory $Inventory }
    catch { Write-MspkiLog -Level Warning -Message ('Coverage section of the report not built: {0}' -f $_.Exception.Message) }
    if ($null -ne $cov) { [void]$sb.Append((New-MspkiHtmlCoverage -Coverage $cov)) }

    # by category
    [void]$sb.Append('<h3>Findings by category</h3><div class="card" style="overflow-x:auto"><table><thead><tr><th>Category</th><th class="n">Total</th><th class="n">Critical/Fail</th><th class="n">Warning</th><th class="n">Error</th><th class="n">Information</th><th class="n">Pass</th></tr></thead><tbody>')
    foreach ($cat in @($all | Group-Object Category | Sort-Object Name)) {
        $g = @($cat.Group)
        $cnt = { param($names) @($g | Where-Object { $names -contains $_.Status }).Count }
        [void]$sb.AppendFormat('<tr><td>{0}</td><td class="n">{1}</td><td class="n">{2}</td><td class="n">{3}</td><td class="n">{4}</td><td class="n">{5}</td><td class="n">{6}</td></tr>',
            (& $e $cat.Name), $g.Count, (& $cnt @('Critical', 'Fail')), (& $cnt @('Warning')), (& $cnt @('Error')), (& $cnt @('Information')), (& $cnt @('Pass')))
    }
    [void]$sb.Append('</tbody></table></div>')

    # needs attention
    $attention = @($all | Where-Object { (Get-MspkiStatusRank $_.Status) -ge 4 } |
        Sort-Object @{ Expression = { Get-MspkiStatusRank $_.Status }; Descending = $true }, Id | Select-Object -First 15)
    [void]$sb.Append('<h3>Needs attention</h3>')
    if ($attention.Count -eq 0) { [void]$sb.Append('<p class="muted">No warnings, failures or errors were found.</p>') }
    else {
        [void]$sb.Append('<div class="card" style="overflow-x:auto"><table><thead><tr><th>Finding</th><th>Status</th><th>Code</th><th>Target</th><th>What</th></tr></thead><tbody>')
        foreach ($a in $attention) {
            [void]$sb.AppendFormat('<tr><td><a href="#{0}">{0}</a></td><td>{1}</td><td class="mono">{2}</td><td>{3}</td><td>{4}</td></tr>',
                (& $e $a.Id), (New-MspkiHtmlStatusBadge $a.Status), (& $e $a.StatusCode), (& $e $a.Target), (& $e $a.Message))
        }
        [void]$sb.Append('</tbody></table></div>')
    }
    [void]$sb.Append('</section>')

    # --- discovery map
    [void]$sb.Append('<section id="map"><h2>Discovery Map</h2>')
    [void]$sb.Append('<p class="muted">Forest, CAs, CA certificates and the links followed from them. Each node shows how sure the tool is and where the information came from; a link used by several certificates appears once.</p>')
    [void]$sb.Append('<div class="toolbar"><label><input type="checkbox" id="tproblems"> Only branches with warnings or worse</label><button class="btn" type="button" id="texpand">Expand all</button><button class="btn" type="button" id="tcollapse">Collapse</button></div>')
    [void]$sb.Append('<div class="card"><ul class="tree" id="tree">').Append((ConvertTo-MspkiHtmlNode -Node $tree)).Append('</ul></div></section>')

    # --- CAs and templates (REQUIREMENTS CT-01 to CT-04)
    $matrix = ''
    try { $matrix = New-MspkiHtmlTemplateMatrix -Inventory $Inventory }
    catch { Write-MspkiLog -Level Warning -Message ('Template matrix section of the report not built: {0}' -f $_.Exception.Message) }
    # FIX-4 D1: the CA hierarchy (every CA under its root) opens the "CAs and templates" section.
    $hierHtml = ''
    try { $hierHtml = New-MspkiHtmlHierarchy -Inventory $Inventory -Findings $all } catch { Write-MspkiLog -Level Warning -Message ('CA hierarchy block of the report not built: {0}' -f $_.Exception.Message) }
    if ($matrix -and $hierHtml) { $matrix = $matrix.Replace('<h2>CAs and templates</h2>', '<h2>CAs and templates</h2>' + $hierHtml) }
    [void]$sb.Append($matrix)

    # --- FIX-5 C1 (PW-3, PW-4, PW-6, PW-8): what the run found and contacted, this computer's certificates, which right unlocks which check
    try { [void]$sb.Append((New-MspkiHtmlEndpoints -Inventory $Inventory -Findings $all)) }
    catch { Write-MspkiLog -Level Warning -Message ('Report section "Addresses" not built: {0}' -f $_.Exception.Message) }
    try { [void]$sb.Append((New-MspkiHtmlLocalCertificates -Inventory $Inventory)) }
    catch { Write-MspkiLog -Level Warning -Message ('Report section "This computer" not built: {0}' -f $_.Exception.Message) }
    try { [void]$sb.Append((New-MspkiHtmlDecommission -Inventory $Inventory)) }
    catch { Write-MspkiLog -Level Warning -Message ('Report section "Decommission readiness" not built: {0}' -f $_.Exception.Message) }
    try { [void]$sb.Append((New-MspkiHtmlRights -Findings $all -RunInfo $RunInfo -Inventory $Inventory)) }
    catch { Write-MspkiLog -Level Warning -Message ('Report section "Rights" not built: {0}' -f $_.Exception.Message) }
    try { [void]$sb.Append((New-MspkiHtmlQuantumReadiness -Inventory $Inventory -Findings $all)) }
    catch { Write-MspkiLog -Level Warning -Message ('Report section "Quantum Readiness" not built: {0}' -f $_.Exception.Message) }

    # --- findings
    [void]$sb.Append('<section id="findings"><h2>Findings and evidence</h2>')
    [void]$sb.Append('<div class="toolbar"><input type="search" id="fsearch" placeholder="Search id, target, URL, message, source, evidence" aria-label="Search findings">')
    [void]$sb.AppendFormat('<select id="fcat" aria-label="Category">{0}</select>', (New-MspkiHtmlOptions -Values @($all | ForEach-Object { $_.Category }) -AllLabel 'All categories'))
    [void]$sb.AppendFormat('<select id="fconf" aria-label="Confidence">{0}</select>', (New-MspkiHtmlOptions -Values @('Confirmed', 'Referenced', 'Inferred', 'Unknown') -AllLabel 'Any confidence'))
    [void]$sb.AppendFormat('<select id="fscope" aria-label="Scope">{0}</select>', (New-MspkiHtmlOptions -Values @($all | ForEach-Object { $_.Scope }) -AllLabel 'Any scope'))
    [void]$sb.AppendFormat('<select id="fcode" aria-label="Status code">{0}</select>', (New-MspkiHtmlOptions -Values @($all | ForEach-Object { $_.StatusCode }) -AllLabel 'Any status code'))
    [void]$sb.Append('</div><div class="toolbar">')
    foreach ($s in @('Critical', 'Fail', 'Error', 'Warning', 'Information', 'Pass', 'Skipped', 'NotApplicable')) {
        [void]$sb.AppendFormat('<button type="button" class="chipbtn" data-status="{0}" aria-pressed="false">{0} ({1})</button>', $s, [int]$st.$s)
    }
    [void]$sb.Append('<button type="button" class="btn" id="fproblems">Warnings and worse</button><button type="button" class="btn" id="freset">Reset</button>')
    [void]$sb.Append('<button type="button" class="btn" id="fexpand">Expand evidence</button><button type="button" class="btn" id="fcollapse">Collapse</button><span class="count" id="fcount"></span></div>')
    [void]$sb.Append('<noscript><p class="warnbox">Filtering needs JavaScript. All findings are listed below.</p></noscript><div id="flist">')
    $ordered = @($all | Sort-Object @{ Expression = { Get-MspkiStatusRank $_.Status }; Descending = $true }, Id)
    foreach ($f in $ordered) {
        # FIX-15 (D61): one finding that cannot be shown in full never stops the report; what can be read of it is shown.
        try { [void]$sb.Append((ConvertTo-MspkiHtmlFinding -Finding $f -SavedReport:$SavedReport)) }
        catch {
            if (-not $SavedReport) { throw }
            [void]$unread.Add(('{0} (part of its details)' -f $(if ([string]$f.Id) { 'finding ' + [string]$f.Id } else { 'a finding without an id' })))
            [void]$sb.Append((New-MspkiHtmlFindingFallback -Finding $f))
        }
    }
    [void]$sb.Append('</div></section>')

    # --- run details
    [void]$sb.Append('<section id="run"><h2>Run details</h2><div class="grid g2"><div class="card"><dl class="kv">')
    foreach ($row in @(@('Tool', ('{0} {1}' -f $RunInfo.Tool, $RunInfo.ToolVersion)), @('Run id', $RunInfo.RunId), @('Started (UTC)', $RunInfo.StartedUtc),
                       @('Finished (UTC)', $RunInfo.FinishedUtc), @('Completed', $RunInfo.Completed), @('Computer', $RunInfo.ComputerName),
                       @('Account', $RunInfo.UserContext), @('Administrator', $RunInfo.IsAdmin),
                       @('PowerShell', ('{0} ({1}), CLR {2}' -f $RunInfo.PSVersion, $RunInfo.PSEdition, $RunInfo.ClrVersion)), @('OS version', $RunInfo.OSVersion),
                       @('Forest', $RunInfo.Forest), @('Domain', $RunInfo.Domain), @('Domain controller', $RunInfo.DomainController), @('AD site', $RunInfo.Site))) {
        if ("$($row[1])" -ne '') { [void]$sb.AppendFormat('<dt>{0}</dt><dd>{1}</dd>', $row[0], (& $e $row[1])) }
    }
    [void]$sb.Append('</dl></div><div class="card"><b>Parameters</b><dl class="kv">')
    if ($RunInfo.Parameters -is [System.Collections.IDictionary]) {
        foreach ($k in $RunInfo.Parameters.Keys) { [void]$sb.AppendFormat('<dt>{0}</dt><dd>{1}</dd>', (& $e $k), (& $e $RunInfo.Parameters[$k])) }
    }
    elseif ($null -ne $RunInfo.Parameters) {
        foreach ($p in $RunInfo.Parameters.psobject.Properties) { [void]$sb.AppendFormat('<dt>{0}</dt><dd>{1}</dd>', (& $e $p.Name), (& $e $p.Value)) }
    }
    [void]$sb.Append('</dl>')
    $ls = $null
    if ($null -ne $Inventory) { $ls = $Inventory.LeadStatistic; if ($null -eq $ls) { $ls = $Inventory.LeadStatistics } }
    if ($null -ne $ls) {
        [void]$sb.AppendFormat('<h4>Link following</h4><div>{0} unique link(s); depth limit {1}, cap {2}; {3} dropped by the cap, {4} by the depth limit.</div>',
            (& $e $ls.Count), (& $e $ls.MaxDepth), (& $e $ls.MaxLeads), (& $e $ls.Dropped), (& $e $ls.DepthDropped))
    }
    [void]$sb.Append('</div></div>')

    $limits = @($RunInfo.Limits | Where-Object { $_ })
    [void]$sb.Append('<h3>Limits reached in this run</h3>')
    if ($limits.Count -eq 0) { [void]$sb.Append('<p class="muted">None.</p>') }
    else { [void]$sb.Append('<ul>'); foreach ($l in $limits) { [void]$sb.AppendFormat('<li>{0}</li>', (& $e $l)) }; [void]$sb.Append('</ul>') }

    [void]$sb.Append('<h3>Discovery methods and outcome</h3><div class="card" style="overflow-x:auto"><table><thead><tr><th>Method</th><th>Outcome</th><th>Detail</th><th class="n">ms</th></tr></thead><tbody>')
    foreach ($m in @($RunInfo.Methods)) {
        [void]$sb.AppendFormat('<tr><td class="mono">{0}</td><td>{1}</td><td>{2}</td><td class="n">{3}</td></tr>', (& $e $m.Method), (& $e $m.Outcome), (& $e $m.Detail), (& $e $m.ElapsedMs))
    }
    [void]$sb.Append('</tbody></table></div>')
    [void]$sb.Append('<h3>Stage timings</h3><div class="card" style="overflow-x:auto"><table><thead><tr><th>Stage</th><th class="n">ms</th></tr></thead><tbody>')
    foreach ($t in @($RunInfo.StageTimings)) { [void]$sb.AppendFormat('<tr><td class="mono">{0}</td><td class="n">{1}</td></tr>', (& $e $t.Stage), (& $e $t.ElapsedMs)) }
    [void]$sb.Append('</tbody></table></div>')
    [void]$sb.Append('<h3>Known limits of this tool</h3><ul>')
    foreach ($k in $script:MspkiKnownLimits) { [void]$sb.AppendFormat('<li>{0}</li>', (& $e $k)) }
    [void]$sb.Append('</ul></section></main>')
    [void]$sb.AppendFormat('<footer>Generated by {0} {1}. Read-only health check; this file is self-contained and makes no network requests.</footer>', (& $e $RunInfo.Tool), (& $e $RunInfo.ToolVersion))
    [void]$sb.Append("<script>`n").Append((Get-MspkiReportScript)).Append("`n</script></body></html>`n")
    if ($unread.Count -gt 0) { [void]$sb.Insert($unreadAt, ('<div class="warnbox"><b>Not everything in this results file could be read.</b> Left out or shown in part: {0}. Everything else is shown as it was saved.</div>' -f (& $e (@($unread | Select-Object -Unique) -join '; ')))) }
    return $sb.ToString()
}

function Export-MspkiHtml {
    <#
    .SYNOPSIS
    Writes report.html (UTF-8, no BOM) inside the run output folder.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][AllowNull()]$RunInfo,
        [AllowNull()]$Inventory = $null,
        [AllowNull()][AllowEmptyCollection()][object[]]$Findings = @(),
        [int]$ExitCode = 0,
        # D28 (FIX-7 V1-01): findings read from a results file: no fix script in the report.
        [switch]$SavedReport
    )
    $html = Get-MspkiReportHtml -RunInfo $RunInfo -Inventory $Inventory -Findings $Findings -ExitCode $ExitCode -SavedReport:$SavedReport
    Write-MspkiOutputFile -Path $Path -Content $html
    return $Path
}

function New-MspkiHtmlHierarchy {
    <#
    .SYNOPSIS
    The CA hierarchy block of report.html (FIX-4 D1; SCENARIOS B2-01): every CA under the CA that signed it, one group per trust anchor,
    from Inventory.Hierarchy (computed from the inventory when an older result lacks it). Each CA shows its type, validity, how its
    issuer is known and the worst status of its own findings (a CA's card uses only its own findings, FIX-3 A1). Returns '' when there is
    no hierarchy to show.
    #>
    [CmdletBinding()]
    param([AllowNull()]$Inventory, [AllowEmptyCollection()][object[]]$Findings = @())
    $e = { param($v) ConvertTo-MspkiHtmlText $v }
    if ($null -eq $Inventory) { return '' }
    $h = $null
    if ($null -ne $Inventory.PSObject.Properties['Hierarchy']) { $h = $Inventory.Hierarchy }
    if ($null -eq $h) { try { $h = Get-MspkiCaHierarchy -Inventory $Inventory } catch { $h = $null } }
    $groups = @(); if ($null -ne $h) { $groups = @($h.Hierarchies | Where-Object { $null -ne $_ }) }
    if ($groups.Count -eq 0) { return '' }
    $sb = New-Object System.Text.StringBuilder
    $c = $h.Counts
    [void]$sb.Append('<div class="card" id="ca-hierarchy"><h3>CA hierarchy</h3>')
    [void]$sb.AppendFormat('<p class="muted">Every CA under the CA that signed it: {0} {1}, {2} CA(s), {3} Enterprise CA(s){4}. The link is the certificate''s authority key identifier; "issuer not confirmed" means only the issuer name matched.</p>',
        $groups.Count, $(if ($groups.Count -eq 1) { 'hierarchy' } else { 'hierarchies' }), (& $e $c.CAs), (& $e $c.EnterpriseCAs), ($(if ([int]$c.OfflineRoots -gt 0) { (', {0} offline root(s), expected to be off' -f [int]$c.OfflineRoots) } else { '' }) + $(if ($null -ne $c.PSObject.Properties['PublishedRoots'] -and [int]$c.PublishedRoots -gt 0) { (', {0} root(s) published in AD with no CA of this forest under it' -f [int]$c.PublishedRoots) } else { '' })))
    foreach ($g in $groups) {
        [void]$sb.AppendFormat('<div class="hier-root"><h4>{0} <span class="muted small">{1}</span></h4><ul class="tree hier">', (& $e $g.Root),
            (& $e $(if ($g.Offline) { 'offline root CA, expected to be off' } else { [string](@($g.Nodes)[0].KindText) })))
        foreach ($n in @($g.Nodes)) {
            $mine = @($Findings | Where-Object { $null -ne $_ -and [string]$_.Status -notin @('Pass', 'NotApplicable') -and $n.Name -and (@(([string]$_.RelatedCA) -split ',\s*') -contains [string]$n.Name -or [string]$_.Target -eq [string]$n.Name) })
            $worst = Get-MspkiWorstStatus -Findings $mine
            $valid = $(if ($n.NotAfter) { 'valid to {0}' -f ([string]$n.NotAfter).Substring(0, [Math]::Min(10, ([string]$n.NotAfter).Length)) } else { 'certificate not read' })
            $left = $(if ($null -ne $n.DaysLeft) { ' ({0} days left)' -f [int]$n.DaysLeft } else { '' })
            $kind = [string]$n.KindText; if ($n.ExpectedOff) { $kind += ', expected to be off' }
            $issuer = $(if ([int]$n.Depth -eq 0) { '' } elseif ($n.IssuerConfirmed) { ' &middot; issuer confirmed' } else { ' &middot; issuer not confirmed' })
            [void]$sb.AppendFormat('<li class="hier-ca" data-depth="{0}" style="margin-left:{1}px"><span class="hier-name">{2}</span> <span class="muted small">{3} &middot; {4}{5}{6}</span> {7}</li>',
                [int]$n.Depth, (20 * [int]$n.Depth), (& $e $n.Name), (& $e $kind), (& $e $valid), (& $e $left), $issuer, $(if ($worst) { New-MspkiHtmlStatusBadge -Status $worst } elseif ($n.ExpectedOff) { '' } else { '<span class="badge st-Pass">no problem found</span>' }))
        }
        [void]$sb.Append('</ul></div>')
    }
    [void]$sb.Append('</div>')
    return $sb.ToString()
}

function New-MspkiHtmlTemplateMatrix {
    <#
    .SYNOPSIS
    The "CAs and templates" section of report.html (REQUIREMENTS CT-04): one row per template, one column per Enterprise CA, with the facts
    of each template. Built from Inventory.TemplateMatrix; says so when there is none (an older results.json or a run that stopped early).
    #>
    [CmdletBinding()]
    param([AllowNull()]$Inventory)
    $e = { param($v) ConvertTo-MspkiHtmlText $v }
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.Append('<section id="template-matrix"><h2>CAs and templates</h2>')
    $m = $null
    if ($null -ne $Inventory -and $null -ne $Inventory.PSObject.Properties['TemplateMatrix']) { $m = $Inventory.TemplateMatrix }
    if ($null -eq $m -or @($m.Templates).Count -eq 0) {
        [void]$sb.Append('<div class="card muted">No template matrix in this result: the certificate templates and the CA lists were not read, or the result was written by an older version.</div></section>')
        return $sb.ToString()
    }
    $cas = @($m.CAs)
    [void]$sb.Append('<p class="muted">Which Enterprise CA publishes which template. <b>Published (the CA confirms)</b>: in the CA''s list in AD and in the list the CA itself reports. <b>Published (AD says so)</b>: in the AD list; the CA itself was not read by this account. A disagreement between the two lists is named in the cell. The same facts are in template-matrix.csv.</p>')
    [void]$sb.Append('<div class="card" style="overflow-x:auto"><table><thead><tr><th>Enterprise CA</th><th>Lists read</th><th class="n">In AD</th><th class="n">On the CA</th><th class="n">Disagreements</th></tr></thead><tbody>')
    foreach ($c in $cas) {
        [void]$sb.AppendFormat('<tr><td>{0}</td><td>{1}</td><td class="n">{2}</td><td class="n">{3}</td><td class="n">{4}</td></tr>', (& $e $c.Name), (& $e $c.ListSource), (& $e $c.AdCount), (& $e $(if ($null -eq $c.CaCount) { 'not read' } else { $c.CaCount })), (& $e $c.Disagreements))
    }
    [void]$sb.Append('</tbody></table></div>')
    [void]$sb.Append('<div class="card" style="overflow-x:auto"><table><thead><tr><th>Template</th><th>Purposes</th><th>Validity</th><th>Subject from</th><th>Issuance requirements</th><th class="n">Min. key</th><th>May enroll</th><th>May auto-enroll</th>')
    foreach ($c in $cas) { [void]$sb.AppendFormat('<th>{0}</th>', (& $e $c.Name)) }
    [void]$sb.Append('<th>Findings</th></tr></thead><tbody>')
    foreach ($r in @($m.Templates)) {
        $name = [string]$r.Name
        if ($r.DisplayName -and $r.DisplayName -ne $r.Name) { $name = '{0} ({1})' -f $r.DisplayName, $r.Name }
        $sub = @(); if ($null -ne $r.SchemaVersion) { $sub += ('schema v{0}' -f $r.SchemaVersion) }; if ($r.ObjectFound -eq $false) { $sub += 'no template object in AD' }
        $req = @(); if ($r.ManagerApproval) { $req += 'CA manager approval' }; if ([int]$r.RaSignatures -gt 0) { $req += ('{0} authorised signature(s)' -f $r.RaSignatures) }
        if ($req.Count -eq 0 -and $null -ne $r.ManagerApproval) { $req += 'none' }
        $val = [string]$r.Validity; if ($r.Renewal) { $val += (' (renew {0} before)' -f $r.Renewal) }
        [void]$sb.AppendFormat('<tr><td><b>{0}</b><div class="small muted">{1}</div></td><td>{2}</td><td>{3}</td><td>{4}</td><td>{5}</td><td class="n">{6}</td><td>{7}</td><td>{8}</td>',
            (& $e $name), (& $e ($sub -join ', ')), (& $e $r.Purposes), (& $e $val), (& $e $r.SubjectFrom), (& $e ($req -join ', ')), (& $e $(if ($r.MinimalKeySize) { $r.MinimalKeySize } else { '' })), (& $e $r.Enroll), (& $e $r.AutoEnroll))
        foreach ($c in $cas) {
            $cell = @($r.Cells | Where-Object { $_.CA -eq $c.Name }) | Select-Object -First 1
            $txt = ''; $cls = ''
            if ($null -ne $cell) { $txt = [string]$cell.Text; $cls = $(switch ([string]$cell.State) { 'Confirmed' { 's-pass' } 'Referenced' { 's-info' } 'AdOnly' { 's-warn' } 'CaOnly' { 's-warn' } default { '' } }) }
            [void]$sb.AppendFormat('<td class="{0}">{1}</td>', $cls, (& $e $txt))
        }
        $links = @($r.Risks | ForEach-Object { '<a href="#{0}">{0}</a> {1}' -f (& $e $_.Id), (& $e $_.StatusCode) })
        [void]$sb.AppendFormat('<td>{0}</td></tr>', ($links -join '<br>'))
    }
    [void]$sb.Append('</tbody></table></div>')
    [void]$sb.AppendFormat('<div class="small muted">{0} template(s); {1} published on no CA; {2} CA(s) publish nothing; {3} disagreement(s) between AD and a CA; {4} published name(s) without a template object. Who may enroll: broad groups by name, other accounts and groups as a count; effective access is not computed.</div>',
        (& $e $m.Counts.Templates), (& $e $m.Counts.PublishedNowhere), (& $e $m.Counts.CAsPublishingNothing), (& $e $m.Counts.Disagreements), (& $e $m.Counts.MissingObjects))
    [void]$sb.Append('</section>')
    return $sb.ToString()
}
