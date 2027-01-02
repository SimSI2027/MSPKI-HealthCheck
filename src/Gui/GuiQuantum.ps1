# GUI-8 Priority 2 (docs/PQC-DESIGN.md section 8; docs/GUI-DESIGN.md section 18), pure side: the view model of the "Quantum Readiness"
# page. Everything is built from Inventory.QuantumReadiness, the model the engine already produces (PQC-1; src\Analyzers\QuantumReadiness.ps1):
# nothing is computed again here, no class is guessed, and nothing is contacted. Quantum Readiness is planning information: it never
# changes the PKI score or the exit code, and it has no fix scripts (owner decision D53). The window side is GuiQuantumPage.ps1.

# The five classes of the engine (QuantumReadiness.psd1, Classes), each with a tone AND an icon: colour never carries the meaning alone.
$script:MspkiGuiQuantumClass = @{
    PostQuantum       = @{ Tone = 'Good'; Code = 0xEA18; Order = 1 }
    Composite         = @{ Tone = 'Info'; Code = 0xE71B; Order = 2 }
    QuantumVulnerable = @{ Tone = 'Warn'; Code = 0xE823; Order = 3 }
    WeakToday         = @{ Tone = 'Bad'; Code = 0xE7BA; Order = 5 }
    Unknown           = @{ Tone = 'Neutral'; Code = 0xE9CE; Order = 4 }
}
# The columns of the inventory table: the row's property, the heading, and whether it sorts as a date.
$script:MspkiGuiQuantumColumns = @(
    @{ Key = 'Name'; Head = 'Certificate or CRL' }, @{ Key = 'ItemText'; Head = 'Item' }, @{ Key = 'ClassLabel'; Head = 'Class' }, @{ Key = 'KeyText'; Head = 'Key' },
    @{ Key = 'SignatureText'; Head = 'Signature' }, @{ Key = 'Hierarchy'; Head = 'Hierarchy' }, @{ Key = 'Touchpoint'; Head = 'Found at' },
    @{ Key = 'ValidToText'; Head = 'Valid to' }, @{ Key = 'AfterText'; Head = '2030 and 2035' }
)

# Where an item was found, in words (the engine's short names stay in the exports).
$script:MspkiGuiQuantumTouchpoint = @{
    AD = 'Active Directory'; CA = 'The CA itself'; AIA = 'CA certificate address (AIA)'; CDP = 'CRL address (CDP)'; OCSP = 'OCSP responder'; TLS = 'TLS server'
    NDES = 'NDES'; WatchList = 'Watch-list'; ThisComputer = 'This computer'
}

function Get-MspkiGuiQuantumTouchpointText {
    # Where an item was found, in words; a name the window does not know is shown as it is.
    param([AllowEmptyString()][string]$Touchpoint = '')
    if ($script:MspkiGuiQuantumTouchpoint.ContainsKey($Touchpoint)) { return [string]$script:MspkiGuiQuantumTouchpoint[$Touchpoint] }
    return $Touchpoint
}

function Get-MspkiGuiQuantumItemText {
    # What an inventory row is, in words: "Root CA certificate", "CRL", "Delta CRL", "OCSP answer", "TLS server certificate".
    param([AllowEmptyString()][string]$Item = '', [AllowEmptyString()][string]$Role = '')
    switch ($Item) {
        'CRL' { return 'CRL' }
        'DeltaCRL' { return 'Delta CRL' }
        'OcspResponse' { return 'OCSP answer' }
    }
    switch -Regex ($Role) {
        '^Root$' { return 'Root CA certificate' }
        '^CA$' { return 'CA certificate' }
        '^(Leaf|)$' { return 'Certificate' }
        '^RA$' { return 'Registration authority certificate (NDES)' }
        '^KRA$' { return 'Key recovery agent certificate' }
        '^OCSP' { return 'OCSP signing certificate' }
        '^TLS' { return 'TLS server certificate' }
    }
    return ('{0} certificate' -f $Role)
}

function Format-MspkiGuiQuantumText {
    <#
    .SYNOPSIS
    Engine text for people: a count written with a bracketed plural ending (the letter s, or ies, in brackets after the noun) becomes
    "3 CA hosts" or "8 copies" ("1 CA host"), and ISO
    times are written the window's way. Display only: the finding, the report and the exports keep the engine's text. Pure.
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][AllowNull()][string]$Text)
    if (-not $Text) { return '' }
    $t = [regex]::Replace($Text, '(\d+) ((?:[A-Za-z-]+ ){0,3}?[A-Za-z-]*)y\(ies\)', { param($m) '{0} {1}{2}' -f $m.Groups[1].Value, $m.Groups[2].Value, $(if ($m.Groups[1].Value -eq '1') { 'y' } else { 'ies' }) })
    $t = [regex]::Replace($t, '(\d+) ((?:[A-Za-z-]+ ){0,3}?[A-Za-z-]+)\(s\)', { param($m) '{0} {1}{2}' -f $m.Groups[1].Value, $m.Groups[2].Value, $(if ($m.Groups[1].Value -eq '1') { '' } else { 's' }) })
    # A count the sentence does not give ("and responder certificate(s)") is written as a plural.
    $t = $t.Replace('y(ies)', 'ies').Replace('(s)', 's')
    return (Format-MspkiGuiTextTimes -Text $t)
}

function Get-MspkiGuiQuantumModel {
    <#
    .SYNOPSIS
    Inventory.QuantumReadiness of the results on show, or $null (results written before the section existed, or a run that stopped
    before it was built). Pure.
    #>
    [CmdletBinding()]
    param([AllowNull()]$Inventory)
    if ($null -eq $Inventory -or $null -eq $Inventory.PSObject.Properties['QuantumReadiness'] -or $null -eq $Inventory.QuantumReadiness) { return $null }
    $m = $Inventory.QuantumReadiness
    if ($null -eq $m.PSObject.Properties['Stage'] -or $null -eq $m.Stage) { return $null }
    return $m
}

function Get-MspkiGuiQuantumClassPill {
    <#
    .SYNOPSIS
    The pill of a class (label, tone and icon). The label is the engine's own (Classes of the model); an id the engine does not list
    is shown as "Unknown", never guessed. Pure.
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][string]$Class = '', [AllowNull()]$Classes = $null)
    $id = $(if ($script:MspkiGuiQuantumClass.ContainsKey($Class)) { $Class } else { 'Unknown' })
    $label = ''
    foreach ($c in @($Classes)) { if ($null -ne $c -and [string]$c.Id -eq $id) { $label = [string]$c.Label } }
    if (-not $label) { $label = @{ PostQuantum = 'Post-quantum'; Composite = 'Composite'; QuantumVulnerable = 'Quantum-vulnerable'; WeakToday = 'Weak today'; Unknown = 'Unknown' }[$id] }
    $s = $script:MspkiGuiQuantumClass[$id]
    return (New-MspkiGuiPill -Text $label -Tone $s.Tone -Code $s.Code)
}

function Format-MspkiGuiQuantumDay {
    # "12 Mar 2027" (UTC) from the model's ISO text; '' when there is none.
    param([AllowNull()]$Value)
    if ($null -eq $Value -or -not [string]$Value) { return '' }
    $d = ConvertTo-MspkiGuiDateTime -Value $Value
    if ($null -eq $d) { return [string]$Value }
    return $d.ToString('d MMM yyyy', [System.Globalization.CultureInfo]::InvariantCulture)
}

function Get-MspkiGuiQuantumAfterText {
    <#
    .SYNOPSIS
    What a quantum-vulnerable (or weak) item's end date means against the two NIST dates, in words: "valid after 2035", "valid after
    2030", "ends before 2031". "not affected" for a post-quantum or composite item (the two dates are about quantum-vulnerable
    signatures), and '' when the date is unknown. Pure.
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][string]$Class = '', [AllowNull()]$After2030 = $null, [AllowNull()]$After2035 = $null)
    if ($Class -in @('PostQuantum', 'Composite')) { return 'not affected' }
    if ($null -eq $After2030 -and $null -eq $After2035) { return '' }
    if (ConvertTo-MspkiGuiFlag $After2035) { return 'valid after 2035' }
    if (ConvertTo-MspkiGuiFlag $After2030) { return 'valid after 2030' }
    return 'ends before 2031'
}

function Get-MspkiGuiQuantumStage {
    <#
    .SYNOPSIS
    The stage stepper: the four stages with the state of each in words and an icon ("Reached", "You are here", "Next", "Later"), the
    criteria of each with "met", "not met" or "could not check", the headline ("Stage 1 of 4: Know"), the note of a partial stage
    (what was not read, with the right that unlocks it, in the engine's own words) and the one next step. Pure.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Model)
    $st = $Model.Stage
    $num = [int]$st.Number
    $steps = New-Object System.Collections.ArrayList
    $all = @($Model.Stages | Where-Object { $null -ne $_ } | Sort-Object { [int]$_.Number })
    foreach ($s in $all) {
        $n = [int]$s.Number
        $meaning = $(if ($null -ne $s.PSObject.Properties['Meaning']) { [string]$s.Meaning } else { '' })
        $state = 'Later'; $word = 'Later'; $tone = 'Neutral'; $code = 0xEA3A
        if ($n -lt $num) { $state = 'Reached'; $word = 'Reached'; $tone = 'Good'; $code = 0xE73E }
        elseif ($n -eq $num) { $state = 'Current'; $word = 'You are here'; $tone = 'Info'; $code = 0xE81D }
        elseif ($n -eq ($num + 1)) { $state = 'Next'; $word = 'Next'; $tone = 'Neutral'; $code = 0xE72A }
        $crit = @(foreach ($c in @($s.Criteria)) {
                if ($null -eq $c) { continue }
                $met = $null; if ($null -ne $c.PSObject.Properties['Met'] -and $null -ne $c.Met) { $met = [bool](ConvertTo-MspkiGuiFlag $c.Met) }
                $mw = $(if ($met -eq $true) { 'Met' } elseif ($met -eq $false) { 'Not met' } else { 'Could not check' })
                $pill = $(if ($met -eq $true) { New-MspkiGuiPill -Text $mw -Tone Good -Code 0xE73E } elseif ($met -eq $false) { New-MspkiGuiPill -Text $mw -Tone Neutral -Code 0xE711 } else { New-MspkiGuiPill -Text $mw -Tone Admin -Code 0xE9CE })
                $ev = Format-MspkiGuiQuantumText -Text ([string]$c.Evidence)
                [pscustomobject][ordered]@{ Text = [string]$c.Text; Met = $met; MetText = $mw; Pill = $pill; Evidence = $ev; EvidenceText = $(if ($ev) { '({0})' -f $ev } else { '' })
                    AutomationName = ('{0}: {1}{2}' -f $mw, [string]$c.Text, $(if ($ev) { ' (' + $ev + ')' } else { '' })) }
            })
        [void]$steps.Add([pscustomobject][ordered]@{
                Number = $n; Name = [string]$s.Name; Meaning = $meaning; HasMeaning = [bool]$meaning; State = $state; StateText = $word; Tone = $tone; Glyph = [string][char]$code
                IsCurrent = ($state -eq 'Current'); IsReached = ($state -eq 'Reached'); IsLast = ($n -eq [int]$all[-1].Number)
                Criteria = $crit; HasCriteria = ($crit.Count -gt 0)
                CriteriaText = ((@($crit | ForEach-Object { '{0}: {1}' -f $_.Text, $_.MetText.ToLowerInvariant() })) -join '; ')
                AutomationName = ('Stage {0}, {1}: {2}{3}' -f $n, [string]$s.Name, $word, $(if ($meaning) { '. ' + $meaning } else { '' }))
            })
    }
    $partial = [bool](ConvertTo-MspkiGuiFlag $st.Partial)
    $reasons = @(@($st.PartialReasons) | Where-Object { $_ } | ForEach-Object { $t = Format-MspkiGuiQuantumText -Text ([string]$_); $t.Substring(0, 1).ToUpperInvariant() + $t.Substring(1) + $(if ($t -match '[.!?]$') { '' } else { '.' }) })
    # Why the PKI is where it is: what the stage reached was judged on, and what the next stage needs (each line met, not met or could not check).
    $groups = New-Object System.Collections.ArrayList
    foreach ($s in $steps) {
        if (-not $s.HasCriteria) { continue }
        if ($s.State -eq 'Current') { [void]$groups.Add([pscustomobject][ordered]@{ Stage = $s.Number; Title = ('Stage {0}, {1}, is reached because' -f $s.Number, $s.Name); Criteria = $s.Criteria }) }
        elseif ($s.State -eq 'Next') { [void]$groups.Add([pscustomobject][ordered]@{ Stage = $s.Number; Title = ('Stage {0}, {1}, needs' -f $s.Number, $s.Name); Criteria = $s.Criteria }) }
    }
    $headline = $(if ($num -gt 0) { 'Stage {0} of {1}: {2}' -f $num, $all.Count, [string]$st.Name } else { 'Stage 1 not reached yet' })
    if ($partial) { $headline += ' (partial)' }
    # D100: which stage holds the PKI back, and what a later stage already shows; nothing in results of an older version.
    $notes = @(foreach ($n in 'Held', 'Already') { if ($null -ne $st.PSObject.Properties[$n]) { @($st.$n) | Where-Object { $_ } | ForEach-Object { Format-MspkiGuiQuantumText -Text ([string]$_) } } })
    return [pscustomobject][ordered]@{
        Number = $num; Name = [string]$st.Name; Headline = $headline; Notes = $notes; HasNotes = ($notes.Count -gt 0); Partial = $partial; PartialReasons = $reasons
        PartialTitle = $(if ($partial) { 'Partial: this run could not read everything the stage is judged on' } else { '' })
        NextStep = [string]$st.NextStep; Steps = $steps.ToArray(); CriteriaGroups = $groups.ToArray(); HasCriteriaGroups = ($groups.Count -gt 0)
        Pill = $(if ($partial) { New-MspkiGuiPill -Text 'Partial evidence' -Tone Admin -Code 0xE72E } else { $null })
    }
}

function Get-MspkiGuiQuantumTimeline {
    <#
    .SYNOPSIS
    The timeline: the years of the axis, the two NIST lines, and one row per CA certificate. A row's bar is given as five widths (the
    gap before it, its part up to the end of 2030, its part up to the end of 2035, its part after 2035, the gap after it) in "star"
    units of the axis, so the window lays it out without measuring. The class is on every row in words and with an icon, and so is
    what the end date means ("valid after 2035"). A bar that starts before the axis or ends after it says so. Pure.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Model)
    $tl = $Model.Timeline
    $from = [int]$tl.From; $to = [int]$tl.To
    if ($to -lt $from) { $to = $from }
    $utc = [DateTimeKind]::Utc
    $a0 = [DateTime]::new($from, 1, 1, 0, 0, 0, $utc); $a1 = [DateTime]::new($to + 1, 1, 1, 0, 0, 0, $utc)
    $total = ($a1 - $a0).TotalDays
    $inv = [System.Globalization.CultureInfo]::InvariantCulture
    $star = { param([double]$days) if ($days -le 0) { '0' } else { ([math]::Round($days / $total * 1000, 2)).ToString($inv) + '*' } }
    # The lines: "after 2030" starts with 2031, so its line stands at the end of the 2030 column (the engine's own dates).
    $lines = @(foreach ($l in @($tl.Lines)) { if ($null -ne $l) { [pscustomobject][ordered]@{ Year = [int]$l.Year; Label = [string]$l.Label; Short = ('After {0}' -f [int]$l.Year) } } })
    $cut1 = [DateTime]::new(2031, 1, 1, 0, 0, 0, $utc); $cut2 = [DateTime]::new(2036, 1, 1, 0, 0, 0, $utc)
    $years = @(foreach ($y in $from..$to) { [pscustomobject][ordered]@{ Year = $y; Text = [string]$y; LineAfter = (@($lines | Where-Object { $_.Year -eq $y }).Count -gt 0); IsLast = ($y -eq $to) } })
    $clamp = { param([DateTime]$d) if ($d -lt $a0) { $a0 } elseif ($d -gt $a1) { $a1 } else { $d } }
    $rows = New-Object System.Collections.ArrayList
    $lastHier = $null
    foreach ($b in @($tl.Bars)) {
        if ($null -eq $b) { continue }
        $class = [string]$b.Class
        $pill = Get-MspkiGuiQuantumClassPill -Class $class -Classes $Model.Classes
        $vf = ConvertTo-MspkiGuiDateTime -Value $b.ValidFrom; $vt = ConvertTo-MspkiGuiDateTime -Value $b.ValidTo
        $w = @('0', '0', '0', '0', '1*'); $place = 'NoDates'
        if ($null -ne $vf -and $null -ne $vt -and $vt -gt $vf) {
            if ($vt -le $a0) { $place = 'Before' }
            elseif ($vf -ge $a1) { $place = 'After' }
            else {
                $place = 'Inside'
                $s = & $clamp $vf; $e = & $clamp $vt
                $e1 = $(if ($e -lt $cut1) { $e } else { $cut1 }); $s2 = $(if ($s -gt $cut1) { $s } else { $cut1 }); $e2 = $(if ($e -lt $cut2) { $e } else { $cut2 }); $s3 = $(if ($s -gt $cut2) { $s } else { $cut2 })
                $w = @((& $star ($s - $a0).TotalDays), (& $star ($e1 - $s).TotalDays), (& $star ($e2 - $s2).TotalDays), (& $star ($e - $s3).TotalDays), (& $star ($a1 - $e).TotalDays))
            }
        }
        # The three parts of the bar: a quantum-vulnerable certificate is quiet up to 2030, full from 2031 and marked from 2036; every
        # other class has one colour (the class), since the two dates are about quantum-vulnerable signatures only.
        $tone = [string]$pill.Tone
        $tones = @($tone, $tone, $tone); $quiet = $false
        if ($class -eq 'QuantumVulnerable') { $tones = @('Warn', 'Warn', 'Bad'); $quiet = $true }
        $after = Get-MspkiGuiQuantumAfterText -Class $class -After2030 $b.After2030 -After2035 $b.After2035
        $afterPill = $null
        if ($after -eq 'valid after 2035') { $afterPill = New-MspkiGuiPill -Text 'Valid after 2035' -Tone Bad -Code 0xE7BA }
        elseif ($after -eq 'valid after 2030') { $afterPill = New-MspkiGuiPill -Text 'Valid after 2030' -Tone Warn -Code 0xE7BA }
        $until = Format-MspkiGuiQuantumDay -Value $b.ValidTo; $since = Format-MspkiGuiQuantumDay -Value $b.ValidFrom
        $span = $(switch ($place) {
                'Before' { 'ended {0}, before the timeline starts' -f $until }
                'After' { 'starts {0}, after the timeline ends' -f $since }
                'NoDates' { 'its dates were not read' }
                default { $(if ($null -ne $vt -and $vt -gt $a1) { 'valid until {0} (beyond {1})' -f $until, $to } else { 'valid until {0}' -f $until }) }
            })
        $role = $(if ([string]$b.Role -eq 'Root') { 'Root CA certificate' } else { 'CA certificate' })
        $hier = [string]$b.Hierarchy
        $crypto = (@([string]$b.KeyText, [string]$b.SignatureText) | Where-Object { $_ }) -join ' / '
        [void]$rows.Add([pscustomobject][ordered]@{
                Id = [string]$b.Id; Name = [string]$b.Name; Hierarchy = $hier; ShowHierarchy = ($hier -ne $lastHier); HierarchyText = $(if ($hier) { 'Hierarchy of ' + $hier } else { 'No hierarchy found' })
                RoleText = $role; Class = $class; ClassPill = $pill; AfterPill = $afterPill; HasAfterPill = ($null -ne $afterPill); CryptoText = $crypto
                SpanText = $span; Place = $place; HasBar = ($place -eq 'Inside')
                W0 = $w[0]; WA = $w[1]; WB = $w[2]; WC = $w[3]; W4 = $w[4]; ToneA = $tones[0]; ToneB = $tones[1]; ToneC = $tones[2]; QuietA = $quiet
                StartsBefore = ($null -ne $vf -and $vf -lt $a0 -and $place -eq 'Inside'); EndsAfter = ($null -ne $vt -and $vt -gt $a1 -and $place -eq 'Inside')
                Tip = ('{0}: {1} to {2}. {3}{4}. Select to open the certificate.' -f [string]$b.Name, $since, $until, [string]$pill.Text, $(if ($after) { ', ' + ($after -replace '^not affected$', 'not affected by the 2030 and 2035 dates') } else { '' }))
                AutomationName = ('{0}, {1}, {2}, {3}{4}, {5}' -f [string]$b.Name, $role, [string]$pill.Text, $crypto, $(if ($after) { ', ' + ($after -replace '^not affected$', 'not affected by the 2030 and 2035 dates') } else { '' }), $span)
            })
        $lastHier = $hier
    }
    $legend = @(
        [pscustomobject]@{ Tone = 'Warn'; Quiet = $true; Text = 'Quantum-vulnerable, up to the end of 2030' }
        [pscustomobject]@{ Tone = 'Warn'; Quiet = $false; Text = '2031 to 2035: deprecated' }
        [pscustomobject]@{ Tone = 'Bad'; Quiet = $false; Text = 'After 2035: disallowed' }
        [pscustomobject]@{ Tone = 'Good'; Quiet = $false; Text = 'Post-quantum' }
    )
    return [pscustomobject][ordered]@{
        From = $from; To = $to; Years = $years; Lines = $lines; Rows = $rows.ToArray(); HasRows = ($rows.Count -gt 0); Legend = $legend
        Title = ('CA certificates, {0} to {1}' -f $from, $to)
        EmptyText = 'This run found no CA certificate to draw.'
        # The widths of the three zones of the axis (to the end of 2030, to the end of 2035, the rest), for the lines behind the rows.
        ZoneA = (& $star ($(if ($cut1 -lt $a1) { $cut1 } else { $a1 }) - $a0).TotalDays); ZoneB = (& $star ([math]::Max(0.0, (($(if ($cut2 -lt $a1) { $cut2 } else { $a1 })) - $(if ($cut1 -lt $a1) { $cut1 } else { $a1 })).TotalDays)))
        ZoneC = (& $star ([math]::Max(0.0, ($a1 - $(if ($cut2 -lt $a1) { $cut2 } else { $a1 })).TotalDays)))
    }
}

function Get-MspkiGuiQuantumHierarchy {
    <#
    .SYNOPSIS
    One card per hierarchy: its fact (Classical, Mixed, Post-quantum or Not classified) with an icon, the sentence behind the fact
    (the weakest link of a mixed chain, or the engine's note), its chain as algorithm chips from the root down, and the signatures of
    its CRLs. Pure.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Model)
    $out = New-Object System.Collections.ArrayList
    foreach ($h in @($Model.Hierarchies)) {
        if ($null -eq $h) { continue }
        $fact = [string]$h.Fact
        $pill = switch ($fact) {
            'PostQuantum' { New-MspkiGuiPill -Text 'Post-quantum' -Tone Good -Code 0xEA18 }
            'Mixed' { New-MspkiGuiPill -Text 'Mixed' -Tone Info -Code 0xE71B }
            'Classical' { New-MspkiGuiPill -Text 'Classical' -Tone Warn -Code 0xE823 }
            default { New-MspkiGuiPill -Text 'Not classified' -Tone Neutral -Code 0xE9CE }
        }
        $meaning = switch ($fact) {
            'PostQuantum' { 'Every certificate signature from the root down is post-quantum.' }
            'Mixed' { 'Part of this chain is post-quantum, but a quantum-vulnerable signature above it decides its strength.' }
            'Classical' { 'Every signature in this chain is quantum-vulnerable: fine today, to be replaced by a post-quantum hierarchy.' }
            default { 'The run could not name every algorithm of this chain, so it is not classified (never guessed).' }
        }
        $chips = @(foreach ($c in @($h.Chain)) {
                if ($null -eq $c) { continue }
                $cp = Get-MspkiGuiQuantumClassPill -Class ([string]$c.Class) -Classes $Model.Classes
                $depth = [int]$c.Depth
                [pscustomobject][ordered]@{
                    Name = [string]$c.Name; Role = [string]$c.Role; Depth = $depth; Indent = ([math]::Min(4, $depth) * 24); IndentMargin = ('{0},0,0,6' -f ([math]::Min(4, $depth) * 24)); IsRoot = ($depth -eq 0)
                    Text = [string]$c.Text; KeyText = [string]$c.KeyText; SignatureText = [string]$c.SignatureText; ClassPill = $cp; Tone = [string]$cp.Tone; Glyph = [string]$cp.Glyph
                    Thumbprint = [string]$c.Thumbprint; Until = (Format-MspkiGuiQuantumDay -Value $c.NotAfter)
                    AutomationName = ('{0}, {1}, key {2}, signature {3}, {4}. Open the certificate.' -f [string]$c.Name, [string]$c.Role, [string]$c.KeyText, [string]$c.SignatureText, [string]$cp.Text)
                }
            })
        $crl = ''
        if ([int]$h.CrlCount -gt 0) { $crl = '{0} read in this run, signed with {1}' -f (Format-MspkiGuiCount -Count ([int]$h.CrlCount) -Singular 'CRL'), ((@($h.CrlSignatures) | Where-Object { $_ }) -join ', ') }
        else { $crl = 'No CRL of this hierarchy was read in this run.' }
        [void]$out.Add([pscustomobject][ordered]@{
                Root = [string]$h.Root; Title = ('Hierarchy of ' + [string]$h.Root); Fact = $fact; FactPill = $pill; Meaning = $meaning
                WeakestLink = $(if ([string]$h.WeakestLink) { 'Weakest link: ' + [string]$h.WeakestLink + '.' } else { '' }); HasWeakestLink = [bool][string]$h.WeakestLink
                Note = [string]$h.Note; HasNote = [bool][string]$h.Note
                Chips = $chips; HasChips = ($chips.Count -gt 0); EmptyText = 'No CA certificate of this hierarchy was read.'; CrlText = $crl
                AutomationName = ('Hierarchy of {0}: {1}' -f [string]$h.Root, [string]$pill.Text)
            })
    }
    return $out.ToArray()
}

function Get-MspkiGuiQuantumInventory {
    <#
    .SYNOPSIS
    The rows of the inventory table (every certificate and CRL the run saw, with its class in words) and the choices of its four
    filters (class, family, hierarchy, where it was found), each with "All" first. Pure.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Model)
    $rows = New-Object System.Collections.ArrayList
    $n = 0
    foreach ($r in @($Model.Inventory.Rows)) {
        if ($null -eq $r) { continue }
        $n++
        $class = [string]$r.Class
        $pill = Get-MspkiGuiQuantumClassPill -Class $class -Classes $Model.Classes
        # The row is named by the certificate's or CRL's own subject. (RelatedCA is the CA it was found for: a root certificate
        # downloaded from a sub CA's AIA address is still the root.)
        $subject = [string]$r.Subject
        $cn = ''; if ($subject -match '(?i)(?:^|,)\s*CN=([^,]+)') { $cn = $Matches[1].Trim() }
        $name = $(if ($cn) { $cn } elseif ($subject) { $subject } else { [string]$r.RelatedCA })
        $item = Get-MspkiGuiQuantumItemText -Item ([string]$r.Item) -Role ([string]$r.Role)
        $family = [string]$r.SignatureFamily; if (-not $family) { $family = [string]$r.KeyFamily }
        $families = @(@([string]$r.KeyFamily, [string]$r.SignatureFamily) | Where-Object { $_ } | Select-Object -Unique)
        $after = Get-MspkiGuiQuantumAfterText -Class $class -After2030 $r.After2030 -After2035 $r.After2035
        $to = ConvertTo-MspkiGuiDateTime -Value $r.ValidTo
        # GUI-9: where the row was found, as the line under the name says it when the "Found at" column has no room.
        $place = Get-MspkiGuiQuantumTouchpointText -Touchpoint ([string]$r.Touchpoint)
        [void]$rows.Add([pscustomobject][ordered]@{
                Seq = $n; Name = $name; ItemText = $item; Class = $class; ClassLabel = [string]$pill.Text; ClassTone = [string]$pill.Tone; ClassGlyph = [string]$pill.Glyph
                ClassOrder = [int]$script:MspkiGuiQuantumClass[$(if ($script:MspkiGuiQuantumClass.ContainsKey($class)) { $class } else { 'Unknown' })].Order
                KeyText = [string]$r.KeyParameter; SignatureText = [string]$r.SignatureAlgorithm; Families = $families; FamilyText = ($families -join ', ')
                Hierarchy = [string]$r.Hierarchy; Touchpoint = (Get-MspkiGuiQuantumTouchpointText -Touchpoint ([string]$r.Touchpoint)); TouchpointId = [string]$r.Touchpoint
                ValidToText = (Format-MspkiGuiQuantumDay -Value $r.ValidTo); ValidTo = $(if ($null -ne $to) { $to } else { [DateTime]::MinValue }); AfterText = $after
                Subject = $subject; Issuer = [string]$r.Issuer; SourceAddress = [string]$r.SourceAddress; Thumbprint = [string]$r.Thumbprint
                IsCaCertificate = ([string]$r.Item -eq 'Certificate' -and [string]$r.Role -in @('Root', 'CA') -and [bool][string]$r.Thumbprint)
                Say = ((@($name, $item, [string]$pill.Text, $(if ([string]$r.KeyParameter) { 'key ' + [string]$r.KeyParameter } else { '' }), $(if ([string]$r.SignatureAlgorithm) { 'signature ' + [string]$r.SignatureAlgorithm } else { '' }),
                            $(if ([string]$r.Hierarchy) { 'hierarchy ' + [string]$r.Hierarchy } else { '' }), ('found at ' + (Get-MspkiGuiQuantumTouchpointText -Touchpoint ([string]$r.Touchpoint))),
                            $(if ($null -ne $to) { 'valid to ' + (Format-MspkiGuiQuantumDay -Value $r.ValidTo) } else { '' }), ($after -replace '^not affected$', 'not affected by the 2030 and 2035 dates')) | Where-Object { $_ }) -join ', ')
                # The place first: the line stands under the name in a narrow cell, and the place is what tells two sightings apart.
                PlaceLine = $(if ($place) { 'Found at: ' + $place } else { '' }); KindPlaceLine = $(if ($place) { '{0}{1}{2}' -f $place, $script:MspkiGuiDot, $item } else { $item })
                KindPlaceTip = $(if ($place) { 'Found at: {0}{1}{2}' -f $place, $script:MspkiGuiDot, $item } else { $item })
            })
    }
    $all = $rows.ToArray()
    $choice = { param([string]$allText, [object[]]$values) @($allText) + @($values | Where-Object { $_ } | Sort-Object -Unique) }
    $classes = @('All classes') + @($all | Sort-Object ClassOrder | ForEach-Object { $_.ClassLabel } | Select-Object -Unique)
    return [pscustomobject][ordered]@{
        Rows = $all; Total = $all.Count; KeyChars = [int](@($all | ForEach-Object { ([string]$_.KeyText).Length } | Measure-Object -Maximum).Maximum); SignatureChars = [int](@($all | ForEach-Object { ([string]$_.SignatureText).Length } | Measure-Object -Maximum).Maximum)
        Classes = $classes
        Families = @(& $choice 'All families' @($all | ForEach-Object { $_.Families }))
        Hierarchies = @(& $choice 'All hierarchies' @($all | ForEach-Object { $_.Hierarchy }))
        Touchpoints = @(& $choice 'Everywhere' @($all | ForEach-Object { $_.Touchpoint }))
        Columns = @($script:MspkiGuiQuantumColumns | ForEach-Object { [pscustomobject]@{ Key = $_.Key; Head = $_.Head } })
    }
}

function Select-MspkiGuiQuantumRow {
    <#
    .SYNOPSIS
    The inventory rows that pass the filters (a filter on its "All" choice, or empty, lets everything through; the search needs every
    word somewhere in the row), sorted by one column, ascending or descending. "Valid to" sorts as a date and "Class" in the order of
    the classes, never by their spelling. Pure.
    #>
    [CmdletBinding()]
    param([AllowEmptyCollection()][object[]]$Rows = @(), [AllowEmptyString()][string]$Class = '', [AllowEmptyString()][string]$Family = '', [AllowEmptyString()][string]$Hierarchy = '',
        [AllowEmptyString()][string]$Touchpoint = '', [AllowEmptyString()][string]$Search = '', [AllowEmptyString()][string]$SortBy = 'ClassLabel', [switch]$Descending)
    $isAll = { param([string]$v) (-not $v) -or $v -like 'All *' -or $v -eq 'Everywhere' }
    $words = @(([string]$Search).ToLowerInvariant() -split '\s+' | Where-Object { $_ })
    $kept = @(foreach ($r in @($Rows)) {
            if ($null -eq $r) { continue }
            if (-not (& $isAll $Class) -and [string]$r.ClassLabel -ne $Class) { continue }
            if (-not (& $isAll $Family) -and @($r.Families) -notcontains $Family) { continue }
            if (-not (& $isAll $Hierarchy) -and [string]$r.Hierarchy -ne $Hierarchy) { continue }
            if (-not (& $isAll $Touchpoint) -and [string]$r.Touchpoint -ne $Touchpoint) { continue }
            if ($words.Count -gt 0) {
                $hay = (@($r.Name, $r.ItemText, $r.ClassLabel, $r.KeyText, $r.SignatureText, $r.Hierarchy, $r.Touchpoint, $r.ValidToText, $r.AfterText, $r.Subject, $r.Issuer, $r.SourceAddress) -join ' ').ToLowerInvariant()
                $miss = $false; foreach ($w in $words) { if (-not $hay.Contains($w)) { $miss = $true; break } }
                if ($miss) { continue }
            }
            $r
        })
    $key = $(switch ($SortBy) { 'ValidToText' { 'ValidTo' } 'ClassLabel' { 'ClassOrder' } '' { 'ClassOrder' } default { $SortBy } })
    if ($kept.Count -gt 0 -and $null -eq $kept[0].PSObject.Properties[$key]) { $key = 'ClassOrder' }
    # A stable order: the chosen column, then the order the run listed the items in.
    return @($kept | Sort-Object -Property @{ Expression = $key; Descending = [bool]$Descending }, @{ Expression = 'Seq'; Descending = $false })
}

function Get-MspkiGuiQuantumCard {
    <#
    .SYNOPSIS
    The plan cards (one per Quantum Readiness finding of the run: what was found, why it matters, what to plan, the items it is about
    and its sources) and the learning cards with their sources. A long list of items shows its first six and says how many more. Pure.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Model, [int]$MaxItems = 6)
    $src = { param($list) @(foreach ($s in @($list)) { if ($null -ne $s -and [string]$s.Url) { [pscustomobject][ordered]@{ Title = [string]$s.Title; Publisher = [string]$s.Publisher; Url = [string]$s.Url
                        Text = ('{0} ({1})' -f [string]$s.Title, [string]$s.Publisher); AutomationName = ('Copy the address of the source: {0}, {1}' -f [string]$s.Title, [string]$s.Publisher) } } }) }
    $plan = @(foreach ($c in @($Model.Cards)) {
            if ($null -eq $c) { continue }
            $items = @(@($c.Items) | Where-Object { $_ } | ForEach-Object { Format-MspkiGuiQuantumText -Text ([string]$_) })
            $shown = @($items | Select-Object -First $MaxItems)
            $sources = @(& $src $c.Sources)
            [pscustomobject][ordered]@{
                Id = [string]$c.Id; FindingId = [string]$c.FindingId; Title = [string]$c.Title; Target = [string]$c.Target
                WhatWasFound = (Format-MspkiGuiQuantumText -Text ([string]$c.WhatWasFound)); WhyItMatters = [string]$c.WhyItMatters; WhatToPlan = [string]$c.WhatToPlan
                Items = $shown; HasItems = ($shown.Count -gt 0); MoreItems = $(if ($items.Count -gt $shown.Count) { 'and {0} more: open the finding to see them all' -f ($items.Count - $shown.Count) } else { '' })
                Sources = $sources; HasSources = ($sources.Count -gt 0)
                AutomationName = ('{0}: {1}, {2}' -f [string]$c.Id, [string]$c.Title, [string]$c.Target)
            }
        })
    $learn = @(foreach ($l in @($Model.LearningCards)) {
            if ($null -eq $l) { continue }
            $sources = @(& $src $l.Sources)
            [pscustomobject][ordered]@{ Id = [string]$l.Id; Title = [string]$l.Title; Text = [string]$l.Text; Sources = $sources; HasSources = ($sources.Count -gt 0) }
        })
    return [pscustomobject][ordered]@{ Plan = $plan; HasPlan = ($plan.Count -gt 0); PlanEmptyText = 'This run produced no Quantum Readiness finding.'; Learning = $learn; HasLearning = ($learn.Count -gt 0) }
}

function Get-MspkiGuiQuantumCoverage {
    <#
    .SYNOPSIS
    What the page is based on: one row per place the engine reads (its coverage list), with the state in words and an icon ("Read",
    "Partly read", "Not read", "Needs rights", "Not used", "Not built yet") and the engine's own detail. Partial evidence is shown, never hidden:
    Partial is true when a place that matters was not read. Pure.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Model)
    $rows = @(foreach ($c in @($Model.Coverage)) {
            if ($null -eq $c) { continue }
            $pill = switch ([string]$c.State) {
                'Read' { New-MspkiGuiPill -Text 'Read' -Tone Good -Code 0xE73E }
                'NeedsRights' { New-MspkiGuiPill -Text 'Needs rights' -Tone Admin -Code 0xE72E }
                'Partial' { New-MspkiGuiPill -Text 'Partly read' -Tone Admin -Code 0xE9CE }
                'NotUsed' { New-MspkiGuiPill -Text 'Not used' -Tone Neutral -Code 0xE738 }
                'NotBuilt' { New-MspkiGuiPill -Text 'Not built yet' -Tone Neutral -Code 0xE946 }
                'NotRead' { New-MspkiGuiPill -Text 'Not read' -Tone Neutral -Code 0xE9CE }
                default { New-MspkiGuiPill -Text ([string]$c.State) -Tone Neutral -Code 0xE9CE }
            }
            $detail = Format-MspkiGuiQuantumText -Text ([string]$c.Detail)
            [pscustomobject][ordered]@{ Touchpoint = [string]$c.Touchpoint; State = [string]$c.State; Pill = $pill; Detail = $detail; Account = [string]$c.Account
                AutomationName = ('{0}: {1}. {2}' -f [string]$c.Touchpoint, [string]$pill.Text, $detail) }
        })
    $gaps = @($rows | Where-Object { $_.State -in @('NeedsRights', 'NotRead') })
    $cut = @($rows | Where-Object { $_.State -eq 'Partial' })
    $cutText = $(if ($cut.Count -gt 0) { ' {0} read only in part.' -f (Format-MspkiGuiCount -Count $cut.Count -Singular 'place was' -Plural 'places were') } else { '' })
    return [pscustomobject][ordered]@{
        Rows = $rows; HasRows = ($rows.Count -gt 0); Partial = ($gaps.Count + $cut.Count -gt 0)
        Summary = $(if ($rows.Count -eq 0) { '' } elseif ($gaps.Count + $cut.Count -eq 0) { 'Every place this page reads was read in this run.' } elseif ($gaps.Count -eq 0) { '{0} of {1} places were read.{2}' -f @($rows | Where-Object { $_.State -eq 'Read' }).Count, $rows.Count, $cutText } else { '{0} of {1} places were read; {2} not read in this run.' -f @($rows | Where-Object { $_.State -eq 'Read' }).Count, $rows.Count, (Format-MspkiGuiCount -Count $gaps.Count -Singular 'place was' -Plural 'places were') + $cutText })
        Scope = $(if ($null -ne $Model.PSObject.Properties['RelyingPartiesScope']) { [string]$Model.RelyingPartiesScope } else { '' })
    }
}

function Get-MspkiGuiQuantumColumnCount {
    <#
    .SYNOPSIS
    How many columns of cards (hierarchies, learning cards) the page has for its width: two where each gets 440 px or more, else one
    (the minimum window, 150 % scaling). Pure.
    #>
    [CmdletBinding()]
    param([double]$Width = 0)
    if ($Width -ge 892) { return 2 }
    return 1
}

function Get-MspkiGuiQuantumColumnPlan {
    <#
    .SYNOPSIS
    The widths of the inventory table's columns for the width the page has, so that the table needs no sideways scrolling and the key
    and signature columns show their longest text whole (a post-quantum key reads "ML-DSA-65 . NIST category 3", owner decision D51).
    On a narrower page the columns leave in this order: Found at, Hierarchy (both have a filter above the table), Item (it stays in
    the row's tooltip and in what a screen reader hears). The name keeps 170 px or more and takes what is left. 0 = hidden. Pure.
    -KeyChars and -SignatureChars: the longest key and signature text of the rows (characters).
    #>
    [CmdletBinding()]
    param([double]$Width = 0, [int]$KeyChars = 8, [int]$SignatureChars = 23)
    $a = $Width - 28
    $fit = { param([int]$chars, [int]$low) [int][math]::Min(200, [math]::Max($low, [math]::Round($chars * 6.6) + 20)) }
    $key = & $fit $KeyChars 88
    $sig = & $fit $SignatureChars 110
    $nameMin = 170; $nameGood = 240
    # Each column: the least it needs and the width it is given when there is room.
    # GUI-9: the class column holds its longest words whole ("Quantum-vulnerable" with its mark needs 158 px; it had 156).
    # REL-2D (C3C-13): the date column holds its widest date ("20 May 2026", 75 px) and the cell's padding (20 px); it had 92.
    $min = [ordered]@{ ItemText = 124; ClassOrder = 160; KeyText = $key; SignatureText = $sig; Hierarchy = 170; Touchpoint = 140; ValidTo = 96; AfterText = 120 }
    $good = @{ ItemText = 150; ClassOrder = 170; KeyText = $key + 10; SignatureText = $sig + 10; Hierarchy = 220; Touchpoint = 200; ValidTo = 104; AfterText = 130 }
    $p = [ordered]@{}; foreach ($k in $min.Keys) { $p[$k] = [double]$min[$k] }
    $sum = { $s = 0.0; foreach ($k in @($p.Keys)) { $s += [double]$p[$k] }; $s }
    foreach ($drop in 'Touchpoint', 'Hierarchy', 'ItemText') { if (((& $sum) + $nameMin) -gt $a) { $p[$drop] = 0.0 } }
    # Room to spare goes to the name first (up to a comfortable width), then to each column up to its good width; the name takes the rest.
    $spare = $a - $nameMin - (& $sum)
    if ($spare -gt 0) {
        $spare -= [math]::Min($spare, $nameGood - $nameMin)
        foreach ($k in 'ClassOrder', 'ItemText', 'AfterText', 'ValidTo', 'KeyText', 'SignatureText', 'Hierarchy', 'Touchpoint') {
            if ($spare -le 0) { break }
            if ([double]$p[$k] -le 0) { continue }
            $add = [math]::Min($spare, [double]$good[$k] - [double]$p[$k])
            if ($add -gt 0) { $p[$k] = [double]$p[$k] + $add; $spare -= $add }
        }
    }
    return [pscustomobject]$p
}
function Get-MspkiGuiQuantumView {
    <#
    .SYNOPSIS
    The whole "Quantum Readiness" page from the results on show: State 'Ready' with the stage, the timeline, the hierarchies, the
    inventory, the cards and the coverage; 'NoRun' before any results; 'NoSection' for results without the section (written by an
    older version, or a run that stopped early), each with a plain title and sentence. -ReadOnly (a results file opened from disk)
    only changes the words: the page has no fix scripts in any case (D53). Pure.
    #>
    [CmdletBinding()]
    param([AllowNull()]$Data, [switch]$ReadOnly, [switch]$Running)
    $note = 'Planning information. It never changes the PKI score or the exit code, and it has no fix scripts.'
    $what = 'how ready this PKI is for post-quantum cryptography: every CA certificate against the 2030 and 2035 dates, one fact per hierarchy and what to plan next'
    $o = [ordered]@{ State = 'NoRun'; EmptyTitle = $(if ($Running) { 'The run is in progress' } else { 'No results yet' })
        EmptyText = $(if ($Running) { 'This page shows {0}, when the run finishes. The Overview shows the run live.' -f $what } else { 'Run the health check, or open an earlier run, to see {0}.' -f $what })
        Note = $note; Headline = ''; Summary = ''; Stage = $null; Timeline = $null; Hierarchies = @(); Inventory = $null; Cards = $null; Coverage = $null; Classes = @(); CanExport = $false; Model = $null }
    if ($null -eq $Data) { return [pscustomobject]$o }
    $inv = $null; if ($null -ne $Data.PSObject.Properties['Inventory']) { $inv = $Data.Inventory }
    $m = Get-MspkiGuiQuantumModel -Inventory $inv
    if ($null -eq $m) {
        $o.State = 'NoSection'; $o.EmptyTitle = 'These results have no Quantum Readiness section'
        $o.EmptyText = $(if ($ReadOnly) { 'This results file was written by an older version of the tool, or its run stopped before the section was built. Run the check now to see it.' } else { 'The run stopped before the section was built. Run the health check again to see it.' })
        return [pscustomobject]$o
    }
    $o.State = 'Ready'; $o.Model = $m
    $o.Stage = Get-MspkiGuiQuantumStage -Model $m
    $o.Timeline = Get-MspkiGuiQuantumTimeline -Model $m
    $o.Hierarchies = @(Get-MspkiGuiQuantumHierarchy -Model $m)
    $o.Inventory = Get-MspkiGuiQuantumInventory -Model $m
    $o.Cards = Get-MspkiGuiQuantumCard -Model $m
    $o.Coverage = Get-MspkiGuiQuantumCoverage -Model $m
    $o.Classes = @(foreach ($c in @($m.Classes)) { if ($null -ne $c) { $p = Get-MspkiGuiQuantumClassPill -Class ([string]$c.Id) -Classes $m.Classes; [pscustomobject][ordered]@{ Id = [string]$c.Id; Pill = $p; Tone = [string]$p.Tone; Glyph = [string]$p.Glyph; Label = [string]$p.Text; Meaning = [string]$c.Meaning } } })
    $o.Headline = [string]$o.Stage.Headline
    $c = $m.Counts
    if ($null -ne $c) {
        $ca = [int]$c.CaCertificates
        $o.Summary = '{0}: {1} quantum-vulnerable, {2} valid after 2030, {3} valid after 2035, {4} post-quantum or composite.' -f (Format-MspkiGuiCount -Count $ca -Singular 'CA certificate'), [int]$c.CaQuantumVulnerable, [int]$c.CaAfter2030, [int]$c.CaAfter2035, [int]$c.CaPostQuantum
    }
    $o.CanExport = ($o.Inventory.Total -gt 0)
    return [pscustomobject]$o
}

function Get-MspkiGuiQuantumOverviewLine {
    <#
    .SYNOPSIS
    The Quantum Readiness line of the Overview: the stage in a few words, the engine's own executive sentence, and whether there is
    anything to open. $null when the results have no section. Pure.
    #>
    [CmdletBinding()]
    param([AllowNull()]$Data)
    if ($null -eq $Data -or $null -eq $Data.PSObject.Properties['Inventory']) { return $null }
    $m = Get-MspkiGuiQuantumModel -Inventory $Data.Inventory
    if ($null -eq $m) { return $null }
    $st = Get-MspkiGuiQuantumStage -Model $m
    $c = $m.Counts
    $text = ''
    if ($null -ne $c) { $text = '{0} of {1} are quantum-vulnerable; {2} valid after 2035.' -f [int]$c.CaQuantumVulnerable, (Format-MspkiGuiCount -Count ([int]$c.CaCertificates) -Singular 'CA certificate'), $(if ([int]$c.CaAfter2035 -eq 1) { '1 stays' } else { '{0} stay' -f [int]$c.CaAfter2035 }) }
    return [pscustomobject][ordered]@{ Title = 'Quantum Readiness'; Headline = [string]$st.Headline; Text = $text; NextStep = [string]$st.NextStep; Partial = [bool]$st.Partial
        Note = 'Planning information: it never changes the PKI score.'; AutomationName = ('Quantum Readiness: {0}. {1} Open the page.' -f [string]$st.Headline, $text) }
}
