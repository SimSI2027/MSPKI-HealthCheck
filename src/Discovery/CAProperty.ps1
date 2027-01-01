# CA properties through the in-box COM object CertificateAuthority.Request (ICertRequest2::GetCAProperty),
# the same read-only call that "certutil -CAInfo" uses. Nothing is requested or changed on the CA.
# Property ids are the CR_PROP_* constants from certcli.h (Windows SDK).

$script:MspkiCAProp = @{
    FileVersion          = @{ Id = 1;  Type = 4 }
    ProductVersion       = @{ Id = 2;  Type = 4 }
    CAName               = @{ Id = 6;  Type = 4 }
    SanitizedCAName      = @{ Id = 7;  Type = 4 }
    ParentCA             = @{ Id = 9;  Type = 4 }
    CAType               = @{ Id = 10; Type = 1 }
    CASigCertCount       = @{ Id = 11; Type = 1 }
    CASigCert            = @{ Id = 12; Type = 3 }   # indexed, binary
    BaseCrl              = @{ Id = 17; Type = 3 }   # indexed, binary: the CA's own current base CRL
    DeltaCrl             = @{ Id = 18; Type = 3 }   # indexed, binary: the CA's own current delta CRL
    CACertState          = @{ Id = 19; Type = 1 }   # indexed
    CrlState             = @{ Id = 20; Type = 1 }   # indexed
    DnsName              = @{ Id = 22; Type = 4 }
    RoleSeparation       = @{ Id = 23; Type = 1 }
    KraCertUsedCount     = @{ Id = 24; Type = 1 }
    KraCertCount         = @{ Id = 25; Type = 1 }
    AdvancedServer       = @{ Id = 28; Type = 1 }
    Templates            = @{ Id = 29; Type = 4 }
    BaseCrlPublishStatus = @{ Id = 30; Type = 1 }   # indexed
    DeltaCrlPublishStatus= @{ Id = 31; Type = 1 }   # indexed
    CACertVersion        = @{ Id = 39; Type = 1 }   # indexed
    CertCdpUrls          = @{ Id = 41; Type = 4 }   # indexed
    CertAiaUrls          = @{ Id = 42; Type = 4 }   # indexed
    CertAiaOcspUrls      = @{ Id = 43; Type = 4 }   # indexed
}
$script:MspkiCAPlainProps = @('CAName', 'SanitizedCAName', 'DnsName', 'ParentCA', 'FileVersion', 'ProductVersion',
    'RoleSeparation', 'AdvancedServer', 'KraCertCount', 'KraCertUsedCount', 'Templates')
$script:MspkiCAIndexedProps = @('CASigCert', 'CACertState', 'CACertVersion', 'CrlState', 'BaseCrlPublishStatus',
    'DeltaCrlPublishStatus', 'CertCdpUrls', 'CertAiaUrls', 'CertAiaOcspUrls', 'BaseCrl', 'DeltaCrl')

# CA type (ENUM_CATYPES) and CA certificate / CRL state (CA_DISP_*).
$script:MspkiCATypeNames = @{ 0 = 'EnterpriseRoot'; 1 = 'EnterpriseSubordinate'; 3 = 'StandaloneRoot'; 4 = 'StandaloneSubordinate' }
$script:MspkiCADispNames = @{ 0 = 'Incomplete'; 1 = 'Error'; 2 = 'Revoked'; 3 = 'Valid'; 4 = 'Invalid'; 5 = 'UnderSubmission' }

# Runs inside a separate runspace (Invoke-MspkiTimeLimitedScript), so it must be self-contained.
# Binary values are requested as Base64 text (CR_OUT_BASE64 = 1). Every call is traced for the log (property name and id,
# index, requested data type, the type of the raw result, its size, the time it took and the error code). The VALUES are
# never traced: the trace holds no certificate, CRL or other content.
$script:MspkiCAPropertyReader = {
    param([string]$Config, [hashtable]$Props, [string[]]$Plain, [string[]]$Indexed, [int]$MaxIndex)
    $result = @{ Values = @{}; Errors = @{}; Fatal = $null; Count = -1; Trace = (New-Object System.Collections.ArrayList); Config = $Config }
    function Get-MspkiReaderError($err) {
        $e = $err.Exception
        while ($null -ne $e.InnerException) { $e = $e.InnerException }
        return @{ HResult = ('{0:X8}' -f $e.HResult); Message = ([string]$e.Message).Trim() }
    }
    function Invoke-MspkiReaderCall($ca, $name, $index) {
        $p = $Props[$name]
        $sw = [System.Diagnostics.Stopwatch]::StartNew()
        try {
            $v = $ca.GetCAProperty($Config, $p.Id, $index, $p.Type, 1)
            $rt = 'null'; $size = 0
            if ($null -ne $v) {
                $rt = $v.GetType().Name
                if ($v -is [string]) { $size = $v.Length } elseif ($v -is [byte[]]) { $size = $v.Length }
            }
            [void]$result.Trace.Add(@{ Name = $name; Id = $p.Id; Index = $index; DataType = $p.Type; ResultType = $rt; Size = $size; ElapsedMs = [int64]$sw.ElapsedMilliseconds; HResult = '' })
            return $v
        }
        catch {
            $er = Get-MspkiReaderError $_
            [void]$result.Trace.Add(@{ Name = $name; Id = $p.Id; Index = $index; DataType = $p.Type; ResultType = 'error'; Size = 0; ElapsedMs = [int64]$sw.ElapsedMilliseconds; HResult = $er.HResult })
            throw
        }
    }
    try { $ca = New-Object -ComObject CertificateAuthority.Request }
    catch { $result.Fatal = Get-MspkiReaderError $_; return $result }
    try { $result.Values['CAType'] = Invoke-MspkiReaderCall $ca 'CAType' 0 }
    catch { $result.Fatal = Get-MspkiReaderError $_; return $result }
    foreach ($n in $Plain) {
        try { $result.Values[$n] = Invoke-MspkiReaderCall $ca $n 0 }
        catch { $result.Errors[$n] = Get-MspkiReaderError $_ }
    }
    try { $result.Count = [int](Invoke-MspkiReaderCall $ca 'CASigCertCount' 0) }
    catch { $result.Errors['CASigCertCount'] = Get-MspkiReaderError $_ }
    $n = [math]::Min($result.Count, $MaxIndex)
    for ($i = 0; $i -lt $n; $i++) {
        foreach ($name in $Indexed) {
            $key = '{0}[{1}]' -f $name, $i
            try { $result.Values[$key] = Invoke-MspkiReaderCall $ca $name $i }
            catch { $result.Errors[$key] = Get-MspkiReaderError $_ }
        }
    }
    return $result
}
# HRESULTs that mean "no CA with this name on that host" when they are the answer to the first call of a CA connection:
# ERROR_FILE_NOT_FOUND and E_INVALIDARG. Only then is another connection string (the CA's common name instead of its
# display name) worth a try.
$script:MspkiCaNameMismatchHResult = @('80070002', '80070057')
# FIX-7 V1-18: the wait before the one second read of a CA that failed at once with "RPC server unavailable" (VERIFY-1 measured about
# 0.5 s between "Running" and the CA answering; the wait leaves room for a slower start, as the 3 s re-read of a pending service does).
$script:MspkiCaStartRetryMs = 3000

function Get-MspkiCaConfigCandidate {
    <#
    .SYNOPSIS
    The CA connection strings to try, in order: the one built from the display name (host\name), then, when AD has a different
    common name, host\commonName. Each is tried only until one answers.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$CA)
    $list = New-Object System.Collections.ArrayList
    if ($CA.Config) { [void]$list.Add([string]$CA.Config) }
    $h = [string]$CA.DnsHostName
    if ($h -and $CA.PSObject.Properties['CommonName'] -and $CA.CommonName) {
        $alt = '{0}\{1}' -f $h, $CA.CommonName
        if (-not ($list | Where-Object { $_ -ieq $alt })) { [void]$list.Add($alt) }
    }
    return $list.ToArray()
}

function Write-MspkiCaPropertyTrace {
    <#
    .SYNOPSIS
    Writes the trace of one CA connection to the log: for every GetCAProperty call the property name and id, the index, the
    requested data type, the type and size of the raw result, the time it took and the error code. Never any value.
    #>
    [CmdletBinding()]
    param([AllowEmptyCollection()][object[]]$Trace = @(), [string]$Config = '')
    foreach ($t in $Trace) {
        if ($t.ResultType -eq 'error') {
            Write-MspkiLog -Message ('GetCAProperty {0} (property id {1}, index {2}, requested data type {3}) on {4}: error 0x{5} after {6} ms' -f $t.Name, $t.Id, $t.Index, $t.DataType, $Config, $t.HResult, $t.ElapsedMs)
        }
        else {
            Write-MspkiLog -Message ('GetCAProperty {0} (property id {1}, index {2}, requested data type {3}) on {4}: result type {5}, size {6} after {7} ms' -f $t.Name, $t.Id, $t.Index, $t.DataType, $Config, $t.ResultType, $t.Size, $t.ElapsedMs)
        }
    }
}

function Split-MspkiCAPropertyText {
    [CmdletBinding()]
    param([AllowNull()]$Value)
    if ($null -eq $Value) { return , @() }
    return , @(([string]$Value) -split "`r?`n" | ForEach-Object { $_.Trim() } | Where-Object { $_ -ne '' })
}

function ConvertFrom-MspkiCATemplateListText {
    <#
    .SYNOPSIS
    Parses the CA's template list (GetCAProperty CR_PROP_TEMPLATES): a name line followed by its OID line, for every template. Pure.
    .DESCRIPTION
    NIGHT-1 N1-13: a name the CA lists without a template object comes back with an EMPTY OID line. Dropping empty lines and pairing by
    position shifted every later pair (names became OIDs). Here a line is the OID of the name before it only when it is empty or looks like
    an OID; a name with no OID line at all (older CAs, schema 1 templates) gets an empty OID and the next line starts a new entry.
    #>
    [CmdletBinding()]
    param([AllowNull()]$Value)
    $out = New-Object System.Collections.ArrayList
    if ($null -eq $Value) { return , $out.ToArray() }
    $lines = @(([string]$Value) -split "`r?`n" | ForEach-Object { $_.Trim() })
    $i = 0
    while ($i -lt $lines.Count) {
        $name = $lines[$i]
        if ($name -eq '' -or $name -match '^\d+(\.\d+)+$') { $i++; continue }
        $oid = ''
        if ($i + 1 -lt $lines.Count -and ($lines[$i + 1] -eq '' -or $lines[$i + 1] -match '^\d+(\.\d+)+$')) { $oid = $lines[$i + 1]; $i += 2 }
        else { $i++ }
        [void]$out.Add([pscustomobject]@{ Name = $name; Oid = $oid })
    }
    return , $out.ToArray()
}
function Read-MspkiCaCrlProperty {
    <#
    .SYNOPSIS
    Decodes the CA's own base or delta CRL from a GetCAProperty value (Base64 data -> DER -> CRL).
    State: Read | Empty (the CA has no such CRL, for example deltas are disabled) | Error | NotRead.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][hashtable]$Raw, [Parameter(Mandatory = $true)][string]$Name)
    $o = @{ Crl = $null; State = 'NotRead'; Detail = '' }
    if ($Raw.Values.ContainsKey($Name) -and $null -ne $Raw.Values[$Name]) {
        try {
            $bytes = ConvertFrom-MspkiBase64Data -Text ([string]$Raw.Values[$Name])
            $o.Crl = ConvertFrom-MspkiCrl -Bytes $bytes
            $o.State = 'Read'
        }
        catch { $o.State = 'Error'; $o.Detail = (Get-MspkiErrorInfo $_).Message }
    }
    elseif ($Raw.Errors.ContainsKey($Name)) {
        $e = $Raw.Errors[$Name]
        $class = 'Error'
        if ($script:MspkiHResultClass.ContainsKey([string]$e.HResult)) { $class = $script:MspkiHResultClass[[string]$e.HResult] }
        if ($class -eq 'NotFound') { $o.State = 'Empty'; $o.Detail = 'The CA holds no such CRL (property empty).' }
        else { $o.State = 'Error'; $o.Detail = ('{0} 0x{1} {2}' -f $class, $e.HResult, $e.Message) }
    }
    return [pscustomobject]$o
}

function ConvertFrom-MspkiCAPropertyResult {
    <#
    .SYNOPSIS
    Converts the raw reader output (Values / Errors / Count) into a CA properties object.
    Pure function: no network access.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][hashtable]$Raw)
    $v = $Raw.Values
    $caType = $null
    if ($v.ContainsKey('CAType')) { $caType = [int]$v['CAType'] }
    $typeName = 'Unknown'
    if ($null -ne $caType -and $script:MspkiCATypeNames.ContainsKey($caType)) { $typeName = $script:MspkiCATypeNames[$caType] }

    $templates = New-Object System.Collections.ArrayList
    if ($v.ContainsKey('Templates')) {
        foreach ($e in (ConvertFrom-MspkiCATemplateListText -Value $v['Templates'])) { [void]$templates.Add($e) }
    }

    $sig = New-Object System.Collections.ArrayList
    for ($i = 0; $i -lt [int]$Raw.Count; $i++) {
        $certKey = 'CASigCert[{0}]' -f $i
        if (-not $v.ContainsKey($certKey) -and -not $Raw.Errors.ContainsKey($certKey)) { continue }
        $cert = $null; $certError = ''
        if ($v.ContainsKey($certKey)) {
            try { $cert = New-MspkiCertificate -Text ([string]$v[$certKey]) }
            catch { $certError = (Get-MspkiErrorInfo $_).Message }
        }
        else { $certError = ('0x{0} {1}' -f $Raw.Errors[$certKey].HResult, $Raw.Errors[$certKey].Message) }
        $state = $null
        if ($v.ContainsKey(('CACertState[{0}]' -f $i))) { $state = [int]$v[('CACertState[{0}]' -f $i)] }
        $stateName = 'Unknown'
        if ($null -ne $state -and $script:MspkiCADispNames.ContainsKey($state)) { $stateName = $script:MspkiCADispNames[$state] }
        $crlState = $null
        if ($v.ContainsKey(('CrlState[{0}]' -f $i))) { $crlState = [int]$v[('CrlState[{0}]' -f $i)] }
        $crlStateName = 'Unknown'
        if ($null -ne $crlState -and $script:MspkiCADispNames.ContainsKey($crlState)) { $crlStateName = $script:MspkiCADispNames[$crlState] }
        $verLabel = ''
        if ($v.ContainsKey(('CACertVersion[{0}]' -f $i))) {
            $vv = [int64]$v[('CACertVersion[{0}]' -f $i)]
            $verLabel = 'V{0}.{1}' -f ($vv % 65536), [math]::Floor($vv / 65536)
        }
        $baseCrlStatus = $null; $deltaCrlStatus = $null
        if ($v.ContainsKey(('BaseCrlPublishStatus[{0}]' -f $i))) { $baseCrlStatus = [int]$v[('BaseCrlPublishStatus[{0}]' -f $i)] }
        if ($v.ContainsKey(('DeltaCrlPublishStatus[{0}]' -f $i))) { $deltaCrlStatus = [int]$v[('DeltaCrlPublishStatus[{0}]' -f $i)] }
        $baseCrl = Read-MspkiCaCrlProperty -Raw $Raw -Name ('BaseCrl[{0}]' -f $i)
        $deltaCrl = Read-MspkiCaCrlProperty -Raw $Raw -Name ('DeltaCrl[{0}]' -f $i)
        [void]$sig.Add([pscustomobject][ordered]@{
            Index                 = $i
            Certificate           = $cert
            CertificateError      = $certError
            State                 = $state
            StateName             = $stateName
            CAVersion             = $verLabel
            CrlState              = $crlState
            CrlStateName          = $crlStateName
            BaseCrlPublishStatus  = $baseCrlStatus
            DeltaCrlPublishStatus = $deltaCrlStatus
            BaseCrl               = $baseCrl.Crl
            BaseCrlState          = $baseCrl.State
            BaseCrlDetail         = $baseCrl.Detail
            DeltaCrl              = $deltaCrl.Crl
            DeltaCrlState         = $deltaCrl.State
            DeltaCrlDetail        = $deltaCrl.Detail
            CdpUrls               =(Split-MspkiCAPropertyText $v[('CertCdpUrls[{0}]' -f $i)])
            AiaUrls               = (Split-MspkiCAPropertyText $v[('CertAiaUrls[{0}]' -f $i)])
            OcspUrls              = (Split-MspkiCAPropertyText $v[('CertAiaOcspUrls[{0}]' -f $i)])
        })
    }

    $errs = New-Object System.Collections.ArrayList
    foreach ($k in ($Raw.Errors.Keys | Sort-Object)) {
        $e = $Raw.Errors[$k]
        $class = 'Error'
        if ($script:MspkiHResultClass.ContainsKey([string]$e.HResult)) { $class = $script:MspkiHResultClass[[string]$e.HResult] }
        if ($class -eq 'NotFound' -and $k -match '^(Base|Delta)Crl\[') { continue }   # no such CRL: shown as BaseCrlState/DeltaCrlState
        [void]$errs.Add([pscustomobject]@{ Property = $k; HResult = ('0x' + $e.HResult); Class = $class; Message = $e.Message })
    }

    $num = {
        param($name)
        if ($v.ContainsKey($name) -and $null -ne $v[$name]) { return [int]$v[$name] }
        return $null
    }
    return [pscustomobject][ordered]@{
        CAType              = $caType
        CATypeName          = $typeName
        CAName              = [string]$v['CAName']
        SanitizedCAName     = [string]$v['SanitizedCAName']
        DnsName             = ConvertTo-MspkiHostName ([string]$v['DnsName'])
        ParentCA            = [string]$v['ParentCA']
        FileVersion         = [string]$v['FileVersion']
        ProductVersion      = [string]$v['ProductVersion']
        RoleSeparation      = (& $num 'RoleSeparation')
        AdvancedServer      = (& $num 'AdvancedServer')
        KraCertCount        = (& $num 'KraCertCount')
        KraCertUsedCount    = (& $num 'KraCertUsedCount')
        Templates           = @($templates)
        SigningCertCount    = [int]$Raw.Count
        SigningCertificates = @($sig)
        PropertyErrors      = @($errs)
    }
}

function Get-MspkiFirstCallElapsedMs {
    # The time of the first GetCAProperty call (the one that failed), or the whole attempt when no trace came back.
    param($Raw, $Run)
    if ($null -ne $Raw -and $null -ne $Raw.Trace) {
        $first = @($Raw.Trace | Where-Object { $null -ne $_ }) | Select-Object -First 1
        if ($null -ne $first -and $null -ne $first.ElapsedMs) { return [int64]$first.ElapsedMs }
    }
    if ($null -ne $Run -and $null -ne $Run.ElapsedMs) { return [int64]$Run.ElapsedMs }
    return [int64]-1
}

function Get-MspkiCaRpcFailureDiagnosis {
    <#
    .SYNOPSIS
    Explains a CA read that failed after TCP 135 answered (RPC_S_SERVER_UNAVAILABLE 0x800706BA, EPT_S_NOT_REGISTERED 0x800706D9 or no
    answer in time), using how fast it came back and, when it could be read, the state of Certificate Services on the CA host.

    .DESCRIPTION
    DCOM reports 0x800706BA for very different situations, and the client API hides which one happened. Measured in the lab
    (docs/SCENARIOS.md 2.2): the same quick failure came from a CA host that refused the account at the DCOM layer AND from a CA whose
    service was stopped. The timing alone therefore never proves a refusal. The classes are kept apart like this:
    - Service state read, not Running: the CA service is not running. SERVICE_STOPPED, Fail, Confirmed (whatever the timing).
    - Quick failure, service state read as Running: the host refused this account. PERMISSION_DENIED, Skipped, Inferred (the fault code
      itself is not visible to the tool; the running service is the Confirmed part).
    - Quick failure, service state not read: the cause is not known. CA_NO_ANSWER, Warning, confidence Unknown, with ranked causes in
      the knowledge base. Never "this account was turned down", never "not a CA outage".
    - Slow failure or no answer in time (service Running or not read): the CA's RPC port does not answer. RPC_FAIL / TIMEOUT.
    Host unreachable (DNS, TCP 135) is decided before this function. Returns $null for other HRESULTs.
    #>
    [CmdletBinding()]
    param(
        [string]$HResult,
        [int64]$ElapsedMs = -1,
        [string]$HostName = '',
        [string]$CAName = '',
        [AllowNull()]$ServiceState = $null,
        [switch]$TimedOut,
        [int]$TimeLimitSeconds = 0,
        [int]$FastLimitMs = 5000,
        # NIGHT-1 N1-09: the CA's certificate on its Enrollment Services object is self-signed (a root). A root never checks its own revocation.
        [switch]$IsRoot,
        # FIX-2 B5 (N1-05): the issuer of a subordinate CA's certificate, so the run can link the CRL that its start-up check needs.
        [string]$IssuerName = ''
    )
    $hr = ([string]$HResult).TrimStart('0x').ToUpperInvariant()
    if (-not $TimedOut -and $hr -notin @('800706BA', '800706D9')) { return $null }
    $svcLine = Get-MspkiCaServiceEvidenceLine -ServiceState $ServiceState
    $svcRead = ($null -ne $ServiceState -and $ServiceState.Read)
    $timing = $(if ($TimedOut) { ('The CA did not answer within {0} s.' -f $TimeLimitSeconds) } elseif ($ElapsedMs -ge 0) { ('The failing call came back after {0} ms.' -f $ElapsedMs) } else { 'The time of the failing call is unknown.' })
    $caText = $(if ($CAName) { 'the CA {0}' -f $CAName } else { 'the CA' })
    # FIX-6 (AUDIT-6A A6A-27): a service in a pending or paused state is reported as read, Inferred: it may be running minutes later.
    $pendWord = @{ StartPending = 'starting'; StopPending = 'stopping'; PausePending = 'pausing'; ContinuePending = 'resuming'; Paused = 'paused' }
    if ($svcRead -and -not $ServiceState.Running -and $pendWord.ContainsKey([string]$ServiceState.State)) {
        $st = [string]$ServiceState.State
        $twice = ($null -ne $ServiceState.PSObject.Properties['ReadTwice'] -and $ServiceState.ReadTwice)
        $first = $(if ($null -ne $ServiceState.PSObject.Properties['FirstState'] -and [string]$ServiceState.FirstState) { [string]$ServiceState.FirstState } else { $st })
        return [pscustomobject]@{
            Kind = 'ServiceNotRunning'; Status = 'Warning'; StatusCode = 'SERVICE_STOPPED'; Confidence = 'Inferred'; Layer = 'Warning'; Severity = 'Medium'; Outcome = 'ServiceStopped'; ServiceStateRead = $st
            Message = ('Certificate Services on the CA host {0} was {1} when this run read it (service state: {2}), so {3} was not read. A CA that is starting usually answers within minutes; one that stays in this state needs its owner.' -f $HostName, $pendWord[$st], $st, $caText)
            Evidence = @(@($svcLine, $(if ($twice) { 'The service state was read twice, a few seconds apart: first {0}, then {1}.' -f $first, $st } else { 'The service state was read once.' }), $timing) | Where-Object { $_ })
            Notes = 'A service between two states is not an outage that the tool can confirm. Run the check again in a few minutes; if the state does not change, the CA owner looks at the Application log of the CA host.'
            Remediation = 'Run the check again in a few minutes. If Certificate Services stays in this state, the CA owner looks at the Application log (source CertificationAuthority) on the CA host.'
        }
    }
    if ($svcRead -and -not $ServiceState.Running) {
        return [pscustomobject]@{
            Kind = 'ServiceNotRunning'; Status = 'Fail'; StatusCode = 'SERVICE_STOPPED'; Confidence = 'Confirmed'; Layer = 'Fail'; Severity = 'High'; Outcome = 'ServiceStopped'; ServiceStateRead = [string]$ServiceState.State
            # C5-17: only a service that ended normally, or that nobody started, is repaired by starting it.
            NormalStop = ($null -ne $ServiceState.PSObject.Properties['ExitRead'] -and [bool]$ServiceState.ExitRead -and [int64]$ServiceState.ExitCode -in @(0, 1077))
            # Lab proof of FIX-5: a disabled service cannot be started, and the script that starts the service refuses it (it is often off on purpose).
            StartRepairs = ([string]$ServiceState.PSObject.Properties['StartMode'].Value -ne 'Disabled')
            Message = ('Certificate Services on the CA host {0} is not running (service state: {1}), so {2} was not read. While the service is down the CA issues no certificates and publishes no new CRLs.{3}' -f $HostName, $ServiceState.State, $caText, $(if ([string]$ServiceState.PSObject.Properties['StartMode'].Value -eq 'Disabled') { ' Its start type is Disabled: it does not come back after a restart of the computer either, and somebody may have switched it off on purpose.' } else { '' }))
            Evidence = @(@($svcLine, (Get-MspkiCaServiceExitLine -ServiceState $ServiceState), $timing | Where-Object { $_ }) + $(if ($IsRoot) { @('This CA is a root CA: its certificate on the Enrollment Services object is self-signed, so it never checks the revocation of its own certificate.') }
                elseif ($IssuerName) { @(('This CA''s certificate is issued by {0}: at start-up the CA checks the revocation of its own certificate against that CA''s CRL.' -f $IssuerName)) } else { @() }))
            Notes = 'The service state was read from the CA host itself, so this is an outage of the CA and not a permission of the account running the tool. Services that depend on this CA (enrollment, NDES, CES) fail while it is down, and its CRLs run out when their next update passes.'
            Remediation = 'On the CA host (owner): find out why the service stopped (Application log, source CertificationAuthority, at the time of the stop), then start Certificate Services. See the causes listed for this finding.'
        }
    }
    $fast = (-not $TimedOut -and $ElapsedMs -ge 0 -and $ElapsedMs -le $FastLimitMs)
    if ($fast -and $svcRead) {
        return [pscustomobject]@{
            Kind = 'RejectedQuickly'; Status = 'Skipped'; StatusCode = 'PERMISSION_DENIED'; Confidence = 'Inferred'; Layer = 'PermissionDenied'; Severity = 'None'; Outcome = 'PermissionDenied'
            # Test round 0 (raw internals on screen): the message is plain; the error code and the timing are in the evidence.
            Message = ('The CA host {0} turned down this account''s request to read the CA, so the CA was not read. Certificate Services is running on that host, so this points to a permission on the CA host for the account running the tool (the CA owner can check it).' -f $HostName)
            Evidence = @(('DCOM reported "RPC server unavailable" (error 0x{0}) after {1} ms, while TCP 135 on the CA host answered.' -f $hr, $ElapsedMs), $timing, $svcLine,
                ('Answered within {0} ms after TCP 135 was reachable, and the service is running: a blocked dynamic RPC port would have taken many seconds (connection time-out). The refusal itself is inferred: the fault code is not visible to the tool.' -f $FastLimitMs))
            Notes = 'Windows DCOM shows "RPC server unavailable" when the remote RPC endpoint mapper refuses the activation request itself. On a lab CA this was RPC fault 5 (access denied) for an ordinary domain account while an administrator read the same CA. Confidence is Inferred: the tool cannot see the fault code. Less likely causes with the same signature: the CA host''s DCOM hardening rejects the authentication level, or a firewall or other network device rejects the dynamic RPC port with an immediate reset instead of dropping the packets.'
            Remediation = 'On the CA host (owner): compare the machine-wide DCOM limits (dcomcnfg > My Computer > COM Security > Edit Limits) with a CA host that works: the group "Certificate Service DCOM Access" needs Remote Access and Remote Activation there; check that the group contains Authenticated Users; and check that the CA''s Security tab grants Read or Request Certificates. Then run the tool again.'
        }
    }
    if ($fast) {
        return [pscustomobject]@{
            Kind = 'CauseUnknown'; Status = 'Warning'; StatusCode = 'CA_NO_ANSWER'; Confidence = 'Unknown'; Layer = 'Unknown'; Severity = 'ReviewRequired'; Outcome = 'NoAnswer'
            Message = ('{0} on {1} could not be read, and this run cannot tell why: the host answered and then ended the request at once. Either Certificate Services is not running there, or the host refuses this account. The service state could not be read with this account.' -f ($caText.Substring(0, 1).ToUpperInvariant() + $caText.Substring(1)), $HostName)
            Evidence = @(('DCOM reported "RPC server unavailable" (error 0x{0}) after {1} ms, while TCP 135 on the CA host answered.' -f $hr, $ElapsedMs), $timing, $svcLine,
                'A quick failure after TCP 135 answered fits a stopped CA service and a DCOM refusal of this account equally; both look exactly like this. A blocked dynamic RPC port would have taken many seconds.')
            Notes = 'Windows reports the same error (0x800706BA, "RPC server unavailable") when Certificate Services is stopped and when the CA host refuses the account at the DCOM layer. The tool can only separate them by reading the service state on the CA host, which needs {0}. Until someone with that right checks, treat this as a possible CA outage.' -f (Get-MspkiRightPhrase -Kind LocalAdmin -Name $HostName -Role 'the CA host')
            Remediation = 'Ask the CA owner to check on the CA host that Certificate Services is running (Get-Service CertSvc). If it is running, the host refuses this account: see the DCOM causes listed for this finding. Then run the tool again.'
        }
    }
    $svcNote = $(if ($svcRead) { ' Certificate Services is running on the host, so the service itself is up.' } else { '' })
    if ($TimedOut) {
        return [pscustomobject]@{
            Kind = 'Timeout'; Status = 'Fail'; StatusCode = 'TIMEOUT'; Confidence = 'Referenced'; Layer = 'Timeout'; Severity = 'None'; Outcome = 'Timeout'
            Message = ('The CA host {0} answers, but {1} did not answer within {2} s, so it was not read.' -f $HostName, $caText, $TimeLimitSeconds)
            Evidence = @($timing, $svcLine)
            Notes = ('TCP 135 answered, so dynamic RPC ports may be blocked between this computer and the CA, or the CA service is hung.' + $svcNote)
            Remediation = 'Allow the CA''s RPC dynamic ports from client networks (or fix the CA to a known port and allow that), and check that Certificate Services is running and responsive on the CA host.'
        }
    }
    return [pscustomobject]@{
        Kind = 'NoAnswer'; Status = 'Fail'; StatusCode = 'RPC_FAIL'; Confidence = 'Referenced'; Layer = 'Fail'; Severity = 'None'; Outcome = 'Unreachable'
        Message = ('The CA host {0} answers, but the CA itself could not be reached from this computer (its RPC port did not answer).' -f $HostName)
        Evidence = @(('DCOM error 0x{0} after TCP 135 on the CA host answered.' -f $hr), $timing, $svcLine)
        Notes = ('A slow "RPC server unavailable" after TCP 135 answered usually means a firewall blocks the dynamic RPC ports (49152-65535, or the port the CA is fixed to) between this computer and the CA, or the Certificate Services service is hung.' + $svcNote)
        Remediation = 'Allow the CA''s RPC dynamic ports from client networks (or fix the CA to a known port and allow that), and check that Certificate Services is running on the CA host.'
    }
}
function Get-MspkiCAProperty {
    <#
    .SYNOPSIS
    Reads an Enterprise CA's properties over DCOM, after DNS and TCP 135 pre-checks, with a hard time limit.

    .OUTPUTS
    Data: CA properties object (ConvertFrom-MspkiCAPropertyResult) or $null. Findings: one finding with
    the outcome (properties read, permission denied, unreachable, timed out or skipped).
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]$CA,
        $Context = $null,
        [int]$TimeoutSeconds = 5,
        [switch]$SkipNetwork,
        [int]$MaxCertIndex = 64
    )
    $findings = New-Object System.Collections.ArrayList
    $scope = 'Unknown'
    if ($null -ne $Context) {
        $scope = Get-MspkiHostScope -HostName $CA.DnsHostName -LocalDomains @($Context.ForestDomains) -TrustedDomains @($Context.TrustedDomains)
    }
    $method = 'CA:GetCAProperty'
    $src = @('AD:EnrollmentServices', $method)
    $common = @{ Category = 'CA'; Target = $CA.Name; Endpoint = $CA.Config; RelatedCA = $CA.Name; Scope = $scope; Sources = $src }

    if (-not $CA.Config) {
        [void]$findings.Add((New-MspkiFinding @common -Status 'Warning' -StatusCode 'NOT_CONFIGURED' -Confidence 'Referenced' `
            -Message 'The Enrollment Services object has no dNSHostName, so the CA cannot be contacted.' `
            -Layers @{ DiscoveryStatus = 'Pass'; DnsStatus = 'NotApplicable' }))
        return [pscustomobject]@{ Data = $null; Findings = @($findings) }
    }
    if ($SkipNetwork) {
        Add-MspkiMethodOutcome -Method $method -Outcome 'Skipped' -Detail ('{0}: -SkipNetwork' -f $CA.Config)
        [void]$findings.Add((New-MspkiFinding @common -Status 'Skipped' -StatusCode 'NOT_APPLICABLE' -Confidence 'Referenced' `
            -Message 'CA properties were not read because -SkipNetwork was used.' -Layers @{ DiscoveryStatus = 'Skipped' }))
        return [pscustomobject]@{ Data = $null; Findings = @($findings) }
    }

    $dns = Resolve-MspkiDnsName -HostName $CA.DnsHostName -TimeoutMs ($TimeoutSeconds * 1000)
    if ($dns.Status -ne 'Pass') {
        Add-MspkiMethodOutcome -Method $method -Outcome 'Unreachable' -Detail ('{0}: DNS {1}' -f $CA.Config, $dns.Status)
        [void]$findings.Add((Set-MspkiScopeCap -Finding (New-MspkiFinding @common -Status 'Fail' -StatusCode $dns.StatusCode -Confidence 'Referenced' `
            -Message ('The CA host {0} does not resolve in DNS from this computer.' -f $CA.DnsHostName) `
            -Layers @{ DiscoveryStatus = 'Pass'; DnsStatus = $dns.Status } -Evidence @(('DNS: {0} after {1} ms. {2}' -f $dns.Status, $dns.ElapsedMs, $dns.Error)))))
        return [pscustomobject]@{ Data = $null; Findings = @($findings) }
    }
    $tcp = Test-MspkiTcpPort -HostName $CA.DnsHostName -Port 135 -TimeoutMs ($TimeoutSeconds * 1000)
    if ($tcp.Status -ne 'Pass') {
        Add-MspkiMethodOutcome -Method $method -Outcome 'Unreachable' -Detail ('{0}: TCP 135 {1}' -f $CA.Config, $tcp.Status)
        # FIX-7 (VERIFY-1 V1-15): read the state of Certificate Services another way, through the host's service manager (its path is
        # TCP 445; same CA host, proven by AD; read-only), so a blocked path is told from a stopped service when the account may read it.
        $msg = ('The CA host {0} does not accept RPC connections (TCP 135) from this computer.' -f $CA.DnsHostName)
        $ev = @(('DNS: {0}' -f ($dns.Addresses -join ', ')), ('TCP 135: {0} after {1} ms. {2}' -f $tcp.Status, $tcp.ElapsedMs, $tcp.Error))
        $srcT = @($src)
        $smb = Test-MspkiTcpPort -HostName $CA.DnsHostName -Port 445 -TimeoutMs ($TimeoutSeconds * 1000)
        if ($smb.Status -eq 'Pass') {
            $svcT = Get-MspkiCaServiceState -HostName $CA.DnsHostName -TimeoutSeconds ([math]::Max(30, $TimeoutSeconds * 6))
            $srcT += 'CAHost:ServiceState'
            $ev += Get-MspkiCaServiceEvidenceLine -ServiceState $svcT
            if ($svcT.Read -and $svcT.Running) {
                $msg = ('Certificate Services runs on the CA host {0}, but the host does not accept RPC connections (TCP 135) from this computer: the path from this computer to the CA is blocked.' -f $CA.DnsHostName)
                $ev += 'The service manager of the CA host answered over TCP 445, so the host is up; only the RPC path (TCP 135, then the dynamic RPC ports) is refused or filtered between this computer and the CA.'
            }
            elseif ($svcT.Read) {
                $ev += @((Get-MspkiCaServiceExitLine -ServiceState $svcT), 'TCP 135 is the RPC endpoint mapper of Windows itself, not of Certificate Services, so it is blocked on the path whether or not the CA service runs.') | Where-Object { $_ }
            }
        }
        else {
            $ev += ('TCP 445 (the path to the host''s service manager) did not answer either ({0}), so the state of Certificate Services was not read: the host may be down, or every path from this computer to it is filtered.' -f $smb.Status)
        }
        $commonT = $common.Clone(); $commonT['Sources'] = $srcT
        [void]$findings.Add((Set-MspkiScopeCap -Finding (New-MspkiFinding @commonT -Status 'Fail' -StatusCode $tcp.StatusCode -Confidence 'Referenced' `
            -Message $msg -Layers @{ DiscoveryStatus = 'Pass'; DnsStatus = 'Pass'; TcpStatus = $tcp.Status } -Evidence $ev)))
        return [pscustomobject]@{ Data = $null; Findings = @($findings) }
    }

    $limit = [math]::Max(15, $TimeoutSeconds * 4)
    $configs = @(Get-MspkiCaConfigCandidate -CA $CA)
    $tried = New-Object System.Collections.ArrayList
    $raw = $null
    $run = $null
    $usedConfig = ''
    foreach ($cfg in $configs) {
        Write-MspkiLog -Message ('CA connection string tried ({0} of {1}): {2} (time limit {3} s)' -f ($tried.Count + 1), $configs.Count, $cfg, $limit)
        $run = Invoke-MspkiTimeLimitedScript -ScriptBlock $script:MspkiCAPropertyReader -TimeoutSeconds $limit -ArgumentList @(
            $cfg, $script:MspkiCAProp, $script:MspkiCAPlainProps, $script:MspkiCAIndexedProps, $MaxCertIndex)
        $raw = $null
        if ($run.Completed) { $raw = @($run.Output | Where-Object { $_ -is [hashtable] }) | Select-Object -First 1 }
        $outcome = 'Error'; $detail = ''
        if ($run.TimedOut) { $outcome = 'Timeout'; $detail = ('no answer within {0} s' -f $limit) }
        elseif ($null -eq $raw) { $detail = ($run.Errors -join '; ') }
        elseif ($null -ne $raw.Fatal) { $outcome = ('Failed 0x{0}' -f $raw.Fatal.HResult); $detail = $raw.Fatal.Message }
        else { $outcome = 'Answered' }
        [void]$tried.Add(('{0} -> {1} in {2} ms{3}' -f $cfg, $outcome, $run.ElapsedMs, $(if ($detail) { ' (' + $detail + ')' } else { '' })))
        Write-MspkiLog -Message ('CA connection string {0}: {1} after {2} ms {3}' -f $cfg, $outcome, $run.ElapsedMs, $detail).Trim()
        if ($null -ne $raw -and $null -ne $raw.Trace) { Write-MspkiCaPropertyTrace -Trace @($raw.Trace) -Config $cfg }
        if ($outcome -eq 'Answered') { $usedConfig = $cfg; break }
        # Only an answer that says "no CA of that name here" is worth another connection string; anything else (timeout, access
        # denied, RPC unavailable) would give the same result with a different name.
        if ($null -eq $raw -or $null -eq $raw.Fatal -or $script:MspkiCaNameMismatchHResult -notcontains [string]$raw.Fatal.HResult) { break }
    }
    # FIX-7 V1-18: Certificate Services tells the service manager "Running" within tens of milliseconds of a start, but its interface
    # answers only about half a second later (longer when its start-up revocation check is slow; measured in VERIFY-1). A CA read in that
    # window fails at once with "RPC server unavailable", which looked like a refusal of the account. So a quick failure of that kind is
    # read once more after a short wait, unless the service is known to be stopped. The same read, the same host, nothing else.
    $retryEvidence = @()
    if ($null -ne $raw -and $null -ne $raw.Fatal -and [string]$raw.Fatal.HResult -in @('800706BA', '800706D9')) {
        $firstMs = Get-MspkiFirstCallElapsedMs -Raw $raw -Run $run
        $svc0 = Get-MspkiCaServiceState -HostName $CA.DnsHostName -TimeoutSeconds ([math]::Max(30, $TimeoutSeconds * 6))
        $stoppedKnown = ($null -ne $svc0 -and $svc0.Read -and -not $svc0.Running)
        if ($firstMs -ge 0 -and $firstMs -le 5000 -and -not $stoppedKnown) {
            $cfg = $(if ($usedConfig) { $usedConfig } else { [string]$configs[[math]::Max(0, $tried.Count - 1)] })
            $waitMs = [int]$script:MspkiCaStartRetryMs
            Write-MspkiLog -Message ('CA connection string {0}: quick 0x{1} after {2} ms; read once more after {3} ms (a CA that is starting answers a moment after its service runs)' -f $cfg, $raw.Fatal.HResult, $firstMs, $waitMs)
            Start-Sleep -Milliseconds $waitMs
            $run2 = Invoke-MspkiTimeLimitedScript -ScriptBlock $script:MspkiCAPropertyReader -TimeoutSeconds $limit -ArgumentList @(
                $cfg, $script:MspkiCAProp, $script:MspkiCAPlainProps, $script:MspkiCAIndexedProps, $MaxCertIndex)
            $raw2 = $null
            if ($run2.Completed) { $raw2 = @($run2.Output | Where-Object { $_ -is [hashtable] }) | Select-Object -First 1 }
            $o2 = $(if ($run2.TimedOut) { 'Timeout' } elseif ($null -eq $raw2) { 'Error' } elseif ($null -ne $raw2.Fatal) { 'Failed 0x{0}' -f $raw2.Fatal.HResult } else { 'Answered' })
            [void]$tried.Add(('{0} -> {1} in {2} ms (second attempt, {3:0.#} s after the first failed)' -f $cfg, $o2, $run2.ElapsedMs, ($waitMs / 1000.0)))
            if ($null -ne $raw2 -and $null -ne $raw2.Trace) { Write-MspkiCaPropertyTrace -Trace @($raw2.Trace) -Config $cfg }
            if ($o2 -eq 'Answered') {
                $retryEvidence = @(('The first attempt failed after {0} ms with 0x{1} ("RPC server unavailable"); a second attempt {2:0.#} s later answered. Certificate Services was most likely still starting: it tells the service manager "Running" a moment before the CA itself answers.' -f $firstMs, $raw.Fatal.HResult, ($waitMs / 1000.0)))
                $raw = $raw2; $run = $run2; $usedConfig = $cfg
            }
            else {
                $retryEvidence = @(('A second attempt {0:0.#} s later ended the same way ({1}), so this is not only a CA in the first moment of its start. A CA whose start-up revocation check is slow can take longer: if it was restarted in the last few minutes, run the check again.' -f ($waitMs / 1000.0), $o2))
            }
        }
    }
    $layers = @{ DiscoveryStatus = 'Pass'; DnsStatus = 'Pass'; TcpStatus = 'Pass' }
    $triedEvidence = @(('Connection string(s) tried: {0}' -f ($configs -join ' | '))) + @($tried | ForEach-Object { 'Attempt: {0}' -f $_ }) + @($retryEvidence)
    # FIX-1 item 1.1: a CA that did not answer after TCP 135 answered. The state of Certificate Services on that CA host is asked for
    # (read-only, that host only) so that "the service is not running" and "this account is refused" are not confused. A normal user
    # usually may not read it; then the finding says that the cause is not known.
    $commonSvc = @{} + $common
    $commonSvc['Sources'] = @($src) + @('CAHost:ServiceState')
    $newDiagFinding = {
        param($Diag, [string[]]$MoreEvidence = @())
        $made = New-MspkiFinding @commonSvc -Status $Diag.Status -StatusCode $Diag.StatusCode -Confidence $Diag.Confidence -Severity $Diag.Severity `
            -Layers @{ DiscoveryStatus = 'Pass'; DnsStatus = 'Pass'; TcpStatus = 'Pass'; ContentStatus = $Diag.Layer } `
            -Message $Diag.Message -Notes $Diag.Notes -Remediation $Diag.Remediation -Evidence ($triedEvidence + $Diag.Evidence + $MoreEvidence)
        # FINISH-1 (D23): the cause is confirmed only when the service state was READ on the CA host and is exactly "Stopped" (not
        # stopping, starting or paused: a script that starts the service would act on a state that is still changing).
        # C5-17 (D114): a service that ended with an error stops again, so its exit code must say that it was stopped normally or never started.
        if ($Diag.Kind -eq 'ServiceNotRunning' -and $null -ne $Diag.PSObject.Properties['ServiceStateRead'] -and [string]$Diag.ServiceStateRead -eq 'Stopped' -and $null -ne $Diag.PSObject.Properties['NormalStop'] -and $Diag.NormalStop -and $null -ne $Diag.PSObject.Properties['StartRepairs'] -and $Diag.StartRepairs) {
            Add-MspkiConfirmedCause -Finding $made -Cause 'ca-service-stopped' -Evidence ('The state of Certificate Services was read on the CA host {0} in this run: Stopped, and its exit code says that it did not end with an error.' -f $CA.DnsHostName)
        }
        return $made
    }
    if ($run.TimedOut) {
        $svc = Get-MspkiCaServiceState -HostName $CA.DnsHostName -TimeoutSeconds ([math]::Max(30, $TimeoutSeconds * 6))
        $diag = Get-MspkiCaRpcFailureDiagnosis -TimedOut -TimeLimitSeconds $limit -HostName $CA.DnsHostName -CAName $CA.Name -ServiceState $svc -IsRoot:(@($CA.Certificates | Where-Object { $null -ne $_ -and $_.Subject -eq $_.Issuer }).Count -gt 0) -IssuerName (Get-MspkiCaIssuerName -CA $CA)
        Add-MspkiMethodOutcome -Method $method -Outcome $diag.Outcome -Detail ($tried -join '; ') -ElapsedMs $run.ElapsedMs
        [void]$findings.Add((Set-MspkiScopeCap -Finding (& $newDiagFinding $diag)))
        return [pscustomobject]@{ Data = $null; Findings = @($findings) }
    }
    if ($null -eq $raw) {
        Add-MspkiMethodOutcome -Method $method -Outcome 'Error' -Detail (($run.Errors -join '; ')) -ElapsedMs $run.ElapsedMs
        [void]$findings.Add((New-MspkiErrorFinding -ErrorInfo (New-MspkiErrorInfo -Class 'Error' -Message ($run.Errors -join '; ')) `
            -Category 'CA' -Target $CA.Name -Endpoint $CA.Config -RelatedCA $CA.Name -Sources $src -Scope $scope -Evidence $triedEvidence `
            -Action 'reading CA properties over DCOM'))
        return [pscustomobject]@{ Data = $null; Findings = @($findings) }
    }
    if ($null -ne $raw.Fatal) {
        # The first call decides the CA-wide result, so it is classified here and not by the generic table: the codes for "file not
        # found", "invalid argument" and "class not registered" mean different things for different calls.
        $hr = [string]$raw.Fatal.HResult
        $class = 'Error'
        if ($script:MspkiHResultClass.ContainsKey($hr)) { $class = $script:MspkiHResultClass[$hr] }
        # A5-04 / PD-9: the method outcome has the class of the finding, so the coverage list never says "Unreachable" beside "refused".
        $diag = $null
        if ($hr -in @('800706BA', '800706D9')) {
            $svc = Get-MspkiCaServiceState -HostName $CA.DnsHostName -TimeoutSeconds ([math]::Max(30, $TimeoutSeconds * 6))
            $diag = Get-MspkiCaRpcFailureDiagnosis -HResult $hr -ElapsedMs (Get-MspkiFirstCallElapsedMs -Raw $raw -Run $run) -HostName $CA.DnsHostName -CAName $CA.Name -ServiceState $svc -IsRoot:(@($CA.Certificates | Where-Object { $null -ne $_ -and $_.Subject -eq $_.Issuer }).Count -gt 0) -IssuerName (Get-MspkiCaIssuerName -CA $CA)
        }
        $outcome = $(if ($null -ne $diag) { $diag.Outcome } else { $class })
        Add-MspkiMethodOutcome -Method $method -Outcome $outcome -Detail ('{0}: 0x{1}' -f ($tried -join '; '), $hr) -ElapsedMs $run.ElapsedMs
        if ($script:MspkiCaNameMismatchHResult -contains $hr) {
            $f = New-MspkiFinding @common -Status 'Fail' -StatusCode 'CONFIG_MISMATCH' -Confidence 'Referenced' -Layers @{ DiscoveryStatus = 'Pass'; DnsStatus = 'Pass'; TcpStatus = 'Pass'; ContentStatus = 'Fail' } `
                -Message ('The host {0} answered, but no Certification Authority named {1} was found there (HRESULT 0x{2}).' -f $CA.DnsHostName, $CA.Name, $hr) `
                -Evidence ($triedEvidence + @(('HResult: 0x{0}' -f $hr), ('Message: {0}' -f $raw.Fatal.Message))) `
                -Notes 'The Enrollment Services object in AD names a CA that this host does not answer for. The Certificate Services service may be stopped or uninstalled, the CA may have been renamed or moved, or the AD object may be left over. If other CAs on the same kind of host answer, compare the CA name with the one shown by the CA itself.'
        }
        elseif ($hr -eq '80094011') {
            # CHECK-5 C5-16: the CA itself answered. It takes no request from this account on this computer, so nobody in the same position enrolls.
            $f = New-MspkiFinding @common -Status 'Warning' -StatusCode 'PERMISSION_DENIED' -Confidence 'Confirmed' -Severity 'Medium' -Rule 'ca-refuses-requests' -Layers @{ DiscoveryStatus = 'Pass'; DnsStatus = 'Pass'; TcpStatus = 'Pass'; ContentStatus = 'PermissionDenied' } `
                -Message ('The CA {0} on {1} answered and refused the request of this account, so its settings were not read. Users and computers that get the same answer cannot enroll through this CA.' -f $CA.Name, $CA.DnsHostName) `
                -Evidence ($triedEvidence + @(('Answer of the CA itself: 0x{0} (the CA does not take requests from this account or this computer).' -f $hr), 'Certificate Services runs and the network path works: the answer came from the CA.', ('Message: {0}' -f $raw.Fatal.Message))) `
                -Notes ('The account running the tool needs {0} (or its Request Certificates permission), and the CA must take requests from other computers.' -f (Get-MspkiRightPhrase -Kind CaRead -Name ([string]$CA.Name)))
        }
        elseif ($hr -eq '80040154') {
            $f = New-MspkiFinding @common -Status 'Skipped' -StatusCode 'NOT_APPLICABLE' -Confidence 'Referenced' -Layers @{ DiscoveryStatus = 'Skipped' } `
                -Message 'The Windows component that asks a Certification Authority for its properties is not registered on this computer, so no CA can be asked for its properties from here.' `
                -Evidence ($triedEvidence + @('Component: COM class CertificateAuthority.Request', 'HResult: 0x80040154 (class not registered)', ('Message: {0}' -f $raw.Fatal.Message))) `
                -Notes 'This is a limit of the computer running the tool, not a finding about the CA.'
        }
        elseif ($null -ne $diag) {
            $f = & $newDiagFinding $diag @(('HResult: 0x{0}' -f $hr), ('Message: {0}' -f $raw.Fatal.Message))
        }
        else {
            $notes = ''
            if ($class -eq 'PermissionDenied') { $notes = 'The CA itself answered "access denied": the CA service is running and refuses this account. The account running the tool needs {0} (or its Request Certificates permission).' -f (Get-MspkiRightPhrase -Kind CaRead -Name ([string]$CA.Name)) }
            if ($class -eq 'Unreachable') { $notes = 'TCP 135 answered but the CA did not: the Certificate Services service may be stopped, or dynamic RPC ports are blocked.' }
            $f = New-MspkiErrorFinding -ErrorInfo (New-MspkiErrorInfo -Class $class -HResult ('0x' + $hr) -Message $raw.Fatal.Message) `
                -Category 'CA' -Target $CA.Name -Endpoint $CA.Config -RelatedCA $CA.Name -Sources $src -Scope $scope -Evidence $triedEvidence `
                -Action 'reading CA properties over DCOM' -UnreachableStatus 'Fail' -Notes $notes
        }
        [void]$findings.Add((Set-MspkiScopeCap -Finding $f))
        return [pscustomobject]@{ Data = $null; Findings = @($findings) }
    }
    $props = ConvertFrom-MspkiCAPropertyResult -Raw $raw
    $props | Add-Member -NotePropertyName 'ConfigUsed' -NotePropertyValue $usedConfig -Force
    Add-MspkiMethodOutcome -Method $method -Outcome 'Success' `
        -Detail ('{0}: {1} signing certificate(s), {2} property error(s); {3} call(s) traced in the log' -f $usedConfig, $props.SigningCertCount, $props.PropertyErrors.Count, @($raw.Trace | Where-Object { $_ }).Count) `
        -ElapsedMs $run.ElapsedMs
    $ev = @(
        ('Connection string that answered: {0}' -f $usedConfig),
        ('Connection string(s) tried: {0}' -f ($tried -join ' | ')),
        ('CA type: {0} ({1})' -f $props.CATypeName, $props.CAType),
        ('CA name (CA): {0}' -f $props.CAName),
        ('DNS name (CA): {0}' -f $props.DnsName),
        ('CA signing certificates: {0}' -f $props.SigningCertCount)
    )
    $ev += @($retryEvidence)   # FIX-7 V1-18: the CA answered on the second attempt.
    foreach ($s in $props.SigningCertificates) {
        $tp = ''
        if ($null -ne $s.Certificate) { $tp = $s.Certificate.Thumbprint }
        $ev += ('Signing certificate [{0}] {1}: state {2}, CRL state {3}, thumbprint {4}' -f $s.Index, $s.CAVersion, $s.StateName, $s.CrlStateName, $tp)
    }
    if ($props.ProductVersion) { $ev += ('Product version: {0}' -f $props.ProductVersion) }
    $ev += ('Templates offered (CA): {0}' -f $props.Templates.Count)
    if ($null -ne $props.KraCertCount) { $ev += ('KRA certificates: {0} (used: {1})' -f $props.KraCertCount, $props.KraCertUsedCount) }
    if ($null -ne $props.RoleSeparation) { $ev += ('Role separation enabled: {0}' -f $props.RoleSeparation) }
    foreach ($e in $props.PropertyErrors) { $ev += ('Property {0} not read: {1} {2}' -f $e.Property, $e.Class, $e.HResult) }
    if ($props.DnsName -and $props.DnsName -ne $CA.DnsHostName) {
        $ev += ('Note: the CA reports DNS name {0}, AD has {1}.' -f $props.DnsName, $CA.DnsHostName)
    }
    $status = 'Information'; $code = 'OK'
    $msg = ('CA properties read from {0}: {1}, {2} signing certificate(s).' -f $CA.Config, $props.CATypeName, $props.SigningCertCount)
    $layers['ContentStatus'] = 'Pass'
    [void]$findings.Add((New-MspkiFinding @common -Status $status -StatusCode $code -Confidence 'Confirmed' `
        -Role (Get-MspkiCARoleFromType -CATypeName $props.CATypeName) -Message $msg -Layers $layers -Evidence $ev))
    return [pscustomobject]@{ Data = $props; Findings = @($findings) }
}

function Get-MspkiCARoleFromType {
    [CmdletBinding()]
    param([string]$CATypeName)
    if ($script:MspkiSchema.Role -contains $CATypeName) { return $CATypeName }
    return 'Unknown'
}

function Get-MspkiCaIssuerName {
    # FIX-2 B5: the issuer of the newest non-self-signed certificate on a CA's Enrollment Services object ('' for a root or none).
    param($CA)
    $c = @($CA.Certificates | Where-Object { $null -ne $_ -and $_.Subject -ne $_.Issuer } | Sort-Object NotAfter -Descending) | Select-Object -First 1
    if ($null -eq $c) { return '' }
    return [string]$c.Issuer
}
