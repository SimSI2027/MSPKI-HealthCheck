# OCSP request writer and response reader (RFC 6960) for the anonymous health check of an Online Responder (owner decision D15,
# 2026-11-30; F2-01). Pure PowerShell over in-box .NET: it builds and reads DER bytes. Nothing is compiled, nothing is signed, no nonce
# is sent and no credential is used. The request names one certificate by its issuer (name and key hashes) and a serial number.

$script:MspkiOcspStatusName = @{ 0 = 'successful'; 1 = 'malformedRequest'; 2 = 'internalError'; 3 = 'tryLater'; 5 = 'sigRequired'; 6 = 'unauthorized' }
$script:MspkiOcspBasicOid = '1.3.6.1.5.5.7.48.1.1'
$script:MspkiOcspMaxBytes = 65536
$script:MspkiOcspTestSerial = ''   # tests only: a fixed serial number for the health request

function New-MspkiDerTlv {
    <#
    .SYNOPSIS
    Encodes one DER element: tag, definite length, content.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][int]$Tag, [byte[]]$Content = @())
    if ($null -eq $Content) { $Content = @() }
    $n = $Content.Length
    $len = New-Object System.Collections.Generic.List[byte]
    if ($n -lt 0x80) { $len.Add([byte]$n) }
    else {
        $b = New-Object System.Collections.Generic.List[byte]
        $v = $n
        while ($v -gt 0) { $b.Insert(0, [byte]($v -band 0xFF)); $v = [int][math]::Floor($v / 256) }
        $len.Add([byte](0x80 -bor $b.Count)); $len.AddRange($b)
    }
    $out = New-Object byte[] (1 + $len.Count + $n)
    $out[0] = [byte]$Tag
    $len.ToArray().CopyTo($out, 1)
    if ($n -gt 0) { [Array]::Copy($Content, 0, $out, 1 + $len.Count, $n) }
    return , $out
}

function Join-MspkiBytes {
    [CmdletBinding()]
    param([object[]]$Parts = @())
    $list = New-Object System.Collections.Generic.List[byte]
    foreach ($p in $Parts) { if ($null -ne $p) { $list.AddRange([byte[]]$p) } }
    return , $list.ToArray()
}

function ConvertFrom-MspkiSerialHex {
    <#
    .SYNOPSIS
    The content bytes of a DER INTEGER for a certificate serial number given as hex (as Windows shows it). Positive: a leading zero byte
    is added when the first byte has its high bit set.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$SerialHex)
    $h = ($SerialHex -replace '[\s:]', '').ToUpperInvariant()
    if ($h -notmatch '^[0-9A-F]+$') { throw 'The serial number is not hexadecimal.' }
    if ($h.Length % 2) { $h = '0' + $h }
    if ($h.Length -gt 80) { throw 'The serial number is longer than 40 bytes.' }
    $b = New-Object byte[] ($h.Length / 2)
    for ($i = 0; $i -lt $b.Length; $i++) { $b[$i] = [Convert]::ToByte($h.Substring($i * 2, 2), 16) }
    $start = 0
    while ($start -lt ($b.Length - 1) -and $b[$start] -eq 0 -and $b[$start + 1] -lt 0x80) { $start++ }
    $b = $b[$start..($b.Length - 1)]
    if ($b[0] -ge 0x80) { $b = @([byte]0) + $b }
    return , ([byte[]]$b)
}

function New-MspkiOcspRequest {
    <#
    .SYNOPSIS
    Builds a DER OCSPRequest (RFC 6960 4.1) for one certificate: no requestor name, no signature, no extensions (no nonce).

    .DESCRIPTION
    The CertID uses SHA-1, the hash every responder must support: the hash of the issuer's subject name (DER) and of the issuer's public
    key (the value of its subjectPublicKey BIT STRING), and the serial number. Returns Bytes, NameHashHex, KeyHashHex and SerialHex.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]$IssuerCertificate,   # an X509Certificate2 read by the run (built only in src/Model/Certificate.ps1)
        [Parameter(Mandatory = $true)][string]$SerialHex
    )
    if ($IssuerCertificate -isnot [System.Security.Cryptography.X509Certificates.X509Certificate2]) { throw 'The issuer must be a certificate object.' }
    $sha1 = [System.Security.Cryptography.SHA1]::Create()
    try {
        $nameHash = $sha1.ComputeHash($IssuerCertificate.SubjectName.RawData)
        $keyHash = $sha1.ComputeHash($IssuerCertificate.PublicKey.EncodedKeyValue.RawData)
    }
    finally { $sha1.Dispose() }
    $serial = ConvertFrom-MspkiSerialHex -SerialHex $SerialHex
    $algSha1 = [byte[]](0x30, 0x09, 0x06, 0x05, 0x2B, 0x0E, 0x03, 0x02, 0x1A, 0x05, 0x00)
    $certId = New-MspkiDerTlv -Tag 0x30 -Content (Join-MspkiBytes @($algSha1, (New-MspkiDerTlv -Tag 0x04 -Content $nameHash), (New-MspkiDerTlv -Tag 0x04 -Content $keyHash), (New-MspkiDerTlv -Tag 0x02 -Content $serial)))
    $request = New-MspkiDerTlv -Tag 0x30 -Content $certId
    $requestList = New-MspkiDerTlv -Tag 0x30 -Content $request
    $tbs = New-MspkiDerTlv -Tag 0x30 -Content $requestList
    $ocsp = New-MspkiDerTlv -Tag 0x30 -Content $tbs
    return [pscustomobject]@{ Bytes = $ocsp; NameHashHex = (ConvertTo-MspkiHex $nameHash); KeyHashHex = (ConvertTo-MspkiHex $keyHash); SerialHex = (ConvertFrom-MspkiDerInteger -Content $serial) }
}

function Get-MspkiOcspGetUrl {
    <#
    .SYNOPSIS
    The RFC 6960 (Appendix A.1) GET form: the responder URL, a slash, then the URL-encoded Base64 of the DER request.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$ResponderUrl, [Parameter(Mandatory = $true)][byte[]]$RequestBytes)
    return ('{0}/{1}' -f $ResponderUrl.TrimEnd('/'), [Uri]::EscapeDataString([Convert]::ToBase64String($RequestBytes)))
}

function ConvertFrom-MspkiOcspResponse {
    <#
    .SYNOPSIS
    Reads a DER OCSPResponse (RFC 6960 4.2). Returns ResponseStatus (number), StatusName, ResponseType, ProducedAt, Responses (SerialHex,
    NameHashHex, KeyHashHex, CertStatus good/revoked/unknown, ThisUpdate, NextUpdate, RevocationTime), CertificateCount and SignatureBytes.
    Throws on malformed data. The signature is not verified here.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][byte[]]$Bytes)
    if ($Bytes.Length -gt $script:MspkiOcspMaxBytes) { throw ('OCSP: the response is larger than {0} bytes.' -f $script:MspkiOcspMaxBytes) }
    $top = Read-MspkiDerElement -Bytes $Bytes -Offset 0
    if ($top.Tag -ne 0x30) { throw 'OCSP: the response is not a DER SEQUENCE.' }
    $kids = Get-MspkiDerChild -Bytes $Bytes -Element $top
    if ($kids.Count -lt 1 -or $kids[0].Tag -ne 0x0A -or $kids[0].Length -ne 1) { throw 'OCSP: responseStatus is missing.' }
    $status = [int]$Bytes[$kids[0].ContentOffset]
    $name = $(if ($script:MspkiOcspStatusName.ContainsKey($status)) { $script:MspkiOcspStatusName[$status] } else { 'unknown status {0}' -f $status })
    $out = [pscustomobject][ordered]@{ ResponseStatus = $status; StatusName = $name; ResponseType = ''; ProducedAt = $null; Responses = @(); CertificateCount = 0; SignatureBytes = 0; BasicBytes = $null; Certificates = @() }
    if ($kids.Count -lt 2) { return $out }
    if ($kids[1].Tag -ne 0xA0) { throw 'OCSP: responseBytes has the wrong tag.' }
    $rb = (Get-MspkiDerChild -Bytes $Bytes -Element $kids[1])[0]
    $rbKids = Get-MspkiDerChild -Bytes $Bytes -Element $rb
    if ($rbKids.Count -lt 2 -or $rbKids[0].Tag -ne 0x06 -or $rbKids[1].Tag -ne 0x04) { throw 'OCSP: responseBytes is malformed.' }
    $out.ResponseType = ConvertFrom-MspkiDerOid -Content (Get-MspkiDerBytes -Bytes $Bytes -Element $rbKids[0])
    if ($out.ResponseType -ne $script:MspkiOcspBasicOid) { return $out }
    $basicBytes = Get-MspkiDerBytes -Bytes $Bytes -Element $rbKids[1]
    $basic = Read-MspkiDerElement -Bytes $basicBytes -Offset 0
    $bk = Get-MspkiDerChild -Bytes $basicBytes -Element $basic
    if ($bk.Count -lt 3 -or $bk[0].Tag -ne 0x30 -or $bk[2].Tag -ne 0x03) { throw 'OCSP: BasicOCSPResponse is malformed.' }
    $out.SignatureBytes = $bk[2].Length
    if ($bk.Count -ge 4 -and $bk[3].Tag -eq 0xA0) {
        # FIX-6 (AUDIT-6B A6B-28): the certificates the responder sent with its answer (DER), so its signer can be checked.
        $certEls = @(Get-MspkiDerChild -Bytes $basicBytes -Element ((Get-MspkiDerChild -Bytes $basicBytes -Element $bk[3])[0]))
        $out.CertificateCount = $certEls.Count
        $out.Certificates = @(foreach ($ce in $certEls) { , (Get-MspkiDerBytes -Bytes $basicBytes -Element $ce -WithHeader) })
    }
    $out.BasicBytes = $basicBytes
    $rd = Get-MspkiDerChild -Bytes $basicBytes -Element $bk[0]
    $i = 0
    if ($rd.Count -gt 0 -and $rd[0].Tag -eq 0xA0) { $i++ }   # version
    if ($rd.Count -lt $i + 3) { throw 'OCSP: ResponseData is malformed.' }
    if ($rd[$i].Tag -notin @(0xA1, 0xA2)) { throw 'OCSP: responderID is malformed.' }
    $i++
    if ($rd[$i].Tag -ne 0x18) { throw 'OCSP: producedAt is missing.' }
    $out.ProducedAt = ConvertFrom-MspkiDerTime -Bytes $basicBytes -Element $rd[$i]
    $i++
    $list = New-Object System.Collections.ArrayList
    foreach ($sr in @(Get-MspkiDerChild -Bytes $basicBytes -Element $rd[$i])) {
        $sk = Get-MspkiDerChild -Bytes $basicBytes -Element $sr
        if ($sk.Count -lt 3) { throw 'OCSP: SingleResponse is malformed.' }
        $cid = Get-MspkiDerChild -Bytes $basicBytes -Element $sk[0]
        if ($cid.Count -ne 4) { throw 'OCSP: CertID is malformed.' }
        $st = switch ($sk[1].Tag) { 0x80 { 'good' } 0xA1 { 'revoked' } 0x82 { 'unknown' } default { throw 'OCSP: certStatus is malformed.' } }
        $revTime = $null
        if ($st -eq 'revoked') { $ri = Get-MspkiDerChild -Bytes $basicBytes -Element $sk[1]; if ($ri.Count -ge 1) { $revTime = ConvertFrom-MspkiDerTime -Bytes $basicBytes -Element $ri[0] } }
        $next = $null
        foreach ($x in @($sk | Select-Object -Skip 3)) { if ($x.Tag -eq 0xA0) { $next = ConvertFrom-MspkiDerTime -Bytes $basicBytes -Element ((Get-MspkiDerChild -Bytes $basicBytes -Element $x)[0]) } }
        [void]$list.Add([pscustomobject]@{
                NameHashHex = (ConvertTo-MspkiHex (Get-MspkiDerBytes -Bytes $basicBytes -Element $cid[1]))
                KeyHashHex  = (ConvertTo-MspkiHex (Get-MspkiDerBytes -Bytes $basicBytes -Element $cid[2]))
                SerialHex   = (ConvertFrom-MspkiDerInteger -Content (Get-MspkiDerBytes -Bytes $basicBytes -Element $cid[3]))
                CertStatus  = $st; RevocationTime = $revTime
                ThisUpdate  = (ConvertFrom-MspkiDerTime -Bytes $basicBytes -Element $sk[2]); NextUpdate = $next })
    }
    $out.Responses = @($list)
    return $out
}

function Test-MspkiOcspResponseSigner {
    <#
    .SYNOPSIS
    FIX-6 (AUDIT-6B A6B-28): what a client checks before it uses an OCSP answer (RFC 6960, section 4.2.2): the signature of the answer verifies
    with the CA's key or with a certificate the answer carries, and such a delegated signer was issued by that CA, holds the OCSP Signing
    purpose and is valid now. Pure: nothing is fetched and no chain engine is used.

    .OUTPUTS
    { Verdict: Valid | Rejected (a check failed: clients refuse the answer) | Unidentified (no key at hand verifies the signature) |
      Unchecked (this computer cannot check it); Code (the status code for Rejected); Signer (certificate or $null); SignerKind (CA,
      Delegated or ''); Problems (sentences); Lines (evidence) }
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]$Response,
        [Parameter(Mandatory = $true)]$Issuer,
        [Nullable[DateTime]]$Now = $null
    )
    $r = [pscustomobject][ordered]@{ Verdict = 'Unchecked'; Code = ''; Signer = $null; SignerKind = ''; Problems = @(); Lines = @() }
    if ($null -eq $Now) { $Now = Get-MspkiUtcNow }
    $lines = New-Object System.Collections.Generic.List[string]
    $problems = New-Object System.Collections.Generic.List[string]
    if ($null -eq $Response.BasicBytes) { $r.Lines = @('Signature of the answer: not checked (no basic response).'); return $r }
    $cands = New-Object System.Collections.ArrayList
    foreach ($b in @($Response.Certificates)) {
        try { [void]$cands.Add((New-MspkiCertificate -Bytes ([byte[]]$b))) } catch { $lines.Add(('A certificate in the answer could not be read: {0}' -f (Get-MspkiErrorInfo $_).Message)) }
    }
    [void]$cands.Add($Issuer)
    $unchecked = ''
    foreach ($c in $cands) {
        $v = Test-MspkiSignature -SignedBytes ([byte[]]$Response.BasicBytes) -Issuer $c
        if ($v.Valid -eq $true) { $r.Signer = $c; break }
        if ($null -eq $v.Valid -and -not $unchecked) { $unchecked = [string]$v.Reason }
    }
    if ($null -eq $r.Signer) {
        if ($unchecked) { $r.Verdict = 'Unchecked'; $lines.Add(('Signature of the answer: not checked ({0}).' -f $unchecked.TrimEnd('.'))) }
        else {
            $r.Verdict = 'Unidentified'
            $lines.Add(('Signature of the answer: it verifies neither with the key of {0} nor with any of the {1} certificate(s) the answer carries.' -f $Issuer.Subject, @($Response.Certificates).Count))
        }
        $r.Lines = @($lines); return $r
    }
    $s = $r.Signer
    $sameKey = ($s.Thumbprint -eq $Issuer.Thumbprint) -or ([Convert]::ToBase64String($s.PublicKey.EncodedKeyValue.RawData) -eq [Convert]::ToBase64String($Issuer.PublicKey.EncodedKeyValue.RawData))
    if ($sameKey) {
        $r.SignerKind = 'CA'
        $lines.Add(('Signature of the answer: verifies with the key of the CA itself ({0}).' -f $Issuer.Subject))
    }
    else {
        $r.SignerKind = 'Delegated'
        $lines.Add(('Signature of the answer: verifies with the certificate it carries, {0} [{1}], valid {2} to {3}.' -f $s.Subject, $s.Thumbprint, $s.NotBefore.ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ'), $s.NotAfter.ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ')))
        $iv = Test-MspkiSignature -SignedBytes $s.RawData -Issuer $Issuer
        if ($iv.Valid -eq $false) { $problems.Add(('its signing certificate {0} was not issued by {1} (its signature does not verify with the CA''s key)' -f $s.Subject, $Issuer.Subject)) }
        elseif ($null -eq $iv.Valid) { $lines.Add(('Issuer of the signing certificate: not checked ({0}).' -f ([string]$iv.Reason).TrimEnd('.'))) }
        else { $lines.Add(('The signing certificate was issued by {0} (its signature verifies with the CA''s key).' -f $Issuer.Subject)) }
        $ekus = @(foreach ($x in $s.Extensions) { if ($x -is [System.Security.Cryptography.X509Certificates.X509EnhancedKeyUsageExtension]) { foreach ($o in $x.EnhancedKeyUsages) { [string]$o.Value } } })
        if ($ekus -notcontains '1.3.6.1.5.5.7.3.9') { $problems.Add(('its signing certificate {0} does not hold the OCSP Signing purpose (1.3.6.1.5.5.7.3.9)' -f $s.Subject)) }
        if ($s.NotAfter.ToUniversalTime() -le $Now) { $problems.Add(('its signing certificate {0} expired on {1}' -f $s.Subject, $s.NotAfter.ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ'))); $r.Code = 'OBJECT_EXPIRED' }
        elseif ($s.NotBefore.ToUniversalTime() -gt $Now) { $problems.Add(('its signing certificate {0} is not valid until {1}' -f $s.Subject, $s.NotBefore.ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ'))) }
    }
    if ($problems.Count -gt 0) { $r.Verdict = 'Rejected'; if (-not $r.Code) { $r.Code = 'SIGNATURE_INVALID' } } else { $r.Verdict = 'Valid' }
    $r.Problems = @($problems); $r.Lines = @($lines)
    return $r
}
