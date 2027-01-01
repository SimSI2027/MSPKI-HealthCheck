# Certificate Enrollment Policy (CEP) and Enrollment Web Service (CES) endpoints (REQUIREMENTS 5.6).
# Sources: CES URLs from msPKI-Enrollment-Servers (Discovered, AD); CEP URLs from the policy on this computer
# (Configured); URLs built from the host name of an Enterprise CA with the standard Microsoft paths
# (ConstructedCandidate, Inferred: only CA hosts, which are already proven to be PKI). Every probe is an anonymous
# GET on a URL that is in the lead registry. Reachability, authentication, TLS trust, TLS name match and content
# are reported as separate facts. An HTTP 400 or 405 answer, or a 200 whose body is a valid service response (a WSDL or a SOAP envelope, audit 2 N4), proves that the service responds. HTTP 401, 403 and
# 3xx are "reachable, authentication required" and "redirected" (state AuthRequired / Redirected, Information, Referenced), never confirmed. An HTTP 5xx answer
# proves only that a web server is there: the service behind it is failing (state Failing, Fail, HTTP_500), never Pass.

$script:MspkiEnrollmentAuthVariant = @('Kerberos', 'UsernamePassword', 'Certificate')
# Only these answers come from the web service itself. 401, 403 and 3xx are what a site-wide rule, a WAF, an IP restriction or "SSL required"
# gives for every path (even a removed service), so they prove only that something answers (audit 2 M2).
$script:MspkiRespondingStatus = @(200, 400, 405)

function Get-MspkiEnrollmentStateText {
    <#
    .SYNOPSIS
    FIX-7 (VERIFY-1 V1-21): the state of one enrollment address as an evidence text. A path that answered HTTP 404 or 410 is recorded as
    state Unreachable (it is no enrollment service), but the host answered, so the text says that the path does not exist. Pure.
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][string]$State, [AllowEmptyString()][string]$Summary)
    if ($State -eq 'Unreachable' -and $Summary -match '^HTTP (404|410)$') { return ('answers, but the path does not exist ({0})' -f $Summary) }
    return ('{0} ({1})' -f $State, $Summary)
}

function Test-MspkiServiceResponseBody {
    <#
    .SYNOPSIS
    Is the body of an HTTP 200 answer a valid response of a web service: a WSDL document, a SOAP envelope (a fault included) or an XML
    document in the Microsoft enrollment policy / enrollment namespaces? A word in a page proves nothing (audit 2 N4).
    .DESCRIPTION
    The body must parse as XML (DTDs are refused and no resolver is used, so nothing is fetched) and its root element must be one of the
    above, by namespace and name. HTML, text, XML with the right words but another root, and truncated XML are not.
    #>
    [CmdletBinding()]
    param([AllowNull()][byte[]]$Bytes)
    $no = { param($why) [pscustomobject]@{ Valid = $false; Kind = ''; Reason = $why } }
    if ($null -eq $Bytes -or $Bytes.Length -eq 0) { return (& $no 'the body is empty') }
    $ms = $null; $reader = $null
    try {
        $settings = New-Object System.Xml.XmlReaderSettings
        $settings.DtdProcessing = [System.Xml.DtdProcessing]::Prohibit
        $settings.XmlResolver = $null
        $settings.MaxCharactersInDocument = 20000000
        $ms = New-Object System.IO.MemoryStream(, $Bytes)
        $reader = [System.Xml.XmlReader]::Create($ms, $settings)
        while ($reader.Read() -and $reader.NodeType -ne [System.Xml.XmlNodeType]::Element) { }
        if ($reader.NodeType -ne [System.Xml.XmlNodeType]::Element) { return (& $no 'the body has no XML root element') }
        $ns = [string]$reader.NamespaceURI; $name = [string]$reader.LocalName
        $kind = ''
        if ($name -eq 'definitions' -and $ns -eq 'http://schemas.xmlsoap.org/wsdl/') { $kind = 'WSDL' }
        elseif ($name -eq 'Envelope' -and ($ns -eq 'http://schemas.xmlsoap.org/soap/envelope/' -or $ns -eq 'http://www.w3.org/2003/05/soap-envelope')) { $kind = 'SOAP' }
        elseif ($ns -like 'http://schemas.microsoft.com/windows/pki/2009/01/enrollment*') { $kind = 'EnrollmentXml' }
        if (-not $kind) { return (& $no ('the XML root element is {0} in namespace "{1}"' -f $name, $ns)) }
        # The whole document must be well-formed, not only its first element: a cut-off body is not a response.
        while ($reader.Read()) { }
        return [pscustomobject]@{ Valid = $true; Kind = $kind; Reason = '' }
    }
    catch { return (& $no 'the body is not well-formed XML (or has a DTD, which is refused)') }
    finally { if ($null -ne $reader) { $reader.Close() }; if ($null -ne $ms) { $ms.Dispose() } }
}
function Get-MspkiEnrollmentOrigin {
    <#
    .SYNOPSIS
    Classification by origin: Configured (policy on this computer), Discovered (AD) or ConstructedCandidate.
    The strongest origin among the sources wins.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Lead)
    $s = @($Lead.Sources)
    if (@($s | Where-Object { $_ -like 'Policy:CEP:*' -or $_ -like 'Local:CEP:*' }).Count -gt 0) { return 'Configured' }
    if (@($s | Where-Object { $_ -like 'AD:*' }).Count -gt 0) { return 'Discovered' }
    return 'ConstructedCandidate'
}

function Register-MspkiEnrollmentLead {
    <#
    .SYNOPSIS
    Registers the CEP leads from the local policy and, unless -SkipNetwork, constructed candidates on the hosts of
    Enterprise CAs. A constructed URL that equals a referenced lead is not registered again.
    #>
    [CmdletBinding()]
    param([AllowNull()]$Inventory, [switch]$SkipNetwork)
    $n = 0
    if ($null -eq $Inventory) { return 0 }
    foreach ($p in @($Inventory.CepPolicies | Where-Object { $_ -and $_.IsWebService })) {
        $origin = 'Enrollment policy server on this computer ({0}, key {1}{2})' -f $p.Managed, $p.KeyName, $(if ($p.FriendlyName) { ', ' + $p.FriendlyName } else { '' })
        if ($null -ne (Add-MspkiLead -Url $p.Url -Kind 'CEP' -Source $p.Source -Origin $origin -Trust $(if ($p.Source -eq 'Local:CEP:HKCU') { 'Unverified' } else { 'Authoritative' }))) { $n++ }
    }
    if ($SkipNetwork) { return $n }
    $caHosts = @($Inventory.EnterpriseCAs | Where-Object { $_ -and $_.DnsHostName } | ForEach-Object { ([string]$_.DnsHostName).ToLowerInvariant() })
    foreach ($ca in @($Inventory.EnterpriseCAs)) {
        if (-not $ca.DnsHostName) { continue }
        $candidates = @()
        foreach ($a in $script:MspkiEnrollmentAuthVariant) {
            $candidates += @{ Kind = 'CES'; Url = ('https://{0}/{1}_CES_{2}/service.svc' -f $ca.DnsHostName, $ca.Name, $a) }
            $candidates += @{ Kind = 'CEP'; Url = ('https://{0}/ADPolicyProvider_CEP_{1}/service.svc' -f $ca.DnsHostName, $a) }
        }
        foreach ($c in $candidates) {
            $norm = ConvertTo-MspkiNormalizedUrl -Url $c.Url
            if (-not $norm.Valid) { continue }
            $key = '{0}|{1}' -f $c.Kind, $norm.Key
            if (@(Get-MspkiLead -Kind $c.Kind | Where-Object { $_.Key -eq $key }).Count -gt 0) { continue }
            $origin = 'Constructed candidate: standard {0} path on the host of Enterprise CA {1}' -f $c.Kind, $ca.Name
            if ($null -ne (Add-MspkiLead -Url $c.Url -Kind $c.Kind -Source 'Constructed:CAHost' -Origin $origin -RelatedCA $ca.Name -Confidence 'Inferred' -Trust 'Unverified')) { $n++ }
        }
    }
    # BUILD-3 C3-03: a host named by a CES address in a CA's Enrollment Services object is proven PKI by AD (rule 4). The policy service
    # (CEP) normally runs next to CES, and its addresses live only in each client's own policy (Windows refuses the forest's own CEP in
    # the policy of a computer of that forest: same policy ID), so its standard addresses are tried there. A CES host that is also a CA
    # host is already covered above.
    foreach ($ca in @($Inventory.EnterpriseCAs)) {
        foreach ($e in @($ca.EnrollmentServers | Where-Object { $_ -and $_.Url })) {
            $cn = ConvertTo-MspkiNormalizedUrl -Url ([string]$e.Url)
            if (-not $cn.Valid -or $cn.UrlType -ne 'Http' -or -not $cn.Host) { continue }
            $h = ([string]$cn.Host).ToLowerInvariant()
            if ($caHosts -contains $h) { continue }
            $paths = @($script:MspkiEnrollmentAuthVariant | ForEach-Object { 'ADPolicyProvider_CEP_{0}' -f $_ }) + 'KeyBasedRenewal_ADPolicyProvider_CEP_Certificate'
            foreach ($p in $paths) {
                $url = 'https://{0}/{1}/service.svc/CEP' -f $h, $p
                $norm = ConvertTo-MspkiNormalizedUrl -Url $url
                if (-not $norm.Valid) { continue }
                $key = 'CEP|{0}' -f $norm.Key
                if (@(Get-MspkiLead -Kind 'CEP' | Where-Object { $_.Key -eq $key }).Count -gt 0) { continue }
                $origin = 'Constructed candidate: standard CEP path on {0}, the host of a CES address that the Enrollment Services object of {1} publishes' -f $h, $ca.Name
                if ($null -ne (Add-MspkiLead -Url $url -Kind 'CEP' -Source 'Constructed:CESHost' -Origin $origin -RelatedCA $ca.Name -Confidence 'Inferred' -Trust 'Unverified')) { $n++ }
            }
        }
    }
    return $n
}

function Get-MspkiEnrollmentAuthText {
    <#
    .SYNOPSIS
    Plain words for an enrollment authentication type name (BUILD-3 C3-04).
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][string]$AuthName)
    switch -Regex ($AuthName) {
        'Kerberos' { return 'Kerberos' }
        'User' { return 'user name and password' }
        'Cert' { return 'client certificate' }
        'Anonymous' { return 'anonymous' }
        default { return [string]$AuthName }
    }
}

function Get-MspkiEnrollmentAuthInfo {
    <#
    .SYNOPSIS
    Finds the authentication type, priority and renewal-only flag that AD (msPKI-Enrollment-Servers) or the local
    policy gives for a URL (compared by the normalised key).
    #>
    [CmdletBinding()]
    param([AllowNull()]$Inventory, [Parameter(Mandatory = $true)][string]$Url)
    $k = (ConvertTo-MspkiNormalizedUrl -Url $Url).Key
    if ($null -eq $Inventory) { return $null }
    foreach ($ca in @($Inventory.EnterpriseCAs)) {
        foreach ($e in @($ca.EnrollmentServers | Where-Object { $_ -and $_.Url })) {
            if ((ConvertTo-MspkiNormalizedUrl -Url $e.Url).Key -eq $k) {
                return [pscustomobject]@{ AuthName = $e.AuthName; AuthType = $e.AuthType; Priority = $e.Priority; RenewalOnly = $e.RenewalOnly; From = 'AD (msPKI-Enrollment-Servers)' }
            }
        }
    }
    foreach ($p in @($Inventory.CepPolicies | Where-Object { $_ -and $_.Url })) {
        if ((ConvertTo-MspkiNormalizedUrl -Url $p.Url).Key -eq $k) {
            return [pscustomobject]@{ AuthName = $p.AuthName; AuthType = $p.AuthFlags; Priority = $p.Cost; RenewalOnly = $null; From = ('policy on this computer ({0})' -f $p.Managed) }
        }
    }
    return $null
}

function Get-MspkiTlsFailureText {
    <#
    .SYNOPSIS
    Says in plain words why the secure connection to an address failed, from the result of the handshake (Test-MspkiTlsEndpoint).

    .OUTPUTS
    { Text; Everyone }. Everyone is true when the reason does not depend on this computer: a certificate that has expired, or that does not
    hold the name of the address, is refused by every client. Trust depends on the computer, so an untrusted issuer is not "everyone".
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Tls, [Parameter(Mandatory = $true)][string]$HostName, [DateTime]$Now = (Get-MspkiUtcNow))
    $get = { param($n) if ($null -ne $Tls.PSObject.Properties[$n]) { [string]$Tls.$n } else { '' } }
    $code = & $get 'Code'; $issuer = & $get 'Issuer'; $subject = & $get 'Subject'; $until = & $get 'NotAfter'
    switch ($code) {
        'OBJECT_EXPIRED' {
            $end = [datetime]::MinValue
            $read = [datetime]::TryParse($until, [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::AdjustToUniversal -bor [Globalization.DateTimeStyles]::AssumeUniversal, [ref]$end)
            if ($read -and $end -gt $Now.ToUniversalTime()) { return [pscustomobject]@{ Text = 'its web certificate is not valid yet, so every client refuses the connection'; Everyone = $true } }
            return [pscustomobject]@{ Text = ('its web certificate expired{0}, so every client refuses the connection' -f $(if ($read) { ' on {0} UTC' -f $end.ToString('yyyy-MM-dd HH:mm', [Globalization.CultureInfo]::InvariantCulture) } else { '' })); Everyone = $true }
        }
        'TLS_NAME_MISMATCH' {
            $names = @($(if ($null -ne $Tls.PSObject.Properties['DnsNames']) { $Tls.DnsNames }) | Where-Object { $_ })
            $for = $(if ($names.Count -gt 0) { (@($names | Select-Object -First 3) -join ', ') + $(if ($names.Count -gt 3) { ' and others' } else { '' }) } elseif ($subject) { $subject } else { 'another name' })
            return [pscustomobject]@{ Text = ('its web certificate is made out to {0}, not to {1}, so every client that uses this address refuses the connection' -f $for, $HostName); Everyone = $true }
        }
        'TLS_UNTRUSTED_ROOT' {
            if ($subject -and $subject -eq $issuer) { return [pscustomobject]@{ Text = 'its web certificate is self-signed (no CA issued it), and this computer does not trust it'; Everyone = $false } }
            return [pscustomobject]@{ Text = ('this computer does not trust the CA that issued its web certificate{0}' -f $(if ($issuer) { ' ({0})' -f $issuer } else { '' })); Everyone = $false }
        }
        'TLS_PARTIAL_CHAIN' { return [pscustomobject]@{ Text = 'this computer could not complete the chain of its web certificate'; Everyone = $false } }
        'TIMEOUT' { return [pscustomobject]@{ Text = 'the secure connection (TLS) was not set up in time'; Everyone = $false } }
        default { return [pscustomobject]@{ Text = 'the secure connection (TLS) could not be set up'; Everyone = $false } }
    }
}

function Test-MspkiEnrollmentEndpoint {
    <#
    .SYNOPSIS
    Probes one CEP or CES URL (anonymous GET) and reports each layer separately.

    .OUTPUTS
    { Findings, Origin, State (ConfirmedResponding / AuthRequired / Redirected / Failing / Unreachable / NotConfirmed / NotTested), Responding, Url, Summary }.
    Findings is empty for a constructed candidate that did not answer (the caller reports those together).
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]$Lead,
        [Parameter(Mandatory = $true)][string]$Url,
        [AllowNull()]$Inventory = $null,
        [int]$TimeoutSeconds = 5,
        [switch]$SkipNetwork
    )
    $kind = $Lead.Kind
    $category = $kind
    $role = 'CESEndpoint'; if ($kind -eq 'CEP') { $role = 'CEPEndpoint' }
    $origin = Get-MspkiEnrollmentOrigin -Lead $Lead
    $constructed = ($origin -eq 'ConstructedCandidate')
    $n = ConvertTo-MspkiNormalizedUrl -Url $Url
    $ms = $TimeoutSeconds * 1000
    $out = [pscustomobject]@{ Findings = (New-Object System.Collections.ArrayList); Origin = $origin; State = 'NotTested'; Responding = $false; Url = $Url; Summary = '' }
    $info = Get-MspkiEnrollmentAuthInfo -Inventory $Inventory -Url $Url
    $ev = New-Object System.Collections.ArrayList
    [void]$ev.Add(('Classification: {0}' -f $origin))
    [void]$ev.Add(('Lead {0} ({1}), depth {2}' -f $Lead.Id, $kind, $Lead.Depth))
    foreach ($o in @($Lead.Origins)) { [void]$ev.Add(('Found in: {0}' -f $o)) }
    foreach ($a in @($Lead.Aliases)) { [void]$ev.Add(('Also referenced as: {0}' -f $a)) }
    if ($null -ne $info) {
        $ren = ''
        if ($null -ne $info.RenewalOnly) { $ren = '; renewal only: ' + $(if ($info.RenewalOnly) { 'yes' } else { 'no' }) }
        [void]$ev.Add(('Authentication type from {0}: {1}; priority/cost {2}{3}' -f $info.From, $info.AuthName, $info.Priority, $ren))
    }
    $related = (@($Lead.RelatedCAs) -join ', ')
    $conf = 'Referenced'
    $notes = ''
    if ($constructed) {
        $conf = 'Inferred'
        $notes = 'Constructed candidate: the URL was built from the host name of an Enterprise CA with the standard Microsoft path. It is not referenced by AD or by policy.'
    }
    $layers = @{ DiscoveryStatus = 'Pass' }
    $mk = {
        param($st, $cd, $msg, $extra)
        $e = @($ev) + @($extra)
        # A reference to another environment goes to review and is never graded as a failure (REQUIREMENTS 4.2).
        $sc = Resolve-MspkiScopeStatus -Status $st -Scope $Lead.Scope
        if ($sc.Capped) { $st = $sc.Status; $e += $sc.Evidence }
        New-MspkiFinding -Stage 'Probe' -Category $category -Role $role -Target $(if ($n.Host) { $n.Host } else { $Url }) -Endpoint $Url -RelatedCA $related `
            -Status $st -StatusCode $cd -Confidence $conf -Sources @($Lead.Sources) -Scope $Lead.Scope -Message $msg -Evidence $e -Layers $layers -Notes $notes -Severity $sc.Severity
    }
    $label = '{0} {1}' -f $origin, $kind
    # BUILD-3 C3-04: a published address says what it is: its authentication type, renewal only, and the CA it fronts.
    $authText = ''
    if ($null -ne $info) { $authText = Get-MspkiEnrollmentAuthText -AuthName ([string]$info.AuthName) }
    $what = @()
    if ($authText) { $what += $authText }
    if ($null -ne $info -and $info.RenewalOnly -eq $true) { $what += 'renewal only' }
    if ($related -and -not $constructed) { $what += ('for {0}' -f $related) }
    if ($what.Count -gt 0) { $label += ' (' + ($what -join ', ') + ')' }

    if ($n.UrlType -ne 'Http') {
        [void]$out.Findings.Add((& $mk 'NotApplicable' 'NOT_APPLICABLE' ('{0} URL is not an HTTP(S) URL and is not probed.' -f $label) @()))
        $out.State = 'NotTested'
        return $out
    }
    if ($SkipNetwork) {
        $layers['DnsStatus'] = 'Skipped'
        $out.State = 'NotTested'
        if (-not $constructed) { [void]$out.Findings.Add((& $mk 'Skipped' 'NOT_APPLICABLE' ('{0} endpoint {1} was not probed because -SkipNetwork was used.' -f $label, $n.Host) @())) }
        return $out
    }
    $dns = Resolve-MspkiDnsName -HostName $n.Host -TimeoutMs $ms
    $layers['DnsStatus'] = $dns.Status
    if ($dns.Status -ne 'Pass') {
        $out.State = 'Unreachable'; $out.Summary = ('DNS {0}' -f $dns.StatusCode)
        if (-not $constructed) {
            [void]$out.Findings.Add((& $mk 'Fail' $dns.StatusCode ('{0} endpoint: {1} does not resolve in DNS (Unreachable).' -f $label, $n.Host) @(('DNS: {0} {1}' -f $dns.Status, $dns.Error))))
        }
        return $out
    }
    [void]$ev.Add(('DNS: {0}' -f ($dns.Addresses -join ', ')))
    $tcp = Test-MspkiTcpPort -HostName $n.Host -Port $n.Port -TimeoutMs $ms
    $layers['TcpStatus'] = $tcp.Status
    if ($tcp.Status -ne 'Pass') {
        $out.State = 'Unreachable'; $out.Summary = ('TCP {0} {1}' -f $n.Port, $tcp.StatusCode)
        if (-not $constructed) {
            [void]$out.Findings.Add((& $mk 'Fail' $tcp.StatusCode ('{0} endpoint: {1} does not accept connections on TCP {2} (Unreachable).' -f $label, $n.Host, $n.Port) @(('TCP: {0} {1}' -f $tcp.Status, $tcp.Error))))
        }
        return $out
    }
    [void]$ev.Add(('Reachability (TCP {0}): connects' -f $n.Port))
    $tlsTrust = 'not applicable (http)'; $tlsName = 'not applicable (http)'
    if ($n.Scheme -eq 'https') {
        $tls = Test-MspkiTlsEndpoint -HostName $n.Host -Port $n.Port -TimeoutMs $ms
        $layers['TlsStatus'] = $(if ($tls.Code -eq 'OK') { 'Pass' } else { 'Fail' })
        $tlsTrust = 'trusted by this computer'
        if (@($tls.ChainErrors).Count -gt 0) { $tlsTrust = 'not trusted by this computer: {0}' -f (@($tls.ChainErrors) -join ', ') }
        elseif ($tls.Code -in @('TLS_HANDSHAKE_FAIL', 'TIMEOUT', 'TCP_FAIL')) { $tlsTrust = 'handshake failed' }
        if ($null -eq $tls.NameMatch) { $tlsName = 'not determined' } elseif ($tls.NameMatch) { $tlsName = 'matches the host name' } else { $tlsName = 'does NOT match the host name' }
        [void]$ev.Add(('TLS trust: {0}' -f $tlsTrust))
        [void]$ev.Add(('TLS name match: {0}' -f $tlsName))
        if ($tls.Subject) { [void]$ev.Add(('TLS server certificate: {0} (issuer {1}, until {2}); protocol {3}' -f $tls.Subject, $tls.Issuer, $tls.NotAfter, $tls.Protocol)) }
        if ($tls.Code -ne 'OK') {
            $out.State = 'NotConfirmed'; $out.Summary = ('TLS {0}' -f $tls.Code)
            if (-not $constructed) {
                if ($tls.Code -eq 'TLS_HANDSHAKE_FAIL' -and -not $tls.Subject) {
                    # BUILD-4 E4 (C3-10): the server ended the handshake before it presented any certificate (no usable certificate
                    # bound, or a protocol it refuses). C5-21: a client with other TLS versions may still connect, so only this computer is spoken for.
                    $out.State = 'Failing'
                    [void]$out.Findings.Add((& $mk 'Fail' $tls.Code ('{0} endpoint {1} accepts connections, but the server ends the TLS handshake before it presents a certificate: this computer cannot connect, and no client with the same TLS versions can (Failing).' -f $label, $n.Host) @(('TLS error: {0}' -f $tls.Error), ('TLS versions this computer offered: {0} (those that Windows has switched off are not sent).' -f $tls.OfferedProtocols), 'The server presented no certificate, so this is not a trust question of this computer.') ))
                    $out.Findings[$out.Findings.Count - 1].Notes = 'The TLS finding of this host (Identity) names what the handshake showed; it is an HTTPS binding without a usable certificate, or a server that offers only TLS versions this computer does not use.'
                }
                else {
                    $tf = Get-MspkiTlsFailureText -Tls $tls -HostName $n.Host
                    if ($tf.Everyone) {
                        # LAB-7: an expired certificate, or one without this name, stops every client, whatever it trusts: nobody enrolls through
                        # this address. It was a Warning without a severity, and the Overview did not show it. (The state stays "not confirmed":
                        # HTTPS did not answer at the HTTP level, so the plain-HTTP variant is not asked either.)
                        [void]$out.Findings.Add((& $mk 'Fail' $tls.Code ('{0} endpoint {1}: {2} (Failing). Nobody can enroll through this address.' -f $label, $n.Host, $tf.Text) @(('TLS error: {0}' -f $tls.Error)) ))
                    }
                    else {
                        [void]$out.Findings.Add((& $mk 'Warning' $tls.Code ('{0} endpoint {1} accepts connections, but {2}; no HTTP request was sent, so the service is not confirmed to respond.' -f $label, $n.Host, $tf.Text) @(('TLS error: {0}' -f $tls.Error)) ))
                        $out.Findings[$out.Findings.Count - 1].Notes = 'Trust seen from this computer is not the same as the service being down: another computer may trust the certificate.'
                        if ([string]$out.Findings[$out.Findings.Count - 1].Severity -in @('', 'None')) { $out.Findings[$out.Findings.Count - 1].Severity = 'Medium' }
                    }
                }
            }
            return $out
        }
    }
    else { [void]$ev.Add('TLS trust: not applicable (http)'); [void]$ev.Add('TLS name match: not applicable (http)') }

    $http = Invoke-MspkiHttpGet -Url $Url -TimeoutMs $ms
    [void]$ev.Add(('HTTP proxy: {0}' -f $http.ProxyMode))
    foreach ($h in $http.Hops) { [void]$ev.Add(('HTTP hop: {0} -> {1} {2} {3}' -f $h.Url, $h.HttpStatus, $h.Location, $h.Error).Trim()) }
    if ($http.Redirected) { $layers['RedirectStatus'] = 'Warning' } else { $layers['RedirectStatus'] = 'Pass' }
    $status = [int]$http.HttpStatus
    if ($status -le 0 -or $status -eq 404 -or $status -eq 410) {
        $out.State = 'Unreachable'
        $out.Summary = if ($status -gt 0) { 'HTTP {0}' -f $status } else { $http.Code }
        $layers['HttpStatus'] = 'Fail'
        if (-not $constructed) {
            $code = $http.Code; if ($status -eq 410) { $code = 'HTTP_404' }
            [void]$out.Findings.Add((& $mk 'Fail' $code $(if ($status -eq 404 -or $status -eq 410) { ('{0} endpoint {1} answers, but the path does not exist: HTTP {2}. It is not an enrollment service at this address.' -f $label, $n.Host, $status) } else { ('{0} endpoint {1} does not answer as an enrollment service: {2} {3} (Unreachable).' -f $label, $n.Host, $http.Code, $http.Error).Trim() }) @()))
        }
        return $out
    }
    if ($status -ge 500) {
        # The web server answered, so the host and the port are fine, but the service behind it is failing (for example a stopped
        # application pool answers 503). That is not "responding": it is reported as a failure, and the answer stays in the Evidence.
        $out.State = 'Failing'; $out.Summary = ('HTTP {0}' -f $status)
        $layers['HttpStatus'] = 'Fail'
        [void]$ev.Add(('Reachability (HTTP): the host answered with HTTP {0}. A web server is there, but the service behind it is failing.' -f $status))
        # FIX-6 (Part C): a 503 that the HTTP driver sent itself at an address AD publishes confirms that the pool behind it is not running
        # (D23): the address is authoritative and the stopped pool is observed, so that finding is Confirmed and carries the cause.
        $drv = Get-MspkiHttpDriverUnavailable -Http $http
        if ($drv) { [void]$ev.Add($drv) }
        if (-not $constructed) {
            if ($drv -and $conf -eq 'Referenced') { $conf = 'Confirmed' }
            $ff = & $mk 'Fail' 'HTTP_500' ('{0} endpoint {1} is reachable but failing: HTTP {2} (Failing). The application pool or the service behind this URL may be stopped.' -f $label, $n.Host, $status) @()
            if ($drv) { Add-MspkiConfirmedCause -Finding $ff -Cause 'ces-pool-stopped' -Evidence $drv }
            [void]$out.Findings.Add($ff)
        }
        return $out
    }
    if ($status -ge 300 -and $status -lt 400) {
        # A redirect (followed to the hop limit, or not followed) is an answer, but not proof that this service is behind it.
        $out.State = 'Redirected'; $out.Summary = ('HTTP {0}' -f $status)
        $layers['HttpStatus'] = 'Pass'
        $target = ''
        if ($null -ne $http.PSObject.Properties['RedirectNotFollowed']) { $target = [string]$http.RedirectNotFollowed }
        if (-not $target) { $lastHop = @($http.Hops) | Select-Object -Last 1; if ($null -ne $lastHop) { $target = [string]$lastHop.Location } }
        $to = ''; if ($target) { $to = ' to ' + $target }
        [void]$ev.Add(('Reachability (HTTP): the host answered with HTTP {0}{1}. A redirect does not show that the service is running.' -f $status, $to))
        if (-not $constructed) {
            [void]$out.Findings.Add((& $mk 'Information' 'HTTP_REDIRECT' ('{0} endpoint {1} redirects (HTTP {2}{3}); the service behind the redirect is not confirmed.' -f $label, $n.Host, $status, $to) @()))
        }
        return $out
    }
    if ($status -eq 403 -and -not $constructed -and $null -ne $info -and [string]$info.AuthName -eq 'Kerberos') {
        # Lab proof of FIX-5: an address published for Windows sign-in asks for it (HTTP 401). HTTP 403 is a refusal before any sign-in.
        $out.State = 'Failing'; $out.Summary = 'HTTP 403'
        $layers['HttpStatus'] = 'Fail'
        [void]$ev.Add('Reachability (HTTP): the host answered with HTTP 403 and offered no sign-in. An address for Windows sign-in answers an anonymous request with HTTP 401 and the offer to sign in.')
        $f = & $mk 'Warning' 'HTTP_401_403' ('{0} endpoint {1} refuses the request with HTTP 403 and does not ask for a sign-in, although it is published for Windows sign-in (Kerberos). A client that gets this answer cannot enroll through the address.' -f $label, $n.Host) @()
        $f.Notes = 'Seen from this computer: a rule for one network or one computer gives the same answer only there. The tool never signs in.'
        if ([string]$f.Status -eq 'Warning' -and [string]$f.Severity -in @('', 'None')) { $f.Severity = 'Medium' }
        Set-MspkiFindingRule -Finding $f -Rule 'ces-refuses-sign-in'
        [void]$out.Findings.Add($f)
        return $out
    }
    if ($status -eq 401 -or $status -eq 403) {
        # Reachable, authentication required. A service that wants Windows, certificate or user name authentication answers 401, but so
        # does a site-wide rule for every path, and 403 is what a WAF or "SSL required" returns: not proof of the service (audit 2 M2).
        $out.State = 'AuthRequired'; $out.Summary = ('HTTP {0}' -f $status)
        $layers['HttpStatus'] = 'Pass'
        [void]$ev.Add(('Reachability (HTTP): the host answered with HTTP {0}. Something answers at this URL; that it is the enrollment service is not confirmed.' -f $status))
        [void]$ev.Add(('Authentication required: yes (HTTP {0}); expected for an enrollment service that uses Windows, certificate or user name authentication, but a site-wide rule gives the same answer for any path' -f $status))
        [void]$ev.Add('Content: not checked (no body expected)')
        # BUILD-3 C3-01: for a published Kerberos endpoint a 401 with a Windows sign-in challenge, and for a client-certificate endpoint a
        # 403 (no certificate was offered), is exactly the answer the service gives an anonymous request. Still not proof of the service.
        $schemes = @(); if ($null -ne $http.PSObject.Properties['AuthSchemes']) { $schemes = @($http.AuthSchemes | Where-Object { $_ }) }
        if ($schemes.Count -gt 0) { [void]$ev.Add(('Sign-in offered (WWW-Authenticate): {0}' -f ($schemes -join ', '))) }
        $expected = $false
        if (-not $constructed -and $authText -eq 'Kerberos' -and $status -eq 401 -and @($schemes | Where-Object { $_ -match '^(Negotiate|Kerberos)$' }).Count -gt 0) { $expected = $true }
        if (-not $constructed -and $authText -eq 'client certificate' -and $status -eq 403) { $expected = $true }
        if ($expected) {
            $f = & $mk 'Information' 'HTTP_401_403' ('{0} endpoint {1} asks for sign-in (HTTP {2}), the expected answer of a {3} endpoint to an anonymous request; the tool does not sign in, so the service behind it is not confirmed.' -f $label, $n.Host, $status, $authText) @()
            $f.Notes = 'An anonymous request cannot see the service itself, and a site-wide rule, a WAF or an IP restriction could give the same answer. Whether clients can enrol here is proven only by an enrolment (see "Probable causes and next steps").'
            [void]$out.Findings.Add($f)
        }
        elseif (-not $constructed) {
            $f = & $mk 'Information' 'HTTP_401_403' ('{0} endpoint {1} is reachable, authentication required (HTTP {2}); the service behind it is not confirmed.' -f $label, $n.Host, $status) @()
            $f.Notes = 'An anonymous request cannot see the service itself, and the same answer comes from a removed service behind a site-wide rule, a WAF or an IP restriction.'
            [void]$out.Findings.Add($f)
        }
    }
    elseif ($script:MspkiRespondingStatus -notcontains $status) {
        $out.State = 'NotConfirmed'; $out.Summary = ('HTTP {0}' -f $status)
        $layers['HttpStatus'] = 'Warning'
        if (-not $constructed) {
            [void]$out.Findings.Add((& $mk 'Warning' $http.Code ('{0} endpoint {1} answered with HTTP {2}, which does not show that the service is running.' -f $label, $n.Host, $status) @()))
        }
        return $out
    }
    else {
        # The web service itself answered (a service page, or the 400/405 its endpoint gives a bare GET).
        $out.State = 'ConfirmedResponding'; $out.Responding = $true; $out.Summary = ('HTTP {0}' -f $status)
        $layers['HttpStatus'] = 'Pass'
        [void]$ev.Add(('Reachability (HTTP): the service answered with HTTP {0}' -f $status))
        [void]$ev.Add('Authentication required: no authentication challenge at this URL')
        $content = 'not checked (no body expected for HTTP {0})' -f $status
        $contentStatus = 'NotApplicable'
        if ($status -eq 200 -and $null -ne $http.Bytes) {
            # Only a valid service response is proof. A page that mentions "service" or "policy" can be any portal (audit 2 N4).
            $sr = Test-MspkiServiceResponseBody -Bytes $http.Bytes
            if ($sr.Valid) {
                $content = 'valid service response: {0} ({1}, {2} bytes)' -f $sr.Kind, $http.ContentType, $http.Bytes.Length; $contentStatus = 'Pass'
            }
            else {
                $content = 'not a valid service response: {0} ({1}, {2} bytes). Only a WSDL, a SOAP envelope or enrollment XML proves the service; a page that mentions the service does not.' -f $sr.Reason, $http.ContentType, $http.Bytes.Length
                $contentStatus = 'Warning'
            }
        }
        [void]$ev.Add(('Content: {0}' -f $content))
        $layers['ContentStatus'] = $contentStatus
        $msg = '{0} endpoint {1} responds (HTTP {2}; reachable). Classification: {3}; ConfirmedResponding.' -f $label, $n.Host, $status, $origin
        if ($constructed) { $msg += ' A service answers at this constructed URL; that it serves this CA is not confirmed.' }
        if ($contentStatus -eq 'Warning') {
            # A 200 that is not a valid service response is not proof of the service: something answers, nothing more (inferred).
            $out.State = 'NotConfirmed'; $out.Responding = $false
            $conf = 'Inferred'
            $msg = '{0} endpoint {1} answers HTTP {2}, but the answer is not a valid service response (WSDL or SOAP), so the service is not confirmed. Classification: {3}.' -f $label, $n.Host, $status, $origin
            [void]$out.Findings.Add((& $mk 'Warning' 'CONTENT_WRONG_TYPE' $msg @()))
        }
        else {
            if (-not $constructed) { $conf = 'Confirmed' }
            [void]$out.Findings.Add((& $mk 'Pass' 'OK' $msg @()))
        }
    }

    if ($n.Scheme -eq 'http' -and $out.State -in @('ConfirmedResponding', 'AuthRequired')) {
        $sev = 'Medium'; $st = 'Warning'
        $authName = ''
        if ($null -ne $info) { $authName = [string]$info.AuthName }
        if ($authName -match 'UserName') { $sev = 'High'; $st = 'Fail' }
        $pev = @(('Classification: {0}' -f $origin), ('URL: {0}' -f $Url), ('Authentication type: {0}' -f $(if ($authName) { $authName } else { 'unknown' })),
            ('The service answered over plain HTTP (HTTP {0}).' -f $status))
        $rs = Resolve-MspkiScopeStatus -Status $st -Scope $Lead.Scope
        if ($rs.Capped) { $st = $rs.Status; $sev = $rs.Severity; $pev += $rs.Evidence }
        $risk = New-MspkiFinding -Stage 'Probe' -Category $category -Role $role -Target $n.Host -Endpoint $Url -RelatedCA $related -Status $st -StatusCode 'CONFIG_RISK' `
            -Severity $sev -Confidence $conf -Sources @($Lead.Sources) -Scope $Lead.Scope -Layers @{ DiscoveryStatus = 'Pass'; TlsStatus = 'NotApplicable'; HttpStatus = 'Pass' } `
            -Message ('The {0} endpoint {1} is served over HTTP, not HTTPS, so requests and responses are not protected by TLS.' -f $kind, $n.Host) -Evidence $pev `
            -Remediation 'Review only: no change is made or suggested automatically.' `
            -Notes 'Enrollment web services that are reachable over HTTP can expose credentials and enrollment traffic and are a known target for relaying attacks. Whether HTTPS is also offered is shown by the other variant of this URL.'
        [void]$out.Findings.Add($risk)
    }
    return $out
}

function Test-MspkiEnrollmentPlainHttp {
    <#
    .SYNOPSIS
    BUILD-3 C3-13: asks the plain-HTTP variant of one published HTTPS CES/CEP address (same host and path, port 80; anonymous GET after a
    TCP check). A Windows sign-in challenge or a service answer over HTTP is the relay exposure behind ESC8 (KB5005413): Warning
    CONFIG_RISK. A closed port, "SSL required" (403) or no such path returns nothing. Extended Protection itself cannot be seen anonymously.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Lead, [Parameter(Mandatory = $true)][string]$Url, [AllowNull()]$Inventory = $null, [int]$TimeoutSeconds = 5)
    $n = ConvertTo-MspkiNormalizedUrl -Url $Url
    if (-not $n.Valid -or $n.Scheme -ne 'https' -or -not $n.Host) { return @() }
    $ms = [Math]::Max(1000, $TimeoutSeconds * 1000)
    $tcp = Test-MspkiTcpPort -HostName $n.Host -Port 80 -TimeoutMs $ms
    if ($tcp.Status -ne 'Pass') { return @() }
    $u = [Uri]$Url
    $plain = 'http://{0}{1}' -f $n.Host, $u.PathAndQuery
    $http = Invoke-MspkiHttpGet -Url $plain -TimeoutMs $ms -MaxRedirects 0 -DiscardBody
    $st = [int]$http.HttpStatus
    $schemes = @(); if ($null -ne $http.PSObject.Properties['AuthSchemes']) { $schemes = @($http.AuthSchemes | Where-Object { $_ }) }
    $signIn = ($st -eq 401 -and @($schemes | Where-Object { $_ -match '^(Negotiate|NTLM|Kerberos)$' }).Count -gt 0)
    $serviceAnswer = @(200, 400, 405) -contains $st
    if (-not $signIn -and -not $serviceAnswer) { return @() }
    $info = Get-MspkiEnrollmentAuthInfo -Inventory $Inventory -Url $Url
    $auth = $(if ($null -ne $info) { Get-MspkiEnrollmentAuthText -AuthName ([string]$info.AuthName) } else { 'unknown' })
    $kind = $Lead.Kind
    $sev = 'Medium'; $sta = 'Warning'
    if ($auth -eq 'user name and password' -and $serviceAnswer) { $sev = 'High'; $sta = 'Fail' }
    $ev = @(('Published address: {0}' -f $Url), ('Plain-HTTP variant asked: {0} -> HTTP {1}' -f $plain, $st), ('Authentication type: {0}' -f $auth))
    if ($schemes.Count -gt 0) { $ev += ('Sign-in offered over HTTP (WWW-Authenticate): {0}' -f ($schemes -join ', ')) }
    $ev += 'Extended Protection for Authentication cannot be seen by an anonymous request; over plain HTTP it cannot protect anything (there is no TLS channel to bind the sign-in to).'
    $rs = Resolve-MspkiScopeStatus -Status $sta -Scope $Lead.Scope
    if ($rs.Capped) { $sta = $rs.Status; $sev = $rs.Severity; $ev += $rs.Evidence }
    $what = $(if ($signIn) { 'offers Windows sign-in ({0})' -f ($schemes -join ', ') } else { 'answers (HTTP {0})' -f $st })
    $f = New-MspkiFinding -Stage 'Probe' -Category $kind -Role $(if ($kind -eq 'CEP') { 'CEPEndpoint' } else { 'CESEndpoint' }) -Target $n.Host -Endpoint $plain -RelatedCA (@($Lead.RelatedCAs) -join ', ') `
        -Status $sta -StatusCode 'CONFIG_RISK' -Severity $sev -Confidence 'Confirmed' -Sources @(@($Lead.Sources) + 'HTTP:PlainVariant') -Scope $Lead.Scope `
        -Layers @{ DiscoveryStatus = 'Pass'; TcpStatus = 'Pass'; TlsStatus = 'NotApplicable'; HttpStatus = 'Pass' } `
        -Message ('The {0} endpoint {1} is served over HTTP, not HTTPS, as well: the plain-HTTP variant of its published address {2} without TLS, so a Windows sign-in captured elsewhere can be relayed to it (ESC8) and requests travel unprotected.' -f $kind, $n.Host, $what) `
        -Evidence $ev -Remediation 'Review only: no change is made or suggested automatically.' `
        -Notes 'Microsoft (KB5005413): HTTPS only with "Require SSL", Extended Protection "Required" in IIS and policyEnforcement="Always" in the service''s web.config, and no HTTP binding.'
    # FIX-6 (A6B-08, D23): the Windows sign-in challenge over HTTP is the fault itself (the repair requires SSL and Extended Protection on
    # the Windows sign-in applications). A service answer without a challenge (user name and password, client certificate) is not this cause.
    if ($signIn) { Add-MspkiConfirmedCause -Finding $f -Cause 'enrollment-web-windows-signin-http' -Evidence ('{0} answered an anonymous request over plain HTTP with HTTP 401 and a Windows sign-in challenge ({1}) in this run.' -f $plain, ($schemes -join ', ')) }
    return @($f)
}

function Invoke-MspkiEnrollmentServiceAnalysis {
    <#
    .SYNOPSIS
    Registers CEP and CES leads (policy, AD and constructed candidates), probes each one and reports every result
    with its classification. Constructed candidates that do not answer are reported together in one finding.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]$Discovery,
        [int]$TimeoutSeconds = 5,
        [switch]$SkipNetwork
    )
    $findings = New-Object System.Collections.ArrayList
    $inv = $Discovery.Inventory
    $null = Register-MspkiEnrollmentLead -Inventory $inv -SkipNetwork:$SkipNetwork
    $leads = @(Get-MspkiLead | Where-Object { $_.Kind -eq 'CES' -or $_.Kind -eq 'CEP' })
    $silent = New-Object System.Collections.ArrayList
    $untested = [ordered]@{}   # host -> { Lines; Codes; CAs }: standard addresses that could not be asked at all (TLS to the host fails)
    # FIX-2 B3 (N1-07, owner decision D12): standard addresses that answer 401 (sign-in required) are found and answering; they are not
    # tested further and the tool never signs in. host -> { Lines; Kinds; CAs }. Other answers on the same host are kept to show
    # whether the 401 is specific to these paths (a site-wide sign-in rule would answer 401 everywhere).
    $authReq = [ordered]@{}
    $hostOther = @{}
    $responding = 0
    $cepOnCes = [ordered]@{}   # BUILD-3 C3-03: host of a published CES -> { Rows; CAs }: the standard CEP addresses tried there
    foreach ($lead in $leads) {
        $onCes = (@($lead.Sources) -contains 'Constructed:CESHost')
        foreach ($url in @($lead.Variants)) {
            $r = Test-MspkiEnrollmentEndpoint -Lead $lead -Url $url -Inventory $inv -TimeoutSeconds $TimeoutSeconds -SkipNetwork:$SkipNetwork
            if ($onCes) {
                $h = (ConvertTo-MspkiNormalizedUrl -Url $url).Host
                if (-not $cepOnCes.Contains($h)) { $cepOnCes[$h] = @{ Rows = (New-Object System.Collections.ArrayList); CAs = (New-Object System.Collections.ArrayList) } }
                [void]$cepOnCes[$h].Rows.Add([pscustomobject]@{ Url = $url; State = [string]$r.State; Summary = [string]$r.Summary })
                foreach ($rc in @($lead.RelatedCAs)) { if ($rc -and $cepOnCes[$h].CAs -notcontains $rc) { [void]$cepOnCes[$h].CAs.Add($rc) } }
                continue
            }
            foreach ($f in $r.Findings) { [void]$findings.Add($f) }
            # BUILD-3 C3-13: the plain-HTTP variant of a published https address (never with -SkipNetwork, never for constructed candidates;
            # only when HTTPS itself answered at the HTTP level, so a host whose TLS fails is not asked twice).
            if (-not $SkipNetwork -and $r.Origin -ne 'ConstructedCandidate' -and @('ConfirmedResponding', 'AuthRequired', 'Redirected', 'Failing') -contains [string]$r.State -and ([string]$url).StartsWith('https://', [System.StringComparison]::OrdinalIgnoreCase)) {
                foreach ($f in @(Test-MspkiEnrollmentPlainHttp -Lead $lead -Url $url -Inventory $inv -TimeoutSeconds $TimeoutSeconds)) { [void]$findings.Add($f) }
            }
            if ($r.Origin -eq 'ConstructedCandidate') {
                if ($r.Responding) { $responding++ }
                elseif ($r.State -eq 'NotConfirmed' -and [string]$r.Summary -like 'TLS *') {
                    # FIX-1 item 2.3 (PD-6): the port is open but TLS fails, so no request was sent. That is "could not test", not
                    # "nothing there": these services answer over HTTPS only.
                    $h = (ConvertTo-MspkiNormalizedUrl -Url $url).Host
                    if (-not $untested.Contains($h)) { $untested[$h] = @{ Lines = (New-Object System.Collections.ArrayList); Codes = (New-Object System.Collections.ArrayList); CAs = (New-Object System.Collections.ArrayList) } }
                    [void]$untested[$h].Lines.Add(('{0}: not tested ({1})' -f $url, $r.Summary))
                    $tc = ([string]$r.Summary).Substring(4).Trim(); if ($untested[$h].Codes -notcontains $tc) { [void]$untested[$h].Codes.Add($tc) }
                    foreach ($rc in @($lead.RelatedCAs)) { if ($rc -and $untested[$h].CAs -notcontains $rc) { [void]$untested[$h].CAs.Add($rc) } }
                }
                elseif ($r.State -eq 'AuthRequired' -and [string]$r.Summary -eq 'HTTP 401') {
                    $h = (ConvertTo-MspkiNormalizedUrl -Url $url).Host
                    if (-not $authReq.Contains($h)) { $authReq[$h] = @{ Lines = (New-Object System.Collections.ArrayList); Kinds = (New-Object System.Collections.ArrayList); CAs = (New-Object System.Collections.ArrayList) } }
                    [void]$authReq[$h].Lines.Add(('{0}: HTTP 401, sign-in required (not tested further; no credentials sent)' -f $url))
                    $kn = '{0} ({1})' -f $lead.Kind, $(if ($url -match '_(Kerberos|UsrPwd|Certificate)/') { $Matches[1] } else { 'standard path' })
                    if ($authReq[$h].Kinds -notcontains $kn) { [void]$authReq[$h].Kinds.Add($kn) }
                    foreach ($rc in @($lead.RelatedCAs)) { if ($rc -and $authReq[$h].CAs -notcontains $rc) { [void]$authReq[$h].CAs.Add($rc) } }
                }
                elseif ($r.State -ne 'NotTested') {
                    [void]$silent.Add(('{0}: {1}' -f $url, (Get-MspkiEnrollmentStateText -State ([string]$r.State) -Summary ([string]$r.Summary))))
                    $h = (ConvertTo-MspkiNormalizedUrl -Url $url).Host
                    if (-not $hostOther.ContainsKey($h)) { $hostOther[$h] = New-Object System.Collections.ArrayList }
                    [void]$hostOther[$h].Add([string]$r.Summary)
                }
            }
        }
    }
    foreach ($h in $cepOnCes.Keys) {
        $u = $cepOnCes[$h]
        $cas = (@($u.CAs) -join ', ')
        $nameOf = {
            param([string]$Url)
            if ($Url -match 'KeyBasedRenewal_ADPolicyProvider_CEP_Certificate') { return 'key-based renewal (client certificate)' }
            if ($Url -match 'ADPolicyProvider_CEP_(\w+)/') { return (Get-MspkiEnrollmentAuthText -AuthName $Matches[1]) }
            return 'standard path'
        }
        $parts = @(); $failing = @(); $lines = @()
        foreach ($row in $u.Rows) {
            $nm = & $nameOf $row.Url
            $lines += ('{0}: {1}' -f $row.Url, (Get-MspkiEnrollmentStateText -State ([string]$row.State) -Summary ([string]$row.Summary)))
            switch ($row.State) {
                'ConfirmedResponding' { $parts += ('{0} answers ({1})' -f $nm, $row.Summary) }
                'AuthRequired' { $parts += ('{0} asks for sign-in ({1})' -f $nm, $row.Summary) }
                'Redirected' { $parts += ('{0} redirects ({1})' -f $nm, $row.Summary) }
                'Failing' { $failing += ('{0} fails ({1})' -f $nm, $row.Summary) }
            }
        }
        $ev = @('Classification: ConstructedCandidate (a standard Microsoft CEP path on a host that a published CES address names; anonymous GET, no sign-in)') + $lines
        $cepNote = 'CEP addresses are not in Active Directory: Windows keeps them in each client''s enrollment policy (Group Policy or local), and a computer of this forest cannot list its own forest''s CEP there (same policy ID as the Active Directory policy). Whether clients use these addresses cannot be seen from here.'
        if ($failing.Count -gt 0) {
            [void]$findings.Add((New-MspkiFinding -Stage 'Probe' -Category 'CEP' -Role 'CEPEndpoint' -Target $h -RelatedCA $cas -Status 'Warning' -StatusCode 'HTTP_500' -Severity 'Medium' `
                -Confidence 'Inferred' -Sources 'Constructed:CESHost' -Scope 'Local' -Layers @{ DiscoveryStatus = 'Pass'; DnsStatus = 'Pass'; TcpStatus = 'Pass'; HttpStatus = 'Fail' } `
                -Message ('The enrollment policy service (CEP) on {0}, the host of the published CES of {1}, is installed but failing: {2}. Clients that use it cannot get their certificate templates.' -f $h, $cas, ($failing -join '; ')) `
                -Evidence ($ev + @($(if ($parts.Count) { 'Also: ' + ($parts -join '; ') }))) -Notes ('A 5xx answer at the exact standard CEP path means a web server is there and the service behind it fails (for example its application pool is stopped). ' + $cepNote)))
        }
        elseif ($parts.Count -gt 0) {
            [void]$findings.Add((New-MspkiFinding -Stage 'Probe' -Category 'CEP' -Role 'CEPEndpoint' -Target $h -RelatedCA $cas -Status 'Information' -StatusCode 'OK' `
                -Confidence 'Inferred' -Sources 'Constructed:CESHost' -Scope 'Local' -Layers @{ DiscoveryStatus = 'Pass'; DnsStatus = 'Pass'; TcpStatus = 'Pass'; HttpStatus = 'Pass' } `
                -Message ('The enrollment policy service (CEP) answers at its standard addresses on {0}, the host of the published CES of {1}: {2}. Not tested further (no sign-in); CEP addresses are not in Active Directory, so whether clients use them cannot be seen from here.' -f $h, $cas, ($parts -join '; ')) `
                -Evidence $ev -Notes $cepNote))
        }
        elseif ($u.Rows.Count -gt 0 -and @($u.Rows | Where-Object { [string]$_.Summary -match '^(DNS|TCP|TLS) ' }).Count -eq $u.Rows.Count) {
            # LAB-7: no request reached the host (name, port or TLS failed), so "no policy service answered" would claim a check that was not made.
            [void]$findings.Add((New-MspkiFinding -Stage 'Probe' -Category 'CEP' -Role 'CEPEndpoint' -Target $h -RelatedCA $cas -Status 'Skipped' -StatusCode 'NOT_APPLICABLE' `
                -Confidence 'Inferred' -Sources 'Constructed:CESHost' -Scope 'Local' -Layers @{ DiscoveryStatus = 'Pass' } `
                -Message ('The enrollment policy service (CEP) on {0} could not be asked: this computer gets no working secure connection to that host, which is also the host of the published CES of {1}. Whether a policy service runs there is not known.' -f $h, $cas) `
                -Evidence $ev -Notes ('Repair the connection first (see the CES finding of this host), then run the check again. ' + $cepNote)))
        }
        else {
            [void]$findings.Add((New-MspkiFinding -Stage 'Probe' -Category 'CEP' -Role 'CEPEndpoint' -Target $h -RelatedCA $cas -Status 'NotApplicable' -StatusCode 'NOT_DISCOVERED' `
                -Confidence 'Inferred' -Sources 'Constructed:CESHost' -Scope 'Local' -Layers @{ DiscoveryStatus = 'Pass' } `
                -Message ('No enrollment policy service (CEP) answered at the standard addresses on {0}, the host of the published CES of {1}.' -f $h, $cas) `
                -Evidence $ev -Notes ('The policy service may run on another host or under other paths, which this tool does not search for. ' + $cepNote)))
        }
    }
    foreach ($h in $untested.Keys) {
        $u = $untested[$h]
        [void]$findings.Add((New-MspkiFinding -Stage 'Probe' -Category 'CES' -Role 'CESEndpoint' -Target $h -RelatedCA (@($u.CAs) -join ', ') -Status 'Skipped' -StatusCode 'NOT_TESTED' `
            -Confidence 'Confirmed' -Sources 'Constructed:CAHost' -Scope 'Local' -Layers @{ DiscoveryStatus = 'Pass'; DnsStatus = 'Pass'; TcpStatus = 'Pass'; TlsStatus = 'Fail' } `
            -Message ('Enrollment web services (CES and CEP) could not be tested on the CA host {0}: HTTPS on this host does not work from this computer ({1}), and these services answer over HTTPS only. Whether they are installed there is not known.' -f $h, (@($u.Codes) -join ', ')) `
            -Evidence (@('Classification: ConstructedCandidate', ('{0} standard Microsoft address(es) on this Enterprise CA host could not be asked: the port accepts connections, the TLS handshake fails, so no request was sent.' -f $u.Lines.Count)) + @($u.Lines)) `
            -Notes '"Could not test" is not "not found": a role service may well be installed on this host. Repair HTTPS on the host (see the TLS finding for it), or ask the owner of the host which AD CS role services it carries. An enrollment service that nothing publishes (no address in Active Directory or in policy) is not used by clients.'))
    }
    $signIn = 0
    foreach ($h in $authReq.Keys) {
        $u = $authReq[$h]
        $signIn += $u.Lines.Count
        $other = @($hostOther[$h] | Where-Object { $_ })
        $ev = @('Classification: ConstructedCandidate (a standard Microsoft path on the host of an Enterprise CA found in AD)') + @($u.Lines)
        if ($other.Count -gt 0) { $ev += ('Other standard paths on this host answered {0}: the sign-in request is specific to the paths above, not a site-wide rule.' -f ((@($other) | Select-Object -Unique) -join ', ')) }
        else { $ev += 'No other standard path on this host gave a different answer, so a site-wide sign-in rule cannot be told apart from the services themselves.' }
        $ev += 'Published in Active Directory (msPKI-Enrollment-Servers) or in enrollment policy on this computer: no (a published address is tested as such, not as a constructed candidate).'
        $cesKinds = @($u.Kinds | Where-Object { $_ -like 'CES*' }); $cepKinds = @($u.Kinds | Where-Object { $_ -like 'CEP*' })
        $cat = $(if ($cesKinds.Count -gt 0) { 'CES' } else { 'CEP' })
        [void]$findings.Add((New-MspkiFinding -Stage 'Probe' -Category $cat -Role $(if ($cat -eq 'CES') { 'CESEndpoint' } else { 'CEPEndpoint' }) -Target $h -RelatedCA (@($u.CAs) -join ', ') `
            -Status 'Information' -StatusCode 'HTTP_401_403' -Confidence 'Inferred' -Sources 'Constructed:CAHost' -Scope 'Local' `
            -Layers @{ DiscoveryStatus = 'Pass'; DnsStatus = 'Pass'; TcpStatus = 'Pass'; TlsStatus = 'Pass'; HttpStatus = 'Pass' } `
            -Message ('Enrollment web services found answering on the CA host {0}: {1} ask for sign-in (HTTP 401) at their standard addresses; not tested further. Nothing in Active Directory or in policy on this computer publishes them, so nothing found here sends clients to them (policy on other computers is not seen).' -f $h, (@($u.Kinds) -join ', ')) `
            -Evidence $ev `
            -Notes 'By design, an enrollment endpoint that asks for sign-in is reported as found and answering, and is not tested further; the tool never sends credentials to it. An installed but unpublished CES or CEP on a CA host is often a leftover or a pilot: decide whether to publish it or remove the role service.'))
    }
    if ($silent.Count -gt 0) {
        $answered = $(if ($signIn -gt 0) { '{0} answered, {1} of them asking for sign-in (reported separately)' -f ($responding + $signIn), $signIn } else { '{0} answered' -f $responding })
        [void]$findings.Add((New-MspkiFinding -Stage 'Probe' -Category 'CES' -Role 'CESEndpoint' -Target 'Constructed candidates' -Status 'NotApplicable' -StatusCode 'NOT_DISCOVERED' `
            -Confidence 'Inferred' -Sources 'Constructed:CAHost' -Scope 'Local' -Layers @{ DiscoveryStatus = 'Pass' } `
            -Message ('{0} constructed CEP/CES candidate URL(s) on Enterprise CA hosts did not answer as a working service; {1}.' -f $silent.Count, $answered) `
            -Evidence (@('Classification: ConstructedCandidate', 'Standard Microsoft paths were tried only on hosts of Enterprise CAs found in AD (anonymous GET).') + @($silent)) `
            -Notes 'A CES or CEP on another host, or with another name, cannot be found this way. CES URLs normally come from Active Directory and CEP URLs from policy on this computer.'))
    }
    # BUILD-3 C3-05: the account behind each published CES (its SPN, state and delegation to the CA), read from AD.
    # With -SkipNetwork this stage contacts nothing (the CES addresses above were not probed either).
    if (-not $SkipNetwork -and @($inv.EnterpriseCAs | Where-Object { $null -ne $_ } | ForEach-Object { @($_.EnrollmentServers) } | Where-Object { $_ -and $_.Url }).Count -gt 0) {
        try { foreach ($f in @(Test-MspkiCesServiceAccount -Inventory $inv -TimeoutSeconds $TimeoutSeconds)) { [void]$findings.Add($f) } }
        catch [System.OperationCanceledException] { throw }
        catch {
            [void]$findings.Add((New-MspkiErrorFinding -ErrorInfo (Get-MspkiErrorInfo $_) -Category 'CES' -Target 'CES service accounts' -Sources @('AD:GC:servicePrincipalName') -Scope 'Local' -Action 'reading the accounts behind the published CES addresses' -Stage 'Analysis'))
        }
    }
    $cepConfigured = @($inv.CepPolicies | Where-Object { $_ -and $_.IsWebService }).Count
    if ($cepConfigured -eq 0) {
        [void]$findings.Add((New-MspkiFinding -Stage 'Discovery' -Category 'CEP' -Role 'Computer' -Target 'Enrollment policy servers' -Status 'NotApplicable' -StatusCode 'NOT_CONFIGURED' `
            -Confidence 'Confirmed' -Sources @('Policy:CEP:HKLM', 'Policy:CEP:HKCU', 'Local:CEP:HKLM', 'Local:CEP:HKCU') -Scope 'Local' -Layers @{ DiscoveryStatus = 'Pass' } `
            -Message 'No enrollment policy web service (CEP) is configured on this computer by policy or local settings.' `
            -Evidence @('Registry keys read: ...\Cryptography\PolicyServers under HKLM and HKCU (Policies and local settings).', 'A policy URL that is not http(s) (the Active Directory policy) is not a CEP web service.') `
            -Notes 'CEP URLs only appear if policy or settings on this computer point to them. A CEP used by other computers is not visible from here.'))
    }
    $adCes = @($leads | Where-Object { $_.Kind -eq 'CES' -and (Get-MspkiEnrollmentOrigin -Lead $_) -eq 'Discovered' }).Count
    if ($adCes -eq 0 -and @($inv.EnterpriseCAs).Count -gt 0) {
        [void]$findings.Add((New-MspkiFinding -Stage 'Discovery' -Category 'CES' -Role 'CESEndpoint' -Target 'msPKI-Enrollment-Servers' -Status 'NotApplicable' -StatusCode 'NOT_DISCOVERED' `
            -Confidence 'Confirmed' -Sources 'AD:EnrollmentServices:msPKI-Enrollment-Servers' -Scope 'Local' -Layers @{ DiscoveryStatus = 'Pass' } `
            -Message 'No Enrollment Web Service (CES) URL is published on the Enrollment Services objects of the Enterprise CAs.' `
            -Evidence @(('Enterprise CAs checked: {0}' -f @($inv.EnterpriseCAs).Count)) -Notes 'This is normal when CES is not used.'))
    }
    # LAB-7 (seen live): as for the CRL and CA certificate addresses, what the web server says about itself tells a stopped service from a blocked port.
    try { $null = Add-MspkiWebSiteStateEvidence -Findings @($findings) -Inventory $inv -TimeoutSeconds $TimeoutSeconds -SkipNetwork:$SkipNetwork }
    catch {
        if ($_.Exception -is [System.OperationCanceledException]) { throw }
        Write-MspkiLog -Level Warning -Message ('Web site state of the enrolment servers not read: {0}' -f $_.Exception.Message)
    }
    return , $findings.ToArray()
}
