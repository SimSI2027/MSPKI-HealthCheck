# The answer of a finding's diagnosis, laid out the way a good doctor says it (GUI-10). One shape for the window, the copied text and the
# HTML report. Words and order only: the conclusion, the ranking, the evidence and the quick look are the engine's
# (src/Model/Diagnosis.ps1, src/Knowledge/Diagnosis.Evidence.psd1). Nothing here decides, ranks or proves anything.

function Get-MspkiDiagnosisGuide {
    <#
    .SYNOPSIS
    How far this run got with the cause of a finding, as plain parts to show: a word for the state, a heading, what fits, what this
    run ruled out and by which evidence, the one quick look that decides, what each result of that look means, and what to do then.

    .DESCRIPTION
    Reads only what the diagnosis already holds (Conclusion, QuickLook, the causes with their Likelihood and Because) and, for "what
    each result of the look means", the evidence table of the knowledge base (the text that proves each cause). It changes nothing in
    the diagnosis. Returns $null for a diagnosis without a Conclusion (a results file written by an older version).

    State is one of: Found (this run found the cause), SeveralFound (it found evidence for more than one), OneLeft (all others are
    ruled out, the last one is not proven), Usual (one usual cause, not proven), SeveralFit (it cannot tell).

    .PARAMETER Diagnosis
    The Diagnosis of a finding (Get-MspkiFindingDiagnosis, or the one stored in results.json).

    .PARAMETER Knowledge
    The knowledge base to read the evidence texts from (tests); the product's own by default.
    #>
    [CmdletBinding()]
    param([AllowNull()]$Diagnosis, $Knowledge = $null)
    $d = $Diagnosis
    if ($null -eq $d -or $d -is [string] -or $null -eq $d.PSObject.Properties['Conclusion'] -or -not [string]$d.Conclusion) { return $null }
    $conclusion = [string]$d.Conclusion
    $look = ''
    if ($null -ne $d.PSObject.Properties['QuickLook']) { $look = ([string]$d.QuickLook).Trim() }
    $table = $null
    try {
        if ($null -eq $Knowledge) { $Knowledge = Get-MspkiDiagnosisKnowledge }
        if ($null -ne $Knowledge -and $null -ne $Knowledge.Evidence -and $null -ne $d.PSObject.Properties['Topic'] -and $Knowledge.Evidence.ContainsKey([string]$d.Topic)) { $table = $Knowledge.Evidence[[string]$d.Topic] }
    }
    catch { $table = $null }
    $found = New-Object System.Collections.ArrayList
    $fits = New-Object System.Collections.ArrayList
    $out = New-Object System.Collections.ArrayList
    foreach ($c in @($d.Causes | Where-Object { $null -ne $_ -and $_ -isnot [string] -and $_ -isnot [System.ValueType] })) {
        $rank = 0; try { $rank = [int]$c.Rank } catch { $rank = 0 }
        $id = ''; if ($null -ne $c.PSObject.Properties['Id']) { $id = [string]$c.Id }
        $because = @($c.Because | Where-Object { $_ } | ForEach-Object { [string]$_ })
        $like = [string]$c.Likelihood
        $sup = $false
        $sp = $c.PSObject.Properties['Supported']
        if ($null -ne $sp -and $null -ne $sp.Value) { $sup = ([string]$sp.Value -eq 'True') }
        # The text that proves this cause (what one would see), from the evidence table; empty when the table has no row for it.
        $tells = ''
        if ($null -ne $table -and $id -and $table.ContainsKey($id)) { $row = @($table[$id]); if ($row.Count -ge 1) { $tells = ([string]$row[0]).Trim() } }
        if ($like -eq 'Ruled out') {
            $by = (@($because | ForEach-Object { $_ -replace '^ruled out by this run:\s*', '' }) -join ' ')
            [void]$out.Add([pscustomobject][ordered]@{ Rank = $rank; Cause = [string]$c.Cause; By = $by })
        }
        elseif ($sup) { [void]$found.Add([pscustomobject][ordered]@{ Rank = $rank; Cause = [string]$c.Cause; Evidence = [string[]]$because }) }
        else { [void]$fits.Add([pscustomobject][ordered]@{ Rank = $rank; Cause = [string]$c.Cause; How = $like; Tells = $tells }) }
    }
    $nFits = $fits.Count; $nOut = $out.Count; $nFound = $found.Count
    $state = switch ($conclusion) { 'Known' { 'Found' } 'SeveralSeen' { 'SeveralFound' } 'OneLeft' { 'OneLeft' } 'Usual' { 'Usual' } default { 'SeveralFit' } }
    $decided = ($state -in @('Found', 'SeveralFound'))
    $outPart = $(if ($nOut -eq 1) { 'this run ruled out 1 more' } elseif ($nOut -gt 1) { 'this run ruled out {0} more' -f $nOut } else { '' })
    $mark = ''; $heading = ''; $lead = ''; $then = ''; $lookLabel = ''
    switch ($state) {
        'Found' {
            $mark = 'Cause found'; $heading = 'This run found the cause'
            $lead = 'What this run read fits this cause and none of the others in the list.'
            $then = 'What to do: the fix is under cause {0} below.' -f $(if ($nFound -gt 0) { $found[0].Rank } else { 1 })
        }
        'SeveralFound' {
            $mark = 'Causes found'; $heading = 'This run found evidence for {0} causes' -f $nFound
            $lead = 'More than one thing is wrong at the same time. Each of these causes is proven on its own.'
            $then = 'What to do: repair each cause that is marked "Observed in this run" below, one after the other, and run the check again.'
        }
        'OneLeft' {
            $mark = 'Not proven yet'; $heading = 'One cause is left'
            $lead = 'What this run read rules out every other cause in the list. It has not proven the one that is left.'
            $lookLabel = 'To be sure, one quick look'
            $then = 'What to do then: when the look agrees, the fix is under cause {0} below. When it does not, the fault is not in this list: the finding''s evidence is the place to start.' -f $(if ($nFits -gt 0) { $fits[0].Rank } else { 1 })
        }
        'Usual' {
            $mark = 'Not proven yet'; $heading = 'The usual cause, not proven'
            $lead = 'This fault has one usual cause. This run has not proven it.'
            $lookLabel = 'To be sure, one quick look'
            $then = 'What to do then: when the look agrees, the fix is under cause {0} below.' -f $(if ($nFits -gt 0) { $fits[0].Rank } else { 1 })
        }
        default {
            $mark = 'Not decided yet'
            $heading = 'Several causes fit' + $(if ($look) { ': one quick look decides' } else { '' })
            $lead = 'What this run read fits each of them, so it does not name one' + $(if ($outPart) { '; ' + $outPart } else { '' }) + '. ' +
                $(if ($look) { 'This tool cannot take the look itself. It takes a minute, changes nothing, and tells the causes apart.' } else { 'The order says how common each one is: work through the causes below from the top; each has its own read-only checks.' })
            $lookLabel = 'The one quick look'
            $then = $(if ($look) { 'What to do then: open the cause the look points to, below. It has the checks that confirm it and the fix.' } else { '' })
        }
    }
    # What each result of the look means: only for causes that still fit and have a proof text, and only when there is a look.
    $outcomes = @()
    if (-not $decided -and $look) { $outcomes = @($fits | Where-Object { $_.Tells } | ForEach-Object { [pscustomobject][ordered]@{ Rank = $_.Rank; If = $_.Tells; Then = ('Cause {0}: {1}' -f $_.Rank, $_.Cause) } }) }
    # The names of the parts: the same words in the window, the copied text and the report.
    $fitsLabel = switch ($state) { 'OneLeft' { 'What is left' } 'Usual' { 'The usual cause' } default { 'What fits' } }
    $foundLabel = 'Proven by this run'; $outLabel = 'Ruled out by this run'; $outcomesLabel = 'What the look tells you'
    $lines = New-Object 'System.Collections.Generic.List[string]'
    $lines.Add(('{0}. {1}.' -f $mark, $heading.TrimEnd('.')))
    $lines.Add($lead)
    if ($decided) {
        $lines.Add(('   {0}:' -f $foundLabel))
        foreach ($f in $found) { $lines.Add(('      {0}. {1}' -f $f.Rank, $f.Cause)); foreach ($e in @($f.Evidence)) { $lines.Add(('         Read in this run: {0}' -f $e)) } }
    }
    elseif ($nFits -gt 0) {
        $lines.Add(('   {0}:' -f $fitsLabel))
        foreach ($f in $fits) { $lines.Add(('      {0}. {1}{2}' -f $f.Rank, $f.Cause, $(if ($f.How) { ' [' + $f.How + ']' } else { '' }))) }
    }
    if ($nOut -gt 0) { $lines.Add(('   {0}:' -f $outLabel)); foreach ($o in $out) { $lines.Add(('      {0}. {1}{2}' -f $o.Rank, $o.Cause, $(if ($o.By) { ' Because: ' + $o.By } else { '' }))) } }
    if (-not $decided -and $look) {
        $lines.Add(('   {0}: {1}' -f $lookLabel, $look))
        if ($outcomes.Count -gt 0) { $lines.Add(('   {0}:' -f $outcomesLabel)); foreach ($o in $outcomes) { $lines.Add(('      When you see: {0} -> {1}' -f $o.If, $o.Then)) } }
    }
    if ($then) { $lines.Add('   ' + $then) }
    return [pscustomobject][ordered]@{
        State      = $state
        Decided    = $decided
        Mark       = $mark
        Heading    = $heading
        Lead       = $lead
        FoundLabel = $foundLabel
        FitsLabel  = $fitsLabel
        RuledOutLabel = $outLabel
        OutcomesLabel = $outcomesLabel
        Found      = @($found)
        Fits       = @($fits)
        RuledOut   = @($out)
        Look       = $(if ($decided) { '' } else { $look })
        LookLabel  = $lookLabel
        Outcomes   = @($outcomes)
        Then       = $then
        Text       = ($lines -join "`r`n")
    }
}
