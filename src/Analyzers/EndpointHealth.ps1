# AIA / CDP / OCSP endpoints and CRL health (REQUIREMENTS sections 5.2 and 5.3). Every lead is checked
# layer by layer (DNS, TCP, TLS, HTTP, redirect, content). Downloaded certificates and CRLs may add new
# leads (depth + 1). CRLs are then checked for freshness, issuer and signature.

$script:MspkiLeadCategory = @{ AIA = 'AIA'; CDP = 'CDP'; FreshestCRL = 'CDP'; OCSP = 'OCSP' }
$script:MspkiLeadRole = @{ AIA = 'AIAEndpoint'; CDP = 'CDPEndpoint'; FreshestCRL = 'CDPEndpoint'; OCSP = 'OCSPEndpoint' }
# A base CRL of a large PKI is 10-50 MB, so CRL downloads have their own, larger cap than the 10 MB general one (audit 2 M3). A CRL
# above this cap is not read: it is reported with its own code (SIZE_LIMIT), never as a failure.
$script:MspkiCrlMaxBytes = 67108864
# FIX-15 (D59): the certificates an OCSP request may name (Get-MspkiOcspIssuerSet); set per run by Invoke-MspkiEndpointAnalysis.
$script:MspkiOcspIssuerSet = $null
# The size cap of every other download of this stage (AIA certificates, the default of Invoke-MspkiHttpGet). It is passed explicitly, so the
# limit named in a message is the one that applied. A CA certificate is a few KB; an answer above this is not a certificate.
$script:MspkiGeneralMaxBytes = 10485760

function Get-MspkiWrongContentText {
    <#
    .SYNOPSIS
    Says in plain words what an address returned instead of a CRL or a CA certificate: nothing, a web page, a file that was cut off (its own
    length field asks for more bytes than arrived), Base64 text, or something else. Returns '' when nothing can be said. Pure: looks at the bytes only.
    #>
    [CmdletBinding()]
    param([AllowNull()][AllowEmptyCollection()][byte[]]$Bytes, [string]$ContentType = '')
    $n = @($Bytes).Count
    if ($null -eq $Bytes -or $n -eq 0) { return 'the file is empty (0 bytes)' }
    if ($Bytes[0] -eq 0x30 -and $n -ge 4) {
        # DER: tag, then the length: one byte up to 127, else 0x80 + the number of length bytes that follow.
        $want = [int64]-1
        if ($Bytes[1] -lt 0x80) { $want = 2 + [int64]$Bytes[1] }
        elseif ($Bytes[1] -in 0x81, 0x82, 0x83, 0x84) {
            $k = [int]$Bytes[1] - 0x80
            if ($n -ge 2 + $k) { $v = [int64]0; for ($i = 0; $i -lt $k; $i++) { $v = $v * 256 + [int64]$Bytes[2 + $i] }; $want = 2 + $k + $v }
        }
        if ($want -gt $n) { return ('the file is cut off: it says that it is {0} bytes long, and {1} bytes arrived' -f $want, $n) }
        return ''
    }
    # C5-21: Base64 text of a DER object: a PEM header, or only Base64 letters that start as a DER SEQUENCE does.
    $start = ([System.Text.Encoding]::ASCII.GetString($Bytes, 0, [Math]::Min(512, $n))).TrimStart([char]0x3F, ' ', [char]9, [char]13, [char]10)
    if ($start -match '^-----BEGIN [A-Z0-9 ]+-----' -or $start -cmatch '^M[A-P][A-Za-z0-9+/=\s]{40,}$') { return 'the file is Base64 text and not a binary file' }
    $head = ([System.Text.Encoding]::ASCII.GetString($Bytes, 0, [Math]::Min(512, $n))).TrimStart([char]0x3F, ' ', [char]9, [char]13, [char]10)
    if ($head -match '(?i)^<(!doctype html|html|head|\?xml|!--|body|script)') { return 'the answer is a web page' }
    return ''
}

function New-MspkiEndpointFinding {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]$Lead,
        [Parameter(Mandatory = $true)][string]$Url,
        [Parameter(Mandatory = $true)][string]$Status,
        [Parameter(Mandatory = $true)][string]$Code,
        [Parameter(Mandatory = $true)][string]$Message,
        [hashtable]$Layers = @{},
        [string[]]$Evidence = @(),
        [string]$Confidence = 'Referenced',
        [string]$Notes = '',
        [string]$Category = '',
        [string]$Severity = '',
        [string]$Rule = ''
    )
    if (-not $Category) { $Category = $script:MspkiLeadCategory[$Lead.Kind] }
    $target = $Lead.Host
    if (-not $target) { $target = '(serverless LDAP)' }
    $ev = @(('Lead {0} ({1}), depth {2}' -f $Lead.Id, $Lead.Kind, $Lead.Depth))
    $ev += @($Lead.Origins | ForEach-Object { 'Found in: {0}' -f $_ })
    $ev += @($Lead.Aliases | ForEach-Object { 'Also referenced as: {0}' -f $_ })
    $ev += $Evidence
    # A reference to another environment goes to review and is never graded as a failure (REQUIREMENTS 4.2).
    $sc = Resolve-MspkiScopeStatus -Status $Status -Scope $Lead.Scope
    if ($sc.Capped) { $Status = $sc.Status; $ev += $sc.Evidence }
    $l = @{ DiscoveryStatus = 'Pass' }
    foreach ($k in $Layers.Keys) { $l[$k] = $Layers[$k] }
    $sev = $sc.Severity
    if ($Severity -and -not $sc.Capped) { $sev = $Severity }
    return (New-MspkiFinding -Stage 'Probe' -Category $Category -Role $script:MspkiLeadRole[$Lead.Kind] -Target $target -Endpoint $Url `
        -RelatedCA (@($Lead.RelatedCAs) -join ', ') -Status $Status -StatusCode $Code -Confidence $Confidence -Severity $sev `
        -Sources @($Lead.Sources) -Scope $Lead.Scope -Message $Message -Evidence $ev -Notes $Notes -Layers $l -Rule $Rule)
}

function Test-MspkiAiaCertificateMatch {
    <#
    .SYNOPSIS
    Checks that a certificate downloaded from an AIA location is the one the referencing certificates need: the expected
    name AND the right key. Pure function (signature checks use only the downloaded public key).

    .OUTPUTS
    { Result (Verified, KeyMismatch, NameMismatch or NotVerifiable); Lines (evidence) }
    Verified: the downloaded certificate is identical to a CA certificate already known from AD or the CA, or the signature
    of a referencing certificate verifies with its key. KeyMismatch: it has the expected name, but no referencing
    certificate verifies with its key (for example another key generation of the CA). NotVerifiable: the name matches but
    no referencing certificate is known, or the signature could not be checked. Only Verified is Confirmed.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]$Downloaded,
        [Parameter(Mandatory = $true)]$Lead,
        [hashtable]$KnownCertificates = @{},
        [string[]]$ExpectedIssuer = @()
    )
    $lines = New-Object System.Collections.ArrayList
    if ($ExpectedIssuer.Count -gt 0 -and $ExpectedIssuer -notcontains $Downloaded.Subject) {
        [void]$lines.Add(('Expected subject: {0}' -f ($ExpectedIssuer -join ' | ')))
        return [pscustomobject]@{ Result = 'NameMismatch'; Lines = @($lines) }
    }
    $refs = New-Object System.Collections.ArrayList
    foreach ($s in @($Lead.Sources)) {
        if ($s -match '^Cert:(?<tp>[0-9A-Fa-f]+):') {
            $tp = $Matches['tp'].ToUpperInvariant()
            if ($KnownCertificates.ContainsKey($tp)) { [void]$refs.Add($KnownCertificates[$tp]) }
        }
    }
    # Identity with a known CA certificate proves the key only when no referencing certificate is known. Every key generation of a
    # CA is "known", so after a renewal the old CA certificate would otherwise pass at the location of the new one (audit 2 M1).
    if ($refs.Count -eq 0 -and $KnownCertificates.ContainsKey($Downloaded.Thumbprint)) {
        [void]$lines.Add('Key check: identical to a CA certificate that is known from Active Directory or from the CA (same thumbprint).')
        return [pscustomobject]@{ Result = 'Verified'; Lines = @($lines) }
    }
    $verified = $false; $bad = 0; $unknown = 0
    foreach ($ref in $refs) {
        $v = Test-MspkiSignature -SignedBytes $ref.RawData -Issuer $Downloaded
        if ($v.Valid -eq $true) { $verified = $true; [void]$lines.Add(('Key check: the signature of the referencing certificate {0} [{1}] verifies with this certificate''s key.' -f $ref.Subject, $ref.Thumbprint)) }
        elseif ($v.Valid -eq $false) { $bad++; [void]$lines.Add(('Key check: the signature of the referencing certificate {0} [{1}] does NOT verify with this certificate''s key.' -f $ref.Subject, $ref.Thumbprint)) }
        else { $unknown++; [void]$lines.Add(('Key check: the signature of the referencing certificate {0} [{1}] could not be checked: {2}' -f $ref.Subject, $ref.Thumbprint, $v.Reason)) }
    }
    if ($verified) { return [pscustomobject]@{ Result = 'Verified'; Lines = @($lines) } }
    if ($bad -gt 0 -and $unknown -eq 0) { return [pscustomobject]@{ Result = 'KeyMismatch'; Lines = @($lines) } }
    if ($refs.Count -eq 0) { [void]$lines.Add('Key check: no referencing certificate is known (the URL comes from the CA configuration or from a certificate that was not discovered), so only the subject name was compared.') }
    return [pscustomobject]@{ Result = 'NotVerifiable'; Lines = @($lines) }
}

function Test-MspkiCertificateMayIssue {
    <#
    .SYNOPSIS
    False when the Basic Constraints of a certificate say it is not a CA certificate; true otherwise (a CA certificate, or a version 1
    certificate without the extension). Only a certificate that may issue is used to verify another signature.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][System.Security.Cryptography.X509Certificates.X509Certificate2]$Certificate)
    $bc = Get-MspkiCertificateExtension -Certificate $Certificate -Oid $script:MspkiOid.BasicConstraints
    if ($null -eq $bc) { return $true }
    try { return [bool](New-Object System.Security.Cryptography.X509Certificates.X509BasicConstraintsExtension($bc, $bc.Critical)).CertificateAuthority }
    catch { return $false }
}

function Find-MspkiIssuerSignature {
    <#
    .SYNOPSIS
    Finds the issuer of a signed certificate or CRL among trusted CA certificates (issuer name, then Authority Key Identifier) and checks
    the signature with that issuer's public key. Pure function: no chain engine, so Windows fetches nothing in the background.

    .OUTPUTS
    { Issuer (certificate or $null); Valid ($true verified, $false checked and does not verify, $null could not be checked); Text }
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][byte[]]$SignedBytes,
        [Parameter(Mandatory = $true)][string]$IssuerRawHex,
        [string]$IssuerName = '',
        [AllowEmptyString()][string]$AuthorityKeyId = '',
        [AllowEmptyCollection()][object[]]$Certificates = @()
    )
    $issuer = $null; $sigText = 'issuer certificate not found among the discovered certificates'; $sigOk = $null
    # A certificate whose Basic Constraints say "not a CA" is never an issuer (an end-entity certificate of the real CA must not vouch
    # for anything).
    $named = @($Certificates | Where-Object { $null -ne $_ -and (ConvertTo-MspkiHex $_.SubjectName.RawData) -eq $IssuerRawHex -and (Test-MspkiCertificateMayIssue -Certificate $_) } |
        Sort-Object NotAfter -Descending)
    # When the object names the key that signed it (Authority Key Identifier), only a certificate with that key can be its issuer.
    $cands = $named
    if ($AuthorityKeyId -and $named.Count -gt 0) {
        $byKey = @($named | Where-Object { (Get-MspkiCertificateSubjectKeyId -Certificate $_) -eq $AuthorityKeyId })
        $noKey = @($named | Where-Object { -not (Get-MspkiCertificateSubjectKeyId -Certificate $_) })
        if ($byKey.Count -gt 0) { $cands = $byKey }
        elseif ($noKey.Count -gt 0) { $cands = $noKey }
        else {
            $cands = @()
            $sigText = ('issuer certificate with key identifier {0} not found: {1} certificate(s) named {2} were discovered, but they carry other keys (another key generation of the CA)' -f $AuthorityKeyId, $named.Count, $IssuerName)
        }
    }
    $anyFalse = $false; $anyNull = $false; $lastReason = ''
    foreach ($c in $cands) {
        $v = Test-MspkiSignature -SignedBytes $SignedBytes -Issuer $c
        if ($v.Valid -eq $true) { $issuer = $c; $sigOk = $true; $sigText = ('verified with {0} [{1}]' -f $c.Subject, $c.Thumbprint); $anyFalse = $false; $anyNull = $false; break }
        if ($v.Valid -eq $false) { $anyFalse = $true } else { $anyNull = $true }
        $lastReason = $v.Reason
    }
    if ($null -eq $issuer -and $cands.Count -gt 0) {
        # "could not be checked" (Valid is $null) is not "invalid": only a signature that was really checked and does not verify is a failure.
        if ($anyNull) { $sigOk = $null; $sigText = ('could not be checked with the certificate(s) named {0}: {1}' -f $IssuerName, $lastReason) }
        elseif ($anyFalse) { $sigOk = $false; $sigText = ('does not verify with any certificate named {0} ({1})' -f $IssuerName, $lastReason) }
    }
    return [pscustomobject]@{ Issuer = $issuer; Valid = $sigOk; Text = $sigText }
}

function Test-MspkiDownloadedCertificateTrust {
    <#
    .SYNOPSIS
    Decides whether a downloaded CA certificate is trusted: used to verify other signatures, and its links followed (audit 2
    verification N1). Pure function: public-key signature checks only, so Windows fetches nothing in the background.

    .DESCRIPTION
    A downloaded certificate is trusted only when one of these holds:
    - it is not self-signed, and it is byte for byte (SHA-256 of the DER) a CA certificate read from an authoritative source (the AD
      containers or the CA's own properties); or its own signature verifies with the public key of an already trusted CA certificate;
    - it is self-signed, its self-signature verifies, AND it is byte for byte a copy read from an authoritative source.
    A matching public key alone is never enough: the public key of a CA is public, so anyone can put it into a certificate signed with
    another key. A certificate whose Basic Constraints say it is not a CA is never trusted.

    .OUTPUTS
    { Trusted (bool); Basis ('AuthoritativeCopy', 'IssuerSignature' or ''); SignatureValid ($true, $false or $null = not checked);
      Lines (evidence) }
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][System.Security.Cryptography.X509Certificates.X509Certificate2]$Certificate,
        # SHA-256 hex of the DER -> certificate, for the CA certificates read from AD and from the CAs.
        [hashtable]$Authoritative = @{},
        # CA certificates already trusted (authoritative, or downloaded and proven earlier in this run).
        [AllowEmptyCollection()][object[]]$TrustedIssuers = @()
    )
    $out = [pscustomobject]@{ Trusted = $false; Basis = ''; SignatureValid = $null; Lines = @() }
    $lines = New-Object System.Collections.ArrayList
    if (-not (Test-MspkiCertificateMayIssue -Certificate $Certificate)) {
        [void]$lines.Add('Trust: the Basic Constraints of this certificate say it is not a CA certificate, so it is not trusted and its links are not followed.')
        $out.Lines = @($lines); return $out
    }
    $sha = Get-MspkiSha256Hex -Bytes $Certificate.RawData
    $copy = $false
    if ($Authoritative.ContainsKey($sha) -and $null -ne $Authoritative[$sha]) {
        $copy = ((ConvertTo-MspkiHex $Authoritative[$sha].RawData) -eq (ConvertTo-MspkiHex $Certificate.RawData))
    }
    $selfSigned = ((ConvertTo-MspkiHex $Certificate.SubjectName.RawData) -eq (ConvertTo-MspkiHex $Certificate.IssuerName.RawData))
    if ($selfSigned) {
        $v = Test-MspkiSignature -SignedBytes $Certificate.RawData -Issuer $Certificate
        $out.SignatureValid = $v.Valid
        if ($v.Valid -eq $true) { [void]$lines.Add('Trust: the certificate is self-signed and its self-signature verifies.') }
        elseif ($v.Valid -eq $false) { [void]$lines.Add(('Trust: the certificate claims to be self-signed, but its self-signature does NOT verify with its own key ({0}).' -f $v.Reason)) }
        else { [void]$lines.Add(('Trust: the self-signature could not be checked: {0}' -f $v.Reason)) }
        if ($copy -and $v.Valid -eq $true) {
            $out.Trusted = $true; $out.Basis = 'AuthoritativeCopy'
            [void]$lines.Add(('Trust: identical (SHA-256 {0}) to the CA certificate read from Active Directory or from the CA.' -f $sha))
        }
        elseif (-not $copy) {
            [void]$lines.Add('Trust: not trusted. A self-signed certificate proves nothing by itself, and this one is not identical to any CA certificate read from Active Directory or from the CA. Links inside it are not followed.')
        }
        else { [void]$lines.Add('Trust: not trusted, because its self-signature was not verified. Links inside it are not followed.') }
        $out.Lines = @($lines); return $out
    }
    if ($copy) {
        $out.Trusted = $true; $out.Basis = 'AuthoritativeCopy'
        [void]$lines.Add(('Trust: identical (SHA-256 {0}) to a CA certificate read from Active Directory or from the CA.' -f $sha))
        $out.Lines = @($lines); return $out
    }
    $sig = Find-MspkiIssuerSignature -SignedBytes $Certificate.RawData -IssuerRawHex (ConvertTo-MspkiHex $Certificate.IssuerName.RawData) `
        -IssuerName $Certificate.Issuer -AuthorityKeyId (Get-MspkiCertificateAuthorityKeyId -Certificate $Certificate) -Certificates $TrustedIssuers
    $out.SignatureValid = $sig.Valid
    if ($sig.Valid -eq $true) {
        $out.Trusted = $true; $out.Basis = 'IssuerSignature'
        [void]$lines.Add(('Trust: its own signature is {0}, a CA certificate that is already trusted.' -f $sig.Text))
    }
    else {
        [void]$lines.Add(('Trust: not trusted. Its own signature {0}, and it is not identical to any CA certificate read from Active Directory or from the CA. Links inside it are not followed.' -f $(if ($sig.Valid -eq $false) { $sig.Text } else { 'was not verified (' + $sig.Text + ')' })))
    }
    $out.Lines = @($lines)
    return $out
}

function Get-MspkiExpectedIssuerName {
    <#
    .SYNOPSIS
    Names the object a lead should deliver: for AIA the issuer of the certificates that reference it, for
    CDP the issuer of those certificates (the CRL issuer). From CA properties: the CA's own subject.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Lead, [hashtable]$Certificates = @{}, [object[]]$CACertificates = @())
    $names = New-Object System.Collections.ArrayList
    foreach ($s in $Lead.Sources) {
        $m = [regex]::Match($s, '^Cert:([0-9A-F]+):')
        if ($m.Success -and $Certificates.ContainsKey($m.Groups[1].Value)) {
            $n = $Certificates[$m.Groups[1].Value].Issuer
            if (-not $names.Contains($n)) { [void]$names.Add($n) }
        }
        $m = [regex]::Match($s, '^CA:(.+):Cert(Cdp|Aia)Urls$')
        if ($m.Success) {
            foreach ($c in @($CACertificates | Where-Object { $_.CAName -eq $m.Groups[1].Value })) {
                if (-not $names.Contains($c.Info.Subject)) { [void]$names.Add($c.Info.Subject) }
            }
        }
    }
    return , $names.ToArray()
}

function Get-MspkiLdapDefaultAttribute {
    <#
    .SYNOPSIS
    The attribute read from an LDAP AIA/CDP URL that names none (RFC 4516 allows it; Windows then returns the object's certificate or
    CRL attribute): cACertificate for AIA, certificateRevocationList for CDP, deltaRevocationList for a Freshest CRL URL.
    #>
    [CmdletBinding()]
    param([string]$Kind)
    switch ($Kind) {
        'AIA' { return 'cACertificate' }
        'CDP' { return 'certificateRevocationList' }
        'FreshestCRL' { return 'deltaRevocationList' }
    }
    return ''
}

function Test-MspkiLeadEndpoint {
    <#
    .SYNOPSIS
    Checks one URL of a lead. Returns { Findings; Certificate; Crl; Url }.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]$Lead,
        [Parameter(Mandatory = $true)][string]$Url,
        [string]$DomainController = '',
        [int]$TimeoutSeconds = 5,
        [switch]$SkipNetwork,
        [string[]]$ExpectedIssuer = @(),
        # Trusted CA certificates (thumbprint -> certificate): read from AD and the CAs, or downloaded and proven in this run.
        [hashtable]$KnownCertificate = @{},
        # The CA certificates read from authoritative sources (AD containers, CA properties): SHA-256 hex of the DER -> certificate.
        [hashtable]$AuthoritativeCertificate = @{}
    )
    $out = [pscustomobject]@{ Findings = (New-Object System.Collections.ArrayList); Certificate = $null; Validated = $false; Crl = $null; Url = $Url }
    $ms = $TimeoutSeconds * 1000
    $n = ConvertTo-MspkiNormalizedUrl -Url $Url
    $what = @{ AIA = 'CA certificate'; CDP = 'CRL'; FreshestCRL = 'delta CRL'; OCSP = 'OCSP responder' }[$Lead.Kind]

    if ($n.UrlType -eq 'File') {
        [void]$out.Findings.Add((New-MspkiEndpointFinding -Lead $Lead -Url $Url -Status 'NotApplicable' -Code 'NOT_APPLICABLE' `
            -Message ('File/UNC location for the {0}; file locations are not probed.' -f $what)))
        return $out
    }

    $bytes = $null
    $http = $null
    $layers = @{}
    $ev = New-Object System.Collections.ArrayList
    if ($n.UrlType -eq 'Ldap') {
        $layers = @{ DnsStatus = 'NotApplicable'; TcpStatus = 'NotApplicable'; HttpStatus = 'NotApplicable'; RedirectStatus = 'NotApplicable' }
        # The bind uses the running user's Windows credentials, so only the selected domain controller, the forest's domain
        # controllers and forest hosts named by trusted evidence are contacted; with -SkipNetwork only the selected domain controller.
        # The two getters return their list with "return , @(...)"; wrapping the call in @() again would nest it, and the gate would see
        # one string made of every name (audit 2 verification N8). They are passed as they are.
        $trust = ''
        if ($null -ne $Lead.PSObject.Properties['Trust']) { $trust = [string]$Lead.Trust }
        $r = Get-MspkiLdapUrlContent -Url $Url -DefaultServer $DomainController -TimeoutSeconds ([math]::Max(10, $TimeoutSeconds * 3)) `
            -LocalDomains (Get-MspkiLeadLocalDomain) -DomainControllers (Get-MspkiLeadDomainController) -Trust $trust `
            -SkipNetwork:$SkipNetwork -DefaultAttribute (Get-MspkiLdapDefaultAttribute -Kind $Lead.Kind)
        [void]$ev.Add(('LDAP server: {0}' -f $(if ($r.Server) { $r.Server } else { '(default)' })))
        if ($r.AttributeDefaulted) { [void]$ev.Add(('The URL names no attribute; read {0}, the attribute Windows clients use for this kind of object. A URL without an attribute is valid.' -f $r.Attribute)) }
        if (-not $r.Contacted) {
            $layers['ContentStatus'] = 'Skipped'
            [void]$ev.Add('No bind and no request was sent to this host.')
            [void]$out.Findings.Add((New-MspkiEndpointFinding -Lead $Lead -Url $Url -Status 'Skipped' -Code 'NOT_APPLICABLE' -Layers $layers -Evidence @($ev) `
                -Message ('The {0} location {1} was not contacted: {2}' -f $what, $Url, $r.Error) `
                -Notes 'A directory bind sends the Windows credentials of the user running this tool. A URL in a certificate, above all one from a downloaded certificate, can name any host, so only this forest''s own domain controllers are contacted.'))
            return $out
        }
        if ($r.Code -ne 'OK') {
            $st = 'Fail'
            if ($r.Code -eq 'PERMISSION_DENIED') { $st = 'Skipped' }
            # A referral is evidence, not a failure of the location: the object may well exist on the referred server, which was not
            # contacted (audit 2 N6).
            if ($null -ne $r.PSObject.Properties['Referral'] -and $r.Referral) { $st = 'Warning'; [void]$ev.Add('Referral: returned by the server and not followed.') }
            $layers['ContentStatus'] = 'Fail'
            [void]$ev.Add(('Error: {0}' -f $r.Error))
            [void]$out.Findings.Add((New-MspkiEndpointFinding -Lead $Lead -Url $Url -Status $st -Code $r.Code -Layers $layers -Evidence @($ev) `
                -Message ('The {0} could not be read from LDAP: {1}' -f $what, $r.Error)))
            return $out
        }
        $bytes = $r.Bytes
    }
    elseif ($n.UrlType -eq 'Http') {
        if ($SkipNetwork) {
            [void]$out.Findings.Add((New-MspkiEndpointFinding -Lead $Lead -Url $Url -Status 'Skipped' -Code 'NOT_APPLICABLE' `
                -Message ('{0} endpoint not probed because -SkipNetwork was used.' -f $what) -Layers @{ DnsStatus = 'Skipped' }))
            return $out
        }
        $dns = Resolve-MspkiDnsName -HostName $n.Host -TimeoutMs $ms
        $layers['DnsStatus'] = $dns.Status
        if ($dns.Status -ne 'Pass') {
            [void]$out.Findings.Add((New-MspkiEndpointFinding -Lead $Lead -Url $Url -Status 'Fail' -Code $dns.StatusCode -Layers $layers `
                -Message ('{0} does not resolve in DNS.' -f $n.Host) -Evidence @(('DNS: {0} {1}' -f $dns.Status, $dns.Error))))
            return $out
        }
        [void]$ev.Add(('DNS: {0}' -f ($dns.Addresses -join ', ')))
        $tcp = Test-MspkiTcpPort -HostName $n.Host -Port $n.Port -TimeoutMs $ms
        $layers['TcpStatus'] = $tcp.Status
        if ($tcp.Status -ne 'Pass') {
            [void]$out.Findings.Add((New-MspkiEndpointFinding -Lead $Lead -Url $Url -Status 'Fail' -Code $tcp.StatusCode -Layers $layers `
                -Message ('{0} does not accept connections on TCP {1}.' -f $n.Host, $n.Port) -Evidence (@($ev) + ('TCP: {0} {1}' -f $tcp.Status, $tcp.Error))))
            return $out
        }
        if ($Lead.Kind -eq 'OCSP') {
            # FIX-6 (AUDIT-6B A6B-46, ruling G4): one request for each CA behind the address, so a revocation configuration that fails
            # for one CA of a shared responder is seen. Each finding names its own CA.
            $issuers = @(Get-MspkiOcspIssuerCertificateList -Lead $Lead -KnownCertificate $KnownCertificate)
            $o = New-Object System.Collections.ArrayList
            for ($ix = 0; $ix -lt $issuers.Count; $ix++) {
                $ev2 = @($ev)
                if ($issuers.Count -gt 1) { $ev2 += ('This address serves {0} CAs; each is asked about once (this request: CA {1} of {0}).' -f $issuers.Count, ($ix + 1)) }
                $r1 = @(Test-MspkiOcspResponderAnswer -Lead $Lead -Url $Url -KnownCertificate $KnownCertificate -TimeoutMs $ms -Layers $layers -Evidence $ev2 -Issuer $issuers[$ix] -SkipCacheCheck:($ix -gt 0) | Where-Object { $null -ne $_ })
                if ($issuers.Count -gt 1) { $cn = $issuers[$ix].GetNameInfo([System.Security.Cryptography.X509Certificates.X509NameType]::SimpleName, $false); foreach ($x in $r1) { $x.RelatedCA = $cn } }
                foreach ($x in $r1) { [void]$o.Add($x) }
            }
            if ($o.Count -gt 0) { foreach ($x in $o) { [void]$out.Findings.Add($x) }; return $out }
            [void]$out.Findings.Add((New-MspkiEndpointFinding -Lead $Lead -Url $Url -Status 'Information' -Code 'OK' -Layers $layers `
                -Message ('OCSP responder {0} accepts TCP connections. No OCSP request was sent: {1}' -f $n.Host, (Get-MspkiOcspNotSentReason -Lead $Lead -KnownCertificate $KnownCertificate)) `
                -Evidence @($ev)))
            return $out
        }
        if ($n.Scheme -eq 'https') {
            $tls = Test-MspkiTlsEndpoint -HostName $n.Host -Port $n.Port -TimeoutMs $ms
            $layers['TlsStatus'] = $(if ($tls.Code -eq 'OK') { 'Pass' } else { 'Fail' })
            [void]$ev.Add(('TLS: {0} {1}; server certificate {2} (issuer {3}, until {4}); name match {5}; chain errors: {6}' -f `
                $tls.Code, $tls.Protocol, $tls.Subject, $tls.Issuer, $tls.NotAfter, $tls.NameMatch, ($tls.ChainErrors -join ', ')))
            if ($tls.Code -ne 'OK') {
                [void]$out.Findings.Add((New-MspkiEndpointFinding -Lead $Lead -Url $Url -Status 'Fail' -Code $tls.Code -Layers $layers -Evidence @($ev) `
                    -Message ('The {0} was not downloaded from {1}: {2}.' -f $what, $n.Host, (Get-MspkiTlsFailureText -Tls $tls -HostName $n.Host).Text) `
                    -Notes 'The web server itself answers. Most PKI clients use http for CRLs and CA certificates, because they cannot check the certificate of an https site before they have the CRL.'))
                return $out
            }
        }
        if ($Lead.Kind -in @('CDP', 'FreshestCRL')) { $http = Invoke-MspkiHttpGet -Url $Url -TimeoutMs $ms -MaxBytes $script:MspkiCrlMaxBytes }
        else { $http = Invoke-MspkiHttpGet -Url $Url -TimeoutMs $ms -MaxBytes $script:MspkiGeneralMaxBytes }
        [void]$ev.Add(('HTTP proxy: {0}' -f $http.ProxyMode))
        foreach ($h in $http.Hops) { [void]$ev.Add(('HTTP hop: {0} -> {1} {2} {3}' -f $h.Url, $h.HttpStatus, $h.Location, $h.Error).Trim()) }
        $notFollowed = ''
        if ($null -ne $http.PSObject.Properties['RedirectNotFollowed']) { $notFollowed = [string]$http.RedirectNotFollowed }
        if ($notFollowed) {
            # The target host was named by nothing this run trusts, so it was not contacted (audit 2 M9). That is not a failed
            # download: clients that follow the redirect may well get the object there. It goes to review with the target named.
            $layers['RedirectStatus'] = 'Warning'; $layers['HttpStatus'] = 'Warning'
            [void]$ev.Add(('Redirect target (recorded, not contacted): {0}' -f $notFollowed))
            [void]$out.Findings.Add((New-MspkiEndpointFinding -Lead $Lead -Url $Url -Status 'Warning' -Code 'HTTP_REDIRECT' -Layers $layers -Evidence @($ev) `
                -Message ('{0} answers HTTP {1} and redirects to {2}; the redirect was not followed, so the {3} there was not checked.' -f $Url, $http.HttpStatus, $notFollowed, $what) `
                -Notes 'This tool contacts only hosts that an authoritative source (AD, the CA, local policy) or a verified certificate or CRL named. Check that the redirect target is intended and that every client that fetches this URL follows redirects.'))
            return $out
        }
        if ($http.Redirected) {
            $layers['RedirectStatus'] = 'Warning'
            [void]$out.Findings.Add((New-MspkiEndpointFinding -Lead $Lead -Url $Url -Status 'Information' -Code 'HTTP_REDIRECT' `
                -Layers @{ RedirectStatus = 'Warning' } -Evidence @($http.Hops | ForEach-Object { 'Hop: {0} -> {1} {2}' -f $_.Url, $_.HttpStatus, $_.Location }) `
                -Message ('{0} redirects ({1} hop(s)); final URL {2}.' -f $Url, ($http.Hops.Count - 1), $http.FinalUrl) `
                -Notes 'Recorded separately from the download result. Check that every client that fetches this URL follows redirects.'))
        }
        else { $layers['RedirectStatus'] = 'Pass' }
        if ($http.Code -eq 'SIZE_LIMIT' -and $Lead.Kind -notin @('CDP', 'FreshestCRL')) {
            # An AIA answer above the general cap (10 MB) is not a CA certificate, which is a few KB: the location serves something else
            # (audit 2 verification N3). It was not read. It is a failure of the location, with the limit that applied, and the finding
            # makes no claim beyond what was seen, so it is not graded Confirmed.
            $layers['HttpStatus'] = 'Pass'; $layers['ContentStatus'] = 'Fail'
            [void]$out.Findings.Add((New-MspkiEndpointFinding -Lead $Lead -Url $Url -Status 'Fail' -Code 'SIZE_LIMIT' -Layers $layers -Evidence @($ev) `
                -Message ('The {0} location {1} answered with more than {2} MB, the limit for this download. A CA certificate is a few KB, so this is not a certificate; it was not read.' -f $what, $Url, [int]($script:MspkiGeneralMaxBytes / 1MB)) `
                -Notes 'The server answered with HTTP 200, but the body is far larger than any CA certificate. The location may serve a CRL, an installer or a portal page instead of the certificate.'))
            return $out
        }
        if ($http.Code -eq 'SIZE_LIMIT') {
            # The object is larger than the cap, so it was not read. That is a limit of this tool, not a failed download: the server answered
            # and a CRL of this size is normal for a large PKI. Its freshness and signature were not checked.
            $layers['HttpStatus'] = 'Pass'; $layers['ContentStatus'] = 'Skipped'
            [void]$out.Findings.Add((New-MspkiEndpointFinding -Lead $Lead -Url $Url -Status 'Information' -Code 'SIZE_LIMIT' -Layers $layers -Evidence @($ev) -Confidence 'Confirmed' `
                -Message ('The {0} at {1} is larger than the {2} MB limit of this tool, so it was not read: its freshness, issuer and signature were not checked.' -f $what, $Url, [int]($script:MspkiCrlMaxBytes / 1MB)) `
                -Notes 'The server answered with HTTP 200. A large base CRL is normal for a PKI with many revoked certificates.'))
            return $out
        }
        if ($http.Code -ne 'OK') {
            $layers['HttpStatus'] = 'Fail'
            $notes = ''
            if ($http.Code -eq 'HTTP_404' -and $Url -match '\+') { $notes = 'The URL contains "+" (delta CRL name). IIS rejects it unless double escaping is allowed for that folder.' }
            # FIX-6 (D23): the IIS substatus, when the web server named one, tells a refused double escape sequence (404.11) from a missing
            # file (404.0). Only the substatus was read from the answer.
            $sub = ''
            $conf = 'Referenced'
            if ($http.Code -eq 'HTTP_404' -and $null -ne $http.PSObject.Properties['IisSubStatus']) {
                $sub = [string]$http.IisSubStatus
                if ($sub) { [void]$ev.Add(('IIS substatus: {0} ({1})' -f $sub, $(if ($sub -eq '404.11') { 'request filtering refused a double escape sequence in the address' } elseif ($sub -eq '404.0') { 'the web server has no such file' } else { 'named by the web server''s error page' }))); $conf = 'Confirmed' }
                else { [void]$ev.Add('IIS substatus: the answer did not say which kind of "not found" it was (IIS names it only in its detailed error page).') }
            }
            $failed = ('{0} {1}' -f $(if ([int]$http.HttpStatus -gt 0) { 'HTTP {0}' -f $http.HttpStatus } else { '' }), $http.Error).Trim()
            $nfCode = $http.Code
            $nfMsg = 'The {0} could not be downloaded: {1}' -f $what, $failed
            if ($http.Redirected) {
                $nfCode = 'HTTP_REDIRECT'
                $there = [string]@($http.Hops)[-1].Url   # the address of the last request: FinalUrl is only set by an answer
                $nfMsg = 'The address of the {0} redirects to {1}, and the download failed there: {2}' -f $what, $there, $failed
                if ($Url -match '^http://' -and $there -match '^https://') { $notes = 'A CRL or CA certificate must be served over plain HTTP: a client cannot check the certificate of the HTTPS site before it has the CRL.' }
            }
            $nf = New-MspkiEndpointFinding -Lead $Lead -Url $Url -Status 'Fail' -Code $nfCode -Layers $layers -Evidence @($ev) -Notes $notes -Confidence $conf `
                -Message $nfMsg
            if ($sub -eq '404.11' -and $Url -match '\+|%2[Bb]') {
                Add-MspkiConfirmedCause -Finding $nf -Cause 'web-double-escaping-off' -Evidence ('{0} answered HTTP 404 with the IIS substatus 404.11 in this run: request filtering refused the plus sign in the file name because double escaping is not allowed for that folder.' -f $Url)
            }
            [void]$out.Findings.Add($nf)
            return $out
        }
        $layers['HttpStatus'] = 'Pass'
        [void]$ev.Add(('Content-Type: {0}; {1} bytes' -f $http.ContentType, $http.Bytes.Length))
        $bytes = $http.Bytes
    }
    else {
        [void]$out.Findings.Add((New-MspkiEndpointFinding -Lead $Lead -Url $Url -Status 'NotApplicable' -Code 'UNSUPPORTED' `
            -Message ('Unsupported URL type for the {0}.' -f $what)))
        return $out
    }

    # Content: is it the right kind of object, and the expected one?
    if ($Lead.Kind -eq 'AIA') {
        $cert = $null
        # The content type is checked before any certificate object is built: a PKCS #12 / PFX is refused (audit 2 M10).
        $read = ConvertFrom-MspkiCertificateBytes -Bytes $bytes
        if (@($read.Certificates).Count -gt 0) {
            $cert = @($read.Certificates)[0]; $bundle = $(if ($read.ContentType -eq 'Pkcs7') { @($read.Certificates).Count } else { 0 })
            # Lab proof of FIX-5: Windows looks for the issuer in the whole bundle (measured: it builds the full chain from one), so this check does too.
            if ($bundle) {
                $fit = @($read.Certificates | Where-Object { $ExpectedIssuer -contains $_.Subject }) + @($read.Certificates | Where-Object { $ExpectedIssuer -notcontains $_.Subject })
                $cert = $fit[0]
                foreach ($x in $fit) { if ((Test-MspkiAiaCertificateMatch -Downloaded $x -Lead $Lead -KnownCertificates $KnownCertificate -ExpectedIssuer $ExpectedIssuer).Result -eq 'Verified') { $cert = $x; break } }
            }
            Add-MspkiCryptoSighting -Touchpoint 'AIA' -Role 'CA' -Address $Url -RelatedCA ((@($Lead.RelatedCAs) | Where-Object { $_ }) -join ', ') -Certificate $cert
            if ($bundle) { [void]$ev.Add(('PKCS #7 with {0} certificate(s); the one that fits this address is checked.' -f $bundle)) }
        }
        elseif ($read.Error) { [void]$ev.Add(('Content type: {0}. {1}' -f $read.ContentType, $read.Error)) }
        if ($null -eq $cert) {
            $layers['ContentStatus'] = 'Fail'
            $inst = Get-MspkiWrongContentText -Bytes $bytes
            [void]$out.Findings.Add((New-MspkiEndpointFinding -Lead $Lead -Url $Url -Status 'Fail' -Code 'CONTENT_WRONG_TYPE' -Layers $layers -Evidence @($ev) `
                -Message ('The AIA location does not return a certificate{0}.' -f $(if ($inst) { ': ' + $inst } else { '' }))))
            return $out
        }
        $out.Certificate = $cert
        [void]$ev.Add(('Certificate: {0} [{1}] until {2}' -f $cert.Subject, $cert.Thumbprint, $cert.NotAfter.ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ')))
        $m = Test-MspkiAiaCertificateMatch -Downloaded $cert -Lead $Lead -KnownCertificates $KnownCertificate -ExpectedIssuer $ExpectedIssuer
        foreach ($l in $m.Lines) { [void]$ev.Add($l) }
        if ($m.Result -eq 'NameMismatch') {
            # Another CA's certificate is as useless to a client as a missing file, so it is graded like one (HTTP 404).
            $layers['ContentStatus'] = 'Fail'
            [void]$out.Findings.Add((New-MspkiEndpointFinding -Lead $Lead -Url $Url -Status 'Fail' -Code 'CONTENT_MISMATCH' -Layers $layers -Evidence @($ev) `
                -Confidence 'Confirmed' -Message $(if ($bundle) { 'The AIA location returns a bundle of {0} certificates (PKCS #7), and none of them is the expected issuer.' -f $bundle } else { 'The AIA location returns a certificate for {0}, not the expected issuer.' -f $cert.Subject })))
            return $out
        }
        # The key proof above says the downloaded key is the right one. It says nothing about the certificate itself: the key of a CA is
        # public, so a certificate signed with any other key can carry it (audit 2 verification N1). Only a certificate that is
        # identical to an authoritative copy, or whose own signature verifies with a trusted CA certificate, is used or followed.
        $trust = Test-MspkiDownloadedCertificateTrust -Certificate $cert -Authoritative $AuthoritativeCertificate -TrustedIssuers @($KnownCertificate.Values)
        foreach ($l in $trust.Lines) { [void]$ev.Add($l) }
        if ($trust.SignatureValid -eq $false) {
            $layers['ContentStatus'] = 'Fail'
            [void]$out.Findings.Add((New-MspkiEndpointFinding -Lead $Lead -Url $Url -Status 'Fail' -Code 'SIGNATURE_INVALID' -Layers $layers -Evidence @($ev) `
                -Confidence 'Confirmed' -Message ('The AIA location returns a certificate for {0} whose own signature does not verify.' -f $cert.Subject) `
                -Notes 'A client cannot build a chain through this certificate. It is not used to verify anything, and the links inside it are not followed.'))
            return $out
        }
        if ($m.Result -eq 'KeyMismatch') {
            $layers['ContentStatus'] = 'Warning'
            [void]$out.Findings.Add((New-MspkiEndpointFinding -Lead $Lead -Url $Url -Status 'Warning' -Code 'CONTENT_MISMATCH' -Layers $layers -Evidence @($ev) `
                -Confidence 'Confirmed' -Message ('The AIA location returns a certificate with the expected name ({0}), but not the key that signed the certificate(s) that reference it.' -f $cert.Subject) `
                -Notes 'This can be another key generation of the CA (an older CA certificate published at the location of the newer one).'))
            return $out
        }
        $layers['ContentStatus'] = 'Pass'
        # CHECK-5 C5-07: a name that fits is no proof. What was not proven is said as information, never as a pass.
        if ($m.Result -ne 'Verified' -or -not $trust.Trusted) { $layers['ContentStatus'] = 'Unknown' }
        if ($m.Result -eq 'Verified' -and $trust.Trusted -and $cert.NotAfter.ToUniversalTime() -le (Get-MspkiUtcNow)) {
            $out.Validated = $true; $layers['ContentStatus'] = 'Warning'
            [void]$out.Findings.Add((New-MspkiEndpointFinding -Lead $Lead -Url $Url -Status 'Warning' -Code 'OBJECT_EXPIRED' -Layers $layers -Evidence @($ev) `
                -Confidence 'Confirmed' -Message ('The AIA location returns a CA certificate that has run out: {0}, valid until {1:yyyy-MM-dd}. A client that needs it to build a chain gets a chain that is not valid.' -f $cert.Subject, $cert.NotAfter.ToUniversalTime()) `
                -Notes 'After a renewal the new CA certificate has to be copied to this address too, under the name that the certificates carry.'))
        }
        elseif ($m.Result -eq 'Verified' -and $trust.Trusted) {
            $out.Validated = $true
            [void]$out.Findings.Add((New-MspkiEndpointFinding -Lead $Lead -Url $Url -Status 'Pass' -Code 'OK' -Layers $layers -Evidence @($ev) `
                -Confidence 'Confirmed' -Message $(if ($bundle) { 'The AIA location returns a bundle of {0} certificates (PKCS #7), and the CA certificate {1} is in it.' -f $bundle, $cert.Subject } else { 'The AIA location returns the CA certificate {0}.' -f $cert.Subject }) `
                -Notes $(if ($bundle) { 'Windows finds the CA certificate in such a bundle. Some other programs and devices expect a single certificate at this address.' } else { '' })))
        }
        elseif ($m.Result -eq 'Verified') {
            [void]$out.Findings.Add((New-MspkiEndpointFinding -Lead $Lead -Url $Url -Status 'Information' -Code 'OK' -Layers $layers -Evidence @($ev) `
                -Confidence 'Referenced' -Message ('The AIA location returns a certificate with the expected name and key ({0}); the certificate itself was not proven.' -f $cert.Subject) `
                -Notes 'It is not identical to the copy in Active Directory or on the CA, and its own signature was not verified with a trusted CA certificate (a cross-certificate issued by another CA looks like this, and so does a forged one). It is not used to verify anything, and the links inside it are not followed.'))
        }
        else {
            [void]$out.Findings.Add((New-MspkiEndpointFinding -Lead $Lead -Url $Url -Status 'Information' -Code 'OK' -Layers $layers -Evidence @($ev) `
                -Confidence 'Referenced' -Message ('The AIA location returns a certificate with the expected name ({0}); its key could not be verified.' -f $cert.Subject) `
                -Notes 'The name matches, but nothing proved that this is the right key. Links inside this certificate are not followed.'))
        }
        if ($null -ne $http) { Add-MspkiPublicationLabelFinding -Out $out -Lead $Lead -Url $Url -ContentType ([string]$http.ContentType) -Bytes $bytes -Server ([string]$http.Server) }
        return $out
    }

    $crl = $null
    try { $crl = ConvertFrom-MspkiCrl -Bytes $bytes }
    catch { [void]$ev.Add(('Not a CRL: {0}' -f (Get-MspkiErrorInfo $_).Message)) }
    if ($null -eq $crl) {
        $layers['ContentStatus'] = 'Fail'
        $inst = Get-MspkiWrongContentText -Bytes $bytes
        [void]$out.Findings.Add((New-MspkiEndpointFinding -Lead $Lead -Url $Url -Status 'Fail' -Code 'CONTENT_WRONG_TYPE' -Layers $layers -Evidence @($ev) `
            -Message ('The location does not return a {0}{1}.' -f $what, $(if ($inst) { ': ' + $inst } else { '' }))))
        return $out
    }
    $out.Crl = $crl
    Add-MspkiCryptoSighting -Touchpoint 'CDP' -Address $Url -RelatedCA ((@($Lead.RelatedCAs) | Where-Object { $_ }) -join ', ') -Crl $crl
    $layers['ContentStatus'] = 'Pass'
    [void]$ev.Add(('CRL: issuer {0}, number {1}, {2}, next update {3}' -f $crl.Issuer, $crl.CrlNumber, $(if ($crl.IsDelta) { 'delta' } else { 'base' }), $(if ($crl.NextUpdate -is [datetime]) { $crl.NextUpdate.ToString('yyyy-MM-ddTHH:mm:ssZ') } else { '(none)' })))
    # CHECK-5 C5-15: the address of the base CRL must return a base CRL, the address of the delta CRL a delta CRL.
    if (([string]$Lead.Kind -eq 'FreshestCRL') -ne [bool]$crl.IsDelta) {
        $layers['ContentStatus'] = 'Fail'
        [void]$out.Findings.Add((New-MspkiEndpointFinding -Lead $Lead -Url $Url -Status 'Fail' -Code 'CONTENT_MISMATCH' -Layers $layers -Evidence @($ev) -Confidence 'Confirmed' -Rule 'crl-kind-swapped' `
            -Message $(if ($crl.IsDelta) { 'This is the address of the base CRL, but it returns a delta CRL of {0}. A delta CRL lists only the changes since a base CRL, so a client that gets it here has no complete CRL.' -f $crl.Issuer } else { 'This is the address of the delta CRL, but it returns a base CRL of {0}.' -f $crl.Issuer }) `
            -Notes 'Usually both files were given one name: the name of the delta CRL needs the sign "+" that the CA writes into it (the variable <DeltaCRLAllowed> in the CA''s publication address).'))
        return $out
    }
    [void]$out.Findings.Add((New-MspkiEndpointFinding -Lead $Lead -Url $Url -Status 'Pass' -Code 'OK' -Layers $layers -Evidence @($ev) `
        -Confidence 'Confirmed' -Message ('The location returns a {0} {1} from {2}.' -f $(if ($crl.IsDelta) { 'delta' } else { 'base' }), 'CRL', $crl.Issuer)))
    if ($null -ne $http) { Add-MspkiPublicationLabelFinding -Out $out -Lead $Lead -Url $Url -ContentType ([string]$http.ContentType) -Bytes $bytes -Server ([string]$http.Server) }
    return $out
}

function Get-MspkiPublicationLabelIssue {
    <#
    .SYNOPSIS
    How a CRL or CA certificate that was read successfully over HTTP is labelled and encoded. Returns $null when it is as it should be,
    otherwise an object with Message and Evidence (BUILD-2 B2-08, B2-11).

    .DESCRIPTION
    RFC 5280 (CRL distribution points and authority information access) asks an HTTP server to label a CRL application/pkix-crl and a certificate application/pkix-cert (RFC 2585),
    or application/pkcs7-mime for a certs-only bundle, and to serve DER. The IIS defaults (application/x-pkcs7-crl for .crl,
    application/x-x509-ca-cert for .crt) are accepted: Windows and most clients take them. A missing label is reported too. Windows ignores the
    label and also reads Base64 text, so this never fails a check; other clients and devices may refuse the file.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$Kind, [string]$ContentType = '', [byte[]]$Bytes = $null)
    $isCrl = $Kind -in @('CDP', 'FreshestCRL')
    $type = ([string]$ContentType).Split(';')[0].Trim().ToLowerInvariant()
    $ok = $(if ($isCrl) { @('application/pkix-crl', 'application/x-pkcs7-crl') } else { @('application/pkix-cert', 'application/x-x509-ca-cert', 'application/pkcs7-mime', 'application/x-pkcs7-certificates') })
    $want = $(if ($isCrl) { 'application/pkix-crl' } else { 'application/pkix-cert' })
    $what = $(if ($isCrl) { 'CRL' } else { 'CA certificate' })
    $parts = New-Object System.Collections.Generic.List[string]
    $ev = New-Object System.Collections.Generic.List[string]
    $labelWrong = $false
    # A missing label is not reported: only a label that names another type (seen live: text/plain).
    if ($type -and $ok -notcontains $type) {
        $labelWrong = $true
        $parts.Add(('is served with Content-Type {0}; RFC 5280 asks for {1} (RFC 2585)' -f $(if ($type) { $type } else { '(none)' }), $want))
        $ev.Add(('Content-Type received: {0}; accepted: {1}' -f $(if ($type) { $type } else { '(none)' }), ($ok -join ', ')))
    }
    if (-not $isCrl -and $null -ne $Bytes -and $Bytes.Length -gt 0 -and $Bytes[0] -ne 0x30) {
        $parts.Add('is Base64 text, not DER (RFC 5280 asks for DER at an HTTP AIA address)')
        $ev.Add(('First bytes: {0} (a DER certificate starts with 0x30)' -f (($Bytes[0..([Math]::Min(9, $Bytes.Length - 1))] | ForEach-Object { '0x{0:X2}' -f $_ }) -join ' ')))
    }
    if ($parts.Count -eq 0) { return $null }
    return [pscustomobject]@{ Message = ('The {0} at this address {1}. Windows clients still read it; other clients and devices may refuse it.' -f $what, ($parts -join ', and ')); Evidence = @($ev)
        LabelWrong = $labelWrong; ContentType = $type; Wanted = $want; What = $what }
}

function Get-MspkiOcspIssuerSet {
    <#
    .SYNOPSIS
    FIX-15 (owner decision D59, CHECK-3A C3-01): the CA certificates an OCSP request may be built from. Only a CA's CURRENT certificate
    (as the run's own CA identity says: the CA's signing-certificate list, its Enrollment Services object, or, for a CA that is not an
    Enterprise CA, the newest of its own certificates), never a lookalike or a leftover, that is valid now, may issue, and chains through
    the discovered CA certificates, every signature verified, to a root this computer trusts. Pure apart from the read-only trust-store
    test; no chain engine, so Windows fetches nothing.

    .OUTPUTS
    { Eligible = objects { Certificate; Names (lower-case CA name and common name); Basis (one evidence sentence) };
      Reasons = hashtable lower-case CA name -> why no certificate of that CA may be used }
    #>
    [CmdletBinding()]
    param([AllowEmptyCollection()][object[]]$Entries = @(), [scriptblock]$TrustTest = $null, [datetime]$Now = (Get-MspkiUtcNow))
    if ($null -eq $TrustTest) { $TrustTest = { param($tp) Test-MspkiTrustedRoot -Thumbprint $tp } }
    $x509 = [System.Security.Cryptography.X509Certificates.X509Certificate2]
    $prop = { param($o, $n) if ($null -ne $o -and $null -ne $o.PSObject.Properties[$n]) { $o.$n } else { $null } }
    $usable = @($Entries | Where-Object { $null -ne $_ -and (& $prop $_ 'Certificate') -is $x509 })
    $all = @($usable | ForEach-Object { $_.Certificate })
    $eligible = New-Object System.Collections.ArrayList
    $why = @{}
    foreach ($e in $usable) {
        $c = $e.Certificate
        $cn = [string]$c.GetNameInfo([System.Security.Cryptography.X509Certificates.X509NameType]::SimpleName, $false)
        $caName = [string](& $prop $e 'CAName')
        $who = $(if ($caName) { $caName } else { $cn })
        $names = @(@($caName, $cn) | Where-Object { $_ } | ForEach-Object { $_.ToLowerInvariant() } | Sort-Object -Unique)
        if ([bool](& $prop $e 'Lookalike') -or [bool](& $prop $e 'Leftover') -or [string](& $prop $e 'Lifecycle') -ne 'Current') { continue }
        $reason = ''
        if ($c.NotBefore.ToUniversalTime() -gt $Now -or $c.NotAfter.ToUniversalTime() -le $Now) { $reason = ('the current certificate of {0} [{1}] is not valid now (valid {2:yyyy-MM-dd} to {3:yyyy-MM-dd})' -f $who, $c.Thumbprint, $c.NotBefore.ToUniversalTime(), $c.NotAfter.ToUniversalTime()) }
        elseif (-not (Test-MspkiCertificateMayIssue -Certificate $c)) { $reason = ('the current certificate of {0} [{1}] is not marked as a CA certificate' -f $who, $c.Thumbprint) }
        $chainText = ''
        if (-not $reason) {
            $cur = $c
            for ($depth = 0; $depth -lt 8; $depth++) {
                $p = Get-MspkiCertificateParent -Certificate $cur -Candidates $all
                if ($p.Status -eq 'Found') { $cur = $p.Parent; continue }
                if ($p.Status -eq 'SelfSigned') {
                    $trusted = $null
                    try { $trusted = [bool](& $TrustTest $cur.Thumbprint) } catch { $trusted = $null }
                    if ($trusted -eq $true) { $chainText = ('it chains, every signature verified, to the root {0} [{1}], which this computer trusts' -f $cur.Subject, $cur.Thumbprint) }
                    elseif ($null -eq $trusted) { $reason = ('the trust store of this computer could not be read for the root {0} of the current certificate of {1}' -f $cur.Subject, $who) }
                    else { $reason = ('the current certificate of {0} chains to the root {1} [{2}], which this computer does not trust' -f $who, $cur.Subject, $cur.Thumbprint) }
                    break
                }
                if ($p.Status -eq 'NotFound') { $reason = ('the chain of the current certificate of {0} could not be built: the issuer of {1} was not found among the discovered CA certificates' -f $who, $cur.Subject) }
                elseif ($p.Status -eq 'SignatureInvalid') { $reason = ('a signature in the chain of the current certificate of {0} does not verify ({1})' -f $who, $cur.Subject) }
                else { $reason = ('a signature in the chain of the current certificate of {0} could not be checked on this computer ({1})' -f $who, $cur.Subject) }
                break
            }
            if (-not $reason -and -not $chainText) { $reason = ('the chain of the current certificate of {0} is longer than this product follows' -f $who) }
        }
        if ($reason) { foreach ($n in $names) { if (-not $why.ContainsKey($n)) { $why[$n] = $reason } }; continue }
        [void]$eligible.Add([pscustomobject]@{ Certificate = $c; Names = $names
                Basis = ('the current certificate of {0} [{1}] ({2}), valid now; {3}' -f $who, $c.Thumbprint, ([string](& $prop $e 'LifecycleBasis')), $chainText) })
    }
    return [pscustomobject]@{ Eligible = @($eligible); Reasons = $why }
}

function Get-MspkiOcspIssuerCertificate {
    <#
    .SYNOPSIS
    The CA certificate an OCSP request for this lead is built from: the CA's current certificate that is valid now and chains to a trusted
    root (Get-MspkiOcspIssuerSet), for a CA the lead belongs to (its RelatedCAs, taken from CA configuration or a verified certificate),
    the newest one. $null when there is none. FIX-15 (D59, C3-01): never chosen by name alone from the certificates the run happens to
    know; KnownCertificate is kept for the callers and not used to choose.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Lead, [hashtable]$KnownCertificate = @{}, $IssuerSet = $script:MspkiOcspIssuerSet)
    $names = @($Lead.RelatedCAs | Where-Object { $_ } | ForEach-Object { ([string]$_).ToLowerInvariant() })
    if ($names.Count -eq 0 -or $null -eq $IssuerSet) { return $null }
    $now = Get-MspkiUtcNow
    $c = @(@($IssuerSet.Eligible) | Where-Object { $null -ne $_ -and @($_.Names | Where-Object { $names -contains $_ }).Count -gt 0 -and
            $_.Certificate.NotBefore.ToUniversalTime() -le $now -and $_.Certificate.NotAfter.ToUniversalTime() -gt $now } |
        ForEach-Object { $_.Certificate } | Sort-Object -Property NotBefore -Descending)
    if ($c.Count -eq 0) { return $null }
    return $c[0]
}

function Get-MspkiOcspIssuerCertificateList {
    <#
    .SYNOPSIS
    FIX-6 (AUDIT-6B A6B-46, ruling G4): one CA certificate per CA behind a responder address (the current, trusted, valid one of each CA
    the lead belongs to; FIX-15 D59), the newest first, so every CA that names the address is asked about. Empty when there is none.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Lead, [hashtable]$KnownCertificate = @{}, $IssuerSet = $script:MspkiOcspIssuerSet)
    $first = Get-MspkiOcspIssuerCertificate -Lead $Lead -IssuerSet $IssuerSet
    if ($null -eq $first) { return @() }
    $out = New-Object System.Collections.ArrayList
    [void]$out.Add($first)
    $seen = @{ ($first.GetNameInfo([System.Security.Cryptography.X509Certificates.X509NameType]::SimpleName, $false).ToLowerInvariant()) = $true }
    $tps = @{ ($first.Thumbprint) = $true }
    foreach ($n in @($Lead.RelatedCAs | Where-Object { $_ } | ForEach-Object { ([string]$_).ToLowerInvariant() } | Sort-Object -Unique)) {
        if ($seen.ContainsKey($n)) { continue }
        $one = Get-MspkiOcspIssuerCertificate -Lead ([pscustomobject]@{ RelatedCAs = @($n) }) -IssuerSet $IssuerSet
        if ($null -ne $one -and -not $tps.ContainsKey($one.Thumbprint)) { [void]$out.Add($one); $seen[$n] = $true; $tps[$one.Thumbprint] = $true }
    }
    return @($out)
}

function Get-MspkiOcspNotSentReason {
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Lead, [hashtable]$KnownCertificate = @{}, $IssuerSet = $script:MspkiOcspIssuerSet)
    if ([string]$Lead.Trust -notin @('Authoritative', 'Verified')) { return 'the address was not taken from CA configuration or a verified certificate, so no request goes to it: the tool contacts only addresses that a trusted source names.' }
    if (@($Lead.RelatedCAs | Where-Object { $_ }).Count -eq 0) { return 'no CA is known for this address, so the request could not name a certificate.' }
    # FIX-15 (D59): say why the CA's current certificate could not be used, when the run knows.
    if ($null -ne $IssuerSet -and $null -ne $IssuerSet.Reasons) {
        $r = @(@($Lead.RelatedCAs | Where-Object { $_ }) | ForEach-Object { ([string]$_).ToLowerInvariant() } | Where-Object { $IssuerSet.Reasons.ContainsKey($_) } | ForEach-Object { [string]$IssuerSet.Reasons[$_] } | Select-Object -Unique)
        if ($r.Count -gt 0) { return ('{0}, so the request could not name its issuer (it is built only from a CA''s current certificate that is valid now and chains to a trusted root).' -f ($r -join '; ')) }
    }
    return ('no current certificate of {0} that is valid now and chains to a trusted root was read in this run, so the request could not name its issuer (a certificate that only has the CA''s name is never used).' -f (@($Lead.RelatedCAs) -join ', '))
}

function Test-MspkiOcspResponderAnswer {
    <#
    .SYNOPSIS
    Sends one anonymous OCSP request (RFC 6960 GET form, no nonce, no signature, no credentials) to a responder address that CA
    configuration or a verified certificate names, and grades the answer (owner decision D15, F2-01). Returns one finding, or $null when no
    request may or can be sent (the caller then reports why).

    .DESCRIPTION
    The request asks about a test serial number (01) of the CA the address belongs to: what matters is whether the responder answers a valid
    request with a successful, signed response for that CA. A CRL-based responder answers "good" for any number not on its CRL, so the
    status it gives for the test number is reported, not graded. The response signature is not verified.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]$Lead,
        [Parameter(Mandatory = $true)][string]$Url,
        [hashtable]$KnownCertificate = @{},
        [int]$TimeoutMs = 5000,
        [hashtable]$Layers = @{},
        [string[]]$Evidence = @(),
        # FIX-6 (A6B-46): the CA certificate to ask about (one of Get-MspkiOcspIssuerCertificateList); the newest one when not given.
        $Issuer = $null,
        # FIX-6 (A6B-46): the cache question (the fixed test number) is asked once per address, with its first CA only.
        [switch]$SkipCacheCheck
    )
    if ([string]$Lead.Trust -notin @('Authoritative', 'Verified')) { return $null }
    $issuer = $Issuer
    if ($null -eq $issuer) { $issuer = Get-MspkiOcspIssuerCertificate -Lead $Lead -KnownCertificate $KnownCertificate }
    if ($null -eq $issuer) { return $null }
    $ca = $issuer.GetNameInfo([System.Security.Cryptography.X509Certificates.X509NameType]::SimpleName, $false)
    # A serial number unique to this run: no responder can have a cached answer for it, so the answer shows the live service (a fixed
    # number can be answered from the responder's response cache even while its service is stopped: seen in the lab, BUILD-2).
    $serial = $(if ($script:MspkiOcspTestSerial) { $script:MspkiOcspTestSerial } else { '7E' + (Get-MspkiUtcNow).ToString('yyyyMMddHHmmss') })
    $q = New-MspkiOcspRequest -IssuerCertificate $issuer -SerialHex $serial
    $get = Get-MspkiOcspGetUrl -ResponderUrl $Url -RequestBytes $q.Bytes
    $http = Invoke-MspkiHttpGet -Url $get -TimeoutMs $TimeoutMs -MaxBytes $script:MspkiOcspMaxBytes -MaxRedirects 0
    $ev = New-Object System.Collections.ArrayList
    foreach ($e in $Evidence) { [void]$ev.Add($e) }
    [void]$ev.Add(('OCSP request (RFC 6960, GET form, anonymous, no nonce): issuer {0} [{1}], SHA-1 name hash {2}, key hash {3}, test serial number {4} (unique to this run, so it cannot be answered from a cache)' -f $issuer.Subject, $issuer.Thumbprint, $q.NameHashHex, $q.KeyHashHex, $q.SerialHex))
    [void]$ev.Add('Only the GET form was sent; the POST form, which some clients use, was not tried.')
    # FIX-15 (D59): why this certificate names the issuer.
    if ($null -ne $script:MspkiOcspIssuerSet) {
        $b = @(@($script:MspkiOcspIssuerSet.Eligible) | Where-Object { $null -ne $_ -and $_.Certificate.Thumbprint -eq $issuer.Thumbprint } | ForEach-Object { [string]$_.Basis }) | Select-Object -First 1
        if ($b) { [void]$ev.Add(('OCSP request issuer: {0}.' -f $b)) }
    }
    [void]$ev.Add(('Answer: HTTP {0} ({1}), Content-Type {2}, {3} bytes, after {4} ms' -f $http.HttpStatus, $http.Code, $http.ContentType, @($http.Bytes).Count, $http.ElapsedMs))
    $l = @{}; foreach ($k in $Layers.Keys) { $l[$k] = $Layers[$k] }
    $fallback = 'Clients that get no usable OCSP answer fall back to the CRLs (when the certificate names them) or fail the revocation check; every client waits for the OCSP request first.'
    if ($http.Code -eq 'SIZE_LIMIT') {
        $l['HttpStatus'] = 'Pass'; $l['ContentStatus'] = 'Fail'
        return (New-MspkiEndpointFinding -Lead $Lead -Url $Url -Status 'Fail' -Code 'SIZE_LIMIT' -Layers $l -Evidence @($ev) `
            -Message ('The OCSP responder at {0} answered a valid OCSP request with more than {1} KB. An OCSP response is a few KB, so this is not one; it was not read.' -f $Url, [int]($script:MspkiOcspMaxBytes / 1KB)) -Notes $fallback)
    }
    if ($http.Code -ne 'OK') {
        $l['HttpStatus'] = 'Fail'
        $msg = $(if ($http.HttpStatus -eq 503) { 'The OCSP responder at {0} answers HTTP 503 (service unavailable) to a valid OCSP request for {1}.' -f $Url, $ca }
            elseif ($http.HttpStatus -gt 0) { 'The OCSP responder at {0} returns an error to a valid OCSP request for {1}: HTTP {2}.' -f $Url, $ca, $http.HttpStatus }
            else { 'The OCSP responder at {0} gave no answer to a valid OCSP request for {1}: {2} {3}' -f $Url, $ca, $http.Code, $http.Error })
        # FIX-6 (Part C): a 503 that the HTTP driver sent itself confirms that the responder's pool is not running (D23).
        $drv = Get-MspkiHttpDriverUnavailable -Http $http
        if ($drv) { [void]$ev.Add($drv) }
        $f = New-MspkiEndpointFinding -Lead $Lead -Url $Url -Status 'Fail' -Code $(if ($http.HttpStatus -eq 503) { 'SERVICE_FAILING' } else { [string]$http.Code }) -Confidence 'Confirmed' `
            -Layers $l -Evidence @($ev) -Message $msg.Trim() -Notes $fallback
        if ($drv) { Add-MspkiConfirmedCause -Finding $f -Cause 'ocsp-pool-stopped' -Evidence $drv }
        return $f
    }
    if (@($http.Bytes).Count -eq 0) {
        $l['HttpStatus'] = 'Pass'; $l['ContentStatus'] = 'Fail'
        return (New-MspkiEndpointFinding -Lead $Lead -Url $Url -Status 'Fail' -Code 'SERVICE_FAILING' -Confidence 'Confirmed' -Layers $l -Evidence @($ev) `
            -Message ('The OCSP responder at {0} returns an empty answer (HTTP 200, 0 bytes) to a valid OCSP request for {1}.' -f $Url, $ca) -Notes $fallback)
    }
    $l['HttpStatus'] = 'Pass'
    $r = $null
    try { $r = ConvertFrom-MspkiOcspResponse -Bytes $http.Bytes } catch { [void]$ev.Add(('Not an OCSP response: {0}' -f (Get-MspkiErrorInfo $_).Message)) }
    if ($null -eq $r) {
        $l['ContentStatus'] = 'Fail'
        return (New-MspkiEndpointFinding -Lead $Lead -Url $Url -Status 'Fail' -Code 'CONTENT_WRONG_TYPE' -Confidence 'Confirmed' -Layers $l -Evidence @($ev) `
            -Message ('The OCSP responder at {0} answers HTTP 200 to a valid OCSP request, but the answer is not an OCSP response.' -f $Url) -Notes $fallback)
    }
    # PQC-1 (PQ-12): the signature algorithm of the answer and the certificates the responder sent with it.
    Add-MspkiCryptoSighting -Touchpoint 'OCSP' -Address $Url -RelatedCA $ca -OcspResponse $r
    foreach ($ocb in @($r.Certificates)) { try { Add-MspkiCryptoSighting -Touchpoint 'OCSP' -Role 'OCSP' -Address $Url -RelatedCA $ca -Certificate (New-MspkiCertificate -Bytes ([byte[]]$ocb)) } catch { } }
    [void]$ev.Add(('OCSP response status: {0} ({1}); type {2}; produced at {3}; {4} certificate(s) included' -f $r.StatusName, $r.ResponseStatus, $(if ($r.ResponseType) { $r.ResponseType } else { '(none)' }), $(if ($r.ProducedAt) { $r.ProducedAt.ToString('yyyy-MM-ddTHH:mm:ssZ') } else { '-' }), $r.CertificateCount))
    if ($r.ResponseStatus -ne 0) {
        $l['ContentStatus'] = 'Fail'
        return (New-MspkiEndpointFinding -Lead $Lead -Url $Url -Status 'Fail' -Code 'SERVICE_FAILING' -Confidence 'Confirmed' -Layers $l -Evidence @($ev) `
            -Message ('The OCSP responder at {0} answers a valid OCSP request for {1} with the OCSP status "{2}" instead of a signed answer.' -f $Url, $ca, $r.StatusName) -Notes $fallback)
    }
    $mine = @($r.Responses | Where-Object { $_.NameHashHex -eq $q.NameHashHex -and $_.KeyHashHex -eq $q.KeyHashHex -and $_.SerialHex -eq $q.SerialHex })
    if ($r.ResponseType -ne $script:MspkiOcspBasicOid -or $mine.Count -eq 0) {
        $l['ContentStatus'] = 'Warning'
        return (New-MspkiEndpointFinding -Lead $Lead -Url $Url -Status 'Warning' -Code 'CONTENT_MISMATCH' -Confidence 'Confirmed' -Layers $l -Evidence @($ev) `
            -Message ('The OCSP responder at {0} answers "successful", but not with a basic response about the certificate that was asked for ({1}).' -f $Url, $ca) -Notes $fallback)
    }
    $s = $mine[0]
    [void]$ev.Add(('Answer for the test serial number: {0}; revocation data this update {1}, next update {2}' -f $s.CertStatus, $s.ThisUpdate.ToString('yyyy-MM-ddTHH:mm:ssZ'), $(if ($s.NextUpdate) { $s.NextUpdate.ToString('yyyy-MM-ddTHH:mm:ssZ') } else { '(none)' })))
    # FIX-6 (AUDIT-6B A6B-28): what a client checks before it uses the answer: who signed it, that signer's certificate, and whether the
    # revocation data is still current (next update).
    $chk = Test-MspkiOcspResponseSigner -Response $r -Issuer $issuer
    foreach ($x in @($chk.Lines)) { [void]$ev.Add($x) }
    $problems = New-Object System.Collections.Generic.List[string]
    foreach ($x in @($chk.Problems)) { $problems.Add([string]$x) }
    $code = [string]$chk.Code
    if ($null -ne $s.NextUpdate -and $s.NextUpdate -le (Get-MspkiUtcNow)) {
        $problems.Add(('its revocation data for {0} expired on {1} (next update) and was not renewed' -f $ca, $s.NextUpdate.ToString('yyyy-MM-ddTHH:mm:ssZ')))
        if (-not $code) { $code = 'STALE_DATA' }
    }
    $grading = 'The status given for the test serial number is not graded: a CRL-based responder answers "good" for any number that is not on its CRL.'
    if ($problems.Count -gt 0) {
        $l['ContentStatus'] = 'Fail'
        return (New-MspkiEndpointFinding -Lead $Lead -Url $Url -Status 'Fail' -Code $code -Confidence 'Confirmed' -Layers $l -Evidence @($ev) `
            -Message ('The OCSP responder at {0} answers a valid OCSP request for {1}, but clients reject the answer: {2}.' -f $Url, $ca, ($problems -join '; ')) -Notes $fallback)
    }
    if ($chk.Verdict -eq 'Unidentified') {
        $l['ContentStatus'] = 'Warning'
        $pass = New-MspkiEndpointFinding -Lead $Lead -Url $Url -Status 'Warning' -Code 'SIGNATURE_INVALID' -Confidence 'Confirmed' -Layers $l -Evidence @($ev) `
            -Message ('The OCSP responder at {0} answers a valid OCSP request for {1} with a successful response whose signer could not be identified: the signature verifies neither with the CA''s key nor with a certificate in the answer.' -f $Url, $ca) `
            -Notes ('A client accepts such an answer only when this responder is trusted on it by local configuration; every other client rejects it and ' + $fallback.Substring(0, 1).ToLowerInvariant() + $fallback.Substring(1))
    }
    else {
        $l['ContentStatus'] = 'Pass'
        # F4-05 (FIX-5 B2): remember a responder that answers, with the revocation data it holds now (this update of the answer for a number
        # nobody asked about before), so that the endpoint stage can ask it about a serial number a verified CRL lists as revoked.
        $until = $(if ($s.NextUpdate) { $s.NextUpdate.ToString('yyyy-MM-ddTHH:mm:ssZ') } else { '(no next update)' })
        if ($chk.Verdict -eq 'Valid') {
            $by = $(if ($chk.SignerKind -eq 'CA') { 'by the CA itself' } else { 'by its OCSP signing certificate {0}, valid until {1}' -f $chk.Signer.Subject, $chk.Signer.NotAfter.ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ') })
            $pass = New-MspkiEndpointFinding -Lead $Lead -Url $Url -Status 'Pass' -Code 'OK' -Confidence 'Confirmed' -Layers $l -Evidence @($ev) `
                -Message ('The OCSP responder at {0} answers a valid OCSP request for {1} correctly: a successful response signed {2}, with revocation data current until {3} (status "{4}" for a test serial number).' -f $Url, $ca, $by, $until, $s.CertStatus) `
                -Notes $grading
        }
        else {
            $l['ContentStatus'] = 'Unknown'
            $pass = New-MspkiEndpointFinding -Lead $Lead -Url $Url -Status 'Information' -Code 'OK' -Confidence 'Referenced' -Layers $l -Evidence @($ev) `
                -Message ('The OCSP responder at {0} answers a valid OCSP request for {1} with a successful response (status "{2}" for a test serial number); its signature could not be checked on this computer.' -f $Url, $ca, $s.CertStatus) `
                -Notes ('Whether clients accept the answer (its signer and the signer''s certificate) was not checked; see the evidence for why. ' + $grading)
        }
    }
    if ($null -ne $script:MspkiOcspAnswered) {
        [void]$script:MspkiOcspAnswered.Add([pscustomobject]@{ Lead = $Lead; Url = $Url; Issuer = $issuer; Ca = $ca; FreshThisUpdate = $s.ThisUpdate; Layers = $l; TimeoutMs = $TimeoutMs; Pass = $pass })
    }
    # BUILD-2 D1: a Windows Online Responder keeps each signed answer in its response cache (in the IIS worker of /ocsp) until the
    # answer's next update, also after the CA revokes the certificate and the responder loads the new CRL. An answer produced well before
    # it was received shows that cache at work; say so, with what it means for revocations.
    # Second, optional request: the fixed test number 01, which earlier runs asked about. An old answer shows the response cache.
    if ($SkipCacheCheck) { return $pass }
    $q2 = New-MspkiOcspRequest -IssuerCertificate $issuer -SerialHex '01'
    $h2 = Invoke-MspkiHttpGet -Url (Get-MspkiOcspGetUrl -ResponderUrl $Url -RequestBytes $q2.Bytes) -TimeoutMs $TimeoutMs -MaxBytes $script:MspkiOcspMaxBytes -MaxRedirects 0
    $r2 = $null
    if ($h2.Code -eq 'OK') { try { $r2 = ConvertFrom-MspkiOcspResponse -Bytes $h2.Bytes } catch { $r2 = $null } }
    $s2 = $null; if ($null -ne $r2 -and $r2.ResponseStatus -eq 0) { $s2 = @($r2.Responses | Where-Object { $_.SerialHex -eq '01' })[0] }
    $received = Get-MspkiUtcNow
    if ($null -ne $s2 -and $null -ne $r2.ProducedAt -and ($received - $r2.ProducedAt).TotalMinutes -gt 10) {
        $r = $r2; $s = $s2
        [void]$ev.Add(('Second request, fixed test serial number 01: answer produced at {0}, status {1}, next update {2}' -f $r2.ProducedAt.ToString('yyyy-MM-ddTHH:mm:ssZ'), $s2.CertStatus, $(if ($s2.NextUpdate) { $s2.NextUpdate.ToString('yyyy-MM-ddTHH:mm:ssZ') } else { '(none)' })))
        $age = [int]($received - $r.ProducedAt).TotalMinutes
        $cached = New-MspkiEndpointFinding -Lead $Lead -Url $Url -Status 'Information' -Code 'STALE_DATA' -Confidence 'Confirmed' -Layers $l -Evidence @($ev) `
            -Message ('The OCSP responder at {0} answered from its response cache: the answer was produced at {1} ({2} minutes before it was received) and is reused until {3}, also after the CA revokes the certificate it is about.' -f $Url, $r.ProducedAt.ToString('yyyy-MM-ddTHH:mm:ssZ'), $age, $(if ($s.NextUpdate) { $s.NextUpdate.ToString('yyyy-MM-ddTHH:mm:ssZ') } else { 'its next update' })) `
            -Notes 'Normal for a Windows Online Responder. It matters after a revocation: clients that ask about that certificate keep getting the cached answer.'
        return @($pass, $cached)
    }
    return $pass
}

function Test-MspkiOcspRevokedAnswer {
    <#
    .SYNOPSIS
    F4-05 (owner decision D20, FIX-5 B2): asks a responder that answered correctly about one serial number that a verified CRL of the same
    CA key lists as revoked (the most recent revocation), with the same anonymous request (D15). "good" for that number is a finding.

    .DESCRIPTION
    Only CRLs whose signature verifies with the very CA certificate the responder's requests are built from are used, the newest base CRL
    and the newest delta CRL; delta entries first (the newest revocations), entries removed from the CRL (reason removeFromCRL) skipped.
    The answer's revocation data (this update) for a number nobody asked about before tells whether the responder has already loaded the
    CRL that lists the revocation: then a "good" comes from its response cache (proven in the lab, FIX-4 RP-25); else it has not loaded the
    CRL yet. "revoked" is added to the responder's own Pass finding as evidence. Returns a finding or $null.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Answered, [AllowEmptyCollection()][object[]]$Records = @(), [int]$MaxEntries = 20000)
    $issuer = $Answered.Issuer
    $mine = @($Records | Where-Object { $null -ne $_.Crl -and (Test-MspkiCrlIssuerSignature -Crl $_.Crl -Certificates @($issuer)).Valid -eq $true })
    if ($mine.Count -eq 0) { return $null }
    $pickNewest = { param($set) $best = $null; foreach ($r in $set) { if ($null -eq $best -or (Compare-MspkiHexNumber $r.Crl.CrlNumber $best.Crl.CrlNumber) -gt 0) { $best = $r } }; $best }
    $base = & $pickNewest @($mine | Where-Object { -not $_.Crl.IsDelta })
    $delta = & $pickNewest @($mine | Where-Object { $_.Crl.IsDelta })
    $pick = $null; $from = $null; $truncated = $false
    foreach ($rec in @($delta, $base)) {
        if ($null -eq $rec) { continue }
        $re = Get-MspkiCrlRevokedEntry -Crl $rec.Crl -MaxEntries $MaxEntries
        if ($re.Truncated) { $truncated = $true }
        foreach ($e in @($re.Entries | Where-Object { $_.Reason -ne 8 })) {
            if ($null -eq $pick -or $e.RevocationDate -gt $pick.RevocationDate) { $pick = $e; $from = $rec }
        }
        if ($null -ne $pick) { break }
    }
    if ($null -eq $pick) {
        Write-MspkiLog -Level Info -Message ('OCSP {0}: the verified CRLs of {1} list no revoked certificate, so no revoked serial number was asked about.' -f $Answered.Url, $Answered.Ca)
        return $null
    }
    $q = New-MspkiOcspRequest -IssuerCertificate $issuer -SerialHex $pick.SerialHex
    $http = Invoke-MspkiHttpGet -Url (Get-MspkiOcspGetUrl -ResponderUrl $Answered.Url -RequestBytes $q.Bytes) -TimeoutMs $Answered.TimeoutMs -MaxBytes $script:MspkiOcspMaxBytes -MaxRedirects 0
    $r = $null
    if ($http.Code -eq 'OK') { try { $r = ConvertFrom-MspkiOcspResponse -Bytes $http.Bytes } catch { $r = $null } }
    $s = $null
    if ($null -ne $r -and $r.ResponseStatus -eq 0) { $s = @($r.Responses | Where-Object { $_.SerialHex -eq $q.SerialHex -and $_.NameHashHex -eq $q.NameHashHex -and $_.KeyHashHex -eq $q.KeyHashHex })[0] }
    if ($null -eq $s) {
        Write-MspkiLog -Level Warning -Message ('OCSP {0}: no usable answer for the revoked serial number {1} (HTTP {2} {3}); the responder''s own check above stands.' -f $Answered.Url, $pick.SerialHex, $http.HttpStatus, $http.Code)
        return $null
    }
    $kind = $(if ($from.Crl.IsDelta) { 'delta' } else { 'base' })
    $t = { param($d) if ($null -eq $d) { '(none)' } else { ([DateTime]$d).ToString('yyyy-MM-ddTHH:mm:ssZ') } }
    $ev = @(
        ('OCSP request (RFC 6960, GET form, anonymous, no nonce): issuer {0} [{1}], serial number {2}' -f $issuer.Subject, $issuer.Thumbprint, $q.SerialHex),
        ('Chosen from the {0} CRL number 0x{1} at {2} (signature verified with that CA certificate; this update {3}): the most recent revocation it lists, on {4}{5}' -f $kind, $from.Crl.CrlNumber, $from.Url, (& $t $from.Crl.ThisUpdate), (& $t $pick.RevocationDate), $(if ($pick.Reason -ge 0) { ', reason code ' + $pick.Reason } else { '' })),
        ('Answer: {0}; produced at {1}; revocation data this update {2}, next update {3}' -f $s.CertStatus, (& $t $r.ProducedAt), (& $t $s.ThisUpdate), (& $t $s.NextUpdate)),
        ('Revocation data the responder holds now (answer for a serial number nobody asked about before): this update {0}' -f (& $t $Answered.FreshThisUpdate)))
    if ($truncated) { $ev += ('Only the first {0} entries of a CRL were read.' -f $MaxEntries) }
    if ([string]$s.CertStatus -eq 'revoked') {
        if ($null -ne $Answered.Pass) { $Answered.Pass.Evidence = [string[]](@($Answered.Pass.Evidence) + @('Revocation check: ' + ($ev -join ' | '))) }
        return $null
    }
    $l = @{}; foreach ($k in $Answered.Layers.Keys) { $l[$k] = $Answered.Layers[$k] }
    $head = 'The OCSP responder at {0} answers "{1}" for serial number {2} of {3}, which the CA''s {4} CRL number 0x{5} (signature verified) lists as revoked since {6}.' -f $Answered.Url, $s.CertStatus, $q.SerialHex, $Answered.Ca, $kind, $from.Crl.CrlNumber, (& $t $pick.RevocationDate)
    if ([string]$s.CertStatus -ne 'good') {
        $l['ContentStatus'] = 'Warning'
        return (New-MspkiEndpointFinding -Lead $Answered.Lead -Url $Answered.Url -Status 'Warning' -Code 'CONTENT_MISMATCH' -Severity 'Medium' -Confidence 'Confirmed' -Layers $l -Evidence $ev `
            -Message ($head + ' Clients that ask it get no revocation answer for that certificate and fall back to the CRLs or fail the check.') `
            -Notes 'The response signature was not verified. Only one revoked serial number was asked about.')
    }
    $loaded = ($null -ne $Answered.FreshThisUpdate -and $Answered.FreshThisUpdate -ge $from.Crl.ThisUpdate)
    $l['ContentStatus'] = $(if ($loaded) { 'Fail' } else { 'Warning' })
    if ($loaded) {
        $msg = $head + (' The responder has already loaded that CRL (a new question gets revocation data from {0}), so this "good" comes from its response cache (answer produced at {1}). Clients that ask this responder accept the revoked certificate until that answer expires ({2}).' -f (& $t $Answered.FreshThisUpdate), (& $t $r.ProducedAt), (& $t $s.NextUpdate))
        $sf = New-MspkiEndpointFinding -Lead $Answered.Lead -Url $Answered.Url -Status 'Fail' -Code 'STALE_DATA' -Severity 'High' -Confidence 'Confirmed' -Layers $l -Evidence $ev -Message $msg `
            -Notes 'The serial number asked about is the most recent revocation on the CA''s CRL: the certificate most likely to have a cached answer from before its revocation. The response signature was not verified.'
        # FIX-6 (RP-25, D23): both answers came to this run: a new question gets revocation data that holds the CRL, this one a "good" from before it.
        Add-MspkiConfirmedCause -Finding $sf -Cause 'ocsp-response-cache-stale' -Evidence ('{0} answered "good" for serial number {1}, which a verified CRL of the CA lists as revoked, although a new question got revocation data from {2} or later: the "good" comes from the responder''s response cache.' -f $Answered.Url, $pick.SerialHex, (& $t $Answered.FreshThisUpdate))
        return $sf
    }
    $msg = $head + (' The responder''s revocation data is older than that CRL (this update {0}), so it has not loaded the CRL yet; until it does, clients that ask it accept the revoked certificate.' -f (& $t $Answered.FreshThisUpdate))
    return (New-MspkiEndpointFinding -Lead $Answered.Lead -Url $Answered.Url -Status 'Warning' -Code 'STALE_DATA' -Severity 'Medium' -Confidence 'Confirmed' -Layers $l -Evidence $ev -Message $msg `
        -Notes 'Normal for a short time after a revocation (the responder downloads the CRL at its refresh interval). The response signature was not verified.')
}

function Merge-MspkiSameHostFailure {
    <#
    .SYNOPSIS
    B2-07 (FIX-5 B4): one publication host whose name does not resolve gave one identical Fail per AIA/CDP address on it (five in the lab).
    They become one Fail on the first address that names every address in its evidence and message; MergedFrom lists the others
    (category and address) so that Set-MspkiFindingKey gives it their keys too (MergedKeys) and History still pairs them.

    .DESCRIPTION
    Only Fails of the probe stage with the code DNS_FAIL in the categories AIA, CDP and FreshestCRL (one diagnosis topic) are merged, per
    host. Everything else is returned unchanged, in the original order.
    #>
    [CmdletBinding()]
    param([AllowEmptyCollection()][object[]]$Findings = @())
    $all = @($Findings | Where-Object { $null -ne $_ })
    $isDns = { param($f) [string]$f.Stage -eq 'Probe' -and [string]$f.Status -eq 'Fail' -and [string]$f.StatusCode -eq 'DNS_FAIL' -and [string]$f.Category -in @('AIA', 'CDP', 'FreshestCRL') -and [string]$f.Target }
    $groups = @{}
    foreach ($f in $all) { if (& $isDns $f) { $k = ([string]$f.Target).ToLowerInvariant(); if (-not $groups.ContainsKey($k)) { $groups[$k] = New-Object System.Collections.ArrayList }; [void]$groups[$k].Add($f) } }
    $drop = @{}
    foreach ($k in $groups.Keys) {
        $g = $groups[$k]
        if ($g.Count -lt 2) { continue }
        $keep = $g[0]
        $rest = @($g | Select-Object -Skip 1)
        $kinds = @($g | ForEach-Object { [string]$_.Category } | Select-Object -Unique | Sort-Object)
        $keep.Message = ('{0} It is the host of {1} addresses of this run ({2}), and each of them fails the same way; all are listed in the evidence.' -f ([string]$keep.Message).TrimEnd(), $g.Count, ($kinds -join ' and '))
        $keep.Evidence = [string[]](@($keep.Evidence) + @('Addresses on this host that fail the same way: ' + ((@($g | ForEach-Object { '{0} ({1})' -f $_.Endpoint, $_.Category })) -join ' | ')))
        $keep.EntityIds = [string[]](@(@($keep.EntityIds) + @($rest | ForEach-Object { @($_.EntityIds) }) | Where-Object { $_ } | Select-Object -Unique))
        $keep | Add-Member -NotePropertyName 'MergedFrom' -NotePropertyValue @($rest | ForEach-Object { [pscustomobject]@{ Category = [string]$_.Category; Endpoint = [string]$_.Endpoint } }) -Force
        foreach ($r in $rest) { $drop[[string]$r.Id] = $true }
    }
    return @($all | Where-Object { -not $drop.ContainsKey([string]$_.Id) })
}

function Add-MspkiPublicationLabelFinding {
    <#
    .SYNOPSIS
    Adds one Warning (Low) to an endpoint result when Get-MspkiPublicationLabelIssue finds a wrong label or encoding.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Out, [Parameter(Mandatory = $true)]$Lead, [Parameter(Mandatory = $true)][string]$Url, [string]$ContentType = '', [byte[]]$Bytes = $null, [string]$Server = '')
    $issue = Get-MspkiPublicationLabelIssue -Kind ([string]$Lead.Kind) -ContentType $ContentType -Bytes $Bytes
    if ($null -eq $issue) { return }
    $labelFinding = (New-MspkiEndpointFinding -Lead $Lead -Url $Url -Status 'Warning' -Code 'CONTENT_WRONG_TYPE' -Severity 'Low' -Confidence 'Confirmed' `
        -Layers @{ HttpStatus = 'Pass'; ContentStatus = 'Warning' } -Evidence @(@('URL: ' + $Url) + @($issue.Evidence) + @('Server header: {0}' -f $(if ($Server) { $Server } else { '(none)' }))) -Message $issue.Message `
        -Notes 'The file itself was read and checked (see the other finding for this address). This is about how the web server labels or encodes it.')
    # FINISH-1 (D23): "the web server sends another content type" is confirmed here and only here: this run downloaded the file, it
    # is a valid CRL or CA certificate, and the answer carried the content type shown. Base64 text alone is another cause (no stamp).
    # A proxy or another product in front of the web server can put its own label on the file: the MIME list of the site is the cause only when
    # IIS itself gave the answer.
    if ($issue.LabelWrong -and $Server -match 'Microsoft-IIS') {
        Add-MspkiConfirmedCause -Finding $labelFinding -Cause 'http-content-type-wrong' -Evidence ('{0} answered in this run with a valid {1} and the content type {2}; RFC 5280 asks for {3}. The answer came from {4} itself.' -f $Url, $issue.What, $issue.ContentType, $issue.Wanted, $Server)
    }
    [void]$Out.Findings.Add($labelFinding)
}

function Test-MspkiCrlIssuerSignature {
    <#
    .SYNOPSIS
    Finds the issuer of a CRL among the given CA certificates (name, then Authority Key Identifier) and checks the CRL's signature.

    .OUTPUTS
    { Issuer (certificate or $null); Valid ($true verified, $false checked and does not verify, $null could not be checked); Text }
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]$Crl,
        [AllowEmptyCollection()][object[]]$Certificates = @()
    )
    # The same rule as for a downloaded certificate: only the public key of a trusted CA certificate can verify it (audit 2 N1).
    return (Find-MspkiIssuerSignature -SignedBytes $Crl.Bytes -IssuerRawHex $Crl.IssuerRawHex -IssuerName $Crl.Issuer `
        -AuthorityKeyId ([string]$Crl.AuthorityKeyId) -Certificates $Certificates)
}

function Test-MspkiCrlHealth {
    <#
    .SYNOPSIS
    Checks one downloaded CRL: issuer found and signature, expected issuer, base/delta as referenced, and
    freshness against the thresholds (separate for root and subordinate issuers).
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]$Record,
        [AllowEmptyCollection()][object[]]$Certificates = @(),
        [hashtable]$Thresholds = @{},
        [DateTime]$Now = (Get-MspkiUtcNow),
        # The highest CRL number this run saw for the same issuer, type and CA version (signature verified), when the caller knows it.
        [string]$NewestNumber = ''
    )
    $t = Get-MspkiThreshold -Override $Thresholds
    $crl = $Record.Crl
    $lead = $Record.Lead
    $sig = Test-MspkiCrlIssuerSignature -Crl $crl -Certificates $Certificates
    $issuer = $sig.Issuer; $sigOk = $sig.Valid; $sigText = $sig.Text
    $isRoot = $false
    if ($null -ne $issuer) { $isRoot = ((ConvertTo-MspkiHex $issuer.SubjectName.RawData) -eq (ConvertTo-MspkiHex $issuer.IssuerName.RawData)) }
    if ($isRoot) { $warn = $t.RootCrlWarningPercent; $crit = $t.RootCrlCriticalPercent; $kind = 'root CA' }
    else { $warn = $t.IssuingCrlWarningPercent; $crit = $t.IssuingCrlCriticalPercent; $kind = 'subordinate CA' }
    $fr = Get-MspkiCrlFreshness -Crl $crl -WarningPercent $warn -CriticalPercent $crit -Now $Now
    $type = 'base'
    if ($crl.IsDelta) { $type = 'delta' }
    $ev = @(
        ('Location: {0}' -f $Record.Url),
        ('Issuer: {0}' -f $crl.Issuer),
        ('Type: {0} CRL{1}' -f $type, $(if ($crl.IsDelta) { ' (base CRL number 0x{0})' -f $crl.BaseCrlNumber } else { '' })),
        ('CRL number: 0x{0} (hexadecimal, as the Windows tools show it)' -f $crl.CrlNumber),
        ('This update: {0}' -f $crl.ThisUpdate.ToString('yyyy-MM-ddTHH:mm:ssZ')),
        ('Next update: {0}' -f $(if ($null -ne $crl.NextUpdate) { $crl.NextUpdate.ToString('yyyy-MM-ddTHH:mm:ssZ') } else { '(none)' })),
        ('Validity: {0} h; used {1}%; {2} h left' -f $fr.ValidityHours, $fr.PercentUsed, $fr.HoursLeft),
        ('Thresholds ({0}): warning {1}%, critical {2}%' -f $kind, $warn, $crit),
        ('Signature: {0}' -f $sigText),
        ('Revoked entries: {0}' -f $crl.RevokedCount)
    )
    if ($crl.CAVersion) { $ev += ('CA version: {0}' -f $crl.CAVersion) }
    # FIX-1 item 1.3 (A5-02, PD-4): the time the CA planned to publish the next CRL (the Microsoft "Next CRL Publish" extension). Between
    # that time and the next update the old and the new CRL overlap; a CRL still served after it, with no newer one seen, means the CA
    # did not publish on time. One rule, here; the Timeline, the CA card and the reports read the finding.
    $overdue = $false; $lateHours = 0.0
    if ($null -ne $crl.NextPublish) {
        $lateMin = ($Now.ToUniversalTime() - $crl.NextPublish).TotalMinutes
        $lateHours = [math]::Round($lateMin / 60.0, 1)
        $newerSeen = ($NewestNumber -and (Compare-MspkiHexNumber $crl.CrlNumber $NewestNumber) -lt 0)
        $overdue = ($lateMin -gt [double]$t.CrlPublicationGraceMinutes -and -not $newerSeen)
        $ev += ('Next CRL publish: {0}{1}' -f $crl.NextPublish.ToString('yyyy-MM-ddTHH:mm:ssZ'), $(
                if ($overdue) { ' (overdue by {0} h; grace period {1} min; no newer CRL was seen in this run)' -f $lateHours, $t.CrlPublicationGraceMinutes }
                elseif ($lateMin -gt 0 -and $newerSeen) { ' (passed; a newer CRL, number {0}, was seen at another location)' -f $NewestNumber }
                elseif ($lateMin -gt 0) { ' (passed {0} min ago, inside the grace period of {1} min)' -f [int]$lateMin, $t.CrlPublicationGraceMinutes }
                else { ' (not reached yet)' }))
    }
    if ($Record.PSObject.Properties['LinksNotFollowed'] -and @($Record.LinksNotFollowed).Count -gt 0) {
        $ev += ('Links in this CRL not followed (its signature was not verified with a discovered CA certificate): {0}' -f (@($Record.LinksNotFollowed) -join ', '))
    }
    if (-not $crl.IsDelta) {
        if (@($crl.FreshestCrlUrls).Count -gt 0) { $ev += ('Delta CRLs: published ({0})' -f ($crl.FreshestCrlUrls -join ', ')) }
        else { $ev += 'Delta CRLs: not referenced (no Freshest CRL extension) - a configuration fact, not an error.' }
    }
    $status = $fr.Status; $code = $fr.StatusCode
    # B2-05 (FIX-5 B4): the CA is named by its name, as every other finding names it; its full subject stays in the evidence (Issuer).
    $caName = Get-MspkiShortName $crl.Issuer
    $msg = '{0} CRL of {1} at {2}: {3}% of its lifetime used, {4} h left.' -f $type, $caName, $Record.Url, $fr.PercentUsed, $fr.HoursLeft
    if ($code -eq 'OBJECT_EXPIRED') { $msg = '{0} CRL of {1} at {2} has expired ({3}).' -f $type, $caName, $Record.Url, $crl.NextUpdate.ToString('yyyy-MM-ddTHH:mm:ssZ') }
    # Seen on a real CA: with only the delta CRL expired, Windows called the revocation check "offline" and the CA below did not start.
    if ($code -eq 'OBJECT_EXPIRED' -and $crl.IsDelta) { $msg += ' A base CRL that is still valid does not help: it names this delta CRL, and Windows needs both.' }
    if ($code -eq 'NOT_APPLICABLE') { $msg = '{0} CRL of {1} at {2} has no next update.' -f $type, $caName, $Record.Url }
    $overdueSeverity = ''
    # Overdue publication: a Warning while the CRL is still valid. An expired CRL, or one inside the critical part of its lifetime, is
    # the more serious finding and keeps its own code.
    if ($overdue -and $status -in @('Pass', 'Warning') -and $code -in @('OK', 'OBJECT_EXPIRING')) {
        $status = 'Warning'; $code = 'PUBLICATION_OVERDUE'; $overdueSeverity = 'Medium'
        $msg = '{0} CRL of {1} at {2} is past the time the CA planned to publish the next one ({3}, {4} h ago), and this run saw no newer CRL. It stays valid until {5} ({6} h left); after that, revocation checks fail.' -f `
            $type, $caName, $Record.Url, $crl.NextPublish.ToString('yyyy-MM-ddTHH:mm:ssZ'), $lateHours, $crl.NextUpdate.ToString('yyyy-MM-ddTHH:mm:ssZ'), $fr.HoursLeft
    }
    $expected = @($Record.ExpectedIssuer); $rule = ''
    if ($status -notin @('Fail', 'Critical') -and $expected.Count -gt 0 -and $expected -notcontains $crl.Issuer) {
        # Another CA's CRL is as useless to a client as a missing file, so it is graded like one (HTTP 404).
        $status = 'Fail'; $code = 'CONTENT_MISMATCH'
        $msg = 'The CRL at {0} is issued by {1}, not by the expected CA.' -f $Record.Url, $crl.Issuer
        $ev += ('Expected issuer: {0}' -f ($expected -join ' | '))
    }
    if ($status -notin @('Fail', 'Critical') -and $lead.Kind -eq 'FreshestCRL' -and -not $crl.IsDelta) {
        $status = 'Warning'; $code = 'CONTENT_MISMATCH'; $rule = 'crl-kind-swapped'
        $msg = 'The Freshest CRL location {0} returns a base CRL, not a delta CRL.' -f $Record.Url
    }
    if ($status -notin @('Fail', 'Critical') -and $lead.Kind -eq 'CDP' -and $crl.IsDelta -and [string]$lead.Id -notlike 'CA-*') {
        $status = 'Fail'; $code = 'CONTENT_MISMATCH'; $rule = 'crl-kind-swapped'
        $msg = 'The address of the base CRL {0} returns a delta CRL.' -f $Record.Url
    }
    if ($sigOk -eq $false) {
        $status = 'Fail'; $code = 'SIGNATURE_INVALID'; $rule = ''
        $msg = 'The CRL at {0} has a signature that does not verify.' -f $Record.Url
    }
    $confidence = 'Referenced'
    $chain = 'Unknown'
    if ($sigOk -eq $true) { $confidence = 'Confirmed'; $chain = 'Pass' }
    elseif ($sigOk -eq $false) { $chain = 'Fail' }
    $notes = ''
    if ($null -eq $sigOk) { $notes = 'The signature and the issuer could not be validated (no usable issuer certificate was discovered, or the signature could not be checked): this is not a bad signature.' }
    $sc = Resolve-MspkiScopeStatus -Status $status -Scope $lead.Scope
    if ($sc.Capped) { $status = $sc.Status; $ev += $sc.Evidence }
    $severity = $sc.Severity
    if ($code -eq 'PUBLICATION_OVERDUE' -and -not $sc.Capped) { $severity = $overdueSeverity }
    if ($code -eq 'OBJECT_EXPIRING' -and -not $sc.Capped) { $severity = $(if ($status -eq 'Critical') { 'Medium' } else { 'Low' }) }
    if ($code -eq 'PUBLICATION_OVERDUE') { $notes = (($notes + ' A CA that is running publishes its CRLs by itself at this time. The usual reason for a late CRL is that Certificate Services is not running on the CA host; the others are a publication that failed or a CA that is published by hand.').Trim()) }
    # F-05: an expired CRL whose signature verifies with a discovered CA certificate is an outage now: every client that checks
    # revocation against it fails. Graded like the offline root's expired CRL (HierarchyHealth): Critical, severity High.
    if ($code -eq 'OBJECT_EXPIRED' -and $status -eq 'Fail' -and $sigOk -eq $true -and -not $sc.Capped) {
        $status = 'Critical'; $severity = 'High'
        $ev += 'Graded Critical: the CRL is signed by a discovered CA certificate, so clients that check revocation against it fail now.'
    }
    $finding = New-MspkiFinding -Stage 'Analysis' -Category 'CRL' -Role 'CDPEndpoint' -Target $caName -Endpoint $Record.Url `
        -RelatedCA (@($lead.RelatedCAs) -join ', ') -Status $status -StatusCode $code -Confidence $confidence -Sources @($lead.Sources) `
        -Scope $lead.Scope -Severity $severity -Message $msg -Evidence $ev -Notes $notes -Layers @{ ContentStatus = 'Pass'; ChainStatus = $chain } -Rule $rule
    if ($Record.PSObject.Properties['ReviewOnly'] -and $Record.ReviewOnly) { $finding = ConvertTo-MspkiReviewFinding -Finding $finding -Reason $Record.ReviewReason }
    return $finding
}

function Compare-MspkiHexNumber {
    [CmdletBinding()]
    param([string]$A, [string]$B)
    $a1 = ([string]$A).TrimStart('0'); $b1 = ([string]$B).TrimStart('0')
    if ($a1.Length -ne $b1.Length) { return [math]::Sign($a1.Length - $b1.Length) }
    return [math]::Sign([string]::CompareOrdinal($a1.ToUpperInvariant(), $b1.ToUpperInvariant()))
}

function Test-MspkiCrlConsistency {
    <#
    .SYNOPSIS
    Across locations: a location that serves an older CRL (lower CRL number) than another location for the
    same issuer and type is reported as STALE_DATA. Only CRLs whose signature verified with a discovered CA certificate can set the newest
    number (a forged or damaged CRL with a high number must not mark the good locations as stale); when no signature could be verified at all
    the comparison is Referenced, not Confirmed (audit 2 L8).
    #>
    [CmdletBinding()]
    param([AllowEmptyCollection()][object[]]$Records = @(), [string[]]$ExcludeUrl = @(), [AllowEmptyCollection()][object[]]$Certificates = @())
    $out = New-Object System.Collections.ArrayList
    $verified = @{}
    foreach ($r in @($Records)) { $verified[[string]$r.Url] = ($null -ne $r.Crl -and (Test-MspkiCrlIssuerSignature -Crl $r.Crl -Certificates $Certificates).Valid -eq $true) }
    $groups = @($Records | Group-Object { '{0}|{1}|{2}' -f $_.Crl.IssuerRawHex, $_.Crl.IsDelta, $_.Crl.CAVersion })
    foreach ($g in $groups) {
        if ($g.Count -lt 2) { continue }
        $trusted = @($g.Group | Where-Object { $verified[[string]$_.Url] })
        $basis = 'Confirmed'
        if ($trusted.Count -eq 0) { $trusted = @($g.Group); $basis = 'Referenced' }
        $max = ''
        foreach ($r in $trusted) { if (-not $max -or (Compare-MspkiHexNumber $r.Crl.CrlNumber $max) -gt 0) { $max = $r.Crl.CrlNumber } }
        $newest = @($trusted | Where-Object { (Compare-MspkiHexNumber $_.Crl.CrlNumber $max) -eq 0 } | ForEach-Object { $_.Url })
        foreach ($r in $g.Group) {
            if ($ExcludeUrl -contains $r.Url) { continue }
            if ((Compare-MspkiHexNumber $r.Crl.CrlNumber $max) -lt 0) {
                $type = 'base'
                if ($r.Crl.IsDelta) { $type = 'delta' }
                $sf = New-MspkiFinding -Stage 'Analysis' -Category 'CRL' -Role 'CDPEndpoint' -Target (Get-MspkiShortName $r.Crl.Issuer) -Endpoint $r.Url `
                    -RelatedCA (@($r.Lead.RelatedCAs) -join ', ') -Status 'Warning' -StatusCode 'STALE_DATA' -Confidence $basis `
                    -Sources @($r.Lead.Sources) -Scope $r.Lead.Scope -Layers @{ ContentStatus = 'Warning' } `
                    -Message ('{0} serves {1} CRL number {2}; another location serves the newer number {3}.' -f $r.Url, $type, $r.Crl.CrlNumber, $max) `
                    -Evidence (@(('Newest at: {0}' -f ($newest -join ', ')), ('This update here: {0}' -f $r.Crl.ThisUpdate.ToString('yyyy-MM-ddTHH:mm:ssZ'))) + $(if ($basis -ne 'Confirmed') { @('Signatures: not verified for any of these CRLs (no issuer certificate was discovered or the signature could not be checked), so the comparison rests on the CRL numbers alone.') } else { @() })) `
                    -Notes 'Publication to this location may have stopped or be delayed.'
                if ($r.PSObject.Properties['ReviewOnly'] -and $r.ReviewOnly) { $sf = ConvertTo-MspkiReviewFinding -Finding $sf -Reason $r.ReviewReason }
                [void]$out.Add($sf)
            }
        }
    }
    return , $out.ToArray()
}

function Add-MspkiDnsAliasMissingCause {
    <#
    .SYNOPSIS
    FIX-6 C (D23, cause dns-alias-missing, RP-03): a CDP or AIA address whose name did not resolve on this computer is a missing name in
    the forest's DNS only when the DNS servers of this forest, asked directly (Get-MspkiForestDnsAnswer: at most three domain controllers,
    read-only, cached), say the name does not exist, and the name lies in a DNS domain of this forest. A failure on this computer alone
    is never this evidence. Asks nothing with -SkipNetwork or for a name outside the forest. Returns how many findings got the cause.
    #>
    [CmdletBinding()]
    param([AllowEmptyCollection()][object[]]$Findings = @(), [AllowNull()]$Inventory, [int]$TimeoutSeconds = 5, [switch]$SkipNetwork)
    if ($SkipNetwork) { return 0 }
    $roots = @()
    if ($null -ne $Inventory -and $null -ne $Inventory.PSObject.Properties['AdContext'] -and $null -ne $Inventory.AdContext) {
        $roots = @($Inventory.AdContext.ForestDomains | Where-Object { $_ } | ForEach-Object { ([string]$_).ToLowerInvariant().TrimEnd('.') })
    }
    if ($roots.Count -eq 0) { return 0 }
    $answers = @{}
    $n = 0
    foreach ($f in @($Findings | Where-Object { $null -ne $_ })) {
        if ([string]$f.Stage -ne 'Probe' -or [string]$f.Category -notin @('AIA', 'CDP', 'FreshestCRL') -or [string]$f.StatusCode -ne 'DNS_FAIL' -or -not [string]$f.Endpoint) { continue }
        $u = $null
        if (-not [System.Uri]::TryCreate([string]$f.Endpoint, [System.UriKind]::Absolute, [ref]$u) -or ($u.Scheme -ne 'http' -and $u.Scheme -ne 'https')) { continue }
        $h = ConvertTo-MspkiHostName $u.Host
        if (@($roots | Where-Object { $h.EndsWith('.' + $_) }).Count -eq 0) { continue }
        if (-not $answers.ContainsKey($h)) { $answers[$h] = Get-MspkiForestDnsAnswer -HostName $h -Inventory $Inventory -TimeoutSeconds $TimeoutSeconds }
        $d = $answers[$h]
        if ($null -eq $d -or [string]$d.State -ne 'NoSuchName') { continue }
        # One address alone can hold a typing error, which gives the same answer. Two different addresses with the same name do not.
        $named = @($Findings | Where-Object { $null -ne $_ -and [string]$_.Endpoint -match ('^(?i)https?://' + [regex]::Escape($h) + '(?=[:/]|$)') } | ForEach-Object { ([string]$_.Endpoint).ToLowerInvariant() } | Select-Object -Unique).Count
        $said = (@($d.Answers) | Where-Object { $null -ne $_ } | ForEach-Object { '{0}: {1}' -f $_.Server, $_.Detail }) -join '; '
        $ev = ('The DNS servers of this forest, asked directly ({0}), say that {1} does not exist{2}; the name lies in a DNS domain of this forest, so the record that this address needs is missing from the zone, not only from this computer''s view.' -f (@($d.Servers) -join ', '), $h, $(if ($said) { ' (' + $said + ')' } else { '' }))
        $f.Evidence = [string[]](@($f.Evidence) + $ev)
        # The failed lookup and the authoritative "no such name" are both this run's own observations.
        $f.Confidence = 'Confirmed'
        if ($named -lt 2) { $f.Evidence = [string[]](@($f.Evidence) + ('Only one address of this run names {0}: a typing error in that address would give the same answer.' -f $h)); $n++; continue }
        $ev += (' {0} different addresses of this run name it, so it is not a typing error in one of them.' -f $named)
        Add-MspkiConfirmedCause -Finding $f -Cause 'dns-alias-missing' -Evidence $ev
        $n++
    }
    return $n
}
function Add-MspkiWebSiteStoppedCause {
    <#
    .SYNOPSIS
    FIX-6 C, changed by FIX-7 (VERIFY-1 V1-22): a CDP or AIA address whose TCP connection was refused, while the same host, or another
    name that resolved to the same address, accepted a connection on another port in this run, gets that observation in its evidence:
    the computer is up and reachable and only that port has no listener. That FITS a stopped web site, but no web server, a moved binding
    and a moved role look the same, and the run cannot read the site's state, so the cause web-site-stopped (RP-24) is NOT stamped (D23).
    A timeout (a firewall drops), a refusal with no other port seen, and other address kinds get nothing. Pure: it reads the findings and
    the probe results of this run, contacts nothing. Returns how many findings got the observation.
    #>
    [CmdletBinding()]
    param([AllowEmptyCollection()][object[]]$Findings = @())
    $tcp = @(Get-MspkiProbeCacheEntryList -Prefix 'tcp|' | Where-Object { $null -ne $_ -and [string]$_.Status -eq 'Pass' -and [string]$_.Target -match '^(.+):(\d+)$' })
    $addrOf = {
        param([string]$h)
        $d = Get-MspkiProbeCacheEntry -Key ('dns|{0}' -f $h)
        if ($null -eq $d -or [string]$d.Status -ne 'Pass') { return @() }
        return @(@($d.Addresses) | ForEach-Object { [string]$_ } | Where-Object { $_ })
    }
    $n = 0
    foreach ($f in @($Findings | Where-Object { $null -ne $_ })) {
        if ([string]$f.Stage -ne 'Probe' -or [string]$f.Category -notin @('AIA', 'CDP', 'FreshestCRL') -or [string]$f.StatusCode -ne 'TCP_FAIL' -or -not [string]$f.Endpoint) { continue }
        $u = $null
        if (-not [System.Uri]::TryCreate([string]$f.Endpoint, [System.UriKind]::Absolute, [ref]$u) -or ($u.Scheme -ne 'http' -and $u.Scheme -ne 'https')) { continue }
        $h = ConvertTo-MspkiHostName $u.Host
        $own = Get-MspkiProbeCacheEntry -Key ('tcp|{0}|{1}' -f $h, $u.Port)
        if ($null -eq $own -or $null -eq $own.PSObject.Properties['Refused'] -or -not [bool]$own.Refused) { continue }
        $mine = @(& $addrOf $h)
        $other = $null
        foreach ($t in $tcp) {
            $m = [regex]::Match([string]$t.Target, '^(.+):(\d+)$')
            $oh = $m.Groups[1].Value; $op = [int]$m.Groups[2].Value
            if ($op -eq $u.Port) { continue }
            $same = ($oh -eq $h)
            if (-not $same -and $mine.Count -gt 0) { $same = @(& $addrOf $oh | Where-Object { $mine -contains $_ }).Count -gt 0 }
            if ($same) { $other = [pscustomobject]@{ Host = $oh; Port = $op }; break }
        }
        if ($null -eq $other) { continue }
        $via = $(if ($other.Host -eq $h) { $h } else { '{0} (same address {1})' -f $other.Host, ($mine -join ', ') })
        $ev = ('{0} refused the connection on TCP {1} (the computer answered: nothing listens on that port), while {2} accepted a connection on TCP {3} in this run: the computer is up and reachable, and nothing listens on the port of this address. That fits a stopped web site, but no web server installed, a site binding moved to another port and the publication role moved to another computer look the same; on its own this observation confirms no cause, and only the state of the site read on the web server can.' -f $h, $u.Port, $via, $other.Port)
        $f.Evidence = [string[]](@($f.Evidence) + $ev)
        # The refusal is this run's own observation; with the second fact the claim "nothing listens there" is confirmed.
        $f.Confidence = 'Confirmed'
        # FIX-7 V1-22: the stopped site itself is only a fit (D23), so the cause web-site-stopped (RP-24) is not stamped.
        $n++
    }
    return $n
}
function Add-MspkiWebSiteStateEvidence {
    <#
    .SYNOPSIS
    FIX-8 (owner decision D31): for a PKI address (AIA, CDP, Freshest CRL, OCSP, CEP, CES) that failed in a way a stopped site or pool
    explains (TCP refused, no answer on the port, or HTTP 503), on a host that is not a CA host and that this run's own evidence names (an Authoritative or
    Verified lead, or an Enrollment Services address), reads the state of the IIS site and pool on that web server once (read-only,
    time-limited, cached; Get-MspkiWebHostState) and adds it as evidence. The cause web-site-stopped (RP-24) is confirmed only when this
    read saw the site that binds the address's port Stopped. When the read is not possible the evidence says "Could not check" and why.
    Never changes a status, so never the exit code. Reads nothing with -SkipNetwork. Returns how many findings got a line.
    #>
    [CmdletBinding()]
    param([AllowEmptyCollection()][object[]]$Findings = @(), [AllowNull()]$Inventory = $null, [int]$TimeoutSeconds = 5, [switch]$SkipNetwork)
    if ($SkipNetwork) { return 0 }
    $forest = @()
    $dc = $(if ($null -ne $Inventory -and $null -ne $Inventory.PSObject.Properties['AdContext'] -and $null -ne $Inventory.AdContext -and $null -ne $Inventory.AdContext.PSObject.Properties['DomainController']) { [string]$Inventory.AdContext.DomainController } else { '' })
    $caHosts = @()
    if ($null -ne $Inventory) {
        if ($null -ne $Inventory.PSObject.Properties['AdContext'] -and $null -ne $Inventory.AdContext -and $null -ne $Inventory.AdContext.PSObject.Properties['ForestDomains']) {
            $forest = @($Inventory.AdContext.ForestDomains | Where-Object { $_ } | ForEach-Object { [string]$_ })
        }
        if ($null -ne $Inventory.PSObject.Properties['EnterpriseCAs']) {
            $caHosts = @(@($Inventory.EnterpriseCAs) | Where-Object { $null -ne $_ -and $_.DnsHostName } | ForEach-Object { ConvertTo-MspkiHostName ([string]$_.DnsHostName) })
        }
    }
    $caAddr = $null
    $n = 0
    foreach ($f in @($Findings | Where-Object { $null -ne $_ })) {
        if ([string]$f.Stage -notin @('Probe', 'Analysis') -or [string]$f.Category -notin @('AIA', 'CDP', 'FreshestCRL', 'OCSP', 'CEP', 'CES')) { continue }
        if ([string]$f.Status -ne 'Fail' -or -not [string]$f.Endpoint) { continue }
        # HTTP 503 (a stopped application pool answers it) is recorded under HTTP_500 with the number in the message.
        # LAB-7 (seen live): behind the Windows firewall a stopped web service does not refuse, it stays silent, exactly like a blocked port.
        $silent = ([string]$f.StatusCode -eq 'TIMEOUT' -and [string]$f.Message -match 'does not accept connections on TCP')
        if (-not ($silent -or [string]$f.StatusCode -eq 'TCP_FAIL' -or ([string]$f.StatusCode -eq 'HTTP_500' -and [string]$f.Message -match '\b503\b'))) { continue }
        $u = $null
        if (-not [System.Uri]::TryCreate([string]$f.Endpoint, [System.UriKind]::Absolute, [ref]$u) -or ($u.Scheme -ne 'http' -and $u.Scheme -ne 'https')) { continue }
        $h = ConvertTo-MspkiHostName $u.Host
        if ([string]$f.StatusCode -eq 'TCP_FAIL') {
            $own = Get-MspkiProbeCacheEntry -Key ('tcp|{0}|{1}' -f $h, $u.Port)
            if ($null -eq $own -or $null -eq $own.PSObject.Properties['Refused'] -or -not [bool]$own.Refused) { continue }
        }
        # Only a host this run's own evidence names (rule 4), and never a CA host (D31 covers hosts that are not CAs).
        if (-not (Test-MspkiTrustedLeadHost -HostName $h)) { continue }
        if ($silent) {
            # The other web port of the same server (one connection, nothing is sent): an answer there means that only this port is closed.
            $other = $(if ($u.Port -eq 80) { 443 } else { 80 })
            $tp = Test-MspkiTcpPort -HostName $h -Port $other -TimeoutMs ([math]::Max(1000, $TimeoutSeconds * 1000))
            if ([string]$tp.Status -eq 'Pass') {
                $line = ('TCP: port {0} of {1} accepted a connection in this run, port {2} did not answer: the server is on, and only this port is closed.' -f $other, $h, $u.Port)
                if (@($f.Evidence) -notcontains $line) { $f.Evidence = [string[]](@($f.Evidence) + $line); $n++ }
            }
        }
        if ($caHosts -contains $h) { continue }
        $t = Get-MspkiWebHostReadTarget -HostName $h -ForestDomains $forest -TimeoutSeconds $TimeoutSeconds -DomainController $dc
        if ($null -eq $t -or -not $t.Allowed) { continue }
        if ($caHosts -contains [string]$t.HostName) { continue }
        if ($null -eq $caAddr) {
            $caAddr = @()
            foreach ($c in $caHosts) { $d = Get-MspkiProbeCacheEntry -Key ('dns|{0}' -f $c); if ($null -ne $d -and [string]$d.Status -eq 'Pass') { $caAddr += @($d.Addresses | ForEach-Object { [string]$_ }) } }
        }
        if (@(@($t.Addresses) | Where-Object { $caAddr -contains [string]$_ }).Count -gt 0) { continue }
        # A silent server is asked for its state only when its remote management port answers: a server that is off costs one short wait, not 30 s.
        if ($silent -and -not $t.Local -and [string](Test-MspkiTcpPort -HostName ([string]$t.HostName) -Port 5985 -TimeoutMs ([math]::Max(1000, $TimeoutSeconds * 1000))).Status -ne 'Pass') {
            $s = [pscustomobject]@{ Read = $false; Service = ''; Detail = 'WinRM: no connection on TCP 5985' }
        }
        else { $s = Get-MspkiWebHostState -HostName ([string]$t.HostName) -Local:([bool]$t.Local) -TimeoutSeconds ([math]::Max(30, $TimeoutSeconds * 6)) }
        $where = $(if ($t.Local) { 'this computer' } else { [string]$t.HostName })
        $how = $(if ($t.Local) { 'read on this computer in this run' } else { 'read on {0} through remote management (WinRM) in this run' -f $t.HostName })
        $svc = $(if ([string]$s.Service) { 'web service (W3SVC) {0}' -f $s.Service } else { 'web service (W3SVC) not read' })
        if ([string]$s.Service -and [string]$s.Service -ne 'Running') {
            # Without the web service no site runs, whatever state a site shows; the script for a stopped site is not offered from this line.
            $line = ('IIS on {0} ({1}): the web service (W3SVC) is {2}, so no web site of this server answers.' -f $where, $how, $s.Service)
            if (@($f.Evidence) -notcontains $line) { $f.Evidence = [string[]](@($f.Evidence) + $line); $n++ }
            continue
        }
        if (-not $s.Read) {
            $line = ('IIS on {0}: Could not check the state of the web site that serves {1} ({2}; {3}). Reading it needs {4}; nothing is confirmed and no fix script is offered from it.' -f $where, $u.GetLeftPart([System.UriPartial]::Authority), (ConvertTo-MspkiWebReadReason -Detail ([string]$s.Detail) -Local ([bool]$t.Local)), $svc, (Get-MspkiRightPhrase -Kind LocalAdmin -Name ([string]$t.HostName) -Role 'the web server'))
            if (@($f.Evidence) -notcontains $line) { $f.Evidence = [string[]](@($f.Evidence) + $line); $n++ }
            continue
        }
        $m = Select-MspkiWebSiteForAddress -State $s -Url $u.AbsoluteUri
        if (@($m.Sites).Count -eq 0) {
            $line = ('IIS on {0} ({1}; {2}): no web site binds {3} port {4}{5}. The binding was moved or removed, or another web server serves this address; nothing is confirmed.' -f $where, $how, $svc, $u.Scheme, $u.Port, $(if ($t.Local -or $t.HostName -ne $h) { ' for ' + $h } else { '' }))
            if (@($f.Evidence) -notcontains $line) { $f.Evidence = [string[]](@($f.Evidence) + $line); $n++ }
            continue
        }
        $siteText = (@($m.Sites) | ForEach-Object { '''{0}'' is {1}' -f $_.Name, $_.State }) -join ', '
        $poolText = $(if ($m.Pool) { '; its application pool ''{0}'' is {1}' -f $m.Pool, $(if ($m.PoolState) { $m.PoolState } else { 'not read' }) } else { '' })
        $line = ('IIS on {0} ({1}; {2}): the web site that binds {3} port {4}, {5}{6}.' -f $where, $how, $svc, $u.Scheme, $u.Port, $siteText, $poolText)
        if (@($f.Evidence) -notcontains $line) { $f.Evidence = [string[]](@($f.Evidence) + $line); $n++ }
        $stopped = @(@($m.Sites) | Where-Object { [string]$_.State -eq 'Stopped' })
        if ($stopped.Count -gt 0 -and $stopped.Count -eq @($m.Sites).Count) {
            # FIX-8 (live cycle L1): a refused port of an address named by a certificate, CRL or AD is Referenced; the web server's own
            # state, read in this run, confirms it (as the IIS substatus 404.11 does, FIX-6). An Inferred finding stays as it is.
            if ([string]$f.Confidence -eq 'Referenced') { $f.Confidence = 'Confirmed' }
            Add-MspkiConfirmedCause -Finding $f -Cause 'web-site-stopped' -Evidence ('The IIS site ''{0}'' on {1}, which binds {2} port {3} of this address, was read in this run as Stopped ({4}).' -f $stopped[0].Name, $where, $u.Scheme, $u.Port, $how)
        }
    }
    return $n
}

function Add-MspkiWebFileMissingCause {
    <#
    .SYNOPSIS
    FIX-6 C (D23, cause crl-file-missing-on-web, RP-20): a CRL address that answered HTTP 404 is a file missing from the web folder only
    when the run has these facts too: the same folder (same scheme, host, port and path) served another file of the same CA in this run, so
    the site and the folder work; the file name is the one Windows gives the CRL of this CA, so the address holds no wrong name; and either
    IIS itself said 404.0 (no such file), or that folder served another CRL and the name holds no plus sign, so neither a file type that the
    web server does not know (404.3) nor double escaping (404.11) is behind the answer.
    Pure: it reads the findings it is given and contacts nothing. Returns how many findings got the cause.
    #>
    [CmdletBinding()]
    param([AllowEmptyCollection()][object[]]$Findings = @())
    $all = @($Findings | Where-Object { $null -ne $_ })
    $folderOf = {
        param([string]$u)
        $x = $null
        if (-not [System.Uri]::TryCreate($u, [System.UriKind]::Absolute, [ref]$x) -or ($x.Scheme -ne 'http' -and $x.Scheme -ne 'https')) { return '' }
        $path = $x.AbsolutePath
        $i = $path.LastIndexOf('/')
        if ($i -lt 0) { return '' }
        return ('{0}://{1}:{2}{3}' -f $x.Scheme, $x.Host, $x.Port, $path.Substring(0, $i + 1)).ToLowerInvariant()
    }
    $casOf = { param($f) @(([string]$f.RelatedCA -split ',') | ForEach-Object { $_.Trim().ToLowerInvariant() } | Where-Object { $_ }) }
    $served = @($all | Where-Object { [string]$_.Stage -eq 'Probe' -and [string]$_.Category -in @('AIA', 'CDP', 'FreshestCRL') -and [string]$_.HttpStatus -eq 'Pass' -and [string]$_.Endpoint })
    $n = 0
    foreach ($f in $all) {
        if ([string]$f.Stage -ne 'Probe' -or [string]$f.Category -notin @('CDP', 'FreshestCRL') -or [string]$f.Status -ne 'Fail' -or [string]$f.StatusCode -ne 'HTTP_404') { continue }
        $url = [string]$f.Endpoint
        $folder = & $folderOf $url
        if (-not $folder) { continue }
        $zero = (@($f.Evidence) -match '^IIS substatus: 404\.0(?![0-9])').Count -gt 0
        $plus = ($url -match '\+|%2[Bb]')
        if ($plus -and -not $zero) { continue }
        # Any other reason that IIS names (404.3 unknown file type, 404.7 refused ending, 404.11 double escaping) is the cause itself.
        if (-not $zero -and (@($f.Evidence) -match '^IIS substatus: 404\.\d').Count -gt 0) { continue }
        $mine = @(& $casOf $f)
        if ($mine.Count -eq 0) { continue }
        $other = @($served | Where-Object { [string]$_.Endpoint -ne $url -and (& $folderOf ([string]$_.Endpoint)) -eq $folder -and @(& $casOf $_ | Where-Object { $mine -contains $_ }).Count -gt 0 }) | Sort-Object { @(& $casOf $_).Count } | Select-Object -First 1
        if ($null -eq $other) { continue }
        $crlServed = @($served | Where-Object { [string]$_.Endpoint -ne $url -and (& $folderOf ([string]$_.Endpoint)) -eq $folder -and [string]$_.Endpoint -match '\.crl(\?|$)' }).Count -gt 0
        $leaf = [System.Uri]::UnescapeDataString(($url -split '[?#]')[0].Split('/')[-1]).ToLowerInvariant()
        $usual = ($leaf -match '^(?<n>.+?)(\(\d+\))?\+?\.crl$' -and @($mine) -contains $Matches['n'])
        $f.Evidence = [string[]](@($f.Evidence) + ('The same folder served another file in this run that the addresses of this CA lead to (a file of the CA itself is preferred): {0} ({1}, HTTP 200; CA(s): {2}).' -f $other.Endpoint, $other.Category, $other.RelatedCA))
        if (-not $usual) { $f.Evidence = [string[]](@($f.Evidence) + 'The file name in the address is not the one that Windows gives the CRL of this CA, so the address may simply hold a wrong name.'); continue }
        $f.Evidence = [string[]](@($f.Evidence) + 'The file name in the address is the one that Windows gives the CRL of this CA.')
        if (-not $zero -and -not $crlServed) { $f.Evidence = [string[]](@($f.Evidence) + 'No CRL came from this folder in this run, only other files: the web server may not know the file type .crl, which gives the same answer.'); continue }
        # The 404 itself is this run's own observation; with the second fact the claim "the file is missing there" is confirmed.
        $f.Confidence = 'Confirmed'
        $why = $(if ($zero) { 'IIS answered 404.0 (no such file)' } else { 'the folder also served another CRL, and the file name needs no double escaping' })
        Add-MspkiConfirmedCause -Finding $f -Cause 'crl-file-missing-on-web' -Evidence ('{0} answered HTTP 404 in this run while the same folder served {1} (a file that the addresses of the same CA lead to), and {2}: the CRL file is missing from that web folder.' -f $url, $other.Endpoint, $why)
        $n++
    }
    return $n
}

function Add-MspkiOcspServiceState {
    <#
    .SYNOPSIS
    FIX-6 (AUDIT-6B A6B-10, owner decisions OD-11 and D23): for an OCSP responder on an Enterprise CA host (Enrollment Services in AD) that
    answered a valid OCSP request with an error (HTTP 500 or a failing service), reads the state of the Online Responder service on that
    host once (read-only, time-limited, cached; the same read as for Certificate Services) and adds it as evidence. The cause "the Online
    Responder service is stopped" is confirmed only when the state was read as Stopped. Returns how many findings got a line.
    #>
    [CmdletBinding()]
    param([AllowEmptyCollection()][object[]]$Findings = @(), $Inventory = $null, [int]$TimeoutSeconds = 5, [switch]$SkipNetwork)
    if ($SkipNetwork -or $null -eq $Inventory) { return 0 }
    $caHosts = @(@($Inventory.EnterpriseCAs) | Where-Object { $null -ne $_ -and $_.DnsHostName } | ForEach-Object { ([string]$_.DnsHostName).ToLowerInvariant() })
    if ($caHosts.Count -eq 0) { return 0 }
    $n = 0
    foreach ($f in @($Findings | Where-Object { $null -ne $_ })) {
        if ([string]$f.Category -ne 'OCSP' -or [string]$f.Stage -ne 'Probe' -or [string]$f.Status -ne 'Fail' -or [string]$f.StatusCode -notin @('HTTP_500', 'SERVICE_FAILING')) { continue }
        $h = ([string]$f.Target).ToLowerInvariant()
        if ($caHosts -notcontains $h) { continue }
        $s = Get-MspkiCaServiceState -HostName $h -ServiceName 'OCSPSvc' -TimeoutSeconds ([math]::Max(30, $TimeoutSeconds * 6))
        if ($s.Read) { $line = 'Online Responder service (OCSPSvc) on {0}: {1} (read from the host''s service manager in this run).' -f $h, $s.State }
        else { $line = 'Online Responder service (OCSPSvc) on {0}: could not be read with this account ({1}). Reading it needs {2}; the error has a cause this run cannot see.' -f $h, (ConvertTo-MspkiServiceReadReason -Detail ([string]$s.Detail)), (Get-MspkiRightPhrase -Kind LocalAdmin -Name $h) }
        if (@($f.Evidence) -notcontains $line) { $f.Evidence = [string[]](@($f.Evidence) + $line); $n++ }
        if ($s.Read -and [string]$s.State -eq 'Stopped') {
            Add-MspkiConfirmedCause -Finding $f -Cause 'ocsp-service-stopped' -Evidence ('The OCSP responder on {0} answered a valid OCSP request with an error, and the state of its Online Responder service was read on that host in this run: Stopped.' -f $h)
        }
    }
    return $n
}

function Get-MspkiDeadAddressFinding {
    <#
    .SYNOPSIS
    CHECK-5 C5-20: a web name that this run used, that has several addresses, and of which at least one answers and at least one does not.

    .DESCRIPTION
    A program connects to one address of a name; which one is chance. This run may have met a good one while other computers meet the dead
    one. One TCP connection to each IPv4 address that DNS already gave in this run (at most 8 for a name), on the port already used; nothing
    is sent. Findings of the same name and port that failed get the reason as their rule; else one Warning is returned for the name.
    IPv6 addresses are not judged: this computer may have no IPv6 at all.
    #>
    [CmdletBinding()]
    param([AllowEmptyCollection()][object[]]$Findings = @(), [int]$TimeoutSeconds = 5, [switch]$SkipNetwork)
    if ($SkipNetwork) { return @() }
    $names = [ordered]@{}
    foreach ($f in @($Findings | Where-Object { $null -ne $_ -and [string]$_.Category -in @('AIA', 'CDP', 'CRL', 'OCSP', 'CEP', 'CES', 'NDES') -and [string]$_.Status -in @('Pass', 'Warning', 'Fail', 'Critical') -and [string]$_.TcpStatus })) {
        $u = $null
        if (-not [uri]::TryCreate([string]$f.Endpoint, [UriKind]::Absolute, [ref]$u) -or $u.Scheme -notin @('http', 'https')) { continue }
        $k = '{0}|{1}' -f $u.Host.ToLowerInvariant(), $u.Port
        if (-not $names.Contains($k)) { $names[$k] = New-Object System.Collections.ArrayList }
        [void]$names[$k].Add($f)
    }
    foreach ($k in $names.Keys) {
        $hostName, $port = $k -split '\|'
        $dns = Get-MspkiProbeCacheEntry -Key ('dns|{0}' -f (ConvertTo-MspkiHostName $hostName))
        if ($null -eq $dns -or [string]$dns.Status -ne 'Pass') { continue }
        $all = @(@($dns.Addresses) | ForEach-Object { [string]$_ } | Where-Object { $_ -match '^\d{1,3}(\.\d{1,3}){3}$' } | Sort-Object -Unique)
        if ($all.Count -lt 2) { continue }
        $good = @(); $dead = @(); $refused = $false; $lines = @()
        foreach ($a in @($all | Select-Object -First 8)) {
            $t = Test-MspkiTcpPort -HostName $a -Port ([int]$port) -TimeoutMs ([math]::Max(1000, $TimeoutSeconds * 1000))
            if ([string]$t.Status -eq 'Pass') { $good += $a; $lines += ('Address {0}: answers on TCP {1}' -f $a, $port) }
            else { $dead += $a; if ($t.Refused) { $refused = $true }; $lines += ('Address {0}: {1} on TCP {2}' -f $a, $(if ($t.Refused) { 'the computer there refused the connection' } else { 'no answer' }), $port) }
        }
        if ($all.Count -gt 8) { $lines += ('{0} more address(es) were not tried.' -f ($all.Count - 8)) }
        if ($good.Count -eq 0 -or $dead.Count -eq 0) { continue }
        $text = 'The name {0} has {1} addresses, and {2} of them ({3}) {4} on TCP port {5}. A computer that gets such an address first waits or fails; another one notices nothing.' -f `
            $hostName, $all.Count, $dead.Count, ($dead -join ', '), $(if ($dead.Count -eq 1) { 'does not answer' } else { 'do not answer' }), $port
        $failed = @($names[$k] | Where-Object { [string]$_.TcpStatus -in @('Fail', 'Timeout') })
        foreach ($f in $failed) {
            $f.Message = ('{0} {1}' -f ([string]$f.Message).TrimEnd(), $text)
            $f.Evidence = [string[]](@($f.Evidence) + $lines)
            $f | Add-Member -NotePropertyName 'Rule' -NotePropertyValue 'name-dead-address' -Force
            # Another address of the same name answers, so this is not one stopped web site behind the name.
            [void](Remove-MspkiConfirmedCause -Finding $f -Cause 'web-site-stopped')
        }
        if ($failed.Count -gt 0) { continue }
        $first = $names[$k][0]
        New-MspkiFinding -Stage 'Probe' -Category ([string]$first.Category) -Role ([string]$first.Role) -Scope ([string]$first.Scope) -Target $hostName -Endpoint ([string]$first.Endpoint) -Status 'Warning' -StatusCode 'TCP_FAIL' `
            -Severity 'Medium' -Confidence 'Confirmed' -Rule 'name-dead-address' -Sources @('Probe:DNS', 'Probe:TCP') -Layers @{ DnsStatus = 'Pass'; TcpStatus = 'Fail' } -Message $text -Evidence $lines `
            -Notes 'Tried from this computer only. A network device can answer differently for other computers.'
    }
}

function Invoke-MspkiEndpointAnalysis {
    <#
    .SYNOPSIS
    Probes every AIA / CDP / Freshest CRL / OCSP lead (all URL variants), follows links found in downloaded
    certificates and CRLs (depth + 1), then checks every CRL and cross-checks CRL numbers between locations.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]$Discovery,
        [hashtable]$Thresholds = @{},
        [int]$TimeoutSeconds = 5,
        [switch]$SkipNetwork
    )
    $findings = New-Object System.Collections.ArrayList
    $records = New-Object System.Collections.ArrayList
    $crlLinkQueue = New-Object System.Collections.ArrayList
    $certMap = @{}
    # The CA certificates from AD and the CAs, by the SHA-256 of their DER: a downloaded certificate identical to one of these is an
    # authoritative copy (audit 2 N1). $certMap grows with downloaded certificates that were proven; this map never does.
    $authMap = @{}
    foreach ($k in $Discovery.Certificates.Keys) {
        $c = $Discovery.Certificates[$k]
        $certMap[$k] = $c
        if ($null -ne $c) { $authMap[(Get-MspkiSha256Hex -Bytes $c.RawData)] = $c }
    }
    $caCerts = @(Get-MspkiDiscoveredCertificateEntry -Discovery $Discovery)
    # FIX-15 (D59, C3-01): an OCSP request names only a CA's current certificate that is valid now and chains to a trusted root.
    $script:MspkiOcspIssuerSet = Get-MspkiOcspIssuerSet -Entries $caCerts
    $dc = ''
    if ($null -ne $Discovery.Inventory.AdContext) { $dc = $Discovery.Inventory.AdContext.DomainController }
    $kinds = @('AIA', 'CDP', 'FreshestCRL', 'OCSP')
    $done = @{}
    $round = 0
    $script:MspkiOcspAnswered = New-Object System.Collections.ArrayList
    do {
        $null = @(Merge-MspkiShortNameLead -TimeoutSeconds $TimeoutSeconds -SkipNetwork:$SkipNetwork)
        $pending = @(Get-MspkiLead | Where-Object { $kinds -contains $_.Kind -and -not $done.ContainsKey($_.Key) })
        foreach ($lead in $pending) {
            $done[$lead.Key] = $true
            $expected = Get-MspkiExpectedIssuerName -Lead $lead -Certificates $certMap -CACertificates $caCerts
            # What carries this URL decides how a failure is graded: a URL that only expired or historical certificates carry is a review item.
            $grade = Get-MspkiLeadGrading -Lead $lead -Inventory $Discovery.Inventory -KnownCertificates $certMap
            foreach ($url in @($lead.Variants)) {
                # One URL that fails in an unexpected way is one finding for that URL; the other URLs of the run are still probed (N9).
                try {
                    $r = Test-MspkiLeadEndpoint -Lead $lead -Url $url -DomainController $dc -TimeoutSeconds $TimeoutSeconds `
                        -SkipNetwork:$SkipNetwork -ExpectedIssuer $expected -KnownCertificate $certMap -AuthoritativeCertificate $authMap
                }
                catch {
                    if ($_.Exception -is [System.OperationCanceledException]) { throw }
                    $r = [pscustomobject]@{ Findings = (New-Object System.Collections.ArrayList); Certificate = $null; Validated = $false; Crl = $null; Url = $url }
                    [void]$r.Findings.Add((New-MspkiEndpointFinding -Lead $lead -Url $url -Status 'Error' -Code 'INTERNAL_ERROR' `
                        -Message ('Checking {0} stopped with an unexpected error: {1}' -f $url, (Get-MspkiErrorInfo $_).Message) -Confidence 'Confirmed' `
                        -Notes 'This is a fault in the tool, not in the location. The other locations of the run were still checked.'))
                }
                foreach ($f in $r.Findings) {
                    if ($grade.ReviewOnly) { $f = ConvertTo-MspkiReviewFinding -Finding $f -Reason $grade.Reason }
                    [void]$findings.Add($f)
                }
                # Where this object was seen, or expected and missing (entity graph). "Tested" = at least one layer really ran.
                $tested = @($r.Findings | Where-Object { $_.Status -notin @('Skipped', 'NotApplicable') }).Count -gt 0
                try { Register-MspkiProbeResult -Lead $lead -Url $url -Result $r -KnownCertificates $certMap -Tested:$tested }
                catch { Write-MspkiLog -Level Warning -Message ('Entity graph: could not record {0}: {1}' -f $url, $_.Exception.Message) }
                # A downloaded certificate is used (to verify signatures, and for the links inside it) only when it is the expected
                # issuer, its key is proven AND the certificate itself is trusted (an authoritative copy, or its own signature verifies
                # with a trusted CA certificate; audit 2 N1): otherwise a changed or planted file could steer where this tool connects next.
                if ($null -ne $r.Certificate -and $r.Validated) {
                    $c = $r.Certificate
                    if (-not $certMap.ContainsKey($c.Thumbprint)) { $certMap[$c.Thumbprint] = $c }
                    foreach ($u in (Get-MspkiCertificateUrl -Certificate $c)) {
                        if ($u.Kind -eq 'Error') { continue }
                        [void](Add-MspkiLead -Url $u.Url -Kind $u.Kind -Source ('Cert:{0}:{1}' -f $c.Thumbprint, $u.Kind) `
                            -Origin ('certificate {0} downloaded from {1}' -f $c.Subject, $url) -Depth ($lead.Depth + 1) -Trust 'Verified')
                    }
                }
                elseif ($null -ne $r.Certificate) {
                    Write-MspkiLog -Level Warning -Message ('Certificate {0} downloaded from {1} was not proven to be the expected issuer; its links are not followed.' -f $r.Certificate.Subject, $url)
                }
                if ($null -ne $r.Crl) {
                    $rec = [pscustomobject]@{ Url = $url; Lead = $lead; Crl = $r.Crl; ExpectedIssuer = $expected; ReviewOnly = $grade.ReviewOnly; ReviewReason = $grade.Reason
                        LinksFollowed = $false; LinksNotFollowed = @() }
                    [void]$records.Add($rec)
                    if (@($r.Crl.FreshestCrlUrls).Count -gt 0) { [void]$crlLinkQueue.Add($rec) }
                }
            }
        }
        # Links inside a downloaded CRL (Freshest CRL) are followed only when the CRL's signature verified with a discovered CA
        # certificate (audit 2 H1): an unsigned or changed CRL, served over plain http, must not choose where this tool connects
        # next. This runs after each round, so a CA certificate proven in this round can verify a CRL of the same round.
        # Other CRL extensions (Issuing Distribution Point) are read as facts only and never followed.
        $verifyWith = @($certMap.Values)
        foreach ($rec in @($crlLinkQueue)) {
            $sig = Test-MspkiCrlIssuerSignature -Crl $rec.Crl -Certificates $verifyWith
            if ($sig.Valid -ne $true) { continue }
            $rec.LinksFollowed = $true
            [void]$crlLinkQueue.Remove($rec)
            foreach ($u in @($rec.Crl.FreshestCrlUrls)) {
                [void](Add-MspkiLead -Url $u -Kind 'FreshestCRL' -Source ('Crl:{0}:FreshestCRL' -f $rec.Crl.Sha1) -Trust 'Verified' `
                    -Origin ('CRL of {0} downloaded from {1} (signature verified)' -f $rec.Crl.Issuer, $rec.Url) -Depth ($rec.Lead.Depth + 1) -RelatedCA (@($rec.Lead.RelatedCAs) -join ', '))
            }
        }
        $round++
    } while ($pending.Count -gt 0 -and $round -lt 10)
    foreach ($rec in @($crlLinkQueue)) {
        $rec.LinksNotFollowed = @($rec.Crl.FreshestCrlUrls)
        Write-MspkiLog -Level Warning -Message ('CRL of {0} downloaded from {1}: its signature was not verified with a discovered CA certificate, so its {2} Freshest CRL link(s) were not followed.' -f $rec.Crl.Issuer, $rec.Url, @($rec.Crl.FreshestCrlUrls).Count)
    }
    try { $null = Add-MspkiOcspServiceState -Findings @($findings) -Inventory $Discovery.Inventory -TimeoutSeconds $TimeoutSeconds -SkipNetwork:$SkipNetwork }
    catch { Write-MspkiLog -Level Warning -Message ('Online Responder service state not read: {0}' -f $_.Exception.Message) }
    try { $null = Add-MspkiWebFileMissingCause -Findings @($findings) }
    catch { Write-MspkiLog -Level Warning -Message ('Missing web file check not made: {0}' -f $_.Exception.Message) }
    try { $null = Add-MspkiDnsAliasMissingCause -Findings @($findings) -Inventory $Discovery.Inventory -TimeoutSeconds $TimeoutSeconds -SkipNetwork:$SkipNetwork }
    catch { Write-MspkiLog -Level Warning -Message ('Missing DNS name check not made: {0}' -f $_.Exception.Message) }
    try { $null = Add-MspkiWebSiteStoppedCause -Findings @($findings) }
    catch { Write-MspkiLog -Level Warning -Message ('Stopped web site check not made: {0}' -f $_.Exception.Message) }
    try { $null = Add-MspkiWebSiteStateEvidence -Findings @($findings) -Inventory $Discovery.Inventory -TimeoutSeconds $TimeoutSeconds -SkipNetwork:$SkipNetwork }
    catch {
        if ($_.Exception -is [System.OperationCanceledException]) { throw }
        Write-MspkiLog -Level Warning -Message ('Web site state not read: {0}' -f $_.Exception.Message)
    }
    $left =@(Get-MspkiLead | Where-Object { $kinds -contains $_.Kind -and -not $done.ContainsKey($_.Key) })
    if ($left.Count -gt 0) {
        Write-MspkiLog -Level Warning -Message ('Stopped after {0} rounds of link following; {1} lead(s) were not probed.' -f $round, $left.Count)
        Add-MspkiRunLimit -Text ('Link following stopped after {0} rounds: {1} URL(s) were not probed.' -f $round, $left.Count)
    }

    Write-MspkiLeadLimitSummary
    $allCerts = @($certMap.Values)
    $live = @{}
    if ($null -ne $Discovery.PSObject.Properties['CAProperties'] -and $Discovery.CAProperties -is [hashtable]) { $live = $Discovery.CAProperties }
    $ownCrls = @(Get-MspkiCaOwnCrl -EnterpriseCAs @($Discovery.Inventory.EnterpriseCAs) -LiveProperties $live)
    # FIX-1 item 1.3: the newest CRL number this run saw per issuer, type and CA version (signature verified, or the CA's own copy), so
    # that "past its next-publish time" is said only of the newest CRL; an older copy at one location is the stale-copy finding.
    $newest = @{}
    $noteNewest = {
        param($crl)
        $k = '{0}|{1}|{2}' -f $crl.IssuerRawHex, $crl.IsDelta, $crl.CAVersion
        if (-not $newest.ContainsKey($k) -or (Compare-MspkiHexNumber $crl.CrlNumber $newest[$k]) -gt 0) { $newest[$k] = [string]$crl.CrlNumber }
    }
    # Judging the CRLs is pure computing (signatures), which can take long on a busy computer: a cancelled run stops at the next CRL.
    foreach ($rec in $records) { Assert-MspkiNotCancelled; if ($null -ne $rec.Crl -and (Test-MspkiCrlIssuerSignature -Crl $rec.Crl -Certificates $allCerts).Valid -eq $true) { & $noteNewest $rec.Crl } }
    foreach ($own in $ownCrls) { if ($null -ne $own.Crl) { & $noteNewest $own.Crl } }
    foreach ($rec in $records) {
        Assert-MspkiNotCancelled
        $nk = '{0}|{1}|{2}' -f $rec.Crl.IssuerRawHex, $rec.Crl.IsDelta, $rec.Crl.CAVersion
        [void]$findings.Add((Test-MspkiCrlHealth -Record $rec -Certificates $allCerts -Thresholds $Thresholds -NewestNumber $(if ($newest.ContainsKey($nk)) { $newest[$nk] } else { '' })))
    }
    try { Register-MspkiCaOwnCrl -OwnCrls $ownCrls }
    catch { Write-MspkiLog -Level Warning -Message ('Entity graph: could not record the CAs'' own CRLs: {0}' -f $_.Exception.Message) }
    $judgedUrls = @()
    Assert-MspkiNotCancelled
    if ($ownCrls.Count -gt 0) {
        $pub = Test-MspkiCaCrlPublication -CaCrls $ownCrls -Records @($records) -Certificates $allCerts -Thresholds $Thresholds
        foreach ($f in $pub.Findings) { [void]$findings.Add($f) }
        $judgedUrls = @($pub.JudgedUrls)
    }
    foreach ($f in (Test-MspkiCrlConsistency -Records @($records) -ExcludeUrl $judgedUrls -Certificates $allCerts)) { [void]$findings.Add($f) }
    # F4-05 (FIX-5 B2, D20): each responder that answered correctly is asked about the most recent revocation on its CA's verified CRL.
    foreach ($a in @($script:MspkiOcspAnswered)) {
        try { $f = Test-MspkiOcspRevokedAnswer -Answered $a -Records @($records); if ($null -ne $f) { [void]$findings.Add($f) } }
        catch {
            if ($_.Exception -is [System.OperationCanceledException]) { throw }
            Write-MspkiLog -Level Warning -Message ('OCSP {0}: the revoked-serial question failed: {1}' -f $a.Url, (Get-MspkiErrorInfo $_).Message)
        }
    }
    $script:MspkiOcspAnswered = $null
    # B2-07 (FIX-5 B4): one unresolvable publication host is one Fail, not one per address on it.
    return , @(Merge-MspkiSameHostFailure -Findings $findings.ToArray())
}
