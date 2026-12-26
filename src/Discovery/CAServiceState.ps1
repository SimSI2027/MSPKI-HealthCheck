# State of the Certificate Services service on a CA host (FIX-1 item 1.1, owner decision OD-11). Read-only and in-box: one query of
# one named service through the Windows service manager of that host (the Get-Service cmdlet). Nothing is started, stopped or changed.
# Bounded: the host is an Enterprise CA host named by the Enrollment Services container in AD (an authoritative source), and the query is
# made only after the read of that CA failed, to tell "the service is not running" from "this account is refused".
# The query needs local Administrators on the CA host, which a normal domain user does not have; then the result is "not read", never a guess.
# FIX-6 (A6B-10): the same read, on the same hosts, of the Online Responder service (OCSPSvc), made only after an OCSP responder on an
# Enterprise CA host answered a valid OCSP request with an error, to tell "the service is stopped" from another fault behind /ocsp.

$script:MspkiCaServiceName = 'CertSvc'
$script:MspkiServiceDisplayName = @{ CertSvc = 'Certificate Services'; OCSPSvc = 'Online Responder service (OCSPSvc)' }

# Runs inside a separate runspace (Invoke-MspkiTimeLimitedScript), so it must be self-contained.
$script:MspkiCaServiceStateReader = {
    param([string]$HostName, [string]$ServiceName)
    $result = @{ Read = $false; State = ''; Error = '' }
    try {
        $s = Get-Service -ComputerName $HostName -Name $ServiceName -ErrorAction Stop
        $result.State = [string]$s.Status
        $result.Read = $true
    }
    catch { $result.Error = ([string]$_.Exception.Message).Trim() }
    return $result
}

# FIX-6 (AUDIT-6B A6B-41): why a stopped Certificate Services stopped. One read-only WMI query of the one service on the CA host over
# WinRM (the session type of the CA-side settings, owner decision D11): its exit code, its service-specific exit code and its start mode.
# Made only after the service state was read as not running. Needs the rights of the CA-side settings; otherwise "not read".
# Runs inside a separate runspace (Invoke-MspkiTimeLimitedScript), so it must be self-contained.
$script:MspkiCaServiceExitReader = {
    param([string]$HostName, [int]$OperationSeconds)
    $r = @{ Read = $false; ExitCode = [int64]-1; SpecificExitCode = [int64]0; StartMode = ''; Error = '' }
    $s = $null
    try {
        $s = New-CimSession -ComputerName $HostName -Authentication Kerberos -SessionOption (New-CimSessionOption -Protocol Wsman) -OperationTimeoutSec $OperationSeconds -ErrorAction Stop
        $x = Get-CimInstance -CimSession $s -ClassName 'Win32_Service' -Filter "Name='CertSvc'" -Property @('Name', 'ExitCode', 'ServiceSpecificExitCode', 'StartMode') -OperationTimeoutSec $OperationSeconds -ErrorAction Stop
        if ($null -ne $x) { $r.Read = $true; $r.ExitCode = [int64]$x.ExitCode; $r.SpecificExitCode = [int64]$x.ServiceSpecificExitCode; $r.StartMode = [string]$x.StartMode }
        else { $r.Error = 'the host has no service CertSvc' }
    }
    catch { $r.Error = ([string]$_.Exception.Message).Trim() }
    finally { if ($null -ne $s) { try { Remove-CimSession -CimSession $s -ErrorAction SilentlyContinue } catch { $null = $_ } } }
    return $r
}

function Get-MspkiCaServiceState {
    <#
    .SYNOPSIS
    Reads the state of Certificate Services (CertSvc) on a CA host, with a hard time limit. Read-only.

    .DESCRIPTION
    Returns Read = $true and State (Running, Stopped, StartPending, ...) only when the host's service manager answered this account.
    Every other outcome (access refused, service manager not reachable, no such service, no answer in time) is Read = $false with the
    reason in Detail: the cmdlet reports all of them with the same error, so they are not told apart and no state is ever guessed.
    The result is cached per host for the run.

    .OUTPUTS
    { HostName; Read; State; Running; Detail; ElapsedMs }
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$HostName,
        [int]$TimeoutSeconds = 30,
        # CertSvc, or OCSPSvc on an Enterprise CA host after its OCSP responder failed (FIX-6). No other service is read.
        [ValidateSet('CertSvc', 'OCSPSvc')][string]$ServiceName = 'CertSvc'
    )
    $key = 'svc|{0}|{1}' -f $HostName, $ServiceName
    $cached = Get-MspkiProbeCacheEntry -Key $key
    if ($null -ne $cached) { return $cached }
    $o = [ordered]@{ HostName = $HostName; Service = $ServiceName; Read = $false; State = ''; Running = $false; Detail = ''; ElapsedMs = [int64]0 }
    $run = Invoke-MspkiTimeLimitedScript -ScriptBlock $script:MspkiCaServiceStateReader -TimeoutSeconds $TimeoutSeconds `
        -ArgumentList @($HostName, $ServiceName) -ProgressText 'Reading the CA service state'
    $o.ElapsedMs = [int64]$run.ElapsedMs
    $raw = $null
    if ($run.Completed) { $raw = @($run.Output | Where-Object { $_ -is [hashtable] -and $_.ContainsKey('Read') -and $_.ContainsKey('State') }) | Select-Object -First 1 }
    if ($run.TimedOut) { $o.Detail = ('no answer within {0} s' -f $TimeoutSeconds) }
    elseif ($null -eq $raw) { $o.Detail = $(if (@($run.Errors).Count -gt 0) { (@($run.Errors) -join '; ') } else { 'the query returned nothing' }) }
    elseif ($raw.Read -eq $true -and [string]$raw.State) {
        $o.Read = $true; $o.State = [string]$raw.State; $o.Running = ([string]$raw.State -eq 'Running')
    }
    else { $o.Detail = $(if ([string]$raw.Error) { [string]$raw.Error } else { 'the query returned no state' }) }
    # FIX-6 (AUDIT-6A A6A-27): a service that is starting, stopping, pausing, resuming or paused is read once more after a short wait,
    # so a CA that was starting during the run is not reported down. Both states are kept (FirstState, ReadTwice).
    $o.FirstState = $o.State; $o.ReadTwice = $false
    if ($o.Read -and $o.State -match 'Pending$|^Paused$') {
        Start-Sleep -Seconds 3
        $again = Invoke-MspkiTimeLimitedScript -ScriptBlock $script:MspkiCaServiceStateReader -TimeoutSeconds $TimeoutSeconds -ArgumentList @($HostName, $ServiceName) -ProgressText 'Reading the CA service state again'
        $r2 = $null
        if ($again.Completed) { $r2 = @($again.Output | Where-Object { $_ -is [hashtable] -and $_.ContainsKey('Read') -and $_.ContainsKey('State') }) | Select-Object -First 1 }
        if ($null -ne $r2 -and $r2.Read -eq $true -and [string]$r2.State) { $o.ReadTwice = $true; $o.State = [string]$r2.State; $o.Running = ([string]$r2.State -eq 'Running') }
    }
    # FIX-6 (A6B-41): for a Certificate Services that is not running, why it stopped (read-only, with rights; otherwise "not read").
    $o.ExitRead = $false; $o.ExitCode = [int64]-1; $o.SpecificExitCode = [int64]0; $o.StartMode = ''; $o.ExitDetail = ''
    if ($o.Read -and $o.State -eq 'Stopped' -and $ServiceName -eq 'CertSvc') {
        $op = [math]::Max(10, [math]::Min(60, [int]($TimeoutSeconds / 2)))
        $x = Invoke-MspkiTimeLimitedScript -ScriptBlock $script:MspkiCaServiceExitReader -TimeoutSeconds $TimeoutSeconds -ArgumentList @($HostName, $op) -ProgressText 'Reading why Certificate Services stopped'
        $xr = $null
        if ($x.Completed) { $xr = @($x.Output | Where-Object { $_ -is [hashtable] -and $_.ContainsKey('Read') -and $_.ContainsKey('ExitCode') }) | Select-Object -First 1 }
        if ($null -ne $xr -and $xr.Read) { $o.ExitRead = $true; $o.ExitCode = [int64]$xr.ExitCode; $o.SpecificExitCode = [int64]$xr.SpecificExitCode; $o.StartMode = [string]$xr.StartMode }
        elseif ($x.TimedOut) { $o.ExitDetail = ('no answer within {0} s' -f $TimeoutSeconds) }
        elseif ($null -ne $xr) { $o.ExitDetail = [string]$xr.Error }
        else { $o.ExitDetail = $(if (@($x.Errors).Count -gt 0) { (@($x.Errors) -join '; ') } else { 'the query returned nothing' }) }
        Add-MspkiMethodOutcome -Method 'CAHost:ServiceExitCode' -Outcome $(if ($o.ExitRead) { 'Success' } elseif ($x.TimedOut) { 'Timeout' } else { 'NotRead' }) -ElapsedMs ([int64]$x.ElapsedMs) `
            -Detail $(if ($o.ExitRead) { '{0}: Certificate Services exit code {1}, service-specific 0x{2:X8}' -f $HostName, $o.ExitCode, ([uint32]($o.SpecificExitCode -band 0xFFFFFFFFL)) } else { '{0}: {1}' -f $HostName, $o.ExitDetail })
    }    $res = [pscustomobject]$o
    $outcome = $(if ($res.Read) { 'Success' } elseif ($run.TimedOut) { 'Timeout' } else { 'NotRead' })
    Add-MspkiMethodOutcome -Method 'CAHost:ServiceState' -Outcome $outcome -ElapsedMs $res.ElapsedMs `
        -Detail $(if ($res.Read) { '{0}: {1} is {2}' -f $HostName, $script:MspkiServiceDisplayName[$ServiceName], $res.State } else { '{0}: {1}' -f $HostName, $res.Detail })
    Set-MspkiProbeCacheEntry -Key $key -Value $res
    return $res
}

function ConvertTo-MspkiServiceReadReason {
    <#
    .SYNOPSIS
    FIX-7 (VERIFY-1 V1-13): why a service-state read failed, in plain words instead of the system's own text. Get-Service reports a
    service manager that hides its services from the account as "Cannot find any service with service name ...", and a refusal as
    "Cannot open Service Control Manager ..."; other texts (a time limit, an empty answer) are already plain and are kept. Pure.
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][AllowNull()][string]$Detail)
    $d = ([string]$Detail).Trim().TrimEnd('.')
    if ($d -match '(?i)^Cannot find any service with service name') { return 'the host''s service manager did not show the service to this account: the account may not read services there, or the service is not installed' }
    if ($d -match '(?i)Cannot open Service Control Manager|Access is denied') { return 'the host''s service manager refused this account' }
    return $d
}

function Get-MspkiCaServiceEvidenceLine {
    <#
    .SYNOPSIS
    The evidence line for a service-state read: the state as read (a fact), or that it could not be read and what that means.
    #>
    [CmdletBinding()]
    param([AllowNull()]$ServiceState)
    if ($null -eq $ServiceState) { return 'Certificate Services service state on the CA host: not asked.' }
    if ($ServiceState.Read) { return ('Certificate Services service state on the CA host {0}: {1} (read from the host''s service manager in this run).' -f $ServiceState.HostName, $ServiceState.State) }
    return ('Certificate Services service state on the CA host {0}: could not be read with this account ({1}). Reading it needs {2}, or its service manager is not reachable from this computer; the tool cannot tell which.' -f $ServiceState.HostName, (ConvertTo-MspkiServiceReadReason -Detail ([string]$ServiceState.Detail)), (Get-MspkiRightPhrase -Kind LocalAdmin -Name ([string]$ServiceState.HostName) -Role 'the CA host'))
}

function Get-MspkiCaServiceExitLine {
    <#
    .SYNOPSIS
    FIX-6 (A6B-41): the evidence line for why a stopped Certificate Services stopped: its exit code as read on the CA host, or that it was
    not read and why. '' when the state was not read or the service runs.
    #>
    [CmdletBinding()]
    param([AllowNull()]$ServiceState)
    if ($null -eq $ServiceState -or -not $ServiceState.Read -or $ServiceState.Running) { return '' }
    if ($null -eq $ServiceState.PSObject.Properties['ExitRead']) { return '' }
    if (-not $ServiceState.ExitRead) {
        return ('Why Certificate Services stopped on {0}: its exit code was not read ({1}). Reading it needs {2} (remote management, as for the CA-side settings).' -f $ServiceState.HostName, ([string]$ServiceState.ExitDetail).TrimEnd('.'), (Get-MspkiRightPhrase -Kind LocalAdmin -Name ([string]$ServiceState.HostName) -Role 'the CA host'))
    }
    $spec = [uint32]([int64]$ServiceState.SpecificExitCode -band 0xFFFFFFFFL)
    $mode = $(if ([string]$ServiceState.StartMode) { ', start mode {0}' -f $ServiceState.StartMode } else { '' })
    $known = @{ [uint32]2148081683 = 'the revocation server was offline'; [uint32]2148081682 = 'no revocation check could be made'; [uint32]2148073494 = 'the key of the CA was not found' }
    # The Windows error numbers a service ends with, in plain words (CHECK-5 C5-17).
    $plain = @{ 2 = 'a file was not found'; 3 = 'a folder was not found'; 5 = 'access was refused'; 21 = 'a drive was not ready'; 112 = 'a disk was full'; 1067 = 'the service ended by itself, unexpectedly'; 1077 = 'nobody has tried to start it since the computer started' }
    if ([int64]$ServiceState.ExitCode -eq 1066 -and $spec -ne 0) {
        $what = $(if ($known.ContainsKey($spec)) { ' ({0})' -f $known[$spec] } else { '' })
        return ('Certificate Services on {0} stopped with the service-specific exit code 0x{1:X8}{2}{3} (read on the CA host in this run).' -f $ServiceState.HostName, $spec, $what, $mode)
    }
    if ([int64]$ServiceState.ExitCode -eq 0) { return ('Certificate Services on {0} stopped with exit code 0 (a normal stop){1} (read on the CA host in this run).' -f $ServiceState.HostName, $mode) }
    $words = $(if ($plain.ContainsKey([int]$ServiceState.ExitCode)) { ' ({0})' -f $plain[[int]$ServiceState.ExitCode] } else { '' })
    return ('Certificate Services on {0} stopped with exit code {1}{2}{3} (read on the CA host in this run).' -f $ServiceState.HostName, $ServiceState.ExitCode, $words, $mode)
}
