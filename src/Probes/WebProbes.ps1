# HTTP, TLS and LDAP-URL probes for leads. All are read-only, time-limited and cached.
# HTTP: anonymous GET only (no credentials are ever sent), redirects followed manually with every hop
# recorded, response size capped. TLS: one handshake, the server certificate and errors are recorded,
# nothing is sent over the connection.

$script:MspkiHttpUserAgent = 'MSPKI-HealthCheck'
# HTTP probes connect directly, without a proxy: the system proxy is not part of discovery, "automatically detect
# settings" could start WPAD discovery, and a session proxy may carry credentials. -UseSystemProxy opts in; the proxy
# is then taken from the system settings WITHOUT credentials, so a proxy that wants authentication answers 407.
$script:MspkiWebSettings = @{ UseSystemProxy = $false }

function Set-MspkiWebProbeOption {
    <#
    .SYNOPSIS
    Sets the run-wide options of the web probes (in memory only). UseSystemProxy is off unless -UseSystemProxy is given.
    #>
    [CmdletBinding()]
    param([switch]$UseSystemProxy)
    $script:MspkiWebSettings.UseSystemProxy = [bool]$UseSystemProxy
}

function Get-MspkiWebProbeOption {
    <#
    .SYNOPSIS
    Returns the run-wide options of the web probes: { UseSystemProxy; ProxyMode (text for the evidence) }.
    #>
    [CmdletBinding()]
    param()
    $mode = 'none (direct connection)'
    if ($script:MspkiWebSettings.UseSystemProxy) { $mode = 'system proxy settings, without credentials (-UseSystemProxy)' }
    return [pscustomobject]@{ UseSystemProxy = [bool]$script:MspkiWebSettings.UseSystemProxy; ProxyMode = $mode }
}

function Get-MspkiTlsClientProtocol {
    <#
    .SYNOPSIS
    The TLS versions the probes offer: TLS 1.2, 1.1 and 1.0, plus 1.3 where this .NET Framework has that enum value.
    They are passed explicitly because the .NET Framework default can be SSL 3 and TLS 1.0 only, which would make every
    TLS 1.2-only server look broken. Offering old versions only lets the probe read the server certificate.
    #>
    [CmdletBinding()]
    param([switch]$WithoutTls13)
    $e = [System.Security.Authentication.SslProtocols]
    $p = $e::Tls12 -bor $e::Tls11 -bor $e::Tls
    if (-not $WithoutTls13 -and ([enum]::GetNames($e) -contains 'Tls13')) { $p = $p -bor ($e.GetEnumValues() | Where-Object { $_.ToString() -eq 'Tls13' } | Select-Object -First 1) }
    return $p
}

function Enable-MspkiClientTlsProtocol {
    <#
    .SYNOPSIS
    Makes sure that the process-wide TLS setting of the .NET Framework (ServicePointManager.SecurityProtocol, in memory only)
    includes TLS 1.2, 1.1 and 1.0 for the HTTP probes, and returns the state for Restore-MspkiClientTlsProtocol. When the setting is
    SystemDefault (0) the operating system chooses and nothing is changed.
    #>
    [CmdletBinding()]
    param()
    $prev = [System.Net.ServicePointManager]::SecurityProtocol
    $state = [pscustomobject]@{ Previous = $prev; Changed = $false; Current = $prev }
    try {
        if ([int]$prev -ne 0) {
            $want = [int](Get-MspkiTlsClientProtocol -WithoutTls13)
            $new = [System.Net.SecurityProtocolType]([int]$prev -bor $want)
            if ($new -ne $prev) { [System.Net.ServicePointManager]::SecurityProtocol = $new; $state.Changed = $true; $state.Current = $new }
        }
    }
    catch { Write-MspkiLog -Level Warning -Message ('The TLS protocol setting of the HTTP requests could not be changed: {0}' -f $_.Exception.Message) }
    return $state
}

function Restore-MspkiClientTlsProtocol {
    <#
    .SYNOPSIS
    Puts the process-wide TLS setting back to what Enable-MspkiClientTlsProtocol found.
    #>
    [CmdletBinding()]
    param([AllowNull()]$State)
    if ($null -eq $State -or -not $State.Changed) { return }
    try { [System.Net.ServicePointManager]::SecurityProtocol = $State.Previous } catch { }
}

function Get-MspkiWebException {
    [CmdletBinding()]
    param($ErrorRecord)
    $e = $ErrorRecord.Exception
    while ($null -ne $e -and -not ($e -is [System.Net.WebException])) { $e = $e.InnerException }
    return $e
}

function Read-MspkiResponseBody {
    <#
    .SYNOPSIS
    Reads the body of an answer, with a size cap and a limit on the WHOLE time. The time-out of .NET counts for each read alone, so a server
    that sends one byte at a time held a run for a quarter of an hour (measured); a cancelled run now stops here too.

    .OUTPUTS
    { Bytes; TooLarge; Late ('' or what arrived in time, in words) }
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Response, [int]$MaxBytes, [ValidateRange(1, 6000000)][int]$TimeLimitMs = 15000)
    $stream = $Response.GetResponseStream()
    $ms = New-Object System.IO.MemoryStream
    $sw = New-MspkiStopwatch
    try {
        $buf = New-Object byte[] 65536
        while ($true) {
            $n = $stream.Read($buf, 0, $buf.Length)
            if ($n -le 0) { break }
            $ms.Write($buf, 0, $n)
            if ($ms.Length -gt $MaxBytes) { return [pscustomobject]@{ Bytes = $null; TooLarge = $true; Late = '' } }
            Assert-MspkiNotCancelled
            if ($sw.ElapsedMilliseconds -gt $TimeLimitMs) {
                $all = [int64]$Response.ContentLength
                if ($all -eq $ms.Length) { break }
                return [pscustomobject]@{ Bytes = $null; TooLarge = $false
                    Late = ('the answer did not finish within {0} s: {1}{2} bytes arrived' -f [int][Math]::Round($TimeLimitMs / 1000), $ms.Length, $(if ($all -gt 0) { ' of {0}' -f $all } else { '' })) }
            }
        }
        return [pscustomobject]@{ Bytes = $ms.ToArray(); TooLarge = $false; Late = '' }
    }
    finally { $ms.Dispose(); $stream.Dispose() }
}

function Get-MspkiHttpDriverUnavailable {
    <#
    .SYNOPSIS
    FIX-6 (Part C, D23): the evidence sentence when an HTTP 503 was sent by the HTTP driver of Windows (HTTP.sys) itself; '' otherwise.

    .DESCRIPTION
    IIS hands each request to a worker process of the application pool that serves the address. When that pool is not running (stopped
    by hand, or stopped by rapid-fail protection), no worker takes the request and HTTP.sys answers 503 itself, naming itself in the
    Server header ("Microsoft-HTTPAPI/2.0"). A 503 sent by IIS or by the application names IIS and is not this evidence; neither is an
    answer without a Server header. It only reads an answer already received.
    #>
    [CmdletBinding()]
    param([AllowNull()]$Http)
    if ($null -eq $Http) { return '' }
    $pr = $Http.PSObject.Properties
    if ($null -eq $pr['HttpStatus'] -or [int]$Http.HttpStatus -ne 503) { return '' }
    $srv = ''
    if ($null -ne $pr['Server']) { $srv = [string]$Http.Server }
    if ($srv -notmatch '^Microsoft-HTTPAPI/') { return '' }
    $u = 'The address'
    if ($null -ne $pr['Url'] -and [string]$Http.Url) { $u = [string]$Http.Url }
    return ('{0} answered HTTP 503 with the Server header "{1}": the HTTP driver of Windows (HTTP.sys) answered itself because no worker process took the request, so the IIS application pool that serves this address is not running (an overloaded pool whose request queue is full answers the same way; a fix script then finds the pool running and changes nothing).' -f $u, $srv)
}
function Get-MspkiIisSubStatus {
    <#
    .SYNOPSIS
    FIX-6 (D23): the IIS substatus of a "not found" answer, such as 404.11 (request filtering refused a double escape sequence) or 404.0
    (no such file), read from an IIS detailed error page. Pure. Returns '' when the server is not IIS, the page is not HTML or the page
    does not name a substatus (the generic page that IIS shows remote clients by default never does). Only the substatus is returned.
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][string]$Server = '', [AllowEmptyString()][string]$ContentType = '', [byte[]]$Bytes = $null)
    if ($Server -notmatch '^Microsoft-IIS/' -or $ContentType -notmatch '^text/html' -or $null -eq $Bytes -or $Bytes.Length -eq 0) { return '' }
    $text = [System.Text.Encoding]::UTF8.GetString($Bytes)
    $m = [regex]::Match($text, '<title>\s*IIS [0-9.]+ Detailed Error - (404\.[0-9]{1,2}) - ')
    if (-not $m.Success) { $m = [regex]::Match($text, '<h3>\s*HTTP Error (404\.[0-9]{1,2}) - ') }
    if ($m.Success) { return $m.Groups[1].Value }
    return ''
}

function Invoke-MspkiHttpRequest {
    <#
    .SYNOPSIS
    One anonymous HTTP(S) GET, never following a redirect and never sending credentials. Invoke-MspkiHttpGet decides about redirects,
    hosts and result codes.

    .OUTPUTS
    { Answered (a status came back); StatusCode; Location; Server; AuthSchemes (names only); ContentType; Bytes (200 and -ReadBody only);
      IisSubStatus (a 404 from IIS: the substatus its error page names, such as 404.11; the page itself is never kept);
      TooLarge; Late (the body did not arrive in time: what arrived, in words); FailStatus (the WebExceptionStatus name when nothing came back, '' otherwise); Error }
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$Url,
        [ValidateRange(100, 600000)][int]$TimeoutMs = 5000,
        [ValidateRange(1024, 104857600)][int]$MaxBytes = 10485760,
        [switch]$ReadBody,
        [switch]$UseSystemProxy,
        $SystemProxy = $null
    )
    $out = [pscustomobject][ordered]@{ Answered = $false; StatusCode = 0; Location = ''; Server = ''; AuthSchemes = @(); ContentType = ''; Bytes = $null; TooLarge = $false; Late = ''; FailStatus = ''; Error = ''; IisSubStatus = '' }
    $req = [System.Net.WebRequest]::Create($Url) -as [System.Net.HttpWebRequest]
    if ($null -eq $req) { $out.Error = 'The URL did not give an HTTP request; no request was sent.'; return $out }
    $req.Method = 'GET'
    $req.Timeout = $TimeoutMs
    $req.ReadWriteTimeout = $TimeoutMs
    $req.AllowAutoRedirect = $false
    $req.UseDefaultCredentials = $false
    $req.Credentials = $null
    if ($UseSystemProxy) { $req.Proxy = $SystemProxy } else { $req.Proxy = $null }
    $req.PreAuthenticate = $false
    $req.KeepAlive = $false
    $req.UserAgent = '{0}/{1}' -f $script:MspkiHttpUserAgent, $script:MspkiToolVersion
    $resp = $null
    try {
        try { $resp = $req.GetResponse() }
        catch {
            $we = Get-MspkiWebException $_
            if ($null -ne $we -and $null -ne $we.Response) { $resp = $we.Response }
            else {
                if ($null -ne $we) { $out.FailStatus = [string]$we.Status }
                $out.Error = (Get-MspkiErrorInfo $_).Message
                return $out
            }
        }
        $out.Answered = $true
        $out.StatusCode = [int]$resp.StatusCode
        $out.Location = [string]$resp.Headers['Location']
        $out.Server = [string]$resp.Headers['Server']
        $wa = $resp.Headers.GetValues('WWW-Authenticate')
        if ($null -ne $wa) { $out.AuthSchemes = @($wa | ForEach-Object { ([string]$_ -split '\s+')[0] } | Where-Object { $_ } | Select-Object -Unique) }
        $out.ContentType = [string]$resp.ContentType
        if ($out.StatusCode -eq 200 -and $ReadBody) {
            # The whole answer gets three times the request's time-out, and at least the 15 seconds after which Windows itself gives up on a CRL.
            $body = Read-MspkiResponseBody -Response $resp -MaxBytes $MaxBytes -TimeLimitMs ([Math]::Max(15000, 3 * $TimeoutMs))
            if ($body.TooLarge) { $out.TooLarge = $true } elseif ($body.Late) { $out.Late = $body.Late } else { $out.Bytes = $body.Bytes }
        }
        elseif ($out.StatusCode -eq 404 -and $out.Server -match '^Microsoft-IIS/' -and $out.ContentType -match '^text/html') {
            # FIX-6 (D23): the error page of an IIS "not found" is read (at most 64 KB) only for the substatus it names; the page is not kept.
            $page = Read-MspkiResponseBody -Response $resp -MaxBytes 65536
            if (-not $page.TooLarge -and -not $page.Late) { $out.IisSubStatus = Get-MspkiIisSubStatus -Server $out.Server -ContentType $out.ContentType -Bytes $page.Bytes }
        }
        return $out
    }
    finally { if ($null -ne $resp) { $resp.Close() } }
}

function Invoke-MspkiHttpGet {
    <#
    .SYNOPSIS
    Anonymous HTTP(S) GET with a timeout, manual redirects (max 5 hops) and a size cap.

    .OUTPUTS
    { Url, FinalUrl, HttpStatus (int, 0 when no response), Code (OK / HTTP_400 / HTTP_401_403 / HTTP_404 / HTTP_500 /
      HTTP_OTHER (any other status) / HTTP_REDIRECT / SIZE_LIMIT (response larger than MaxBytes, not read) / TIMEOUT / RETRIEVAL_FAIL /
      TLS_* / OBJECT_EXPIRED (the TLS problem found by a separate handshake) / DNS_FAIL / TCP_FAIL), Redirected, Hops,
      ContentType, Bytes, Error, ElapsedMs, ProxyMode }
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$Url,
        [ValidateRange(100, 600000)][int]$TimeoutMs = 5000,
        [ValidateRange(1024, 104857600)][int]$MaxBytes = 10485760,
        [ValidateRange(0, 10)][int]$MaxRedirects = 5,
        [switch]$DiscardBody
    )
    $opt = Get-MspkiWebProbeOption
    $key = 'http|{0}|{1}' -f [int]$opt.UseSystemProxy, $Url
    if ($DiscardBody) { $key += '|nobody' }
    if ($MaxBytes -ne 10485760) { $key += ('|max{0}' -f $MaxBytes) }
    $cached = Get-MspkiProbeCacheEntry -Key $key
    if ($null -ne $cached) { $copy = $cached.psobject.Copy(); $copy.FromCache = $true; return $copy }
    Assert-MspkiNotCancelled
    Send-MspkiProgress -Kind 'Target' -Text ('HTTP {0}' -f $Url)
    Send-MspkiProbeEvent -Phase Start -Probe HTTP -Subject $Url
    $r = [pscustomobject][ordered]@{
        Url = $Url; FinalUrl = $Url; HttpStatus = 0; Code = 'RETRIEVAL_FAIL'; Redirected = $false
        Hops = (New-Object System.Collections.ArrayList); ContentType = ''; Bytes = $null; Error = ''; ElapsedMs = 0; FromCache = $false
        ProxyMode = $opt.ProxyMode; Server = ''; AuthSchemes = @()
        # A redirect target on a host that no trusted evidence named: recorded here, never contacted (audit 2 M9).
        RedirectNotFollowed = ''
        # FIX-6: the IIS substatus of a final 404 answer ('' when IIS did not name one).
        IisSubStatus = ''
    }
    $requestHost = ''
    $ru = $null
    if ([System.Uri]::TryCreate($Url, [System.UriKind]::Absolute, [ref]$ru)) { $requestHost = ConvertTo-MspkiHostName $ru.Host }
    $sysProxy = $null
    if ($opt.UseSystemProxy) { $sysProxy = [System.Net.WebRequest]::GetSystemWebProxy() }
    $sw = (New-MspkiStopwatch)
    $current = $Url
    for ($hop = 0; $hop -le $MaxRedirects; $hop++) {
        $resp = $null
        try {
            # Only http and https are ever requested: WebRequest.Create would otherwise return a file or FTP request (or throw) for another
            # scheme (N9). The type of the request is checked, never cast blindly.
            $currentUri = $null
            if (-not [System.Uri]::TryCreate($current, [System.UriKind]::Absolute, [ref]$currentUri) -or ($currentUri.Scheme -ne 'http' -and $currentUri.Scheme -ne 'https')) {
                $r.Code = 'RETRIEVAL_FAIL'
                $r.Error = 'Only http and https URLs are requested; no request was sent.'
                [void]$r.Hops.Add([pscustomobject]@{ Url = $current; HttpStatus = 0; Location = ''; Error = $r.Error })
                break
            }
            # A port that let no connection in earlier in this run is not waited for again: the answer would cost the whole time limit once more for
            # every address on it. It is asked when a proxy makes the connection, or when this question may wait longer than that one did.
            if (-not $opt.UseSystemProxy) {
                $port = Get-MspkiProbeCacheEntry -Key ('tcp|{0}|{1}' -f (ConvertTo-MspkiHostName $currentUri.Host), $currentUri.Port)
                if ($null -ne $port -and [string]$port.Status -eq 'Timeout' -and ([double]$port.ElapsedMs -ge 0.9 * $TimeoutMs -or [bool]$port.GaveUp)) {
                    $r.Code = 'TIMEOUT'
                    $r.Error = ('{0} This run had asked the port before; it is asked once.' -f [string]$port.Error)
                    [void]$r.Hops.Add([pscustomobject]@{ Url = $current; HttpStatus = 0; Location = ''; Error = ('Timeout {0}' -f $r.Error) })
                    break
                }
            }
            $resp = Invoke-MspkiHttpRequest -Url $current -TimeoutMs $TimeoutMs -MaxBytes $MaxBytes -ReadBody:(-not $DiscardBody) -UseSystemProxy:([bool]$opt.UseSystemProxy) -SystemProxy $sysProxy
            if (-not $resp.Answered) {
                $status = [string]$resp.FailStatus
                $r.Error = [string]$resp.Error
                switch ($status) {
                    'Timeout' { $r.Code = 'TIMEOUT' }
                    'NameResolutionFailure' { $r.Code = 'DNS_FAIL' }
                    'ConnectFailure' { $r.Code = 'TCP_FAIL' }
                    'TrustFailure' { $r.Code = Get-MspkiTrustFailureCode -Url $current -RequestHost $requestHost -TimeoutMs $TimeoutMs }
                    'SecureChannelFailure' { $r.Code = 'TLS_HANDSHAKE_FAIL' }
                    default { $r.Code = 'RETRIEVAL_FAIL' }
                }
                [void]$r.Hops.Add([pscustomobject]@{ Url = $current; HttpStatus = 0; Location = ''; Error = ('{0} {1}' -f $status, $r.Error).Trim() })
                break
            }
            $sc = [int]$resp.StatusCode
            $loc = [string]$resp.Location
            # Identity facts only (D2): the Server header (capped) and the names of the offered sign-in schemes, never their tokens.
            $srv = [string]$resp.Server
            if ($srv) { $r.Server = $srv.Substring(0, [Math]::Min(200, $srv.Length)) }
            if (@($resp.AuthSchemes).Count -gt 0) { $r.AuthSchemes = @($resp.AuthSchemes) }
            [void]$r.Hops.Add([pscustomobject]@{ Url = $current; HttpStatus = $sc; Location = $loc; Error = ''; Server = $r.Server })
            if ($sc -ge 300 -and $sc -lt 400 -and $loc) {
                $r.Redirected = $true
                # A Location that cannot be read as an absolute URI, or that names a scheme other than http/https (file:, ftp:, ldap:, ...),
                # is evidence and is never followed. It must not throw: one plain-HTTP answer would otherwise stop the whole stage (N9).
                $next = $null
                $nextUri = $null
                if (-not [System.Uri]::TryCreate((New-Object System.Uri($current)), $loc, [ref]$nextUri)) { $nextUri = $null }
                if ($null -eq $nextUri -or ($nextUri.Scheme -ne 'http' -and $nextUri.Scheme -ne 'https')) {
                    $r.Code = 'HTTP_REDIRECT'
                    $r.HttpStatus = $sc
                    $r.FinalUrl = $current
                    $shown = $loc
                    if ($null -ne $nextUri) { $shown = $nextUri.AbsoluteUri }
                    if ($shown.Length -gt 300) { $shown = $shown.Substring(0, 300) }
                    $r.RedirectNotFollowed = $shown
                    $what = 'an unreadable location'
                    if ($null -ne $nextUri) { $what = ('the scheme {0}:' -f $nextUri.Scheme) }
                    $r.Error = ('HTTP {0} redirect to {1} not followed: it names {2}; only http and https are followed.' -f $sc, $shown, $what)
                    break
                }
                $next = $nextUri
                # Bounded discovery (rule 4): a hop goes only to the host this request named, or to a host that trusted evidence
                # already named (Test-MspkiTrustedLeadHost). Any other target is recorded and never contacted.
                $nextHost = ConvertTo-MspkiHostName $next.Host
                if ($nextHost -ne $requestHost -and -not (Test-MspkiTrustedLeadHost -HostName $nextHost)) {
                    $r.Code = 'HTTP_REDIRECT'
                    $r.HttpStatus = $sc
                    $r.FinalUrl = $current
                    $r.RedirectNotFollowed = $next.AbsoluteUri
                    $r.Error = ('Redirect to {0} not followed: no authoritative source or verified object named host {1}.' -f $next.AbsoluteUri, $nextHost)
                    break
                }
                # FIX-2 B7 (A5-25): a hop on the SAME host goes only to the port the request used or to the standard web ports (80, 443),
                # so a web server cannot steer a request to any other port of itself. A hop to another host is bounded by the rule above.
                $curUri = New-Object System.Uri($current)
                if ($nextHost -eq (ConvertTo-MspkiHostName $curUri.Host) -and $next.Port -ne $curUri.Port -and $next.Port -ne 80 -and $next.Port -ne 443) {
                    $r.Code = 'HTTP_REDIRECT'
                    $r.HttpStatus = $sc
                    $r.FinalUrl = $current
                    $r.RedirectNotFollowed = $next.AbsoluteUri
                    $r.Error = ('Redirect to {0} not followed: it names port {1}; only the same port or the standard web ports 80 and 443 are followed.' -f $next.AbsoluteUri, $next.Port)
                    break
                }
                if ($hop -eq $MaxRedirects) {
                    # The redirect is not followed (redirects are off, or the hop limit is reached). It is still an answer: the status and the
                    # Location come from this hop, never "no answer" (audit 2 M5).
                    $r.Code = 'HTTP_REDIRECT'
                    $r.HttpStatus = $sc
                    $r.FinalUrl = $current
                    if ($MaxRedirects -eq 0) { $r.Error = ('HTTP {0} redirect to {1}; this request does not follow redirects.' -f $sc, $loc) }
                    else { $r.Error = ('More than {0} redirect(s); the last answer was HTTP {1} with Location {2}.' -f $MaxRedirects, $sc, $loc) }
                    break
                }
                $current = $next.AbsoluteUri
                continue
            }
            $r.FinalUrl = $current
            $r.HttpStatus = $sc
            $r.ContentType = [string]$resp.ContentType
            if ($sc -eq 200) {
                if ($DiscardBody) { $r.Code = 'OK' }   # the body is never read (used for pages that must not be read)
                elseif ($resp.Late) { $r.Code = 'TIMEOUT'; $r.Error = [string]$resp.Late }
                elseif ($resp.TooLarge) { $r.Code = 'SIZE_LIMIT'; $r.Error = ('Response larger than {0} bytes; not read.' -f $MaxBytes) }
                else { $r.Bytes = $resp.Bytes; $r.Code = 'OK' }
            }
            elseif ($sc -eq 400) { $r.Code = 'HTTP_400' }
            elseif ($sc -eq 401 -or $sc -eq 403) { $r.Code = 'HTTP_401_403' }
            elseif ($sc -eq 404) { $r.Code = 'HTTP_404'; $r.IisSubStatus = [string]$resp.IisSubStatus }
            elseif ($sc -ge 500) { $r.Code = 'HTTP_500' }
            else { $r.Code = 'HTTP_OTHER' }   # 1xx, 2xx other than 200, 3xx without a Location, 405, 407, 410 and so on
            break
        }
        catch {
            # A cancel must reach the caller; anything unexpected becomes this URL's own result and never stops the stage (N9).
            if ($_.Exception -is [System.OperationCanceledException]) { throw }
            $r.Code = 'RETRIEVAL_FAIL'
            $r.Error = (Get-MspkiErrorInfo $_).Message
            [void]$r.Hops.Add([pscustomobject]@{ Url = $current; HttpStatus = 0; Location = ''; Error = $r.Error })
            break
        }
    }
    $r.ElapsedMs = [int64]$sw.ElapsedMilliseconds
    Set-MspkiProbeCacheEntry -Key $key -Value $r
    Send-MspkiProbeEvent -Phase End -Probe HTTP -Subject $Url -Outcome $r.Code
    Write-MspkiLog -Message ('HTTP GET {0}: {1} {2} ({3} hop(s), {4} ms, proxy: {5}) {6}' -f $Url, $r.HttpStatus, $r.Code, $r.Hops.Count, $r.ElapsedMs, $r.ProxyMode, $r.Error).Trim()
    return $r
}

function Get-MspkiTrustFailureCode {
    <#
    .SYNOPSIS
    Names the real TLS problem behind an HTTP request that failed with a trust failure. The request API reports an untrusted
    root, a name mismatch, an expired or a revoked certificate all as one error, so one separate handshake to the host of
    the failing hop (cached) tells them apart. When that handshake finds nothing wrong, the code is TLS_HANDSHAKE_FAIL.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$Url,
        # The host the original request named. A handshake goes only to that host or to a host trusted evidence named (audit 2 M9).
        [AllowEmptyString()][string]$RequestHost = '',
        [ValidateRange(100, 600000)][int]$TimeoutMs = 5000
    )
    $u = $null
    if (-not [System.Uri]::TryCreate($Url, [System.UriKind]::Absolute, [ref]$u)) { return 'TLS_HANDSHAKE_FAIL' }
    $h = ConvertTo-MspkiHostName $u.Host
    if ($h -ne (ConvertTo-MspkiHostName $RequestHost) -and -not (Test-MspkiTrustedLeadHost -HostName $h)) {
        Write-MspkiLog -Message ('TLS {0}: no separate handshake, the host was not named by trusted evidence.' -f $h)
        return 'TLS_HANDSHAKE_FAIL'
    }
    $tls = Test-MspkiTlsEndpoint -HostName $u.Host -Port $u.Port -TimeoutMs $TimeoutMs
    if ($tls.Code -in @('TLS_UNTRUSTED_ROOT', 'TLS_PARTIAL_CHAIN', 'TLS_NAME_MISMATCH', 'OBJECT_EXPIRED')) { return $tls.Code }
    return 'TLS_HANDSHAKE_FAIL'
}

function Get-MspkiTlsChainCode {
    <#
    .SYNOPSIS
    The status code for a TLS handshake that completed: the chain errors first (untrusted root, partial chain, expired), then any
    other chain error as CHAIN_INVALID (the handshake itself worked, so it is not TLS_HANDSHAKE_FAIL), then the name match.
    #>
    [CmdletBinding()]
    param([AllowEmptyCollection()][string[]]$ChainErrors = @(), [bool]$NameMatch = $true)
    if ($ChainErrors -contains 'UntrustedRoot') { return 'TLS_UNTRUSTED_ROOT' }
    if ($ChainErrors -contains 'PartialChain') { return 'TLS_PARTIAL_CHAIN' }
    if ($ChainErrors -contains 'NotTimeValid') { return 'OBJECT_EXPIRED' }
    if (@($ChainErrors).Count -gt 0) { return 'CHAIN_INVALID' }
    if (-not $NameMatch) { return 'TLS_NAME_MISMATCH' }
    return 'OK'
}

function Test-MspkiTlsEndpoint {
    <#
    .SYNOPSIS
    One TLS handshake with a timeout. Records the server certificate, name match and chain errors as
    separate facts. Code: OK, TLS_NAME_MISMATCH, TLS_UNTRUSTED_ROOT, TLS_PARTIAL_CHAIN, OBJECT_EXPIRED,
    TLS_HANDSHAKE_FAIL, TCP_FAIL or TIMEOUT.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$HostName,
        [ValidateRange(1, 65535)][int]$Port = 443,
        [ValidateRange(100, 600000)][int]$TimeoutMs = 5000
    )
    $h = ConvertTo-MspkiHostName $HostName
    $key = 'tls|{0}|{1}' -f $h, $Port
    $cached = Get-MspkiProbeCacheEntry -Key $key
    if ($null -ne $cached) { $copy = $cached.psobject.Copy(); $copy.FromCache = $true; return $copy }
    Assert-MspkiNotCancelled
    Send-MspkiProgress -Kind 'Target' -Text ('TLS {0}:{1}' -f $h, $Port)
    Send-MspkiProbeEvent -Phase Start -Probe TLS -Subject $h
    $r = [pscustomobject][ordered]@{
        Probe = 'TLS'; Target = ('{0}:{1}' -f $h, $Port); Status = 'Fail'; Code = 'TLS_HANDSHAKE_FAIL'; Protocol = ''
        NameMatch = $null; ChainErrors = @(); Subject = ''; Issuer = ''; Thumbprint = ''; NotAfter = ''; Error = ''; ElapsedMs = 0; FromCache = $false
        DnsNames = @(); ServerClosed = $false
        # FIX-6 (A6B-40): the server certificate itself (public), so a CA that cannot be read can be judged from a certificate it issued.
        ServerCertificate = $null
        # LAB-5 (watch-list): the chain Windows built for this handshake on this computer (public certificates, server first).
        ChainCertificates = @()
        OfferedProtocols = ''
    }
    $sw = (New-MspkiStopwatch)
    $tcp = Test-MspkiTcpPort -HostName $h -Port $Port -TimeoutMs $TimeoutMs
    if ($tcp.Status -ne 'Pass') {
        $r.Code = $tcp.StatusCode; $r.Error = $tcp.Error
    }
    else {
        # Up to two attempts: first with every protocol this .NET Framework knows (TLS 1.3 included where the enum has
        # it), then, only when the framework rejects that set, without TLS 1.3.
        $attempts = @((Get-MspkiTlsClientProtocol))
        $legacy = Get-MspkiTlsClientProtocol -WithoutTls13
        if ($attempts[0] -ne $legacy) { $attempts += $legacy }
        $attemptNo = 0
        foreach ($protocols in $attempts) {
        $attemptNo++
        $r.OfferedProtocols = [string]$protocols
        $client = New-Object System.Net.Sockets.TcpClient
        $ssl = $null
        $state = @{ Errors = $null; Chain = @(); Cert = $null; ChainRaw = @() }
        $retry = $false
        try {
            $ar = $client.BeginConnect($h, $Port, $null, $null)
            if (-not (Wait-MspkiAsyncResult -AsyncResult $ar -TimeoutMs $TimeoutMs)) { throw (New-Object System.TimeoutException('TCP connect timed out.')) }
            $client.EndConnect($ar)
            $ns = $client.GetStream()
            $ns.ReadTimeout = $TimeoutMs
            $ns.WriteTimeout = $TimeoutMs
            # Inspection only: the callback records what Windows reports and lets the handshake finish so the
            # certificate can be read. No data is sent over the connection.
            $cb = [System.Net.Security.RemoteCertificateValidationCallback] {
                param($sender, $cert, $chain, $errors)
                $state.Errors = $errors
                if ($null -ne $cert) { $state.Cert = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2($cert) }
                if ($null -ne $chain) { $state.Chain = @($chain.ChainStatus | ForEach-Object { [string]$_.Status }) }
                if ($null -ne $chain) { $state.ChainRaw = @($chain.ChainElements | ForEach-Object { , ([byte[]]$_.Certificate.RawData) }) }
                return $true
            }
            $ssl = New-Object System.Net.Security.SslStream($ns, $false, $cb)
            # No client certificate, no revocation check by this call, and the protocol set is explicit (see Get-MspkiTlsClientProtocol).
            $ssl.AuthenticateAsClient($h, $null, $protocols, $false)
            $r.Protocol = [string]$ssl.SslProtocol
            $errs = [System.Net.Security.SslPolicyErrors]$state.Errors
            $r.NameMatch = (($errs -band [System.Net.Security.SslPolicyErrors]::RemoteCertificateNameMismatch) -eq 0)
            $r.ChainErrors = @($state.Chain | Where-Object { $_ -and $_ -ne 'NoError' })
            if ($null -ne $state.Cert) {
                $r.Subject = $state.Cert.Subject; $r.Issuer = $state.Cert.Issuer; $r.Thumbprint = $state.Cert.Thumbprint
                $r.NotAfter = $state.Cert.NotAfter.ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ')
                $r.DnsNames = @(Get-MspkiCertificateDnsName -Certificate $state.Cert)
                $r.ServerCertificate = $state.Cert
            }
            $r.ChainCertificates = @(foreach ($raw in @($state.ChainRaw)) { try { New-MspkiCertificate -Bytes $raw } catch { } })
            $r.Code = Get-MspkiTlsChainCode -ChainErrors @($r.ChainErrors) -NameMatch ([bool]$r.NameMatch)
            if ($r.Code -eq 'OK') { $r.Status = 'Pass' }
        }
        catch {
            if ($_.Exception -is [System.OperationCanceledException]) { throw }
            $ei = Get-MspkiErrorInfo $_
            $r.Error = $ei.Message
            if ($ei.Class -eq 'Timeout' -or $ei.ExceptionType -like '*IOException') { $r.Code = 'TLS_HANDSHAKE_FAIL' }
            if ($ei.Class -eq 'Timeout') { $r.Code = 'TIMEOUT' }
            # The server reset or closed the connection during the handshake, before any certificate came back (TCP was open).
            $sock = $false; $io = $false; $e = $_.Exception
            while ($null -ne $e) {
                if ($e -is [System.Net.Sockets.SocketException] -and $e.SocketErrorCode -in @([System.Net.Sockets.SocketError]::ConnectionReset, [System.Net.Sockets.SocketError]::ConnectionAborted)) { $sock = $true }
                if ($e -is [System.IO.IOException]) { $io = $true }
                $e = $e.InnerException
            }
            if ($ei.Class -ne 'Timeout' -and $null -eq $state.Cert -and ($sock -or $io)) { $r.ServerClosed = $true }
            # This .NET Framework rejects the protocol set itself (for example TLS 1.3 on an older Windows): try once without it.
            if ($attemptNo -lt $attempts.Count -and ($ei.Class -eq 'Unsupported' -or $ei.ExceptionType -like '*ArgumentException')) { $retry = $true; $r.Error = '' }
        }
        finally {
            if ($null -ne $ssl) { $ssl.Dispose() }
            $client.Close()
        }
        if (-not $retry) { break }
        }
    }
    $r.ElapsedMs = [int64]$sw.ElapsedMilliseconds
    Set-MspkiProbeCacheEntry -Key $key -Value $r
    Send-MspkiProbeEvent -Phase End -Probe TLS -Subject $h -Outcome $r.Code
    Write-MspkiLog -Message ('TLS {0}: {1} {2} (offered: {3}) {4} ms {5}' -f $r.Target, $r.Code, $r.Protocol, $r.OfferedProtocols, $r.ElapsedMs, $r.Error).Trim()
    return $r
}

function ConvertFrom-MspkiLdapUrl {
    <#
    .SYNOPSIS
    Splits ldap://host/DN?attribute?scope?filter (RFC 4516). Host may be empty (serverless).
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$Url)
    $m = [regex]::Match($Url, '^(?i)ldaps?://([^/]*)/(.*)$')
    if (-not $m.Success) { throw ('Not an LDAP URL: {0}' -f $Url) }
    $parts = $m.Groups[2].Value -split '\?'
    $attr = ''
    if ($parts.Count -gt 1) { $attr = ($parts[1] -split ',')[0] -replace ';binary$', '' }
    $scope = 'base'
    if ($parts.Count -gt 2 -and $parts[2]) { $scope = $parts[2].ToLowerInvariant() }
    $filter = '(objectClass=*)'
    if ($parts.Count -gt 3 -and $parts[3]) {
        $filter = [System.Uri]::UnescapeDataString($parts[3])
        if (-not $filter.StartsWith('(')) { $filter = '(' + $filter + ')' }
    }
    $scheme = $(if ($Url -match '^(?i)ldaps:') { 'ldaps' } else { 'ldap' })
    $hostPart = [System.Uri]::UnescapeDataString($m.Groups[1].Value)
    $port = 0
    $pm = [regex]::Match($hostPart, '^(.*):(\d{1,5})$')
    if ($pm.Success) { $hostPart = $pm.Groups[1].Value; $port = [int]$pm.Groups[2].Value }
    elseif ($scheme -eq 'ldaps') { $port = 636 }
    if ($scheme -eq 'ldaps' -and $port -eq 0) { $port = 636 }
    return [pscustomobject]@{
        Scheme    = $scheme
        Port      = $port
        Host      = ConvertTo-MspkiHostName $hostPart
        DN        = [System.Uri]::UnescapeDataString($parts[0])
        Attribute = $attr
        Scope     = $scope
        Filter    = $filter
    }
}

function Get-MspkiLdapUrlContent {
    <#
    .SYNOPSIS
    Reads the attribute an LDAP URL points to (base search). Code: OK, PUBLICATION_FAIL (object or value
    missing), PERMISSION_DENIED, TIMEOUT, DIRECTORY_UNAVAILABLE, RPC_FAIL, NETWORK_PATH_FAIL, DIRECTORY_ERROR (an error nothing classifies; RETRIEVAL_FAIL when an unreachable failure's number does not say why), or NOT_APPLICABLE with Contacted = $false when the URL names a
    host that may not be contacted (see Test-MspkiLdapHostAllowed): nothing is sent to such a host.

    .DESCRIPTION
    A directory bind authenticates with the Windows credentials of the user running the tool, so a host named in an LDAP URL
    is contacted only when it is the selected domain controller, a forest domain controller (-DomainControllers), or a host in
    one of this forest's own DNS domains named by an Authoritative or Verified lead (-Trust); never with -SkipNetwork unless it
    is the selected domain controller. A serverless URL goes to the selected domain controller (-DefaultServer).
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$Url,
        [string]$DefaultServer = '',
        [int]$TimeoutSeconds = 15,
        [string[]]$LocalDomains = @(),
        [AllowEmptyCollection()][string[]]$DomainControllers = @(),
        [AllowEmptyString()][string]$Trust = '',
        [switch]$SkipNetwork,
        # Used when the URL names no attribute (valid: Windows then reads the attribute that holds the object type it wants).
        [string]$DefaultAttribute = ''
    )
    # The trust is part of the key: a "not contacted" answer for an unverified lead must not be reused for a trusted one.
    $key = 'ldapurl|' + $Url + '|' + $DefaultAttribute + '|' + $Trust
    $cached = Get-MspkiProbeCacheEntry -Key $key
    if ($null -ne $cached) { return $cached }
    Assert-MspkiNotCancelled
    Send-MspkiProgress -Kind 'Target' -Text ('LDAP {0}' -f $Url)
    Send-MspkiProbeEvent -Phase Start -Probe LDAP -Subject $Url
    $r = [pscustomobject][ordered]@{ Url = $Url; Server = ''; Code = 'RETRIEVAL_FAIL'; Bytes = $null; ValueCount = 0; Error = ''; ElapsedMs = 0; Contacted = $true; Attribute = ''; AttributeDefaulted = $false; Referral = $false }
    $sw = (New-MspkiStopwatch)
    try {
        $p = ConvertFrom-MspkiLdapUrl -Url $Url
        $r.Server = $p.Host
        $allowed = Test-MspkiLdapHostAllowed -HostName $p.Host -DefaultServer $DefaultServer -LocalDomains $LocalDomains `
            -DomainControllers $DomainControllers -Trust $Trust -SkipNetwork:$SkipNetwork
        if (-not $allowed.Allowed) {
            $r.Contacted = $false; $r.Code = 'NOT_APPLICABLE'; $r.Error = ('Not contacted: {0}.' -f $allowed.Reason)
            Set-MspkiProbeCacheEntry -Key $key -Value $r
            Send-MspkiProbeEvent -Phase End -Probe LDAP -Subject $Url -Outcome $r.Code
            Write-MspkiLog -Message ('LDAP {0}: not contacted ({1})' -f $Url, $allowed.Reason)
            return $r
        }
        if (-not $r.Server) { $r.Server = $DefaultServer }
        if (-not $p.Attribute -and $DefaultAttribute) { $p.Attribute = $DefaultAttribute; $r.AttributeDefaulted = $true }
        $r.Attribute = $p.Attribute
        if (-not $p.Attribute) { throw 'The LDAP URL names no attribute and no default is known for this kind of object.' }
        $recs = @(Get-MspkiLdapObject -Server $r.Server -BaseDN $p.DN -Scope Base -Filter $p.Filter -Properties @($p.Attribute) -TimeoutSeconds $TimeoutSeconds -Ssl:($p.Scheme -eq 'ldaps') -Port $p.Port)
        if ($recs.Count -eq 0) { $r.Code = 'PUBLICATION_FAIL'; $r.Error = 'The object does not match the URL filter.' }
        else {
            $vals = Get-MspkiLdapValues -Record $recs[0] -Name $p.Attribute
            $r.ValueCount = $vals.Count
            if ($vals.Count -eq 0 -or $null -eq $vals[0] -or ([byte[]]$vals[0]).Length -eq 0) {
                $r.Code = 'PUBLICATION_FAIL'; $r.Error = ('The object has no {0} value.' -f $p.Attribute)
            }
            else { $r.Bytes = [byte[]]$vals[0]; $r.Code = 'OK' }
        }
    }
    catch {
        $ei = Get-MspkiErrorInfo $_
        $r.Error = $ei.Message
        if (Test-MspkiLdapReferralError -InputError $_) {
            # The server holds no copy of this object and named another server. Referrals are never chased (audit 2 N6): a bind there
            # would send the Windows credentials of the user running this tool to a host this run did not prove.
            $r.Referral = $true
            $r.Error = ('The server {0} returned a referral to another server (0x8007202B). The referral was not followed: referrals are never chased, because a bind to the referred server would send the Windows credentials of the user running this tool to a host that this run did not prove.' -f $r.Server)
        }
        switch ($ei.Class) {
            'NotFound' { $r.Code = 'PUBLICATION_FAIL' }
            'PermissionDenied' { $r.Code = 'PERMISSION_DENIED' }
            'Timeout' { $r.Code = 'TIMEOUT' }
            # An unreachable directory is named by its error number; an error that no rule classifies is DIRECTORY_ERROR, not a guess at the cause
            # (audit 2 M8 remainder). A number that does not say what could not be reached stays RETRIEVAL_FAIL.
            'Unreachable' { $r.Code = (Get-MspkiUnreachableStatusCode -ErrorInfo $ei) }
            default { $r.Code = 'DIRECTORY_ERROR' }
        }
    }
    $r.ElapsedMs = [int64]$sw.ElapsedMilliseconds
    Set-MspkiProbeCacheEntry -Key $key -Value $r
    Send-MspkiProbeEvent -Phase End -Probe LDAP -Subject $Url -Outcome $r.Code
    Write-MspkiLog -Message ('LDAP {0} (server {1}): {2} {3} ms {4}' -f $Url, $r.Server, $r.Code, $r.ElapsedMs, $r.Error).Trim()
    return $r
}
