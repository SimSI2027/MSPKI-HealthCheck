# "Copy fix script" in the window, pure side (GUI-2; docs/GUI-DESIGN.md section 12): view models only, no window objects. The card in a
# finding's details (four states), the mark and the filter of the Findings page, the sheet that shows one proven script, and the path a
# script is saved to. The script text is data to show, copy or save; nothing here or in the window runs it (hard rule 1).

# The wrench: "a fix script for a confirmed cause" (GUI-DESIGN section 8).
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
    # The confirmed causes travel with the finding as the run wrote them (never worked out here): without them nothing is offered.
    $causes = $null
    if ($null -ne $f.PSObject.Properties['ConfirmedCauses']) { $causes = $f.ConfirmedCauses }
    return [pscustomobject]@{
        Id = [string]$f.Id; Status = [string]$f.Status; StatusCode = [string]$f.StatusCode; Category = [string]$f.Category; Target = [string]$f.Target
        Endpoint = [string]$f.Endpoint; RelatedCA = [string]$f.RelatedCA; Message = [string]$f.Message; Confidence = [string]$f.Confidence
        Diagnosis = $(if ($topic) { [pscustomobject]@{ Topic = $topic } } else { $null })
        ConfirmedCauses = $causes
    }
}

function Get-MspkiGuiFixPills {
    # The two pills of a fix script: its risk level and its restart impact, each an icon and words (never colour alone). No tick and
    # no green on the risk pill (AUDIT-6B A6B-15): a Low rating carries the neutral "information" mark.
    param([Parameter(Mandatory = $true)]$View)
    $riskCode = $(switch ([string]$View.RiskLevel) { 'Low' { 0xE946 } default { 0xE7BA } })
    return @(
        (New-MspkiGuiPill -Text ([string]$View.RiskPill) -Tone ([string]$View.RiskTone) -Code $riskCode),
        (New-MspkiGuiPill -Text ([string]$View.RestartPill) -Tone ([string]$View.RestartTone) -Code $(if ([string]$View.RestartKind -eq 'Restart') { 0xE895 } else { 0xE738 }))
    )
}

function Get-MspkiGuiFixRetiredWords {
    <#
    .SYNOPSIS
    What the user of a removal script confirms as retired, as the view states it (the CA, or "the earlier installation of" a CA that
    runs today). With -Kind: the same words without the CA's name ("the CA", "the earlier installation of the CA").
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param($View, [switch]$Kind)
    $field = $(if ($Kind) { 'RetiredKind' } else { 'RetiredWhat' })
    $p = $(if ($null -ne $View) { $View.PSObject.Properties[$field] } else { $null })
    if ($null -ne $p -and ([string]$p.Value).Trim()) { return ([string]$p.Value).Trim() }
    if ($Kind) { return 'the CA' }
    $n = $(if ($null -ne $View -and $null -ne $View.PSObject.Properties['ConfirmName']) { ([string]$View.ConfirmName).Trim() } else { '' })
    if ($n) { return $n }
    return 'the CA'
}

function Get-MspkiGuiFixCard {
    <#
    .SYNOPSIS
    The fix card of a finding's details pane (GUI-DESIGN section 12.1). HasCard is false for a passing finding, a note without an
    offer and a finding without a diagnosis. IsScript: one or several fix scripts for causes this run confirmed, each a row that says
    first which cause it repairs and what the run observed, then its pills and its "Open" tag ("fix:<entry id>"). With several rows
    nothing is chosen for the user (owner decision D24). Otherwise a quiet line: a script under revision, a cause that was not
    confirmed, guided steps only, or nothing to repair, with why.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Finding, [AllowNull()]$State = $null,
        # D28 (FIX-7 V1-01): the finding comes from a results file opened from disk; nothing is offered (Get-MspkiFixScriptState -SavedReport).
        [switch]$SavedReport)
    $none =[pscustomobject][ordered]@{ HasCard = $false; State = 'None'; IsScript = $false; IsQuiet = $false; Heading = ''; Text = ''; HasText = $false; Why = ''; HasWhy = $false; Rows = @(); Glyph = $script:MspkiGuiFixGlyph; Say = '' }
    $s = $State
    if ($null -eq $s) { try { $s = Get-MspkiFixScriptState -Finding (Get-MspkiGuiFixProbe -Finding $Finding) -SavedReport:$SavedReport } catch { return $none } }
    # A state worked out for a live run is never shown with its scripts over a report opened from a file.
    if ($SavedReport -and $null -ne $s -and [bool]$s.HasScript) { try { $s = Get-MspkiFixScriptState -Finding (Get-MspkiGuiFixProbe -Finding $Finding) -SavedReport } catch { return $none } }
    if ($null -eq $s -or -not [bool]$s.HasCard) { return $none }
    $rows = @(foreach ($v in @($s.Views)) {
            $pills = @(Get-MspkiGuiFixPills -View $v)
            [pscustomobject][ordered]@{
                Id = [string]$v.Id; Title = [string]$v.Title; RiskPill = $pills[0]; RestartPill = $pills[1]
                Repairs = [string]$v.RepairsLine; Confirmed = [string]$v.ConfirmedLine
                IsRemoval = [bool]$v.IsRemoval; RemovalText = $(if ([bool]$v.IsRemoval) { 'Removal script: you confirm in words that {0} is retired before it can be copied.' -f (Get-MspkiGuiFixRetiredWords -View $v -Kind) } else { '' })
                Optional = [bool]$v.Optional; OptionalText = [string]$v.OptionalText
                Proven = [string]$v.ProvenText
                Left = $(if ([int]$v.LeftToFill -gt 0) { '{0} to fill' -f (Format-MspkiGuiCount -Count ([int]$v.LeftToFill) -Singular 'value') } else { '' }); HasLeft = ([int]$v.LeftToFill -gt 0)
                OpenTag = ('fix:' + [string]$v.Id); OpenText = $(if (@($s.Views).Count -gt 1) { 'Open' } else { 'Open fix script' })
                OpenName = ('Open the fix script that repairs this cause: {0} Script: {1}' -f [string]$v.CauseStatement, [string]$v.Title)
                Say = ((@([string]$v.RepairsLine, [string]$v.ConfirmedLine, [string]$v.OptionalText, [string]$v.Title, [string]$v.RiskPill, [string]$v.RestartPill, [string]$v.ProvenText) | Where-Object { $_ }) -join ' ')
            }
        })
    $isScript = ([string]$s.State -in @('One', 'Several'))
    return [pscustomobject][ordered]@{
        HasCard = $true; State = [string]$s.State; IsScript = $isScript; IsQuiet = (-not $isScript)
        Heading = [string]$s.Heading; Text = [string]$s.Text; HasText = [bool][string]$s.Text; Why = [string]$s.Why; HasWhy = [bool][string]$s.Why
        Rows = $rows; Glyph = $script:MspkiGuiFixGlyph
        Say = $(if ($isScript) { (@(([string]$s.Heading + '.'), [string]$s.Text, ((@($rows | ForEach-Object { $_.Repairs })) -join ' ')) | Where-Object { $_ }) -join ' ' } else { (@([string]$s.Heading, [string]$s.Why, [string]$s.Text) | Where-Object { $_ }) -join ' ' })
    }
}

function Get-MspkiGuiFixMap {
    <#
    .SYNOPSIS
    Which findings of a run are offered a fix script, by finding id (the value is the number of scripts): for the mark and the filter of
    the Findings page, the Overview and the palette. Only a finding whose run confirmed a cause (results.json "ConfirmedCauses") can
    have one; it is checked against the catalog as it is now. Ids stored by an earlier build ("FixScripts") are never trusted, and a
    results file written before causes were confirmed offers nothing.
    #>
    [CmdletBinding()]
    param([AllowEmptyCollection()][object[]]$Findings = @(), [switch]$SavedReport)
    $map = @{}
    # D28 (FIX-7 V1-01): a report opened from a file offers no script.
    if ($SavedReport) { return $map }
    $list = @($Findings | Where-Object { $null -ne $_ })
    $candidates = @($list | Where-Object { $null -ne $_.PSObject.Properties['ConfirmedCauses'] -and @($_.ConfirmedCauses).Count -gt 0 -and [string]$_.Status -notin @('Pass', 'NotApplicable') })
    foreach ($f in $candidates) {
        try {
            $n = @(Get-MspkiFixScriptView -Finding (Get-MspkiGuiFixProbe -Finding $f)).Count
            if ($n -gt 0) { $map[[string]$f.Id] = $n }
        }
        catch { $null = $_ }
    }
    return $map
}

function Get-MspkiGuiFixValueHelp {
    <#
    .SYNOPSIS
    GUI-7 W-12: the help line under one value of a fix script. A value that came from this finding is real, so the catalog's
    "for example <a made-up name>" is left out there (it read as a second, different value). Every other value keeps the whole text.
    Display only: the catalog and the copied script are not touched. Pure.
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][AllowNull()][string]$Description, [AllowEmptyString()][string]$Kind = '')
    if ([string]::IsNullOrEmpty($Description)) { return '' }
    if ($Kind -ne 'Finding') { return $Description }
    $o = [System.Text.RegularExpressions.RegexOptions]::Singleline
    $t = [regex]::Replace($Description, '\s*\(for example[^)]*\)', '', $o)
    $t = [regex]::Replace($t, ',?\s+for example\s+.*?(?=\.(?:\s+[A-Z]|\s*$))', '', $o)
    return $t.Trim()
}

function Get-MspkiGuiFixSheet {
    <#
    .SYNOPSIS
    Everything the fix-script screen shows for one finding and one catalog entry (GUI-DESIGN section 12.3), or $null when that entry
    is not offered on the finding. When several scripts are offered and none is named, $null: the user chooses from the card's list,
    the product never picks "the first" (owner decision D24). The model's view plus the window's pills, the finding line and the names
    for screen readers.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Finding, [string]$EntryId = '', [string]$FindingTitle = '',
        # The views of this finding when they were already worked out (the window's background job); without them they are worked out here.
        [AllowNull()][object[]]$Views = $null,
        # What the user typed into the confirmation box of a removal script (owner decision D25). Until it is the name of the CA, the
        # sheet does not HOLD the script, the copy text or the command line: there is nothing to copy or save by any path.
        [AllowEmptyString()][string]$Typed = '',
        # D28 (FIX-7 V1-01): the finding comes from a results file opened from disk: there is no sheet, whatever views are passed.
        [switch]$SavedReport)
    if ($SavedReport) { return $null }
    # (PowerShell names ignore case: the list has its own name, not the parameter's.)
    $list = @()
    if ($null -ne $Views) { $list = @($Views | Where-Object { $null -ne $_ }) }
    else { try { $list = @(Get-MspkiFixScriptView -Finding (Get-MspkiGuiFixProbe -Finding $Finding)) } catch { return $null } }
    if ($list.Count -eq 0) { return $null }
    $v = $null
    if ($EntryId) { $v = @($list | Where-Object { [string]$_.Id -eq $EntryId })[0] }
    elseif ($list.Count -eq 1) { $v = $list[0] }
    if ($null -eq $v) { return $null }
    $pills = @(Get-MspkiGuiFixPills -View $v)
    $title = $(if ($FindingTitle) { $FindingTitle } else { [string]$Finding.Message })
    $h = [ordered]@{}
    foreach ($p in $v.PSObject.Properties) { $h[$p.Name] = $p.Value }
    $h.Kind = 'FixSheet'
    # GUI-7 W-04 (VERIFY-1 V1-27): no internal id in the header. Both ids stand in one quiet line at the foot of the sheet, for support.
    $h.Head = 'Fix script'
    $h.ForFinding = 'For the finding: {0}' -f $title
    $h.SupportLine = 'Reference for support: script {0}, finding {1}.' -f [string]$v.Id, [string]$v.FindingId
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
            # GUI-7 W-12: under a value that came from this finding, the catalog's "for example <a made-up name>" is left out.
            $o.Help = Get-MspkiGuiFixValueHelp -Description ([string]$p.Description) -Kind ([string]$p.Kind)
            $o.Say = ('{0}: {1}. {2}. {3}' -f [string]$p.Name, [string]$p.Shown, [string]$p.KindText, [string]$o.Help)
            [pscustomobject]$o
        })
    $h.LeftPill = $(if ([int]$v.LeftToFill -gt 0) { New-MspkiGuiPill -Text ('{0} left to fill' -f (Format-MspkiGuiCount -Count ([int]$v.LeftToFill) -Singular 'value')) -Tone Warn -Code 0xE7BA } else { New-MspkiGuiPill -Text 'Nothing to fill' -Tone Good -Code 0xE73E })
    $h.ScriptLabel = 'The script ({0}, {1})' -f [string]$v.ScriptName, (Format-MspkiGuiCount -Count ([int]$v.ScriptLines) -Singular 'line')
    $h.ProofPill = New-MspkiGuiPill -Text ([string]$v.ProvenText) -Tone Info -Code 0xE73E
    $h.HasOptional = [bool]$v.Optional
    # A removal script: locked until the user types the CA's name (Test-MspkiGuiFixConfirm); a repair script is never locked.
    $h.NeedsConfirm = [bool]$v.IsRemoval
    $h.Confirmed = (Test-MspkiGuiFixConfirm -View $v -Typed $Typed)
    $h.ConfirmBoxName = $(if ([bool]$v.IsRemoval) { 'Name of the CA. Type {0} to confirm that {1} is retired.' -f [string]$v.ConfirmName, (Get-MspkiGuiFixRetiredWords -View $v) } else { '' })
    $h.Locked = ([bool]$v.IsRemoval -and -not $h.Confirmed)
    $h.CanCopy = (-not $h.Locked)
    # Said under the cause on every sheet: the offer rests on the run's evidence, and the guided steps are the way to check it.
    $h.CauseNote = 'A script is offered only for a cause that the run itself confirmed. If the evidence above does not match what you see, follow the guided steps of the finding before you change anything.'
    # The mark under the confirmation box: what is missing, in words (never colour alone).
    $h.ConfirmMark = [pscustomobject]@{ Glyph = ''; Tone = 'Neutral'; Text = '' }
    if ([bool]$v.IsRemoval) {
        if ($h.Confirmed) { $h.ConfirmMark = [pscustomobject]@{ Glyph = [string][char]0xE73E; Tone = 'Good'; Text = (Get-MspkiGuiFixDoneText -What Confirmed -View $v) } }
        elseif ($Typed.Trim()) { $h.ConfirmMark = [pscustomobject]@{ Glyph = [string][char]0xE7BA; Tone = 'Warn'; Text = 'That is not the name of the CA. Copy and Save are off.' } }
        else { $h.ConfirmMark = [pscustomobject]@{ Glyph = [string][char]0xE7BA; Tone = 'Warn'; Text = 'Not confirmed yet. Copy and Save are off.' } }
    }
    $h.LockedText = ''
    if ($h.Locked) {
        # Withheld, not hidden: the locked sheet carries no script text at all.
        $h.Script = ''; $h.CopyScript = ''; $h.Command = ''
        $h.LockedText = 'The script is shown, and can be copied or saved, after you type the name of the CA above. Until then this screen holds no script text.'
    }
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
    # D28 (FIX-7 V1-01): scripts only for a check run live in this window. The window says so with Live = $true; any other request
    # (a results file opened from disk, or a request that does not say) is a saved report and offers nothing.
    $saved = -not ($Request.Options -is [hashtable] -and $Request.Options.ContainsKey('Live') -and $Request.Options['Live'] -is [bool] -and [bool]$Request.Options['Live'])
    try {
        foreach ($f in @($Request.Options.Findings | Where-Object { $null -ne $_ })) {
            if ([string]$f.Status -in @('Pass', 'NotApplicable')) { continue }
            $s = $null
            try { $s = Get-MspkiFixScriptState -Finding (Get-MspkiGuiFixProbe -Finding $f) -SavedReport:$saved } catch { $s = $null }
            if ($null -eq $s -or -not [bool]$s.HasCard) { continue }
            $states[[string]$f.Id] = $s
            if ([int]$s.Count -gt 0) { $map[[string]$f.Id] = [int]$s.Count }
        }
    }
    catch { $err = [string]$_.Exception.Message }
    return [pscustomobject]@{ Kind = 'Fix'; Gen = $Request.Gen; States = $states; Map = $map; Error = $err; Ms = [int]$sw.ElapsedMilliseconds; SavedReport = $saved }
}

function Get-MspkiGuiFixPaletteItem {
    <#
    .SYNOPSIS
    The command palette's entries for the findings that are offered a fix script: "Fix script: <finding>", which opens the fix-script screen
    on that finding ("fix:<finding id>"). They rank before the plain entry of the same finding. Pure.
    #>
    [CmdletBinding()]
    param($Rows = @(), [hashtable]$Map = @{})
    $list = New-Object 'System.Collections.Generic.List[object]'
    foreach ($r in @($Rows)) {
        if ($null -eq $r -or -not $Map.ContainsKey([string]$r.Id)) { continue }
        $title = [string]$r.Title; if (-not $title) { $title = [string]$r.Message }
        $several = ([int]$Map[[string]$r.Id] -gt 1)
        $detail = $(if ($several) { '{0} fix scripts for causes this run confirmed, finding {1}{2}choose by the cause each repairs' -f [int]$Map[[string]$r.Id], [string]$r.Id, (' ' + [string][char]0x00B7 + ' ') }
            else { 'Fix script for a cause this run confirmed, finding {0}{1}read it, copy it or save it' -f [string]$r.Id, (' ' + [string][char]0x00B7 + ' ') })
        $list.Add((New-MspkiGuiPaletteEntry -Kind Finding -Title ('Fix script: {0}' -f $title) -Detail $detail -Glyph $script:MspkiGuiFixGlyph -Action ('fix:' + [string]$r.Id) -Extra ('fix script repair remediation remedy copy proven confirmed cause ' + [string]$r.SearchText) -Seq (90000 - [int]$r.StatusRank) -Boost 2))
    }
    # (Each entry on its own: the caller adds them one by one to the palette's index. Boost 2: for the same words the finding itself
    # comes before its fix script; "fix script" in the query brings these entries up by their title.)
    return $list.ToArray()
}

function Get-MspkiGuiFixSummaryText {
    # The Overview's line under "What to do next": how many findings of the run are offered a fix script (a cause this run confirmed,
    # an entry that is offerable). Nothing else is counted. Pure.
    param([int]$Count = 0)
    if ($Count -le 0) { return '' }
    if ($Count -eq 1) { return '1 finding has a fix script for a cause this run confirmed.' }
    return ('{0} findings have a fix script for a cause this run confirmed.' -f $Count)
}

function Get-MspkiGuiFixConfirmEnter {
    <#
    .SYNOPSIS
    FIX-6 D5: what Enter in the removal confirmation box does. Unlocked (the CA's name is right): move the keyboard to "Copy script".
    Locked: stay in the box, and the foot says what is missing. Pure.
    #>
    [CmdletBinding()]
    param([bool]$Locked = $true)
    if (-not $Locked) { return [pscustomobject]@{ Target = 'Copy'; Text = '' } }
    return [pscustomobject]@{ Target = ''; Text = 'Type the name of the CA exactly as shown above it; Copy and Save work once it matches.' }
}

function Test-MspkiGuiFixConfirm {
    <#
    .SYNOPSIS
    Whether what the user typed confirms, in words, that the CA of a removal script is retired (owner decision D25): the typed text,
    without surrounding spaces, equals the CA's name (letter case ignored). A repair script needs no confirmation. Pure.
    #>
    [CmdletBinding()]
    param([AllowNull()]$View, [AllowEmptyString()][string]$Typed = '')
    if ($null -eq $View) { return $false }
    if (-not [bool]$View.IsRemoval) { return $true }
    $name = ([string]$View.ConfirmName).Trim()
    if (-not $name) { return $false }
    return [string]::Equals($Typed.Trim(), $name, [System.StringComparison]::OrdinalIgnoreCase)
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
    param([ValidateSet('Script', 'Verify', 'Undo', 'Command', 'Saved', 'NotCopied', 'NotSaved', 'NeedsConfirm', 'Confirmed')][string]$What, [AllowNull()]$View = $null, [string]$Path = '', [string]$Reason = '')
    $left = ''
    if ($null -ne $View -and [int]$View.LeftToFill -gt 0) { $left = ' {0} still to fill.' -f $(if ([int]$View.LeftToFill -eq 1) { '1 value is' } else { '{0} values are' -f [int]$View.LeftToFill }) }
    switch ($What) {
        'Script' { return ('Copied the script ({0}).{1}' -f (Format-MspkiGuiCount -Count ([int]$View.ScriptLines) -Singular 'line'), $left) }
        'Verify' { return 'Copied the verify steps.' }
        'Undo' { return 'Copied the undo steps.' }
        'Command' { return ('Copied the command line.{0}' -f $left) }
        'Saved' { return ('Saved to {0}. It was not opened and not run.{1}' -f $Path, $left) }
        'NotCopied' { return 'Not copied: the clipboard is in use by another program. Try again.' }
        'NeedsConfirm' { return ('Nothing was copied or saved. This is a removal script: first type the name of the CA ({0}) in the box that confirms the retirement.' -f [string]$View.ConfirmName) }
        'Confirmed' { return ('You confirmed that {0} is retired. Copy and Save now work.' -f (Get-MspkiGuiFixRetiredWords -View $View)) }
        default { return ('Not saved: {0}' -f $Reason) }
    }
}
