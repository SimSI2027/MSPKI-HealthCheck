# The "Plan a migration" page and the Migration view of the Discovery map (MIG-GUI; design: docs/MIG-GUI.md and docs/MIGRATION-DESIGN.md).
# This file is the view model. It is PURE: it turns a plan the engine built (New-MspkiMigrationPlan) into what the window shows, and it
# computes nothing again: every verdict, word, step and date is the engine's. The one function that reaches the engine is
# Invoke-MspkiGuiMigrationJob, which runs in the window's background worker (the list of servers, a plan, an import, a comparison, the
# export). The planner plans and never acts: nothing here runs a command, and nothing here changes the PKI score or the exit code.

# Evidence states and rule results: one tone and one icon each (docs/GUI-DESIGN.md section 8). The word is always shown with the icon.
$script:MspkiGuiMigEvidenceLook = @{
    Confirmed = @('Good', 0xE73E); Inferred = @('Neutral', 0xE897); Unresolved = @('Neutral', 0xE9CE); Inaccessible = @('Admin', 0xE72E); NotApplicable = @('Neutral', 0xE738)
}
$script:MspkiGuiMigResultLook = @{
    Blocker = @('Bad', 0xE733); Prerequisite = @('Info', 0xE762); Risk = @('Warn', 0xE7BA); NotKnown = @('Neutral', 0xE9CE); Info = @('Info', 0xE946); NotApplicable = @('Neutral', 0xE738)
}
$script:MspkiGuiMigVerdictLook = @{
    Ready = @('Good', 0xE73E); ReadyWithPrerequisites = @('Info', 0xE762); NotEnoughEvidence = @('Admin', 0xE72E); Blocked = @('Bad', 0xE733)
}
$script:MspkiGuiMigCompareGlyph = @{
    Same = 0xE73E; Answering = 0xE73E; Fixed = 0xE73E; Current = 0xE73E; Moved = 0xE8AB; Changed = 0xE8AB; New = 0xE710; StoppedAnswering = 0xE711; StillFailing = 0xE711
    NotCurrent = 0xE711; Leftover = 0xE7BA; Disappeared = 0xE738; NotKnown = 0xE9CE
}
# Objects of the Migration view: one icon per kind (no status).
$script:MspkiGuiMigKindGlyph = @{ Server = 0xE977; CA = 0xEB95; Key = 0xE8D7; Database = 0xE8F1; Role = 0xE968; Address = 0xE774; Alias = 0xE71B; Template = 0xE8A5; Consumers = 0xE716 }
# The looks an object of the Migration view can have in one of the three states, each with its icon and its word (shape and word, then colour).
$script:MspkiGuiMigLook = @{
    Active = @(0, ''); Planned = @(0xE710, 'Not built yet'); Building = @(0xE90F, 'Being set up'); Stopped = @(0xE769, 'Stopped'); Off = @(0xEA3A, 'Switched off')
    Moving = @(0xE72A, 'Moves now'); Waiting = @(0xE769, 'Waits'); Coexist = @(0xE823, 'Must keep answering'); Check = @(0xE762, 'Check by hand')
}
$script:MspkiGuiMigStateTitle = [ordered]@{ Now = 'Now'; During = 'During cutover'; After = 'After' }
# A value the reader must fill in before a command can be run: <UNRESOLVED: ...>, <NEW SERVER>, <BACKUP FOLDER>, <alias> and the like.
$script:MspkiGuiMigFillPattern = '<[A-Za-z][^<>\r\n|;]{1,90}>'
# The order of the Windows Server releases, oldest first (a release is "behind" by its distance from the newest one that is released).
$script:MspkiGuiMigReleases = @(2003, 2008, 2012, 2016, 2019, 2022, 2025)

function Get-MspkiGuiMigrationProp {
    # Null-safe read of a property, for a plan built live or read back from results.json.
    param($Object, [string]$Name)
    if ($null -eq $Object) { return $null }
    if ($Object -is [System.Collections.IDictionary]) { if ($Object.Contains($Name)) { return $Object[$Name] }; return $null }
    $p = $Object.PSObject.Properties[$Name]
    if ($null -eq $p) { return $null }
    return $p.Value
}

function Get-MspkiGuiMigrationWord {
    <#
    .SYNOPSIS
    The plain words for one code of a plan, from the engine's own table (Migration.psd1, Words), handed over by the background job.
    A code the table does not hold comes back as it is.
    #>
    [CmdletBinding()]
    param([AllowNull()]$Words, [Parameter(Mandatory = $true)][string]$Kind, [AllowEmptyString()][AllowNull()][string]$Value)
    if (-not $Value) { return '' }
    $t = Get-MspkiGuiMigrationProp $Words $Kind
    $w = Get-MspkiGuiMigrationProp $t $Value
    if ($w) { return [string]$w }
    return $Value
}

function Get-MspkiGuiMigrationAllReadText {
    # LAB-9: nothing failed to be read; steps can still have a value that no read of this run gives (another server's, or one only a person knows).
    param([int]$FillCount = 0)
    $t = 'All the planned reads of this server worked.'
    if ($FillCount -gt 0) { $t += ' {0} still {1} a value that this run could not find: {2} marked in the runbook.' -f (Format-MspkiGuiCount -Count $FillCount -Singular 'step'), $(if ($FillCount -eq 1) { 'has' } else { 'have' }), $(if ($FillCount -eq 1) { 'it is' } else { 'each is' }) }
    return $t
}

function Get-MspkiGuiMigrationPill {
    # A word with its tone and icon: -Kind Evidence, Result or Verdict.
    param([AllowNull()]$Words, [ValidateSet('Evidence', 'Result', 'Verdict')][string]$Kind, [AllowEmptyString()][string]$Value)
    $table = switch ($Kind) { 'Evidence' { $script:MspkiGuiMigEvidenceLook } 'Result' { $script:MspkiGuiMigResultLook } default { $script:MspkiGuiMigVerdictLook } }
    $look = $(if ($Value -and $table.ContainsKey($Value)) { $table[$Value] } else { @('Neutral', 0xE9CE) })
    return (New-MspkiGuiPill -Text (Get-MspkiGuiMigrationWord -Words $Words -Kind $Kind -Value $Value) -Tone ([string]$look[0]) -Code ([int]$look[1]))
}

function Format-MspkiGuiMigrationDate {
    # "2026-12-23T19:51:11Z" as "23 Dec 2026, 19:51 UTC"; a text that is no date comes back as it is.
    param([AllowNull()]$Value)
    if ($null -eq $Value -or [string]$Value -eq '') { return '' }
    $d = [datetime]::MinValue
    if ($Value -is [datetime]) { $d = ([datetime]$Value).ToUniversalTime() }
    elseif (-not [datetime]::TryParse([string]$Value, [Globalization.CultureInfo]::InvariantCulture, ([Globalization.DateTimeStyles]::AdjustToUniversal -bor [Globalization.DateTimeStyles]::AssumeUniversal), [ref]$d)) { return [string]$Value }
    return ($d.ToString('d MMM yyyy, HH:mm', [Globalization.CultureInfo]::InvariantCulture) + ' UTC')
}

function Get-MspkiGuiMigrationReason {
    <#
    .SYNOPSIS
    The reasons to move a server that the run itself read, as plain sentences: an older Windows release (from the server's computer
    account in the directory), a preview build (read on the CA host), several jobs on one server. Nothing is guessed: without the
    evidence there is no reason. Pure.
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][string]$OperatingSystem = '', [AllowEmptyString()][string]$PlatformText = '', [string[]]$RoleWords = @())
    $out = New-Object System.Collections.ArrayList
    if ($PlatformText -match '\(preview\)') {
        $b = $(if ($PlatformText -match 'build ([\d.]+)') { ' (build ' + $Matches[1] + ')' } else { '' })
        [void]$out.Add(('Runs a preview build of Windows Server{0}: a preview is for testing, not for production.' -f $b))
    }
    if ($OperatingSystem -match 'Windows Server (\d{4})( R2)?') {
        $year = [int]$Matches[1]; $name = 'Windows Server ' + $Matches[1] + $Matches[2]
        $rel = $script:MspkiGuiMigReleases
        $at = [array]::IndexOf($rel, $year)
        $behind = $(if ($at -ge 0) { ($rel.Count - 1) - $at } else { 0 })
        if ($behind -ge 2) {
            $n = @{ 2 = 'two'; 3 = 'three'; 4 = 'four'; 5 = 'five'; 6 = 'six' }[$behind]
            [void]$out.Add(('Runs {0}: {1}{2} releases behind Windows Server {3}.' -f $name, $(if ($year -le 2012) { 'at least ' } else { '' }), $n, $rel[-1]))
        }
    }
    $jobs = @($RoleWords | Where-Object { $_ })
    if ($jobs.Count -ge 2) { [void]$out.Add(('Does {0} jobs ({1}): a move is a good moment to give each its own server.' -f $jobs.Count, ($jobs -join ', '))) }
    return @($out)
}

function Get-MspkiGuiMigrationServer {
    <#
    .SYNOPSIS
    The PKI servers a plan can be made for, as the cards of step 1: name, what it is, its CAs, its roles in plain words, its Windows
    version when the directory names it, and a reason to move it only when the run read one.
    #>
    [CmdletBinding()]
    param($Candidates = @(), [AllowNull()]$Inventory = $null, [AllowNull()]$Words = $null)
    $qr = Get-MspkiGuiMigrationProp $Inventory 'QuantumReadiness'
    $osOf = @{}
    foreach ($r in @(Get-MspkiGuiMigrationProp $qr 'RelyingParties')) { if ($null -ne $r -and [bool](Get-MspkiGuiMigrationProp $r 'Found')) { $osOf[([string]$r.HostName).ToLowerInvariant()] = $r } }
    $platOf = @{}
    foreach ($p in @(Get-MspkiGuiMigrationProp $qr 'Platforms')) { if ($null -ne $p -and [string](Get-MspkiGuiMigrationProp $p 'Host')) { $platOf[([string]$p.Host).ToLowerInvariant()] = [string](Get-MspkiGuiMigrationProp $p 'Text') } }
    return @(foreach ($c in @($Candidates)) {
            if ($null -eq $c) { continue }
            $h = ([string]$c.Host).ToLowerInvariant()
            $cas = @($c.CAs | Where-Object { $_ })
            $roles = @($c.Roles | Where-Object { $_ } | ForEach-Object { Get-MspkiGuiMigrationWord -Words $Words -Kind Role -Value ([string]$_) })
            $offline = ([string]$c.Kind -eq 'OfflineRoot')
            $kind = $(if ($offline) { 'Offline root CA' } elseif ($cas.Count -gt 0) { 'CA server' } else { 'Server without a CA' })
            $os = ''
            if ($h -and $osOf.ContainsKey($h)) { $os = ('{0} {1}' -f [string]$osOf[$h].OperatingSystem, [string]$osOf[$h].Version).Trim() }
            $reasons = @(Get-MspkiGuiMigrationReason -OperatingSystem $os -PlatformText $(if ($h -and $platOf.ContainsKey($h)) { $platOf[$h] } else { '' }) -RoleWords $roles)
            $caText = $(if ($offline) { 'No host name in the directory: it is chosen by its CA name.' } elseif ($cas.Count -eq 1) { 'CA: ' + $cas[0] } elseif ($cas.Count -gt 1) { 'CAs: ' + ($cas -join ', ') } else { '' })
            $aka = @($c.AlsoKnownAs | Where-Object { $_ })
            $say = @($kind, [string]$c.Name, $caText, $(if ($roles.Count) { 'Roles: ' + ($roles -join ', ') } else { '' }), $(if ($os) { 'Windows: ' + $os } else { '' }), $(if ($reasons.Count) { 'A reason to move it: ' + ($reasons -join ' ') } else { '' })) | Where-Object { $_ }
            [pscustomobject][ordered]@{
                Id = [string]$c.Id; Name = [string]$c.Name; KindText = $kind; IsOfflineRoot = $offline
                Glyph = [string][char]$(if ($cas.Count -gt 0 -or $offline) { 0xEB95 } else { 0xE968 })
                CaText = $caText; HasCaText = [bool]$caText
                Roles = @($roles); RolesText = ($roles -join ', '); HasRoles = ($roles.Count -gt 0)
                OsText = $(if ($os) { $os + ' (from its computer account in the directory)' } else { '' }); HasOs = [bool]$os
                AlsoText = $(if ($aka.Count) { 'Also answers as ' + ($aka -join ', ') } else { '' }); HasAlso = ($aka.Count -gt 0)
                Reasons = @($reasons); HasReasons = ($reasons.Count -gt 0)
                AutomationName = ($say -join '. ')
            }
        })
}

function Split-MspkiGuiMigrationText {
    <#
    .SYNOPSIS
    A text of a runbook step in parts: plain text, and the values the reader must fill in (<UNRESOLVED: ...>, <NEW SERVER>, <BACKUP
    FOLDER>), so the window can make them stand out. Returns { Text; Fill } in order; joined, the parts are the text again.
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][AllowNull()][string]$Text)
    if (-not $Text) { return @() }
    $out = New-Object System.Collections.ArrayList
    $at = 0
    foreach ($m in [regex]::Matches($Text, $script:MspkiGuiMigFillPattern)) {
        if ($m.Index -gt $at) { [void]$out.Add([pscustomobject]@{ Text = $Text.Substring($at, $m.Index - $at); Fill = $false }) }
        [void]$out.Add([pscustomobject]@{ Text = $m.Value; Fill = $true })
        $at = $m.Index + $m.Length
    }
    if ($at -lt $Text.Length) { [void]$out.Add([pscustomobject]@{ Text = $Text.Substring($at); Fill = $false }) }
    return @($out)
}

function Get-MspkiGuiMigrationStepText {
    <#
    .SYNOPSIS
    One runbook step as plain text, for "Copy step": what, where, as whom, the rights, why, the command, the expected result, the
    check and the way back. One step only: the window never joins steps into a script.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Step, [int]$Total = 0)
    $nl = [Environment]::NewLine
    $lines = New-Object System.Collections.ArrayList
    [void]$lines.Add(('Step {0}{1} ({2}), phase: {3}' -f $Step.Number, $(if ($Total -gt 0) { ' of ' + $Total } else { '' }), $Step.Id, $Step.PhaseTitle))
    [void]$lines.Add('What: ' + [string]$Step.What)
    [void]$lines.Add('Where: ' + [string]$Step.Machine)
    [void]$lines.Add('As: ' + [string]$Step.AccountText)
    foreach ($r in @($Step.Rights)) { [void]$lines.Add(('Right: {0} on {1}. {2}' -f $r.Right, $r.Where, $r.Least)) }
    [void]$lines.Add('Why: ' + [string]$Step.Why)
    if ($Step.HasCommand) { [void]$lines.Add('Command (read it, then run it yourself):'); [void]$lines.Add([string]$Step.Command) }
    else { [void]$lines.Add([string]$Step.NoCommand) }
    [void]$lines.Add('Expected result: ' + [string]$Step.Expected)
    [void]$lines.Add('How to check: ' + [string]$Step.Check)
    [void]$lines.Add('Way back: ' + [string]$Step.Rollback)
    return (@($lines) -join $nl)
}

function Get-MspkiGuiMigrationEvidenceView {
    <#
    .SYNOPSIS
    The offline-root import as the page shows it: its label (computer, date, age, stale, read-only), a refusal with the engine's own
    sentence and next step, and, for an accepted file, the engine's sentence about forged files, word for word. Takes the result of
    the import itself or the summary a plan keeps.
    #>
    [CmdletBinding()]
    param([AllowNull()]$Evidence)
    if ($null -eq $Evidence) { return [pscustomobject][ordered]@{ Shown = $false; State = ''; Accepted = $false; Title = ''; Label = ''; HasLabel = $false; Reason = ''; HasReason = $false; Note = ''; HasNote = $false; Limit = ''; HasLimit = $false; Next = ''; Tone = 'Neutral'; Glyph = ''; File = ''; Stale = $false; Say = '' } }
    $state = [string](Get-MspkiGuiMigrationProp $Evidence 'State')
    $accepted = ($state -eq 'Accepted')
    $stale = [bool](Get-MspkiGuiMigrationProp $Evidence 'Stale')
    $label = [string](Get-MspkiGuiMigrationProp $Evidence 'Label')
    $reason = [string](Get-MspkiGuiMigrationProp $Evidence 'Reason')
    $note = [string](Get-MspkiGuiMigrationProp $Evidence 'Note')
    $limit = $(if ($accepted) { [string](Get-MspkiGuiMigrationProp $Evidence 'Limit') } else { '' })
    $title = $(if ($accepted -and $stale) { 'File accepted, but it is stale' } elseif ($accepted) { 'File accepted' } elseif ($state -eq 'Foreign') { 'File refused: it does not fit this run' } else { 'File refused: it could not be read' })
    $tone = $(if ($accepted -and -not $stale) { 'Good' } elseif ($accepted) { 'Warn' } else { 'Admin' })
    $code = $(if ($accepted -and -not $stale) { 0xE73E } elseif ($accepted) { 0xE823 } else { 0xE9CE })
    # The plan's own summary of a file it used already says what was taken from it; a fresh import says what to do next.
    $next = $(if ($note) { '' } else { Get-MspkiGuiMigrationImportNext -Evidence $Evidence })
    return [pscustomobject][ordered]@{
        Shown = $true; State = $state; Accepted = $accepted; Title = $title; Label = $label; HasLabel = [bool]$label
        Reason = $reason; HasReason = ([bool]$reason -and $reason -ne $label); Note = $note; HasNote = [bool]$note
        Limit = $limit; HasLimit = [bool]$limit; Next = $next; Tone = $tone; Glyph = [string][char]$code
        File = [string](Get-MspkiGuiMigrationProp $Evidence 'File'); Stale = $stale
        Say = ((@($title, $label, $reason, $note, $next, $limit) | Where-Object { $_ } | Select-Object -Unique) -join ' ')
    }
}

function Get-MspkiGuiMigrationLinkState {
    <#
    .SYNOPSIS
    How a link of the Migration view is drawn in each of the three states: Hidden, Plain, Leaving (it lets go at the cutover), Arriving
    (it is being made), Waiting (paused during the cutover) or Coexist (kept for a time after the move). From the link's own type and the
    engine's "during" text; -ToTarget for the half of a link that the engine says "moves to the target".
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$Type, [AllowEmptyString()][string]$To = '', [AllowEmptyString()][string]$During = '', [switch]$ToTarget)
    $s = @('Plain', 'Plain', 'Plain')
    if ($ToTarget) { $s = @('Hidden', 'Arriving', 'Plain') }
    elseif ($Type -in @('coexistencePublishedBy', 'coexistenceServedBy')) { $s = @('Hidden', 'Coexist', 'Coexist') }
    elseif ($Type -eq 'hostedOn' -and $To -eq 'mig:target') { $s = @('Hidden', 'Arriving', 'Plain') }
    elseif ($Type -eq 'hostedOn') { $s = @('Plain', 'Leaving', 'Hidden') }
    elseif ($Type -eq 'servedBy') { $s = @('Plain', 'Leaving', 'Hidden') }
    elseif ($During -eq 'moves to the target') { $s = @('Plain', 'Leaving', 'Hidden') }
    elseif ($Type -eq 'enrollsThrough') { $s = @('Plain', 'Waiting', 'Plain') }
    return [pscustomobject][ordered]@{ Now = $s[0]; During = $s[1]; After = $s[2] }
}

function Get-MspkiGuiMigrationNodeLook {
    <#
    .SYNOPSIS
    The look of an object of the Migration view in each of the three states (Active, Planned, Building, Stopped, Off, Moving, Waiting,
    Coexist, Check), from what the object is. An object never changes its place: its look and its sentence change.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$Id, [Parameter(Mandatory = $true)][string]$Kind, [bool]$Coexists = $false, [bool]$Moves = $false)
    $s = @('Active', 'Active', 'Active')
    if ($Id -eq 'mig:target') { $s = @('Planned', 'Building', 'Active') }
    elseif ($Kind -eq 'Server') { $s = @('Active', 'Stopped', 'Off') }
    elseif ($Kind -eq 'Consumers') { $s = @('Check', 'Check', 'Check') }
    elseif ($Coexists) { $s = @('Active', 'Coexist', 'Coexist') }
    elseif ($Kind -in @('CA', 'Key', 'Database', 'Alias') -or ($Kind -eq 'Role' -and $Moves)) { $s = @('Active', 'Moving', 'Active') }
    elseif ($Kind -in @('Role', 'Template')) { $s = @('Active', 'Waiting', 'Active') }
    return [pscustomobject][ordered]@{ Now = $s[0]; During = $s[1]; After = $s[2] }
}

function Get-MspkiGuiMigrationMap {
    <#
    .SYNOPSIS
    The Migration view of the Discovery map, ready to draw: the engine's own objects and links (Plans[].View) at the engine's own
    places (a column per kind, rows by sorted id; empty columns close up), with the look and the sentence of each object and the state
    of each link for Now, During cutover and After. Deterministic; nothing moves between the states.
    #>
    [CmdletBinding()]
    param([AllowNull()]$View, [AllowNull()]$Words = $null)
    $nw = 224.0; $nh = 100.0; $dx = 264.0; $dy = 122.0; $left = 28.0; $top = 48.0
    $nodesIn = @(Get-MspkiGuiMigrationProp $View 'Nodes' | Where-Object { $null -ne $_ })
    $edgesIn = @(Get-MspkiGuiMigrationProp $View 'Edges' | Where-Object { $null -ne $_ })
    if ($nodesIn.Count -eq 0) { return [pscustomobject][ordered]@{ Empty = $true; Width = 0.0; Height = 0.0; Nodes = @(); Links = @(); Captions = @(); Sequence = @(); Coexistence = @() } }
    # The engine's columns (X in steps of 280) and rows (Y in steps of 84); columns without an object close up.
    $colOf = @{}; foreach ($n in $nodesIn) { $colOf[[int][math]::Round([double]$n.X / 280.0)] = $true }
    $colIndex = @{}; $i = 0; foreach ($c in @($colOf.Keys | Sort-Object)) { $colIndex[$c] = $i; $i++ }
    $capText = @{ 0 = 'Servers'; 1 = 'The CA and what it holds'; 2 = 'Addresses'; 3 = 'Aliases'; 4 = 'Templates and consumers' }
    $captions = @(foreach ($c in @($colOf.Keys | Sort-Object)) { [pscustomobject]@{ Text = [string]$capText[$c]; X = $left + $colIndex[$c] * $dx; Y = 12.0; Width = $nw } })
    $moves = @{}; $hasTwin = @{}
    foreach ($e in $edgesIn) { if ([string]$e.Type -eq 'hostedOn') { $moves[[string]$e.From] = $true } }
    $inv = [Globalization.CultureInfo]::InvariantCulture
    $pos = @{}
    $nodes = @(foreach ($n in $nodesIn) {
            $col = $colIndex[[int][math]::Round([double]$n.X / 280.0)]; $row = [int][math]::Round([double]$n.Y / 84.0)
            $x = $left + $col * $dx; $y = $top + $row * $dy
            $pos[[string]$n.Id] = @{ X = $x; Y = $y; Col = $col }
            $kind = [string]$n.Kind
            $cx = Get-MspkiGuiMigrationProp $n 'Coexistence'
            $look = Get-MspkiGuiMigrationNodeLook -Id ([string]$n.Id) -Kind $kind -Coexists ($null -ne $cx) -Moves ([bool]$moves[[string]$n.Id])
            $ev = [string]$n.Evidence
            $evLook = $(if ($script:MspkiGuiMigEvidenceLook.ContainsKey($ev)) { $script:MspkiGuiMigEvidenceLook[$ev] } else { @('Neutral', 0xE9CE) })
            $badge = Get-MspkiGuiMigrationProp $n 'Badge'
            $hasBadge = ($null -ne $badge -and [string]$badge -ne '')
            $states = Get-MspkiGuiMigrationProp $n 'States'
            $kindText = Get-MspkiGuiMigrationWord -Words $Words -Kind Node -Value $kind
            $evText = Get-MspkiGuiMigrationWord -Words $Words -Kind Evidence -Value $ev
            [pscustomobject][ordered]@{
                Id = [string]$n.Id; Kind = $kind; KindText = $kindText; Label = [string]$n.Label; Glyph = [string][char][int]$script:MspkiGuiMigKindGlyph[$kind]
                X = $x; Y = $y; Width = $nw; Height = $nh
                Evidence = $ev; EvidenceText = $evText; EvidenceTone = [string]$evLook[0]; EvidenceGlyph = [string][char][int]$evLook[1]
                Badge = $(if ($hasBadge) { [string]$badge } else { '' }); HasBadge = $hasBadge; Blocker = [bool]$n.Blocker
                Coexists = ($null -ne $cx); Coexistence = $cx
                Text = [pscustomobject][ordered]@{ Now = [string](Get-MspkiGuiMigrationProp $states 'Now'); During = [string](Get-MspkiGuiMigrationProp $states 'During'); After = [string](Get-MspkiGuiMigrationProp $states 'After') }
                Look = $look
                Rules = @(Get-MspkiGuiMigrationProp $n 'Rules' | Where-Object { $_ }); Steps = @(Get-MspkiGuiMigrationProp $n 'Steps' | Where-Object { $null -ne $_ } | ForEach-Object { [int]$_ })
                EvidenceLines = @(Get-MspkiGuiMigrationProp $n 'EvidenceLines' | Where-Object { $_ })
            }
        })
    $byId = @{}; foreach ($n in $nodes) { $byId[$n.Id] = $n }
    $fmt = { param([double]$v) $v.ToString('0.#', $inv) }
    $path = {
        param($a, $b)
        # From the side of the one object that faces the other; objects in one column are joined by a bow on their left.
        $pa = $pos[$a]; $pb = $pos[$b]
        $ya = $pa.Y + $nh / 2; $yb = $pb.Y + $nh / 2
        if ($pa.Col -eq $pb.Col) {
            $x = $pa.X; $bow = $x - 22
            return @(('M {0},{1} C {2},{1} {2},{3} {0},{3}' -f (& $fmt $x), (& $fmt $ya), (& $fmt $bow), (& $fmt $yb)), ('M {0},{1} L {2},{3} L {2},{4} Z' -f (& $fmt $x), (& $fmt $yb), (& $fmt ($x - 7)), (& $fmt ($yb - 4)), (& $fmt ($yb + 4))))
        }
        if ($pa.Col -gt $pb.Col) { $xa = $pa.X; $xb = $pb.X + $nw; $mid = ($xa + $xb) / 2; $tip = $xb + 7 }
        else { $xa = $pa.X + $nw; $xb = $pb.X; $mid = ($xa + $xb) / 2; $tip = $xb - 7 }
        return @(('M {0},{1} C {2},{1} {2},{3} {4},{3}' -f (& $fmt $xa), (& $fmt $ya), (& $fmt $mid), (& $fmt $yb), (& $fmt $xb)), ('M {0},{1} L {2},{3} L {2},{4} Z' -f (& $fmt $xb), (& $fmt $yb), (& $fmt $tip), (& $fmt ($yb - 4)), (& $fmt ($yb + 4))))
    }
    $links = New-Object System.Collections.ArrayList
    foreach ($e in $edgesIn) {
        $from = [string]$e.From; $to = [string]$e.To
        if (-not $byId.ContainsKey($from) -or -not $byId.ContainsKey($to)) { continue }
        $type = [string]$e.Type; $ev = [string]$e.Evidence; $during = [string](Get-MspkiGuiMigrationProp $e 'During')
        $typeText = Get-MspkiGuiMigrationWord -Words $Words -Kind Link -Value $type
        $evText = Get-MspkiGuiMigrationWord -Words $Words -Kind Evidence -Value $ev
        $dash = $(if ($ev -eq 'Confirmed') { '' } elseif ($ev -eq 'Inferred') { '5 3' } else { '1 3' })
        $g = & $path $from $to
        [void]$links.Add([pscustomobject][ordered]@{
                Id = [string]$e.Id; From = $from; To = $to; Type = $type; TypeText = $typeText; Evidence = $ev; EvidenceText = $evText; Dash = $dash
                Geometry = $g[0]; Arrow = $g[1]; State = (Get-MspkiGuiMigrationLinkState -Type $type -To $to -During $during)
                Tip = ('{0} {1} {2}. Evidence: {3}.{4}' -f $byId[$from].Label, $typeText, $byId[$to].Label, $evText, $(if ($during) { ' During the cutover: ' + $during + '.' } else { '' }))
                Words = ('{0} {1}' -f $typeText, $byId[$to].Label); WordsBack = ('{0} {1} this' -f $byId[$from].Label, $typeText)
            })
        # A link the engine says "moves to the target" is drawn a second time, to the new server, from the cutover on.
        if ($during -eq 'moves to the target' -and $byId.ContainsKey('mig:target') -and $to -ne 'mig:target') {
            $g2 = & $path $from 'mig:target'
            [void]$links.Add([pscustomobject][ordered]@{
                    Id = ($e.Id + '|target'); From = $from; To = 'mig:target'; Type = $type; TypeText = $typeText; Evidence = 'Unresolved'; EvidenceText = (Get-MspkiGuiMigrationWord -Words $Words -Kind Evidence -Value 'Unresolved'); Dash = '1 3'
                    Geometry = $g2[0]; Arrow = $g2[1]; State = (Get-MspkiGuiMigrationLinkState -Type $type -ToTarget)
                    Tip = ('{0} {1} {2}, after the cutover. Planned: not verified by this tool.' -f $byId[$from].Label, $typeText, $byId['mig:target'].Label)
                    Words = ('{0} {1}, after the cutover' -f $typeText, $byId['mig:target'].Label); WordsBack = ('{0} {1} this, after the cutover' -f $byId[$from].Label, $typeText)
                })
        }
    }
    $maxX = ($nodes | ForEach-Object { $_.X } | Measure-Object -Maximum).Maximum; $maxY = ($nodes | ForEach-Object { $_.Y } | Measure-Object -Maximum).Maximum
    return [pscustomobject][ordered]@{
        Empty = $false; Width = [double]$maxX + $nw + $left; Height = [double]$maxY + $nh + 28.0
        Nodes = $nodes; Links = @($links); Captions = $captions
        Sequence = @(Get-MspkiGuiMigrationProp $View 'Sequence' | Where-Object { $null -ne $_ }); Coexistence = @(Get-MspkiGuiMigrationProp $View 'Coexistence' | Where-Object { $null -ne $_ })
    }
}

function Get-MspkiGuiMigrationMapState {
    <#
    .SYNOPSIS
    What the Migration view draws for one state (Now, During, After): every object with its sentence, look and spoken name for that
    state, and every link with how it is drawn. -From names the state on show before: an object whose look changes gets Motion 'Pulse',
    a link that appears 'FadeIn', one that goes 'FadeOut'. With -NoMotion (Windows animations off) nothing gets a motion.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Map, [ValidateSet('Now', 'During', 'After')][string]$State = 'Now', [ValidateSet('', 'Now', 'During', 'After')][string]$From = '', [switch]$NoMotion,
        [AllowEmptyString()][string]$Selected = '', [string[]]$Lit = @())
    $title = [string]$script:MspkiGuiMigStateTitle[$State]
    $nodes = @(foreach ($n in @($Map.Nodes)) {
            $look = [string]$n.Look.$State
            $lk = $script:MspkiGuiMigLook[$look]
            $motion = ''
            # Only an object whose look changes moves: if every object pulsed, the eye could not find the ones that matter.
            if (-not $NoMotion -and $From -and $From -ne $State -and [string]$n.Look.$From -ne $look) { $motion = 'Pulse' }
            # The marks of the object in words (a screen reader says what the shapes show).
            $marks = New-Object System.Collections.ArrayList
            if ($n.HasBadge) { [void]$marks.Add('Cutover order ' + [string]$n.Badge) }
            if ($n.Blocker) { [void]$marks.Add('Blocker') }
            if ([string]$lk[1]) { [void]$marks.Add([string]$lk[1]) }
            $say = ('{0}: {1}. {2}: {3}. Evidence: {4}.{5}' -f $n.KindText, $n.Label, $title, [string]$n.Text.$State, $n.EvidenceText, $(if ($marks.Count) { ' ' + ($marks -join '. ') + '.' } else { '' }))
            [pscustomobject][ordered]@{
                Id = $n.Id; KindText = $n.KindText; Label = $n.Label; Glyph = $n.Glyph; X = $n.X; Y = $n.Y; Width = $n.Width; Height = $n.Height
                StateText = [string]$n.Text.$State; Look = $look; LookGlyph = $(if ([int]$lk[0] -gt 0) { [string][char][int]$lk[0] } else { '' }); LookText = [string]$lk[1]; HasLookText = [bool][string]$lk[1]
                EvidenceText = $n.EvidenceText; EvidenceTone = $n.EvidenceTone; EvidenceGlyph = $n.EvidenceGlyph
                Badge = $n.Badge; HasBadge = $n.HasBadge; Blocker = $n.Blocker; Coexists = $n.Coexists
                Motion = $motion; Mark = $(if ($Selected -and $n.Id -eq $Selected) { 'Selected' } elseif (@($Lit) -contains $n.Id) { 'Lit' } else { '' })
                Tip = ('{0}{1}{2}' -f $n.Label, [Environment]::NewLine, [string]$n.Text.$State); AutomationName = $say
            }
        })
    $links = @(foreach ($l in @($Map.Links)) {
            $s = [string]$l.State.$State
            $motion = ''
            if (-not $NoMotion -and $From -and $From -ne $State) {
                $was = [string]$l.State.$From
                if ($was -eq 'Hidden' -and $s -ne 'Hidden') { $motion = 'FadeIn' } elseif ($was -ne 'Hidden' -and $s -eq 'Hidden') { $motion = 'FadeOut' }
            }
            # The line follows the evidence of the link: solid = confirmed, dashed = inferred, dotted = not known or planned.
            $line = $(if ($l.Evidence -eq 'Confirmed') { 'Solid' } elseif ($l.Evidence -eq 'Inferred') { 'Dashed' } else { 'Dotted' })
            [pscustomobject][ordered]@{ Id = $l.Id; Geometry = $l.Geometry; Arrow = $l.Arrow; Line = $line; Look = $s; Motion = $motion; Tip = $l.Tip }
        })
    return [pscustomobject][ordered]@{ State = $State; Title = $title; Nodes = $nodes; Links = $links }
}

function Get-MspkiGuiMigrationSequence {
    <#
    .SYNOPSIS
    The steps of the plan in order, as the list beside the Migration view shows them: the number, what is done, where, the phase as a
    heading over its first step, and the objects of the map the step touches.
    #>
    [CmdletBinding()]
    param([AllowNull()]$Map, $Phases = @())
    $title = @{}; foreach ($p in @($Phases)) { if ($null -ne $p) { $title[[string]$p.Id] = [string]$p.Title } }
    $last = ''
    return @(foreach ($s in @(Get-MspkiGuiMigrationProp $Map 'Sequence')) {
            if ($null -eq $s) { continue }
            $ph = [string]$s.Phase
            $name = $(if ($title.ContainsKey($ph)) { $title[$ph] } else { $ph })
            $head = $(if ($ph -ne $last) { $name } else { '' }); $last = $ph
            $nodes = @($s.Nodes | Where-Object { $_ } | ForEach-Object { [string]$_ })
            [pscustomobject][ordered]@{
                Number = [int]$s.Number; Id = [string]$s.Id; PhaseHead = $head; What = [string]$s.What; Machine = [string]$s.Machine; Nodes = $nodes
                Say = ('Step {0}, {1}: {2}. On {3}. It touches {4} on the map.' -f [int]$s.Number, $name, ([string]$s.What).TrimEnd('.'), [string]$s.Machine, (Format-MspkiGuiCount -Count $nodes.Count -Singular 'object'))
            }
        })
}

function Get-MspkiGuiMigrationStateLine {
    # One sentence that says what the state on show is.
    param([ValidateSet('Now', 'During', 'After')][string]$State = 'Now')
    switch ($State) {
        'During' { return 'During cutover: the old CA is stopped and the new one is not issuing yet. What moves is marked; what must keep answering has a double outline.' }
        'After' { return 'After: the new server runs the CA. The old server is switched off and kept untouched until the move is proven.' }
        default { return 'Now: how things are today, as this run read them. The numbers give the order in which things are touched at the cutover.' }
    }
}

function Get-MspkiGuiMigrationZoom {
    <#
    .SYNOPSIS
    The zoom of the Migration view. Fit shows the whole plan when that keeps it at 80 % or more (never above 100 %). A larger plan (a real
    one is tall: a column of templates) fits the width instead and scrolls down, never below 60 %: below it the text of an object stops
    being readable. In and Out move the zoom one step between 40 % and 160 %.
    #>
    [CmdletBinding()]
    param([double]$MapWidth, [double]$MapHeight, [double]$ViewWidth, [double]$ViewHeight, [double]$Current = 1.0, [ValidateSet('Fit', 'In', 'Out')][string]$Mode = 'Fit')
    if ($Mode -eq 'In') { return [math]::Min(1.6, [math]::Round($Current * 1.15, 2)) }
    if ($Mode -eq 'Out') { return [math]::Max(0.4, [math]::Round($Current / 1.15, 2)) }
    if ($MapWidth -le 0 -or $MapHeight -le 0 -or $ViewWidth -le 0 -or $ViewHeight -le 0) { return 1.0 }
    $wide = $ViewWidth / $MapWidth
    $z = [math]::Min($wide, $ViewHeight / $MapHeight)
    if ($z -lt 0.8) { $z = $wide }
    return [math]::Max(0.6, [math]::Min(1.0, [math]::Floor($z * 100) / 100))
}

function Get-MspkiGuiMigrationNodePane {
    <#
    .SYNOPSIS
    What the pane beside the Migration view says about one object: what it is, its three states (the one on show marked), its evidence,
    its remedy when it must keep answering, its links in words, the rules that concern it and the runbook steps that touch it.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Map, [Parameter(Mandatory = $true)][string]$Id, [ValidateSet('Now', 'During', 'After')][string]$State = 'Now', [AllowNull()]$Words = $null, $Rules = @(), $Steps = @())
    $n = @($Map.Nodes | Where-Object { $_.Id -eq $Id })[0]
    if ($null -eq $n) { return $null }
    $states = @(foreach ($k in $script:MspkiGuiMigStateTitle.Keys) { [pscustomobject]@{ Title = [string]$script:MspkiGuiMigStateTitle[$k]; Text = [string]$n.Text.$k; Current = ($k -eq $State); LookText = [string]$script:MspkiGuiMigLook[[string]$n.Look.$k][1] } })
    $ruleOf = @{}; foreach ($r in @($Rules)) { if ($null -ne $r) { $ruleOf[[string]$r.Rule] = $r } }
    $rules = @(foreach ($id in @($n.Rules)) { $r = $ruleOf[[string]$id]; if ($null -ne $r) { [pscustomobject]@{ Id = [string]$id; Title = [string]$r.Title; Pill = (Get-MspkiGuiMigrationPill -Words $Words -Kind Result -Value ([string]$r.Result)); Say = ('{0}: {1}' -f (Get-MspkiGuiMigrationWord -Words $Words -Kind Result -Value ([string]$r.Result)), [string]$r.Title) } } })
    $stepOf = @{}; foreach ($s in @($Steps)) { if ($null -ne $s) { $stepOf[[int]$s.Number] = $s } }
    $steps = @(foreach ($num in @($n.Steps)) { $s = $stepOf[[int]$num]; if ($null -ne $s) { [pscustomobject]@{ Number = [int]$num; Text = ('{0}. {1}' -f $num, [string]$s.What); Phase = [string]$s.PhaseTitle; Say = ('Open step {0} in the runbook: {1}' -f $num, [string]$s.What) } } })
    $links = @(foreach ($l in @($Map.Links)) { if ([string]$l.State.$State -eq 'Hidden') { continue }; if ($l.From -eq $Id) { ('{0} ({1})' -f $l.Words, $l.EvidenceText) } elseif ($l.To -eq $Id) { ('{0} ({1})' -f $l.WordsBack, $l.EvidenceText) } })
    $cx = $n.Coexistence
    $coex = $null
    if ($null -ne $cx) {
        $until = [string](Get-MspkiGuiMigrationProp $cx 'Until')
        $coex = [pscustomobject]@{
            Title = ('Must keep answering until {0}' -f $(if ($until) { $until } else { 'the last certificate that carries it expires' }))
            Case = (Get-MspkiGuiMigrationWord -Words $Words -Kind Case -Value ([string](Get-MspkiGuiMigrationProp $cx 'Case')))
            Until = ('{0} ({1})' -f $until, (Get-MspkiGuiMigrationWord -Words $Words -Kind Until -Value ([string](Get-MspkiGuiMigrationProp $cx 'UntilState'))))
            Remedy = [string](Get-MspkiGuiMigrationProp $cx 'Remedy')
        }
    }
    return [pscustomobject][ordered]@{
        Id = $n.Id; Title = $n.Label; KindText = $n.KindText; Glyph = $n.Glyph
        EvidencePill = (New-MspkiGuiPill -Text $n.EvidenceText -Tone $n.EvidenceTone -Code ([int][char]$n.EvidenceGlyph))
        Order = $(if ($n.HasBadge) { 'Number {0} in the cutover order.' -f $n.Badge } else { '' }); HasOrder = [bool]$n.HasBadge
        Blocker = [bool]$n.Blocker; BlockerText = 'Blocker: the move cannot start until this is solved.'
        States = $states; Coexistence = $coex; HasCoexistence = ($null -ne $coex)
        EvidenceLines = @($n.EvidenceLines); HasEvidenceLines = (@($n.EvidenceLines).Count -gt 0)
        Links = @($links); HasLinks = (@($links).Count -gt 0)
        Rules = $rules; HasRules = ($rules.Count -gt 0); Steps = $steps; HasSteps = ($steps.Count -gt 0)
        NoSteps = 'No step of the runbook touches this object.'
    }
}

function Get-MspkiGuiMigrationView {
    <#
    .SYNOPSIS
    The plan as the "Plan a migration" page shows it: the answer (verdict in words with its counts, complexity with its named drivers,
    "Before you start, you'll need", what was not read with the exact right and host, what must be done first, the components and the
    checklists), the list form of what depends on the server, and the runbook (phases, steps, the reader's own ticks). -PlanIndex picks
    the CA when the server runs more than one. -ReadOnly: the results came from a file opened from disk, so nothing can be copied or
    exported. Pure: every word here is the engine's, or a label of the page.
    #>
    [CmdletBinding()]
    param([AllowNull()]$Plan, [int]$PlanIndex = 0, [AllowNull()]$Words = $null, [AllowNull()]$Knowledge = $null, [string[]]$Done = @(), [switch]$ReadOnly)
    $plans = @(Get-MspkiGuiMigrationProp $Plan 'Plans' | Where-Object { $null -ne $_ })
    if ($null -eq $Plan -or $plans.Count -eq 0) { return [pscustomobject][ordered]@{ State = 'None'; Error = [string](Get-MspkiGuiMigrationProp $Plan 'Error') } }
    if ($PlanIndex -lt 0 -or $PlanIndex -ge $plans.Count) { $PlanIndex = 0 }
    $p = $plans[$PlanIndex]
    $subject = Get-MspkiGuiMigrationProp $Plan 'Subject'; $target = Get-MspkiGuiMigrationProp $Plan 'Target'; $from = Get-MspkiGuiMigrationProp $Plan 'FromRun'
    $ca = [string](Get-MspkiGuiMigrationProp $p 'CA')
    $w = { param($kind, $v) Get-MspkiGuiMigrationWord -Words $Words -Kind $kind -Value ([string]$v) }
    $facts = @(Get-MspkiGuiMigrationProp $p 'Facts' | Where-Object { $null -ne $_ })
    $rulesIn = @(Get-MspkiGuiMigrationProp $p 'Rules' | Where-Object { $null -ne $_ })
    $verdict = Get-MspkiGuiMigrationProp $p 'Verdict'
    $runbook = Get-MspkiGuiMigrationProp $p 'Runbook'
    $cards = @{}; foreach ($c in @(Get-MspkiGuiMigrationProp $Plan 'Cards')) { if ($null -ne $c) { $cards[[string]$c.Id] = $c } }

    # ----- The answer -----
    $overall = [string](Get-MspkiGuiMigrationProp $verdict 'Overall')
    $counts = Get-MspkiGuiMigrationProp $verdict 'Counts'
    $notRead = @($facts | Where-Object { [string]$_.State -in @('Inaccessible', 'Unresolved') } | ForEach-Object {
            $inacc = ([string]$_.State -eq 'Inaccessible')
            [pscustomobject][ordered]@{
                Name = [string]$_.Name; Text = $(if ($inacc) { 'Needs ' + [string]$_.Right } else { [string]$_.Reason })
                Pill = (Get-MspkiGuiMigrationPill -Words $Words -Kind Evidence -Value ([string]$_.State)); Rights = $inacc
                Say = ('{0}: {1}' -f [string]$_.Name, $(if ($inacc) { 'not read. It needs ' + [string]$_.Right } else { 'not known. ' + [string]$_.Reason }))
            } })
    $partial = [bool](Get-MspkiGuiMigrationProp $verdict 'Partial') -or (@($notRead | Where-Object { $_.Rights }).Count -gt 0)
    $vLook = $(if ($script:MspkiGuiMigVerdictLook.ContainsKey($overall)) { $script:MspkiGuiMigVerdictLook[$overall] } else { @('Neutral', 0xE9CE) })
    # "Not enough evidence" because of rights wears the quiet "needs rights" look; without a right to name it is simply not known.
    if ($overall -eq 'NotEnoughEvidence' -and @($notRead | Where-Object { $_.Rights }).Count -eq 0) { $vLook = @('Neutral', 0xE9CE) }
    $countParts = @(
        $(if ([int](Get-MspkiGuiMigrationProp $counts 'Blockers') -gt 0) { Format-MspkiGuiCount -Count ([int]$counts.Blockers) -Singular 'blocker' }),
        (Format-MspkiGuiCount -Count ([int](Get-MspkiGuiMigrationProp $counts 'Prerequisites')) -Singular 'prerequisite'),
        (Format-MspkiGuiCount -Count ([int](Get-MspkiGuiMigrationProp $counts 'Risks')) -Singular 'risk'),
        $(if ([int](Get-MspkiGuiMigrationProp $counts 'NotKnown') -gt 0) { '{0} not known' -f [int]$counts.NotKnown })) | Where-Object { $_ }
    $verdictWords = & $w 'Verdict' $overall
    $meaning = switch ($overall) {
        'Ready' { 'Nothing this run read stands in the way of the move.' }
        'ReadyWithPrerequisites' { 'The move can be planned. The prerequisites below are done first; the runbook has a step for each.' }
        'NotEnoughEvidence' { 'This run did not read enough to give a verdict. What is missing is named below, with the right that unlocks it.' }
        'Blocked' { 'The move cannot start yet: a blocker below has no remedy on the old server.' }
        default { '' }
    }
    $cxLevel = @{ Low = 1; Medium = 2; High = 3; VeryHigh = 4 }[[string](Get-MspkiGuiMigrationProp $verdict 'Complexity')]
    if ($null -eq $cxLevel) { $cxLevel = 0 }
    $drivers = @(Get-MspkiGuiMigrationProp $verdict 'Drivers' | Where-Object { $null -ne $_ } | ForEach-Object {
            $wt = [int]$_.Weight
            [pscustomobject]@{ Text = [string]$_.Driver; Weight = $wt; WeightText = $(if ($wt -ge 2) { 'weighs double' } else { 'weighs once' }); Rule = [string]$_.Rule; Say = ('{0} ({1})' -f [string]$_.Driver, $(if ($wt -ge 2) { 'weighs double' } else { 'weighs once' })) } })
    $driversUnknown = @(Get-MspkiGuiMigrationProp $verdict 'DriversNotKnown' | Where-Object { $_ } | ForEach-Object { [string]$_ })
    $bys = Get-MspkiGuiMigrationProp $runbook 'BeforeYouStart'
    $rights = @(Get-MspkiGuiMigrationProp $bys 'Rights' | Where-Object { $null -ne $_ } | ForEach-Object {
            $src = [string]$_.Source
            $urls = @([regex]::Matches($src, 'https?://[^\s;]+') | ForEach-Object { $_.Value })
            $st = @($_.Steps | Where-Object { $null -ne $_ })
            [pscustomobject][ordered]@{
                Right = [string]$_.Right; Where = [string]$_.Where; Least = [string]$_.LeastPrivilege
                Sources = @($urls | ForEach-Object { [pscustomobject]@{ Url = $_; Text = $_; AutomationName = 'Copy the address of the source: ' + $_ } }); HasSources = ($urls.Count -gt 0)
                SourceText = $(if ($urls.Count -eq 0) { $src } else { '' }); HasSourceText = ($urls.Count -eq 0 -and [bool]$src)
                Verified = $(if ([string]$_.Verified -eq 'yes') { 'Checked against the source.' } else { 'Verify this before you rely on it: no source states it.' })
                StepsText = $(if ($st.Count -eq 1) { 'Needed for step ' + $st[0] } elseif ($st.Count -gt 1) { 'Needed for steps ' + ($st -join ', ') } else { '' })
                Say = ('{0}, on {1}. Least privilege: {2}' -f [string]$_.Right, [string]$_.Where, [string]$_.LeastPrivilege)
            } })
    $machines = @(Get-MspkiGuiMigrationProp $bys 'Machines' | Where-Object { $_ } | ForEach-Object { [string]$_ })
    $groupOrder = @(
        @('Blocker', 'Blockers: the move cannot start until these are solved'), @('Prerequisite', 'Prerequisites: do these first'), @('Risk', 'Risks: know these before you start'),
        @('NotKnown', 'Not known: this run could not judge these'), @('Info', 'For information: nothing to do'), @('NotApplicable', 'Does not apply to this server'))
    $ruleVm = {
        param($r)
        $ev = @(Get-MspkiGuiMigrationProp $r 'Evidence' | Where-Object { $_ } | ForEach-Object { [string]$_ })
        $card = $cards[[string](Get-MspkiGuiMigrationProp $r 'Card')]
        [pscustomobject][ordered]@{
            Id = [string]$r.Rule; Title = [string]$r.Title; Message = [string]$r.Message; Component = [string]$r.Component
            Pill = (Get-MspkiGuiMigrationPill -Words $Words -Kind Result -Value ([string]$r.Result))
            Evidence = @($ev | Select-Object -First 4); HasEvidence = ($ev.Count -gt 0); More = $(if ($ev.Count -gt 4) { 'and {0} more, in the exported plan' -f ($ev.Count - 4) } else { '' }); HasMore = ($ev.Count -gt 4)
            EvidenceState = ('Evidence: ' + (& $w 'Evidence' (Get-MspkiGuiMigrationProp $r 'EvidenceState')))
            CardTitle = $(if ($null -ne $card) { 'The idea behind it: ' + [string]$card.Title } else { '' }); CardText = $(if ($null -ne $card) { [string]$card.Text } else { '' }); HasCard = ($null -ne $card)
            Say = ('{0}, {1}: {2}. {3}' -f (& $w 'Result' $r.Result), [string]$r.Rule, [string]$r.Title, [string]$r.Message)
        }
    }
    $groups = @(foreach ($gk in $groupOrder) {
            $rs = @($rulesIn | Where-Object { [string]$_.Result -eq $gk[0] })
            if ($rs.Count -eq 0) { continue }
            [pscustomobject]@{ Result = $gk[0]; Title = $gk[1]; CountText = [string]$rs.Count; Rules = @($rs | ForEach-Object { & $ruleVm $_ }); Quiet = ($gk[0] -in @('Info', 'NotApplicable')) }
        })
    $components = @(Get-MspkiGuiMigrationProp $verdict 'Components' | Where-Object { $null -ne $_ } | ForEach-Object {
            [pscustomobject]@{ Name = [string]$_.Component; Pill = (Get-MspkiGuiMigrationPill -Words $Words -Kind Verdict -Value ([string]$_.Verdict)); Say = ('{0}: {1}' -f [string]$_.Component, (& $w 'Verdict' $_.Verdict)) } })
    $targetHost = [string](Get-MspkiGuiMigrationProp $target 'Host'); $targetOs = [string](Get-MspkiGuiMigrationProp $target 'OS')
    $targetGiven = ($targetHost -and $targetHost -notlike '<*')
    $subjectName = [string](Get-MspkiGuiMigrationProp $subject 'Name')

    # ----- What depends on it: the list form of the Migration view -----
    $map = Get-MspkiGuiMigrationMap -View (Get-MspkiGuiMigrationProp $p 'View') -Words $Words
    $depRows = @(foreach ($n in @($map.Nodes)) {
            $marks = New-Object System.Collections.ArrayList
            if ($n.HasBadge) { [void]$marks.Add('Cutover order ' + [string]$n.Badge) }
            if ($n.Blocker) { [void]$marks.Add('Blocker') }
            if ($n.Coexists) { [void]$marks.Add('Must keep answering') }
            [pscustomobject][ordered]@{
                Id = $n.Id; KindText = $n.KindText; Label = $n.Label; Now = $n.Text.Now; During = $n.Text.During; After = $n.Text.After; EvidenceText = $n.EvidenceText; Marks = ($marks -join '; ')
                Say = ('{0} {1}. Now: {2}. During cutover: {3}. After: {4}. Evidence: {5}.{6}' -f $n.KindText, $n.Label, $n.Text.Now, $n.Text.During, $n.Text.After, $n.EvidenceText, $(if ($marks.Count) { ' ' + ($marks -join '; ') + '.' } else { '' }))
            } })
    $coexRows = @(foreach ($c in @($map.Coexistence)) {
            $st = @($c.Steps | Where-Object { $null -ne $_ })
            [pscustomobject][ordered]@{
                Url = [string]$c.Url; Case = (& $w 'Case' $c.Case); Until = ('until {0} ({1})' -f [string]$c.Until, (& $w 'Until' $c.UntilState)); Remedy = [string]$c.Remedy
                StepsText = $(if ($st.Count) { 'Runbook steps ' + ($st -join ', ') } else { '' }); HasSteps = ($st.Count -gt 0)
                Say = ('{0}: {1}, {2}. {3}' -f (& $w 'Case' $c.Case), [string]$c.Url, ('until ' + [string]$c.Until), [string]$c.Remedy)
            } })

    # ----- The runbook -----
    $phaseTitle = @{}; foreach ($ph in @(Get-MspkiGuiMigrationProp $runbook 'Phases')) { if ($null -ne $ph) { $phaseTitle[[string]$ph.Id] = [string]$ph.Title } }
    $stepsIn = @(Get-MspkiGuiMigrationProp $runbook 'Steps' | Where-Object { $null -ne $_ })
    $total = $stepsIn.Count
    $steps = @(foreach ($s in $stepsIn) {
            $cmd = [string]$s.Command
            $allText = @([string]$s.What, [string]$s.Why, $cmd, [string](Get-MspkiGuiMigrationProp $s 'ByHand'), [string]$s.Expected, [string]$s.Check, [string]$s.RollbackPoint) -join "`n"
            $fill = @([regex]::Matches($allText, $script:MspkiGuiMigFillPattern) | ForEach-Object { $_.Value } | Select-Object -Unique)
            $rs = @(Get-MspkiGuiMigrationProp $s 'Rights' | Where-Object { $null -ne $_ } | ForEach-Object {
                    [pscustomobject]@{ Right = [string]$_.Right; Where = [string]$_.Where; Least = [string]$_.LeastPrivilege; Text = ('{0}, on {1}' -f [string]$_.Right, [string]$_.Where); LeastText = ('Least privilege: ' + [string]$_.LeastPrivilege) } })
            $isDone = (@($Done) -contains [string]$s.Id)
            $vm = [pscustomobject][ordered]@{
                Number = [int]$s.Number; Id = [string]$s.Id; Phase = [string]$s.Phase; PhaseTitle = [string]$phaseTitle[[string]$s.Phase]
                Head = ('Step {0} of {1}' -f [int]$s.Number, $total); What = [string]$s.What
                Machine = [string]$s.MachineText; AccountText = ('{0} ({1})' -f [string]$s.Account, ([string]$s.Context).ToLowerInvariant()); Rights = $rs
                Why = [string]$s.Why; Command = $cmd; HasCommand = [bool]$cmd.Trim(); NoCommand = ('By hand (this step has no command): ' + $(if (Get-MspkiGuiMigrationProp $s 'ByHand') { [string](Get-MspkiGuiMigrationProp $s 'ByHand') } else { 'as described above.' }))
                Expected = [string]$s.Expected; Check = [string]$s.Check
                Rollback = $(if ([string]$s.RollbackPoint) { [string]$s.RollbackPoint } elseif ([string]$s.Phase -eq 'Rollback') { 'This step is itself part of the way back.' } else { 'The plan names no way back for this step.' })
                Fill = @($fill); FillCount = $fill.Count; HasFill = ($fill.Count -gt 0)
                FillText = $(if ($fill.Count -eq 1) { '1 value to fill in' } elseif ($fill.Count -gt 1) { '{0} values to fill in' -f $fill.Count } else { '' })
                Done = $isDone; DoneGlyph = [string][char]$(if ($isDone) { 0xE73E } else { 0xE739 }); DoneText = $(if ($isDone) { 'Marked done' } else { 'Not marked' })
                CopyText = ''; Say = ''
            }
            $vm.CopyText = Get-MspkiGuiMigrationStepText -Step $vm -Total $total
            $vm.Say = ('Step {0}, {1}: {2}. On {3}.{4}{5}' -f $vm.Number, $vm.PhaseTitle, ([string]$vm.What).TrimEnd('.'), $vm.Machine, $(if ($vm.HasFill) { ' ' + $vm.FillText + '.' } else { '' }), $(if ($isDone) { ' Marked done.' } else { '' }))
            $vm
        })
    $num = 0
    $phases = @(foreach ($ph in @(Get-MspkiGuiMigrationProp $runbook 'Phases')) {
            if ($null -eq $ph) { continue }
            $num++
            $mine = @($steps | Where-Object { $_.Phase -eq [string]$ph.Id })
            $doneN = @($mine | Where-Object { $_.Done }).Count
            [pscustomobject][ordered]@{
                Id = [string]$ph.Id; Number = $num; Title = [string]$ph.Title; What = [string]$ph.What; Count = $mine.Count; DoneCount = $doneN
                CountText = $(if ($mine.Count -eq 0) { 'No step here' } elseif ($doneN -gt 0) { '{0} of {1} marked done' -f $doneN, $mine.Count } else { Format-MspkiGuiCount -Count $mine.Count -Singular 'step' })
                AllDone = ($mine.Count -gt 0 -and $doneN -eq $mine.Count); Empty = ($mine.Count -eq 0); Steps = $mine
                Say = ('Phase {0} of {1}: {2}. {3}. {4}' -f $num, @(Get-MspkiGuiMigrationProp $runbook 'Phases' | Where-Object { $null -ne $_ }).Count, [string]$ph.Title, ([string]$ph.What).TrimEnd('.'), $(if ($mine.Count -eq 0) { 'No step in this plan.' } else { '{0} of {1} steps marked done.' -f $doneN, $mine.Count }))
            }
        })
    $doneAll = @($steps | Where-Object { $_.Done }).Count
    $fillAll = @($steps | Where-Object { $_.HasFill }).Count

    $caChoices = @(for ($i = 0; $i -lt $plans.Count; $i++) { [pscustomobject]@{ Index = $i; Text = $(if ([string]$plans[$i].CA) { [string]$plans[$i].CA } else { 'The roles of this server' }) } })
    return [pscustomobject][ordered]@{
        State = 'Ready'; ReadOnly = [bool]$ReadOnly; PlanIndex = $PlanIndex; CA = $ca; HasCa = [bool]$ca; CaChoices = $caChoices; HasCaChoice = ($plans.Count -gt 1)
        SubjectId = [string](Get-MspkiGuiMigrationProp $subject 'Id'); SubjectName = $subjectName; IsOfflineRoot = ([string](Get-MspkiGuiMigrationProp $subject 'Kind') -eq 'OfflineRoot')
        TargetHost = $targetHost; TargetOs = $targetOs; TargetGiven = [bool]$targetGiven
        Route = ('{0}  to  {1}' -f $subjectName, $(if ($targetGiven) { $targetHost } else { 'a new server (no name given yet)' }))
        TargetNote = $(if ($targetGiven) { '{0}{1}. Planned: the new server was not contacted or checked.' -f $targetHost, $(if ($targetOs -and $targetOs -notlike '<*') { ', ' + $targetOs } else { '' }) } else { 'No name was given for the new server: the plan shows <NEW SERVER> where it belongs.' })
        FromRun = ('From the run of {0}, as {1}{2}.' -f (Format-MspkiGuiMigrationDate (Get-MspkiGuiMigrationProp $from 'StartedAt')), [string](Get-MspkiGuiMigrationProp $from 'UserContext'), $(if ([bool](Get-MspkiGuiMigrationProp $from 'IsAdmin')) { ' (administrator)' } else { ' (standard account)' }))
        ReadOnlyText = 'This plan was built from a results file opened from disk, so it is for reading: nothing can be copied or exported from it. Run the health check now to work with a plan of your own run.'
        Verdict = [pscustomobject][ordered]@{
            Overall = $overall; Words = $verdictWords; Counts = ($countParts -join ', '); Text = [string](Get-MspkiGuiMigrationProp $verdict 'OverallText'); Meaning = $meaning
            Tone = [string]$vLook[0]; Glyph = [string][char][int]$vLook[1]; Partial = $partial
            PartialPill = (New-MspkiGuiPill -Text 'Partial evidence' -Tone Admin -Code 0xE72E)
            Headline = ('{0}{1}' -f $verdictWords, $(if ($partial) { ' (partial evidence)' } else { '' }))
        }
        Complexity = [pscustomobject][ordered]@{
            Words = (& $w 'Complexity' (Get-MspkiGuiMigrationProp $verdict 'Complexity')); Level = [int]$cxLevel
            Dots = @(1..4 | ForEach-Object { [pscustomobject]@{ On = ($_ -le [int]$cxLevel) } })
            Drivers = $drivers; HasDrivers = ($drivers.Count -gt 0); NoDrivers = 'None of the things that make a move harder was found on this server.'
            NotKnown = $driversUnknown; HasNotKnown = ($driversUnknown.Count -gt 0); NotKnownTitle = 'Could not be judged (so the rating may be too low):'
            Say = ('Complexity: {0}. {1}' -f (& $w 'Complexity' (Get-MspkiGuiMigrationProp $verdict 'Complexity')), $(if ($drivers.Count) { 'Because of: ' + ((@($drivers | ForEach-Object { $_.Text })) -join '; ') + '.' } else { 'No driver applied.' }))
        }
        Need = [pscustomobject][ordered]@{ Title = $(if ([string](Get-MspkiGuiMigrationProp $bys 'Title')) { [string]$bys.Title } else { 'Before you start, you''ll need:' }); Rights = $rights; Machines = $machines; HasRights = ($rights.Count -gt 0); HasMachines = ($machines.Count -gt 0) }
        NotRead = [pscustomobject][ordered]@{
            Items = $notRead; Has = ($notRead.Count -gt 0); Title = $(if ($notRead.Count -eq 1) { '1 thing was not read' } else { '{0} things were not read' -f $notRead.Count })
            Lead = 'Not a fault: this account could not read them, or the run could not find them. Each line names what unlocks it; until then the plan keeps a marked placeholder where the value belongs.'
            None = (Get-MspkiGuiMigrationAllReadText -FillCount $fillAll)
        }
        Groups = $groups; HasGroups = ($groups.Count -gt 0); Components = $components
        Consumers = @(Get-MspkiGuiMigrationProp $Knowledge 'Consumers' | Where-Object { $_ } | ForEach-Object { [string]$_ })
        NetworkNote = [string](Get-MspkiGuiMigrationProp $Knowledge 'NetworkNote')
        Limits = @(@(Get-MspkiGuiMigrationProp $Plan 'Limits' | Where-Object { $_ } | Select-Object -First 2) + @(Get-MspkiGuiMigrationProp $Plan 'NotCovered' | Where-Object { [string]$_ -match 'failover cluster' }) | ForEach-Object { [string]$_ })
        Evidence = (Get-MspkiGuiMigrationEvidenceView -Evidence (Get-MspkiGuiMigrationProp $Plan 'OfflineRootEvidence'))
        Map = $map; DependRows = $depRows; Coexistence = $coexRows; HasCoexistence = ($coexRows.Count -gt 0)
        DependLead = ('{0} and {1}, in three states: now, during the cutover and after.' -f (Format-MspkiGuiCount -Count $depRows.Count -Singular 'object'), (Format-MspkiGuiCount -Count @($map.Links).Count -Singular 'link'))
        NoCoexistence = 'No address of this server is inside issued certificates under the server''s own name, so nothing has to be kept alive for the old name.'
        Runbook = [pscustomobject][ordered]@{
            Note = [string](Get-MspkiGuiMigrationProp $runbook 'Note'); Phases = $phases; Steps = $steps; Total = $total; DoneCount = $doneAll; FillCount = $fillAll
            Progress = $(if ($doneAll -gt 0) { '{0} of {1} steps marked done' -f $doneAll, $total } else { Format-MspkiGuiCount -Count $total -Singular 'step' })
            FillNote = $(if ($fillAll -gt 0) { '{0} with a value you must fill in: each is marked in the list and in the command.' -f (Format-MspkiGuiCount -Count $fillAll -Singular 'step') } else { '' }); HasFillNote = ($fillAll -gt 0)
        }
        Rail = [pscustomobject][ordered]@{
            Choose = $subjectName; Answer = ('{0}{1}' -f $verdictWords, $(if ($partial) { ' (partial)' } else { '' })); Depends = (Format-MspkiGuiCount -Count $depRows.Count -Singular 'object')
            Runbook = $(if ($doneAll -gt 0) { '{0} of {1} marked done' -f $doneAll, $total } else { Format-MspkiGuiCount -Count $total -Singular 'step' })
        }
    }
}

function Set-MspkiGuiMigrationStepDone {
    <#
    .SYNOPSIS
    The reader marks a step as done, or takes the mark back: the step, its phase, the runbook's progress line and the rail follow, in
    the view that is on show (nothing is built again). A tick is the reader's own mark: it proves nothing and changes nothing else.
    Returns the step, or $null when the view has no such step.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$View, [Parameter(Mandatory = $true)][string]$StepId, [bool]$Done = $true)
    $rb = $View.Runbook
    $s = @($rb.Steps | Where-Object { $_.Id -eq $StepId })[0]
    if ($null -eq $s) { return $null }
    $s.Done = $Done; $s.DoneGlyph = [string][char]$(if ($Done) { 0xE73E } else { 0xE739 }); $s.DoneText = $(if ($Done) { 'Marked done' } else { 'Not marked' })
    $s.Say = ('Step {0}, {1}: {2}. On {3}.{4}{5}' -f $s.Number, $s.PhaseTitle, ([string]$s.What).TrimEnd('.'), $s.Machine, $(if ($s.HasFill) { ' ' + $s.FillText + '.' } else { '' }), $(if ($Done) { ' Marked done.' } else { '' }))
    foreach ($ph in @($rb.Phases)) {
        if ($ph.Id -ne $s.Phase) { continue }
        $doneN = @($ph.Steps | Where-Object { $_.Done }).Count
        $ph.DoneCount = $doneN
        $ph.CountText = $(if ($ph.Count -eq 0) { 'No step here' } elseif ($doneN -gt 0) { '{0} of {1} marked done' -f $doneN, $ph.Count } else { Format-MspkiGuiCount -Count $ph.Count -Singular 'step' })
        $ph.AllDone = ($ph.Count -gt 0 -and $doneN -eq $ph.Count)
        $ph.Say = ('Phase {0} of {1}: {2}. {3}. {4}' -f $ph.Number, @($rb.Phases).Count, $ph.Title, ([string]$ph.What).TrimEnd('.'), ('{0} of {1} steps marked done.' -f $doneN, $ph.Count))
    }
    $all = @($rb.Steps | Where-Object { $_.Done }).Count
    $rb.DoneCount = $all
    $rb.Progress = $(if ($all -gt 0) { '{0} of {1} steps marked done' -f $all, $rb.Total } else { Format-MspkiGuiCount -Count ([int]$rb.Total) -Singular 'step' })
    # The rail says it the short way, as it does when the plan is first shown.
    $View.Rail.Runbook = $(if ($all -gt 0) { '{0} of {1} marked done' -f $all, $rb.Total } else { $rb.Progress })
    return $s
}

function Get-MspkiGuiMigrationDoneKey {
    # The name under which the reader's ticks of one plan are kept with the run: the server and the CA (the marks file of the guided checks).
    param([AllowEmptyString()][string]$SubjectId, [AllowEmptyString()][string]$CA)
    return ('migration:{0}|{1}' -f $SubjectId, $CA)
}

function Get-MspkiGuiMigrationCard {
    <#
    .SYNOPSIS
    The learning cards of the planner (the ideas an administrator needs before moving a CA), in a fixed order, from the engine's own
    table. -Id picks some of them, in the order asked for.
    #>
    [CmdletBinding()]
    param([AllowNull()]$Cards, [string[]]$Id = @('ca-name', 'one-key', 'addresses-live', 'aliases', 'more-than-one-job', 'offline-root'))
    return @(foreach ($i in $Id) {
            $c = Get-MspkiGuiMigrationProp $Cards $i
            if ($null -eq $c) { continue }
            $title = [string](Get-MspkiGuiMigrationProp $c 'Title'); $text = [string](Get-MspkiGuiMigrationProp $c 'Text')
            [pscustomobject][ordered]@{ Id = $i; Title = $title; Text = $text; Say = ('Good to know: {0}. {1}' -f $title, $text) }
        })
}

function Get-MspkiGuiMigrationBeforeRun {
    <#
    .SYNOPSIS
    The earlier runs a comparison can be made with, newest first: the runs kept in the output folder that were written before the run on
    show. Each with its path and a line that says when it was written and in which folder. Nothing is opened.
    #>
    [CmdletBinding()]
    param($Files = @(), [AllowEmptyString()][string]$Current = '')
    $cur = $(if ($Current) { try { [System.IO.Path]::GetFullPath($Current) } catch { '' } } else { '' })
    $curAt = $null
    foreach ($f in @($Files)) { if ($null -ne $f -and $cur -and [string]::Equals([string]$f.Path, $cur, [System.StringComparison]::OrdinalIgnoreCase)) { $curAt = $f.Written } }
    return @(foreach ($f in @($Files)) {
            if ($null -eq $f) { continue }
            if ($cur -and [string]::Equals([string]$f.Path, $cur, [System.StringComparison]::OrdinalIgnoreCase)) { continue }
            if ($null -ne $curAt -and $f.Written -ge $curAt) { continue }
            $when = ([datetime]$f.Written).ToString('d MMM yyyy, HH:mm', [Globalization.CultureInfo]::InvariantCulture) + ' UTC'
            [pscustomobject][ordered]@{ Path = [string]$f.Path; Text = ('{0}  ({1})' -f $when, [string]$f.Folder) }
        })
}

function Get-MspkiGuiMigrationImportNext {
    <#
    .SYNOPSIS
    The next step after an offline-root file was refused or accepted, in one sentence, from the state of the import (the engine's own
    sentence says why; this says what to do now).
    #>
    [CmdletBinding()]
    param([AllowNull()]$Evidence)
    $state = [string](Get-MspkiGuiMigrationProp $Evidence 'State')
    $reason = [string](Get-MspkiGuiMigrationProp $Evidence 'Reason')
    if ($state -eq 'Accepted') {
        if ([bool](Get-MspkiGuiMigrationProp $Evidence 'Stale')) { return 'Next: the plan uses it as a hint only. Run the product on the root again and bring the new file, or make the plan with what there is.' }
        return 'Next: make the plan. The file adds what the root says about itself; everything else comes from this run.'
    }
    if ($state -eq 'Unreadable') {
        if ($reason -match 'too large') { return 'Next: choose the results.json of the run made on the root, not another file of its folder.' }
        if ($reason -match 'may not open|in use') { return 'Next: copy the file to a folder of your own, close the program that holds it, and choose it again.' }
        return 'Next: on the offline root, run this product once more, carry the results.json of that run here unchanged, and choose it again.'
    }
    if ($reason -match 'found no offline root') { return 'Next: if that computer is a root of this PKI, do what the sentence above says, then choose the file again. Until then the plan is made from this run alone.' }
    if ($reason -match 'has been changed') { return 'Next: do not use this file. Run the product on the root again and carry the new results.json here yourself.' }
    if ($reason -match 'trusted root store|no list of its computer') { return 'Next: check that the file was made on the root CA itself, by a run started there as a local administrator, and not on another computer that only trusts the root.' }
    if ($reason -match 'does not show any certificate') { return 'Next: choose the file that was made on the root this plan is for. For another root of this PKI, do what the sentence above says.' }
    if ($reason -match 'does not hold that certificate') { return 'Next: run the health check again, so that this run reads the root''s certificate from Active Directory, then choose the file again.' }
    return 'Next: make the plan without the file, or run the product on the offline root again and bring its results.json.'
}

function Get-MspkiGuiMigrationCompareView {
    <#
    .SYNOPSIS
    The before/after comparison as step 5 shows it: one line that counts, and every item with its area, what was compared, the value
    before and after, the engine's result as a word with an icon, and its detail. -OnlyChanged leaves out what is the same and as
    expected. Takes what Compare-MspkiMigrationBeforeFile returned; a file that could not be compared gives the engine's own sentence.
    #>
    [CmdletBinding()]
    param([AllowNull()]$Result, [AllowNull()]$Words = $null, [switch]$OnlyChanged)
    $note = Get-MspkiGuiMigrationProp $Result 'Note'
    $cmp = Get-MspkiGuiMigrationProp $Result 'Comparison'
    if ($null -eq $Result) { return [pscustomobject][ordered]@{ State = 'None'; Title = ''; Text = ''; Rows = @(); All = 0; Shown = 0 } }
    if ($null -eq $cmp) {
        $state = [string](Get-MspkiGuiMigrationProp $note 'State')
        return [pscustomobject][ordered]@{
            State = 'Refused'; Title = $(if ($state -eq 'NotCompared') { 'Nothing to compare for this plan' } else { 'The file could not be used' })
            Text = [string](Get-MspkiGuiMigrationProp $note 'Reason'); Next = $(if ($state -eq 'NotCompared') { 'Next: choose a server that runs a certification authority to compare two runs.' } else { 'Next: choose the results.json of a run of this product made before the move, from its own run folder.' })
            Tone = 'Admin'; Glyph = [string][char]0xE9CE; Runs = ''; Rows = @(); All = 0; Shown = 0
        }
    }
    $items = @(Get-MspkiGuiMigrationProp $cmp 'Items' | Where-Object { $null -ne $_ })
    $rows = @(foreach ($i in $items) {
            $ok = Get-MspkiGuiMigrationProp $i 'Ok'
            $res = [string]$i.Result
            $tone = $(if ($null -eq $ok) { 'Neutral' } elseif ([bool]$ok) { 'Good' } else { 'Bad' })
            $code = $(if ($script:MspkiGuiMigCompareGlyph.ContainsKey($res)) { [int]$script:MspkiGuiMigCompareGlyph[$res] } else { 0xE9CE })
            $word = Get-MspkiGuiMigrationWord -Words $Words -Kind Comparison -Value $res
            [pscustomobject][ordered]@{
                Area = [string]$i.Area; Check = [string]$i.Check; Before = [string]$i.Before; After = [string]$i.After; Result = $res; Word = $word
                Pill = (New-MspkiGuiPill -Text $word -Tone $tone -Code $code); Detail = [string]$i.Detail; HasDetail = [bool][string]$i.Detail
                AsExpected = ($null -ne $ok -and [bool]$ok); Quiet = ($res -in @('Same', 'Answering', 'Current'))
                Say = ('{0}, {1}: {2}. Before: {3}. After: {4}. {5}' -f [string]$i.Area, [string]$i.Check, $word, $(if ([string]$i.Before) { [string]$i.Before } else { 'nothing' }), $(if ([string]$i.After) { [string]$i.After } else { 'nothing' }), [string]$i.Detail)
            }
        })
    $shown = @($(if ($OnlyChanged) { $rows | Where-Object { -not $_.Quiet } } else { $rows }))
    $sum = Get-MspkiGuiMigrationProp $cmp 'Summary'
    $okN = @($rows | Where-Object { $_.AsExpected }).Count; $badN = @($items | Where-Object { $null -ne (Get-MspkiGuiMigrationProp $_ 'Ok') -and -not [bool]$_.Ok }).Count; $unkN = $rows.Count - $okN - $badN
    $before = Get-MspkiGuiMigrationProp $cmp 'Before'; $after = Get-MspkiGuiMigrationProp $cmp 'After'
    return [pscustomobject][ordered]@{
        State = 'Compared'; Title = ('{0} as expected, {1} not as expected, {2} not known' -f $okN, $badN, $unkN)
        Tone = $(if ($badN -gt 0) { 'Bad' } elseif ($unkN -gt 0) { 'Neutral' } else { 'Good' }); Glyph = [string][char]$(if ($badN -gt 0) { 0xE711 } elseif ($unkN -gt 0) { 0xE9CE } else { 0xE73E })
        Text = [string](Get-MspkiGuiMigrationProp $note 'Reason'); Next = ''
        Runs = ('Before: the run of {0}{1}. After: the run of {2}{3}.' -f (Format-MspkiGuiMigrationDate (Get-MspkiGuiMigrationProp $before 'StartedAt')), $(if ([string](Get-MspkiGuiMigrationProp $before 'Host')) { ', CA on ' + [string]$before.Host } else { '' }), (Format-MspkiGuiMigrationDate (Get-MspkiGuiMigrationProp $after 'StartedAt')), $(if ([string](Get-MspkiGuiMigrationProp $after 'Host')) { ', CA on ' + [string]$after.Host } else { '' }))
        CA = [string](Get-MspkiGuiMigrationProp $cmp 'CA'); Rows = $shown; All = $rows.Count; Shown = $shown.Count
        Showing = $(if ($shown.Count -ne $rows.Count) { 'Showing {0} of {1}' -f $shown.Count, (Format-MspkiGuiCount -Count $rows.Count -Singular 'item') } else { Format-MspkiGuiCount -Count $rows.Count -Singular 'item' })
        NoneLeft = 'Everything is the same or answers as before: nothing changed that needs a look.'
        EngineSummary = [string](Get-MspkiGuiMigrationProp $sum 'Text')
    }
}

function Get-MspkiGuiMigrationEmptyState {
    <#
    .SYNOPSIS
    What the page says when there is nothing to plan from: no results yet, a run in progress, results without a PKI server, or the
    list of servers still being read. Returns $null when the page has servers to show.
    #>
    [CmdletBinding()]
    param([bool]$HasData = $false, [bool]$Running = $false, [bool]$ListReady = $false, [int]$Servers = 0, [AllowEmptyString()][string]$Error = '')
    if ($Running) { return [pscustomobject]@{ Title = 'The run is in progress'; Text = 'This page plans the move of a PKI server from what a finished run read: choose a server here when it finishes. The Overview shows the run live. The page plans and never acts.'; Action = '' } }
    if (-not $HasData) { return [pscustomobject]@{ Title = 'Plan the move of a PKI server'; Text = 'Run the health check, or open an earlier run. Then choose one of the PKI servers the run found: this page says whether it can be moved, what depends on it and, step by step, how. It plans and never acts: nothing is changed and no command is run.'; Action = 'Run' } }
    if ($Error) { return [pscustomobject]@{ Title = 'The servers of this run could not be listed'; Text = $Error; Action = '' } }
    if (-not $ListReady) { return [pscustomobject]@{ Title = 'Reading the servers of this run'; Text = 'One moment: the list is being put together.'; Action = '' } }
    if ($Servers -eq 0) { return [pscustomobject]@{ Title = 'This run found no PKI server to plan for'; Text = 'A plan is made for a server that runs a certification authority or another PKI role, or for an offline root whose certificate is in Active Directory. This run found none: check on the Overview what the run could read.'; Action = '' } }
    return $null
}

function Get-MspkiGuiMigrationExportFolder {
    <#
    .SYNOPSIS
    Where "Export the plan" writes: a folder of its own inside the run's folder when that is inside the output folder, otherwise inside
    the output folder itself. '' when the result would not be strictly inside the output folder.
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][string]$RunFolder, [Parameter(Mandatory = $true)][string]$AllowedRoot, [AllowEmptyString()][string]$Server = '', [datetime]$Now = [datetime]::Now)
    $base = $(if ($RunFolder -and (Test-MspkiGuiPathInside -Path $RunFolder -Root $AllowedRoot)) { $RunFolder } else { $AllowedRoot })
    $name = ((($Server -split '[.:\\/]') | Where-Object { $_ } | Select-Object -Last 1) -replace '[^A-Za-z0-9-]', '-')
    if ($Server -match '^(server|offlineroot):(.+)$') { $name = ((($Matches[2] -split '\.')[0]) -replace '[^A-Za-z0-9-]', '-') }
    if (-not $name) { $name = 'server' }
    if ($name.Length -gt 40) { $name = $name.Substring(0, 40) }
    $path = Join-Path $base ('migration-plan-{0}-{1}' -f $name.ToLowerInvariant(), $Now.ToString('yyyyMMdd-HHmmss'))
    if (-not (Test-MspkiGuiPathInside -Path $path -Root $AllowedRoot)) { return '' }
    return $path
}

function Invoke-MspkiGuiMigrationJob {
    <#
    .SYNOPSIS
    The planner's work off the window's thread, one request at a time (the window's background worker, or inline in a test): MigList
    (the servers of the run, the engine's word table and a plan the run already holds), MigPlan (a plan for one server), MigImport (a
    results file made on the offline root), MigCompare (the run made before the move) and MigExport (the plan as Markdown, HTML and
    JSON). Every one calls the engine's own function; none contacts a server, and the only write is the export, into the folder given.
    Never throws: a failure comes back as Error, in plain words.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][hashtable]$Request)
    $o = $Request.Options
    $r = [ordered]@{ Kind = [string]$Request.Kind; Gen = $Request.Gen; Seq = $o.Seq; Error = '' }
    try {
        $mod = Get-Module -Name MspkiHealthCheck
        if ($null -eq $mod -and $global:MspkiModulePath) { Import-Module -Name $global:MspkiModulePath -ErrorAction Stop; $mod = Get-Module -Name MspkiHealthCheck }
        if ($null -eq $mod) { throw 'The planner is part of the health check engine, and the engine could not be loaded.' }
        $d = $o.Data
        $res = $(if ($null -ne $d) { [pscustomobject]@{ RunInfo = $d.RunInfo; Inventory = $d.Inventory; Graph = $d.Graph; Findings = @($d.Findings) } } else { $null })
        $kb = & $mod { Get-MspkiMigrationKnowledge }
        $know = @{ Words = $kb.Words; Cards = $kb.Cards; Consumers = @($kb.Consumers); NetworkNote = [string]$kb.NetworkNote; Limit = [string](& $mod { $script:MspkiOfflineEvidenceLimit }) }
        # The view of a plan is built here too (it takes a few hundred milliseconds), with the reader's ticks of each CA of the server.
        $viewOf = {
            param($plan, [int]$index)
            $ticks = @()
            $pl = @(Get-MspkiGuiMigrationProp $plan 'Plans' | Where-Object { $null -ne $_ })
            if ($index -ge 0 -and $index -lt $pl.Count -and $null -ne $o.Done) {
                $key = Get-MspkiGuiMigrationDoneKey -SubjectId ([string](Get-MspkiGuiMigrationProp (Get-MspkiGuiMigrationProp $plan 'Subject') 'Id')) -CA ([string](Get-MspkiGuiMigrationProp $pl[$index] 'CA'))
                if ($o.Done.ContainsKey($key)) { $ticks = @($o.Done[$key]) }
            }
            Get-MspkiGuiMigrationView -Plan $plan -PlanIndex $index -Words $know.Words -Knowledge $know -Done $ticks -ReadOnly:([bool]$o.ReadOnly)
        }
        switch ([string]$Request.Kind) {
            'MigList' {
                $r.Knowledge = $know
                $r.Candidates = @(& $mod { param($x) Get-MspkiMigrationCandidate -Results $x } $res)
                $r.Servers = @(Get-MspkiGuiMigrationServer -Candidates $r.Candidates -Inventory $(if ($null -ne $d) { $d.Inventory } else { $null }) -Words $know.Words)
                # The earlier runs kept in the output folder, for "before and after" (the files are listed, never opened).
                $r.Runs = @()
                if ([string]$o.Root) { try { $r.Runs = @(Get-MspkiGuiMigrationBeforeRun -Files @(Find-MspkiGuiRunFile -Root ([string]$o.Root) -Max 60) -Current ([string]$o.Current)) } catch { $r.Runs = @() } }
                # A plan the run itself made (it was started with the planner's option) is shown at once.
                $stored = $null
                if ($null -ne $d -and $null -ne $d.Inventory -and $null -ne $d.Inventory.PSObject.Properties['MigrationPlan']) { $stored = $d.Inventory.MigrationPlan }
                if ($null -ne $stored -and $null -ne (Get-MspkiGuiMigrationProp $stored 'Plans') -and @(Get-MspkiGuiMigrationProp $stored 'Plans').Count -gt 0) { $r.Stored = $stored; $r.View = & $viewOf $stored 0 }
            }
            'MigPlan' {
                $r.Server = [string]$o.Server
                $r.Plan = & $mod { param($x, $s, $t, $os, $ev) New-MspkiMigrationPlan -Results $x -Server $s -TargetHost $t -TargetOS $os -OfflineRootEvidence $ev } $res ([string]$o.Server) ([string]$o.TargetHost) ([string]$o.TargetOS) $o.Evidence
                $r.View = & $viewOf $r.Plan 0
            }
            'MigView' { $r.Plan = $o.Plan; $r.View = & $viewOf $o.Plan ([int]$o.PlanIndex) }
            'MigImport' { $r.Evidence = & $mod { param($p, $x) Import-MspkiOfflineRootEvidence -Path $p -Results $x } ([string]$o.Path) $res }
            'MigCompare' { $r.Compare = & $mod { param($p, $plan, $x) Compare-MspkiMigrationBeforeFile -Path $p -Plan $plan -Results $x } ([string]$o.Path) $o.Plan $res; $r.Path = [string]$o.Path }
            'MigExport' {
                $r.Folder = [string]$o.Folder
                $r.Files = @(& $mod { param($f, $plan, $cmp) [void](Use-MspkiOutputFolder -Path $f); Write-MspkiMigrationExport -Folder $f -Plan $plan -Comparison $cmp } ([string]$o.Folder) $o.Plan $o.Comparison)
            }
        }
    }
    catch { $r.Error = [string]$_.Exception.Message }
    return [pscustomobject]$r
}
