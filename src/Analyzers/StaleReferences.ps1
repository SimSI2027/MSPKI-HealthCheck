# Historical and stale references (REQUIREMENTS 5.9). Review only: every result carries its evidence, and nothing here
# recommends removing anything. Classifications:
#   ActiveConfirmed          referenced by current configuration AND confirmed to answer correctly now
#   CurrentReference         referenced by current configuration, not (fully) confirmed
#   HistoricalReference      found only in historical or expired CA certificates
#   UnreachableReference     the host does not answer (DNS, TCP or timeout), whatever references it
#   StaleReferenceCandidate  ALL of: only expired CA certificates carry it, no current reference, and its host does not
#                            answer. Never decided by host name, OS, age or reachability alone.
# An old URL may still be needed by certificates that have not expired. This tool cannot see issued certificates, so
# the Evidence always says so.

$script:MspkiHostFailureCode = @('DNS_FAIL', 'TCP_FAIL', 'TIMEOUT')
$script:MspkiStaleCaveat = 'An old URL may still be needed by certificates that have not expired. This tool cannot see the certificates a CA issued, so it cannot rule that out.'
$script:MspkiStaleLeadRole = @{ AIA = 'AIAEndpoint'; CDP = 'CDPEndpoint'; FreshestCRL = 'CDPEndpoint'; OCSP = 'OCSPEndpoint'; CES = 'CESEndpoint'; CEP = 'CEPEndpoint'; NDES = 'NDESEndpoint' }
$script:MspkiStaleLeadCategory = @{ AIA = 'AIA'; CDP = 'CDP'; FreshestCRL = 'CDP'; OCSP = 'OCSP'; CES = 'CES'; CEP = 'CEP'; NDES = 'NDES' }

function ConvertTo-MspkiUtcDate {
    [CmdletBinding()]
    param([AllowNull()][AllowEmptyString()][string]$Text)
    if ([string]::IsNullOrWhiteSpace($Text)) { return $null }
    $d = [DateTime]::MinValue
    $styles = [System.Globalization.DateTimeStyles]::AdjustToUniversal -bor [System.Globalization.DateTimeStyles]::AssumeUniversal
    if ([DateTime]::TryParse($Text, [System.Globalization.CultureInfo]::InvariantCulture, $styles, [ref]$d)) { return $d }
    return $null
}

function Get-MspkiLeadReferenceFact {
    <#
    .SYNOPSIS
    Works out what references a lead: current configuration (the CA's own URL lists, AD Enrollment Services, policy on
    this computer) and CA certificates (current, historical or expired). Pure function.

    .OUTPUTS
    { Current, CurrentBy, HistoricalOnly, AllCertsExpired, CertSources, Lines, Inferred, Neutral, Classifiable }
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]$Lead,
        [AllowNull()]$Inventory,
        [DateTime]$Now = (Get-MspkiUtcNow)
    )
    $currentBy = New-Object System.Collections.ArrayList
    $certs = New-Object System.Collections.ArrayList
    $lines = New-Object System.Collections.ArrayList
    $neutral = 0
    $inferred = $false
    $entries = @()
    if ($null -ne $Inventory) { $entries = @($Inventory.CACertificates) }
    foreach ($s in @($Lead.Sources)) {
        if ($s -match '^CA:(?<n>.+):Cert(Cdp|Aia|AiaOcsp)Urls$') {
            $by = 'the current configuration of Enterprise CA {0} (CA properties, GetCAProperty)' -f $Matches['n']
            if (-not $currentBy.Contains($by)) { [void]$currentBy.Add($by) }
            [void]$lines.Add(('Referenced by {0} [Current, Confirmed]' -f $by))
        }
        elseif ($s -like 'AD:EnrollmentServices:msPKI-Enrollment-Servers') {
            $by = 'the Enrollment Services object in AD (msPKI-Enrollment-Servers)'
            if (-not $currentBy.Contains($by)) { [void]$currentBy.Add($by) }
            [void]$lines.Add(('Referenced by {0} [Current]' -f $by))
        }
        elseif ($s -like 'Policy:CEP:*' -or $s -like 'Local:CEP:*') {
            $by = 'enrollment policy on this computer ({0})' -f $s
            if (-not $currentBy.Contains($by)) { [void]$currentBy.Add($by) }
            [void]$lines.Add(('Referenced by {0} [Current]' -f $by))
        }
        elseif ($s -match '^Cert:(?<tp>[0-9A-Fa-f]+):') {
            $tp = $Matches['tp']
            $e = @($entries | Where-Object { $_.Thumbprint -eq $tp }) | Select-Object -First 1
            if ($null -eq $e) { $neutral++; [void]$lines.Add(('Referenced by certificate {0}, which was downloaded during this run (lifecycle not known)' -f $tp)); continue }
            $na = ConvertTo-MspkiUtcDate -Text ([string]$e.Info.NotAfter)
            $expired = ($null -ne $na -and $na -lt $Now.ToUniversalTime())
            $life = [string]$e.Lifecycle
            if ($e.LifecycleConfidence -ne 'Confirmed') { $inferred = $true }
            $state = 'valid until {0}' -f $e.Info.NotAfter
            if ($expired) { $state = 'EXPIRED {0}' -f $e.Info.NotAfter }
            [void]$lines.Add(('Referenced by CA certificate {0} [{1}]: {2}; lifecycle {3} ({4}{5})' -f $e.Info.Subject, $tp, $state, $life, $e.LifecycleConfidence, $(if ($e.LifecycleBasis) { ', ' + $e.LifecycleBasis } else { '' })))
            if ($life -eq 'Current' -and -not $expired) {
                $by = 'the current CA certificate {0} [{1}]' -f $e.Info.Subject, $tp
                if (-not $currentBy.Contains($by)) { [void]$currentBy.Add($by) }
            }
            else { [void]$certs.Add([pscustomobject]@{ Thumbprint = $tp; Expired = $expired; Lifecycle = $life }) }
        }
        else { $neutral++ }
    }
    $hasCurrent = ($currentBy.Count -gt 0)
    $classifiable = ($hasCurrent -or $certs.Count -gt 0)
    return [pscustomobject][ordered]@{
        Current         = $hasCurrent
        CurrentBy       = @($currentBy)
        HistoricalOnly  = (-not $hasCurrent -and $certs.Count -gt 0)
        AllCertsExpired = ($certs.Count -gt 0 -and @($certs | Where-Object { -not $_.Expired }).Count -eq 0)
        CertSources     = $certs.Count
        Lines           = @($lines)
        Inferred        = $inferred
        Neutral         = $neutral
        Classifiable    = $classifiable
    }
}

function Get-MspkiLeadProbeOutcome {
    <#
    .SYNOPSIS
    Summarises what the probes found for the URL variants of a lead: Responding, Partial (answers with a problem),
    Failing (answers, but not as expected), Unreachable (DNS, TCP or timeout) or NotTested. Pure function over findings.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Lead, [AllowEmptyCollection()][object[]]$Findings = @())
    $variants = @($Lead.Variants)
    if ($variants.Count -eq 0) { $variants = @($Lead.Url) }
    $mine = @($Findings | Where-Object { $_ -and $_.Endpoint -and $variants -contains $_.Endpoint -and $script:MspkiStaleLeadCategory.Values -contains $_.Category })
    $out = [pscustomobject][ordered]@{ State = 'NotTested'; Layer = ''; Code = ''; Lines = @(); Findings = $mine.Count }
    if ($mine.Count -eq 0) { $out.Lines = @('Probe: no probe result (not probed, for example because of -SkipNetwork, or the URL type is not probed)'); return $out }
    $lines = New-Object System.Collections.ArrayList
    foreach ($f in $mine) {
        [void]$lines.Add(('Probe result {0}: {1}/{2} (DNS {3}, TCP {4}, TLS {5}, HTTP {6}, content {7}) - {8}' -f $f.Id, $f.Status, $f.StatusCode, $f.DnsStatus, $f.TcpStatus, $f.TlsStatus, $f.HttpStatus, $f.ContentStatus, $f.Message))
        # FIX-4 D2 (B2-10): the probe's own TCP answer (refused or no answer), so this finding ranks the same first cause as the address's finding.
        foreach ($x in @($f.Evidence | Where-Object { [string]$_ -like 'TCP: *' } | Select-Object -First 1)) { [void]$lines.Add(('Probe {0}' -f [string]$x)) }
    }
    $out.Lines = @($lines)
    $real = @($mine | Where-Object { $_.Status -ne 'Skipped' -and $_.Status -ne 'NotApplicable' })
    if ($real.Count -eq 0) { return $out }
    $pass = @($real | Where-Object { $_.Status -eq 'Pass' -or ($_.Status -eq 'Information' -and $_.StatusCode -eq 'OK') })
    # A result that was turned into a review item (a lead carried only by historical or expired certificates) keeps its status code.
    $bad = @($real | Where-Object { @('Fail', 'Warning', 'Critical', 'Error') -contains $_.Status -or ($_.Severity -eq 'ReviewRequired' -and @('OK', 'NOT_APPLICABLE') -notcontains $_.StatusCode) })
    $nonHost = @($bad | Where-Object { $script:MspkiHostFailureCode -notcontains $_.StatusCode })
    if ($pass.Count -gt 0 -and $nonHost.Count -eq 0) { $out.State = 'Responding'; return $out }
    if ($pass.Count -gt 0) { $out.State = 'Partial'; $out.Code = $nonHost[0].StatusCode; return $out }
    $hostFail = @($bad | Where-Object { $script:MspkiHostFailureCode -contains $_.StatusCode })
    if ($hostFail.Count -gt 0 -and $nonHost.Count -eq 0) {
        $out.State = 'Unreachable'; $out.Code = $hostFail[0].StatusCode
        $out.Layer = switch ($hostFail[0].StatusCode) { 'DNS_FAIL' { 'DNS' } 'TCP_FAIL' { 'TCP' } default { 'timeout' } }
        return $out
    }
    if ($nonHost.Count -gt 0) { $out.State = 'Failing'; $out.Code = $nonHost[0].StatusCode; return $out }
    return $out
}

function Get-MspkiStaleClassification {
    <#
    .SYNOPSIS
    The decision table. Returns { Class, Rule } from the reference facts and the probe outcome.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Reference, [Parameter(Mandatory = $true)]$Outcome)
    if ($Reference.Current) {
        if ($Outcome.State -eq 'Responding') { return [pscustomobject]@{ Class = 'ActiveConfirmed'; Rule = 'current reference and the probe confirmed it' } }
        if ($Outcome.State -eq 'Unreachable') { return [pscustomobject]@{ Class = 'UnreachableReference'; Rule = 'current reference whose host does not answer' } }
        return [pscustomobject]@{ Class = 'CurrentReference'; Rule = 'current reference, not fully confirmed' }
    }
    if ($Outcome.State -eq 'Unreachable') {
        if ($Reference.AllCertsExpired) { return [pscustomobject]@{ Class = 'StaleReferenceCandidate'; Rule = 'only expired CA certificates carry it, no current reference, and the host does not answer' } }
        return [pscustomobject]@{ Class = 'UnreachableReference'; Rule = 'only historical CA certificates carry it (at least one has not expired) and the host does not answer' }
    }
    return [pscustomobject]@{ Class = 'HistoricalReference'; Rule = 'carried only by historical or expired CA certificates' }
}

function Get-MspkiProbeStateText {
    # FIX-5 B6: the outcome of checking a reference, in words (the state name stays in the evidence: "Probe outcome: ...").
    param([AllowEmptyString()][string]$State)
    switch ($State) {
        'Responding' { return 'it answers correctly' }
        'Partial' { return 'it answers, with a problem (see the finding for this address)' }
        'Failing' { return 'it answers with an error (see the finding for this address)' }
        'Unreachable' { return 'it does not answer' }
        'NotTested' { return 'it was not checked in this run' }
        default { return ('checked: {0}' -f $State.ToLowerInvariant()) }
    }
}

function Test-MspkiStaleReference {
    <#
    .SYNOPSIS
    Classifies every reference (lead) and every Enterprise CA object, with evidence on every result. Review only.

    .PARAMETER Leads
    Lead objects from the lead registry. Findings: every finding of the run so far (probe results).

    .PARAMETER HostFacts
    Per CA name, the two facts about a CA host that this computer could not resolve: { Dns; Directory } (Get-MspkiCaHostFact). The
    analyzer contacts nothing: without these facts, or with facts that are not proof, no CA is called a leftover for a failed lookup
    (AUDIT-6B A6B-01, ruling B4-16, owner decision D25).
    #>
    [CmdletBinding()]
    param(
        [AllowNull()]$Inventory,
        [AllowEmptyCollection()][object[]]$Leads = @(),
        [AllowEmptyCollection()][object[]]$Findings = @(),
        [DateTime]$Now = (Get-MspkiUtcNow),
        [AllowNull()][hashtable]$HostFacts = $null
    )
    $out = New-Object System.Collections.ArrayList
    $common = @{ Category = 'StaleRef'; Stage = 'Analysis' }
    $active = New-Object System.Collections.ArrayList
    $counts = [ordered]@{ ActiveConfirmed = 0; CurrentReference = 0; HistoricalReference = 0; UnreachableReference = 0; StaleReferenceCandidate = 0 }
    $unclassified = 0
    foreach ($lead in @($Leads | Where-Object { $_ -and $script:MspkiStaleLeadCategory.ContainsKey([string]$_.Kind) } | Sort-Object { $_.Id })) {
        $ref = Get-MspkiLeadReferenceFact -Lead $lead -Inventory $Inventory -Now $Now
        if (-not $ref.Classifiable) { $unclassified++; continue }
        $probe = Get-MspkiLeadProbeOutcome -Lead $lead -Findings $Findings
        $c = Get-MspkiStaleClassification -Reference $ref -Outcome $probe
        $counts[$c.Class]++
        $variants = @($lead.Variants); if ($variants.Count -eq 0) { $variants = @($lead.Url) }
        $head = @(('Classification: {0}' -f $c.Class), ('Rule: {0}' -f $c.Rule), ('Reference: {0} (kind {1}, lead {2}, depth {3}); URL variants: {4}' -f $lead.Url, $lead.Kind, $lead.Id, $lead.Depth, ($variants -join ' | ')))
        $head += @($lead.Origins | ForEach-Object { 'Found in: {0}' -f $_ })
        $facts = @($ref.Lines)
        $facts += ('Current reference: {0}' -f $(if ($ref.Current) { 'yes (' + ($ref.CurrentBy -join '; ') + ')' } else { 'no' }))
        if (-not $ref.Current) { $facts += ('CA certificates that carry it: {0}; all of them expired: {1}' -f $ref.CertSources, $ref.AllCertsExpired) }
        $facts += ('Probe outcome: {0}{1}' -f $probe.State, $(if ($probe.Layer) { ' at ' + $probe.Layer } else { '' }))
        $ev = @($head) + $facts + @($probe.Lines)
        $conf = 'Referenced'
        if ($ref.Inferred) { $conf = 'Inferred' }
        $target = $lead.Host; if (-not $target) { $target = $lead.Url }
        $role = $script:MspkiStaleLeadRole[[string]$lead.Kind]
        $lcommon = @{ Role = $role; Target = $target; Endpoint = $lead.Url; RelatedCA = (@($lead.RelatedCAs) -join ', '); Scope = $lead.Scope; Sources = @($lead.Sources) }
        if ($c.Class -eq 'ActiveConfirmed') { [void]$active.Add(('{0} - {1}' -f $lead.Url, ($ref.CurrentBy -join '; '))); continue }
        switch ($c.Class) {
            'CurrentReference' {
                $st = 'Information'; $code = 'OK'; $msg = ('{0} is referenced by current configuration but not confirmed to answer correctly.' -f $lead.Url)
                # F4-02, B2-07 (FIX-5): the address's own finding already reports the problem as a Warning or Fail; this review line points to it
                # and is a note, so one fault is not counted twice (was a Warning).
                if ($probe.State -eq 'Partial' -or $probe.State -eq 'Failing') { $st = 'Information'; $code = $probe.Code; $msg = ('{0} is referenced by current configuration, but checking it found a problem (see the finding for this address).' -f $lead.Url); $ev = @($ev) + @(('Check result: {0}' -f $probe.Code)) }
                if ($probe.State -eq 'NotTested') { $code = 'NOT_APPLICABLE' }
                [void]$out.Add((New-MspkiFinding @common @lcommon -Status $st -StatusCode $code -Confidence $conf -Message $msg -Evidence $ev -Layers @{ DiscoveryStatus = 'Pass' }))
            }
            'HistoricalReference' {
                [void]$out.Add((New-MspkiFinding @common @lcommon -Status 'Information' -StatusCode 'OK' -Confidence $conf -Layers @{ DiscoveryStatus = 'Pass' } `
                    -Message ('{0} is found only in historical or expired CA certificates; {1}.' -f $lead.Url, (Get-MspkiProbeStateText -State ([string]$probe.State))) `
                    -Evidence (@($ev) + $script:MspkiStaleCaveat) -Notes 'Review only. A historical reference is normal while certificates issued under an older CA certificate are still valid.'))
            }
            'UnreachableReference' {
                $st = 'Information'; $why = 'carried only by historical CA certificates'
                # FIX-5 B4 (B2-07): the address's own finding (a Fail: the host does not answer) already reports it; this line is a note.
                if ($ref.Current) { $why = 'referenced by current configuration (the finding for this address or its host reports it)' }
                [void]$out.Add((New-MspkiFinding @common @lcommon -Status $st -StatusCode $probe.Code -Confidence $conf -Layers @{ DiscoveryStatus = 'Pass' } `
                    -Message ('{0} does not answer ({1}); it is {2}.' -f $lead.Url, $probe.Layer, $why) `
                    -Evidence (@($ev) + $script:MspkiStaleCaveat) `
                    -Notes 'Review only. Unreachable is a fact about now; whether the reference is still needed depends on the certificates that carry it.'))
            }
            'StaleReferenceCandidate' {
                [void]$out.Add((New-MspkiFinding @common @lcommon -Status 'Information' -StatusCode 'STALE_REFERENCE' -Severity 'ReviewRequired' -Confidence 'Inferred' -Layers @{ DiscoveryStatus = 'Pass' } `
                    -Message ('{0} is a stale-reference candidate: only expired CA certificates carry it and its host does not answer ({1}).' -f $lead.Url, $probe.Layer) `
                    -Evidence (@($ev) + $script:MspkiStaleCaveat + 'A candidate is not a conclusion: it combines three facts (expired carriers only, no current reference, host does not answer), none of which is enough alone.') `
                    -Notes 'Review only. Nothing here is a recommendation to change anything.'))
            }
        }
    }

    # Enterprise CA objects
    foreach ($ca in @($Inventory.EnterpriseCAs)) {
        if ($null -eq $ca) { continue }
        $mine = @($Inventory.CACertificates | Where-Object { $_.CAName -eq $ca.Name })
        $expiredAll = ($mine.Count -gt 0)
        $lines = @(('Enterprise CA object: {0} (host {1}, whenChanged {2})' -f $ca.Name, $ca.DnsHostName, $ca.WhenChanged))
        foreach ($m in $mine) {
            $na = ConvertTo-MspkiUtcDate -Text ([string]$m.Info.NotAfter)
            $exp = ($null -ne $na -and $na -lt $Now.ToUniversalTime())
            if (-not $exp) { $expiredAll = $false }
            $lines += ('CA certificate {0} [{1}]: lifecycle {2}, valid until {3}{4}' -f $m.Info.Subject, $m.Thumbprint, $m.Lifecycle, $m.Info.NotAfter, $(if ($exp) { ' (EXPIRED)' } else { '' }))
        }
        if ($mine.Count -eq 0) { $lines += 'CA certificates for this CA: none found' }
        $cf = @($Findings | Where-Object { $_ -and $_.Category -eq 'CA' -and $_.Target -eq $ca.Name -and $script:MspkiHostFailureCode -contains $_.StatusCode })
        $perm = @($Findings | Where-Object { $_ -and $_.Category -eq 'CA' -and $_.Target -eq $ca.Name -and $_.StatusCode -eq 'PERMISSION_DENIED' })
        foreach ($f in $cf) { $lines += ('CA probe {0}: {1}/{2} (DNS {3}, TCP {4}) - {5}' -f $f.Id, $f.Status, $f.StatusCode, $f.DnsStatus, $f.TcpStatus, $f.Message) }
        foreach ($f in $perm) { $lines += ('CA probe {0}: {1}/{2} - {3}' -f $f.Id, $f.Status, $f.StatusCode, $f.Message) }
        $answered = ($null -ne $ca.Properties)
        $noAnswer = ($cf.Count -gt 0 -and -not $answered)
        # BUILD-4 B4-14: a name that resolves while the CA's RPC port does not answer is also what a firewall rule, a stopped server or
        # a network fault looks like: such a CA is unreachable from here, never called retired, unless every CA certificate has expired.
        # FINISH-1 A4 (AUDIT-6B A6B-01, ruling B4-16, D25): a name that THIS COMPUTER cannot resolve says nothing about the host either
        # (the audit proved it live on a running CA). The host is gone only with positive proof: the DNS servers of its own domain,
        # asked directly, have no record of it AND the directory holds no computer account for it (Get-MspkiCaRetirementProof).
        $dnsFailed = ($noAnswer -and $cf[0].StatusCode -eq 'DNS_FAIL')
        $proof = $null
        if ($dnsFailed) {
            $fact = $null
            if ($null -ne $HostFacts -and $HostFacts.ContainsKey([string]$ca.Name)) { $fact = $HostFacts[[string]$ca.Name] }
            $fDns = $null; $fDir = $null
            if ($null -ne $fact) { $fDns = $fact.Dns; $fDir = $fact.Directory }
            # CHECK-5 C5-04: a CA that was moved to another server is alive although its old server is gone. A CRL that its key signed and
            # whose next one is not overdue is the sign of it (the CRL checks verified the signature).
            # The CRL names the CA as its certificate does, which can differ from its name in the directory.
            $certNames = @($mine | ForEach-Object { if ([string]$_.Info.Subject -match '^CN=("(?:[^"]|"")+"|[^,]+)') { $Matches[1].Trim('"').Replace('""', '"') } })
            $cnRx = '^(?:CN=)?(?:' + ((@(@([string]$ca.Name, [string]$ca.CommonName) + $certNames) | Where-Object { $_ } | Select-Object -Unique | ForEach-Object { [regex]::Escape($_) }) -join '|') + ')(?:,|$)'
            $crlNow = @($Findings | Where-Object { $_ -and $_.Category -eq 'CRL' -and [string]$_.Target -match $cnRx -and [string]$_.StatusCode -in @('OK', 'OBJECT_EXPIRING') -and [string]$_.Status -in @('Pass', 'Information', 'Warning') })
            $crlText = ''
            if ($crlNow.Count -gt 0) {
                $when = @($crlNow[0].Evidence | Where-Object { [string]$_ -match '^This update: (\S+)' } | ForEach-Object { ([string]$_).Substring(13) })
                $crlText = 'the CRL at {0}{1} is current (finding {2})' -f [string]$crlNow[0].Endpoint, $(if ($when.Count) { ', signed on {0},' -f $when[0] } else { '' }), [string]$crlNow[0].Id
            }
            $proof = Get-MspkiCaRetirementProof -CurrentCrl $crlText -Kind HostRetired -Subject ([string]$ca.Name) -HostName (ConvertTo-MspkiHostName ([string]$ca.DnsHostName)) -Dns $fDns -Directory $fDir
            # FIX-7 V1-20: the CA finding says only that THIS computer could not resolve the name (Windows reports "No such host is known"
            # for a name that does not exist and for a lookup no server answered). What the forest's own DNS servers said when asked
            # directly is linked onto it, so its probable causes rest on what DNS really answered, never on the words "does not resolve".
            $dState = $(if ($null -ne $fDns) { [string]$fDns.State } else { 'NotAsked' })
            $dLine = $(switch ($dState) {
                    'NoSuchName' { 'Linked: the DNS servers of this forest, asked directly, say that the name {0} does not exist (DNS answered "no such name").' -f $ca.DnsHostName }
                    'Resolves' { 'Linked: the DNS servers of this forest, asked directly, resolve the name {0}: only this computer cannot.' -f $ca.DnsHostName }
                    'Mixed' { 'Linked: the DNS servers of this forest, asked directly, do not agree about the name {0}: one resolves it, another says it does not exist.' -f $ca.DnsHostName }
                    'NoAnswer' { 'Linked: no DNS server of this forest answered a direct question about the name {0}, so this computer could not reach DNS for that name; whether its record exists is not known from here.' -f $ca.DnsHostName }
                    default { 'Linked: the DNS servers of this forest were not asked directly about the name {0} ({1}), so whether its record exists is not known from here.' -f $ca.DnsHostName, $(if ($null -ne $fDns -and [string]$fDns.Detail) { ([string]$fDns.Detail).TrimEnd('.') } else { 'not asked' }) } })
            [void](Add-MspkiFindingEvidenceLine -Finding $cf[0] -Line $dLine)
        }
        $hostGone = ($null -ne $proof -and $proof.Proven -eq $true)
        # Its server is proven gone, and only the current CRL keeps the CA from being called retired: moved, or lost a short time ago.
        $maybeMoved = ($dnsFailed -and -not $hostGone -and $crlText -and [string]$proof.NotProvenWhy -eq 'its newest CRL is not overdue yet, so the CA may work on another server')
        $layer = ''; if ($noAnswer) { $layer = switch ($cf[0].StatusCode) { 'DNS_FAIL' { 'DNS' } 'TCP_FAIL' { 'TCP 135' } default { 'timeout' } } }
        $lines += ('The CA answered with its properties: {0}' -f $(if ($answered) { 'yes' } else { 'no' }))
        if ($null -ne $proof) { $lines += @($proof.Facts) }
        $tgt = @{ Role = 'Unknown'; Target = $ca.Name; Endpoint = $ca.Config; RelatedCA = $ca.Name; Scope = 'Local'; Sources = @('AD:EnrollmentServices', 'CA:GetCAProperty') }
        if ($hostGone) {
            $counts[$(if ($expiredAll) { 'StaleReferenceCandidate' } else { 'UnreachableReference' })]++
            $gone = New-MspkiFinding @common @tgt -Status 'Warning' -StatusCode $cf[0].StatusCode -Confidence 'Confirmed' -Layers @{ DiscoveryStatus = 'Pass' } `
                -Message ('The Enterprise CA object {0} is registered in AD, but its host does not answer ({1}): the host {2} no longer exists. The DNS servers of its domain, asked directly, have no record of it, and the directory holds no computer account for it.' -f $ca.Name, $layer, $proof.HostName) `
                -Evidence (@('Classification: {0}' -f $(if ($expiredAll) { 'StaleReferenceCandidate' } else { 'UnreachableReference' }), 'Rule: registered Enterprise CA object whose host is proven not to exist: the DNS servers of its domain, asked directly, have no record of it, and the directory holds no computer account for it') + $lines + 'The object is still registered in Active Directory; this tool does not change it.') `
                -Notes 'Review only. The host no longer exists; whether its directory entries may go depends on the certificates the CA issued (see the entries below).'
            Add-MspkiConfirmedCause -Finding $gone -Cause 'ca-host-retired' -Evidence $proof.Evidence -Proof $proof
            [void]$out.Add($gone)
        }
        elseif ($noAnswer -and $expiredAll) {
            $counts['StaleReferenceCandidate']++
            [void]$out.Add((New-MspkiFinding @common @tgt -Status 'Information' -StatusCode 'STALE_REFERENCE' -Severity 'ReviewRequired' -Confidence 'Inferred' -Layers @{ DiscoveryStatus = 'Pass' } `
                -Message ('The Enterprise CA object {0} is a stale-reference candidate: every CA certificate for it has expired and its host does not answer ({1}).' -f $ca.Name, $layer) `
                -Evidence (@('Classification: StaleReferenceCandidate', 'Rule: every CA certificate for the object has expired, and the CA host does not answer; neither fact alone is enough') + $lines + 'The object is still registered in Active Directory; this tool does not change it.') `
                -Notes 'Review only. A CA that is offline on purpose can look like this; confirm with the owners of the PKI.'))
        }
        elseif ($maybeMoved) {
            $counts['UnreachableReference']++
            [void]$out.Add((New-MspkiFinding @common @tgt -Status 'Warning' -StatusCode $cf[0].StatusCode -Confidence 'Confirmed' -Layers @{ DiscoveryStatus = 'Pass' } `
                -Message ('The server {1} that the Enterprise CA object {0} names no longer exists, but the newest CRL of this CA is not overdue: either the CA was moved to another server and its object still names the old one, or it was lost a short time ago. It is not called retired, and nothing of it should be removed yet.' -f $ca.Name, $ca.DnsHostName) `
                -Evidence (@('Classification: UnreachableReference', 'Rule: registered Enterprise CA object whose host is proven not to exist, while a CRL that its key signed is current') + $lines) `
                -Notes 'Review only. Moved: write the name of the new server into the object (attribute dNSHostName). Lost: the health check says so by itself as soon as the next CRL is overdue.'))
        }
        elseif ($dnsFailed) {
            $counts['UnreachableReference']++
            [void]$out.Add((New-MspkiFinding @common @tgt -Status 'Information' -StatusCode $cf[0].StatusCode -Confidence 'Referenced' -Layers @{ DiscoveryStatus = 'Pass' } `
                -Message ('The Enterprise CA object {0} is registered in AD, but this computer cannot resolve the name of its host {1}: see the CA finding. That is a fact about this computer, not about the CA, so the CA is not judged a leftover.' -f $ca.Name, $ca.DnsHostName) `
                -Evidence (@('Classification: UnreachableReference', 'Rule: registered Enterprise CA object whose host name this computer cannot resolve; at least one CA certificate has not expired; not judged retired without proof') + $lines + ('Not proof of retirement: {0}.' -f $proof.NotProvenWhy)) `
                -Notes 'Review only. A CA is called retired only when the DNS servers of its own domain, asked directly, have no record of its host and the directory holds no computer account for it. Check name resolution on this computer first.'))
        }
        elseif ($noAnswer) {
            $counts['UnreachableReference']++
            [void]$out.Add((New-MspkiFinding @common @tgt -Status 'Information' -StatusCode $cf[0].StatusCode -Confidence 'Referenced' -Layers @{ DiscoveryStatus = 'Pass' } `
                -Message ('The Enterprise CA object {0} is registered in AD and its host name resolves, but the CA did not answer from this computer ({1}): see the CA finding. A firewall, a stopped server and a retired CA whose DNS record was left look the same, so it is not judged a leftover.' -f $ca.Name, $layer) `
                -Evidence (@('Classification: UnreachableReference', 'Rule: registered Enterprise CA object whose host name resolves but whose CA does not answer; at least one CA certificate has not expired; not judged retired') + $lines) `
                -Notes 'Review only. Check from another computer and on the CA host before treating the CA as retired.'))
        }
        # BUILD-3 F4 (C3-20): every other directory entry of a CA whose host is gone (or whose every CA certificate expired), each named
        # for what it is (review only). B4-14: not for a live-looking host that only does not answer here.
        if ($hostGone -or ($noAnswer -and $expiredAll)) { foreach ($f in @(Get-MspkiCaLeftoverFinding -CA $ca -Inventory $Inventory -Layer $layer -Now $Now -Proof $(if ($hostGone) { $proof } else { $null }))) { [void]$out.Add($f) } }
        elseif ($answered) {
            $counts['ActiveConfirmed']++
            [void]$active.Add(('Enterprise CA {0} - the CA answered with its properties' -f $ca.Name))
        }
        elseif (-not $noAnswer) {
            $counts['CurrentReference']++
            $why = 'its properties were not read'
            [void]$out.Add((New-MspkiFinding @common @tgt -Status 'Information' -StatusCode 'OK' -Confidence 'Referenced' -Layers @{ DiscoveryStatus = 'Pass' } `
                -Message ('The Enterprise CA object {0} is registered in AD ({1}); not confirmed by the CA itself.' -f $ca.Name, $why) `
                -Evidence (@('Classification: CurrentReference', 'Rule: registered Enterprise CA object that was not confirmed by the CA itself') + $lines)))
        }
    }

    # Summary: every classification with its count; ActiveConfirmed references are listed here, as evidence.
    $sumEv = @($counts.Keys | ForEach-Object { '{0}: {1}' -f $_, $counts[$_] })
    $sumEv += ('References not classified (only found in certificates downloaded during the run, CRLs or constructed candidates): {0}' -f $unclassified)
    $sumEv += @($active | Select-Object -First 300 | ForEach-Object { 'ActiveConfirmed: {0}' -f $_ })
    $sumEv += $script:MspkiStaleCaveat
    [void]$out.Add((New-MspkiFinding @common -Role 'Run' -Target 'References' -Status 'Information' -StatusCode 'OK' -Confidence 'Referenced' -Scope 'Local' `
        -Sources @('AD:EnrollmentServices', 'CA:GetCAProperty', 'Probe results') -Layers @{ DiscoveryStatus = 'Pass' } `
        -Message ('Reference review: {0} active and confirmed, {1} current, {2} historical, {3} unreachable, {4} stale candidate(s).' -f $counts.ActiveConfirmed, $counts.CurrentReference, $counts.HistoricalReference, $counts.UnreachableReference, $counts.StaleReferenceCandidate) `
        -Evidence $sumEv -Notes 'Review only. A classification is not a recommendation to change anything.'))
    return , $out.ToArray()
}

function Invoke-MspkiStaleReferenceAnalysis {
    <#
    .SYNOPSIS
    Runs the stale-reference review over the discovery inventory, the lead registry and the findings of the run.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Discovery, [AllowEmptyCollection()][object[]]$Findings = @(), [ValidateRange(1, 120)][int]$TimeoutSeconds = 5, [switch]$SkipNetwork)
    # FINISH-1 A4 (ruling B4-16): for each Enterprise CA whose host this computer could not resolve, ask the forest's own DNS servers
    # directly and search the directory for the host's computer account. Read-only; domain controllers of this forest only.
    $facts = @{}
    foreach ($ca in @($Discovery.Inventory.EnterpriseCAs)) {
        if ($null -eq $ca -or $null -ne $ca.Properties -or -not $ca.Name -or $facts.ContainsKey([string]$ca.Name)) { continue }
        $dnsFail = @($Findings | Where-Object { $_ -and $_.Category -eq 'CA' -and $_.Target -eq $ca.Name -and $script:MspkiHostFailureCode -contains $_.StatusCode })
        if ($dnsFail.Count -eq 0 -or [string]$dnsFail[0].StatusCode -ne 'DNS_FAIL') { continue }
        try { $facts[[string]$ca.Name] = Get-MspkiCaHostFact -CA $ca -Inventory $Discovery.Inventory -TimeoutSeconds $TimeoutSeconds -SkipNetwork:$SkipNetwork }
        catch [System.OperationCanceledException] { throw }
        catch { Write-MspkiLog -Message ('Host facts of {0} were not read: {1}' -f $ca.Name, (Get-MspkiErrorInfo $_).Message) }
    }
    return (Test-MspkiStaleReference -Inventory $Discovery.Inventory -Leads @(Get-MspkiLead) -Findings $Findings -HostFacts $facts)
}

function Get-MspkiCaLeftoverFinding {
    <#
    .SYNOPSIS
    BUILD-3 F4 (C3-20): the directory entries that a CA whose host does not answer still has (AIA, CDP, KRA, NTAuth value, Certification
    Authorities for a root), one finding each with StatusCode STALE_REFERENCE ("Leftover kind:" in the evidence), named for what it is. Review only; the evidence says why each one
    matters and when it may go (clean-up order: docs/SCENARIOS.md section 10). The Enrollment Services object itself is the caller's finding.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$CA, [AllowNull()]$Inventory, [string]$Layer = 'DNS', [DateTime]$Now = (Get-MspkiUtcNow), [AllowNull()]$Proof = $null)
    # FINISH-1 A4: two ways in, and each says only what it knows. With a proof (Get-MspkiCaRetirementProof, Proven) the host no longer
    # exists: the findings are Confirmed and carry the cause. Without one, every CA certificate has expired and the host does not answer
    # from this computer: review candidates (Inferred), with no word about the host being gone.
    $proven = ($null -ne $Proof -and $Proof.Proven -eq $true)
    $out = New-Object System.Collections.ArrayList
    $mine = @($Inventory.CACertificates | Where-Object { $null -ne $_ -and $_.CAName -eq $CA.Name })
    $last = $null
    foreach ($m in $mine) { $na = ConvertTo-MspkiUtcDate -Text ([string]$m.Info.NotAfter); if ($null -ne $na -and ($null -eq $last -or $na -gt $last)) { $last = $na } }
    $allExpired = ($null -ne $last -and $last -lt $Now.ToUniversalTime())
    $lastText = $(if ($null -ne $last) { $last.ToString('yyyy-MM-dd') } else { 'unknown' })
    $pks = ''
    if ([string]$CA.DistinguishedName -match '(CN=Public Key Services,.+)$') { $pks = $Matches[1] }
    # FIX-15 (owner decision D60, CHECK-3A C3-05): AD CS names a CA's directory objects with its directory name (the Enrollment Services
    # object's cn: a sanitised form when the CA name holds special characters), which can differ from its display name. The objects are
    # matched by either name, and a name is escaped (RFC 4514) in every path this function builds.
    $names = @(@([string]$CA.Name, [string]$CA.CommonName) | Where-Object { $_ } | Select-Object -Unique)
    $dirName = $(if ([string]$CA.CommonName) { [string]$CA.CommonName } else { [string]$CA.Name })
    $rdn = 'CN=' + (ConvertTo-MspkiLdapRdnValue -Value $dirName)
    $why =$(if ($proven) { ('The Enterprise CA object {0} is still registered, but its host {1} no longer exists. {2}' -f $CA.Name, $CA.DnsHostName, $Proof.Evidence) }
        else { ('The Enterprise CA object {0} is still registered, its host {1} does not answer from this computer ({2}), and every CA certificate of it has expired.' -f $CA.Name, $CA.DnsHostName, $Layer) })
    $gone = $(if ($proven) { 'the CA''s host no longer exists' } else { 'the CA''s host does not answer' })
    $conf = $(if ($proven) { 'Confirmed' } else { 'Inferred' })
    $keep = $(if ($allExpired) { ('Every CA certificate of {0} expired (the last on {1}), so no certificate it issued can still be valid: the entry is no longer needed.' -f $CA.Name, $lastText) }
        else { ('Keep it while certificates that {0} issued can still be valid (at the latest until {1}, when its CA certificate expires; the issued-certificate inventory of the CA gives the real date), so that clients can still build chains and check revocation.' -f $CA.Name, $lastText) })
    $mk = {
        param([string]$Kind, [string]$Target, [string]$Status, [string]$Msg, [string[]]$Ev, [string]$Source)
        $common = @{ Category = 'StaleRef'; Stage = 'Analysis'; Role = 'Unknown'; Target = $Target; RelatedCA = $CA.Name; Scope = 'Local'; Sources = @($Source, 'AD:EnrollmentServices') }
        $f = New-MspkiFinding @common -Status $Status -StatusCode 'STALE_REFERENCE' -Severity 'ReviewRequired' -Confidence $conf -Layers @{ DiscoveryStatus = 'Pass' } `
            -Message $Msg -Evidence (@(('Leftover kind: {0}' -f $Kind), $why) + $Ev + 'This tool does not change the directory: removing the entry is the PKI owner''s decision, after confirming that the CA is retired.') `
            -Notes $(if ($proven) { 'Review only. The host no longer exists; confirm with the owners of the PKI that the CA was retired, and not moved to another host, before any clean-up.' } else { 'Review only. A CA host that is down for a while looks the same; confirm with the owners of the PKI before any clean-up.' })
        if ($proven) { Add-MspkiConfirmedCause -Finding $f -Cause 'ca-host-retired' -Evidence $Proof.Evidence -Proof $Proof }
        [void]$out.Add($f)
    }
    foreach ($m in @($mine | Where-Object { $_.InAIA })) {
        $dn = $(if ($pks) { '{0},CN=AIA,{1}' -f $rdn, $pks } else { 'AIA: ' + $CA.Name })
        & $mk 'AIA' $dn $(if ($allExpired) { 'Warning' } else { 'Information' }) ('The AIA object of {0} is still in AD (CA certificate {1}), but {2}.' -f $CA.Name, $m.Thumbprint, $gone) @($keep, ('CA certificate {0}, valid until {1}' -f $m.Thumbprint, $m.Info.NotAfter)) 'AD:AIA'
    }
    foreach ($o in @($Inventory.CdpObjects | Where-Object { $null -ne $_ -and $names -contains [string]$_.CAName })) {
        & $mk 'CDP' ([string]$o.DistinguishedName) $(if ($allExpired) { 'Warning' } else { 'Information' }) ('The CDP object of {0} under {1} is still in AD, but {2}: nobody publishes a new CRL there.' -f $CA.Name, $o.HostName, $gone) @($keep, 'When its CRL passes its next update, clients that still check certificates of this CA fail revocation; publish a final CRL with a long validity before the CA is removed.') 'AD:CDP'
    }
    foreach ($o in @($Inventory.Kra | Where-Object { $null -ne $_ -and $names -contains [string]$_.Name })) {
        & $mk 'KRA' ([string]$o.DistinguishedName) 'Information' ('The KRA object of {0} is still in AD ({1} certificate(s)), but {2}.' -f $CA.Name, @($o.Certificates).Count, $gone) @('Key recovery agents of a retired CA have no CA to recover keys from; archived keys stay in the old CA database (or its backup), not in this object.') 'AD:KRA'
    }
    foreach ($m in @($mine | Where-Object { $_.InNTAuth })) {
        $st = 'Warning'
        & $mk 'NTAuth' ('CN=NTAuthCertificates,{0}' -f $pks) $st ('The NTAuth store still trusts the CA certificate {0} of {1} for smart card and certificate logon, but {2}.' -f $m.Thumbprint, $CA.Name, $gone) @(('CA certificate {0}, valid until {1}' -f $m.Thumbprint, $m.Info.NotAfter), 'Domain controllers accept logon certificates from every CA in NTAuth: a retired CA (or a copy of its key) should not stay trusted for logon.') 'AD:NTAuth'
    }
    foreach ($m in @($mine | Where-Object { $_.InCertificationAuthorities })) {
        & $mk 'Root' ('{0},CN=Certification Authorities,{1}' -f $rdn, $pks) 'Information' ('The Certification Authorities entry (trusted root) of {0} is still in AD (CA certificate {1}), but {2}.' -f $CA.Name, $m.Thumbprint, $gone) @($keep, 'Every computer of the forest trusts this root through Group Policy: remove it last, after every certificate under it has expired or been replaced.') 'AD:CertificationAuthorities'
    }
    return $out.ToArray()
}
