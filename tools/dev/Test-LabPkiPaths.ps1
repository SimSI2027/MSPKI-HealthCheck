<#
.SYNOPSIS
Developer-only lab tool (LAB-5): a read-only network check of every PKI path a product run found, from the computer it runs on.

.DESCRIPTION
NEVER SHIPPED AND NEVER USED BY THE PRODUCT (tools\dev, CLAUDE.md). It takes the addresses a health-check run already found from
authoritative sources (results.json, Inventory.Leads: CRL, CA certificate, OCSP, CEP, CES, NDES; LDAP where published) and checks, for
each one, the network path from this computer, independently of the product's own probes, so the two can be compared:
- http/https: DNS (time-limited), TCP connect to the port, then ONE anonymous GET of the address itself (no credentials, no proxy, no
  redirect followed, at most 1 MB read). For https the server certificate is recorded, never rejected. A CRL or CA certificate answer is
  checked for DER shape; a CA certificate is parsed. HTTP 401 is recorded as "sign-in required" and not tested further.
- ldap: a base read of the object and the one attribute the address names, through the domain's directory (the running account signs
  in, as any domain member does for these reads). An address that names a host is read on that host only.
Nothing is written anywhere except the CSV the caller names. In-box .NET only; nothing is installed, compiled or downloaded.

.EXAMPLE
.\tools\dev\Test-LabPkiPaths.ps1 -ResultsPath .\out\<run>\results.json -CsvPath .\out\lab\paths.csv
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$ResultsPath,
    [string]$CsvPath = '',
    [ValidateRange(1, 60)][int]$TimeoutSeconds = 5
)
$ErrorActionPreference = 'Stop'
$run = Get-Content -LiteralPath $ResultsPath -Raw -Encoding UTF8 | ConvertFrom-Json
$leads = @($run.Inventory.Leads | Where-Object { $null -ne $_ -and [string]$_.Url })
$ms = $TimeoutSeconds * 1000

function Resolve-LabName([string]$Name) {
    $ip = $null
    if ([Net.IPAddress]::TryParse($Name, [ref]$ip)) { return @{ Ok = $true; Detail = $Name; Address = $ip } }
    $ar = [Net.Dns]::BeginGetHostAddresses($Name, $null, $null)
    if (-not $ar.AsyncWaitHandle.WaitOne($ms)) { return @{ Ok = $false; Detail = 'DNS timeout' } }
    try { $a = @([Net.Dns]::EndGetHostAddresses($ar) | Where-Object { $_.AddressFamily -eq 'InterNetwork' }) } catch { return @{ Ok = $false; Detail = ('DNS: ' + $_.Exception.InnerException.Message) } }
    if ($a.Count -eq 0) { return @{ Ok = $false; Detail = 'DNS: no IPv4 address' } }
    return @{ Ok = $true; Detail = (($a | ForEach-Object { $_.ToString() }) -join ' '); Address = $a[0] }
}
function Test-LabTcp($Address, [int]$Port) {
    $c = New-Object Net.Sockets.TcpClient
    try {
        $ar = $c.BeginConnect($Address, $Port, $null, $null)
        if (-not $ar.AsyncWaitHandle.WaitOne($ms)) { return 'timeout' }
        $c.EndConnect($ar); return 'connects'
    }
    catch { return ('refused or failed: ' + $_.Exception.InnerException.Message) }
    finally { $c.Close() }
}
$global:LabTlsSeen = $null
$tlsCallback = [Net.Security.RemoteCertificateValidationCallback] {
    param($s, $cert, $chain, $errors)
    $global:LabTlsSeen = ('{0}; errors: {1}' -f ([Security.Cryptography.X509Certificates.X509Certificate2]$cert).GetNameInfo('SimpleName', $false), $errors)
    return $true
}
function Invoke-LabGet([string]$Url) {
    $global:LabTlsSeen = $null
    $r = [Net.HttpWebRequest]::Create($Url)
    $r.Method = 'GET'; $r.Proxy = $null; $r.Credentials = $null; $r.UseDefaultCredentials = $false; $r.PreAuthenticate = $false
    $r.AllowAutoRedirect = $false; $r.Timeout = $ms; $r.ReadWriteTimeout = $ms; $r.KeepAlive = $false
    if ($Url -like 'https:*') { $r.ServerCertificateValidationCallback = $tlsCallback }
    $resp = $null
    try { $resp = $r.GetResponse() }
    catch [Net.WebException] {
        $resp = $_.Exception.Response
        if ($null -eq $resp) { return @{ Code = -1; Detail = ([string]$_.Exception.Status + ': ' + $_.Exception.Message); Bytes = $null; Tls = $global:LabTlsSeen } }
    }
    try {
        $code = [int]$resp.StatusCode; $server = [string]$resp.Headers['Server']; $type = [string]$resp.ContentType
        $buf = New-Object byte[] 1048576; $n = 0; $st = $resp.GetResponseStream()
        while ($n -lt $buf.Length) { $k = $st.Read($buf, $n, $buf.Length - $n); if ($k -le 0) { break }; $n += $k }
        $bytes = New-Object byte[] $n; [Array]::Copy($buf, $bytes, $n)
        return @{ Code = $code; Detail = ('HTTP {0}; {1} bytes; type {2}; server {3}' -f $code, $n, $type, $server); Bytes = $bytes; Tls = $global:LabTlsSeen }
    }
    finally { $resp.Close() }
}
function Test-LabLdap([string]$Url, [string]$Kind) {
    # ldap://[host]/<DN>[?<attribute>?base?<filter>]; without an attribute, the one the address kind needs.
    $m = [regex]::Match($Url, '^(?i)ldap://([^/]*)/([^?]+)(?:\?([^?]*))?')
    if (-not $m.Success) { return @{ Ok = $false; Detail = 'not an LDAP address this tool reads' } }
    $hostName = $m.Groups[1].Value; $dn = [Uri]::UnescapeDataString($m.Groups[2].Value); $attr = $m.Groups[3].Value
    if (-not $attr) { $attr = $(switch ($Kind) { 'AIA' { 'cACertificate' } 'FreshestCRL' { 'deltaRevocationList' } default { 'certificateRevocationList' } }) }
    $path = $(if ($hostName) { 'LDAP://{0}/{1}' -f $hostName, $dn } else { 'LDAP://' + $dn })
    try {
        # The one-argument constructor signs in as the running account (PowerShell would pass $null user and password as empty strings).
        $e = New-Object DirectoryServices.DirectoryEntry($path)
        $s = New-Object DirectoryServices.DirectorySearcher($e, '(objectClass=*)', @($attr), [DirectoryServices.SearchScope]::Base)
        $s.ClientTimeout = [TimeSpan]::FromSeconds($TimeoutSeconds); $s.ServerTimeLimit = [TimeSpan]::FromSeconds($TimeoutSeconds)
        $hit = $s.FindOne()
        if ($null -eq $hit) { return @{ Ok = $false; Detail = 'object not found' } }
        $v = @($hit.Properties[$attr.ToLowerInvariant()])
        if ($v.Count -eq 0) { return @{ Ok = $false; Detail = ('object found; attribute {0} empty' -f $attr) } }
        return @{ Ok = $true; Detail = ('object found; {0}: {1} value(s), first {2} bytes' -f $attr, $v.Count, @($v[0]).Count) }
    }
    catch { return @{ Ok = $false; Detail = ('LDAP: ' + $_.Exception.Message.Trim()) } }
}

$rows = New-Object System.Collections.ArrayList
foreach ($l in @($leads | Sort-Object Kind, Url -Unique)) {
    $url = [string]$l.Url; $sw = [Diagnostics.Stopwatch]::StartNew()
    $row = [ordered]@{ Kind = [string]$l.Kind; Url = $url; Confidence = [string]$l.Confidence; Dns = ''; Tcp = ''; Answer = ''; Path = ''; Result = ''; Detail = ''; Ms = 0 }
    $u = $null
    if (-not [Uri]::TryCreate($url, [UriKind]::Absolute, [ref]$u)) { $row.Result = 'Skipped'; $row.Detail = 'not an absolute address' }
    elseif ($u.Scheme -eq 'ldap') {
        $x = Test-LabLdap $url $row.Kind
        $row.Answer = $(if ($x.Ok) { 'LDAP read' } else { 'LDAP failed' }); $row.Result = $(if ($x.Ok) { 'OK' } else { 'Fail' }); $row.Detail = $x.Detail
    }
    elseif ($u.Scheme -in @('http', 'https')) {
        $d = Resolve-LabName $u.DnsSafeHost; $row.Dns = $d.Detail
        if (-not $d.Ok) { $row.Result = 'Fail'; $row.Detail = 'no DNS answer' }
        else {
            $row.Tcp = Test-LabTcp $d.Address $u.Port
            if ($row.Tcp -ne 'connects') { $row.Result = 'Fail'; $row.Detail = ('TCP {0}: {1}' -f $u.Port, $row.Tcp) }
            else {
                $g = Invoke-LabGet $url
                $row.Answer = $(if ($g.Code -ge 0) { 'HTTP ' + $g.Code } else { 'no HTTP answer' })
                $extra = @()
                if ($g.Tls) { $extra += ('TLS: ' + $g.Tls) }
                $b = $g.Bytes
                if ($g.Code -eq 200 -and $null -ne $b) {
                    if ($row.Kind -eq 'AIA') {
                        try { $c = New-Object Security.Cryptography.X509Certificates.X509Certificate2(, $b); $extra += ('certificate {0}, to {1:yyyy-MM-dd}' -f $c.GetNameInfo('SimpleName', $false), $c.NotAfter); $row.Result = 'OK' }
                        catch { $extra += 'answer is not a certificate'; $row.Result = 'Fail' }
                    }
                    elseif ($row.Kind -in @('CDP', 'FreshestCRL')) {
                        if ($b.Length -gt 16 -and $b[0] -eq 0x30) { $extra += 'DER-shaped CRL'; $row.Result = 'OK' } else { $extra += 'answer is not DER'; $row.Result = 'Fail' }
                    }
                    else { $row.Result = 'OK' }
                }
                elseif ($g.Code -eq 401) { $row.Result = 'OK (sign-in required)'; $extra += 'answers; sign-in required, not tested further' }
                elseif ($g.Code -ge 300 -and $g.Code -lt 400) { $row.Result = 'Answer (redirect)'; $extra += 'redirect not followed' }
                elseif ($g.Code -gt 0) { $row.Result = $(if ($row.Kind -in @('OCSP', 'NDES', 'CEP', 'CES')) { 'Answer (' + $g.Code + ')' } else { 'Fail' }) }
                else { $row.Result = 'Fail' }
                $row.Detail = ((@($g.Detail) + $extra) -join '; ')
            }
        }
    }
    else { $row.Result = 'Skipped'; $row.Detail = ('scheme {0} is not checked' -f $u.Scheme) }
    # Path: did the network path from this computer work (any answer), whatever the content.
    $row.Path = $(if ($row.Answer -like 'HTTP *' -or $row.Answer -eq 'LDAP read') { 'open' } elseif ($row.Detail -like 'no DNS*') { 'no DNS answer' } elseif ($row.Tcp -eq 'timeout') { 'TCP timeout' } elseif ($row.Tcp -like 'refused*') { 'TCP refused' } elseif ($row.Answer -eq 'LDAP failed') { 'LDAP failed' } else { $row.Result })
    $row.Ms = [int]$sw.ElapsedMilliseconds
    [void]$rows.Add([pscustomobject]$row)
}
if ($CsvPath) { $rows | Export-Csv -LiteralPath $CsvPath -NoTypeInformation -Encoding UTF8 }
$rows
