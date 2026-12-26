# Hierarchy health (ROADMAP D1), built on the entity graph: CA certificate generations, how AIA/CDP are published and in which order
# Windows tries them, NTAuth versus AIA, offline-root CRL lifetime, OCSP responders nobody points to, HTTPS that closes every
# handshake, and certificate names with no DNS record. Every finding says why it matters and what the owner can do.

$script:MspkiWeakSignatureOid = @{
    '1.2.840.113549.1.1.4' = 'md5RSA'; '1.2.840.113549.1.1.5' = 'sha1RSA'; '1.2.840.10045.4.1' = 'sha1ECDSA'; '1.2.840.10040.4.3' = 'sha1DSA'
}

function New-MspkiHierarchyFinding {
    # Analysis-stage finding with the entity ids it is about.
    param([hashtable]$P, [string[]]$EntityIds = @())
    $P['Stage'] = 'Analysis'
    if (-not $P.ContainsKey('Scope')) { $P['Scope'] = 'Local' }
    return (New-MspkiFinding @P -EntityIds $EntityIds)
}

function Get-MspkiShortName {
    param([string]$DistinguishedName)
    $m = [regex]::Match([string]$DistinguishedName, '(?i)CN=([^,]+)')
    if ($m.Success) { return $m.Groups[1].Value.Trim() }
    return [string]$DistinguishedName
}

function Test-MspkiPublicationProtocol {
    <#
    .SYNOPSIS
    Grades the AIA or CDP URLs one CA puts in what it issues: published only over LDAP is a design risk (Warning), any HTTP is Pass.
    .PARAMETER Urls
    The URLs in the order they appear. Only http(s) and ldap URLs count; file URLs are ignored (clients never use them).
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$IssuerName,
        [Parameter(Mandatory = $true)][ValidateSet('AIA', 'CDP')][string]$Kind,
        [AllowEmptyCollection()][string[]]$Urls = @(),
        [string[]]$Sources = @('Analysis:Hierarchy'),
        [string[]]$EntityIds = @(),
        # FIX-7 V1-19: the outcome per URL in this run (Get-MspkiRetrievalOutcome). When given, "clients outside the domain can fetch it"
        # is said only when an HTTP address returned the object in this run; otherwise the design is stated and the fetch is "not shown".
        [AllowNull()][hashtable]$UrlOutcome = $null,
        # The user asked for a run without network requests: nothing fetched is then a choice, not a check that could not be completed.
        [switch]$SkipNetwork,
        # LAB-7: where the URLs come from. 'CA': its own settings (what it writes into new certificates). 'Certificate': one certificate it issued,
        # and its settings were not read. 'OlderCertificate': one certificate it issued, while its settings already name an HTTP address.
        [ValidateSet('CA', 'Certificate', 'OlderCertificate')][string]$Basis = 'CA'
    )
    $ldap = @($Urls | Where-Object { $_ -match '^(?i)ldaps?://' })
    $http = @($Urls | Where-Object { $_ -match '^(?i)https?://' })
    if (($ldap.Count + $http.Count) -eq 0) { return $null }
    $what = $(if ($Kind -eq 'AIA') { 'CA certificate (AIA)' } else { 'CRL (CDP)' })
    $ev = @($Urls | ForEach-Object { 'URL: {0}' -f $_ })
    $p = @{ Category = $Kind; Role = $(if ($Kind -eq 'AIA') { 'AIAEndpoint' } else { 'CDPEndpoint' }); Target = $IssuerName; RelatedCA = $IssuerName
        Sources = $Sources; Confidence = 'Confirmed'; Evidence = $ev }
    if ($http.Count -gt 0 -and $null -ne $UrlOutcome) {
        $known = @{}
        foreach ($k in $UrlOutcome.Keys) { $known[(Get-MspkiRetrievalUrlKey -Url ([string]$k))] = [string]$UrlOutcome[$k] }
        $states = @($http | ForEach-Object { $key = Get-MspkiRetrievalUrlKey -Url $_; if ($known.ContainsKey($key)) { $known[$key] } else { 'NotTested' } })
        if (@($states | Where-Object { $_ -eq 'Usable' }).Count -eq 0) {
            $failedN = @($states | Where-Object { $_ -eq 'Failed' }).Count
            $why = $(if ($failedN -gt 0) { 'no HTTP address returned a usable one from here (see the retrieval-order finding)' } else { 'no HTTP address was fetched in this run' })
            $p.Confidence = 'Referenced'
            $p.Evidence = [string[]](@($ev) + @(for ($i = 0; $i -lt $http.Count; $i++) { 'In this run: {0} -> {1}' -f $http[$i], $states[$i] }))
            # Asked and failed is not "not tested": the run is complete, and the address has its own finding.
            $p += @{ Status = 'Information'; StatusCode = $(if ($failedN -gt 0) { 'RETRIEVAL_FAIL' } elseif ($SkipNetwork) { 'NOT_APPLICABLE' } else { 'NOT_TESTED' })
                Message = ('{0} publishes its {1} over HTTP ({2} of {3} URLs), but {4}, so this run does not show that clients outside the domain can fetch it.' -f $IssuerName, $what, $http.Count, ($ldap.Count + $http.Count), $why)
                Notes = 'The design is read from the addresses; whether the file is really there is shown only by fetching it. When the CA itself is down, its published HTTP CRL is what clients depend on until the CRL''s next update passes.' }
            return (New-MspkiHierarchyFinding -P $p -EntityIds $EntityIds)
        }
    }
    if ($http.Count -gt 0) {
        $p += @{ Status = 'Pass'; StatusCode = 'OK'; Message = ('{0} publishes its {1} over HTTP ({2} of {3} URLs), so clients that are not in the domain can fetch it.' -f $IssuerName, $what, $http.Count, ($ldap.Count + $http.Count)) }
        return (New-MspkiHierarchyFinding -P $p -EntityIds $EntityIds)
    }
    $p += @{ Status = 'Warning'; StatusCode = 'CONFIG_RISK'; Severity = 'Medium'
        # One certificate says what the CA wrote on the day it issued it, never what the CA does today: the sentence says which of the two was read.
        Message = ($(switch ($Basis) {
                    'Certificate' { 'A certificate issued by {0} names its {1} only over LDAP ({2}, no HTTP address). Only computers that can query this forest''s Active Directory can fetch it. What the CA writes into new certificates was not read in this run.' }
                    'OlderCertificate' { 'An earlier certificate issued by {0} names its {1} only over LDAP ({2}, no HTTP address). Only computers that can query this forest''s Active Directory can fetch it. The CA now writes an HTTP address into new certificates, so this ends when that certificate is renewed.' }
                    default { '{0} publishes its {1} only over LDAP ({2}, no HTTP address). Only computers that can query this forest''s Active Directory can fetch it.' }
                }) -f $IssuerName, $what, $(if ($ldap.Count -eq 1) { '1 address' } else { '{0} addresses' -f $ldap.Count }))
        Notes = $(if ($Kind -eq 'CDP') { 'Devices that are not domain members (phones, Intune/SCEP devices, partners, VPN or web clients outside the network, Linux and appliances) cannot download the CRL, so they cannot check revocation: depending on their settings they reject the certificate or skip the check.' } else { 'Devices that are not domain members cannot download the issuing CA certificate, so they cannot build the chain unless the certificate is already installed on them.' })
        Remediation = $(if ($Basis -eq 'OlderCertificate') { 'Renew the certificate named in the evidence: the new one gets the HTTP address that {0} writes today. Nothing has to change on the CA.' -f $IssuerName } else { ('On {0} (Extensions tab): add an HTTP {1} location on a web server that every client can reach, publish the file there, and keep the LDAP location after it if you want. It only affects certificates issued after the change; existing certificates keep their URLs until they are renewed.' -f $IssuerName, $(if ($Kind -eq 'CDP') { 'CRL distribution point (with "Include in the CDP extension of issued certificates")' } else { 'AIA (with "Include in the AIA extension of issued certificates")' })) }) }
    return (New-MspkiHierarchyFinding -P $p -EntityIds $EntityIds)
}

function Get-MspkiPublicationBasis {
    <#
    .SYNOPSIS
    LAB-7: which list of addresses says how a CA publishes. What it publishes today is what its own settings say; a certificate it issued earlier can name
    LDAP only while the CA already writes an HTTP address, or name an HTTP address that the CA no longer writes. Pure.
    .PARAMETER Urls
    The addresses read from a certificate the CA issued (or from the CA itself, when From says so).
    .PARAMETER CaUrls
    The addresses in the CA's own settings; empty when they were not read.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$Kind, [AllowEmptyCollection()][AllowNull()][string[]]$Urls, [string]$From = '', [AllowEmptyCollection()][AllowNull()][string[]]$CaUrls, [string]$CaFrom = '')
    $web = { param($l) @(@($l) | Where-Object { $_ -match '^(?i)https?://' }) }
    $r = [pscustomobject]@{ Urls = @($Urls | Where-Object { $_ }); From = $From; Basis = 'Certificate'; Note = '' }
    if ($From -eq $CaFrom) { $r.Basis = 'CA'; return $r }
    $set = @(@($CaUrls) | Where-Object { $_ -match '^(?i)(https?|ldaps?)://' })
    if ($set.Count -eq 0) { return $r }
    $r.Basis = 'CA'
    if (@(& $web $set).Count -gt 0) {
        if (@(& $web $Urls).Count -eq 0) { $r.Basis = 'OlderCertificate'; $r.Note = 'The CA now writes: ' + ($set -join ' ; ') }
        return $r
    }
    if (@(& $web $Urls).Count -gt 0) { $r.Urls = $set; $r.From = $CaFrom; $r.Note = 'An earlier certificate still names an HTTP address: ' + (@(& $web $Urls) -join ' ; ') }
    else { $r.Note = 'The settings of the CA itself say the same.' }
    return $r
}

function Get-MspkiRetrievalUrlKey {
    <#
    .SYNOPSIS
    The key under which a URL is compared in the retrieval-order check: scheme plus the normalised URL (spaces and %20, host case and
    default ports do not matter; http and https stay apart, because a client tries them as two URLs).
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][string]$Url)
    $n = ConvertTo-MspkiNormalizedUrl -Url $Url
    if (-not $n.Valid) { return ([string]$Url).Trim().ToLowerInvariant() }
    return ('{0}|{1}' -f $n.Scheme, $n.Key)
}

function Get-MspkiRetrievalOutcome {
    <#
    .SYNOPSIS
    Per URL: did a usable object come back? Usable, Failed or NotTested, keyed by Get-MspkiRetrievalUrlKey.
    .DESCRIPTION
    Built from the findings of the probes and the CRL checks, not from the worst status. Failed: a Fail, Critical or Error, or a Warning
    whose code names a retrieval, content or TLS problem (a wrong issuer, a wrong key, a redirect that was not followed, a failure that the
    scope rule reduced to a Warning). Usable: at least one Pass and no failure; a Warning about the age of the object counts, because the
    object was retrieved. NotTested: only Skipped, NotApplicable or Information.
    #>
    [CmdletBinding()]
    param([AllowEmptyCollection()][object[]]$Findings = @())
    $failureCode = '^(DNS_FAIL|TCP_FAIL|TIMEOUT|HTTP_|TLS_|CONTENT_|SIGNATURE_INVALID|RETRIEVAL_FAIL|DIRECTORY_UNAVAILABLE|DIRECTORY_ERROR|RPC_FAIL|NETWORK_PATH_FAIL|OBJECT_EXPIRED|PUBLICATION_FAIL|CHAIN_)'
    $state = @{}
    foreach ($f in @($Findings | Where-Object { $_ -and $_.Endpoint -and $_.Category -in @('AIA', 'CDP', 'CRL') })) {
        $k = Get-MspkiRetrievalUrlKey -Url ([string]$f.Endpoint)
        if (-not $state.ContainsKey($k)) { $state[$k] = @{ Failed = $false; Usable = $false } }
        $s = [string]$f.Status
        if ($s -in @('Fail', 'Critical', 'Error')) { $state[$k].Failed = $true }
        elseif ($s -eq 'Warning') {
            # An AIA answer above the size cap was not a certificate, so it is not a working URL even when the scope rule made its Fail a
            # Warning (audit 3 N11). A CRL above its cap was not read: that is neither working nor failing.
            if ([string]$f.StatusCode -eq 'SIZE_LIMIT') { if ([string]$f.Category -eq 'AIA') { $state[$k].Failed = $true } }
            # F4-03 (FIX-5 B3): a wrong Content-Type label (or Base64 text at an AIA address) is reported beside the object that was read
            # and checked; Windows clients still read it, so it does not make the URL a failing one in the retrieval order.
            elseif ([string]$f.StatusCode -eq 'CONTENT_WRONG_TYPE' -and [string]$f.Message -match 'Windows clients still read it') { $state[$k].Usable = $true }
            # LAB-7: an older copy of the CRL that has not expired is a gap (its own finding says so), but the address did return a CRL and a
            # client takes it: the run said "no HTTP address returned it" of an address that had just answered.
            elseif ([string]$f.StatusCode -eq 'PUBLICATION_FAIL' -and [string]$f.Message -match ' serves (base|delta) CRL number ') { $state[$k].Usable = $true }
            elseif ([string]$f.StatusCode -match $failureCode) { $state[$k].Failed = $true }
            else { $state[$k].Usable = $true }
        }
        elseif ($s -eq 'Pass') { $state[$k].Usable = $true }
    }
    $out = @{}
    foreach ($k in $state.Keys) {
        $out[$k] = $(if ($state[$k].Failed) { 'Failed' } elseif ($state[$k].Usable) { 'Usable' } else { 'NotTested' })
    }
    return $out
}

function Test-MspkiRetrievalOrder {
    <#
    .SYNOPSIS
    Walks the AIA or CDP URLs in the order Windows clients try them (the order in the extension) with the result of each probe.
    .DESCRIPTION
    CryptoAPI tries the URLs one after the other and stops at the first that returns a usable object; every failing URL before it
    costs a time-out on every client without a cached copy. Pass: the first URL works. Warning: a later one works. Fail: none works.
    URLs are matched after normalisation, and a URL that was not tested from here is neither working nor failing (audit 2 M4).
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$IssuerName,
        [Parameter(Mandatory = $true)][ValidateSet('AIA', 'CDP')][string]$Kind,
        [AllowEmptyCollection()][string[]]$Urls = @(),
        # Outcome per URL (Usable, Failed, NotTested) from Get-MspkiRetrievalOutcome. Keys are normalised here, so any spelling works.
        [hashtable]$UrlOutcome = @{},
        [string]$From = '',
        [string[]]$EntityIds = @()
    )
    $list = @($Urls | Where-Object { $_ -match '^(?i)(https?|ldaps?)://' })
    if ($list.Count -eq 0) { return $null }
    $known = @{}
    foreach ($k in $UrlOutcome.Keys) { $known[(Get-MspkiRetrievalUrlKey -Url ([string]$k))] = [string]$UrlOutcome[$k] }
    $ev = New-Object System.Collections.ArrayList
    $first = -1; $failed = 0; $untested = 0; $failedBefore = 0; $untestedBefore = 0
    for ($i = 0; $i -lt $list.Count; $i++) {
        $key = Get-MspkiRetrievalUrlKey -Url $list[$i]
        $st = $(if ($known.ContainsKey($key) -and $known[$key] -in @('Usable', 'Failed')) { $known[$key] } else { 'NotTested' })
        if ($st -eq 'Failed') { $failed++ } elseif ($st -eq 'NotTested') { $untested++ }
        if ($st -eq 'Usable' -and $first -lt 0) { $first = $i; $failedBefore = $failed; $untestedBefore = $untested }
        [void]$ev.Add(('{0}. {1} -> {2}' -f ($i + 1), $list[$i], $st))
    }
    $tested = $list.Count - $untested
    if ($From) { [void]$ev.Insert(0, ('Order taken from: {0}' -f $From)) }
    $what = $(if ($Kind -eq 'AIA') { 'issuing CA certificate' } else { 'CRL' })
    $p = @{ Category = $Kind; Role = $(if ($Kind -eq 'AIA') { 'AIAEndpoint' } else { 'CDPEndpoint' }); Target = $IssuerName; RelatedCA = $IssuerName
        Sources = @('Analysis:RetrievalOrder'); Confidence = 'Confirmed'; Evidence = @($ev) }
    if ($tested -eq 0) {
        $p.Confidence = 'Referenced'
        $p += @{ Status = 'Skipped'; StatusCode = 'NOT_APPLICABLE'; Message = $(if ($list.Count -eq 1) { 'The only {0} URL of {1} was not tested from here, so the order Windows uses could not be checked.' -f $Kind, $IssuerName } else { 'None of the {0} {1} URLs of {2} was tested from here, so the order Windows uses could not be checked.' -f $list.Count, $Kind, $IssuerName }) }
    }
    elseif ($first -eq 0) {
        $p += @{ Status = 'Pass'; StatusCode = 'OK'; Message = ('Windows clients get the {0} of {1} from the first {2} URL they try ({3}).' -f $what, $IssuerName, $Kind, $list[0]) }
    }
    elseif ($first -gt 0 -and $failedBefore -gt 0) {
        # Only URLs that really failed count as "failing"; an untested one before it makes the finding a review item, not a fact.
        $more = ''
        if ($untestedBefore -gt 0) { $p.Confidence = 'Referenced'; $more = ' {0} more URL(s) before it were not tested from here.' -f $untestedBefore }
        $p += @{ Status = 'Warning'; StatusCode = 'RETRIEVAL_ORDER'; Severity = 'Low'
            Message = ('Windows clients try {0} failing {1} URL(s) before the one that works ({2}) for the {3} of {4}: each failing URL costs a time-out on every client without a cached copy.{5}' -f $failedBefore, $Kind, $list[$first], $what, $IssuerName, $more)
            Remediation = 'Fix or remove the failing URL(s), or move a working HTTP URL to the first place, in the CA''s Extensions tab (affects newly issued certificates).' }
    }
    elseif ($first -gt 0) {
        $p.Confidence = 'Referenced'
        $p += @{ Status = 'Information'; StatusCode = 'OK'
            Message = ('The {0} of {1} is returned by the {2} URL {3}; the {4} URL(s) before it were not tested from here, so it is not known whether clients try them first and fail.' -f $what, $IssuerName, $Kind, $list[$first], $untestedBefore) }
    }
    else {
        if ($untested -gt 0) { $p.Confidence = 'Referenced' }
        if ($untested -gt 0) { $msg = '{0} of the {1} {2} URLs of {3} could be tested from here, and none of them returned a usable {4}.' -f $tested, $list.Count, $Kind, $IssuerName, $what }
        elseif ($list.Count -eq 1) { $msg = 'The only {0} URL of {1} did not return a usable {2} from here.' -f $Kind, $IssuerName, $what }
        else { $msg = 'None of the {0} {1} URLs of {2} returned a usable {3} from here.' -f $list.Count, $Kind, $IssuerName, $what }
        $p += @{ Status = 'Fail'; StatusCode = 'RETRIEVAL_ORDER'; Severity = $(if ($Kind -eq 'CDP') { 'High' } else { 'Medium' })
            Message = $msg
            Notes = $(if ($Kind -eq 'CDP') { 'Without a CRL, clients that check revocation reject certificates issued by this CA (or wait and then fail).' } else { 'Without the issuing CA certificate, clients that do not already have it cannot build the chain.' }) }
    }
    return (New-MspkiHierarchyFinding -P $p -EntityIds $EntityIds)
}

function Get-MspkiGenerationKeyText {
    # PQC-1 (L6-9): "RSA 4096", "ECDSA P-256" or "ML-DSA-65 (middle dot) NIST category 3"; never "ML-DSA-65 0".
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Generation)
    if ($null -ne $Generation.PSObject.Properties['KeyText'] -and [string]$Generation.KeyText) { return [string]$Generation.KeyText }
    $size = [string]$Generation.KeySize
    if (-not $size -or $size -eq '0') { return [string]$Generation.KeyAlgorithm }
    return ('{0} {1}' -f $Generation.KeyAlgorithm, $size).Trim()
}

function Get-MspkiGenerationSignatureCheck {
    <#
    .SYNOPSIS
    PQC-1 (L6-8): the result of really checking a CA certificate generation's signature (its self-signature, or the signature by one of its
    parents), so the generation finding never says a signature is fine without a check. Returns State (Verified, VerifiedByWindows,
    Invalid, NotChecked), Text and Reason.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Generation)
    $out = [pscustomobject]@{ State = 'NotChecked'; Text = ''; Reason = '' }
    $c = $(if ($null -ne $Generation.PSObject.Properties['Certificate']) { $Generation.Certificate } else { $null })
    if ($null -eq $c -or $c -isnot [System.Security.Cryptography.X509Certificates.X509Certificate2]) {
        $out.Text = 'the signature itself is checked in the chain finding'; $out.Reason = 'no certificate data in this view'; return $out
    }
    $issuers = @()
    if ($Generation.SelfIssued) { $issuers = @($c) }
    else { $issuers = @(@($Generation.Parents) | Where-Object { $null -ne $_ -and $null -ne $_.PSObject.Properties['Certificate'] -and $_.Certificate -is [System.Security.Cryptography.X509Certificates.X509Certificate2] } | ForEach-Object { $_.Certificate }) }
    if ($issuers.Count -eq 0) { $out.Text = 'the signature was not checked (no issuer certificate)'; $out.Reason = 'no issuer certificate'; return $out }
    $anyFalse = $false; $reason = ''
    foreach ($i in $issuers) {
        $v = Test-MspkiSignature -SignedBytes $c.RawData -Issuer $i
        if ($v.Valid -eq $true) {
            if ([string]$v.Method -eq 'Windows') { $out.State = 'VerifiedByWindows'; $out.Text = 'its signature verified (checked by Windows on this computer)' }
            else { $out.State = 'Verified'; $out.Text = 'its signature verified' }
            return $out
        }
        if ($v.Valid -eq $false) { $anyFalse = $true }
        $reason = [string]$v.Reason
    }
    if ($anyFalse) { $out.State = 'Invalid'; $out.Text = 'its signature does NOT verify with its issuer (the chain finding has the detail)'; $out.Reason = $reason; return $out }
    $out.Text = 'its signature was not checked ({0})' -f $reason.TrimEnd('.')
    $out.Reason = $reason
    return $out
}

function Test-MspkiCaGeneration {
    <#
    .SYNOPSIS
    One finding per CA certificate generation: chain parent, validity against the parent, key and signature algorithm, whether it is
    the current generation and how it overlaps the next one.
    .PARAMETER Generations
    Objects with Thumbprint, Subject, Issuer, NotBefore, NotAfter (datetime), KeyAlgorithm, KeySize, SignatureAlgorithm,
    SignatureOid, SelfIssued, Lifecycle, CAName, and Parents (objects with Subject, NotAfter, Thumbprint).
    #>
    [CmdletBinding()]
    param([AllowEmptyCollection()][object[]]$Generations = @(), [datetime]$Now = (Get-MspkiUtcNow))
    $out = New-Object System.Collections.ArrayList
    # FIX-15 (D59, C3-02): a lookalike (a CA's subject without any of its keys) is never a generation; Test-MspkiCaLookalike reports it.
    $own = @($Generations | Where-Object { -not ($null -ne $_.PSObject.Properties['Lookalike'] -and [bool]$_.Lookalike) })
    foreach ($ca in @($own | Group-Object { if ($_.CAName) { $_.CAName } else { $_.Subject } })) {
        $gens = @($ca.Group | Sort-Object { $_.NotBefore })
        for ($i = 0; $i -lt $gens.Count; $i++) {
            $g = $gens[$i]
            $why = New-Object System.Collections.ArrayList
            $bad = New-Object System.Collections.ArrayList
            $warn = New-Object System.Collections.ArrayList
            $ev = New-Object System.Collections.ArrayList
            [void]$ev.Add(('Generation {0} of {1}; lifecycle {2}; valid {3:yyyy-MM-dd} to {4:yyyy-MM-dd}' -f ($i + 1), $gens.Count, $g.Lifecycle, $g.NotBefore, $g.NotAfter))
            [void]$ev.Add(('Key: {0}; signature: {1}' -f (Get-MspkiGenerationKeyText -Generation $g), $g.SignatureAlgorithm))
            if ($g.KeyAlgorithm -eq 'RSA' -and [int]$g.KeySize -gt 0 -and [int]$g.KeySize -lt 2048) {
                [void]$bad.Add(('RSA key of {0} bits: below 2048 bits it is considered breakable and current clients reject it' -f $g.KeySize))
            }
            $weak = $script:MspkiWeakSignatureOid.ContainsKey([string]$g.SignatureOid)
            if ($weak -and $g.SelfIssued) { [void]$warn.Add(('self-signature uses {0}; the root''s own signature is not checked by most clients, but audits and some products flag it' -f $script:MspkiWeakSignatureOid[[string]$g.SignatureOid])) }
            elseif ($weak) { [void]$bad.Add(('signed with {0}: clients that block SHA-1/MD5 reject the chain' -f $script:MspkiWeakSignatureOid[[string]$g.SignatureOid])) }
            if ($g.SelfIssued) { [void]$ev.Add('Chain: self-signed root') }
            elseif (@($g.Parents).Count -eq 0) { [void]$ev.Add(('Chain: no issuer certificate for {0} was found in the discovered certificates' -f $g.Issuer)); [void]$warn.Add('its issuer certificate was not found, so the chain cannot be checked') }
            else {
                foreach ($par in @($g.Parents)) {
                    [void]$ev.Add(('Chain: issued by {0} ({1}), valid to {2:yyyy-MM-dd}' -f $par.Subject, $par.Thumbprint, $par.NotAfter))
                }
                $lastParent = @($g.Parents | Sort-Object { $_.NotAfter } -Descending)[0]
                if ($g.NotAfter -gt $lastParent.NotAfter) {
                    [void]$warn.Add(('it is valid until {0:yyyy-MM-dd}, after its issuer ({1:yyyy-MM-dd}): from then on the chain is invalid, so its useful life ends with the issuer''s' -f $g.NotAfter, $lastParent.NotAfter))
                }
            }
            if ($i -lt $gens.Count - 1) {
                $next = $gens[$i + 1]
                if ($next.NotBefore -lt $g.NotAfter) { [void]$ev.Add(('Overlap: the next generation starts {0:yyyy-MM-dd}, {1} days before this one expires (normal for a renewal: certificates issued earlier stay valid)' -f $next.NotBefore, [int]($g.NotAfter - $next.NotBefore).TotalDays)) }
                else { [void]$ev.Add(('No overlap: the next generation starts {0:yyyy-MM-dd}, after this one expired' -f $next.NotBefore)) }
            }
            if ($g.Lifecycle -eq 'Current') { [void]$ev.Add('This is the generation the CA signs with now.') }
            # PQC-1 (L6-8): the signature is really checked here, and the message says only what was checked.
            $sigCheck = Get-MspkiGenerationSignatureCheck -Generation $g
            [void]$ev.Add(('Signature check: {0}' -f $sigCheck.Text))
            if ($sigCheck.State -eq 'Invalid') { [void]$warn.Add($sigCheck.Text) }
            $keyText = Get-MspkiGenerationKeyText -Generation $g
            $linkText = $(if ($g.SelfIssued) { 'self-signed root, {0}' -f $sigCheck.Text } else { 'issuer found, {0}' -f $sigCheck.Text })
            # FIX-2 B7 (N1-01): a standalone root (self-signed, no Enrollment Services object) that no CA certificate found in AD names as its
            # issuer is described as what it is: trusted here, meant to be offline, nothing issued under it in this forest yet.
            $standaloneIdle = $false
            if ($g.SelfIssued -and $null -ne $g.PSObject.Properties['Role'] -and [string]$g.Role -eq 'StandaloneRoot') {
                $children = @($Generations | Where-Object { -not $_.SelfIssued -and ($_.Issuer -eq $g.Subject -or ($g.Ski -and $_.Aki -eq $g.Ski)) })
                if ($children.Count -eq 0) {
                    $standaloneIdle = $true
                    [void]$ev.Add('Standalone root: it has no Enrollment Services object, so it is not an Enterprise CA and the tool does not contact it (an offline root''s own database is not reachable by design).')
                    [void]$ev.Add('No CA certificate found in AD (Certification Authorities, AIA, Enrollment Services, NTAuth) is issued by it: no subordinate CA under it is published in this forest yet.')
                }
            }
            elseif ($g.NotAfter -lt $Now) { [void]$ev.Add('Expired: kept only for old certificates and CRLs.') }
            $p = @{ Category = 'Hierarchy'; Role = $(if ($g.SelfIssued -and [string]$g.Role -eq 'StandaloneRoot') { 'StandaloneRoot' } elseif ($g.SelfIssued) { 'EnterpriseRoot' } else { 'IssuingCA' }); Target = ('{0} ({1})' -f $g.Subject, $g.Thumbprint)
                RelatedCA = [string]$g.CAName; Sources = @('Analysis:Generations'); Confidence = 'Confirmed'; Evidence = @($ev) }
            if ($bad.Count -gt 0) { $p += @{ Status = 'Fail'; StatusCode = 'CONFIG_RISK'; Severity = 'High'; Message = ('CA certificate generation {0} of {1}: {2}.' -f ($i + 1), $ca.Name, ($bad -join '; ')); Remediation = 'Renew the CA certificate with a new key of at least RSA 2048 (or ECDSA P-256) and SHA-256, and re-issue what depends on it.' } }
            elseif ($warn.Count -gt 0) { $p += @{ Status = 'Warning'; StatusCode = 'CONFIG_RISK'; Severity = 'Low'; Message = ('CA certificate generation {0} of {1}: {2}.' -f ($i + 1), $ca.Name, ($warn -join '; ')) } }
            elseif ($standaloneIdle) { $p += @{ Status = 'Pass'; StatusCode = 'OK'; Message = ('CA certificate generation {0} of {1} ({2}): a standalone root that this forest trusts, meant to be offline; no subordinate CA under it is published here yet. Key {3} and signature algorithm {4} are fine; {5}.' -f ($i + 1), $ca.Name, $g.Lifecycle, $keyText, $g.SignatureAlgorithm, $sigCheck.Text) } }
            else { $p += @{ Status = 'Pass'; StatusCode = 'OK'; Message = ('CA certificate generation {0} of {1} ({2}): {3}; validity within its issuer, key {4} and signature algorithm {5} are fine.' -f ($i + 1), $ca.Name, $g.Lifecycle, $linkText, $keyText, $g.SignatureAlgorithm) } }
            [void]$out.Add((New-MspkiHierarchyFinding -P $p -EntityIds @((Get-MspkiEntityId -Type 'CACertificate' -Key $g.Thumbprint))))
        }
    }
    return $out.ToArray()
}

function Test-MspkiCaLookalike {
    <#
    .SYNOPSIS
    FIX-15 (owner decision D59, CHECK-3A C3-02): one finding per certificate that has the subject of an Enterprise CA but none of that CA's
    keys (not on its Enrollment Services object, not the key of a certificate it publishes, not named as a previous certificate by one).
    It is shown as a lookalike leftover, never as a generation of the CA. Pure function.
    .PARAMETER Generations
    The same objects as Test-MspkiCaGeneration takes, with Lookalike, LookalikeOf, Leftover, InAIA, InNTAuth and Parents.
    #>
    [CmdletBinding()]
    param([AllowEmptyCollection()][object[]]$Generations = @(), [datetime]$Now = (Get-MspkiUtcNow))
    $out = New-Object System.Collections.ArrayList
    $prop = { param($o, $n) if ($null -ne $o -and $null -ne $o.PSObject.Properties[$n]) { $o.$n } else { $null } }
    foreach ($g in @($Generations | Where-Object { [bool](& $prop $_ 'Lookalike') })) {
        $of = [string](& $prop $g 'LookalikeOf')
        $where = @()
        if ([bool](& $prop $g 'InNTAuth')) { $where += 'NTAuth' }
        if ([bool](& $prop $g 'InAIA')) { $where += 'AIA' }
        if ([bool](& $prop $g 'InCertificationAuthorities')) { $where += 'Certification Authorities' }
        $whereText = $(if ($where.Count -gt 0) { $where -join ', ' } else { 'AD' })
        $own = @($Generations | Where-Object { -not [bool](& $prop $_ 'Lookalike') -and [string]$_.CAName -eq $of })
        # NIGHT-2 (F15-4): a certificate that only sits in an AD object named after the CA (another subject) is named so.
        $byObject = ([string](& $prop $g 'LookalikeBy') -eq 'Object')
        $ev = New-Object System.Collections.ArrayList
        if ($byObject) { [void]$ev.Add(('Subject: {0} (another subject; it is in an AD object named after the Enterprise CA {1})' -f $g.Subject, $of)) }
        else { [void]$ev.Add(('Subject: {0} (the subject of the Enterprise CA {1})' -f $g.Subject, $of)) }
        [void]$ev.Add(('Issuer: {0}' -f $g.Issuer))
        [void]$ev.Add(('Thumbprint (SHA-1): {0}; valid {1:yyyy-MM-dd} to {2:yyyy-MM-dd}' -f $g.Thumbprint, $g.NotBefore, $g.NotAfter))
        [void]$ev.Add(('Published in: {0}' -f $whereText))
        [void]$ev.Add(('Keys of {0} read in this run: {1} certificate(s) the CA publishes ({2}); this certificate has none of their public keys, and none of them names it as its previous CA certificate.' -f $of, $own.Count, (@($own | ForEach-Object { $_.Thumbprint }) -join ', ')))
        [void]$ev.Add(('Lifecycle: {0} [{1}] ({2})' -f $g.Lifecycle, [string](& $prop $g 'LifecycleConfidence'), [string](& $prop $g 'LifecycleBasis')))
        if ($g.SelfIssued) { [void]$ev.Add('Chain: self-signed') }
        elseif (@($g.Parents).Count -eq 0) { [void]$ev.Add(('Chain: no issuer certificate for {0} was found in the discovered certificates' -f $g.Issuer)) }
        else { foreach ($par in @($g.Parents)) { [void]$ev.Add(('Chain: issued by {0} ({1})' -f $par.Subject, $par.Thumbprint)) } }
        [void]$ev.Add('Not used by this run as a certificate of that CA: not counted as a generation, not used to build an OCSP request.')
        $leftover = [bool](& $prop $g 'Leftover')
        # LAB-7: in NTAuth and not expired: whoever holds its key can issue sign-in certificates this forest accepts, so it weighs more.
        $signIn = ([bool](& $prop $g 'InNTAuth') -and $g.NotAfter -gt $Now)
        $p = @{ Category = 'Hierarchy'; Role = $(if ($g.SelfIssued) { 'StandaloneRoot' } else { 'IssuingCA' }); Target = ('{0} ({1})' -f $g.Subject, $g.Thumbprint)
            RelatedCA = $of; Sources = @('Analysis:Generations'); Confidence = $(if ($leftover) { 'Confirmed' } else { 'Referenced' }); Evidence = @($ev)
            Status = 'Warning'; StatusCode = 'CONFIG_MISMATCH'; Severity = $(if ($signIn) { 'Medium' } else { 'Low' })
            Message = $(if ($byObject) { ('A certificate in {0} is in the AD object of {1} (valid to {2:yyyy-MM-dd}) but has neither its subject nor any of its keys: a lookalike leftover, not a generation of that CA.' -f $whereText, $of, $g.NotAfter) }
                else { ('A certificate in {0} has the subject of {1} (valid to {2:yyyy-MM-dd}) but none of its keys: a lookalike leftover, not a generation of that CA.' -f $whereText, $of, $g.NotAfter) }) + $(if ($signIn) { ' It is trusted for sign-in.' } else { '' })
            Notes = $(if ($leftover) { ('{0} was read in this run and does not list this certificate among its own signing certificates.' -f $of) } else { ('{0} was not read in this run; its keys were taken from its Enrollment Services object and the certificates it publishes in AD.' -f $of) })
            Remediation = 'Find out where it came from (an earlier installation of a CA with the same name, a test, or a copy from another forest). If nothing depends on it, the PKI owner keeps a copy and removes it from the containers that hold it (Enterprise Admins; the Enterprise PKI console, Manage AD Containers).' }
        [void]$out.Add((New-MspkiHierarchyFinding -P $p -EntityIds @((Get-MspkiEntityId -Type 'CACertificate' -Key $g.Thumbprint))))
    }
    return $out.ToArray()
}

function Test-MspkiNtAuthAiaMatch {
    <#
    .SYNOPSIS
    A CA certificate generation that is in NTAuth (trusted for logon) but not in AIA (where clients find issuers): Warning per generation.
    FIX-4C (CHECK-4B C4B-08), with -Owners: a certificate in NTAuth that has not expired and that no Enterprise CA of this forest has (not
    on an Enrollment Services object, not the key of a certificate a CA publishes, not named as a previous CA certificate by one: the ties
    discovery makes, D59) is a Warning of its own, with the evidence that its CA is gone; when the Enterprise CAs were not all read, it is
    "could not check" with the right and the domain controller. Pass only when every non-expired NTAuth certificate is in AIA and, with
    -Owners, belongs to an Enterprise CA of this forest.
    .PARAMETER Owners
    What this run knows of the forest's Enterprise CAs: { Read (all of them and their certificates were read); CAs (names); Problems (what
    was not read); Right (the right and domain controller that unlock the read); CdpObjects }. Without it the owner check is not made.
    #>
    [CmdletBinding()]
    param([AllowEmptyCollection()][object[]]$CACertificates = @(), [datetime]$Now = (Get-MspkiUtcNow), $Owners = $null)
    $out = New-Object System.Collections.ArrayList
    $nt = @($CACertificates | Where-Object { $_.InNTAuth })
    if ($nt.Count -eq 0) { return , $out.ToArray() }
    $pp = { param($o, $n) if ($null -ne $o -and $null -ne $o.PSObject.Properties[$n]) { $o.$n } else { $null } }
    # C4B-08: certificates in NTAuth that no Enterprise CA of this forest has (lookalikes have their own finding, Test-MspkiCaLookalike).
    $orphans = @()
    if ($null -ne $Owners) { $orphans = @($nt | Where-Object { $_.NotAfter -gt $Now -and -not [string](& $pp $_ 'CAName') -and -not [bool](& $pp $_ 'Lookalike') }) }
    $strangers = @{}
    # LAB-7: a lookalike has its own warning (Test-MspkiCaLookalike). It is never "a generation" to publish to AIA, and never a Pass. The one
    # exception is a leftover (the CA was read and does not list it): that finding below carries the proof an offered script needs.
    $looks = @($nt | Where-Object { $_.NotAfter -gt $Now -and [bool](& $pp $_ 'Lookalike') })
    $gap = @($nt | Where-Object { -not $_.InAIA -and $_.NotAfter -gt $Now -and (-not [bool](& $pp $_ 'Lookalike') -or [bool](& $pp $_ 'Leftover')) })
    $gapCount = 0
    foreach ($c in $gap) {
        $name = Get-MspkiShortName $c.Subject
        # Batch 2 item 5: the evidence says where the lifecycle came from (the CA itself, or an inference from AD), so the walkthrough marks a
        # cause "observed" only on what this run read. The CA version of each generation (from the certificates) tells a renewal (the
        # version rises) from a reinstall with the same name (the version starts again at V0.0).
        $prop = { param($o, $n) if ($null -ne $o.PSObject.Properties[$n]) { $o.$n } else { $null } }
        $conf = [string](& $prop $c 'LifecycleConfidence'); $basis = [string](& $prop $c 'LifecycleBasis')
        $life = $(if ($conf -eq 'Confirmed') { '{0} (confirmed by the CA: {1})' -f $c.Lifecycle, $basis } elseif ($conf -and $conf -ne 'Unknown') { '{0} ({1}: {2})' -f $c.Lifecycle, $conf, ($basis -replace '^Inferred:\s*', '') } elseif ($basis) { '{0} ({1})' -f $c.Lifecycle, $basis } else { [string]$c.Lifecycle })
        $leftover = [bool](& $prop $c 'Leftover')
        $ev = @(('In NTAuth: yes; in AIA: no; lifecycle: {0}' -f $life), ('Valid {0:yyyy-MM-dd} to {1:yyyy-MM-dd}' -f $c.NotBefore, $c.NotAfter))
        # REL-2D (D59, CHECK-3B C3B-16): the name above is only the common name in the certificate. When another certificate is tied to a CA
        # of that name by the CA's own keys and this one is tied to no CA, it is a stranger (an earlier installation with another suffix,
        # another forest): never "the current certificate" of that CA, and never to be published in AIA.
        if (-not [string](& $prop $c 'CAName') -and -not [string](& $prop $c 'LookalikeOf')) {
            $own = @($CACertificates | Where-Object { [string](& $prop $_ 'CAName') -and ([string]$_.CAName -eq $name -or (Get-MspkiShortName $_.Subject) -eq $name) })
            if ($own.Count -gt 0 -and @($own | Where-Object { [string]$_.Subject -eq [string]$c.Subject }).Count -eq 0) {
                $ev = @('In NTAuth: yes; in AIA: no', ('Subject: {0}' -f $c.Subject), ('Issuer: {0}' -f [string](& $prop $c 'Issuer')), ('Thumbprint (SHA-1): {0}; valid {1:yyyy-MM-dd} to {2:yyyy-MM-dd}' -f $c.Thumbprint, $c.NotBefore, $c.NotAfter)
                    ('Certificates of {0} read in this run: {1}. This certificate has another subject and none of their public keys, and none of them names it as its previous CA certificate.' -f $name, (@($own | ForEach-Object { '{0} ({1})' -f $_.Subject, $_.Thumbprint }) -join '; ')))
                [void]$out.Add((New-MspkiHierarchyFinding -EntityIds @((Get-MspkiEntityId -Type 'CACertificate' -Key $c.Thumbprint)) -P @{
                    Category = 'Hierarchy'; Role = 'IssuingCA'; Target = ('{0} ({1})' -f $c.Subject, $c.Thumbprint); RelatedCA = $name
                    Status = 'Warning'; StatusCode = 'CONFIG_MISMATCH'; Severity = 'Medium'; Confidence = 'Confirmed'; Sources = @('AD:NTAuthCertificates', 'AD:AIA')
                    Message = ('A certificate in NTAuth has only the common name of {0} (valid to {1:yyyy-MM-dd}), not its full subject and none of its keys: a lookalike leftover, not a generation of that CA. It is trusted for logon.' -f $name, $c.NotAfter)
                    Evidence = $ev
                    Notes = 'NTAuth decides which CAs may issue logon certificates (smart card, Windows Hello, NDES/Intune device logon). Whoever holds the key of this certificate is trusted for that under the name of another CA.'
                    Remediation = 'Find out where it came from (an earlier installation of a CA with the same name, a test, or a copy from another forest). If nothing depends on it, the PKI owner keeps a copy and removes it from NTAuth (Enterprise Admins; the Enterprise PKI console, Manage AD Containers).' }))
                $strangers[[string]$c.Thumbprint] = $true; $gapCount++
                continue
            }
        }
        # C4B-08: a certificate that no Enterprise CA of this forest has gets the owner finding below (which says whether it is in AIA),
        # not the advice to publish it to AIA.
        if (@($orphans | Where-Object { $_.Thumbprint -eq $c.Thumbprint }).Count -gt 0) { continue }
        $mine = [string](& $prop $c 'CAVersion')
        $cur = @($CACertificates | Where-Object { $_ -ne $c -and [string]$_.Lifecycle -eq 'Current' -and (([string]$_.CAName -and [string]$_.CAName -eq [string]$c.CAName) -or [string]$_.Subject -eq [string]$c.Subject) })[0]
        if ($mine -and $null -ne $cur -and [string](& $prop $cur 'CAVersion')) {
            $theirs = [string]$cur.CAVersion
            $mi = & $prop $c 'CertIndex'; $ti = & $prop $cur 'CertIndex'
            $how = $(if ($mine -eq $theirs) { 'same version: fits a reinstall with the same name, not a renewal (a renewal raises the version)' }
                     elseif ($null -ne $mi -and $null -ne $ti -and [int]$ti -gt [int]$mi) { 'the current one is a renewal of it: a renewal raises the version' }
                     else { 'the versions do not show how the two are related' })
            $ev += ('CA versions read from the certificates: this generation {0}, current generation {1} ({2})' -f $mine, $theirs, $how)
        }
        $ntFinding = (New-MspkiHierarchyFinding -EntityIds @((Get-MspkiEntityId -Type 'CACertificate' -Key $c.Thumbprint)) -P @{
            Category = 'Hierarchy'; Role = 'IssuingCA'; Target = ('{0} ({1})' -f $c.Subject, $c.Thumbprint); RelatedCA = $name
            Status = 'Warning'; StatusCode = 'CONFIG_MISMATCH'; Severity = 'Medium'; Confidence = 'Confirmed'; Sources = @('AD:NTAuthCertificates', 'AD:AIA')
            # FIX-1 item 2.6 (PD-10): when the CA was read and does not list the certificate, the finding says so: more evidence makes
            # the statement sharper, not vaguer. Without the CA read it claims nothing about the CA's own list (A5-09).
            Message = $(if ($leftover) { 'A certificate with the name of {0} (valid to {1:yyyy-MM-dd}) that the CA itself does not list is in NTAuth but not in the AIA container: a leftover of an earlier installation that is still trusted for logon.' -f $name, $c.NotAfter }
                elseif ([string]$c.Lifecycle -eq 'Current') { 'The current certificate of {0} (valid to {1:yyyy-MM-dd}) is in NTAuth but not in the AIA container: clients cannot download it from AD to build chains for the certificates the CA issues now.' -f $name, $c.NotAfter }
                else { 'A generation of {0} (valid to {1:yyyy-MM-dd}) is in NTAuth but not in the AIA container.' -f $name, $c.NotAfter })
            Evidence = $ev
            Notes = 'NTAuth decides which CAs may issue logon certificates (smart card, Windows Hello, NDES/Intune device logon); AIA is where domain clients find a CA certificate to build a chain. A certificate in NTAuth only is either an older CA certificate that was renewed (certificates still issued under it may fail to chain on clients that do not have it cached) or the certificate of an earlier installation of a CA with the same name, which is still trusted for logon. The evidence lines say which of the two this run can support.'
            Remediation = $(if ($leftover) { 'The CA does not sign with this certificate. If nothing issued under the earlier installation is still in use (the PKI owner decides; the tool cannot know), keep a copy of the certificate and remove it from NTAuth (owner, Enterprise Admins: the Enterprise PKI console, Manage AD Containers > NTAuthCertificates). If something still depends on it, leave it there and record why.' }
                else { 'If certificates issued under this generation are still in use, publish it to the AIA container (owner, with the CA command-line tool: dspublish of the .cer file as type SubCA). If the generation is retired and nothing uses it, remove it from NTAuth (owner: the Enterprise PKI console, Manage AD Containers > NTAuthCertificates).' }) })
        # FINISH-1 (D23, D25): the cause "an earlier installation, retired" is confirmed only by a retirement proof, built from three
        # positive facts of this run: the CA of that name answered and its own list holds its current certificate (so the list was
        # read), that list does not hold this certificate, and the AIA container was read (it holds other CA certificates) and does not
        # carry it. Anything less leaves the finding without a confirmed cause, and no removal script is offered.
        if ($leftover) {
            $caAnswered = ($null -ne $cur -and [string](& $prop $cur 'LifecycleConfidence') -eq 'Confirmed')
            $aiaRead = (@($CACertificates | Where-Object { $_.InAIA }).Count -gt 0)
            $proof = Get-MspkiCaRetirementProof -Kind InstallationRetired -Subject $name -CaAnswered $caAnswered -CaListsCertificate $false -InAia (-not $aiaRead) -Thumbprint ([string]$c.Thumbprint)
            if ($proof.Proven) { Add-MspkiConfirmedCause -Finding $ntFinding -Cause 'ca-installation-retired' -Evidence $proof.Evidence -Proof $proof }
        }
        [void]$out.Add($ntFinding)
        $gapCount++
    }
    $orphans = @($orphans | Where-Object { -not $strangers.ContainsKey([string]$_.Thumbprint) })
    # LAB-7: a CA above a working Enterprise CA of this forest (its offline root, a policy CA) is known, not a stranger.
    $above = @{}
    foreach ($ca in @($CACertificates | Where-Object { [string](& $pp $_ 'CAName') -and $_.NotAfter -gt $Now -and [string](& $pp $_ 'Lifecycle') -ne 'Historical' })) {
        $todo = New-Object System.Collections.Queue; $seen = @{}
        foreach ($x in @(& $pp $ca 'Parents')) { if ($null -ne $x) { $todo.Enqueue($x) } }
        while ($todo.Count -gt 0) {
            $x = $todo.Dequeue(); $tp = [string]$x.Thumbprint
            if ($seen.ContainsKey($tp)) { continue }; $seen[$tp] = $true
            if (-not $above.ContainsKey($tp)) { $above[$tp] = New-Object System.Collections.ArrayList }
            if (-not $above[$tp].Contains([string]$ca.CAName)) { [void]$above[$tp].Add([string]$ca.CAName) }
            foreach ($y in @(& $pp $x 'Parents')) { if ($null -ne $y) { $todo.Enqueue($y) } }
        }
    }
    $upper = @($orphans | Where-Object { $above.ContainsKey([string]$_.Thumbprint) })
    foreach ($c in $orphans) {
        if ($above.ContainsKey([string]$c.Thumbprint)) { [void]$out.Add((New-MspkiNtAuthUpperCaFinding -Certificate $c -Below @($above[[string]$c.Thumbprint]))) }
        else { [void]$out.Add((New-MspkiNtAuthOwnerFinding -Certificate $c -Owners $Owners -CACertificates $CACertificates)) }
    }
    if ($gapCount -eq 0 -and $orphans.Count -eq $upper.Count -and $looks.Count -eq 0) {
        $valid = @($nt | Where-Object { $_.NotAfter -gt $Now }).Count
        $msg = $(if ($null -ne $Owners -and $upper.Count -gt 0) {
                'Every CA certificate in NTAuth that has not expired ({0}) is accounted for: {1} belong{2} to an Enterprise CA of this forest and {3} {4} above one. Those of the Enterprise CAs are also in AIA.' -f $valid, ($valid - $upper.Count), $(if ($valid - $upper.Count -eq 1) { 's' } else { '' }), $upper.Count, $(if ($upper.Count -eq 1) { 'is a CA' } else { 'are CAs' }) }
            elseif ($null -ne $Owners) { 'Every CA certificate in NTAuth that has not expired ({0}) is also in AIA, and each belongs to an Enterprise CA of this forest.' -f $valid }
            else { 'Every CA certificate in NTAuth that has not expired ({0}) is also in AIA.' -f $nt.Count })
        [void]$out.Add((New-MspkiHierarchyFinding -EntityIds @($nt | ForEach-Object { Get-MspkiEntityId -Type 'CACertificate' -Key $_.Thumbprint }) -P @{
            Category = 'Hierarchy'; Role = 'ADContainer'; Target = 'NTAuthCertificates'; Status = 'Pass'; StatusCode = 'OK'; Confidence = 'Confirmed'
            Sources = @(@('AD:NTAuthCertificates', 'AD:AIA') + $(if ($null -ne $Owners) { @('AD:EnrollmentServices') } else { @() })); Message = $msg }))
    }
    return $out.ToArray()
}

function Get-MspkiNtAuthOwnerInfo {
    <#
    .SYNOPSIS
    FIX-4C (C4B-08): what this run knows of the forest's Enterprise CAs, for the owner check of NTAuth (Test-MspkiNtAuthAiaMatch -Owners).
    Read is true only when the Enrollment Services container was listed and every Enterprise CA object and its certificate were decoded.
    Pure: reads the inventory and the findings of discovery.
    #>
    [CmdletBinding()]
    param($Inventory, [AllowEmptyCollection()][object[]]$Findings = @())
    $pp = { param($o, $n) if ($null -ne $o -and $null -ne $o.PSObject.Properties[$n]) { $o.$n } else { $null } }
    $problems = New-Object System.Collections.ArrayList; $damaged = New-Object System.Collections.ArrayList; $refused = $false
    $cas = @(@(& $pp $Inventory 'EnterpriseCAs') | Where-Object { $null -ne $_ -and [string](& $pp $_ 'Name') })
    # The read of the container itself (Get-MspkiEnterpriseCA): the listing (target "Enrollment Services") and the decoding of each object
    # (target its distinguished name). A refusal is Skipped/PERMISSION_DENIED, a failure Error or a time-out; "none registered" is a read.
    foreach ($f in @($Findings | Where-Object { $null -ne $_ -and @($_.Sources) -contains 'AD:EnrollmentServices' -and [string]$_.Status -in @('Error', 'Skipped', 'Fail', 'Warning') -and
                ([string]$_.Target -eq 'Enrollment Services' -or [string]$_.Target -match '(?i)^CN=[^,]+,CN=Enrollment Services,') })) {
        # LAB-7: a refusal needs a right; an entry that was read but not decoded is damaged, and no right unlocks it.
        $line = '{0}: {1}' -f [string]$f.Target, [string]$f.Message
        if ([string]$f.StatusCode -eq 'PERMISSION_DENIED') { $refused = $true; [void]$problems.Add($line) }
        elseif ([string]$f.Target -ne 'Enrollment Services') { [void]$damaged.Add($line) }
        else { [void]$problems.Add($line) }
    }
    foreach ($ca in $cas) {
        $ce = @(@(& $pp $ca 'CertificateErrors') | Where-Object { $_ })
        if ($ce.Count -gt 0) { [void]$damaged.Add(('the certificate on the Enrollment Services entry of {0} could not be read: {1}' -f $ca.Name, ($ce -join '; '))) }
        elseif (@(@(& $pp $ca 'CertificateThumbprints') | Where-Object { $_ }).Count -eq 0 -and @(@(& $pp $Inventory 'CACertificates') | Where-Object { [string](& $pp $_ 'CAName') -eq [string]$ca.Name }).Count -eq 0) {
            [void]$damaged.Add(('the Enrollment Services entry of {0} holds no CA certificate, and the CA itself did not give one in this run' -f $ca.Name))
        }
    }
    $ctx = & $pp $Inventory 'AdContext'
    $dc = [string](& $pp $ctx 'DomainController')
    $pks = [string](& $pp $ctx 'PksDN')
    $obj = $(if ($pks) { 'CN=Enrollment Services,' + $pks } else { 'the Enrollment Services container of the Configuration partition' })
    return [pscustomobject][ordered]@{
        Read = ($problems.Count -eq 0 -and $damaged.Count -eq 0); CAs = @($cas | ForEach-Object { [string]$_.Name }); Problems = @($problems); Damaged = @($damaged); Refused = $refused
        Right = (Get-MspkiRightPhrase -Kind AdRead -Name $obj -Role $dc)
        CdpObjects = @(@(& $pp $Inventory 'CdpObjects') | Where-Object { $null -ne $_ })
    }
}

function New-MspkiNtAuthUpperCaFinding {
    # LAB-7: a CA above a working Enterprise CA of this forest is listed in NTAuth: a note, not a warning.
    param([Parameter(Mandatory = $true)]$Certificate, [Parameter(Mandatory = $true)][string[]]$Below)
    $c = $Certificate; $name = Get-MspkiShortName $c.Subject
    $kind = $(if ([bool]$c.SelfIssued) { 'root CA' } else { 'CA' })
    return (New-MspkiHierarchyFinding -EntityIds @((Get-MspkiEntityId -Type 'CACertificate' -Key $c.Thumbprint)) -P @{
        Category = 'Hierarchy'; Role = $(if ([bool]$c.SelfIssued) { 'StandaloneRoot' } else { 'IssuingCA' }); Target = ('{0} ({1})' -f $c.Subject, $c.Thumbprint); RelatedCA = $name
        Status = 'Information'; StatusCode = 'OK'; Confidence = 'Confirmed'; Sources = @('AD:NTAuthCertificates', 'AD:EnrollmentServices')
        Message = ('NTAuth lists the certificate of {0} (valid to {1:yyyy-MM-dd}): it is the {2} above the Enterprise CA{3} {4} of this forest, not an Enterprise CA itself.' -f $name, $c.NotAfter, $kind, $(if ($Below.Count -eq 1) { '' } else { 's' }), ($Below -join ', '))
        Evidence = @(('Subject: {0}' -f $c.Subject), ('Thumbprint (SHA-1): {0}; valid {1:yyyy-MM-dd} to {2:yyyy-MM-dd}' -f $c.Thumbprint, $c.NotBefore, $c.NotAfter), ('Issuing chain read in this run: {0} above {1}' -f $name, ($Below -join ', ')))
        Notes = 'NTAuth has to list only the CAs that issue sign-in certificates themselves. An entry for the CA above them does no harm while its key is kept safe, and removing it is a choice of the PKI owner.' })
}

function New-MspkiNtAuthOwnerFinding {
    <#
    .SYNOPSIS
    FIX-4C (C4B-08): the finding for one certificate in NTAuth that no Enterprise CA of this forest has: a Warning with the evidence that
    its CA is gone, or, when the Enterprise CAs were not all read, "could not check" naming the right and the domain controller.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Certificate, [Parameter(Mandatory = $true)]$Owners, [AllowEmptyCollection()][object[]]$CACertificates = @())
    $c = $Certificate
    $pp = { param($o, $n) if ($null -ne $o -and $null -ne $o.PSObject.Properties[$n]) { $o.$n } else { $null } }
    $name = Get-MspkiShortName $c.Subject
    $yn = { param([bool]$b) if ($b) { 'yes' } else { 'no' } }
    $ev = New-Object System.Collections.ArrayList
    [void]$ev.Add(('Subject: {0}' -f $c.Subject))
    [void]$ev.Add(('Issuer: {0}' -f [string](& $pp $c 'Issuer')))
    [void]$ev.Add(('Thumbprint (SHA-1): {0}; valid {1:yyyy-MM-dd} to {2:yyyy-MM-dd}' -f $c.Thumbprint, $c.NotBefore, $c.NotAfter))
    [void]$ev.Add(('In NTAuth (trusted for sign-in): yes; in AIA: {0}; in Certification Authorities (trusted root): {1}' -f (& $yn ([bool]$c.InAIA)), (& $yn ([bool](& $pp $c 'InCertificationAuthorities')))))
    $ids = @((Get-MspkiEntityId -Type 'CACertificate' -Key $c.Thumbprint))
    $p = @{ Category = 'Hierarchy'; Role = 'ADContainer'; Target = ('{0} ({1})' -f $c.Subject, $c.Thumbprint); RelatedCA = $name
        Sources = @('AD:NTAuthCertificates', 'AD:EnrollmentServices') }
    if (-not [bool]$Owners.Read) {
        foreach ($x in @($Owners.Problems)) { [void]$ev.Add(('Not read: {0}' -f $x)) }
        foreach ($x in @($Owners.Damaged)) { [void]$ev.Add(('Damaged or incomplete: {0}' -f $x)) }
        $why = $(if ([bool]$Owners.Refused) { 'the Enterprise CAs were not all read. It needs {0}.' -f $Owners.Right }
            elseif (@($Owners.Problems).Count -gt 0) { 'the directory did not answer the read of the Enterprise CAs.' }
            else { 'an Enterprise CA entry in the directory is damaged or incomplete, so the certificate of that CA is not known.' })
        $next = $(if ([bool]$Owners.Refused) { 'Run the check again with an account that has {0}; a normal domain user has it by default.' -f $Owners.Right }
            elseif (@($Owners.Problems).Count -gt 0) { 'Run the check again when a domain controller answers.' }
            else { 'Look at the entry the evidence names (pkiview.msc, Manage AD Containers, Enrollment Services). If that CA works, the PKI owner puts its current certificate back on the entry; if there is no such CA any more, the entry is a leftover.' })
        $p += @{ Status = 'Skipped'; StatusCode = 'NOT_TESTED'; Confidence = 'Unknown'; Evidence = @($ev)
            Message = ('Could not check whether the certificate of {0} (valid to {1:yyyy-MM-dd}), which NTAuth trusts for sign-in, still belongs to an Enterprise CA of this forest: {2}' -f $name, $c.NotAfter, $why)
            Notes = 'NTAuth decides which CAs may issue sign-in certificates (smart cards, Windows Hello for Business with certificates, some Wi-Fi and device sign-ins). Whether a CA that is gone is still trusted there can only be said when every Enterprise CA of the forest was read.'
            Remediation = $next }
        return (New-MspkiHierarchyFinding -P $p -EntityIds $ids)
    }
    $names = @($Owners.CAs)
    [void]$ev.Add(('Enterprise CAs of this forest read in this run from Enrollment Services ({0}): {1}. None has this certificate on its entry, none has its public key in a certificate it publishes, and none names it as its previous CA certificate.' -f $names.Count, $(if ($names.Count -gt 0) { $names -join ', ' } else { 'none' })))
    $cdp = @($Owners.CdpObjects | Where-Object { [string](& $pp $_ 'CAName') -ieq $name })
    if ($cdp.Count -gt 0) { [void]$ev.Add(('The CDP container still has an entry named {0} (under {1}), as an uninstall leaves it.' -f $name, ((@($cdp | ForEach-Object { [string](& $pp $_ 'HostName') } | Where-Object { $_ } | Select-Object -Unique)) -join ', '))) }
    $par = @(& $pp $c 'Parents' | Where-Object { $null -ne $_ })
    if ([bool](& $pp $c 'SelfIssued')) { [void]$ev.Add('Chain: self-signed (a root CA)') }
    elseif ($par.Count -gt 0) { foreach ($x in $par) { [void]$ev.Add(('Chain: issued by {0} ({1})' -f $x.Subject, $x.Thumbprint)) } }
    # LAB-7: the message states only what was read. Whether the CA is gone or was never here is told by what else the directory holds of it.
    $inAia = ([bool]$c.InAIA -or @($CACertificates | Where-Object { [bool]$_.InAIA -and (Get-MspkiShortName $_.Subject) -ieq $name }).Count -gt 0)
    $trace = @($(if ($inAia) { 'an AIA' }), $(if ($cdp.Count -gt 0) { 'a CDP' }) | Where-Object { $_ })
    if ($trace.Count -gt 0) {
        [void]$ev.Add(('Trace of a CA of this name in the directory: {0} entry.' -f ($trace -join ' and ')))
        $msg = 'NTAuth still trusts the certificate of {0} (valid to {1:yyyy-MM-dd}) for sign-in, but no Enterprise CA of this forest has it. The directory still holds {2} entry of that name, as a CA that was uninstalled leaves {3}.' -f $name, $c.NotAfter, ($trace -join ' and '), $(if ($trace.Count -eq 1) { 'it' } else { 'them' })
    }
    else {
        [void]$ev.Add('Trace of a CA of this name in the directory: none (no AIA and no CDP entry).')
        $msg = 'NTAuth trusts the certificate of {0} (valid to {1:yyyy-MM-dd}) for sign-in, but no Enterprise CA of this forest has it, and the directory holds no other entry of a CA of that name. Such a CA is often added on purpose: a cloud CA, a third-party CA or a CA of another forest.' -f $name, $c.NotAfter
    }
    $p += @{ Status = 'Warning'; StatusCode = 'CONFIG_MISMATCH'; Severity = 'Medium'; Confidence = 'Confirmed'; Evidence = @($ev)
        Message = $msg
        Notes = 'NTAuth decides which CAs may issue sign-in certificates (smart cards, Windows Hello for Business with certificates, some Wi-Fi and device sign-ins). Uninstalling a CA removes its Enrollment Services entry but leaves its certificate in NTAuth, so whoever still has that CA''s key (an old backup, the disk of a removed server) can issue sign-in certificates this forest accepts. It may be there on purpose: a cloud CA, a third-party smart-card CA or a CA of another forest is sometimes added to NTAuth by hand.'
        Remediation = 'Ask the PKI owner whether this CA is retired or added on purpose. If it is retired and nobody signs in with certificates it issued, the owner exports the certificate and then removes only this certificate from NTAuth (Enterprise Admins; the Enterprise PKI console, Manage AD Containers > NTAuthCertificates). If it is there on purpose, record why.' }
    return (New-MspkiHierarchyFinding -P $p -EntityIds $ids)
}

function Get-MspkiNextCrlEvidence {
    # LAB-9: the day by which a root that is off must be started to sign its next CRL: some days before the CRL runs out, and for a CRL that lasts
    # only days the last quarter of its life. One rule for the findings and the Timeline, which reads this line.
    param([Parameter(Mandatory = $true)][datetime]$NextUpdate, [double]$LifeDays = -1, [int]$WarningDays = 14)
    # Both numbers as doubles: with a whole number first, PowerShell takes the whole-number Min and rounds 0.4 days to none.
    $by = $NextUpdate.AddDays(-$(if ($LifeDays -gt 0) { [math]::Min([double]$WarningDays, $LifeDays * 0.25) } else { $WarningDays }))
    return [pscustomobject]@{ By = $by; Text = ('Sign the next CRL by: {0:yyyy-MM-ddTHH:mm:ssZ} (this one runs out {1:yyyy-MM-ddTHH:mm:ssZ})' -f $by, $NextUpdate) }
}

function Test-MspkiOfflineRootCrl {
    <#
    .SYNOPSIS
    For a root CA that is not an online Enterprise CA (someone has to sign and copy its CRL by hand): how long its CRL lasts and how
    much time is left before clients stop accepting everything under it.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$RootName,
        [string]$Thumbprint = '',
        $ThisUpdate = $null,
        $NextUpdate = $null,
        # The delta CRL that the base CRL names, when there is one (an offline root should have none). Windows needs both, so the one that ends first counts.
        $DeltaThisUpdate = $null,
        $DeltaNextUpdate = $null,
        [string]$CrlId = '',
        [datetime]$Now = (Get-MspkiUtcNow),
        [int]$MinimumLifetimeDays = 30,
        [int]$WarningDays = 14,
        # FINISH-1 B2 (AUDIT-6A A6A-05): whether a CA certificate found in this run was issued by this root. Without one, a CRL that
        # was not read is a note: nothing found here depends on it, and the root may belong to another PKI.
        [bool]$HasCaUnder = $true
    )
    $ids = @(@((Get-MspkiEntityId -Type 'CACertificate' -Key $Thumbprint), $CrlId) | Where-Object { $_ -and $_ -ne 'cacert:' })
    $p = @{ Category = 'CRL'; Role = 'StandaloneRoot'; Target = $RootName; RelatedCA = $RootName; Sources = @('Analysis:OfflineRoot'); Confidence = 'Confirmed' }
    $note = 'An offline root signs its CRL only when an administrator starts it. When the CRL''s next-update time passes, every client that checks revocation rejects every certificate under this root, including the issuing CAs, and the CAs under it do not start again after a restart.'
    if (($null -eq $NextUpdate -or $NextUpdate -eq '') -and -not $HasCaUnder) {
        $p.Confidence = 'Referenced'
        $p += @{ Status = 'Information'; StatusCode = 'OK'
            Notes = 'A root that is published in Active Directory without a CA of this forest under it is often the root of a partner or of another PKI, or a new root before its first CA.'
            Message = ('No CRL of the root {0} was read. No CA certificate found in this run was issued by it, so nothing found here depends on that CRL.' -f $RootName) }
        return (New-MspkiHierarchyFinding -P $p -EntityIds $ids)
    }
    if ($null -eq $NextUpdate -or $NextUpdate -eq '') {
        $p.Confidence = 'Referenced'
        $p += @{ Status = 'Warning'; StatusCode = 'PUBLICATION_FAIL'; Severity = 'High'; Notes = $note
            Message = ('No CRL of the offline root {0} was read from any location, so its lifetime cannot be checked and clients may not be able to check the issuing CAs for revocation.' -f $RootName)
            Remediation = 'Publish the root CRL to every CDP URL in the issuing CA certificates (AD and HTTP).' }
        return (New-MspkiHierarchyFinding -P $p -EntityIds $ids)
    }
    $next = ([datetime]$NextUpdate).ToUniversalTime()
    $what = 'CRL'; $also = ''; $begin = $ThisUpdate; $ev = @()
    if ($DeltaNextUpdate -and ([datetime]$DeltaNextUpdate).ToUniversalTime() -lt $next) {
        $ev = @(('Base CRL: next update {0:yyyy-MM-ddTHH:mm:ssZ}. It names a delta CRL that ends earlier; the dates below are those of the delta CRL.' -f $next))
        $next = ([datetime]$DeltaNextUpdate).ToUniversalTime(); $begin = $DeltaThisUpdate; $what = 'delta CRL'
        $also = ' The base CRL lasts longer, but it names a delta CRL, and Windows needs both.'
    }
    $life = $(if ($begin) { (($next - ([datetime]$begin).ToUniversalTime()).TotalDays) } else { -1 })
    $left = ($next - $Now).TotalDays
    $ev += @(('Next update: {0:yyyy-MM-ddTHH:mm:ssZ} ({1:N1} days left)' -f $next, $left), ('Lifetime of the {1}: {0:N1} days' -f $life, $what))
    $sign = Get-MspkiNextCrlEvidence -NextUpdate $next -LifeDays $life -WarningDays $WarningDays
    $ev += $sign.Text
    $p += @{ Evidence = $ev; Notes = $note }
    if ($left -le 0) {
        $p += @{ Status = 'Critical'; StatusCode = 'OBJECT_EXPIRED'; Severity = 'High'; Message = ('The {2} of the offline root {0} expired {1:N1} days ago.{3}' -f $RootName, -$left, $what, $also); Remediation = 'Start the offline root now, sign a new CRL, and copy it to every CDP location.' }
    }
    elseif ($ThisUpdate -and ([datetime]$ThisUpdate).ToUniversalTime() -gt $Now.ToUniversalTime().AddMinutes(10)) {
        $p += @{ Status = 'Warning'; StatusCode = 'CLOCK_SKEW'; Severity = 'Medium'; Message = ('The CRL of the offline root {0} is not valid yet: it starts on {1:yyyy-MM-dd HH:mm} UTC. Until then clients cannot use it.' -f $RootName, ([datetime]$ThisUpdate).ToUniversalTime()); Remediation = 'Compare the clock of the offline root with the clock of a domain controller, correct it, sign a new CRL and copy it to every CDP location.' }
    }
    # Warn WarningDays before expiry, but never earlier than the last quarter of a short-lived CRL (that case is the lifetime warning).
    elseif ($left -lt $(if ($life -gt 0) { [math]::Min([double]$WarningDays, $life * 0.25) } else { $WarningDays })) {
        $p += @{ Status = 'Warning'; StatusCode = 'OBJECT_EXPIRING'; Severity = 'High'; Message = ('The {2} of the offline root {0} expires in {1:N1} days, on {4:yyyy-MM-dd}: sign the next one now.{3}' -f $RootName, $left, $what, $also, $next); Remediation = 'Schedule the offline root ceremony: sign a new CRL and copy it to every CDP location before it expires.' }
    }
    elseif ($life -ge 0 -and $life -lt $MinimumLifetimeDays) {
        $p += @{ Status = 'Warning'; StatusCode = 'CONFIG_RISK'; Severity = 'Medium'; Message = ('The offline root {0} issues CRLs that last only {1:N1} days: the root must be started that often, and one missed date stops the whole hierarchy.{2}' -f $RootName, $life, $also); Remediation = 'Give the root CRL a longer validity (typically 6-12 months) with an overlap period (CRLPeriod/CRLOverlapPeriod) and no delta CRL (CRLDeltaPeriodUnits 0), and calendar the renewal.' }
    }
    else {
        $p += @{ Status = 'Pass'; StatusCode = 'OK'; Message = ('The CRL of the offline root {0} lasts {1:N0} days and has {2:N0} days left. Sign the next one by {3:yyyy-MM-dd}.' -f $RootName, $life, $left, $sign.By) }
    }
    return (New-MspkiHierarchyFinding -P $p -EntityIds $ids)
}

function Test-MspkiOnlineRootCrl {
    <#
    .SYNOPSIS
    For a root CA that is an online Enterprise CA with other CAs under it: how long those CAs can start and be trusted when the root is off
    or cannot publish. That is how long the root's CRL lasts, because a CA checks its own certificate each time its service starts. A root
    that is not an online Enterprise CA has its own check (Test-MspkiOfflineRootCrl). Returns nothing when no CA is under the root or when
    its CRL was not read (the findings of its addresses say so).
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$RootName,
        [string]$Thumbprint = '',
        $ThisUpdate = $null,
        $NextUpdate = $null,
        $DeltaThisUpdate = $null,
        $DeltaNextUpdate = $null,
        [AllowEmptyCollection()][string[]]$CasUnder = @(),
        [string]$CrlId = '',
        [datetime]$Now = (Get-MspkiUtcNow),
        # Microsoft's Best Practices Analyzer asks for at least 30 days on a stand-alone root.
        [int]$MinimumLifetimeDays = 30,
        [int]$WarningDays = 14
    )
    if (@($CasUnder | Where-Object { $_ }).Count -eq 0 -or -not $ThisUpdate -or -not $NextUpdate) { return $null }
    $next = ([datetime]$NextUpdate).ToUniversalTime()
    $life = ($next - ([datetime]$ThisUpdate).ToUniversalTime()).TotalDays
    $under = @($CasUnder | Where-Object { $_ } | Sort-Object -Unique) -join ', '
    $span = { param([double]$d) if ($d -lt 2) { '{0:N0} hours' -f ($d * 24) } else { '{0:N1} days' -f $d } }
    $lasts = & $span $life
    $ends = $next
    $why = ''
    $ev = @(('Base CRL: lasts {0}. Next update: {1:yyyy-MM-ddTHH:mm:ssZ} ({2})' -f $lasts, $next, $(if ($next -gt $Now) { (& $span ($next - $Now).TotalDays) + ' left' } else { 'expired' })))
    if ($DeltaThisUpdate -and $DeltaNextUpdate) {
        $dn = ([datetime]$DeltaNextUpdate).ToUniversalTime()
        $deltaLife = ($dn - ([datetime]$DeltaThisUpdate).ToUniversalTime()).TotalDays
        $ev += ('Delta CRL: lasts {0}. Next update: {1:yyyy-MM-ddTHH:mm:ssZ}' -f (& $span $deltaLife), $dn)
        # Seen on a real CA: with the delta CRL expired and the base CRL still valid, Certificate Services of the CA below did not start (0x80092013).
        if ($deltaLife -lt $life) { $why = (' Its base CRL lasts {0}, but it names a delta CRL that lasts only {1}, and Windows needs both.' -f $lasts, (& $span $deltaLife)); $life = $deltaLife; $lasts = & $span $life }
        if ($dn -lt $ends) { $ends = $dn }
    }
    $ev += (Get-MspkiNextCrlEvidence -NextUpdate $ends -LifeDays $life).Text
    $ev += ('CA(s) under this root: {0}' -f $under)
    $p = @{ Category = 'CRL'; Role = 'EnterpriseRoot'; Target = $RootName; RelatedCA = $RootName; Sources = @('Analysis:RootOutage'); Confidence = 'Confirmed'; Evidence = $ev
        Notes = 'A CA checks the revocation of its own certificate each time its service starts. For that it needs a CRL of the CA above it that is still valid, and the delta CRL too when the base CRL names one; the CA above it does not have to be on.' }
    # CHECK-5 C5-02: what is left of the CRL decides, not how long it was made to last.
    $starts = ([datetime]$ThisUpdate).ToUniversalTime(); $leftDays = ($ends - $Now.ToUniversalTime()).TotalDays
    $which = $(if ($DeltaThisUpdate -and $DeltaNextUpdate -and $ends -lt $next) { 'delta CRL' } else { 'CRL' })
    if ($starts -gt $Now.ToUniversalTime().AddMinutes(10)) {
        $p += @{ Status = 'Warning'; StatusCode = 'CLOCK_SKEW'; Severity = 'Medium'
            Message = ('The CRL of the root CA {0} is not valid yet: it starts on {1:yyyy-MM-dd HH:mm} UTC. Until then the CAs under it ({2}) cannot use it when they start, and clients cannot use it to check them.' -f $RootName, $starts, $under)
            Remediation = 'Compare the clock of the root with the clock of a domain controller, correct the wrong one, then publish a new CRL on the root.' }
    }
    elseif ($leftDays -le 0) {
        $p += @{ Status = 'Critical'; StatusCode = 'OBJECT_EXPIRED'; Severity = 'High'
            Message = ('The {3} of the root CA {0} ran out on {1:yyyy-MM-dd HH:mm} UTC: the CAs under it ({2}) do not start again after a restart, and clients that check revocation reject their certificates.' -f $RootName, $ends, $under, $which)
            Remediation = 'On the root: check that Certificate Services runs, publish a new CRL, and check that it arrives at every address in the certificates of the CAs under it.' }
    }
    elseif ($life -lt $MinimumLifetimeDays) {
        $p += @{ Status = 'Warning'; StatusCode = 'CONFIG_RISK'; Severity = 'Low'
            Message = ('The root CA {0} signs CRLs that last only {1}.{3} If the root is off, or cannot publish, for longer than that, the CAs under it ({2}) do not start again after a restart, and clients that check revocation reject their certificates.' -f $RootName, $lasts, $under, $why)
            Remediation = 'On the root: a base CRL period of 6 to 12 months and no delta CRL, then publish a new CRL.' }
    }
    elseif ($leftDays -lt $WarningDays) {
        # The normal end of the period: a root that is on publishes the next CRL by itself. Not a fault, and no promise either.
        $p += @{ Status = 'Information'; StatusCode = 'OBJECT_EXPIRING'
            Message = ('The CRL of the root CA {0} was made to last {1:N0} days and has {2} left, until {3:yyyy-MM-dd HH:mm} UTC. A root that is on publishes the next one by itself. If it is off now, the CAs under it ({4}) can start and be checked only until then.' -f $RootName, $life, (& $span $leftDays), $ends, $under) }
    }
    else { $p += @{ Status = 'Pass'; StatusCode = 'OK'; Message = ('The CRL of the root CA {0} lasts {1:N0} days and has {2:N0} days left: the CAs under it ({3}) can start and be checked until {4:yyyy-MM-dd} while the root is off.' -f $RootName, $life, $leftDays, $under, $ends) } }
    return (New-MspkiHierarchyFinding -P $p -EntityIds @(@((Get-MspkiEntityId -Type 'CACertificate' -Key $Thumbprint), $CrlId) | Where-Object { $_ -and $_ -ne 'cacert:' }))
}

function Test-MspkiOcspResponderUse {
    <#
    .SYNOPSIS
    An Online Responder (OCSP) answering on a CA host's standard /ocsp/ path but named in no certificate and no CA property: Warning.
    Referenced: Pass. No responder (404 or no connection): nothing.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$HostName,
        [Parameter(Mandatory = $true)]$Http,
        [AllowEmptyCollection()][string[]]$OcspUrls = @(),
        [string[]]$EntityIds = @(),
        # F4-01 (FIX-5 B3): Enterprise CAs whose URL settings could not be read in this run: whether they name this responder is not known.
        [AllowEmptyCollection()][string[]]$UnreadCas = @(),
        # F4-02 (FIX-5 B3): findings of the real OCSP requests (stage Probe). A 503 they already report on this host is not reported twice.
        [AllowEmptyCollection()][object[]]$ProbeFindings = @()
    )
    $present = ([int]$Http.HttpStatus -ge 200 -and [int]$Http.HttpStatus -ne 404)
    if (-not $present) { return $null }
    $refs = @($OcspUrls | Where-Object { (ConvertTo-MspkiNormalizedUrl -Url $_).Host -eq $HostName.ToLowerInvariant() })
    if ($refs.Count -gt 0 -and [int]$Http.HttpStatus -eq 503) {
        $same = @($ProbeFindings | Where-Object { $_ -and [string]$_.Category -eq 'OCSP' -and [string]$_.Stage -eq 'Probe' -and [string]$_.StatusCode -eq 'SERVICE_FAILING' -and [string]$_.Endpoint -and
                (ConvertTo-MspkiNormalizedUrl -Url ([string]$_.Endpoint)).Host -eq $HostName.ToLowerInvariant() })
        if ($same.Count -gt 0) { return $null }
    }
    $ev = @(('GET {0}: HTTP {1} after {2} ms (anonymous; any answer other than 404 means the /ocsp/ application exists)' -f $Http.Url, $Http.HttpStatus, $Http.ElapsedMs), ('OCSP URLs in certificates and CA properties: {0}' -f $(if (@($OcspUrls).Count) { ($OcspUrls -join ', ') } else { 'none' })))
    # FIX-1 item 2.5 (PD-8), A5-20: a responder that returns a server error is "installed", not "answering". The status is the status
    # line this computer received; checked in the lab against an independent client. The web server's own log recorded 200 for the same
    # requests, because the responder's handler fails after the log status is set: the log is not what the client got.
    $failing = ([int]$Http.HttpStatus -ge 500)
    if ($failing) { $ev += ('HTTP {0} is the status line this computer received. The web server''s own log can show 200 for the same request (seen with an Online Responder that has no revocation configuration); what the client receives is what counts.' -f $Http.HttpStatus) }
    $p = @{ Category = 'OCSP'; Role = 'OCSPEndpoint'; Target = $HostName; Endpoint = $Http.Url; Sources = @('HTTP:StandardPath', 'Analysis:OcspUse'); Evidence = $ev }
    if ($refs.Count -gt 0 -and [int]$Http.HttpStatus -eq 503) {
        # FIX-2 C3 (F2-02): a responder that certificates name but whose address answers 503 is down for every client (its application pool
        # or web site is stopped). 503 is unambiguous, unlike the 500 that a plain request gets from a working responder.
        $p += @{ Status = 'Warning'; StatusCode = 'SERVICE_FAILING'; Severity = 'High'; Confidence = 'Confirmed'
            Message = ('The OCSP responder on {0} is named in {1} OCSP URL(s) but its address answers HTTP 503 (service unavailable): no client gets an OCSP answer, so clients fall back to the CRLs or fail.' -f $HostName, $refs.Count)
            Notes = 'HTTP 503 comes from IIS when the application pool behind /ocsp (OCSPISAPIAppPool) or the web site is stopped, or rapid-fail protection stopped the pool.' }
    }
    elseif ($refs.Count -gt 0 -and $failing) {
        # FIX-2 C3 (F2-01): a plain GET of /ocsp/ is not an OCSP request; a working responder answers it with 500 too, so the run cannot tell
        # a working responder from one whose service is stopped. It says so instead of calling it healthy.
        $p += @{ Status = 'Information'; StatusCode = 'OK'; Confidence = 'Confirmed'
            Message = ('The OCSP responder on {0} is named in {1} OCSP URL(s), so clients use it. A plain request to /ocsp/ answers HTTP {2} whether the responder works or not, so whether it answers OCSP requests was not tested by it; a real OCSP request to each responder address checks that (a separate finding).' -f $HostName, $refs.Count, $Http.HttpStatus) }
    }
    elseif ($refs.Count -gt 0 -and [int]$Http.HttpStatus -ge 400) {
        $p += @{ Status = 'Information'; StatusCode = 'OK'; Confidence = 'Confirmed'
            Message = ('The OCSP responder on {0} is named in {1} OCSP URL(s), so clients use it, but a plain request to /ocsp/ is refused with HTTP {2}. A real OCSP request to each responder address shows whether clients get an answer (a separate finding).' -f $HostName, $refs.Count, $Http.HttpStatus) }
    }
    elseif ($refs.Count -gt 0) {
        $p += @{ Status = 'Pass'; StatusCode = 'OK'; Confidence = 'Confirmed'; Message = ('The OCSP responder on {0} is named in {1} OCSP URL(s), so clients use it.' -f $HostName, $refs.Count) }
    }
    elseif (@($UnreadCas | Where-Object { $_ }).Count -gt 0) {
        # F4-01: the URL settings of a CA that could not be read are not known, so "nobody names it" is not known either.
        $un = @($UnreadCas | Where-Object { $_ } | Select-Object -Unique)
        $p += @{ Status = 'Information'; StatusCode = 'NOT_DISCOVERED'; Confidence = 'Unknown'
            Message = ('An OCSP responder (Online Responder) answers on {0} (HTTP {1}). No certificate or CA read in this run names it, but the URL settings of {2} could not be read (see the CA finding), so whether {3} it is not known.' -f $HostName, $Http.HttpStatus, ($un -join ', '), $(if ($un.Count -eq 1) { 'that CA names' } else { 'one of those CAs names' }))
            Notes = 'Run the check again when the CA answers: then its OCSP setting is read and this responder is either named (in use) or reported as unused.' }
    }
    else {
        $p += @{ Status = 'Warning'; StatusCode = 'CONFIG_MISMATCH'; Severity = 'Low'; Confidence = 'Inferred'
            Message = $(if ($failing) { 'An OCSP responder (Online Responder) is installed on {0} but returns a server error (HTTP {1}), and no certificate or CA names it: no client will ever ask it.' -f $HostName, $Http.HttpStatus }
                else { 'An OCSP responder (Online Responder) answers on {0}, but no certificate or CA names it: no client will ever ask it.' -f $HostName })
            Notes = ('HTTP {0} on the standard /ocsp/ path of a proven PKI host. Clients only use OCSP when the certificate''s AIA extension contains an OCSP URL; none does here. Either the role was installed and never finished, or the CA''s AIA OCSP setting was removed. A responder nobody uses still needs patching, its signing certificate renewed, and it can give a false sense that revocation is fast.' -f $Http.HttpStatus)
            Remediation = 'Either finish it: add http://<host>/ocsp to the CA''s Extensions tab ("Include in the online certificate status protocol (OCSP) extension"), configure a revocation configuration and an OCSP Response Signing template, and re-issue; or remove the Online Responder role from this host.' }
    }
    $f = New-MspkiHierarchyFinding -P $p -EntityIds $EntityIds
    # FIX-6 (Part C): a 503 that the HTTP driver sent itself confirms that the pool behind /ocsp is not running (D23).
    $drv = $(if ($refs.Count -gt 0) { Get-MspkiHttpDriverUnavailable -Http $Http } else { '' })
    if ($drv) { $f.Evidence = @($f.Evidence) + @($drv); Add-MspkiConfirmedCause -Finding $f -Cause 'ocsp-pool-stopped' -Evidence $drv }
    return $f
}

function Test-MspkiTlsResetEndpoint {
    <#
    .SYNOPSIS
    HTTPS endpoints that accept TCP but close the TLS handshake before sending a certificate (from the probe cache): Warning each.
    #>
    [CmdletBinding()]
    param([AllowEmptyCollection()][object[]]$TlsResults = @(), [hashtable]$HostCategory = @{})
    $out = New-Object System.Collections.ArrayList
    foreach ($t in @($TlsResults | Where-Object { $_ -and $_.ServerClosed })) {
        $h = ([string]$t.Target -split ':')[0]
        $cat = $(if ($HostCategory.ContainsKey($h)) { $HostCategory[$h] } else { 'Hierarchy' })
        [void]$out.Add((New-MspkiHierarchyFinding -EntityIds @((Get-MspkiEntityId -Type 'Host' -Key $h)) -P @{
            Category = $cat; Role = 'Computer'; Target = $t.Target; Endpoint = ('https://{0}/' -f $t.Target)
            Status = 'Warning'; StatusCode = 'TLS_HANDSHAKE_FAIL'; Severity = 'Low'; Confidence = 'Confirmed'; Sources = @('Probe:TLS')
            Layers = @{ TcpStatus = 'Pass'; TlsStatus = 'Fail' }
            Message = ('{0} accepts TCP connections but closes every TLS handshake before sending a certificate.' -f $t.Target)
            Evidence = @(('TLS protocols offered: {0}' -f $t.OfferedProtocols), ('Error: {0}' -f $t.Error), ('Time: {0} ms' -f $t.ElapsedMs))
            Notes = 'Usually an HTTPS binding with no server certificate, a certificate whose private key the web server cannot use, or no TLS version/cipher in common. Nothing that needs HTTPS on this host can work (web enrollment over SSL, CES/CEP, HTTPS AIA/CDP/OCSP). Plain HTTP AIA/CDP is not affected.'
            Remediation = 'On that host (owner): IIS Manager > site > Bindings > https: select a valid server certificate for the host name, or remove the https binding if nothing uses it. "netsh http show sslcert" lists the bindings.' }))
    }
    return $out.ToArray()
}

function Test-MspkiSanDnsName {
    <#
    .SYNOPSIS
    Every DNS name in a certificate's Subject Alternative Name must resolve: a name without a DNS record is an alias nobody can use.
    One Warning per missing name; a Pass when all names resolve.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$Subject,
        [Parameter(Mandatory = $true)][string]$Thumbprint,
        [Parameter(Mandatory = $true)][string]$Where,
        [AllowEmptyCollection()][string[]]$Names = @(),
        # name -> DNS result { Status, StatusCode, Addresses, Error }
        [hashtable]$Dns = @{},
        [string]$EntityId = '',
        # FIX-6 (AUDIT-6A A6A-17): the DNS domains of this forest. A name outside them that this computer cannot resolve (a partner or the
        # other forest of a trust, resolvable only there) is Information, not a Warning: its failure here proves no fault.
        [string[]]$ForestDomains = @()
    )
    $out = New-Object System.Collections.ArrayList
    $names = @($Names | Where-Object { $_ -and $_ -notlike '*`**' })
    if ($names.Count -eq 0) { return , $out.ToArray() }
    $missing = @($names | Where-Object { $Dns.ContainsKey($_) -and $Dns[$_].StatusCode -eq 'DNS_FAIL' })
    # LAB-7 (seen from the other domain of a forest): a short name has no DNS record of its own; Windows finds it with a DNS suffix. When the same
    # certificate holds the full name and that one resolves, the short form is no missing alias.
    $short = @{}
    foreach ($m in @($missing | Where-Object { -not ([string]$_).Contains('.') })) {
        $full = @($names | Where-Object { $_ -like ($m + '.*') -and $Dns.ContainsKey($_) -and [string]$Dns[$_].StatusCode -eq 'OK' })
        if ($full.Count -gt 0) { $short[$m] = [string]$full[0] }
    }
    $missing = @($missing | Where-Object { -not $short.ContainsKey($_) })
    $roots = @($ForestDomains | Where-Object { $_ } | ForEach-Object { ([string]$_).Trim().TrimEnd('.').ToLowerInvariant() })
    $base = @{ Category = 'Hierarchy'; Role = 'Computer'; Sources = @('Certificate:SubjectAltName', 'DNS'); Confidence = 'Confirmed' }
    foreach ($n in $missing) {
        $p = $base.Clone()
        $ln = ([string]$n).ToLowerInvariant()
        if ($roots.Count -gt 0 -and $ln.Contains('.') -and @($roots | Where-Object { $ln -eq $_ -or $ln.EndsWith('.' + $_) }).Count -eq 0) {
            $p += @{ Target = $n; Status = 'Information'; StatusCode = 'DNS_FAIL'; Layers = @{ DnsStatus = 'Fail' }
                Message = ('The certificate {0} ({1}) names {2}, a name outside this forest''s DNS domains ({3}) that this computer cannot resolve. Not judged: such a name usually belongs to a partner or to the other forest of a trust and resolves only there.' -f $Subject, $Where, $n, ($roots -join ', '))
                Evidence = @(('Certificate: {0} [{1}]' -f $Subject, $Thumbprint), ('Where: {0}' -f $Where), ('All SAN DNS names: {0}' -f ($names -join ', ')), ('DNS {0}: {1}' -f $n, $Dns[$n].Error), ('DNS domains of this forest: {0}' -f ($roots -join ', '))) }
            [void]$out.Add((New-MspkiHierarchyFinding -P $p -EntityIds @(@($EntityId, (Get-MspkiEntityId -Type 'Host' -Key $n)) | Where-Object { $_ })))
            continue
        }
        $p += @{ Target = $n; Status = 'Warning'; StatusCode = 'DNS_FAIL'; Severity = 'Low'; Layers = @{ DnsStatus = 'Fail' }
            Message = ('The certificate {0} ({1}) names {2} in its Subject Alternative Name, but {2} has no DNS record.' -f $Subject, $Where, $n)
            Evidence = @(('Certificate: {0} [{1}]' -f $Subject, $Thumbprint), ('Where: {0}' -f $Where), ('All SAN DNS names: {0}' -f ($names -join ', ')), ('DNS {0}: {1}' -f $n, $Dns[$n].Error))
            Notes = 'Clients that use this name cannot reach the service, and the name still widens what the certificate is valid for. It is usually a planned alias that was never created, or one that was removed.'
            Remediation = ('Create the DNS record for {0} if the alias is meant to be used; otherwise leave it out of the next request or renewal of this certificate.' -f $n) }
        [void]$out.Add((New-MspkiHierarchyFinding -P $p -EntityIds @(@($EntityId, (Get-MspkiEntityId -Type 'Host' -Key $n)) | Where-Object { $_ })))
    }
    # A lookup that got no answer (a time-out) says nothing about the name: it neither resolves nor is it missing.
    $open = @($names | Where-Object { $Dns.ContainsKey($_) -and [string]$Dns[$_].StatusCode -notin @('OK', 'DNS_FAIL') })
    if ($open.Count -gt 0) {
        $p = $base.Clone()
        $p += @{ Target = ('{0} ({1})' -f $Subject, $Thumbprint); Status = 'Information'; StatusCode = 'DNS_FAIL'; Message = ('Whether every DNS name in the certificate {0} ({1}) resolves is not known: the name server gave no answer for {2}.' -f $Subject, $Where, ($open -join ', '))
            Evidence = @($open | ForEach-Object { 'DNS {0}: {1} {2}' -f $_, $Dns[$_].StatusCode, $Dns[$_].Error }) }
        [void]$out.Add((New-MspkiHierarchyFinding -P $p -EntityIds @(@($EntityId) | Where-Object { $_ })))
    }
    if ($missing.Count -eq 0 -and $open.Count -eq 0 -and @($names | Where-Object { $Dns.ContainsKey($_) }).Count -gt 0) {
        $p = $base.Clone()
        $p += @{ Target = ('{0} ({1})' -f $Subject, $Thumbprint); Status = 'Pass'; StatusCode = 'OK'; Message = ('Every {3}DNS name in the certificate {0} ({1}) resolves: {2}.' -f $Subject, $Where, (@($names | Where-Object { -not $short.ContainsKey($_) }) -join ', '), $(if ($short.Count) { 'full ' } else { '' }))
            Evidence = @($short.Keys | Sort-Object | ForEach-Object { '{0}: a short name; this computer finds no address for it, because Windows looks for it only in its own DNS domains. The full name {1} is in the same certificate and resolves.' -f $_, $short[$_] }) }
        [void]$out.Add((New-MspkiHierarchyFinding -P $p -EntityIds @(@($EntityId) | Where-Object { $_ })))
    }
    return $out.ToArray()
}

function Get-MspkiLocalIssuedCertificate {
    <#
    .SYNOPSIS
    Public certificates in LocalMachine\My that a discovered CA issued (AKI = a CA certificate's SKI). Read-only store access; private
    keys are never touched.
    #>
    [CmdletBinding()]
    param([AllowEmptyCollection()][string[]]$IssuerKeyIds = @())
    $keys = @($IssuerKeyIds | ForEach-Object { ConvertTo-MspkiKeyIdHex $_ } | Where-Object { $_ })
    if ($keys.Count -eq 0) { return @() }
    $store = New-Object System.Security.Cryptography.X509Certificates.X509Store('My', [System.Security.Cryptography.X509Certificates.StoreLocation]::LocalMachine)
    $list = New-Object System.Collections.ArrayList
    try {
        $store.Open([System.Security.Cryptography.X509Certificates.OpenFlags]'ReadOnly, OpenExistingOnly')
        foreach ($c in $store.Certificates) {
            $pub = New-MspkiCertificate -Bytes $c.RawData
            $aki = ConvertTo-MspkiKeyIdHex (Get-MspkiCertificateAuthorityKeyId -Certificate $pub)
            if ($aki -and $keys -contains $aki) { [void]$list.Add($pub) }
        }
    }
    finally { $store.Close() }
    return @($list)
}

function Get-MspkiIssuedCertificateUrlSource {
    <#
    .SYNOPSIS
    FIX-6 (AUDIT-6B A6B-40): the AIA and CDP addresses of a CA that could not be read, taken from a certificate it issued that this run
    holds (this computer's certificates, server certificates seen in TLS handshakes): only one whose signature verifies with a
    certificate of that CA, the newest such one. $null when there is none. Pure.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$CAName,
        [AllowEmptyCollection()][object[]]$CACertificates = @(),
        # { Certificate; Where }
        [AllowEmptyCollection()][object[]]$Candidates = @()
    )
    $cas = @($CACertificates | Where-Object { $null -ne $_ })
    if ($cas.Count -eq 0) { return $null }
    $byKey = @{}
    foreach ($c in $cas) { $k = ConvertTo-MspkiKeyIdHex (Get-MspkiCertificateSubjectKeyId -Certificate $c); if ($k) { $byKey[$k] = $c } }
    foreach ($x in @($Candidates | Where-Object { $null -ne $_ -and $null -ne $_.Certificate } | Sort-Object -Property @{ Expression = { $_.Certificate.NotBefore }; Descending = $true })) {
        $c = $x.Certificate
        if (@($cas | Where-Object { $_.Thumbprint -eq $c.Thumbprint }).Count -gt 0) { continue }
        $aki = ConvertTo-MspkiKeyIdHex (Get-MspkiCertificateAuthorityKeyId -Certificate $c)
        $issuers = $(if ($aki -and $byKey.ContainsKey($aki)) { @($byKey[$aki]) } else { @($cas | Where-Object { $_.Subject -eq $c.Issuer }) })
        $ok = $null
        foreach ($i in $issuers) { $v = Test-MspkiSignature -SignedBytes $c.RawData -Issuer $i; if ($v.Valid -eq $true) { $ok = $i; break } }
        if ($null -eq $ok) { continue }
        $u = @(Get-MspkiCertificateUrl -Certificate $c | ForEach-Object { $_ })
        $aia = @($u | Where-Object { $_.Kind -eq 'AIA' } | ForEach-Object { [string]$_.Url } | Select-Object -Unique)
        $cdp = @($u | Where-Object { $_.Kind -eq 'CDP' } | ForEach-Object { [string]$_.Url } | Select-Object -Unique)
        if ($aia.Count + $cdp.Count -eq 0) { continue }
        return [pscustomobject]@{ AIA = $aia; CDP = $cdp; Ids = @()
            From = ('certificate {0} ({1}) issued by {2}, {3}; its signature verified with the CA certificate in this run (the CA itself could not be read)' -f $c.Subject, $c.Thumbprint, $CAName, $x.Where) }
    }
    return $null
}

function Invoke-MspkiHierarchyAnalysis {
    <#
    .SYNOPSIS
    Runs the hierarchy checks on the discovered data, the probe results already in the cache and the entity graph.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]$Discovery,
        [AllowEmptyCollection()][object[]]$Findings = @(),
        [int]$TimeoutSeconds = 5,
        [switch]$SkipNetwork
    )
    $out = New-Object System.Collections.ArrayList
    $inv = $Discovery.Inventory
    $entries = @(Get-MspkiDiscoveredCertificateEntry -Discovery $Discovery)
    $now = (Get-MspkiUtcNow)
    $ms = $TimeoutSeconds * 1000

    # Generations with their parents (by key id, else by name).
    $gens = foreach ($e in $entries) {
        $c = $e.Certificate
        $ski = ConvertTo-MspkiKeyIdHex (Get-MspkiCertificateSubjectKeyId -Certificate $c)
        $aki = ConvertTo-MspkiKeyIdHex (Get-MspkiCertificateAuthorityKeyId -Certificate $c)
        [pscustomobject]@{ Thumbprint = $c.Thumbprint; Subject = $c.Subject; Issuer = $c.Issuer; NotBefore = $c.NotBefore.ToUniversalTime(); NotAfter = $c.NotAfter.ToUniversalTime()
            KeyAlgorithm = $e.Info.KeyAlgorithm; KeySize = $e.Info.KeySize; KeyText = $(if ($null -ne $e.Info.PSObject.Properties['KeyText']) { [string]$e.Info.KeyText } else { '' }); SignatureAlgorithm = $c.SignatureAlgorithm.FriendlyName; SignatureOid = $c.SignatureAlgorithm.Value
            SelfIssued = [bool]$e.Info.SelfIssued; Lifecycle = $e.Lifecycle; LifecycleConfidence = $e.LifecycleConfidence; LifecycleBasis = $e.LifecycleBasis
            CAVersion = [string]$e.Info.CAVersion; CertIndex = $e.Info.CertIndex; CAName = $e.CAName; Ski = $ski; Aki = $aki; Certificate = $c
            InAIA = [bool]$e.InAIA; InNTAuth = [bool]$e.InNTAuth; Parents = @(); Role = $(if ($null -ne $e.PSObject.Properties['Role']) { [string]$e.Role } else { '' })
            Leftover = ($null -ne $e.PSObject.Properties['Leftover'] -and [bool]$e.Leftover)
            Lookalike = ($null -ne $e.PSObject.Properties['Lookalike'] -and [bool]$e.Lookalike); LookalikeOf = $(if ($null -ne $e.PSObject.Properties['LookalikeOf']) { [string]$e.LookalikeOf } else { '' })
            LookalikeBy = $(if ($null -ne $e.PSObject.Properties['LookalikeBy']) { [string]$e.LookalikeBy } else { '' })
            InCertificationAuthorities = ($null -ne $e.PSObject.Properties['InCertificationAuthorities'] -and [bool]$e.InCertificationAuthorities) }
    }
    $gens = @($gens)
    foreach ($g in $gens) {
        if ($g.SelfIssued) { continue }
        $g.Parents = @($gens | Where-Object { $_.Thumbprint -ne $g.Thumbprint -and (($g.Aki -and $_.Ski -eq $g.Aki) -or (-not $g.Aki -and $_.Subject -eq $g.Issuer -and -not $_.Lookalike)) })
    }
    foreach ($f in (Test-MspkiCaGeneration -Generations $gens -Now $now)) { [void]$out.Add($f) }
    foreach ($f in (Test-MspkiCaLookalike -Generations $gens -Now $now)) { [void]$out.Add($f) }
    # FIX-4C (C4B-08): with what this run read of the forest's Enterprise CAs, so a CA that is gone but still trusted for sign-in is said.
    $owners = $null
    if ([bool]$inv.AdRead) { $owners = Get-MspkiNtAuthOwnerInfo -Inventory $inv -Findings @($Findings) }
    foreach ($f in (Test-MspkiNtAuthAiaMatch -CACertificates $gens -Now $now -Owners $owners)) { [void]$out.Add($f) }

    # URL design and retrieval order, per issuing CA: from the certificates it issued (exact order) and from its own URL properties.
    $urlOutcome = Get-MspkiRetrievalOutcome -Findings @($Findings)
    $issuers = @{}
    foreach ($g in @($gens | Where-Object { -not $_.SelfIssued -and $_.NotAfter -gt $now })) {
        $par = @($g.Parents) | Select-Object -First 1
        $iname = $(if ($null -ne $par -and $par.CAName) { $par.CAName } else { Get-MspkiShortName $g.Issuer })
        if (-not $issuers.ContainsKey($iname)) { $issuers[$iname] = @{ AIA = @(); CDP = @(); From = ''; Ids = @() } }
        $u = @(Get-MspkiCertificateUrl -Certificate $g.Certificate | ForEach-Object { $_ })
        $issuers[$iname].AIA += @($u | Where-Object { $_.Kind -eq 'AIA' } | ForEach-Object { $_.Url } | Where-Object { $issuers[$iname].AIA -notcontains $_ })
        $issuers[$iname].CDP += @($u | Where-Object { $_.Kind -eq 'CDP' } | ForEach-Object { $_.Url } | Where-Object { $issuers[$iname].CDP -notcontains $_ })
        if (-not $issuers[$iname].From) { $issuers[$iname].From = ('certificate {0} ({1}) issued by {2}' -f $g.Subject, $g.Thumbprint, $iname) }
    }
    $live = @{}
    if ($null -ne $Discovery.PSObject.Properties['CAProperties'] -and $Discovery.CAProperties -is [hashtable]) { $live = $Discovery.CAProperties }
    $ocspUrls = @(@($inv.Leads) | Where-Object { $_ -and $_.Kind -eq 'OCSP' } | ForEach-Object { $_.Url })
    foreach ($ca in @($inv.EnterpriseCAs | Where-Object { $_ })) {
        if (-not $live.ContainsKey($ca.Name)) { continue }
        $cur = @($live[$ca.Name].SigningCertificates) | Select-Object -Last 1
        if ($null -eq $cur) { continue }
        if (-not $issuers.ContainsKey($ca.Name)) { $issuers[$ca.Name] = @{ AIA = @(); CDP = @(); From = ''; Ids = @() } }
        $issuers[$ca.Name].LiveAIA = @($cur.AiaUrls | Where-Object { $_ }); $issuers[$ca.Name].LiveCDP = @($cur.CdpUrls | Where-Object { $_ })
        if ($issuers[$ca.Name].AIA.Count -eq 0) { $issuers[$ca.Name].AIA = @($cur.AiaUrls | Where-Object { $_ }) }
        if ($issuers[$ca.Name].CDP.Count -eq 0) { $issuers[$ca.Name].CDP = @($cur.CdpUrls | Where-Object { $_ }) }
        if (-not $issuers[$ca.Name].From) { $issuers[$ca.Name].From = ('URL properties of {0} (what it writes into the certificates it issues)' -f $ca.Name) }
        $ocspUrls += @($cur.OcspUrls | Where-Object { $_ })
    }
    # FIX-2 B7 (N1-04): an Enterprise CA that could not be read and issued no certificate this run saw has no URL list to judge. Say so,
    # so a run with a CA down does not look as if its AIA/CDP design were fine.
    # FIX-6 (AUDIT-6B A6B-40): before saying so, look for a certificate it issued that this run holds (this computer's certificates, server
    # certificates seen in TLS handshakes) and whose signature verifies with the CA's certificate: it carries the same addresses.
    $down = @(@($inv.EnterpriseCAs) | Where-Object { $_ -and $_.Name -and -not $live.ContainsKey($_.Name) -and -not $issuers.ContainsKey($_.Name) })
    if ($down.Count -gt 0) {
        $cand = New-Object System.Collections.ArrayList
        foreach ($t in @(Get-MspkiProbeCacheEntryList -Prefix 'tls|')) {
            if ($null -ne $t.PSObject.Properties['ServerCertificate'] -and $null -ne $t.ServerCertificate) { [void]$cand.Add([pscustomobject]@{ Certificate = $t.ServerCertificate; Where = ('served by {0} in this run' -f $t.Target) }) }
        }
        try {
            $keys = @($gens | Where-Object { $n = $_.CAName; @($down | Where-Object { $_.Name -eq $n }).Count -gt 0 } | ForEach-Object { $_.Ski } | Where-Object { $_ })
            foreach ($c in @(Get-MspkiLocalIssuedCertificate -IssuerKeyIds $keys)) { [void]$cand.Add([pscustomobject]@{ Certificate = $c; Where = 'found in LocalMachine\My on this computer' }) }
        }
        catch { Write-MspkiLog -Level Warning -Message ('Local machine certificates not read: {0}' -f $_.Exception.Message) }
        foreach ($ca in $down) {
            $cc = @($gens | Where-Object { $_.CAName -eq $ca.Name } | ForEach-Object { $_.Certificate } | Where-Object { $null -ne $_ })
            $src = Get-MspkiIssuedCertificateUrlSource -CAName $ca.Name -CACertificates $cc -Candidates @($cand)
            if ($null -ne $src) { $issuers[$ca.Name] = @{ AIA = @($src.AIA); CDP = @($src.CDP); From = $src.From; Ids = @() } }
        }
    }
    foreach ($ca in @($inv.EnterpriseCAs | Where-Object { $_ -and $_.Name })) {
        if ($live.ContainsKey($ca.Name) -or $issuers.ContainsKey($ca.Name)) { continue }
        [void]$out.Add((New-MspkiHierarchyFinding -P @{ Category = 'AIA'; Role = 'AIAEndpoint'; Target = [string]$ca.Name; RelatedCA = [string]$ca.Name
            Status = 'Information'; StatusCode = 'NOT_TESTED'; Confidence = 'Confirmed'; Sources = @('Analysis:Hierarchy')
            Message = ('The AIA and CDP design of {0} was not judged in this run: the addresses it writes into new certificates are read from the CA itself, which could not be read (see the CA finding), and no certificate it issued, with a signature that verifies, was found on this computer or among the server certificates this run saw.' -f $ca.Name)
            Evidence = @('Needed: the CA''s URL settings (read from the CA) or a certificate the CA issued (it carries the addresses).', 'Earlier runs, when the CA could be read, show the design; it does not change while the CA is down.') }))
    }
    foreach ($iname in @($issuers.Keys | Sort-Object)) {
        $i = $issuers[$iname]
        $caId = Get-MspkiCAIdByName -Name $iname
        foreach ($k in @('AIA', 'CDP')) {
            $ids = @(@($caId) + @($i[$k] | ForEach-Object { Get-MspkiEndpointEntityId -Url $_ }) | Where-Object { $_ })
            $own = 'URL properties of {0} (what it writes into the certificates it issues)' -f $iname
            $pb = Get-MspkiPublicationBasis -Kind $k -Urls @($i[$k]) -From ([string]$i.From) -CaUrls @($i['Live' + $k]) -CaFrom $own
            $f = Test-MspkiPublicationProtocol -IssuerName $iname -Kind $k -Urls $pb.Urls -Sources @('Analysis:Hierarchy', $pb.From) -EntityIds $ids -UrlOutcome $urlOutcome -SkipNetwork:$SkipNetwork -Basis $pb.Basis
            if ($null -ne $f) { $f.Evidence = [string[]](@($f.Evidence) + ('From: {0}' -f $pb.From) + @($pb.Note | Where-Object { $_ })); [void]$out.Add($f) }
            $f = Test-MspkiRetrievalOrder -IssuerName $iname -Kind $k -Urls @($i[$k]) -UrlOutcome $urlOutcome -From $i.From -EntityIds $ids
            if ($null -ne $f) { [void]$out.Add($f) }
        }
    }

    # Offline roots: a root that is not an Enterprise CA of this forest. A root that is one, with CAs under it, has the check of an online root.
    $enterpriseNames = @($inv.EnterpriseCAs | ForEach-Object { $_.Name; $_.CommonName })
    foreach ($g in @($gens | Where-Object { $_.SelfIssued -and $_.NotAfter -gt $now })) {
        $name = $(if ($g.CAName) { $g.CAName } else { Get-MspkiShortName $g.Subject })
        $crlId = Get-MspkiCrlEntityId -AuthorityKeyId $g.Ski -IsDelta $false
        $crl = Get-MspkiEntity -Id $crlId
        $tu = $null; $nu = $null
        if ($null -ne $crl) { $tu = $crl.Properties['ThisUpdate']; $nu = $crl.Properties['NextUpdate'] }
        $delta = Get-MspkiEntity -Id (Get-MspkiCrlEntityId -AuthorityKeyId $g.Ski -IsDelta $true)
        $dtu = $null; $dnu = $null
        if ($null -ne $delta) { $dtu = $delta.Properties['ThisUpdate']; $dnu = $delta.Properties['NextUpdate'] }
        if ($enterpriseNames -contains $name) {
            # An online root: how long the CAs under this key can do without it. Only CA certificates that this very key signed count.
            $kids = @($gens | Where-Object { -not $_.SelfIssued -and $_.NotAfter -gt $now -and $g.Ski -and $_.Aki -eq $g.Ski } | ForEach-Object { if ($_.CAName) { $_.CAName } else { Get-MspkiShortName $_.Subject } })
            # LAB-9: a CA that was uninstalled leaves its certificate in the directory. Where CAs of the directory are under this root, only they are counted.
            $alive = @($kids | Where-Object { $enterpriseNames -contains $_ }); $only = @()
            if ($alive.Count) { $only = @($kids | Where-Object { $enterpriseNames -notcontains $_ } | Sort-Object -Unique); $kids = $alive }
            $f = Test-MspkiOnlineRootCrl -RootName $name -Thumbprint $g.Thumbprint -ThisUpdate $tu -NextUpdate $nu -CasUnder $kids -CrlId $crlId -Now $now -DeltaThisUpdate $dtu -DeltaNextUpdate $dnu
            if ($null -ne $f -and $only.Count) { $f.Evidence = [string[]](@($f.Evidence) + ('Also signed by this root, but not a CA in the directory (standalone, or gone), known only by a certificate: {0}' -f ($only -join ', '))) }
            if ($null -ne $f) { [void]$out.Add($f) }
            continue
        }
        $under = @($gens | Where-Object { -not $_.SelfIssued -and ($_.Issuer -eq $g.Subject -or ($g.Ski -and $_.Aki -eq $g.Ski)) }).Count
        [void]$out.Add((Test-MspkiOfflineRootCrl -RootName $name -Thumbprint $g.Thumbprint -ThisUpdate $tu -NextUpdate $nu -DeltaThisUpdate $dtu -DeltaNextUpdate $dnu -CrlId $(if ($null -ne $crl) { $crlId } else { '' }) -Now $now -HasCaUnder ($under -gt 0)))
    }

    # OCSP responders on proven PKI hosts (CA hosts), standard path only, anonymous GET.
    $caHosts = @($inv.EnterpriseCAs | Where-Object { $_.DnsHostName } | ForEach-Object { ([string]$_.DnsHostName).ToLowerInvariant() } | Select-Object -Unique)
    if (-not $SkipNetwork) {
        foreach ($h in $caHosts) {
            if (Test-MspkiCancelled) { break }
            $http = Invoke-MspkiHttpGet -Url ('http://{0}/ocsp/' -f $h) -TimeoutMs $ms -MaxRedirects 0 -DiscardBody
            $hid = Add-MspkiHostEntity -HostName $h
            if ([int]$http.HttpStatus -ge 200 -and [int]$http.HttpStatus -ne 404) {
                $eid = Add-MspkiEndpointEntity -Url ('http://{0}/ocsp/' -f $h) -Kind 'OCSP'
                $sid = Add-MspkiEntity -Type 'Service' -Key ('ocsp:' + $eid) -Name ('OCSP on {0}' -f $h) -Properties @{ Kind = 'OCSP'; Url = ('http://{0}/ocsp/' -f $h) }
                Add-MspkiObservation -EntityId $sid -Kind 'Seen' -Source 'HTTP' -Location $http.Url -Confidence 'Inferred' -Detail ('HTTP {0} on the standard path' -f $http.HttpStatus)
                Add-MspkiRelation -From $eid -Type 'servedBy' -To $sid -Source 'HTTP:StandardPath' -Confidence 'Inferred'
                Add-MspkiRelation -From $sid -Type 'hostedOn' -To $hid -Source 'HTTP:StandardPath'
                $unread = @($inv.EnterpriseCAs | Where-Object { $_ -and $_.Name -and -not $live.ContainsKey([string]$_.Name) } | ForEach-Object { [string]$_.Name })
                $probeF = @($Findings | Where-Object { $_ -and [string]$_.Category -eq 'OCSP' -and [string]$_.Stage -eq 'Probe' })
                $f = Test-MspkiOcspResponderUse -HostName $h -Http $http -OcspUrls $ocspUrls -EntityIds @($sid, $hid) -UnreadCas $unread -ProbeFindings $probeF
                if ($null -ne $f) { [void]$out.Add($f) }
            }
        }
    }

    # HTTPS that closes every handshake (from what the other checks already probed).
    $hostCat = @{}
    foreach ($h in $caHosts) { $hostCat[$h] = 'CA' }
    foreach ($n in @($inv.NdesHosts | Where-Object { $_ })) { $hn = $(if ($n -is [string]) { $n } else { [string]$n.HostName }); if ($hn) { $hostCat[$hn.ToLowerInvariant()] = 'NDES' } }
    $tls = @(Get-MspkiProbeCacheEntryList -Prefix 'tls|')
    foreach ($f in (Test-MspkiTlsResetEndpoint -TlsResults $tls -HostCategory $hostCat)) { [void]$out.Add($f) }

    # Certificate names without DNS: server certificates seen in TLS handshakes and this computer's certificates from a discovered CA.
    $certs = New-Object System.Collections.ArrayList
    foreach ($t in @($tls | Where-Object { $_.Thumbprint -and @($_.DnsNames).Count -gt 0 })) {
        [void]$certs.Add([pscustomobject]@{ Subject = $t.Subject; Thumbprint = $t.Thumbprint; Where = ('served by {0}' -f $t.Target); Names = @($t.DnsNames); Host = ($t.Target -split ':')[0]; Local = $false; Certificate = $null })
    }
    try {
        foreach ($c in (Get-MspkiLocalIssuedCertificate -IssuerKeyIds @($gens | ForEach-Object { $_.Ski }))) {
            if (@($certs | Where-Object { $_.Thumbprint -eq $c.Thumbprint }).Count -gt 0) { continue }
            [void]$certs.Add([pscustomobject]@{ Subject = $c.Subject; Thumbprint = $c.Thumbprint; Where = 'LocalMachine\My on this computer'; Names = @(Get-MspkiCertificateDnsName -Certificate $c); Host = ''; Local = $true; Certificate = $c })
        }
    }
    catch { Write-MspkiLog -Level Warning -Message ('Local machine certificates not read: {0}' -f $_.Exception.Message) }
    foreach ($c in $certs) {
        $eid = ''
        if ($c.Local) {
            $eid = Add-MspkiEntity -Type 'LocalCertificate' -Key $c.Thumbprint -Name $c.Subject -Properties @{ Subject = $c.Subject; Issuer = $c.Certificate.Issuer; NotAfter = (Format-MspkiGraphDate $c.Certificate.NotAfter); DnsNames = @($c.Names) }
            Add-MspkiObservation -EntityId $eid -Kind 'Seen' -Source 'LocalStore' -Location 'Cert:\LocalMachine\My' -Confidence 'Confirmed'
            foreach ($p in (Get-MspkiCACertificateIdByKeyId -KeyId (Get-MspkiCertificateAuthorityKeyId -Certificate $c.Certificate))) { Add-MspkiRelation -From $eid -Type 'issuedBy' -To $p -Source 'Certificate:AuthorityKeyIdentifier' -Confidence 'Confirmed' }
        }
        $dns = @{}
        foreach ($n in @($c.Names | Where-Object { $_ -and $_ -notlike '*`**' })) {
            if ($SkipNetwork) { continue }
            $dns[$n] = Resolve-MspkiDnsName -HostName $n -TimeoutMs $ms
            $target = $(if ($c.Host) { Add-MspkiHostEntity -HostName $c.Host } else { @(Get-MspkiEntityList -Type 'Host' | Where-Object { @($_.Properties['Roles']) -contains 'ThisComputer' } | ForEach-Object { $_.Id }) | Select-Object -First 1 })
            if ($n -ne $c.Host -and $target -and $target -ne (Get-MspkiEntityId -Type 'Host' -Key $n)) {
                $aid = Add-MspkiEntity -Type 'Host' -Key $n -Name $n
                Add-MspkiRelation -From $aid -Type 'aliasOf' -To $target -Source ('Certificate:SAN:{0}' -f $c.Thumbprint)
                if ($dns[$n].StatusCode -eq 'DNS_FAIL') { Add-MspkiObservation -EntityId $aid -Kind 'ExpectedMissing' -Source 'DNS' -Location $n -Confidence 'Confirmed' -Detail ('Named in the SAN of {0}; no DNS record' -f $c.Thumbprint) }
            }
        }
        foreach ($f in (Test-MspkiSanDnsName -Subject $c.Subject -Thumbprint $c.Thumbprint -Where $c.Where -Names @($c.Names) -Dns $dns -EntityId $eid -ForestDomains @($inv.AdContext.ForestDomains))) { [void]$out.Add($f) }
    }
    return $out.ToArray()
}
