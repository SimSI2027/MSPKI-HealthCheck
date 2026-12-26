# The algorithm table of Quantum Readiness (docs/PQC-DESIGN.md section 4): loads src/Knowledge/CryptoAlgorithms.psd1 (DATA, read with
# Import-PowerShellDataFile, never run) and names the key and the signature of a certificate, a CRL or an OCSP answer from their OIDs.
# Pure and read-only: the key size is read from the DER of the public key, so no key provider is ever asked about an algorithm (the
# product never calls .Key on a certificate here). An OID that is not in the table is "Unknown", shown with its raw value, never guessed.

$script:MspkiCryptoTablePath = Join-Path (Split-Path -Parent $PSScriptRoot) 'Knowledge\CryptoAlgorithms.psd1'
$script:MspkiCryptoTable = $null
$script:MspkiCryptoClassLabels = [ordered]@{
    PostQuantum       = 'Post-quantum'
    Composite         = 'Composite'
    QuantumVulnerable = 'Quantum-vulnerable'
    WeakToday         = 'Weak today'
    Unknown           = 'Unknown'
}
$script:MspkiPostQuantumFamilies = @('ML-DSA', 'SLH-DSA', 'ML-KEM')

function Get-MspkiCryptoAlgorithmTable {
    <#
    .SYNOPSIS
    The algorithm table as lookups by OID (algorithms, curves, hashes), loaded once per session from src/Knowledge/CryptoAlgorithms.psd1.
    #>
    [CmdletBinding()]
    param([string]$Path = '')
    if (-not $Path -and $null -ne $script:MspkiCryptoTable) { return $script:MspkiCryptoTable }
    $p = $(if ($Path) { $Path } else { $script:MspkiCryptoTablePath })
    $data = Import-PowerShellDataFile -LiteralPath $p
    $alg = @{}; $curves = @{}; $hashes = @{}
    foreach ($a in @($data.Algorithms)) { $alg[[string]$a.Oid] = $a }
    foreach ($c in @($data.Curves)) { $curves[[string]$c.Oid] = $c }
    foreach ($h in @($data.Hashes)) { $hashes[[string]$h.Oid] = $h }
    $t = [pscustomobject]@{ Version = [string]$data.Version; Algorithms = $alg; Curves = $curves; Hashes = $hashes; Entries = @($data.Algorithms) }
    if (-not $Path) { $script:MspkiCryptoTable = $t }
    return $t
}

function Get-MspkiCryptoAlgorithm {
    <#
    .SYNOPSIS
    The table entry for an algorithm OID, or $null when the OID is not in the table.
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][string]$Oid)
    if (-not $Oid) { return $null }
    $t = Get-MspkiCryptoAlgorithmTable
    if ($t.Algorithms.ContainsKey($Oid)) { return $t.Algorithms[$Oid] }
    return $null
}

function Get-MspkiCryptoClassLabel {
    # The words shown for a class id (PostQuantum, Composite, QuantumVulnerable, WeakToday, Unknown).
    [CmdletBinding()]
    param([AllowEmptyString()][string]$Class)
    if ($Class -and $script:MspkiCryptoClassLabels.Contains($Class)) { return $script:MspkiCryptoClassLabels[$Class] }
    return 'Unknown'
}

function Get-MspkiDerIntegerBitLength {
    # Bit length of the unsigned value of a DER INTEGER's content bytes.
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][byte[]]$Content)
    $i = 0
    while ($i -lt $Content.Length - 1 -and $Content[$i] -eq 0) { $i++ }
    if ($i -ge $Content.Length) { return 0 }
    $b = [int]$Content[$i]; $top = 0
    while ($b -gt 0) { $top++; $b = $b -shr 1 }
    return [int](($Content.Length - $i - 1) * 8 + $top)
}

function Get-MspkiCryptoNistText {
    # "ML-DSA-65 (middle dot) NIST category 3" (the owner's wording, PQC-1).
    [CmdletBinding()]
    param([string]$Name, [int]$Category)
    if ($Category -gt 0) { return ('{0} {1} NIST category {2}' -f $Name, [char]0x00B7, $Category) }
    return $Name
}

function Get-MspkiPublicKeyCrypto {
    <#
    .SYNOPSIS
    Names the public key of a certificate from its OID and DER (no key provider is asked). Returns Oid, Family, Name, Parameter,
    KeySize (bits for RSA, DSA and EC keys; $null for post-quantum and composite keys, which have a level, not a size), NistCategory,
    ClassicalBits, Text ("RSA 4096", "ECDSA P-256", "ML-DSA-65 (middle dot) NIST category 3", "Unknown (<OID>)"), Class and Known.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][System.Security.Cryptography.X509Certificates.X509Certificate2]$Certificate)
    $oid = [string]$Certificate.PublicKey.Oid.Value
    $r = [pscustomobject][ordered]@{ Oid = $oid; Family = ''; Name = ''; Parameter = ''; KeySize = $null; NistCategory = 0; ClassicalBits = 0
        Text = ''; Class = 'Unknown'; Known = $false; OidStatus = '' }
    $e = Get-MspkiCryptoAlgorithm -Oid $oid
    if ($null -eq $e -or [string]$e.Kind -eq 'Signature') {
        $r.Text = ('Unknown ({0})' -f $oid); $r.Name = 'Unknown'; return $r
    }
    $r.Known = $true; $r.Family = [string]$e.Family; $r.Name = [string]$e.Name; $r.Parameter = [string]$e.Parameter
    $r.NistCategory = [int]$e.NistCategory; $r.ClassicalBits = [int]$e.ClassicalBits; $r.OidStatus = [string]$e.OidStatus
    $keyBytes = $null; $parBytes = $null
    try { $keyBytes = [byte[]]$Certificate.PublicKey.EncodedKeyValue.RawData } catch { $keyBytes = $null }
    try { if ($null -ne $Certificate.PublicKey.EncodedParameters) { $parBytes = [byte[]]$Certificate.PublicKey.EncodedParameters.RawData } } catch { $parBytes = $null }
    switch ($r.Family) {
        'RSA' {
            try {
                $root = Read-MspkiDerElement -Bytes $keyBytes -Offset 0
                $kids = Get-MspkiDerChild -Bytes $keyBytes -Element $root
                $r.KeySize = Get-MspkiDerIntegerBitLength -Content (Get-MspkiDerBytes -Bytes $keyBytes -Element $kids[0])
            }
            catch { $r.KeySize = $null }
            $r.Parameter = $(if ($r.KeySize) { '{0} bits' -f $r.KeySize } else { 'key size not readable' })
            $r.ClassicalBits = Get-MspkiRsaStrength -Bits ([int]$r.KeySize)
            $r.Text = $(if ($r.KeySize) { 'RSA {0}' -f $r.KeySize } else { 'RSA (key size not readable)' })
            $r.Class = $(if ($r.KeySize -and [int]$r.KeySize -lt 2048) { 'WeakToday' } elseif ($r.KeySize) { 'QuantumVulnerable' } else { 'QuantumVulnerable' })
        }
        'DSA' {
            try {
                $root = Read-MspkiDerElement -Bytes $parBytes -Offset 0
                $kids = Get-MspkiDerChild -Bytes $parBytes -Element $root
                $r.KeySize = Get-MspkiDerIntegerBitLength -Content (Get-MspkiDerBytes -Bytes $parBytes -Element $kids[0])
            }
            catch { $r.KeySize = $null }
            $r.Parameter = $(if ($r.KeySize) { '{0} bits' -f $r.KeySize } else { 'key size not readable' })
            $r.ClassicalBits = Get-MspkiRsaStrength -Bits ([int]$r.KeySize)
            $r.Text = $(if ($r.KeySize) { 'DSA {0}' -f $r.KeySize } else { 'DSA (key size not readable)' })
            # FIX-15 (owner decision D63, CHECK-3A C3-07): weak today at every size: FIPS 186-5 no longer approves DSA for new signatures.
            $r.Class = 'WeakToday'
        }
        'ECDSA' {
            $curveOid = ''
            try { if ($null -ne $parBytes -and $parBytes.Length -gt 2 -and $parBytes[0] -eq 0x06) { $el = Read-MspkiDerElement -Bytes $parBytes -Offset 0; $curveOid = ConvertFrom-MspkiDerOid -Content (Get-MspkiDerBytes -Bytes $parBytes -Element $el) } } catch { $curveOid = '' }
            $t = Get-MspkiCryptoAlgorithmTable
            if ($curveOid -and $t.Curves.ContainsKey($curveOid)) {
                $cv = $t.Curves[$curveOid]
                $r.KeySize = [int]$cv.Bits; $r.ClassicalBits = [int]$cv.ClassicalBits; $r.Parameter = [string]$cv.Name
                $r.Text = 'ECDSA {0}' -f $cv.Name
                $r.Class = $(if ([int]$cv.Bits -lt 256) { 'WeakToday' } else { 'QuantumVulnerable' })
            }
            else {
                # An elliptic-curve key is quantum-vulnerable whatever its curve; the curve itself is not named when the table does not know it.
                # C4-03: its size still comes from the key: a public point is one byte and then X and Y (or X alone when compressed), each as
                # long as the curve in whole bytes, so "about" n bits, and never less than the curve has. A small curve cannot pass unnamed.
                $about = 0
                if ($null -ne $keyBytes -and $keyBytes.Length -gt 2) {
                    if ($keyBytes[0] -in @(4, 6, 7) -and ($keyBytes.Length % 2) -eq 1) { $about = [int](($keyBytes.Length - 1) * 4) }
                    elseif ($keyBytes[0] -in @(2, 3)) { $about = [int](($keyBytes.Length - 1) * 8) }
                }
                $r.Parameter = $(if ($curveOid) { 'curve {0} (not in the table)' -f $curveOid } else { 'curve not readable' })
                if ($about -gt 0) { $r.KeySize = $about; $r.Parameter += ', about {0} bits' -f $about }
                $r.Text = 'ECDSA, {0}' -f $r.Parameter
                $r.Class = $(if ($about -gt 0 -and $about -lt 256) { 'WeakToday' } else { 'QuantumVulnerable' })
            }
        }
        'EdDSA' { $r.Text = $r.Name; $r.Class = 'QuantumVulnerable' }
        'Composite ML-DSA' { $r.Text = Get-MspkiCryptoNistText -Name $r.Name -Category $r.NistCategory; $r.Class = 'Composite' }
        default {
            if ($script:MspkiPostQuantumFamilies -contains $r.Family) { $r.Text = Get-MspkiCryptoNistText -Name $r.Name -Category $r.NistCategory; $r.Class = 'PostQuantum' }
            else { $r.Text = $r.Name; $r.Class = 'QuantumVulnerable' }
        }
    }
    return $r
}

function Get-MspkiIssuedKeyCrypto {
    <#
    .SYNOPSIS
    PQC-2 (PQ1-2): names the public key of an issued certificate from the two values a CA database keeps for it (PublicKeyAlgorithm, an
    OID, and PublicKeyLength, in bits), without the certificate. Returns the same fields as Get-MspkiPublicKeyCrypto. Pure.

    .DESCRIPTION
    RSA and DSA take their size from the length. An elliptic-curve key names its curve only for 256, 384 and 521 bits (the NIST curves that
    Windows uses); the database does not record the curve itself, so any other length is "<n>-bit curve". A post-quantum or composite key
    shows its level, never a size (owner decision D51). An identifier the table does not know is "Unknown (<OID>)", never guessed; an
    empty identifier (a database that did not record it) is "Not recorded".
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][string]$Oid = '', [AllowEmptyString()][string]$Bits = '')
    $r = [pscustomobject][ordered]@{ Oid = $Oid; Family = ''; Name = ''; Parameter = ''; KeySize = $null; NistCategory = 0; ClassicalBits = 0
        Text = ''; Class = 'Unknown'; Known = $false; OidStatus = '' }
    if (-not $Oid) { $r.Text = 'Not recorded'; $r.Name = 'Not recorded'; return $r }
    $e = Get-MspkiCryptoAlgorithm -Oid $Oid
    if ($null -eq $e -or [string]$e.Kind -eq 'Signature') { $r.Text = ('Unknown ({0})' -f $Oid); $r.Name = 'Unknown'; return $r }
    $r.Known = $true; $r.Family = [string]$e.Family; $r.Name = [string]$e.Name; $r.Parameter = [string]$e.Parameter
    $r.NistCategory = [int]$e.NistCategory; $r.ClassicalBits = [int]$e.ClassicalBits; $r.OidStatus = [string]$e.OidStatus
    $n = 0; $hasBits = [int]::TryParse([string]$Bits, [ref]$n) -and $n -gt 0
    switch ($r.Family) {
        'RSA' {
            if ($hasBits) { $r.KeySize = $n; $r.Parameter = '{0} bits' -f $n; $r.ClassicalBits = Get-MspkiRsaStrength -Bits $n; $r.Text = 'RSA {0}' -f $n }
            else { $r.Parameter = 'key size not recorded'; $r.Text = 'RSA (key size not recorded)' }
            $r.Class = $(if ($hasBits -and $n -lt 2048) { 'WeakToday' } else { 'QuantumVulnerable' })
        }
        'DSA' {
            if ($hasBits) { $r.KeySize = $n; $r.Parameter = '{0} bits' -f $n; $r.ClassicalBits = Get-MspkiRsaStrength -Bits $n; $r.Text = 'DSA {0}' -f $n }
            else { $r.Parameter = 'key size not recorded'; $r.Text = 'DSA (key size not recorded)' }
            $r.Class = 'WeakToday'   # owner decision D63: DSA is weak today at every size
        }
        'ECDSA' {
            $t = Get-MspkiCryptoAlgorithmTable
            $cv = $null
            if ($hasBits) { $cv = @($t.Curves.Values | Where-Object { [int]$_.Bits -eq $n -and $n -ge 256 -and ([string]$_.Name).StartsWith('P-') }) | Select-Object -First 1 }
            if ($null -ne $cv) { $r.KeySize = $n; $r.ClassicalBits = [int]$cv.ClassicalBits; $r.Parameter = [string]$cv.Name; $r.Text = 'ECDSA {0}' -f $cv.Name }
            elseif ($hasBits) { $r.KeySize = $n; $r.Parameter = '{0}-bit curve' -f $n; $r.Text = 'ECDSA, {0}-bit curve' -f $n }
            else { $r.Parameter = 'curve not recorded'; $r.Text = 'ECDSA, curve not recorded' }
            $r.Class = $(if ($hasBits -and $n -lt 256) { 'WeakToday' } else { 'QuantumVulnerable' })
        }
        'EdDSA' { $r.Text = $r.Name; $r.Class = 'QuantumVulnerable' }
        'Composite ML-DSA' { $r.Text = Get-MspkiCryptoNistText -Name $r.Name -Category $r.NistCategory; $r.Class = 'Composite' }
        default {
            if ($script:MspkiPostQuantumFamilies -contains $r.Family) { $r.Text = Get-MspkiCryptoNistText -Name $r.Name -Category $r.NistCategory; $r.Class = 'PostQuantum' }
            else { $r.Text = $r.Name; $r.Class = 'QuantumVulnerable' }
        }
    }
    return $r
}

function Get-MspkiRsaStrength {
    # Classical security strength of an RSA or DSA modulus (NIST SP 800-57 Part 1 Rev. 5, Table 2); 0 when below 1024 or unknown.
    [CmdletBinding()]
    param([int]$Bits)
    if ($Bits -ge 15360) { return 256 }
    if ($Bits -ge 7680) { return 192 }
    if ($Bits -ge 3072) { return 128 }
    if ($Bits -ge 2048) { return 112 }
    if ($Bits -ge 1024) { return 80 }
    return 0
}

function Get-MspkiSignatureCrypto {
    <#
    .SYNOPSIS
    Names a signature algorithm from its OID (and, for RSASSA-PSS, the hash in its parameters). Returns Oid, Family, Name, Hash, Text,
    Class (PostQuantum, Composite, QuantumVulnerable, WeakToday or Unknown), NistCategory and Known.
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][string]$Oid, [AllowEmptyString()][string]$PssHash = '')
    $r = [pscustomobject][ordered]@{ Oid = $Oid; Family = ''; Name = 'Unknown'; Hash = ''; Text = ('Unknown ({0})' -f $Oid); Class = 'Unknown'
        NistCategory = 0; Known = $false; OidStatus = '' }
    $e = Get-MspkiCryptoAlgorithm -Oid $Oid
    if ($null -eq $e -or [string]$e.Kind -eq 'PublicKey') { return $r }
    $r.Known = $true; $r.Family = [string]$e.Family; $r.Name = [string]$e.Name; $r.Hash = [string]$e.Hash; $r.NistCategory = [int]$e.NistCategory
    $r.OidStatus = [string]$e.OidStatus
    if ($Oid -eq '1.2.840.113549.1.1.10') {
        $h = $(if ($PssHash) { $PssHash -replace '^SHA(\d)', 'SHA-$1' } else { 'SHA-1' })
        $r.Hash = $h; $r.Name = 'RSASSA-PSS with {0}' -f $h
    }
    if ($script:MspkiPostQuantumFamilies -contains $r.Family) { $r.Class = 'PostQuantum'; $r.Text = Get-MspkiCryptoNistText -Name $r.Name -Category $r.NistCategory }
    elseif ($r.Family -eq 'Composite ML-DSA') { $r.Class = 'Composite'; $r.Text = Get-MspkiCryptoNistText -Name $r.Name -Category $r.NistCategory }
    elseif ([bool]$e.WeakToday -or $r.Hash -in @('SHA-1', 'MD5', 'MD4', 'MD2')) { $r.Class = 'WeakToday'; $r.Text = $r.Name }
    else { $r.Class = 'QuantumVulnerable'; $r.Text = $r.Name }
    return $r
}

function Get-MspkiSignedObjectCrypto {
    <#
    .SYNOPSIS
    Names the signature of a DER certificate, CRL or BasicOCSPResponse (the outer signature algorithm). Unknown when the bytes cannot
    be split.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][byte[]]$Bytes)
    try { $sd = Split-MspkiSignedData -Bytes $Bytes }
    catch { return (Get-MspkiSignatureCrypto -Oid '') }
    return (Get-MspkiSignatureCrypto -Oid $sd.AlgorithmOid -PssHash $sd.PssHash)
}

function Get-MspkiCertificateCrypto {
    <#
    .SYNOPSIS
    The key and the signature of a certificate, named and classified from the algorithm table (design section 4).
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][System.Security.Cryptography.X509Certificates.X509Certificate2]$Certificate)
    $k = Get-MspkiPublicKeyCrypto -Certificate $Certificate
    $s = Get-MspkiSignedObjectCrypto -Bytes $Certificate.RawData
    return [pscustomobject][ordered]@{ Key = $k; Signature = $s }
}
