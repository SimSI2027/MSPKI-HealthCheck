# Every CA certificate generation: merges the certificates from the CAs themselves (GetCAProperty),
# Enrollment Services, Certification Authorities, AIA and NTAuthCertificates by thumbprint, keeping every
# source. Decides current vs historical and the CA role from the strongest evidence available.

function Merge-MspkiCACertificate {
    <#
    .SYNOPSIS
    Merges all discovered CA certificates into one entry per certificate with combined sources.
    Pure function: no network access.

    .PARAMETER CAProperties
    Hashtable: Enterprise CA name -> CA properties object (or $null when the CA could not be read).
    #>
    [CmdletBinding()]
    param(
        [AllowEmptyCollection()][object[]]$EnterpriseCAs = @(),
        [hashtable]$CAProperties = @{},
        [AllowEmptyCollection()][object[]]$AdEntries = @(),
        [DateTime]$Now = (Get-MspkiUtcNow)
    )
    $index = [ordered]@{}
    $add = {
        param($cert, [string]$source, [string]$caName, [string]$basis, $comItem)
        $tp = $cert.Thumbprint
        if (-not $index.Contains($tp)) {
            $index[$tp] = [ordered]@{
                Certificate = $cert; Sources = New-Object System.Collections.ArrayList
                ObjectNames = New-Object System.Collections.ArrayList
                CAName = ''; AssociationBasis = ''; ComIndex = $null; ComState = ''; ComCAVersion = ''; ComCrlState = ''
                InEnrollmentServices = $false; InAIA = $false; InCertificationAuthorities = $false; InNTAuth = $false
            }
        }
        $e = $index[$tp]
        if (-not $e.Sources.Contains($source)) { [void]$e.Sources.Add($source) }
        if ($caName -and -not $e.CAName) { $e.CAName = $caName; $e.AssociationBasis = $basis }
        if ($null -ne $comItem) {
            $e.ComIndex = $comItem.Index; $e.ComState = $comItem.StateName; $e.ComCAVersion = $comItem.CAVersion
            $e.ComCrlState = $comItem.CrlStateName
        }
        switch ($source) {
            'AD:EnrollmentServices' { $e.InEnrollmentServices = $true }
            'AD:AIA' { $e.InAIA = $true }
            'AD:CertificationAuthorities' { $e.InCertificationAuthorities = $true }
            'AD:NTAuthCertificates' { $e.InNTAuth = $true }
        }
    }

    # 1. The CAs' own signing certificates (authoritative), 2. Enrollment Services cACertificate.
    foreach ($ca in $EnterpriseCAs) {
        $p = $null
        if ($CAProperties.ContainsKey($ca.Name)) { $p = $CAProperties[$ca.Name] }
        if ($null -ne $p) {
            foreach ($s in $p.SigningCertificates) {
                if ($null -ne $s.Certificate) { & $add $s.Certificate 'CA:GetCAProperty' $ca.Name 'CA signing certificate (GetCAProperty)' $s }
            }
        }
        foreach ($c in $ca.Certificates) { & $add $c 'AD:EnrollmentServices' $ca.Name 'cACertificate on the Enrollment Services object' $null }
    }
    # 3. AD containers. NIGHT-2 (ROADMAP F15-4; the principle of owner decision D59): an AD object's name never ties a certificate to a
    #    CA. The object's name is kept as evidence, and an object named after a CA (its display name or its directory name) is noted, so
    #    that a certificate in it that none of the CA's keys ties (step 4) is named a lookalike of that CA.
    $namedFor = @{}
    foreach ($a in $AdEntries) {
        & $add $a.Certificate $a.Source '' '' $null
        $tp = $a.Certificate.Thumbprint
        if ($a.ObjectName -and -not $index[$tp].ObjectNames.Contains($a.ObjectName)) { [void]$index[$tp].ObjectNames.Add($a.ObjectName) }
        if ($a.ObjectName -and -not $namedFor.ContainsKey($tp)) {
            foreach ($ca in $EnterpriseCAs) { if ($a.ObjectName -eq $ca.CommonName -or $a.ObjectName -eq $ca.Name) { $namedFor[$tp] = [string]$ca.Name; break } }
        }
    }
    # 4. FIX-15 (D59, CHECK-3A C3-02) and NIGHT-2 (F15-4): a certificate that the CA itself does not publish is tied to a CA only by the
    #    CA's own keys, never by a name (its subject or the name of the AD object it is in): it carries the public key of a certificate
    #    the CA publishes (a renewal with the same key, a cross certificate), or a certificate of the CA names it as its previous CA
    #    certificate (the CA's "previous CA certificate hash" extension). Tying repeats, so a chain of renewals is followed back. A
    #    certificate that only has a CA's subject, or only sits in an AD object named after a CA, is a lookalike: it is recorded as such
    #    and never becomes a generation of the CA.
    $keyHex = { param($c) try { (ConvertTo-MspkiHex $c.PublicKey.EncodedKeyValue.RawData) } catch { '' } }
    $prevHex = { param($c) $x = Get-MspkiCertificateExtension -Certificate $c -Oid $script:MspkiOid.PreviousCAHash; if ($null -eq $x) { '' } else { ([string](ConvertFrom-MspkiPreviousCAHashExtension -RawData $x.RawData)).ToUpperInvariant() } }
    $subjects = @{}; $keys = @{}; $prev = @{}
    foreach ($tp in $index.Keys) {
        $e = $index[$tp]
        if (-not $e.CAName) { continue }
        $subjects[$e.Certificate.Subject] = $e.CAName
        $k = & $keyHex $e.Certificate; if ($k -and -not $keys.ContainsKey($k)) { $keys[$k] = @{ CA = [string]$e.CAName; Tp = $e.Certificate.Thumbprint } }
        $h = & $prevHex $e.Certificate; if ($h -and -not $prev.ContainsKey($h)) { $prev[$h] = @{ CA = [string]$e.CAName; Tp = $e.Certificate.Thumbprint } }
    }
    do {
        $tied = $false
        foreach ($tp in $index.Keys) {
            $e = $index[$tp]
            if ($e.CAName) { continue }
            $k = & $keyHex $e.Certificate
            $up = ([string]$tp).ToUpperInvariant()
            if ($k -and $keys.ContainsKey($k)) {
                $e.CAName = $keys[$k].CA; $e.AssociationBasis = ('same public key as the certificate {0} that this CA publishes (a renewal with the same key, or a cross certificate)' -f $keys[$k].Tp)
            }
            elseif ($prev.ContainsKey($up)) {
                $e.CAName = $prev[$up].CA; $e.AssociationBasis = ('named as the previous CA certificate by the certificate {0} of this CA (previous CA certificate hash)' -f $prev[$up].Tp)
            }
            else { continue }
            $tied = $true
            if (-not $subjects.ContainsKey($e.Certificate.Subject)) { $subjects[$e.Certificate.Subject] = $e.CAName }
            if ($k -and -not $keys.ContainsKey($k)) { $keys[$k] = @{ CA = [string]$e.CAName; Tp = $tp } }
            $h = & $prevHex $e.Certificate; if ($h -and -not $prev.ContainsKey($h)) { $prev[$h] = @{ CA = [string]$e.CAName; Tp = $tp } }
        }
    } while ($tied)
    foreach ($tp in $index.Keys) {
        $e = $index[$tp]
        if ($e.CAName) { continue }
        if ($subjects.ContainsKey($e.Certificate.Subject)) { $e['LookalikeOf'] = [string]$subjects[$e.Certificate.Subject]; $e['LookalikeBy'] = 'Subject' }
        # LAB-7: only when a certificate of that CA is known. A CA whose entry holds none (and that was not read) has no keys to compare with,
        # so the certificate in the object named after it may well be its own.
        elseif ($namedFor.ContainsKey($tp) -and @($subjects.Values) -contains [string]$namedFor[$tp]) { $e['LookalikeOf'] = [string]$namedFor[$tp]; $e['LookalikeBy'] = 'Object' }
    }

    $caByName = @{}
    foreach ($ca in $EnterpriseCAs) { $caByName[$ca.Name] = $ca }
    $out = New-Object System.Collections.ArrayList
    foreach ($tp in $index.Keys) {
        $e = $index[$tp]
        $info = Get-MspkiCertificateInfo -Certificate $e.Certificate -Now $Now
        $lifecycle = 'Unknown'; $lifecycleBasis = ''; $lifecycleConfidence = 'Unknown'
        $role = 'Unknown'; $roleBasis = ''
        $leftover = $false
        $p = $null
        if ($e.CAName -and $CAProperties.ContainsKey($e.CAName)) { $p = $CAProperties[$e.CAName] }
        if ($e.CAName -and $caByName.ContainsKey($e.CAName)) {
            # Enterprise CA certificate.
            if ($null -ne $p) {
                $role = Get-MspkiCARoleFromType -CATypeName $p.CATypeName
                $roleBasis = ('CA type reported by the CA: {0}' -f $p.CATypeName)
                if ($null -ne $e.ComIndex) {
                    if ($e.ComIndex -eq ($p.SigningCertCount - 1)) { $lifecycle = 'Current' } else { $lifecycle = 'Historical' }
                    $lifecycleBasis = ('CA signing certificate index {0} of {1}' -f $e.ComIndex, $p.SigningCertCount)
                    $lifecycleConfidence = 'Confirmed'
                }
                else {
                    # FIX-1 item 2.6 (PD-10): the CA was read and its own list does not hold this certificate. That is the strongest
                    # evidence there is that it is not a certificate this CA signs with: a leftover of an earlier installation of a CA
                    # with the same name. It is stated as that (Historical, confirmed by the CA's list), never as "Unknown": reading
                    # more must not make the description vaguer than the inference made without the CA.
                    $lifecycle = 'Historical'; $lifecycleConfidence = 'Confirmed'; $leftover = $true
                    $lifecycleBasis = ('not among the CA''s own signing certificates (the CA was read and lists {0}): a leftover of an earlier installation of a CA with the same name, not a generation of this CA' -f $p.SigningCertCount)
                }
            }
            else {
                if ($info.SelfIssued) { $role = 'EnterpriseRoot' } else { $role = 'EnterpriseSubordinate' }
                $roleBasis = 'Enterprise CA (Enrollment Services); root or subordinate from the certificate (self-issued or not)'
                if ($e.InEnrollmentServices) {
                    $lifecycle = 'Current'; $lifecycleBasis = 'cACertificate on the Enrollment Services object'; $lifecycleConfidence = 'Referenced'
                }
                else {
                    $lifecycle = 'Historical'; $lifecycleConfidence = 'Inferred'
                    $lifecycleBasis = 'Inferred: belongs to the CA but is not the cACertificate on the Enrollment Services object'
                }
            }
        }
        else {
            if ($info.SelfIssued) { $role = 'StandaloneRoot'; $roleBasis = 'Self-issued and not an Enterprise CA' }
            else { $role = 'Intermediate'; $roleBasis = 'Not self-issued and not an Enterprise CA' }
        }
        $lookOf = $(if ($e.Contains('LookalikeOf')) { [string]$e['LookalikeOf'] } else { '' })
        $lookBy = $(if ($e.Contains('LookalikeBy')) { [string]$e['LookalikeBy'] } else { '' })
        if ($lookOf) {
            # FIX-15 (D59): the subject of a CA without any of its keys. Never a generation of that CA, so never "Current". When the CA was
            # read, its own list confirms that the CA does not sign with it (the FIX-1 PD-10 wording, which the diagnosis reads, is kept).
            # NIGHT-2 (F15-4): the same for a certificate that only sits in an AD object named after the CA.
            $lp = $null
            if ($CAProperties.ContainsKey($lookOf)) { $lp = $CAProperties[$lookOf] }
            $roleBasis = $(if ($lookBy -eq 'Object') { ('Lookalike: it is in an AD object named after {0}, but has neither its subject nor the key of any certificate that {0} publishes; not a certificate of that CA' -f $lookOf) }
                else { ('Lookalike: it has the subject of {0}, but not the key of any certificate that {0} publishes; not a certificate of that CA' -f $lookOf) })
            $lifecycle = 'Historical'
            if ($null -ne $lp) {
                $leftover = $true; $lifecycleConfidence = 'Confirmed'
                $lifecycleBasis = ('not among the CA''s own signing certificates (the CA was read and lists {0}): a leftover of an earlier installation of a CA with the same name, not a generation of this CA (lookalike: the subject of {1} without any of its keys)' -f $lp.SigningCertCount, $lookOf)
            }
            else {
                $lifecycleConfidence = 'Inferred'
                $lifecycleBasis = ('Lookalike: the subject of {0} without any of its keys (not on its Enrollment Services object, not the key of a certificate it publishes, not named as a previous certificate by one); a leftover, not a generation of this CA' -f $lookOf)
            }
        }
        [void]$out.Add([pscustomobject][ordered]@{
            Thumbprint          = $tp
            CAName              = $e.CAName
            AssociationBasis    = $e.AssociationBasis
            Role                = $role
            RoleBasis           = $roleBasis
            Lifecycle           = $lifecycle
            LifecycleBasis      = $lifecycleBasis
            LifecycleConfidence = $lifecycleConfidence
            Leftover            = $leftover   # published in AD under the CA's name, but the CA (read in this run) does not list it
            Lookalike           = [bool]$lookOf   # FIX-15 (D59): has a CA's subject but none of its keys; never a generation
            LookalikeOf         = $lookOf
            LookalikeBy         = $lookBy         # NIGHT-2 (F15-4): Subject (the CA's subject) or Object (an AD object named after the CA)
            Generation          = $(if ($e.ComCAVersion) { $e.ComCAVersion } else { $info.CAVersion })
            ComIndex            = $e.ComIndex
            ComState            = $e.ComState
            ComCrlState         = $e.ComCrlState
            Sources             = [string[]]@($e.Sources)
            ObjectNames         = [string[]]@($e.ObjectNames)
            InEnrollmentServices = $e.InEnrollmentServices
            InAIA               = $e.InAIA
            InCertificationAuthorities = $e.InCertificationAuthorities
            InNTAuth            = $e.InNTAuth
            Info                = $info
            Certificate         = $e.Certificate
        })
    }

    # Lifecycle still unknown: among certificates with the same subject, the latest NotBefore is
    # taken as current (inferred) and the others as historical (inferred).
    $groups = @($out | Where-Object { $_.Lifecycle -eq 'Unknown' -and -not $_.LifecycleBasis } | Group-Object { $_.Info.Subject })
    foreach ($g in $groups) {
        $sorted = @($g.Group | Sort-Object { $_.Info.NotBefore } -Descending)
        for ($i = 0; $i -lt $sorted.Count; $i++) {
            if ($i -eq 0) { $sorted[$i].Lifecycle = 'Current' } else { $sorted[$i].Lifecycle = 'Historical' }
            $sorted[$i].LifecycleBasis = ('Inferred: {0} of {1} certificate(s) with this subject, ordered by NotBefore' -f ($i + 1), $sorted.Count)
            $sorted[$i].LifecycleConfidence = 'Inferred'
        }
    }
    return @($out)
}

function New-MspkiCACertificateFinding {
    <#
    .SYNOPSIS
    One discovery finding per CA certificate generation.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]$Entry,
        $Context = $null
    )
    $i = $Entry.Info
    $confidence = 'Referenced'
    if ($Entry.Sources -contains 'CA:GetCAProperty') { $confidence = 'Confirmed' }
    $target = $i.Subject
    if ($Entry.CAName) { $target = $Entry.CAName }
    $gen = ''
    if ($Entry.Generation) { $gen = ' ' + $Entry.Generation }
    $msg = 'CA certificate{0} of {1} ({2}, {3}): valid until {4} ({5} days).' -f $gen, $target, $Entry.Role, $Entry.Lifecycle, $i.NotAfter, $i.DaysLeft
    # FIX-15 (D59): a lookalike is never described as a certificate (or a generation) of the CA whose subject it copies.
    $look = ($null -ne $Entry.PSObject.Properties['Lookalike'] -and [bool]$Entry.Lookalike)
    if ($look) {
        $by = $(if ($null -ne $Entry.PSObject.Properties['LookalikeBy']) { [string]$Entry.LookalikeBy } else { '' })
        if ($by -eq 'Object') { $msg = 'Certificate in the AD object of {0} (not a certificate of that CA: neither its subject nor any of its keys): {3}, valid until {1} ({2} days).' -f [string]$Entry.LookalikeOf, $i.NotAfter, $i.DaysLeft, $i.Subject }
        else { $msg = 'Lookalike certificate with the subject of {0} (not a certificate of that CA: none of its keys): valid until {1} ({2} days).' -f [string]$Entry.LookalikeOf, $i.NotAfter, $i.DaysLeft }
    }
    $bc = 'absent'
    if ($null -ne $i.IsCA) {
        $bc = 'CA={0}' -f $i.IsCA
        if ($null -ne $i.PathLength) { $bc += (', path length {0}' -f $i.PathLength) }
    }
    $ev = @(
        ('Subject: {0}' -f $i.Subject),
        ('Issuer: {0}' -f $i.Issuer),
        ('Thumbprint (SHA-1): {0}' -f $i.Thumbprint),
        ('SHA-256: {0}' -f $i.Sha256),
        ('Serial number: {0}' -f $i.SerialNumber),
        ('Valid from {0} to {1} ({2} days left)' -f $i.NotBefore, $i.NotAfter, $i.DaysLeft),
        ('Self-issued: {0}' -f $i.SelfIssued),
        ('Key: {0}; signature: {1}' -f $(if ($null -ne $i.PSObject.Properties['KeyText'] -and $i.KeyText) { $i.KeyText } else { ('{0} {1}' -f $i.KeyAlgorithm, $i.KeySize).Trim() }), $i.SignatureAlgorithm),
        ('Basic Constraints: {0}' -f $bc),
        ('Key Usage: {0}' -f $i.KeyUsage),
        ('Role: {0} ({1})' -f $Entry.Role, $Entry.RoleBasis),
        ('Lifecycle: {0} [{1}] ({2})' -f $Entry.Lifecycle, $Entry.LifecycleConfidence, $Entry.LifecycleBasis)
    )
    if ($Entry.CAName) { $ev += ('Belongs to CA: {0} ({1})' -f $Entry.CAName, $Entry.AssociationBasis) }
    if ($null -ne $Entry.ComIndex) { $ev += ('CA certificate state: {0}; CRL state: {1}' -f $Entry.ComState, $Entry.ComCrlState) }
    if ($i.PreviousCAHash) { $ev += ('Previous CA certificate hash: {0}' -f $i.PreviousCAHash) }
    if ($Entry.ObjectNames.Count -gt 0) { $ev += ('AD object(s): {0}' -f ($Entry.ObjectNames -join ', ')) }
    $ev += ('Published in: Enrollment Services={0}, AIA={1}, Certification Authorities={2}, NTAuth={3}' -f `
        $Entry.InEnrollmentServices, $Entry.InAIA, $Entry.InCertificationAuthorities, $Entry.InNTAuth)
    $notes = ''
    if ($Entry.LifecycleConfidence -eq 'Inferred') { $notes = 'Current/historical is inferred from certificate dates, not confirmed by a CA.' }
    $related = $i.Thumbprint
    if ($Entry.CAName) { $related = '{0} ({1})' -f $Entry.CAName, $i.Thumbprint }
    return (New-MspkiFinding -Category 'CA' -Role $Entry.Role -Target $target -RelatedCA $related `
        -Status 'Information' -StatusCode 'OK' -Confidence $confidence -Sources $Entry.Sources -Scope 'Local' `
        -Message $msg -Evidence $ev -Notes $notes -Layers @{ DiscoveryStatus = 'Pass' })
}

function New-MspkiEnterpriseCAFinding {
    <#
    .SYNOPSIS
    One discovery finding per Enterprise CA, combining AD and (when read) the CA's own properties.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]$CA,
        $Properties = $null,
        [AllowEmptyCollection()][object[]]$Certificates = @(),
        $Context = $null
    )
    $scope = 'Unknown'
    if ($null -ne $Context) {
        $scope = Get-MspkiHostScope -HostName $CA.DnsHostName -LocalDomains @($Context.ForestDomains) -TrustedDomains @($Context.TrustedDomains)
    }
    $all = @($Certificates | Where-Object { $_.CAName -eq $CA.Name })
    # FIX-1 item 2.6 (PD-10): a certificate that AD holds under this CA's name but that the CA itself does not list is not one of the
    # CA's certificates; it is counted and named apart.
    $left = @($all | Where-Object { $null -ne $_.PSObject.Properties['Leftover'] -and $_.Leftover })
    $mine = @($all | Where-Object { -not ($null -ne $_.PSObject.Properties['Leftover'] -and $_.Leftover) })
    # FIX-15 (D59): a lookalike (this CA's subject, none of its keys) is not tied to the CA; it is named apart with the leftovers.
    $left = @($left) + @($Certificates | Where-Object { $null -ne $_.PSObject.Properties['LookalikeOf'] -and [string]$_.LookalikeOf -eq [string]$CA.Name -and $_.CAName -ne $CA.Name })
    $current = @($mine | Where-Object { $_.Lifecycle -eq 'Current' })
    $sources = @('AD:EnrollmentServices')
    if ($null -ne $Properties) {
        $role = Get-MspkiCARoleFromType -CATypeName $Properties.CATypeName
        $confidence = 'Confirmed'
        $sources += 'CA:GetCAProperty'
        $roleText = '{0} (reported by the CA)' -f $Properties.CATypeName
    }
    else {
        $role = 'EnterpriseSubordinate'
        if (@($current | Where-Object { $_.Info.SelfIssued }).Count -gt 0) { $role = 'EnterpriseRoot' }
        $confidence = 'Referenced'
        $roleText = '{0} (from the AD certificate; the CA was not read)' -f $role
    }
    $ev = @(
        ('Distinguished name: {0}' -f $CA.DistinguishedName),
        ('dNSHostName: {0}' -f $CA.DnsHostName),
        ('Config: {0}' -f $CA.Config),
        ('Role: {0}' -f $roleText),
        ('Templates published (AD): {0}' -f @($CA.Templates).Count),
        ('CA certificates found: {0} ({1} current)' -f $mine.Count, $current.Count)
    )
    foreach ($c in $current) { $ev += ('Current certificate: {0} valid until {1}' -f $c.Thumbprint, $c.Info.NotAfter) }
    if ($left.Count -gt 0 -and $null -ne $Properties) {
        $ev += ('Published in AD under this CA''s name but not among the CA''s own signing certificates: {0} ({1}). A leftover of an earlier installation; see the NTAuth and AD container findings.' -f $left.Count, (@($left | ForEach-Object { $_.Thumbprint }) -join ', '))
    }
    elseif ($left.Count -gt 0) {
        $ev += ('Published in AD with this CA''s subject but none of its keys (lookalike leftovers, not generations of this CA): {0} ({1}). See the NTAuth and AD container findings.' -f $left.Count, (@($left | ForEach-Object { $_.Thumbprint }) -join ', '))
    }
    foreach ($s in $CA.EnrollmentServers) {
        $ev += ('CES (msPKI-Enrollment-Servers): {0} auth {1} priority {2} renewal-only {3}' -f $s.Url, $s.AuthName, $s.Priority, $s.RenewalOnly)
    }
    foreach ($e in $CA.CertificateErrors) { $ev += ('Unreadable cACertificate value: {0}' -f $e) }
    $ev += ('Scope: {0}' -f $scope)
    $msg = 'Enterprise CA {0} on {1}: {2}, {3} template(s), {4} CA certificate(s){5}.' -f $CA.Name, $CA.DnsHostName, $role, @($CA.Templates).Count, $mine.Count,
        $(if ($left.Count -gt 0 -and $null -ne $Properties) { '; {0} more in AD under its name that the CA itself does not list (leftover of an earlier installation)' -f $left.Count } elseif ($left.Count -gt 0) { '; {0} more in AD with its subject but none of its keys (lookalike leftover)' -f $left.Count } else { '' })
    return (New-MspkiFinding -Category 'CA' -Role $role -Target $CA.Name -Endpoint $CA.Config -RelatedCA $CA.Name `
        -Status 'Information' -StatusCode 'OK' -Confidence $confidence -Sources $sources -Scope $scope `
        -Message $msg -Evidence $ev -Layers @{ DiscoveryStatus = 'Pass' })
}
