# GUI-7 Priority 3 (docs/GUI-DESIGN.md section 16): the Watch-list and "This computer" views of the "CAs and templates" page, and the
# three sheets (CA certificate, thresholds, which right unlocks which check). Pure view models: no WPF types, nothing contacted, nothing
# written. The window side is GuiCertsPage.ps1. Everything here is built from what the engine already produces (Inventory.WatchList,
# Inventory.LocalCertificates, Inventory.CACertificates, RunInfo.Parameters, the rights table of the report).

# The window keeps at most this many addresses on the user's list (each is one TLS handshake per run).
$script:MspkiGuiWatchMax = 50
# The warning window of a watched server certificate, as the engine grades it (src/Analyzers/WatchList.ps1); words only.
$script:MspkiGuiWatchServerWarningDays = 30

# The thresholds a run takes, in the order the sheet shows them: key (the engine's parameter name), words, unit, range, default.
$script:MspkiGuiThresholdFields = @(
    @{ Key = 'IssuingCaWarningDays'; Group = 'CA certificates'; Name = 'Issuing CA certificate: warn'; Unit = 'days before it expires'; Min = 1; Max = 3650; Default = 180; Help = 'A warning from this many days before an issuing (subordinate) CA certificate expires.' }
    @{ Key = 'IssuingCaCriticalDays'; Group = 'CA certificates'; Name = 'Issuing CA certificate: critical'; Unit = 'days before it expires'; Min = 1; Max = 3650; Default = 90; Help = 'Critical from this many days before it expires. Must be lower than the warning value.' }
    @{ Key = 'RootCaWarningDays'; Group = 'CA certificates'; Name = 'Root CA certificate: warn'; Unit = 'days before it expires'; Min = 1; Max = 7300; Default = 730; Help = 'A warning from this many days before a root CA certificate expires. A root takes long to replace, so this is early.' }
    @{ Key = 'RootCaCriticalDays'; Group = 'CA certificates'; Name = 'Root CA certificate: critical'; Unit = 'days before it expires'; Min = 1; Max = 7300; Default = 365; Help = 'Critical from this many days before it expires. Must be lower than the warning value.' }
    @{ Key = 'IssuingCrlWarningPercent'; Group = 'Revocation lists (CRLs)'; Name = 'Issuing CA CRL: warn'; Unit = '% of its lifetime used'; Min = 1; Max = 100; Default = 75; Help = 'A warning when this much of the time between "this update" and "next update" has passed.' }
    @{ Key = 'IssuingCrlCriticalPercent'; Group = 'Revocation lists (CRLs)'; Name = 'Issuing CA CRL: critical'; Unit = '% of its lifetime used'; Min = 1; Max = 100; Default = 95; Help = 'Critical at this much of its lifetime. Must be higher than the warning value.' }
    @{ Key = 'RootCrlWarningPercent'; Group = 'Revocation lists (CRLs)'; Name = 'Root CA CRL: warn'; Unit = '% of its lifetime used'; Min = 1; Max = 100; Default = 75; Help = 'A warning when this much of a root CRL''s lifetime has passed.' }
    @{ Key = 'RootCrlCriticalPercent'; Group = 'Revocation lists (CRLs)'; Name = 'Root CA CRL: critical'; Unit = '% of its lifetime used'; Min = 1; Max = 100; Default = 95; Help = 'Critical at this much of its lifetime. Must be higher than the warning value.' }
    @{ Key = 'CrlPublicationGraceMinutes'; Group = 'Revocation lists (CRLs)'; Name = 'CRL publication grace'; Unit = 'minutes'; Min = 1; Max = 1440; Default = 60; Help = 'How long a CA may take to publish a CRL it has just made before the older copy at an address counts as late.' }
)

function Get-MspkiGuiCertValue {
    # One property of an object from a results file (an object, a hashtable or nothing), or $null.
    param($Object, [string]$Name)
    if ($null -eq $Object) { return $null }
    if ($Object -is [System.Collections.IDictionary]) { if ($Object.Contains($Name)) { return $Object[$Name] } else { return $null } }
    if ($null -ne $Object.PSObject.Properties[$Name]) { return $Object.$Name }
    return $null
}

function Format-MspkiGuiCertDay {
    # A date for people, without the time: "12 Mar 2027" (UTC). '' when there is none.
    param([AllowNull()]$Value)
    $d = ConvertTo-MspkiGuiDateTime -Value $Value
    if ($null -eq $d) { return '' }
    return $d.ToString('d MMM yyyy', [System.Globalization.CultureInfo]::InvariantCulture)
}

function Format-MspkiGuiDaysLeft {
    <#
    .SYNOPSIS
    Days left in words: "95 days left", "1 day left", "expires today", "expired 3 days ago". '' when the number is not known.
    #>
    [CmdletBinding()]
    param([AllowNull()]$Days)
    if ($null -eq $Days -or '' -eq [string]$Days) { return '' }
    $n = 0
    if (-not [int]::TryParse([string]$Days, [ref]$n)) { return '' }
    if ($n -lt 0) { $a = [math]::Abs($n); return $(if ($a -eq 1) { 'expired 1 day ago' } else { 'expired {0} days ago' -f $a }) }
    if ($n -eq 0) { return 'expires today' }
    if ($n -eq 1) { return '1 day left' }
    return ('{0} days left' -f $n)
}

function Get-MspkiGuiCertFact {
    # One "name: value" row of a pane or a sheet; Shown carries the display-only break hints.
    param([string]$Name, $Value)
    return [pscustomobject]@{ Name = $Name; Value = [string]$Value; Shown = (Format-MspkiGuiBreakText -Text ([string]$Value)) }
}

# ---------------------------------------------------------------------------------------------------------------- Watch-list

function Get-MspkiGuiWatchTarget {
    <#
    .SYNOPSIS
    Reads one address the user typed, with the engine's own reader (ConvertTo-MspkiWatchTarget), so the window accepts exactly what a
    run accepts. Returns { Address; Key; Valid; Scep; Keep; Reason; Host; Port; Url }. Keep: the address may stand on the list (a TLS
    address, or a plain-HTTP SCEP service address, which a run uses only to confirm an NDES host). An address with a user name or
    password is refused and the text returned never holds them (rule 7).
    #>
    [CmdletBinding()]
    param([AllowNull()][AllowEmptyString()][string]$Address)
    $t = ConvertTo-MspkiWatchTarget -Address $Address
    $scep = $false
    $hasSecret = ([string]$t.Address -match '\(removed\)@')
    if (-not $hasSecret -and [string]$t.Address -match '^(?i)https?://') {
        try { $scep = [bool](& (Get-Module MspkiHealthCheck) { param($a) Test-MspkiNdesServiceUrl $a } ([string]$t.Address)) } catch { $scep = $false }
    }
    $valid = [bool]$t.Valid
    $key = $(if ($valid) { '{0}:{1}' -f ([string]$t.Host).ToLowerInvariant(), [int]$t.Port } else { 'bad|' + ([string]$t.Address).ToLowerInvariant() })
    return [pscustomobject][ordered]@{
        Address = [string]$t.Address; Key = $key; Valid = $valid; Scep = $scep; Keep = ($valid -or ($scep -and -not $hasSecret)); Reason = [string]$t.Reason
        Host = [string]$t.Host; Port = $(if ($valid) { [int]$t.Port } else { 0 }); Url = [string]$t.Url
    }
}

function Add-MspkiGuiWatchAddress {
    <#
    .SYNOPSIS
    Adds one address to the user's list (pure: returns the new list). Returns { Added; Reason; List; Key; Address }. Refused, with the
    reason in plain words: an empty box, an address a run would not read, one that is on the list already (the same host and port),
    and a list that is full.
    #>
    [CmdletBinding()]
    param([AllowNull()][AllowEmptyCollection()][string[]]$List = @(), [AllowNull()][AllowEmptyString()][string]$Address)
    $have = @($List | Where-Object { $_ })
    $no = { param($why, $t) [pscustomobject][ordered]@{ Added = $false; Reason = $why; List = $have; Key = $(if ($null -ne $t) { [string]$t.Key } else { '' }); Address = $(if ($null -ne $t) { [string]$t.Address } else { '' }) } }
    if (-not ([string]$Address).Trim()) { return (& $no 'Type an address first: a host name, host:port, an IP address or an https:// address.' $null) }
    $t = Get-MspkiGuiWatchTarget -Address $Address
    if (-not $t.Keep) { return (& $no ('Not added. {0}' -f $t.Reason) $t) }
    foreach ($h in $have) { if ((Get-MspkiGuiWatchTarget -Address $h).Key -eq $t.Key) { return (& $no ('{0} is already on your list.' -f $t.Address) $t) } }
    if ($have.Count -ge $script:MspkiGuiWatchMax) { return (& $no ('The list holds {0} addresses at most. Remove one first.' -f $script:MspkiGuiWatchMax) $t) }
    return [pscustomobject][ordered]@{ Added = $true; Reason = ''; List = @($have + $t.Address); Key = [string]$t.Key; Address = [string]$t.Address }
}

function Remove-MspkiGuiWatchAddress {
    # The user's list without the address of this key (pure: returns the new list).
    [CmdletBinding()]
    param([AllowNull()][AllowEmptyCollection()][string[]]$List = @(), [string]$Key)
    return @($List | Where-Object { $_ -and (Get-MspkiGuiWatchTarget -Address $_).Key -ne $Key })
}

function ConvertTo-MspkiGuiWatchList {
    # The list as read from the settings file: only what a run would accept, each host and port once, never more than the maximum.
    [CmdletBinding()]
    param([AllowNull()][AllowEmptyCollection()][object[]]$Value = @())
    $list = @()
    foreach ($v in @($Value | Where-Object { $null -ne $_ })) { $r = Add-MspkiGuiWatchAddress -List $list -Address ([string]$v); if ($r.Added) { $list = @($r.List) } }
    return @($list)
}

function Get-MspkiGuiWatchRow {
    <#
    .SYNOPSIS
    One row of the Watch-list view. -Result is the engine's row for the address (from the run on show, or from "Check again"), or
    nothing when the address has not been checked yet. Checked: None, Run (the run on show) or Now ("Check again", -CheckedAt).
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Target, [AllowNull()]$Result = $null, [bool]$Saved = $true, [ValidateSet('None', 'Run', 'Now')][string]$Checked = 'None', [AllowEmptyString()][string]$CheckedAt = '', [bool]$Busy = $false)
    $v = { param($n) Get-MspkiGuiCertValue -Object $Result -Name $n }
    $status = [string](& $v 'Status'); $code = [string](& $v 'Code')
    $thumb = [string](& $v 'Thumbprint')
    $contacted = ConvertTo-MspkiGuiFlag (& $v 'Contacted')
    $problems = @(@(& $v 'Problems') | Where-Object { $_ } | ForEach-Object { [string]$_ })
    $pill = $null; $line = ''
    if ($Busy) { $pill = New-MspkiGuiPill -Text 'Checking...' -Tone Info -Code 0xE895; $line = 'One TLS handshake with this address, from this computer. No sign-in is sent.' }
    elseif ($null -eq $Result) {
        if (-not $Target.Valid -and $Target.Scep) { $pill = New-MspkiGuiPill -Text 'NDES reference' -Tone Info -Code 0xE71B; $line = 'A SCEP service address without TLS: there is no certificate to read. The next run uses it to confirm an NDES host.' }
        else { $pill = New-MspkiGuiPill -Text 'Not checked yet' -Tone Neutral -Code 0xE823; $line = 'On your list. It is checked in the next run, or now with "Check again".' }
    }
    elseif (-not (ConvertTo-MspkiGuiFlag (& $v 'Valid'))) { $pill = New-MspkiGuiPill -Text 'Not read' -Tone Neutral -Code 0xE738; $line = [string](& $v 'Reason') }
    elseif (-not $contacted) { $pill = New-MspkiGuiPill -Text 'Not contacted' -Tone Neutral -Code 0xE738; $line = 'The run was started with "Skip network", so nothing was contacted.' }
    elseif (-not $thumb) { $pill = Get-MspkiGuiStatusPill -Value 'Warning' -Text 'Could not read'; $line = $(if ($problems.Count -gt 0) { (Get-Culture).TextInfo.ToUpper($problems[0].Substring(0, 1)) + $problems[0].Substring(1) + '.' } else { 'The certificate could not be read.' }) }
    else {
        $pill = Get-MspkiGuiStatusPill -Value $status
        $cn = Get-MspkiGuiReadableName -Name ([string](& $v 'Subject'))
        $parts = New-Object System.Collections.ArrayList
        [void]$parts.Add($cn)
        $left = Format-MspkiGuiDaysLeft -Days (& $v 'DaysLeft')
        [void]$parts.Add(('valid until {0}{1}' -f (Format-MspkiGuiCertDay -Value (& $v 'NotAfter')), $(if ($left) { ' (' + $left + ')' } else { '' })))
        [void]$parts.Add($(if (ConvertTo-MspkiGuiFlag (& $v 'ChainTrusted')) { 'trusted on this computer' } else { 'not trusted on this computer' }))
        [void]$parts.Add($(if (ConvertTo-MspkiGuiFlag (& $v 'NameMatch')) { 'name matches' } else { 'name does not match' }))
        $line = ($parts -join $script:MspkiGuiDot)
    }
    $when = $(switch ($Checked) { 'Run' { 'As of the run on show' } 'Now' { $(if ($CheckedAt) { 'Checked again at {0}' -f $CheckedAt } else { 'Checked again just now' }) } default { '' } })
    $shownAddress = [string]$Target.Address
    return [pscustomobject][ordered]@{
        Key = [string]$Target.Key; Address = $shownAddress; Title = $shownAddress; StatusPill = $pill; Line = $line; When = $when; HasWhen = [bool]$when
        Saved = $Saved; Valid = [bool]$Target.Valid; Scep = [bool]$Target.Scep; Busy = $Busy; Checked = $Checked
        SourceText = $(if ($Saved) { 'On your list' } else { 'From the results on show (not on your list)' })
        CanCheck = ($Saved -and [bool]$Target.Valid -and -not $Busy); CanRemove = ($Saved -and -not $Busy); CanAdd = (-not $Saved -and ([bool]$Target.Valid -or [bool]$Target.Scep))
        Result = $Result; Target = $Target
        Name = ('{0}, {1}. {2}' -f $shownAddress, [string]$pill.Text, $line)
    }
}

function Get-MspkiGuiWatchView {
    <#
    .SYNOPSIS
    The Watch-list view: the user's own list first (in the order it was typed), then any watched address of the results on show that
    is not on the list. A fresh result ("Check again": -Fresh, key -> { Row; At }) stands before the run's. Returns { Rows; Summary;
    HasRows; EmptyTitle; EmptyText }.
    #>
    [CmdletBinding()]
    param([AllowNull()][AllowEmptyCollection()][string[]]$Saved = @(), [AllowNull()]$Inventory = $null, [hashtable]$Fresh = @{}, [AllowEmptyString()][string]$BusyKey = '')
    $run = [ordered]@{}
    $wl = Get-MspkiGuiCertValue -Object $Inventory -Name 'WatchList'
    foreach ($r in @(@(Get-MspkiGuiCertValue -Object $wl -Name 'Rows') | Where-Object { $null -ne $_ })) {
        $t = Get-MspkiGuiWatchTarget -Address ([string](Get-MspkiGuiCertValue -Object $r -Name 'Address'))
        if (-not $run.Contains($t.Key)) { $run[$t.Key] = [pscustomobject]@{ Target = $t; Row = $r } }
    }
    $rows = New-Object System.Collections.ArrayList
    $seen = @{}
    foreach ($a in @($Saved | Where-Object { $_ })) {
        $t = Get-MspkiGuiWatchTarget -Address $a
        if (-not $t.Keep -or $seen.ContainsKey($t.Key)) { continue }
        $seen[$t.Key] = $true
        $busy = ($BusyKey -and $BusyKey -eq $t.Key)
        if ($Fresh.ContainsKey($t.Key) -and $null -ne $Fresh[$t.Key]) { [void]$rows.Add((Get-MspkiGuiWatchRow -Target $t -Result $Fresh[$t.Key].Row -Saved $true -Checked Now -CheckedAt ([string]$Fresh[$t.Key].At) -Busy $busy)) }
        elseif ($run.Contains($t.Key)) { [void]$rows.Add((Get-MspkiGuiWatchRow -Target $t -Result $run[$t.Key].Row -Saved $true -Checked Run -Busy $busy)) }
        else { [void]$rows.Add((Get-MspkiGuiWatchRow -Target $t -Saved $true -Busy $busy)) }
    }
    foreach ($k in @($run.Keys)) {
        if ($seen.ContainsKey($k)) { continue }
        [void]$rows.Add((Get-MspkiGuiWatchRow -Target $run[$k].Target -Result $run[$k].Row -Saved $false -Checked Run))
    }
    $all = @($rows.ToArray())
    $mine = @($all | Where-Object { $_.Saved }).Count
    $bad = @($all | Where-Object { [string]$_.StatusPill.Tone -in @('Bad', 'Warn') }).Count
    $summary = ''
    if ($all.Count -gt 0) {
        $summary = Format-MspkiGuiCount -Count $all.Count -Singular 'address' -Plural 'addresses'
        if ($mine -ne $all.Count) { $summary = '{0}{1}{2} on your list' -f $summary, $script:MspkiGuiDot, $mine }
        $summary = '{0}{1}{2}' -f $summary, $script:MspkiGuiDot, $(if ($bad -eq 0) { 'none needs attention' } elseif ($bad -eq 1) { '1 needs attention' } else { '{0} need attention' -f $bad })
    }
    return [pscustomobject][ordered]@{
        Rows = $all; Summary = $summary; HasRows = ($all.Count -gt 0)
        EmptyTitle = 'No address on your watch-list yet'
        EmptyText = 'List the addresses whose certificates you want to keep an eye on: a web server, a device, a load balancer. For each one the health check reads the certificate it presents, when it expires, whether this computer trusts it and whether the name matches. One TLS handshake per address; no sign-in is ever sent.'
    }
}

function Get-MspkiGuiWatchPane {
    <#
    .SYNOPSIS
    The details pane of one watched address: the certificate it presents (subject, alternative names, issuer, validity), the chain as
    this computer built it, expiry against the thresholds, trust and name match from this computer, every problem, and its finding.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Row, [hashtable]$RowById = @{}, [AllowNull()][hashtable]$Thresholds = $null)
    $r = $Row.Result
    $v = { param($n) Get-MspkiGuiCertValue -Object $r -Name $n }
    $th = @{}; foreach ($f in $script:MspkiGuiThresholdFields) { $th[$f.Key] = [int]$f.Default }
    if ($null -ne $Thresholds) { foreach ($k in @($Thresholds.Keys)) { if ($th.ContainsKey([string]$k) -and $null -ne $Thresholds[$k]) { $th[[string]$k] = [int]$Thresholds[$k] } } }
    $sections = New-Object System.Collections.ArrayList
    $note = ''
    $thumb = [string](& $v 'Thumbprint')
    if ($Row.Busy) { $note = 'Checking this address now: one TLS handshake from this computer. No sign-in is sent.' }
    elseif ($null -eq $r) {
        if (-not $Row.Valid -and $Row.Scep) { $note = 'This is a SCEP service address without TLS, so there is no certificate to read. The next run uses it for one thing only: to confirm a server that the run''s own evidence already names as a probable NDES server. The NDES finding then says "Confirmed through an address you listed".' }
        else { $note = 'This address is on your list and has not been checked yet. It is checked in the next run, or now with "Check again".' }
    }
    elseif ($thumb) {
        $names = @(@(& $v 'DnsNames') | Where-Object { $_ } | ForEach-Object { [string]$_ })
        $ips = @(@(& $v 'IpAddresses') | Where-Object { $_ } | ForEach-Object { [string]$_ })
        $left = Format-MspkiGuiDaysLeft -Days (& $v 'DaysLeft')
        $cert = New-Object System.Collections.ArrayList
        [void]$cert.Add((Get-MspkiGuiCertFact 'Issued to' (Get-MspkiGuiReadableName -Name ([string](& $v 'Subject')))))
        [void]$cert.Add((Get-MspkiGuiCertFact 'Subject' ([string](& $v 'Subject'))))
        [void]$cert.Add((Get-MspkiGuiCertFact 'Alternative names (DNS)' $(if ($names.Count -gt 0) { $names -join ', ' } else { 'None' })))
        if ($ips.Count -gt 0) { [void]$cert.Add((Get-MspkiGuiCertFact 'Alternative names (IP)' ($ips -join ', '))) }
        [void]$cert.Add((Get-MspkiGuiCertFact 'Issued by' (Get-MspkiGuiReadableName -Name ([string](& $v 'Issuer')))))
        [void]$cert.Add((Get-MspkiGuiCertFact 'Valid from' (Format-MspkiGuiTime -Value (& $v 'NotBefore'))))
        [void]$cert.Add((Get-MspkiGuiCertFact 'Valid until' ('{0}{1}' -f (Format-MspkiGuiTime -Value (& $v 'NotAfter')), $(if ($left) { ' (' + $left + ')' } else { '' }))))
        [void]$cert.Add((Get-MspkiGuiCertFact 'Serial number' ([string](& $v 'SerialNumber'))))
        [void]$cert.Add((Get-MspkiGuiCertFact 'Thumbprint (SHA-1)' $thumb))
        [void]$sections.Add((New-MspkiGuiPkiSection -Title 'The certificate this address presents' -Facts $cert.ToArray()))

        # The chain, server first, each with the threshold that applies to it.
        $chain = New-Object System.Collections.ArrayList
        foreach ($c in @(@(& $v 'Chain') | Where-Object { $null -ne $_ })) {
            $role = [string](Get-MspkiGuiCertValue -Object $c -Name 'Role')
            $days = Get-MspkiGuiCertValue -Object $c -Name 'DaysLeft'
            $n = 0; $known = [int]::TryParse([string]$days, [ref]$n)
            $warn = $(switch ($role) { 'Root' { $th.RootCaWarningDays } 'CA' { $th.IssuingCaWarningDays } default { $script:MspkiGuiWatchServerWarningDays } })
            $crit = $(switch ($role) { 'Root' { $th.RootCaCriticalDays } 'CA' { $th.IssuingCaCriticalDays } default { 0 } })
            $state = 'days left not known'
            if ($known) {
                if ($n -lt 0) { $state = 'expired' }
                elseif ($crit -gt 0 -and $n -le $crit) { $state = 'inside the critical threshold of {0} days' -f $crit }
                elseif ($n -le $warn) { $state = 'inside the warning threshold of {0} days' -f $warn }
                else { $state = 'outside the warning threshold of {0} days' -f $warn }
            }
            $label = $(switch ($role) { 'Root' { 'Root CA' } 'CA' { 'Issuing CA' } default { 'Server' } })
            $val = '{0}: valid until {1} ({2}; {3})' -f [string](Get-MspkiGuiCertValue -Object $c -Name 'Name'), (Format-MspkiGuiCertDay -Value (Get-MspkiGuiCertValue -Object $c -Name 'NotAfter')), (Format-MspkiGuiDaysLeft -Days $days), $state
            [void]$chain.Add((Get-MspkiGuiCertFact $label $val))
        }
        if ($chain.Count -gt 0) { [void]$sections.Add((New-MspkiGuiPkiSection -Title 'Issuer chain and expiry against the thresholds' -Facts $chain.ToArray() -More 'The chain as this computer built it, the server first. A server certificate warns inside 30 days; CA certificates use the thresholds of the run.')) }

        $here = New-Object System.Collections.ArrayList
        $trusted = ConvertTo-MspkiGuiFlag (& $v 'ChainTrusted')
        $errs = @(@(& $v 'ChainErrors') | Where-Object { $_ } | ForEach-Object { [string]$_ })
        [void]$here.Add((Get-MspkiGuiCertFact 'Trusted here' $(if ($trusted) { 'Yes: the chain ends at a root this computer trusts' } else { 'No{0}' -f $(if ($errs.Count -gt 0) { ': ' + ($errs -join ', ') } else { '' }) })))
        $match = ConvertTo-MspkiGuiFlag (& $v 'NameMatch')
        $by = [string](& $v 'MatchedBy')
        $used = [string](& $v 'NameUsed'); if (-not $used) { $used = [string](& $v 'Host') }
        [void]$here.Add((Get-MspkiGuiCertFact 'Name matches' $(if ($match) { 'Yes: {0} is in the certificate{1}' -f $used, $(if ($by) { ' (' + $by + ')' } else { '' }) } else { 'No: {0} is not among the names in the certificate' -f $used })))
        if ([string](& $v 'Protocol')) { [void]$here.Add((Get-MspkiGuiCertFact 'Protocol' ([string](& $v 'Protocol')))) }
        [void]$sections.Add((New-MspkiGuiPkiSection -Title 'Checked from this computer' -Facts $here.ToArray() -More 'Trust and name are judged from this computer. Another computer, with other trusted roots, may see it differently.'))
    }
    $problems = @(@(& $v 'Problems') | Where-Object { $_ } | ForEach-Object { [string]$_ })
    if ($null -ne $r -and -not $thumb -and -not $Row.Busy) {
        $why = [string](& $v 'Reason')
        if (-not $why -and $problems.Count -gt 0) { $why = ($problems -join '; ') }
        if (-not $why -and -not (ConvertTo-MspkiGuiFlag (& $v 'Contacted'))) { $why = 'The run was started with "Skip network", so this address was not contacted.' }
        if ($why) { [void]$sections.Add((New-MspkiGuiPkiSection -Title 'Why there is no certificate to show' -Text (Format-MspkiGuiTextTimes -Text $why))) }
    }
    elseif ($problems.Count -gt 0) {
        [void]$sections.Add((New-MspkiGuiPkiSection -Title ('What needs attention ({0})' -f $problems.Count) -Facts @($problems | ForEach-Object { $i = 0 } { $i++; Get-MspkiGuiCertFact ('{0}.' -f $i) (Format-MspkiGuiTextTimes -Text $_) })))
    }
    # The finding of the run for this address (a fresh "Check again" result is not a finding of the run on show).
    $fid = [string](& $v 'FindingId')
    if ($fid -and [string]$Row.Checked -eq 'Run' -and $RowById.ContainsKey($fid) -and $null -ne $RowById[$fid]) {
        $f = $RowById[$fid].Finding
        [void]$sections.Add((New-MspkiGuiPkiSection -Title 'Finding of the run' -Findings @([pscustomobject]@{ Id = $fid; StatusPill = (Get-MspkiGuiFindingPill -Finding $f); Message = [string]$f.Message; CanOpen = $true })))
    }
    if ([string]$Row.Checked -eq 'Now' -and -not $Row.Busy) { $note = 'This is what "Check again" saw just now. The findings and the score of the run on show are not changed; the next run takes it in.' }
    elseif ($Row.Scep -and $Row.Valid -and -not $note) { $note = 'This is also a SCEP service address: a run uses it to confirm a server that its own evidence already names as a probable NDES server ("Confirmed through an address you listed").' }
    if (-not $Row.Saved) { $note = ('This address came with the results on show; it is not on your list. {0}' -f $(if ($Row.CanAdd) { '"Add to my list" keeps it for the next runs and lets you check it again.' } else { '' })).Trim() }
    $copy = New-Object System.Collections.ArrayList
    [void]$copy.Add([string]$Row.Address)
    [void]$copy.Add(('{0}. {1}' -f [string]$Row.StatusPill.Text, [string]$Row.Line))
    foreach ($s in $sections) {
        [void]$copy.Add(''); [void]$copy.Add([string]$s.Title)
        foreach ($f in $s.Facts) { [void]$copy.Add(('  {0} {1}' -f $(if (([string]$f.Name).EndsWith('.')) { [string]$f.Name } else { [string]$f.Name + ':' }), $f.Value)) }
        foreach ($f in $s.Findings) { [void]$copy.Add(('  {0} {1}: {2}' -f $f.Id, $f.StatusPill.Text, $f.Message)) }
        if ($s.Text) { [void]$copy.Add('  ' + $s.Text) }
    }
    $url = [string](& $v 'Url'); if (-not $url) { $url = [string]$Row.Target.Url }
    return [pscustomobject][ordered]@{
        Kind = 'Pki'; Sub = 'Watch'; Key = 'watch:' + [string]$Row.Key; TypeGlyph = [string][char]0xE7B3; TypeText = 'Watched address'
        Title = [string]$Row.Address; SubTitle = $(if ($url -and $url -ne [string]$Row.Address) { $url } else { '' }); SubTitleShown = $(if ($url -and $url -ne [string]$Row.Address) { Format-MspkiGuiBreakText -Text $url } else { '' }); HasSubTitle = ([bool]$url -and $url -ne [string]$Row.Address)
        Pills = @($Row.StatusPill); Note = $note; HasNote = [bool]$note; Sections = $sections.ToArray(); CanGoBack = $false; BackText = 'Back'; CopyText = ($copy -join "`r`n")
        EntityTag = ''; HasEntity = $false; MapTag = ''; HasMap = $false; RetireTag = ''; HasRetire = $false
    }
}

# ------------------------------------------------------------------------------------------------- This computer's certificates

function Get-MspkiGuiLocalCertView {
    <#
    .SYNOPSIS
    The "This computer" view: the certificates in this computer's and this user's personal stores that come from the forest's PKI
    (Inventory.LocalCertificates), soonest to expire first. Returns { Rows; Summary; HasRows; EmptyTitle; EmptyText }. Public facts
    only: no private key is read or shown.
    #>
    [CmdletBinding()]
    param([AllowNull()]$Inventory = $null)
    $lc = Get-MspkiGuiCertValue -Object $Inventory -Name 'LocalCertificates'
    $rows = New-Object System.Collections.ArrayList
    $i = 0
    foreach ($r in @(@(Get-MspkiGuiCertValue -Object $lc -Name 'Rows') | Where-Object { $null -ne $_ })) {
        $i++
        $days = Get-MspkiGuiCertValue -Object $r -Name 'DaysLeft'
        $n = 0; $known = [int]::TryParse([string]$days, [ref]$n)
        $expired = ConvertTo-MspkiGuiFlag (Get-MspkiGuiCertValue -Object $r -Name 'Expired')
        $pill = $(if ($expired) { Get-MspkiGuiStatusPill -Value 'Fail' -Text 'Expired' } elseif ($known -and $n -le 30) { Get-MspkiGuiStatusPill -Value 'Warning' -Text 'Expires soon' } elseif ($known) { Get-MspkiGuiStatusPill -Value 'Pass' -Text 'Valid' } else { New-MspkiGuiPill -Text 'Date not read' -Tone Neutral -Code 0xE897 })
        $subject = [string](Get-MspkiGuiCertValue -Object $r -Name 'Subject')
        $name = Get-MspkiGuiReadableName -Name $subject
        if (-not $name) { $name = 'Certificate without a subject' }
        $by = [string](Get-MspkiGuiCertValue -Object $r -Name 'IssuedBy')
        $issuer = [string](Get-MspkiGuiCertValue -Object $r -Name 'Issuer')
        $tpl = [string](Get-MspkiGuiCertValue -Object $r -Name 'Template')
        $left = Format-MspkiGuiDaysLeft -Days $days
        $parts = New-Object System.Collections.ArrayList
        [void]$parts.Add(('issued by {0}' -f $(if ($by) { $by } elseif ($issuer) { Get-MspkiGuiReadableName -Name $issuer } else { 'an issuer that was not read' })))
        if ($tpl) { [void]$parts.Add(('template {0}' -f $tpl)) }
        $until = Format-MspkiGuiCertDay -Value (Get-MspkiGuiCertValue -Object $r -Name 'NotAfter')
        if ($until) { [void]$parts.Add(('valid until {0}{1}' -f $until, $(if ($left) { ' (' + $left + ', as of the run)' } else { '' }))) }
        $line = ($parts -join $script:MspkiGuiDot)
        [void]$rows.Add([pscustomobject][ordered]@{
                Key = ('local:{0}:{1}' -f [string](Get-MspkiGuiCertValue -Object $r -Name 'Thumbprint'), $i); Title = $name; StatusPill = $pill; Line = $line; When = ''; HasWhen = $false
                Result = $r; Name = ('{0}, {1}. {2}' -f $name, [string]$pill.Text, $line)
            })
    }
    $all = @($rows.ToArray())
    $counts = Get-MspkiGuiCertValue -Object $lc -Name 'Counts'
    $exp = 0; $soon = 0
    if ($null -ne $counts) { $exp = [int](Get-MspkiGuiCertValue -Object $counts -Name 'Expired'); $soon = [int](Get-MspkiGuiCertValue -Object $counts -Name 'Expiring30') }
    $summary = ''
    if ($all.Count -gt 0) {
        $summary = '{0} from this forest''s PKI' -f (Format-MspkiGuiCount -Count $all.Count -Singular 'certificate')
        $summary = '{0}{1}{2}' -f $summary, $script:MspkiGuiDot, $(if ($exp -eq 0 -and $soon -eq 0) { 'none expired or expiring within 30 days' } else { '{0} expired, {1} expiring within 30 days' -f $exp, $soon })
    }
    $older = ($null -ne $Inventory -and $null -eq $lc)
    return [pscustomobject][ordered]@{
        Rows = $all; Summary = $summary; HasRows = ($all.Count -gt 0)
        EmptyTitle = $(if ($older) { 'This results file has no list of this computer''s certificates' } else { 'No certificate from this forest''s PKI on this computer' })
        EmptyText = $(if ($older) { 'It was written by an older version. Run the health check again to see the certificates of this computer.' } else { 'The run looked in the personal certificate stores of this computer and of this user and found no certificate that chains to a CA of this forest or comes from one of its templates. Only those are listed; no private key is ever read.' })
    }
}

function Get-MspkiGuiLocalCertPane {
    <#
    .SYNOPSIS
    The details pane of one certificate of this computer: who it is for, who issued it, its validity as of the run, where it is stored
    and how it got there. Public facts only.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Row)
    $r = $Row.Result
    $v = { param($n) Get-MspkiGuiCertValue -Object $r -Name $n }
    $left = Format-MspkiGuiDaysLeft -Days (& $v 'DaysLeft')
    $cert = New-Object System.Collections.ArrayList
    [void]$cert.Add((Get-MspkiGuiCertFact 'Issued to' ([string]$Row.Title)))
    if ([string](& $v 'Subject')) { [void]$cert.Add((Get-MspkiGuiCertFact 'Subject' ([string](& $v 'Subject')))) }
    if ([string](& $v 'DnsNames')) { [void]$cert.Add((Get-MspkiGuiCertFact 'Alternative names (DNS)' ([string](& $v 'DnsNames')))) }
    [void]$cert.Add((Get-MspkiGuiCertFact 'Issued by (CA)' $(if ([string](& $v 'IssuedBy')) { [string](& $v 'IssuedBy') } else { 'Not a CA this run found by name' })))
    if ([string](& $v 'Issuer')) { [void]$cert.Add((Get-MspkiGuiCertFact 'Issuer' ([string](& $v 'Issuer')))) }
    [void]$cert.Add((Get-MspkiGuiCertFact 'Template' $(if ([string](& $v 'Template')) { [string](& $v 'Template') } else { 'Not recorded in the certificate' })))
    if ([string](& $v 'NotBefore')) { [void]$cert.Add((Get-MspkiGuiCertFact 'Valid from' (Format-MspkiGuiTime -Value (& $v 'NotBefore')))) }
    if ([string](& $v 'NotAfter')) { [void]$cert.Add((Get-MspkiGuiCertFact 'Valid until' ('{0}{1}' -f (Format-MspkiGuiTime -Value (& $v 'NotAfter')), $(if ($left) { ' (' + $left + ', as of the run)' } else { '' })))) }
    if ([string](& $v 'Thumbprint')) { [void]$cert.Add((Get-MspkiGuiCertFact 'Thumbprint (SHA-1)' ([string](& $v 'Thumbprint')))) }
    $where = New-Object System.Collections.ArrayList
    [void]$where.Add((Get-MspkiGuiCertFact 'Stores' $(if ([string](& $v 'Stores')) { [string](& $v 'Stores') } else { 'Not recorded' })))
    [void]$where.Add((Get-MspkiGuiCertFact 'How it got here' $(if ([string](& $v 'Origin')) { [string](& $v 'Origin') } else { 'Not known from this run' })))
    $sections = @(
        (New-MspkiGuiPkiSection -Title 'The certificate' -Facts $cert.ToArray()),
        (New-MspkiGuiPkiSection -Title 'On this computer' -Facts $where.ToArray() -More 'Read from the personal certificate stores of this computer and this user. No private key is read or shown.')
    )
    $copy = New-Object System.Collections.ArrayList
    [void]$copy.Add(('Certificate on this computer: {0} ({1})' -f [string]$Row.Title, [string]$Row.StatusPill.Text))
    foreach ($s in $sections) { [void]$copy.Add(''); [void]$copy.Add([string]$s.Title); foreach ($f in $s.Facts) { [void]$copy.Add(('  {0}: {1}' -f $f.Name, $f.Value)) } }
    return [pscustomobject][ordered]@{
        Kind = 'Pki'; Sub = 'Local'; Key = [string]$Row.Key; TypeGlyph = [string][char]0xE7F8; TypeText = 'Certificate on this computer'
        Title = [string]$Row.Title; SubTitle = ''; SubTitleShown = ''; HasSubTitle = $false
        Pills = @($Row.StatusPill); Note = ''; HasNote = $false; Sections = $sections; CanGoBack = $false; BackText = 'Back'; CopyText = ($copy -join "`r`n")
        EntityTag = ''; HasEntity = $false; MapTag = ''; HasMap = $false; RetireTag = ''; HasRetire = $false
    }
}

# ----------------------------------------------------------------------------------------------------------------- Sheets

function New-MspkiGuiSheet {
    # One in-window sheet (CA certificate, thresholds, rights): the head, an introduction, and one of three bodies.
    param([string]$Kind, [int]$Glyph, [string]$Label, [string]$Title, [string]$Intro = '', [object[]]$Sections = @(), [object[]]$Rights = @(), [object[]]$Fields = @(),
        [string]$CopyText = '', [string]$PrimaryText = '', [string]$SecondText = '', [string]$Status = '', [bool]$ReadOnly = $false)
    return [pscustomobject][ordered]@{
        Kind = $Kind; Glyph = [string][char]$Glyph; Label = $Label; Title = $Title; Intro = $Intro; HasIntro = [bool]$Intro
        Sections = @($Sections); HasSections = (@($Sections).Count -gt 0); Rights = @($Rights); HasRights = (@($Rights).Count -gt 0); Fields = @($Fields); HasFields = (@($Fields).Count -gt 0)
        CopyText = $CopyText; CanCopy = [bool]$CopyText; PrimaryText = $PrimaryText; HasPrimary = [bool]$PrimaryText; SecondText = $SecondText; HasSecond = [bool]$SecondText
        Status = $Status; ReadOnly = $ReadOnly; CloseName = ('Close: {0}' -f $Label)
    }
}

function Get-MspkiGuiCaCertSheet {
    <#
    .SYNOPSIS
    The CA certificate sheet of one CA: every certificate of that CA the run read (Inventory.CACertificates), the newest first, with
    subject, issuer, validity, key, signature, the key identifiers, both thumbprints and the .cer file the run wrote beside
    results.json. -Thumbprint names the CA by its current certificate. $null when the run does not hold it. Public facts only.
    #>
    [CmdletBinding()]
    param([AllowNull()]$Inventory, [Parameter(Mandatory = $true)][string]$Thumbprint, [AllowEmptyString()][string]$OutputFolder = '')
    $all = @(@(Get-MspkiGuiCertValue -Object $Inventory -Name 'CACertificates') | Where-Object { $null -ne $_ -and [string](Get-MspkiGuiCertValue -Object $_ -Name 'Thumbprint') })
    $one = @($all | Where-Object { [string](Get-MspkiGuiCertValue -Object $_ -Name 'Thumbprint') -eq $Thumbprint })[0]
    if ($null -eq $one) { return $null }
    # The other certificates of the same CA (a renewed CA has several): by the CA's name, else by the subject.
    $CaName = [string](Get-MspkiGuiCertValue -Object $one -Name 'CAName')
    $subject = [string](Get-MspkiGuiCertValue -Object (Get-MspkiGuiCertValue -Object $one -Name 'Info') -Name 'Subject')
    if ($CaName) { $certs = @($all | Where-Object { [string](Get-MspkiGuiCertValue -Object $_ -Name 'CAName') -eq $CaName }) }
    elseif ($subject) { $certs = @($all | Where-Object { -not [string](Get-MspkiGuiCertValue -Object $_ -Name 'CAName') -and [string](Get-MspkiGuiCertValue -Object (Get-MspkiGuiCertValue -Object $_ -Name 'Info') -Name 'Subject') -eq $subject }) }
    else { $certs = @($one) }
    if (-not $CaName) { $CaName = $(if ($subject) { Get-MspkiGuiReadableName -Name $subject } else { $Thumbprint }) }
    $files = @{}
    foreach ($f in @(@(Get-MspkiGuiCertValue -Object $Inventory -Name 'CaCertificateFiles') | Where-Object { $null -ne $_ })) { $files[[string](Get-MspkiGuiCertValue -Object $f -Name 'Thumbprint')] = [string](Get-MspkiGuiCertValue -Object $f -Name 'File') }
    $sorted = @($certs | Sort-Object @{ Expression = { $d = ConvertTo-MspkiGuiDateTime -Value (Get-MspkiGuiCertValue -Object (Get-MspkiGuiCertValue -Object $_ -Name 'Info') -Name 'NotAfter'); if ($null -eq $d) { [datetime]::MinValue } else { $d } }; Descending = $true })
    $sections = New-Object System.Collections.ArrayList
    $copy = New-Object System.Collections.ArrayList
    [void]$copy.Add(('CA certificate: {0}' -f $CaName))
    $n = 0
    foreach ($c in $sorted) {
        $n++
        $i = Get-MspkiGuiCertValue -Object $c -Name 'Info'
        $g = { param($k) Get-MspkiGuiCertValue -Object $i -Name $k }
        $tp = [string](Get-MspkiGuiCertValue -Object $c -Name 'Thumbprint')
        $life = [string](Get-MspkiGuiCertValue -Object $c -Name 'Lifecycle')
        $facts = New-Object System.Collections.ArrayList
        if ($null -ne $i) {
            [void]$facts.Add((Get-MspkiGuiCertFact 'Subject' ([string](& $g 'Subject'))))
            $self = ConvertTo-MspkiGuiFlag (& $g 'SelfIssued')
            [void]$facts.Add((Get-MspkiGuiCertFact 'Issuer' $(if ($self) { '{0} (itself: a root certificate)' -f [string](& $g 'Issuer') } else { [string](& $g 'Issuer') })))
            [void]$facts.Add((Get-MspkiGuiCertFact 'Valid from' (Format-MspkiGuiTime -Value (& $g 'NotBefore'))))
            [void]$facts.Add((Get-MspkiGuiCertFact 'Valid until' (Format-MspkiGuiTime -Value (& $g 'NotAfter'))))
            if ([string](& $g 'SerialNumber')) { [void]$facts.Add((Get-MspkiGuiCertFact 'Serial number' ([string](& $g 'SerialNumber')))) }
            $key = (@([string](& $g 'KeyAlgorithm'), $(if ([string](& $g 'KeySize') -and [string](& $g 'KeySize') -ne '0') { '{0} bits' -f [string](& $g 'KeySize') } else { '' })) | Where-Object { $_ }) -join ', '
            # PQC-1 (L6-9): a post-quantum key shows its level from the algorithm table, never a bit size of 0.
            if ([string](& $g 'KeyText')) { $key = [string](& $g 'KeyText') }
            if ($key) { [void]$facts.Add((Get-MspkiGuiCertFact 'Public key' $key)) }
            if ([string](& $g 'SignatureAlgorithm')) { [void]$facts.Add((Get-MspkiGuiCertFact 'Signature algorithm' ([string](& $g 'SignatureAlgorithm')))) }
            if ([string](& $g 'SubjectKeyId')) { [void]$facts.Add((Get-MspkiGuiCertFact 'Subject key identifier' ([string](& $g 'SubjectKeyId')))) }
            if ([string](& $g 'AuthorityKeyId')) { [void]$facts.Add((Get-MspkiGuiCertFact 'Authority key identifier' ([string](& $g 'AuthorityKeyId')))) }
        }
        [void]$facts.Add((Get-MspkiGuiCertFact 'Thumbprint (SHA-1)' $tp))
        if ($null -ne $i -and [string](& $g 'Sha256')) { [void]$facts.Add((Get-MspkiGuiCertFact 'Thumbprint (SHA-256)' ([string](& $g 'Sha256')))) }
        $src = @(@(Get-MspkiGuiCertValue -Object $c -Name 'Sources') | Where-Object { $_ } | ForEach-Object { [string]$_ })
        if ($src.Count -gt 0) { [void]$facts.Add((Get-MspkiGuiCertFact 'Where the run read it' ($src -join ', '))) }
        if ($files.ContainsKey($tp) -and $files[$tp]) { [void]$facts.Add((Get-MspkiGuiCertFact 'Saved as' $(if ($OutputFolder) { Join-Path (Format-MspkiGuiShownPath -Path $OutputFolder) $files[$tp] } else { $files[$tp] }))) }
        $title = $(if ($sorted.Count -eq 1) { 'The certificate' } else { 'Certificate {0} of {1}' -f $n, $sorted.Count })
        if ($life -and $life -ne 'Unknown') { $title = '{0} ({1})' -f $title, (Get-MspkiGuiStatusLabel -Value $life).ToLowerInvariant() }
        # GUI-8 (F15-1, D59): a lookalike is named as one; it is never "replaced" (that is a word for a CA's own earlier certificate).
        $lookC = Get-MspkiGuiLookalikeLabel -Entity $c
        if ($null -ne $lookC) { $title = '{0} ({1})' -f $(if ($sorted.Count -eq 1) { 'The certificate' } else { 'Certificate {0} of {1}' -f $n, $sorted.Count }), $lookC.State.ToLowerInvariant() }
        $text = $(if ($null -eq $i) { 'The run knows this certificate by its thumbprint only; its fields were not read.' } else { '' })
        [void]$sections.Add((New-MspkiGuiPkiSection -Title $title -Facts $facts.ToArray() -Text $text))
        [void]$copy.Add(''); [void]$copy.Add($title)
        foreach ($f in $facts) { [void]$copy.Add(('  {0}: {1}' -f $f.Name, $f.Value)) }
    }
    $intro = $(if ($sorted.Count -eq 1) { 'The certificate of this CA as the run read it. Only the public certificate: a private key is never read.' } else { 'This CA has {0} certificates (it was renewed): the newest first. Only the public certificates: a private key is never read.' -f $sorted.Count })
    # GUI-8 (F15-1, D59): the sheet of a lookalike says in its label, title and first line that this is not a certificate of the CA.
    $lookOne = Get-MspkiGuiLookalikeLabel -Entity $one
    if ($null -ne $lookOne) {
        $copy[0] = ('Lookalike certificate (not a certificate of {0})' -f $lookOne.Of)
        return (New-MspkiGuiSheet -Kind 'CaCert' -Glyph 0xEB95 -Label $lookOne.Label -Title ('Lookalike of {0}' -f $lookOne.Of) -Intro ($lookOne.Tip + ' Only the public certificate is shown: a private key is never read.') -Sections $sections.ToArray() -CopyText ($copy -join "`r`n") -Status 'Read-only: this shows what the run read. Nothing is changed.')
    }
    return (New-MspkiGuiSheet -Kind 'CaCert' -Glyph 0xEB95 -Label 'CA certificate' -Title $CaName -Intro $intro -Sections $sections.ToArray() -CopyText ($copy -join "`r`n") -Status 'Read-only: this shows what the run read. Nothing is changed.')
}

function Test-MspkiGuiThresholdInput {
    <#
    .SYNOPSIS
    Checks what the user typed into the threshold sheet (key -> text). Returns { Ok; Values (key -> int, only when Ok); Errors (key ->
    sentence); Changed (the keys that differ from the defaults) }. A whole number inside its range; a critical value below its warning
    value for days, above it for percent.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][hashtable]$Text)
    $vals = @{}; $errs = @{}
    foreach ($f in $script:MspkiGuiThresholdFields) {
        $raw = $(if ($Text.ContainsKey($f.Key)) { ([string]$Text[$f.Key]).Trim() } else { [string]$f.Default })
        $n = 0
        if (-not [int]::TryParse($raw, [ref]$n)) { $errs[$f.Key] = 'Type a whole number from {0} to {1}.' -f $f.Min, $f.Max; continue }
        if ($n -lt $f.Min -or $n -gt $f.Max) { $errs[$f.Key] = 'Must be from {0} to {1}.' -f $f.Min, $f.Max; continue }
        $vals[$f.Key] = $n
    }
    foreach ($p in @(@('IssuingCa', 'Days'), @('RootCa', 'Days'), @('IssuingCrl', 'Percent'), @('RootCrl', 'Percent'))) {
        $w = $p[0] + 'Warning' + $p[1]; $c = $p[0] + 'Critical' + $p[1]
        if (-not $vals.ContainsKey($w) -or -not $vals.ContainsKey($c)) { continue }
        if ($p[1] -eq 'Days' -and $vals[$c] -ge $vals[$w]) { $errs[$c] = 'Must be lower than the warning value ({0}): critical is the later, more urgent stage.' -f $vals[$w] }
        if ($p[1] -eq 'Percent' -and $vals[$c] -le $vals[$w]) { $errs[$c] = 'Must be higher than the warning value ({0}): critical is the later, more urgent stage.' -f $vals[$w] }
    }
    $changed = @($script:MspkiGuiThresholdFields | Where-Object { $vals.ContainsKey($_.Key) -and $vals[$_.Key] -ne [int]$_.Default } | ForEach-Object { $_.Key })
    return [pscustomobject][ordered]@{ Ok = ($errs.Count -eq 0); Values = $(if ($errs.Count -eq 0) { $vals } else { @{} }); Errors = $errs; Changed = $changed }
}

function Get-MspkiGuiThresholdSheet {
    <#
    .SYNOPSIS
    The threshold sheet. -Values: what the next run will use (key -> number; the defaults where a key is missing). -ReadOnly (-RunValues
    = RunInfo.Parameters): the values the run on show used, to read and not to change. -Errors marks the fields that were refused.
    #>
    [CmdletBinding()]
    param([hashtable]$Values = @{}, [hashtable]$Errors = @{}, [switch]$ReadOnly, [AllowNull()]$RunValues = $null, [hashtable]$Typed = @{})
    $fields = New-Object System.Collections.ArrayList
    $copy = New-Object System.Collections.ArrayList
    [void]$copy.Add($(if ($ReadOnly) { 'Thresholds the run on show used' } else { 'Thresholds for the next run' }))
    $lastGroup = ''
    foreach ($f in $script:MspkiGuiThresholdFields) {
        $val = [string]$f.Default
        if ($ReadOnly) { $rv = Get-MspkiGuiCertValue -Object $RunValues -Name $f.Key; $val = $(if ($null -ne $rv -and '' -ne [string]$rv) { [string]$rv } else { 'Not recorded' }) }
        elseif ($Typed.ContainsKey($f.Key)) { $val = [string]$Typed[$f.Key] }
        elseif ($Values.ContainsKey($f.Key) -and $null -ne $Values[$f.Key]) { $val = [string]$Values[$f.Key] }
        $err = $(if ($Errors.ContainsKey($f.Key)) { [string]$Errors[$f.Key] } else { '' })
        $isDefault = ($val -eq [string]$f.Default)
        [void]$fields.Add([pscustomobject][ordered]@{
                Key = [string]$f.Key; Group = $(if ($f.Group -ne $lastGroup) { [string]$f.Group } else { '' }); HasGroup = ($f.Group -ne $lastGroup)
                Name = [string]$f.Name; Text = $val; Unit = [string]$f.Unit; Help = ('{0} Default {1}; from {2} to {3}.' -f $f.Help, $f.Default, $f.Min, $f.Max)
                Error = $err; HasError = [bool]$err; ReadOnly = [bool]$ReadOnly; IsEdit = (-not [bool]$ReadOnly)
                DefaultText = $(if ($isDefault) { 'default' } else { 'default {0}' -f $f.Default }); Changed = (-not $isDefault)
                AutomationName = ('{0}, {1}' -f $f.Name, $f.Unit)
            })
        $lastGroup = [string]$f.Group
        [void]$copy.Add(('  {0}: {1} {2}' -f $f.Name, $val, $f.Unit))
    }
    if ($ReadOnly) {
        return (New-MspkiGuiSheet -Kind 'Thresholds' -Glyph 0xE9D9 -Label 'Thresholds of the run on show' -Title 'When this run warned' `
                -Intro 'The values the run on show used to decide when a CA certificate or a CRL is close enough to its end to warn. They are shown to read: they belong to that run.' `
                -Fields $fields.ToArray() -CopyText ($copy -join "`r`n") -ReadOnly $true -Status 'Read-only: these are the values of the run on show.')
    }
    return (New-MspkiGuiSheet -Kind 'Thresholds' -Glyph 0xE9D9 -Label 'Run options' -Title 'Thresholds: when the health check warns' `
            -Intro 'How close to its end a CA certificate or a CRL must be before the next run warns. The defaults suit most PKIs. A change applies to the runs of this window until it is closed; it is never saved and it changes nothing on any server.' `
            -Fields $fields.ToArray() -CopyText ($copy -join "`r`n") -PrimaryText 'Use these values' -SecondText 'Back to the defaults' -Status 'Nothing is changed until you choose "Use these values".')
}

function Get-MspkiGuiThresholdSummary {
    # The words for the Run options row: "Defaults" or what was changed ("2 changed: issuing CA certificate: warn 200, ...").
    [CmdletBinding()]
    param([hashtable]$Values = @{})
    $ch = @($script:MspkiGuiThresholdFields | Where-Object { $Values.ContainsKey($_.Key) -and $null -ne $Values[$_.Key] -and [int]$Values[$_.Key] -ne [int]$_.Default })
    if ($ch.Count -eq 0) { return 'Defaults: CA certificates warn at 180 days (root 730), CRLs at 75% of their lifetime.' }
    $parts = @($ch | ForEach-Object { $nm = [string]$_.Name; '{0} {1}' -f ($nm.Substring(0, 1).ToLowerInvariant() + $nm.Substring(1)), [int]$Values[$_.Key] })
    return ('{0} changed for this window: {1}.' -f $ch.Count, ($parts -join '; '))
}

function Get-MspkiGuiRightsSheet {
    <#
    .SYNOPSIS
    The sheet "Which right unlocks which check": one row per check from the checks' own required-rights data (the report's rights
    table, Get-MspkiRightsTable): what it needs, who has that by default, whether a normal domain user is expected to complete it, and
    what happened in the run on show. No effective-access calculation: it says what a check needs, not what an account has.
    #>
    [CmdletBinding()]
    param([AllowNull()][AllowEmptyCollection()][object[]]$Rows = @(), [bool]$HasRun = $false)
    $list = New-Object System.Collections.ArrayList
    $copy = New-Object System.Collections.ArrayList
    [void]$copy.Add('Which right unlocks which check')
    $admin = 0
    foreach ($r in @($Rows | Where-Object { $null -ne $_ })) {
        $normal = ([string]$r.NormalUser -eq 'Yes')
        if (-not $normal) { $admin++ }
        $run = [string]$r.ThisRun
        # The issued-certificate row carries the per-CA read states as the engine names them; the window says them in words.
        if ([string]$r.Id -eq 'issued' -and $run -notmatch '\s\(') {
            $said = @{ read = 'read'; truncated = 'read up to the row limit'; permissiondenied = 'refused to this account'; componentmissing = 'not available on this computer'; error = 'tried, did not work'; notrequested = 'not asked for'; skipped = 'not tried' }
            $run = (@($run -split ',\s*' | Where-Object { $_ } | ForEach-Object { if ($said.ContainsKey($_)) { $said[$_] } else { $_ } } | Select-Object -Unique) -join '; ')
        }
        $tone = $(switch -Regex ($run) { '^(made|read)$' { 'Good'; break } 'refused to this account' { 'Admin'; break } '^(partly made|tried, did not work|read)' { 'Warn'; break } default { 'Neutral' } })
        $code = $(switch ($tone) { 'Good' { 0xE73E } 'Admin' { 0xE72E } 'Warn' { 0xE7BA } default { 0xE738 } })
        $runText = $(if (-not $HasRun) { '' } else { (Get-Culture).TextInfo.ToUpper($run.Substring(0, 1)) + $run.Substring(1) })
        $what = [string]$r.What
        [void]$list.Add([pscustomobject][ordered]@{
                What = $what; Right = [string]$r.Right; Who = [string]$r.WhoByDefault
                UserPill = $(if ($normal) { New-MspkiGuiPill -Text 'Normal user' -Tone Good -Code 0xE77B } else { New-MspkiGuiPill -Text 'Administrator' -Tone Admin -Code 0xE72E })
                UserText = $(if ($normal) { 'A normal domain user is expected to complete it.' } else { 'Only an administrator can complete it. It never changes the exit code.' })
                RunPill = (New-MspkiGuiPill -Text $runText -Tone $tone -Code $code); HasRun = ($HasRun -and [bool]$runText)
                Name = ('{0}. Needs: {1} Who has it by default: {2} {3}{4}' -f $what, [string]$r.Right, [string]$r.WhoByDefault, $(if ($normal) { 'A normal domain user is expected to complete it.' } else { 'Only an administrator can complete it.' }), $(if ($HasRun -and $runText) { ' In this run: ' + $runText + '.' } else { '' }))
            })
        [void]$copy.Add(''); [void]$copy.Add($what)
        [void]$copy.Add('  Needs: ' + [string]$r.Right); [void]$copy.Add('  Who has it by default: ' + [string]$r.WhoByDefault)
        [void]$copy.Add('  Normal domain user: ' + [string]$r.NormalUser)
        if ($HasRun -and $runText) { [void]$copy.Add('  In this run: ' + $runText) }
    }
    $intro = 'What each check needs to read, and who has that right by default. {0} of the {1} checks need an administrator; every other check works for a normal domain user. This is what a check needs, not a calculation of what your account may do{2}' -f `
        $admin, $list.Count, $(if ($HasRun) { ': the second badge of each row says what happened in the run on show.' } else { '. Run the health check to see what happened for each.' })
    return (New-MspkiGuiSheet -Kind 'Rights' -Glyph 0xE72E -Label 'Rights' -Title 'Which right unlocks which check' -Intro $intro -Rights $list.ToArray() -CopyText ($copy -join "`r`n") -Status 'Read-only: nothing is checked or changed by opening this.')
}

# ------------------------------------------------------------------------------------------- Loaded results file

function Test-MspkiGuiReadOnlyBarShort {
    <#
    .SYNOPSIS
    GUI-7 Priority 4: true when the window is so low that the read-only bar keeps to its one line: which run it is (the date) is left
    to the tooltip and the accessible name. Below 780 px of height a second line of the bar costs the Findings page one of its eight
    rows (a 1920 x 1080 screen at 150 % scaling gives a window 720 px or less). 0 (not laid out yet) is false.
    #>
    [CmdletBinding()]
    param([double]$ViewHeight)
    return ($ViewHeight -gt 0 -and $ViewHeight -lt 780)
}

function Test-MspkiGuiShortWindow {
    <#
    .SYNOPSIS
    GUI-8 (G7-6): true when the window's content is lower than 740 px. A 1920 x 1080 screen at 150 % scaling leaves 1280 x 720, and
    1280 x 672 with the taskbar on show; a 1366 x 768 screen leaves less than 700. The minimum height is now 600. In a short window
    each page gives its height to its content: the line under the page title is left out, the page margins shrink
    (Get-MspkiGuiPageMargin), the environment of the page list is one line and the map's legend is behind a button.
    0 (not laid out yet) is false. Pure.
    #>
    [CmdletBinding()]
    [OutputType([bool])]
    param([double]$ViewHeight)
    return ($ViewHeight -gt 0 -and $ViewHeight -lt 740)
}

function Get-MspkiGuiPageMargin {
    <#
    .SYNOPSIS
    The top and bottom margin of a page from its standard ones. With the read-only bar on show a page gives back 10 px above and below
    (GUI-7: the bar then costs a page 8 px). In a short window (Test-MspkiGuiShortWindow) the margins are 12 and 12, or 8 and 8 under
    the bar. A page whose standard margins are smaller than 20 px (the Overview scrolls) is left alone. Returns { Top; Bottom }. Pure.
    #>
    [CmdletBinding()]
    param([double]$Top, [double]$Bottom, [bool]$Tight = $false, [bool]$Short = $false)
    if ($Top -lt 20 -or $Bottom -lt 20) { return [pscustomobject]@{ Top = $Top; Bottom = $Bottom } }
    if ($Short) { $v = $(if ($Tight) { 8.0 } else { 12.0 }); return [pscustomobject]@{ Top = $v; Bottom = $v } }
    if ($Tight) { return [pscustomobject]@{ Top = ($Top - 10); Bottom = ($Bottom - 10) } }
    return [pscustomobject]@{ Top = $Top; Bottom = $Bottom }
}

function Get-MspkiGuiReadOnlyBar {
    <#
    .SYNOPSIS
    The banner over every page while a results file opened from disk is on show (owner decisions D27 and D28): what is on show, and
    one plain line saying why fix scripts are off. "Run the check now" stands beside it. Which run it is (When) is shown where the
    window has room for it; Name holds all of it for the tooltip and a screen reader. Pure.
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][string]$When = '')
    $title = 'Read-only report.'
    $which = $(if ($When) { 'An earlier run from {0}, opened from a file.' -f $When } else { 'An earlier run, opened from a file.' })
    $text = 'Fix scripts are off, because they are offered only for a check run in this window on this computer.'
    return [pscustomobject][ordered]@{ Title = $title; When = $which; Text = $text; Button = 'Run the check now'; Name = ('{0} {1} {2}' -f $title, $which, $text) }
}
