# Signature checks for certificates and CRLs (both are SEQUENCE { tbs, signatureAlgorithm, BIT STRING }).
# Verified with the issuer's public key through .NET, so no chain engine and no hidden network fetches.

$script:MspkiSignatureAlgorithms = @{
    '1.2.840.113549.1.1.5'  = @{ Key = 'RSA'; Hash = 'SHA1' }
    '1.2.840.113549.1.1.11' = @{ Key = 'RSA'; Hash = 'SHA256' }
    '1.2.840.113549.1.1.12' = @{ Key = 'RSA'; Hash = 'SHA384' }
    '1.2.840.113549.1.1.13' = @{ Key = 'RSA'; Hash = 'SHA512' }
    '1.2.840.113549.1.1.10' = @{ Key = 'RSAPSS'; Hash = '' }
    '1.2.840.10045.4.1'     = @{ Key = 'ECDSA'; Hash = 'SHA1' }
    '1.2.840.10045.4.3.2'   = @{ Key = 'ECDSA'; Hash = 'SHA256' }
    '1.2.840.10045.4.3.3'   = @{ Key = 'ECDSA'; Hash = 'SHA384' }
    '1.2.840.10045.4.3.4'   = @{ Key = 'ECDSA'; Hash = 'SHA512' }
}
$script:MspkiHashOids = @{
    '1.3.14.3.2.26' = 'SHA1'; '2.16.840.1.101.3.4.2.1' = 'SHA256'; '2.16.840.1.101.3.4.2.2' = 'SHA384'; '2.16.840.1.101.3.4.2.3' = 'SHA512'
}

function Split-MspkiSignedData {
    <#
    .SYNOPSIS
    Splits a DER certificate or CRL into the signed bytes, the signature algorithm OID (and PSS hash) and
    the signature value.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][byte[]]$Bytes)
    $root = Read-MspkiDerElement -Bytes $Bytes -Offset 0
    if ($root.Tag -ne 0x30) { throw 'Signed data: outer SEQUENCE missing.' }
    $top = Get-MspkiDerChild -Bytes $Bytes -Element $root
    # A BasicOCSPResponse has the same shape plus its certificates as a fourth, [0]-tagged element (RFC 6960 4.2.1); certificates and
    # CRLs never have one.
    if ($top.Count -notin @(3, 4) -or ($top.Count -eq 4 -and $top[3].Tag -ne 0xA0) -or $top[0].Tag -ne 0x30 -or $top[1].Tag -ne 0x30 -or $top[2].Tag -ne 0x03) {
        throw 'Signed data: expected SEQUENCE { tbs, algorithm, BIT STRING }.'
    }
    $algKids = Get-MspkiDerChild -Bytes $Bytes -Element $top[1]
    $oid = ConvertFrom-MspkiDerOid -Content (Get-MspkiDerBytes -Bytes $Bytes -Element $algKids[0])
    $pssHash = ''
    if ($oid -eq '1.2.840.113549.1.1.10') {
        $pssHash = 'SHA1'
        if ($algKids.Count -gt 1 -and $algKids[1].Tag -eq 0x30) {
            foreach ($p in (Get-MspkiDerChild -Bytes $Bytes -Element $algKids[1])) {
                if ($p.Tag -eq 0xA0) {
                    $hashSeq = (Get-MspkiDerChild -Bytes $Bytes -Element $p)[0]
                    $hashOid = ConvertFrom-MspkiDerOid -Content (Get-MspkiDerBytes -Bytes $Bytes -Element (Get-MspkiDerChild -Bytes $Bytes -Element $hashSeq)[0])
                    if ($script:MspkiHashOids.ContainsKey($hashOid)) { $pssHash = $script:MspkiHashOids[$hashOid] }
                }
            }
        }
    }
    $bits = Get-MspkiDerBytes -Bytes $Bytes -Element $top[2]
    if ($bits.Length -lt 2 -or $bits[0] -ne 0) { throw 'Signed data: unexpected BIT STRING padding.' }
    $sig = New-Object byte[] ($bits.Length - 1)
    [Array]::Copy($bits, 1, $sig, 0, $sig.Length)
    return [pscustomobject]@{
        Tbs          = (Get-MspkiDerBytes -Bytes $Bytes -Element $top[0] -WithHeader)
        AlgorithmOid = $oid
        PssHash      = $pssHash
        Signature    = $sig
    }
}

function ConvertTo-MspkiP1363Signature {
    <#
    .SYNOPSIS
    Converts a DER ECDSA signature SEQUENCE { r, s } to the fixed-length r||s form .NET expects.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][byte[]]$Der, [Parameter(Mandatory = $true)][int]$KeySize)
    $n = [int][math]::Ceiling($KeySize / 8)
    $root = Read-MspkiDerElement -Bytes $Der -Offset 0
    $kids = Get-MspkiDerChild -Bytes $Der -Element $root
    $out = New-Object byte[] ($n * 2)
    for ($k = 0; $k -lt 2; $k++) {
        $v = Get-MspkiDerBytes -Bytes $Der -Element $kids[$k]
        $start = 0
        while ($start -lt $v.Length - 1 -and $v[$start] -eq 0) { $start++ }
        $len = $v.Length - $start
        if ($len -gt $n) { throw 'ECDSA signature value is longer than the key size.' }
        [Array]::Copy($v, $start, $out, ($k * $n) + ($n - $len), $len)
    }
    return , $out
}

function Test-MspkiSignatureApiAvailable {
    <#
    .SYNOPSIS
    True when this .NET Framework has the public-key signature APIs that Test-MspkiSignature uses (HashAlgorithmName, the RSA and
    ECDsa certificate extensions): .NET Framework 4.6.2 or later. Without them nothing can be verified, and that is reported
    as "could not be checked", never as an invalid signature.
    #>
    [CmdletBinding()]
    param()
    foreach ($n in @('System.Security.Cryptography.HashAlgorithmName', 'System.Security.Cryptography.RSASignaturePadding',
            'System.Security.Cryptography.X509Certificates.RSACertificateExtensions', 'System.Security.Cryptography.X509Certificates.ECDsaCertificateExtensions')) {
        if (-not ($n -as [type])) { return $false }
    }
    return $true
}

function Test-MspkiSignature {
    <#
    .SYNOPSIS
    Verifies the signature of a DER certificate or CRL with the public key of Issuer.

    .OUTPUTS
    { Valid = $true | $false | $null (could not be checked); Algorithm; Reason }
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][byte[]]$SignedBytes,
        [Parameter(Mandatory = $true)][System.Security.Cryptography.X509Certificates.X509Certificate2]$Issuer
    )
    $r = [pscustomobject]@{ Valid = $null; Algorithm = ''; Reason = ''; Method = 'Product'; PlatformLimit = $false }
    try { $sd = Split-MspkiSignedData -Bytes $SignedBytes }
    catch { $r.Reason = (Get-MspkiErrorInfo $_).Message; return $r }
    $r.Algorithm = $sd.AlgorithmOid
    if (-not (Test-MspkiSignatureApiAvailable)) {
        $r.Reason = 'This .NET Framework lacks the public-key signature APIs (4.6.2 or later is needed), so signatures cannot be checked.'
        return $r
    }
    if (-not $script:MspkiSignatureAlgorithms.ContainsKey($sd.AlgorithmOid)) {
        # PQC-1 (owner decision D49): an algorithm this product cannot verify itself (ML-DSA, for example) is handed to Windows' own
        # in-box verifier. If this Windows cannot verify it either, the result is "Not checked" with the platform reason, never a pass.
        return (Test-MspkiSignatureByWindows -SignedBytes $SignedBytes -Issuer $Issuer -Split $sd)
    }
    $alg = $script:MspkiSignatureAlgorithms[$sd.AlgorithmOid]
    $hashName = $alg.Hash
    if ($alg.Key -eq 'RSAPSS') { $hashName = $sd.PssHash }
    try {
        $hash = New-Object System.Security.Cryptography.HashAlgorithmName($hashName)
        if ($alg.Key -eq 'RSA' -or $alg.Key -eq 'RSAPSS') {
            $rsa = [System.Security.Cryptography.X509Certificates.RSACertificateExtensions]::GetRSAPublicKey($Issuer)
            if ($null -eq $rsa) { $r.Reason = 'The issuer key is not RSA.'; $r.Valid = $false; return $r }
            $pad = [System.Security.Cryptography.RSASignaturePadding]::Pkcs1
            if ($alg.Key -eq 'RSAPSS') { $pad = [System.Security.Cryptography.RSASignaturePadding]::Pss }
            try { $r.Valid = [bool]$rsa.VerifyData($sd.Tbs, $sd.Signature, $hash, $pad) } finally { $rsa.Dispose() }
        }
        else {
            $ec = [System.Security.Cryptography.X509Certificates.ECDsaCertificateExtensions]::GetECDsaPublicKey($Issuer)
            if ($null -eq $ec) { $r.Reason = 'The issuer key is not ECDSA.'; $r.Valid = $false; return $r }
            try {
                $p1363 = ConvertTo-MspkiP1363Signature -Der $sd.Signature -KeySize $ec.KeySize
                $r.Valid = [bool]$ec.VerifyData($sd.Tbs, $p1363, $hash)
            }
            finally { $ec.Dispose() }
        }
        if (-not $r.Valid) { $r.Reason = 'The signature does not verify with the issuer public key.' }
    }
    catch { $r.Valid = $null; $r.Reason = (Get-MspkiErrorInfo $_).Message }
    return $r
}

# PQC-1 (D49): how many signatures this run handed to Windows' own verifier. Reset per run.
$script:MspkiWindowsSignatureCount = 0

function Reset-MspkiSignatureHelper {
    # A new run: the count of signatures checked by Windows starts again.
    [CmdletBinding()]
    param()
    $script:MspkiWindowsSignatureCount = 0
}

function Get-MspkiSignedObjectKind {
    <#
    .SYNOPSIS
    'Certificate', 'Crl' or 'Other' (an OCSP answer, or anything else), read from the shape of the signed part (RFC 5280 sections 4.1 and
    5.1): a certificate's TBS has a [0] version or an INTEGER serial followed by algorithm, issuer and a validity SEQUENCE; a CRL's has
    the issuer followed by a time.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][byte[]]$Tbs)
    try {
        $root = Read-MspkiDerElement -Bytes $Tbs -Offset 0
        $k = Get-MspkiDerChild -Bytes $Tbs -Element $root
        if ($k.Count -ge 6 -and $k[0].Tag -eq 0xA0 -and $k[1].Tag -eq 0x02 -and $k[4].Tag -eq 0x30) { return 'Certificate' }
        if ($k.Count -ge 5 -and $k[0].Tag -eq 0x02 -and $k[1].Tag -eq 0x30 -and $k[2].Tag -eq 0x30 -and $k[3].Tag -eq 0x30 -and $k[4].Tag -eq 0x30) { return 'Certificate' }
        $i = 0
        if ($k.Count -gt 0 -and $k[0].Tag -eq 0x02) { $i = 1 }
        if ($k.Count -ge ($i + 3) -and $k[$i].Tag -eq 0x30 -and $k[$i + 1].Tag -eq 0x30 -and @(0x17, 0x18) -contains $k[$i + 2].Tag) { return 'Crl' }
    }
    catch { return 'Other' }
    return 'Other'
}

function Test-MspkiWindowsKnowsSignatureAlgorithm {
    # True when this Windows registers the OID as a signature algorithm (CryptFindOIDInfo through .NET). Windows names only what it implements.
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$Oid)
    try {
        $o = [System.Security.Cryptography.Oid]::FromOidValue($Oid, [System.Security.Cryptography.OidGroup]::SignatureAlgorithm)
        return [bool]$o.FriendlyName
    }
    catch { return $false }
}

function Get-MspkiAlgorithmDisplayName {
    # The table's name for an algorithm OID, else Windows' name, else the raw OID: never a guess.
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$Oid)
    $e = $null
    try { $e = Get-MspkiCryptoAlgorithm -Oid $Oid } catch { $e = $null }
    if ($null -ne $e) { return [string]$e.Name }
    try { $n = [System.Security.Cryptography.Oid]::FromOidValue($Oid, [System.Security.Cryptography.OidGroup]::SignatureAlgorithm).FriendlyName; if ($n) { return [string]$n } } catch { }
    return ('algorithm {0}' -f $Oid)
}

function Test-MspkiSignatureByWindows {
    <#
    .SYNOPSIS
    PQC-1 (owner decision D49): verifies a signature this product cannot check itself with Windows' own in-box verifier, the certificate
    enrollment component (CertEnroll): X509Enrollment.CX509CertificateRequestCertificate for a certificate and
    X509Enrollment.CX509CertificateRevocationList for a CRL, each decoded and checked with CheckPublicKeySignature against the issuer's
    public key. Read-only: nothing is requested, enrolled, installed, compiled or written. Unlike the chain engine (Audit 4 M-5) it builds
    no chain and fetches nothing, so it is safe with -SkipNetwork and on the away-from-the-office path.

    .OUTPUTS
    The same shape as Test-MspkiSignature. Valid $true or $false only when Windows really checked it. When this Windows cannot verify the
    algorithm, Valid is $null, PlatformLimit is $true and Reason starts "Not checked: this Windows can't verify ...".
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][byte[]]$SignedBytes,
        [Parameter(Mandatory = $true)][System.Security.Cryptography.X509Certificates.X509Certificate2]$Issuer,
        [Parameter(Mandatory = $true)]$Split
    )
    $oid = [string]$Split.AlgorithmOid
    $name = Get-MspkiAlgorithmDisplayName -Oid $oid
    $r = [pscustomobject]@{ Valid = $null; Algorithm = $oid; Reason = ''; Method = 'Windows'; PlatformLimit = $false }
    $limit = ('Not checked: this Windows can''t verify {0}.' -f $name)
    if (-not (Test-MspkiWindowsKnowsSignatureAlgorithm -Oid $oid)) { $r.PlatformLimit = $true; $r.Reason = $limit; return $r }
    $kind = Get-MspkiSignedObjectKind -Tbs $Split.Tbs
    if ($kind -ne 'Certificate' -and $kind -ne 'Crl') {
        $r.Reason = ('Not checked: this product cannot check a {0} signature on this kind of object, and Windows has no in-box check for it.' -f $name)
        return $r
    }
    $what = $(if ($kind -eq 'Crl') { 'CRL' } else { 'certificate' })
    $obj = $null
    try {
        if ($kind -eq 'Crl') { $obj = New-Object -ComObject 'X509Enrollment.CX509CertificateRevocationList' }
        else { $obj = New-Object -ComObject 'X509Enrollment.CX509CertificateRequestCertificate' }
        # 1 = XCN_CRYPT_STRING_BASE64 (the encoding CertEnroll takes; this encodes data, it decodes nothing).
        $obj.InitializeDecode([Convert]::ToBase64String($SignedBytes), 1)
    }
    catch {
        $hr = Get-MspkiComErrorCode -ErrorRecord $_
        # CRYPT_E_NOT_FOUND (0x80092004): this Windows has no verifier for the signature or key algorithm, so it cannot even read the object.
        if ($hr -eq -2146885628) { $r.PlatformLimit = $true; $r.Reason = $limit; return $r }
        $r.Reason = ('Not checked: Windows could not read this {0} to check its {1} signature: {2}' -f $what, $name, (Get-MspkiErrorInfo $_).Message)
        return $r
    }
    $pk = $null
    try {
        $alg = New-Object -ComObject 'X509Enrollment.CObjectId'
        $alg.InitializeFromValue([string]$Issuer.PublicKey.Oid.Value)
        $pk = New-Object -ComObject 'X509Enrollment.CX509PublicKey'
        $par = ''
        if ($null -ne $Issuer.PublicKey.EncodedParameters -and $null -ne $Issuer.PublicKey.EncodedParameters.RawData -and $Issuer.PublicKey.EncodedParameters.RawData.Length -gt 0) {
            $par = [Convert]::ToBase64String($Issuer.PublicKey.EncodedParameters.RawData)
        }
        $pk.Initialize($alg, [Convert]::ToBase64String($Issuer.PublicKey.EncodedKeyValue.RawData), $par, 1)
    }
    catch {
        $r.Reason = ('Not checked: Windows could not read the public key of {0} [{1}] to check this {2} signature: {3}' -f $Issuer.Subject, $Issuer.Thumbprint, $name, (Get-MspkiErrorInfo $_).Message)
        return $r
    }
    $script:MspkiWindowsSignatureCount++
    try {
        $obj.CheckPublicKeySignature($pk)
        $r.Valid = $true; $r.Reason = ('Verified by Windows on this computer (in-box certificate enrollment component, {0}).' -f $name)
    }
    catch {
        $hr = Get-MspkiComErrorCode -ErrorRecord $_
        # NTE_BAD_SIGNATURE (0x80090006) and STATUS_INVALID_SIGNATURE (0xC000A000, from the CNG verifier): Windows checked the signature and
        # it does not verify with this key. Anything else: not checked.
        if ($hr -eq -2146893818 -or $hr -eq -1073700864) { $r.Valid = $false; $r.Reason = ('Windows on this computer reports that this {0} {1} signature does not verify with the issuer public key.' -f $name, $what) }
        else { $r.Reason = ('Not checked: Windows could not check this {0} {1} signature: {2}' -f $name, $what, (Get-MspkiErrorInfo $_).Message) }
    }
    return $r
}

function Get-MspkiComErrorCode {
    # The HRESULT of the first COM exception in an error record (0 if none).
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$ErrorRecord)
    $ex = $ErrorRecord.Exception
    while ($null -ne $ex) { if ($ex -is [System.Runtime.InteropServices.COMException]) { return [int]$ex.ErrorCode }; $ex = $ex.InnerException }
    return 0
}

function Test-MspkiTrustedRoot {
    <#
    .SYNOPSIS
    Read-only: is the certificate in this computer's Trusted Root Certification Authorities store.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$Thumbprint)
    $store = New-Object System.Security.Cryptography.X509Certificates.X509Store('Root', 'LocalMachine')
    try {
        $store.Open([System.Security.Cryptography.X509Certificates.OpenFlags]'ReadOnly, OpenExistingOnly')
        $found = $store.Certificates.Find([System.Security.Cryptography.X509Certificates.X509FindType]::FindByThumbprint, $Thumbprint, $false)
        return ($found.Count -gt 0)
    }
    finally { $store.Close() }
}
