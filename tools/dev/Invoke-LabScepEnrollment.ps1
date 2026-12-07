<#
.SYNOPSIS
Developer-only lab tool (LAB-5): one SCEP enrolment through an NDES server with the in-box Windows SCEP client, and its clean-up.

.DESCRIPTION
NEVER SHIPPED AND NEVER USED BY THE PRODUCT (tools\dev, CLAUDE.md). It proves in a lab that NDES really issues a certificate, so the
product's NDES checks can be compared with a real enrolment. In-box only: the X509Enrollment COM objects of Windows
(CX509CertificateRequestPkcs10 builds the key and the request; CX509SCEPEnrollmentHelper sends GetCACaps, GetCACert and the PKI
operation and installs the answer). Nothing else is installed, compiled or downloaded.

Enrol: the key is created in the current user's Software Key Storage Provider (not exportable) and the issued certificate lands in
Cert:\CurrentUser\My. The challenge password is a one-time secret: pass it as a SecureString; it is never printed or written.
The SCEP address is given in full by the caller (this tool names no SCEP path itself).

Remove: deletes the certificate with the given thumbprint from Cert:\CurrentUser\My together with its key, and any request object
the enrolment left in Cert:\CurrentUser\REQUEST. The CA keeps its record of the issued certificate.

.EXAMPLE
$pw = Read-Host -AsSecureString 'Challenge password'
.\tools\dev\Invoke-LabScepEnrollment.ps1 -ScepUrl 'http://ndes01.corp.example.test/<SCEP path>' -CaThumbprint <issuing CA thumbprint> -ChallengePassword $pw

.EXAMPLE
.\tools\dev\Invoke-LabScepEnrollment.ps1 -RemoveThumbprint <thumbprint printed by the enrolment>
#>
[CmdletBinding(DefaultParameterSetName = 'Enroll')]
param(
    [Parameter(Mandatory = $true, ParameterSetName = 'Enroll')][string]$ScepUrl,
    [Parameter(Mandatory = $true, ParameterSetName = 'Enroll')][ValidatePattern('^[0-9A-Fa-f]{40}$')][string]$CaThumbprint,
    [Parameter(Mandatory = $true, ParameterSetName = 'Enroll')][System.Security.SecureString]$ChallengePassword,
    [Parameter(ParameterSetName = 'Enroll')][Parameter(ParameterSetName = 'Remove')][string]$Subject = 'CN=LAB-SCEP-TEST01',
    [Parameter(ParameterSetName = 'Enroll')][ValidateSet(2048, 3072, 4096)][int]$KeyLength = 2048,
    [Parameter(Mandatory = $true, ParameterSetName = 'Remove')][ValidatePattern('^[0-9A-Fa-f]{40}$')][string]$RemoveThumbprint
)
$ErrorActionPreference = 'Stop'

if ($PSCmdlet.ParameterSetName -eq 'Remove') {
    $path = 'Cert:\CurrentUser\My\' + $RemoveThumbprint.ToUpperInvariant()
    if (Test-Path -LiteralPath $path) {
        Remove-Item -LiteralPath $path -DeleteKey
        Write-Output ('Removed the certificate {0} and its key from Cert:\CurrentUser\My.' -f $RemoveThumbprint)
    }
    else { Write-Output ('No certificate {0} in Cert:\CurrentUser\My: nothing to remove.' -f $RemoveThumbprint) }
    $left = @(Get-ChildItem Cert:\CurrentUser\REQUEST -ErrorAction SilentlyContinue | Where-Object { $_.Subject -eq $Subject })
    foreach ($r in $left) { Remove-Item -LiteralPath ('Cert:\CurrentUser\REQUEST\' + $r.Thumbprint) -DeleteKey; Write-Output ('Removed the request object {0} (subject {1}).' -f $r.Thumbprint, $r.Subject) }
    Write-Output ('Check: {0} in My: {1}; request objects for {2}: {3}' -f $RemoveThumbprint, (Test-Path -LiteralPath $path), $Subject, @(Get-ChildItem Cert:\CurrentUser\REQUEST -ErrorAction SilentlyContinue | Where-Object { $_.Subject -eq $Subject }).Count)
    return
}

$u = $null
if (-not [System.Uri]::TryCreate($ScepUrl, [System.UriKind]::Absolute, [ref]$u) -or $u.Scheme -notin @('http', 'https') -or $u.UserInfo) { throw 'ScepUrl must be an http or https address without a user name or password.' }

# The request: a new key in the user's Software KSP (2048 bits or more, not exportable), SHA-256, the subject and the challenge.
$ContextUser = 1
$req = New-Object -ComObject X509Enrollment.CX509CertificateRequestPkcs10
$req.Initialize($ContextUser)
$req.PrivateKey.ProviderName = 'Microsoft Software Key Storage Provider'
$req.PrivateKey.Length = $KeyLength
$req.PrivateKey.ExportPolicy = 0
$dn = New-Object -ComObject X509Enrollment.CX500DistinguishedName
$dn.Encode($Subject, 0)
$req.Subject = $dn
$hash = New-Object -ComObject X509Enrollment.CObjectId
$hash.InitializeFromValue('2.16.840.1.101.3.4.2.1')
$req.HashAlgorithm = $hash
$bstr = [System.Runtime.InteropServices.Marshal]::SecureStringToBSTR($ChallengePassword)
try { $req.ChallengePassword = [System.Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr) }
finally { [System.Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr) }

$before = @(Get-ChildItem Cert:\CurrentUser\My | ForEach-Object { $_.Thumbprint })
$helper = New-Object -ComObject X509Enrollment.CX509SCEPEnrollmentHelper
$helper.Initialize($ScepUrl, '', $req, $CaThumbprint.ToUpperInvariant())
$disposition = $helper.Enroll(0)
$names = @{ -1 = 'Unknown'; 0 = 'Success'; 2 = 'Failure'; 3 = 'Pending'; 11 = 'PendingChallenge' }
$dname = $names[[int]$disposition]; if (-not $dname) { $dname = [string]$disposition }
Write-Output ('SCEP disposition: {0} ({1})' -f $dname, [int]$disposition)
if ($helper.ResultMessageText) { Write-Output ('Message: {0}' -f $helper.ResultMessageText) }
$new = @(Get-ChildItem Cert:\CurrentUser\My | Where-Object { $before -notcontains $_.Thumbprint })
foreach ($c in $new) {
    $tpl = ($c.Extensions | Where-Object { $_.Oid.Value -eq '1.3.6.1.4.1.311.21.7' } | ForEach-Object { $_.Format($false) }) -join ''
    Write-Output ('Issued: {0} [{1}] serial {2}, issuer {3}, valid {4:yyyy-MM-dd} to {5:yyyy-MM-dd}, key {6} bits' -f $c.Subject, $c.Thumbprint, $c.SerialNumber, $c.Issuer, $c.NotBefore, $c.NotAfter, $c.PublicKey.Key.KeySize)
    if ($tpl) { Write-Output ('Template: {0}' -f $tpl) }
}
if ($new.Count -eq 0) { Write-Output 'No new certificate in Cert:\CurrentUser\My.' }
