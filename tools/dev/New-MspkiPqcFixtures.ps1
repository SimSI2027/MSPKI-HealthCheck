<#
.SYNOPSIS
DEVELOPER-ONLY (tools\dev, never shipped, never referenced by the product). Writes the Quantum Readiness test fixtures (PQC-1,
docs/PQC-DESIGN.md section 11) to tests\fixtures\pqc\: public certificates and CRLs only, every name fictional (example.test).

.DESCRIPTION
Windows can create RSA and ECDSA test certificates in memory (the tests do that themselves). It cannot create ML-DSA, SLH-DSA, ML-KEM,
EdDSA or DSA certificates in memory with in-box PowerShell 5.1, so this script uses OpenSSL 3.5 (installed for this user with Git for
Windows; the lab dev-tool rule in CLAUDE.md allows it here). Every private key lives only in this process's memory: OpenSSL writes a
new key to its standard output, and reads a key back through a named pipe served from memory. No key is ever written to disk or to a
key store, and no key is kept after the script ends.

Composite ML-DSA certificates are not made here: OpenSSL 3.5 has no composite support. The tests use the published self-signed
certificates of RFC 10073 Appendix E (copied by Get-MspkiCompositeFixture below from a local copy of the RFC text).

.PARAMETER OpenSsl
Path of openssl.exe (a native Windows build, so that it can open \\.\pipe\ names).

.PARAMETER RfcText
Optional: a local copy of https://www.rfc-editor.org/rfc/rfc10073.txt, to extract two composite test-vector certificates.
#>
[CmdletBinding()]
param(
    [string]$OpenSsl = 'C:\ClaudeCode\tools\PortableGit\ucrt64\bin\openssl.exe',
    [string]$OutDir = (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'tests\fixtures\pqc'),
    [string]$RfcText = ''
)
$ErrorActionPreference = 'Stop'
if (-not (Test-Path -LiteralPath $OpenSsl)) { throw "OpenSSL not found: $OpenSsl" }
$work = Join-Path ([IO.Path]::GetTempPath()) ('mspki-pqc-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
New-Item -ItemType Directory -Force -Path $work | Out-Null
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null

function Invoke-FixtureOpenSsl {
    # Runs openssl with the arguments; '{KEY}' in an argument is replaced by a named pipe that serves KeyPem from memory.
    param([string[]]$Arguments, [string]$KeyPem = '')
    $pipeName = 'mspki-fixture-' + [guid]::NewGuid().ToString('N').Substring(0, 12)
    $args2 = @($Arguments | ForEach-Object { $_.Replace('{KEY}', ('\\.\pipe\' + $pipeName)) })
    $servers = @()
    if ($KeyPem) {
        for ($i = 0; $i -lt 4; $i++) {
            $s = New-Object System.IO.Pipes.NamedPipeServerStream($pipeName, [System.IO.Pipes.PipeDirection]::Out, 4,
                [System.IO.Pipes.PipeTransmissionMode]::Byte, [System.IO.Pipes.PipeOptions]::Asynchronous)
            $servers += [pscustomobject]@{ S = $s; A = $s.BeginWaitForConnection($null, $null); Done = $false }
        }
    }
    $psi = New-Object System.Diagnostics.ProcessStartInfo($OpenSsl)
    $psi.Arguments = ($args2 | ForEach-Object { if ($_ -match '\s') { '"' + $_ + '"' } else { $_ } }) -join ' '
    $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true
    $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true
    $psi.WorkingDirectory = $work
    $p = [System.Diagnostics.Process]::Start($psi)
    $outTask = $p.StandardOutput.ReadToEndAsync(); $errTask = $p.StandardError.ReadToEndAsync()
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    try {
        while (-not $p.HasExited -and $sw.ElapsedMilliseconds -lt 120000) {
            foreach ($x in $servers) {
                if (-not $x.Done -and $x.A.IsCompleted) {
                    $x.Done = $true
                    try {
                        $x.S.EndWaitForConnection($x.A)
                        $b = [Text.Encoding]::ASCII.GetBytes($KeyPem)
                        $x.S.Write($b, 0, $b.Length); $x.S.Flush(); $x.S.WaitForPipeDrain()
                    }
                    catch { }
                    try { $x.S.Disconnect() } catch { }
                }
            }
            Start-Sleep -Milliseconds 20
        }
        if (-not $p.HasExited) { $p.Kill(); throw ('openssl timed out: {0}' -f ($Arguments -join ' ')) }
    }
    finally { foreach ($x in $servers) { $x.S.Dispose() } }
    $out = $outTask.Result; $err = $errTask.Result
    if ($p.ExitCode -ne 0) { throw ('openssl {0} failed: {1}' -f $Arguments[0], $err) }
    return $out
}

function New-FixtureKey {
    # A new private key, as PEM text in memory only.
    param([string]$Algorithm, [string[]]$Options = @())
    $a = @('genpkey', '-algorithm', $Algorithm) + @($Options | ForEach-Object { @('-pkeyopt', $_) })
    return (Invoke-FixtureOpenSsl -Arguments $a)
}

function Write-FixtureText {
    param([string]$Name, [string]$Text)
    [IO.File]::WriteAllText((Join-Path $work $Name), $Text, (New-Object Text.UTF8Encoding($false)))
}

Write-FixtureText 'ext.cnf' @'
[ca]
basicConstraints = critical, CA:TRUE
keyUsage = critical, keyCertSign, cRLSign, digitalSignature
subjectKeyIdentifier = hash
authorityKeyIdentifier = keyid
[leaf]
basicConstraints = critical, CA:FALSE
keyUsage = critical, digitalSignature
subjectKeyIdentifier = hash
authorityKeyIdentifier = keyid
[kem]
basicConstraints = critical, CA:FALSE
keyUsage = critical, keyEncipherment
subjectKeyIdentifier = hash
authorityKeyIdentifier = keyid
'@

function New-FixtureSelfSigned {
    # A self-signed CA certificate (PEM in the work folder) and its key in memory.
    param([string]$Algorithm, [string]$Subject, [string]$File, [string[]]$KeyOptions = @(), [string[]]$Digest = @(), [int]$Days = 7300)
    $key = New-FixtureKey -Algorithm $Algorithm -Options $KeyOptions
    Write-FixtureText 'req.cnf' "[req]`ndistinguished_name = dn`n[dn]`n"
    $a = @('req', '-x509', '-new', '-key', '{KEY}', '-subj', $Subject, '-days', [string]$Days, '-config', 'req.cnf', '-addext', 'basicConstraints=critical,CA:TRUE', '-addext', 'keyUsage=critical,keyCertSign,cRLSign,digitalSignature', '-out', $File) + $Digest
    Invoke-FixtureOpenSsl -Arguments $a -KeyPem $key | Out-Null
    return $key
}

function New-FixtureIssued {
    # A certificate for PublicKeyPem (a public key file in the work folder) signed by the CA (PEM file + key in memory).
    param([string]$PublicKeyFile, [string]$Subject, [string]$CaFile, [string]$CaKey, [string]$File, [string]$Section, [int]$Days = 3650, [string[]]$Digest = @())
    $a = @('x509', '-new', '-subj', $Subject, '-force_pubkey', $PublicKeyFile, '-CA', $CaFile, '-CAkey', '{KEY}', '-days', [string]$Days,
        '-extfile', 'ext.cnf', '-extensions', $Section, '-set_serial', ('0x{0}' -f ([guid]::NewGuid().ToString('N').Substring(0, 16))), '-out', $File) + $Digest
    Invoke-FixtureOpenSsl -Arguments $a -KeyPem $CaKey | Out-Null
}

function Save-FixturePublicKey {
    param([string]$KeyPem, [string]$File)
    $pub = Invoke-FixtureOpenSsl -Arguments @('pkey', '-in', '{KEY}', '-pubout') -KeyPem $KeyPem
    Write-FixtureText $File $pub
}

function New-FixtureCrl {
    # An empty CRL signed by the CA (openssl ca -gencrl with a throw-away database; the key comes from memory).
    param([string]$CaFile, [string]$CaKey, [string]$File, [int]$Days = 3650)
    Write-FixtureText 'index.txt' ''
    Write-FixtureText 'crlnumber' "01`n"
    Write-FixtureText 'ca.cnf' "[ca]`ndefault_ca = d`n[d]`ndatabase = index.txt`ncrlnumber = crlnumber`ndefault_md = default`ndefault_crl_days = $Days`n"
    Invoke-FixtureOpenSsl -Arguments @('ca', '-gencrl', '-config', 'ca.cnf', '-keyfile', '{KEY}', '-cert', $CaFile, '-out', $File) -KeyPem $CaKey | Out-Null
}

function Save-FixtureDer {
    param([string]$PemFile, [string]$Name, [switch]$Crl)
    $kind = $(if ($Crl) { 'crl' } else { 'x509' })
    Invoke-FixtureOpenSsl -Arguments @($kind, '-in', $PemFile, '-outform', 'DER', '-out', (Join-Path $OutDir $Name)) | Out-Null
}

try {
    $dn = { param($cn) '/DC=test/DC=example/CN=' + $cn }
    # ML-DSA (FIPS 204): a two-tier post-quantum hierarchy like the AD CS pilot (ML-DSA-87 root, ML-DSA-65 sub CA), its CRLs, and a leaf.
    $rootKey = New-FixtureSelfSigned -Algorithm 'ML-DSA-87' -Subject (& $dn 'Example-PQC-Root-CA') -File 'pqc-root.pem'
    $subKey = New-FixtureKey -Algorithm 'ML-DSA-65'
    Save-FixturePublicKey -KeyPem $subKey -File 'pqc-sub.pub'
    New-FixtureIssued -PublicKeyFile 'pqc-sub.pub' -Subject (& $dn 'Example-PQC-Sub-CA') -CaFile 'pqc-root.pem' -CaKey $rootKey -File 'pqc-sub.pem' -Section 'ca'
    New-FixtureCrl -CaFile 'pqc-root.pem' -CaKey $rootKey -File 'pqc-root.crl.pem'
    New-FixtureCrl -CaFile 'pqc-sub.pem' -CaKey $subKey -File 'pqc-sub.crl.pem' -Days 7
    $leafKey = New-FixtureKey -Algorithm 'ML-DSA-44'
    Save-FixturePublicKey -KeyPem $leafKey -File 'pqc-leaf.pub'
    $leafKey = $null
    New-FixtureIssued -PublicKeyFile 'pqc-leaf.pub' -Subject (& $dn 'web.example.test') -CaFile 'pqc-sub.pem' -CaKey $subKey -File 'pqc-leaf.pem' -Section 'leaf' -Days 365
    # ML-KEM (FIPS 203): a KEM public key certified by the post-quantum sub CA.
    $kemKey = New-FixtureKey -Algorithm 'ML-KEM-768'
    Save-FixturePublicKey -KeyPem $kemKey -File 'kem.pub'
    $kemKey = $null
    New-FixtureIssued -PublicKeyFile 'kem.pub' -Subject (& $dn 'kem.example.test') -CaFile 'pqc-sub.pem' -CaKey $subKey -File 'kem.pem' -Section 'kem' -Days 365
    Save-FixtureDer 'pqc-root.pem' 'mldsa87-root.cer'
    Save-FixtureDer 'pqc-sub.pem' 'mldsa65-sub.cer'
    Save-FixtureDer 'pqc-leaf.pem' 'mldsa44-leaf.cer'
    Save-FixtureDer 'kem.pem' 'mlkem768-leaf.cer'
    Save-FixtureDer 'pqc-root.crl.pem' 'mldsa87-root.crl' -Crl
    Save-FixtureDer 'pqc-sub.crl.pem' 'mldsa65-sub.crl' -Crl

    # A mixed chain (design section 5): an ML-DSA-65 CA certificate signed by an RSA root, so its weakest link is the RSA signature.
    $rsaKey = New-FixtureSelfSigned -Algorithm 'RSA' -KeyOptions @('rsa_keygen_bits:3072') -Subject (& $dn 'Example-Classic-Root-CA') -File 'rsa-root.pem' -Digest @('-sha256')
    New-FixtureIssued -PublicKeyFile 'pqc-sub.pub' -Subject (& $dn 'Example-Mixed-Sub-CA') -CaFile 'rsa-root.pem' -CaKey $rsaKey -File 'mixed-sub.pem' -Section 'ca' -Digest @('-sha256')
    Save-FixtureDer 'rsa-root.pem' 'rsa3072-root.cer'
    Save-FixtureDer 'mixed-sub.pem' 'mldsa65-sub-under-rsa.cer'
    $rsaKey = $null; $rootKey = $null; $subKey = $null

    # SLH-DSA (FIPS 205): three of the twelve parameter sets (both hash families, all three levels); the table holds all twelve.
    foreach ($s in @('SLH-DSA-SHA2-128s', 'SLH-DSA-SHAKE-192s', 'SLH-DSA-SHA2-256s')) {
        $k = New-FixtureSelfSigned -Algorithm $s -Subject (& $dn ('Example-' + $s + '-Root')) -File 'slh.pem'
        $k = $null
        Save-FixtureDer 'slh.pem' (($s.ToLowerInvariant()) + '-root.cer')
    }
    # EdDSA (RFC 8410) and DSA (FIPS 186-4): quantum-vulnerable families Windows does not use for AD CS.
    foreach ($e in @('ED25519', 'ED448')) {
        $k = New-FixtureSelfSigned -Algorithm $e -Subject (& $dn ('Example-' + $e + '-Root')) -File 'ed.pem'
        $k = $null
        Save-FixtureDer 'ed.pem' (($e.ToLowerInvariant()) + '-root.cer')
    }
    $params = Invoke-FixtureOpenSsl -Arguments @('genpkey', '-genparam', '-algorithm', 'DSA', '-pkeyopt', 'dsa_paramgen_bits:2048')
    Write-FixtureText 'dsa.params' $params
    $dsaKey = Invoke-FixtureOpenSsl -Arguments @('genpkey', '-paramfile', 'dsa.params')
    Write-FixtureText 'req.cnf' "[req]`ndistinguished_name = dn`n[dn]`n"
    Invoke-FixtureOpenSsl -Arguments @('req', '-x509', '-new', '-key', '{KEY}', '-subj', (& $dn 'Example-DSA-Root'), '-days', '7300', '-config', 'req.cnf', '-addext', 'basicConstraints=critical,CA:TRUE', '-sha256', '-out', 'dsa.pem') -KeyPem $dsaKey | Out-Null
    $dsaKey = $null
    Save-FixtureDer 'dsa.pem' 'dsa2048-root.cer'

    # Composite ML-DSA (RFC 10073): the published self-signed certificates of Appendix E, when a local copy of the RFC text is given.
    if ($RfcText -and (Test-Path -LiteralPath $RfcText)) {
        $t = [IO.File]::ReadAllText($RfcText)
        foreach ($id in @('id-MLDSA65-ECDSA-P256-SHA512', 'id-MLDSA44-RSA2048-PSS-SHA256')) {
            $m = [regex]::Match($t, '"tcId":\s*"' + [regex]::Escape($id) + '"[\s\S]*?"x5c":\s*"(?<b>[A-Za-z0-9+/=\s]+?)"')
            if (-not $m.Success) { Write-Warning "$id not found in the RFC text"; continue }
            $b64 = ($m.Groups['b'].Value -replace '\s', '')
            Write-FixtureText 'composite.pem' ("-----BEGIN CERTIFICATE-----`n" + (($b64 -split '(.{64})' | Where-Object { $_ }) -join "`n") + "`n-----END CERTIFICATE-----`n")
            Save-FixtureDer 'composite.pem' (($id -replace '^id-', '').ToLowerInvariant() + '-rfc10073.cer')
        }
    }
}
finally {
    Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
}
Get-ChildItem -LiteralPath $OutDir | Select-Object Name, Length
