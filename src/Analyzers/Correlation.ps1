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

function Set-MspkiFindingRule {
    # LAB-7: gives a finding the name of the rule that says what it is, when only the whole run shows it (the diagnosis picks the topic by it).
    param([Parameter(Mandatory = $true)]$Finding, [Parameter(Mandatory = $true)][string]$Rule)
    $Finding | Add-Member -NotePropertyName 'Rule' -NotePropertyValue $Rule -Force
}

function Set-MspkiFindingFollowsFrom {
    # LAB-7: notes on a finding that it exists only because of another finding of the run (its id). The first cause found stays.
    param([Parameter(Mandatory = $true)]$Finding, [AllowEmptyString()][string]$CauseId = '')
    if (-not $CauseId -or $CauseId -eq [string]$Finding.Id) { return }
    if ($null -ne $Finding.PSObject.Properties['FollowsFrom'] -and [string]$Finding.FollowsFrom) { return }
    $Finding | Add-Member -NotePropertyName 'FollowsFrom' -NotePropertyValue $CauseId -Force
}

function Get-MspkiFindingHostName {
    # The host a probe finding is about, in lower case: from its address, else its target.
    param([Parameter(Mandatory = $true)]$Finding)
    $m = [regex]::Match([string]$Finding.Endpoint, '^(?i)[a-z]+://([^/:?]+)')
    if ($m.Success) { return $m.Groups[1].Value.ToLowerInvariant() }
    return ([string]$Finding.Target).Trim().ToLowerInvariant()
}

function Get-MspkiSilentHostPort {
    <#
    .SYNOPSIS
    LAB-7: the TCP ports this run tried on the host of a CA that could not be reached, when none of them answered; nothing when one did.

    .DESCRIPTION
    From the findings only: the CA read (TCP 135 and 445), the web, OCSP and enrolment probes of the same host, and the reads of the CA's
    settings on its host. One answer on any port, or one read that worked, means that the server is up and the path is the problem.
    #>
    param([Parameter(Mandatory = $true)]$CaFinding, [AllowEmptyCollection()][object[]]$Findings = @())
    if ([string]$CaFinding.StatusCode -notin @('TIMEOUT', 'TCP_FAIL') -or [string]$CaFinding.TcpStatus -eq 'Pass') { return @() }
    $text = @($CaFinding.Evidence) -join "`n"
    if ($text -notmatch '(?m)^TCP 135: ' -or $text -notmatch '(?m)^TCP 445 .* did not answer either') { return @() }
    $hostName = ([string]$CaFinding.Endpoint -split '\\')[0].Trim().ToLowerInvariant()
    if (-not $hostName) { return @() }
    $ports = New-Object System.Collections.Generic.List[int]; $ports.Add(135); $ports.Add(445)
    $more = New-Object System.Collections.Generic.List[int]
    foreach ($f in $Findings) {
        if ($null -eq $f -or [object]::ReferenceEquals($f, $CaFinding)) { continue }
        # A read made on the CA host itself that worked: the server is up.
        if (@($f.Sources | Where-Object { [string]$_ -like 'CAHost:*' }).Count -gt 0 -and [string]$f.Target -eq [string]$CaFinding.Target -and [string]$f.Status -notin @('Skipped', 'Error')) { return @() }
        if ((Get-MspkiFindingHostName -Finding $f) -ne $hostName) { continue }
        if ([string]$f.TcpStatus -eq 'Pass') { return @() }
        if ([string]$f.TcpStatus -in @('Timeout', 'Fail') -and [string]$f.Endpoint -match '^(?i)https?://') {
            $u = $null; if ([uri]::TryCreate([string]$f.Endpoint, [UriKind]::Absolute, [ref]$u)) { $more.Add([int]$u.Port) }
        }
        foreach ($line in @($f.Evidence)) {
            $m = [regex]::Match([string]$line, '^TCP (\d+): (\S+)')
            if (-not $m.Success) { continue }
            if ($m.Groups[2].Value -in @('TIMEOUT', 'TCP_FAIL', 'Timeout', 'Fail')) { $more.Add([int]$m.Groups[1].Value) } else { return @() }
        }
    }
    foreach ($p in @($more | Sort-Object -Unique)) { if (-not $ports.Contains($p)) { $ports.Add($p) } }
    return @($ports)
}

function Add-MspkiWebHostLink {
    <#
    .SYNOPSIS
    LAB-7: what all CRL and CA certificate addresses of ONE web host say together. Returns the number of evidence lines added.

    .DESCRIPTION
    - Every address of the host answers 404 (at least two, for two different files): no PKI file at all came from that host, so the name leads
      to another server or the whole folder is missing; one lost file, or a plus sign in one name, is not the explanation.
    - No TCP port that the run tried on the host answered, and nothing else in the run got an answer from it: the server is off or the name
      leads to an address without a computer. A refused connection is an answer (the computer is there).
    #>
    param([AllowEmptyCollection()][object[]]$Findings = @())
    $added = 0; $byHost = @{}
    foreach ($f in $Findings) {
        if ($null -eq $f -or [string]$f.Endpoint -notmatch '^(?i)https?://') { continue }
        $h = Get-MspkiFindingHostName -Finding $f
        if (-not $byHost.ContainsKey($h)) { $byHost[$h] = New-Object System.Collections.ArrayList }
        [void]$byHost[$h].Add($f)
    }
    foreach ($h in @($byHost.Keys)) {
        $probe = @($byHost[$h] | Where-Object { [string]$_.Stage -eq 'Probe' -and [string]$_.Status -notin @('Skipped', 'NotApplicable') })
        $files = @($probe | Where-Object { [string]$_.Category -in @('AIA', 'CDP', 'CRL') -and [string]$_.Status -in @('Critical', 'Fail', 'Warning', 'Error') })
        if ($files.Count -eq 0) { continue }
        $lost = @($files | Where-Object { [string]$_.StatusCode -eq 'HTTP_404' })
        if ($lost.Count -gt 1 -and @($probe | Where-Object { [string]$_.Category -in @('AIA', 'CDP', 'CRL') -and [string]$_.StatusCode -ne 'HTTP_404' }).Count -eq 0) {
            $n = @($lost | ForEach-Object { [string]$_.Endpoint } | Select-Object -Unique).Count
            if ($n -gt 1) { foreach ($f in $lost) { if (Add-MspkiFindingEvidenceLine -Finding $f -Line ('Linked: all {0} CRL and CA certificate addresses on {1} answered 404 in this run: not one PKI file came from this host.' -f $n, $h)) { $added++ } } }
        }
        $mute = @($files | Where-Object { [string]$_.TcpStatus -eq 'Timeout' })
        # The server answered elsewhere in this run (another web port, or its remote management when the web site was read): it is on.
        if (@($mute | ForEach-Object { @($_.Evidence) } | Where-Object { [string]$_ -match 'accepted a connection in this run|^IIS on .* through remote management' }).Count -gt 0) { continue }
        if ($mute.Count -gt 0 -and @($byHost[$h] | Where-Object { [string]$_.TcpStatus -in @('Pass', 'Fail') }).Count -eq 0 -and
            @($Findings | Where-Object { $null -ne $_ -and ([string]$_.Target).Trim() -eq $h -and [string]$_.TcpStatus -in @('Pass', 'Fail') }).Count -eq 0) {
            $ports = @($mute | ForEach-Object { $u = $null; if ([uri]::TryCreate([string]$_.Endpoint, [UriKind]::Absolute, [ref]$u)) { $u.Port } } | Sort-Object -Unique)
            foreach ($f in $mute) { if (Add-MspkiFindingEvidenceLine -Finding $f -Line ('Linked: nothing answered at {0} in this run (tried: TCP {1}).' -f $h, ($ports -join ', '))) { $added++ } }
        }
    }
    return $added
}

function Add-MspkiFindingCorrelation {
    <#
    .SYNOPSIS
    Links findings of one run that explain each other. Returns the number of evidence lines added.

    .DESCRIPTION
    - NDES failing (SERVICE_FAILING) and the read of a CA it enrolls through (its RelatedCA) that failed: a line on each.
    - A CRL past its next-publish time (PUBLICATION_OVERDUE) or expired, and the failed read of the CA that issues it: a line on each.
    - LAB-7: a CA host that answers on no port this run tried, and every address on it. A finding that exists only because of another one
      carries FollowsFrom, the id of that finding (a CRL that ran out because its CA is down; a CA that stopped because its issuer's CRL ran
      out; an address list that fails because its only address does), so the Overview can lead with the one thing to repair.
    Links are by CA name as the findings carry it (RelatedCA of a service finding, Target of a CRL finding and of the CA read finding).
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
    $namesOf = { param($f) @(([string]$f.RelatedCA) -split '\s*,\s*' | Where-Object { $_ }) }
    # LAB-7: the CA that issued a CRL is the finding's Target (its name, or its full subject in older results). RelatedCA also names the CAs
    # whose own certificates point at that CRL: a run called a CRL of the root "a CRL of" the subordinate CA under it.
    $issuerOf = { param($f) $t = [string]$f.Target; $cnOf = [regex]::Match($t, '(?i)(?:^|,)\s*CN=([^,]+)'); @($(if ($cnOf.Success) { $cnOf.Groups[1].Value.Trim() } else { $t.Trim() }) | Where-Object { $_ }) }
    # C5-16: why a CA refuses requests. Its interface flags, read on its host in this run (administrator only), say it when the flag is there.
    foreach ($f in @($all | Where-Object { $null -ne $_.PSObject.Properties['Rule'] -and [string]$_.Rule -eq 'ca-refuses-requests' })) {
        foreach ($c in @($all | Where-Object { [string]$_.Category -eq 'CA' -and [string]$_.Target -eq [string]$f.Target })) {
            $fl = @($c.Evidence | Where-Object { [string]$_ -match '^InterfaceFlags: 0x[0-9A-Fa-f]+' })[0]
            if (-not $fl) { continue }
            $v = [Convert]::ToInt64(([regex]::Match([string]$fl, '0x([0-9A-Fa-f]+)')).Groups[1].Value, 16)
            $say = $(if (($v -band 0x2) -ne 0) { 'hold IF_NOREMOTEICERTREQUEST (0x2): the CA refuses every request from another computer' } else { 'do not hold IF_NOREMOTEICERTREQUEST (0x2): the refusal is about the account and not about the computer' })
            if (Add-MspkiFindingEvidenceLine -Finding $f -Line ('Linked: the interface flags of this CA, read on its host in this run (0x{0:X}, finding {1}), {2}.' -f $v, [string]$c.Id, $say)) { $added++ }
            break
        }
    }
    # A key-based-renewal service that is still published but no longer runs was retired: setting the CA's flag is then the wrong repair. The
    # cause stays only when one of the published addresses answered in this run.
    foreach ($f in $all) {
        if ($null -eq $f.PSObject.Properties['ConfirmedCauses'] -or @($f.ConfirmedCauses | Where-Object { $null -ne $_ -and [string]$_.Cause -eq 'ca-kbr-flag-missing' }).Count -eq 0) { continue }
        $urls = @($f.Evidence | ForEach-Object { if ([string]$_ -match '^Key-based renewal CES published .*?: (https?://\S+)$') { $Matches[1].TrimEnd('/') } })
        $alive = @($all | Where-Object { [string]$_.Category -eq 'CES' -and [string]$_.Stage -eq 'Probe' -and [string]$_.Status -in @('Pass', 'Information') -and $urls -contains ([string]$_.Endpoint).TrimEnd('/') })
        if ($alive.Count -gt 0) { if (Add-MspkiFindingEvidenceLine -Finding $f -Line ('Linked: the key-based-renewal service {0} answered in this run (finding {1}), so it is in use and not retired.' -f [string]$alive[0].Endpoint, [string]$alive[0].Id)) { $added++ } }
        else {
            [void](Remove-MspkiConfirmedCause -Finding $f -Cause 'ca-kbr-flag-missing')
            if (Add-MspkiFindingEvidenceLine -Finding $f -Line 'Linked: no published key-based-renewal address answered in this run, so the service may be retired.') { $added++ }
        }
    }
    $silent = @{}
    foreach ($n in @($caRead.Keys)) {
        $c = $caRead[$n]
        $ports = @(Get-MspkiSilentHostPort -CaFinding $c -Findings $all)
        if ($ports.Count -lt 2) { continue }
        $hostName = ([string]$c.Endpoint -split '\\')[0]
        $silent[$n] = $hostName
        Set-MspkiFindingRule -Finding $c -Rule 'pki-host-silent'
        $list = $(if ($ports.Count -eq 2) { $ports -join ' and ' } else { '{0} and {1}' -f (($ports | Select-Object -First ($ports.Count - 1)) -join ', '), $ports[-1] })
        if (Add-MspkiFindingEvidenceLine -Finding $c -Line ('Linked: {0} answered on none of the ports this run tried (TCP {1}).' -f $hostName, $list)) { $added++ }
        $ownCrl = @($all | Where-Object { [string]$_.Category -eq 'CRL' -and (& $issuerOf $_) -contains $n })
        $current = @($ownCrl | Where-Object { [string]$_.Status -eq 'Pass' -and [string]$_.StatusCode -eq 'OK' })
        if ($current.Count -gt 0 -and @($ownCrl | Where-Object { [string]$_.StatusCode -in @('PUBLICATION_OVERDUE', 'OBJECT_EXPIRED') }).Count -eq 0) {
            if (Add-MspkiFindingEvidenceLine -Finding $c -Line ('Linked: the CRLs of this CA are current (finding {0}): it published them on time, so it was working when the last one was due.' -f [string]$current[0].Id)) { $added++ }
        }
        foreach ($f in $all) {
            if ([string]$f.Stage -ne 'Probe' -or [string]$f.Status -notin @('Critical', 'Fail', 'Warning', 'Error') -or [string]$f.TcpStatus -notin @('Timeout', 'Fail')) { continue }
            if ((Get-MspkiFindingHostName -Finding $f) -ne $hostName.ToLowerInvariant()) { continue }
            if (Add-MspkiFindingEvidenceLine -Finding $f -Line ('Linked: this address is on {0}, which answers on no port in this run (finding {1}): repair the server first.' -f $hostName, [string]$c.Id)) { $added++ }
            Set-MspkiFindingFollowsFrom -Finding $f -CauseId ([string]$c.Id)
        }
    }

    # LAB-9 (L8-50): what a CA whose server is gone (its name does not resolve) left in the directory follows from that one finding.
    foreach ($f in $all) {
        if ([string]$f.Category -ne 'StaleRef' -or [string]$f.Status -in @('Pass', 'Information')) { continue }
        $n = [string]$f.RelatedCA
        if ($n -and $caRead.ContainsKey($n) -and [string]$caRead[$n].StatusCode -eq 'DNS_FAIL') { Set-MspkiFindingFollowsFrom -Finding $f -CauseId ([string]$caRead[$n].Id) }
    }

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
            # LAB-7: this run compared the same address with the CA itself, and the CA holds a newer CRL: the CA did publish, only this copy is old.
            foreach ($p in $all) {
                if ([string]$p.Category -ne 'CRL' -or [string]$p.Endpoint -ne [string]$f.Endpoint -or [string]$p.StatusCode -notin @('PUBLICATION_FAIL', 'STALE_DATA')) { continue }
                $pair = [regex]::Match([string]$p.Message, 'serves (base|delta) CRL number \S+ but the CA holds number (\w+)')
                if (-not $pair.Success -or [string]$f.Message -notmatch ('^' + $pair.Groups[1].Value + ' CRL of ')) { continue }
                if (Add-MspkiFindingEvidenceLine -Finding $f -Line ('Linked: the CA itself holds the newer {0} CRL number {1} in this run (finding {2}): it made a new one, and only the copy at this address is old.' -f $pair.Groups[1].Value, $pair.Groups[2].Value, [string]$p.Id)) { $added++ }
                Set-MspkiFindingFollowsFrom -Finding $p -CauseId ([string]$f.Id)
            }
            foreach ($n in (& $issuerOf $f)) {
                if (-not $caRead.ContainsKey($n)) { continue }
                $c = $caRead[$n]
                # A CA that is stopped, or whose whole server is silent, publishes nothing: its late CRL follows from that.
                if ([string]$c.StatusCode -eq 'SERVICE_STOPPED' -or $silent.ContainsKey($n)) { Set-MspkiFindingFollowsFrom -Finding $f -CauseId ([string]$c.Id) }
                $what = $(if ($code -eq 'OBJECT_EXPIRED') { 'has expired' } else { 'is past its next-publish time and no newer one was seen' })
                if (Add-MspkiFindingEvidenceLine -Finding $f -Line ('Linked: the CA that issues this CRL, {0}, {1} (finding {2}).' -f $n, (Get-MspkiCaReadStateText -CaFinding $c), [string]$c.Id)) { $added++ }
                if (Add-MspkiFindingEvidenceLine -Finding $c -Line ('Linked: a CRL of this CA {0} (finding {1}): a CA that is running publishes its CRLs on time.' -f $(if ($code -eq 'OBJECT_EXPIRED') { 'has expired' } else { 'is past its next-publish time' }), [string]$f.Id)) { $added++ }
            }
        }
    }
    $added += Add-MspkiWebHostLink -Findings $all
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
            # LAB-7: while that CRL has expired the service cannot start, so it is the first thing to repair; unless the service's own exit
            # code, read in this run, says that it stopped for another reason.
            $expired = @($bad | Where-Object { [string]$_.StatusCode -ne 'PUBLICATION_OVERDUE' })
            $exitText = @($c.Evidence) -join "`n"
            if ($expired.Count -gt 0 -and ($exitText -notmatch 'stopped with (the service-specific )?exit code' -or $exitText -match 'exit code 0x80092013')) { Set-MspkiFindingFollowsFrom -Finding $c -CauseId ([string]$expired[0].Id) }
        }
        elseif ($good.Count -gt 0) {
            if (Add-MspkiFindingEvidenceLine -Finding $c -Line ('Linked: the base CRL of the issuing CA {0} was fetched in this run and is current (finding {1}): the revocation check of this CA''s own certificate would pass now.' -f $issuer, [string]$good[0].Id)) { $added++ }
        }
    }
    # LAB-7: an AIA or CDP list with failing addresses repeats what the finding of each failing address already says: it follows from the first.
    foreach ($f in $all) {
        if ([string]$f.StatusCode -ne 'RETRIEVAL_ORDER') { continue }
        $firstCause = ''; $unexplained = 0
        foreach ($line in @($f.Evidence | ForEach-Object { [string]$_ })) {
            $m = [regex]::Match($line, '^(\d+)\. (.+) -> Failed$')
            if (-not $m.Success) { continue }
            $key = Get-MspkiRetrievalUrlKey -Url $m.Groups[2].Value
            $own = @($all | Where-Object { [string]$_.Endpoint -and [string]$_.Category -in @('CRL', 'CDP', 'AIA') -and [string]$_.StatusCode -ne 'RETRIEVAL_ORDER' -and [string]$_.Status -in @('Critical', 'Fail', 'Error', 'Warning') -and (Get-MspkiRetrievalUrlKey -Url ([string]$_.Endpoint)) -eq $key } |
                Sort-Object -Property @{ Expression = { @('Critical', 'Fail', 'Error', 'Warning').IndexOf([string]$_.Status) } }, @{ Expression = { [string]$_.Id } })[0]
            if ($null -eq $own) { $unexplained++; continue }
            if (Add-MspkiFindingEvidenceLine -Finding $f -Line ('Linked: the address in place {0} fails because of its own finding {1} ({2}).' -f $m.Groups[1].Value, [string]$own.Id, [string]$own.StatusCode)) { $added++ }
            if (-not $firstCause) { $firstCause = [string]$own.Id }
        }
        if ($firstCause -and $unexplained -eq 0) { Set-MspkiFindingFollowsFrom -Finding $f -CauseId $firstCause }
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
