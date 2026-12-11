# Weak-today cryptography health check (owner decision D81, session PQC-2; docs/PQC-2.md). SHA-1 or MD5 signatures, RSA keys under 2048 bits
# and elliptic curves under 256 bits in a CA certificate or a published certificate template are a problem now, not in 2030: a Warning
# when confirmed. These findings count in the score like every health check; Quantum Readiness only links to them (D53). Read-only and
# pure: it judges what discovery already read (AD CA certificates, template objects, the CAs' published template lists).
# The CA generation check (Test-MspkiCaGeneration) already reports SHA-1 or MD5 signatures and RSA keys under 2048 bits of a CA
# certificate; this check does not repeat what that one reported for the same certificate, and adds curves under 256 bits.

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
    param([Parameter(Mandatory = $true)]$Inventory, [AllowEmptyCollection()][object[]]$Findings = @(), [DateTime]$Now = (Get-MspkiUtcNow))
    $out = New-Object System.Collections.ArrayList
    $prop = { param($o, $n) if ($null -ne $o -and $null -ne $o.PSObject.Properties[$n]) { $o.$n } else { $null } }
    $nowUtc = $Now.ToUniversalTime()
    $what = 'SHA-1 or MD5 signatures, RSA keys under 2048 bits, elliptic curves under 256 bits'

    # --- CA certificates ---
    $caChecked = 0; $caCovered = 0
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
        elseif ($sigOid) { $sx = Get-MspkiSignatureCrypto -Oid $sigOid; if ([string]$sx.Hash -in @('SHA-1', 'MD5')) { $sigHash = [string]$sx.Hash } }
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

    # --- The result for what was read ---
    $adRead = [bool](& $prop $Inventory 'AdRead')
    if (-not $adRead -or -not $tplRead) {
        $missing = @($(if (-not $adRead) { 'the CA certificates in AD' }), $(if (-not $tplRead) { 'the certificate templates' }) | Where-Object { $_ })
        [void]$out.Add((New-MspkiFinding -Category 'Template' -Role 'Template' -Stage 'Analysis' -Scope 'Local' -Target 'Weak-today cryptography' -Status 'Skipped' -StatusCode 'NOT_TESTED' -Confidence 'Confirmed' `
            -Sources @('Analysis:WeakCryptography') -Message ('Weak-today cryptography ({0}) was not fully checked: {1} could not be read (see the discovery findings).' -f $what, ($missing -join ' and '))))
    }
    elseif ($out.Count -eq 0 -and $caCovered -eq 0) {
        [void]$out.Add((New-MspkiFinding -Category 'Template' -Role 'Template' -Stage 'Analysis' -Scope 'Local' -Target 'Weak-today cryptography' -Status 'Pass' -StatusCode 'OK' -Confidence 'Confirmed' `
            -Sources @('Analysis:WeakCryptography', 'AD:CertificationAuthorities', 'AD:CertificateTemplates') `
            -Message ('No weak-today cryptography ({0}) in {1} CA certificate(s) and {2} published template(s) checked.' -f $what, $caChecked, $tplChecked)))
    }
    return $out.ToArray()
}
