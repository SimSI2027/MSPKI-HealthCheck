# Watch-list (LAB-5): the user lists addresses (-WatchAddress); for each one the run reads the certificate that address presents and
# reports its subject, alternative names, issuer chain, expiry, chain trust from this computer and whether the name used matches.
# Read-only: one TLS handshake per address through the Probes layer (Test-MspkiTlsEndpoint: cached, time-limited). The connection is
# never rejected, so the certificate can always be read; nothing is sent but the handshake (no HTTP request, no sign-in, no client certificate).
# An address the user lists is the user's explicit input, not discovery (docs/REQUIREMENTS.md WL-01 to WL-06). As for every handshake,
# the Windows chain engine may itself fetch a missing CA certificate named in the server certificate (CLAUDE.md rule 4, the limit).

# The server certificate's warning window: the same 30 days the run uses for this computer's own certificates (LocalEvidence). The CAs
# in the chain are graded with the CA thresholds (RootCa* / IssuingCa*).
$script:MspkiWatchServerWarningDays = 30

function ConvertTo-MspkiWatchTarget {
    <#
    .SYNOPSIS
    Reads one watch-list address: host, host:port, [IPv6]:port, an IP address, or an https:// URL (the path is ignored). Returns
    { Address; Host; Port; IsIp; Valid; Reason; Url }. Anything else (another scheme, a user name or password in the address, a port
    outside 1-65535, text that is not a host name) is refused with a reason, and nothing is contacted for it.
    #>
    [CmdletBinding()]
    param([AllowNull()][AllowEmptyString()][string]$Address)
    $a = ([string]$Address).Trim()
    $o = [ordered]@{ Address = $a; Host = ''; Port = 443; IsIp = $false; Valid = $false; Reason = ''; Url = '' }
    if (-not $a) { $o.Reason = 'The address is empty.'; return [pscustomobject]$o }
    $h = ''; $portText = ''
    if ($a -match '^[A-Za-z][A-Za-z0-9+.-]*://') {
        $u = $null
        if (-not [System.Uri]::TryCreate($a, [System.UriKind]::Absolute, [ref]$u)) { $o.Reason = 'The address is not a valid URL.'; return [pscustomobject]$o }
        if ($u.UserInfo) {
            # Never keep a user name or password the user typed into the address (CLAUDE.md rule 7).
            $o.Address = $u.Scheme + '://(removed)@' + $u.Authority + $u.PathAndQuery
            $o.Reason = 'The address holds a user name or password. It was not used and nothing was sent; list the address without them.'
            return [pscustomobject]$o
        }
        if ($u.Scheme -ne 'https') {
            $o.Reason = ('Only TLS addresses are watched (https:// or host[:port]); a {0}:// address is not read.' -f $u.Scheme)
            # FIX-9 (L5-G3): a plain-HTTP SCEP service address has no certificate to read, but the NDES stage may still use it.
            if (Test-MspkiNdesServiceUrl $a) { $o.Reason += ' As a SCEP service address it is still used to confirm an NDES host: see the NDES findings.' }
            return [pscustomobject]$o
        }
        $h = $u.Host.Trim('[', ']')
        $portText = [string]$u.Port
    }
    elseif ($a -match '^\[([0-9A-Fa-f:.%]+)\](?::(\d+))?$') { $h = $Matches[1]; $portText = $Matches[2] }
    elseif ($a -match '^([^:\s/\[\]@]+)(?::(\d+))?$') { $h = $Matches[1]; $portText = $Matches[2] }
    else {
        $ip6 = $null
        if ([System.Net.IPAddress]::TryParse($a, [ref]$ip6) -and $ip6.AddressFamily -eq [System.Net.Sockets.AddressFamily]::InterNetworkV6) { $h = $a }
        else { $o.Reason = 'The address is not a host name, an IP address or an https:// address.'; return [pscustomobject]$o }
    }
    if ($portText) {
        $p = 0
        if (-not [int]::TryParse($portText, [ref]$p) -or $p -lt 1 -or $p -gt 65535) { $o.Reason = ('The port {0} is outside 1 to 65535.' -f $portText); return [pscustomobject]$o }
        $o.Port = $p
    }
    $ip = $null
    if ([System.Net.IPAddress]::TryParse($h, [ref]$ip) -and ($h -match ':' -or $h -match '^\d{1,3}(\.\d{1,3}){3}$')) {
        $o.IsIp = $true; $o.Host = $ip.ToString()
    }
    else {
        $n = $h.TrimEnd('.').ToLowerInvariant()
        if ($n.Length -gt 253 -or $n -notmatch '^[a-z0-9_]([a-z0-9_-]{0,62})(\.[a-z0-9_]([a-z0-9_-]{0,62}))*$') { $o.Reason = 'The address is not a valid host name.'; return [pscustomobject]$o }
        $o.Host = $n
    }
    $hostPart = $(if ($o.IsIp -and $o.Host -match ':') { '[' + $o.Host + ']' } else { $o.Host })
    $o.Url = 'https://{0}:{1}/' -f $hostPart, $o.Port
    $o.Valid = $true
    return [pscustomobject]$o
}

function Get-MspkiWatchedCertificateResult {
    <#
    .SYNOPSIS
    Grades one watched address from its TLS probe result (pure). Returns { Row; Finding }. Row: what the address presents (subject,
    DNS and IP alternative names, the chain server first, days left, chain trust and name match from this computer, every problem).
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]$Target,
        [Parameter(Mandatory = $true)]$Tls,
        [Parameter(Mandatory = $true)][hashtable]$Thresholds,
        [datetime]$Now = (Get-MspkiUtcNow)
    )
    $nowUtc = $Now.ToUniversalTime()
    $row = [ordered]@{
        Address = [string]$Target.Address; Host = [string]$Target.Host; Port = [int]$Target.Port; Url = [string]$Target.Url; Valid = $true; Reason = ''
        Contacted = $true; Status = ''; Code = [string]$Tls.Code; Protocol = [string]$Tls.Protocol
        Subject = ''; Issuer = ''; Thumbprint = ''; SerialNumber = ''; NotBefore = ''; NotAfter = ''; DaysLeft = $null
        DnsNames = @(); IpAddresses = @(); Chain = @(); ChainTrusted = $null; ChainErrors = @()
        NameUsed = [string]$Target.Host; NameMatch = $null; MatchedBy = ''; Problems = @(); ElapsedMs = [int64]$Tls.ElapsedMs; FindingId = ''
    }
    # Not $target: PowerShell names ignore case and $Target is the parameter.
    $findingTarget = 'Watched address {0}' -f $Target.Address
    $sources = @('User:WatchAddress', 'TLS:Handshake')
    $leaf = $null
    if ($null -ne $Tls.PSObject.Properties['ServerCertificate']) { $leaf = $Tls.ServerCertificate }
    # PQC-1: the certificate a watched address presents, for the Quantum Readiness inventory (stage 4 evidence).
    if ($null -ne $leaf) { Add-MspkiCryptoSighting -Touchpoint 'WatchList' -Role 'TLS' -Address ([string]$Target.Address) -Certificate $leaf }

    if ($null -eq $leaf) {
        $code = [string]$Tls.Code
        if ($code -notin @('DNS_FAIL', 'TCP_FAIL', 'TIMEOUT', 'TLS_HANDSHAKE_FAIL')) { $code = 'TLS_HANDSHAKE_FAIL' }
        $slowName = ($null -ne $Tls.PSObject.Properties['NameTimedOut'] -and [bool]$Tls.NameTimedOut)
        $why = switch ($code) {
            'DNS_FAIL' { 'the name does not resolve on this computer' }
            'TCP_FAIL' { 'no TCP connection to port {0}' -f $Target.Port }
            'TIMEOUT' { if ($slowName) { 'the name server did not answer for {0} in time' -f $Target.Host } else { 'no answer on port {0} in time' -f $Target.Port } }
            default { 'the TLS handshake did not complete' }
        }
        $layers = @{ DiscoveryStatus = 'NotApplicable' }
        switch ($code) {
            'DNS_FAIL' { $layers.DnsStatus = 'Fail' }
            'TCP_FAIL' { $layers.TcpStatus = 'Fail' }
            'TIMEOUT' { if ($slowName) { $layers.DnsStatus = 'Timeout' } else { $layers.TcpStatus = 'Timeout' } }
            default { $layers.TcpStatus = 'Pass'; $layers.TlsStatus = 'Fail' }
        }
        $row.Status = 'Warning'; $row.Code = $code
        $row.Problems = @(('the certificate could not be read: {0}' -f $why))
        $ev = @(('Address: {0} (port {1})' -f $Target.Url, $Target.Port), ('Result: {0}' -f $code))
        if ($Tls.Error) { $ev += ('Error: {0}' -f $Tls.Error) }
        $f = New-MspkiFinding -Stage 'Probe' -Category 'Identity' -Role 'Unknown' -Target $findingTarget -Endpoint $Target.Url -Status 'Warning' -StatusCode $code `
            -Confidence 'Confirmed' -Sources $sources -Scope 'Unknown' -Severity 'Low' -Rule 'watch-address-unreadable' -Layers $layers `
            -Message ('The certificate of the watched address {0} could not be read: {1}.' -f $Target.Address, $why) -Evidence $ev `
            -Notes 'A watched address is one you listed. Nothing else in the run depends on it; this result never stops the run.'
        $row.FindingId = $f.Id
        return [pscustomobject]@{ Row = [pscustomobject]$row; Finding = $f }
    }

    # What the address presents.
    $row.Subject = $leaf.Subject; $row.Issuer = $leaf.Issuer; $row.Thumbprint = $leaf.Thumbprint; $row.SerialNumber = $leaf.SerialNumber
    $row.NotBefore = $leaf.NotBefore.ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ')
    $row.NotAfter = $leaf.NotAfter.ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ')
    $row.DaysLeft = [int][math]::Floor(($leaf.NotAfter.ToUniversalTime() - $nowUtc).TotalDays)
    $row.DnsNames = @(Get-MspkiCertificateDnsName -Certificate $leaf)
    $row.IpAddresses = @(Get-MspkiCertificateIpAddress -Certificate $leaf)
    $certs = @($Tls.ChainCertificates | Where-Object { $null -ne $_ })
    if ($certs.Count -eq 0 -or $certs[0].Thumbprint -ne $leaf.Thumbprint) { $certs = @($leaf) + @($certs | Where-Object { $_.Thumbprint -ne $leaf.Thumbprint }) }
    $chain = New-Object System.Collections.ArrayList
    for ($i = 0; $i -lt $certs.Count; $i++) {
        $c = $certs[$i]
        $self = ((ConvertTo-MspkiHex $c.SubjectName.RawData) -eq (ConvertTo-MspkiHex $c.IssuerName.RawData))
        $role = $(if ($i -eq 0) { 'Server' } elseif ($self) { 'Root' } else { 'CA' })
        $nm = ''; try { $nm = $c.GetNameInfo([System.Security.Cryptography.X509Certificates.X509NameType]::SimpleName, $false) } catch { $nm = '' }
        if (-not $nm) { $nm = $c.Subject }
        [void]$chain.Add([pscustomobject][ordered]@{
            Name = $nm; Subject = $c.Subject; Role = $role; Thumbprint = $c.Thumbprint
            NotAfter = $c.NotAfter.ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ'); DaysLeft = [int][math]::Floor(($c.NotAfter.ToUniversalTime() - $nowUtc).TotalDays)
        })
    }
    $row.Chain = @($chain)
    $row.ChainErrors = @($Tls.ChainErrors | Where-Object { $_ -and $_ -ne 'NoError' } | ForEach-Object { [string]$_ })
    $row.ChainTrusted = ($row.ChainErrors.Count -eq 0)
    $row.NameMatch = [bool]$Tls.NameMatch
    if ($Target.IsIp) {
        $used = ([System.Net.IPAddress]::Parse($Target.Host)).ToString()
        if ($row.IpAddresses -contains $used) { $row.MatchedBy = 'IP address' }
    }
    else {
        if ($row.DnsNames -contains $Target.Host) { $row.MatchedBy = 'DNS name' }
        elseif (Test-MspkiDnsNameCovered -Name $Target.Host -Patterns @($row.DnsNames)) { $row.MatchedBy = 'wildcard' }
        elseif ($row.DnsNames.Count -eq 0 -and $row.IpAddresses.Count -eq 0) {
            $cn = ''; try { $cn = $leaf.GetNameInfo([System.Security.Cryptography.X509Certificates.X509NameType]::SimpleName, $false) } catch { $cn = '' }
            if ($cn -and $cn.ToLowerInvariant() -eq $Target.Host) { $row.MatchedBy = 'common name only (no alternative names)' }
        }
    }

    # Problems, each with its status and code.
    $problems = New-Object System.Collections.ArrayList
    $add = { param($St, $Cd, $Tx) [void]$problems.Add([pscustomobject]@{ Status = $St; Code = $Cd; Text = $Tx }) }
    $errs = @($row.ChainErrors)
    $leafExpired = ($row.DaysLeft -lt 0)
    if ($leafExpired) { & $add 'Fail' 'OBJECT_EXPIRED' ('the server certificate expired on {0}' -f $row.NotAfter) }
    elseif ($leaf.NotBefore.ToUniversalTime() -gt $nowUtc) { & $add 'Fail' 'CHAIN_INVALID' ('the server certificate is not valid before {0}' -f $row.NotBefore) }
    elseif ($row.DaysLeft -le $script:MspkiWatchServerWarningDays) { & $add 'Warning' 'OBJECT_EXPIRING' ('the server certificate expires in {0} day(s), on {1} (warning window {2} days)' -f $row.DaysLeft, $row.NotAfter, $script:MspkiWatchServerWarningDays) }
    $last = $chain[$chain.Count - 1]
    if ($errs -contains 'UntrustedRoot') { & $add 'Fail' 'TLS_UNTRUSTED_ROOT' ('the chain ends at {0}, a root this computer does not trust' -f $last.Name) }
    if ($errs -contains 'PartialChain') { & $add 'Fail' 'TLS_PARTIAL_CHAIN' ('the chain could not be completed above {0}: the server did not send the issuing CA certificate and this computer could not find it' -f $last.Name) }
    $caExpired = $false
    for ($i = 1; $i -lt $chain.Count; $i++) {
        $e = $chain[$i]
        if ($e.Role -eq 'Root') { $warn = [int]$Thresholds.RootCaWarningDays; $crit = [int]$Thresholds.RootCaCriticalDays; $kind = 'root' }
        else { $warn = [int]$Thresholds.IssuingCaWarningDays; $crit = [int]$Thresholds.IssuingCaCriticalDays; $kind = 'subordinate' }
        if ($e.DaysLeft -lt 0) { $caExpired = $true; & $add 'Fail' 'OBJECT_EXPIRED' ('the CA certificate of {0} in the chain expired on {1}' -f $e.Name, $e.NotAfter) }
        elseif ($e.DaysLeft -le $warn) {
            $level = $(if ($e.DaysLeft -le $crit) { 'inside the critical threshold of {0} days' -f $crit } else { 'inside the warning threshold of {0} days' -f $warn })
            & $add 'Warning' 'OBJECT_EXPIRING' ('the {0} CA certificate of {1} in the chain expires in {2} day(s), on {3} ({4})' -f $kind, $e.Name, $e.DaysLeft, $e.NotAfter, $level)
        }
    }
    $other = @($errs | Where-Object { $_ -notin @('UntrustedRoot', 'PartialChain') -and -not ($_ -eq 'NotTimeValid' -and ($leafExpired -or $caExpired)) })
    if ($other.Count -gt 0) { & $add 'Fail' 'CHAIN_INVALID' ('the chain built on this computer reports: {0}' -f ($other -join ', ')) }
    if (-not $row.NameMatch) {
        $holds = @()
        if ($row.DnsNames.Count -gt 0) { $holds += ('DNS ' + ($row.DnsNames -join ', ')) }
        if ($row.IpAddresses.Count -gt 0) { $holds += ('IP ' + ($row.IpAddresses -join ', ')) }
        if ($holds.Count -eq 0) { $holds = @('no alternative names (subject ' + $leaf.Subject + ')') }
        & $add 'Fail' 'TLS_NAME_MISMATCH' ('the name used, {0}, is not in the certificate, which holds {1}' -f $Target.Host, ($holds -join '; '))
    }
    $row.Problems = @($problems | ForEach-Object { $_.Text })

    $order = @('OBJECT_EXPIRED', 'TLS_UNTRUSTED_ROOT', 'TLS_PARTIAL_CHAIN', 'CHAIN_INVALID', 'TLS_NAME_MISMATCH', 'OBJECT_EXPIRING')
    $status = 'Pass'; $code = 'OK'
    if (@($problems | Where-Object { $_.Status -eq 'Fail' }).Count -gt 0) { $status = 'Fail' } elseif ($problems.Count -gt 0) { $status = 'Warning' }
    if ($status -ne 'Pass') {
        $worst = @($problems | Where-Object { $_.Status -eq $status })
        foreach ($o in $order) { if (@($worst | Where-Object { $_.Code -eq $o }).Count -gt 0) { $code = $o; break } }
    }
    $rule = switch ($code) {
        'OK' { '' }
        'OBJECT_EXPIRED' { 'watch-cert-expiry' }
        'OBJECT_EXPIRING' { 'watch-cert-expiry' }
        'TLS_NAME_MISMATCH' { 'watch-cert-name' }
        default { 'watch-cert-untrusted' }
    }
    $row.Status = $status; $row.Code = $code
    $chainText = ($row.Chain | ForEach-Object { $_.Name }) -join ' > '
    if ($status -eq 'Pass') {
        $how = $(if ($row.MatchedBy) { ' (' + $row.MatchedBy + ')' } else { '' })
        $msg = 'The watched address {0} presents {1}, issued by {2}, valid until {3} ({4} days left). The chain {5} is trusted on this computer and the name {6} matches{7}.' -f `
            $Target.Address, $leaf.Subject, $chain[[Math]::Min(1, $chain.Count - 1)].Name, $row.NotAfter, $row.DaysLeft, $chainText, $Target.Host, $how
    }
    else {
        $msg = 'The watched address {0} presents {1} (valid until {2}): {3}.' -f $Target.Address, $leaf.Subject, $row.NotAfter, ($row.Problems -join '; ')
    }
    $ev = New-Object System.Collections.ArrayList
    [void]$ev.Add(('Address: {0} (TLS {1}, {2} ms)' -f $Target.Url, $row.Protocol, $row.ElapsedMs))
    [void]$ev.Add(('Certificate: {0} [{1}] serial {2}, valid {3} to {4}' -f $leaf.Subject, $leaf.Thumbprint, $leaf.SerialNumber, $row.NotBefore, $row.NotAfter))
    [void]$ev.Add(('Alternative names: DNS {0}; IP {1}' -f $(if ($row.DnsNames.Count) { $row.DnsNames -join ', ' } else { '(none)' }), $(if ($row.IpAddresses.Count) { $row.IpAddresses -join ', ' } else { '(none)' })))
    foreach ($e in $row.Chain) { [void]$ev.Add(('Chain: {0} {1} [{2}] until {3} ({4} days)' -f $e.Role, $e.Subject, $e.Thumbprint, $e.NotAfter, $e.DaysLeft)) }
    [void]$ev.Add(('Chain on this computer: {0}' -f $(if ($row.ChainTrusted) { 'trusted' } else { 'not trusted: ' + ($row.ChainErrors -join ', ') })))
    [void]$ev.Add(('Name used: {0}; matches: {1}{2}' -f $Target.Host, $(if ($row.NameMatch) { 'yes' } else { 'no' }), $(if ($row.MatchedBy) { ' (' + $row.MatchedBy + ')' } else { '' })))
    $layers = @{ DiscoveryStatus = 'NotApplicable'; TcpStatus = 'Pass'; TlsStatus = $(if ($row.NameMatch) { 'Pass' } else { 'Fail' }); ChainStatus = $(if ($row.ChainTrusted -and -not $leafExpired -and -not $caExpired) { 'Pass' } else { 'Fail' }) }
    $sev = $(if ($status -eq 'Fail') { 'Medium' } elseif ($status -eq 'Warning') { 'Low' } else { 'None' })
    $args2 = @{ Stage = 'Probe'; Category = 'Identity'; Role = 'Unknown'; Target = $findingTarget; Endpoint = $Target.Url; Status = $status; StatusCode = $code
        Confidence = 'Confirmed'; Sources = $sources; Scope = 'Unknown'; Severity = $sev; Layers = $layers; Message = $msg; Evidence = @($ev)
        Notes = 'A watched address is one you listed. Trust and name are judged from this computer: another computer with other trusted roots may see it differently.' }
    # The rule names are written out at each call so that the static check of rule names (tests/Fix6.RuleNames.Tests.ps1) sees them.
    $f = switch ($rule) {
        'watch-cert-expiry' { New-MspkiFinding @args2 -Rule 'watch-cert-expiry' }
        'watch-cert-name' { New-MspkiFinding @args2 -Rule 'watch-cert-name' }
        'watch-cert-untrusted' { New-MspkiFinding @args2 -Rule 'watch-cert-untrusted' }
        default { New-MspkiFinding @args2 }
    }
    $row.FindingId = $f.Id
    return [pscustomobject]@{ Row = [pscustomobject]$row; Finding = $f }
}

function Invoke-MspkiWatchListAnalysis {
    <#
    .SYNOPSIS
    The watch-list stage: one TLS handshake per listed address (deduplicated by host and port), each graded by
    Get-MspkiWatchedCertificateResult. Returns { Rows; Findings; Counts }. With -SkipNetwork nothing is contacted.
    #>
    [CmdletBinding()]
    param(
        [AllowEmptyCollection()][string[]]$Address = @(),
        [Parameter(Mandatory = $true)][hashtable]$Thresholds,
        [ValidateRange(1, 120)][int]$TimeoutSeconds = 5,
        [switch]$SkipNetwork,
        [datetime]$Now = (Get-MspkiUtcNow)
    )
    $rows = New-Object System.Collections.ArrayList
    $findings = New-Object System.Collections.ArrayList
    $seen = @{}
    $refused = 0
    foreach ($a in @($Address | ForEach-Object { $_ -split ',' } | Where-Object { $null -ne $_ -and $_.Trim() })) {
        $t = ConvertTo-MspkiWatchTarget -Address $a
        $key = $(if ($t.Valid) { 'ok|{0}|{1}' -f $t.Host, $t.Port } else { 'bad|' + $t.Address.ToLowerInvariant() })
        if ($seen.ContainsKey($key)) { continue }
        $seen[$key] = $true
        if (-not $t.Valid) {
            $refused++
            $f = New-MspkiFinding -Stage 'Probe' -Category 'Identity' -Role 'Unknown' -Target ('Watched address {0}' -f $t.Address) -Status 'NotApplicable' `
                -StatusCode 'NOT_APPLICABLE' -Confidence 'Confirmed' -Sources @('User:WatchAddress') -Scope 'Unknown' `
                -Message ('The watched address "{0}" was not read: {1}' -f $t.Address, $t.Reason)
            [void]$findings.Add($f)
            [void]$rows.Add([pscustomobject][ordered]@{ Address = $t.Address; Host = ''; Port = $null; Url = ''; Valid = $false; Reason = $t.Reason; Contacted = $false; Status = 'NotApplicable'; Code = 'NOT_APPLICABLE'; FindingId = $f.Id })
            continue
        }
        if ($SkipNetwork) {
            $f = New-MspkiFinding -Stage 'Probe' -Category 'Identity' -Role 'Unknown' -Target ('Watched address {0}' -f $t.Address) -Endpoint $t.Url -Status 'NotApplicable' `
                -StatusCode 'NOT_TESTED' -Confidence 'Confirmed' -Sources @('User:WatchAddress') -Scope 'Unknown' `
                -Message ('The watched address {0} was not contacted: the run was started with -SkipNetwork.' -f $t.Address)
            [void]$findings.Add($f)
            [void]$rows.Add([pscustomobject][ordered]@{ Address = $t.Address; Host = $t.Host; Port = $t.Port; Url = $t.Url; Valid = $true; Reason = ''; Contacted = $false; Status = 'NotApplicable'; Code = 'NOT_TESTED'; FindingId = $f.Id })
            continue
        }
        Assert-MspkiNotCancelled
        # The name first, so that a slow name server is not reported as a silent port.
        $dns = Resolve-MspkiDnsName -HostName $t.Host -TimeoutMs ($TimeoutSeconds * 1000)
        if ([string]$dns.Status -eq 'Timeout') { $tls = [pscustomobject]@{ Code = 'TIMEOUT'; Protocol = ''; ServerCertificate = $null; Error = [string]$dns.Error; ElapsedMs = $dns.ElapsedMs; NameTimedOut = $true } }
        else { $tls = Test-MspkiTlsEndpoint -HostName $t.Host -Port $t.Port -TimeoutMs ($TimeoutSeconds * 1000) }
        $res = Get-MspkiWatchedCertificateResult -Target $t -Tls $tls -Thresholds $Thresholds -Now $Now
        [void]$findings.Add($res.Finding)
        [void]$rows.Add($res.Row)
        Write-MspkiLog -Message ('Watch-list {0}: {1} {2} {3}' -f $t.Url, $res.Row.Status, $res.Row.Code, $res.Row.Thumbprint).Trim()
    }
    $valid = @($rows | Where-Object { $_.Valid })
    $counts = [ordered]@{
        Addresses = $valid.Count; Refused = $refused; Contacted = @($valid | Where-Object { $_.Contacted }).Count
        Passing = @($valid | Where-Object { $_.Status -eq 'Pass' }).Count; Warning = @($valid | Where-Object { $_.Status -eq 'Warning' }).Count
        Failing = @($valid | Where-Object { $_.Status -eq 'Fail' }).Count
        Unreadable = @($valid | Where-Object { $_.Contacted -and -not $_.Thumbprint }).Count
    }
    return [pscustomobject][ordered]@{ Rows = @($rows); Findings = @($findings); Counts = [pscustomobject]$counts }
}
