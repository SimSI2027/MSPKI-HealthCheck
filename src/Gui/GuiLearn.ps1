# GX9 "Explain it to me": the glossary (src/Knowledge/Glossary.psd1, data only), the Learn page's items (concept cards from the object
# notes plus the glossary), the first-run tour's stops, the window settings kept in out\gui-settings.json, and the rule for the healthy
# celebration. Pure functions: no WPF types and no writes (Save-MspkiGuiSettings, in GuiState.ps1, writes inside the output folder only).

$script:MspkiGuiGlossaryCache = $null
$script:MspkiGuiSettingsFileName = 'gui-settings.json'

function Get-MspkiGuiGlossary {
    <#
    .SYNOPSIS
    The glossary terms (Term, Also, Short, More, Related), read once from src\Knowledge\Glossary.psd1 with Import-PowerShellDataFile (data,
    never run). Returns an empty list when the file cannot be read, so the window still works.
    #>
    [CmdletBinding()]
    param([string]$Path = '')
    if (-not $Path -and $null -ne $script:MspkiGuiGlossaryCache) { return $script:MspkiGuiGlossaryCache }
    if (-not $Path) { $Path = Join-Path (Split-Path -Parent $PSScriptRoot) 'Knowledge\Glossary.psd1' }
    $terms = @()
    try {
        $d = Import-PowerShellDataFile -LiteralPath $Path
        $terms = @(foreach ($t in @($d.Terms)) {
            [pscustomobject][ordered]@{ Term = [string]$t.Term; Also = [string[]]@($t.Also); Short = [string]$t.Short; More = [string]$t.More; Related = [string[]]@($t.Related) }
        })
    }
    catch { $terms = @() }
    if (-not $PSBoundParameters.ContainsKey('Path') -or -not $PSBoundParameters['Path']) { $script:MspkiGuiGlossaryCache = $terms }
    return $terms
}

function Find-MspkiGuiGlossaryTerm {
    <#
    .SYNOPSIS
    The glossary entry a short label is about ("AIA over HTTP" -> AIA, "Partial score" -> partial score), or $null. Only labels of at most
    -MaxLength characters are looked at (sentences are not underlined). Upper-case acronyms match case-sensitively as whole words, so "ca"
    inside a word never matches; other terms match whole words in any case. The longest name wins.
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][AllowNull()][string]$Text, $Glossary = $null, [int]$MaxLength = 48)
    if (-not $Text -or $Text.Length -gt $MaxLength) { return $null }
    if ($null -eq $Glossary) { $Glossary = Get-MspkiGuiGlossary }
    # The first term in the label wins ("AIA over LDAP" is about AIA); at the same place, the longest name.
    $best = $null; $bestAt = [int]::MaxValue; $bestLen = 0
    foreach ($t in @($Glossary)) {
        foreach ($name in @(@($t.Term) + @($t.Also))) {
            if (-not $name) { continue }
            $pat = '(?<![\w-])' + [regex]::Escape($name) + '(?![\w-])'
            $caseSensitive = ($name -cmatch '^[A-Z]{2,6}s?$')
            $m = $(if ($caseSensitive) { [regex]::Match($Text, $pat) } else { [regex]::Match($Text, $pat, [System.Text.RegularExpressions.RegexOptions]::IgnoreCase) })
            if ($m.Success -and ($m.Index -lt $bestAt -or ($m.Index -eq $bestAt -and $name.Length -gt $bestLen))) { $best = $t; $bestAt = $m.Index; $bestLen = $name.Length }
        }
    }
    return $best
}

function Get-MspkiGuiExplainTip {
    <#
    .SYNOPSIS
    The Explain-mode tooltip of a glossary entry: the term, its one-sentence meaning, and where to read more.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Entry)
    return ('{0}: {1}{2}More on the Learn page (F1).' -f $Entry.Term, $Entry.Short, [Environment]::NewLine)
}

function Get-MspkiGuiLearnItem {
    <#
    .SYNOPSIS
    The Learn page's list: a concept card per object type (the "What it is" notes the details pane already shows, not a second set), then the
    glossary terms A to Z. Each item: Kind, Key, Title, Short, More, Related, Glyph, Search.
    #>
    [CmdletBinding()]
    param($Glossary = $null, $Concepts = $null)
    if ($null -eq $Glossary) { $Glossary = Get-MspkiGuiGlossary }
    $items = New-Object System.Collections.ArrayList
    if ($null -ne $Concepts) {
        foreach ($entry in @($Concepts.GetEnumerator())) {
            $k = [string]$entry.Key; $c = $entry.Value
            if (-not $c.About) { continue }
            [void]$items.Add([pscustomobject][ordered]@{ Kind = 'Concept'; Key = ('concept:' + $k); Title = [string]$c.Label; Short = [string]$c.About; More = ''; Related = @(); RelatedText = ''
                Glyph = [string]$c.Glyph; KindText = 'Concept card'; Search = ('{0} {1}' -f $c.Label, $c.About).ToLowerInvariant() })
        }
    }
    foreach ($t in @($Glossary | Sort-Object Term)) {
        [void]$items.Add([pscustomobject][ordered]@{ Kind = 'Term'; Key = ('term:' + $t.Term); Title = [string]$t.Term; Short = [string]$t.Short; More = [string]$t.More; Related = [string[]]@($t.Related)
            RelatedText = $(if (@($t.Related).Count -gt 0) { 'Related: ' + (@($t.Related) -join ', ') } else { '' })
            Glyph = [string][char]0xE736; KindText = $(if (@($t.Also).Count -gt 0) { 'Also: ' + (@($t.Also) -join ', ') } else { 'Term' })
            Search = ('{0} {1} {2} {3}' -f $t.Term, (@($t.Also) -join ' '), $t.Short, $t.More).ToLowerInvariant() })
    }
    return $items.ToArray()
}

function Get-MspkiGuiTourStop {
    <#
    .SYNOPSIS
    The five stops of the first-run tour (GX9, GUI-1): the score line, What to do next, the map, the CAs and templates page, the command palette. Target is the name of the
    element the stop points at.
    #>
    [CmdletBinding()]
    param()
    return @(
        [pscustomobject]@{ Key = 'score'; Target = 'ScoreRing'; Title = 'The health score'; Text = 'A summary of the findings, from 0 to 100. When one area limits the score, the line under the ring names it: fix that one first. Select the ring for how it is scored.' }
        [pscustomobject]@{ Key = 'actions'; Target = 'ActionList'; Title = 'What to do next'; Text = 'The problems, grouped and most urgent first. Each one opens its probable causes, read-only checks to copy, and the fix with its owner. "Fix script" marks a problem with a repair script proven in a lab: open it to read, copy or save the script. The tool never runs it.' }
        [pscustomobject]@{ Key = 'map'; Target = 'MapCanvasHost'; Title = 'The Discovery map'; Text = 'How the run found your PKI: each CA, the addresses it publishes and what serves them. Red dashed links fail; select any object to open it.' }
        [pscustomobject]@{ Key = 'estate'; Target = 'NavPki'; Title = 'What exists: CAs and templates'; Text = 'Every CA under the CA that signed it, which CA publishes which template, and (when you ask for them) the certificates each CA issued. Ctrl+3 opens it.' }
        [pscustomobject]@{ Key = 'palette'; Target = 'TglExplain'; Title = 'Everything is one key away'; Text = 'Press Ctrl+K to find any page, command, object or finding by name. Explain mode (the book button) underlines the terms and says what they mean.' }
    )
}

function Read-MspkiGuiSettings {
    <#
    .SYNOPSIS
    The window settings from out\gui-settings.json: TourDone, ExplainMode, Celebrated (the runs already celebrated), LearnDone (the stops of
    the learning path that are done). Missing or unreadable
    file: the defaults.
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][string]$OutputRoot)
    $s = [pscustomobject][ordered]@{ Path = ''; TourDone = $false; ExplainMode = $false; Celebrated = @(); WatchAddresses = @(); LearnDone = @(); SaveError = '' }
    if (-not $OutputRoot) { return $s }
    $s.Path = Join-Path $OutputRoot $script:MspkiGuiSettingsFileName
    try {
        if (Test-Path -LiteralPath $s.Path -PathType Leaf) {
            $d = [System.IO.File]::ReadAllText($s.Path) | ConvertFrom-Json
            if ($null -ne $d.TourDone) { $s.TourDone = ([string]$d.TourDone -eq 'True') }
            if ($null -ne $d.ExplainMode) { $s.ExplainMode = ([string]$d.ExplainMode -eq 'True') }
            if ($null -ne $d.Celebrated) { $s.Celebrated = [string[]]@($d.Celebrated | Where-Object { $_ }) }
            # GUI-10: the stops of the learning path that are done (their keys).
            if ($null -ne $d.PSObject.Properties['LearnDone'] -and $null -ne $d.LearnDone) { $s.LearnDone = [string[]]@($d.LearnDone | Where-Object { $_ } | ForEach-Object { [string]$_ }) }
            # GUI-7 Priority 3a: the watch-list as written; the page checks every address again before it is used.
            if ($null -ne $d.PSObject.Properties['WatchAddresses'] -and $null -ne $d.WatchAddresses) { $s.WatchAddresses = [string[]]@($d.WatchAddresses | Where-Object { $_ } | ForEach-Object { [string]$_ }) }
        }
    }
    catch { $s.SaveError = $_.Exception.Message }
    return $s
}

function Test-MspkiGuiCelebrate {
    <#
    .SYNOPSIS
    True once per healthy run: a finished live run (not an earlier run opened from disk) with a score of 90 or more, the Green level and no
    partial score (F-03: a score that is partial only through gaps a standard user is expected to have, OnlyExpectedGaps, still counts),
    not celebrated before (RunKey = the run's results path or start time).
    #>
    [CmdletBinding()]
    param($Score, $Health, [string]$RunKey, $Settings, [bool]$IsEarlierRun = $false)
    if ($IsEarlierRun -or -not $RunKey -or $null -eq $Score -or -not $Score.HasScore) { return $false }
    $onlyExpected = ($null -ne $Score.PSObject.Properties['OnlyExpectedGaps'] -and [bool]$Score.OnlyExpectedGaps)
    if ([int]$Score.Overall -lt 90 -or ([bool]$Score.Partial -and -not $onlyExpected)) { return $false }
    if ($null -eq $Health -or [string]$Health.Level -ne 'Green') { return $false }
    if ($null -ne $Settings -and @($Settings.Celebrated) -contains $RunKey) { return $false }
    return $true
}

# ===== GUI-10: the learning path (src\Knowledge\LearningPath.psd1, data only). Pure functions: they read the run on show and change nothing. =====

$script:MspkiGuiLearningCache = $null

function Get-MspkiGuiLearningData {
    <#
    .SYNOPSIS
    The learning path as data (Title, Example, Sources, Stops), read once from src\Knowledge\LearningPath.psd1 with Import-PowerShellDataFile
    (data, never run). $null when the file cannot be read, so the window still works.
    #>
    [CmdletBinding()]
    param([string]$Path = '')
    if (-not $Path -and $null -ne $script:MspkiGuiLearningCache) { return $script:MspkiGuiLearningCache }
    $file = $Path
    if (-not $file) { $file = Join-Path (Split-Path -Parent $PSScriptRoot) 'Knowledge\LearningPath.psd1' }
    $d = $null
    try { $d = Import-PowerShellDataFile -LiteralPath $file } catch { $d = $null }
    if (-not $Path) { $script:MspkiGuiLearningCache = $d }
    return $d
}

function Get-MspkiGuiLearningFact {
    <#
    .SYNOPSIS
    What the run on show says for each stop of the learning path, as plain lines: a table stop key -> lines. A stop for which the run
    holds nothing has no entry. Everything comes from what the run already holds (the CA hierarchy, the objects of the map, the template
    matrix, the findings); nothing is probed, and nothing is stated that the run did not read.
    #>
    [CmdletBinding()]
    param([AllowNull()]$Data)
    $facts = @{}
    if ($null -eq $Data) { return $facts }
    $prop = { param($o, [string]$n) if ($null -ne $o -and $null -ne $o.PSObject.Properties[$n]) { $o.$n } else { $null } }
    $words = { param([string[]]$names) $n = @($names | Where-Object { $_ }); if ($n.Count -le 1) { return [string]($n -join '') }; return ((($n | Select-Object -First ($n.Count - 1)) -join ', ') + ' and ' + $n[-1]) }
    $inv = & $prop $Data 'Inventory'
    $hier = $null
    try { if ($null -ne $inv -and (Get-Command -Name Get-MspkiGuiPkiHierarchy -ErrorAction SilentlyContinue)) { $hier = Get-MspkiGuiPkiHierarchy -Inventory $inv } } catch { $hier = $null }
    $all = @()
    if ($null -ne $hier) { $all = @($hier.Hierarchies | Where-Object { $null -ne $_ } | ForEach-Object { @($_.Nodes) } | Where-Object { $null -ne $_ }) }
    $nodes = @($all | Where-Object { [string]$_.Kind -ne 'UnknownIssuer' })
    $ents = @()
    $graph = & $prop $Data 'Graph'
    if ($null -ne $graph -and $null -ne (& $prop $graph 'Entities')) { $ents = @($graph.Entities | Where-Object { $null -ne $_ }) }
    $findings = @((& $prop $Data 'Findings') | Where-Object { $null -ne $_ })

    # What a CA is: the CAs of this run, with their kind and server.
    if ($nodes.Count -gt 0) {
        $l = New-Object System.Collections.ArrayList
        [void]$l.Add(('This run found {0}:' -f (Format-MspkiGuiCount -Count $nodes.Count -Singular 'CA')))
        foreach ($n in @($nodes | Select-Object -First 8)) { $on = [string]$n.Host; [void]$l.Add(('{0}: {1}{2}' -f $n.Name, $n.KindText, $(if ($on) { ', on ' + $on } else { '' }))) }
        if ($nodes.Count -gt 8) { [void]$l.Add(('and {0} more. The page "CAs and templates" lists them all.' -f ($nodes.Count - 8))) }
        $facts['ca'] = @($l)
    }

    # How trust flows: who signed whom.
    if ($all.Count -gt 0) {
        $l = New-Object System.Collections.ArrayList
        foreach ($n in @($all | Where-Object { [int]$_.Depth -eq 0 })) {
            $kids = @($all | Where-Object { [string]$_.ParentKey -and [string]$_.ParentKey -eq [string]$n.Key })
            if ([string]$n.Kind -eq 'UnknownIssuer') { foreach ($k in $kids) { [void]$l.Add(('{0}: this run did not read its certificate, so it does not know which CA signed it.' -f $k.Name)) } }
            elseif ($kids.Count -gt 0) { [void]$l.Add(('{0} signed itself. It signed {1}.' -f $n.Name, (& $words @($kids | ForEach-Object { [string]$_.Name })))) }
            else { [void]$l.Add(('{0} signed itself. This run found no CA under it.' -f $n.Name)) }
        }
        foreach ($n in @($nodes | Where-Object { [int]$_.Depth -gt 0 })) {
            $kids = @($nodes | Where-Object { [string]$_.ParentKey -and [string]$_.ParentKey -eq [string]$n.Key })
            if ($kids.Count -gt 0) { [void]$l.Add(('{0} signed {1}.' -f $n.Name, (& $words @($kids | ForEach-Object { [string]$_.Name })))) }
        }
        if ($l.Count -gt 0) { $facts['trust'] = @($l | Select-Object -First 7) }
    }

    # Where a certificate points: the addresses for CA certificates, CRLs and Online Responders.
    $ep = @($ents | Where-Object { [string]$_.Type -eq 'Endpoint' -and $null -ne (& $prop $_ 'Properties') -and [string](& $prop $_.Properties 'Kinds') -match 'CDP|FreshestCRL|AIA|OCSP' })
    if ($ep.Count -gt 0) {
        $http = @($ep | Where-Object { [string]$_.Properties.UrlType -eq 'Http' }).Count
        $ldap = @($ep | Where-Object { [string]$_.Properties.UrlType -eq 'Ldap' }).Count
        $l = New-Object System.Collections.ArrayList
        [void]$l.Add(('This run found {0} for CA certificates, CRLs and Online Responders.' -f (Format-MspkiGuiCount -Count $ep.Count -Singular 'address' -Plural 'addresses')))
        [void]$l.Add(('By kind: {0} over HTTP (web) and {1} over LDAP (Active Directory).' -f $http, $ldap))
        if ($http -eq 0 -and $ldap -gt 0) { [void]$l.Add('None of them is a web address: a device that cannot read Active Directory cannot fetch them.') }
        [void]$l.Add('The Discovery map shows each address and whether it answered.')
        $facts['addresses'] = @($l)
    }

    # Why a CRL can stop a company: the run's own sentence about the CRL of each offline root, else the newest CRL of each root it read.
    $l = New-Object System.Collections.ArrayList
    $said = @{}
    foreach ($f in @($findings | Where-Object { [string](& $prop $_ 'Category') -eq 'CRL' -and @(& $prop $_ 'Sources') -contains 'Analysis:OfflineRoot' -and [string](& $prop $_ 'Message') } | Select-Object -First 3)) { [void]$l.Add([string]$f.Message); $said[[string](& $prop $f 'Target')] = $true }
    $norm = { param([string]$dn) (($dn -replace '\s*,\s*', ',').Trim()).ToLowerInvariant() }
    $when = { param($v) try { if ($v -is [datetime]) { return $v.ToUniversalTime() }; return [datetime]::Parse([string]$v, [cultureinfo]::InvariantCulture, ([System.Globalization.DateTimeStyles]::AssumeUniversal -bor [System.Globalization.DateTimeStyles]::AdjustToUniversal)) } catch { return $null } }
    $crls = @($ents | Where-Object { [string]$_.Type -eq 'CRL' -and $null -ne (& $prop $_ 'Properties') })
    foreach ($n in @($nodes | Where-Object { [int]$_.Depth -eq 0 -and [string]$_.Subject -and -not $said.ContainsKey([string]$_.Name) } | Select-Object -First 3)) {
        $mine = @($crls | Where-Object { (& $norm ([string]$_.Properties.Issuer)) -eq (& $norm ([string]$n.Subject)) })
        $best = $null; $bestEnd = $null; $bestStart = $null
        foreach ($c in @($mine | Where-Object { [string]$_.Properties.IsDelta -ne 'True' })) {
            $end = & $when $c.Properties.NextUpdate; $start = & $when $c.Properties.ThisUpdate
            if ($null -ne $end -and $null -ne $start -and ($null -eq $bestEnd -or $end -gt $bestEnd)) { $best = $c; $bestEnd = $end; $bestStart = $start }
        }
        if ($null -eq $best) { continue }
        $days = [int][math]::Round(($bestEnd - $bestStart).TotalDays)
        $line = 'The newest CRL of {0} that this run read lasts {1} and runs out on {2}.' -f $n.Name, (Format-MspkiGuiCount -Count $days -Singular 'day'), $bestEnd.ToString('d MMM yyyy', [cultureinfo]::InvariantCulture)
        if (@($mine | Where-Object { [string]$_.Properties.IsDelta -eq 'True' }).Count -gt 0) { $line += ' It also signs a delta CRL: a CA needs both, so the end date that comes first counts.' }
        [void]$l.Add($line)
    }
    if ($l.Count -eq 0) {
        $crlFindings = @($findings | Where-Object { [string](& $prop $_ 'Category') -eq 'CRL' })
        if ($crlFindings.Count -gt 0) {
            $open = @($crlFindings | Where-Object { [string](& $prop $_ 'Status') -in @('Critical', 'Fail', 'Error', 'Warning') }).Count
            [void]$l.Add(('This run has {0} about CRLs; {1} need attention.' -f (Format-MspkiGuiCount -Count $crlFindings.Count -Singular 'result'), $(if ($open -eq 0) { 'none of them' } else { '{0} of them' -f $open })))
        }
    }
    if ($l.Count -gt 0) { [void]$l.Add('The Timeline shows when each CRL was signed, when the next one is due and when it runs out.'); $facts['crl'] = @($l) }

    # Who may enrol: the templates and who publishes them.
    $tm = & $prop $inv 'TemplateMatrix'
    $l = New-Object System.Collections.ArrayList
    if ($null -ne $tm -and $null -ne (& $prop $tm 'Counts') -and [int]$tm.Counts.Templates -gt 0) {
        $total = [int]$tm.Counts.Templates; $nowhere = [int]$tm.Counts.PublishedNowhere
        [void]$l.Add(('This PKI has {0}; its CAs publish {1} of them.' -f (Format-MspkiGuiCount -Count $total -Singular 'certificate template'), ($total - $nowhere)))
        $published = @($tm.Templates | Where-Object { $null -ne $_ -and [int]$_.PublishedOn -gt 0 })
        $one = @($published | Where-Object { [string]$_.Enroll -and [string]$_.AclRead -eq 'True' } | Select-Object -First 1)
        if ($one.Count -gt 0) { $shown = [string]$one[0].DisplayName; if (-not $shown) { $shown = [string]$one[0].Name }; [void]$l.Add(('For example, "{0}" can be enrolled by: {1}.' -f $shown, $one[0].Enroll)) }
        $risky = @($published | Where-Object { @($_.Risks | Where-Object { $_ }).Count -gt 0 }).Count
        if ($risky -gt 0) { [void]$l.Add(('{0} that this run flags. The page "CAs and templates" marks them.' -f $(if ($risky -eq 1) { '1 published template carries a risk' } else { '{0} published templates carry a risk' -f $risky }))) }
    }
    else {
        $listed = @(@(& $prop $inv 'EnterpriseCAs') | Where-Object { $null -ne $_ } | ForEach-Object { @(& $prop $_ 'Templates') } | Where-Object { $_ } | ForEach-Object { [string]$_ } | Select-Object -Unique)
        if ($listed.Count -gt 0) { [void]$l.Add(('The CAs of this run publish {0}, by their lists in Active Directory.' -f (Format-MspkiGuiCount -Count $listed.Count -Singular 'template'))) }
    }
    if ($l.Count -gt 0) { $facts['enrol'] = @($l) }

    # What quantum changes: the keys of the CA certificates this run read, and the stage the Quantum Readiness page shows.
    $l = New-Object System.Collections.ArrayList
    foreach ($n in @($nodes | Where-Object { [string]$_.KeyText } | Select-Object -First 5)) { [void]$l.Add(('{0}: {1}' -f $n.Name, $n.KeyText)) }
    if ($l.Count -gt 0) { $l.Insert(0, 'The key and signature of the CA certificates this run read:') }
    try {
        # The stage as the Quantum Readiness page words it (the stage stepper alone: the whole page model is not built for one line).
        if ($null -ne $inv -and (Get-Command -Name Get-MspkiGuiQuantumStage -ErrorAction SilentlyContinue)) {
            $qm = Get-MspkiGuiQuantumModel -Inventory $inv
            if ($null -ne $qm) { $qs = Get-MspkiGuiQuantumStage -Model $qm; if ($null -ne $qs -and [string]$qs.Headline) { [void]$l.Add(('Quantum Readiness of this PKI: {0}.' -f ([string]$qs.Headline).TrimEnd('.'))) } }
        }
    }
    catch { $null = $_ }
    if ($l.Count -gt 0) { $facts['quantum'] = @($l) }

    # How a CA moves: the CA servers of this run.
    $servers = @($nodes | Where-Object { [bool]$_.Enterprise -and [string]$_.Host } | ForEach-Object { [string]$_.Host } | Select-Object -Unique)
    if ($servers.Count -gt 0) {
        $shown = @($servers | Select-Object -First 5)
        $facts['move'] = @(
            ('This run found {0}: {1}{2}.' -f (Format-MspkiGuiCount -Count $servers.Count -Singular 'CA server'), (& $words $shown), $(if ($servers.Count -gt $shown.Count) { ', and {0} more' -f ($servers.Count - $shown.Count) } else { '' })),
            'For the server you choose, the page "Plan a migration" lists what depends on it and the steps in order. It plans and never acts.')
    }
    return $facts
}

function Get-MspkiGuiLearningPath {
    <#
    .SYNOPSIS
    The learning path as the Learn page shows it: the stops in order, each with its text, what to remember, its sources, what "Show me"
    opens, and the box "In your PKI" (from the run on show) or "In the example company" (when no run is on show, or the run holds nothing
    for that stop). Done is the list of stop keys kept in the settings; the path says how many are done and which stop comes next (the
    first that is not done). It reads -Data and changes nothing in it.
    #>
    [CmdletBinding()]
    param([AllowNull()]$Data = $null, [AllowNull()][AllowEmptyCollection()][string[]]$Done = @(), [AllowNull()]$Source = $null, [AllowNull()][hashtable]$RunFacts = $null)
    $src = $Source
    if ($null -eq $src) { $src = Get-MspkiGuiLearningData }
    $out = [pscustomobject][ordered]@{ Title = 'Learning path'; Total = 0; DoneCount = 0; NextKey = ''; NextTitle = ''; NextNumber = 0; FromRun = $false; CardLine = ''; CardSay = ''; Stops = @() }
    if ($null -eq $src -or @($src.Stops).Count -eq 0) { return $out }
    $hasRun = ($null -ne $Data)
    $facts = @{}
    # -RunFacts: what Get-MspkiGuiLearningFact gave for this run (the window reads it once per run).
    if ($null -ne $RunFacts) { $facts = $RunFacts }
    elseif ($hasRun) { try { $facts = Get-MspkiGuiLearningFact -Data $Data } catch { $facts = @{} } }
    $byId = @{}
    foreach ($s in @($src.Sources)) { $byId[[string]$s.Id] = $s }
    $company = [string]$src.Example
    $total = @($src.Stops).Count
    $bullet = [string][char]0x2022
    $stops = New-Object System.Collections.ArrayList
    $i = 0
    foreach ($st in @($src.Stops)) {
        $i++
        $key = [string]$st.Key
        $mine = @(); if ($facts.ContainsKey($key)) { $mine = @($facts[$key] | Where-Object { $_ }) }
        $fromRun = ($mine.Count -gt 0)
        $isDone = (@($Done) -contains $key)
        $sections = @(foreach ($sec in @($st.Sections | Where-Object { $null -ne $_ })) {
                $n = 0
                [pscustomobject]@{ Heading = [string]$sec.Heading; Lines = @(foreach ($line in @($sec.Lines)) { $n++; [pscustomobject]@{ Mark = $(if ([bool]$sec.Numbered) { '{0}.' -f $n } else { $bullet }); Text = [string]$line } }) }
            })
        $sources = @(foreach ($id in @($st.Sources)) {
                if (-not $byId.ContainsKey([string]$id)) { continue }
                $s = $byId[[string]$id]
                [pscustomobject]@{ Text = ('{0} ({1})' -f $s.Title, $s.Publisher); Url = [string]$s.Url; AutomationName = ('Source: {0}, {1}. Copies the address.' -f $s.Title, $s.Publisher) }
            })
        [void]$stops.Add([pscustomobject][ordered]@{
                Key = $key; Number = $i; Total = $total; Title = [string]$st.Title
                StepText = ('Stop {0} of {1}, about 2 minutes' -f $i, $total)
                Glyph = $(if ($st.Glyph) { [string][char][int]$st.Glyph } else { '' })
                Lead = [string]$st.Lead; Text = [string[]]@($st.Text | Where-Object { $_ }); Sections = $sections
                FromRun = $fromRun
                YoursLabel = $(if ($fromRun) { 'In your PKI' } else { 'In the example company, {0}' -f $company })
                Yours = [string[]]$(if ($fromRun) { $mine } else { @($st.Example | Where-Object { $_ }) })
                YoursNote = $(if ($fromRun) { 'From the run on show.' } elseif ($hasRun) { 'The run on show holds nothing for this stop, so an invented company stands in.' } else { 'No run is on show, so an invented company stands in. Run the health check and this box shows your own PKI.' })
                ShowText = [string]$st.Show.Text; ShowCommand = [string]$st.Show.Command
                Remember = [string]$st.Remember; Sources = $sources
                Done = $isDone; Current = $false
                Say = ('Stop {0} of {1}: {2}, {3}' -f $i, $total, $st.Title, $(if ($isDone) { 'done' } else { 'not done yet' }))
                Tip = ('{0}. {1}{2}' -f $i, $st.Title, $(if ($isDone) { ' (done)' } else { '' }))
                PanelName = ('Learning path, stop {0} of {1}: {2}' -f $i, $total, $st.Title)
            })
    }
    $out.Stops = @($stops)
    $out.Total = $total
    $out.DoneCount = @($stops | Where-Object { $_.Done }).Count
    $out.FromRun = (@($stops | Where-Object { $_.FromRun }).Count -gt 0)
    $next = @($stops | Where-Object { -not $_.Done } | Select-Object -First 1)
    if ($next.Count -gt 0) { $out.NextKey = [string]$next[0].Key; $out.NextTitle = [string]$next[0].Title; $out.NextNumber = [int]$next[0].Number }
    $word = @{ 6 = 'Six'; 7 = 'Seven'; 8 = 'Eight' }[$total]
    if (-not $word) { $word = [string]$total }
    $out.CardLine = $(if ($out.DoneCount -eq 0) { '{0} short stops of about two minutes. Start here if PKI is new to you.' -f $word }
        elseif ($out.DoneCount -ge $total) { 'All {0} stops done. Open any stop again at any time.' -f $total }
        else { '{0} of {1} stops done. Next: {2}.' -f $out.DoneCount, $total, $out.NextTitle })
    $out.CardSay = 'Learning path. ' + $out.CardLine
    return $out
}

# ----------------------------------------------------------------------------------------------------------------- Keys of the window

function Get-MspkiGuiKeyList {
    <#
    .SYNOPSIS
    Every key of the window in one list, in groups (GUI-10): Title, Rows (Keys, Does; Page for a row that opens a page). The page rows are
    built from the page table the key handler reads (Get-MspkiGuiPageList), so the list and the keys cannot drift apart; the other rows say
    what Invoke-MspkiGuiShortcut and the pages' own key handlers do, and tests\Gui10.KeysAndWidth.Tests.ps1 presses them.
    #>
    [CmdletBinding()]
    param()
    $row = { param([string]$keys, [string]$does, [string]$page = '') [pscustomobject][ordered]@{ Keys = $keys; Does = $does; Page = $page } }
    $group = { param([string]$title, [object[]]$rows) [pscustomobject][ordered]@{ Title = $title; Rows = @($rows) } }
    $pages = @(Get-MspkiGuiPageList | Where-Object { [string]$_.Shortcut } | ForEach-Object { & $row ([string]$_.Shortcut) ('Opens {0}' -f [string]$_.Title) ([string]$_.Title) })
    return @(
        (& $group 'Everywhere' @(
                (& $row 'F5' 'Runs the health check'),
                (& $row 'Esc' 'Closes what is open; in a search box, empties it; during a run, stops the run and keeps what was found'),
                (& $row 'Ctrl+K' 'Opens the command palette: type the name of a page, a command, an object or a finding'),
                (& $row 'Ctrl+O' 'Opens the results of an earlier run'),
                (& $row 'Ctrl+F' 'Goes to the search of the page on show'),
                (& $row 'F6, Shift+F6' 'Goes to the next or the previous part of the window: navigation, command bar, page, details'),
                (& $row 'Tab, Shift+Tab' 'Goes to the next or the previous control'),
                (& $row 'Alt+Left' 'Goes back in the details beside a list'),
                (& $row 'Shift+F1' 'Shows this list')
            )),
        (& $group 'Pages' (@($pages) + @((& $row 'Up, Down' 'In the navigation: goes to the page above or below; Enter opens it')))),
        (& $group 'Discovery map' @(
                (& $row 'Ctrl+0' 'Fits the map into the page, in the Migration view too (0 alone when the map has the keyboard)'),
                (& $row 'Ctrl+Plus, Ctrl+Minus' 'Zooms in or out (Plus and Minus alone when the map has the keyboard)'),
                (& $row 'Arrow keys' 'Goes from object to object when the map has the keyboard'),
                (& $row 'Enter or Space' 'Opens the object that has the keyboard'),
                (& $row 'Shift+Arrow keys' 'Moves the map'),
                (& $row 'Home, End' 'Goes to the top or the bottom of the column')
            )),
        (& $group 'Command palette' @(
                (& $row 'Up, Down' 'Goes to the result above or below'),
                (& $row 'Page Up, Page Down' 'Goes eight results up or down'),
                (& $row 'Enter' 'Opens the result'),
                (& $row 'Esc' 'Closes the palette and puts you back where you were')
            )),
        (& $group 'Lists' @(
                (& $row 'Ctrl+C' 'Copies the selected rows of the Findings list, or the selected entry of the Watch-list and of the certificates of this computer'),
                (& $row 'Enter' 'History: compares the selected run with the newer run of the comparison'),
                (& $row 'Delete' 'Watch-list: removes the selected address from your list')
            )),
        (& $group 'The tour' @(
                (& $row 'Right, Left' 'Goes to the next or the previous stop'),
                (& $row 'Esc' 'Ends the tour')
            ))
    )
}

function Get-MspkiGuiKeySheet {
    <#
    .SYNOPSIS
    The sheet "Keys of this window" (Shift+F1, the command palette, the Learn page): the list of Get-MspkiGuiKeyList, one section for each
    group, with the whole list as text for "Copy".
    #>
    [CmdletBinding()]
    param()
    $sections = New-Object System.Collections.ArrayList
    $copy = New-Object System.Collections.ArrayList
    [void]$copy.Add('Keys of this window')
    foreach ($g in @(Get-MspkiGuiKeyList)) {
        $facts = @($g.Rows | ForEach-Object { [pscustomobject]@{ Name = [string]$_.Keys; Value = [string]$_.Does; Shown = [string]$_.Does } })
        [void]$sections.Add((New-MspkiGuiPkiSection -Title ([string]$g.Title) -Facts $facts))
        [void]$copy.Add(''); [void]$copy.Add([string]$g.Title)
        foreach ($r in @($g.Rows)) { [void]$copy.Add(('  {0}: {1}' -f [string]$r.Keys, [string]$r.Does)) }
    }
    $intro = 'Every key of the window in one list. Each key is also in the tooltip of its button, and the command palette (Ctrl+K) finds anything by name when you do not remember a key.'
    return (New-MspkiGuiSheet -Kind 'Keys' -Glyph 0xE765 -Label 'Keyboard' -Title 'Keys of this window' -Intro $intro -Sections $sections.ToArray() -CopyText ($copy -join "`r`n"))
}