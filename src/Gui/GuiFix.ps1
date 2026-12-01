# "Copy fix script" in the window, pure side (GUI-2; docs/GUI-DESIGN.md section 12): view models only, no window objects. The card in a
# finding's details (four states), the mark and the filter of the Findings page, the sheet that shows one proven script, and the path a
# script is saved to. The script text is data to show, copy or save; nothing here or in the window runs it (hard rule 1).

# The wrench: "a proven fix script" (GUI-DESIGN section 8).
$script:MspkiGuiFixGlyph = [string][char]0xE90F

function Get-MspkiGuiFixProbe {
    <#
    .SYNOPSIS
    The finding as the fix-script model needs it: with its diagnosis topic. A finding from an older results file has none stored; the
    topic is then worked out as it is for the guided steps (Get-MspkiFindingDiagnosis). The finding itself is never changed.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Finding)
    $f = $Finding
    if ($null -ne $f.PSObject.Properties['Diagnosis'] -and $null -ne $f.Diagnosis -and $null -ne $f.Diagnosis.PSObject.Properties['Topic'] -and [string]$f.Diagnosis.Topic) { return $f }
    $topic = ''
    try { $d = Get-MspkiFindingDiagnosis -Finding $f; if ($null -ne $d -and $null -ne $d.PSObject.Properties['Topic']) { $topic = [string]$d.Topic } } catch { $topic = '' }
    return [pscustomobject]@{
        Id = [string]$f.Id; Status = [string]$f.Status; StatusCode = [string]$f.StatusCode; Category = [string]$f.Category; Target = [string]$f.Target
        Endpoint = [string]$f.Endpoint; RelatedCA = [string]$f.RelatedCA; Message = [string]$f.Message
        Diagnosis = $(if ($topic) { [pscustomobject]@{ Topic = $topic } } else { $null })
    }
}

function Get-MspkiGuiFixPills {
    # The two pills of a proven script: its risk level and its restart impact, each an icon and words (never colour alone).
    param([Parameter(Mandatory = $true)]$View)
    $riskCode = $(switch ([string]$View.RiskLevel) { 'Low' { 0xE73E } default { 0xE7BA } })
    return @(
        (New-MspkiGuiPill -Text ([string]$View.RiskPill) -Tone ([string]$View.RiskTone) -Code $riskCode),
        (New-MspkiGuiPill -Text ([string]$View.RestartPill) -Tone ([string]$View.RestartTone) -Code $(if ([string]$View.RestartKind -eq 'Restart') { 0xE895 } else { 0xE738 }))
    )
}

function Get-MspkiGuiFixCard {
    <#
    .SYNOPSIS
    The fix card of a finding's details pane (GUI-DESIGN section 12.1). HasCard is false for a passing finding and for one without a
    diagnosis. IsScript: one or several proven scripts, each a row with its pills and its "Open" tag ("fix:<entry id>"). Otherwise a
    quiet line: guided steps only, or nothing to repair, with why.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Finding, [AllowNull()]$State = $null)
    $none = [pscustomobject][ordered]@{ HasCard = $false; State = 'None'; IsScript = $false; IsQuiet = $false; Heading = ''; Text = ''; HasText = $false; Why = ''; HasWhy = $false; Rows = @(); Glyph = $script:MspkiGuiFixGlyph; Say = '' }
    $s = $State
    if ($null -eq $s) { try { $s = Get-MspkiFixScriptState -Finding (Get-MspkiGuiFixProbe -Finding $Finding) } catch { return $none } }
    if ($null -eq $s -or -not [bool]$s.HasCard) { return $none }
    $rows = @(foreach ($v in @($s.Views)) {
            $pills = @(Get-MspkiGuiFixPills -View $v)
            [pscustomobject][ordered]@{
                Id = [string]$v.Id; Title = [string]$v.Title; RiskPill = $pills[0]; RestartPill = $pills[1]
                Proven = [string]$v.ProvenText
                Left = $(if ([int]$v.LeftToFill -gt 0) { '{0} to fill' -f (Format-MspkiGuiCount -Count ([int]$v.LeftToFill) -Singular 'value') } else { '' }); HasLeft = ([int]$v.LeftToFill -gt 0)
                OpenTag = ('fix:' + [string]$v.Id); OpenText = $(if (@($s.Views).Count -gt 1) { 'Open' } else { 'Open fix script' })
                OpenName = ('Open the fix script: {0}' -f [string]$v.Title)
                Say = ('{0}. {1}. {2}. {3}' -f [string]$v.Title, [string]$v.RiskPill, [string]$v.RestartPill, [string]$v.ProvenText)
            }
        })
    $isScript = ([string]$s.State -in @('One', 'Several'))
    return [pscustomobject][ordered]@{
        HasCard = $true; State = [string]$s.State; IsScript = $isScript; IsQuiet = (-not $isScript)
        Heading = [string]$s.Heading; Text = [string]$s.Text; HasText = [bool][string]$s.Text; Why = [string]$s.Why; HasWhy = [bool][string]$s.Why
        Rows = $rows; Glyph = $script:MspkiGuiFixGlyph
        Say = $(if ($isScript) { '{0}: {1}' -f [string]$s.Heading, ((@($rows | ForEach-Object { $_.Title })) -join '; ') } else { (@([string]$s.Heading, [string]$s.Why, [string]$s.Text) | Where-Object { $_ }) -join ' ' })
    }
}

function Get-MspkiGuiFixMap {
    <#
    .SYNOPSIS
    Which findings of a run have a proven fix script, by finding id (the value is the number of scripts): for the mark and the filter of
    the Findings page, the Overview and the palette. A finding that carries the ids the run attached (results.json "FixScripts") is
    checked against the catalog as it is now; a results file written before those ids existed has every non-passing finding checked.
    #>
    [CmdletBinding()]
    param([AllowEmptyCollection()][object[]]$Findings = @())
    $map = @{}
    $list = @($Findings | Where-Object { $null -ne $_ })
    $withIds = @($list | Where-Object { $null -ne $_.PSObject.Properties['FixScripts'] -and @($_.FixScripts).Count -gt 0 })
    $candidates = $withIds
    # No finding carries ids: an older results file (or a run without any match). Then every finding that is not a pass is looked at.
    if ($withIds.Count -eq 0) { $candidates = @($list | Where-Object { [string]$_.Status -notin @('Pass', 'NotApplicable') }) }
    foreach ($f in $candidates) {
        try {
            $n = @(Get-MspkiFixScriptView -Finding (Get-MspkiGuiFixProbe -Finding $f)).Count
            if ($n -gt 0) { $map[[string]$f.Id] = $n }
        }
        catch { $null = $_ }
    }
    return $map
}

function Get-MspkiGuiFixSheet {
    <#
    .SYNOPSIS
    Everything the fix-script screen shows for one finding and one catalog entry (GUI-DESIGN section 12.3), or $null when that entry
    does not fit the finding (it is then not offered). The model's view plus the window's pills, the finding line and the names for
    screen readers.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Finding, [string]$EntryId = '', [string]$FindingTitle = '',
        # The views of this finding when they were already worked out (the window's background job); without them they are worked out here.
        [AllowNull()][object[]]$Views = $null)
    # (PowerShell names ignore case: the list has its own name, not the parameter's.)
    $list = @()
    if ($null -ne $Views) { $list = @($Views | Where-Object { $null -ne $_ }) }
    else { try { $list = @(Get-MspkiFixScriptView -Finding (Get-MspkiGuiFixProbe -Finding $Finding)) } catch { return $null } }
    if ($list.Count -eq 0) { return $null }
    $v = $(if ($EntryId) { @($list | Where-Object { [string]$_.Id -eq $EntryId })[0] } else { $list[0] })
    if ($null -eq $v) { return $null }
    $pills = @(Get-MspkiGuiFixPills -View $v)
    $title = $(if ($FindingTitle) { $FindingTitle } else { [string]$Finding.Message })
    $h = [ordered]@{}
    foreach ($p in $v.PSObject.Properties) { $h[$p.Name] = $p.Value }
    $h.Kind = 'FixSheet'
    $h.Head = 'Fix script {0} {1}' -f [char]0x00B7, [string]$v.Id
    $h.ForFinding = 'For finding {0}: {1}' -f [string]$v.FindingId, $title
    $h.RiskPillObj = $pills[0]; $h.RestartPillObj = $pills[1]
    $h.HasSafety = [bool][string]$v.Safety
    $h.HasHost = [bool][string]$v.HostInFinding
    $h.HostLine = $(if ([string]$v.HostInFinding) { 'In this finding: {0}' -f [string]$v.HostInFinding } else { '' })
    $h.HasParameters = (@($v.Parameters).Count -gt 0)
    $h.HasLeftToFill = ([int]$v.LeftToFill -gt 0)
    # Each value with the mark of its kind: a tick (from this finding), a dash (the script's default), a warning (you must fill this).
    $h.Parameters = @(foreach ($p in @($v.Parameters)) {
            $o = [ordered]@{}; foreach ($pp in $p.PSObject.Properties) { $o[$pp.Name] = $pp.Value }
            $o.KindGlyph = [string][char]$(switch ([string]$p.Kind) { 'Finding' { 0xE73E } 'Default' { 0xE738 } default { 0xE7BA } })
            [pscustomobject]$o
        })
    $h.LeftPill = $(if ([int]$v.LeftToFill -gt 0) { New-MspkiGuiPill -Text ('{0} left to fill' -f (Format-MspkiGuiCount -Count ([int]$v.LeftToFill) -Singular 'value')) -Tone Warn -Code 0xE7BA } else { New-MspkiGuiPill -Text 'Nothing to fill' -Tone Good -Code 0xE73E })
    $h.ScriptLabel = 'The script ({0}, {1})' -f [string]$v.ScriptName, (Format-MspkiGuiCount -Count ([int]$v.ScriptLines) -Singular 'line')
    $h.ProofPill = New-MspkiGuiPill -Text ([string]$v.ProvenText) -Tone Info -Code 0xE73E
    return [pscustomobject]$h
}

function Invoke-MspkiGuiFixJob {
    <#
    .SYNOPSIS
    The window's background job for "Copy fix script": for every finding of a run that is not a pass, what it offers (Get-MspkiFixScriptState:
    proven scripts with all their texts, guided steps only, nothing to repair). Reading the catalog and matching every finding takes a
    few hundred milliseconds, so it never runs on the window's thread. Returns { Kind = 'Fix'; Gen; States (by finding id); Map (finding
    id to number of scripts); Ms }. Nothing is run: the states are data for the window to show.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][hashtable]$Request)
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $states = @{}; $map = @{}
    $err = ''
    try {
        foreach ($f in @($Request.Options.Findings | Where-Object { $null -ne $_ })) {
            if ([string]$f.Status -in @('Pass', 'NotApplicable')) { continue }
            $s = $null
            try { $s = Get-MspkiFixScriptState -Finding (Get-MspkiGuiFixProbe -Finding $f) } catch { $s = $null }
            if ($null -eq $s -or -not [bool]$s.HasCard) { continue }
            $states[[string]$f.Id] = $s
            if ([int]$s.Count -gt 0) { $map[[string]$f.Id] = [int]$s.Count }
        }
    }
    catch { $err = [string]$_.Exception.Message }
    return [pscustomobject]@{ Kind = 'Fix'; Gen = $Request.Gen; States = $states; Map = $map; Error = $err; Ms = [int]$sw.ElapsedMilliseconds }
}

function Get-MspkiGuiFixPaletteItem {
    <#
    .SYNOPSIS
    The command palette's entries for the findings a proven fix script fits: "Fix script: <finding>", which opens the fix-script screen
    on that finding ("fix:<finding id>"). They rank before the plain entry of the same finding. Pure.
    #>
    [CmdletBinding()]
    param($Rows = @(), [hashtable]$Map = @{})
    $list = New-Object 'System.Collections.Generic.List[object]'
    foreach ($r in @($Rows)) {
        if ($null -eq $r -or -not $Map.ContainsKey([string]$r.Id)) { continue }
        $title = [string]$r.Title; if (-not $title) { $title = [string]$r.Message }
        $list.Add((New-MspkiGuiPaletteEntry -Kind Finding -Title ('Fix script: {0}' -f $title) -Detail ('Proven fix script for finding {0}{1}read it, copy it or save it' -f [string]$r.Id, (' ' + [string][char]0x00B7 + ' ')) -Glyph $script:MspkiGuiFixGlyph -Action ('fix:' + [string]$r.Id) -Extra ('fix script repair remediation remedy copy proven ' + [string]$r.SearchText) -Seq (90000 - [int]$r.StatusRank) -Boost 2))
    }
    # (Each entry on its own: the caller adds them one by one to the palette's index. Boost 2: for the same words the finding itself
    # comes before its fix script; "fix script" in the query brings these entries up by their title.)
    return $list.ToArray()
}

function Get-MspkiGuiFixSummaryText {
    # The Overview's line under "What to do next": how many findings of the run have a proven fix script. Pure.
    param([int]$Count = 0)
    if ($Count -le 0) { return '' }
    if ($Count -eq 1) { return '1 finding has a proven fix script.' }
    return ('{0} findings have a proven fix script.' -f $Count)
}

function Get-MspkiGuiFixSavePath {
    <#
    .SYNOPSIS
    Where "Save as file" writes a fix script: <run folder>\fix-scripts\<file name>, and only inside the output root (the run folder of
    a results file opened from elsewhere is not used: the output root is). Returns '' when there is no root or no safe file name. Pure.
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][string]$OutputRoot, [AllowEmptyString()][string]$RunFolder, [AllowEmptyString()][string]$FileName)
    if (-not $OutputRoot -or $FileName -notmatch '^[A-Za-z0-9._-]+\.ps1$' -or $FileName.Contains('..')) { return '' }
    $root = ''
    try { $root = [System.IO.Path]::GetFullPath($OutputRoot).TrimEnd('\') } catch { return '' }
    $folder = $root
    if ($RunFolder) {
        try { $rf = [System.IO.Path]::GetFullPath($RunFolder).TrimEnd('\'); if (($rf + '\').StartsWith($root + '\', [System.StringComparison]::OrdinalIgnoreCase)) { $folder = $rf } } catch { $folder = $root }
    }
    return (Join-Path (Join-Path $folder 'fix-scripts') $FileName)
}

function Get-MspkiGuiFixDoneText {
    <#
    .SYNOPSIS
    The sentence the fix-script screen answers an action with, in the window (never a system notice). Pure.
    #>
    [CmdletBinding()]
    param([ValidateSet('Script', 'Verify', 'Undo', 'Command', 'Saved', 'NotCopied', 'NotSaved')][string]$What, [AllowNull()]$View = $null, [string]$Path = '', [string]$Reason = '')
    $left = ''
    if ($null -ne $View -and [int]$View.LeftToFill -gt 0) { $left = ' {0} still to fill.' -f $(if ([int]$View.LeftToFill -eq 1) { '1 value is' } else { '{0} values are' -f [int]$View.LeftToFill }) }
    switch ($What) {
        'Script' { return ('Copied the script ({0}).{1}' -f (Format-MspkiGuiCount -Count ([int]$View.ScriptLines) -Singular 'line'), $left) }
        'Verify' { return 'Copied the verify steps.' }
        'Undo' { return 'Copied the undo steps.' }
        'Command' { return ('Copied the command line.{0}' -f $left) }
        'Saved' { return ('Saved to {0}. It was not opened and not run.{1}' -f $Path, $left) }
        'NotCopied' { return 'Not copied: the clipboard is in use by another program. Try again.' }
        default { return ('Not saved: {0}' -f $Reason) }
    }
}
