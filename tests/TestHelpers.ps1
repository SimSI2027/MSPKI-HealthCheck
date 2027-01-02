# Shared helpers for the Pester tests. Test certificates are generated in memory with the .NET
# CertificateRequest class (.NET Framework 4.7.2+). They use example.test names only and are never
# written to a certificate store.

# Memory (2026-11-29): the tests make thousands of certificates and RSA/ECDsa keys whose native memory is freed only by finalizers. The
# managed heap stays small, so the garbage collector seldom runs and a full suite in one process grew to 11.7 GB of native memory. Every
# test file loads this file first, so one full collection here frees what the previous file left.
[GC]::Collect(); [GC]::WaitForPendingFinalizers(); [GC]::Collect()

$script:RepoRoot = Split-Path -Parent $PSScriptRoot
$script:ModulePath = Join-Path $script:RepoRoot 'src\MspkiHealthCheck.psd1'
$script:FixturePath = Join-Path $PSScriptRoot 'fixtures'

function ConvertTo-TestDerInteger {
    param([int64]$Value)
    $bytes = New-Object System.Collections.Generic.List[byte]
    $v = $Value
    do { $bytes.Insert(0, [byte]($v % 256)); $v = [math]::Floor($v / 256) } while ($v -gt 0)
    if ($bytes[0] -ge 0x80) { $bytes.Insert(0, [byte]0) }
    $out = New-Object System.Collections.Generic.List[byte]
    $out.Add([byte]0x02); $out.Add([byte]$bytes.Count); $out.AddRange($bytes)
    return , $out.ToArray()
}

function New-TestDer {
    # One DER element: tag byte + definite length + content.
    param([int]$Tag, [byte[]]$Content = @())
    $out = New-Object System.Collections.Generic.List[byte]
    $out.Add([byte]$Tag)
    $n = $Content.Length
    if ($n -lt 0x80) { $out.Add([byte]$n) }
    elseif ($n -lt 0x100) { $out.Add([byte]0x81); $out.Add([byte]$n) }
    else { $out.Add([byte]0x82); $out.Add([byte]($n -shr 8)); $out.Add([byte]($n -band 0xFF)) }
    if ($n -gt 0) { $out.AddRange($Content) }
    return , $out.ToArray()
}

function Join-TestBytes {
    param([object[]]$Parts)
    $out = New-Object System.Collections.Generic.List[byte]
    foreach ($p in $Parts) { $out.AddRange([byte[]]$p) }
    return , $out.ToArray()
}

function New-TestCdpExtensionValue {
    param([string[]]$Urls)
    $names = Join-TestBytes @($Urls | ForEach-Object { , (New-TestDer -Tag 0x86 -Content ([System.Text.Encoding]::ASCII.GetBytes($_))) })
    $dp = New-TestDer -Tag 0x30 -Content (New-TestDer -Tag 0xA0 -Content (New-TestDer -Tag 0xA0 -Content $names))
    return , (New-TestDer -Tag 0x30 -Content $dp)
}

function New-TestAiaExtensionValue {
    param([string[]]$CaIssuers = @(), [string[]]$Ocsp = @())
    $caOid = [byte[]](0x06, 0x08, 0x2B, 0x06, 0x01, 0x05, 0x05, 0x07, 0x30, 0x02)
    $ocspOid = [byte[]](0x06, 0x08, 0x2B, 0x06, 0x01, 0x05, 0x05, 0x07, 0x30, 0x01)
    $items = @()
    foreach ($u in $CaIssuers) { $items += , (New-TestDer -Tag 0x30 -Content (Join-TestBytes @($caOid, (New-TestDer -Tag 0x86 -Content ([System.Text.Encoding]::ASCII.GetBytes($u)))))) }
    foreach ($u in $Ocsp) { $items += , (New-TestDer -Tag 0x30 -Content (Join-TestBytes @($ocspOid, (New-TestDer -Tag 0x86 -Content ([System.Text.Encoding]::ASCII.GetBytes($u)))))) }
    return , (New-TestDer -Tag 0x30 -Content (Join-TestBytes $items))
}

function New-TestCertificate {
    <#
    Returns @{ Full = certificate with private key (only for signing other test certificates);
               Public = public-only X509Certificate2; Key = the key (to re-issue with the same key) }.
    #>
    param(
        [Parameter(Mandatory = $true)][string]$Subject,
        $Signer = $null,
        [int]$DaysBefore = 30,
        [int]$DaysValid = 365,
        [bool]$IsCA = $true,
        [int64]$CAVersion = -1,
        [string]$PreviousHashHex = '',
        [string[]]$CdpUrls = @(),
        [string[]]$AiaUrls = @(),
        [string[]]$OcspUrls = @(),
        [switch]$Ecdsa,
        $Key = $null,
        [switch]$WithAki,
        [string[]]$Eku = @(),
        [object[]]$Extensions = @(),
        # The hash of an RSA signature (NIGHT-5, D83: a CA that still signs with SHA-1). An RSA key only.
        [ValidateSet('SHA256', 'SHA1')][string]$Hash = 'SHA256'
    )
    if ($Ecdsa) {
        $rsa = $Key
        if ($null -eq $rsa) { $rsa = [System.Security.Cryptography.ECDsa]::Create([System.Security.Cryptography.ECCurve+NamedCurves]::nistP256) }
        $req = New-Object System.Security.Cryptography.X509Certificates.CertificateRequest($Subject, $rsa,
            [System.Security.Cryptography.HashAlgorithmName]::SHA256)
    }
    else {
        $rsa = $Key
        if ($null -eq $rsa) { $rsa = [System.Security.Cryptography.RSA]::Create(2048) }
        $req = New-Object System.Security.Cryptography.X509Certificates.CertificateRequest($Subject, $rsa,
            [System.Security.Cryptography.HashAlgorithmName]::SHA256, [System.Security.Cryptography.RSASignaturePadding]::Pkcs1)
    }
    if ($CdpUrls.Count -gt 0) {
        $req.CertificateExtensions.Add((New-Object System.Security.Cryptography.X509Certificates.X509Extension('2.5.29.31', (New-TestCdpExtensionValue -Urls $CdpUrls), $false)))
    }
    if ($AiaUrls.Count -gt 0 -or $OcspUrls.Count -gt 0) {
        $req.CertificateExtensions.Add((New-Object System.Security.Cryptography.X509Certificates.X509Extension('1.3.6.1.5.5.7.1.1', (New-TestAiaExtensionValue -CaIssuers $AiaUrls -Ocsp $OcspUrls), $false)))
    }
    $req.CertificateExtensions.Add((New-Object System.Security.Cryptography.X509Certificates.X509BasicConstraintsExtension($IsCA, $false, 0, $true)))
    $ku = [System.Security.Cryptography.X509Certificates.X509KeyUsageFlags]'KeyCertSign, CrlSign, DigitalSignature'
    $req.CertificateExtensions.Add((New-Object System.Security.Cryptography.X509Certificates.X509KeyUsageExtension($ku, $true)))
    $req.CertificateExtensions.Add((New-Object System.Security.Cryptography.X509Certificates.X509SubjectKeyIdentifierExtension($req.PublicKey, $false)))
    if ($Eku.Count -gt 0) {
        $oc = New-Object System.Security.Cryptography.OidCollection
        foreach ($o in $Eku) { [void]$oc.Add((New-Object System.Security.Cryptography.Oid($o))) }
        $req.CertificateExtensions.Add((New-Object System.Security.Cryptography.X509Certificates.X509EnhancedKeyUsageExtension($oc, $false)))
    }
    foreach ($x in $Extensions) { $req.CertificateExtensions.Add($x) }
    if ($CAVersion -ge 0) {
        $der = ConvertTo-TestDerInteger -Value $CAVersion
        $req.CertificateExtensions.Add((New-Object System.Security.Cryptography.X509Certificates.X509Extension('1.3.6.1.4.1.311.21.1', $der, $false)))
    }
    if ($WithAki -and $null -ne $Signer) {
        # Authority Key Identifier = the signer's Subject Key Identifier (CertificateRequest.Create does not add it).
        $skiExt = @($Signer.Extensions | Where-Object { $_.Oid.Value -eq '2.5.29.14' })[0]
        $skiHex = (New-Object System.Security.Cryptography.X509Certificates.X509SubjectKeyIdentifierExtension($skiExt, $false)).SubjectKeyIdentifier
        $skiBytes = New-Object byte[] ($skiHex.Length / 2)
        for ($i = 0; $i -lt $skiBytes.Length; $i++) { $skiBytes[$i] = [Convert]::ToByte($skiHex.Substring($i * 2, 2), 16) }
        $akiDer = New-TestDer -Tag 0x30 -Content (New-TestDer -Tag 0x80 -Content $skiBytes)
        $req.CertificateExtensions.Add((New-Object System.Security.Cryptography.X509Certificates.X509Extension('2.5.29.35', $akiDer, $false)))
    }
    if ($PreviousHashHex) {
        $h = New-Object byte[] ($PreviousHashHex.Length / 2)
        for ($i = 0; $i -lt $h.Length; $i++) { $h[$i] = [Convert]::ToByte($PreviousHashHex.Substring($i * 2, 2), 16) }
        $der = [byte[]](@([byte]0x04, [byte]$h.Length) + $h)
        $req.CertificateExtensions.Add((New-Object System.Security.Cryptography.X509Certificates.X509Extension('1.3.6.1.4.1.311.21.2', $der, $false)))
    }
    $nb = [DateTimeOffset]::UtcNow.AddDays(-$DaysBefore)
    $na = [DateTimeOffset]::UtcNow.AddDays($DaysValid)
    if ($null -eq $Signer) {
        $full = $req.CreateSelfSigned($nb, $na)
    }
    else {
        $serial = New-Object byte[] 16
        (New-Object System.Random).NextBytes($serial)
        $serial[0] = $serial[0] -band 0x7F
        # A child made a second after its issuer with the same lifetime would end after it, which Create() refuses (this made
        # LocalEvidence.Tests fail about every second run). Clamp to the issuer's end, and the start to its start.
        $sNa = [DateTimeOffset]$Signer.NotAfter.ToUniversalTime()
        $sNb = [DateTimeOffset]$Signer.NotBefore.ToUniversalTime()
        if ($na -gt $sNa) { $na = $sNa }
        if ($nb -lt $sNb) { $nb = $sNb }
        $issued = $req.Create($Signer, $nb, $na, $serial)
        if ($Ecdsa) { $full = [System.Security.Cryptography.X509Certificates.ECDsaCertificateExtensions]::CopyWithPrivateKey($issued, $rsa) }
        else { $full = [System.Security.Cryptography.X509Certificates.RSACertificateExtensions]::CopyWithPrivateKey($issued, $rsa) }
    }
    $raw = [byte[]]$full.RawData
    if ($Hash -eq 'SHA1') {
        # .NET refuses to make a SHA-1 signature in a request, so the certificate is signed again with SHA-1: the last byte of both
        # sha256RSA identifiers becomes sha1RSA (same length) and the signature bits (the last of the DER) are replaced. RSA signers only.
        $oid = '2A-86-48-86-F7-0D-01-01-0B'
        $pos = @(); $hex = [BitConverter]::ToString($raw); $at = $hex.IndexOf($oid)
        while ($at -ge 0) { $pos += [int]($at / 3); $at = $hex.IndexOf($oid, $at + 1) }
        foreach ($p in @($pos[0], $pos[-1])) { $raw[$p + 8] = 0x05 }
        $tbsLen = ([int]$raw[6] * 256) + [int]$raw[7] + 4          # 30 82 LL LL, then the signed part 30 82 LL LL
        $signKey = $(if ($null -ne $Signer) { [System.Security.Cryptography.X509Certificates.RSACertificateExtensions]::GetRSAPrivateKey($Signer) } else { $rsa })
        $sig = $signKey.SignData($raw, 4, $tbsLen, [System.Security.Cryptography.HashAlgorithmName]::SHA1, [System.Security.Cryptography.RSASignaturePadding]::Pkcs1)
        [Array]::Copy($sig, 0, $raw, $raw.Length - $sig.Length, $sig.Length)
    }
    $public = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2(, $raw)
    return [pscustomobject]@{ Full = $full; Public = $public; Key = $rsa }
}

function New-TestForgedCertificate {
    <#
    A certificate that carries somebody else's PUBLIC key (from -PublicKeyOf) but is signed with another key (-SigningKey) under the
    issuer name -IssuerName: what anyone can build, because the public key of a CA is public (audit 2 verification N1). Returns the
    public-only X509Certificate2.
    #>
    param(
        [Parameter(Mandatory = $true)][string]$Subject,
        [Parameter(Mandatory = $true)][System.Security.Cryptography.X509Certificates.X509Certificate2]$PublicKeyOf,
        [Parameter(Mandatory = $true)][string]$IssuerName,
        [Parameter(Mandatory = $true)]$SigningKey,
        [string[]]$CdpUrls = @(),
        [string[]]$AiaUrls = @(),
        [int]$DaysValid = 365
    )
    $req = New-Object System.Security.Cryptography.X509Certificates.CertificateRequest(
        (New-Object System.Security.Cryptography.X509Certificates.X500DistinguishedName($Subject)), $PublicKeyOf.PublicKey,
        [System.Security.Cryptography.HashAlgorithmName]::SHA256)
    if ($CdpUrls.Count -gt 0) {
        $req.CertificateExtensions.Add((New-Object System.Security.Cryptography.X509Certificates.X509Extension('2.5.29.31', (New-TestCdpExtensionValue -Urls $CdpUrls), $false)))
    }
    if ($AiaUrls.Count -gt 0) {
        $req.CertificateExtensions.Add((New-Object System.Security.Cryptography.X509Certificates.X509Extension('1.3.6.1.5.5.7.1.1', (New-TestAiaExtensionValue -CaIssuers $AiaUrls), $false)))
    }
    $req.CertificateExtensions.Add((New-Object System.Security.Cryptography.X509Certificates.X509BasicConstraintsExtension($true, $false, 0, $true)))
    $gen = [System.Security.Cryptography.X509Certificates.X509SignatureGenerator]::CreateForRSA($SigningKey, [System.Security.Cryptography.RSASignaturePadding]::Pkcs1)
    $serial = New-Object byte[] 16
    (New-Object System.Random).NextBytes($serial)
    $serial[0] = $serial[0] -band 0x7F
    $issued = $req.Create((New-Object System.Security.Cryptography.X509Certificates.X500DistinguishedName($IssuerName)), $gen,
        [DateTimeOffset]::UtcNow.AddDays(-1), [DateTimeOffset]::UtcNow.AddDays($DaysValid), $serial)
    return (New-Object System.Security.Cryptography.X509Certificates.X509Certificate2(, $issued.RawData))
}

function ConvertTo-TestBase64 {
    param([byte[]]$Bytes)
    return [Convert]::ToBase64String($Bytes)
}

function Get-TestLdapRecord {
    <#
    Loads a JSON fixture as an LDAP record (lower-case attribute -> array of values).
    #>
    param([Parameter(Mandatory = $true)][string]$Name)
    $obj = Get-Content -LiteralPath (Join-Path $script:FixturePath $Name) -Raw | ConvertFrom-Json
    $rec = @{}
    foreach ($p in $obj.psobject.Properties) { $rec[$p.Name.ToLowerInvariant()] = @($p.Value) }
    return $rec
}

function New-TestCrl {
    <#
    Builds a signed DER CRL (v2) for an issuer from New-TestCertificate (RSA). HoursValid is the lifetime
    from thisUpdate to nextUpdate; thisUpdate is HoursBefore hours ago.
    #>
    param(
        [Parameter(Mandatory = $true)]$Issuer,
        [double]$HoursBefore = 24,
        [double]$HoursValid = 240,
        [int]$Number = 1,
        [switch]$Delta,
        [int]$BaseNumber = 1,
        [string[]]$FreshestUrls = @(),
        [switch]$NoNextUpdate,
        [int64]$CAVersion = -1,
        $SigningKey = $null,
        [string]$AuthorityKeyIdHex = '',
        # Hours after thisUpdate at which the CA plans the next CRL (the Microsoft "Next CRL Publish" extension); -1 = no such extension.
        [double]$NextPublishHours = -1,
        # Revoked entries (FIX-5 B2): @{ Serial = '<hex>'; HoursAgo = <revocation time before now>; Reason = <reason code, -1 none> }.
        [object[]]$Revoked = @(),
        # The hash of the signature (NIGHT-5, D83).
        [ValidateSet('SHA256', 'SHA1')][string]$Hash = 'SHA256'
    )
    $inv = [System.Globalization.CultureInfo]::InvariantCulture
    $now = [DateTime]::UtcNow
    $thisUpd = $now.AddHours(-$HoursBefore)
    $next = $thisUpd.AddHours($HoursValid)
    $alg = New-TestDer 0x30 (Join-TestBytes @((New-TestDer 0x06 ([byte[]](0x2A, 0x86, 0x48, 0x86, 0xF7, 0x0D, 0x01, 0x01, $(if ($Hash -eq 'SHA1') { 0x05 } else { 0x0B })))), (New-TestDer 0x05)))
    $exts = @()
    $exts += , (New-TestDer 0x30 (Join-TestBytes @((New-TestDer 0x06 ([byte[]](0x55, 0x1D, 0x14))), (New-TestDer 0x04 (ConvertTo-TestDerInteger $Number)))))
    if ($Delta) {
        $exts += , (New-TestDer 0x30 (Join-TestBytes @((New-TestDer 0x06 ([byte[]](0x55, 0x1D, 0x1B))), (New-TestDer 0x01 ([byte[]](0xFF))), (New-TestDer 0x04 (ConvertTo-TestDerInteger $BaseNumber)))))
    }
    if ($FreshestUrls.Count -gt 0) {
        $exts += , (New-TestDer 0x30 (Join-TestBytes @((New-TestDer 0x06 ([byte[]](0x55, 0x1D, 0x2E))), (New-TestDer 0x04 (New-TestCdpExtensionValue -Urls $FreshestUrls)))))
    }
    if ($CAVersion -ge 0) {
        $exts += , (New-TestDer 0x30 (Join-TestBytes @((New-TestDer 0x06 ([byte[]](0x2B, 0x06, 0x01, 0x04, 0x01, 0x82, 0x37, 0x15, 0x01))), (New-TestDer 0x04 (ConvertTo-TestDerInteger $CAVersion)))))
    }
    if ($NextPublishHours -ge 0) {
        $npTime = New-TestDer 0x17 ([System.Text.Encoding]::ASCII.GetBytes($thisUpd.AddHours($NextPublishHours).ToString('yyMMddHHmmss', $inv) + 'Z'))
        $exts += , (New-TestDer 0x30 (Join-TestBytes @((New-TestDer 0x06 ([byte[]](0x2B, 0x06, 0x01, 0x04, 0x01, 0x82, 0x37, 0x15, 0x04))), (New-TestDer 0x04 $npTime))))
    }
    if ($AuthorityKeyIdHex) {
        $akiBytes = New-Object byte[] ($AuthorityKeyIdHex.Length / 2)
        for ($i = 0; $i -lt $akiBytes.Length; $i++) { $akiBytes[$i] = [Convert]::ToByte($AuthorityKeyIdHex.Substring($i * 2, 2), 16) }
        $akiVal = New-TestDer 0x30 (New-TestDer 0x80 $akiBytes)
        $exts += , (New-TestDer 0x30 (Join-TestBytes @((New-TestDer 0x06 ([byte[]](0x55, 0x1D, 0x23))), (New-TestDer 0x04 $akiVal))))
    }
    $parts = @()
    $parts += , (New-TestDer 0x02 ([byte[]](0x01)))
    $parts += , $alg
    $parts += , ([byte[]]$Issuer.Public.SubjectName.RawData)
    $parts += , (New-TestDer 0x17 ([System.Text.Encoding]::ASCII.GetBytes($thisUpd.ToString('yyMMddHHmmss', $inv) + 'Z')))
    if (-not $NoNextUpdate) { $parts += , (New-TestDer 0x17 ([System.Text.Encoding]::ASCII.GetBytes($next.ToString('yyMMddHHmmss', $inv) + 'Z'))) }
    if ($Revoked.Count -gt 0) {
        $entries = @()
        foreach ($r in $Revoked) {
            $h = [string]$r.Serial; if ($h.Length % 2) { $h = '0' + $h }
            $sb = [byte[]]@(for ($i = 0; $i -lt $h.Length; $i += 2) { [Convert]::ToByte($h.Substring($i, 2), 16) })
            if ($sb[0] -ge 0x80) { $sb = [byte[]](@([byte]0) + $sb) }
            $e = @((New-TestDer 0x02 $sb), (New-TestDer 0x17 ([System.Text.Encoding]::ASCII.GetBytes($now.AddHours(-[double]$r.HoursAgo).ToString('yyMMddHHmmss', $inv) + 'Z'))))
            if ($null -ne $r.Reason -and [int]$r.Reason -ge 0) {
                $re = New-TestDer 0x30 (Join-TestBytes @((New-TestDer 0x06 ([byte[]](0x55, 0x1D, 0x15))), (New-TestDer 0x04 (New-TestDer 0x0A ([byte[]]@([byte][int]$r.Reason))))))
                $e += , (New-TestDer 0x30 $re)
            }
            $entries += , (New-TestDer 0x30 (Join-TestBytes $e))
        }
        $parts += , (New-TestDer 0x30 (Join-TestBytes $entries))
    }
    $parts += , (New-TestDer 0xA0 (New-TestDer 0x30 (Join-TestBytes $exts)))
    $tbs = New-TestDer 0x30 (Join-TestBytes $parts)
    $key = $SigningKey
    if ($null -eq $key) { $key = $Issuer.Key }
    $sig = $key.SignData($tbs, [System.Security.Cryptography.HashAlgorithmName]::$Hash, [System.Security.Cryptography.RSASignaturePadding]::Pkcs1)
    $bits = New-TestDer 0x03 (Join-TestBytes @(([byte[]](0x00)), $sig))
    return , (New-TestDer 0x30 (Join-TestBytes @($tbs, $alg, $bits)))
}

function Start-TestHttpServer {
    <#
    Minimal HTTP/1.1 server on 127.0.0.1 (random port) in a background runspace, for probe tests only.
    Routes: path -> @{ Status; Body = [byte[]]; Headers = @{} }. Requests are logged with their headers. With DripMs = n the body goes out one
    byte every n milliseconds, for as long as the client listens.
    #>
    param([hashtable]$Routes)
    $listener = New-Object System.Net.Sockets.TcpListener([System.Net.IPAddress]::Loopback, 0)
    $listener.Start()
    $log = [System.Collections.ArrayList]::Synchronized((New-Object System.Collections.ArrayList))
    $ps = [System.Management.Automation.PowerShell]::Create()
    [void]$ps.AddScript({
        param($listener, $routes, $log)
        while ($true) {
            # Memory (2026-11-29): once the listener is stopped every Accept throws at once; without this break the loop spun for the rest
            # of the test process, adding an error record per turn (about 25 MB/s): 11.7 GB over a full suite in one process.
            try { $client = $listener.AcceptTcpClient() } catch { break }
            try {
                $stream = $client.GetStream()
                $reader = New-Object System.IO.StreamReader($stream, [System.Text.Encoding]::ASCII, $false, 4096, $true)
                $line = $reader.ReadLine()
                if (-not $line) { continue }   # a bare TCP connect (port probe) sends no request
                $headers = @()
                while ($true) { $h = $reader.ReadLine(); if ($null -eq $h -or $h -eq '') { break }; $headers += $h }
                $path = ($line -split ' ')[1]
                [void]$log.Add([pscustomobject]@{ Method = ($line -split " ")[0]; Path = $path; Headers = $headers })
                $route = $routes[$path]
                if ($null -eq $route) { $route = @{ Status = 404; Body = [System.Text.Encoding]::ASCII.GetBytes('not found'); Headers = @{} } }
                $body = [byte[]]$route.Body
                $hdr = "HTTP/1.1 {0} Test`r`nContent-Length: {1}`r`nConnection: close`r`n" -f $route.Status, $body.Length
                if ($route.Headers) { foreach ($k in $route.Headers.Keys) { $hdr += ("{0}: {1}`r`n" -f $k, $route.Headers[$k]) } }
                $hdr += "`r`n"
                $hb = [System.Text.Encoding]::ASCII.GetBytes($hdr)
                $stream.Write($hb, 0, $hb.Length)
                if ($route.DripMs) { foreach ($one in $body) { $stream.WriteByte($one); $stream.Flush(); Start-Sleep -Milliseconds ([int]$route.DripMs) } }
                elseif ($body.Length -gt 0) { $stream.Write($body, 0, $body.Length) }
                $stream.Flush()
            }
            catch { }
            finally { $client.Close() }
        }
    }).AddArgument($listener).AddArgument($Routes).AddArgument($log)
    $handle = $ps.BeginInvoke()
    $port = $listener.LocalEndpoint.Port
    return [pscustomobject]@{ Listener = $listener; PowerShell = $ps; Handle = $handle; Port = $port; Base = ('http://127.0.0.1:{0}' -f $port); Log = $log }
}

function Stop-TestHttpServer {
    param($Server)
    try { $Server.Listener.Stop() } catch { }
    Stop-TestBackgroundPowerShell -PowerShell $Server.PowerShell -Handle $Server.Handle
}

function Stop-TestBackgroundPowerShell {
    # Ends a background PowerShell (a loopback server's loop) for good: waits up to two seconds for it to finish after its listener was
    # stopped, stops it otherwise, and disposes it, so nothing of it outlives the test.
    param($PowerShell, $Handle)
    if ($null -eq $PowerShell) { return }
    try { if ($null -eq $Handle -or -not $Handle.AsyncWaitHandle.WaitOne(2000)) { $PowerShell.Stop() } } catch { $null = $_ }
    try { $PowerShell.Dispose() } catch { $null = $_ }
}

function New-TestSecurityDescriptor {
    <#
    Builds a binary security descriptor like the one on an AD object. Each ACE is a hashtable:
    Sid, Type (Allow or Deny), Mask (int), ObjectType (GUID text, optional), Flags (AceFlags value, optional).
    #>
    param([string]$OwnerSid = "S-1-5-21-1111-2222-3333-512", [object[]]$Aces = @())
    $acl = New-Object System.Security.AccessControl.RawAcl(2, [math]::Max(1, $Aces.Count))
    $i = 0
    foreach ($a in $Aces) {
        $sid = New-Object System.Security.Principal.SecurityIdentifier($a.Sid)
        $flags = [System.Security.AccessControl.AceFlags]::None
        if ($a.Flags) { $flags = [System.Security.AccessControl.AceFlags][int]$a.Flags }
        $qual = [System.Security.AccessControl.AceQualifier]::AccessAllowed
        if ($a.Type -eq "Deny") { $qual = [System.Security.AccessControl.AceQualifier]::AccessDenied }
        if ($a.ObjectType) {
            $ace = New-Object System.Security.AccessControl.ObjectAce($flags, $qual, [int]$a.Mask, $sid,
                [System.Security.AccessControl.ObjectAceFlags]::ObjectAceTypePresent, [guid]$a.ObjectType, [guid]::Empty, $false, $null)
        }
        else {
            $ace = New-Object System.Security.AccessControl.CommonAce($flags, $qual, [int]$a.Mask, $sid, $false, $null)
        }
        $acl.InsertAce($i, $ace)
        $i++
    }
    $owner = New-Object System.Security.Principal.SecurityIdentifier($OwnerSid)
    $sd = New-Object System.Security.AccessControl.RawSecurityDescriptor([System.Security.AccessControl.ControlFlags]::DiscretionaryAclPresent, $owner, $null, $null, $acl)
    $bytes = New-Object byte[] $sd.BinaryLength
    $sd.GetBinaryForm($bytes, 0)
    return , $bytes
}

function Remove-TestCertificateKey {
    <#
    Deletes the persisted private key of a test certificate that was loaded with PersistKeySet (a key in this user's key store). Safe to
    call for any certificate, more than once, and for a certificate without a key. A test that creates such a key calls this in a
    finally block (or registers the certificate the moment it exists and calls this for every one in AfterAll), so a failure part-way
    cannot leave a key behind. tests/zzz-KeyStoreLeftovers.Tests.ps1 checks that no key remains after the suite.
    #>
    param($Certificate)
    if ($null -eq $Certificate) { return }
    $rsa = $null
    try { $rsa = [System.Security.Cryptography.X509Certificates.RSACertificateExtensions]::GetRSAPrivateKey($Certificate) } catch { $rsa = $null }
    if ($null -eq $rsa) { return }
    try {
        if ($rsa -is [System.Security.Cryptography.RSACng]) { $rsa.Key.Delete() }
        elseif ($rsa -is [System.Security.Cryptography.RSACryptoServiceProvider]) { $rsa.PersistKeyInCsp = $false; $rsa.Clear() }
    }
    catch { }
    try { $rsa.Dispose() } catch { }
}

function Get-TestKeyStoreSnapshot {
    <#
    The names of the private-key containers in this user's key store (CNG and CryptoAPI files) and the thumbprints of the certificates in
    CurrentUser\My, as sorted text lines. Names only: no key material is read.
    #>
    $lines = New-Object System.Collections.ArrayList
    $roots = @(
        @{ Tag = 'cng'; Path = (Join-Path $env:APPDATA 'Microsoft\Crypto\Keys') }
        @{ Tag = 'capi'; Path = (Join-Path $env:APPDATA 'Microsoft\Crypto\RSA') }
    )
    foreach ($r in $roots) {
        if (-not (Test-Path -LiteralPath $r.Path)) { continue }
        foreach ($f in @(Get-ChildItem -LiteralPath $r.Path -Recurse -File -ErrorAction SilentlyContinue)) { [void]$lines.Add(('{0}:{1}' -f $r.Tag, $f.FullName.Substring($r.Path.Length))) }
    }
    foreach ($c in @(Get-ChildItem -LiteralPath 'Cert:\CurrentUser\My' -ErrorAction SilentlyContinue)) { [void]$lines.Add(('cert:{0}' -f $c.Thumbprint)) }
    return @($lines | Sort-Object)
}

# Audit 4 L-4: wall-clock budgets are relative to how fast this machine is at the moment the tests run. A fixed CPU workload is timed three
# times; its median against the reference (132 ms on the idle dev VM, 2026-11-29) scales every budget, never below 1 and at most 4.
# MSPKI_PERF_FACTOR multiplies it further for a known slow runner. Timed tests carry the tag Perf (Invoke-Pester -TagFilter Perf runs them
# in a pass of their own; -ExcludeTagFilter Perf leaves them out).
function Get-TestPerfScale {
    if ($null -ne $script:TestPerfScale) { return $script:TestPerfScale }
    $samples = foreach ($i in 1..3) {
        $sw = [System.Diagnostics.Stopwatch]::StartNew(); $x = 0
        for ($j = 0; $j -lt 200000; $j++) { $x += $j % 7 }
        $sw.Elapsed.TotalMilliseconds
    }
    $median = @($samples | Sort-Object)[1]
    $s = [math]::Min(4.0, [math]::Max(1.0, $median / 132.0))
    $f = 0.0
    if ($env:MSPKI_PERF_FACTOR -and [double]::TryParse($env:MSPKI_PERF_FACTOR, [System.Globalization.NumberStyles]::Float, [System.Globalization.CultureInfo]::InvariantCulture, [ref]$f) -and $f -gt 0) { $s = $s * $f }
    $script:TestPerfScale = $s
    return $s
}

function Get-TestPerfBudget {
    # A time budget (in the unit given) scaled by Get-TestPerfScale.
    param([Parameter(Mandatory = $true)][double]$Budget)
    return ($Budget * (Get-TestPerfScale))
}

. (Join-Path $PSScriptRoot 'TestTiming.ps1')   # FIX-14: Get-TestMedian, Measure-TestMedianOfFive

function Measure-TestMedian {
    # Runs the script block three times and returns the median of the numbers it returns (a time in ms or s).
    param([Parameter(Mandatory = $true)][scriptblock]$Script)
    $v = @(foreach ($i in 1..3) { [double](& $Script) })
    return (@($v | Sort-Object)[1])
}

# RECOVER-1 (2026-12-02): no test may show a modal dialog on the real desktop or hand a file to the shell (a browser or Explorer window
# that outlives the suite). The GUI's one seam for both (Assert-MspkiGuiNoTestDialog in src\Gui\GuiApp.ps1) reads this AppDomain slot:
# while it holds a list, a message box, the open-file dialog and "open in the shell" are refused, recorded here, and the caller fails.
# It is set for the whole test process the first time this file is dot-sourced; tests\zzz-NoLeftovers.Tests.ps1 fails if anything was
# recorded. Window scripts that do not finish in time are recorded in the second slot.
if ($null -eq [System.AppDomain]::CurrentDomain.GetData('MspkiTestDialogGuard')) {
    [System.AppDomain]::CurrentDomain.SetData('MspkiTestDialogGuard', [System.Collections.ArrayList]::Synchronized((New-Object System.Collections.ArrayList)))
}
if ($null -eq [System.AppDomain]::CurrentDomain.GetData('MspkiTestWindowTimeouts')) {
    [System.AppDomain]::CurrentDomain.SetData('MspkiTestWindowTimeouts', [System.Collections.ArrayList]::Synchronized((New-Object System.Collections.ArrayList)))
}

function Invoke-TestStaWindow {
    # Window tests (RECOVER-1): runs a prepared STA PowerShell (its runspace must use ReuseThread) with a time limit instead of an
    # unbounded Invoke(). Before the script starts, the runspace's own thread hands back its WPF dispatcher and a close action made on
    # that thread. If the script has not finished in time (a nested message loop, a wait that never ends), the close action runs on the
    # window thread: every WPF window of that thread is closed and its dispatcher shut down, which ends ShowDialog and any nested loop;
    # then the pipeline is stopped. The timeout is recorded for tests\zzz-NoLeftovers.Tests.ps1 and the test fails with a clear message.
    # The caller still runs Close-TestStaRunspace in its finally block.
    param([Parameter(Mandatory = $true)]$PowerShell, [ValidateRange(1, 3600)][int]$TimeoutSeconds = 900)
    $pre = [System.Management.Automation.PowerShell]::Create()
    $pre.Runspace = $PowerShell.Runspace
    [void]$pre.AddScript({
            Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
            $close = [System.Action] {
                foreach ($s in @([System.Windows.PresentationSource]::CurrentSources)) {
                    try { if ($s.RootVisual -is [System.Windows.Window]) { $s.RootVisual.Close() } } catch { $null = $_ }
                }
                try { [System.Windows.Threading.Dispatcher]::CurrentDispatcher.InvokeShutdown() } catch { $null = $_ }
            }
            [pscustomobject]@{ Dispatcher = [System.Windows.Threading.Dispatcher]::CurrentDispatcher; Close = $close }
        }.ToString())
    try { $ctl = @($pre.Invoke())[0] } finally { $pre.Dispose() }
    $handle = $PowerShell.BeginInvoke()
    if ($handle.AsyncWaitHandle.WaitOne($TimeoutSeconds * 1000)) { return $PowerShell.EndInvoke($handle) }
    $closed = $false
    try { [void]$ctl.Dispatcher.BeginInvoke($ctl.Close); $closed = $handle.AsyncWaitHandle.WaitOne(20000) } catch { $null = $_ }
    if (-not $closed) { try { [void]$PowerShell.BeginStop($null, $null); $closed = $handle.AsyncWaitHandle.WaitOne(10000) } catch { $null = $_ } }
    $what = 'a window script did not finish within {0} s; its windows were closed and the script {1}' -f $TimeoutSeconds, $(if ($closed) { 'ended' } else { 'is STILL RUNNING' })
    [void][System.AppDomain]::CurrentDomain.GetData('MspkiTestWindowTimeouts').Add($what)
    throw ('Invoke-TestStaWindow: ' + $what)
}

function Test-TestLeftoverTitle {
    # True when a window title is that of a page the product or a test opens: the report ("MSPKI Health Check - <forest>"), the summary, the
    # demo site. Titles BEGIN with it; a browser only adds text after it. The project's web pages, a mail or a note that name the product
    # somewhere are the owner's own windows (REL-2D, C3B-02).
    param([AllowEmptyString()][string]$Title)
    return ($Title -match ('^(?i)(PKI health summary(:| |$)|MSPKI Health Check( (-|and|' + [char]0xB7 + ' interactive demo)( |$)|$))'))
}

function Get-TestLeftover {
    # RECOVER-1: what the suite, a test or a session harness left on this desktop. Read only. Returns one object per leftover:
    #  - Process: a powershell.exe/pwsh.exe whose command line runs this repository's tests, entry scripts or developer tools, or Pester,
    #    or that is a child of -OwnerProcessId (the test process asking); the asking process and its ancestors are never listed.
    #  - Window: a top-level window of such a process; a dialog or WPF window of any PowerShell process; or any window whose title is that of
    #    a product page (a report, an executive summary, the demo site; Test-TestLeftoverTitle), e.g. a browser window a test opened.
    # Windows are read with UI Automation (in-box UIAutomationClient), processes with CIM. Nothing is changed.
    param([int]$OwnerProcessId = $PID, [int[]]$IgnoreProcessId = @(), [string]$RepoRoot = (Split-Path -Parent $PSScriptRoot))
    $found = New-Object System.Collections.ArrayList
    $all = @(Get-CimInstance -ClassName Win32_Process -ErrorAction SilentlyContinue)
    $byId = @{}; foreach ($p in $all) { $byId[[int]$p.ProcessId] = $p }
    $ignore = New-Object System.Collections.ArrayList; foreach ($i in $IgnoreProcessId) { [void]$ignore.Add([int]$i) }
    $id = $PID; $n = 0
    while ($byId.ContainsKey($id) -and $n -lt 30) { [void]$ignore.Add($id); $id = [int]$byId[$id].ParentProcessId; $n++ }
    $repoRx = [regex]::Escape($RepoRoot.TrimEnd('\'))
    $runRx = '(?i)' + $repoRx + '\\(tests|tools\\dev|demo)\\|Start-MspkiHealthCheckGui\.ps1|Invoke-MspkiHealthCheck\.ps1|Invoke-Pester|\\std-run\\Run-StdUser\.ps1'
    $procIds = @{}
    foreach ($p in $all) {
        $pid2 = [int]$p.ProcessId
        if ($ignore -contains $pid2) { continue }
        $isPs = @('powershell.exe', 'pwsh.exe') -contains [string]$p.Name
        $why = ''
        if ($isPs -and ([string]$p.CommandLine) -match $runRx) { $why = 'runs a test, product or harness script' }
        elseif ([int]$p.ParentProcessId -eq $OwnerProcessId -and @('conhost.exe') -notcontains [string]$p.Name) { $why = 'child of the test process' }
        if ($why) {
            $procIds[$pid2] = $true
            $cl = [string]$p.CommandLine; if ($cl.Length -gt 160) { $cl = $cl.Substring(0, 160) + '...' }
            [void]$found.Add([pscustomobject]@{ Kind = 'Process'; ProcessId = $pid2; Process = [string]$p.Name; Title = ''; What = ('{0} ({1}): {2}' -f $why, $p.Name, $cl); Element = $null })
        }
    }
    try {
        Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes
        $root = [System.Windows.Automation.AutomationElement]::RootElement
        $kids = $root.FindAll([System.Windows.Automation.TreeScope]::Children, [System.Windows.Automation.Condition]::TrueCondition)
        foreach ($k in $kids) {
            try { $c = $k.Current } catch { continue }
            $wp = [int]$c.ProcessId
            if ($ignore -contains $wp -and -not $procIds.ContainsKey($wp)) { continue }
            $pname = ''; if ($byId.ContainsKey($wp)) { $pname = [string]$byId[$wp].Name }
            $isPs = @('powershell.exe', 'pwsh.exe') -contains $pname
            $title = [string]$c.Name
            $why = ''
            if ($procIds.ContainsKey($wp)) { $why = 'window of a leftover process' }
            elseif ($isPs -and ($c.ClassName -eq '#32770' -or ($c.ClassName -eq 'Window' -and $title))) { $why = 'dialog or WPF window of a PowerShell process' }
            elseif (Test-TestLeftoverTitle -Title $title) { $why = 'window shows product content (product window, report, summary or demo site)' }
            if ($why) { [void]$found.Add([pscustomobject]@{ Kind = 'Window'; ProcessId = $wp; Process = $pname; Title = $title; What = ('{0}: [{1}] class {2}, {3} pid {4}' -f $why, $title, $c.ClassName, $pname, $wp); Element = $k }) }
        }
    }
    catch { [void]$found.Add([pscustomobject]@{ Kind = 'Unknown'; ProcessId = 0; Process = ''; Title = ''; What = ('windows could not be read: ' + $_.Exception.Message); Element = $null }) }
    # One by one (not wrapped): @(Get-TestLeftover).Count is the number of leftovers, 0 when clean.
    return $found.ToArray()
}

function Close-TestLeftover {
    # RECOVER-1: closes what Get-TestLeftover found that belongs to tests or the product: windows of PowerShell processes are asked to
    # close (UI Automation WindowPattern, like the title-bar X), then leftover test processes are stopped (their windows go with them).
    # Windows of other programs (a browser showing a report) are never touched here: they are reported for the owner to close by hand.
    param([Parameter(Mandatory = $true)][AllowEmptyCollection()][object[]]$Leftover)
    $done = New-Object System.Collections.ArrayList
    foreach ($l in @($Leftover | Where-Object { $_.Kind -eq 'Window' -and @('powershell.exe', 'pwsh.exe') -contains $_.Process })) {
        try { $l.Element.GetCurrentPattern([System.Windows.Automation.WindowPattern]::Pattern).Close(); [void]$done.Add('closed window: ' + $l.What) } catch { $null = $_ }
    }
    foreach ($l in @($Leftover | Where-Object { $_.Kind -eq 'Process' })) {
        try { $p = Get-Process -Id $l.ProcessId -ErrorAction Stop; if (-not $p.WaitForExit(3000)) { Stop-Process -Id $l.ProcessId -Force -ErrorAction Stop }; [void]$done.Add('ended process: ' + $l.What) } catch { $null = $_ }
    }
    return $done.ToArray()
}

function Close-TestStaRunspace {
    # Window tests: closes every WPF window the STA runspace opened and shuts its dispatcher down, on the runspace's own thread, before
    # the runspace is disposed. Without it each window test left its window, timers, workers and loaded results alive in the test
    # process (memory check 2026-11-29: about 24 MB and 4 threads kept per window test file; 11.6 GB over a full suite in one process).
    param([Parameter(Mandatory = $true)]$PowerShell)
    try {
        $PowerShell.Commands.Clear()
        $PowerShell.Streams.ClearStreams()
        [void]$PowerShell.AddScript({
                $closed = 0
                try {
                    foreach ($s in @([System.Windows.PresentationSource]::CurrentSources)) {
                        try { if ($s.RootVisual -is [System.Windows.Window] -and $s.CheckAccess()) { $s.RootVisual.Close(); $closed++ } } catch { $null = $_ }
                    }
                }
                catch { $null = $_ }
                try { [System.Windows.Threading.Dispatcher]::CurrentDispatcher.InvokeShutdown() } catch { $null = $_ }
                $closed
            }.ToString())
        return @($PowerShell.Invoke())[0]
    }
    catch { return $null }
}

function New-TestOcspBasicResponse {
    # FIX-6 (A6B-28): a BasicOCSPResponse around ResponseData (DER), signed with the in-memory test key of Signer (sha256RSA), carrying the
    # certificates in Include. -Unsigned writes arbitrary signature bytes; -SignatureOid writes another algorithm with arbitrary bytes.
    param([Parameter(Mandatory = $true)][byte[]]$ResponseData, $Signer = $null, [object[]]$Include = @(), [switch]$Unsigned, [string]$SignatureOidDer = '')
    $sigAlg = [byte[]](0x30, 0x0D, 0x06, 0x09, 0x2A, 0x86, 0x48, 0x86, 0xF7, 0x0D, 0x01, 0x01, 0x0B, 0x05, 0x00)
    $sig = [byte[]](1..16)
    if ($SignatureOidDer) { $sigAlg = [byte[]]@(for ($i = 0; $i -lt $SignatureOidDer.Length; $i += 2) { [Convert]::ToByte($SignatureOidDer.Substring($i, 2), 16) }) }
    elseif (-not $Unsigned) {
        $rsa = [System.Security.Cryptography.X509Certificates.RSACertificateExtensions]::GetRSAPrivateKey($Signer)
        try { $sig = $rsa.SignData($ResponseData, [System.Security.Cryptography.HashAlgorithmName]::SHA256, [System.Security.Cryptography.RSASignaturePadding]::Pkcs1) } finally { $rsa.Dispose() }
    }
    $parts = @($ResponseData, $sigAlg, (New-TestDer -Tag 0x03 -Content ([byte[]](@(0) + @($sig)))))
    if (@($Include).Count -gt 0) {
        $certs = Join-TestBytes @(@($Include) | ForEach-Object { , ([byte[]]$_.RawData) })
        $parts += , (New-TestDer -Tag 0xA0 -Content (New-TestDer -Tag 0x30 -Content $certs))
    }
    return , (New-TestDer -Tag 0x30 -Content (Join-TestBytes $parts))
}

# LAB-5 step 0: the desktop size, measured the way the GUI tests meet it (WPF device-independent units of the whole virtual desktop:
# Windows limits a window to it). The wide-screen GUI checks size their window to 1920 x 1080 (FIX-8 section 7).
function Get-TestDesktopSize {
    Add-Type -AssemblyName PresentationFramework
    [pscustomobject]@{
        Width  = [int][Math]::Floor([System.Windows.SystemParameters]::VirtualScreenWidth)
        Height = [int][Math]::Floor([System.Windows.SystemParameters]::VirtualScreenHeight)
    }
}

function Test-TestDesktopLargeEnough {
    param([Parameter(Mandatory)][int]$Width, [Parameter(Mandatory)][int]$Height, [int]$MinWidth = 1920, [int]$MinHeight = 1080)
    return ($Width -ge $MinWidth -and $Height -ge $MinHeight)
}

function Test-TestFullSuitePath {
    # A run is the full suite when no path is named, or the only path is the tests folder itself.
    param([string[]]$Path = @(), [Parameter(Mandatory)][string]$TestsFolder)
    $named = @($Path | Where-Object { $_ })
    if ($named.Count -eq 0) { return $true }
    if ($named.Count -ne 1) { return $false }
    $a = [System.IO.Path]::GetFullPath($named[0]).TrimEnd('\')
    $b = [System.IO.Path]::GetFullPath($TestsFolder).TrimEnd('\')
    return [string]::Equals($a, $b, [System.StringComparison]::OrdinalIgnoreCase)
}

function Get-TestGitPlace {
    # The usual places of git on a Windows computer, besides the path: Git for Windows (all users, 32-bit, this user) and a portable
    # copy in a "tools" folder beside the repository. Folders only; nothing is started.
    param([Parameter(Mandatory)][string]$RepoRoot)
    $places = New-Object System.Collections.ArrayList
    foreach ($base in @($env:ProgramFiles, ${env:ProgramFiles(x86)}, $(if ($env:LOCALAPPDATA) { Join-Path $env:LOCALAPPDATA 'Programs' }))) {
        if ($base) { [void]$places.Add((Join-Path $base 'Git\cmd')) }
    }
    $parent = Split-Path -Parent ([System.IO.Path]::GetFullPath($RepoRoot).TrimEnd('\'))
    if ($parent) {
        [void]$places.Add((Join-Path $parent 'tools\PortableGit\cmd'))
        [void]$places.Add((Join-Path $parent 'PortableGit\cmd'))
    }
    return @($places)
}

function Find-TestGit {
    # Looks for git.exe on the search path first, then in the named places. Returns the folder and whether it is already on the path,
    # or nothing. It only looks at files; it starts nothing.
    param([string[]]$Places = @(), [string]$SearchPath = $env:PATH)
    foreach ($dir in @("$SearchPath" -split ';' | Where-Object { $_ })) {
        try { if (Test-Path -LiteralPath (Join-Path $dir.Trim('"') 'git.exe') -PathType Leaf) { return [pscustomobject]@{ Folder = $dir.Trim('"'); OnPath = $true } } } catch { }
    }
    foreach ($dir in @($Places | Where-Object { $_ })) {
        try { if (Test-Path -LiteralPath (Join-Path $dir 'git.exe') -PathType Leaf) { return [pscustomobject]@{ Folder = $dir; OnPath = $false } } } catch { }
    }
    return $null
}

function Assert-TestStandIn {
    # Tests run parts of the repair scripts against stand-ins. This is the gate before every such run: a text goes through only when each
    # command in it is a function of that same text, a program inside the test's own folder, or a command that only reads, writes output or
    # works on files. Anything else (IIS, firewall, services, certutil, the directory ...) would reach the computer the tests run on.
    param([Parameter(Mandatory)][string]$Text, [Parameter(Mandatory)][string]$Folder)
    $errs = $null; $tokens = $null
    $ast = [System.Management.Automation.Language.Parser]::ParseInput($Text, [ref]$tokens, [ref]$errs)
    if (@($errs).Count -gt 0) { throw ('not run: the text has a syntax error: ' + $errs[0].Message) }
    # Types by the code, not by the texts in it: an undo line the script only prints is text here, and goes through this gate when it is run.
    $types = @($ast.FindAll({ param($a) $a -is [System.Management.Automation.Language.TypeExpressionAst] -or $a -is [System.Management.Automation.Language.TypeConstraintAst] }, $true) | ForEach-Object { $_.TypeName.FullName })
    $types += @($ast.FindAll({ param($a) $a -is [System.Management.Automation.Language.CommandAst] -and $a.GetCommandName() -eq 'New-Object' }, $true) | ForEach-Object { $_.Extent.Text -replace '^New-Object\s+(-TypeName\s+)?', '' })
    foreach ($x in $types) { if ($x -match '(?i)^''?(adsi|adsisearcher|wmi\w*|scriptblock)\b|DirectoryServices\.(Directory(Entry|Searcher)|ActiveDirectory\.)|ServiceController|Win32\.Registry|^''?-ComObject|Diagnostics\.Process') { throw ('not run: no stand-in for [' + $x + ']') } }
    $own = @($ast.FindAll({ param($a) $a -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $true) | ForEach-Object { $_.Name })
    $fine = '^(?i)((Write|Format|ConvertTo|ConvertFrom|Measure|Compare)-\w+|(Where|ForEach|Select|Sort|Group|New|Tee)-Object|Out-(Null|String)|(Join|Split|Resolve|Test)-Path|Get-(ChildItem|Content|Date|FileHash|Acl|Command|Member|Culture|Random)|(Copy|Remove|Move)-Item|(Set|Add)-(Content|Member|StrictMode|Variable|Acl)|Start-Sleep|New-TimeSpan|Out-File|whoami(\.exe)?)$'
    foreach ($c in @($ast.FindAll({ param($a) $a -is [System.Management.Automation.Language.CommandAst] }, $true))) {
        $first = $c.CommandElements[0]; $name = $c.GetCommandName()
        if (-not $name -and $first -is [System.Management.Automation.Language.VariableExpressionAst]) {
            # "& $tool": every value the text gives that variable is a script block, a function of the text or a program in the test's folder.
            $v = $first.VariablePath.UserPath
            $values = @($ast.FindAll({ param($a) $a -is [System.Management.Automation.Language.AssignmentStatementAst] -and $a.Left.Extent.Text -eq ('$' + $v) }, $true) | ForEach-Object { $_.Right.Extent.Text.Trim() })
            if ($values.Count -eq 0) { throw ('not run: nothing says what "& ${0}" is' -f $v) }
            foreach ($x in $values) {
                if ($x.StartsWith('{')) { continue }
                $p = $x.Trim("'", '"'); if ($own -contains $p) { continue }
                if ($p.StartsWith($Folder, [System.StringComparison]::OrdinalIgnoreCase)) { continue }
                throw ('not run: no stand-in for "& ${0}" ({1})' -f $v, $x)
            }
            continue
        }
        if (-not $name -and $first -is [System.Management.Automation.Language.ScriptBlockExpressionAst]) { continue }
        if (-not $name) { throw ('not run: cannot tell what this runs: ' + $c.Extent.Text) }
        if ($own -contains $name -or $name -match $fine) { continue }
        if ($name.StartsWith($Folder, [System.StringComparison]::OrdinalIgnoreCase)) { continue }
        throw ('not run: no stand-in for ' + $name)
    }
}
