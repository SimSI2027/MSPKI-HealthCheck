# "CAs and templates" page (GUI-1; docs/GUI-DESIGN.md section 11), pure data helpers: no WPF types, no network, nothing written.
# Three views over one run: the CA hierarchy (every CA under its root), the template and CA matrix, and the issued certificates when the
# run read them. The one file read here is issued-certificates.csv of the run on show (ConvertFrom-MspkiGuiIssuedCsv), in the background
# worker. Loaded by GuiApp.ps1 and by the window's background worker.

# One cell state = one icon and one word everywhere (grid, panes, legend, exports). Never colour alone.
$script:MspkiGuiPkiCell = [ordered]@{
    Confirmed  = @{ Word = 'Published'; Code = 0xE73E; Tone = 'Good'; Rank = 4; Say = 'published, the CA confirms it'; Tip = 'Published: Active Directory lists it and the CA''s own list confirms it.' }
    Referenced = @{ Word = 'AD says so'; Code = 0xE8D4; Tone = 'Info'; Rank = 3; Say = 'published according to Active Directory; the CA was not read'; Tip = 'Published according to Active Directory. The CA itself was not read in this run, so its own list could not confirm it.' }
    AdOnly     = @{ Word = 'AD only'; Code = 0xE7BA; Tone = 'Warn'; Rank = 2; Say = 'Active Directory and the CA disagree: Active Directory lists it, the CA does not offer it'; Tip = 'AD and the CA disagree: Active Directory lists this template for the CA, but the CA''s own list does not offer it.' }
    CaOnly     = @{ Word = 'CA only'; Code = 0xE7BA; Tone = 'Warn'; Rank = 1; Say = 'Active Directory and the CA disagree: the CA offers it, Active Directory does not list it'; Tip = 'AD and the CA disagree: the CA offers this template, but Active Directory does not list it for the CA.' }
    None       = @{ Word = ''; Code = 0; Tone = 'Neutral'; Rank = 0; Say = 'not published'; Tip = 'Not published on this CA.' }
}
$script:MspkiGuiPkiDash = [string][char]0x2014
$script:MspkiGuiPkiSep = ' ' + [string][char]0x00B7 + ' '
$script:MspkiGuiPkiQuotedField = New-Object System.Text.RegularExpressions.Regex('"((?:[^"]|"")*)"', [System.Text.RegularExpressions.RegexOptions]::Compiled)

function Get-MspkiGuiPkiCellInfo {
    # Word, icon, tone and spoken text of one matrix cell state (unknown states read as "not published").
    param([AllowEmptyString()][string]$State)
    $i = $script:MspkiGuiPkiCell['None']
    if ($State -and $script:MspkiGuiPkiCell.Contains($State)) { $i = $script:MspkiGuiPkiCell[$State] }
    return [pscustomobject]@{ State = $(if ($State) { $State } else { 'None' }); Word = [string]$i.Word; Glyph = $(if ($i.Code) { [string][char][int]$i.Code } else { '' }); Tone = [string]$i.Tone; Rank = [int]$i.Rank; Say = [string]$i.Say; Tip = [string]$i.Tip }
}

function Get-MspkiGuiPkiHierarchy {
    <#
    .SYNOPSIS
    The CA hierarchy of a run: the one stored in results.json (Inventory.Hierarchy), or, for a file written before it existed, the same
    model built from the file's own inventory.
    #>
    [CmdletBinding()]
    param([AllowNull()]$Inventory)
    if ($null -eq $Inventory) { return $null }
    if ($null -ne $Inventory.PSObject.Properties['Hierarchy'] -and $null -ne $Inventory.Hierarchy -and $null -ne $Inventory.Hierarchy.PSObject.Properties['Hierarchies']) { return $Inventory.Hierarchy }
    if (Get-Command -Name Get-MspkiCaHierarchy -ErrorAction SilentlyContinue) { return (Get-MspkiCaHierarchy -Inventory $Inventory) }
    return $null
}

function Get-MspkiGuiPkiCrlPill {
    <#
    .SYNOPSIS
    The CRL state of a CA known only by its certificate (an offline root): from the CRL findings whose issuer is that CA, with the same
    words as the CA cards. "Not checked" when the run has none.
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][string]$Name, [AllowEmptyString()][string]$Subject, [AllowEmptyCollection()][object[]]$Findings = @())
    $rx = '^(CN=)?' + [regex]::Escape($Name) + '(,|$)'   # B2-05: older results name the CA by its subject, newer ones by its name
    $crl = @($Findings | Where-Object { $null -ne $_ -and [string]$_.Category -eq 'CRL' -and ([string]$_.Target -eq $Name -or [string]$_.Target -eq $Subject -or [string]$_.Target -match $rx) })
    if ($crl.Count -eq 0) { return (New-MspkiGuiPill -Text 'CRL not checked' -Tone Neutral -Code 0xE738) }
    switch (Get-MspkiGuiWorstStatus -Findings $crl) {
        'Pass' { return (New-MspkiGuiPill -Text 'CRL healthy' -Tone Good -Code 0xE73E) }
        'Information' { return (New-MspkiGuiPill -Text 'CRL information only' -Tone Info -Code 0xE946) }
        'Warning' { return (New-MspkiGuiPill -Text $(if (@($crl | Where-Object { [string]$_.StatusCode -eq 'PUBLICATION_OVERDUE' }).Count -gt 0) { 'New CRL overdue' } else { 'CRL warning' }) -Tone Warn -Code 0xE7BA) }
        'Error' { return (New-MspkiGuiPill -Text 'CRL check failed' -Tone Admin -Code 0xE783) }
        'Skipped' { return (New-MspkiGuiPill -Text 'CRL check skipped' -Tone Neutral -Code 0xE893) }
        'CouldNotCheck' { return (New-MspkiGuiPill -Text 'CRL could not be checked' -Tone Admin -Code 0xE72E) }
        default { return (New-MspkiGuiPill -Text 'CRL failing' -Tone Bad -Code 0xE711) }
    }
}

function Get-MspkiGuiPkiCrlCell {
    # The CRL pill for the hierarchy's CRL column: the same icon and tone, without the word the column header already says ("Healthy").
    param([Parameter(Mandatory = $true)]$Pill)
    $t = [string]$Pill.Text
    if ($t -match '^CRLs? not checked') { $t = 'Not checked' }
    elseif ($t -eq 'New CRL overdue') { $t = 'Overdue' }
    elseif ($t -eq 'CRL could not be checked') { $t = 'Could not check' }
    else { $t = ($t -replace '^CRL state: ', '') -replace '^CRL ', '' }
    if ($t) { $t = $t.Substring(0, 1).ToUpperInvariant() + $t.Substring(1) }
    return [pscustomobject][ordered]@{ Text = $t; Tone = [string]$Pill.Tone; Glyph = [string]$Pill.Glyph }
}

function Get-MspkiGuiPkiValidity {
    <#
    .SYNOPSIS
    Validity of a CA certificate for the hierarchy: the end date, the time left as of the run, and a tone from the run's own thresholds
    (the same defaults as the CA cards: a root warns at 730 days and is critical at 365, any other CA at 180 and 90).
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][string]$NotAfter, $DaysLeft, [bool]$IsRoot, [AllowNull()]$RunInfo = $null)
    $r = [ordered]@{ Date = 'Not read'; Left = ''; Tone = 'Neutral'; Glyph = ''; Say = 'validity not read' }
    $end = $null; if ($NotAfter) { $end = ConvertTo-MspkiGuiDateTime -Value $NotAfter }
    if ($null -eq $end -or $null -eq $DaysLeft -or '' -eq [string]$DaysLeft) { return [pscustomobject]$r }
    $days = [double]$DaysLeft
    $warn = 180; $crit = 90
    if ($IsRoot) { $warn = 730; $crit = 365 }
    if ($null -ne $RunInfo -and $null -ne $RunInfo.PSObject.Properties['Parameters'] -and $null -ne $RunInfo.Parameters) {
        $p = $RunInfo.Parameters
        if ($IsRoot) { if ($p.RootCaWarningDays) { $warn = [int]$p.RootCaWarningDays }; if ($p.RootCaCriticalDays) { $crit = [int]$p.RootCaCriticalDays } }
        else { if ($p.IssuingCaWarningDays) { $warn = [int]$p.IssuingCaWarningDays }; if ($p.IssuingCaCriticalDays) { $crit = [int]$p.IssuingCaCriticalDays } }
    }
    $r.Date = $end.ToUniversalTime().ToString('d MMM yyyy', [System.Globalization.CultureInfo]::InvariantCulture)
    $span = Get-MspkiGuiSpanText -Days $days -Coarse
    if ($days -lt 0) { $r.Left = 'Expired {0} ago' -f $span; $r.Tone = 'Bad'; $r.Glyph = [string][char]0xE711 }
    elseif ($days -le $crit) { $r.Left = '{0} left' -f $span; $r.Tone = 'Bad'; $r.Glyph = [string][char]0xE823 }
    elseif ($days -le $warn) { $r.Left = '{0} left' -f $span; $r.Tone = 'Warn'; $r.Glyph = [string][char]0xE823 }
    else { $r.Left = '{0} left' -f $span }
    $r.Say = $(if ($days -lt 0) { 'expired {0} ago, on {1}' -f $span, $r.Date } else { 'valid until {0}, {1}' -f $r.Date, $r.Left })
    return [pscustomobject]$r
}

function Get-MspkiGuiIssuedCaState {
    <#
    .SYNOPSIS
    FINISH-1 B2 (AUDIT-6A A6A-06): the one table for a CA whose issued certificates were not (fully) read. { Word (the pill, one word
    per state, the same in every list); Tone; Code; Text (the sentence); Short (two words for the hierarchy's Issued column) }. The
    reason of "Not read" is the one the run recorded (-Reason: NetworkOff, CaNotRead); a results file written before the reason was
    recorded points to the CA's finding and claims no cause. Pure.
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][string]$Status = '', [AllowEmptyString()][string]$Reason = '',
        # GUI-8 (D69): the CA, so that "needs rights" names the exact right on it.
        [AllowEmptyString()][string]$CaName = '')
    $o = [ordered]@{ Word = 'Check failed'; Tone = 'Admin'; Code = 0xE783; Text = 'The read of the CA database did not finish'; Short = 'failed' }
    switch ($Status) {
        'Read' { $o.Word = 'Read'; $o.Tone = 'Good'; $o.Code = 0xE73E; $o.Text = ''; $o.Short = '' }
        'Truncated' { $o.Word = 'Capped'; $o.Tone = 'Warn'; $o.Code = 0xE7BA; $o.Text = ''; $o.Short = '' }
        'Cancelled' { $o.Word = 'Stopped'; $o.Tone = 'Neutral'; $o.Code = 0xE893; $o.Text = ''; $o.Short = '' }
        'Unsupported' { $o.Word = 'Component missing'; $o.Tone = 'Neutral'; $o.Code = 0xE950; $o.Text = 'Not read: the component is not on this computer'; $o.Short = 'no component' }
        'PermissionDenied' { $o.Word = 'Needs rights'; $o.Tone = 'Admin'; $o.Code = 0xE72E; $o.Text = ('The CA refused this account the read of its database: it needs {0}' -f (Get-MspkiGuiRightPhrase -Kind CaRead -Name $CaName)); $o.Short = 'refused' }
        'Timeout' { $o.Word = 'Timed out'; $o.Tone = 'Warn'; $o.Code = 0xE916; $o.Text = 'The CA did not answer within the time limit'; $o.Short = 'timed out' }
        'NotRead' {
            $o.Word = 'Not read'; $o.Tone = 'Neutral'; $o.Code = 0xE738
            if ($Reason -eq 'NetworkOff') { $o.Text = 'Not read: network checks were turned off for this run'; $o.Short = 'network off' }
            elseif ($Reason -eq 'CaNotRead') { $o.Text = 'Not read: the CA was not read earlier in this run: it is not running, did not answer, or refused this account (the CA findings say which)'; $o.Short = 'CA not read' }
            else { $o.Text = 'Not read: the reason is in the finding of this CA (Findings, search "issued")'; $o.Short = 'see finding' }
        }
    }
    return [pscustomobject]$o
}

function Get-MspkiGuiIssuedCaFact {
    <#
    .SYNOPSIS
    What the run knows about the certificates one CA issued, in a few words: { Known; Count; Text; Tip; Status }. "Not read" always says why.
    #>
    [CmdletBinding()]
    param([AllowNull()]$Inventory, [AllowEmptyString()][string]$CaName, [bool]$Enterprise = $true)
    $dash = $script:MspkiGuiPkiDash
    if (-not $Enterprise) { return [pscustomobject]@{ Known = $false; Count = 0; Text = $dash; Why = ''; Tip = 'Not an Enterprise CA: this run does not contact it, so what it issued is not read.'; Status = 'NotEnterprise' } }
    $ic = $null
    if ($null -ne $Inventory -and $null -ne $Inventory.PSObject.Properties['IssuedCertificates']) { $ic = $Inventory.IssuedCertificates }
    if ($null -eq $ic -or ($null -ne $ic.PSObject.Properties['Requested'] -and -not (ConvertTo-MspkiGuiFlag -Value $ic.Requested))) {
        return [pscustomobject]@{ Known = $false; Count = 0; Text = 'Not read'; Why = 'option off'; Tip = 'Issued certificates were not read in this run (the option is off by default). Turn it on in Run options.'; Status = 'NotRequested' }
    }
    $row = @($ic.CAs | Where-Object { $null -ne $_ -and [string]$_.CA -eq $CaName })[0]
    if ($null -eq $row) { return [pscustomobject]@{ Known = $false; Count = 0; Text = 'Not read'; Why = 'no result'; Tip = 'This run has no issued-certificate result for this CA.'; Status = 'NotRead' } }
    $n = 0; if ($null -ne $row.PSObject.Properties['Rows']) { $n = [int]$row.Rows }
    $num = $n.ToString('N0', [System.Globalization.CultureInfo]::InvariantCulture)
    switch ([string]$row.Status) {
        'Read' { return [pscustomobject]@{ Known = $true; Count = $n; Text = $num; Why = ''; Tip = ('{0} issued or revoked certificate{1} read from the CA database.' -f $num, $(if ($n -eq 1) { '' } else { 's' })); Status = 'Read' } }
        'Truncated' { return [pscustomobject]@{ Known = $true; Count = $n; Text = $num + '+'; Why = 'capped'; Tip = ('Capped: the first {0} rows were read and the CA holds more.' -f $num); Status = 'Truncated' } }
        'Cancelled' { return [pscustomobject]@{ Known = $true; Count = $n; Text = $num + '+'; Why = 'stopped'; Tip = ('The run was cancelled after {0} rows; the CA may hold more.' -f $num); Status = 'Cancelled' } }
    }
    # FINISH-1 B2 (AUDIT-6A A6A-06): "Not read" with its reason under it (two words), from the one state table.
    $reason = ''; if ($null -ne $row.PSObject.Properties['Reason']) { $reason = [string]$row.Reason }
    $s = Get-MspkiGuiIssuedCaState -Status ([string]$row.Status) -Reason $reason -CaName $CaName
    $tip = switch ([string]$row.Status) {
        'Unsupported' { 'Not read: this computer does not have the CA administration component.' }
        'PermissionDenied' { 'Not read: the CA refused this account the read of its database. Reading it needs {0}.' -f (Get-MspkiGuiRightPhrase -Kind CaRead -Name $CaName) }
        'Timeout' { 'Not read: the CA did not answer within the time limit.' }
        'NotRead' { [string]$s.Text + '.' }
        default { 'Not read: the read of the CA database did not finish.' }
    }
    return [pscustomobject]@{ Known = $false; Count = $(if ([string]$row.Status -eq 'Timeout') { $n } else { 0 }); Text = 'Not read'; Why = [string]$s.Short; Tip = $tip; Status = [string]$row.Status }
}

function Get-MspkiGuiPkiHierarchyView {
    <#
    .SYNOPSIS
    The Hierarchy view: one row per CA, in tree order, grouped by hierarchy. Each row says what a PKI owner asks first: type, status,
    validity with the time left, CRL state, templates served and certificates issued (when known), plus the whole row as one sentence for
    screen readers. An offline root is "expected to be off": never a failure, never "could not check".
    #>
    [CmdletBinding()]
    param([AllowNull()]$Inventory, [AllowEmptyCollection()][object[]]$Findings = @(), [AllowNull()]$RunInfo = $null)
    $out = [pscustomobject][ordered]@{ Rows = @(); Summary = ''; Hierarchies = 0; CAs = 0; OfflineRoots = 0; Model = $null; AnyIssued = $false; IssuedAsked = $false; Labels = @{} }
    $h = Get-MspkiGuiPkiHierarchy -Inventory $Inventory
    if ($null -eq $h -or @($h.Hierarchies).Count -eq 0) { return $out }
    $out.Model = $h
    $matrixCa = @{}
    if ($null -ne $Inventory.PSObject.Properties['TemplateMatrix'] -and $null -ne $Inventory.TemplateMatrix) { foreach ($c in @($Inventory.TemplateMatrix.CAs)) { if ($null -ne $c) { $matrixCa[[string]$c.Name] = $c } } }
    $caByName = @{}
    foreach ($c in @($Inventory.EnterpriseCAs)) { if ($null -ne $c -and [string]$c.Name) { $caByName[[string]$c.Name] = $c } }
    $rows = New-Object System.Collections.ArrayList
    $total = @($h.Hierarchies).Count
    # Labels drop the first word every CA name shares (the organisation), as the map does; the full name is in the tooltip and the pane.
    $labels = Get-MspkiGuiPkiShortName -Names @($h.Hierarchies | ForEach-Object { $_.Nodes } | Where-Object { $_.Kind -ne 'UnknownIssuer' } | ForEach-Object { [string]$_.Name } | Select-Object -Unique)
    $anyIssued = $false; $issuedAsked = $false
    $i = 0
    foreach ($hier in @($h.Hierarchies)) {
        $i++
        $below = @($hier.Nodes | Where-Object { $_.Depth -gt 0 }).Count
        $group = 'Hierarchy {0} of {1}{2}{3}{2}{4}' -f $i, $total, $script:MspkiGuiPkiSep, $hier.Root, $(if ($below -eq 0) { 'no CA under it in this forest' } else { Format-MspkiGuiCount -Count $below -Singular 'CA under it' -Plural 'CAs under it' })
        foreach ($n in @($hier.Nodes)) {
            $isRoot = ([int]$n.Depth -eq 0)
            $card = $null
            if ($n.Enterprise -and $caByName.ContainsKey([string]$n.CAName)) { $card = Get-MspkiGuiCaCard -CA $caByName[[string]$n.CAName] -Findings $Findings -Inventory $Inventory -RunInfo $RunInfo }
            $valid = Get-MspkiGuiPkiValidity -NotAfter ([string]$n.NotAfter) -DaysLeft $n.DaysLeft -IsRoot ($n.Kind -like '*Root*') -RunInfo $RunInfo
            $offPill = New-MspkiGuiPill -Text '' -Tone Neutral
            if ($n.Kind -eq 'UnknownIssuer') {
                $statusPill = New-MspkiGuiPill -Text 'Not found' -Tone Neutral -Code 0xE9CE
                $crlPill = New-MspkiGuiPill -Text 'CRL not checked' -Tone Neutral -Code 0xE738
                $worst = ''
            }
            elseif ($null -ne $card) { $statusPill = $card.StatusPill; $crlPill = $card.CrlPill; $worst = [string]$card.Status }
            else {
                $tp = 'cacert:' + ([string]$n.Thumbprint).ToLowerInvariant()
                $own = @($Findings | Where-Object { $null -ne $_ -and ([string]$_.Target -eq [string]$n.Name -or [string]$_.Target -eq [string]$n.Subject -or ([string]$n.Thumbprint -and @($_.EntityIds) -contains $tp)) -and [string]$_.Category -ne 'CRL' })
                $worst = Get-MspkiGuiWorstStatus -Findings $own
                $statusPill = Get-MspkiGuiCaStatusPill -Findings $own
                $crlPill = Get-MspkiGuiPkiCrlPill -Name ([string]$n.Name) -Subject ([string]$n.Subject) -Findings $Findings
            }
            # GUI-9: the list's badge says the state only, so that the name of the CA keeps its room; the right this account lacks
            # (with its host) stands on a line of its own under the row, in the row's sentence and in the pane.
            $listPill = $statusPill; $rightsText = ''
            if ($null -ne $card -and $n.Kind -ne 'UnknownIssuer' -and [string]$card.RightsText) { $listPill = $card.StatePill; $rightsText = [string]$card.RightsText }
            if ($n.ExpectedOff) { $offPill = New-MspkiGuiPill -Text 'Expected to be off' -Tone Neutral -Code 0xE946 }
            # Templates served: the CA's own list when it answered, else the AD list (marked).
            $tplText = $script:MspkiGuiPkiDash; $tplTip = 'Not an Enterprise CA: it publishes no certificate templates in Active Directory.'; $tplSay = 'no templates (not an Enterprise CA)'; $tplCount = -1
            if ($n.Enterprise) {
                $mc = $null; if ($matrixCa.ContainsKey([string]$n.CAName)) { $mc = $matrixCa[[string]$n.CAName] }
                if ($null -ne $mc -and $null -ne $mc.CaCount) { $tplCount = [int]$mc.CaCount; $tplText = [string]$tplCount; $tplTip = ('{0} on the CA''s own list ({1} listed in Active Directory).' -f $mc.CaCount, $mc.AdCount); $tplSay = Format-MspkiGuiCount -Count $tplCount -Singular 'template' }
                elseif ($null -ne $mc) { $tplCount = [int]$mc.AdCount; $tplText = '{0} (AD)' -f $mc.AdCount; $tplTip = 'From Active Directory only: the CA itself was not read in this run.'; $tplSay = '{0} according to Active Directory' -f (Format-MspkiGuiCount -Count $tplCount -Singular 'template') }
                else { $ad = @($caByName[[string]$n.CAName].Templates | Where-Object { $_ }).Count; $tplCount = $ad; $tplText = '{0} (AD)' -f $ad; $tplTip = 'From Active Directory (this results file has no template matrix).'; $tplSay = '{0} according to Active Directory' -f (Format-MspkiGuiCount -Count $ad -Singular 'template') }
            }
            $issued = Get-MspkiGuiIssuedCaFact -Inventory $Inventory -CaName ([string]$n.CAName) -Enterprise ([bool]$n.Enterprise)
            if ($issued.Known) { $anyIssued = $true }
            # GUI-2 (REVIEW-GUI-1 D25): the option was on for this run (whatever came of it), so the hierarchy has a word about it.
            if ([bool]$n.Enterprise -and [string]$issued.Status -ne 'NotRequested') { $issuedAsked = $true }
            $issuedSay = $(if ($issued.Known) { '{0} issued certificates read' -f $issued.Text } elseif ($n.Enterprise) { 'issued certificates not read' } else { '' })
            $sub = [string]$n.KindText
            $notRead = ($null -ne $n.PSObject.Properties['Reason'] -and [string]$n.Reason -eq 'CertificateNotRead')
            if ($n.Kind -eq 'UnknownIssuer') { $sub = $(if ($notRead) { 'The certificate of the CA below was not read, so this run does not know who signed it' } else { 'Its certificate is not in Active Directory and no CA in this run names it' }) }
            # The host is in the wide layout's own column and in the pane; the line under the name says the type.
            # (An offline root says "Expected to be off" in its Status column; the line under the name stays the type.)
            $under = ''
            if (-not $isRoot) { $under = $(if ($n.IssuerConfirmed) { ' under {0}' -f $n.IssuerName } else { ' under {0} (issuer not confirmed)' -f $n.IssuerName }) }
            # FIX-3 B1 (REVIEW-GUI-1 D27): the sentence says the row's status too (an offline root that is fine already says "expected to be off").
            $statusSay = ''
            if ($n.Kind -ne 'UnknownIssuer' -and [string]$statusPill.Text -and -not ($n.ExpectedOff -and $worst -notin @('Warning', 'Fail', 'Critical', 'Error'))) { $statusSay = 'status: ' + ([string]$statusPill.Text).Replace($script:MspkiGuiPkiSep, ', ').ToLowerInvariant() }
            $say = (@(@(('{0}, {1}{2}' -f $n.Name, $n.KindText, $under), $(if ($n.ExpectedOff) { 'expected to be off' }), $statusSay, $(if ($n.Kind -ne 'UnknownIssuer') { $valid.Say }), ([string]$crlPill.Text), $(if ($n.Kind -ne 'UnknownIssuer') { $tplSay }), $issuedSay) | Where-Object { $_ }) -join ', ')
            [void]$rows.Add([pscustomobject][ordered]@{
                Key = [string]$n.Key; Tag = 'pkica:' + [string]$n.Key; Group = $group; Name = [string]$n.Name; Label = $(if ($labels.ContainsKey([string]$n.Name)) { [string]$labels[[string]$n.Name] } else { [string]$n.Name }); Sub = $sub; Kind = [string]$n.Kind; KindText = [string]$n.KindText
                # GUI-9: the right this account lacks, on a line of its own under the row's cells (the whole width of the list, so it is
                # never cut and never takes the room of the name); it starts under the name.
                RightsText = $rightsText; HasRights = [bool]$rightsText; RightsLine = $(if ($rightsText) { 'CA-side settings not read: ' + $rightsText } else { '' })
                RightsMargin = ('{0},-7,8,9' -f ([int]$n.Depth * 18 + $(if ($isRoot) { 0 } else { 22 })))
                Depth = [int]$n.Depth; Indent = ('{0},0,0,0' -f ([int]$n.Depth * 18)); HasParent = (-not $isRoot); NotConfirmed = ((-not $isRoot) -and -not [bool]$n.IssuerConfirmed)
                Glyph = $(if ($n.Kind -eq 'UnknownIssuer') { [string][char]0xE9CE } else { [string][char]0xEB95 })
                StatusPill = $statusPill; OffPill = $offPill; Status = $worst; ExpectedOff = [bool]$n.ExpectedOff
                # The Status column: an offline root says "Expected to be off" unless one of its own findings needs attention.
                ShownPill = $(if ($n.ExpectedOff -and $worst -notin @('Warning', 'Fail', 'Critical', 'Error')) { (New-MspkiGuiPill -Text 'Expected off' -Tone Neutral -Code 0xE946) } else { $listPill })
                Valid = $(if ($n.Kind -eq 'UnknownIssuer') { [pscustomobject]@{ Date = $script:MspkiGuiPkiDash; Left = ''; Tone = 'Neutral'; Glyph = '' } } else { $valid })
                ValidDate = $(if ($n.Kind -eq 'UnknownIssuer') { $script:MspkiGuiPkiDash } else { [string]$valid.Date }); ValidLeft = $(if ($n.Kind -eq 'UnknownIssuer') { '' } else { [string]$valid.Left }); ValidTone = [string]$valid.Tone; ValidGlyph = [string]$valid.Glyph
                CrlPill = $crlPill; CrlCell = (Get-MspkiGuiPkiCrlCell -Pill $crlPill); TemplatesText = $tplText; TemplatesTip = $tplTip; TemplateCount = $tplCount
                IssuedText = [string]$issued.Text; IssuedWhy = [string]$issued.Why; IssuedTip = [string]$issued.Tip; IssuedKnown = [bool]$issued.Known
                KeyText = $(if ($n.KeyText) { [string]$n.KeyText } else { $script:MspkiGuiPkiDash }); Host = $(if ($n.Host) { [string]$n.Host } else { $script:MspkiGuiPkiDash })
                Enterprise = [bool]$n.Enterprise; CAName = [string]$n.CAName; Say = $say; Node = $n
            })
        }
    }
    $out.Rows = $rows.ToArray(); $out.AnyIssued = $anyIssued; $out.IssuedAsked = $issuedAsked; $out.Labels = $labels
    $out.Hierarchies = $total; $out.CAs = [int]$h.Counts.CAs; $out.OfflineRoots = [int]$h.Counts.OfflineRoots
    $parts = @((Format-MspkiGuiCount -Count $total -Singular 'hierarchy' -Plural 'hierarchies'), (Format-MspkiGuiCount -Count ([int]$h.Counts.CAs) -Singular 'CA'))
    if ([int]$h.Counts.EnterpriseCAs -gt 0) { $parts += ('{0} Enterprise' -f $h.Counts.EnterpriseCAs) }
    if ([int]$h.Counts.OfflineRoots -gt 0) { $parts += ('{0} (expected to be off)' -f (Format-MspkiGuiCount -Count ([int]$h.Counts.OfflineRoots) -Singular 'offline root')) }
    # FINISH-1 B2 (AUDIT-6A A6A-05): a root with no CA of this forest under it is counted as what it is (older files have no such count).
    $pub = 0; if ($null -ne $h.Counts.PSObject.Properties['PublishedRoots']) { $pub = [int]$h.Counts.PublishedRoots }
    if ($pub -gt 0) { $parts += ('{0} published in AD with no CA under it' -f (Format-MspkiGuiCount -Count $pub -Singular 'root')) }
    if ([int]$h.Counts.UnknownIssuers -gt 0) { $parts += ('{0} not found in this run' -f (Format-MspkiGuiCount -Count ([int]$h.Counts.UnknownIssuers) -Singular 'issuer')) }
    $out.Summary = $parts -join $script:MspkiGuiPkiSep
    return $out
}

function Get-MspkiGuiPkiCaOrder {
    <#
    .SYNOPSIS
    The Enterprise CAs in hierarchy order (each root's CAs together), with the root each one sits under: the column order of the matrix and
    the group order of the CA cards and the map. CAs the hierarchy does not know keep their place at the end.
    #>
    [CmdletBinding()]
    param([AllowNull()]$Hierarchy, [AllowEmptyCollection()][string[]]$Names = @())
    $out = New-Object System.Collections.ArrayList
    $seen = @{}
    if ($null -ne $Hierarchy) {
        $i = 0
        foreach ($h in @($Hierarchy.Hierarchies)) {
            $i++
            foreach ($n in @($h.Nodes)) {
                if (-not $n.Enterprise -or $seen.ContainsKey([string]$n.CAName)) { continue }
                if ($Names.Count -gt 0 -and $Names -notcontains [string]$n.CAName) { continue }
                $seen[[string]$n.CAName] = $true
                [void]$out.Add([pscustomobject]@{ Name = [string]$n.CAName; Root = [string]$h.Root; RootKind = [string]$h.RootKind; Offline = [bool]$h.Offline; HierarchyIndex = $i; IsRoot = ([int]$n.Depth -eq 0); Key = [string]$n.Key })
            }
        }
    }
    foreach ($nm in $Names) { if (-not $seen.ContainsKey($nm)) { $seen[$nm] = $true; [void]$out.Add([pscustomobject]@{ Name = $nm; Root = ''; RootKind = ''; Offline = $false; HierarchyIndex = 0; IsRoot = $false; Key = 'ca:' + $nm.ToLowerInvariant() }) } }
    return $out.ToArray()
}

# Well-known purposes (EKU object identifiers) by the names the Windows certificate dialogs use. Display only: the OID stays beside it.
$script:MspkiGuiPkiEkuName = @{
    '1.3.6.1.5.5.7.3.1' = 'Server Authentication'; '1.3.6.1.5.5.7.3.2' = 'Client Authentication'; '1.3.6.1.5.5.7.3.3' = 'Code Signing'; '1.3.6.1.5.5.7.3.4' = 'Secure Email'
    '1.3.6.1.5.5.7.3.8' = 'Time Stamping'; '1.3.6.1.5.5.7.3.9' = 'OCSP Signing'; '1.3.6.1.5.5.8.2.2' = 'IP Security IKE Intermediate'; '1.3.6.1.5.2.3.5' = 'KDC Authentication'
    '1.3.6.1.4.1.311.10.3.1' = 'Microsoft Trust List Signing'; '1.3.6.1.4.1.311.10.3.4' = 'Encrypting File System'; '1.3.6.1.4.1.311.10.3.4.1' = 'File Recovery'
    '1.3.6.1.4.1.311.10.3.12' = 'Document Signing'; '1.3.6.1.4.1.311.20.2.1' = 'Certificate Request Agent'; '1.3.6.1.4.1.311.20.2.2' = 'Smart Card Logon'
    '1.3.6.1.4.1.311.21.5' = 'Private Key Archival'; '1.3.6.1.4.1.311.21.6' = 'Key Recovery Agent'; '1.3.6.1.4.1.311.21.19' = 'Directory Service Email Replication'
    '1.3.6.1.4.1.311.54.1.2' = 'Remote Desktop Authentication'; '2.5.29.37.0' = 'Any Purpose'
}

function Get-MspkiGuiCaCardPlace {
    <#
    .SYNOPSIS
    The Overview's CA cards in hierarchy order (B1), each with one line that says where the CA sits: "Hierarchy 2 of 2 - issued by
    Example-Root-CA2 (offline root CA, expected to be off)". With one hierarchy the line is not numbered. A CA the hierarchy does not
    know keeps its place at the end, without a line. Pure.
    #>
    [CmdletBinding()]
    param([AllowNull()]$Hierarchy, [AllowEmptyCollection()][string[]]$Names = @())
    $byKey = @{}; $byName = @{}
    $total = 0
    if ($null -ne $Hierarchy) {
        $total = @($Hierarchy.Hierarchies).Count
        foreach ($h in @($Hierarchy.Hierarchies)) { foreach ($nd in @($h.Nodes)) { $byKey[[string]$nd.Key] = $nd; if ([string]$nd.CAName) { $byName[[string]$nd.CAName] = $nd } } }
    }
    $out = New-Object System.Collections.ArrayList
    foreach ($o in @(Get-MspkiGuiPkiCaOrder -Hierarchy $Hierarchy -Names $Names)) {
        $place = ''
        if ([int]$o.HierarchyIndex -gt 0 -and $byName.ContainsKey([string]$o.Name)) {
            $nd = $byName[[string]$o.Name]
            if ([int]$nd.Depth -eq 0) { $what = 'root of its hierarchy' }
            else {
                $parent = $(if ($byKey.ContainsKey([string]$nd.ParentKey)) { $byKey[[string]$nd.ParentKey] } else { $null })
                $pn = $(if ($null -ne $parent) { [string]$parent.Name } else { [string]$nd.IssuerName })
                $what = $(if ($pn) { 'issued by {0}' -f $pn } else { 'issuer not known' })
                if ($null -ne $parent -and [string]$parent.Kind -eq 'OfflineRoot') { $what += ' (offline root CA, expected to be off)' }
                elseif ($null -ne $parent -and [string]$parent.Kind -eq 'UnknownIssuer') { $what += ' (not found in this run)' }
            }
            $place = $(if ($total -gt 1) { 'Hierarchy {0} of {1} {2} {3}' -f [int]$o.HierarchyIndex, $total, [char]0x00B7, $what } else { $what.Substring(0, 1).ToUpperInvariant() + $what.Substring(1) })
        }
        [void]$out.Add([pscustomobject]@{ Name = [string]$o.Name; Place = $place; HierarchyIndex = [int]$o.HierarchyIndex })
    }
    return $out.ToArray()
}
function Get-MspkiGuiPkiPurposeText {
    <#
    .SYNOPSIS
    A template's purposes with a name for every well-known one: a bare OID in the list ("1.3.6.1.5.5.7.3.4") becomes "Secure Email
    (1.3.6.1.5.5.7.3.4)". An OID this table does not know stays as it is.
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][string]$Purposes)
    if (-not $Purposes) { return '' }
    $parts = @($Purposes -split ',\s*(?![^()]*\))' | ForEach-Object {
            $p = $_.Trim()
            if ($p -match '^[0-9]+(\.[0-9]+)+$' -and $script:MspkiGuiPkiEkuName.ContainsKey($p)) { '{0} ({1})' -f $script:MspkiGuiPkiEkuName[$p], $p } else { $p }
        } | Where-Object { $_ })
    return ($parts -join ', ')
}

function Get-MspkiGuiPkiRightText {
    # "Who may enrol" in plain words: the engine's "2 other account(s) or group(s)" reads as "2 other accounts or groups" (SCENARIOS B2-04).
    param([AllowEmptyString()][string]$Text)
    if (-not $Text) { return '' }
    $t = [regex]::Replace($Text, '(\d+) other account\(s\) or group\(s\)', { param($m) if ($m.Groups[1].Value -eq '1') { '1 other account or group' } else { '{0} other accounts or groups' -f $m.Groups[1].Value } })
    return $t
}

function Get-MspkiGuiPkiShortName {
    <#
    .SYNOPSIS
    Short labels for a set of names that all start with the same word (the organisation): "Alcyone Meridian Issuing CA" -> "Meridian
    Issuing CA". The full name stays in tooltips and accessible names. A set that shares no first word is returned as it is.
    #>
    [CmdletBinding()]
    param([AllowEmptyCollection()][string[]]$Names = @())
    $map = @{}
    foreach ($n in $Names) { $map[$n] = $n }
    if ($Names.Count -lt 2) { return $map }
    $first = $null
    foreach ($n in $Names) {
        $m = [regex]::Match($n, '^([^\s\-_]+)[\s\-_]+(.+)$')
        if (-not $m.Success) { return $map }
        if ($null -eq $first) { $first = $m.Groups[1].Value } elseif ($first -ne $m.Groups[1].Value) { return $map }
    }
    foreach ($n in $Names) { $map[$n] = [regex]::Match($n, '^([^\s\-_]+)[\s\-_]+(.+)$').Groups[2].Value }
    return $map
}

function Get-MspkiGuiPkiPurposeList {
    # The short purpose names of a template ("Client Authentication (1.3.6...)" -> "Client Authentication"), for the Purpose filter.
    param([AllowEmptyString()][string]$Purposes)
    if (-not $Purposes) { return @() }
    return @($Purposes -split ',\s*(?![^()]*\))' | ForEach-Object { ($_ -replace '\s*\([^()]*\)\s*$', '').Trim() } | Where-Object { $_ })
}

function New-MspkiGuiPkiMatrixTable {
    <#
    .SYNOPSIS
    The matrix as an in-memory table for the grid: one row per template, the fixed columns (Name, Display, Purposes, PublishedOn, Risks...)
    and four columns per CA (W<i> word, G<i> icon, T<i> tone, R<i> sort rank). A data table sorts and filters natively, so 500 templates
    x 20 CAs never run PowerShell per row on the window's thread. Returns { Table; Columns; Counts; Purposes; ByName }.
    #>
    [CmdletBinding()]
    param([AllowNull()]$Matrix, [AllowNull()]$Hierarchy = $null)
    $t = New-Object System.Data.DataTable 'Templates'
    $t.Locale = [System.Globalization.CultureInfo]::InvariantCulture
    # SayRisk and A<i> (FIX-3 B1): what a screen reader hears for the Findings cell and for each CA's cell, in plain words.
    foreach ($c in 'Name', 'Display', 'Title', 'NameShown', 'Purposes', 'PurposeKeys', 'PurposeShort', 'Oid', 'RiskText', 'RiskTone', 'RiskGlyph', 'Say', 'SayRisk') { [void]$t.Columns.Add($c, [string]) }
    foreach ($c in 'PublishedOn', 'Risks', 'Disagree', 'NoObject', 'Order') { [void]$t.Columns.Add($c, [int]) }
    # NameWidth (GUI-2 A1, D12): about how many pixels the longest template name needs in the wide layout (display name in bold and, in
    # grey, the template's own name), from the letter counts; the page sizes the name column with it.
    $out = [pscustomobject][ordered]@{ Table = $t; Columns = @(); Counts = [pscustomobject][ordered]@{ Templates = 0; Published = 0; Nowhere = 0; Disagree = 0; WithRisks = 0; CAs = 0; CAsNotRead = 0 }; Purposes = @(); ByName = @{}; NotRead = @(); NameWidth = 0 }
    $nameWidth = 0.0
    if ($null -eq $Matrix) { return $out }
    $names = @($Matrix.CAs | Where-Object { $null -ne $_ } | ForEach-Object { [string]$_.Name })
    $order = @(Get-MspkiGuiPkiCaOrder -Hierarchy $Hierarchy -Names $names)
    $hierCount = 0; if ($null -ne $Hierarchy) { $hierCount = @($Hierarchy.Hierarchies).Count }
    # Column headers drop the first word every CA name shares (the organisation); the root each CA sits under gets the same short form.
    $rootNames = @(); if ($null -ne $Hierarchy) { $rootNames = @($Hierarchy.Hierarchies | Where-Object { [string]$_.RootKind -ne 'UnknownIssuer' } | ForEach-Object { [string]$_.Root }) }
    $short = Get-MspkiGuiPkiShortName -Names @(@($names) + $rootNames | Select-Object -Unique)
    $caRow = @{}; foreach ($c in @($Matrix.CAs)) { if ($null -ne $c) { $caRow[[string]$c.Name] = $c } }
    $cols = New-Object System.Collections.ArrayList
    for ($i = 0; $i -lt $order.Count; $i++) {
        $o = $order[$i]; $cr = $caRow[[string]$o.Name]
        foreach ($p in 'W', 'G', 'T', 'A') { [void]$t.Columns.Add(($p + $i), [string]) }
        [void]$t.Columns.Add(('R' + $i), [int])
        $read = ($null -ne $cr -and $null -ne $cr.CaCount)
        $served = $(if ($read) { [int]$cr.CaCount } elseif ($null -ne $cr) { [int]$cr.AdCount } else { 0 })
        $under = $(if ($o.IsRoot) { 'Root of its hierarchy' } elseif ($o.Root) { 'Under {0}' -f $o.Root } else { '' })
        # Under which root: said as the block number of the Hierarchy view (short, never cut); the root's name is in the tooltip.
        $underShort = $(if ($hierCount -lt 2 -or -not $o.HierarchyIndex) { '' } else { 'Hierarchy {0}' -f $o.HierarchyIndex })
        [void]$cols.Add([pscustomobject][ordered]@{
            Index = $i; Name = [string]$o.Name; Label = $(if ($short.ContainsKey([string]$o.Name)) { [string]$short[[string]$o.Name] } else { [string]$o.Name }); Root = [string]$o.Root; Under = $under; UnderShort = $underShort; Key = [string]$o.Key; Read = $read; Served = $served
            Tip = ('{0}{1}{2}{3}' -f $o.Name, $(if ($under) { "`n" + $under } else { '' }), "`n", $(if ($read) { 'Serves {0} (its own list)' -f (Format-MspkiGuiCount -Count $served -Singular 'template') } else { 'Serves {0} according to Active Directory; the CA itself was not read' -f (Format-MspkiGuiCount -Count $served -Singular 'template') }))
        })
    }
    $purposes = @{}
    $n = 0
    foreach ($r in @($Matrix.Templates)) {
        if ($null -eq $r) { continue }
        $row = $t.NewRow()
        $name = [string]$r.Name; $display = [string]$r.DisplayName
        $row['Name'] = $name; $row['Display'] = $display; $row['Title'] = $(if ($display) { $display } else { $name }); $row['NameShown'] = $(if ($display -and $display -ne $name) { $name } else { '' })
        $nw = (([string]$row['Title']).Length * 7.7) + $(if ([string]$row['NameShown']) { 12 + (([string]$row['NameShown']).Length * 6.6) } else { 0 }) + 30
        if ($nw -gt $nameWidth) { $nameWidth = $nw }
        $purposeText = Get-MspkiGuiPkiPurposeText -Purposes ([string]$r.Purposes)
        $row['Purposes'] = $purposeText; $row['Oid'] = [string]$r.Oid
        $keys = @(Get-MspkiGuiPkiPurposeList -Purposes $purposeText)
        foreach ($k in $keys) { $purposes[$k] = $true }
        $row['PurposeKeys'] = '|' + ($keys -join '|') + '|'; $row['PurposeShort'] = ($keys -join ', ')
        $state = @{}; foreach ($c in @($r.Cells)) { if ($null -ne $c) { $state[[string]$c.CA] = [string]$c.State } }
        $on = 0; $dis = 0; $says = New-Object System.Collections.ArrayList
        for ($i = 0; $i -lt $order.Count; $i++) {
            $info = Get-MspkiGuiPkiCellInfo -State $(if ($state.ContainsKey([string]$order[$i].Name)) { $state[[string]$order[$i].Name] } else { 'None' })
            $row['W' + $i] = $info.Word; $row['G' + $i] = $info.Glyph; $row['T' + $i] = $info.Tone; $row['R' + $i] = $info.Rank
            $row['A' + $i] = '{0}, {1}: {2}' -f $row['Title'], $order[$i].Name, $info.Say
            if ($info.State -ne 'None') { $on++; [void]$says.Add(('{0}: {1}' -f $order[$i].Name, $info.Say)) }
            if ($info.State -in @('AdOnly', 'CaOnly')) { $dis++ }
        }
        $risks = @($r.Risks | Where-Object { $null -ne $_ })
        $row['PublishedOn'] = $on; $row['Disagree'] = $dis; $row['Risks'] = $risks.Count
        $noObj = ($null -ne $r.ObjectFound -and $r.ObjectFound -eq $false)
        $row['NoObject'] = [int]$noObj
        # The Findings column: the worst risk finding, else what a reader needs to know about the row.
        if ($risks.Count -gt 0) {
            $worst = Get-MspkiGuiWorstStatus -Findings $risks
            $pill = Get-MspkiGuiStatusPill -Value $worst
            $row['RiskText'] = $(if ($risks.Count -eq 1) { '1 finding' } else { '{0} findings' -f $risks.Count }); $row['RiskTone'] = [string]$pill.Tone; $row['RiskGlyph'] = [string]$pill.Glyph
        }
        elseif ($noObj) { $row['RiskText'] = 'No object in AD'; $row['RiskTone'] = 'Warn'; $row['RiskGlyph'] = [string][char]0xE7BA }
        elseif ($on -eq 0) { $row['RiskText'] = 'On no CA'; $row['RiskTone'] = 'Neutral'; $row['RiskGlyph'] = [string][char]0xE738 }
        else { $row['RiskText'] = ''; $row['RiskTone'] = 'Neutral'; $row['RiskGlyph'] = '' }
        $row['SayRisk'] = '{0}, findings: {1}' -f $row['Title'], $(if ([string]$row['RiskText']) { [string]$row['RiskText'] } else { 'no finding' })
        $row['Order'] = $(if ($on -gt 0) { 0 } else { 1 })
        $row['Say'] = '{0}: {1}' -f $row['Title'], $(if ($says.Count -gt 0) { $says -join '; ' } else { 'published on no CA' })
        $t.Rows.Add($row)
        $out.ByName[$name] = $r
        $n++
        if ($on -gt 0) { $out.Counts.Published++ } else { $out.Counts.Nowhere++ }
        if ($dis -gt 0) { $out.Counts.Disagree++ }
        # FINISH-1 B2 (AUDIT-6A A6A-14): a row whose Findings cell shows a warning ("No object in AD") is a row "with findings".
        if ($risks.Count -gt 0 -or $noObj) { $out.Counts.WithRisks++ }
    }
    $t.AcceptChanges()
    $out.Columns = $cols.ToArray()
    $out.Counts.Templates = $n; $out.Counts.CAs = $cols.Count; $out.Counts.CAsNotRead = @($cols | Where-Object { -not $_.Read }).Count
    $out.NotRead = @($cols | Where-Object { -not $_.Read } | ForEach-Object { $_.Name })
    $out.Purposes = @($purposes.Keys | Sort-Object)
    $out.NameWidth = [int][math]::Ceiling($nameWidth)
    return $out
}

function Get-MspkiGuiPkiNotReadNote {
    <#
    .SYNOPSIS
    The notice above the matrix when a CA was not read: Short for the one line on screen (the short CA names of the column headers),
    Full for its tooltip and its accessible name (the whole sentence, full names). Pure.
    #>
    [CmdletBinding()]
    param([AllowEmptyCollection()][string[]]$Names = @(), [hashtable]$Labels = @{})
    $n = @($Names | Where-Object { $_ })
    if ($n.Count -eq 0) { return [pscustomobject]@{ Short = ''; Full = '' } }
    $one = ($n.Count -eq 1)
    $shown = @($n | ForEach-Object { if ($Labels.ContainsKey($_) -and [string]$Labels[$_]) { [string]$Labels[$_] } else { $_ } })
    return [pscustomobject]@{
        Short = 'Not read in this run: {0}. {1} what Active Directory lists.' -f ($shown -join ', '), $(if ($one) { 'Its column shows' } else { 'Their columns show' })
        Full  = '{0} not read in this run: {1}. {2} from Active Directory only ("AD says so"); the CA''s own list could not confirm {3}.' -f $(if ($one) { 'One CA was' } else { '{0} CAs were' -f $n.Count }), ($n -join ', '), $(if ($one) { 'Its column is' } else { 'Their columns are' }), $(if ($one) { 'it' } else { 'them' })
    }
}

function ConvertTo-MspkiGuiFilterLiteral {
    <#
    .SYNOPSIS
    Text made safe for a data-view filter: -Like escapes the pattern characters ([ ] % *) one by one and doubles quotes, for use inside
    LIKE '%...%'; without it only quotes are doubled, for use inside = '...'. The text never becomes filter syntax.
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][string]$Text, [switch]$Like)
    if (-not $Text) { return '' }
    $sb = New-Object System.Text.StringBuilder
    foreach ($ch in $Text.ToCharArray()) {
        if ($ch -eq "'") { [void]$sb.Append("''") }
        elseif ($Like -and ($ch -eq '[' -or $ch -eq ']' -or $ch -eq '%' -or $ch -eq '*')) { [void]$sb.Append('[').Append($ch).Append(']') }
        else { [void]$sb.Append($ch) }
    }
    return $sb.ToString()
}

function Get-MspkiGuiPkiColumnOrder {
    <#
    .SYNOPSIS
    FINISH-1 B2 (AUDIT-6A A6A-21): the order of the matrix's CA columns. With one CA chosen (-First, its index) that CA's column comes
    first and the others keep their order, so the rows on show stand beside the column that explains them; otherwise their own order.
    #>
    [CmdletBinding()]
    param([int]$Count = 0, [int]$First = -1)
    $o = New-Object 'System.Collections.Generic.List[int]'
    if ($Count -le 0) { return , [int[]]@() }
    if ($First -ge 0 -and $First -lt $Count) { $o.Add($First) }
    for ($i = 0; $i -lt $Count; $i++) { if ($i -ne $First -or $First -ge $Count) { $o.Add($i) } }
    return , [int[]]$o.ToArray()
}

function Get-MspkiGuiPkiMatrixFilter {
    <#
    .SYNOPSIS
    The row filter of the matrix for the search text (every word must be in the name, display name, purposes or OID), the chip (All,
    Published, Nowhere, Disagree, Risks), one CA (its column index; -1 = all) and one purpose.
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][string]$Text = '', [ValidateSet('All', 'Published', 'Nowhere', 'Disagree', 'Risks')][string]$Chip = 'All', [int]$CaIndex = -1, [AllowEmptyString()][string]$Purpose = '')
    $parts = New-Object System.Collections.ArrayList
    foreach ($w in @(([string]$Text).Trim() -split '\s+' | Where-Object { $_ })) {
        $l = ConvertTo-MspkiGuiFilterLiteral -Text $w -Like
        [void]$parts.Add(("(Name LIKE '%{0}%' OR Display LIKE '%{0}%' OR Purposes LIKE '%{0}%' OR Oid LIKE '%{0}%')" -f $l))
    }
    switch ($Chip) {
        'Published' { [void]$parts.Add('PublishedOn > 0') }
        'Nowhere' { [void]$parts.Add('PublishedOn = 0') }
        'Disagree' { [void]$parts.Add('Disagree > 0') }
        'Risks' { [void]$parts.Add('(Risks > 0 OR NoObject > 0)') }
    }
    if ($CaIndex -ge 0) { [void]$parts.Add(('R{0} > 0' -f $CaIndex)) }
    if ($Purpose) { [void]$parts.Add(("PurposeKeys LIKE '%|{0}|%'" -f (ConvertTo-MspkiGuiFilterLiteral -Text $Purpose -Like))) }
    return ($parts -join ' AND ')
}

function Get-MspkiGuiPkiMatrixExport {
    <#
    .SYNOPSIS
    The rows on show as plain values for a CSV or the clipboard: { Head; Rows }. One column per CA with the cell word in full ("Published
    (the CA confirms)"), so the file reads without the window.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][AllowEmptyCollection()][object[]]$Rows, [AllowEmptyCollection()][object[]]$Columns = @(), [hashtable]$ByName = @{})
    $full = @{ 'Published' = 'Published (the CA confirms)'; 'AD says so' = 'Published (AD says so; the CA was not read)'; 'AD only' = 'AD lists it, the CA does not offer it'; 'CA only' = 'The CA offers it, AD does not list it'; '' = '' }
    $head = @('Template', 'Display name', 'Purposes', 'Validity', 'Subject from', 'Manager approval', 'Authorised signatures', 'Minimum key size', 'May enroll', 'May auto-enroll', 'Published on (CAs)', 'Findings') + @($Columns | ForEach-Object { 'CA: ' + $_.Name })
    $yn = { param($v) if ($null -eq $v) { '' } elseif ($v) { 'yes' } else { 'no' } }
    $list = New-Object System.Collections.ArrayList
    foreach ($r in $Rows) {
        $name = [string]$r['Name']
        $m = $null; if ($ByName.ContainsKey($name)) { $m = $ByName[$name] }
        $vals = @($name, [string]$r['Display'], [string]$r['Purposes'])
        if ($null -ne $m) { $vals += @([string]$m.Validity, [string]$m.SubjectFrom, (& $yn $m.ManagerApproval), [string]$m.RaSignatures, [string]$m.MinimalKeySize, [string]$m.Enroll, [string]$m.AutoEnroll) } else { $vals += @('', '', '', '', '', '', '') }
        $vals += @([string]$r['PublishedOn'], [string]$r['Risks'])
        foreach ($c in $Columns) { $w = [string]$r['W' + $c.Index]; $vals += $(if ($full.ContainsKey($w)) { $full[$w] } else { $w }) }
        [void]$list.Add($vals)
    }
    return [pscustomobject]@{ Head = $head; Rows = $list.ToArray() }
}

function New-MspkiGuiPkiSection {
    # One section of a "CAs and templates" pane: a title with facts, links (Tag), findings or a sentence.
    param([string]$Title, [object[]]$Facts = @(), [object[]]$Links = @(), [object[]]$Findings = @(), [string]$Text = '', [string]$More = '')
    return [pscustomobject][ordered]@{
        Title = $Title; Facts = @($Facts); HasFacts = (@($Facts).Count -gt 0); Links = @($Links); HasLinks = (@($Links).Count -gt 0)
        Findings = @($Findings); HasFindings = (@($Findings).Count -gt 0); Text = $Text; HasText = [bool]$Text; More = $More; HasMore = [bool]$More
    }
}

function Get-MspkiGuiPkiRiskLink {
    # A template's risk findings as pane links (Tag = finding id, so the pane opens the finding with its walkthrough).
    param([AllowEmptyCollection()][object[]]$Risks = @(), [hashtable]$RowById = @{})
    return @(foreach ($k in @($Risks | Where-Object { $null -ne $_ })) {
            $id = [string]$k.Id
            $msg = [string]$k.Message
            if ($RowById.ContainsKey($id) -and $null -ne $RowById[$id].Finding) { $msg = [string]$RowById[$id].Finding.Message }
            [pscustomobject]@{ Id = $id; StatusPill = (Get-MspkiGuiFindingPill -Finding $k); Message = $msg; CanOpen = $RowById.ContainsKey($id) }
        })
}

function Get-MspkiGuiPkiTemplatePane {
    <#
    .SYNOPSIS
    The details pane of one template (REQUIREMENTS CT-02): what it is for, validity, where the subject comes from, approval and signature
    requirements, key size, who may enrol and auto-enrol, where it is published (one link per CA) and its risk findings (one link each).
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Template, [AllowEmptyCollection()][object[]]$Columns = @(), [hashtable]$RowById = @{}, [bool]$CanGoBack = $false, [string]$BackText = 'Back')
    $t = $Template
    $dash = $script:MspkiGuiPkiDash
    $v = { param($x) if ($null -eq $x -or '' -eq [string]$x) { $dash } else { [string]$x } }
    $fact = { param([string]$n, $val) [pscustomobject]@{ Name = $n; Value = [string]$val; Shown = (Format-MspkiGuiBreakText -Text ([string]$val)) } }
    $noObj = ($null -ne $t.ObjectFound -and $t.ObjectFound -eq $false)
    $title = $(if ([string]$t.DisplayName) { [string]$t.DisplayName } else { [string]$t.Name })
    $state = @{}; foreach ($c in @($t.Cells)) { if ($null -ne $c) { $state[[string]$c.CA] = [string]$c.State } }
    $links = New-Object System.Collections.ArrayList
    $dis = 0
    foreach ($col in $Columns) {
        $info = Get-MspkiGuiPkiCellInfo -State $(if ($state.ContainsKey([string]$col.Name)) { $state[[string]$col.Name] } else { 'None' })
        if ($info.State -eq 'None') { continue }
        if ($info.State -in @('AdOnly', 'CaOnly')) { $dis++ }
        [void]$links.Add([pscustomobject]@{ Tag = 'pkica:' + [string]$col.Key; Glyph = [string][char]0xEB95; Name = [string]$col.Label; Sub = [string]$info.Tip; Pill = (New-MspkiGuiPill -Text $info.Word -Tone $info.Tone -Code ([int][char]$info.Glyph)); Tip = 'Show what this CA serves' })
    }
    $pills = New-Object System.Collections.ArrayList
    if ($links.Count -eq 0) { [void]$pills.Add((New-MspkiGuiPill -Text 'On no CA' -Tone Neutral -Code 0xE738)) }
    else { [void]$pills.Add((New-MspkiGuiPill -Text ('Published on {0}' -f (Format-MspkiGuiCount -Count $links.Count -Singular 'CA')) -Tone Good -Code 0xE73E)) }
    if ($dis -gt 0) { [void]$pills.Add((New-MspkiGuiPill -Text 'AD and CA disagree' -Tone Warn -Code 0xE7BA)) }
    if ($noObj) { [void]$pills.Add((New-MspkiGuiPill -Text 'No object in AD' -Tone Warn -Code 0xE7BA)) }
    $risks = @(Get-MspkiGuiPkiRiskLink -Risks @($t.Risks) -RowById $RowById)
    if ($risks.Count -gt 0) { [void]$pills.Add((New-MspkiGuiPill -Text (Format-MspkiGuiCount -Count $risks.Count -Singular 'risk finding') -Tone Warn -Code 0xE7BA)) }
    $sections = New-Object System.Collections.ArrayList
    if ($noObj) {
        [void]$sections.Add((New-MspkiGuiPkiSection -Title 'Template object' -Text 'A CA lists this name, but there is no certificate template object with this name in Active Directory, so its settings could not be read. The usual cause is a template that was deleted while a CA still publishes it.'))
    }
    else {
        $approval = $(if ($null -eq $t.ManagerApproval) { $dash } elseif ($t.ManagerApproval) { 'Required: a CA manager must approve each request' } else { 'Not required: requests are issued at once' })
        $sig = $dash
        if ($null -ne $t.RaSignatures) { $sig = $(if ([int]$t.RaSignatures -eq 0) { 'None required' } else { '{0} required on each request' -f (Format-MspkiGuiCount -Count ([int]$t.RaSignatures) -Singular 'authorised signature') }) }
        # GUI-2 (REVIEW-GUI-1 D22): a setting the results do not hold says so; a bare dash gave no reason.
        $none = 'Not in this run''s data'
        $validity = $(if ([string]$t.Validity) { [string]$t.Validity } else { $none })
        if ([string]$t.Validity -and [string]$t.Renewal) { $validity = '{0} (renewal opens {1} before the end)' -f $validity, $t.Renewal }
        [void]$sections.Add((New-MspkiGuiPkiSection -Title 'What it issues' -Facts @(
                    (& $fact 'Purposes' (& $v (Get-MspkiGuiPkiPurposeText -Purposes ([string]$t.Purposes)))), (& $fact 'Validity' $validity), (& $fact 'Subject comes from' (& $v $t.SubjectFrom)),
                    (& $fact 'Manager approval' $approval), (& $fact 'Signatures' $sig),
                    (& $fact 'Minimum key size' $(if ($null -ne $t.MinimalKeySize -and [int]$t.MinimalKeySize -gt 0) { '{0} bits' -f $t.MinimalKeySize } else { $none })))))
        $aclNote = ''
        if ($null -ne $t.AclRead -and $t.AclRead -eq $false) { $aclNote = 'The permissions of this template were not returned to this account.' }
        [void]$sections.Add((New-MspkiGuiPkiSection -Title 'Who may request it' -Facts @((& $fact 'May enrol' (& $v (Get-MspkiGuiPkiRightText -Text ([string]$t.Enroll)))), (& $fact 'May auto-enrol' (& $v (Get-MspkiGuiPkiRightText -Text ([string]$t.AutoEnroll))))) `
                    -More $(if ($aclNote) { $aclNote } else { 'Broad groups and the built-in administrator groups are named; every other account or group is counted, not named (the results file holds no account names).' })))
    }
    if ($links.Count -gt 0) { [void]$sections.Add((New-MspkiGuiPkiSection -Title ('Published on ({0})' -f $links.Count) -Links $links.ToArray())) }
    else {
        # FIX-3 A6 (REVIEW-GUI-1 D23): "normal for the built-in templates" only for a template known to be built in. Schema version 1
        # templates come only with Windows; for a later version this run cannot tell built-in from custom, so the sentence is left out.
        $builtIn = ($null -ne $t.PSObject.Properties['SchemaVersion'] -and $null -ne $t.SchemaVersion -and '' -ne [string]$t.SchemaVersion -and [int]$t.SchemaVersion -eq 1)
        [void]$sections.Add((New-MspkiGuiPkiSection -Title 'Published on (0)' -Text $(if ($builtIn) { 'No CA publishes this template, so nobody can request a certificate from it. That is normal for the built-in templates an organisation does not use.' } else { 'No CA publishes this template, so nobody can request a certificate from it.' })))
    }
    if ($risks.Count -gt 0) { [void]$sections.Add((New-MspkiGuiPkiSection -Title ('Risk findings ({0})' -f $risks.Count) -Findings $risks)) }
    else { [void]$sections.Add((New-MspkiGuiPkiSection -Title 'Risk findings (0)' -Text $(if ($links.Count -eq 0) { 'No risk finding. A template published on no CA is reviewed at a lower severity.' } else { 'No risk finding: the template review found nothing that needs attention.' }))) }
    if (-not $noObj) { [void]$sections.Add((New-MspkiGuiPkiSection -Title 'Identity' -Facts @((& $fact 'Name' ([string]$t.Name)), (& $fact 'Schema version' (& $v $t.SchemaVersion)), (& $fact 'Template OID' (& $v $t.Oid))))) }
    $copy = New-Object System.Collections.ArrayList
    [void]$copy.Add(('Certificate template: {0} ({1})' -f $title, $t.Name))
    foreach ($s in $sections) {
        [void]$copy.Add(''); [void]$copy.Add([string]$s.Title)
        foreach ($f in $s.Facts) { [void]$copy.Add(('  {0}: {1}' -f $f.Name, $f.Value)) }
        foreach ($l in $s.Links) { [void]$copy.Add(('  {0}: {1}' -f $l.Name, $l.Pill.Text)) }
        foreach ($f in $s.Findings) { [void]$copy.Add(('  [{0}] {1}' -f $f.StatusPill.Text, $f.Message)) }
        if ($s.Text) { [void]$copy.Add('  ' + $s.Text) }
    }
    return [pscustomobject][ordered]@{
        Kind = 'Pki'; Sub = 'Template'; Key = 'tpl:' + [string]$t.Name; TypeGlyph = [string][char]0xE8A5; TypeText = 'Certificate template'; Title = $title
        SubTitle = $(if ($title -ne [string]$t.Name) { [string]$t.Name } else { '' }); SubTitleShown = $(if ($title -ne [string]$t.Name) { [string]$t.Name } else { '' }); HasSubTitle = ($title -ne [string]$t.Name); Pills = $pills.ToArray()
        Note = ''; HasNote = $false; Sections = $sections.ToArray(); CanGoBack = $CanGoBack; BackText = $BackText; CopyText = ($copy -join "`r`n"); EntityTag = ''; HasEntity = $false
    }
}

function Get-MspkiGuiPkiCaPane {
    <#
    .SYNOPSIS
    The details pane of one CA on the "CAs and templates" page: the row's facts in words, its place in the hierarchy, WHAT IT SERVES (every
    template with its cell state, each a link), what it issued when the run read that, and a link to the CA object.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Row, [AllowNull()]$View = $null, [AllowNull()]$Matrix = $null, [AllowNull()]$Inventory = $null, [string]$EntityId = '', [bool]$CanGoBack = $false, [string]$BackText = 'Back',
        # GUI-2 A1 (REVIEW-GUI-1 D17): the pane lists the first 25 and one line opens them all in the Templates view; a longer list would need
        # a scroll bar of its own inside the scrolling pane.
        [int]$MaxTemplates = 25,
        # The matrix table and this CA's column in it, when the page has them: the served list is then read natively.
        [AllowNull()]$Table = $null, [int]$ColumnIndex = -1)
    $n = $Row.Node
    $fact = { param([string]$nm, $val) [pscustomobject]@{ Name = $nm; Value = [string]$val; Shown = (Format-MspkiGuiBreakText -Text ([string]$val)) } }
    $pills = New-Object System.Collections.ArrayList
    # GUI-2 A1 (REVIEW-GUI-1 D15): one status in the pane, the one the CA's row shows. An offline root that is fine says "Expected to be
    # off"; what its findings say ("Healthy" with the number of notes) and its CRL state are facts under "This CA".
    $offOnly = ([string]$Row.OffPill.Text -and [string]$Row.Status -notin @('Warning', 'Fail', 'Critical', 'Error'))
    if ($offOnly) { [void]$pills.Add($Row.OffPill) }
    elseif ($null -ne $Row.PSObject.Properties['ShownPill'] -and $null -ne $Row.ShownPill -and [string]$Row.ShownPill.Text) { [void]$pills.Add($Row.ShownPill) }
    else { [void]$pills.Add($Row.StatusPill) }
    $sections = New-Object System.Collections.ArrayList
    $note = ''
    if ($n.ExpectedOff) { $note = 'A standalone root is normally kept switched off and off the network; that is how it should be. This run never contacts it: it checks the root''s certificate and its CRL where they are published (Active Directory and the addresses its certificates name).' }
    elseif ($n.Kind -eq 'PublishedRoot') { $note = 'This root''s certificate is published in Active Directory, so the computers of this forest trust it, and no CA found in this run was issued by it. It may be the root of a partner or of another PKI, or a new root before its first CA. This run never contacts it and does not say whether it is switched on or off.' }
    elseif ($n.Kind -eq 'UnknownIssuer' -and $null -ne $n.PSObject.Properties['Reason'] -and [string]$n.Reason -eq 'CertificateNotRead') { $note = 'This run could not read the certificate of the CA below (the CA did not answer and Active Directory holds no certificate for it), so it does not know who signed it. Nothing here says the issuer is missing.' }
    elseif ($n.Kind -eq 'UnknownIssuer') { $note = 'A CA in this run was signed by this name, but its certificate is not in Active Directory (Certification Authorities or AIA) and no CA named it. Without the issuer certificate clients cannot build the chain.' }
    $facts = New-Object System.Collections.ArrayList
    [void]$facts.Add((& $fact 'Type' ([string]$n.KindText)))
    if ($n.Host) { [void]$facts.Add((& $fact 'Host' ([string]$n.Host))) }
    if ($n.Kind -ne 'UnknownIssuer') {
        [void]$facts.Add((& $fact 'Valid until' ('{0}{1}' -f $Row.ValidDate, $(if ($Row.ValidLeft) { ' (' + $Row.ValidLeft + ', as of the run)' } else { '' }))))
        if ($offOnly -and [string]$Row.StatusPill.Text) { [void]$facts.Add((& $fact 'Findings' ([string]$Row.StatusPill.Text))) }
        [void]$facts.Add((& $fact 'CRL' $(if ($null -ne $Row.PSObject.Properties['CrlCell'] -and $null -ne $Row.CrlCell) { [string]$Row.CrlCell.Text } else { [string]$Row.CrlPill.Text })))
        [void]$facts.Add((& $fact 'Key and signature' ([string]$Row.KeyText)))
        if ([int]$n.Generations -gt 1) { [void]$facts.Add((& $fact 'Certificate generations' ([string]$n.Generations))) }
        # GUI-9: the right the list's badge no longer carries, in full, in text that wraps (the host breaks after a dot).
        $rowRight = $(if ($null -ne $Row.PSObject.Properties['RightsText']) { [string]$Row.RightsText } else { '' })
        if ($rowRight) {
            $rf = & $fact 'CA-side settings' ('Not read: ' + $rowRight)
            $cut = $rowRight.LastIndexOf(' ')
            if ($cut -gt 0) { $rf.Shown = 'Not read: ' + $rowRight.Substring(0, $cut + 1) + (Format-MspkiGuiBreakText -Text $rowRight.Substring($cut + 1)) }
            [void]$facts.Add($rf)
        }
    }
    [void]$sections.Add((New-MspkiGuiPkiSection -Title 'This CA' -Facts $facts.ToArray()))
    # Place in the hierarchy: the issuer and the CAs it signed, each a link.
    $hl = New-Object System.Collections.ArrayList
    if ($null -ne $View) {
        # GUI-9: in a link the name of the CA wins over its badge. The badge says the state alone ("Healthy"; the number of notes is
        # on the CA's own row and pane); the right a CA's settings need stands in the link's second line, in full (it wraps, and the
        # host breaks after a dot).
        $rightOf = {
            param($r)
            $t = $(if ($null -ne $r.PSObject.Properties['RightsText']) { [string]$r.RightsText } else { '' })
            if (-not $t) { return '' }
            $cut = $t.LastIndexOf(' ')
            if ($cut -gt 0) { $t = $t.Substring(0, $cut + 1) + (Format-MspkiGuiBreakText -Text $t.Substring($cut + 1)) }
            return ($script:MspkiGuiPkiSep + $t)
        }
        $pillOf = {
            param($r)
            $p = $(if ($null -ne $r.PSObject.Properties['ShownPill'] -and $null -ne $r.ShownPill) { $r.ShownPill } else { $r.StatusPill })
            $at = ([string]$p.Text).IndexOf($script:MspkiGuiPkiSep)
            if ($at -gt 0) { return [pscustomobject][ordered]@{ Text = ([string]$p.Text).Substring(0, $at); Tone = $p.Tone; Glyph = $p.Glyph } }
            return $p
        }
        $parent = @($View.Rows | Where-Object { $_.Key -eq [string]$n.ParentKey })[0]
        if ($null -ne $parent) { $pr = (& $rightOf $parent); [void]$hl.Add([pscustomobject]@{ Tag = $parent.Tag; Glyph = $parent.Glyph; Name = $parent.Label; Sub = $(if ($n.IssuerConfirmed) { 'Signed this CA' } else { 'Signed this CA (issuer not confirmed: matched by name)' }) + $pr; Pill = (& $pillOf $parent); Tip = 'Open this CA'; Tall = [bool]$pr }) }
        foreach ($c in @($View.Rows | Where-Object { $_.Node.ParentKey -eq [string]$n.Key })) { $cr = (& $rightOf $c); [void]$hl.Add([pscustomobject]@{ Tag = $c.Tag; Glyph = $c.Glyph; Name = $c.Label; Sub = 'Signed by this CA' + $script:MspkiGuiPkiSep + $c.KindText + $cr; Pill = (& $pillOf $c); Tip = 'Open this CA'; Tall = [bool]$cr }) }
    }
    if ($hl.Count -gt 0) { [void]$sections.Add((New-MspkiGuiPkiSection -Title 'Place in the hierarchy' -Links $hl.ToArray())) }
    elseif ([int]$n.Depth -eq 0) { [void]$sections.Add((New-MspkiGuiPkiSection -Title 'Place in the hierarchy' -Text 'A root: it signed its own certificate. No CA found in this run was signed by it.')) }
    # What it serves.
    if ($n.Enterprise) {
        $served = New-Object System.Collections.ArrayList
        $count = 0
        if ($null -ne $Table -and $ColumnIndex -ge 0 -and $Table.Columns.Contains(('R{0}' -f $ColumnIndex))) {
            # The matrix table answers natively (no pass over every template's cells): the rows this CA serves, by name.
            $sel = $Table.Select(('R{0} > 0' -f $ColumnIndex), 'Title ASC')
            $count = $sel.Count
            for ($k = 0; $k -lt $sel.Count -and $k -lt $MaxTemplates; $k++) {
                $tr = $sel[$k]
                $risk = [int]$tr['Risks']
                [void]$served.Add([pscustomobject]@{ Tag = 'tpl:' + [string]$tr['Name']; Glyph = [string][char]0xE8A5; Name = [string]$tr['Title']
                        Sub = $(if ($risk -eq 0) { [string]$tr['PurposeShort'] } else { '{0}{1}{2} risk finding{3}' -f [string]$tr['PurposeShort'], $script:MspkiGuiPkiSep, $risk, $(if ($risk -eq 1) { '' } else { 's' }) })
                        Pill = ([pscustomobject][ordered]@{ Text = [string]$tr[('W{0}' -f $ColumnIndex)]; Tone = [string]$tr[('T{0}' -f $ColumnIndex)]; Glyph = [string]$tr[('G{0}' -f $ColumnIndex)] }); Tip = 'Open this template' })
            }
        }
        elseif ($null -ne $Matrix) {
            foreach ($t in @($Matrix.Templates)) {
                if ($null -eq $t) { continue }
                $cell = @($t.Cells | Where-Object { $null -ne $_ -and [string]$_.CA -eq [string]$n.CAName })[0]
                if ($null -eq $cell -or [string]$cell.State -eq 'None') { continue }
                $count++
                if ($served.Count -ge $MaxTemplates) { continue }
                $info = Get-MspkiGuiPkiCellInfo -State ([string]$cell.State)
                $title = $(if ([string]$t.DisplayName) { [string]$t.DisplayName } else { [string]$t.Name })
                $risk = @($t.Risks | Where-Object { $null -ne $_ }).Count
                [void]$served.Add([pscustomobject]@{ Tag = 'tpl:' + [string]$t.Name; Glyph = [string][char]0xE8A5; Name = $title
                        Sub = (@(@((@(Get-MspkiGuiPkiPurposeList -Purposes (Get-MspkiGuiPkiPurposeText -Purposes ([string]$t.Purposes))) -join ', '), $(if ($risk -gt 0) { Format-MspkiGuiCount -Count $risk -Singular 'risk finding' })) | Where-Object { $_ }) -join $script:MspkiGuiPkiSep)
                        Pill = (New-MspkiGuiPill -Text $info.Word -Tone $info.Tone -Code ([int][char]$info.Glyph)); Tip = 'Open this template' })
            }
        }
        $more = ''
        if ($count -gt $served.Count) {
            $more = 'The first {0} of {1}, by name.' -f $served.Count, $count
            # One more line opens them all where there is room for them: the Templates view, filtered to this CA.
            [void]$served.Add([pscustomobject]@{ Tag = 'pkiserve:' + [string]$n.Key; Glyph = [string][char]0xE8A5; Name = ('Show all {0} in the Templates view' -f $count); Sub = 'The matrix, filtered to this CA'; Pill = (New-MspkiGuiPill -Text '' -Tone Neutral); Tip = 'Open the Templates view with only what this CA serves' })
        }
        if ($null -eq $Matrix) { [void]$sections.Add((New-MspkiGuiPkiSection -Title 'What it serves' -Text 'This results file has no template matrix (it was written by an older version). Run the health check again to see which templates this CA serves.')) }
        elseif ($count -eq 0) { [void]$sections.Add((New-MspkiGuiPkiSection -Title 'What it serves (0 templates)' -Text 'This CA publishes no certificate template, so it cannot issue from templates. For a root CA that only signs other CAs this can be intended.')) }
        else { [void]$sections.Add((New-MspkiGuiPkiSection -Title ('What it serves ({0})' -f (Format-MspkiGuiCount -Count $count -Singular 'template')) -Links $served.ToArray() -More $more)) }
        $iss = Get-MspkiGuiIssuedCaFact -Inventory $Inventory -CaName ([string]$n.CAName) -Enterprise $true
        [void]$sections.Add((New-MspkiGuiPkiSection -Title 'Certificates issued' -Text $(if ($iss.Known) { '{0} The Issued certificates view has the list.' -f $iss.Tip } else { [string]$iss.Tip })))
    }
    elseif ($n.Kind -ne 'UnknownIssuer') {
        [void]$sections.Add((New-MspkiGuiPkiSection -Title 'What it serves' -Text 'Not an Enterprise CA: it publishes no certificate templates in Active Directory. A root like this signs CA certificates and its own CRL, nothing else.'))
    }
    $copy = New-Object System.Collections.ArrayList
    [void]$copy.Add(('CA: {0} ({1})' -f $n.Name, $n.KindText))
    foreach ($s in $sections) {
        [void]$copy.Add(''); [void]$copy.Add([string]$s.Title)
        foreach ($f in $s.Facts) { [void]$copy.Add(('  {0}: {1}' -f $f.Name, $f.Value)) }
        foreach ($l in $s.Links) { [void]$copy.Add(('  {0}: {1}' -f $l.Name, $l.Pill.Text)) }
        if ($s.Text) { [void]$copy.Add('  ' + $s.Text) }
    }
    return [pscustomobject][ordered]@{
        Kind = 'Pki'; Sub = 'CA'; Key = 'pkica:' + [string]$n.Key; TypeGlyph = [string]$Row.Glyph; TypeText = [string]$n.KindText; Title = [string]$n.Name
        SubTitle = $(if ($n.Subject -and [string]$n.Subject -ne [string]$n.Name) { [string]$n.Subject } else { '' }); SubTitleShown = $(if ($n.Subject -and [string]$n.Subject -ne [string]$n.Name) { Format-MspkiGuiBreakText -Text ([string]$n.Subject) } else { '' }); HasSubTitle = ([bool]$n.Subject -and [string]$n.Subject -ne [string]$n.Name); Pills = $pills.ToArray()
        Note = $note; HasNote = [bool]$note; Sections = $sections.ToArray(); CanGoBack = $CanGoBack; BackText = $BackText; CopyText = ($copy -join "`r`n")
        EntityTag = $(if ($EntityId) { 'ent:' + $EntityId } else { '' }); HasEntity = [bool]$EntityId
        # GUI-2 C4: the same CA on the Discovery map (the window says so when the map of this run does not hold it).
        MapTag = $(if ($EntityId) { 'pkimap:' + $EntityId } else { '' }); HasMap = [bool]$EntityId
        # FINISH-1 Part C: "Can I retire this CA?" opens the Decommission readiness view (not for a name that is only an unknown issuer).
        RetireTag = $(if ($n.Kind -ne 'UnknownIssuer') { 'pkiretire:' + [string]$n.Key } else { '' }); HasRetire = ($n.Kind -ne 'UnknownIssuer')
        # GUI-7 Priority 3e: the CA certificate sheet, when the run holds a certificate of this CA.
        CertTag = 'pkicert:' + [string]$n.Thumbprint
        HasCert = ([bool][string]$n.Thumbprint -and $null -ne $Inventory -and $null -ne $Inventory.PSObject.Properties['CACertificates'] -and @($Inventory.CACertificates | Where-Object { $null -ne $_ -and [string]$_.Thumbprint -eq [string]$n.Thumbprint }).Count -gt 0)
    }
}

function Get-MspkiGuiIssuedView {
    <#
    .SYNOPSIS
    The Issued certificates view of a run: its state (NotRequested, ComponentMissing, NeedsRights, NotRead, Empty or Read), the sentence
    and the action for each state that has no rows, the per-CA status list, the summary tiles (each a filter), the templates and requesters
    with the most certificates, and a notice per capped CA. Built from Inventory.IssuedCertificates only (no row is in results.json).
    #>
    [CmdletBinding()]
    param([AllowNull()]$Inventory, [AllowEmptyString()][string]$OutputFolder = '')
    $out = [ordered]@{
        State = 'NotRequested'; HasRows = $false; Title = ''; Text = ''; Why = ''; ActionText = ''; ActionTag = ''; Glyph = [string][char]0xE8A5; Tone = 'Neutral'
        CaRows = @(); Tiles = @(); ByTemplate = @(); TopRequesters = @(); Notices = @(); Partial = $false; Total = 0; MaxRows = 50000; RowsPath = ''; RowsFileFound = $false; Summary = ''
    }
    $ic = $null
    if ($null -ne $Inventory -and $null -ne $Inventory.PSObject.Properties['IssuedCertificates']) { $ic = $Inventory.IssuedCertificates }
    $read = 'It reads the request id, template, requester, common name, validity, serial number, status, key algorithm and length of every issued or revoked certificate. It never reads a certificate, a request or a key.'
    if ($null -eq $ic -or ($null -ne $ic.PSObject.Properties['Requested'] -and -not (ConvertTo-MspkiGuiFlag -Value $ic.Requested))) {
        $out.Title = 'Issued certificates were not read in this run'
        $out.Text = 'Reading what each CA has issued is an option that is off by default. ' + $read
        $out.Why = 'Why it is off by default: a CA database can hold hundreds of thousands of rows, the read can take minutes, and it needs the CA administration component on this computer and the right to read the CA.'
        $out.ActionText = 'Open run options'; $out.ActionTag = 'options'; $out.Glyph = [string][char]0xE713
        return [pscustomobject]$out
    }
    if ($null -ne $ic.PSObject.Properties['MaxRows'] -and $ic.MaxRows) { $out.MaxRows = [int]$ic.MaxRows }
    $fmt = { param([int]$n) $n.ToString('N0', [System.Globalization.CultureInfo]::InvariantCulture) }
    $cas = @($ic.CAs | Where-Object { $null -ne $_ })
    $rows = New-Object System.Collections.ArrayList
    $notices = New-Object System.Collections.ArrayList
    $tot = @{ Total = 0; Revoked = 0; Expired = 0; E30 = 0; E60 = 0; E90 = 0; Unpub = 0 }
    $byT = @{}; $byR = @{}
    $readCount = 0
    foreach ($c in $cas) {
        $st = [string]$c.Status
        $n = 0; if ($null -ne $c.PSObject.Properties['Rows']) { $n = [int]$c.Rows }
        $pill = $null; $text = ''
        switch ($st) {
            'Read' { $pill = New-MspkiGuiPill -Text 'Read' -Tone Good -Code 0xE73E; $text = '{0} read' -f (Format-MspkiGuiCount -Count $n -Singular 'row') }
            'Truncated' {
                $pill = New-MspkiGuiPill -Text 'Capped' -Tone Warn -Code 0xE7BA; $text = 'The first {0} rows were read; the CA holds more' -f (& $fmt $n)
                [void]$notices.Add(('Capped: the first {0} rows of {1} (lowest request ids). The CA holds more; the counts and this table cover only these. The window reads at most this many rows per CA; the command line can read more.' -f (& $fmt $n), $c.CA))
            }
            'Cancelled' { $pill = New-MspkiGuiPill -Text 'Stopped' -Tone Neutral -Code 0xE893; $text = 'The run was cancelled after {0}; the CA may hold more' -f (Format-MspkiGuiCount -Count $n -Singular 'row'); [void]$notices.Add(('Stopped early: the run was cancelled while {0} was read. The counts and this table cover the {1} rows read until then.' -f $c.CA, (& $fmt $n))) }
            default {
                # FINISH-1 B2 (AUDIT-6A A6A-06): one word per state and the reason the run recorded (Get-MspkiGuiIssuedCaState).
                $reason = ''; if ($null -ne $c.PSObject.Properties['Reason']) { $reason = [string]$c.Reason }
                $s = Get-MspkiGuiIssuedCaState -Status $st -Reason $reason -CaName ([string]$c.CA)
                $pill = New-MspkiGuiPill -Text $s.Word -Tone $s.Tone -Code $s.Code; $text = [string]$s.Text
            }
        }
        [void]$rows.Add([pscustomobject]@{ Name = [string]$c.CA; Status = $st; StatusPill = $pill; Text = $text; Rows = $n })
        if ($st -in @('Read', 'Truncated', 'Cancelled')) {
            $readCount++
            $s = $null; if ($null -ne $c.PSObject.Properties['Summary']) { $s = $c.Summary }
            if ($null -ne $s) {
                $tot.Total += [int]$s.Total; $tot.Revoked += [int]$s.Revoked; $tot.Expired += [int]$s.Expired; $tot.E30 += [int]$s.Expiring30; $tot.E60 += [int]$s.Expiring60; $tot.E90 += [int]$s.Expiring90
                if ($null -ne $s.FromUnpublishedTemplates) { $tot.Unpub += [int]$s.FromUnpublishedTemplates.Count }
                foreach ($x in @($s.ByTemplate)) { if ($null -ne $x) { $k = [string]$x.Template; if (-not $byT.ContainsKey($k)) { $byT[$k] = 0 }; $byT[$k] += [int]$x.Count } }
                foreach ($x in @($s.TopRequesters)) { if ($null -ne $x) { $k = [string]$x.Requester; if (-not $byR.ContainsKey($k)) { $byR[$k] = 0 }; $byR[$k] += [int]$x.Count } }
            }
            else { $tot.Total += $n }
        }
    }
    $out.CaRows = $rows.ToArray(); $out.Notices = $notices.ToArray(); $out.Total = $tot.Total
    $statuses = @($cas | ForEach-Object { [string]$_.Status })
    if ($readCount -eq 0) {
        $finding = 'Open the finding for the steps'
        if ($cas.Count -eq 0) {
            $out.State = 'Empty'; $out.Title = 'No CA to read'; $out.Text = 'The option was on, but this run found no Enterprise CA whose database could be read.'
        }
        elseif (@($statuses | Where-Object { $_ -ne 'Unsupported' }).Count -eq 0) {
            # FIX-3 A4/A5 (REVIEW-GUI-1 D7, D8): this view has no data; the state says why and what is needed, and nothing about the
            # health of the CAs. The neutral "not available" mark, not the needs-rights lock.
            # GUI-7 W-17: the component mark, the same as on a finding and in Discovery coverage (it was the "not applicable" dash).
            $out.State = 'ComponentMissing'; $out.Tone = 'Neutral'; $out.Glyph = [string][char]0xE950
            $out.Title = 'This computer cannot read what the CAs issued'
            $out.Text = 'This view has no data: the option was on, but this computer does not have the CA administration component (the CA database view of the AD CS management tools, which is not on this computer), so the run could not read what the CAs issued.'
            $out.Why = 'What to do: run the health check, with this option on, from a computer that has the AD CS management tools (a CA server, or an administration workstation with the Certification Authority console). This tool installs nothing.'
        }
        elseif (@($statuses | Where-Object { $_ -ne 'PermissionDenied' }).Count -eq 0) {
            $out.State = 'NeedsRights'; $out.Tone = 'Admin'; $out.Glyph = [string][char]0xE72E
            $out.Title = 'This account may not read what the CAs issued'
            $out.Text = 'The option was on and the component is present, but every CA refused this account the read of its database.'
            # GUI-8 (D69): each CA is named with the exact right on it.
            $needs = @($cas | ForEach-Object { Get-MspkiGuiRightPhrase -Kind CaRead -Name ([string]$_.CA) }) -join '; '
            $out.Why = ('What to do: reading them needs {0} (CA console, Properties, Security). Ask the owner of each CA for it, or run the health check as an account that has it. ' -f $needs) + $read
        }
        else {
            $out.State = 'NotRead'; $out.Tone = 'Warn'; $out.Glyph = [string][char]0xE7BA
            $out.Title = 'No CA database could be read'
            $out.Text = 'The option was on, but the read did not finish for any CA. The list below says why for each one.'
            $out.Why = 'What to do: open the Findings page and search for "issued" to see the finding of each CA with its steps.'
        }
        $out.ActionText = 'Show the findings'; $out.ActionTag = 'findings'
        $null = $finding
        return [pscustomobject]$out
    }
    $out.Partial = ($readCount -lt $cas.Count)
    if ($tot.Total -eq 0) {
        $out.State = 'Empty'; $out.Title = 'No certificate has been issued'; $out.Glyph = [string][char]0xE8A5
        $out.Text = $(if ($out.Partial) { 'The CAs that could be read have issued no certificate. The list below says which CAs were not read.' } else { 'The CAs were read and their databases hold no issued or revoked certificate.' })
        return [pscustomobject]$out
    }
    $out.State = 'Read'; $out.HasRows = $true
    # GUI-2 (REVIEW-GUI-1 D19): one label at every width (Short stays for older callers and equals Label). "Next 60 days" includes the
    # next 30: the tooltip and the accessible name say so in full.
    $tile = { param([string]$label, [string]$full, [int]$value, [string]$tag, [string]$tone, [string]$tip) [pscustomobject]@{ Label = $label; Short = $label; Full = $full; Value = (& $fmt $value); Count = $value; Tag = $tag; Tone = $tone; Tip = $tip; Say = ('{0}: {1}' -f $full, (& $fmt $value)) } }
    $out.Tiles = @(
        (& $tile 'All' 'All certificates' $tot.Total 'q:all' 'Info' 'Every issued or revoked certificate the run read. Select to show them all.'),
        (& $tile 'Next 30 days' 'Expire within 30 days of the run' $tot.E30 'q:exp30' $(if ($tot.E30 -gt 0) { 'Warn' } else { 'Neutral' }) 'Issued, not revoked, and ending within 30 days of the run. Select to show them.'),
        (& $tile 'Next 60 days' 'Expire within 60 days of the run' $tot.E60 'q:exp60' 'Neutral' 'Issued, not revoked, and ending within 60 days of the run (includes the 30-day ones).'),
        (& $tile 'Next 90 days' 'Expire within 90 days of the run' $tot.E90 'q:exp90' 'Neutral' 'Issued, not revoked, and ending within 90 days of the run (includes the 60-day ones).'),
        (& $tile 'On no CA' 'From a template that is on no CA now' $tot.Unpub 'q:unpub' $(if ($tot.Unpub -gt 0) { 'Warn' } else { 'Neutral' }) 'Certificates whose template no CA publishes now: they cannot be renewed from that template.'),
        (& $tile 'Revoked' 'Revoked' $tot.Revoked 'q:revoked' 'Neutral' 'Certificates the CA has revoked.'),
        (& $tile 'Expired' 'Expired before the run' $tot.Expired 'q:expired' 'Neutral' 'Certificates whose validity ended before the run. Revoked ones are counted under Revoked.')
    )
    $top = { param($table, [string]$prefix) $max = 1; foreach ($v in $table.Values) { if ($v -gt $max) { $max = $v } }
        @($table.Keys | Sort-Object @{ Expression = { $table[$_] }; Descending = $true }, @{ Expression = { $_ } } | Select-Object -First 10 | ForEach-Object { [pscustomobject]@{ Name = [string]$_; Count = [int]$table[$_]; CountText = (& $fmt ([int]$table[$_])); Tag = ($prefix + [string]$_); Share = [math]::Round(100.0 * $table[$_] / $max); Say = ('{0}: {1}' -f $_, (& $fmt ([int]$table[$_]))) } }) }
    $out.ByTemplate = @(& $top $byT 'qt:')
    $out.TopRequesters = @(& $top $byR 'qr:')
    $out.Summary = '{0} certificate{1} from {2}' -f (& $fmt $tot.Total), $(if ($tot.Total -eq 1) { '' } else { 's' }), (Format-MspkiGuiCount -Count $readCount -Singular 'CA')
    if ($OutputFolder) {
        $p = Join-Path $OutputFolder 'issued-certificates.csv'
        $out.RowsPath = $p
        $out.RowsFileFound = (Test-Path -LiteralPath $p -PathType Leaf)
    }
    return [pscustomobject]$out
}

function Get-MspkiGuiIssuedSummaryPane {
    <#
    .SYNOPSIS
    The details pane of the Issued certificates view when no row is open: the result for each CA, the templates with the most
    certificates and the top requesters. Each line is a link that filters the table ("qc:<CA>", "qt:<template>", "qr:<requester>").
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$View, [hashtable]$Labels = @{})
    $v = $View
    $sections = New-Object System.Collections.ArrayList
    $count = { param([int]$n) New-MspkiGuiPill -Text ($n.ToString('N0', [System.Globalization.CultureInfo]::InvariantCulture)) -Tone Neutral }
    $cas = @(foreach ($c in @($v.CaRows)) {
            [pscustomobject]@{ Tag = $(if ([int]$c.Rows -gt 0) { 'qc:' + [string]$c.Name } else { '' }); Glyph = [string][char]0xEB95; Name = $(if ($Labels.ContainsKey([string]$c.Name)) { [string]$Labels[[string]$c.Name] } else { [string]$c.Name }); Sub = [string]$c.Text; Pill = $c.StatusPill
                Tip = $(if ([int]$c.Rows -gt 0) { 'Show the certificates of this CA in the table' } else { [string]$c.Text }) }
        })
    if ($cas.Count -gt 0) { [void]$sections.Add((New-MspkiGuiPkiSection -Title ('By CA ({0})' -f $cas.Count) -Links $cas)) }
    $tpl = @(foreach ($t in @($v.ByTemplate)) { [pscustomobject]@{ Tag = [string]$t.Tag; Glyph = [string][char]0xE8A5; Name = [string]$t.Name; Sub = 'Certificates from this template'; Pill = (& $count ([int]$t.Count)); Tip = 'Show these certificates in the table' } })
    if ($tpl.Count -gt 0) { [void]$sections.Add((New-MspkiGuiPkiSection -Title 'Templates with the most certificates' -Links $tpl)) }
    # Requesters: the account name first; the domain every requester shares is said once, under the name.
    $req = @(foreach ($r in @($v.TopRequesters)) {
            $full = [string]$r.Name; $name = $full; $dom = ''
            $i = $full.IndexOf('\'); if ($i -gt 0 -and $i -lt $full.Length - 1) { $dom = $full.Substring(0, $i); $name = $full.Substring($i + 1) }
            [pscustomobject]@{ Tag = [string]$r.Tag; Glyph = [string][char]0xE77B; Name = $name; Sub = $(if ($dom) { 'Requester in {0}' -f $dom } else { 'Requester' }); Pill = (& $count ([int]$r.Count)); Tip = ('Show the certificates {0} requested' -f $full) }
        })
    if ($req.Count -gt 0) { [void]$sections.Add((New-MspkiGuiPkiSection -Title 'Top requesters' -Links $req -More 'The ten accounts that requested the most certificates on each CA, added up. A service account at the top is normal for web enrollment, SCEP and autoenrollment.')) }
    $copy = New-Object System.Collections.ArrayList
    [void]$copy.Add(('Issued certificates: {0}' -f $v.Summary))
    foreach ($t in @($v.Tiles)) { [void]$copy.Add(('  {0}: {1}' -f $t.Label, $t.Value)) }
    foreach ($s in $sections) { [void]$copy.Add(''); [void]$copy.Add([string]$s.Title); foreach ($l in $s.Links) { [void]$copy.Add(('  {0}: {1}' -f $l.Name, $l.Pill.Text)) } }
    return [pscustomobject][ordered]@{
        Kind = 'Pki'; Sub = 'IssuedSummary'; Key = 'issued:summary'; TypeGlyph = [string][char]0xEB95; TypeText = 'Issued certificates'; Title = [string]$v.Summary
        SubTitle = ''; SubTitleShown = ''; HasSubTitle = $false; Pills = @($(if ($v.Partial) { New-MspkiGuiPill -Text 'Some CAs were not read' -Tone Admin -Code 0xE72E }), $(if (@($v.Notices).Count -gt 0) { New-MspkiGuiPill -Text 'A list was capped' -Tone Warn -Code 0xE7BA }) | Where-Object { $null -ne $_ })
        Note = 'As the run read them. Select a line to filter the table; select a certificate in the table to see it here.'; HasNote = $true
        Sections = $sections.ToArray(); CanGoBack = $false; BackText = ''; CopyText = ($copy -join "`r`n"); EntityTag = ''; HasEntity = $false
    }
}

function Get-MspkiGuiIssuedRowPane {
    <#
    .SYNOPSIS
    The details pane of one issued certificate (a row of issued-certificates.csv): every column in words, how long it has left as of the
    run, and links to its template and its CA on this page. -Row is the row's values by column name.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][hashtable]$Row, [DateTime]$AsOf = [DateTime]::UtcNow, [hashtable]$TemplateNames = @{}, [hashtable]$CaKeys = @{})
    $fact = { param([string]$n, $val) [pscustomobject]@{ Name = $n; Value = [string]$val; Shown = (Format-MspkiGuiBreakText -Text ([string]$val) -Serial:($n -eq 'Serial number')) } }
    $dash = $script:MspkiGuiPkiDash
    $inv =[System.Globalization.CultureInfo]::InvariantCulture
    $date = { param($d) if ($d -is [datetime]) { $d.ToUniversalTime().ToString('d MMM yyyy, HH:mm', $inv) + ' UTC' } else { $dash } }
    $title = [string]$Row.CommonName; if (-not $title) { $title = 'Request {0}' -f $Row.RequestText }
    $pills = New-Object System.Collections.ArrayList
    $left = ''
    $revoked = ([string]$Row.Status -eq 'Revoked')
    if ($revoked) { [void]$pills.Add((New-MspkiGuiPill -Text 'Revoked' -Tone Neutral -Code 0xE711)) }
    if ($Row.ValidTo -is [datetime]) {
        $days = ($Row.ValidTo.ToUniversalTime() - $AsOf).TotalDays
        if ($days -le 0) { $left = 'expired {0} before the run' -f (Get-MspkiGuiSpanText -Days $days -Coarse); [void]$pills.Add((New-MspkiGuiPill -Text 'Expired' -Tone Neutral -Code 0xE711)) }
        else {
            $left = '{0} left, as of the run' -f (Get-MspkiGuiSpanText -Days $days -Coarse)
            if (-not $revoked) { [void]$pills.Add($(if ($days -le 30) { New-MspkiGuiPill -Text ('Expires in {0}' -f (Get-MspkiGuiSpanText -Days $days -Coarse)) -Tone Warn -Code 0xE823 } else { New-MspkiGuiPill -Text 'Issued' -Tone Good -Code 0xE73E })) }
        }
    }
    elseif (-not $revoked) { [void]$pills.Add((New-MspkiGuiPill -Text ([string]$Row.Status) -Tone Neutral -Code 0xE946)) }
    if ([bool]$Row.Unpublished) { [void]$pills.Add((New-MspkiGuiPill -Text 'Template not published' -Tone Warn -Code 0xE7BA)) }
    $sections = New-Object System.Collections.ArrayList
    [void]$sections.Add((New-MspkiGuiPkiSection -Title 'Certificate' -Facts @(
                (& $fact 'Common name' $(if ([string]$Row.CommonName) { [string]$Row.CommonName } else { $dash })), (& $fact 'Requester' $(if ([string]$Row.Requester) { [string]$Row.Requester } else { $dash })),
                (& $fact 'Valid from' (& $date $Row.ValidFrom)), (& $fact 'Valid to' ('{0}{1}' -f (& $date $Row.ValidTo), $(if ($left) { ' (' + $left + ')' } else { '' }))),
                (& $fact 'Status' $(if (-not $revoked -and $Row.ValidTo -is [datetime] -and ($Row.ValidTo.ToUniversalTime() - $AsOf).TotalDays -le 0) { 'Expired' } else { [string]$Row.Status })), (& $fact 'Serial number' ([string]$Row.Serial)), (& $fact 'Request id' ([string]$Row.RequestText)))))
    $links = New-Object System.Collections.ArrayList
    $tn = [string]$Row.Template
    if ($tn -and $TemplateNames.ContainsKey($tn.ToLowerInvariant())) { [void]$links.Add([pscustomobject]@{ Tag = 'tpl:' + [string]$TemplateNames[$tn.ToLowerInvariant()]; Glyph = [string][char]0xE8A5; Name = $tn; Sub = 'The template it was issued from'; Pill = (New-MspkiGuiPill -Text '' -Tone Neutral); Tip = 'Open this template' }) }
    $cn = [string]$Row.CA
    if ($cn -and $CaKeys.ContainsKey($cn)) { [void]$links.Add([pscustomobject]@{ Tag = 'pkica:' + [string]$CaKeys[$cn]; Glyph = [string][char]0xEB95; Name = $cn; Sub = 'The CA that issued it'; Pill = (New-MspkiGuiPill -Text '' -Tone Neutral); Tip = 'Open this CA' }) }
    $more = ''
    if ($tn -and -not $TemplateNames.ContainsKey($tn.ToLowerInvariant())) { $more = 'Template "{0}" is not among the templates this run read from Active Directory: it was deleted or renamed after this certificate was issued, so the certificate cannot be renewed from it.' -f $tn }
    elseif (-not $tn) { $more = 'The CA recorded no template for this request.' }
    if ($links.Count -gt 0 -or $more) { [void]$sections.Add((New-MspkiGuiPkiSection -Title 'Issued from' -Links $links.ToArray() -More $more)) }
    $copy = @(('Issued certificate: {0}' -f $title)) + @($sections[0].Facts | ForEach-Object { '  {0}: {1}' -f $_.Name, $_.Value }) + @(('  Template: {0}' -f $tn), ('  CA: {0}' -f $cn))
    return [pscustomobject][ordered]@{
        Kind = 'Pki'; Sub = 'Issued'; Key = ('issued:{0}:{1}' -f $cn, $Row.RequestText); TypeGlyph = [string][char]0xEB95; TypeText = 'Issued certificate'; Title = $title
        SubTitle = ''; SubTitleShown = ''; HasSubTitle = $false; Pills = $pills.ToArray(); Note = ''; HasNote = $false; Sections = $sections.ToArray()
        CanGoBack = $true; BackText = 'Back to the summary'; CopyText = ($copy -join "`r`n"); EntityTag = ''; HasEntity = $false
    }
}

function ConvertFrom-MspkiGuiIssuedCsv {
    <#
    .SYNOPSIS
    Reads issued-certificates.csv (written by the run: every field quoted, one record per line) into an in-memory table for the grid:
    CA, RequestId, Template, Requester, CommonName, ValidFrom, ValidTo, Serial, Status, Unpublished. The file is only read. Returns
    { Table; Rows; Ms; Error }. -Unpublished: the template names no CA publishes now (lower case keys).
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$Path, [hashtable]$Unpublished = @{}, [int]$MaxRows = 1000000, [DateTime]$AsOf = [DateTime]::UtcNow,
        # GUI-2 A1 (REVIEW-GUI-1 D13): the short CA names of the page (the word every CA name shares is dropped); CaShown is what the table shows.
        [hashtable]$Labels = @{})
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $t = New-Object System.Data.DataTable 'Issued'
    $t.Locale = [System.Globalization.CultureInfo]::InvariantCulture
    [void]$t.Columns.Add('CaShown', [string])
    # The longest value of each text column, in letters: the table sizes its columns with them so that names are shown whole where they fit.
    # RequesterDomain: the domain every requester shares ("CORP" of "CORP\name"), or empty; the table then shows the account names alone.
    $chars = @{ CA = 0; Template = 0; Requester = 0; CommonName = 0; Serial = 0; RequesterDomain = '' }
    $dom = $null
    # Shown (FIX-3 A3, REVIEW-GUI-1 D3): the word the grid shows. "Revoked", else "Expired" when the validity ended before the run (-AsOf),
    # else the CA's own value. Status keeps the CA's value for the quick filters, the copy and the export.
    # Say (FIX-3 B1, REVIEW-GUI-1 D5): the row as a screen reader hears it: common name, template and expiry date.
    foreach ($c in 'CA', 'Template', 'Requester', 'CommonName', 'Serial', 'Status', 'RequestText', 'Shown', 'Say') { [void]$t.Columns.Add($c, [string]) }
    $asOfUtc = $AsOf.ToUniversalTime()
    [void]$t.Columns.Add('RequestId', [long]); [void]$t.Columns.Add('ValidFrom', [datetime]); [void]$t.Columns.Add('ValidTo', [datetime]); [void]$t.Columns.Add('Unpublished', [bool])
    # FIX-3 A2 (REVIEW-GUI-1 D2): a DataTable date column defaults to UnspecifiedLocal, which drops the UTC kind of the parsed value; the
    # pane's ToUniversalTime() then treated it as local time and shifted it by the time zone. The values are UTC and stay UTC.
    foreach ($c in 'ValidFrom', 'ValidTo') { $t.Columns[$c].DateTimeMode = [System.Data.DataSetDateTime]::Utc }
    $out = [pscustomobject]@{ Table = $t; Rows = 0; Ms = 0; Error = ''; Chars = $chars }
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { $out.Error = 'issued-certificates.csv is not beside this results file.'; return $out }
    $rx = $script:MspkiGuiPkiQuotedField
    $inv = [System.Globalization.CultureInfo]::InvariantCulture
    $styles = [System.Globalization.DateTimeStyles]::AdjustToUniversal -bor [System.Globalization.DateTimeStyles]::AssumeUniversal
    $reader = New-Object System.IO.StreamReader($Path, [System.Text.Encoding]::UTF8, $true)
    try {
        $line = $reader.ReadLine()   # the header
        $t.BeginLoadData()
        while ($null -ne ($line = $reader.ReadLine())) {
            if ($line.Length -eq 0) { continue }
            $m = $rx.Matches($line)
            if ($m.Count -lt 9) { continue }
            $v = New-Object 'string[]' 9
            for ($i = 0; $i -lt 9; $i++) {
                $s = $m[$i].Groups[1].Value
                if ($s.IndexOf('""') -ge 0) { $s = $s.Replace('""', '"') }
                # The CSV writer puts an apostrophe before a value that starts like a formula; the window shows the value itself.
                if ($s.Length -gt 1 -and $s[0] -eq "'" -and '=+-@'.IndexOf($s[1]) -ge 0) { $s = $s.Substring(1) }
                $v[$i] = $s
            }
            $row = $t.NewRow()
            $row['CA'] = $v[0]; $row['RequestText'] = $v[1]; $row['Template'] = $v[2]; $row['Requester'] = $v[3]; $row['CommonName'] = $v[4]; $row['Serial'] = $v[7]; $row['Status'] = $v[8]
            $caShown = $v[0]; if ($Labels.ContainsKey($v[0]) -and [string]$Labels[$v[0]]) { $caShown = [string]$Labels[$v[0]] }
            $row['CaShown'] = $caShown
            if ($caShown.Length -gt $chars.CA) { $chars.CA = $caShown.Length }
            if ($v[2].Length -gt $chars.Template) { $chars.Template = $v[2].Length }
            if ($v[3].Length -gt $chars.Requester) { $chars.Requester = $v[3].Length }
            if ($v[3].Length -gt 0 -and $dom -ne '') { $bs = $v[3].IndexOf('\'); $d = $(if ($bs -gt 0 -and $bs -lt $v[3].Length - 1) { $v[3].Substring(0, $bs) } else { '' }); if ($null -eq $dom) { $dom = $d } elseif ($dom -ne $d) { $dom = '' } }
            if ($v[4].Length -gt $chars.CommonName) { $chars.CommonName = $v[4].Length }
            if ($v[7].Length -gt $chars.Serial) { $chars.Serial = $v[7].Length }
            $id = 0L; if ([long]::TryParse($v[1], [ref]$id)) { $row['RequestId'] = $id }
            $d = [datetime]::MinValue
            if ([datetime]::TryParse($v[5], $inv, $styles, [ref]$d)) { $row['ValidFrom'] = $d }
            $shown = $v[8]
            if ([datetime]::TryParse($v[6], $inv, $styles, [ref]$d)) { $row['ValidTo'] = $d; if ($shown -ne 'Revoked' -and $d -le $asOfUtc) { $shown = 'Expired' } }
            $row['Shown'] = $shown
            $end = $(if ($row['ValidTo'] -is [datetime]) { ([datetime]$row['ValidTo']).ToString('d MMM yyyy', $inv) } else { 'an unknown date' })
            $row['Say'] = '{0}, {1}, {2}' -f $(if ($v[4]) { $v[4] } else { 'request ' + $v[1] + ' (no common name)' }), $(if ($v[2]) { 'template ' + $v[2] } else { 'no template' }),
                $(switch ($shown) { 'Expired' { 'expired ' + $end } 'Revoked' { 'revoked, valid to ' + $end } default { 'expires ' + $end } })
            $row['Unpublished'] = ($v[2].Length -gt 0 -and $Unpublished.ContainsKey($v[2].ToLowerInvariant()))
            $t.Rows.Add($row)
            if ($t.Rows.Count -ge $MaxRows) { break }
        }
        $t.EndLoadData()
        $t.AcceptChanges()
        # RequesterShown: a computed column (nothing is copied): the account without the domain every requester shares, else the whole value.
        if ($dom) { $chars.RequesterDomain = $dom; $chars.Requester = [math]::Max(1, $chars.Requester - $dom.Length - 1) }
        $rs = New-Object System.Data.DataColumn('RequesterShown', [string])
        $rs.Expression = $(if ($dom) { 'SUBSTRING(Requester, {0}, 4000)' -f ($dom.Length + 2) } else { 'Requester' })
        [void]$t.Columns.Add($rs)
    }
    catch { $out.Error = 'issued-certificates.csv could not be read: {0}' -f $_.Exception.Message }
    finally { $reader.Dispose() }
    $out.Rows = $t.Rows.Count; $out.Ms = [int]$sw.ElapsedMilliseconds
    return $out
}

function Get-MspkiGuiIssuedDefaultSort {
    # GUI-2 (REVIEW-GUI-1 D20): with several CAs the rows are ordered by CA first, so request ids read 1, 2, 3 and then 1, 2, 3 again
    # for the next CA, instead of 1, 1, 2, 2 as if every row were there twice.
    param([int]$CaCount = 1)
    if ($CaCount -gt 1) { return 'CA ASC, RequestId ASC' }
    return 'RequestId ASC'
}

function Get-MspkiGuiIssuedColumnPlan {
    <#
    .SYNOPSIS
    Which columns of the issued-certificates table are on show at a width, and how wide each is (GUI-2 A1 and C1; REVIEW-GUI-1 D13, D20).
    Pure. Text columns are as wide as their longest value needs (-Chars, in letters), so a name is shown whole wherever there is room;
    the common name takes what is left. Request and Template always stay. Without a choice of the user, columns join in this order while
    they fit: Requester, CA (only when several CAs issued), Valid from, Serial number. -Choice is the column chooser: a name set to
    $true is shown (the table may then scroll sideways), one set to $false is hidden. Returns Columns (Name, Visible, Width, Star),
    Choices (the chooser's list with labels and the state on show) and Cut ($true when a shown text column is narrower than its longest value).
    #>
    [CmdletBinding()]
    param([double]$Width, [hashtable]$Chars = @{}, [int]$CaCount = 1, [hashtable]$Choice = @{})
    $len = { param([string]$k, [int]$fallback) if ($Chars.ContainsKey($k) -and [int]$Chars[$k] -gt 0) { [int]$Chars[$k] } else { $fallback } }
    $clamp = { param([double]$v, [double]$lo, [double]$hi) [math]::Max($lo, [math]::Min($hi, [math]::Ceiling($v))) }
    # Natural widths: 7.2 px a letter in the body font, 6.7 px in the monospace font of the serial number, and 24 px of cell padding.
    $nat = [ordered]@{
        CA         = (& $clamp ((& $len 'CA' 18) * 7.2 + 24) 90 240)
        Request    = 84
        Template   = (& $clamp ((& $len 'Template' 20) * 7.2 + 24) 100 280)
        Requester  = (& $clamp ((& $len 'Requester' 20) * 7.2 + 24) 100 260)
        CommonName = (& $clamp ((& $len 'CommonName' 20) * 7.2 + 24) 100 320)
        ValidFrom  = 100
        ValidTo    = 100
        Serial     = (& $clamp ((& $len 'Serial' 38) * 6.7 + 24) 110 320)
        Status     = 92
    }
    $min = @{ CA = 90; Request = 84; Template = 100; Requester = 100; CommonName = 108; ValidFrom = 100; ValidTo = 100; Serial = 110; Status = 92 }
    # GUI-9: a column is never narrower than its header. "Common name" needs 104 px (it had 100). The requester's header names the
    # domain every requester shares ("Requester (CORP)"), so it can be longer than the account names under it: 6.4 px a letter of
    # the header's 12 px semi-bold text, and 26 px for the header's padding and the divider.
    $reqHead = 'Requester'
    if ($Chars.ContainsKey('RequesterDomain') -and [string]$Chars['RequesterDomain']) { $reqHead = 'Requester ({0})' -f [string]$Chars['RequesterDomain'] }
    $min.Requester = [math]::Max(100, [math]::Min(260, [math]::Ceiling($reqHead.Length * 6.4 + 26)))
    $nat.Requester = [math]::Max($nat.Requester, $min.Requester)
    $nat.CommonName = [math]::Max($nat.CommonName, $min.CommonName)
    $labels = [ordered]@{ CA = 'CA'; Requester = 'Requester'; CommonName = 'Common name'; ValidFrom = 'Valid from'; ValidTo = 'Valid to'; Serial = 'Serial number'; Status = 'Status' }
    $always = @('Request', 'Template')
    $avail = [math]::Max(0, $Width - 20)   # the vertical scroll bar and the grid's own edge
    $on = @{}
    foreach ($k in $nat.Keys) { $on[$k] = $false }
    foreach ($k in $always) { $on[$k] = $true }
    # What the user chose comes first; the rest is automatic.
    $auto = New-Object System.Collections.ArrayList
    foreach ($k in 'CommonName', 'ValidTo', 'Status', 'Requester', 'CA', 'ValidFrom', 'Serial') {
        if ($Choice.ContainsKey($k)) { $on[$k] = [bool]$Choice[$k] } else { [void]$auto.Add($k) }
    }
    # A column that is not essential joins only when every name column on show keeps its whole width (names whole first, then more columns).
    $used = { $s = 0.0; foreach ($k in $nat.Keys) { if ($on[$k]) { $s += $nat[$k] } }; $s }
    foreach ($k in $auto) {
        if ($k -eq 'CA' -and $CaCount -lt 2) { continue }
        # FIX-5 B7: with several CAs the CA column is shown by default (which CA issued a row is part of what the row is); the name
        # columns share the room with it. The column chooser can still hide it.
        if ($k -eq 'CA') { $on[$k] = $true; continue }
        # The three a reader needs most stay even when the room is short (the name columns are then narrowed, never dropped).
        if ($k -in @('CommonName', 'ValidTo', 'Status')) { $on[$k] = $true; continue }
        if ((& $used) + $nat[$k] -le $avail) { $on[$k] = $true }
    }
    # Widths: natural where it fits; when the shown set is wider than the table and nothing was chosen by hand, the name columns give way
    # down to their minimum (the value then ends in an ellipsis and its tooltip has it whole).
    $w = @{}
    foreach ($k in $nat.Keys) { $w[$k] = $(if ($k -eq 'CommonName') { $min[$k] } else { $nat[$k] }) }
    $total = { $s = 0.0; foreach ($k in $nat.Keys) { if ($on[$k]) { $s += $w[$k] } }; $s }
    $cut = $false
    $forced = @($Choice.Keys | Where-Object { [bool]$Choice[$_] }).Count -gt 0
    $flex = @('Template', 'CommonName', 'Requester', 'CA' | Where-Object { $on[$_] })
    $fixed = 0.0; foreach ($k in $nat.Keys) { if ($on[$k] -and $flex -notcontains $k) { $fixed += $nat[$k] } }
    $want = 0.0; foreach ($k in $flex) { $want += $nat[$k] }
    $room = $avail - $fixed
    if ($want -gt $room -and -not $forced) {
        # Too narrow for whole names: the name columns share the room in proportion to what each needs, none below its minimum.
        $cut = $true
        foreach ($k in $flex) { $w[$k] = [math]::Max($min[$k], [math]::Floor($nat[$k] * $room / $want)) }
        # GUI-9: a column lifted to its minimum takes the difference from the name columns that still have some to give (the one with
        # the most first), so the set is never wider than the table while the minimums fit (no sideways scroll bar at the minimum size).
        $over = -$room; foreach ($k in $flex) { $over += $w[$k] }
        foreach ($k in @($flex | Sort-Object { $min[$_] - $w[$_] })) {
            if ($over -le 0) { break }
            $give = [math]::Min($over, $w[$k] - $min[$k])
            if ($give -gt 0) { $w[$k] = $w[$k] - $give; $over -= $give }
        }
    }
    else { foreach ($k in $flex) { $w[$k] = $nat[$k] } }
    # The common name takes what is left (a star column in the grid); when it is hidden, the template does.
    $left = $avail - (& $total)
    $star = $(if ($on['CommonName']) { 'CommonName' } else { 'Template' })
    if ($left -gt 0) { $w[$star] = $w[$star] + [math]::Floor($left) }
    elseif ($left -lt 0 -and -not $forced -and $w[$star] + $left -ge $min[$star]) { $w[$star] = $w[$star] + [math]::Ceiling($left) }
    $cols = @(foreach ($k in $nat.Keys) { [pscustomobject][ordered]@{ Name = $k; Visible = [bool]$on[$k]; Width = [double]$w[$k]; Star = ($k -eq $star) } })
    $choices = @(foreach ($k in $labels.Keys) { [pscustomobject][ordered]@{ Name = $k; Label = [string]$labels[$k]; Checked = [bool]$on[$k]; Say = ('Show the column {0}' -f $labels[$k]) } })
    return [pscustomobject][ordered]@{ Columns = $cols; Choices = $choices; Cut = $cut; Width = $Width }
}

function Get-MspkiGuiIssuedStatePane {
    <#
    .SYNOPSIS
    The details pane of the Issued certificates view when the run holds no rows (GUI-2 A3): the result for each CA, what the option
    reads, and what to do, so the pane says something useful instead of "nothing selected". Pure; built from Get-MspkiGuiIssuedView.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$View, [hashtable]$Labels = @{})
    $v = $View
    $fact = { param([string]$n, $val) [pscustomobject]@{ Name = $n; Value = [string]$val; Shown = [string]$val } }
    $read = 'The request id, template, requester, common name, validity, serial number, status, key algorithm and length of every issued or revoked certificate. It never reads a certificate, a request or a key.'
    $sections = New-Object System.Collections.ArrayList
    $cas = @($v.CaRows | Where-Object { $null -ne $_ })
    if ($cas.Count -gt 0) {
        $facts = @(foreach ($c in $cas) { & $fact $(if ($Labels.ContainsKey([string]$c.Name) -and [string]$Labels[[string]$c.Name]) { [string]$Labels[[string]$c.Name] } else { [string]$c.Name }) ([string]$c.Text) })
        [void]$sections.Add((New-MspkiGuiPkiSection -Title ('Result for each CA ({0})' -f $cas.Count) -Facts $facts))
    }
    $pill = $null
    switch ([string]$v.State) {
        'NotRequested' {
            $pill = New-MspkiGuiPill -Text 'Not requested' -Tone Neutral -Code 0xE738
            [void]$sections.Add((New-MspkiGuiPkiSection -Title 'What the option reads' -Text $read))
            [void]$sections.Add((New-MspkiGuiPkiSection -Title 'Why it is off by default' -Text 'A CA database can hold hundreds of thousands of rows, the read can take minutes, and it needs the CA administration component on this computer and the right to read the CA.'))
            [void]$sections.Add((New-MspkiGuiPkiSection -Title 'How to turn it on' -Text 'Open Run options, turn on "Also read what each CA has issued", and run the health check again. The window reads at most 50,000 rows per CA.'))
        }
        default {
            $pill = $(switch ([string]$v.State) {
                    # The same word and tone as the per-CA list (Get-MspkiGuiIssuedCaState).
                    'ComponentMissing' { $s = Get-MspkiGuiIssuedCaState -Status 'Unsupported'; New-MspkiGuiPill -Text $s.Word -Tone $s.Tone -Code $s.Code }
                    'NeedsRights' { $s = Get-MspkiGuiIssuedCaState -Status 'PermissionDenied'; New-MspkiGuiPill -Text $s.Word -Tone $s.Tone -Code $s.Code }
                    'NotRead' { $s = Get-MspkiGuiIssuedCaState -Status 'NotRead'; New-MspkiGuiPill -Text $s.Word -Tone $s.Tone -Code $s.Code }
                    default { New-MspkiGuiPill -Text 'No certificates' -Tone Neutral -Code 0xE738 }
                })
            $why = ([string]$v.Why) -replace '^What to do:\s*', ''
            if ($why) { [void]$sections.Add((New-MspkiGuiPkiSection -Title 'What to do' -Text ($why.Substring(0, 1).ToUpperInvariant() + $why.Substring(1)))) }
            [void]$sections.Add((New-MspkiGuiPkiSection -Title 'What the option reads' -Text $read))
        }
    }
    $copy = New-Object System.Collections.ArrayList
    [void]$copy.Add(('Issued certificates: {0}' -f $v.Title))
    if ([string]$v.Text) { [void]$copy.Add([string]$v.Text) }
    foreach ($s in $sections) {
        [void]$copy.Add(''); [void]$copy.Add([string]$s.Title)
        foreach ($f in $s.Facts) { [void]$copy.Add(('  {0}: {1}' -f $(if ($cas.Count -gt 0) { @($cas | Where-Object { $Labels[[string]$_.Name] -eq $f.Name -or [string]$_.Name -eq $f.Name } | Select-Object -First 1 | ForEach-Object { [string]$_.Name }) } else { $f.Name }), $f.Value)) }
        if ($s.Text) { [void]$copy.Add('  ' + $s.Text) }
    }
    return [pscustomobject][ordered]@{
        Kind = 'Pki'; Sub = 'IssuedState'; Key = 'issued:state'; TypeGlyph = [string][char]0xEB95; TypeText = 'Issued certificates'; Title = [string]$v.Title
        SubTitle = ''; SubTitleShown = ''; HasSubTitle = $false; Pills = @($pill | Where-Object { $null -ne $_ }); Note = ''; HasNote = $false
        Sections = $sections.ToArray(); CanGoBack = $false; BackText = ''; CopyText = ($copy -join "`r`n"); EntityTag = ''; HasEntity = $false
    }
}

function Get-MspkiGuiIssuedFilter {
    <#
    .SYNOPSIS
    The row filter of the issued-certificates table: search words (each must be in the template, requester, common name, serial number or
    request id), one CA, and one quick filter (the tag of a summary tile or of a top template or requester). -AsOf is the time of the run:
    "expires within 30 days" counts from it, like every countdown in the window.
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][string]$Text = '', [AllowEmptyString()][string]$Ca = '', [AllowEmptyString()][string]$Quick = '', [DateTime]$AsOf = [DateTime]::UtcNow)
    $parts = New-Object System.Collections.ArrayList
    foreach ($w in @(([string]$Text).Trim() -split '\s+' | Where-Object { $_ })) {
        $l = ConvertTo-MspkiGuiFilterLiteral -Text $w -Like
        [void]$parts.Add(("(Template LIKE '%{0}%' OR Requester LIKE '%{0}%' OR CommonName LIKE '%{0}%' OR Serial LIKE '%{0}%' OR RequestText LIKE '%{0}%')" -f $l))
    }
    if ($Ca) { [void]$parts.Add(("CA = '{0}'" -f (ConvertTo-MspkiGuiFilterLiteral -Text $Ca))) }
    $date = { param([DateTime]$d) '#' + $d.ToString('MM/dd/yyyy HH:mm:ss', [System.Globalization.CultureInfo]::InvariantCulture) + '#' }
    $now = & $date $AsOf
    if ($Quick -match '^q:exp(30|60|90)$') { [void]$parts.Add(("Status = 'Issued' AND ValidTo > {0} AND ValidTo <= {1}" -f $now, (& $date $AsOf.AddDays([int]$Matches[1])))) }
    elseif ($Quick -eq 'q:unpub') { [void]$parts.Add('Unpublished = true') }
    elseif ($Quick -eq 'q:revoked') { [void]$parts.Add("Status = 'Revoked'") }
    elseif ($Quick -eq 'q:expired') { [void]$parts.Add(('ValidTo <= {0} AND Status <> ''Revoked''' -f $now)) }
    elseif ($Quick.StartsWith('qt:')) { $v = $Quick.Substring(3); if ($v -eq '(no template)') { [void]$parts.Add("(Template = '' OR Template IS NULL)") } else { [void]$parts.Add(("Template = '{0}'" -f (ConvertTo-MspkiGuiFilterLiteral -Text $v))) } }
    elseif ($Quick.StartsWith('qr:')) { [void]$parts.Add(("Requester = '{0}'" -f (ConvertTo-MspkiGuiFilterLiteral -Text $Quick.Substring(3)))) }
    return ($parts -join ' AND ')
}

function Get-MspkiGuiIssuedQuickLabel {
    # The words of the removable chip that names the quick filter on show.
    param([AllowEmptyString()][string]$Quick)
    if ($Quick -match '^q:exp(30|60|90)$') { return ('Expire within {0} days of the run' -f $Matches[1]) }
    switch ($Quick) { 'q:unpub' { return 'From templates no longer published' } 'q:revoked' { return 'Revoked' } 'q:expired' { return 'Already expired' } }
    if ($Quick.StartsWith('qt:')) { return ('Template: {0}' -f $Quick.Substring(3)) }
    if ($Quick.StartsWith('qr:')) { return ('Requester: {0}' -f $Quick.Substring(3)) }
    return ''
}

function Get-MspkiGuiRetireGap {
    <#
    .SYNOPSIS
    FINISH-1 Part C: one line of "what could not be checked" of the decommission readiness (src/Model/DecommissionReadiness.ps1) as the
    window shows it: { State; What; Action }. State is a short plain word ("Needs rights", "Component missing", "Not asked for", ...);
    Action is the one thing that closes the gap, in the window's words (never a parameter name: users only use the window).
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][string]$Line = '',
        # GUI-8 (D69): the CA the line is about, so that "needs rights" names the exact right on it.
        [AllowEmptyString()][string]$CaName = '')
    $state = 'Not checked'; $what = $Line; $action = ''
    if ($Line -match 'was not read \((\w+)\)') {
        $what = 'The certificates it issued: the list of issued certificates of this CA was not read.'
        switch ($Matches[1]) {
            'PermissionDenied' { $state = 'Needs rights'; $action = 'Run again as an account that has {0} (CA administrators and certificate managers have it).' -f (Get-MspkiGuiRightPhrase -Kind CaRead -Name $CaName) }
            'Unsupported' { $state = 'Component missing'; $action = 'Run again on a computer that has the CA database reader (it comes with the AD CS management tools).' }
            'Timeout' { $state = 'Stopped at the time limit'; $action = 'Run again; a large CA database needs a longer time limit for this read.' }
            'Cancelled' { $state = 'Run was cancelled'; $action = 'Run again and let it finish.' }
            default { $state = 'Not read'; $action = 'Run again; the Findings page says why the read failed.' }
        }
    }
    elseif ($Line -match 'was not asked for') {
        $state = 'Not asked for'
        $what = 'The certificates it issued: this run did not read the list of issued certificates.'
        $action = 'Run again with "Also read what each CA has issued" turned on, on a computer that has the CA database reader, as an account that may read the CA.'
    }
    elseif ($Line -match 'not an Enterprise CA') {
        $state = 'Not readable from here'
        $what = 'The certificates it issued: it is not an Enterprise CA of this forest, so its database cannot be read from here.'
        $action = 'Look on the CA itself: its own console lists what it issued.'
    }
    elseif ($Line -match 'template matrix is not in this result') { $state = 'Not in this result'; $action = 'Run the health check again with this version of the tool.' }
    elseif ($Line -match 'older version') { $state = 'Older result'; $action = 'Run the health check again with this version of the tool.' }
    elseif ($Line -match '^Certificates held on other computers') { $state = 'Outside this tool' }
    return [pscustomobject]@{ State = $state; What = $what; Action = $action }
}

function Get-MspkiGuiRetirePane {
    <#
    .SYNOPSIS
    FINISH-1 Part C (docs/GUI-DESIGN.md section 15): the "Decommission readiness" view of one CA on the "CAs and templates" page:
    "Can <CA> be retired?". The verdict in words (and as the first pill), what it means, the blocking items by kind with links to the
    evidence, the clean-up, what could not be checked with the one action that closes each gap, and how a retirement goes. Pure: it
    reads Inventory.DecommissionReadiness as the run wrote it. Nothing here changes anything, and the pane offers no action that does.

    .DESCRIPTION
    State: NotReady, NotKnown, ReadyExcept, NothingFound (the model's verdicts); NotInResult (the file has no readiness, or not for this CA);
    NotAsked (the run was asked about other CAs only); NotCovered (the run worked it out for all of its CAs and holds no data on this one). Partial is true when a part that a user can close was not checked.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]$Row, [AllowNull()]$Readiness = $null, [AllowNull()]$View = $null, [hashtable]$TemplateByName = @{},
        [hashtable]$RowById = @{}, [AllowNull()]$Knowledge = $null, [bool]$CanGoBack = $false, [string]$BackText = 'Back', [int]$MaxLinks = 25
    )
    $name = [string]$Row.Name
    $caName = $(if ($null -ne $Row.PSObject.Properties['CAName'] -and [string]$Row.CAName) { [string]$Row.CAName } else { $name })
    $fact = { param([string]$nm, $val) [pscustomobject]@{ Name = $nm; Value = [string]$val; Shown = (Format-MspkiGuiBreakText -Text ([string]$val)) } }
    $kindOf = { param([string]$k, [string]$p) if ($null -ne $Knowledge -and $null -ne $Knowledge.Kinds -and $Knowledge.Kinds.ContainsKey($k)) { [string]$Knowledge.Kinds[$k][$p] } elseif ($p -eq 'Title') { $k } else { '' } }
    $noPill = New-MspkiGuiPill -Text '' -Tone Neutral
    $entry = $null; $asked = @()
    if ($null -ne $Readiness) {
        foreach ($c in @($Readiness.CAs)) { if ($null -ne $c -and [string]$c.CA -ieq $caName) { $entry = $c; break } }
        if ($null -ne $Readiness.PSObject.Properties['Requested']) { $asked = @($Readiness.Requested | Where-Object { $_ }) }
    }
    $pills = New-Object System.Collections.ArrayList
    $sections = New-Object System.Collections.ArrayList
    $state = 'NotInResult'; $note = ''; $partial = $false; $verdictText = ''
    if ($null -eq $entry) {
        [void]$pills.Add((New-MspkiGuiPill -Text 'Not worked out' -Tone Neutral -Code 0xE9CE))
        $covered = @($(if ($null -ne $Readiness) { $Readiness.CAs } else { @() }) | Where-Object { $null -ne $_ }).Count
        $runAgain = $true
        if ($null -ne $Readiness -and ($asked.Count -eq 0 -or ($asked.Count -eq 1 -and [string]$asked[0] -ieq 'all CAs of the run'))) {
            # The run worked it out for every CA it holds data on (the model's own words for "no names were given"), and this CA is
            # not among them: say that, and do not send the user to run again (FINISH-1 D3, seen in the real window).
            $state = 'NotCovered'; $runAgain = $false
            $note = 'This run worked the answer out for {0}: the Enterprise CAs of the forest and the CAs whose certificates Active Directory publishes. {1} is not one of them, so the run holds nothing to answer from.' -f $(if ($covered -eq 1) { '1 CA' } else { '{0} CAs' -f $covered }), $name
        }
        elseif ($null -ne $Readiness -and $asked.Count -gt 0) {
            $state = 'NotAsked'
            $note = 'This run was asked about these CAs only: {0}. It did not work out whether {1} can be retired.' -f ($asked -join ', '), $name
        }
        else { $note = 'This results file does not say whether this CA can be retired: it was written by an older version of the tool, or the run stopped before this part.' }
        if ($runAgain) { [void]$sections.Add((New-MspkiGuiPkiSection -Title 'What to do' -Text 'Run the health check again from this window. The answer is worked out at the end of every run, from what the run read; nothing is changed by it.')) }
        else { [void]$sections.Add((New-MspkiGuiPkiSection -Title 'What to do' -Text 'Running the health check again will not change this. Look on the CA itself: its own database says what it issued. A CA that signed other CAs cannot be retired while one of them is in use.')) }
    }
    else {
        $state = [string]$entry.Verdict
        $verdictText = [string]$entry.VerdictText
        $tone = $(switch ($state) { 'NotReady' { 'Warn' } 'NotKnown' { 'Warn' } 'ReadyExcept' { 'Info' } default { 'Good' } })
        $code = $(switch ($state) { 'NotReady' { 0xE7BA } 'NotKnown' { 0xE9CE } 'ReadyExcept' { 0xE946 } default { 0xE73E } })
        [void]$pills.Add((New-MspkiGuiPill -Text $verdictText -Tone $tone -Code $code))
        $gaps = @($entry.NotChecked | Where-Object { $_ } | ForEach-Object { Get-MspkiGuiRetireGap -Line ([string]$_) -CaName ([string]$name) })
        $closable = @($gaps | Where-Object { $_.State -ne 'Outside this tool' }).Count
        $partial = ($closable -gt 0)
        if ($partial) { [void]$pills.Add((New-MspkiGuiPill -Text (Format-MspkiGuiCount -Count $closable -Singular 'part not checked' -Plural 'parts not checked') -Tone Warn -Code 0xE9CE)) }
        $note = '{0} This page changes nothing: it is the reading list for the people who plan the retirement.' -f [string]$entry.Meaning
        $items = @($entry.Items | Where-Object { $null -ne $_ })
        foreach ($kind in @('ValidCertificates', 'IssuedCA', 'TemplatesOnlyHere', 'LocalCertificates', 'Services', 'DirectoryEntries')) {
            $mine = @($items | Where-Object { [string]$_.Kind -eq $kind })
            if ($mine.Count -eq 0) { continue }
            $title = '{0} ({1})' -f (& $kindOf $kind 'Title'), $(if ($kind -eq 'DirectoryEntries') { 'clean-up after the retirement' } else { 'blocks retirement' })
            $facts = New-Object System.Collections.ArrayList
            $links = New-Object System.Collections.ArrayList
            $finds = New-Object System.Collections.ArrayList
            $more = (& $kindOf $kind 'Advice')
            foreach ($i in $mine) {
                switch ($kind) {
                    'ValidCertificates' {
                        # The model's two sentences as a list a screen reader reads in order: the count, the last expiry, then one
                        # line per template. A detail in another shape is shown as it is.
                        $count = $(if ([string]$i.Name -match '^(\d+) valid') { Format-MspkiGuiCount -Count ([int]$Matches[1]) -Singular 'certificate' } else { [string]$i.Name })
                        [void]$facts.Add((& $fact 'Valid now' $count))
                        $d = [string]$i.Detail
                        if ($d -match '^By template: (.+?)\. The last one expires on (\d{4}-\d{2}-\d{2})\.(.*)$') {
                            $by = $Matches[1]; $last = $Matches[2]; $rest = ([string]$Matches[3]).Trim()
                            [void]$facts.Add((& $fact 'Last expiry' $last))
                            foreach ($part in ($by -split ';\s*')) {
                                if ($part -match '^(.+) (\d+) \(until (\d{4}-\d{2}-\d{2})\)$') { [void]$facts.Add((& $fact ([string]$Matches[1]) ('{0}, the last until {1}' -f $Matches[2], $Matches[3]))) }
                                elseif ($part) { [void]$facts.Add((& $fact 'Template' $part)) }
                            }
                            if ($rest) { [void]$facts.Add((& $fact 'Note' $rest)) }
                        }
                        else { [void]$facts.Add((& $fact 'Detail' $d)) }
                        [void]$links.Add([pscustomobject]@{ Tag = 'pkiiss:' + $caName; Glyph = [string][char]0xEB95; Name = 'Show them in Issued certificates'; Sub = 'The table, filtered to this CA'; Pill = $noPill; Tip = 'Open the Issued certificates view with only what this CA issued' })
                    }
                    'IssuedCA' {
                        $sub = @($(if ($null -ne $View) { $View.Rows } else { @() }) | Where-Object { $null -ne $_ -and [string]$_.CAName -ieq [string]$i.Name })[0]
                        if ($null -ne $sub) { [void]$links.Add([pscustomobject]@{ Tag = 'pkica:' + [string]$sub.Key; Glyph = [string]$sub.Glyph; Name = [string]$i.Name; Sub = [string]$i.Detail; Pill = $noPill; Tip = 'Open this CA' }) }
                        else { [void]$facts.Add((& $fact ([string]$i.Name) ([string]$i.Detail))) }
                    }
                    'TemplatesOnlyHere' {
                        $names = @(([string]$i.Detail) -split ',\s*' | Where-Object { $_ })
                        foreach ($t in ($names | Select-Object -First $MaxLinks)) {
                            $shown = $t
                            if ($TemplateByName.ContainsKey($t) -and $null -ne $TemplateByName[$t] -and $null -ne $TemplateByName[$t].PSObject.Properties['DisplayName'] -and [string]$TemplateByName[$t].DisplayName) { $shown = [string]$TemplateByName[$t].DisplayName }
                            [void]$links.Add([pscustomobject]@{ Tag = 'tpl:' + $t; Glyph = [string][char]0xE8A5; Name = $shown; Sub = 'No other CA publishes it'; Pill = $noPill; Tip = 'Open this template' })
                        }
                        if ($names.Count -gt $MaxLinks) { $more = 'The first {0} of {1}, by name. {2}' -f $MaxLinks, $names.Count, $more }
                    }
                    'Services' {
                        [void]$facts.Add((& $fact 'Service' ('{0}: {1}' -f [string]$i.Name, [string]$i.Detail)))
                        # Its evidence: the finding that saw the service at that address or host.
                        foreach ($findingRow in $RowById.Values) {
                            $f = $(if ($null -ne $findingRow) { $findingRow.Finding } else { $null })
                            if ($null -eq $f -or [string]$f.Category -notin @('OCSP', 'NDES', 'WebEnrollment', 'CES', 'CEP')) { continue }
                            if (([string]$f.Endpoint -and [string]$f.Endpoint -ieq [string]$i.Detail) -or ([string]$f.Target -and [string]$f.Target -ieq [string]$i.Detail)) {
                                if (@($finds | Where-Object { $_.Id -eq [string]$f.Id }).Count -eq 0) {
                                    [void]$finds.Add([pscustomobject]@{ Id = [string]$f.Id; StatusPill = (Get-MspkiGuiFindingPill -Finding $f); Message = [string]$f.Message; CanOpen = $true })
                                }
                                break
                            }
                        }
                    }
                    # FIX-6 D5: each certificate under its own subject, not "Certificate" again and again.
                    # GUI-7 W-15: the label is the certificate's common name (a whole subject broke over three or four lines in the
                    # narrow label column); the whole subject follows the detail, where the column is wide and it wraps after a comma.
                    'LocalCertificates' {
                        $full = [string]$i.Name; $short = Get-MspkiGuiReadableName -Name $full
                        $d = [string]$i.Detail
                        if ($short -and $short -ne $full) { $d = ('{0} Subject: {1}' -f $d, $full).Trim() } else { $short = $full }
                        [void]$facts.Add((& $fact $short $d))
                    }
                    default { [void]$facts.Add((& $fact ([string]$i.Name) ([string]$i.Detail))) }
                }
            }
            [void]$sections.Add((New-MspkiGuiPkiSection -Title $title -Facts $facts.ToArray() -Links $links.ToArray() -Findings $finds.ToArray() -More $more))
        }
        if ($items.Count -eq 0) {
            [void]$sections.Add((New-MspkiGuiPkiSection -Title 'What this run found' -Text 'This run found nothing that depends on this CA and no directory entry that names it. The list below says what it could not see.'))
        }
        $gapFacts = @($gaps | ForEach-Object { & $fact ([string]$_.State) ($(if ($_.Action) { '{0} To close this gap: {1}' -f $_.What, $_.Action } else { [string]$_.What })) })
        [void]$sections.Add((New-MspkiGuiPkiSection -Title 'What could not be checked' -Facts $gapFacts -More $(if ($partial) { 'The verdict above was reached without these parts; close the gaps before deciding.' } else { '' })))
        [void]$sections.Add((New-MspkiGuiPkiSection -Title 'How a retirement goes' -Text 'In stages, each one checked with a new run: first the CA that takes over publishes the templates and the services move to it; then this CA stops issuing; its valid certificates are replaced or left to expire; it publishes a last CRL with a long validity; it is backed up and removed; the directory entries are cleaned up last (AIA and CDP stay until the last certificate has expired).' -More 'The same list is in decommission-readiness.csv in the folder of this run, and in the report.'))
    }
    $copy = New-Object System.Collections.ArrayList
    [void]$copy.Add(('Decommission readiness: {0}' -f $name))
    [void]$copy.Add(('Verdict: {0}' -f $(if ($verdictText) { $verdictText } else { 'not worked out' })))
    foreach ($p in ($pills | Select-Object -Skip 1)) { [void]$copy.Add([string]$p.Text) }
    [void]$copy.Add($note)
    foreach ($s in $sections) {
        [void]$copy.Add(''); [void]$copy.Add([string]$s.Title)
        foreach ($f in $s.Facts) { [void]$copy.Add(('  {0}: {1}' -f $f.Name, $f.Value)) }
        foreach ($l in $s.Links) { [void]$copy.Add(('  {0}' -f $l.Name)) }
        foreach ($f in $s.Findings) { [void]$copy.Add(('  {0} {1}: {2}' -f $f.Id, $f.StatusPill.Text, $f.Message)) }
        if ($s.Text) { [void]$copy.Add('  ' + $s.Text) }
        if ($s.More) { [void]$copy.Add('  ' + $s.More) }
    }
    return [pscustomobject][ordered]@{
        Kind = 'Pki'; Sub = 'Retire'; Key = 'pkiretire:' + [string]$Row.Key; TypeGlyph = [string][char]0xE9D5; TypeText = 'Decommission readiness'
        Title = ('Can {0} be retired?' -f $name); SubTitle = ''; SubTitleShown = ''; HasSubTitle = $false; Pills = $pills.ToArray()
        Note = $note; HasNote = [bool]$note; Sections = $sections.ToArray(); CanGoBack = $CanGoBack; BackText = $BackText; CopyText = ($copy -join "`r`n")
        EntityTag = ''; HasEntity = $false; MapTag = ''; HasMap = $false; RetireTag = ''; HasRetire = $false
        State = $state; Partial = $partial; Verdict = $verdictText
    }
}

function Get-MspkiGuiAddressView {
    <#
    .SYNOPSIS
    FINISH-1 Part C (docs/GUI-DESIGN.md section 14, parity PW-3 and PW-4): the "Addresses" view of the "CAs and templates" page as
    data: one table row per address the run found (Inventory.EndpointTable), the worst first, with plain words for the result and for
    each layer of the check. Pure; made in the background worker. State: Populated, Empty (the run found no address), NotInResult (an
    older results file without the table).
    #>
    [CmdletBinding()]
    param([AllowNull()]$Inventory)
    $dash = $script:MspkiGuiPkiDash
    $t = New-Object System.Data.DataTable 'Addresses'
    foreach ($c in 'Url', 'Host', 'Kind', 'KindText', 'Scope', 'FoundIn', 'CAs', 'Dns', 'Tcp', 'Tls', 'Http', 'Content', 'DnsText', 'TcpText', 'TlsText', 'HttpText', 'ContentText', 'Result', 'ResultText', 'Tone', 'Glyph', 'StatusCode', 'FindingIds', 'Search', 'Say') { [void]$t.Columns.Add($c, [string]) }
    [void]$t.Columns.Add('Contacted', [bool]); [void]$t.Columns.Add('Rank', [int]); [void]$t.Columns.Add('Findings', [int])
    $et = $null
    if ($null -ne $Inventory -and $null -ne $Inventory.PSObject.Properties['EndpointTable']) { $et = $Inventory.EndpointTable }
    $state = 'NotInResult'
    $word = @{ Fail = 'Failed'; Refused = 'Refused'; Warning = 'Warning'; Pass = 'OK' }
    $rank = @{ Critical = 6; Fail = 5; Error = 4; Warning = 3; Skipped = 2; Information = 1; Pass = 1 }
    $counts = [ordered]@{ Addresses = 0; Contacted = 0; NotContacted = 0; Failing = 0; Warning = 0 }
    $kinds = @{}; $results = @{}
    if ($null -ne $et) {
        $state = 'Empty'
        foreach ($e in @($et.Rows | Where-Object { $null -ne $_ -and [string]$_.Url })) {
            $state = 'Populated'
            $row = $t.NewRow()
            $contacted = [bool]$e.Contacted
            $result = [string]$e.Result
            $pill = $(if (-not $contacted -and $result -notin @('Critical', 'Fail', 'Error', 'Warning')) { New-MspkiGuiPill -Text 'Not contacted' -Tone Neutral -Code 0xE9CE } else { Get-MspkiGuiStatusPill -Value $result })
            $row['Url'] = [string]$e.Url; $row['Host'] = [string]$e.Host; $row['Kind'] = [string]$e.Kind; $row['KindText'] = [string]$e.KindText
            $row['Scope'] = [string]$e.Scope; $row['FoundIn'] = [string]$e.FoundIn; $row['CAs'] = [string]$e.RelatedCAs
            foreach ($l in 'Dns', 'Tcp', 'Tls', 'Http', 'Content') { $v = [string]$e.$l; $row[$l] = $v; $row[$l + 'Text'] = $(if ($word.ContainsKey($v)) { $word[$v] } else { $dash }) }
            $row['Result'] = $result; $row['ResultText'] = [string]$pill.Text; $row['Tone'] = [string]$pill.Tone; $row['Glyph'] = [string]$pill.Glyph
            $row['StatusCode'] = [string]$e.StatusCode
            $ids = @($e.FindingIds | Where-Object { $_ })
            $row['FindingIds'] = ($ids -join '|'); $row['Findings'] = $ids.Count
            $row['Contacted'] = $contacted
            $row['Rank'] = $(if ($pill.Text -eq 'Not contacted') { 0 } elseif ($rank.ContainsKey($result)) { [int]$rank[$result] } else { 1 })
            $row['Search'] = ('{0} {1} {2} {3} {4} {5} {6}' -f $e.Url, $e.KindText, $e.Kind, $e.FoundIn, $e.RelatedCAs, $e.StatusCode, $pill.Text).ToLowerInvariant()
            $row['Say'] = '{0}, {1}, {2}' -f [string]$e.Url, [string]$e.KindText, [string]$pill.Text
            $t.Rows.Add($row)
            $counts.Addresses++
            if ($contacted) { $counts.Contacted++ } else { $counts.NotContacted++ }
            if ($result -in @('Fail', 'Critical', 'Error')) { $counts.Failing++ } elseif ($result -eq 'Warning') { $counts.Warning++ }
            $kinds[[string]$e.KindText] = $true
            if (-not $results.ContainsKey([string]$pill.Text) -or [int]$row['Rank'] -gt $results[[string]$pill.Text]) { $results[[string]$pill.Text] = [int]$row['Rank'] }
        }
    }
    $t.AcceptChanges()
    $view = New-Object System.Data.DataView($t, '', 'Rank DESC, KindText ASC, Url ASC', [System.Data.DataViewRowState]::CurrentRows)
    $parts = @((Format-MspkiGuiCount -Count $counts.Addresses -Singular 'address' -Plural 'addresses'), ('{0} contacted' -f $counts.Contacted))
    if ($counts.Failing -gt 0) { $parts += ('{0} failing' -f $counts.Failing) }
    if ($counts.Warning -gt 0) { $parts += ('{0} with a warning' -f $counts.Warning) }
    if ($counts.NotContacted -gt 0) { $parts += ('{0} not contacted' -f $counts.NotContacted) }
    $title = ''; $text = ''
    if ($state -eq 'NotInResult') { $title = 'This results file has no address table'; $text = 'It was written by an older version of the tool. Run the health check again to see every address the run found, where it was found and what each check saw.' }
    elseif ($state -eq 'Empty') { $title = 'This run found no address'; $text = 'No CA certificate, CRL, OCSP or enrolment address was found: Active Directory named none and no certificate the run read carries one. The Findings page says what the run could read.' }
    return [pscustomobject][ordered]@{
        State = $state; Table = $t; View = $view; Counts = [pscustomobject]$counts
        Kinds = @('All') + @($kinds.Keys | Sort-Object); Results = @('All') + @($results.GetEnumerator() | Sort-Object @{ Expression = { $_.Value }; Descending = $true }, Name | ForEach-Object { [string]$_.Key })
        Summary = ($parts -join $script:MspkiGuiPkiSep); EmptyTitle = $title; EmptyText = $text
    }
}

function Get-MspkiGuiAddressColumnPlan {
    <#
    .SYNOPSIS
    The columns of the Addresses table that fit a table of -Width pixels without a horizontal scroll bar (pure). Address, Kind and
    Result always show; the five layers of the check (DNS, TCP, TLS, HTTP, Content) show together or not at all; "Found in" needs the
    most room. What does not fit is in the details pane of the row, which is beside the table.
    #>
    [CmdletBinding()]
    param([double]$Width = 0)
    $plan = [ordered]@{ Url = $true; Kind = $true; Result = $true; Layers = $false; Found = $false; KindWidth = 168 }
    # Address at least 240, Kind 168, Result 128, the layers 72 + 72 + 72 + 76 + 84, "Found in" 260, plus the scroll bar and borders.
    if ($Width -ge 240 + 168 + 128 + 376 + 28) { $plan.Layers = $true }
    if ($Width -ge 300 + 168 + 128 + 376 + 260 + 28) { $plan.Found = $true }
    if ($Width -lt 240 + 168 + 128 + 28) { $plan.KindWidth = 132 }
    return [pscustomobject]$plan
}

function Get-MspkiGuiAddressFilter {
    <#
    .SYNOPSIS
    The row filter of the Addresses table (a native data-view filter: no script runs per row). Every search word must be in the row's
    address, kind, where it was found, CA or status code; text never becomes filter syntax.
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][string]$Text = '', [AllowEmptyString()][string]$Kind = '', [AllowEmptyString()][string]$Result = '', [bool]$NotContacted = $false)
    $parts = New-Object System.Collections.ArrayList
    foreach ($w in @(([string]$Text).ToLowerInvariant() -split '\s+' | Where-Object { $_ })) { [void]$parts.Add(("Search LIKE '%{0}%'" -f (ConvertTo-MspkiGuiFilterLiteral -Text $w -Like))) }
    if ($Kind -and $Kind -ne 'All') { [void]$parts.Add(("KindText = '{0}'" -f (ConvertTo-MspkiGuiFilterLiteral -Text $Kind))) }
    if ($Result -and $Result -ne 'All') { [void]$parts.Add(("ResultText = '{0}'" -f (ConvertTo-MspkiGuiFilterLiteral -Text $Result))) }
    if ($NotContacted) { [void]$parts.Add('Contacted = false') }
    return ($parts -join ' AND ')
}

function Format-MspkiGuiFoundIn {
    <#
    .SYNOPSIS
    GUI-7 W-14: the places where the run found an address, for the narrow details pane: one place per line (a bullet before each when
    there are several), a certificate by its common name and the first eight digits of its thumbprint. Display only; the plain text is
    what is copied. Pure.
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][AllowNull()][string]$Text)
    if ([string]::IsNullOrEmpty($Text)) { return '' }
    $parts = @($Text -split ';\s+' | ForEach-Object { $_.Trim() } | Where-Object { $_ })
    $lines = @(foreach ($p in $parts) {
            # A certificate is named by its common name and the start of its thumbprint ("... SubCA01 (808AD56C...)"): enough to tell
            # two apart in a narrow column. The whole name and thumbprint are in the copied text and in endpoints.csv.
            $t = Get-MspkiGuiReadableName -Name $p
            $t = [regex]::Replace($t, '\b([0-9A-Fa-f]{8})[0-9A-Fa-f]{16,}\b', ('$1' + [string][char]0x2026))
            if ($parts.Count -gt 1) { [string][char]0x2022 + ' ' + $t } else { $t }
        })
    return ($lines -join "`n")
}

function Get-MspkiGuiAddressPane {
    <#
    .SYNOPSIS
    The details pane of one address of the Addresses view: the host as the title and the whole address under it (selectable), the result
    as a pill in words, where the run found it, what each layer of the check saw, and its findings as links. Copy starts with the address.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Row, [hashtable]$RowById = @{}, [bool]$CanGoBack = $false, [string]$BackText = 'Back')
    $fact = { param([string]$nm, $val) [pscustomobject]@{ Name = $nm; Value = [string]$val; Shown = (Format-MspkiGuiBreakText -Text ([string]$val)) } }
    $url = [string]$Row['Url']
    $contacted = [bool]$Row['Contacted']
    $pill = [pscustomobject][ordered]@{ Text = [string]$Row['ResultText']; Tone = [string]$Row['Tone']; Glyph = [string]$Row['Glyph'] }
    $sections = New-Object System.Collections.ArrayList
    $found = New-Object System.Collections.ArrayList
    # GUI-7 W-14: each place on its own line (it was one run-on string of certificate names and thumbprints); the copy keeps the plain text.
    if ([string]$Row['FoundIn']) { $fi = & $fact 'Found in' ([string]$Row['FoundIn']); $fi.Shown = Format-MspkiGuiFoundIn -Text ([string]$Row['FoundIn']); [void]$found.Add($fi) }
    if ([string]$Row['CAs']) { [void]$found.Add((& $fact 'CA' ([string]$Row['CAs']))) }
    [void]$found.Add((& $fact 'Kind' ([string]$Row['KindText'])))
    [void]$sections.Add((New-MspkiGuiPkiSection -Title 'Where the run found it' -Facts $found.ToArray()))
    $saw = New-Object System.Collections.ArrayList
    [void]$saw.Add((& $fact 'Contacted' $(if ($contacted) { 'Yes' } else { 'No' })))
    $names = [ordered]@{ Dns = 'Name (DNS)'; Tcp = 'Connection (TCP)'; Tls = 'Encryption (TLS)'; Http = 'Web answer (HTTP)'; Content = 'Content' }
    foreach ($l in $names.Keys) { if ([string]$Row[$l]) { [void]$saw.Add((& $fact $names[$l] ([string]$Row[$l + 'Text']))) } }
    # FIX-6 D5: the result in words, as the table says it, with the code after it (the code alone read as jargon).
    # GUI-7 W-33: the code has its own row ("Status code"), as on a finding; "Pass (code OK)" read as a riddle, so a pass shows no code.
    if ([string]$Row['StatusCode'] -and [string]$Row['ResultText']) { [void]$saw.Add((& $fact 'Result' ([string]$Row['ResultText']))) }
    if ([string]$Row['StatusCode'] -and [string]$Row['StatusCode'] -ne 'OK') { [void]$saw.Add((& $fact 'Status code' ([string]$Row['StatusCode']))) }
    [void]$sections.Add((New-MspkiGuiPkiSection -Title 'What the run saw' -Facts $saw.ToArray()))
    $ids = @(([string]$Row['FindingIds']) -split '\|' | Where-Object { $_ })
    if ($ids.Count -gt 0) {
        $links = @(foreach ($id in $ids) {
                $f = $(if ($RowById.ContainsKey($id) -and $null -ne $RowById[$id]) { $RowById[$id].Finding } else { $null })
                if ($null -ne $f) { [pscustomobject]@{ Id = $id; StatusPill = (Get-MspkiGuiFindingPill -Finding $f); Message = [string]$f.Message; CanOpen = $true } }
                else { [pscustomobject]@{ Id = $id; StatusPill = (New-MspkiGuiPill -Text '' -Tone Neutral); Message = 'This finding is not in the results on show.'; CanOpen = $false } }
            })
        [void]$sections.Add((New-MspkiGuiPkiSection -Title ('Findings on this address ({0})' -f $ids.Count) -Findings $links))
    }
    $note = ''
    if (-not $contacted) { $note = 'This run did not contact this address: it only lists it. An address is contacted when it belongs to this forest''s PKI and network checks are on; the Findings page says what was left out and why.' }
    $copy = New-Object System.Collections.ArrayList
    [void]$copy.Add($url)
    [void]$copy.Add(('{0}: {1}' -f [string]$Row['KindText'], [string]$pill.Text))
    foreach ($s in $sections) {
        [void]$copy.Add(''); [void]$copy.Add([string]$s.Title)
        foreach ($f in $s.Facts) { [void]$copy.Add(('  {0}: {1}' -f $f.Name, $f.Value)) }
        foreach ($f in $s.Findings) { [void]$copy.Add(('  {0} {1}: {2}' -f $f.Id, $f.StatusPill.Text, $f.Message)) }
    }
    return [pscustomobject][ordered]@{
        Kind = 'Pki'; Sub = 'Address'; Key = 'addr:' + $url; TypeGlyph = [string][char]0xE71B; TypeText = [string]$Row['KindText']
        Title = $(if ([string]$Row['Host']) { [string]$Row['Host'] } else { $url }); SubTitle = $url; SubTitleShown = (Format-MspkiGuiBreakText -Text $url); HasSubTitle = $true
        Pills = @($pill); Note = $note; HasNote = [bool]$note; Sections = $sections.ToArray(); CanGoBack = $CanGoBack; BackText = $BackText; CopyText = ($copy -join "`r`n")
        EntityTag = ''; HasEntity = $false; MapTag = ''; HasMap = $false; RetireTag = ''; HasRetire = $false
    }
}

function Get-MspkiGuiAddressPaletteItem {
    # The Addresses view in the palette: all, the failing ones, the ones the run did not contact ("pki:a:<what>").
    param($View)
    if ($null -eq $View -or [string]$View.State -ne 'Populated') { return @() }
    $list = New-Object System.Collections.ArrayList
    $g = [string][char]0xE71B
    [void]$list.Add((New-MspkiGuiPaletteEntry -Kind Command -Title ('Addresses: all {0}' -f $View.Counts.Addresses) -Detail ('AIA, CDP, OCSP and enrolment addresses{0}where found and what each check saw' -f $script:MspkiGuiPkiSep) -Glyph $g -Action 'pki:a:all' -Extra 'addresses urls endpoints aia cdp crl ocsp ces cep ndes links published' -Seq 250000))
    if ([int]$View.Counts.Failing -gt 0) { [void]$list.Add((New-MspkiGuiPaletteEntry -Kind Command -Title 'Addresses: failing' -Detail ('{0} {1}Show them in the Addresses table' -f $View.Counts.Failing, $script:MspkiGuiPkiSep) -Glyph $g -Action 'pki:a:failing' -Extra 'addresses urls endpoints broken unreachable failed' -Seq 250001)) }
    if ([int]$View.Counts.NotContacted -gt 0) { [void]$list.Add((New-MspkiGuiPaletteEntry -Kind Command -Title 'Addresses: not contacted' -Detail ('{0} {1}Show them in the Addresses table' -f $View.Counts.NotContacted, $script:MspkiGuiPkiSep) -Glyph $g -Action 'pki:a:notcontacted' -Extra 'addresses urls endpoints skipped not checked not tested' -Seq 250002)) }
    return $list.ToArray()
}

function Get-MspkiGuiPkiPaletteItem {
    # The CAs and templates of the page as palette items ("pki:ca:<key>", "pki:tpl:<name>").
    # FIX-3 B4 (REVIEW-GUI-1 D16): ranked by the CA's or template's own name and before the generic object entries of the same name
    # (MatchTitle, Boost 0); one entry per issued-certificate summary tile ("pki:q:<tag>") when the run read issued certificates.
    param($View, $Matrix, $Issued = $null)
    $list = New-Object System.Collections.ArrayList
    $i = 0
    foreach ($r in @($View.Rows)) {
        if ($null -eq $r -or $r.Kind -eq 'UnknownIssuer') { continue }
        $i++
        [void]$list.Add((New-MspkiGuiPaletteEntry -Kind Object -Title ('{0}: what it serves' -f $r.Name) -Detail ('{0} on the CAs and templates page' -f $r.KindText) -Glyph ([string]$r.Glyph) -Action ('pki:ca:' + [string]$r.Key) -Extra ('ca hierarchy serves templates ' + ([string]$r.Name).ToLowerInvariant()) -Seq (100000 + $i) -MatchTitle ([string]$r.Name) -Boost 0))
        # FINISH-1 Part C: "Can I retire this CA?" (the Decommission readiness view of the page).
        [void]$list.Add((New-MspkiGuiPaletteEntry -Kind Command -Title ('Can {0} be retired?' -f $r.Name) -Detail ('Decommission readiness{0}what still depends on this CA' -f $script:MspkiGuiPkiSep) -Glyph ([string][char]0xE9D5) -Action ('pki:retire:' + [string]$r.Key) -Extra ('decommission retire remove migrate readiness depends ' + ([string]$r.Name).ToLowerInvariant()) -Seq (150000 + $i)))
    }
    if ($null -ne $Matrix -and $null -ne $Matrix.Table) {
        foreach ($row in $Matrix.Table.Rows) {
            $i++
            [void]$list.Add((New-MspkiGuiPaletteEntry -Kind Object -Title ('Template {0}' -f [string]$row['Title']) -Detail ('Certificate template{0}{1}' -f $script:MspkiGuiPkiSep, $(if ([int]$row['PublishedOn'] -gt 0) { 'published on {0}' -f (Format-MspkiGuiCount -Count ([int]$row['PublishedOn']) -Singular 'CA') } else { 'on no CA' })) -Glyph ([string][char]0xE8A5) -Action ('pki:tpl:' + [string]$row['Name']) -Extra ('template ' + ([string]$row['Name']).ToLowerInvariant() + ' ' + ([string]$row['Purposes']).ToLowerInvariant()) -Seq (200000 + $i) -MatchTitle ([string]$row['Title']) -MatchAlso @([string]$row['Name']) -Boost 0))
        }
    }
    # FINISH-1 B3 (AUDIT-6A A6A-37): the chips of the template matrix, as the issued-certificate tiles below.
    if ($null -ne $Matrix -and $null -ne $Matrix.Counts -and [int]$Matrix.Counts.Templates -gt 0) {
        $chips = @(
            @('Nowhere', 'Templates: on no CA', [int]$Matrix.Counts.Nowhere, 'published nowhere unused not published no ca'),
            @('Disagree', 'Templates: AD and the CA disagree', [int]$Matrix.Counts.Disagree, 'mismatch differ active directory says'),
            @('Risks', 'Templates: with findings', [int]$Matrix.Counts.WithRisks, 'risk review warning no object')
        )
        foreach ($c in $chips) {
            $i++
            [void]$list.Add((New-MspkiGuiPaletteEntry -Kind Command -Title ([string]$c[1]) -Detail ('{0} {1}Show them in the template matrix' -f $c[2], $script:MspkiGuiPkiSep) -Glyph ([string][char]0xE8A5) -Action ('pki:c:' + [string]$c[0]) -Extra ('templates matrix chip filter ' + [string]$c[3]) -Seq (200000 + $i)))
        }
    }
    if ($null -ne $Issued -and [bool]$Issued.HasRows) {
        $words = @{ 'q:all' = 'all every'; 'q:exp30' = 'expiring expires within soon'; 'q:exp60' = 'expiring expires within'; 'q:exp90' = 'expiring expires within'; 'q:unpub' = 'unpublished template no ca renew'; 'q:revoked' = 'revoked'; 'q:expired' = 'expired ended' }
        foreach ($t in @($Issued.Tiles)) {
            if ($null -eq $t -or -not [string]$t.Tag) { continue }
            $i++
            $label = $(if ($null -ne $t.PSObject.Properties['Full'] -and [string]$t.Full) { [string]$t.Full } else { [string]$t.Label })
            [void]$list.Add((New-MspkiGuiPaletteEntry -Kind Command -Title ('Issued certificates: {0}{1}' -f $label.Substring(0, 1).ToLowerInvariant(), $label.Substring(1)) -Detail ('{0} {1}Show them in the issued certificates table' -f $t.Value, $script:MspkiGuiPkiSep) -Glyph ([string][char]0xEB95) -Action ('pki:' + [string]$t.Tag) -Extra ('issued certificates tile filter ' + [string]$words[[string]$t.Tag]) -Seq (300000 + $i)))
        }
    }
    return $list.ToArray()
}
function Invoke-MspkiGuiPkiJob {
    <#
    .SYNOPSIS
    One computation for the "CAs and templates" page, in the window's background worker or inline. Kind Pki: the hierarchy view and the
    matrix table of a run. Kind Issued: reads issued-certificates.csv into a table (kept in -Cache by path, size and time). Kind IssuedView:
    filters and sorts that table and returns the finished view, so the window's thread only hands it to the grid.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][hashtable]$Request, [Parameter(Mandatory = $true)][hashtable]$Cache)
    $o = $Request.Options
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    if ($Request.Kind -eq 'Pki') {
        # Another run is on show: the rows of the run before it are let go.
        $Cache.Remove('IssuedTable'); $Cache.Remove('IssuedKey')
        $inv = $o.Inventory
        $view = Get-MspkiGuiPkiHierarchyView -Inventory $inv -Findings @($o.Findings) -RunInfo $o.RunInfo
        $matrix = $null
        if ($null -ne $inv -and $null -ne $inv.PSObject.Properties['TemplateMatrix']) { $matrix = $inv.TemplateMatrix }
        $table = New-MspkiGuiPkiMatrixTable -Matrix $matrix -Hierarchy $view.Model
        $issued = Get-MspkiGuiIssuedView -Inventory $inv -OutputFolder ([string]$o.OutputFolder)
        # FINISH-1 Part C: the Addresses view (its table and sorted view are made here, off the window's thread).
        $addr = Get-MspkiGuiAddressView -Inventory $inv
        # Made here, off the window's thread: the matrix rows as a sorted view (published first, then by name) and the palette items.
        $mv = New-Object System.Data.DataView($table.Table, '', 'Order ASC, Title ASC', [System.Data.DataViewRowState]::CurrentRows)
        $pal = @(); if (Get-Command -Name New-MspkiGuiPaletteEntry -ErrorAction SilentlyContinue) { $pal = @(Get-MspkiGuiPkiPaletteItem -View $view -Matrix $table -Issued $issued) + @(Get-MspkiGuiAddressPaletteItem -View $addr) }
        return [pscustomobject]@{ Kind = 'Pki'; Gen = $Request.Gen; View = $view; Matrix = $table; MatrixView = $mv; Palette = $pal; HasMatrix = ($null -ne $matrix); Issued = $issued; Addresses = $addr; Ms = [int]$sw.ElapsedMilliseconds }
    }
    $path = [string]$o.Path
    $key = ''
    if ($path -and (Test-Path -LiteralPath $path -PathType Leaf)) { $fi = New-Object System.IO.FileInfo($path); $key = '{0}|{1}|{2}' -f $fi.FullName, $fi.Length, $fi.LastWriteTimeUtc.Ticks }
    if ($Request.Kind -eq 'Issued') {
        if (-not $key) { return [pscustomobject]@{ Kind = 'Issued'; Gen = $Request.Gen; Error = 'issued-certificates.csv is not beside this results file.'; Rows = 0; View = $null; Ms = 0 } }
        if (-not $Cache.ContainsKey('IssuedKey') -or $Cache.IssuedKey -ne $key) {
            $unpub = @{}; foreach ($n in @($o.Unpublished)) { if ($n) { $unpub[([string]$n).ToLowerInvariant()] = $true } }
            $asOf = [DateTime]::UtcNow; if ($o.ContainsKey('AsOf') -and $o.AsOf -is [datetime]) { $asOf = $o.AsOf }
            $lab = @{}; if ($o.ContainsKey('Labels') -and $o.Labels -is [hashtable]) { $lab = $o.Labels }
            $r = ConvertFrom-MspkiGuiIssuedCsv -Path $path -Unpublished $unpub -AsOf $asOf -Labels $lab
            if ($r.Error) { return [pscustomobject]@{ Kind = 'Issued'; Gen = $Request.Gen; Error = $r.Error; Rows = 0; View = $null; Ms = [int]$sw.ElapsedMilliseconds } }
            $Cache.IssuedKey = $key; $Cache.IssuedTable = $r.Table; $Cache.IssuedChars = $r.Chars
        }
    }
    if ($null -eq $Cache.IssuedTable -or ($key -and $Cache.IssuedKey -ne $key)) { return [pscustomobject]@{ Kind = $Request.Kind; Gen = $Request.Gen; Error = 'The rows are not loaded.'; Rows = 0; View = $null; Ms = 0 } }
    $filter = ''; if ($o.ContainsKey('Filter')) { $filter = [string]$o.Filter }
    $sort = 'RequestId ASC'; if ($o.ContainsKey('Sort') -and [string]$o.Sort) { $sort = [string]$o.Sort }
    $dv = New-Object System.Data.DataView($Cache.IssuedTable, $filter, $sort, [System.Data.DataViewRowState]::CurrentRows)
    return [pscustomobject]@{ Kind = $Request.Kind; Gen = $Request.Gen; Error = ''; Rows = $Cache.IssuedTable.Rows.Count; Shown = $dv.Count; View = $dv; Filter = $filter; Sort = $sort; Seq = $o.Seq; Ms = [int]$sw.ElapsedMilliseconds; Chars = $Cache.IssuedChars }
}

function Get-MspkiGuiPkiNameWidth {
    <#
    .SYNOPSIS
    Width of the template name column in the matrix's wide layout: what the longest name needs, within 320 to 560 px, and never more
    than the room the CA columns leave when they all fit (round 1 of GUI-2: the name took 26 px too many and three CA columns brought a
    sideways scroll bar at 1920 x 1080). When the CA columns do not fit anyway (Room below 320), the name keeps what it needs.
    #>
    [CmdletBinding()]
    param([double]$Need = 400, [double]$Room = 0)
    $w = [math]::Max(320, [math]::Min(560, $Need))
    if ($Room -ge 320 -and $w -gt $Room) { $w = $Room }
    return [int][math]::Floor($w)
}

function Get-MspkiGuiIssuedTileMark {
    # GUI-2 (REVIEW-GUI-1 D19): the tile that is the filter on show ("All" without one; none for a template or requester filter).
    param([AllowEmptyString()][string]$Quick = '')
    if (-not $Quick) { return 'q:all' }
    if ($Quick.StartsWith('q:')) { return $Quick }
    return ''
}

function Test-MspkiGuiPkiGlanceFit {
    # Whether the "At a glance" cards fit under the hierarchy's rows: the card's fixed parts, every row and group heading, the cards.
    param([double]$PanelHeight = 0, [int]$Rows = 0, [int]$Groups = 0,
        # GUI-9: rows that carry one more line (the right this account lacks).
        [int]$RightsRows = 0)
    if ($Rows -le 0 -or $PanelHeight -le 0) { return $false }
    return ($PanelHeight -ge (46 + 36 + 40 + $Rows * 56 + $RightsRows * 22 + $Groups * 40 + 150 + 24))
}

function Get-MspkiGuiPkiGlance {
    <#
    .SYNOPSIS
    GUI-2 C2: what the hierarchy says at a glance, shown under its rows when a small estate leaves room on a tall window: the CA
    certificate that runs out first, the CAs that need attention, the CRLs, the templates. Every number is counted from the rows on
    show (nothing new is worked out), a CRL that was not checked is never counted as healthy, and each card selects what it names.
    #>
    [CmdletBinding()]
    param([AllowNull()]$View, [int]$TemplateCount = -1)
    if ($null -eq $View) { return @() }
    $rows = @($View.Rows | Where-Object { $null -ne $_ -and [string]$_.Kind -ne 'UnknownIssuer' })
    if ($rows.Count -eq 0) { return @() }
    $sep = $script:MspkiGuiPkiSep
    $card = {
        param([string]$title, [string]$value, [string]$line, [string]$tone, [string]$tag, [string]$tip)
        [pscustomobject][ordered]@{ Title = $title; Value = $value; Line = $line; HasLine = [bool]$line; Tone = $tone; Tag = $tag; Tip = $tip; Say = ((@(('{0}: {1}' -f $title, $value), $line) | Where-Object { $_ }) -join ', ') }
    }
    # (One name and a count: the line stays on one line of a card a quarter of the list wide.)
    $more = { param([object[]]$list) $n = [string]@($list)[0].Label; if (@($list).Count -gt 1) { $n = '{0} and {1} more' -f $n, (@($list).Count - 1) }; $n }
    $out = New-Object System.Collections.ArrayList
    # 1. The CA certificate that ends first.
    $first = $null; $min = [double]::MaxValue
    foreach ($r in $rows) {
        $d = $null; if ($null -ne $r.PSObject.Properties['Node'] -and $null -ne $r.Node) { $d = $r.Node.DaysLeft }
        if ($null -eq $d -or '' -eq [string]$d) { continue }
        if ([double]$d -lt $min) { $min = [double]$d; $first = $r }
    }
    if ($null -ne $first) {
        [void]$out.Add((& $card 'Runs out first' ([string]$first.Label) ('{0}{1}{2}' -f $first.ValidDate, $sep, $first.ValidLeft) $(if ([string]$first.ValidTone -eq 'Neutral') { 'Good' } else { [string]$first.ValidTone }) ([string]$first.Tag) 'The CA certificate that ends first, as of the run. Select to show that CA.'))
    }
    else { [void]$out.Add((& $card 'Runs out first' 'Not read' 'No CA certificate was read in this run' 'Neutral' ([string]$rows[0].Tag) 'No CA certificate was read, so this run cannot say which one ends first.')) }
    # 2. CAs with a warning or a failure of their own.
    $order = @{ Critical = 0; Fail = 1; Error = 2; Warning = 3 }
    $need = @($rows | Where-Object { $order.ContainsKey([string]$_.Status) } | Sort-Object { $order[[string]$_.Status] })
    $unknown = @($rows | Where-Object { [string]$_.Status -in @('PermissionDenied', 'Skipped', 'Unknown') -and -not [bool]$_.ExpectedOff })
    if ($need.Count -gt 0) {
        $bad = (@($need | Where-Object { [string]$_.Status -ne 'Warning' }).Count -gt 0)
        [void]$out.Add((& $card 'Need attention' ('{0} of {1} CAs' -f $need.Count, $rows.Count) (& $more $need) $(if ($bad) { 'Bad' } else { 'Warn' }) ([string]$need[0].Tag) 'CAs with a warning or a failure of their own, the worst first. Select to show the first one.'))
    }
    elseif ($unknown.Count -gt 0) { [void]$out.Add((& $card 'Need attention' 'None found' ('{0} could not be checked' -f (Format-MspkiGuiCount -Count $unknown.Count -Singular 'CA')) 'Neutral' ([string]$unknown[0].Tag) 'No CA has a warning or a failure, but not every CA could be checked. Select to show the first one that could not.')) }
    else { [void]$out.Add((& $card 'Need attention' 'None' 'No CA has a warning or a failure' 'Good' ([string]$rows[0].Tag) 'No CA has a warning or a failure of its own in this run.')) }
    # 3. The CRLs, from the CRL column.
    $healthy = @($rows | Where-Object { [string]$_.CrlCell.Tone -eq 'Good' })
    $crlBad = @($rows | Where-Object { [string]$_.CrlCell.Tone -eq 'Bad' }) + @($rows | Where-Object { [string]$_.CrlCell.Tone -eq 'Warn' })
    $notChecked = $rows.Count - $healthy.Count - $crlBad.Count
    $crlTone = $(if (@($rows | Where-Object { [string]$_.CrlCell.Tone -eq 'Bad' }).Count -gt 0) { 'Bad' } elseif ($crlBad.Count -gt 0) { 'Warn' } elseif ($healthy.Count -eq $rows.Count) { 'Good' } else { 'Neutral' })
    $crlLine = 'Every CRL is current'
    if ($crlBad.Count -gt 0) { $crlLine = '{0}: {1}' -f $crlBad[0].Label, ([string]$crlBad[0].CrlCell.Text).ToLowerInvariant(); if ($crlBad.Count -gt 1) { $crlLine = '{0} and {1} more' -f $crlLine, ($crlBad.Count - 1) } }
    elseif ($notChecked -gt 0) { $crlLine = '{0} not checked' -f $notChecked }
    $crlRow = $(if ($crlBad.Count -gt 0) { $crlBad[0] } else { $rows[0] })
    [void]$out.Add((& $card 'CRLs' ('{0} of {1} healthy' -f $healthy.Count, $rows.Count) $crlLine $crlTone ([string]$crlRow.Tag) 'The revocation lists of the CAs, as the CRL column says. A CRL that was not checked is not counted as healthy.'))
    # 4. The templates (and whether issued certificates were read).
    $ent = @($rows | Where-Object { [bool]$_.Enterprise })
    $tplLine = 'on {0}' -f (Format-MspkiGuiCount -Count $ent.Count -Singular 'Enterprise CA')
    $tplValue = $(if ($TemplateCount -ge 0) { Format-MspkiGuiCount -Count $TemplateCount -Singular 'template' } else { 'Open the matrix' })
    [void]$out.Add((& $card 'Templates' $tplValue $tplLine 'Info' 'pkiview:Templates' 'Which CA publishes which template. Select to open the Templates view.'))
    return $out.ToArray()
}
