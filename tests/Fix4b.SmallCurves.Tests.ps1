# FIX-4 of 2026-12-14 (CHECK-4 C4-03): a CA certificate on an elliptic curve under 256 bits is weak today (Warning), on every such curve:
# the curve table knew P-256, P-384 and P-521 only, so any other curve had no size and the certificate passed. Real certificates, made in
# memory with the in-box .NET classes on real curves, read and exported by the product's own functions (no hand-made summary).
BeforeDiscovery {
    $small = @(
        @{ Curve = 'nistP192'; Bits = 192; Text = 'ECDSA P-192' }, @{ Curve = 'nistP224'; Bits = 224; Text = 'ECDSA P-224' }
        @{ Curve = 'brainpoolP160r1'; Bits = 160; Text = 'ECDSA brainpoolP160r1' }, @{ Curve = 'brainpoolP192r1'; Bits = 192; Text = 'ECDSA brainpoolP192r1' }
        @{ Curve = 'brainpoolP224r1'; Bits = 224; Text = 'ECDSA brainpoolP224r1' }, @{ Curve = 'brainpoolP224t1'; Bits = 224; Text = 'ECDSA brainpoolP224t1' }
        @{ Curve = 'secP192k1'; Bits = 192; Text = 'ECDSA secp192k1' }
        # Not in the table on purpose: the size comes from the key itself, so a curve nobody listed still cannot pass.
        @{ Curve = 'x962P192v2'; Bits = 192; Text = 'ECDSA, curve 1.2.840.10045.3.1.2 (not in the table), about 192 bits' }
        @{ Curve = 'ec192wapi'; Bits = 192; Text = 'ECDSA, curve 1.2.156.11235.1.1.2.1 (not in the table), about 192 bits' }
    )
    $fine = @(
        @{ Curve = 'nistP256'; Bits = 256 }, @{ Curve = 'nistP384'; Bits = 384 }, @{ Curve = 'nistP521'; Bits = 521 }
        @{ Curve = 'brainpoolP256r1'; Bits = 256 }, @{ Curve = 'brainpoolP384r1'; Bits = 384 }, @{ Curve = 'brainpoolP512r1'; Bits = 512 }, @{ Curve = 'secP256k1'; Bits = 256 }
    )
}
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:Now = [DateTime]::UtcNow
    # A real CA certificate on the curve, signed by itself with SHA-256.
    $script:CaOn = {
        param([string]$Curve)
        $key = [System.Security.Cryptography.ECDsa]::Create([System.Security.Cryptography.ECCurve]::CreateFromFriendlyName($Curve))
        try {
            $req = New-Object System.Security.Cryptography.X509Certificates.CertificateRequest(('CN=Example-Root-{0}' -f $Curve), $key, [System.Security.Cryptography.HashAlgorithmName]::SHA256)
            [void]$req.CertificateExtensions.Add((New-Object System.Security.Cryptography.X509Certificates.X509BasicConstraintsExtension($true, $false, 0, $true)))
            $self = $req.CreateSelfSigned([DateTimeOffset]$script:Now.AddDays(-1), [DateTimeOffset]$script:Now.AddYears(5))
            $der = $self.RawData; $self.Dispose()
            return (New-Object System.Security.Cryptography.X509Certificates.X509Certificate2(, $der))
        }
        finally { $key.Dispose() }
    }
    # The weak-today check as a run does it: the product reads the certificate, and the summary goes through JSON as the results file does.
    $script:Check = {
        param($Cert)
        $info = InModuleScope MspkiHealthCheck -Parameters @{ C = $Cert } { param($C) Get-MspkiCertificateInfo -Certificate $C }
        $inv = [pscustomobject]@{ AdRead = $true; TemplatesRead = $true; Templates = @(); EnterpriseCAs = @()
            CACertificates = @([pscustomobject]@{ Thumbprint = $Cert.Thumbprint; CAName = ''; Role = 'StandaloneRoot'; Lifecycle = 'Current'; Sources = @('AD:CertificationAuthorities'); Info = $info }) }
        $inv = $inv | ConvertTo-Json -Depth 12 | ConvertFrom-Json
        $f = InModuleScope MspkiHealthCheck -Parameters @{ I = $inv; N = $script:Now } { param($I, $N) Test-MspkiWeakCryptography -Inventory $I -Now $N }
        [pscustomobject]@{ Info = $info; Findings = @($f) }
    }
}

Describe 'C4-03: a CA certificate on a curve under 256 bits is weak today' {
    It '<Curve>: a Warning that names <Bits> bits, no Pass, and class "Weak today"' -ForEach $small {
        $c = & $script:CaOn $Curve
        $x = & $script:Check $c
        $w = @($x.Findings | Where-Object { $_.Status -eq 'Warning' })
        $w.Count | Should -Be 1
        $w[0].StatusCode | Should -Be 'CONFIG_RISK'
        $w[0].Message | Should -Match ('an elliptic-curve key on a {0}-bit curve \(a curve under 256 bits\)' -f $Bits)
        @($x.Findings | Where-Object { $_.Status -eq 'Pass' -and $_.Target -eq 'Weak-today cryptography' }).Count | Should -Be 0
        $x.Info.KeySize | Should -Be $Bits
        $x.Info.KeyText | Should -BeExactly $Text
        $x.Info.KeyClass | Should -Be 'WeakToday'
        $c.Dispose()
    }
    It '<Curve> (<Bits> bits) is not weak today: Pass, and its size is read' -ForEach $fine {
        $c = & $script:CaOn $Curve
        $x = & $script:Check $c
        @($x.Findings | Where-Object { $_.Status -eq 'Warning' }).Count | Should -Be 0
        @($x.Findings | Where-Object { $_.Status -eq 'Pass' -and $_.Target -eq 'Weak-today cryptography' }).Count | Should -Be 1
        $x.Info.KeySize | Should -Be $Bits
        $x.Info.KeyClass | Should -Be 'QuantumVulnerable'
        $c.Dispose()
    }
}