# Findings of one run read together (FIX-1 items 1.2 and 1.3; product defects PD-1, PD-3, PD-4).
# A service that depends on a CA, a CRL that the CA should have replaced, and the read of that CA itself are separate findings made by
# separate stages. Here they are linked: each gets one evidence line that names the other ("Linked: ... (finding F0012)"). The knowledge
# base ranks causes on those lines, so "the CA is not running" comes first only when this run saw something that points at it.
# Pure: nothing is probed and no status, status code or confidence is changed. Adding a link twice is not possible (same text = same line).

$script:MspkiCaUnreadCodes = @('SERVICE_STOPPED', 'CA_NO_ANSWER', 'PERMISSION_DENIED', 'RPC_FAIL', 'TIMEOUT', 'TCP_FAIL', 'DNS_FAIL')

function Add-MspkiFindingEvidenceLine {
    # Adds one evidence line to a finding unless the same line is already there.
    param([Parameter(Mandatory = $true)]$Finding, [Parameter(Mandatory = $true)][string]$Line)
    $have = @($Finding.Evidence | ForEach-Object { [string]$_ })
    if ($have -contains $Line) { return $false }
    $Finding.Evidence = [string[]](@($have) + $Line)
    return $true
}

function Get-MspkiCaReadStateText {
    <#
    .SYNOPSIS
    What the read of a CA showed, in words, for a link line: "is not running (service state read on its host)", "could not be read
    (cause not known: ...)", "refused this account", "could not be reached".
    #>
    param([Parameter(Mandatory = $true)]$CaFinding)
    switch ([string]$CaFinding.StatusCode) {
        'SERVICE_STOPPED' { return 'is not running (its service state was read on the CA host)' }
        'CA_NO_ANSWER' { return 'could not be read in this run (cause not known: its service may be stopped, or its host refuses this account)' }
        'PERMISSION_DENIED' { return 'refused the account running the tool in this run (if its host refuses ordinary accounts in general, it refuses a service account too)' }
        default { return 'could not be reached from this computer in this run' }
    }
}

function Add-MspkiFindingCorrelation {
    <#
    .SYNOPSIS
    Links findings of one run that explain each other. Returns the number of evidence lines added.

    .DESCRIPTION
    - NDES failing (SERVICE_FAILING) and the read of a CA it enrolls through (its RelatedCA) that failed: a line on each.
    - A CRL past its next-publish time (PUBLICATION_OVERDUE) or expired, and the failed read of the CA that issues it: a line on each.
    Links are by CA name as the findings carry it (RelatedCA of the service or CRL finding, Target of the CA read finding).
    #>
    [CmdletBinding()]
    param([AllowEmptyCollection()][object[]]$Findings = @())
    $all = @($Findings | Where-Object { $null -ne $_ })
    $added = 0
    $caRead = @{}
    foreach ($f in $all) {
        if ([string]$f.Category -ne 'CA' -or $script:MspkiCaUnreadCodes -notcontains [string]$f.StatusCode) { continue }
        if (@($f.Sources | ForEach-Object { [string]$_ }) -notcontains 'CA:GetCAProperty') { continue }
        $name = [string]$f.Target
        if ($name -and -not $caRead.ContainsKey($name)) { $caRead[$name] = $f }
    }
    if ($caRead.Count -eq 0) { return 0 }
    $namesOf = { param($f) @(([string]$f.RelatedCA) -split '\s*,\s*' | Where-Object { $_ }) }

    foreach ($f in $all) {
        $cat = [string]$f.Category; $code = [string]$f.StatusCode
        if ($cat -eq 'NDES' -and $code -eq 'SERVICE_FAILING') {
            foreach ($n in (& $namesOf $f)) {
                if (-not $caRead.ContainsKey($n)) { continue }
                $c = $caRead[$n]
                if (Add-MspkiFindingEvidenceLine -Finding $f -Line ('Linked: the CA that this NDES server enrolls through, {0}, {1} (finding {2}).' -f $n, (Get-MspkiCaReadStateText -CaFinding $c), [string]$c.Id)) { $added++ }
                if (Add-MspkiFindingEvidenceLine -Finding $c -Line ('Linked: a service that enrolls through this CA is failing in this run: NDES on {0} answers every SCEP request with a server error (finding {1}).' -f [string]$f.Target, [string]$f.Id)) { $added++ }
            }
        }
        elseif ($cat -eq 'CES' -and [string]$f.Stage -eq 'Analysis') {
            # BUILD-3 C3-16: the service-account finding of a CES in front of a CA that is not running (or did not answer).
            foreach ($n in (& $namesOf $f)) {
                if (-not $caRead.ContainsKey($n)) { continue }
                $c = $caRead[$n]
                if ([string]$c.StatusCode -notin @('SERVICE_STOPPED', 'CA_NO_ANSWER')) { continue }
                if (Add-MspkiFindingEvidenceLine -Finding $f -Line ('Linked: the CA that this CES fronts, {0}, {1} (finding {2}): requests through this CES fail until the CA runs again.' -f $n, (Get-MspkiCaReadStateText -CaFinding $c), [string]$c.Id)) { $added++ }
                if ([string]$c.StatusCode -eq 'SERVICE_STOPPED') {
                    if (Add-MspkiFindingEvidenceLine -Finding $c -Line ('Linked: the enrollment web service (CES) on {0} fronts this CA and cannot issue while it is stopped (finding {1}).' -f [string]$f.Target, [string]$f.Id)) { $added++ }
                }
            }
        }
        elseif ($cat -eq 'CRL' -and $code -in @('PUBLICATION_OVERDUE', 'OBJECT_EXPIRED')) {
            foreach ($n in (& $namesOf $f)) {
                if (-not $caRead.ContainsKey($n)) { continue }
                $c = $caRead[$n]
                $what = $(if ($code -eq 'OBJECT_EXPIRED') { 'has expired' } else { 'is past its next-publish time and no newer one was seen' })
                if (Add-MspkiFindingEvidenceLine -Finding $f -Line ('Linked: the CA that issues this CRL, {0}, {1} (finding {2}).' -f $n, (Get-MspkiCaReadStateText -CaFinding $c), [string]$c.Id)) { $added++ }
                if (Add-MspkiFindingEvidenceLine -Finding $c -Line ('Linked: a CRL of this CA {0} (finding {1}): a CA that is running publishes its CRLs on time.' -f $(if ($code -eq 'OBJECT_EXPIRED') { 'has expired' } else { 'is past its next-publish time' }), [string]$f.Id)) { $added++ }
            }
        }
    }
    # FIX-6 (AUDIT-6B A6B-45): a stopped CA names the service addresses probed in this run that serve it (their RelatedCA names it), and
    # each of them says that the CA behind it is not running. Only addresses whose own probe tied them to the CA; nothing is inferred.
    $svcWord = @{ CES = 'enrollment web service (CES)'; CEP = 'enrollment policy web service (CEP)'; WebEnrollment = 'Web Enrollment'; NDES = 'NDES (SCEP)'; OCSP = 'OCSP responder' }
    foreach ($n in @($caRead.Keys)) {
        $c = $caRead[$n]
        if ([string]$c.StatusCode -ne 'SERVICE_STOPPED') { continue }
        # An address that another link above already ties to this CA (NDES server error, CES account) is not linked twice.
        $deps = @($all | Where-Object { [string]$_.Stage -eq 'Probe' -and $svcWord.ContainsKey([string]$_.Category) -and [string]$_.StatusCode -ne 'NOT_DISCOVERED' -and (& $namesOf $_) -contains $n } |
            Where-Object { $d0 = $_; @(@($d0.Evidence) | Where-Object { [string]$_ -like ('Linked:*' + $n + '*') }).Count -eq 0 })
        if ($deps.Count -eq 0) { continue }
        $listed = New-Object System.Collections.ArrayList
        foreach ($d in $deps) {
            $cat = [string]$d.Category
            $addr = $(if ([string]$d.Endpoint) { [string]$d.Endpoint } else { [string]$d.Target })
            $what = $(switch ($cat) {
                    'OCSP' { 'this responder answers from the CA''s last published data, and a stopped CA publishes no new CRL: its answers for this CA go stale when that CRL expires' }
                    'CEP' { 'the policy it hands out still lists this CA, and requests sent to it fail' }
                    default { 'requests through it for this CA fail until the CA runs again' } })
            if (Add-MspkiFindingEvidenceLine -Finding $d -Line ('Linked: the CA this address serves, {0}, {1} (finding {2}): {3}.' -f $n, (Get-MspkiCaReadStateText -CaFinding $c), [string]$c.Id, $what)) { $added++ }
            $item = '{0} {1}' -f $svcWord[$cat], $addr
            if ($listed -notcontains $item) { [void]$listed.Add($item) }
        }
        if (Add-MspkiFindingEvidenceLine -Finding $c -Line ('Linked: service addresses that serve this CA in this run: {0}. Each answers on its own, but nothing that needs this CA works through it while the CA is stopped.' -f ($listed -join '; '))) { $added++ }
    }
    # FIX-2 B5 (N1-05): a stopped subordinate CA checks its own certificate against its issuer's CRL at start-up. The state of that CRL in
    # this run is evidence for or against "it stopped itself at start-up because the revocation check failed".
    foreach ($n in @($caRead.Keys)) {
        $c = $caRead[$n]
        if ([string]$c.StatusCode -ne 'SERVICE_STOPPED') { continue }
        $m = [regex]::Match((@($c.Evidence) -join "`n"), 'certificate is issued by (.+?): at start-up')
        if (-not $m.Success) { continue }
        $issuer = $m.Groups[1].Value
        # BUILD-3 C3-15: since FIX-5 B4 a CRL finding names its CA by name ("Example-Root-CA2"), older results by the full subject.
        $cn = [regex]::Match($issuer, '(?i)(?:^|,)\s*CN=([^,]+)'); $issuerName = $(if ($cn.Success) { $cn.Groups[1].Value.Trim() } else { $issuer })
        $crls = @($all | Where-Object { [string]$_.Category -eq 'CRL' -and ([string]$_.Target -eq $issuer -or [string]$_.Target -eq $issuerName) })
        $bad = @($crls | Where-Object { [string]$_.StatusCode -in @('OBJECT_EXPIRED', 'PUBLICATION_OVERDUE') -or [string]$_.Status -in @('Fail', 'Critical') })
        $good = @($crls | Where-Object { [string]$_.Status -eq 'Pass' -and [string]$_.Message -like 'base CRL of *' })
        if ($bad.Count -gt 0) {
            if (Add-MspkiFindingEvidenceLine -Finding $c -Line ('Linked: a CRL of the issuing CA {0}, which the start-up check of this CA''s certificate needs, is not usable in this run: {1} (finding {2}).' -f $issuer, [string]$bad[0].StatusCode, [string]$bad[0].Id)) { $added++ }
        }
        elseif ($good.Count -gt 0) {
            if (Add-MspkiFindingEvidenceLine -Finding $c -Line ('Linked: the base CRL of the issuing CA {0} was fetched in this run and is current (finding {1}): the revocation check of this CA''s own certificate would pass now.' -f $issuer, [string]$good[0].Id)) { $added++ }
        }
    }
    return $added
}

function Merge-MspkiLdapObjectFinding {
    <#
    .SYNOPSIS
    FIX-6 (AUDIT-6B ruling G1-1, A5-19): one CRL or CA-certificate object in AD read through two spellings of its LDAP address is one
    finding. Findings of the categories CRL, AIA and CDP whose endpoints are LDAP addresses of the same object (DN) and attribute (the
    attribute part, or the one the category reads when the address has none), with the same status and code, are merged into the first:
    it keeps its Id and Key and names the other addresses in its evidence; the others are removed from the list. Two spellings that gave
    different results are two facts and stay. Returns the number of findings removed.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][AllowEmptyCollection()][System.Collections.ArrayList]$Findings)
    $first = @{}; $drop = New-Object System.Collections.ArrayList
    foreach ($f in @($Findings)) {
        if ($null -eq $f -or [string]$f.Category -notin @('CRL', 'AIA', 'CDP')) { continue }
        $ep = [string]$f.Endpoint
        if ($ep -notmatch '^(?i)ldaps?://') { continue }
        $u = $null; try { $u = ConvertFrom-MspkiLdapUrl -Url $ep } catch { continue }
        $attr = [string]$u.Attribute
        if (-not $attr) { $attr = $(if ([string]$f.Category -eq 'AIA') { 'cACertificate' } else { 'certificateRevocationList' }) }
        # FIX-15 (F13-1): only the same check is folded. Two different checks of one address (for example "base CRL ... current" and
        # "serves the same CRL number as the CA") are two facts even when both pass; the check is its message with the address taken out.
        $check = ([string]$f.Message).Replace($ep, '<address>').ToLowerInvariant()
        $k = '{0}|{1}|{2}|{3}|{4}|{5}' -f [string]$f.Category, ([string]$u.DN).ToLowerInvariant(), $attr.ToLowerInvariant(), [string]$f.Status, [string]$f.StatusCode, $check
        if (-not $first.ContainsKey($k)) { $first[$k] = $f; continue }
        $keep = $first[$k]
        $line = 'The same object was also read through: {0}' -f $ep
        if (@($keep.Evidence) -notcontains $line) { $keep.Evidence = @(@($keep.Evidence) + $line) }
        [void]$drop.Add($f)
    }
    foreach ($d in $drop) { $Findings.Remove($d) }
    return $drop.Count
}
