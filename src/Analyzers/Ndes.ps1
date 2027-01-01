# NDES / SCEP (REQUIREMENTS 5.7). Candidate hosts come from (1) the CA database (issued certificates of the CEP
# Encryption and Exchange Enrollment Agent (Offline request) templates), (2) URLs in certificates, policy or AD that
# point at a SCEP path. Every candidate that may be probed is first registered as a lead; the probe sends only the
# requests in src/Probes/NdesProbe.ps1, anonymously.
# Classifications: ConfirmedEndpoint, ReferencedEndpoint, ProbableCandidate, UnconfirmedCandidate, NotDiscovered.

function ConvertFrom-MspkiNdesCapabilities {
    <#
    .SYNOPSIS
    Reads the text answer of GetCACaps (one capability per line). Returns { Known, Lines }.
    #>
    [CmdletBinding()]
    param([AllowNull()][byte[]]$Bytes)
    if ($null -eq $Bytes -or $Bytes.Length -eq 0) { return [pscustomobject]@{ Known = $false; Lines = @() } }
    $text = [System.Text.Encoding]::ASCII.GetString($Bytes, 0, [math]::Min($Bytes.Length, 4096))
    $lines = @($text -split "`r?`n" | ForEach-Object { $_.Trim() } | Where-Object { $_ -match '^[A-Za-z0-9\-]{2,40}$' } | Select-Object -First 20)
    $known = (@($lines | Where-Object { $_ -match '(?i)^(POSTPKIOperation|SHA-1|SHA-256|SHA-512|DES3|AES|Renewal|GetNextCACert|SCEPStandard)$' }).Count -gt 0)
    return [pscustomobject]@{ Known = $known; Lines = $lines }
}

function ConvertFrom-MspkiNdesCaCertificate {
    <#
    .SYNOPSIS
    Reads the answer of GetCACert: one certificate or a PKCS #7 with the CA and RA certificates. Returns the
    certificates as public data (subject, thumbprint, validity).
    #>
    [CmdletBinding()]
    param([AllowNull()][byte[]]$Bytes, [DateTime]$Now = (Get-MspkiUtcNow), [string]$Address = '')
    $out = New-Object System.Collections.ArrayList
    if ($null -eq $Bytes -or $Bytes.Length -eq 0) { return , $out.ToArray() }
    # Only a certificate or a PKCS #7 is read; a PKCS #12 / PFX is refused before any object is built (audit 2 M10).
    $certs = @((ConvertFrom-MspkiCertificateBytes -Bytes $Bytes).Certificates)
    foreach ($c in $certs) {
        $na = $c.NotAfter.ToUniversalTime()
        $isCA = $false
        $bc = Get-MspkiCertificateExtension -Certificate $c -Oid $script:MspkiOid.BasicConstraints
        if ($null -ne $bc) { $isCA = (New-Object System.Security.Cryptography.X509Certificates.X509BasicConstraintsExtension($bc, $bc.Critical)).CertificateAuthority }
        $ekus = @(Get-MspkiCertificateEku -Certificate $c)
        $ku = ''
        $kux = Get-MspkiCertificateExtension -Certificate $c -Oid $script:MspkiOid.KeyUsage
        if ($null -ne $kux) { $ku = [string](New-Object System.Security.Cryptography.X509Certificates.X509KeyUsageExtension($kux, $kux.Critical)).KeyUsages }
        # GetCACert returns the CA certificate(s) and the NDES RA certificates (signing and encryption, Certificate Request Agent EKU).
        $role = $(if ($isCA) { 'CA' } elseif ($ekus -contains $script:MspkiCertRequestAgentOid) { 'RA' } else { 'Other' })
        # PQC-1: the CA and RA certificates an NDES host returned, for the Quantum Readiness inventory (only when the caller names the address).
        if ($Address) { Add-MspkiCryptoSighting -Touchpoint 'NDES' -Role $role -Address $Address -Certificate $c }
        $ti = ConvertFrom-MspkiTemplateExtension -Certificate $c
        [void]$out.Add([pscustomobject][ordered]@{
            Subject = $c.Subject; Thumbprint = $c.Thumbprint; NotAfter = $na.ToString('yyyy-MM-ddTHH:mm:ssZ'); Expired = ($na -lt $Now.ToUniversalTime())
            Issuer = $c.Issuer; NotBefore = $c.NotBefore.ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ'); Role = $role; Eku = $ekus; KeyUsage = $ku
            SubjectKeyId = (Get-MspkiCertificateSubjectKeyId -Certificate $c); AuthorityKeyId = (Get-MspkiCertificateAuthorityKeyId -Certificate $c)
            TemplateOid = $(if ($null -ne $ti) { $ti.Oid } else { '' }); TemplateName = $(if ($null -ne $ti) { $ti.Name } else { '' }) })
    }
    return , $out.ToArray()
}

function Get-MspkiByteCount {
    [CmdletBinding()]
    param([AllowNull()]$Bytes)
    if ($null -eq $Bytes) { return 0 }
    return $Bytes.Length
}

function Test-MspkiIsLocalHost {
    <#
    .SYNOPSIS
    True when a host name is this computer (short name or FQDN). Pure: the computer's own names are parameters.
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][string]$HostName, [string]$ComputerName = (Get-MspkiLocalComputerName), [string]$DnsDomain = '')
    $h = ConvertTo-MspkiHostName $HostName
    $c = ConvertTo-MspkiHostName $ComputerName
    if (-not $h -or -not $c) { return $false }
    if ($h -eq $c) { return $true }
    $d = ConvertTo-MspkiHostName $DnsDomain
    if ($d -and $h -eq ('{0}.{1}' -f $c, $d)) { return $true }
    return $false
}

function Get-MspkiNdesLeadOption {
    <#
    .SYNOPSIS
    The transports a NDES lead allows: its own http/https variants (with port). A lead found by evidence only has
    both default variants; a referenced URL keeps exactly the scheme and port it was referenced with.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Lead)
    $o = New-Object System.Collections.ArrayList
    foreach ($v in @($Lead.Variants)) {
        $n = ConvertTo-MspkiNormalizedUrl -Url $v
        if ($n.Valid -and $n.UrlType -eq 'Http') { [void]$o.Add(@{ Scheme = $n.Scheme; Port = $n.Port }) }
    }
    return , $o.ToArray()
}

function Test-MspkiNdesHost {
    <#
    .SYNOPSIS
    Probes one NDES lead with the allowed requests and returns the findings and the classification.

    .PARAMETER Info
    What is known about the host from evidence: { Origin (Referenced / Probable / Unconfirmed), Lines (evidence text),
    Sources, RelatedCAs }.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]$Lead,
        [Parameter(Mandatory = $true)]$Info,
        [int]$TimeoutSeconds = 5,
        [switch]$SkipNetwork,
        [switch]$IncludeAdminProbe,
        [DateTime]$Now = (Get-MspkiUtcNow)
    )
    $findings = New-Object System.Collections.ArrayList
    $ms = $TimeoutSeconds * 1000
    $hostName = $Lead.Host
    $initial = switch ($Info.Origin) { 'Referenced' { 'ReferencedEndpoint' } 'Probable' { 'ProbableCandidate' } default { 'UnconfirmedCandidate' } }
    # Test round 0 (raw internal text on screen): the message says in plain words why the host is an NDES lead; the classification stays in the evidence.
    $why0 = switch ($Info.Origin) { 'Referenced' { 'named as an NDES address' } 'Probable' { 'named by the NDES certificates and accounts' } default { 'a possible NDES host' } }
    $conf = 'Inferred'; if ($Info.Origin -eq 'Referenced') { $conf = 'Referenced' }
    $related = (@($Info.RelatedCAs) -join ', ')
    $ev = New-Object System.Collections.ArrayList
    [void]$ev.Add(('Classification: {0}' -f $initial))
    foreach ($l in @($Info.Lines)) { [void]$ev.Add($l) }
    foreach ($o in @($Lead.Origins)) { [void]$ev.Add(('Found in: {0}' -f $o)) }
    $layers = @{ DiscoveryStatus = 'Pass' }
    $mk = {
        param($st, $cd, $msg, $cf, $extraEv, $notes)
        $e = @($ev) + @($extraEv)
        # A reference to another environment goes to review and is never graded as a failure (REQUIREMENTS 4.2).
        $sc = Resolve-MspkiScopeStatus -Status $st -Scope $Lead.Scope
        if ($sc.Capped) { $st = $sc.Status; $e += $sc.Evidence }
        # FIX-2 B7 (A5-16): a failing or warning NDES finding carries a severity, so a sort or filter by severity never drops it.
        $sv = $sc.Severity
        if (-not $sc.Capped -and $sv -eq 'None') { $sv = $(if ($st -in @('Fail', 'Critical')) { 'High' } elseif ($st -eq 'Warning') { 'Medium' } else { 'None' }) }
        New-MspkiFinding -Stage 'Probe' -Category 'NDES' -Role 'NDESEndpoint' -Target $hostName -Endpoint $Lead.Url -RelatedCA $related -Status $st -StatusCode $cd `
            -Confidence $cf -Sources @($Info.Sources) -Scope $Lead.Scope -Message $msg -Evidence $e -Layers $layers -Notes $notes -Severity $sv
    }
    $result = [pscustomobject]@{ Findings = $findings; Classification = $initial; Confirmed = $false; Host = $hostName; Certificates = @(); CertUrl = '' }

    if ($SkipNetwork) {
        $layers['DnsStatus'] = 'Skipped'
        [void]$findings.Add((& $mk 'Skipped' 'NOT_APPLICABLE' ('NDES host {0} ({1}) was not probed because -SkipNetwork was used.' -f $hostName, $why0) $conf @() ''))
        return $result
    }
    $tr = Get-MspkiNdesTransport -HostName $hostName -Option (Get-MspkiNdesLeadOption -Lead $Lead) -TimeoutMs $ms
    $layers['DnsStatus'] = $tr.Dns.Status
    if ($tr.Dns.Status -eq 'Pass') { [void]$ev.Add(('DNS: {0}' -f ($tr.Dns.Addresses -join ', '))) } else { [void]$ev.Add(('DNS: {0} {1}' -f $tr.Dns.Status, $tr.Dns.Error)) }
    foreach ($a in $tr.Attempts) { [void]$ev.Add($a) }
    if ($tr.Dns.Status -eq 'Pass') { $layers['TcpStatus'] = 'Fail' }
    if ($null -ne $tr.Tls) { $layers['TlsStatus'] = $(if ($tr.Tls.Code -eq 'OK') { 'Pass' } else { 'Fail' }) }
    if ($null -eq $tr.Chosen) {
        if ($tr.FailLayer -eq 'Tls') { $layers['TcpStatus'] = 'Pass' }
        $st = 'Information'; if ($Info.Origin -eq 'Referenced') { $st = 'Fail' }
        $what = 'did not answer'
        if ($tr.FailLayer -eq 'Tls') { $st = 'Warning'; $what = 'accepts connections but the TLS handshake failed, so no request was sent' }
        # NIGHT-1 N1-16: a host that the NDES certificates and accounts name, and that resolves, is a known NDES server: silence is an outage.
        # FIX-2 B4: said plainly in the first words, with what was tried, so the outage is not read as a discovery note.
        elseif ($Info.Origin -eq 'Probable' -and $tr.Dns.Status -eq 'Pass') {
            $st = 'Warning'
            $tried = (@($tr.Attempts | Where-Object { $_ -match '^(TCP|TLS|HTTP)' }) -join '; ')
            $what = 'SCEP is not reachable on this NDES server: it resolves in DNS, but neither HTTP nor HTTPS answered ({0}). If NDES still runs there, SCEP enrollment is down on it: the web site or IIS on that host may be stopped, the host may be down, or a firewall blocks it' -f $(if ($tried) { $tried } else { 'no answer' })
        }
        $code = $tr.FailCode; if (-not $code) { $code = 'RETRIEVAL_FAIL' }
        [void]$findings.Add((& $mk $st $code ('NDES host {0} ({1}): {2}. No SCEP request was sent.' -f $hostName, $why0, $what) $conf @() `
            'A TLS trust problem seen from this computer is not the same as the service being down.'))
        return $result
    }
    $layers['TcpStatus'] = 'Pass'
    $scheme = $tr.Chosen.Scheme; $port = $tr.Chosen.Port
    [void]$ev.Add(('Transport chosen: {0} on port {1}' -f $scheme, $port))
    $resp = Invoke-MspkiNdesProbe -HostName $hostName -Scheme $scheme -Port $port -TimeoutMs $ms -FirstTimeoutMs $(if ($Info.Origin -in @('Referenced', 'Probable')) { 30000 } else { 0 }) -IncludeAdmin:$IncludeAdminProbe
    [void]$ev.Add(('HTTP proxy: {0}' -f $resp.GetCACaps.ProxyMode))

    $confirmed = $false
    $extra = New-Object System.Collections.ArrayList
    # GetCACaps
    $caps = $resp.GetCACaps
    if ($caps.HttpStatus -eq 200) {
        $c = ConvertFrom-MspkiNdesCapabilities -Bytes $caps.Bytes
        if ($c.Known) { $confirmed = $true; [void]$extra.Add(('GetCACaps: HTTP 200, SCEP capabilities: {0}' -f ($c.Lines -join ', '))) }
        else { [void]$extra.Add(('GetCACaps: HTTP 200 but the content is not a SCEP capability list ({0} bytes)' -f (Get-MspkiByteCount $caps.Bytes))) }
    }
    else { [void]$extra.Add(('GetCACaps: HTTP {0} {1}{2}' -f $caps.HttpStatus, $caps.Code, $(if ($caps.Redirected) { ' (redirect not followed)' } else { '' }))) }
    # GetCACert
    $cc = $resp.GetCACert
    $certs = @()
    if ($cc.HttpStatus -eq 200) {
        # The parser returns its list as one object; unroll it (with several certificates a wrapped list would turn every field into an array).
        $certs = @(ConvertFrom-MspkiNdesCaCertificate -Bytes $cc.Bytes -Now $Now -Address ([string]$cc.Url) | ForEach-Object { $_ })
        $result.Certificates = $certs; $result.CertUrl = [string]$cc.Url
        if ($certs.Count -gt 0) {
            $confirmed = $true
            [void]$extra.Add(('GetCACert: HTTP 200, {0} certificate(s) ({1})' -f $certs.Count, $cc.ContentType))
            foreach ($x in $certs) {
                $tn = $(if ($x.TemplateName) { ', template ' + $x.TemplateName } elseif ($x.TemplateOid) { ', template ' + $x.TemplateOid } else { '' })
                [void]$extra.Add(('  {4} certificate {0} [{1}] valid until {2}{3}, issued by {5}{6}' -f $x.Subject, $x.Thumbprint, $x.NotAfter, $(if ($x.Expired) { ' (EXPIRED)' } else { '' }), $x.Role, $x.Issuer, $tn))
            }
        }
        else { [void]$extra.Add(('GetCACert: HTTP 200 but the content is not a certificate ({0}, {1} bytes)' -f $cc.ContentType, (Get-MspkiByteCount $cc.Bytes))) }
    }
    else { [void]$extra.Add(('GetCACert: HTTP {0} {1}{2}' -f $cc.HttpStatus, $cc.Code, $(if ($cc.Redirected) { ' (redirect not followed)' } else { '' }))) }
    # Anonymous admin request: only when it was asked for (-IncludeNdesAdminProbe). It never confirms an endpoint: IIS answers 401 for
    # every path below a site that requires Windows authentication, and a WAF or an IP restriction answers 403 for every path.
    $ad = $resp.AdminAnonymous
    $adminExists = $false
    if ($null -eq $ad) {
        [void]$extra.Add('Admin page: not requested. The anonymous request to the admin page is opt-in (-IncludeNdesAdminProbe), because an admin page that is wrongly open to anonymous users creates a challenge password when it is requested.')
    }
    else {
        $adminExists = ($ad.HttpStatus -eq 401 -or $ad.HttpStatus -eq 403)
        if ($adminExists) { [void]$extra.Add(('Admin page (anonymous request): HTTP {0}: something on this host asks for authentication at that path. This does not confirm NDES. No credentials were sent and the body was not read.' -f $ad.HttpStatus)) }
        else { [void]$extra.Add(('Admin page (anonymous request): HTTP {0} {1}. No credentials were sent and the body was not read.' -f $ad.HttpStatus, $ad.Code)) }
    }

    $layers['HttpStatus'] = $(if ($confirmed) { 'Pass' } else { 'Fail' })
    $layers['ContentStatus'] = $(if ($confirmed) { 'Pass' } else { 'Fail' })
    if ($confirmed) {
        $result.Confirmed = $true; $result.Classification = 'ConfirmedEndpoint'
        $ev[0] = 'Classification: ConfirmedEndpoint (evidence classification before the probe: {0})' -f $initial
        $sent = 'Only GetCACaps and GetCACert were sent. Nothing was enrolled and no challenge password was requested.'
        if ($null -ne $ad) { $sent = 'Only GetCACaps, GetCACert and one anonymous request to the admin page were sent. Nothing was enrolled and no challenge password was requested.' }
        [void]$findings.Add((& $mk 'Pass' 'OK' ('NDES host {0} answers SCEP requests (ConfirmedEndpoint).' -f $hostName) 'Confirmed' @($extra) $sent))
        if ($null -ne $ad -and $ad.HttpStatus -eq 200) {
            [void]$findings.Add((New-MspkiFinding -Stage 'Probe' -Category 'NDES' -Role 'NDESEndpoint' -Target $hostName -Endpoint (New-MspkiNdesRequestUrl -Name AdminAnonymous -HostName $hostName -Scheme $scheme -Port $port) `
                -RelatedCA $related -Status 'Fail' -StatusCode 'CONFIG_RISK' -Severity 'High' -Confidence 'Confirmed' -Sources @($Info.Sources) -Scope $Lead.Scope `
                -Layers @{ DiscoveryStatus = 'Pass'; HttpStatus = 'Pass' } `
                -Message ('The NDES admin page on {0} answered an anonymous request with HTTP 200.' -f $hostName) `
                -Evidence @('Classification: ConfirmedEndpoint', 'The anonymous request was answered with HTTP 200; the page is normally protected by Windows authentication (HTTP 401).', 'The response body was not read.') `
                -Remediation 'Review only: no change is made or suggested automatically.' `
                -Notes 'The admin page hands out challenge passwords for SCEP enrollment. Check the authentication settings of this site.'))
        }
        foreach ($x in @($certs | Where-Object { $_.Expired })) {
            [void]$findings.Add((New-MspkiFinding -Stage 'Probe' -Category 'NDES' -Role 'NDESEndpoint' -Target $hostName -Endpoint $Lead.Url -RelatedCA $related -Status 'Warning' `
                -StatusCode 'OBJECT_EXPIRED' -Confidence 'Confirmed' -Sources @($Info.Sources) -Scope $Lead.Scope -Layers @{ DiscoveryStatus = 'Pass'; ContentStatus = 'Fail' } `
                -Message ('A certificate returned by GetCACert on {0} has expired: {1}.' -f $hostName, $x.Subject) `
                -Evidence @(('Certificate {0} [{1}] expired {2}' -f $x.Subject, $x.Thumbprint, $x.NotAfter)) `
                -Notes 'NDES uses an enrollment agent (RA) certificate; devices fail to enroll when it has expired.'))
        }
        return $result
    }
    # B-3 (test round 0): a host that NDES evidence names (a reference, or the RA templates and accounts) and that answers BOTH SCEP requests
    # with a server error is NDES failing, not a host that "did not answer": a missing site answers 404, a protected one 401/403. Devices
    # cannot enroll. The host being NDES stays as sure as the evidence (Referenced or Inferred); the server errors were observed.
    if ($caps.HttpStatus -ge 500 -and $cc.HttpStatus -ge 500 -and @('Referenced', 'Probable') -contains [string]$Info.Origin) {
        $result.Classification = 'FailingEndpoint'
        $ev[0] = 'Classification: FailingEndpoint (evidence classification before the probe: {0})' -f $initial
        # FIX-6 (Part C): both SCEP requests answered 503 by the HTTP driver itself, on a host NDES evidence references, confirm that the
        # pool behind /certsrv/mscep is not running (D23); a probable host or a 503 from IIS stays a symptom.
        $d1 = Get-MspkiHttpDriverUnavailable -Http $caps; $d2 = Get-MspkiHttpDriverUnavailable -Http $cc
        $drv = $(if ($d1 -and $d2 -and [string]$Info.Origin -eq 'Referenced') { $d1 } else { '' })
        $cf = $(if ($drv) { 'Confirmed' } else { $conf })
        $xe = @($extra); if ($d1 -and $d2) { $xe += $d1; $xe += $d2 }
        $ff = & $mk 'Fail' 'SERVICE_FAILING' ('NDES on {0} is failing: it answers every SCEP request with a server error (GetCACaps HTTP {1}, GetCACert HTTP {2}), so devices cannot get certificates through it.' -f $hostName, $caps.HttpStatus, $cc.HttpStatus) $cf $xe `
            $(if ($d1 -and $d2) { 'The HTTP driver of Windows answered both requests itself (HTTP 503): the IIS application pool that serves the SCEP path is not running. Only GetCACaps and GetCACert were sent; nothing was enrolled.' } else { 'A server error (HTTP 500) means the NDES application itself failed: the site and the SCEP path exist (a missing path answers 404). Only GetCACaps and GetCACert were sent; nothing was enrolled.' })
        if ($drv) { Add-MspkiConfirmedCause -Finding $ff -Cause 'ndes-pool-stopped' -Evidence $drv }
        [void]$findings.Add($ff)
        return $result
    }
    # C5-19: a known NDES server whose web server takes the connection and whose SCEP address never answers is an outage. A server that gave NDES
    # up answers 404 at once; one that waits has the application, and the application waits for something (most often its CA).
    # One of the two answered with a server error and the other not at all: the same outage (the CA call ran out of time in between).
    $silent = @($caps, $cc | Where-Object { [string]$_.Code -eq 'TIMEOUT' }).Count; $broken = @($caps, $cc | Where-Object { $_.HttpStatus -ge 500 }).Count
    if ($silent -ge 1 -and ($silent + $broken) -eq 2 -and @('Referenced', 'Probable') -contains [string]$Info.Origin) {
        $how = 'its SCEP service gave no answer within 30 seconds'
        if ($broken) { $how = 'its SCEP service gave no usable answer ({0})' -f ((@(@('GetCACaps', $caps), @('GetCACert', $cc)) | ForEach-Object { '{0}: {1}' -f $_[0], $(if ([string]$_[1].Code -eq 'TIMEOUT') { 'no answer within 30 seconds' } else { 'HTTP {0}' -f $_[1].HttpStatus }) }) -join ', ') }
        $f = & $mk $(if ($Info.Origin -eq 'Referenced') { 'Fail' } else { 'Warning' }) 'TIMEOUT' ('NDES on {0} ({1}) accepts connections, but {2}, so devices cannot enroll through it now.' -f $hostName, $why0, $how) $conf @($extra) `
            'A server without NDES answers "not found" at once. Only GetCACaps and GetCACert were sent; nothing was enrolled.'
        Set-MspkiFindingRule -Finding $f -Rule 'ndes-no-scep-answer'
        [void]$findings.Add($f)
        return $result
    }
    $st = 'Information'; if ($Info.Origin -eq 'Referenced') { $st = 'Fail' }
    # HTTP 200 without a SCEP capability list is wrong content, not a failure to retrieve; every other answer keeps its own code.
    $code = 'CONTENT_WRONG_TYPE'
    if ($caps.Code -and $caps.Code -ne 'OK') { $code = $caps.Code }
    $why = 'The host may no longer run NDES, may use another site name, or may require a different scheme or port.'
    if ($adminExists) { $why = 'The admin path answered with an authentication request, but IIS does that for every path below a protected site, so it is not evidence of NDES. ' + $why }
    [void]$findings.Add((& $mk $st $code ('NDES host {0} ({1}) accepts connections but did not answer as a SCEP service.' -f $hostName, $why0) $conf @($extra) $why))
    return $result
}

function Add-MspkiNdesTemplateAccessToGraph {
    <#
    .SYNOPSIS
    Accounts that may enroll from the NDES RA templates: Account entities (Seen in AD, or ExpectedMissing when the SID cannot be read),
    mayEnroll -> Template, and identifies -> Host for every host name the account gives (Inferred: a name, not proof of NDES).
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Result)
    foreach ($p in @($Result.Principals | Where-Object { $_.Class -eq 'Candidate' })) {
        $a = $p.Account
        $name = $(if ($null -ne $a -and $a.SamAccountName) { $a.SamAccountName } elseif ($p.Principal) { $p.Principal } else { $p.Sid })
        $props = @{ Sid = $p.Sid; Lookup = [string]$p.Lookup }
        if ($null -ne $a) { $props += @{ SamAccountName = $a.SamAccountName; AccountClass = $a.Class; DistinguishedName = $a.DistinguishedName; Spns = @($a.Spns); DnsHostName = $a.DnsHostName; Disabled = [bool]$a.Disabled } }
        $aid = Add-MspkiEntity -Type 'Account' -Key $p.Sid -Name $name -Properties $props
        if ($p.Lookup -eq 'Found') { Add-MspkiObservation -EntityId $aid -Kind 'Seen' -Source 'AD' -Location $a.DistinguishedName -Confidence 'Confirmed' -Detail ('{0}; SPNs: {1}' -f $a.Class, (@($a.Spns) -join ', ')) }
        elseif ($p.Lookup -eq 'NotFound') { Add-MspkiObservation -EntityId $aid -Kind 'ExpectedMissing' -Source 'AD' -Location ('<SID={0}>' -f $p.Sid) -Confidence 'Unknown' -Detail ('Named in the permissions of {0}; not readable: deleted, or hidden from this account' -f (@($p.Templates) -join ', ')) }
        foreach ($t in @($p.Templates)) {
            # The template was read from AD (its ACL is where this account came from), so the entity exists or is added here.
            $tid = Add-MspkiEntity -Type 'Template' -Key $t -Name $t
            Add-MspkiRelation -From $aid -Type 'mayEnroll' -To $tid -Source 'AD:CertificateTemplates:nTSecurityDescriptor' -Confidence 'Confirmed'
        }
        # The hosts the principal names itself; a host that only a member account names is linked from that member (audit 2 M12).
        $own = @($p.Hosts)
        if ($null -ne $p.PSObject.Properties['OwnHosts']) { $own = @($p.OwnHosts) }
        foreach ($h in $own) { Add-MspkiRelation -From $aid -Type 'identifies' -To (Add-MspkiHostEntity -HostName $h) -Source 'AD:servicePrincipalName/dNSHostName' -Confidence 'Inferred' }
        if ($null -ne $p.PSObject.Properties['Members']) {
            foreach ($m in @($p.Members | Where-Object { $_ })) {
                $mkey = $(if ($m.Sid) { $m.Sid } else { 'dn:' + ([string]$m.DistinguishedName).ToLowerInvariant() })
                $mid = Add-MspkiEntity -Type 'Account' -Key $mkey -Name $(if ($m.Name) { $m.Name } else { $m.DistinguishedName }) -Properties @{
                    Sid = $m.Sid; SamAccountName = $m.Name; AccountClass = $m.Class; DistinguishedName = $m.DistinguishedName; Spns = @($m.Spns); DnsHostName = $m.DnsHostName; Disabled = [bool]$m.Disabled; Lookup = 'Found' }
                Add-MspkiObservation -EntityId $mid -Kind 'Seen' -Source 'AD' -Location $m.DistinguishedName -Confidence 'Confirmed' -Detail ('{0}; named by {1} of {2}' -f $m.Class, $(if ($m.Relation -eq 'mayUse') { 'msDS-GroupMSAMembership' } else { 'the member attribute' }), $name)
                $src = $(if ($m.Relation -eq 'mayUse') { 'AD:msDS-GroupMSAMembership' } else { 'AD:member' })
                Add-MspkiRelation -From $mid -Type $m.Relation -To $aid -Source $src -Confidence 'Confirmed'
                foreach ($h in @($m.Hosts)) { Add-MspkiRelation -From $mid -Type 'identifies' -To (Add-MspkiHostEntity -HostName $h) -Source 'AD:servicePrincipalName/dNSHostName' -Confidence 'Inferred' }
            }
        }
    }
}

function Add-MspkiNdesResultToGraph {
    <#
    .SYNOPSIS
    One probed NDES lead in the graph: the NDES Service (Seen only when it answered SCEP), its endpoint and host, and every certificate
    GetCACert returned: the CA certificate (Seen at that URL; the service enrollsVia that CA) and the RA certificates (RACertificate,
    certificateOf the service, issuedBy the CA certificate whose SKI is their AKI).
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Result, [Parameter(Mandatory = $true)]$Lead, [AllowEmptyCollection()][object[]]$Templates = @())
    $h = ConvertTo-MspkiHostName $Result.Host
    if (-not $h) { return }
    $hid = Add-MspkiHostEntity -HostName $h -Role $(if ($Result.Confirmed) { 'NDES' } else { 'NDESCandidate' })
    $sid = Add-MspkiEntity -Type 'Service' -Key ('ndes:' + $h) -Name ('NDES / SCEP on {0}' -f $h) -Properties @{ Kind = 'NDES'; HostName = $h; Url = [string]$Lead.Url }
    (Get-MspkiEntity -Id $sid).Properties['Classification'] = $Result.Classification
    $conf = $(if ($Result.Confirmed) { 'Confirmed' } else { 'Inferred' })
    $eid = Add-MspkiEndpointEntity -Url ([string]$Lead.Url) -Kind 'NDES'
    Add-MspkiRelation -From $eid -Type 'servedBy' -To $sid -Source 'NDES' -Confidence $conf
    Add-MspkiRelation -From $sid -Type 'hostedOn' -To $hid -Source 'NDES' -Confidence $conf
    if ($Result.Confirmed) { Add-MspkiObservation -EntityId $sid -Kind 'Seen' -Source 'HTTP' -Location $(if ($Result.CertUrl) { $Result.CertUrl } else { [string]$Lead.Url }) -Confidence 'Confirmed' -Detail 'Answers GetCACaps / GetCACert' }
    $certs = @($Result.Certificates | Where-Object { $null -ne $_ })
    # NDES enrolls through the CA that issued its RA certificates (RA AKI = CA SKI); the other CA certificates are only the chain.
    $raIssuerKeys = @($certs | Where-Object { $_.Role -ne 'CA' -and $_.AuthorityKeyId } | ForEach-Object { ([string]$_.AuthorityKeyId).ToUpperInvariant() -replace '\s', '' } | Select-Object -Unique)
    foreach ($c in $certs) {
        if ($c.Role -eq 'CA') {
            $cid = Get-MspkiEntityId -Type 'CACertificate' -Key $c.Thumbprint
            if (-not (Test-MspkiEntity -Id $cid)) { [void](Add-MspkiEntity -Type 'CACertificate' -Id $cid -Name $c.Subject -Properties @{ Subject = $c.Subject; Issuer = $c.Issuer; NotBefore = $c.NotBefore; NotAfter = $c.NotAfter; SubjectKeyId = $c.SubjectKeyId; AuthorityKeyId = $c.AuthorityKeyId; Lifecycle = 'Unknown' }) }
            $issuing = $raIssuerKeys -contains (([string]$c.SubjectKeyId).ToUpperInvariant() -replace '\s', '')
            Add-MspkiObservation -EntityId $cid -Kind 'Seen' -Source 'HTTP' -Location $Result.CertUrl -Confidence 'Confirmed' -Detail $(if ($issuing) { 'Returned by GetCACert of NDES on {0}: the CA that issued its RA certificates' -f $h } else { 'Returned by GetCACert of NDES on {0} (chain)' -f $h })
            if ($issuing) {
                foreach ($r in @(Get-MspkiRelation | Where-Object { $_.From -eq $cid -and $_.Type -eq 'certificateOf' })) { Add-MspkiRelation -From $sid -Type 'enrollsVia' -To $r.To -Source 'NDES:GetCACert:RA issuer' -Confidence 'Confirmed' }
            }
            continue
        }
        $tl = $(if ($c.TemplateName) { $c.TemplateName } else { Get-MspkiCertificateTemplateLabel -TemplateInfo ([pscustomobject]@{ Oid = $c.TemplateOid; Name = '' }) -Templates $Templates })
        $rid = Add-MspkiEntity -Type 'RACertificate' -Key $c.Thumbprint -Name $c.Subject -Properties @{
            Subject = $c.Subject; Issuer = $c.Issuer; NotBefore = $c.NotBefore; NotAfter = $c.NotAfter; Expired = [bool]$c.Expired; Role = $c.Role
            Eku = @($c.Eku); KeyUsage = $c.KeyUsage; Template = $tl; Thumbprint = $c.Thumbprint }
        Add-MspkiObservation -EntityId $rid -Kind 'Seen' -Source 'HTTP' -Location $Result.CertUrl -Confidence 'Confirmed' -Detail ('Returned by GetCACert of NDES on {0}' -f $h)
        Add-MspkiRelation -From $rid -Type 'certificateOf' -To $sid -Source 'NDES:GetCACert' -Confidence 'Confirmed'
        foreach ($p in (Get-MspkiCACertificateIdByKeyId -KeyId ([string]$c.AuthorityKeyId))) { Add-MspkiRelation -From $rid -Type 'issuedBy' -To $p -Source 'Certificate:AuthorityKeyIdentifier' -Confidence 'Confirmed' }
        if ($tl) {
            $tid = Get-MspkiEntityId -Type 'Template' -Key $tl
            if (Test-MspkiEntity -Id $tid) { Add-MspkiRelation -From $rid -Type 'references' -To $tid -Source 'Certificate:TemplateExtension' -Confidence 'Confirmed' }
        }
    }
}

function Get-MspkiNdesCaLink {
    <#
    .SYNOPSIS
    The CA each answering NDES issues from, from the entity graph: { Host; CA }. The link is the CA certificate whose key identifier is
    the authority key identifier of the RA certificates that GetCACert returned (Add-MspkiNdesResultToGraph). BUILD-4 E4 (B4-01, B4-13).
    #>
    [CmdletBinding()]
    param()
    $out = New-Object System.Collections.ArrayList
    foreach ($r in @(Get-MspkiRelation -Type 'enrollsVia' | Where-Object { [string]$_.From -like 'service:ndes:*' -and @($_.Sources) -contains 'NDES:GetCACert:RA issuer' })) {
        if (-not (Test-MspkiEntity -Id $r.To)) { continue }
        $ca = Get-MspkiEntity -Id $r.To
        $h = ([string]$r.From).Substring('service:ndes:'.Length)
        if ($h -and $ca.Name) { [void]$out.Add([pscustomobject]@{ Host = $h; CA = [string]$ca.Name }) }
    }
    return @($out)
}

function Test-MspkiNdesCaDependency {
    <#
    .SYNOPSIS
    Ties each answering NDES to the CA it issues from (B4-01): the NDES finding of the host names that CA, and when the CA's own
    discovery failed (stopped, no answer) a Warning says that NDES answers but cannot issue (B4-13). Returns the new findings; the NDES
    findings it names the CA in are changed in place.
    #>
    [CmdletBinding()]
    param([AllowEmptyCollection()][object[]]$Links = @(), [AllowEmptyCollection()][object[]]$Findings = @())
    $out = New-Object System.Collections.ArrayList
    $down = @('SERVICE_STOPPED', 'TIMEOUT', 'RPC_FAIL', 'TCP_FAIL', 'DNS_FAIL', 'CA_NO_ANSWER', 'SERVICE_FAILING')
    foreach ($hostName in @($Links | ForEach-Object { [string]$_.Host } | Sort-Object -Unique)) {
        $cas = @($Links | Where-Object { [string]$_.Host -eq $hostName } | ForEach-Object { [string]$_.CA } | Sort-Object -Unique)
        $ndes = @($Findings | Where-Object { $null -ne $_ -and $_.Category -eq 'NDES' -and $_.Status -eq 'Pass' -and [string]$_.Target -ieq $hostName -and [string]$_.Message -like '*answers SCEP requests*' })
        foreach ($f in $ndes) {
            $f.Message = ('{0} It issues from {1} (the CA that issued its RA certificates).' -f ([string]$f.Message).TrimEnd(), ($cas -join ', '))
            $f.RelatedCA = ($cas -join ', ')
            $f.Evidence = @(@($f.Evidence) + ('Issues from: {0} (matched by key identifier: the RA certificates from GetCACert name it as their issuer)' -f ($cas -join ', ')))
        }
        foreach ($cn in $cas) {
            $caFail = @($Findings | Where-Object { $null -ne $_ -and $_.Category -eq 'CA' -and $_.Stage -eq 'Discovery' -and $_.Status -eq 'Fail' -and [string]$_.Target -ieq $cn -and $down -contains [string]$_.StatusCode }) | Select-Object -First 1
            if ($null -eq $caFail) { continue }
            [void]$out.Add((New-MspkiFinding -Stage 'Analysis' -Category 'NDES' -Role 'NDESEndpoint' -Target $hostName -RelatedCA $cn -Status 'Warning' -StatusCode 'CA_NO_ANSWER' `
                -Confidence 'Confirmed' -Severity 'High' -Sources @('NDES:GetCACert', 'CA:Discovery') -Scope 'Local' -Layers @{ DiscoveryStatus = 'Pass' } `
                -Message ('NDES on {0} answers SCEP requests, but the CA it issues from, {1}, did not answer ({2}): devices that enrol through it get no certificate until the CA is back.' -f $hostName, $cn, [string]$caFail.StatusCode) `
                -Evidence @(('Issues from: {0} (the issuer of the RA certificates that GetCACert returned, matched by key identifier)' -f $cn), ('The CA''s own finding: {0}' -f [string]$caFail.Message)) `
                -Notes 'NDES answers GetCACaps and GetCACert from its own configuration, so it looks healthy while its CA is down; every enrolment request it passes on fails. The fix is the CA''s: see its own finding.'))
        }
    }
    return @($out)
}

function Test-MspkiNdesTemplatePublication {
    <#
    .SYNOPSIS
    FIX-6 (ruling B4-15; cause service-template-unpublished, RP-17): reads the templates each NDES server is configured to use
    (Get-MspkiNdesTemplateConfig, administrator, remote, read-only) and checks that the CA it issues from publishes them. Only hosts
    proven to be NDES in this run are read: the links of Get-MspkiNdesCaLink (the host answered SCEP and its RA certificates name the
    CA). A template the CA does not publish is a Fail with the cause; without the rights the finding says "needs rights".
    #>
    [CmdletBinding()]
    param([AllowEmptyCollection()][object[]]$Links = @(), [AllowNull()]$Inventory, [int]$TimeoutSeconds = 5, [switch]$SkipNetwork)
    $out = New-Object System.Collections.ArrayList
    if ($SkipNetwork) { return @($out) }
    $src = @('NDES:GetCACert', $script:MspkiNdesConfigSource, 'AD:EnrollmentServices:certificateTemplates')
    $what = 'the template names NDES asks its CA for (HKLM\SOFTWARE\Microsoft\Cryptography\MSCEP: EncryptionTemplate, GeneralPurposeTemplate, SignatureTemplate)'
    foreach ($hostName in @($Links | Where-Object { $null -ne $_ -and [string]$_.Host } | ForEach-Object { [string]$_.Host } | Sort-Object -Unique)) {
        $cas = @($Links | Where-Object { [string]$_.Host -eq $hostName } | ForEach-Object { [string]$_.CA } | Where-Object { $_ } | Sort-Object -Unique)
        $common = @{ Stage = 'Analysis'; Category = 'NDES'; Role = 'NDESEndpoint'; Target = $hostName; RelatedCA = ($cas -join ', '); Sources = $src; Scope = 'Local' }
        $c = Get-MspkiNdesTemplateConfig -HostName $hostName -TimeoutSeconds $TimeoutSeconds
        $readEv = ('Read tried: WMI registry provider (StdRegProv) over WinRM on {0}, read-only, only {1}; answer: {2}' -f $hostName, $what, $(if ([string]$c.Outcome -eq 'Read') { 'read' } else { ([string]$c.Detail).TrimEnd('.') }))
        switch ([string]$c.Outcome) {
            'Read' { }
            'Denied' {
                [void]$out.Add((New-MspkiFinding @common -Status 'Skipped' -StatusCode 'PERMISSION_DENIED' -Confidence 'Confirmed' -Layers @{ DiscoveryStatus = 'PermissionDenied' } `
                    -Message ('Needs rights: the templates NDES on {0} is configured to use were not read: the host refused this account remote management (WinRM) access. Reading them needs {1}.' -f $hostName, (Get-MspkiRightPhrase -Kind LocalAdmin -Name $hostName -Role 'the NDES host')) `
                    -Evidence @($readEv) -Notes ('Reading them needs {0} (remote management with WinRM and a read of the NDES registry there). Run as a member of that group to check that the CA publishes every template NDES asks for.' -f (Get-MspkiRightPhrase -Kind LocalAdmin -Name $hostName -Role 'the NDES host'))))
                continue
            }
            default {
                $why = $(if ([string]$c.Outcome -eq 'NoKey') { 'the host holds no NDES template names' } elseif ([string]$c.Outcome -eq 'NoAnswer') { 'remote management (WinRM) on the host did not answer' } else { [string]$c.Detail })
                [void]$out.Add((New-MspkiFinding @common -Status 'Skipped' -StatusCode 'NOT_TESTED' -Confidence 'Confirmed' -Rule 'ndes-templates-not-read' -Layers @{ DiscoveryStatus = 'Skipped' } `
                    -Message ('The templates NDES on {0} is configured to use were not read: {1}.' -f $hostName, $why) -Evidence @($readEv) `
                    -Notes 'Whether the CA publishes the templates NDES asks for was not judged.'))
                continue
            }
        }
        $byName = @{}
        foreach ($k in @('EncryptionTemplate', 'GeneralPurposeTemplate', 'SignatureTemplate')) {
            $v = [string]$c.Templates[$k]
            if (-not $v) { continue }
            if (-not $byName.ContainsKey($v)) { $byName[$v] = New-Object System.Collections.ArrayList }
            [void]$byName[$v].Add($k)
        }
        $published = @{}
        foreach ($cn in $cas) {
            $ca = @($Inventory.EnterpriseCAs | Where-Object { $null -ne $_ -and [string]$_.Name -ieq $cn }) | Select-Object -First 1
            if ($null -ne $ca) { $published[$cn] = @($ca.Templates | ForEach-Object { [string]$_ }) }
        }
        if ($published.Count -eq 0) { continue }
        $missing = New-Object System.Collections.ArrayList
        foreach ($tpl in @($byName.Keys | Sort-Object)) {
            $on = @($published.Keys | Where-Object { @($published[$_]) -icontains $tpl })
            if ($on.Count -gt 0) { continue }
            [void]$missing.Add($tpl)
            $uses = (@($byName[$tpl]) -join ', ')
            $caText = (@($published.Keys | Sort-Object) -join ', ')
            $ev = ('NDES on {0} is configured to use the template {1} ({2}, read from its registry in this run), and {3}, the CA it issues from, does not publish it (its published list, read from AD in this run, holds {4} templates).' -f $hostName, $tpl, $uses, $caText, (@($published.Values | ForEach-Object { @($_) }) | Measure-Object).Count)
            # LAB-7: a name that no template in AD has (a typing error, a deleted or renamed template) cannot be published: another cause, and the
            # script that publishes a template does not apply. Said only when this run read the template list.
            $listed = $(if ($null -ne $Inventory.PSObject.Properties['TemplatesRead'] -and $Inventory.TemplatesRead -eq $true) { @($Inventory.Templates | Where-Object { $null -ne $_ } | ForEach-Object { [string]$_.Name }) } else { @() })
            if ($listed.Count -gt 0 -and $listed -inotcontains $tpl) {
                [void]$out.Add((New-MspkiFinding @common -Status 'Fail' -StatusCode 'NOT_CONFIGURED' -Confidence 'Confirmed' -Severity 'High' -Rule 'ndes-template-missing' -Layers @{ DiscoveryStatus = 'Pass'; ContentStatus = 'Fail' } `
                    -Message ('NDES on {0} is configured to use the template {1}, which does not exist in Active Directory: every device request that NDES passes on for it is refused.' -f $hostName, $tpl) `
                    -Evidence @($readEv, ('The name {0} ({1}, read from the registry of the NDES host in this run) is not among the {2} certificate templates read from AD in this run. {3} publishes: {4}.' -f $tpl, $uses, $listed.Count, $caText, (@($published.Values | ForEach-Object { @($_) } | Sort-Object -Unique) -join ', '))) `
                    -Notes 'NDES names one template per purpose (encryption, signature, both) by its template name, not by its display name. A template with that name has to exist and be published on the CA that NDES issues from.'))
                continue
            }
            $f = New-MspkiFinding @common -Status 'Fail' -StatusCode 'NOT_CONFIGURED' -Confidence 'Confirmed' -Severity 'High' -Rule 'ndes-template-unpublished' -Layers @{ DiscoveryStatus = 'Pass'; ContentStatus = 'Fail' } `
                -Message ('NDES on {0} is configured to use the template {1}, which its CA {2} does not publish: every device request that NDES passes on for it is refused.' -f $hostName, $tpl, $caText) `
                -Evidence @($readEv, $ev) -Notes 'NDES names one template per purpose (encryption, signature, both). The CA refuses a request for a template it does not publish. Publish the template on that CA again, or point NDES at a template the CA publishes.'
            # LAB-5: the recorded lab finding proved this read on the lab's NDES and its own CA, so the cause is stamped (D23: the registry
            # name and the CA's list were both read in this run; a host that could not be read never gets here).
            Add-MspkiConfirmedCause -Finding $f -Cause 'service-template-unpublished' -Evidence $ev
            [void]$out.Add($f)
        }
        if ($missing.Count -eq 0 -and $byName.Count -gt 0) {
            [void]$out.Add((New-MspkiFinding @common -Status 'Pass' -StatusCode 'OK' -Confidence 'Confirmed' -Layers @{ DiscoveryStatus = 'Pass'; ContentStatus = 'Pass' } `
                -Message ('NDES on {0} is configured to use {1}; {2} publishes every one.' -f $hostName, (@($byName.Keys | Sort-Object) -join ', '), (@($published.Keys | Sort-Object) -join ', ')) -Evidence @($readEv)))
        }
    }
    return @($out)
}
function Get-MspkiNdesTemplateAccessFinding {
    <#
    .SYNOPSIS
    The findings that describe the template-permission route (Find-MspkiNdesTemplateAccountHost): which templates have the NDES RA purpose,
    who may enroll from them (default admin groups left out) and which hosts those accounts name.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Result)
    $out = New-Object System.Collections.ArrayList
    $src = @('AD:CertificateTemplates:nTSecurityDescriptor')
    $tpl = @($Result.Templates)
    if ($tpl.Count -eq 0) {
        [void]$out.Add((New-MspkiFinding -Stage 'Discovery' -Category 'NDES' -Role 'NDESEndpoint' -Target 'NDES RA templates' -Status 'Information' -StatusCode 'NOT_DISCOVERED' -Confidence 'Confirmed' `
            -Sources $src -Scope 'Local' -Layers @{ DiscoveryStatus = 'Pass' } -Message 'No certificate template in AD has the NDES RA purpose (CEP Encryption, Exchange Enrollment Agent (Offline request) or a copy of them).' `
            -Evidence @('Looked for: the template names CEPEncryption and EnrollmentAgentOffline, and templates with the Certificate Request Agent EKU and the subject supplied in the request') `
            -Notes 'An NDES server needs these templates to get its RA certificates, so without them no NDES server can be working in this forest (one that uses a CA outside AD could still exist).'))
        return $out.ToArray()
    }
    $pub = @($tpl | Where-Object { $_.Published })
    $ev = New-Object System.Collections.ArrayList
    foreach ($t in $tpl) { [void]$ev.Add(('Template {0}: {1}; {2}' -f $t.Name, $t.Why, $(if ($t.Published) { 'published on a CA' } else { 'published on no CA' }))) }
    $hostsFound = 0
    foreach ($p in @($Result.Principals)) {
        $tl = (@($p.Templates) -join ', ')
        switch ($p.Class) {
            'DefaultAdmin' { [void]$ev.Add(('{0}: default administrative group, left out ({1})' -f $p.Principal, $tl)) }
            'Broad' { [void]$ev.Add(('{0}: broad group ({1}), names no host; the template review reports what this permission means ({2})' -f $p.Principal, $p.BroadLabel, $tl)) }
            default {
                $who = $(if ($p.Principal -and $p.Principal -ne $p.Sid) { '{0} [{1}]' -f $p.Principal, $p.Sid } else { $p.Sid })
                if ($p.Lookup -eq 'NotFound') { [void]$ev.Add(('{0}: no account with this SID was found in AD: it was most likely deleted (every domain user may read accounts by default; a changed permission is the rare other cause) ({1})' -f $who, $tl)) }
                elseif ($p.Lookup -eq 'Error') { [void]$ev.Add(('{0}: lookup failed: {1} ({2})' -f $who, $p.LookupError, $tl)) }
                elseif ($null -ne $p.Account) {
                    $a = $p.Account
                    $hs = @($p.Hosts)
                    $hostsFound += $hs.Count
                    $what = $(if ($hs.Count) { 'names {0}' -f ($hs -join ', ') } elseif ($a.Class -eq 'group') { 'a group whose members name no host' } elseif ($a.Class -eq 'computer') { 'a computer account without dNSHostName' } else { 'has no HTTP/ SPN, so it names no host' })
                    [void]$ev.Add(('{0} ({1}{2}): {3}; SPNs: {4} ({5})' -f $a.SamAccountName, $a.Class, $(if ($a.Disabled) { ', disabled' } else { '' }), $what, $(if (@($a.Spns).Count) { @($a.Spns) -join ', ' } else { 'none' }), $tl))
                }
            }
        }
    }
    $cand = @($Result.Principals | Where-Object { $_.Class -eq 'Candidate' })
    [void]$ev.Add(('Targeted AD reads (by SID or DN, base scope, on {0}): {1}' -f $(if ($Result.Server) { $Result.Server } else { 'the default domain controller' }), $Result.Lookups))
    if ($pub.Count -eq 0) {
        # FIX-2 B4 (N1-17): with an NDES host named by the permissions this is a Warning: that server keeps working only until its RA
        # certificates expire, because it cannot renew them. Without a named host it stays Information (no NDES server may exist).
        $hn = @($Result.Hosts | ForEach-Object { [string]$_.Host })
        $st = $(if ($hn.Count -gt 0) { 'Warning' } else { 'Information' })
        $msg = 'Templates with the NDES RA purpose exist ({0}), but no Enterprise CA publishes them: no NDES server can enroll or renew its RA certificates from this forest.' -f (@($tpl | ForEach-Object { $_.Name }) -join ', ')
        if ($hn.Count -gt 0) { $msg += (' Their permissions still name the NDES server(s) {0}: SCEP there keeps working only until its RA certificates expire.' -f ($hn -join ', ')) }
        [void]$out.Add((New-MspkiFinding -Stage 'Discovery' -Category 'NDES' -Role 'NDESEndpoint' -Target 'NDES RA templates' -Status $st -StatusCode 'NOT_CONFIGURED' -Confidence 'Confirmed' `
            -Severity $(if ($hn.Count -gt 0) { 'Medium' } else { 'None' }) -Sources @($src + 'AD:EnrollmentServices:certificateTemplates') -Scope 'Local' -Layers @{ DiscoveryStatus = 'Pass' } -Message $msg -Evidence @($ev) `
            -Notes 'The RA certificates that the NDES server returns to a GetCACert request (see the NDES finding of that host) show when it stops working.'))
        return $out.ToArray()
    }
    $msg = 'Enroll on the NDES RA template(s) {0}: {1} account(s) besides the default admin groups; {2} host name(s) found from them.' -f (@($pub | ForEach-Object { $_.Name }) -join ', '), $cand.Count, @($Result.Hosts).Count
    [void]$out.Add((New-MspkiFinding -Stage 'Discovery' -Category 'NDES' -Role 'NDESEndpoint' -Target 'NDES RA templates' -Status 'Information' -StatusCode 'OK' -Confidence 'Confirmed' `
        -Sources @($src + 'AD:Account:servicePrincipalName/dNSHostName') -Scope 'Local' -Layers @{ DiscoveryStatus = 'Pass' } -Message $msg -Evidence @($ev) `
        -Notes 'NDES enrolls for its own RA certificates from these templates, so the accounts that may enroll from them are the NDES service account or computer. The permissions are confirmed (read from AD); that a named host runs NDES is only a candidate until it answers SCEP requests.'))
    return $out.ToArray()
}

# FIX-9 (owner decision L5-G3, D34 in docs/FIX-9.md): a full SCEP address the user lists (-WatchAddress) may serve as the reference that
# names a probable NDES host, but only when this live run proves it: (a) the listed host resolves, (b) the SCEP service answers there with a
# capability list and with CA certificates, one of which is the certificate of an Enterprise CA this run found in AD, and (c) the listed host
# is the probable NDES host by DNS name and AD holds a computer object for it. Only then does the host count as referenced ("Confirmed
# through an address you listed"); any failed step keeps it probable and the finding names the step. A listed address never adds a host:
# a host that no NDES evidence names gets nothing sent to it for NDES.

function ConvertTo-MspkiNdesListedAddress {
    <#
    .SYNOPSIS
    FIX-9 (L5-G3): the SCEP service addresses among the addresses the user listed. Only a full http:// or https:// URL whose path is the
    SCEP service address counts; every other entry is the watch-list's alone and is not returned. An address with a user name or password
    is never kept (rule 7; the watch-list reports it). Returns { Address; Url; Host; Scheme; Port; Valid; Reason } per address
    (deduplicated by scheme, host and port); an address that cannot name a host has Valid false and the reason.
    #>
    [CmdletBinding()]
    param([AllowNull()][AllowEmptyCollection()][string[]]$Address = @())
    $out = New-Object System.Collections.ArrayList
    $seen = @{}
    foreach ($a in @(@($Address) | Where-Object { $null -ne $_ } | ForEach-Object { ([string]$_) -split ',' } | ForEach-Object { $_.Trim() } | Where-Object { $_ })) {
        if ($a -notmatch '^(?i)https?://') { continue }
        $u = $null
        if (-not [System.Uri]::TryCreate($a, [System.UriKind]::Absolute, [ref]$u) -or $u.UserInfo) { continue }
        if (-not (Test-MspkiNdesUrl $a)) { continue }
        $o = [ordered]@{ Address = $a; Url = ''; Host = ''; Scheme = $u.Scheme.ToLowerInvariant(); Port = [int]$u.Port; Valid = $false; Reason = '' }
        $h = ConvertTo-MspkiHostName ([string]$u.Host)
        if (-not (Test-MspkiNdesServiceUrl $a)) { $o.Reason = 'only the SCEP service address itself (the path that answers GetCACaps and GetCACert) can name an NDES host' }
        elseif ($h -match '^\d{1,3}(\.\d{1,3}){3}$' -or $h -notmatch '^[a-z0-9]([a-z0-9.-]*[a-z0-9])?$') { $o.Reason = 'the address names no DNS host name, so it cannot be matched with an NDES host and its computer object in AD' }
        $key = $(if ($o.Reason) { 'bad|' + $a.ToLowerInvariant() } else { '{0}|{1}|{2}' -f $o.Scheme, $h, $o.Port })
        if ($seen.ContainsKey($key)) { continue }
        $seen[$key] = $true
        if (-not $o.Reason) {
            $o.Host = $h
            $o.Url = Get-MspkiNdesBaseUrl -HostName $h -Scheme $o.Scheme -Port $o.Port
            $o.Valid = $true
        }
        [void]$out.Add([pscustomobject]$o)
    }
    # Unrolled on purpose: callers wrap the result in @().
    return $out.ToArray()
}

function Test-MspkiNdesListedReference {
    <#
    .SYNOPSIS
    FIX-9 (L5-G3): decides from what this live run read whether an address the user listed names a probable NDES host. Pure. Steps:
    (a) the listed host resolved in DNS; (b) at the listed address GetCACaps answered with a SCEP capability list and GetCACert with CA
    certificates, one of which is the certificate of an Enterprise CA this run found (AD Enrollment Services); (c) the listed host is the
    probable NDES host by DNS name and AD holds a computer object for it. Returns { Url; Address; Host; Confirmed; Step ('a', 'b', 'c',
    or '' when confirmed); Reason; Evidence }.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]$Listed,
        [AllowEmptyString()][string]$ProbableHost = '',
        [AllowNull()]$Dns,
        [AllowNull()]$Probe,
        [AllowNull()][AllowEmptyCollection()][string[]]$EnterpriseCaThumbprints = @(),
        [AllowNull()]$ComputerAccount,
        [DateTime]$Now = (Get-MspkiUtcNow)
    )
    $ev = New-Object System.Collections.ArrayList
    [void]$ev.Add(('Address you listed: {0} (checked as the SCEP service address {1})' -f $Listed.Address, $Listed.Url))
    $res = [ordered]@{ Url = [string]$Listed.Url; Address = [string]$Listed.Address; Host = [string]$Listed.Host; Confirmed = $false; Step = ''; Reason = ''; Evidence = $ev }
    $fail = {
        param([string]$s, [string]$why)
        $res.Step = $s; $res.Reason = $why
        [void]$ev.Add(('Step ({0}) failed: {1}' -f $s, $why))
        [pscustomobject]$res
    }
    $answer = {
        param($x)
        if ($null -eq $x) { return 'nothing' }
        $t = 'HTTP {0}' -f $x.HttpStatus
        if ([int]$x.HttpStatus -le 0 -and $x.Code) { $t = [string]$x.Code }
        if (Get-MspkiHttpDriverUnavailable -Http $x) { $t += ' from the HTTP driver of Windows (the IIS application pool behind the address is not running)' }
        return $t
    }
    $h = ConvertTo-MspkiHostName ([string]$Listed.Host)
    $p = ConvertTo-MspkiHostName $ProbableHost
    if (-not $p -or $h -ne $p) {
        return (& $fail 'c' ('the listed host {0} is not a probable NDES host of this run{1}; nothing was sent to it for NDES' -f $h, $(if ($p) { ' (the probable host is {0})' -f $p } else { '' })))
    }
    # (a)
    if ($null -eq $Dns) { return (& $fail 'a' ('{0} was not looked up in DNS' -f $h)) }
    if ([string]$Dns.Status -ne 'Pass') { return (& $fail 'a' ('{0} did not resolve in DNS ({1}{2})' -f $h, [string]$Dns.StatusCode, $(if ([string]$Dns.Error) { ': ' + [string]$Dns.Error } else { '' }))) }
    [void]$ev.Add(('Step (a) held: {0} resolves to {1}' -f $h, (@($Dns.Addresses) -join ', ')))
    # (b)
    $caps = $null; $cc = $null
    if ($null -ne $Probe) { $caps = $Probe.GetCACaps; $cc = $Probe.GetCACert }
    if ($null -eq $caps -or [int]$caps.HttpStatus -ne 200) { return (& $fail 'b' ('GetCACaps at the listed address answered {0}, not a SCEP capability list' -f (& $answer $caps))) }
    $c = ConvertFrom-MspkiNdesCapabilities -Bytes $caps.Bytes
    if (-not $c.Known) { return (& $fail 'b' 'GetCACaps at the listed address answered HTTP 200, but not with a SCEP capability list') }
    if ($null -eq $cc -or [int]$cc.HttpStatus -ne 200) { return (& $fail 'b' ('GetCACert at the listed address answered {0}, not with CA certificates' -f (& $answer $cc))) }
    $certs = @(ConvertFrom-MspkiNdesCaCertificate -Bytes $cc.Bytes -Now $Now | ForEach-Object { $_ })
    $caCerts = @($certs | Where-Object { $null -ne $_ -and $_.Role -eq 'CA' })
    if ($caCerts.Count -eq 0) { return (& $fail 'b' ('GetCACert at the listed address answered HTTP 200, but with no CA certificate ({0} certificate(s) in the answer)' -f $certs.Count)) }
    $known = @(@($EnterpriseCaThumbprints) | Where-Object { $_ } | ForEach-Object { ([string]$_).ToUpperInvariant() -replace '\s', '' })
    if ($known.Count -eq 0) { return (& $fail 'b' ('GetCACert returned {0} CA certificate(s), but this run found no Enterprise CA certificate in AD to compare them with' -f $caCerts.Count)) }
    $match = @($caCerts | Where-Object { $known -contains ([string]$_.Thumbprint).ToUpperInvariant() })
    if ($match.Count -eq 0) {
        return (& $fail 'b' ('none of the {0} CA certificate(s) GetCACert returned ({1}) is the certificate of an Enterprise CA this run found in AD (Enrollment Services)' -f $caCerts.Count, (@($caCerts | ForEach-Object { $_.Subject }) -join '; ')))
    }
    [void]$ev.Add(('Step (b) held: GetCACaps answered with SCEP capabilities ({0}), and GetCACert returned the certificate of the Enterprise CA {1} [{2}], found in AD in this run' -f ($c.Lines -join ', '), $match[0].Subject, $match[0].Thumbprint))
    # (c)
    if ($null -eq $ComputerAccount) { return (& $fail 'c' ('AD was not searched for a computer object of {0}' -f $h)) }
    if ([string]$ComputerAccount.State -ne 'AccountExists') {
        return (& $fail 'c' ('{0} is the probable NDES host by DNS name, but no computer object for it was found in AD: {1}' -f $h, [string]$ComputerAccount.Detail))
    }
    [void]$ev.Add(('Step (c) held: {0} is the probable NDES host by DNS name, and {1}' -f $h, [string]$ComputerAccount.Detail))
    $res.Confirmed = $true
    return [pscustomobject]$res
}

function Invoke-MspkiNdesListedReferenceCheck {
    <#
    .SYNOPSIS
    FIX-9 (L5-G3): the reads behind Test-MspkiNdesListedReference for one listed SCEP address of a probable NDES host: one DNS lookup,
    GetCACaps and GetCACert at exactly the listed scheme and port (the same two anonymous GETs as every NDES probe; never the admin page),
    and one global catalog search for the host's computer object. A failed step stops the reads after it. A normal domain user can make
    every one of these reads.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Listed, [AllowEmptyString()][string]$ProbableHost = '', [AllowNull()]$Inventory, [int]$TimeoutSeconds = 5, [DateTime]$Now = (Get-MspkiUtcNow))
    $ms = $TimeoutSeconds * 1000
    $thumbs = @()
    $server = ''
    if ($null -ne $Inventory) {
        $thumbs = @(@($Inventory.EnterpriseCAs) | Where-Object { $null -ne $_ -and $null -ne $_.PSObject.Properties['CertificateThumbprints'] } | ForEach-Object { @($_.CertificateThumbprints) } | Where-Object { $_ } | ForEach-Object { [string]$_ })
        if ($null -ne $Inventory.PSObject.Properties['AdContext'] -and $null -ne $Inventory.AdContext) { $server = [string]$Inventory.AdContext.DomainController }
    }
    $dns = $null; $probe = $null; $acct = $null
    if ((ConvertTo-MspkiHostName ([string]$Listed.Host)) -eq (ConvertTo-MspkiHostName $ProbableHost)) {
        $dns = Resolve-MspkiDnsName -HostName ([string]$Listed.Host) -TimeoutMs $ms
        if ([string]$dns.Status -eq 'Pass') {
            $probe = Invoke-MspkiNdesProbe -HostName ([string]$Listed.Host) -Scheme ([string]$Listed.Scheme) -Port ([int]$Listed.Port) -TimeoutMs $ms
            if ($null -ne $probe -and [int]$probe.GetCACaps.HttpStatus -eq 200 -and [int]$probe.GetCACert.HttpStatus -eq 200) {
                $acct = Get-MspkiHostComputerAccount -HostName $ProbableHost -Server $server -TimeoutSeconds ([Math]::Max(5, $TimeoutSeconds * 2))
            }
        }
    }
    $r = Test-MspkiNdesListedReference -Listed $Listed -ProbableHost $ProbableHost -Dns $dns -Probe $probe -EnterpriseCaThumbprints $thumbs -ComputerAccount $acct -Now $Now
    Write-MspkiLog -Message ('Listed SCEP address {0}: {1}' -f $r.Url, $(if ($r.Confirmed) { 'confirmed the NDES host' } else { 'step ({0}) failed: {1}' -f $r.Step, $r.Reason }))
    return $r
}

function Add-MspkiNdesListedNote {
    <#
    .SYNOPSIS
    FIX-9 (L5-G3): says on the NDES host's own finding what the listed address proved: "Confirmed through an address you listed", or the
    step that failed and that the host stays probable. Adds the steps to the evidence and the user's list to the sources. Changes the
    finding in place.
    #>
    [CmdletBinding()]
    param([AllowEmptyCollection()][object[]]$Findings = @(), [Parameter(Mandatory = $true)][object[]]$Check)
    $f = @($Findings | Where-Object { $null -ne $_ -and [string]$_.Category -eq 'NDES' }) | Select-Object -First 1
    if ($null -eq $f) { return }
    # FIX-12 (D43): every address listed for the host, in the order checked; one that confirmed the host is enough.
    $checks = @($Check | Where-Object { $null -ne $_ })
    if ($checks.Count -eq 0) { return }
    $m = ([string]$f.Message).TrimEnd()
    $ok = @($checks | Where-Object { [bool]$_.Confirmed }) | Select-Object -First 1
    $failed = @($checks | Where-Object { -not [bool]$_.Confirmed -and -not ($null -ne $_.PSObject.Properties['Skipped'] -and [bool]$_.Skipped) })
    if ($null -ne $ok) { $f.Message = ('{0} Confirmed through an address you listed ({1}).' -f $m, $ok.Url) }
    elseif ($failed.Count -eq 1) { $f.Message = ('{0} An address you listed ({1}) did not confirm this host as the NDES server it names: step ({2}) failed: {3}. The host stays probable.' -f $m, $failed[0].Url, $failed[0].Step, $failed[0].Reason) }
    else { $f.Message = ('{0} None of the {1} addresses you listed for this host confirmed it as the NDES server they name: {2}. The host stays probable.' -f $m, $failed.Count, (($failed | ForEach-Object { '{0}: step ({1}) failed: {2}' -f $_.Url, $_.Step, $_.Reason }) -join '; ')) }
    $f.Evidence = @(@($f.Evidence) + @($checks | ForEach-Object { @($_.Evidence) }))
    if (@($f.Sources) -notcontains 'User:WatchAddress') { $f.Sources = @(@($f.Sources) + 'User:WatchAddress') }
}

function Invoke-MspkiNdesAnalysis {
    <#
    .SYNOPSIS
    Finds NDES candidate hosts (CA database evidence and referenced SCEP URLs), registers them as leads, probes each
    with the allowed anonymous requests and classifies them.

    .OUTPUTS
    { Findings, Hosts } where Hosts lists { Host, Classification, Confirmed } for the Intune connector step.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]$Discovery,
        [int]$TimeoutSeconds = 5,
        [switch]$SkipNetwork,
        [switch]$IncludeAdminProbe,
        # FIX-9 (L5-G3): the addresses the user listed (-WatchAddress); only full SCEP service addresses are used here.
        [AllowNull()][AllowEmptyCollection()][string[]]$ListedAddress = @()
    )
    $findings = New-Object System.Collections.ArrayList
    $hosts = New-Object System.Collections.ArrayList
    $inv = $Discovery.Inventory
    $ctx = $inv.AdContext
    $info = @{}

    # 1. URLs that point at a SCEP path (certificates, policy, AD): ReferencedEndpoint. Probed on exactly that scheme and port.
    foreach ($l in @(Get-MspkiLead | Where-Object { $_.Kind -ne 'NDES' -and (@($_.Variants) | Where-Object { Test-MspkiNdesUrl $_ }) })) {
        foreach ($v in @($l.Variants | Where-Object { Test-MspkiNdesUrl $_ })) {
            $n = ConvertTo-MspkiNormalizedUrl -Url $v
            if (-not $n.Valid -or $n.UrlType -ne 'Http') { continue }
            $nl = $null
            try { $nl = Add-MspkiLead -Url (Get-MspkiNdesBaseUrl -HostName $n.Host -Scheme $n.Scheme -Port $n.Port) -Kind 'NDES' -Source (@($l.Sources)[0]) -Origin ('SCEP URL {0} referenced by lead {1} ({2})' -f $v, $l.Id, $l.Kind) -RelatedCA (@($l.RelatedCAs) -join ', ') -Trust $l.Trust }
            catch { Write-MspkiLog -Level Warning -Message ('SCEP URL ignored: {0}' -f $_.Exception.Message); continue }
            if ($null -eq $nl) { continue }
            if (-not $info.ContainsKey($nl.Host)) { $info[$nl.Host] = @{ Origin = 'Referenced'; Lines = (New-Object System.Collections.ArrayList); Sources = (New-Object System.Collections.ArrayList); RelatedCAs = (New-Object System.Collections.ArrayList) } }
            $i = $info[$nl.Host]; $i.Origin = 'Referenced'
            [void]$i.Lines.Add(('Referenced URL: {0} (source: {1})' -f $v, (@($l.Sources) -join ', ')))
            foreach ($s in @($l.Sources)) { if (-not $i.Sources.Contains($s)) { [void]$i.Sources.Add($s) } }
        }
    }

    # 2. CA database evidence
    # FIX-9 (L5-G3): NDES candidates whose name did not resolve in this run (a listed address on one of them fails at step (a)).
    $unresolved = @{}
    $domainMap = @{}
    $forestDomains = @()
    if ($null -ne $ctx) { $forestDomains = @($ctx.ForestDomains) }
    $caRead = 0; $rowsTotal = 0
    $candidates = New-Object System.Collections.ArrayList
    $evidenceCas = @($inv.EnterpriseCAs | Where-Object { $_ -and $_.Config })
    if ($evidenceCas.Count -gt 0 -and -not $SkipNetwork -and $null -ne $ctx -and $ctx.Ready) { $domainMap = Get-MspkiNetBiosDomainMap -Context $ctx -TimeoutSeconds $TimeoutSeconds }
    foreach ($ca in $evidenceCas) {
        $ev = Get-MspkiNdesCaEvidence -CA $ca -Inventory $inv -TimeoutSeconds $TimeoutSeconds -SkipNetwork:$SkipNetwork
        foreach ($f in $ev.Findings) { [void]$findings.Add($f) }
        if ($ev.Read) { $caRead++; $rowsTotal += @($ev.Rows).Count }
        $found = Get-MspkiNdesHostCandidate -Rows $ev.Rows -CaName $ca.Name -DomainMap $domainMap -ForestDomains $forestDomains
        foreach ($c in $found) { [void]$candidates.Add($c) }
    }
    $merged = @{}
    foreach ($c in $candidates) {
        $k = $c.ShortName.ToLowerInvariant()
        if (-not $merged.ContainsKey($k)) { $merged[$k] = $c } else { foreach ($ca in $c.CAs) { if (-not $merged[$k].CAs.Contains($ca)) { [void]$merged[$k].CAs.Add($ca) } }; $merged[$k].Rows += $c.Rows }
    }
    foreach ($c in ($merged.Values | Sort-Object ShortName)) {
        $lines = @(('CA database: {0} issued certificate(s) from {1} (latest valid until {2}) on {3}' -f $c.Rows, ($c.Templates -join ', '), $c.LatestNotAfter, ($c.CAs -join ', ')))
        $lines += @($c.Signals | ForEach-Object { 'Signal: {0}' -f $_ })
        $lines += ('Requester(s): {0}' -f ($c.Requesters -join ', '))
        $src = @(@($c.CAs | ForEach-Object { 'CA:{0}:NdesTemplates' -f $_ }) + 'CA:CertificateAuthority.View')
        if (-not $c.Fqdn) {
            $lines += 'No DNS name could be built for this host (the requester''s domain is not known from AD), so nothing was sent to it.'
            [void]$findings.Add((New-MspkiFinding -Stage 'Discovery' -Category 'NDES' -Role 'NDESEndpoint' -Target $c.ShortName -RelatedCA ($c.CAs -join ', ') -Status 'Information' -StatusCode 'NOT_DISCOVERED' `
                -Confidence 'Inferred' -Sources $src -Scope 'Unknown' -Layers @{ DiscoveryStatus = 'Pass' } `
                -Message ('NDES host candidate {0} (UnconfirmedCandidate): the CA issued NDES-template certificates to it, but no DNS name could be built.' -f $c.ShortName) `
                -Evidence (@('Classification: UnconfirmedCandidate') + $lines) -Notes 'Only hosts that resolve in DNS are probed.'))
            [void]$hosts.Add([pscustomobject]@{ Host = $c.ShortName; Classification = 'UnconfirmedCandidate'; Confirmed = $false })
            continue
        }
        $lines += ('Host name built from {0}: {1} (a constructed name; it is checked in DNS before anything is sent)' -f $c.DomainSource, $c.Fqdn)
        $dns = $null
        if (-not $SkipNetwork) { $dns = Resolve-MspkiDnsName -HostName $c.Fqdn -TimeoutMs ($TimeoutSeconds * 1000) }
        if ($null -ne $dns -and $dns.Status -ne 'Pass') {
            $lines += ('DNS: {0} {1}' -f $dns.Status, $dns.Error)
            $unresolved[(ConvertTo-MspkiHostName $c.Fqdn)] = $dns
            [void]$findings.Add((New-MspkiFinding -Stage 'Discovery' -Category 'NDES' -Role 'NDESEndpoint' -Target $c.Fqdn -RelatedCA ($c.CAs -join ', ') -Status 'Information' -StatusCode $dns.StatusCode `
                -Confidence 'Inferred' -Sources $src -Scope 'Unknown' -Layers @{ DiscoveryStatus = 'Pass'; DnsStatus = $dns.Status } `
                -Message ('NDES host candidate {0} (UnconfirmedCandidate): the CA issued NDES-template certificates to it, but the name does not resolve. Nothing was sent.' -f $c.Fqdn) `
                -Evidence (@('Classification: UnconfirmedCandidate') + $lines) `
                -Notes 'The server may have been retired or renamed. This is a candidate only.'))
            [void]$hosts.Add([pscustomobject]@{ Host = $c.Fqdn; Classification = 'UnconfirmedCandidate'; Confirmed = $false })
            continue
        }
        # Resolves (or not tested with -SkipNetwork): register both variants of the SCEP URL as one NDES lead.
        $u1 = Get-MspkiNdesBaseUrl -HostName $c.Fqdn -Scheme https
        $u2 = Get-MspkiNdesBaseUrl -HostName $c.Fqdn -Scheme http
        $nl = Add-MspkiLead -Url $u1 -Kind 'NDES' -Source $src[0] -Origin ('NDES template evidence in the CA database of {0}' -f ($c.CAs -join ', ')) -RelatedCA ($c.CAs -join ', ') -Confidence 'Inferred' -Trust 'Authoritative'
        $null = Add-MspkiLead -Url $u2 -Kind 'NDES' -Source $src[0] -Origin ('NDES template evidence in the CA database of {0}' -f ($c.CAs -join ', ')) -RelatedCA ($c.CAs -join ', ') -Confidence 'Inferred' -Trust 'Authoritative'
        if ($null -eq $nl) { continue }
        if (-not $info.ContainsKey($nl.Host)) { $info[$nl.Host] = @{ Origin = 'Probable'; Lines = (New-Object System.Collections.ArrayList); Sources = (New-Object System.Collections.ArrayList); RelatedCAs = (New-Object System.Collections.ArrayList) } }
        $i = $info[$nl.Host]
        if ($i.Origin -ne 'Referenced') { $i.Origin = 'Probable' }
        foreach ($l in $lines) { [void]$i.Lines.Add($l) }
        foreach ($s in $src) { if (-not $i.Sources.Contains($s)) { [void]$i.Sources.Add($s) } }
        foreach ($ca in $c.CAs) { if (-not $i.RelatedCAs.Contains($ca)) { [void]$i.RelatedCAs.Add($ca) } }
    }

    # 2b. Template permissions (works without the CA database view): who may enroll for NDES RA certificates, and which hosts those
    # accounts name (dNSHostName, HTTP/ SPNs). Targeted reads by SID only.
    $ta = $null
    if ($null -ne $ctx -and $ctx.Ready -and @($inv.Templates).Count -gt 0) {
        try { $ta = Find-MspkiNdesTemplateAccountHost -Inventory $inv -TimeoutSeconds $TimeoutSeconds }
        catch { Write-MspkiLog -Level Warning -Message ('NDES template permission route stopped: {0}' -f $_.Exception.Message) }
    }
    if ($null -ne $ta) {
        foreach ($f in (Get-MspkiNdesTemplateAccessFinding -Result $ta)) { [void]$findings.Add($f) }
        # FIX-6 (AUDIT-6B ruling G1-2): member computers of a group that were named but not contacted, each with the reason.
        $nc = @($(if ($null -ne $ta.PSObject.Properties['NotContacted']) { $ta.NotContacted } else { @() }) | Where-Object { $null -ne $_ })
        if ($nc.Count -gt 0) {
            $ncLines = @($nc | ForEach-Object { '{0} ({1}, member of the group {2}): {3}' -f $_.Host, $_.Member, $_.Group, $_.Why })
            Add-MspkiRunLimit -Text ('NDES candidates named only by group membership were not contacted: {0}.' -f (($nc | ForEach-Object { $_.Host }) -join ', '))
            [void]$findings.Add((New-MspkiFinding -Stage 'Discovery' -Category 'NDES' -Role 'NDESEndpoint' -Target 'NDES RA templates' -Status 'Information' -StatusCode 'NOT_APPLICABLE' `
                -Confidence 'Confirmed' -Sources @('AD:CertificateTemplates:nTSecurityDescriptor', 'AD:Account:member') -Scope 'Local' -Layers @{ DiscoveryStatus = 'Pass' } `
                -Message ('{0} computer(s) that may enroll for NDES RA certificates through a group were not contacted: a group right alone does not prove a PKI host, and at most five member computers are asked per run.' -f $nc.Count) `
                -Evidence $ncLines -Notes 'Only member computers whose computer object carries an HTTP service name are asked (two anonymous SCEP requests), at most five per run.'))
        }
        try { Add-MspkiNdesTemplateAccessToGraph -Result $ta }
        catch { Write-MspkiLog -Level Warning -Message ('NDES template accounts not written to the graph: {0}' -f $_.Exception.Message) }
        foreach ($h in @($ta.Hosts)) {
            $tLines = @(('Enroll on the NDES RA template(s) {0} is held by {1}' -f (@($h.Templates) -join ', '), (@($h.Principals) -join ', ')))
            $tLines += @($h.How | ForEach-Object { 'Host found from: {0}' -f $_ })
            # FIX-2 B4 (N1-17): say when the RA template that names this host is no longer published (expected, but missing).
            $unpubT = @(@($ta.Templates | Where-Object { -not $_.Published } | ForEach-Object { [string]$_.Name }) | Where-Object { @($h.Templates) -contains $_ })
            if ($unpubT.Count -gt 0) { $tLines += ('Expected but missing: the RA template(s) {0} that name this host are published on no CA now, so this NDES server cannot renew its RA certificates.' -f ($unpubT -join ', ')) }
            $src = @('AD:CertificateTemplates:nTSecurityDescriptor', 'AD:Account:servicePrincipalName/dNSHostName')
            $dns = $null
            if (-not $SkipNetwork) { $dns = Resolve-MspkiDnsName -HostName $h.Host -TimeoutMs ($TimeoutSeconds * 1000) }
            if ($null -ne $dns -and $dns.Status -ne 'Pass') {
                $tLines += ('DNS: {0} {1}' -f $dns.Status, $dns.Error)
                $unresolved[(ConvertTo-MspkiHostName $h.Host)] = $dns
                if ($info.ContainsKey($h.Host)) { continue }
                [void]$findings.Add((New-MspkiFinding -Stage 'Discovery' -Category 'NDES' -Role 'NDESEndpoint' -Target $h.Host -Status 'Information' -StatusCode $dns.StatusCode `
                    -Confidence 'Inferred' -Sources $src -Scope 'Unknown' -Layers @{ DiscoveryStatus = 'Pass'; DnsStatus = $dns.Status } `
                    -Message ('NDES host candidate {0} (UnconfirmedCandidate): an account that may enroll for NDES RA certificates names it, but the name does not resolve. Nothing was sent.' -f $h.Host) `
                    -Evidence (@('Classification: UnconfirmedCandidate') + $tLines) -Notes 'The server may have been retired or renamed, or the SPN is left over. This is a candidate only.'))
                [void]$hosts.Add([pscustomobject]@{ Host = $h.Host; Classification = 'UnconfirmedCandidate'; Confirmed = $false })
                continue
            }
            if ($h.Constructed) { $tLines += 'The host name was completed from a short SPN; it resolves in DNS.' }
            $nl = Add-MspkiLead -Url (Get-MspkiNdesBaseUrl -HostName $h.Host -Scheme https) -Kind 'NDES' -Source $src[0] -Origin ('NDES RA template permissions: {0}' -f (@($h.Principals) -join ', ')) -Confidence 'Inferred' -Trust 'Authoritative'
            $null = Add-MspkiLead -Url (Get-MspkiNdesBaseUrl -HostName $h.Host -Scheme http) -Kind 'NDES' -Source $src[0] -Origin ('NDES RA template permissions: {0}' -f (@($h.Principals) -join ', ')) -Confidence 'Inferred' -Trust 'Authoritative'
            $key = $(if ($null -ne $nl) { $nl.Host } else { ConvertTo-MspkiHostName $h.Host })
            if (-not $info.ContainsKey($key)) { $info[$key] = @{ Origin = 'Probable'; Lines = (New-Object System.Collections.ArrayList); Sources = (New-Object System.Collections.ArrayList); RelatedCAs = (New-Object System.Collections.ArrayList) } }
            $i = $info[$key]
            if ($i.Origin -ne 'Referenced') { $i.Origin = 'Probable' }
            foreach ($l in $tLines) { [void]$i.Lines.Add($l) }
            foreach ($s in $src) { if (-not $i.Sources.Contains($s)) { [void]$i.Sources.Add($s) } }
            foreach ($ca in @($inv.EnterpriseCAs | Where-Object { $null -ne $_ -and @($_.Templates | Where-Object { @($h.Templates) -contains $_ }).Count -gt 0 } | ForEach-Object { $_.Name })) {
                if (-not $i.RelatedCAs.Contains($ca)) { [void]$i.RelatedCAs.Add($ca) }
            }
        }
    }

    # 2d. FIX-9 (L5-G3): a SCEP service address the user listed may name a PROBABLE NDES host (steps (a) to (c), Test-MspkiNdesListedReference).
    # It never adds a host: an address on any other host is reported and nothing is sent to that host for NDES.
    # FIX-12 (owner decision D43, VERIFY-2 V2-08): every address listed for a host is checked, in the order listed, until one passes (a), (b)
    # and (c); the host is confirmed if any one does. The checks of a host are kept as a list; once one confirms it, nothing more is sent.
    $listedChecks = @{}
    $listedConfirmed = @{}
    foreach ($t in @(ConvertTo-MspkiNdesListedAddress -Address $ListedAddress)) {
        $common = @{ Stage = 'Probe'; Category = 'NDES'; Role = 'NDESEndpoint'; Status = 'Information'; StatusCode = 'NOT_APPLICABLE'; Confidence = 'Confirmed'; Sources = @('User:WatchAddress'); Scope = 'Unknown'; Layers = @{ DiscoveryStatus = 'Pass' } }
        if (-not $t.Valid) {
            [void]$findings.Add((New-MspkiFinding @common -Target ('Listed address {0}' -f $t.Address) -Message ('The address you listed, {0}, was not used to look for NDES: {1}.' -f $t.Address, $t.Reason)))
            continue
        }
        $pi = $info[$t.Host]
        if ($null -eq $pi -and $unresolved.ContainsKey($t.Host)) {
            $ud = $unresolved[$t.Host]
            [void]$findings.Add((New-MspkiFinding @common -Target $t.Host -Endpoint $t.Url `
                -Message ('The address you listed, {0}, did not confirm {1} as an NDES server: step (a) failed: the name did not resolve in DNS in this run ({2}). The host stays an unconfirmed candidate and nothing was sent to it.' -f $t.Url, $t.Host, [string]$ud.StatusCode)))
            continue
        }
        if ($listedConfirmed.ContainsKey($t.Host)) {
            [void]$listedChecks[$t.Host].Add([pscustomobject]@{ Url = $t.Url; Address = $t.Address; Host = $t.Host; Confirmed = $false; Skipped = $true; Step = ''; Reason = 'not needed'
                Evidence = @(('Address you listed: {0} (not checked: {1} was already confirmed through {2})' -f $t.Address, $t.Host, [string]$listedConfirmed[$t.Host])) })
            continue
        }
        if ($null -ne $pi -and [string]$pi.Origin -eq 'Referenced') {
            [void]$findings.Add((New-MspkiFinding @common -Target $t.Host -Endpoint $t.Url -Message ('The address you listed, {0}, was not needed: AD, a certificate or policy already names {1} as an NDES address.' -f $t.Url, $t.Host)))
            continue
        }
        if ($null -eq $pi -or [string]$pi.Origin -ne 'Probable') {
            [void]$findings.Add((New-MspkiFinding @common -Target $t.Host -Endpoint $t.Url `
                -Message ('The address you listed, {0}, does not name an NDES host in this run: step (c) failed: {1} is not a probable NDES host (no NDES certificate, account or CA database entry names it). Nothing was sent to it for NDES.' -f $t.Url, $t.Host) `
                -Notes 'A listed address can only confirm a host that the run''s own NDES evidence already names; it never adds a host to the run.'))
            continue
        }
        if (-not $listedChecks.ContainsKey($t.Host)) { $listedChecks[$t.Host] = New-Object System.Collections.ArrayList }
        if ($SkipNetwork) {
            [void]$listedChecks[$t.Host].Add([pscustomobject]@{ Url = $t.Url; Address = $t.Address; Host = $t.Host; Confirmed = $false; Step = 'a'; Reason = 'the run was started with -SkipNetwork, so nothing was looked up or contacted'; Evidence = @(('Address you listed: {0} (not checked: -SkipNetwork)' -f $t.Address)) })
            continue
        }
        $chk = Invoke-MspkiNdesListedReferenceCheck -Listed $t -ProbableHost $t.Host -Inventory $inv -TimeoutSeconds $TimeoutSeconds
        [void]$listedChecks[$t.Host].Add($chk)
        if ($chk.Confirmed) {
            $listedConfirmed[$t.Host] = [string]$t.Url
            $pi.Origin = 'Referenced'
            [void]$pi.Lines.Add(('Confirmed through an address you listed: {0} (steps (a), (b) and (c) held in this run)' -f $t.Url))
            if (-not $pi.Sources.Contains('User:WatchAddress')) { [void]$pi.Sources.Add('User:WatchAddress') }
        }
    }

    # 2c. FIX-6 (AUDIT-6B ruling G1-6): the standard SCEP path on each Enterprise CA host (proven PKI by the Enrollment Services object,
    # rule 4), with the two anonymous requests only: never the admin page, even with -IncludeNdesAdminProbe. Not with -SkipNetwork. A host
    # that is already an NDES lead keeps its own evidence. Silence is one Information line, not a candidate.
    if (-not $SkipNetwork) {
        foreach ($eca in @($inv.EnterpriseCAs | Where-Object { $null -ne $_ -and [string]$_.DnsHostName })) {
            $caHostName = ConvertTo-MspkiHostName ([string]$eca.DnsHostName)
            if ($info.ContainsKey($caHostName) -or @(Get-MspkiLead -Kind 'NDES' | Where-Object { $_.Host -eq $caHostName }).Count -gt 0) { continue }
            $origin = 'Standard SCEP path on the Enterprise CA host of {0} (Enrollment Services in AD)' -f $eca.Name
            $nl = Add-MspkiLead -Url (Get-MspkiNdesBaseUrl -HostName $caHostName -Scheme https) -Kind 'NDES' -Source 'AD:EnrollmentServices' -Origin $origin -RelatedCA ([string]$eca.Name) -Confidence 'Inferred' -Trust 'Authoritative'
            $null = Add-MspkiLead -Url (Get-MspkiNdesBaseUrl -HostName $caHostName -Scheme http) -Kind 'NDES' -Source 'AD:EnrollmentServices' -Origin $origin -RelatedCA ([string]$eca.Name) -Confidence 'Inferred' -Trust 'Authoritative'
            if ($null -eq $nl) { continue }
            $info[$nl.Host] = @{ Origin = 'CaHost'; Lines = (New-Object System.Collections.ArrayList); Sources = (New-Object System.Collections.ArrayList); RelatedCAs = (New-Object System.Collections.ArrayList) }
            [void]$info[$nl.Host].Lines.Add(('Asked because it is the host of the Enterprise CA {0} (proven PKI host): the standard SCEP path only, with the two anonymous requests.' -f $eca.Name))
            [void]$info[$nl.Host].Sources.Add('AD:EnrollmentServices'); [void]$info[$nl.Host].RelatedCAs.Add([string]$eca.Name)
        }
    }

    # 3. Probe every NDES lead (and only those).
    foreach ($lead in @(Get-MspkiLead -Kind 'NDES')) {
        $i = $info[$lead.Host]
        if ($null -eq $i) { $i = @{ Origin = 'Referenced'; Lines = @(); Sources = @($lead.Sources); RelatedCAs = @($lead.RelatedCAs) } }
        $infoObj = [pscustomobject]@{ Origin = $i.Origin; Lines = @($i.Lines); Sources = @($i.Sources); RelatedCAs = @($i.RelatedCAs) }
        if (@($infoObj.Sources).Count -eq 0) { $infoObj.Sources = @($lead.Sources) }
        $onCa = ($i.Origin -eq 'CaHost')
        $r = Test-MspkiNdesHost -Lead $lead -Info $infoObj -TimeoutSeconds $TimeoutSeconds -SkipNetwork:$SkipNetwork -IncludeAdminProbe:($IncludeAdminProbe -and -not $onCa)
        if ($onCa -and -not $r.Confirmed) {
            # No NDES on this CA host: one line, so the run says where it looked; not a candidate and not a problem.
            $asked = @(@($r.Findings) | ForEach-Object { @($_.Evidence) } | Where-Object { $_ -match '^(GetCACaps|GetCACert|DNS|TCP|TLS|HTTP)' } | Select-Object -Unique)
            [void]$findings.Add((New-MspkiFinding -Stage 'Probe' -Category 'NDES' -Role 'NDESEndpoint' -Target $lead.Host -Endpoint $lead.Url -RelatedCA (@($infoObj.RelatedCAs) -join ', ') -Status 'Information' -StatusCode 'NOT_DISCOVERED' `
                -Confidence 'Confirmed' -Sources @($infoObj.Sources) -Scope $lead.Scope -Layers @{ DiscoveryStatus = 'Pass' } `
                -Message ('No NDES answers at the standard SCEP path on the CA host {0}: NDES is not installed there, or not at that path.' -f $lead.Host) `
                -Evidence (@($infoObj.Lines) + @($asked) + @('Only GetCACaps and GetCACert were sent (anonymous GET); the admin page is never asked on a CA host.'))))
            continue
        }
        if ($listedChecks.ContainsKey($lead.Host)) { Add-MspkiNdesListedNote -Findings @($r.Findings) -Check @($listedChecks[$lead.Host]) }
        foreach ($f in $r.Findings) { [void]$findings.Add($f) }
        [void]$hosts.Add([pscustomobject]@{ Host = $lead.Host; Classification = $r.Classification; Confirmed = $r.Confirmed })
        try { Add-MspkiNdesResultToGraph -Result $r -Lead $lead -Templates @($inv.Templates) }
        catch { Write-MspkiLog -Level Warning -Message ('NDES graph entry for {0} not written: {1}' -f $lead.Host, $_.Exception.Message) }
    }

    # 4. Nothing found: say why that is not proof.
    if ($hosts.Count -eq 0) {
        $pub = @()
        foreach ($ca in @($inv.EnterpriseCAs)) {
            foreach ($t in $script:MspkiNdesTemplateNames) {
                if (@($ca.Templates | Where-Object { $_ -ieq $t.Name }).Count -gt 0) { $pub += ('Template {0} ({1}) is published by {2}' -f $t.Name, $t.Display, $ca.Name) }
            }
        }
        $ev = @(('CAs whose database was read for NDES evidence: {0} of {1}' -f $caRead, $evidenceCas.Count), ('Issued certificates from the NDES templates visible to this account: {0}' -f $rowsTotal),
            'URLs found in certificates, policy or AD that point at a SCEP path: 0') + $pub
        $taRead = $false
        if ($null -ne $ta) {
            $taRead = (@($ta.Templates | Where-Object { -not $_.AclRead }).Count -eq 0) -and (@($ta.Principals | Where-Object { $_.Class -eq 'Candidate' -and $_.Lookup -ne 'Found' }).Count -eq 0)
            $ev += ('NDES RA templates: {0}; accounts that may enroll from them (besides default admins): {1}; host names found: {2}' -f @($ta.Templates).Count, @($ta.Principals | Where-Object { $_.Class -eq 'Candidate' }).Count, @($ta.Hosts).Count)
        }
        else { $ev += 'NDES RA template permissions: not read' }
        # "Nothing found" is only as strong as the reading behind it: when neither the CA databases nor every template permission could be
        # read it is not even a weak negative.
        $ndConf = 'Unknown'; if ($caRead -gt 0 -or $taRead) { $ndConf = 'Inferred' }
        [void]$findings.Add((New-MspkiFinding -Stage 'Analysis' -Category 'NDES' -Role 'NDESEndpoint' -Target 'NDES' -Status 'NotApplicable' -StatusCode 'NOT_DISCOVERED' -Confidence $ndConf `
            -Sources @('CA:CertificateAuthority.View', 'AD:EnrollmentServices:certificateTemplates') -Scope 'Local' -Layers @{ DiscoveryStatus = 'Pass' } `
            -Message 'Classification NotDiscovered: no NDES / SCEP server was found from the CA databases, the NDES RA template permissions or references.' -Evidence (@('Classification: NotDiscovered') + $ev) `
            -Notes 'NDES detection depends on read rights to the CA database, on the accounts that may enroll from the NDES RA templates naming a host (SPN or computer account), or on references existing. An account that is not a CA administrator or certificate manager sees only its own requests, so this does not prove that no NDES server exists.'))
    }
    return [pscustomobject]@{ Findings = @($findings); Hosts = @($hosts) }
}
