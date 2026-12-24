# CRL decoding (RFC 5280 CertificateList) with the DER reader. Read-only; nothing is cached on disk.

$script:MspkiCrlOid = @{
    CrlNumber      = '2.5.29.20'
    DeltaIndicator = '2.5.29.27'
    Idp            = '2.5.29.28'
    FreshestCRL    = '2.5.29.46'
    AuthorityKeyId = '2.5.29.35'
    CAVersion      = '1.3.6.1.4.1.311.21.1'
    NextPublish    = '1.3.6.1.4.1.311.21.4'
}

function ConvertFrom-MspkiPem {
    <#
    .SYNOPSIS
    Returns DER bytes unchanged. PEM/Base64 CRLs from CDP locations are not decoded here (CDP locations serve
    DER); the caller reports them as an unexpected format. CRLs that a CA returns as Base64 text go through
    ConvertFrom-MspkiBase64Data first.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][byte[]]$Bytes)
    if ($Bytes.Length -gt 0 -and $Bytes[0] -eq 0x30) { return , $Bytes }
    throw 'Not DER encoded (the first byte is not a SEQUENCE). PEM or other formats are not expected at CDP locations.'
}

function ConvertFrom-MspkiCrl {
    <#
    .SYNOPSIS
    Decodes a DER CRL: issuer, thisUpdate, nextUpdate, CRL number, base or delta, Freshest CRL URLs,
    revoked entry count and signature algorithm.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][byte[]]$Bytes)
    $b = ConvertFrom-MspkiPem -Bytes $Bytes
    $root = Read-MspkiDerElement -Bytes $b -Offset 0
    if ($root.End -ne $b.Length) { throw 'CRL: trailing data after the CertificateList.' }
    $top = Get-MspkiDerChild -Bytes $b -Element $root
    if ($top.Count -ne 3 -or $top[0].Tag -ne 0x30) { throw 'CRL: CertificateList structure not found.' }
    $kids = Get-MspkiDerChild -Bytes $b -Element $top[0]
    $i = 0
    if ($kids[$i].Tag -eq 0x02) { $i++ }          # version
    $i++                                          # signature algorithm
    $issuerEl = $kids[$i]; $i++
    if ($issuerEl.Tag -ne 0x30) { throw 'CRL: issuer name not found.' }
    $thisUpdate = ConvertFrom-MspkiDerTime -Bytes $b -Element $kids[$i]; $i++
    $nextUpdate = $null
    if ($i -lt $kids.Count -and ($kids[$i].Tag -eq 0x17 -or $kids[$i].Tag -eq 0x18)) { $nextUpdate = ConvertFrom-MspkiDerTime -Bytes $b -Element $kids[$i]; $i++ }
    $revoked = 0
    if ($i -lt $kids.Count -and $kids[$i].Tag -eq 0x30) { $revoked = Measure-MspkiDerChild -Bytes $b -Element $kids[$i]; $i++ }

    $crlNumber = ''; $isDelta = $false; $baseNumber = ''; $freshest = @(); $caVersion = ''; $nextPublish = $null; $hasIdp = $false; $aki = ''
    if ($i -lt $kids.Count -and $kids[$i].Tag -eq 0xA0) {
        $extSeq = (Get-MspkiDerChild -Bytes $b -Element $kids[$i])[0]
        foreach ($ext in (Get-MspkiDerChild -Bytes $b -Element $extSeq)) {
            $parts = Get-MspkiDerChild -Bytes $b -Element $ext
            $oid = ConvertFrom-MspkiDerOid -Content (Get-MspkiDerBytes -Bytes $b -Element $parts[0])
            $valEl = $parts[$parts.Count - 1]
            $val = Get-MspkiDerBytes -Bytes $b -Element $valEl
            switch ($oid) {
                ($script:MspkiCrlOid.CrlNumber) {
                    $n = Read-MspkiDerElement -Bytes $val
                    $crlNumber = ConvertFrom-MspkiDerInteger -Content (Get-MspkiDerBytes -Bytes $val -Element $n)
                }
                ($script:MspkiCrlOid.DeltaIndicator) {
                    $isDelta = $true
                    $n = Read-MspkiDerElement -Bytes $val
                    $baseNumber = ConvertFrom-MspkiDerInteger -Content (Get-MspkiDerBytes -Bytes $val -Element $n)
                }
                ($script:MspkiCrlOid.FreshestCRL) { $freshest = Get-MspkiGeneralNameUri -Bytes $val }
                ($script:MspkiCrlOid.Idp) { $hasIdp = $true }
                ($script:MspkiCrlOid.AuthorityKeyId) { $aki = Get-MspkiAuthorityKeyIdHex -Value $val }
                ($script:MspkiCrlOid.CAVersion) {
                    $v = ConvertFrom-MspkiCAVersionExtension -RawData $val
                    if ($null -ne $v) { $caVersion = $v.Label }
                }
                ($script:MspkiCrlOid.NextPublish) {
                    $n = Read-MspkiDerElement -Bytes $val
                    try { $nextPublish = ConvertFrom-MspkiDerTime -Bytes $val -Element $n } catch { }
                }
            }
        }
    }
    $algKids = Get-MspkiDerChild -Bytes $b -Element $top[1]
    $issuerRaw = Get-MspkiDerBytes -Bytes $b -Element $issuerEl -WithHeader
    $issuerName = (New-Object System.Security.Cryptography.X509Certificates.X500DistinguishedName(, $issuerRaw)).Name
    return [pscustomobject][ordered]@{
        Issuer             = $issuerName
        IssuerRawHex       = (ConvertTo-MspkiHex $issuerRaw)
        ThisUpdate         = $thisUpdate
        NextUpdate         = $nextUpdate
        NextPublish        = $nextPublish
        CrlNumber          = $crlNumber
        IsDelta            = $isDelta
        BaseCrlNumber      = $baseNumber
        FreshestCrlUrls    = $freshest
        HasIdp             = $hasIdp
        CAVersion          = $caVersion
        AuthorityKeyId     = $aki
        RevokedCount       = $revoked
        SignatureAlgorithm = (ConvertFrom-MspkiDerOid -Content (Get-MspkiDerBytes -Bytes $b -Element $algKids[0]))
        Sha1               = (ConvertTo-MspkiHex ([System.Security.Cryptography.SHA1]::Create().ComputeHash($b)))
        Bytes              = $b
    }
}

function Get-MspkiCrlRevokedEntry {
    <#
    .SYNOPSIS
    Reads the revoked entries of a decoded CRL (ConvertFrom-MspkiCrl): serial number (upper-case hex), revocation date (UTC) and reason
    code (-1 when the entry has none). Read on demand only (a CRL can list many thousands of entries); at most MaxEntries are read.

    .OUTPUTS
    { Entries[] { SerialHex; RevocationDate; Reason }; Total; Truncated }
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Crl, [int]$MaxEntries = 20000)
    $b = [byte[]]$Crl.Bytes
    $entries = New-Object System.Collections.ArrayList
    $out = [pscustomobject]@{ Entries = @(); Total = [int]$Crl.RevokedCount; Truncated = $false }
    if ($null -eq $b -or $b.Length -eq 0 -or [int]$Crl.RevokedCount -eq 0) { return $out }
    $root = Read-MspkiDerElement -Bytes $b -Offset 0
    $tbs = (Get-MspkiDerChild -Bytes $b -Element $root)[0]
    $kids = Get-MspkiDerChild -Bytes $b -Element $tbs
    $i = 0
    if ($kids[$i].Tag -eq 0x02) { $i++ }
    $i += 3                                                   # signature algorithm, issuer, thisUpdate
    if ($i -lt $kids.Count -and ($kids[$i].Tag -eq 0x17 -or $kids[$i].Tag -eq 0x18)) { $i++ }
    if ($i -ge $kids.Count -or $kids[$i].Tag -ne 0x30) { return $out }
    foreach ($e in (Get-MspkiDerChild -Bytes $b -Element $kids[$i])) {
        if ($entries.Count -ge $MaxEntries) { $out.Truncated = $true; break }
        $p = Get-MspkiDerChild -Bytes $b -Element $e
        if ($p.Count -lt 2 -or $p[0].Tag -ne 0x02) { continue }
        $reason = -1
        if ($p.Count -ge 3 -and $p[2].Tag -eq 0x30) {
            foreach ($ext in (Get-MspkiDerChild -Bytes $b -Element $p[2])) {
                $x = Get-MspkiDerChild -Bytes $b -Element $ext
                if ((ConvertFrom-MspkiDerOid -Content (Get-MspkiDerBytes -Bytes $b -Element $x[0])) -ne '2.5.29.21') { continue }
                $v = Get-MspkiDerBytes -Bytes $b -Element $x[$x.Count - 1]
                $en = Read-MspkiDerElement -Bytes $v
                $rb = Get-MspkiDerBytes -Bytes $v -Element $en
                if ($rb.Length -ge 1) { $reason = [int]$rb[$rb.Length - 1] }
            }
        }
        [void]$entries.Add([pscustomobject]@{
                SerialHex      = (ConvertFrom-MspkiDerInteger -Content (Get-MspkiDerBytes -Bytes $b -Element $p[0]))
                RevocationDate = (ConvertFrom-MspkiDerTime -Bytes $b -Element $p[1])
                Reason         = $reason
            })
    }
    $out.Entries = $entries.ToArray()
    return $out
}

function Get-MspkiCrlFreshness {
    <#
    .SYNOPSIS
    Percentage of the CRL lifetime used and time remaining. Status Pass < warn% <= Warning < crit% <= Critical;
    Fail when expired; NotApplicable when there is no nextUpdate.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]$Crl,
        [int]$WarningPercent = 75,
        [int]$CriticalPercent = 95,
        [DateTime]$Now = (Get-MspkiUtcNow)
    )
    $now = $Now.ToUniversalTime()
    if ($null -eq $Crl.NextUpdate) {
        return [pscustomobject]@{ Status = 'NotApplicable'; StatusCode = 'NOT_APPLICABLE'; PercentUsed = $null; HoursLeft = $null; ValidityHours = $null }
    }
    $total = ($Crl.NextUpdate - $Crl.ThisUpdate).TotalHours
    $used = ($now - $Crl.ThisUpdate).TotalHours
    $pct = 100
    if ($total -gt 0) { $pct = [math]::Round(($used / $total) * 100, 1) }
    $left = [math]::Round(($Crl.NextUpdate - $now).TotalHours, 1)
    # The exact time decides, not the rounded hours: two minutes after its end a CRL has expired.
    if ($Crl.NextUpdate -lt $now) { $st = 'Fail'; $code = 'OBJECT_EXPIRED' }
    elseif ($pct -ge $CriticalPercent) { $st = 'Critical'; $code = 'OBJECT_EXPIRING' }
    elseif ($pct -ge $WarningPercent) { $st = 'Warning'; $code = 'OBJECT_EXPIRING' }
    elseif ($Crl.ThisUpdate -gt $now.AddMinutes(10)) { $st = 'Warning'; $code = 'CLOCK_SKEW' }   # thisUpdate is in the future: the clocks differ
    else { $st = 'Pass'; $code = 'OK' }
    return [pscustomobject]@{ Status = $st; StatusCode = $code; PercentUsed = $pct; HoursLeft = $left; ValidityHours = [math]::Round($total, 1) }
}
