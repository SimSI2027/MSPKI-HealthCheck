# "Probable causes and next steps" for every non-passing finding (Batch H).
# The knowledge is DATA (src/Knowledge/Diagnosis*.psd1, read with Import-PowerShellDataFile, never run). This file only loads it,
# picks the topic that fits a finding, and ranks the causes of that topic with what the tool observed. Nothing here changes anything.

$script:MspkiKnowledgeRoot = Join-Path (Split-Path -Parent $PSScriptRoot) 'Knowledge'
$script:MspkiDiagnosisKb = $null

function Get-MspkiDiagnosisKnowledge {
    <#
    .SYNOPSIS
    Loads the diagnosis knowledge base (sources, status-code defaults, rules and topics) from src/Knowledge, once per session.

    .PARAMETER Path
    A folder to read instead of the product's own (tests use this).

    .PARAMETER Reload
    Read the files again even when they were read before.
    #>
    [CmdletBinding()]
    param([string]$Path = '', [switch]$Reload)
    $useDefault = [string]::IsNullOrEmpty($Path)
    if ($useDefault -and -not $Reload -and $null -ne $script:MspkiDiagnosisKb) { return $script:MspkiDiagnosisKb }
    $root = $(if ($useDefault) { $script:MspkiKnowledgeRoot } else { $Path })
    $main = Import-PowerShellDataFile -LiteralPath (Join-Path $root 'Diagnosis.psd1')
    $topics = @{}
    $topicFile = @{}
    foreach ($file in @(Get-ChildItem -LiteralPath $root -Filter 'Diagnosis.Topics.*.psd1' -File | Sort-Object Name)) {
        $part = Import-PowerShellDataFile -LiteralPath $file.FullName
        foreach ($k in $part.Keys) {
            if ($topics.ContainsKey($k)) { throw ('Diagnosis knowledge: topic "{0}" is defined in {1} and in {2}.' -f $k, $topicFile[$k], $file.Name) }
            $topics[$k] = $part[$k]; $topicFile[$k] = $file.Name
        }
    }
    # What proves and what rules out each cause (Diagnosis.Evidence.psd1). A folder without the file proves nothing, so no cause ever leads.
    $evidence = @{}
    $evidenceFile = Join-Path $root 'Diagnosis.Evidence.psd1'
    if (Test-Path -LiteralPath $evidenceFile) { $evidence = Import-PowerShellDataFile -LiteralPath $evidenceFile }
    $kb = [pscustomobject]@{
        Version   = [string]$main.Updated
        Schema    = [int]$main.SchemaVersion
        Sources   = $main.Sources
        Codes     = $main.Codes
        Rules     = @($main.Rules)
        RuleTopics = $(if ($main.ContainsKey('RuleTopics')) { $main.RuleTopics } else { @{} })
        Topics    = $topics
        TopicFile = $topicFile
        Evidence  = $evidence
    }
    if ($useDefault) { $script:MspkiDiagnosisKb = $kb }
    return $kb
}

function Test-MspkiFindingNeedsDiagnosis {
    <#
    .SYNOPSIS
    True for a finding that is not passing: Warning, Fail, Critical, Error, Skipped, an Information finding that is more than an
    all-clear note, or a "not applicable" finding that says something was not found, not set up or not supported.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Finding)
    $s = [string]$Finding.Status
    $c = [string]$Finding.StatusCode
    switch ($s) {
        { $_ -in @('Warning', 'Fail', 'Critical', 'Error', 'Skipped') } { return $true }
        'Information' { return ($c -ne 'OK' -and $c -ne 'NOT_APPLICABLE') }
        'NotApplicable' { return ($c -in @('NOT_DISCOVERED', 'NOT_CONFIGURED', 'UNSUPPORTED')) }
        default { return $false }
    }
}

function Get-MspkiDiagnosisSearchText {
    <#
    .SYNOPSIS
    The text the signals of a cause are matched against: the finding's fields, evidence and layer results as plain lines.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Finding)
    $f = $Finding
    $lines = New-Object System.Collections.Generic.List[string]
    foreach ($n in @('Category', 'Status', 'StatusCode', 'Confidence', 'Role', 'Scope', 'Severity')) { $lines.Add(('{0}={1}' -f $n, [string]$f.$n)) }
    # Notes and Remediation are explanations the analyzers write for every finding of a kind (possible causes, standing advice). They are not
    # observations of this run, so a signal never sees them: otherwise boilerplate would be shown as something that was observed.
    foreach ($n in @('Target', 'Endpoint', 'RelatedCA', 'Message')) {
        $v = [string]$f.$n
        if ($v) { $lines.Add(('{0}: {1}' -f $n, $v)) }
    }
    foreach ($e in @($f.Evidence)) { if ($null -ne $e -and [string]$e) { $lines.Add(('Evidence: {0}' -f [string]$e)) } }
    foreach ($l in @('DiscoveryStatus', 'DnsStatus', 'TcpStatus', 'HttpStatus', 'RedirectStatus', 'TlsStatus', 'ContentStatus', 'ChainStatus')) {
        $v = [string]$f.$l
        if ($v -and $v -ne 'NotTested') { $lines.Add(('{0}={1}' -f $l, $v)) }
    }
    return ($lines -join "`n")
}

function Resolve-MspkiDiagnosisTopic {
    <#
    .SYNOPSIS
    Picks the knowledge topic for a finding: the first matching rule, else the default topic of its status code.

    .OUTPUTS
    An object with Topic (the id) and Match ('Rule' or 'Code'), or $null when the knowledge base knows neither.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Finding, $Knowledge = $null)
    if ($null -eq $Knowledge) { $Knowledge = Get-MspkiDiagnosisKnowledge }
    $cat = [string]$Finding.Category
    $code = [string]$Finding.StatusCode
    # FIX-6 (AUDIT-6B ruling G1-3): the rule name given where the finding was made comes first; the text rules are the fallback.
    if ($null -ne $Finding.PSObject.Properties['Rule'] -and [string]$Finding.Rule -and $null -ne $Knowledge.PSObject.Properties['RuleTopics'] -and $null -ne $Knowledge.RuleTopics) {
        $rt = [string]$Knowledge.RuleTopics[[string]$Finding.Rule]
        if ($rt -and $Knowledge.Topics.ContainsKey($rt)) { return [pscustomobject]@{ Topic = $rt; Match = 'RuleName' } }
    }
    $text = ((@([string]$Finding.Message, [string]$Finding.Target, [string]$Finding.Notes) | Where-Object { $_ }) -join "`n")
    foreach ($r in @($Knowledge.Rules)) {
        if ($r.ContainsKey('Category') -and -not (@($r.Category) | Where-Object { [string]::Equals([string]$_, $cat, [System.StringComparison]::OrdinalIgnoreCase) })) { continue }
        if ($r.ContainsKey('StatusCode') -and -not (@($r.StatusCode) | Where-Object { [string]::Equals([string]$_, $code, [System.StringComparison]::OrdinalIgnoreCase) })) { continue }
        if ($r.ContainsKey('Match')) {
            $hit = $false
            try { $hit = [regex]::IsMatch($text, [string]$r.Match, [System.Text.RegularExpressions.RegexOptions]::IgnoreCase) } catch { $hit = $false }
            if (-not $hit) { continue }
        }
        if ($Knowledge.Topics.ContainsKey([string]$r.Topic)) { return [pscustomobject]@{ Topic = [string]$r.Topic; Match = 'Rule' } }
    }
    if ($Knowledge.Codes.ContainsKey($code) -and $Knowledge.Topics.ContainsKey([string]$Knowledge.Codes[$code])) {
        return [pscustomobject]@{ Topic = [string]$Knowledge.Codes[$code]; Match = 'Code' }
    }
    return $null
}

function Get-MspkiRankedCause {
    <#
    .SYNOPSIS
    Ranks the causes of a topic for one finding. The order in the knowledge file is the prior (the first cause is the most common one);
    every signal that matches the finding's own text moves a cause up or down. Returns the causes best first.

    .DESCRIPTION
    Owner decision D114: a signal is a hint and never more. A cause is Proven only when this run read the evidence that the evidence table
    (Diagnosis.Evidence.psd1) names for it, or when the engine confirmed it (ConfirmedBy); it is Excluded when this run read what rules it out.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Topic, [Parameter(Mandatory = $true)][string]$SearchText, [AllowEmptyCollection()][string[]]$Confirmed = @(), $Evidence = $null)
    $seen = { param([string]$Pattern) if (-not $Pattern) { return $false }; try { return [regex]::IsMatch($SearchText, $Pattern, [System.Text.RegularExpressions.RegexOptions]::IgnoreCase) } catch { return $false } }
    $causes = @($Topic.Causes)
    $n = $causes.Count
    $ranked = New-Object System.Collections.ArrayList
    for ($i = 0; $i -lt $n; $i++) {
        $c = $causes[$i]
        $score = ($n - $i) * 10
        $because = New-Object System.Collections.Generic.List[string]
        $matched = 0
        $support = 0
        $proven = $false
        if ($c.ContainsKey('Signals')) {
            foreach ($s in @($c.Signals)) {
                $hit = $false
                try { $hit = [regex]::IsMatch($SearchText, [string]$s.When, [System.Text.RegularExpressions.RegexOptions]::IgnoreCase) } catch { $hit = $false }
                if ($hit) {
                    $score += [int]$s.Weight; $matched++; if ([int]$s.Weight -gt 0) { $support += [int]$s.Weight }
                    if ($s.ContainsKey('Because') -and $s.Because) { $because.Add([string]$s.Because) }
                }
            }
        }
        # A cause that this run confirmed (ConfirmedBy names its id in FixCauses.psd1) leads the list: what was proven beats every hint.
        if ($c.ContainsKey('ConfirmedBy') -and @(@($c.ConfirmedBy) | Where-Object { $Confirmed -contains [string]$_ }).Count -gt 0) {
            $score += 1000; $matched++; $support += 1000; $proven = $true; $because.Insert(0, 'this run confirmed it (see the evidence)')
        }
        $row = @($(if ($null -ne $Evidence -and $Evidence.ContainsKey([string]$c.Id)) { $Evidence[[string]$c.Id] }))
        $excluded = (-not $proven -and $row.Count -ge 4 -and (& $seen ([string]$row[3])))
        if (-not $proven -and -not $excluded -and $row.Count -ge 3 -and (& $seen ([string]$row[2]))) {
            $proven = $true; $score += 500
            if ($because.Count -eq 0) { $because.Add([string]$row[0]) }
        }
        if ($excluded) { $score -= 500; $because.Clear(); $because.Add('ruled out by this run: ' + [string]$row[1]) }
        [void]$ranked.Add([pscustomobject]@{ Index = $i; Score = $score; Matched = $matched; Support = $support; Cause = $c; Because = @($because); Proven = $proven; Excluded = $excluded })
    }
    return @($ranked | Sort-Object -Property @{ Expression = 'Score'; Descending = $true }, @{ Expression = 'Index'; Descending = $false })
}

function Get-MspkiFindingDiagnosis {
    <#
    .SYNOPSIS
    The "Probable causes and next steps" of a finding: what it means, the causes ranked by what the tool observed, how to confirm each
    one (read-only checks), how to fix it (an action for the PKI owner, or for whoever the cause names in FixOwner) and the sources.

    .DESCRIPTION
    Returns $null for a finding that is passing. A finding that already carries a Diagnosis (results.json written by this version)
    gets that one back; -Recompute builds it again from the knowledge base. Conclusion says how far this run got: "Known" (its evidence
    fits one cause of the list and no other), "SeveralSeen" (it holds evidence for more than one), "OneLeft" (it rules out all but one),
    "Usual" (the topic has one cause and this run did not prove it) or "SeveralFit" (it cannot tell). QuickLook is the look that decides.
    Basis is "Observed" for the first two and "Typical" for the others.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Finding, [switch]$Recompute, $Knowledge = $null)
    # PQC-1: a Quantum Readiness finding carries its own planning card (src/Knowledge/QuantumReadiness.psd1); the health-check knowledge base
    # has nothing to add to it, so it is kept even with -Recompute.
    if ($null -ne $Finding.PSObject.Properties['Diagnosis'] -and $null -ne $Finding.Diagnosis -and (Test-MspkiQuantumReadinessFinding -Finding $Finding)) { return $Finding.Diagnosis }
    if (-not $Recompute -and $null -ne $Finding.PSObject.Properties['Diagnosis'] -and $null -ne $Finding.Diagnosis) {
        # Batch 2 item 6: a diagnosis stored by an earlier version has no verdict; the verdict is advice (not evidence of the run), so it comes
        # from the current knowledge base.
        $d = $Finding.Diagnosis
        if ($null -eq $d.PSObject.Properties['Verdict'] -and $null -ne $d.PSObject.Properties['Topic'] -and [string]$d.Topic) {
            if ($null -eq $Knowledge) { $Knowledge = Get-MspkiDiagnosisKnowledge }
            $t = $Knowledge.Topics[[string]$d.Topic]
            $v = ''; $w = ''
            if ($null -ne $t) { if ($t.ContainsKey('Verdict')) { $v = [string]$t.Verdict }; if ($t.ContainsKey('VerdictWhy')) { $w = [string]$t.VerdictWhy } }
            $d | Add-Member -NotePropertyName Verdict -NotePropertyValue $v -Force
            $d | Add-Member -NotePropertyName VerdictWhy -NotePropertyValue $w -Force
        }
        return $d
    }
    if (-not (Test-MspkiFindingNeedsDiagnosis -Finding $Finding)) { return $null }
    if ($null -eq $Knowledge) { $Knowledge = Get-MspkiDiagnosisKnowledge }
    $res = Resolve-MspkiDiagnosisTopic -Finding $Finding -Knowledge $Knowledge
    if ($null -eq $res) { return $null }
    $topic = $Knowledge.Topics[$res.Topic]
    $text = Get-MspkiDiagnosisSearchText -Finding $Finding
    $table = $(if ($null -ne $Knowledge.PSObject.Properties['Evidence'] -and $null -ne $Knowledge.Evidence) { $Knowledge.Evidence[[string]$res.Topic] } else { $null })
    $look = $(if ($null -ne $table -and $table.ContainsKey('Look')) { [string]$table.Look } else { '' })
    $ranked = @(Get-MspkiRankedCause -Topic $topic -SearchText $text -Evidence $table -Confirmed @(Get-MspkiFindingConfirmedCause -Finding $Finding | ForEach-Object { [string]$_.Cause }))
    # Owner decision D114: one cause leads only when the evidence of this run fits it and no other cause of the list.
    $nProven = @($ranked | Where-Object { $_.Proven }).Count
    $open = @($ranked | Where-Object { -not $_.Excluded }).Count
    $conclusion = $(if ($nProven -eq 1) { 'Known' } elseif ($nProven -gt 1) { 'SeveralSeen' } elseif ($ranked.Count -eq 1) { 'Usual' } elseif ($open -eq 1) { 'OneLeft' } else { 'SeveralFit' })
    $observed = ($nProven -gt 0)
    $out = New-Object System.Collections.ArrayList
    $rank = 0
    foreach ($r in $ranked) {
        $rank++
        $c = $r.Cause
        # The wording follows the proof of THIS cause. Without one the words only say how common the cause is.
        $supported = [bool]$r.Proven
        $like = $(if ($supported) { if ($nProven -eq 1) { 'Most likely' } else { 'Likely' } }
                  elseif ($r.Excluded) { 'Ruled out' }
                  elseif ($conclusion -eq 'Usual') { 'Usual cause' }
                  elseif ($conclusion -eq 'OneLeft') { 'Not ruled out' }
                  elseif ($observed -or $rank -gt 3 -or ($rank -eq 1 -and [int]$r.Index -ne 0)) { 'Possible' }
                  elseif ($rank -eq 1) { 'Most common' }
                  else { 'Common' })
        [void]$out.Add([pscustomobject][ordered]@{
            Rank       = $rank
            Id         = [string]$c.Id
            Cause      = [string]$c.Cause
            Likelihood = $like
            # One rule for every view (pane pill, accent strip, Overview mark, copied text, HTML report): Supported = this run read the
            # evidence that proves this cause. Weaker hints stay in Because but are shown as hints, never as "observed".
            Supported  = $supported
            Because    = [string[]]@($r.Because)
            Confirm    = [string[]]@($c.Confirm)
            Fix        = [string[]]@($c.Fix)
            FixOwner   = $(if ($c.ContainsKey('FixOwner')) { [string]$c.FixOwner } else { 'PKI owner' })
        })
    }
    $srcIds = @($topic.Sources)
    foreach ($c in $topic.Causes) { if ($c.ContainsKey('Sources')) { $srcIds += @($c.Sources) } }
    $srcs = @($srcIds | Where-Object { $_ } | Select-Object -Unique | ForEach-Object {
        $s = $Knowledge.Sources[[string]$_]
        if ($null -ne $s) { [pscustomobject][ordered]@{ Id = [string]$_; Title = [string]$s.Title; Publisher = [string]$s.Publisher; Url = [string]$s.Url } }
    })
    $basisNote = $(switch ($conclusion) {
        'Known'       { 'This run found the cause: what it read fits the first cause in the list and none of the others.' }
        'SeveralSeen' { 'This run found evidence for {0} of these causes, so more than one thing can be wrong.' -f $nProven }
        'Usual'       { 'This is the usual cause. This run has not proven it.' }
        'OneLeft'     { 'What this run read rules out every other cause in the list. It has not proven the one that is left.' }
        default       { 'Several causes fit, and this run cannot tell which one it is. ' + $(if ([int]$ranked[0].Index -ne 0) { 'The order follows small hints in this run and how common each one is.' } else { 'The order only says how common each one is.' }) }
    })
    if ($look -and $conclusion -ne 'Known') { $basisNote += $(if ($conclusion -in @('Usual', 'OneLeft')) { ' To be sure: ' } else { ' One look decides: ' }) + $look }
    return [pscustomobject][ordered]@{
        Topic     = [string]$res.Topic
        Title     = [string]$topic.Title
        Summary   = [string]$topic.What
        Basis     = $(if ($observed) { 'Observed' } else { 'Typical' })
        # Batch 2 item 6: the topic's own verdict for "What to do next" (Act now, Plan a fix, Accept and document, Ask the PKI owner), when it has one.
        Verdict    = $(if ($topic.ContainsKey('Verdict')) { [string]$topic.Verdict } else { '' })
        VerdictWhy = $(if ($topic.ContainsKey('VerdictWhy')) { [string]$topic.VerdictWhy } else { '' })
        BasisNote = $basisNote
        Conclusion = $conclusion
        QuickLook = $look
        Causes    = @($out)
        Sources   = $srcs
        Match     = [string]$res.Match
        Knowledge = [string]$Knowledge.Version
    }
}

function Add-MspkiFindingDiagnosis {
    <#
    .SYNOPSIS
    Adds a Diagnosis property ("Probable causes and next steps") to every non-passing finding that has none. Returns how many were added.

    .DESCRIPTION
    A failure inside the knowledge code never stops a run: the finding stays without a Diagnosis and the error goes to the run log.
    #>
    [CmdletBinding()]
    param([AllowEmptyCollection()][object[]]$Findings = @())
    $added = 0
    $kb = $null
    try { $kb = Get-MspkiDiagnosisKnowledge } catch {
        Write-MspkiLog -Level Warning -Message ('Diagnosis knowledge not loaded: {0}' -f $_.Exception.Message)
        return 0
    }
    # FIX-1 items 1.2 and 1.3: findings that explain each other are linked first (one evidence line each), so the causes are ranked with
    # what the whole run saw, not only the one finding. Never stops the run.
    try {
        $nLink = Add-MspkiFindingCorrelation -Findings @($Findings)
        if ($nLink -gt 0) { Write-MspkiLog -Message ('Linked findings: {0} evidence line(s) added.' -f $nLink) }
    }
    catch { Write-MspkiLog -Level Warning -Message ('Findings not linked: {0}' -f $_.Exception.Message) }
    foreach ($f in @($Findings)) {
        if ($null -eq $f) { continue }
        try {
            if ($null -ne $f.PSObject.Properties['Diagnosis'] -and $null -ne $f.Diagnosis) { continue }
            $d = Get-MspkiFindingDiagnosis -Finding $f -Knowledge $kb
            if ($null -ne $d) { $f | Add-Member -NotePropertyName 'Diagnosis' -NotePropertyValue $d -Force; $added++ }
        }
        catch { Write-MspkiLog -Level Warning -Message ('Diagnosis for {0} not built: {1}' -f [string]$f.Id, $_.Exception.Message) }
    }
    return $added
}
