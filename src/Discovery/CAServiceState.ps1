# State of the Certificate Services service on a CA host (FIX-1 item 1.1, owner decision OD-11). Read-only and in-box: one query of
# one named service through the Windows service manager of that host (the Get-Service cmdlet). Nothing is started, stopped or changed.
# Bounded: the host is an Enterprise CA host named by the Enrollment Services container in AD (an authoritative source), and the query is
# made only after the read of that CA failed, to tell "the service is not running" from "this account is refused".
# The query needs rights on the CA host that a normal domain user does not have; then the result is "not read", never a guess.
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
    $res = [pscustomobject]$o
    $outcome = $(if ($res.Read) { 'Success' } elseif ($run.TimedOut) { 'Timeout' } else { 'NotRead' })
    Add-MspkiMethodOutcome -Method 'CAHost:ServiceState' -Outcome $outcome -ElapsedMs $res.ElapsedMs `
        -Detail $(if ($res.Read) { '{0}: {1} is {2}' -f $HostName, $script:MspkiServiceDisplayName[$ServiceName], $res.State } else { '{0}: {1}' -f $HostName, $res.Detail })
    Set-MspkiProbeCacheEntry -Key $key -Value $res
    return $res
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
    return ('Certificate Services service state on the CA host {0}: could not be read with this account ({1}). Reading it needs rights on the CA host, or its service manager is not reachable from this computer; the tool cannot tell which.' -f $ServiceState.HostName, ([string]$ServiceState.Detail).TrimEnd('.'))
}
