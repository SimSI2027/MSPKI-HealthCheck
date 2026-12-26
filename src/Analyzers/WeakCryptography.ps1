# Weak-today cryptography health check (owner decision D81, session PQC-2; docs/PQC-2.md). SHA-1 or MD5 signatures, RSA keys under 2048 bits
# and elliptic curves under 256 bits in a CA certificate or a published certificate template are a problem now, not in 2030: a Warning
# when confirmed. These findings count in the score like every health check; Quantum Readiness only links to them (D53). Read-only and
# pure: it judges what discovery already read (AD CA certificates, template objects, the CAs' published template lists).
# The CA generation check (Test-MspkiCaGeneration) already reports SHA-1 or MD5 signatures and RSA keys under 2048 bits of a CA
# certificate; this check does not repeat what that one reported for the same certificate, and adds curves under 256 bits.
# NIGHT-5 (owner decision D83): also DSA keys (CA certificates and templates) and the hash each CA signs with, read from what the CA signed
# last (its current CRL, or a newer certificate it issued), never from the registry of the CA.

$script:MspkiWeakHashNames = @{ 'SHA1' = 'SHA-1'; 'SHA-1' = 'SHA-1'; 'MD5' = 'MD5'; 'MD4' = 'MD4'; 'MD2' = 'MD2' }

function Test-MspkiWeakCryptography {
    <#
    .SYNOPSIS
    One Warning per CA certificate (not expired) or published template with weak-today cryptography; one Pass when everything read is
    fine; "Not checked" when the CA certificates or the templates were not read (never a pass, D50).
    .PARAMETER Findings
    The findings so far, so that a weakness the CA generation check already reported for the same certificate is not repeated.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Inventory, [AllowEmptyCollection()][object[]]$Findings = @(), [DateTime]$Now = (Get-MspkiUtcNow), [switch]$SkipNetwork,
        # The live objects of the discovery (the inventory holds only their JSON-safe summary): certificates by thumbprint, CA properties by CA name.
        [hashtable]$Certificates = @{}, [hashtable]$CAProperties = @{})
    $out = New-Object System.Collections.ArrayList
    $signing = New-Object System.Collections.ArrayList
    $prop = { param($o, $n) if ($null -ne $o -and $null -ne $o.PSObject.Properties[$n]) { $o.$n } else { $null } }
    $nowUtc = $Now.ToUniversalTime()
    $what = 'SHA-1 or MD5 signatures, RSA keys under 2048 bits, elliptic curves under 256 bits, DSA keys'

    # --- CA certificates ---
    $caChecked = 0; $caCovered = 0; $unknownSig = New-Object System.Collections.ArrayList
    foreach ($c in @(& $prop $Inventory 'CACertificates' | Where-Object { $null -ne $_ -and $null -ne (& $prop $_ 'Info') })) {
        $i = $c.Info
        $na = [datetime]::MinValue
        if ([string]$i.NotAfter -and [datetime]::TryParse([string]$i.NotAfter, [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::AdjustToUniversal -bor [Globalization.DateTimeStyles]::AssumeUniversal, [ref]$na) -and $na -le $nowUtc) { continue }
        $caChecked++
        $tp = [string]$c.Thumbprint
        $gen = @($Findings | Where-Object { $null -ne $_ -and [string]$_.Category -eq 'Hierarchy' -and [string]$_.Status -in @('Warning', 'Fail') -and $tp -and ([string]$_.Target).EndsWith(('({0})' -f $tp)) })
        $genText = (@($gen | ForEach-Object { [string]$_.Message }) -join ' ')
        $reasons = New-Object System.Collections.ArrayList
        # Signature: SHA-1 or MD5 (RSASSA-PSS names its hash in the parameters, which the certificate summary already read).
        $sigOid = [string]$i.SignatureOid
        $sigHash = ''
        if ($sigOid -eq '1.2.840.113549.1.1.10') { if ([string]$i.SignatureText -match '(?i)SHA-1\b') { $sigHash = 'SHA-1' } }
        elseif ($sigOid) { $sx = Get-MspkiSignatureCrypto -Oid $sigOid; if ([string]$sx.Hash -in $script:MspkiWeakHashNames.Values) { $sigHash = [string]$sx.Hash }; if (-not $sx.Known) { [void]$unknownSig.Add(('{0} ({1})' -f $i.Subject, $sigOid)) } }
        if ($sigHash) {
            if ($genText -match '(?i)signed with (sha1|md5)|self-signature uses') { $caCovered++ }
            else { [void]$reasons.Add(('a {0} signature ({1}){2}' -f $sigHash, [string]$i.SignatureAlgorithm, $(if ([bool]$i.SelfIssued) { '; it is a root''s own signature, which most clients do not check, but audits and some products reject it' } else { '' }))) }
        }
        $ka = [string]$i.KeyAlgorithm; $ks = 0; [void][int]::TryParse([string]$i.KeySize, [ref]$ks)
        if ($ka -match '(?i)^RSA' -and $ks -gt 0 -and $ks -lt 2048) {
            if ($genText -match 'RSA key of \d+ bits') { $caCovered++ }
            else { [void]$reasons.Add(('an RSA key of {0} bits (under 2048 bits)' -f $ks)) }
        }
        if ($ka -match '(?i)^EC' -and $ks -gt 0 -and $ks -lt 256) { [void]$reasons.Add(('an elliptic-curve key on a {0}-bit curve (a curve under 256 bits)' -f $ks)) }
        if ($ka -match '(?i)^DSA') { [void]$reasons.Add(('a DSA key ({0}; DSA is not approved for new signatures at any size, FIPS 186-5)' -f $(if ($ks -gt 0) { '{0} bits' -f $ks } else { 'size not read' }))) }
        if ($reasons.Count -eq 0) { continue }
        $name = $(if ([string]$c.CAName) { [string]$c.CAName } else { Get-MspkiCommonName -DistinguishedName ([string]$i.Subject) })
        $ev = @(('Subject: {0}' -f $i.Subject), ('Issuer: {0}' -f $i.Issuer), ('Thumbprint (SHA-1): {0}; valid until {1}' -f $tp, $i.NotAfter),
            ('Key: {0}; signature: {1}' -f $i.KeyText, $i.SignatureAlgorithm), ('Found in: {0}' -f ((@(& $prop $c 'Sources') | Where-Object { $_ }) -join ', ')))
        [void]$out.Add((New-MspkiFinding -Category 'Hierarchy' -Role $(if ([bool]$i.SelfIssued) { 'StandaloneRoot' } else { 'IssuingCA' }) -Stage 'Analysis' -Scope 'Local' `
            -Target ('{0} ({1})' -f $i.Subject, $tp) -RelatedCA ([string]$c.CAName) -Status 'Warning' -StatusCode 'CONFIG_RISK' -Severity 'Medium' -Confidence 'Confirmed' `
            -Sources @('Analysis:WeakCryptography', 'AD:CertificationAuthorities') -Evidence $ev `
            -Message ('Weak today: the CA certificate of {0} has {1}.' -f $name, ($reasons -join ' and ')) `
            -Remediation 'Renew the CA certificate with a new key (RSA 2048 bits or more, or ECDSA P-256 or larger) and SHA-256 or stronger, publish the new certificate, and re-issue what depends on the old one.'))
    }

    # --- Published templates ---
    $tplRead = [bool](& $prop $Inventory 'TemplatesRead')
    $pubOn = @{}
    foreach ($ca in @(& $prop $Inventory 'EnterpriseCAs' | Where-Object { $null -ne $_ })) {
        foreach ($t in @(& $prop $ca 'Templates' | Where-Object { $_ })) { $k = ([string]$t).ToLowerInvariant(); if (-not $pubOn.ContainsKey($k)) { $pubOn[$k] = New-Object System.Collections.ArrayList }; [void]$pubOn[$k].Add([string]$ca.Name) }
    }
    $tplChecked = 0
    if ($tplRead) {
        foreach ($t in @(& $prop $Inventory 'Templates' | Where-Object { $null -ne $_ -and [string]$_.Name })) {
            $key = ([string]$t.Name).ToLowerInvariant()
            if (-not $pubOn.ContainsKey($key)) { continue }
            $tplChecked++
            $cs = & $prop $t 'CryptoSettings'
            $alg = [string](& $prop $cs 'AsymmetricAlgorithm'); $hash = [string](& $prop $cs 'HashAlgorithm')
            $min = 0; [void][int]::TryParse([string](& $prop $t 'MinimalKeySize'), [ref]$min)
            $providers = @(& $prop $t 'Providers' | Where-Object { $_ })
            $reasons = New-Object System.Collections.ArrayList
            # D83: DSA. A template names it as its algorithm, or lists a DSS provider for signature keys. Those providers make DSA keys of
            # 512 to 1024 bits only, so a larger minimum keeps them out.
            $dss = @($providers | Where-Object { $_ -match '(?i)\bDSS\b' })
            if ($alg -match '(?i)^DSA') { [void]$reasons.Add('makes DSA keys (not approved for new signatures at any size, FIPS 186-5)') }
            elseif (-not $alg -and $dss.Count -gt 0 -and $min -le 1024 -and [string](& $prop $t 'KeySpec') -ne '1') {
                [void]$reasons.Add(('{0} DSA keys (provider {1}; not approved for new signatures at any size, FIPS 186-5)' -f $(if ($dss.Count -eq $providers.Count) { 'makes' } else { 'allows' }), ($dss -join ', ')))
            }
            if ($alg -match '(?i)^(ML-DSA|SLH-DSA|ML-KEM)') { }
            elseif ($alg -match '(?i)^EC(DSA|DH)(_P(\d+))?') {
                $bits = $(if ($Matches[3]) { [int]$Matches[3] } else { $min })
                if ($bits -gt 0 -and $bits -lt 256) { [void]$reasons.Add(('allows elliptic-curve keys on a {0}-bit curve ({1}; a curve under 256 bits)' -f $bits, $alg)) }
            }
            elseif ($min -gt 0 -and $min -lt 2048) {
                $dssOnly = ($providers.Count -gt 0 -and @($providers | Where-Object { $_ -notmatch '(?i)DSS|DH SChannel' }).Count -eq 0)
                [void]$reasons.Add(('allows keys of {0} bits ({1} under 2048 bits)' -f $min, $(if ($alg) { $alg } elseif ($dssOnly) { 'DSA or Diffie-Hellman' } else { 'RSA' })))
            }
            if ($hash -and $script:MspkiWeakHashNames.ContainsKey($hash.ToUpperInvariant())) {
                [void]$reasons.Add(('asks for {0} request signatures (its hash algorithm setting)' -f $script:MspkiWeakHashNames[$hash.ToUpperInvariant()]))
            }
            if ($reasons.Count -eq 0) { continue }
            $ev = @(('Schema version {0}; minimum key size {1}' -f [int](& $prop $t 'SchemaVersion'), $(if ($min -gt 0) { '{0} bits' -f $min } else { 'not set' })),
                ('Key algorithm: {0}; hash algorithm: {1}' -f $(if ($alg) { $alg } else { 'not set (the provider decides; legacy providers make RSA keys)' }), $(if ($hash) { $hash } else { 'not set' })),
                ('Providers: {0}' -f $(if ($providers.Count -gt 0) { $providers -join '; ' } else { 'any' })),
                ('Published on: {0}' -f (@($pubOn[$key]) -join ', ')))
            [void]$out.Add((New-MspkiFinding -Category 'Template' -Role 'Template' -Stage 'Analysis' -Scope 'Local' -Target ('Template {0}' -f $t.Name) `
                -Status 'Warning' -StatusCode 'CONFIG_RISK' -Severity 'Medium' -Confidence 'Confirmed' -Sources @('Analysis:WeakCryptography', 'AD:CertificateTemplates', 'AD:EnrollmentServices:certificateTemplates') `
                -Evidence $ev -Message ('Weak today: the published template {0} {1}.' -f $t.Name, ($reasons -join ' and ')) `
                -Remediation 'Raise the minimum key size to 2048 bits (RSA) or choose P-256 or larger (ECDSA), and SHA-256 or stronger, in a new version or a copy of the template; then re-enroll the holders. A Windows Server 2003 template cannot set the hash: duplicate it at a later compatibility level.'))
        }
    }

    # --- The hash each CA signs with (D83) ---
    foreach ($f in @(Test-MspkiCaSigningHash -Inventory $Inventory -Findings $Findings -Now $Now -SkipNetwork:$SkipNetwork -Certificates $Certificates -CAProperties $CAProperties)) { [void]$signing.Add($f) }

    # --- The result for what was read ---
    $adRead = [bool](& $prop $Inventory 'AdRead')
    if (-not $adRead -or -not $tplRead) {
        $missing = @($(if (-not $adRead) { 'the CA certificates in AD' }), $(if (-not $tplRead) { 'the certificate templates' }) | Where-Object { $_ })
        [void]$out.Add((New-MspkiFinding -Category 'Template' -Role 'Template' -Stage 'Analysis' -Scope 'Local' -Target 'Weak-today cryptography' -Status 'Skipped' -StatusCode 'NOT_TESTED' -Confidence 'Confirmed' `
            -Sources @('Analysis:WeakCryptography') -Message ('Weak-today cryptography ({0}) was not fully checked: {1} could not be read (see the discovery findings).' -f $what, ($missing -join ' and '))))
    }
    elseif ($out.Count -eq 0 -and $caCovered -eq 0 -and $unknownSig.Count -gt 0) {
        [void]$out.Add((New-MspkiFinding -Category 'Template' -Role 'Template' -Stage 'Analysis' -Scope 'Local' -Target 'Weak-today cryptography' -Status 'Information' -StatusCode 'OK' -Confidence 'Referenced' `
            -Sources @('Analysis:WeakCryptography', 'AD:CertificationAuthorities', 'AD:CertificateTemplates') -Evidence @($unknownSig | ForEach-Object { 'Signature algorithm not known: {0}' -f $_ }) `
            -Message ('No weak-today cryptography ({0}) was seen in {1} CA certificate(s) and {2} published template(s), but the signature algorithm of {3} CA certificate(s) is not known to this product, so their strength was not judged.' -f $what, $caChecked, $tplChecked, $unknownSig.Count)))
    }
    elseif ($out.Count -eq 0 -and $caCovered -eq 0) {
        [void]$out.Add((New-MspkiFinding -Category 'Template' -Role 'Template' -Stage 'Analysis' -Scope 'Local' -Target 'Weak-today cryptography' -Status 'Pass' -StatusCode 'OK' -Confidence 'Confirmed' `
            -Sources @('Analysis:WeakCryptography', 'AD:CertificationAuthorities', 'AD:CertificateTemplates') `
            -Message ('No weak-today cryptography ({0}) in {1} CA certificate(s) and {2} published template(s) checked.' -f $what, $caChecked, $tplChecked)))
    }
    return @($out.ToArray()) + @($signing.ToArray())
}

function Test-MspkiCaSigningHash {
    <#
    .SYNOPSIS
    D83: the hash each CA signs with today, from the newest object it signed that this run holds.
    .DESCRIPTION
    Evidence, newest first by the date the CA signed it: the current CRL the CA itself handed out (CA property of its newest signing
    certificate), a current published CRL, and (Enterprise CAs only) a still valid certificate it issued. A published CRL and a
    certificate count only when their signature verifies with the CA's current certificate (a name alone is never evidence, D59), and an
    object of a watched address never does (the watch-list does not change the score). Nothing is fetched and no registry is read.
    SHA-1 or MD5 is a Warning: Confirmed with a current CRL, Inferred from a certificate alone (it shows the day it was issued). One Pass
    names every CA that signs with a sound hash. An Enterprise CA with no evidence is "Could not check" with the right that unlocks it;
    the reason it was not read has its own finding, so this one never decides the exit code.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Inventory, [AllowEmptyCollection()][object[]]$Findings = @(), [DateTime]$Now = (Get-MspkiUtcNow), [switch]$SkipNetwork,
        # The live objects of the discovery (the inventory holds only their JSON-safe summary): certificates by thumbprint, CA properties by CA name.
        [hashtable]$Certificates = @{}, [hashtable]$CAProperties = @{})
    $out = New-Object System.Collections.ArrayList
    $prop = { param($o, $n) if ($null -ne $o -and $null -ne $o.PSObject.Properties[$n]) { $o.$n } else { $null } }
    $nowUtc = $Now.ToUniversalTime()
    $isCrl = { param($x) $null -ne $x -and $x -isnot [string] -and $null -ne $x.PSObject.Properties['Bytes'] -and $null -ne $x.Bytes }
    $isCurrent = { param($x) $null -eq $x.NextUpdate -or ([datetime]$x.NextUpdate).ToUniversalTime() -gt $nowUtc }

    # The CAs: every Enterprise CA, and every other CA (an offline root) whose certificate the run holds.
    $cas = [ordered]@{}
    foreach ($ca in @(& $prop $Inventory 'EnterpriseCAs' | Where-Object { $null -ne $_ -and [string]$_.Name })) {
        $cas['e|' + ([string]$ca.Name).ToLowerInvariant()] = @{ Name = [string]$ca.Name; Enterprise = $true; Ca = $ca; Certificates = (New-Object System.Collections.ArrayList) }
    }
    foreach ($e in @(& $prop $Inventory 'CACertificates' | Where-Object { $null -ne $_ })) {
        $cert = $Certificates[[string](& $prop $e 'Thumbprint')]
        if ($cert -isnot [System.Security.Cryptography.X509Certificates.X509Certificate2]) { continue }
        if ([bool](& $prop $e 'Lookalike') -or [string](& $prop $e 'Lifecycle') -eq 'Historical' -or $cert.NotAfter.ToUniversalTime() -le $nowUtc) { continue }
        $k = 'e|' + ([string](& $prop $e 'CAName')).ToLowerInvariant()
        if (-not $cas.Contains($k)) {
            $k = 's|' + $cert.Subject.ToLowerInvariant()
            if (-not $cas.Contains($k)) { $cas[$k] = @{ Name = (Get-MspkiCommonName -DistinguishedName $cert.Subject); Enterprise = $false; Ca = $null; Certificates = (New-Object System.Collections.ArrayList) } }
        }
        [void]$cas[$k].Certificates.Add($cert)
    }

    # What the run holds that a CA signed: the sightings, and the certificates its own TLS probes received.
    $seen = New-Object System.Collections.ArrayList
    foreach ($o in @(Get-MspkiCryptoSightingObject | Where-Object { [string]$_.Touchpoint -ne 'WatchList' })) { [void]$seen.Add($o) }
    foreach ($t in @(Get-MspkiProbeCacheEntryList -Prefix 'tls|')) {
        $sc = & $prop $t 'ServerCertificate'
        if ($null -ne $sc) { [void]$seen.Add([pscustomobject]@{ Touchpoint = 'TLS'; Address = ('https://{0}' -f [string]$t.Target); Certificate = $sc; Crl = $null }) }
    }

    $good = New-Object System.Collections.ArrayList
    $verified = @{}
    foreach ($x in $cas.Values) {
        $objects = New-Object System.Collections.ArrayList
        if ($x.Enterprise) {
            $sign = @(& $prop $CAProperties[$x.Name] 'SigningCertificates' | Where-Object { $null -ne $_ })
            if ($sign.Count -gt 0) {
                foreach ($crl in @((& $prop $sign[-1] 'BaseCrl'), (& $prop $sign[-1] 'DeltaCrl'))) {
                    if ((& $isCrl $crl) -and (& $isCurrent $crl)) { [void]$objects.Add(@{ Kind = 'Crl'; Signed = ([datetime]$crl.ThisUpdate).ToUniversalTime(); Bytes = [byte[]]$crl.Bytes; Where = 'read from the CA itself' }) }
                }
            }
        }
        $certs = @($x.Certificates.ToArray())
        if ($certs.Count -gt 0) {
            $names = @($certs | ForEach-Object { ConvertTo-MspkiHex $_.SubjectName.RawData })
            foreach ($o in $seen) {
                if ($null -ne $o.Crl) {
                    if (-not (& $isCrl $o.Crl) -or -not (& $isCurrent $o.Crl) -or $names -notcontains [string]$o.Crl.IssuerRawHex) { continue }
                    $row = @{ Kind = 'Crl'; Signed = ([datetime]$o.Crl.ThisUpdate).ToUniversalTime(); Bytes = [byte[]]$o.Crl.Bytes; Where = ('published at {0}' -f $o.Address) }
                    $issuerHex = [string]$o.Crl.IssuerRawHex; $aki = [string]$o.Crl.AuthorityKeyId; $id = 'crl|' + [string]$o.Crl.Sha1
                }
                else {
                    if (-not $x.Enterprise -or $null -eq $o.Certificate -or $o.Certificate.NotAfter.ToUniversalTime() -le $nowUtc) { continue }
                    $issuerHex = ConvertTo-MspkiHex $o.Certificate.IssuerName.RawData
                    if ($names -notcontains $issuerHex) { continue }
                    $row = @{ Kind = 'Certificate'; Signed = $o.Certificate.NotBefore.ToUniversalTime(); Bytes = [byte[]]$o.Certificate.RawData; Where = ('{0}, seen at {1}' -f $o.Certificate.Subject, $o.Address) }
                    $aki = [string](Get-MspkiCertificateAuthorityKeyId -Certificate $o.Certificate); $id = 'cert|' + [string]$o.Certificate.Thumbprint
                }
                if (-not $verified.ContainsKey($id)) { $verified[$id] = ((Find-MspkiIssuerSignature -SignedBytes $row.Bytes -IssuerRawHex $issuerHex -AuthorityKeyId $aki -Certificates $certs).Valid -eq $true) }
                if ($verified[$id]) { [void]$objects.Add($row) }
            }
        }
        $newest = @($objects | Sort-Object @{ Expression = { $_.Signed }; Descending = $true }, @{ Expression = { $_.Where } } | Select-Object -First 1)
        if ($newest.Count -eq 0) {
            if (-not $x.Enterprise) { continue }
            $refused = @($Findings | Where-Object { $null -ne $_ -and [string]$_.Category -eq 'CA' -and [string]$_.StatusCode -eq 'PERMISSION_DENIED' -and @($_.Sources) -contains 'CA:GetCAProperty' -and ([string]$_.RelatedCA -eq $x.Name -or [string]$_.Target -eq $x.Name) }).Count -gt 0
            $msg = ('Could not check the signing hash of the CA {0}: this run holds no current CRL of it and no certificate it issued.' -f $x.Name)
            if ($SkipNetwork) { $msg = ('The signing hash of the CA {0} was not checked: this run made no network requests, and this computer holds no certificate that CA issued.' -f $x.Name) }
            elseif ($refused) { $msg += (' Reading the CRL from the CA itself needs {0} (or its Request Certificates permission).' -f (Get-MspkiRightPhrase -Kind 'CaRead' -Name $x.Name)) }
            [void]$out.Add((New-MspkiFinding -Category 'Hierarchy' -Role 'IssuingCA' -Stage 'Analysis' -Scope 'Local' -Target ('CA signing hash ({0})' -f $x.Name) -RelatedCA $x.Name `
                -Status 'Skipped' -StatusCode $(if ($SkipNetwork) { 'NOT_APPLICABLE' } else { 'NOT_DISCOVERED' }) -Confidence 'Confirmed' -Sources @('Analysis:WeakCryptography') -Message $msg))
            continue
        }
        $n = $newest[0]
        $sig = Get-MspkiSignedObjectCrypto -Bytes $n.Bytes
        $hasCrl = @($objects | Where-Object { $_.Kind -eq 'Crl' }).Count -gt 0
        $day = $n.Signed.ToString('yyyy-MM-dd', [Globalization.CultureInfo]::InvariantCulture)
        $conf = $(if ($hasCrl) { 'Confirmed' } else { 'Inferred' })
        $hash = ''
        if ([string]$sig.Hash -in $script:MspkiWeakHashNames.Values) { $hash = [string]$sig.Hash }
        elseif ([string]$sig.Oid -eq '1.2.840.113549.1.1.10' -and [string]$sig.Text -match '(?i)SHA-1\b') { $hash = 'SHA-1' }
        $evidence = @(('{0} signed on {1} UTC: {2}; signature algorithm {3}' -f $(if ($n.Kind -eq 'Crl') { 'CRL' } else { 'Certificate' }), $day, $n.Where, [string]$sig.Text))
        if (-not $hash -and -not $sig.Known) {
            # CHECK-5 C5-06: an algorithm this product does not know is "not known", never "not weak".
            [void]$out.Add((New-MspkiFinding -Category 'Hierarchy' -Role 'IssuingCA' -Stage 'Analysis' -Scope 'Local' -Target ('CA signing hash ({0})' -f $x.Name) -RelatedCA $x.Name -Status 'Information' -StatusCode 'OK' -Confidence 'Referenced' -Sources @('Analysis:WeakCryptography') -Evidence $evidence `
                -Message ('The hash the CA {0} signs with is not known: its newest object that this run holds is signed with an algorithm this product does not know ({1}), so its strength was not judged.' -f $x.Name, $(if ([string]$sig.Oid) { [string]$sig.Oid } else { 'its number could not be read' }))))
            continue
        }
        if (-not $hash) { [void]$good.Add(@{ Name = $x.Name; Confidence = $conf; Evidence = ('{0}: {1}' -f $x.Name, $evidence[0]) }); continue }
        $evidence += $(if ($hasCrl) { 'This is the newest object of the CA that this run holds, so it shows the hash the CA signs with now.' } else { 'No current CRL of this CA was read. The certificate shows the hash of the day it was issued; the setting may have changed since.' })
        $src = @('Analysis:WeakCryptography', $(if ($n.Where -eq 'read from the CA itself') { 'CA:GetCAProperty' } elseif ($n.Kind -eq 'Crl') { 'Published CRL' } else { 'Issued certificate' }))
        $about = $(if ($n.Kind -eq 'Crl') { 'its current CRL ({0}, {1})' -f $day, $n.Where } else { 'a certificate it issued on {0}' -f $day })
        [void]$out.Add((New-MspkiFinding -Category 'Hierarchy' -Role $(if ($x.Enterprise) { 'IssuingCA' } else { 'StandaloneRoot' }) -Stage 'Analysis' -Scope 'Local' -Target ('CA signing hash ({0})' -f $x.Name) -RelatedCA $x.Name `
            -Status 'Warning' -StatusCode 'CONFIG_RISK' -Severity 'Medium' -Confidence $conf -Sources $src -Evidence $evidence `
            -Message ('Weak today: the CA {0} signs with {1}: {2} has a {1} signature ({3}).' -f $x.Name, $hash, $about, [string]$sig.Text) `
            -Remediation 'On the CA host, set the signing hash to SHA-256 or stronger, restart Certificate Services and publish a new CRL. New certificates and CRLs then use it; certificates already issued keep their old signature until they are renewed. A CA whose key is in an older cryptographic provider must move the key to a key storage provider first.'))
    }
    if ($good.Count -gt 0) {
        [void]$out.Add((New-MspkiFinding -Category 'Hierarchy' -Role 'IssuingCA' -Stage 'Analysis' -Scope 'Local' -Target 'CA signing hash' -Status 'Pass' -StatusCode 'OK' `
            -Confidence $(if (@($good | Where-Object { $_.Confidence -eq 'Inferred' }).Count -gt 0) { 'Inferred' } else { 'Confirmed' }) -Sources @('Analysis:WeakCryptography') `
            -Evidence @($good | ForEach-Object { $_.Evidence }) `
            -Message ('No CA checked signs with SHA-1, MD5 or older: {0} ({1} CA(s), from the newest CRL or certificate each one signed that this run holds).' -f (@($good | ForEach-Object { $_.Name }) -join ', '), $good.Count)))
    }
    return $out.ToArray()
}
