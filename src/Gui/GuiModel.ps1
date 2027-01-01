# GUI data model: pure functions that turn run results (live or from results.json) into plain objects for the window.
# No WPF types here, so they can be tested without a window. The GUI only displays and filters; every check stays in the engine.

$script:MspkiGuiStatusOrder = @('Critical', 'Fail', 'Error', 'Warning', 'CouldNotCheck', 'Skipped', 'Information', 'Pass', 'NotApplicable')
$script:MspkiGuiStatusRank = @{ Critical = 7; Fail = 6; Error = 5; Warning = 4; CouldNotCheck = 3; Skipped = 3; Information = 2; Pass = 1; NotApplicable = 0 }
$script:MspkiGuiSeverityRank = @{ High = 5; Medium = 4; Low = 3; ReviewRequired = 2; Information = 1; None = 0 }
$script:MspkiGuiConfidenceRank = @{ Confirmed = 3; Referenced = 2; Inferred = 1; Unknown = 0 }
$script:MspkiGuiAllChoice = 'All'

# Engine stages in the order they run, with the label shown in the window. Used for the progress bar.
$script:MspkiGuiStages = @(
    @('Discovery:ADContext', 'Reading the forest and domain controller'),
    @('Discovery:PKIContainers', 'Reading the Public Key Services containers'),
    @('Discovery:EnterpriseCAs', 'Finding Enterprise CAs'),
    @('Discovery:TemplatesKraOid', 'Reading templates, KRA and OID objects'),
    @('Discovery:CAProperties', 'Reading CA properties'),
    @('Discovery:CACertificates', 'Merging CA certificates'),
    @('Analysis:CACertificates', 'Checking CA certificates'),
    @('Analysis:ADContainers', 'Reviewing the AD PKI containers'),
    @('Analysis:ADContainerObjects', 'Reviewing template, KRA and OID containers'),
    @('Analysis:CertPublishers', 'Checking each CA in the Cert Publishers groups'),
    @('Analysis:Templates', 'Reviewing certificate templates'),
    @('Discovery:CASettings', 'Reading the CA-side settings on the CA hosts'),
    @('Probe:Endpoints', 'Checking AIA, CDP and OCSP endpoints'),
    @('Discovery:LocalPolicy', 'Reading local enrollment policy'),
    @('Probe:EnrollmentServices', 'Checking CEP and CES endpoints'),
    @('Probe:NDES', 'Checking NDES / SCEP'),
    @('Discovery:IssuedCertificates', 'Reading what each CA issued (opt-in)'),
    @('Discovery:IntuneConnector', 'Looking for the Intune Certificate Connector'),
    @('Analysis:StaleReferences', 'Reviewing stale references'),
    @('Analysis:Hierarchy', 'Reviewing the CA hierarchy'),
    @('Analysis:LocalEvidence', 'Reading this computer''s certificates, events and policy'),
    @('Analysis:WeakCryptography', 'Checking for cryptography that is weak today'),
    @('Analysis:Identity', 'Recording endpoint identity and Web Enrollment'),
    @('Analysis:NdesCa', 'Tying each NDES to the CA it issues from'),
    @('Probe:WatchList', 'Reading the certificates of the watched addresses'),
    @('Analysis:QuantumReadiness', 'Building the Quantum Readiness inventory')
)

# Icon (Segoe MDL2 Assets code point) and tone for every status word the window shows. Icon + text, never colour alone.
$script:MspkiGuiStatusStyle = @{
    Critical = @('Bad', 0xEA39); Fail = @('Bad', 0xE711); Error = @('Admin', 0xE783); PermissionDenied = @('Admin', 0xE72E)
    Warning = @('Warn', 0xE7BA); Timeout = @('Warn', 0xE916); Skipped = @('Neutral', 0xE893); Information = @('Info', 0xE946); CouldNotCheck = @('Admin', 0xE72E)
    Pass = @('Good', 0xE73E); NotApplicable = @('Neutral', 0xE738); NotTested = @('Neutral', 0xE738); Unknown = @('Neutral', 0xE897)
}
$script:MspkiGuiConfidenceStyle = @{
    Confirmed = @('Good', 0xE73E); Referenced = @('Info', 0xE71B); Inferred = @('Warn', 0xE897); Unknown = @('Neutral', 0xE897)
}
$script:MspkiGuiSeverityStyle = @{
    High = @('Bad', 0xE7BA); Medium = @('Warn', 0xE7BA); Low = @('Info', 0xE946); ReviewRequired = @('Admin', 0xE7B3); Information = @('Neutral', 0xE946); None = @('Neutral', 0xE738)
    # FIX-7 W-32: a failing finding of an older results file whose severity was not recorded and cannot be derived.
    NotRecorded = @('Neutral', 0xE897)
}

# The words the window uses for each status, severity and confidence value (GUI-DESIGN §9, sentence case). Values not listed show as
# their own name with spaces between the words.
$script:MspkiGuiStatusWord = @{
    Fail = 'Failing'; Error = 'Check failed'; CouldNotCheck = 'Could not check'; PermissionDenied = 'Could not check'; NotApplicable = 'Not applicable'
    NotTested = 'Not tested'; Timeout = 'Timed out'; ReviewRequired = 'Review required'; NotRecorded = 'Not recorded'
}

function Get-MspkiGuiStatusKey {
    <#
    .SYNOPSIS
    The status the window shows for a finding. The engine reports "could not check" (permission denied, not supported here) as Skipped
    with a PERMISSION_DENIED or UNSUPPORTED code; the window calls that "Could not check" (lock) everywhere and keeps "Skipped" for a
    check that was skipped on purpose (D-03).
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][AllowNull()][string]$Status, [AllowEmptyString()][AllowNull()][string]$StatusCode = '')
    # FIX-1 item 2.3: NOT_TESTED (the tool could not ask at all) is "Could not check" too, never "Skipped" or "not found".
    if ($Status -eq 'Skipped' -and @('PERMISSION_DENIED', 'UNSUPPORTED', 'NOT_TESTED') -contains [string]$StatusCode) { return 'CouldNotCheck' }
    return [string]$Status
}

function Get-MspkiGuiFindingStatusKey {
    <#
    .SYNOPSIS
    Get-MspkiGuiStatusKey for one finding (its Status and StatusCode).
    #>
    [CmdletBinding()]
    param([AllowNull()]$Finding)
    if ($null -eq $Finding) { return '' }
    return (Get-MspkiGuiStatusKey -Status ([string]$Finding.Status) -StatusCode ([string]$Finding.StatusCode))
}

function Get-MspkiGuiStatusLabel {
    <#
    .SYNOPSIS
    The word the window shows for a status, severity or confidence value ("Fail" -> "Failing", "ReviewRequired" -> "Review required").
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][AllowNull()][string]$Value)
    if (-not $Value) { return '' }
    if ($script:MspkiGuiStatusWord.ContainsKey($Value)) { return [string]$script:MspkiGuiStatusWord[$Value] }
    $w = ($Value -creplace '([a-z])([A-Z])', '$1 $2')
    if ($w.Length -gt 1) { $w = $w.Substring(0, 1) + $w.Substring(1).ToLowerInvariant() }
    return $w
}

function Get-MspkiGuiReadableName {
    # A heading for people: a distinguished name inside an object's name becomes its common name ("Base CRL of CN=Example CA, DC=corp" ->
    # "Base CRL of Example CA"; "CN=web01.example.test" -> "web01.example.test"). The full name stays in the properties and in the copy text.
    param([AllowEmptyString()][AllowNull()][string]$Name)
    if (-not $Name) { return '' }
    # The parts after the common name end at the next comma (CN, OU, O, L, S, ST, C) or at the first space (DC, never spaced), so a DN
    # inside a sentence ("... DC=example at http://...") keeps the rest of the sentence.
    return [regex]::Replace($Name, '(?i)\bCN=((?:[^,\\]|\\.)+?)(?=\s*,|\s*$|\s+(?:at|in|on|from|has|is|was|for|and|with)\b)(?:\s*,\s*(?:(?:CN|OU|O|L|ST|S|C)=(?:[^,=\\]|\\.)+?(?=\s*,|\s*$)|DC=[^,\s]+))*', '$1')
}

# F-15: one display name per finding category, for every visible string (titles, actions, the executive summary, the map, the demo site).
$script:MspkiGuiCategoryWord = @{ ADContainer = 'AD container'; ADContainerObjects = 'AD objects'; EnrollmentServices = 'Enrollment services'; LocalEvidence = 'This computer'; StaleReference = 'Stale reference'
    StaleRef = 'Stale reference'; ADDependency = 'Directory access'; IntuneConnector = 'Intune connector'; WebEnrollment = 'Web enrollment'; Hierarchy = 'CA chain'; Identity = 'Host identity'; Template = 'Template'; QuantumReadiness = 'Quantum readiness' }

function Get-MspkiGuiCategoryName {
    <#
    .SYNOPSIS
    A finding category in words ("ADDependency" -> "Directory access"); short categories that are already words (CA, CRL, CDP) stay. Pure.
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][string]$Category)
    if ($script:MspkiGuiCategoryWord.ContainsKey($Category)) { return [string]$script:MspkiGuiCategoryWord[$Category] }
    return $Category
}

function Get-MspkiGuiShortTarget {
    <#
    .SYNOPSIS
    A finding's target for people: a URL becomes "host · file" ("pki28 · Example CA.crt", the first label of the host and the decoded file
    name); anything else is its readable name (Get-MspkiGuiReadableName). The full target stays in the tooltip and the properties.
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][AllowNull()][string]$Target)
    if (-not $Target) { return '' }
    $m = [regex]::Match($Target, '^(?i)(?:https?|ldaps?|file)://([^/?#:]*)(?::\d+)?(/[^?#]*)?')
    if ($m.Success) {
        $h = ($m.Groups[1].Value -split '\.')[0]
        $file = ''
        try { $file = [System.Uri]::UnescapeDataString(($m.Groups[2].Value -replace '^.*/', '')) } catch { $file = '' }
        $parts = @($h, $file) | Where-Object { $_ }
        if (@($parts).Count -gt 0) { return (@($parts) -join (' ' + [string][char]0x00B7 + ' ')) }
    }
    return (Get-MspkiGuiReadableName -Name $Target)
}

function Get-MspkiGuiFindingQualifier {
    <#
    .SYNOPSIS
    The part of a finding's title that tells it apart from others about the same object (D-11): where the copy was read
    ("at pki (HTTP)", "in AD (LDAP)", "at the CA (base CRL)") or, when the subject is the host itself, the file at that address.
    #>
    [CmdletBinding()]
    param([AllowNull()]$Finding)
    if ($null -eq $Finding) { return '' }
    $ep = [string]$Finding.Endpoint
    if (-not $ep) { return '' }
    $m = [regex]::Match($ep, '^(?i)CA property (Base|Delta)CRL')
    if ($m.Success) { return ('at the CA ({0} CRL)' -f $m.Groups[1].Value.ToLowerInvariant()) }
    $m = [regex]::Match($ep, '^(?i)(https?|ldaps?|file)://([^/?#]*)(/[^?#]*)?')
    # The target is this very address ("host · file" already says where): only the protocol is added.
    if ($ep -and [string]$Finding.Target -eq $ep -and $m.Success) { return ('({0})' -f $m.Groups[1].Value.ToUpperInvariant()) }
    if (-not $m.Success) { return '' }
    $scheme = $m.Groups[1].Value.ToUpperInvariant()
    $h = $m.Groups[2].Value
    if ($scheme -like 'LDAP*') { if (-not $h) { return ('in AD ({0})' -f $scheme) } }
    $target = [string]$Finding.Target
    if ($h -and $target -and $h.ToLowerInvariant() -eq $target.ToLowerInvariant()) {
        $file = ''
        try { $file = [System.Uri]::UnescapeDataString(($m.Groups[3].Value -replace '^.*/', '')) } catch { $file = '' }
        if ($file) { return ('{0} ({1})' -f $file, $scheme) }
        return ('({0})' -f $scheme)
    }
    $short = ($h -split '\.')[0]
    if (-not $short) { $short = $h }
    return ('at {0} ({1})' -f $short, $scheme)
}

function Get-MspkiGuiFindingTitle {
    <#
    .SYNOPSIS
    The one title of a finding for the grid, the details pane, the palette and History (D-12): the category in words, the readable name
    of what it is about (common name, never a distinguished name) and the part that tells it apart (Get-MspkiGuiFindingQualifier).
    #>
    [CmdletBinding()]
    param([AllowNull()]$Finding)
    if ($null -eq $Finding) { return '' }
    $dot = ' ' + [string][char]0x00B7 + ' '
    $cat = [string]$Finding.Category
    if ($script:MspkiGuiCategoryWord.ContainsKey($cat)) { $cat = $script:MspkiGuiCategoryWord[$cat] }
    $subject = Get-MspkiGuiShortTarget -Target ([string]$Finding.Target)
    $q = Get-MspkiGuiFindingQualifier -Finding $Finding
    $parts = @($cat, $subject, $(if ($q -notlike '(*') { $q } else { '' })) | Where-Object { $_ }
    $t = (@($parts) -join $dot)
    if ($q -like '(*' -and $t) { $t += ' ' + $q }
    if (-not $t) { $t = [string]$Finding.Id }
    return $t
}

function Format-MspkiGuiTime {
    <#
    .SYNOPSIS
    The one time format of the window (D-30): "17 Nov 2026, 08:00 UTC". Accepts a DateTime or a text date; '' when there is none.
    #>
    [CmdletBinding()]
    param([AllowNull()]$Value)
    if ($null -eq $Value -or '' -eq [string]$Value) { return '' }
    $c = [System.Globalization.CultureInfo]::InvariantCulture
    $d = [datetime]::MinValue
    if ($Value -is [datetime]) { $d = $Value.ToUniversalTime() }
    elseif (-not [datetime]::TryParse([string]$Value, $c, [System.Globalization.DateTimeStyles]'AdjustToUniversal, AssumeUniversal', [ref]$d)) { return [string]$Value }
    return ($d.ToString('d MMM yyyy, HH:mm', $c) + ' UTC')
}

function Format-MspkiGuiTextTimes {
    <#
    .SYNOPSIS
    Engine text with its ISO times ("2026-11-17T08:00:00Z") written the window's way ("17 Nov 2026, 08:00 UTC"). Only for display;
    the finding itself and the copied text keep the original.
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][AllowNull()][string]$Text)
    if (-not $Text) { return '' }
    # D-39: an older engine's developer words, as people would say them.
    $Text = $Text.Replace('(not probed in this phase)', '(not contacted in this run)')
    return [regex]::Replace($Text, '\b\d{4}-\d{2}-\d{2}T\d{2}:\d{2}(:\d{2}(\.\d+)?)?(Z|[+-]\d{2}:\d{2})\b', { param($m) Format-MspkiGuiTime -Value $m.Value })
}

function Get-MspkiGuiGridColumnPlan {
    <#
    .SYNOPSIS
    The Findings grid's column widths for the width it has (D-05): no horizontal scroll, the message always the widest column, and the
    least useful columns become an icon or step aside on narrow grids (their values stay in the details pane). 0 = hidden.
    #>
    [CmdletBinding()]
    param([double]$Width)
    $avail = [math]::Max(0, $Width - 22)
    if ($avail -ge 880) {
        $t = [math]::Round([math]::Min(320, [math]::Max(170, $avail * 0.22)))
        # A5-14: at full HD nothing in the grid is cut: the widest status ("Could not check") and category ("Intune connector") fit.
        $c = $(if ($avail -ge 1000) { 138 } else { 118 })
        # FINISH-1 B2 (AUDIT-6A A6A-12): the longest severity word ("Review required") is whole here. On the narrower plans below it
        # ends in an ellipsis and the whole word is in the cell's tooltip: there the message needs the room.
        return [pscustomobject]@{ Status = 156; Target = $t; Category = $c; Severity = 118; Confidence = 124; ConfidenceIcon = 0 }
    }
    if ($avail -ge 680) { return [pscustomobject]@{ Status = 152; Target = 160; Category = 104; Severity = 80; Confidence = 0; ConfidenceIcon = 56 } }
    # GUI-7 W-10: at the minimum window size the message had about 170 px (some 20 characters). The grid now shows what a reader scans
    # for (status, target, message: about 300 px); severity and confidence stand as pills at the top of the details pane beside it.
    return [pscustomobject]@{ Status = 148; Target = 124; Category = 0; Severity = 0; Confidence = 0; ConfidenceIcon = 0 }
}

# FINISH-1 B2 (AUDIT-6A A6A-11): the height (px) of the Findings panel below which its filters go behind the "Filters" button. With
# the filters open (two to four rows of chips and lists) a shorter panel showed four findings; behind the button it shows eight or more.
$script:MspkiGuiFindingsCompactBelow = 520.0

function Test-MspkiGuiFindingsCompact {
    <#
    .SYNOPSIS
    True when the Findings panel is so short that its filters belong behind the "Filters" button (A6A-11). 0 (not laid out yet) is false.
    #>
    [CmdletBinding()]
    param([double]$PanelHeight)
    return ($PanelHeight -gt 0 -and $PanelHeight -lt $script:MspkiGuiFindingsCompactBelow)
}

function Get-MspkiGuiFilterButtonText {
    <#
    .SYNOPSIS
    The words of the "Filters" button for the number of filters that are on: { Text; Name }. The filters may be out of sight, so the
    button never hides that some are on.
    #>
    [CmdletBinding()]
    param([int]$Count = 0)
    if ($Count -le 0) { return [pscustomobject]@{ Text = 'Filters'; Name = 'Show the filters' } }
    return [pscustomobject]@{ Text = ('Filters ({0} on)' -f $Count); Name = ('Show the filters, {0}' -f $(if ($Count -eq 1) { '1 filter is on' } else { '{0} filters are on' -f $Count })) }
}

function New-MspkiGuiPill {
    <#
    .SYNOPSIS
    A badge for the window: Text, Tone (Good, Warn, Bad, Info, Admin, Neutral) and Glyph (an icon character).
    #>
    [CmdletBinding()]
    param(
        [AllowEmptyString()][string]$Text = '',
        [ValidateSet('Good', 'Warn', 'Bad', 'Info', 'Admin', 'Neutral')][string]$Tone = 'Neutral',
        [int]$Code = 0
    )
    $g = ''
    if ($Code -gt 0) { $g = [string][char]$Code }
    return [pscustomobject][ordered]@{ Text = $Text; Tone = $Tone; Glyph = $g }
}

function Get-MspkiGuiStatusPill {
    <#
    .SYNOPSIS
    The pill (icon, tone, text) for a finding status, a severity or a confidence value.
    #>
    [CmdletBinding()]
    param(
        [AllowEmptyString()][string]$Value,
        [ValidateSet('Status', 'Severity', 'Confidence')][string]$Kind = 'Status',
        [string]$Text = ''
    )
    $t = $script:MspkiGuiStatusStyle
    if ($Kind -eq 'Severity') { $t = $script:MspkiGuiSeverityStyle }
    if ($Kind -eq 'Confidence') { $t = $script:MspkiGuiConfidenceStyle }
    if (-not $Value) { return (New-MspkiGuiPill -Text '' -Tone Neutral) }
    # D-29: a severity of None is no severity: no pill.
    if ($Kind -eq 'Severity' -and $Value -eq 'None' -and -not $Text) { return (New-MspkiGuiPill -Text '' -Tone Neutral) }
    if (-not $Text) { $Text = Get-MspkiGuiStatusLabel -Value $Value }
    if ($t.ContainsKey($Value)) { return (New-MspkiGuiPill -Text $Text -Tone $t[$Value][0] -Code $t[$Value][1]) }
    return (New-MspkiGuiPill -Text $Text -Tone Neutral -Code 0xE897)
}

function Get-MspkiGuiFindingPill {
    <#
    .SYNOPSIS
    The status pill of one finding. GUI-7 W-17: a check that could not run because a component it needs is not on this computer (the
    engine's Skipped with UNSUPPORTED) keeps the word "Could not check" and gets the component mark; the lock is for "needs rights" only.
    #>
    [CmdletBinding()]
    param([AllowNull()]$Finding)
    if ($null -eq $Finding) { return (New-MspkiGuiPill -Text '' -Tone Neutral) }
    $key = Get-MspkiGuiFindingStatusKey -Finding $Finding
    if ($key -eq 'CouldNotCheck' -and [string]$Finding.StatusCode -eq 'UNSUPPORTED') { return (New-MspkiGuiPill -Text (Get-MspkiGuiStatusLabel -Value $key) -Tone Admin -Code 0xE950) }
    return (Get-MspkiGuiStatusPill -Value $key)
}

function Get-MspkiGuiStatusOrder {
    <#
    .SYNOPSIS
    The finding statuses from most to least serious (the order of the summary tiles).
    #>
    [CmdletBinding()]
    param()
    return @($script:MspkiGuiStatusOrder)
}

function Get-MspkiGuiRank {
    <#
    .SYNOPSIS
    Sort rank of a Status, Severity or Confidence value (higher = more serious or more certain; -1 when unknown).
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][ValidateSet('Status', 'Severity', 'Confidence')][string]$Kind,
        [AllowNull()][AllowEmptyString()][string]$Value
    )
    $t = $script:MspkiGuiStatusRank
    if ($Kind -eq 'Severity') { $t = $script:MspkiGuiSeverityRank }
    if ($Kind -eq 'Confidence') { $t = $script:MspkiGuiConfidenceRank }
    if ($Value -and $t.ContainsKey($Value)) { return [int]$t[$Value] }
    return -1
}

function Get-MspkiGuiStageList {
    <#
    .SYNOPSIS
    The engine stages in run order (Name, Label), used for the progress bar.
    #>
    [CmdletBinding()]
    param()
    return @($script:MspkiGuiStages | ForEach-Object { [pscustomobject]@{ Name = $_[0]; Label = $_[1] } })
}

function Get-MspkiGuiStageLabel {
    <#
    .SYNOPSIS
    The plain-language label of an engine stage name (the name itself when it is not a known stage).
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][string]$Stage)
    foreach ($s in $script:MspkiGuiStages) { if ($s[0] -eq $Stage) { return $s[1] } }
    return $Stage
}

function Get-MspkiGuiProgressPercent {
    <#
    .SYNOPSIS
    Progress bar value (0 to 100) from the stages that have finished.
    #>
    [CmdletBinding()]
    param([AllowEmptyCollection()][string[]]$FinishedStages = @())
    $names = @($script:MspkiGuiStages | ForEach-Object { $_[0] })
    $known = @($FinishedStages | Where-Object { $_ -and ($names -contains $_) } | Select-Object -Unique)
    return [int][math]::Min(100, [math]::Floor(100 * $known.Count / $names.Count))
}

function New-MspkiGuiLogRow {
    <#
    .SYNOPSIS
    One Run Log row: the text, the level (Info, Warning, Error, Debug) and a short level tag shown as text next to the colour.
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][string]$Text, [string]$Level = 'Info')
    $tag = @{ Info = 'INFO '; Warning = 'WARN '; Error = 'ERROR'; Debug = 'DEBUG' }[$Level]
    if (-not $tag) { $tag = 'INFO ' }
    return [pscustomobject][ordered]@{ Text = $Text; Level = $Level; Tag = $tag; Search = $Text.ToLowerInvariant() }
}

function Format-MspkiGuiErrorText {
    <#
    .SYNOPSIS
    One readable line for an exception: its message and the messages of its inner exceptions (no stack trace, no file paths).
    #>
    [CmdletBinding()]
    param([AllowNull()]$Exception)
    if ($null -eq $Exception) { return 'An unknown error.' }
    $parts = New-Object System.Collections.ArrayList
    $e = $Exception
    $depth = 0
    while ($null -ne $e -and $depth -lt 5) {
        $m = ([string]$e.Message).Trim()
        if ($m -and -not $parts.Contains($m)) { [void]$parts.Add($m) }
        $e = $e.InnerException
        $depth++
    }
    if ($parts.Count -eq 0) { return ('An error of type {0}.' -f $Exception.GetType().Name) }
    return ($parts -join ' | ')
}

function ConvertTo-MspkiGuiLogRow {
    <#
    .SYNOPSIS
    Turns one progress-queue message of kind Log into a row (Text, Level) for the Run Log list.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Message)
    $level = [string]$Message.Level
    if (-not $level) { $level = 'Info' }
    return (New-MspkiGuiLogRow -Text ([string]$Message.Text) -Level $level)
}

function ConvertTo-MspkiGuiLogRowFromLine {
    <#
    .SYNOPSIS
    Turns one line of a run.log file into a row (Text, Level); the level is read from the "[LEVEL]" marker.
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][string]$Line)
    $level = 'Info'
    if ($Line -match '^\S+\s+\[(INFO|WARNING|ERROR|DEBUG)\]') {
        $level = (Get-Culture).TextInfo.ToTitleCase($Matches[1].ToLowerInvariant())
    }
    return (New-MspkiGuiLogRow -Text $Line -Level $level)
}

function Get-MspkiGuiRowSeverity {
    <#
    .SYNOPSIS
    FIX-7 W-32: the severity a Findings row shows. The finding's own severity; for a failing finding (Fail, Critical) that has none (an
    older results file): Medium for a Fail (the engine's rule since FIX-6, A6A-33, the one History compares with), else "NotRecorded".
    Pure; the finding is not changed.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param([Parameter(Mandatory = $true)]$Finding)
    $s = [string]$Finding.Severity
    if ($s -and $s -ne 'None') { return $s }
    switch ([string]$Finding.Status) {
        'Fail' { return 'Medium' }
        'Critical' { return 'NotRecorded' }
    }
    return $s
}

function ConvertTo-MspkiGuiRow {
    <#
    .SYNOPSIS
    One finding as a flat row for the Findings grid. Keeps the original finding in the Finding property.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Finding)
    $f = $Finding
    $msg = Get-MspkiGuiReadableName -Name (Format-MspkiGuiTextTimes -Text (([string]$f.Message) -replace '\s*[\r\n]+\s*', ' '))
    $source = (@($f.Sources) | Where-Object { $_ }) -join '; '
    $search = (@([string]$f.Id, [string]$f.Status, (Get-MspkiGuiStatusLabel -Value (Get-MspkiGuiFindingStatusKey -Finding $f)), [string]$f.Severity, [string]$f.Category, [string]$f.Role, [string]$f.Target, [string]$f.Endpoint,
        [string]$f.RelatedCA, [string]$f.Confidence, [string]$f.StatusCode, $source, $msg, [string]$f.Message, ((@($f.Evidence) | Where-Object { $_ }) -join ' ')) -join ' ').ToLowerInvariant()
    $key = Get-MspkiGuiFindingStatusKey -Finding $f
    # FIX-7 W-32: a failing finding never shows a blank severity. A Fail written before FIX-6 gave every Fail one (None or empty) has
    # the severity the engine gives it now, Medium (A6A-33; the one History compares with); any other failing finding without one says
    # "Not recorded". The finding itself is not changed.
    $sev = Get-MspkiGuiRowSeverity -Finding $f
    $sevText = Get-MspkiGuiStatusLabel -Value $sev
    if ($sev -eq 'None') { $sevText = '' }
    $readable = Get-MspkiGuiShortTarget -Target ([string]$f.Target)
    $qual = Get-MspkiGuiFindingQualifier -Finding $f
    return [pscustomobject][ordered]@{
        Id             = [string]$f.Id
        Status         = [string]$f.Status
        StatusKey      = $key
        StatusWord     = (Get-MspkiGuiStatusLabel -Value $key)
        StatusRank     = (Get-MspkiGuiRank -Kind Status -Value ([string]$f.Status))
        Severity       = $sev
        SeverityText   = $sevText
        SeverityRank   = (Get-MspkiGuiRank -Kind Severity -Value $sev)
        Category       = [string]$f.Category
        # A5-17: the grid shows the category in words ("Web enrollment", "Directory access"); filters and grouping keep the engine's name.
        CategoryText   = (Get-MspkiGuiCategoryName -Category ([string]$f.Category))
        Target         = [string]$f.Target
        # F-16: the part that tells copies apart comes first, so a narrow Target column still shows it ("at pki (HTTP) · Meridian Issuing CA").
        TargetText     = $(if ($qual -like '(*') { '{0} {1}' -f $readable, $qual } elseif ($qual) { '{0} {1} {2}' -f $qual, [char]0x00B7, $readable } else { $readable })
        TargetTip      = $(if ($f.Endpoint) { '{0}{1}{2}' -f [string]$f.Target, "`r`n", [string]$f.Endpoint } else { [string]$f.Target })
        # GUI-2 A2: the tooltip of the Target cell starts with the text of the cell itself (it may be cut), then the target as the run has it.
        TargetTipFull  = (@(@($(if ($qual -like '(*') { '{0} {1}' -f $readable, $qual } elseif ($qual) { '{0} {1} {2}' -f $qual, [char]0x00B7, $readable } else { $readable }), [string]$f.Target, [string]$f.Endpoint) | Where-Object { $_ } | Select-Object -Unique) -join "`r`n")
        Title          = (Get-MspkiGuiFindingTitle -Finding $f)
        Endpoint       = [string]$f.Endpoint
        Confidence     = [string]$f.Confidence
        ConfidenceRank = (Get-MspkiGuiRank -Kind Confidence -Value ([string]$f.Confidence))
        StatusPill     = (Get-MspkiGuiFindingPill -Finding $f)
        ConfidencePill = (Get-MspkiGuiStatusPill -Value ([string]$f.Confidence) -Kind Confidence)
        SeverityPill   = (Get-MspkiGuiStatusPill -Value $sev -Kind Severity)
        StatusCode     = [string]$f.StatusCode
        Source         = $source
        Message        = $msg
        SearchText     = $(if ($sev -ne [string]$f.Severity) { $search + ' ' + $sevText.ToLowerInvariant() } else { $search })
        # GUI-2 B2: whether this finding is offered a fix script (the page sets it from Get-MspkiGuiFixMap), its mark and its words.
        HasFix         = $false
        FixGlyph       = ''
        FixSay         = 'No fix script'
        MessageSay     = $msg
        # GUI-2 D3: what a screen reader hears for the whole row (the grid's row style binds it): status, target, message. Without it
        # UI Automation named the row by the text of this object.
        Say            = ('{0}: {1}. {2}' -f (Get-MspkiGuiStatusLabel -Value $key), [string]$f.Target, $msg)
        Finding        = $f
    }
}

function Set-MspkiGuiRowFix {
    # GUI-2 B2, FINISH-1: marks a Findings row as one that is offered a fix script (-Count scripts, each for a cause its run confirmed),
    # with the wrench and the words a screen reader hears.
    param([Parameter(Mandatory = $true)]$Row, [int]$Count = 0)
    $Row.HasFix = ($Count -gt 0)
    $Row.FixGlyph = $(if ($Count -gt 0) { [string][char]0xE90F } else { '' })
    $Row.FixSay = $(if ($Count -gt 1) { '{0} fix scripts, each for a cause this run confirmed' -f $Count } elseif ($Count -eq 1) { 'A fix script for a cause this run confirmed' } else { 'No fix script' })
    $Row.MessageSay = $(if ($Count -gt 0) { '{0} ({1})' -f [string]$Row.Message, $Row.FixSay } else { [string]$Row.Message })
    if ($null -ne $Row.PSObject.Properties['Say']) { $Row.Say = '{0}: {1}. {2}' -f [string]$Row.StatusWord, [string]$Row.Target, [string]$Row.MessageSay }
}

function ConvertTo-MspkiGuiRowList {
    <#
    .SYNOPSIS
    All findings as grid rows in a typed list (the grid's items source).
    #>
    [CmdletBinding()]
    param([AllowEmptyCollection()][object[]]$Findings = @())
    $rows = New-Object 'System.Collections.Generic.List[object]'
    foreach ($f in @($Findings | Where-Object { $null -ne $_ })) { $rows.Add((ConvertTo-MspkiGuiRow -Finding $f)) }
    return , $rows
}

function Test-MspkiGuiRowFilter {
    <#
    .SYNOPSIS
    True when a grid row passes the filters. Text: every word must appear somewhere in the row (case-insensitive).
    Status: one or several values (a row passes when it matches any of them). Severity, Category and Confidence: an exact
    match. An empty value or "All" means no filter.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]$Row,
        [AllowEmptyString()][string]$Text = '',
        [AllowNull()][string[]]$Status = @(),
        [AllowEmptyString()][string]$Category = '',
        [AllowEmptyString()][string]$Confidence = '',
        [AllowEmptyString()][string]$Severity = '',
        # GUI-2 B2: only the rows that are offered a fix script.
        [bool]$FixOnly = $false
    )
    $all = $script:MspkiGuiAllChoice
    if ($FixOnly -and -not ($null -ne $Row.PSObject.Properties['HasFix'] -and [bool]$Row.HasFix)) { return $false }
    $wanted = @($Status | Where-Object { $_ -and $_ -ne $all })
    $rs = [string]$Row.Status; if ($null -ne $Row.PSObject.Properties['StatusKey']) { $rs = [string]$Row.StatusKey }
    if ($wanted.Count -gt 0 -and $wanted -notcontains $rs) { return $false }
    if ($Category -and $Category -ne $all -and $Row.Category -ne $Category) { return $false }
    if ($Confidence -and $Confidence -ne $all -and $Row.Confidence -ne $Confidence) { return $false }
    if ($Severity -and $Severity -ne $all -and $Row.Severity -ne $Severity) { return $false }
    if ($Text) {
        foreach ($w in @($Text.ToLowerInvariant() -split '\s+' | Where-Object { $_ })) {
            if ($Row.SearchText.IndexOf($w, [System.StringComparison]::Ordinal) -lt 0) { return $false }
        }
    }
    return $true
}

function Get-MspkiGuiRowHit {
    <#
    .SYNOPSIS
    LAB-7: the ids of the grid rows that pass the filters, worked out in one loop. The rules are those of Test-MspkiGuiRowFilter (and of the area filter); the
    difference is the cost: the grid asks its question three times per row for every key typed, and a PowerShell function call for each of 16,000 rows
    held the window for four seconds. Pure. Returns a HashSet of ids.
    #>
    [CmdletBinding()]
    param([AllowEmptyCollection()][AllowNull()]$Rows, [Parameter(Mandatory = $true)]$Filter)
    $hit = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::Ordinal)
    $all = $script:MspkiGuiAllChoice; $ord = [System.StringComparison]::Ordinal
    $words = [string[]]@(([string]$Filter.Text).ToLowerInvariant() -split '\s+' | Where-Object { $_ })
    $want = @($Filter.Status | Where-Object { $_ -and $_ -ne $all })
    $cat = [string]$Filter.Category; if ($cat -eq $all) { $cat = '' }
    $con = [string]$Filter.Confidence; if ($con -eq $all) { $con = '' }
    $sev = [string]$Filter.Severity; if ($sev -eq $all) { $sev = '' }
    $fix = [bool]$Filter.FixOnly; $area = $Filter.Area; $inArea = @{}
    foreach ($r in $Rows) {
        if ($null -eq $r) { continue }
        if ($null -ne $area) {
            $k = '{0}|{1}' -f $r.Category, $r.StatusCode
            if (-not $inArea.ContainsKey($k)) { $inArea[$k] = [bool](Test-MspkiGuiAreaMember -Area $area -Category ([string]$r.Category) -StatusCode ([string]$r.StatusCode)) }
            if (-not $inArea[$k]) { continue }
        }
        if ($fix -and -not ($null -ne $r.PSObject.Properties['HasFix'] -and [bool]$r.HasFix)) { continue }
        if ($want.Count -gt 0) {
            $rs = [string]$r.Status; if ($null -ne $r.PSObject.Properties['StatusKey']) { $rs = [string]$r.StatusKey }
            if ($want -notcontains $rs) { continue }
        }
        if ($cat -and $r.Category -ne $cat) { continue }
        if ($con -and $r.Confidence -ne $con) { continue }
        if ($sev -and $r.Severity -ne $sev) { continue }
        $ok = $true
        if ($words.Length) { $t = [string]$r.SearchText; foreach ($w in $words) { if ($t.IndexOf($w, $ord) -lt 0) { $ok = $false; break } } }
        if ($ok) { [void]$hit.Add([string]$r.Id) }
    }
    return , $hit
}

function Get-MspkiGuiShowingText {
    <#
    .SYNOPSIS
    The line under a list that says how many of its rows are on show (pure): "Showing all N things" when nothing is filtered out,
    "Showing n of N things" otherwise. One wording for every list of the window.
    #>
    [CmdletBinding()]
    param([int]$Shown = 0, [int]$Total = 0, [Parameter(Mandatory = $true)][string]$Singular, [string]$Plural = '')
    $what = $(if ($Plural) { Format-MspkiGuiCount -Count $Total -Singular $Singular -Plural $Plural } else { Format-MspkiGuiCount -Count $Total -Singular $Singular })
    if ($Total -gt 0 -and $Shown -eq $Total) { return ('Showing all {0}' -f $what) }
    return ('Showing {0} of {1}' -f $Shown, $what)
}

function Test-MspkiGuiRowFilterActive {
    <#
    .SYNOPSIS
    FINISH-1 B4 (AUDIT-6A A6A-34): true when at least one filter of the Findings page narrows the rows (the same rules as
    Test-MspkiGuiRowFilter: an empty value or "All" is no filter). While none does, the grid's view carries no row predicate: a
    predicate is a PowerShell call per row on the window's thread, three passes of it held that thread 157 ms for 245 findings.
    #>
    [CmdletBinding()]
    param(
        [AllowEmptyString()][string]$Text = '', [AllowNull()][string[]]$Status = @(), [AllowEmptyString()][string]$Category = '',
        [AllowEmptyString()][string]$Confidence = '', [AllowEmptyString()][string]$Severity = '', [bool]$FixOnly = $false, [bool]$Area = $false
    )
    $all = $script:MspkiGuiAllChoice
    if ($FixOnly -or $Area) { return $true }
    if (([string]$Text).Trim()) { return $true }
    if (@($Status | Where-Object { $_ -and $_ -ne $all }).Count -gt 0) { return $true }
    foreach ($v in @($Category, $Confidence, $Severity)) { if ($v -and $v -ne $all) { return $true } }
    return $false
}

function Get-MspkiGuiFilteredRow {
    <#
    .SYNOPSIS
    The rows that pass the filters (same rules as Test-MspkiGuiRowFilter).
    #>
    [CmdletBinding()]
    param(
        [AllowEmptyCollection()][object[]]$Rows = @(),
        [string]$Text = '', [AllowNull()][string[]]$Status = @(), [string]$Category = '', [string]$Confidence = '', [string]$Severity = '', [bool]$FixOnly = $false
    )
    return @($Rows | Where-Object { Test-MspkiGuiRowFilter -Row $_ -Text $Text -Status $Status -Category $Category -Confidence $Confidence -Severity $Severity -FixOnly $FixOnly })
}

function Get-MspkiGuiFilterChoice {
    <#
    .SYNOPSIS
    The values for a filter drop-down: "All" and then the distinct values present in the rows
    (statuses, severity and confidence by rank, categories alphabetically).
    #>
    [CmdletBinding()]
    param(
        [AllowEmptyCollection()][object[]]$Rows = @(),
        [Parameter(Mandatory = $true)][ValidateSet('Status', 'Category', 'Confidence', 'Severity')][string]$Field
    )
    $values = @($Rows | ForEach-Object { [string]$_.$Field } | Where-Object { $_ } | Select-Object -Unique)
    if ($Field -in @('Status', 'Confidence', 'Severity')) { $values = @($values | Sort-Object { -1 * (Get-MspkiGuiRank -Kind $Field -Value $_) }) }
    else { $values = @($values | Sort-Object) }
    return @($script:MspkiGuiAllChoice) + $values
}

function Read-MspkiGuiResults {
    <#
    .SYNOPSIS
    Reads a results.json written by this tool (an earlier run, no scanning) into the same shape a live run gives.
    Throws a message that says what is wrong in plain language.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$Path)
    $full = [System.IO.Path]::GetFullPath($Path)
    if (-not (Test-Path -LiteralPath $full -PathType Leaf)) { throw ('The file was not found: {0}' -f $full) }
    $text = [System.IO.File]::ReadAllText($full, [System.Text.Encoding]::UTF8)
    $j = $null
    # In-box JavaScriptSerializer with no size limit (ConvertFrom-Json in Windows PowerShell 5.1 stops at about 2 MB).
    try { $j = ConvertFrom-MspkiJson -Text $text }
    # B-11: plain words on screen; the parser's own message is kept as the inner exception for the run log.
    catch { throw (New-Object System.IO.InvalidDataException('This file is not a results.json written by MSPKI Health Check: it is not readable as JSON (it may be another file, or cut short).', $_.Exception)) }
    if ($null -eq $j -or -not $j.Schema -or ([string]$j.Schema) -notlike 'mspki-healthcheck/*') {
        throw (New-Object System.IO.InvalidDataException('This file is not a results.json written by MSPKI Health Check: it is JSON, but not the results of a run.'))
    }
    # Adapter for every format version this tool has written (format 1 has no graph); a newer format throws a plain message.
    $j = ConvertFrom-MspkiResultsDocument -Document $j
    # C5-29: what the report leaves out of an edited or partly unreadable file, the window leaves out and names too (the same function).
    $raw = $null; $notice = [string]$j.Notice; $runInfo = $j.RunInfo; $inventory = $j.Inventory; $findings = @($j.Findings)
    $mod = Get-Module -Name MspkiHealthCheck
    if ($null -ne $mod) {
        $safe = & $mod { param($d) ConvertTo-MspkiReportInput -RunInfo $d.RunInfo -Inventory $d.Inventory -Findings @($d.Findings) } $j
        if (@($safe.Unread).Count -gt 0) {
            $raw = [pscustomobject]@{ RunInfo = $runInfo; Inventory = $inventory; Findings = $findings }
            $runInfo = $safe.RunInfo; $inventory = $safe.Inventory; $findings = @($safe.Findings)
            $some = @($safe.Unread | Select-Object -First 5); $more = @($safe.Unread).Count - $some.Count
            $notice = ('{0} Part of this file could not be read: {1}{2}. Everything else is shown.' -f $notice, ($some -join '; '), $(if ($more -gt 0) { '; and {0} more' -f $more } else { '' })).Trim()
        }
    }
    $folder = Split-Path -Parent $full
    $html = Join-Path $folder 'report.html'
    $log = Join-Path $folder 'run.log'
    $htmlPath = Find-MspkiGuiReportPath -ResultsPath $full
    $logPath = ''
    if (Test-Path -LiteralPath $log -PathType Leaf) { $logPath = $log }
    return [pscustomobject][ordered]@{
        RunInfo      = $runInfo
        Inventory    = $inventory
        Findings     = @($findings)
        ExitCode     = $j.ExitCode
        Graph        = $j.Graph
        SchemaVersion = $j.SchemaVersion
        Notice       = $notice
        Raw          = $raw
        Coverage     = $j.Coverage
        OutputFolder = $folder
        ResultsPath  = $full
        ReportPath   = $htmlPath
        LogPath      = $logPath
    }
}

function Find-MspkiGuiReportPath {
    <#
    .SYNOPSIS
    The HTML report of a results file: report.html in the same folder, or <name>-report.html for <name>-results.json. '' when there is none.
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][string]$ResultsPath, [AllowEmptyString()][string]$Known = '')
    if ($Known -and (Test-Path -LiteralPath $Known -PathType Leaf)) { return $Known }
    if (-not $ResultsPath) { return '' }
    $folder = Split-Path -Parent $ResultsPath
    $stem = [System.IO.Path]::GetFileNameWithoutExtension($ResultsPath)
    $names = @('report.html')
    if ($stem -match '(?i)results$') { $names += ($stem -replace '(?i)results$', 'report') + '.html' }
    foreach ($n in $names) { $p = Join-Path $folder $n; if (Test-Path -LiteralPath $p -PathType Leaf) { return $p } }
    return ''
}

function New-MspkiGuiReadOnlyReport {
    <#
    .SYNOPSIS
    Owner decision D39 (FIX-12, VERIFY-2 V2-01): the report of results opened from a file. Builds a FRESH report.html from the loaded data
    (run info, inventory, findings, exit code) with the engine's own report writer in its read-only form (-SavedReport: no fix-script
    text, and the line that says why), in a new folder <OutputRoot>\read-only-reports\<time>. A report.html found beside the loaded file
    is never used: it may come from another computer, an edited file or an earlier live run, and can print script text. Returns the path.
    Runs in the window's background worker (it takes a few seconds for a large run).
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param([Parameter(Mandatory = $true)]$Data, [Parameter(Mandatory = $true)][string]$OutputRoot)
    $mod = Get-Module -Name MspkiHealthCheck
    if ($null -eq $mod -and $global:MspkiModulePath) { Import-Module -Name $global:MspkiModulePath -ErrorAction Stop; $mod = Get-Module -Name MspkiHealthCheck }
    if ($null -eq $mod) { throw 'The report writer is not loaded, so no report could be built.' }
    $root = Join-Path ([System.IO.Path]::GetFullPath($OutputRoot)) 'read-only-reports'
    return [string](& $mod {
            param($Root, $D)
            $folder = New-MspkiOutputFolder -Root $Root
            # The report names what it could not read by itself, so it gets the file as it was.
            $src = $(if ($null -ne $D.PSObject.Properties['Raw'] -and $null -ne $D.Raw) { $D.Raw } else { $D })
            Export-MspkiHtml -Path (Join-Path $folder 'report.html') -RunInfo $src.RunInfo -Inventory $src.Inventory -Findings @($src.Findings) -ExitCode ([int]$D.ExitCode) -SavedReport
        } $root $Data)
}

function Test-MspkiGuiTimeout {
    <#
    .SYNOPSIS
    Validates the timeout box: a whole number from 1 to 120. Returns the number, or $null when the text is not valid.
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][string]$Text)
    $n = 0
    if ([int]::TryParse($Text.Trim(), [ref]$n) -and $n -ge 1 -and $n -le 120) { return $n }
    return $null
}

function Test-MspkiGuiExpectedGap {
    <#
    .SYNOPSIS
    True for a check a standard user is expected not to run (F-03): the CA database view refused (PERMISSION_DENIED from
    CA:CertificateAuthority.View), or a check the tool does not support here (UNSUPPORTED). Such a gap stays visible in Discovery coverage
    and keeps the score partial, but it is a note, not "needs review".
    #>
    [CmdletBinding()]
    param($Finding)
    if ($null -eq $Finding -or [string]$Finding.Status -ne 'Skipped') { return $false }
    $code = [string]$Finding.StatusCode
    if ($code -eq 'UNSUPPORTED') { return $true }
    # FIX-1 item 2.7: the Intune connector on another host is skipped by design (NOT_APPLICABLE since FIX-1): an expected gap as before.
    if ($code -eq 'NOT_APPLICABLE' -and [string]$Finding.Category -eq 'IntuneConnector') { return $true }
    if ($code -eq 'PERMISSION_DENIED') {
        $src = @($Finding.Sources | ForEach-Object { [string]$_ })
        # FIX-2 B1: the CA-side settings need rights on the CA host that a standard user does not have (expected, like the database view).
        if ($src -contains 'CAHost:WMI:StdRegProv') { return $true }
        # FIX-6 (B4-15): so do the templates an NDES server uses (its registry, remote).
        return ($src -contains 'CA:CertificateAuthority.View' -and $src -notcontains 'CA:GetCAProperty')
    }
    return $false
}

function ConvertTo-MspkiGuiFlag {
    # A yes/no value from a results file: true/false, or the text "True"/"False" ([bool]'False' would be true in PowerShell).
    param($Value)
    if ($Value -is [bool]) { return $Value }
    if ($null -eq $Value) { return $false }
    return [string]::Equals(([string]$Value).Trim(), 'True', [System.StringComparison]::OrdinalIgnoreCase)
}

function Get-MspkiGuiLookalikeOf {
    <#
    .SYNOPSIS
    GUI-8 (F15-1, owner decision D59): the name of the CA whose subject a lookalike certificate copies, or '' when the certificate is
    not a lookalike. Reads the entity of the object graph (Properties.Lookalike, LookalikeOf) or an inventory entry (Lookalike,
    LookalikeOf) alike. A lookalike without a recorded CA name answers with the common name of its own subject. Pure.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param([AllowNull()]$Entity)
    if ($null -eq $Entity) { return '' }
    $src = $Entity
    if ($null -ne $Entity.PSObject.Properties['Properties'] -and $null -ne $Entity.Properties) { $src = $Entity.Properties }
    $flag = $null; if ($null -ne $src.PSObject.Properties['Lookalike']) { $flag = $src.Lookalike }
    if ($null -eq $flag -or -not (ConvertTo-MspkiGuiFlag $flag)) { return '' }
    $of = ''; if ($null -ne $src.PSObject.Properties['LookalikeOf']) { $of = [string]$src.LookalikeOf }
    if (-not $of) {
        $subject = ''
        if ($null -ne $src.PSObject.Properties['Subject']) { $subject = [string]$src.Subject }
        if (-not $subject -and $null -ne $Entity.PSObject.Properties['Name']) { $subject = [string]$Entity.Name }
        if ($subject -match '(?i)(?:^|,)\s*CN=([^,]+)') { $of = $Matches[1].Trim() } else { $of = $subject }
    }
    if (-not $of) { $of = 'a CA of this run' }
    return $of
}

function Get-MspkiGuiLookalikeLabel {
    <#
    .SYNOPSIS
    GUI-8 (F15-1, D59): how the window names a lookalike certificate, everywhere: { Label; Sub; State; Short; Tip; Of }. $null when the
    certificate is not a lookalike. The words are the report's ("Lookalike certificate", "not a certificate of <CA>") and the
    finding's ("a lookalike leftover, not a generation of that CA"). Pure.
    #>
    [CmdletBinding()]
    param([AllowNull()]$Entity)
    $of = Get-MspkiGuiLookalikeOf -Entity $Entity
    if (-not $of) { return $null }
    return [pscustomobject][ordered]@{
        Of    = $of
        Label = 'Lookalike certificate'
        Sub   = 'lookalike leftover ' + [char]0x00B7 + (' not a certificate of {0}' -f $of)
        State = 'Lookalike leftover'
        Short = 'lookalike leftover, not a certificate of {0}' -f $of
        Tip   = 'Lookalike certificate: it carries the name of {0} but none of that CA''s keys, so it is a leftover, not a generation of that CA. Its finding says where it is published.' -f $of
    }
}

function Get-MspkiGuiRightPhrase {
    <#
    .SYNOPSIS
    GUI-8 (owner decisions D64 and D69): the exact right that unlocks a read, with the host or CA it applies to, in the engine's own
    words (Get-MspkiRightPhrase, src/Model/RightsText.ps1), so that a line of the window reads as the finding and the report do:
    "local Administrators on <host>", "the Read permission on the CA <CA>", "CA Administrator on <CA>". Where the module is not loaded
    (a pure test, the map worker) the same patterns are used; tests\Gui8.Defects.Tests.ps1 holds the two together. Pure.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param([Parameter(Mandatory = $true)][ValidateSet('LocalAdmin', 'CaRead', 'CaAdmin', 'AdRead')][string]$Kind, [AllowEmptyString()][string]$Name = '', [string]$Role = 'the host')
    if ($null -ne (Get-Command -Name 'Get-MspkiRightPhrase' -CommandType Function -ErrorAction SilentlyContinue)) { return [string](Get-MspkiRightPhrase -Kind $Kind -Name $Name -Role $Role) }
    switch ($Kind) {
        'LocalAdmin' { return ('local Administrators on {0}' -f $(if ($Name) { $Name } else { $Role })) }
        'CaRead' { if ($Name) { return ('the Read permission on the CA {0}' -f $Name) } else { return 'the Read permission on this CA' } }
        'CaAdmin' { return ('CA Administrator on {0}' -f $(if ($Name) { $Name } else { 'this CA' })) }
        'AdRead' { return ('the Read permission on {0} in Active Directory, through the domain controller {1}' -f $(if ($Name) { $Name } else { 'the object' }), $(if ($Role -and $Role -ne 'the host') { $Role } else { 'this run used' })) }
    }
}

# The four shapes of an exact right (D69; the fourth, a directory object, LAB-7), as the engine writes them into a finding.
# A host is a DNS name (its last dot, the end of the sentence, is not part of it); a CA name runs to the next full stop or bracket.
$script:MspkiGuiRightPattern = '(?<right>local Administrators on (?:(?:the|each) (?:CA host|NDES host|web server|host)|[A-Za-z0-9_-]+(?:\.[A-Za-z0-9_-]+)*)|the Read permission on (?:this CA|the CA [^.;,()]+?(?=\s*(?:[.;,()]|$))|[^.;()]+? in Active Directory, through the domain controller (?:this run used|[A-Za-z0-9_-]+(?:\.[A-Za-z0-9_-]+)*))|CA Administrator on [^.;,()]+?(?=\s*(?:[.;,()]|$)))'

function Get-MspkiGuiRightFromFinding {
    <#
    .SYNOPSIS
    GUI-8 (D69): the exact right a finding itself names ("Reading them needs local Administrators on <host>."), read from its message,
    its notes and its evidence, in that order. '' when the finding names none. The window then says the same words as the report. Pure.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param([AllowNull()]$Finding)
    if ($null -eq $Finding) { return '' }
    $texts = New-Object 'System.Collections.Generic.List[string]'
    foreach ($n in 'Message', 'Notes') { if ($null -ne $Finding.PSObject.Properties[$n] -and [string]$Finding.$n) { $texts.Add([string]$Finding.$n) } }
    if ($null -ne $Finding.PSObject.Properties['Evidence']) { foreach ($e in @($Finding.Evidence)) { if ([string]$e) { $texts.Add([string]$e) } } }
    foreach ($t in $texts) {
        $m = [regex]::Match($t, $script:MspkiGuiRightPattern)
        if ($m.Success) { return $m.Groups['right'].Value.Trim().TrimEnd('.') }
    }
    return ''
}

function Get-MspkiGuiRightNeed {
    <#
    .SYNOPSIS
    GUI-8 (D69): the exact right a discovery method needs, for the rows of "what the run tried": a read on a CA host or an NDES host
    needs local Administrators there; a read of the CA itself or of its database needs the Read permission on that CA; a read of
    Active Directory needs read access to the PKI configuration (every signed-in user of the forest has it unless it was taken away).
    '' for a method that needs no right. Pure.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param([AllowEmptyString()][string]$Method = '', [AllowEmptyString()][string]$CaName = '', [AllowEmptyString()][string]$HostName = '')
    if ($Method -like 'CAHost:*') { return (Get-MspkiGuiRightPhrase -Kind LocalAdmin -Name $HostName -Role 'the CA host') }
    if ($Method -like 'NdesHost:*') { return (Get-MspkiGuiRightPhrase -Kind LocalAdmin -Name $HostName -Role 'the NDES host') }
    if ($Method -like 'WebHost:*') { return (Get-MspkiGuiRightPhrase -Kind LocalAdmin -Name $HostName -Role 'the web server') }
    if ($Method -like 'CA:*') { return (Get-MspkiGuiRightPhrase -Kind CaRead -Name $CaName) }
    if ($Method -like 'AD:*') { return 'read access to the PKI configuration in Active Directory (Public Key Services in the Configuration partition; Authenticated Users have it by default)' }
    return ''
}

function Get-MspkiGuiCoverageOf {
    <#
    .SYNOPSIS
    The run's coverage model (batch 2 item 1): results.json "Coverage" when the data has it, else built from the same facts with the
    engine's Get-MspkiRunCoverage, so the score, the area bars, the headline, the Timeline and the summary all read one set of facts.
    #>
    [CmdletBinding()]
    param($Data)
    if ($null -eq $Data) { return $null }
    if ($null -ne $Data.PSObject.Properties['Coverage'] -and $null -ne $Data.Coverage) { return $Data.Coverage }
    $inv = $null; if ($null -ne $Data.PSObject.Properties['Inventory']) { $inv = $Data.Inventory }
    $ri = $null; if ($null -ne $Data.PSObject.Properties['RunInfo']) { $ri = $Data.RunInfo }
    $c = Get-MspkiRunCoverage -Findings @($Data.Findings) -RunInfo $ri -Inventory $inv
    if ($null -ne $Data.PSObject.Properties['Coverage']) { $Data.Coverage = $c } else { $Data | Add-Member -NotePropertyName Coverage -NotePropertyValue $c -Force }
    return $c
}

function Test-MspkiGuiAdRead {
    <#
    .SYNOPSIS
    Whether a domain controller answered the run (Inventory.AdRead; in older results Inventory.AdContext.Ready). Results without either
    field count as read. Pure.
    #>
    [CmdletBinding()]
    param($Data)
    if ($null -eq $Data -or $null -eq $Data.Inventory) { return $true }
    if ($null -ne $Data.Inventory.PSObject.Properties['AdRead'] -and $null -ne $Data.Inventory.AdRead) { return [bool]$Data.Inventory.AdRead }
    if ($null -eq $Data.Inventory.PSObject.Properties['AdContext'] -or $null -eq $Data.Inventory.AdContext) { return $true }
    $p = $Data.Inventory.AdContext.PSObject.Properties['Ready']
    if ($null -eq $p) { return $true }
    return [bool]$p.Value
}

function Get-MspkiGuiAdReadIssue {
    <#
    .SYNOPSIS
    Why Active Directory was not read (audit 4 L-7): 'Refused' when a domain controller refused this account the read (Inventory.AdReadIssue),
    otherwise 'Unreachable' (also for results written before the field existed). Only meaningful when Test-MspkiGuiAdRead is false. Pure.
    #>
    [CmdletBinding()]
    param($Data)
    if ($null -ne $Data -and $null -ne $Data.Inventory -and $null -ne $Data.Inventory.PSObject.Properties['AdReadIssue'] -and [string]$Data.Inventory.AdReadIssue -eq 'Refused') { return 'Refused' }
    return 'Unreachable'
}

function Get-MspkiGuiAdNotReadReason {
    <#
    .SYNOPSIS
    Why Active Directory was not read and what to do, as two sentence parts every window text uses (audit 4 V-5): Refused says the read was
    refused and to ask the directory owner; anything else says it could not be read and to connect to the domain network. Pure.
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][string]$Issue = '')
    if ($Issue -eq 'Refused') {
        return [pscustomobject]@{ Issue = 'Refused'; Why = 'Active Directory refused this account the read of the PKI configuration (permission denied)'
            # GUI-8 (D69): the exact right, and where.
            Advice = 'Ask the directory owner why this account may not read the Public Key Services container, then run again' }
    }
    return [pscustomobject]@{ Issue = 'Unreachable'; Why = 'Active Directory could not be read'; Advice = 'Connect to the domain network and run again' }
}

function Get-MspkiGuiMapSubtitle {
    <#
    .SYNOPSIS
    The sentence under the Discovery map's title: what the map shows, or (F-18, V-5) why only this computer's own chain is drawn. Pure.
    #>
    [CmdletBinding()]
    param($Data)
    if (Test-MspkiGuiAdRead -Data $Data) { return 'How this run found your PKI: each CA, the addresses it publishes in its certificates and properties, and what serves them. Select a node to open it.' }
    $r = Get-MspkiGuiAdNotReadReason -Issue (Get-MspkiGuiAdReadIssue -Data $Data)
    return ('{0}, so only what this computer holds is drawn: the CA certificates of its own certificate''s chain. {1} to see the PKI.' -f $r.Why, $r.Advice)
}

function Get-MspkiGuiAdNotReadText {
    <#
    .SYNOPSIS
    The short reason shown where a number would be when Active Directory was not read, and what to do (audit 4 L-7). Pure.
    #>
    [CmdletBinding()]
    param($Data, [switch]$WithAdvice)
    if ((Get-MspkiGuiAdReadIssue -Data $Data) -eq 'Refused') {
        $t = 'Not read: Active Directory refused this account'
        if ($WithAdvice) { $t = 'Active Directory refused this account the read of the PKI configuration, so no CA was looked for. Reading it needs read access to the Public Key Services container in the Configuration partition of the forest (Authenticated Users have it by default). Ask the directory owner why this account does not, then run again.' }
        return $t
    }
    if ($WithAdvice) { return 'Active Directory could not be read, so no CA was looked for. Connect to the domain network and run again.' }
    return 'Not read: Active Directory could not be reached'
}

function Format-MspkiGuiCount {
    <#
    .SYNOPSIS
    A count with the right word form: "1 finding", "2 findings" (the plural is the singular plus "s" unless given).
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][int]$Count, [Parameter(Mandatory = $true)][string]$Singular, [string]$Plural = '')
    if (-not $Plural) { $Plural = $Singular + 's' }
    if ($Count -eq 1) { return ('1 {0}' -f $Singular) }
    return ('{0} {1}' -f $Count, $Plural)
}

# Separator between facts on one line (a middle dot with spaces).
$script:MspkiGuiDot = ' ' + [string][char]0x00B7 + ' '

# GUI-2 A1 (REVIEW-GUI-1 D14, D21): invisible layout hints. A zero-width space is a place where a line may break; a word joiner is a
# place where it may not. Both have no width and are shown only: the copy of a value never carries them (Remove-MspkiGuiBreakHint).
$script:MspkiGuiBreakHere = [string][char]0x200B
$script:MspkiGuiBreakNever = [string][char]0x2060

function Format-MspkiGuiBreakText {
    <#
    .SYNOPSIS
    A machine value for display in a narrow column: a host name, a distinguished name, an OID or an address wraps after a dot or a comma
    and never inside a label (a host name breaks after "sub-ca01." and never in the middle of a label). Text with spaces (a sentence) and short
    values are returned as they are. -Serial groups a long hexadecimal number in blocks of eight, so that no single digit is left on a line.
    Pure. Display only: bind the plain value for accessible names and copy it with Remove-MspkiGuiBreakHint.
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][AllowNull()][string]$Text, [switch]$Serial)
    if ([string]::IsNullOrEmpty($Text)) { return '' }
    if ($Serial) {
        if ($Text.Length -le 16 -or $Text -notmatch '^[0-9A-Fa-f]+$') { return $Text }
        $parts = New-Object System.Collections.ArrayList
        for ($i = 0; $i -lt $Text.Length; $i += 8) { [void]$parts.Add($Text.Substring($i, [math]::Min(8, $Text.Length - $i))) }
        return ($parts -join $script:MspkiGuiBreakHere)
    }
    # A distinguished name ("CN=a b, DC=c") may hold spaces; anything else with a space is a sentence and wraps at its spaces.
    $isDn = ($Text -match '^(?i)(CN|OU|DC|O|C|L|S|ST|E)=' -and $Text.Contains(','))
    if (-not $isDn -and $Text -match '\s') { return $Text }
    if ($Text.Length -lt 12 -or $Text -notmatch '[.,]') { return $Text }
    $t = $Text.Replace('-', '-' + $script:MspkiGuiBreakNever)
    $t = [regex]::Replace($t, '([.,])(?=\S)', ('$1' + $script:MspkiGuiBreakHere))
    # GUI-7 W-16: an address also wraps after a slash of its path or a question mark (never inside "://"), so that a line ends at a
    # part of the address and not in the middle of a host name ("http://root-" / "ca01...").
    $t = [regex]::Replace($t, '(?<![:/])([/?])(?=[^/\s])', ('$1' + $script:MspkiGuiBreakHere))
    # GUI-7 (A10): and before an encoded character ("%20"), so a line ends between two words of a file name and never between
    # "%" and "20" ("Meridian%" / "20Issuing%" / "20CA.crl").
    $t = [regex]::Replace($t, '(?<=[^/\s​])(%[0-9A-Fa-f]{2})', ($script:MspkiGuiBreakHere + '$1'))
    return $t
}

function Remove-MspkiGuiBreakHint {
    <#
    .SYNOPSIS
    The text without the invisible layout hints of Format-MspkiGuiBreakText: what goes to the clipboard and what a test compares.
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][AllowNull()][string]$Text)
    if ([string]::IsNullOrEmpty($Text)) { return '' }
    return $Text.Replace($script:MspkiGuiBreakHere, '').Replace($script:MspkiGuiBreakNever, '')
}

function Get-MspkiGuiSpanText {
    <#
    .SYNOPSIS
    A length of time in plain words: "2 years 5 months", "7 months", "4 days 3 hours", "11 hours", "35 minutes". (A plain function: it is called for every row.)
    #>
    param([double]$Days, [switch]$Coarse)
    # -Coarse: the largest unit only ("6 days", "2 years"), where room is tight.
    $d = [math]::Abs($Days)
    $plural = { param([int]$n, [string]$w) if ($n -eq 1) { '1 ' + $w } else { '{0} {1}s' -f $n, $w } }
    if ($d -ge 365) {
        $y = [int][math]::Floor($d / 365.25)
        $m = [int][math]::Floor(($d - $y * 365.25) / 30.44)
        if ($m -ge 12) { $y++; $m = 0 }
        if ($m -gt 0 -and -not $Coarse) { return ('{0} {1}' -f (& $plural $y 'year'), (& $plural $m 'month')) }
        return (& $plural $y 'year')
    }
    if ($d -ge 61) { return (& $plural ([int][math]::Floor($d / 30.44)) 'month') }
    if ($d -ge 14) { return (& $plural ([int][math]::Floor($d)) 'day') }
    if ($d -ge 2) {
        $whole = [int][math]::Floor($d)
        $h = [int][math]::Floor(($d - $whole) * 24)
        if ($h -gt 0 -and -not $Coarse) { return ('{0} {1}' -f (& $plural $whole 'day'), (& $plural $h 'hour')) }
        return (& $plural $whole 'day')
    }
    if ($d -ge (1.0 / 24)) { return (& $plural ([int][math]::Floor($d * 24)) 'hour') }
    return (& $plural ([int][math]::Max(1, [math]::Floor($d * 1440))) 'minute')
}
