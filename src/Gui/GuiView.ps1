# GUI view models: pure functions that turn a run (live or from results.json) into the plain objects the window binds to.
# No WPF types here, so they can be tested without a window. Needs GuiModel.ps1 (pills, ranks) to be loaded first.

$script:MspkiGuiNodeStyle = @{
    Forest = @('Forest', 0xE774); Group = @('Group', 0xE8B7); Container = @('Container', 0xE8D4)
    Certificate = @('Certificate', 0xEB95); CA = @('Certification authority', 0xE83D); Endpoint = @('Endpoint', 0xE71B)
}

# Outcome of a discovery method -> bucket, tone, icon and text. Used by the "Discovery coverage" list.
$script:MspkiGuiOutcomeStyle = @{
    Success = @('Succeeded', 'Good', 0xE73E, 'Succeeded', 3)
    PermissionDenied = @('Could not check', 'Admin', 0xE72E, 'Access denied', 0)
    Error = @('Failed', 'Bad', 0xE711, 'Failed', 0)
    Unreachable = @('Failed', 'Bad', 0xE711, 'Unreachable', 0)
    # FIX-1 item 1.1: a CA read that failed is shown with the class of its finding (never "Unreachable" beside "refused").
    ServiceStopped = @('Failed', 'Bad', 0xE711, 'Service not running', 0)
    NoAnswer = @('Failed', 'Warn', 0xE7BA, 'No answer', 0)
    NotRead = @('Could not check', 'Admin', 0xE72E, 'Could not be read', 0)
    Timeout = @('Failed', 'Bad', 0xE916, 'Timed out', 0)
    # GUI-7 W-17: "a component the check needs is not on this computer" has its own mark (the component glyph), not the lock of
    # "needs rights" and not a warning: nothing is wrong with the PKI. GUI-7 W-07: it is a "could not check", never a "failed".
    Unsupported = @('Could not check', 'Admin', 0xE950, 'Not available here', 0)
    NotDomainJoined = @('Failed', 'Warn', 0xE7BA, 'Not domain-joined', 0)
    NotFound = @('Not found', 'Info', 0xE946, 'Not found', 2)
    Skipped = @('Skipped', 'Neutral', 0xE893, 'Skipped', 1)
}

function Invoke-MspkiGuiStageJob {
    <#
    .SYNOPSIS
    FIX-5 B5 (the 50 ms rule): the pure part of a results page, computed in the window's background worker (or inline when it is not there):
    Findings = the grid rows; Tree = the discovery tree's items and their count; Objects = the object rows, the command palette's index and
    the type filter's choices. No window object is made here; the window applies the result in short steps (Complete-MspkiGuiStageJob).
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][hashtable]$Request)
    $o = $Request.Options
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $out = [ordered]@{ Kind = 'Stage'; Gen = $Request.Gen; ShowGen = [int]$o.ShowGen; Stage = [string]$o.Stage }
    switch ([string]$o.Stage) {
        'Overview' {
            # FIX-6 D5: the Overview's pure part (it held the window's thread for about 1.4 s on a large run): the graph index, the summary
            # with each CA card's link, and the mission data. Show-MspkiGuiResult applies it.
            $d = $o.Data
            $fs = @($d.Findings | Where-Object { $null -ne $_ })
            $graph = $(if ($null -ne $d.PSObject.Properties['Graph']) { $d.Graph } else { $null })
            $index = New-MspkiGuiGraphIndex -Graph $graph -Findings $fs
            $s = Get-MspkiGuiSummary -RunInfo $d.RunInfo -Inventory $d.Inventory -Findings $fs -ExitCode $d.ExitCode -Graph $graph
            foreach ($card in @($s.CAs)) {
                $cid = @(Find-MspkiGuiEntityId -Index $index -Name ([string]$card.Name) -Type 'CA') | Select-Object -First 1
                $card | Add-Member -NotePropertyName Tag -NotePropertyValue $(if ($cid) { 'ent:' + $cid } else { '' }) -Force
                $card | Add-Member -NotePropertyName Place -NotePropertyValue '' -Force
            }
            $out.Index = $index
            $out.Summary = $s
            $out.Mission = Get-MspkiGuiMissionData -Data $d -Index $index
        }
        'Findings' {
            $out.Rows = (ConvertTo-MspkiGuiRowList -Findings @($o.Findings))
            # FINISH-1 B4: the choices of the three filter lists are pure data too (they were worked out on the window's thread).
            $out.Choices = @{}
            foreach ($field in 'Severity', 'Category', 'Confidence') { $out.Choices[$field] = @(Get-MspkiGuiFilterChoice -Rows $out.Rows -Field $field) }
        }
        'Tree' {
            $tree = Get-MspkiDiscoveryTree -Inventory $o.Inventory -Findings @($o.Findings) -RunInfo $o.RunInfo
            $root = ConvertTo-MspkiGuiTreeNode -Node $tree
            $out.Root = $root
            $out.Count = Get-MspkiGuiNodeCount -Node $root
        }
        'Objects' {
            $objRows = @(Get-MspkiGuiObjectList -Index $o.Index -RowById $o.RowById)
            $out.ObjRows = $objRows
            $out.PaletteItems = Get-MspkiGuiPaletteIndex -Rows @($o.Rows) -ObjRows $objRows
            $out.TypeChoice = @(Get-MspkiGuiObjectTypeChoice -Rows $objRows)
        }
        'Services' {
            # FINISH-1 B4 (AUDIT-6A A6A-34): the cards of the PKI services page (pure data) are worked out here, not on the window's thread.
            $out.Sections = @(Get-MspkiGuiServiceSection -Index $o.Index -Rows @($o.Rows) -AdRead ([bool]$o.AdRead) -AdIssue ([string]$o.AdIssue))
        }
    }
    $out.Ms = [double]$sw.Elapsed.TotalMilliseconds
    return [pscustomobject]$out
}

function ConvertTo-MspkiGuiTreeNode {
    <#
    .SYNOPSIS
    Turns a Discovery Map node (Get-MspkiDiscoveryTree) into a plain tree item for the TreeView: label, icon, status,
    confidence, a hint when something worse is below it, and the child items.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]$Node,
        [int]$Depth = 0
    )
    $kids = New-Object 'System.Collections.Generic.List[object]'
    foreach ($c in @($Node.Children)) { if ($null -ne $c) { $kids.Add((ConvertTo-MspkiGuiTreeNode -Node $c -Depth ($Depth + 1))) } }
    $status = [string]$Node.Status
    $below = [string]$Node.WorstBelow
    $belowText = ''
    $belowRank = Get-MspkiGuiRank -Kind Status -Value $below
    if ($below -and $belowRank -gt (Get-MspkiGuiRank -Kind Status -Value $status) -and $belowRank -ge (Get-MspkiGuiRank -Kind Status -Value 'Warning')) {
        $belowText = 'contains {0}' -f (Get-MspkiGuiStatusLabel -Value $below).ToLowerInvariant()
    }
    $conf = [string]$Node.Confidence
    $confText = ''
    if ($conf) { $confText = '({0})' -f $conf }
    $type = [string]$Node.Type
    $style = $script:MspkiGuiNodeStyle[$type]
    if ($null -eq $style) { $style = @($type, 0xE8A5) }
    return [pscustomobject][ordered]@{
        Kind           = 'Node'
        Type           = $type
        TypeText       = [string]$style[0]
        TypeGlyph      = [string][char]$style[1]
        Label          = [string]$Node.Label
        Status         = $status
        StatusPill     = (Get-MspkiGuiStatusPill -Value $status)
        Confidence     = $conf
        ConfidenceText = $confText
        ConfidencePill = (Get-MspkiGuiStatusPill -Value $conf -Kind Confidence)
        BelowText      = $belowText
        HasBelow       = [bool]$belowText
        Expanded       = ($Depth -lt 2)
        Detail         = [string[]]@($Node.Detail)
        Sources        = [string[]]@($Node.Sources)
        FindingIds     = [string[]]@($Node.FindingIds)
        Children       = [object[]]$kids.ToArray()
    }
}

function Get-MspkiGuiNodeSummary {
    <#
    .SYNOPSIS
    Plain text for a Discovery Map node: its type, status, confidence, details and sources (used for copying).
    #>
    [CmdletBinding()]
    param([AllowNull()]$Node)
    if ($null -eq $Node) { return '' }
    $lines = New-Object 'System.Collections.Generic.List[string]'
    $lines.Add([string]$Node.Label)
    $lines.Add(('Type: {0}' -f $Node.Type))
    if ($Node.Status) { $lines.Add(('Status: {0}' -f $Node.Status)) }
    if ($Node.Confidence) { $lines.Add(('Confidence: {0}' -f $Node.Confidence)) }
    if ($Node.BelowText) { $lines.Add([string]$Node.BelowText) }
    foreach ($d in @($Node.Detail)) { $lines.Add([string]$d) }
    if (@($Node.Sources).Count -gt 0) { $lines.Add(('Sources: {0}' -f (@($Node.Sources) -join ', '))) }
    return ($lines -join "`r`n")
}

function Get-MspkiGuiNodeCount {
    <#
    .SYNOPSIS
    The number of items in a Discovery Map tree (the node and everything below it).
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Node)
    $n = 1
    foreach ($c in @($Node.Children)) { if ($null -ne $c) { $n += Get-MspkiGuiNodeCount -Node $c } }
    return $n
}

function Get-MspkiGuiNodePane {
    <#
    .SYNOPSIS
    What the right-hand pane shows for a selected Discovery Map node: its facts and the findings that belong to it.
    #>
    [CmdletBinding()]
    param([AllowNull()]$Node, [hashtable]$RowById = @{})
    if ($null -eq $Node) { return (Get-MspkiGuiEmptyPane -Text 'Select an item in the tree to see what was found and why.') }
    $rows = @($Node.FindingIds | Where-Object { $_ -and $RowById.ContainsKey($_) } | ForEach-Object { $RowById[$_] } |
        Sort-Object @{ Expression = { -1 * $_.StatusRank } }, Id)
    $details = @($Node.Detail | Where-Object { $_ })
    $none = ''
    if ($details.Count -eq 0) { $none = 'No further details were recorded for this item.' }
    return [pscustomobject][ordered]@{
        Kind           = 'Node'
        Title          = [string]$Node.Label
        TypeText       = [string]$Node.TypeText
        TypeGlyph      = [string]$Node.TypeGlyph
        StatusPill     = $Node.StatusPill
        ConfidencePill = $Node.ConfidencePill
        BelowText      = [string]$Node.BelowText
        HasBelow       = [bool]$Node.BelowText
        Details        = [string[]]$details
        NoDetailText   = $none
        Sources        = [string[]]@($Node.Sources | Where-Object { $_ })
        Findings       = [object[]]$rows
        FindingCount   = $rows.Count
        HasFindings    = ($rows.Count -gt 0)
        NoFindings     = ($rows.Count -eq 0)
        CopyText       = (Get-MspkiGuiNodeSummary -Node $Node)
    }
}

function Get-MspkiGuiEmptyPane {
    <#
    .SYNOPSIS
    The details pane when nothing is selected: a short hint.
    #>
    [CmdletBinding()]
    param([string]$Text = 'Select a finding to see everything about it.')
    return [pscustomobject][ordered]@{ Kind = 'None'; Title = ''; Text = $Text }
}

function Get-MspkiGuiRunErrorView {
    <#
    .SYNOPSIS
    The error state of a run that ended without results (D-08): what it means and the likely causes with a read-only check each, ranked by
    the knowledge base (the same topics as the findings), plus a timeout hint when the text says something timed out.
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][string]$Problem = '', [int]$TimeoutSeconds = 0, [string]$Domain = '', [string]$DomainController = '')
    $code = 'INTERNAL_ERROR'
    if ($Problem -match '(?i)access is denied|permission|0x80070005|unauthori[sz]ed') { $code = 'PERMISSION_DENIED' }
    elseif ($Problem -match '(?i)domain controller|ldap|directory|rootdse|bind|not joined|forest') { $code = 'DIRECTORY_UNAVAILABLE' }
    elseif ($Problem -match '(?i)timed? ?out') { $code = 'TIMEOUT' }
    $f = [pscustomobject]@{ Id = 'run'; Status = 'Error'; StatusCode = $code; Category = 'Run'; Target = 'Run'; Message = $Problem; Evidence = @(); Sources = @(); Severity = 'None'; Confidence = 'Inferred'; Domain = $Domain }
    $d = $null
    try { $d = Get-MspkiFindingDiagnosis -Finding $f -Recompute } catch { $d = $null }
    $causes = New-Object System.Collections.ArrayList
    $meaning = 'The run could not read what it needs to start, so there are no findings to show. Nothing was changed anywhere.'
    if ($null -ne $d) {
        $meaning = '{0}. {1}' -f ([string]$d.Title).TrimEnd('.'), [string]$d.Summary
        foreach ($c in @($d.Causes | Select-Object -First 3)) {
            [void]$causes.Add([pscustomobject]@{ Text = [string]$c.Cause; Check = ('Check (read-only): {0}' -f (Expand-MspkiGuiCheckText -Text ([string](@($c.Confirm) | Select-Object -First 1)) -Finding $f -DomainController $DomainController)) })
        }
    }
    if ($Problem -match '(?i)timed? ?out') {
        $t = $(if ($TimeoutSeconds -gt 0) { '{0} s' -f $TimeoutSeconds } else { 'set in Run options' })
        [void]$causes.Add([pscustomobject]@{ Text = ('The timeout ({0}) is too short for this network (a slow VPN or a distant domain controller).' -f $t); Check = 'Change options: raise the timeout, then run again.' })
    }
    return [pscustomobject][ordered]@{ Meaning = $meaning; Causes = @($causes); HasCauses = ($causes.Count -gt 0) }
}

function Expand-MspkiGuiCheckText {
    <#
    .SYNOPSIS
    A read-only check with its placeholders filled from what the finding itself says (D-17): <Url>, <Address>, <Host>, <Port>, <CAName>,
    <CAHost>, <DomainDnsName>, <DomainController>, <TemplateName>, <ForestDN>. A placeholder the finding does not answer stays as it is.
    The text is only shown and copied, never run.
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][string]$Text, [AllowNull()]$Finding = $null, [string]$DomainController = '')
    if (-not $Text -or $null -eq $Finding -or $Text -notmatch '<[A-Za-z]+>') { return $Text }
    $v = @{}
    $ep = [string]$Finding.Endpoint
    $m = [regex]::Match($ep, '^(?i)(https?|ldaps?)://([^/:?#]*)(?::(\d+))?')
    if ($m.Success) {
        if ($ep -match '^(?i)https?://') { $v['Url'] = $ep; $v['Address'] = $ep }
        if ($m.Groups[2].Value) { $v['Host'] = $m.Groups[2].Value }
        $v['Port'] = $(if ($m.Groups[3].Value) { $m.Groups[3].Value } else { switch ($m.Groups[1].Value.ToLowerInvariant()) { 'https' { '443' } 'http' { '80' } 'ldaps' { '636' } default { '389' } } })
    }
    $cm = [regex]::Match($ep, '^(?:CA property \S+ of )?([A-Za-z0-9.-]+\.[A-Za-z0-9.-]+)\\(.+)$')
    if ($cm.Success) { $v['CAHost'] = $cm.Groups[1].Value; $v['CAName'] = $cm.Groups[2].Value }
    if (-not $v.ContainsKey('CAName') -and $Finding.RelatedCA) { $v['CAName'] = (Get-MspkiGuiReadableName -Name ([string]$Finding.RelatedCA)) -replace '^.*\\', '' }
    if (-not $v.ContainsKey('CAName') -and [string]$Finding.Category -eq 'CA' -and $Finding.Target) { $v['CAName'] = Get-MspkiGuiReadableName -Name ([string]$Finding.Target) }
    if (-not $v.ContainsKey('Host') -and [string]$Finding.Target -match '^[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+$') { $v['Host'] = [string]$Finding.Target }
    if ([string]$Finding.Category -eq 'Template' -and $Finding.Target) { $v['TemplateName'] = [string]$Finding.Target }
    if ($Finding.Domain) { $v['DomainDnsName'] = [string]$Finding.Domain }
    if ($Finding.Forest) { $v['ForestDN'] = ((([string]$Finding.Forest) -split '\.') | ForEach-Object { 'DC=' + $_ }) -join ',' }
    if ($DomainController -and $DomainController -ne [string][char]0x2014) { $v['DomainController'] = $DomainController }
    # A value with a space is quoted, so the line pastes as one argument.
    return [regex]::Replace($Text, '"?<([A-Za-z]+)>"?', { param($x) $k = $x.Groups[1].Value; if ($v.ContainsKey($k) -and $v[$k]) { $s = [string]$v[$k]; if ($s -match '\s' -or $x.Value.StartsWith('"')) { '"' + $s + '"' } else { $s } } else { $x.Value } })
}

function Test-MspkiGuiCheckIsCommand {
    # A check that is a command (Consolas) rather than a sentence (the body font): a lower-case tool name followed by a switch ("tool -x",
    # "tool /x"), or a Verb-Noun cmdlet.
    param([AllowEmptyString()][string]$Text)
    return [bool]($Text -cmatch '^(?:[a-z][a-z0-9]+(?:\.exe)?\s+[-/][A-Za-z]|[A-Z][a-z]+-[A-Z][A-Za-z]+\b)')
}

function Test-MspkiGuiCauseSupported {
    <#
    .SYNOPSIS
    The one rule for "Observed in this run": the engine's per-cause Supported flag (what this run observed adds at least 10 points).
    Results written before the flag existed fall back to the wording the engine already chose from the same rule ("Most likely" / "Likely").
    #>
    [CmdletBinding()]
    param([AllowNull()]$Cause)
    if ($null -eq $Cause) { return $false }
    $p = $Cause.PSObject.Properties['Supported']
    if ($null -ne $p -and $null -ne $p.Value) {
        $v = $p.Value
        if ($v -is [bool]) { return $v }
        return ([string]$v -eq 'True')
    }
    return (@('Most likely', 'Likely') -contains [string]$Cause.Likelihood)
}

function Get-MspkiGuiCauseHeading {
    <#
    .SYNOPSIS
    The heading above the causes of a finding: how far this run got (the engine's Conclusion). A results file from an earlier version has none.
    #>
    [CmdletBinding()]
    param([AllowNull()]$Diagnosis)
    $c = ''
    if ($null -ne $Diagnosis -and $null -ne $Diagnosis.PSObject.Properties['Conclusion']) { $c = [string]$Diagnosis.Conclusion }
    switch ($c) {
        'Known' { return 'This run found the cause' }
        'SeveralSeen' { return 'This run found evidence for more than one cause' }
        'OneLeft' { return 'One cause is left, not proven' }
        'Usual' { return 'The usual cause, not proven' }
        'SeveralFit' { return 'Several causes fit' }
        default { return 'Probable causes' }
    }
}

function Get-MspkiGuiWaitText {
    <#
    .SYNOPSIS
    One voice for a page that has nothing to show yet (GUI-10): before the first run it says what to do; while a run is going on it says
    that, and never tells the user to start what is already running; while the results of a finished run are being put on the pages
    (-Arriving) it says that they are arriving. -What names what the page shows ("the map"). Pure.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param([Parameter(Mandatory = $true)][string]$What, [bool]$Running = $false, [bool]$Arriving = $false)
    if ($Arriving -and -not $Running) { return ('The results are arriving. This page shows {0} in a moment.' -f $What) }
    if ($Running) { return ('The run is in progress. This page shows {0} when it finishes; the Overview shows the run live.' -f $What) }
    return ('No results yet. Run the health check, or open an earlier run, to see {0}.' -f $What)
}

function Get-MspkiGuiNoMatchText {
    <#
    .SYNOPSIS
    One voice for a list that a search or a filter has emptied (GUI-10): "No <thing> matches the search and the filters." -What names one
    of the things in the singular ("finding"); -By says what the list has: a search and filters (Both), a search alone, or filters alone. Pure.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param([Parameter(Mandatory = $true)][string]$What, [ValidateSet('Both', 'Search', 'Filters')][string]$By = 'Both')
    $by2 = $(switch ($By) { 'Search' { 'the search' } 'Filters' { 'the filters' } default { 'the search and the filters' } })
    return ('No {0} matches {1}.' -f $What, $by2)
}

function Get-MspkiGuiNoneText {
    <#
    .SYNOPSIS
    One voice for a run that has none of what a page shows (GUI-10): "This run found no <things>." for things of the PKI (objects,
    certificates, addresses), and with -Own "This run has no <things>." for what belongs to the run itself (its findings). Pure.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param([Parameter(Mandatory = $true)][string]$What, [switch]$Own)
    if ($Own) { return ('This run has no {0}.' -f $What) }
    return ('This run found no {0}.' -f $What)
}

function ConvertTo-MspkiGuiGuideView {
    <#
    .SYNOPSIS
    The guide of a diagnosis (Get-MspkiDiagnosisGuide) as rows for the card at the top of "What to do about it": a word and a sign for
    the answer (found, or not decided), what fits, what was ruled out, the one quick look, what each result of it means, and what to do
    then. A $null guide (a results file of an older version) gives Shown = $false. Words only; nothing is decided here.
    #>
    [CmdletBinding()]
    param([AllowNull()]$Guide)
    $arrow = [string][char]0x2192
    $bullet = [string][char]0x2022
    if ($null -eq $Guide) {
        return [pscustomobject][ordered]@{ Shown = $false; Decided = $false; Open = $false; Mark = ''; MarkGlyph = ''; Heading = ''; Lead = ''; Say = ''
            Found = @(); HasFound = $false; FoundLabel = ''; Fits = @(); HasFits = $false; FitsLabel = ''; RuledOut = @(); HasRuledOut = $false; RuledOutLabel = ''
            Look = ''; LookLabel = ''; HasLook = $false; Outcomes = @(); HasOutcomes = $false; OutcomesLabel = ''; Then = ''; HasThen = $false; Text = '' }
    }
    $decided = [bool]$Guide.Decided
    $found = @($Guide.Found | ForEach-Object {
            $ev = @($_.Evidence | Where-Object { $_ })
            [pscustomobject][ordered]@{ Line = ('{0}. {1}' -f $_.Rank, $_.Cause); EvidenceText = (($ev | ForEach-Object { '{0} {1}' -f $bullet, $_ }) -join "`r`n"); HasEvidence = ($ev.Count -gt 0) }
        })
    $fits = @($Guide.Fits | ForEach-Object { [pscustomobject][ordered]@{ Line = ('{0}. {1}' -f $_.Rank, $_.Cause) } })
    $out = @($Guide.RuledOut | ForEach-Object { [pscustomobject][ordered]@{ Line = ('{0}. {1}' -f $_.Rank, $_.Cause); By = $(if ($_.By) { 'Because: ' + [string]$_.By } else { '' }); HasBy = [bool]$_.By } })
    # The pane is narrow and the numbered causes stand just above, so a result of the look points to the number ("-> Cause 2").
    $outcomes = @($Guide.Outcomes | ForEach-Object { [pscustomobject][ordered]@{ If = ('When you see: {0}' -f $_.If); ThenLine = ('{0} Cause {1}' -f $arrow, $_.Rank) } })
    $say = ('{0}. {1}. {2}' -f $Guide.Mark, ([string]$Guide.Heading).TrimEnd('.'), $Guide.Lead)
    if ($Guide.Look) { $say += (' {0}: {1}' -f $Guide.LookLabel, $Guide.Look) }
    if ($Guide.Then) { $say += ' ' + [string]$Guide.Then }
    return [pscustomobject][ordered]@{
        Shown         = $true
        Decided       = $decided
        Open          = (-not $decided)
        Mark          = [string]$Guide.Mark
        # A sign of its own for each answer (with the word and the frame, so that colour is never the only difference).
        MarkGlyph     = [string][char]$(if ($decided) { 0xE73E } else { 0xE897 })
        Heading       = [string]$Guide.Heading
        Lead          = [string]$Guide.Lead
        Say           = $say
        Found         = $found
        HasFound      = ($decided -and $found.Count -gt 0)
        FoundLabel    = [string]$Guide.FoundLabel
        Fits          = $fits
        HasFits       = ((-not $decided) -and $fits.Count -gt 0)
        FitsLabel     = [string]$Guide.FitsLabel
        RuledOut      = $out
        HasRuledOut   = ($out.Count -gt 0)
        RuledOutLabel = [string]$Guide.RuledOutLabel
        Look          = [string]$Guide.Look
        LookLabel     = [string]$Guide.LookLabel
        HasLook       = [bool]$Guide.Look
        Outcomes      = $outcomes
        HasOutcomes   = ($outcomes.Count -gt 0)
        OutcomesLabel = [string]$Guide.OutcomesLabel
        Then          = [string]$Guide.Then
        HasThen       = [bool]$Guide.Then
        Text          = [string]$Guide.Text
    }
}

function ConvertTo-MspkiGuiDiagnosisView {
    <#
    .SYNOPSIS
    The "Probable causes and next steps" of a finding as view-model data for the guided walkthrough in the details pane (and a
    plain-text copy of it): what it means, the causes ranked, what this run observed for each, each read-only check as its own row
    (with the keys the pane uses to copy it or mark it as checked), the fix with its owner, and the sources.
    A $null diagnosis (a passing finding) gives HasDiagnosis = $false.
    #>
    [CmdletBinding()]
    param([AllowNull()]$Diagnosis, [string[]]$CheckedKeys = @(), [AllowNull()]$Finding = $null, [string]$DomainController = '')
    $d = $Diagnosis
    if ($null -eq $d) {
        return [pscustomobject][ordered]@{ HasDiagnosis = $false; Title = ''; Summary = ''; BasisNote = ''; CausesHeading = ''; Guide = (ConvertTo-MspkiGuiGuideView -Guide $null); Causes = @(); SourceItems = @(); SourcesText = ''; CopyText = ''; ObservedCount = 0 }
    }
    # GUI-10: how far this run got with the cause, laid out once for the pane, the copied text and the report (words only).
    $guide = $null
    try { if ($null -ne (Get-Command -Name 'Get-MspkiDiagnosisGuide' -ErrorAction SilentlyContinue)) { $guide = Get-MspkiDiagnosisGuide -Diagnosis $d } } catch { $guide = $null }
    $bullet = [string][char]0x2022
    $lines = New-Object 'System.Collections.Generic.List[string]'
    # D-39: a permission refusal names what was read ("... was refused while reading the CA's properties").
    $diagTitle = [string]$d.Title
    if ([string]$d.Topic -eq 'PERMISSION_DENIED' -and $null -ne $Finding) { $pm = [regex]::Match([string]$Finding.Message, '(?i)Permission denied while ([^.]+)'); if ($pm.Success) { $diagTitle = 'The account running the tool was refused while {0}' -f $pm.Groups[1].Value } }
    $lines.Add('Probable causes and next steps: ' + $diagTitle)
    $lines.Add([string]$d.Summary)
    if ($null -ne $guide) { $lines.Add(''); $lines.Add([string]$guide.Text); $lines.Add(''); $lines.Add('The causes, one by one:') } else { $lines.Add([string]$d.BasisNote) }
    $checked = @{}
    foreach ($k in @($CheckedKeys)) { if ($k) { $checked[[string]$k] = $true } }
    $causes = @(foreach ($c in @($d.Causes)) {
        $rank = [int]$c.Rank
        $because = @($c.Because | Where-Object { $_ })
        $confirm = @($c.Confirm | Where-Object { $_ } | ForEach-Object { Expand-MspkiGuiCheckText -Text ([string]$_) -Finding $Finding -DomainController $DomainController })
        $fix = @($c.Fix | Where-Object { $_ })
        $bt = (($because | ForEach-Object { '{0} {1}' -f $bullet, $_ }) -join "`r`n")
        $supported = Test-MspkiGuiCauseSupported -Cause $c
        $ft =(($fix | ForEach-Object { '{0} {1}' -f $bullet, $_ }) -join "`r`n")
        $i = 0
        $checks = @(foreach ($t in $confirm) {
            $key = '{0}:{1}' -f $rank, $i
            $short = [string]$t; if ($short.Length -gt 60) { $short = $short.Substring(0, 57) + '...' }
            [pscustomobject][ordered]@{
                Key = $key; Text = [string]$t; Checked = $checked.ContainsKey($key); IsCommand = (Test-MspkiGuiCheckIsCommand -Text ([string]$t))
                CopyTag = ('copycheck:{0}:{1}' -f $rank, $i); ToggleTag = ('toggle:{0}:{1}' -f $rank, $i)
                ToggleName = ('Mark as checked: {0}' -f $short); CopyName = ('Copy this check: {0}' -f $short)
            }
            $i++
        })
        $ct = (($confirm | ForEach-Object { '{0} {1}' -f $bullet, $_ }) -join "`r`n")
        $lines.Add(('{0}. {1} [{2}]' -f $c.Rank, $c.Cause, $c.Likelihood))
        if ($bt) { if ($supported) { $lines.Add('   Observed in this run:') } else { $lines.Add('   Hint (not enough to rank it higher):') }; $lines.Add($bt) }
        if ($ct) { $lines.Add('   How to confirm (read-only):'); $lines.Add($ct) }
        if ($ft) { $lines.Add(('   How to fix (action for the {0}):' -f $c.FixOwner)); $lines.Add($ft) }
        [pscustomobject][ordered]@{
            Rank        = $rank
            Heading     = ('{0}. {1}' -f $c.Rank, $c.Cause)
            Cause       = [string]$c.Cause
            Likelihood  = [string]$c.Likelihood
            IsTop       = ($rank -eq 1 -and $supported)
            Observed    = $supported
            HasBecause  = ($supported -and [bool]$bt)
            BecauseText = $bt
            HasHint     = ((-not $supported) -and [bool]$bt)
            HintText    = $(if ($bt) { 'Hint: ' + ((@($because) | ForEach-Object { [string]$_ }) -join '; ') } else { '' })
            Checks      = $checks
            HasChecks   = ($checks.Count -gt 0)
            CopyChecksTag = ('copychecks:{0}' -f $rank)
            ChecksCopyText = (($checks | ForEach-Object -Begin { $n = 0 } -Process { $n++; '{0}. {1}' -f $n, $_.Text }) -join "`r`n")
            ConfirmText = $ct
            FixOwner    = [string]$c.FixOwner
            FixLabel    = ('How to fix: an action for the {0} (this tool changes nothing)' -f $c.FixOwner)
            FixText     = $ft
            HasFix      = [bool]$ft
            CopyFixTag  = ('copyfix:{0}' -f $rank)
        }
    })
    $j = 0
    $srcItems = @(foreach ($s in @($d.Sources)) {
        [pscustomobject][ordered]@{ Title = [string]$s.Title; Publisher = [string]$s.Publisher; Url = [string]$s.Url; CopyTag = ('copysource:{0}' -f $j); CopyName = ('Copy the address of: {0}' -f $s.Title) }
        $j++
    })
    $srcText = ((@($d.Sources) | ForEach-Object { '{0} ({1}){2}{3}' -f $_.Title, $_.Publisher, "`r`n", $_.Url }) -join "`r`n`r`n")
    if ($srcText) { $lines.Add('Sources:'); $lines.Add($srcText) }
    return [pscustomobject][ordered]@{
        HasDiagnosis = $true
        Title        = $diagTitle
        Summary      = [string]$d.Summary
        BasisNote    = [string]$d.BasisNote
        CausesHeading = (Get-MspkiGuiCauseHeading -Diagnosis $d)
        Guide        = (ConvertTo-MspkiGuiGuideView -Guide $guide)
        Causes       = $causes
        ObservedCount = @($causes | Where-Object { $_.Observed }).Count
        SourceItems  = $srcItems
        SourcesText  = $srcText
        CopyText     = ($lines -join "`r`n")
    }
}

function Get-MspkiGuiFindingDetail {
    <#
    .SYNOPSIS
    Every field of a finding, grouped for the details pane: header fields, sources, layer statuses, evidence, remediation, notes.
    Empty values show as a dash so that no field looks forgotten.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Finding, [bool]$CanGoBack = $false, [string]$BackText = 'Back to the item', [string[]]$CheckedKeys = $null, [string]$CheckNote = '')
    $f = $Finding
    # The checks this user marked as done for this finding (kept with the run); the window passes none in unit tests.
    if ($null -eq $CheckedKeys) {
        $CheckedKeys = @()
        if ($null -ne $script:MspkiGui -and $script:MspkiGui.ContainsKey('CheckState') -and $null -ne $script:MspkiGui.CheckState) {
            $CheckedKeys = @(Get-MspkiGuiCheckedKey -State $script:MspkiGui.CheckState -FindingId ([string]$f.Id))
            $CheckNote = [string]$script:MspkiGui.CheckState.Note
        }
    }
    $dash = [string][char]0x2014
    # D-23: only the properties that have a value, with readable names; the finding id is last ("Finding id").
    $fieldNames = @('Category', 'Target', 'Endpoint', 'RelatedCA', 'Role', 'Status', 'StatusCode', 'Severity', 'Confidence', 'Scope', 'Stage', 'Timestamp', 'Forest', 'Domain', 'Id')
    $hasLabel = [bool](Get-Command -Name 'Get-MspkiGuiPropertyLabel' -ErrorAction SilentlyContinue)
    $fields = @(foreach ($n in $fieldNames) {
        $v = [string]$f.$n
        if (-not $v) { continue }
        if ($n -eq 'Severity' -and $v -eq 'None') { continue }
        if ($n -eq 'Status') { $v = Get-MspkiGuiStatusLabel -Value (Get-MspkiGuiFindingStatusKey -Finding $f) }
        if ($n -eq 'Timestamp') { $dt = ConvertTo-MspkiGuiDateTime -Value $f.Timestamp; if ($null -ne $dt) { $v = Format-MspkiGuiTime -Value $dt } }
        $label = $n
        if ($n -eq 'Id') { $label = 'Finding id' } elseif ($n -eq 'StatusCode') { $label = 'Status code' } elseif ($n -eq 'RelatedCA') { $label = 'Related CA' } elseif ($hasLabel) { $label = Get-MspkiGuiPropertyLabel -Name $n }
        [pscustomobject][ordered]@{ Name = $label; Value = $v }
    })
    $layerMap = @(@('DNS', 'DnsStatus'), @('TCP', 'TcpStatus'), @('TLS', 'TlsStatus'), @('HTTP', 'HttpStatus'), @('Redirect', 'RedirectStatus'),
        @('Content', 'ContentStatus'), @('Chain', 'ChainStatus'), @('Discovery', 'DiscoveryStatus'))
    $layers = @(foreach ($l in $layerMap) {
        $v = [string]$f.($l[1])
        if (-not $v) { $v = 'NotTested' }
        $pill = Get-MspkiGuiStatusPill -Value $v -Text ('{0}: {1}' -f $l[0], (Get-MspkiGuiStatusLabel -Value $v))
        [pscustomobject][ordered]@{ Name = $l[0]; Status = $v; Pill = $pill }
    })
    # G5 (test round 0): only the layers this check really tested are listed; seven "Not tested" lines on a fine finding read as failures.
    $layers = @($layers | Where-Object { $_.Status -ne 'NotTested' })
    $sources = [string[]]@($f.Sources | Where-Object { $_ })
    $evidence = ((@($f.Evidence) | Where-Object { $null -ne $_ }) -join "`r`n")
    $title = Get-MspkiGuiFindingTitle -Finding $f
    $dg = $null
    try { $dg = Get-MspkiFindingDiagnosis -Finding $f } catch { $dg = $null }
    $dcName = ''; if ($null -ne $script:MspkiGui -and $script:MspkiGui.ContainsKey('Summary') -and $null -ne $script:MspkiGui.Summary -and $null -ne $script:MspkiGui.Summary.PSObject.Properties['DomainController']) { $dcName = [string]$script:MspkiGui.Summary.DomainController }
    $diag = ConvertTo-MspkiGuiDiagnosisView -Diagnosis $dg -CheckedKeys $CheckedKeys -Finding $f -DomainController $dcName
    # GUI-2 Part B: the fix card (a fix script for a confirmed cause, several, a quiet line, or nothing to repair). Always there, so the pane's
    # bindings have something to read; HasCard says whether anything is shown.
    $fix = $null
    if (Get-Command -Name 'Get-MspkiGuiFixCard' -ErrorAction SilentlyContinue) {
        try {
            # In the window the states come from the background job (no catalog work on the window's thread); a finding it has no state
            # for shows no card. Without a window (tests, tools) the state is worked out here.
            if ($null -ne $script:MspkiGui -and $script:MspkiGui.ContainsKey('Ui')) {
                $fs = $script:MspkiGui.FixStates
                if ($null -ne $fs -and $fs.ContainsKey([string]$f.Id)) { $fix = Get-MspkiGuiFixCard -Finding $f -State $fs[[string]$f.Id] }
            }
            else { $fix = Get-MspkiGuiFixCard -Finding $f }
        }
        catch { $fix = $null }
    }
    if ($null -eq $fix) { $fix = [pscustomobject]@{ HasCard = $false; State = 'None'; IsScript = $false; IsQuiet = $false; Heading = ''; Text = ''; HasText = $false; Why = ''; HasWhy = $false; Rows = @(); Say = '' } }
    $copy = New-Object 'System.Collections.Generic.List[string]'
    $copy.Add(('{0} [{1}] {2}' -f $f.Id, $f.Status, $title))
    $copy.Add([string]$f.Message)
    foreach ($x in $fields) { $copy.Add(('{0}: {1}' -f $x.Name, $x.Value)) }
    if ($sources.Count -gt 0) { $copy.Add(('Sources: {0}' -f ($sources -join '; '))) }
    if ($evidence) { $copy.Add('Evidence:'); $copy.Add($evidence) }
    if ($f.Remediation) { $copy.Add(('Remediation: {0}' -f $f.Remediation)) }
    if ($diag.HasDiagnosis) { $copy.Add(''); $copy.Add($diag.CopyText) }
    if ($f.Notes) { $copy.Add(('Notes: {0}' -f $f.Notes)) }
    return [pscustomobject][ordered]@{
        Kind           = 'Finding'
        Fix            = $fix
        HasDiagnosis   = $diag.HasDiagnosis
        DiagTitle      = $diag.Title
        DiagSummary    = $diag.Summary
        DiagBasis      = $diag.BasisNote
        DiagCausesHeading = $diag.CausesHeading
        DiagGuide      = $diag.Guide
        NoDiagGuide    = (-not [bool]$diag.Guide.Shown)
        DiagCausesLabel = $(if ([bool]$diag.Guide.Shown) { 'The causes, one by one' } else { '' })
        DiagCauses     = $diag.Causes
        DiagSources    = $diag.SourcesText
        DiagSourceItems = $diag.SourceItems
        DiagObservedCount = $diag.ObservedCount
        CheckNote      = $CheckNote
        Id             = [string]$f.Id
        Status         = [string]$f.Status
        StatusPill     = (Get-MspkiGuiFindingPill -Finding $f)
        SeverityPill   = (Get-MspkiGuiStatusPill -Value ([string]$f.Severity) -Kind Severity)
        ConfidencePill = (Get-MspkiGuiStatusPill -Value ([string]$f.Confidence) -Kind Confidence)
        Title          = $title
        Message        = (Get-MspkiGuiReadableName -Name (Format-MspkiGuiTextTimes -Text ([string]$f.Message)))
        MessageIsLong  = (([string]$f.Message).Length -gt 170)
        # GUI-7 Priority 3c (D34): the card that says where a listed-address confirmation came from; $null for every other finding.
        Listed         = (Get-MspkiGuiListedAddressNote -Finding $f)
        HasListed      = ($null -ne (Get-MspkiGuiListedAddressNote -Finding $f))
        Fields         = $fields
        Sources        = $sources
        Layers         = $layers
        HasLayers      = (@($layers).Count -gt 0)
        Evidence       = $evidence
        HasEvidence    = [bool]$evidence
        Remediation    = [string]$f.Remediation
        HasRemediation = [bool]$f.Remediation
        Notes          = [string]$f.Notes
        HasNotes       = [bool]$f.Notes
        CanGoBack      = $CanGoBack
        BackText       = $BackText
        CopyText       = ($copy -join "`r`n")
    }
}

function ConvertTo-MspkiGuiDateTime {
    <#
    .SYNOPSIS
    A date from results.json (a string in Windows PowerShell 5.1, a DateTime in newer hosts) as a UTC DateTime, or $null.
    #>
    [CmdletBinding()]
    param([AllowNull()]$Value)
    if ($null -eq $Value -or '' -eq [string]$Value) { return $null }
    if ($Value -is [DateTime]) { return $Value.ToUniversalTime() }
    $d = [DateTime]::MinValue
    if ([DateTime]::TryParse([string]$Value, [System.Globalization.CultureInfo]::InvariantCulture, [System.Globalization.DateTimeStyles]::AdjustToUniversal -bor [System.Globalization.DateTimeStyles]::AssumeUniversal, [ref]$d)) { return $d }
    return $null
}

function Get-MspkiGuiDurationText {
    <#
    .SYNOPSIS
    "m:ss" (or "h:mm:ss") for a number of seconds.
    #>
    [CmdletBinding()]
    param([double]$Seconds)
    $t = [TimeSpan]::FromSeconds([math]::Max(0, [math]::Round($Seconds)))
    if ($t.TotalHours -ge 1) { return ('{0}:{1:00}:{2:00}' -f [int][math]::Floor($t.TotalHours), $t.Minutes, $t.Seconds) }
    return ('{0}:{1:00}' -f [int][math]::Floor($t.TotalMinutes), $t.Seconds)
}

function Get-MspkiGuiRoleText {
    <#
    .SYNOPSIS
    Plain-language name of a CA role value from the engine (EnterpriseSubordinate -> "Enterprise subordinate CA").
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][string]$Role)
    if (-not $Role) { return '' }
    $words = ($Role -creplace '([a-z])([A-Z])', '$1 $2').ToLowerInvariant()
    $words = $words.Substring(0, 1).ToUpperInvariant() + $words.Substring(1)
    if ($words -notmatch '\bCA\b|\bca$') { $words += ' CA' }
    return $words
}

function Get-MspkiGuiWorstStatus {
    <#
    .SYNOPSIS
    The most serious status among findings, as the window names it (Get-MspkiGuiStatusKey: "CouldNotCheck" for a permission or support skip; '' when there are none).
    #>
    [CmdletBinding()]
    param([AllowEmptyCollection()][object[]]$Findings = @())
    $worst = ''; $rank = -2
    foreach ($f in @($Findings | Where-Object { $null -ne $_ })) {
        $r = Get-MspkiGuiRank -Kind Status -Value ([string]$f.Status)
        if ($r -gt $rank) { $rank = $r; $worst = Get-MspkiGuiFindingStatusKey -Finding $f }
    }
    return $worst
}

function Test-MspkiGuiOptionalRead {
    <#
    .SYNOPSIS
    True for a finding that only says an OPTIONAL read of a CA's database was not made (SCENARIOS B2-02): the issued-certificate inventory
    (opt-in) or the NDES rows, skipped because the component is not on this computer, the right is missing or the option was off. Such a
    finding is listed and counted like any other; it is not a check of the CA, so it never becomes the CA's headline status.
    FIX-7 V1-25: the same for the administrator-only CA-side settings that this account was not allowed to read (Test-MspkiGuiNeedsRightsRead,
    owner decisions D19 and D27: "needs rights"). The CA answered; a normal user must not see a healthy CA as "Could not check". The
    CA's state then carries a "needs rights" note instead.
    #>
    [CmdletBinding()]
    param([AllowNull()]$Finding)
    if ($null -eq $Finding -or [string]$Finding.Status -ne 'Skipped') { return $false }
    if (Test-MspkiGuiNeedsRightsRead -Finding $Finding) { return $true }
    return (@($Finding.Sources) -contains 'CA:CertificateAuthority.View')
}

function Test-MspkiGuiNeedsRightsRead {
    <#
    .SYNOPSIS
    FIX-7 V1-25: true for the finding that says the administrator-only CA-side settings of a CA (auditing, ESC6, ESC7, ESC11, ESC16, read
    on the CA host) were not read because this account lacks the rights ("needs rights", owner decision D19). It is the same set that
    Get-MspkiAdminOnlyGap counts as "the CA-side settings" (CA category, source CAHost:WMI:StdRegProv), narrowed to the refusal. Pure.
    #>
    [CmdletBinding()]
    [OutputType([bool])]
    param([AllowNull()]$Finding)
    if ($null -eq $Finding -or [string]$Finding.Status -ne 'Skipped' -or [string]$Finding.StatusCode -ne 'PERMISSION_DENIED' -or [string]$Finding.Category -ne 'CA') { return $false }
    return (@($Finding.Sources | ForEach-Object { [string]$_ }) -contains 'CAHost:WMI:StdRegProv')
}

function Get-MspkiGuiOptionalReadMark {
    # The optional reads among the findings, as "#opt:<finding id>" keys: the map worker gets them with the statuses, so a CA node can
    # leave them out of its colour.
    param([AllowEmptyCollection()][object[]]$Findings = @())
    $h = @{}
    foreach ($f in @($Findings)) { if (Test-MspkiGuiOptionalRead -Finding $f) { $h['#opt:' + [string]$f.Id] = 'Skipped' } }
    return $h
}

function Get-MspkiGuiOtherCaNames {
    <#
    .SYNOPSIS
    The names (lower case) of every CA in the run other than this one: Enterprise CAs and the CAs of the CA certificates. Pure.
    #>
    [CmdletBinding()]
    param([AllowNull()]$Inventory, [AllowEmptyString()][string]$Name = '', [AllowEmptyString()][string]$CommonName = '')
    $set = @{}
    if ($null -eq $Inventory) { return $set }
    $add = { param([string]$n) if ($n) { $set[$n.Trim().ToLowerInvariant()] = $true } }
    foreach ($c in @($Inventory.EnterpriseCAs)) { if ($null -ne $c) { & $add ([string]$c.Name); if ($null -ne $c.PSObject.Properties['CommonName']) { & $add ([string]$c.CommonName) } } }
    if ($null -ne $Inventory.PSObject.Properties['CACertificates']) {
        foreach ($c in @($Inventory.CACertificates)) {
            if ($null -eq $c) { continue }
            if ($null -ne $c.PSObject.Properties['CAName']) { & $add ([string]$c.CAName) }
            if ($null -ne $c.PSObject.Properties['Info'] -and $null -ne $c.Info -and [string]$c.Info.Subject -match '^CN=([^,]+)') { & $add $Matches[1] }
        }
    }
    foreach ($n in @($Name, $CommonName)) { if ($n) { $set.Remove($n.Trim().ToLowerInvariant()) } }
    return $set
}

function Test-MspkiGuiFindingOwnCa {
    <#
    .SYNOPSIS
    True when a finding is about this CA itself (FIX-3 A1): its subject (the CN of a distinguished name, else the target) is not another CA
    of the run, and a CRL finding counts only when this CA issued the CRL (the target of a CRL finding is its issuer). Pure.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Finding, [string]$Name, [string]$CommonName, [hashtable]$OtherCas = @{})
    $t = ([string]$Finding.Target).Trim()
    $subject = $t
    if ($t -match '^CN=([^,]+)') { $subject = $Matches[1].Trim() }
    $s = $subject.ToLowerInvariant()
    $own = ($s -eq ([string]$Name).ToLowerInvariant() -or $s -eq ([string]$CommonName).ToLowerInvariant())
    if ([string]$Finding.Category -eq 'CRL') { return $own }
    if ($own) { return $true }
    return (-not $OtherCas.ContainsKey($s))
}

function Get-MspkiGuiCaStatusPill {
    <#
    .SYNOPSIS
    The status pill of a CA from its own findings. FIX-3 A7 (owner decision): when every finding is Pass or Information the CA shows the
    healthy status ("Healthy", the map's word for the Good tone) with the number of notes beside it, never "Information"; otherwise the
    worst status; "No findings" when there are none. Pure.
    #>
    [CmdletBinding()]
    param([AllowEmptyCollection()][object[]]$Findings = @(),
        # FIX-7 V1-25: the CA-side settings of this CA need rights this account does not have: said beside a healthy state.
        [switch]$NeedsRights,
        # GUI-8 (D69): the exact right and host, in the finding's own words ("local Administrators on <host>").
        [AllowEmptyString()][string]$RightText = '')
    $worst = Get-MspkiGuiWorstStatus -Findings $Findings
    $rights = $(if ($NeedsRights) { $script:MspkiGuiDot + 'needs ' + $(if ($RightText) { $RightText } else { Get-MspkiGuiRightPhrase -Kind LocalAdmin -Role 'the CA host' }) } else { '' })
    if (-not $worst) { return (New-MspkiGuiPill -Text ('No findings' + $rights) -Tone Neutral -Code 0xE738) }
    if ($worst -in @('Pass', 'Information')) {
        $notes = @($Findings | Where-Object { $null -ne $_ -and [string]$_.Status -eq 'Information' }).Count
        $text = $(if ($notes -gt 0) { 'Healthy' + $script:MspkiGuiDot + (Format-MspkiGuiCount -Count $notes -Singular 'note') } else { 'Healthy' })
        return (New-MspkiGuiPill -Text ($text + $rights) -Tone Good -Code 0xE73E)
    }
    return (Get-MspkiGuiStatusPill -Value $worst)
}

function Get-MspkiGuiCaCard {
    <#
    .SYNOPSIS
    One CA card: name, host, role, certificate expiry, CRL state, template and finding counts, worst status.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]$CA,
        [AllowEmptyCollection()][object[]]$Findings = @(),
        [AllowNull()]$Inventory = $null,
        [AllowNull()]$RunInfo = $null
    )
    $name = [string]$CA.Name
    $cn = $(if ($null -ne $CA.PSObject.Properties['CommonName'] -and [string]$CA.CommonName) { [string]$CA.CommonName } else { $name })
    $related = @($Findings | Where-Object { $null -ne $_ -and ($_.RelatedCA -eq $name -or (@(([string]$_.RelatedCA) -split '\s*,\s*') -contains $name) -or ($_.Category -eq 'CA' -and $_.Target -eq $name)) })
    # FIX-3 A1 (REVIEW-GUI-1 D1): RelatedCA links a finding to every CA it touches (a root's CRL names the CAs under it). The card counts
    # only the findings about this CA itself: never a finding whose subject is another CA of the run, and a CRL only when this CA issued it.
    $others = Get-MspkiGuiOtherCaNames -Inventory $Inventory -Name $name -CommonName $cn
    $related = @($related | Where-Object { Test-MspkiGuiFindingOwnCa -Finding $_ -Name $name -CommonName $cn -OtherCas $others })
    # FIX-1 item 1.4 (A5-05): the card states the health of the CA itself. A service that depends on the CA (NDES, Web Enrollment, the
    # enrollment web services, the Intune connector) has its own card on the PKI services page; when it fails, this card names it as a
    # dependent service and does not turn the CA "Failing".
    $depCats = @('NDES', 'CES', 'CEP', 'WebEnrollment', 'IntuneConnector')
    $mine = @($related | Where-Object { $depCats -notcontains [string]$_.Category })
    $deps = @($related | Where-Object { $depCats -contains [string]$_.Category })
    $depWorst = ''; $depText = ''
    $depBad = @($deps | Where-Object { [string]$_.Status -in @('Fail', 'Critical') })
    $depWarn = @($deps | Where-Object { [string]$_.Status -eq 'Warning' })
    # (Inside a switch, $_ is the value switched on: the finding is kept in $d, or every other category came out empty.)
    $depNames = { param($list) (@($list | ForEach-Object { $d = $_; '{0} on {1}' -f $(switch ([string]$d.Category) { 'WebEnrollment' { 'Web Enrollment' } 'IntuneConnector' { 'Intune connector' } default { [string]$d.Category } }), [string]$d.Target } | Select-Object -Unique -First 3) -join ', ') }
    if ($depBad.Count -gt 0) { $depWorst = 'Fail'; $depText = '{0} failing ({1})' -f (Format-MspkiGuiCount -Count $depBad.Count -Singular 'dependent service'), (& $depNames $depBad) }
    elseif ($depWarn.Count -gt 0) { $depWorst = 'Warning'; $depText = '{0} with a warning ({1})' -f (Format-MspkiGuiCount -Count $depWarn.Count -Singular 'dependent service'), (& $depNames $depWarn) }
    $dash = [string][char]0x2014
    $certs = @()
    if ($null -ne $Inventory) {
        $pattern = 'CN=' + [regex]::Escape($name) + '(,|$)'
        $certs = @($Inventory.CACertificates | Where-Object { $_ -and ($_.CAName -eq $name -or ([string]$_.Info.Subject) -match $pattern) })
    }
    $current = @($certs | Where-Object { $_.Lifecycle -eq 'Current' })
    if ($current.Count -eq 0) { $current = $certs }
    $cert = $null
    foreach ($c in $current) {
        if ($null -eq $cert -or ([double]$c.Info.DaysLeft) -gt ([double]$cert.Info.DaysLeft)) { $cert = $c }
    }
    $role = ''
    if ($null -ne $cert) { $role = Get-MspkiGuiRoleText -Role ([string]$cert.Role) }
    if (-not $role -and $CA.Properties -and $CA.Properties.CATypeName) { $role = Get-MspkiGuiRoleText -Role ([string]$CA.Properties.CATypeName) }
    if (-not $role) { $role = 'Enterprise CA (from Active Directory)' }
    $expiry = 'Certificate not found in the results'
    $expiryPill = New-MspkiGuiPill -Text 'Expiry unknown' -Tone Neutral -Code 0xE897
    if ($null -ne $cert -and $null -ne $cert.Info.DaysLeft -and '' -ne [string]$cert.Info.DaysLeft) {
        $days = [int][math]::Floor([double]$cert.Info.DaysLeft)
        $end = ConvertTo-MspkiGuiDateTime -Value $cert.Info.NotAfter
        $endText = $dash
        if ($null -ne $end) { $endText = $end.ToUniversalTime().ToString('d MMM yyyy', [System.Globalization.CultureInfo]::InvariantCulture) }
        $isRoot = ([string]$cert.Role) -like '*Root*'
        $warn = 180; $crit = 90
        if ($isRoot) { $warn = 730; $crit = 365 }
        if ($null -ne $RunInfo -and $null -ne $RunInfo.Parameters) {
            $p = $RunInfo.Parameters
            if ($isRoot) { if ($p.RootCaWarningDays) { $warn = [int]$p.RootCaWarningDays }; if ($p.RootCaCriticalDays) { $crit = [int]$p.RootCaCriticalDays } }
            else { if ($p.IssuingCaWarningDays) { $warn = [int]$p.IssuingCaWarningDays }; if ($p.IssuingCaCriticalDays) { $crit = [int]$p.IssuingCaCriticalDays } }
        }
        # GUI-2 (REVIEW-GUI-1 D26): the same words as the hierarchy ("9 years left", "41 days left"), never "3652 days left".
        $span = Get-MspkiGuiSpanText -Days ([double]$days) -Coarse
        if ($days -lt 0) { $expiryPill = New-MspkiGuiPill -Text ('Expired {0} ago' -f $span) -Tone Bad -Code 0xE711 }
        elseif ($days -le $crit) { $expiryPill = New-MspkiGuiPill -Text ('{0} left' -f $span) -Tone Bad -Code 0xE823 }
        elseif ($days -le $warn) { $expiryPill = New-MspkiGuiPill -Text ('{0} left' -f $span) -Tone Warn -Code 0xE823 }
        else { $expiryPill = New-MspkiGuiPill -Text ('{0} left' -f $span) -Tone Good -Code 0xE73E }
        $expiry = 'Certificate expires {0}' -f $endText
    }
    # CRL state: the CRL findings for this CA; else the state the CA itself reported; else "not checked".
    $crlFindings = @($mine | Where-Object { $_.Category -eq 'CRL' })
    # Batch 2 item 4: the same rule as the coverage model (Get-MspkiRunCoverage): a CRL finding whose issuer is this CA counts, so an unread
    # CA whose CRLs were checked in Active Directory never says "not read" here while the headline and the Timeline say "checked".
    if ($crlFindings.Count -eq 0) {
        $rx = '^(CN=)?' + [regex]::Escape($cn) + '(,|$)'   # B2-05: subject (older results) or name
        $crlFindings = @($Findings | Where-Object { $null -ne $_ -and [string]$_.Category -eq 'CRL' -and [string]$_.Target -match $rx })
    }
    $crlPill = New-MspkiGuiPill -Text 'CRL not checked' -Tone Neutral -Code 0xE738
    # An unread CA with no CRL of its own checked: the Overview's words ("CRLs not checked").
    if (-not $CA.Properties) { $crlPill = New-MspkiGuiPill -Text 'CRLs not checked' -Tone Neutral -Code 0xE738 }
    if ($crlFindings.Count -gt 0) {
        $w = Get-MspkiGuiWorstStatus -Findings $crlFindings
        switch ($w) {
            'Pass' { $crlPill = New-MspkiGuiPill -Text 'CRL healthy' -Tone Good -Code 0xE73E }
            'Information' { $crlPill = New-MspkiGuiPill -Text 'CRL information only' -Tone Info -Code 0xE946 }
            # FIX-1 item 1.3: the card names the engine's finding (a CRL the CA should have replaced), as the Timeline does.
            'Warning' { $crlPill = New-MspkiGuiPill -Text $(if (@($crlFindings | Where-Object { [string]$_.StatusCode -eq 'PUBLICATION_OVERDUE' }).Count -gt 0) { 'New CRL overdue' } else { 'CRL warning' }) -Tone Warn -Code 0xE7BA }
            'Error' { $crlPill = New-MspkiGuiPill -Text 'CRL check failed' -Tone Admin -Code 0xE783 }
            'Skipped' { $crlPill = New-MspkiGuiPill -Text 'CRL check skipped' -Tone Neutral -Code 0xE893 }
            'CouldNotCheck' { $crlPill = New-MspkiGuiPill -Text 'CRL could not be checked' -Tone Admin -Code 0xE72E }
            default { $crlPill = New-MspkiGuiPill -Text 'CRL failing' -Tone Bad -Code 0xE711 }
        }
    }
    elseif ($CA.Properties -and @($CA.Properties.SigningCertificates).Count -gt 0) {
        $st = @($CA.Properties.SigningCertificates | Where-Object { $_.CrlState } | Select-Object -Last 1)
        if ($st.Count -gt 0) { $crlPill = New-MspkiGuiPill -Text ('CRL state: {0}' -f $st[0].CrlState) -Tone Info -Code 0xE946 }
    }
    # SCENARIOS B2-02: an optional read of the CA's database that was not made is not a check of the CA: a healthy CA stays "Pass".
    # FIX-7 V1-25: nor are the administrator-only CA-side settings this account may not read; the state says "needs rights" instead.
    $counted = @($mine | Where-Object { -not (Test-MspkiGuiOptionalRead -Finding $_) })
    $needsRights = (@($mine | Where-Object { Test-MspkiGuiNeedsRightsRead -Finding $_ }).Count -gt 0)
    $worst = Get-MspkiGuiWorstStatus -Findings $counted
    # GUI-8 (D69): the state names the exact right and the host, as the finding does.
    $rightText = ''
    if ($needsRights) {
        foreach ($rf in @($mine | Where-Object { Test-MspkiGuiNeedsRightsRead -Finding $_ })) { $rightText = Get-MspkiGuiRightFromFinding -Finding $rf; if ($rightText) { break } }
        if (-not $rightText) { $rightText = Get-MspkiGuiRightPhrase -Kind LocalAdmin -Name ([string]$CA.DnsHostName) -Role 'the CA host' }
    }
    $statusPill = Get-MspkiGuiCaStatusPill -Findings $counted -NeedsRights:$needsRights -RightText $rightText
    # GUI-9: the same state in two parts, for a place too narrow for one badge (the Hierarchy list): the state alone, and the right
    # with its host in the same words. Empty when the badge holds no right (a CA with a problem of its own shows that problem).
    $statePill = $statusPill; $rightsNote = ''
    if ($needsRights) {
        $statePill = Get-MspkiGuiCaStatusPill -Findings $counted
        if ([string]$statusPill.Text -ne [string]$statePill.Text) { $rightsNote = ([string]$statusPill.Text).Substring(([string]$statePill.Text).Length + $script:MspkiGuiDot.Length) } else { $statePill = $statusPill }
    }
    $rightsLine = $(if ($rightsNote) { 'CA-side settings not read: ' + $rightsNote } else { '' })
    $tplCount = @($CA.Templates | Where-Object { $_ }).Count
    $cesCount = @($CA.EnrollmentServers | Where-Object { $_ }).Count
    $hostName = [string]$CA.DnsHostName
    if (-not $hostName) { $hostName = $dash }
    return [pscustomobject][ordered]@{
        Name         = $name
        Host         = $hostName
        Config       = [string]$CA.Config
        Role         = $role
        Certificate  = $expiry
        ExpiryPill   = $expiryPill
        CrlPill      = $crlPill
        StatusPill   = $statusPill
        StatePill    = $statePill
        RightsText   = $rightsNote
        # FIX-3C (C3C-01): the card shows the state alone as its badge; the right has a line of its own (the Hierarchy list's words), and
        # a screen reader hears the name, the state and the right with its host.
        HasRights    = [bool]$rightsNote
        RightsLine   = $rightsLine
        Say          = ((@($name, ('status: ' + [string]$statePill.Text), $rightsLine) | Where-Object { $_ }) -join ', ')
        Status       = $worst
        Certificates = $certs.Count
        Templates    = $tplCount
        Findings     = $mine.Count
        Ces          = $cesCount
        DependentText  = $depText
        DependentWorst = $depWorst
        Facts        = (@(@(
                (Format-MspkiGuiCount -Count $tplCount -Singular 'published template'),
                (Format-MspkiGuiCount -Count $certs.Count -Singular 'CA certificate'),
                (Format-MspkiGuiCount -Count $cesCount -Singular 'enrollment web service'),
                (Format-MspkiGuiCount -Count $mine.Count -Singular 'finding'),
                $depText) | Where-Object { $_ }) -join $script:MspkiGuiDot)
    }
}

$script:MspkiGuiMethodWords = [ordered]@{
    'AD:RootDSE' = 'Finding the forest and domain controller'; 'AD:PublicKeyServices' = 'Reading the Public Key Services containers'
    'AD:Forest' = 'Reading the forest'; 'AD:Partitions' = 'Reading the domain names'; 'AD:Sites' = 'Reading the sites'; 'AD:Trusts' = 'Reading the trusts'
    'AD:EnrollmentServices' = 'Reading the Enrollment Services objects'; 'AD:KRA' = 'Reading the key recovery agents'; 'AD:OID' = 'Reading the issuance policies'
    'AD:ComputerSite' = 'Finding this computer''s site'; 'CA:GetCAProperty' = 'Reading the CA''s properties'; 'CAHost:ServiceState' = 'Reading the state of Certificate Services on the CA host'; 'WebHost:IisState' = 'Reading the state of the IIS site on a PKI web server'; 'CAHost:Configuration' = 'Reading the CA-side settings on the CA host'; 'NdesHost:Configuration' = 'Reading the templates NDES uses on the NDES host';'CA:CertificateAuthority.View' = 'Reading the CA database view'
    'Local:EventLog' = 'Reading this computer''s event log'; 'Local:Win32_ComputerSystem' = 'Reading this computer''s domain membership'
}

function Get-MspkiGuiMethodText {
    <#
    .SYNOPSIS
    A discovery method in words ("CA:GetCAProperty" -> "Reading the CA's properties"); the method name itself when no words are known.
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][string]$Method)
    foreach ($k in $script:MspkiGuiMethodWords.Keys) {
        if ($Method -eq $k -or $Method.StartsWith($k + ':') -or $Method.StartsWith($k + '.')) { return [string]$script:MspkiGuiMethodWords[$k] }
    }
    return $Method
}

function Get-MspkiGuiCoverage {
    <#
    .SYNOPSIS
    The discovery methods of a run with their outcome and the reason, problems first, plus a one-line count.
    #>
    [CmdletBinding()]
    param([AllowNull()]$RunInfo = $null, [AllowEmptyCollection()][object[]]$Findings = @())
    $methods = @()
    if ($null -ne $RunInfo -and $null -ne $RunInfo.Methods) { $methods = @($RunInfo.Methods | Where-Object { $null -ne $_ }) }
    # F-09: one formatter for every coverage reason: the method in words, the cause in words, the code once in brackets; no exception
    # class names. Rows of the same method with the same outcome are merged with a count, and every problem row opens a finding.
    $codeWords = @{ '0x8007054B' = 'the domain could not be contacted'; '0x8007203A' = 'the directory server did not answer'; '0x800706BA' = 'the RPC server is unavailable'
        '0x80070005' = 'access denied'; '0x800706D9' = 'no endpoint is listening'; '0x80072EE2' = 'timed out'; '0x80070035' = 'the network path was not found'; '0x8007200A' = 'the attribute is not there' }
    $live = @($Findings | Where-Object { $null -ne $_ -and (Get-MspkiGuiFindingStatusKey -Finding $_) -ne 'Pass' })
    $raw = @(foreach ($m in $methods) {
        $o = [string]$m.Outcome
        $st = $script:MspkiGuiOutcomeStyle[$o]
        if ($null -eq $st) { $st = @($o, 'Neutral', 0xE897, $o, 1) }
        $detail = [string]$m.Detail
        $method = [string]$m.Method
        $what = Get-MspkiGuiMethodText -Method $method
        $code = ''
        $cm = [regex]::Match($detail, '0x[0-9A-Fa-f]{8}')
        if ($cm.Success) { $code = '0x' + $cm.Value.Substring(2).ToUpperInvariant() }
        $subject = ''
        $sm = [regex]::Match($detail, '^(?<s>[^\s:]+\\[^:>]+?)\s*(?:->|:\s*0x)')
        if ($sm.Success) { $subject = $sm.Groups['s'].Value.Trim() }
        $name = ($subject -replace '^.*\\', '')
        # The cause in words: a known code, else the message without class names, codes, the subject or timings.
        $cause = ''
        if ($code -and $codeWords.ContainsKey($code)) { $cause = $codeWords[$code] }
        else {
            $t = $detail
            # A plural marker ("row(s)") is not a reason in brackets; a row count is not a cause at all (GUI-1 round 1).
            $pm = [regex]::Match($t, '\(([^()]{3,})\)')
            if ($pm.Success) { $t = $pm.Groups[1].Value }
            elseif ($t -match '\brow\(s\)') { $t = '' }
            $t = $t -replace 'CertificateAuthority\.View is not registered on this computer', 'the CA database reader (part of the AD CS management tools) is not installed on this computer'
            $t = $t -replace '^[^\s]+\\[^:>]+?\s*(->|:)\s*', '' -replace '(?:[A-Za-z_]\w*\.)+\w*Exception:?\s*', '' -replace '\b0x[0-9A-Fa-f]{8}\b:?\s*', '' -replace '\bFailed\b\s*(in \d+ ms)?\s*', ''
            $t = $t.Trim().TrimEnd('.').Trim()
            if ($t) { $cause = $t.Substring(0, 1).ToLowerInvariant() + $t.Substring(1) }
        }
        $codeText = $(if ($code -and $cause) { '{0}: {1}' -f $code, $cause } elseif ($code) { $code } else { $cause })
        # The finding that explains it: the same source (and subject), else one of the same discovery source, else of the same subsystem.
        $fid = ''
        if ($o -ne 'Success') {
            $pick = {
                param([scriptblock]$Test)
                foreach ($f in $live) {
                    $fs = @($f.Sources | ForEach-Object { [string]$_ })
                    if (& $Test $f $fs) { return [string]$f.Id }
                }
                return ''
            }
            $fid = & $pick { param($f, $fs) ($fs -contains $method) -and (-not $subject -or ([string]$f.Endpoint) -eq $subject -or ([string]$f.Target) -eq $name) }
            if (-not $fid) { $fid = & $pick { param($f, $fs) @($fs | Where-Object { $_ -and ($method -eq $_ -or $method.StartsWith($_ + ':')) }).Count -gt 0 } }
            if (-not $fid) {
                $top = ($method -split ':')[0]
                # GUI-7 W-26: the reads on a CA host and on an NDES host open their finding too, so every row that did not succeed and
                # has a finding carries "Why and what to do" (it stood on some rows only).
                $cats = $(switch ($top) { 'AD' { @('ADDependency', 'ADContainer') } 'CA' { @('CA') } 'CAHost' { @('CA') } 'NdesHost' { @('NDES') } default { @() } })
                if ($cats.Count -gt 0) { $fid = & $pick { param($f, $fs) ($cats -contains [string]$f.Category) -and (@($fs | Where-Object { ([string]$_).StartsWith($top + ':') }).Count -gt 0) } }
            }
        }
        # A5-04 / PD-9: the row has the class of the finding that explains it. A results file written before FIX-1 recorded the CA read
        # by its error number ("Unreachable" for 0x800706BA) while the finding said "refused"; the finding wins.
        if ($fid -and $method -like 'CA:GetCAProperty*') {
            $ff = @($live | Where-Object { [string]$_.Id -eq $fid })[0]
            $byCode = @{ 'PERMISSION_DENIED' = 'PermissionDenied'; 'SERVICE_STOPPED' = 'ServiceStopped'; 'CA_NO_ANSWER' = 'NoAnswer' }
            if ($null -ne $ff -and $byCode.ContainsKey([string]$ff.StatusCode)) { $o = $byCode[[string]$ff.StatusCode]; $st = $script:MspkiGuiOutcomeStyle[$o] }
        }
        # GUI-8 (D69): the exact right this read needs, with the host (the part of the subject before the CA's name) or the CA. The
        # finding that explains the row wins: it names the right in the report's own words.
        $hostOf = $(if ($subject -match '^(?<h>[^\\]+)\\') { $Matches['h'] } else { '' })
        $need = ''
        if ($o -in @('PermissionDenied', 'NotRead')) {
            if ($fid) { $nf = @($live | Where-Object { [string]$_.Id -eq $fid })[0]; if ($null -ne $nf) { $need = Get-MspkiGuiRightFromFinding -Finding $nf } }
            if (-not $need) { $need = Get-MspkiGuiRightNeed -Method $method -CaName $name -HostName $hostOf }
        }
        [pscustomobject]@{ Method = $method; What = $what; Outcome = $o; St = $st; Name = $name; Code = $code; CodeText = $codeText; Detail = $detail; Fid = $fid; ElapsedMs = [string]$m.ElapsedMs; Need = $need }
    })
    $groups = [ordered]@{}
    foreach ($r in $raw) {
        $k = '{0}|{1}|{2}' -f $r.What, $r.Outcome, $r.Name
        if (-not $groups.Contains($k)) { $groups[$k] = New-Object System.Collections.ArrayList }
        [void]$groups[$k].Add($r)
    }
    $items = @(foreach ($k in $groups.Keys) {
        $rs = @($groups[$k]); $r = $rs[0]; $o = $r.Outcome; $st = $r.St
        # Test round 0 (raw internals on screen): the reason is in words; the error codes are in the tooltip (Detail) only.
        $codes = @($rs | ForEach-Object { $(if ($_.Code -and $codeWords.ContainsKey($_.Code)) { $codeWords[$_.Code] } elseif ($_.CodeText -match '^0x[0-9A-F]{8}(: )?(?<w>.*)$') { $Matches['w'] } else { $_.CodeText }) } | Where-Object { $_ } | Select-Object -Unique)
        $tech = @($rs | ForEach-Object { $_.CodeText } | Where-Object { $_ } | Select-Object -Unique)
        $why = $(if ($codes.Count -gt 0) { ' ({0})' -f ($codes -join '; ') } else { '' })
        $on = $(if ($r.Name) { ' for {0}' -f $r.Name } else { '' })
        $reason = switch ($o) {
            'Success' { $(if ($r.Detail) { $r.Detail } else { 'Read.' }) }
            # "RPC server unavailable" is how Windows words a DCOM refusal; printed beside "Refused" it reads as an outage, so it stays in the
            # technical detail (tooltip) only.
            # GUI-8 (D69): a refusal names the exact right that unlocks the read, and where.
            'PermissionDenied' { ('Refused{0}: the account running the check is not allowed to read it{1}.' -f $on, $(if ($why -match 'RPC server is unavailable') { '' } else { $why })) + $(if ($r.Need) { ' Reading it needs {0}.' -f $r.Need } else { '' }) }
            'ServiceStopped' { 'Certificate Services is not running on the CA host{0} (its service state was read in this run).' -f $on }
            'NoAnswer' { 'No answer{0}, and the cause is not known: Certificate Services may be stopped on the CA host, or the host refuses this account.' -f $on }
            'NotRead' { $(if ($r.Method -like 'CAHost:ServiceState*') { 'The state of Certificate Services on the CA host could not be read with this account. Reading it needs {0}.' -f $r.Need } else { 'Could not be read{0}.' -f $on }) }
            'Timeout' { 'No answer in time{0}{1}.' -f $on, $why }
            'Skipped' { $d = ([string]$r.Detail).Trim().TrimEnd('.'); $(if ($d) { 'Not tried: {0}.' -f ($d.Substring(0, 1).ToLowerInvariant() + $d.Substring(1)) -replace 'answered for RootDSE', 'answered' } else { 'Not tried in this run.' }) }
            default {
                if ($r.Method -like 'AD:*') { 'Could not reach a domain controller{0}.' -f $why }
                elseif ($r.Method -like 'CA:*') { 'Could not read the CA{0}{1}.' -f $(if ($r.Name) { ' ' + $r.Name } else { '' }), $why }
                elseif ($why) { 'Did not work{0}{1}.' -f $on, $why }
                else { 'Did not work{0}.' -f $on }
            }
        }
        if (-not $reason) { $reason = 'No further detail was recorded.' }
        $fid = @($rs | ForEach-Object { $_.Fid } | Where-Object { $_ })[0]
        $methodText = $(if ($rs.Count -gt 1) { '{0} ({1} attempts)' -f $r.What, $rs.Count } else { $r.What })
        [pscustomobject][ordered]@{
            Method = [string]$r.Method
            MethodText = $methodText
            FindingTag = [string]$fid
            HasFinding = [bool]$fid
            Outcome = $o
            Bucket = [string]$st[0]
            Pill = (New-MspkiGuiPill -Text ([string]$st[3]) -Tone $st[1] -Code $st[2])
            Reason = $reason
            Technical = $(if ($tech.Count -gt 0) { 'Technical detail: ' + ($tech -join '; ') } else { $null })
            Order = [int]$st[4]
            ElapsedMs = [string]$r.ElapsedMs
            Attempts = $rs.Count
        }
    })
    $sorted = @($items | Sort-Object Order, Method)
    $counts = @{}
    foreach ($i in $items) { $counts[$i.Bucket] = 1 + [int]$counts[$i.Bucket] }
    # GUI-7 W-07: the line counts the words of the badges below it ("2 access denied, 1 not available here"). Counted by class
    # ("1 failed") it named a class that no badge showed.
    $words = [ordered]@{}
    foreach ($i in $sorted) { if ($i.Bucket -ne 'Succeeded') { $words[[string]$i.Pill.Text] = 1 + [int]$words[[string]$i.Pill.Text] } }
    $parts = @($(if ($counts.ContainsKey('Succeeded')) { '{0} succeeded' -f $counts['Succeeded'] })) + @(foreach ($k in $words.Keys) { '{0} {1}' -f $words[$k], ($k.Substring(0, 1).ToLowerInvariant() + $k.Substring(1)) }) | Where-Object { $_ }
    $text = 'No discovery method details were recorded for this run.'
    if ($items.Count -gt 0) { $text = '{0} tried: {1}' -f (Format-MspkiGuiCount -Count $items.Count -Singular 'method'), ($parts -join ', ') }
    $problems = @($items | Where-Object { $_.Bucket -in @('Could not check', 'Failed') }).Count
    $attention = @($sorted | Where-Object { $_.Bucket -ne 'Succeeded' })
    $ok = @($sorted | Where-Object { $_.Bucket -eq 'Succeeded' })
    $okText = ''
    if ($ok.Count -gt 0) { $okText = 'Show the {0} that succeeded' -f (Format-MspkiGuiCount -Count $ok.Count -Singular 'method') }
    if ($items.Count -gt 0 -and $attention.Count -eq 0) { $text = '{0} tried: every one succeeded.' -f (Format-MspkiGuiCount -Count $items.Count -Singular 'method') }
    return [pscustomobject][ordered]@{
        Items = [object[]]$sorted; Attention = [object[]]$attention; Succeeded = [object[]]$ok; SucceededText = $okText
        Text = $text; Total = $items.Count; Problems = $problems
        SucceededCount = [int]$counts['Succeeded']; PermissionDenied = [int]$counts['Could not check']; Failed = [int]$counts['Failed']
        Skipped = [int]$counts['Skipped']; NotFound = [int]$counts['Not found']
    }
}

function Get-MspkiGuiHealth {
    <#
    .SYNOPSIS
    The overall health banner: red (action needed), amber (review) or green (healthy), with a sentence that says why.
    #>
    [CmdletBinding()]
    param(
        [AllowEmptyCollection()][object[]]$Findings = @(),
        [AllowNull()]$RunInfo = $null,
        [int]$CoverageProblems = 0,
        [int]$ExpectedGaps = 0,
        [string]$RunCoverageState = ''
    )
    $all = @($Findings | Where-Object { $null -ne $_ })
    $n = { param($s) @($all | Where-Object { $_.Status -eq $s }).Count }
    $crit = & $n 'Critical'; $fail = & $n 'Fail'; $err = & $n 'Error'; $warn = & $n 'Warning'; $pass = & $n 'Pass'
    $high = @($all | Where-Object { $_.Severity -eq 'High' }).Count
    $review = @($all | Where-Object { $_.Severity -in @('Medium', 'Low', 'ReviewRequired') -and $_.Status -notin @('Pass', 'Information', 'NotApplicable') }).Count
    $partial = ($null -ne $RunInfo -and $null -ne $RunInfo.Completed -and -not [bool]$RunInfo.Completed)
    $bits = New-Object 'System.Collections.Generic.List[string]'
    if ($crit -gt 0) { $bits.Add(('{0} critical' -f $crit)) }
    if ($fail -gt 0) { $bits.Add(('{0} failing' -f $fail)) }
    if ($err -gt 0) { $bits.Add($(if ($err -eq 1) { '1 check failed' } else { '{0} checks failed' -f $err })) }
    if ($warn -gt 0) { $bits.Add((Format-MspkiGuiCount -Count $warn -Singular 'warning')) }
    $extra = ''
    if ($CoverageProblems -gt 0) {
        $verb = 'could not read its source'
        if ($CoverageProblems -ne 1) { $verb = 'could not read their source' }
        $extra += (' {0} {1} (see Discovery coverage).' -f (Format-MspkiGuiCount -Count $CoverageProblems -Singular 'discovery method'), $verb)
    }
    if ($partial) { $extra += ' The run did not finish, so these results are partial.' }
    if ($crit + $fail + $high -gt 0) {
        return [pscustomobject][ordered]@{ Tone = 'Bad'; Glyph = [string][char]0xEA39; Title = 'Action needed'; Text = ('{0}.{1}' -f ($bits -join ', '), $extra).Trim(); Level = 'Red' }
    }
    if ($err + $warn + $review -gt 0 -or $CoverageProblems -gt 0 -or $partial) {
        $t = ($bits -join ', ')
        if (-not $t -and $review -gt 0) {
            $t = '{0} {1}' -f (Format-MspkiGuiCount -Count $review -Singular 'finding'), $(if ($review -eq 1) { 'needs a review' } else { 'need a review' })
        }
        $text = $extra.Trim()
        if ($t) { $text = ('{0}.{1}' -f $t, $extra).Trim() }
        return [pscustomobject][ordered]@{ Tone = 'Warn'; Glyph = [string][char]0xE7BA; Title = 'Needs review'; Text = $text; Level = 'Amber' }
    }
    $msg = 'No problems found.'
    if ($all.Count -eq 0) { $msg = 'No findings were recorded.' }
    elseif ($pass -gt 0) { $msg = 'No problems found. {0} passed.' -f (Format-MspkiGuiCount -Count $pass -Singular 'check') }
    # F-03: checks a standard user is expected not to run keep a healthy run green (the headline names them; not said twice here).
    $null = $ExpectedGaps
    # Batch 2 item 2: the status bar and the "Run finished" notice never say "Healthy" while the band says "Partial".
    if ($RunCoverageState -and $RunCoverageState -ne 'Full') {
        return [pscustomobject][ordered]@{ Tone = 'Admin'; Glyph = [string][char]0xE72E; Title = 'Partly checked'; Text = ('No problems found in what was checked, but not every check ran. {0}' -f $msg).Trim(); Level = 'Amber' }
    }
    return [pscustomobject][ordered]@{ Tone = 'Good'; Glyph = [string][char]0xE73E; Title = 'Healthy'; Text = $msg; Level = 'Green' }
}

function Get-MspkiGuiSummary {
    <#
    .SYNOPSIS
    The data for the Summary tab: facts, the health banner, KPI tiles, counts by status and severity, CA cards,
    the worst findings and the discovery coverage.
    #>
    [CmdletBinding()]
    param(
        [AllowNull()]$RunInfo = $null,
        [AllowNull()]$Inventory = $null,
        [AllowEmptyCollection()][object[]]$Findings = @(),
        [AllowNull()]$ExitCode = $null,
        [AllowNull()]$Graph = $null
    )
    $all = @($Findings | Where-Object { $null -ne $_ })
    $dash = [string][char]0x2014
    $ctx = $null
    if ($null -ne $Inventory) { $ctx = $Inventory.AdContext }
    $pick = {
        param([string]$Name)
        $v = ''
        if ($null -ne $RunInfo -and $RunInfo.$Name) { $v = [string]$RunInfo.$Name }
        if (-not $v -and $null -ne $ctx -and $ctx.$Name) { $v = [string]$ctx.$Name }
        return $v
    }
    $exitText = ''
    if ($null -ne $ExitCode -and '' -ne [string]$ExitCode) {
        $exitText = [string]$ExitCode
        if (Get-Command -Name 'Get-MspkiExitCodeInfo' -ErrorAction SilentlyContinue) {
            try { $exitText = '{0} - {1}' -f $ExitCode, (Get-MspkiExitCodeInfo -Code ([int]$ExitCode)).Name } catch { $exitText = [string]$ExitCode }
        }
    }
    $tiles = @(foreach ($s in $script:MspkiGuiStatusOrder) {
        $p = Get-MspkiGuiStatusPill -Value $s
        [pscustomobject][ordered]@{
            Status = $s; Count = @($all | Where-Object { (Get-MspkiGuiFindingStatusKey -Finding $_) -eq $s }).Count
            Label = $p.Text; Tone = $p.Tone; Glyph = $p.Glyph; Tag = $s
            AccessibleName = ('{0}: {1}' -f $p.Text, @($all | Where-Object { (Get-MspkiGuiFindingStatusKey -Finding $_) -eq $s }).Count)
        }
    })
    # F-40: the Information severity tile repeated the Information status tile beside it; severities that need a look only.
    $sevTiles = @(foreach ($s in @('High', 'Medium', 'Low', 'ReviewRequired')) {
        $p = Get-MspkiGuiStatusPill -Value $s -Kind Severity
        [pscustomobject][ordered]@{
            Status = $s; Count = @($all | Where-Object { $_.Severity -eq $s }).Count
            Label = $p.Text; Tone = $p.Tone; Glyph = $p.Glyph; Tag = $s
            AccessibleName = ('{0}: {1}' -f $p.Text, @($all | Where-Object { $_.Severity -eq $s }).Count)
        }
    })

    $cas = @()
    $caCount = 0
    if ($null -ne $Inventory) {
        $cas = @(foreach ($ca in @($Inventory.EnterpriseCAs | Where-Object { $_ })) { Get-MspkiGuiCaCard -CA $ca -Findings $all -Inventory $Inventory -RunInfo $RunInfo })
        $caCount = $cas.Count
    }

    # KPI tiles
    $certs = @()
    if ($null -ne $Inventory) { $certs = @($Inventory.CACertificates | Where-Object { $_ }) }
    $curCerts = @($certs | Where-Object { $_.Lifecycle -eq 'Current' })
    $histCerts = @($certs | Where-Object { $_.Lifecycle -eq 'Historical' })
    $days = @($curCerts | Where-Object { $null -ne $_.Info -and '' -ne [string]$_.Info.DaysLeft } | ForEach-Object { [double]$_.Info.DaysLeft })
    $certSub = '{0} current, {1} replaced' -f $curCerts.Count, $histCerts.Count
    if ($days.Count -gt 0) {
        $min = [int][math]::Floor(($days | Measure-Object -Minimum).Minimum)
        if ($min -lt 0) { $certSub += ', one current certificate has expired' } else { $certSub += ', next expiry in {0}' -f (Get-MspkiGuiSpanText -Days ([double]$min) -Coarse) }   # GUI-2 round 2 (D26): the hierarchy's words
    }
    $leadCount = 0; $guessed = 0
    # Batch 2 item 3: an address this run only constructed (a standard path tried on a PKI host) is not a published address.
    if ($null -ne $Inventory -and $null -ne $Inventory.Leads) {
        foreach ($ld in @($Inventory.Leads | Where-Object { $_ })) {
            $src = @($ld.Sources | Where-Object { $_ } | ForEach-Object { [string]$_ })
            if ($src.Count -gt 0 -and @($src | Where-Object { -not $_.StartsWith('Constructed', [System.StringComparison]::OrdinalIgnoreCase) }).Count -eq 0) { $guessed++ } else { $leadCount++ }
        }
    }
    $epProblems = @($all | Where-Object {
        $_.Category -in @('AIA', 'CDP', 'OCSP', 'CES', 'CEP', 'NDES', 'CRL') -and $_.Endpoint -and (Get-MspkiGuiRank -Kind Status -Value ([string]$_.Status)) -ge 4
    } | ForEach-Object { $_.Endpoint } | Select-Object -Unique).Count
    $published = @()
    $adTemplates = $null
    if ($null -ne $Inventory) {
        $published = @($Inventory.EnterpriseCAs | Where-Object { $_ } | ForEach-Object { @($_.Templates) } | Where-Object { $_ } | ForEach-Object { [string]$_ } | Select-Object -Unique)
        $tc = @($Inventory.Containers | Where-Object { $_ -and $_.Name -eq 'Certificate Templates' })
        if ($tc.Count -gt 0 -and $null -ne $tc[0].ChildCount) { $adTemplates = [int]$tc[0].ChildCount }
    }
    $tplSub = '{0} published on CAs' -f $published.Count
    if ($null -ne $adTemplates) { $tplSub += ', {0} in Active Directory' -f $adTemplates }
    $epSub = 'none with problems'
    if ($epProblems -gt 0) { $epSub = '{0} with problems' -f $epProblems }
    if ($guessed -gt 0) { $epSub += ('; {0} guessed address{1} not counted' -f $guessed, $(if ($guessed -eq 1) { '' } else { 'es' })) }
    $kpis = @(
        [pscustomobject][ordered]@{ Label = 'Certification authorities'; Value = $caCount; Sub = 'Enterprise CAs found in Active Directory'; Glyph = [string][char]0xE83D; Tag = 'type:CA' }
        [pscustomobject][ordered]@{ Label = 'CA certificates'; Value = $certs.Count; Sub = $certSub; Glyph = [string][char]0xEB95; Tag = 'type:CACertificate' }
        [pscustomobject][ordered]@{ Label = 'Published addresses'; Value = $leadCount; Sub = ('AIA, CDP, OCSP and enrollment addresses; {0}' -f $epSub); Glyph = [string][char]0xE71B; Tag = 'type:Endpoint' }
        [pscustomobject][ordered]@{ Label = 'Certificate templates'; Value = $published.Count; Sub = $tplSub; Glyph = [string][char]0xE8A5; Tag = 'type:Template' }
    )
    # F-02: when no domain controller answered, a count of 0 would claim the PKI is empty. Unknown is a dash with the reason; CA
    # certificates this computer holds (local evidence, in the results graph) are counted as what they are.
    if (-not (Test-MspkiGuiAdRead -Data ([pscustomobject]@{ Inventory = $Inventory }))) {
        $notRead = Get-MspkiGuiAdNotReadText -Data ([pscustomobject]@{ Inventory = $Inventory })
        $localCa = 0
        if ($null -ne $Graph -and $null -ne $Graph.Entities) { $localCa = @($Graph.Entities | Where-Object { $null -ne $_ -and [string]$_.Type -eq 'CACertificate' }).Count }
        foreach ($k in $kpis) { $k.Value = $dash; $k.Sub = $notRead }
        if ($localCa -gt 0) { $kpis[1].Value = $localCa; $kpis[1].Sub = 'seen on this computer; Active Directory was not read' }
    }
    foreach ($k in $kpis) { $k | Add-Member -NotePropertyName AccessibleName -NotePropertyValue ('{0}: {1}, {2}' -f $k.Label, $k.Value, $k.Sub) -Force }

    $coverage = Get-MspkiGuiCoverage -RunInfo $RunInfo -Findings $all
    # F-03: the CA database view refused to a standard user is an expected gap; it stays in coverage, not in the health level.
    $expCov = @($coverage.Items | Where-Object { $_.Outcome -eq 'PermissionDenied' -and ([string]$_.Method).StartsWith('CA:CertificateAuthority.View') }).Count
    $expFind = @($all | Where-Object { Test-MspkiGuiExpectedGap -Finding $_ }).Count
    $runCov = Get-MspkiRunCoverage -Findings $all -RunInfo $RunInfo -Inventory $Inventory
    $health = Get-MspkiGuiHealth -Findings $all -RunInfo $RunInfo -CoverageProblems ([math]::Max(0, $coverage.Problems - $expCov)) -ExpectedGaps $expFind -RunCoverageState ([string]$runCov.State)

    $top = @($all | Where-Object { (Get-MspkiGuiRank -Kind Status -Value ([string]$_.Status)) -ge 4 } |
        Sort-Object @{ Expression = { -1 * (Get-MspkiGuiRank -Kind Status -Value ([string]$_.Status)) } }, @{ Expression = { -1 * (Get-MspkiGuiRank -Kind Severity -Value ([string]$_.Severity)) } }, Id |
        Select-Object -First 10 | ForEach-Object {
            $msg = ([string]$_.Message) -replace '\s*[\r\n]+\s*', ' '
            if ($msg.Length -gt 200) { $msg = $msg.Substring(0, 197) + '...' }
            $title = Get-MspkiGuiFindingTitle -Finding $_
            [pscustomobject][ordered]@{
                Id = [string]$_.Id; StatusPill = (Get-MspkiGuiFindingPill -Finding $_); Title = $title; Message = $msg
                Meta = (@([string]$_.Id, ('Severity {0}' -f $_.Severity), ('Confidence {0}' -f $_.Confidence)) -join $script:MspkiGuiDot)
            }
        })

    $isAdmin = ''
    $adminPill = New-MspkiGuiPill -Text 'Run not read' -Tone Neutral
    if ($null -ne $RunInfo -and $null -ne $RunInfo.IsAdmin) {
        if ([bool]$RunInfo.IsAdmin) { $isAdmin = 'Yes (elevated)'; $adminPill = New-MspkiGuiPill -Text 'Administrator' -Tone Admin -Code 0xE7EF }
        else { $isAdmin = 'No (standard user)'; $adminPill = New-MspkiGuiPill -Text 'Standard user' -Tone Neutral -Code 0xE77B }
    }
    $runState = ''
    if ($null -ne $RunInfo -and $null -ne $RunInfo.Completed) {
        if ([bool]$RunInfo.Completed) { $runState = 'Finished' } else { $runState = 'Did not finish (partial results)' }
    }
    $user = ''; $computer = ''; $started = ''
    if ($null -ne $RunInfo) { $user = [string]$RunInfo.UserContext; $computer = [string]$RunInfo.ComputerName; $started = [string]$RunInfo.StartedUtc }
    $durationText = ''
    $sd = ConvertTo-MspkiGuiDateTime -Value $started
    $fd = $null
    if ($null -ne $RunInfo) { $fd = ConvertTo-MspkiGuiDateTime -Value $RunInfo.FinishedUtc }
    if ($null -ne $sd -and $null -ne $fd) { $durationText = Get-MspkiGuiDurationText -Seconds ($fd - $sd).TotalSeconds }
    $limits = @()
    if ($null -ne $RunInfo -and $null -ne $RunInfo.Limits) { $limits = [string[]]@($RunInfo.Limits | Where-Object { $_ }) }
    return [pscustomobject][ordered]@{
        Forest           = (& $pick 'Forest')
        Domain           = (& $pick 'Domain')
        DomainController = (& $pick 'DomainController')
        Site             = (& $pick 'Site')
        User             = $user
        Computer         = $computer
        IsAdmin          = $isAdmin
        AdminPill        = $adminPill
        ExitCode         = $exitText
        RunState         = $runState
        Started          = $started
        Duration         = $durationText
        Total            = $all.Count
        Health           = $health
        Kpis             = $kpis
        Tiles            = $tiles
        SeverityTiles    = $sevTiles
        CAs              = $cas
        TopIssues        = [object[]]$top
        Coverage         = $coverage
        Limits           = $limits
    }
}

function Get-MspkiGuiSessionIdentity {
    <#
    .SYNOPSIS
    This Windows session's account (DOMAIN\user), its DNS domain (lower case) and whether it is an administrator (null when unknown), for the
    window before a run. In developer snapshot mode it is the demo world's identity instead (audit 4 M-2): snapshot frames are the raw
    material of public media and must never carry this computer's names. No network access.
    #>
    [CmdletBinding()]
    param([switch]$Snapshot)
    $snap = [bool]$Snapshot
    if (-not $snap -and $null -ne $script:MspkiGui -and $script:MspkiGui -is [hashtable] -and $script:MspkiGui.ContainsKey('SnapshotMode')) { $snap = [bool]$script:MspkiGui['SnapshotMode'] }
    if ($snap) { return [pscustomobject]@{ User = 'ALCYONE\ops-analyst'; DnsDomain = 'alcyone-orbital.example'; IsAdmin = $false; Snapshot = $true } }
    $user = ''; $admin = $null
    try {
        $id = [System.Security.Principal.WindowsIdentity]::GetCurrent()
        $user = $id.Name
        $admin = (New-Object System.Security.Principal.WindowsPrincipal($id)).IsInRole([System.Security.Principal.WindowsBuiltInRole]::Administrator)
    }
    catch { $admin = $null }
    $dom = [string][System.Environment]::GetEnvironmentVariable('USERDNSDOMAIN')
    return [pscustomobject]@{ User = $user; DnsDomain = $dom.ToLowerInvariant(); IsAdmin = $admin; Snapshot = $false }
}

function Format-MspkiGuiShownPath {
    <#
    .SYNOPSIS
    A folder path as the window shows it. In developer snapshot mode the user's profile folder becomes %USERPROFILE% and any other
    "\Users\<name>\" becomes "\Users\user\" (audit 4 M-2: a path under the profile carries the user name). Otherwise unchanged. Pure.
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][string]$Path, [switch]$Snapshot)
    if (-not $Path) { return '' }
    $snap = [bool]$Snapshot
    if (-not $snap -and $null -ne $script:MspkiGui -and $script:MspkiGui -is [hashtable] -and $script:MspkiGui.ContainsKey('SnapshotMode')) { $snap = [bool]$script:MspkiGui['SnapshotMode'] }
    if (-not $snap) { return $Path }
    $p = $Path
    $prof = [string][System.Environment]::GetEnvironmentVariable('USERPROFILE')
    if ($prof -and $p.StartsWith($prof, [System.StringComparison]::OrdinalIgnoreCase)) { $p = '%USERPROFILE%' + $p.Substring($prof.Length) }
    return ($p -replace '(?i)\\Users\\[^\\]+', '\Users\user')
}

function Get-MspkiGuiEarlierRunNote {
    <#
    .SYNOPSIS
    The note shown over an earlier run opened from a results.json: when it ran and which file it is, the path as the window shows paths
    (audit 4 V-4: in snapshot mode a path under the user profile never shows the user name). Pure.
    #>
    [CmdletBinding()]
    param([AllowNull()]$When, [AllowEmptyString()][string]$ResultsPath, [AllowEmptyString()][string]$Notice = '')
    $s = 'Earlier run{0}. Nothing was scanned: this is what that run saw ({1}).' -f $(if ($null -ne $When) { ' from ' + (Format-MspkiGuiTime -Value $When) } else { '' }), (Format-MspkiGuiShownPath -Path $ResultsPath)
    if ($Notice) { $s = '{0} {1}' -f $s, $Notice }
    # D28 (FIX-7 V1-01), GUI-7 Priority 3b: why a results file offers no fix script, and "Run the check now", moved to the read-only bar
    # that stays over every page (Get-MspkiGuiReadOnlyBar), so this note says only which run is on show.
    return $s
}

function Get-MspkiGuiBuildInfo {
    <#
    .SYNOPSIS
    Which build of the tool this is, as the window shows it. The stamp is read by the engine's own reader (src\Model\BuildInfo.ps1), so the
    title bar and the files of a run always name the same version (NIGHT-5 A2). Never fails. Pure but for the read.
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][string]$SrcRoot, [AllowEmptyString()][string]$ModuleVersion = '')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Model\BuildInfo.ps1')
    return (Get-MspkiBuildInfo -SrcRoot $SrcRoot -ModuleVersion $ModuleVersion)
}

function Get-MspkiGuiAboutText {
    <#
    .SYNOPSIS
    The About text (Ctrl+K, About): the tool's version and commit, the run on show and when it ran, and the PowerShell version. Testers copy
    it into every report. Pure.
    #>
    [CmdletBinding()]
    param($Build, $RunInfo = $null, [AllowEmptyString()][string]$PsVersion = '')
    $l = New-Object System.Collections.Generic.List[string]
    $v = $(if ($null -ne $Build -and $Build.Version) { [string]$Build.Version } else { 'unknown' })
    $c = $(if ($null -ne $Build -and $Build.Commit) { 'commit {0}' -f ([string]$Build.Commit).Substring(0, [math]::Min(12, ([string]$Build.Commit).Length)) } else { 'development copy (no release stamp)' })
    $l.Add(('MSPKI Health Check {0}, {1}{2}' -f $v, $c, $(if ($null -ne $Build -and $Build.Built) { ', built ' + $Build.Built } else { '' })))
    if ($null -ne $RunInfo) {
        $when = ConvertTo-MspkiGuiDateTime -Value $RunInfo.StartedUtc
        $l.Add(('Run on show: {0}{1}' -f $(if ($null -ne $when) { Format-MspkiGuiTime -Value $when } else { 'time unknown' }), $(if ($RunInfo.ToolVersion) { ' (made by tool {0})' -f $RunInfo.ToolVersion } else { '' })))
    }
    else { $l.Add('Run on show: none yet') }
    if ($PsVersion) { $l.Add(('Windows PowerShell {0}' -f $PsVersion)) }
    return ($l -join [Environment]::NewLine)
}

function Get-MspkiGuiHistoryEmptyText {
    <#
    .SYNOPSIS
    The History page's text when no forest can be listed: no run yet, still reading, or unreadable files. The output folder is shown as the
    window shows paths (audit 4 V-4). Pure.
    #>
    [CmdletBinding()]
    param([int]$RunCount, [int]$Pending, [int]$Unreadable, [AllowEmptyString()][string]$OutputRoot)
    $shown = Format-MspkiGuiShownPath -Path $OutputRoot
    if ($RunCount -eq 0 -and $Pending -eq 0) { return ('No earlier run was found in {0}. Each run saves its results there; after two runs, this page shows what changed between them.' -f $shown) }
    if ($Pending -gt 0) { return 'Reading the runs in the output folder...' }
    return ('The runs in {0} could not be read ({1} files). They may come from a newer version of this tool.' -f $shown, $Unreadable)
}

function Get-MspkiGuiContext {
    <#
    .SYNOPSIS
    The header strip: forest, domain, domain controller, user and an Administrator / Standard user badge.
    From a run when there is one; before the first run, from this Windows session only (no network access).
    #>
    [CmdletBinding()]
    param([AllowNull()]$Summary = $null)
    $dash = [string][char]0x2014
    $forest = ''; $domain = ''; $dc = ''; $user = ''; $badge = $null
    if ($null -ne $Summary) {
        $forest = $Summary.Forest; $domain = $Summary.Domain; $dc = $Summary.DomainController; $user = $Summary.User; $badge = $Summary.AdminPill
    }
    else {
        $me = Get-MspkiGuiSessionIdentity
        $user = $me.User; $domain = $me.DnsDomain
        if ($null -eq $me.IsAdmin) { $badge = New-MspkiGuiPill -Text 'User unknown' -Tone Neutral }
        elseif ($me.IsAdmin) { $badge = New-MspkiGuiPill -Text 'Administrator' -Tone Admin -Code 0xE7EF }
        else { $badge = New-MspkiGuiPill -Text 'Standard user' -Tone Neutral -Code 0xE77B }
    }
    # Before the first run the forest and domain controller are not known yet: say so instead of showing a dash.
    if ($null -eq $Summary) { $dash = 'Known after a run' }
    $items = @(
        [pscustomobject][ordered]@{ Label = 'Forest'; Value = $(if ($forest) { $forest } else { $dash }) }
        [pscustomobject][ordered]@{ Label = 'Domain'; Value = $(if ($domain) { $domain } else { $dash }) }
        [pscustomobject][ordered]@{ Label = 'Domain controller'; Value = $(if ($dc) { $dc } else { $dash }) }
        [pscustomobject][ordered]@{ Label = 'Run as'; Value = $(if ($user) { $user } else { $dash }) }
    )
    if ($null -eq $badge) { $badge = New-MspkiGuiPill -Text 'Standard user' -Tone Neutral -Code 0xE77B }
    return [pscustomobject][ordered]@{ Items = $items; Badge = $badge }
}

# GUI-7 Priority 3c (owner decision D34): where "Confirmed through an address you listed" came from, for a beginner.
function Get-MspkiGuiListedAddressNote {
    <#
    .SYNOPSIS
    Owner decision D34 for a beginner: when a finding says an NDES host was "Confirmed through an address you listed" (or that the
    listed address did not confirm it), the card that explains where that confirmation came from: the address, who listed it, and
    the three things the run itself proved. $null for every other finding. Reads the finding's own words; decides nothing.
    #>
    [CmdletBinding()]
    param([AllowNull()]$Finding)
    if ($null -eq $Finding) { return $null }
    $m = [string]$Finding.Message
    $ok = [regex]::Match($m, 'Confirmed through an address you listed \(([^)]+)\)')
    $no = [regex]::Match($m, 'An address you listed \(([^)]+)\) did not confirm this host as the NDES server it names: step \((\w)\) failed: (.+?)\. The host stays probable\.')
    if (-not $ok.Success -and -not $no.Success) { return $null }
    $stepWords = [ordered]@{
        a = 'The name in your address resolved in DNS.'
        b = 'The SCEP service answered at your address with its capability list and with CA certificates, and one of them is the certificate of an Enterprise CA this run found in Active Directory.'
        c = 'The name in your address is this server''s own DNS name, and Active Directory holds a computer account for it.'
    }
    if ($ok.Success) {
        $steps = @(foreach ($k in $stepWords.Keys) { [pscustomobject]@{ Glyph = [string][char]0xE73E; Tone = 'Good'; Text = $stepWords[$k]; Name = 'Proved: ' + $stepWords[$k] } })
        return [pscustomobject][ordered]@{
            Confirmed = $true; Tone = 'Good'; Glyph = [string][char]0xE73E
            Title = 'Confirmed through an address you listed'; Address = [string]$ok.Groups[1].Value
            Lead = 'The run''s own evidence already pointed to this server as a probable NDES server. The address below is one you put on your watch-list; this run used it to settle the question, and proved three things itself:'
            Steps = $steps
            Foot = 'Your address only confirmed a server the run had already found. An address you list never adds a server to the run, and no sign-in was sent to it.'
            LinkText = 'Open your watch-list'
        }
    }
    $failed = [string]$no.Groups[2].Value
    $steps = @(foreach ($k in $stepWords.Keys) {
            if ($k -lt $failed) { [pscustomobject]@{ Glyph = [string][char]0xE73E; Tone = 'Good'; Text = $stepWords[$k]; Name = 'Proved: ' + $stepWords[$k] } }
            elseif ($k -eq $failed) { $t = 'Not proved: {0}.' -f ([string]$no.Groups[3].Value).TrimEnd('.'); [pscustomobject]@{ Glyph = [string][char]0xE711; Tone = 'Warn'; Text = $t; Name = $t } }
            else { $t = 'Not reached: ' + $stepWords[$k].Substring(0, 1).ToLowerInvariant() + $stepWords[$k].Substring(1); [pscustomobject]@{ Glyph = [string][char]0xE738; Tone = 'Neutral'; Text = $t; Name = $t } }
        })
    return [pscustomobject][ordered]@{
        Confirmed = $false; Tone = 'Warn'; Glyph = [string][char]0xE7BA
        Title = 'An address you listed did not confirm this server'; Address = [string]$no.Groups[1].Value
        Lead = 'The address below is one you put on your watch-list. This run tried to use it to confirm this server as an NDES server. It needs three things to hold, in this order:'
        Steps = $steps
        Foot = 'So the server stays "probable": found by the run''s own evidence, not confirmed. Nothing was changed, and no sign-in was sent.'
        LinkText = 'Open your watch-list'
    }
}
