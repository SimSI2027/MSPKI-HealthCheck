# PQC-1 (docs/PQC-DESIGN.md section 3): the cryptographic sightings of one run. Every reader that already holds a certificate, a CRL or an
# OCSP answer records here what it saw (touchpoint, address, algorithms), so the Quantum Readiness analysis needs no extra reads or probes.
# Pure bookkeeping in memory: nothing is fetched, written or verified here. Reset at the start of every run (Initialize-MspkiRun).

$script:MspkiCryptoSightings = New-Object System.Collections.ArrayList
$script:MspkiCryptoSightingKeys = @{}
# NIGHT-5 (D83): the certificates and CRLs behind the sightings, for a check of the same run that must verify who signed them. Memory only.
$script:MspkiCryptoSightingObjects = New-Object System.Collections.ArrayList

function Reset-MspkiCryptoSighting {
    # A new run: forget every sighting.
    [CmdletBinding()]
    param()
    $script:MspkiCryptoSightings = New-Object System.Collections.ArrayList
    $script:MspkiCryptoSightingKeys = @{}
    $script:MspkiCryptoSightingObjects = New-Object System.Collections.ArrayList
}

function Get-MspkiCryptoSightingObject {
    # The certificates and CRLs of this run's sightings: { Touchpoint; Address; Certificate; Crl } (one of the two is set).
    [CmdletBinding()]
    param()
    return @($script:MspkiCryptoSightingObjects.ToArray())
}

function Get-MspkiCryptoSighting {
    # The sightings of this run, in the order they were recorded.
    [CmdletBinding()]
    param()
    return @($script:MspkiCryptoSightings.ToArray())
}

function Add-MspkiCryptoSighting {
    <#
    .SYNOPSIS
    Records one object a reader of this run saw: a certificate (X509Certificate2), a CRL (the object of ConvertFrom-MspkiCrl) or an OCSP
    answer (the object of ConvertFrom-MspkiOcspResponse). The same object at the same touchpoint and address is recorded once.

    .PARAMETER Touchpoint
    Where it was read: AD, AIA, CDP, OCSP, TLS, NDES, WatchList, ThisComputer or CA.

    .PARAMETER Role
    What it is there: Root, CA, RA, TLS, OCSP, CRL, DeltaCRL, Leaf or Other.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$Touchpoint,
        [string]$Role = 'Other',
        [AllowEmptyString()][string]$Address = '',
        [AllowEmptyString()][string]$RelatedCA = '',
        # One of these three: the object as the reader holds it.
        $Certificate = $null,
        $Crl = $null,
        $OcspResponse = $null
    )
    try {
        $row = [ordered]@{ Touchpoint = $Touchpoint; Item = ''; Role = $Role; Address = $Address; RelatedCA = $RelatedCA; Subject = ''; Issuer = ''
            Thumbprint = ''; NotBefore = $null; NotAfter = $null; SizeBytes = 0; KeyOid = ''; KeyFamily = ''; KeyText = ''; KeyClass = ''; KeyCategory = 0
            SignatureOid = ''; SignatureFamily = ''; SignatureText = ''; SignatureHash = ''; SignatureClass = ''; SignatureCategory = 0; SelfIssued = $false; Extra = '' }
        $sig = $null; $key = $null; $id = ''
        if ($null -ne $Certificate) {
            $row.Item = 'Certificate'
            $row.Subject = [string]$Certificate.Subject; $row.Issuer = [string]$Certificate.Issuer; $row.Thumbprint = [string]$Certificate.Thumbprint
            $row.NotBefore = $Certificate.NotBefore.ToUniversalTime(); $row.NotAfter = $Certificate.NotAfter.ToUniversalTime()
            $row.SizeBytes = @($Certificate.RawData).Count
            $row.SelfIssued = ((ConvertTo-MspkiHex $Certificate.SubjectName.RawData) -eq (ConvertTo-MspkiHex $Certificate.IssuerName.RawData))
            $c = Get-MspkiCertificateCrypto -Certificate $Certificate
            $key = $c.Key; $sig = $c.Signature; $id = $row.Thumbprint
        }
        elseif ($null -ne $Crl) {
            $row.Item = $(if ($Crl.IsDelta) { 'DeltaCRL' } else { 'CRL' })
            if ($Role -eq 'Other') { $row.Role = $row.Item }
            $row.Issuer = [string]$Crl.Issuer; $row.Subject = [string]$Crl.Issuer
            if ($Crl.ThisUpdate) { $row.NotBefore = ([DateTime]$Crl.ThisUpdate).ToUniversalTime() }
            if ($Crl.NextUpdate) { $row.NotAfter = ([DateTime]$Crl.NextUpdate).ToUniversalTime() }
            $row.SizeBytes = @($Crl.Bytes).Count
            $sig = $(if ($null -ne $Crl.Bytes) { Get-MspkiSignedObjectCrypto -Bytes ([byte[]]$Crl.Bytes) } else { Get-MspkiSignatureCrypto -Oid ([string]$Crl.SignatureAlgorithm) })
            $id = 'crl:' + [string]$Crl.Sha1
            $row.Extra = ('CRL number {0}' -f $Crl.CrlNumber)
        }
        elseif ($null -ne $OcspResponse) {
            $row.Item = 'OcspResponse'; $row.Role = 'OCSP'
            if ($null -ne $OcspResponse.BasicBytes) { $sig = Get-MspkiSignedObjectCrypto -Bytes ([byte[]]$OcspResponse.BasicBytes) }
            $row.SizeBytes = @($OcspResponse.BasicBytes).Count
            if ($OcspResponse.ProducedAt) { $row.NotBefore = ([DateTime]$OcspResponse.ProducedAt).ToUniversalTime() }
            $id = 'ocsp:' + $Address
            $row.Extra = ('OCSP status {0}; {1} certificate(s) included' -f $OcspResponse.StatusName, $OcspResponse.CertificateCount)
        }
        else { return }
        $k = '{0}|{1}|{2}|{3}' -f $Touchpoint, $Address.ToLowerInvariant(), $id, $row.Role
        if ($script:MspkiCryptoSightingKeys.ContainsKey($k)) { return }
        $script:MspkiCryptoSightingKeys[$k] = $true
        if ($null -ne $key) {
            $row.KeyOid = [string]$key.Oid; $row.KeyFamily = [string]$key.Family; $row.KeyText = [string]$key.Text; $row.KeyClass = [string]$key.Class
            $row.KeyCategory = [int]$key.NistCategory
        }
        if ($null -ne $sig) {
            $row.SignatureOid = [string]$sig.Oid; $row.SignatureFamily = [string]$sig.Family; $row.SignatureText = [string]$sig.Text
            $row.SignatureHash = [string]$sig.Hash; $row.SignatureClass = [string]$sig.Class; $row.SignatureCategory = [int]$sig.NistCategory
        }
        [void]$script:MspkiCryptoSightings.Add([pscustomobject]$row)
        if ($null -ne $Certificate -or $null -ne $Crl) {
            [void]$script:MspkiCryptoSightingObjects.Add([pscustomobject]@{ Touchpoint = $Touchpoint; Address = $Address; Certificate = $Certificate; Crl = $(if ($null -eq $Certificate) { $Crl } else { $null }) })
        }
    }
    catch {
        # A sighting is bookkeeping for the Quantum Readiness section: it never stops the reader that holds the object.
        try { Write-MspkiLog -Level Warning -Message ('Quantum Readiness: a {0} object at {1} was not recorded: {2}' -f $Touchpoint, $Address, $_.Exception.Message) } catch { }
    }
}
