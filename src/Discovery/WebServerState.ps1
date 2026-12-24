# State of the IIS site and application pool on a web server that serves a PKI address (FIX-8, owner decision D31). Read-only and in-box:
#   - the web service (W3SVC) through the host's service manager (Get-Service), as for Certificate Services;
#   - the sites, their bindings, applications and pools, and the run-time state of each site and pool (the GetState query), through the
#     IIS management provider (WMI namespace root/WebAdministration) over WinRM with Kerberos, the session type of the CA-side settings;
#   - on this computer only, when that provider is not installed: the in-box IIS management module (WebAdministration) in a separate,
#     time-limited runspace that is closed afterwards.
# Nothing is started, stopped, recycled or changed. Bounded: the read is made only for a host that is not a CA host and that this run's own
# evidence shows serving a PKI address (an address from AD, CA properties or a verified certificate or CRL) that failed in a way a stopped
# site or pool explains (Add-MspkiWebSiteStateEvidence). Reading IIS needs local Administrators on the web server (the message names the host): without that the result
# is "not read" with the reason, never a guess, and the finding says "Could not check". The read adds evidence only: it never changes a
# status, so it never changes the exit code (D19, D27).

# Runs inside a separate runspace (Invoke-MspkiTimeLimitedScript), so it must be self-contained.
$script:MspkiWebHostStateReader = {
    param([string]$HostName, [bool]$Local, [int]$OperationSeconds)
    $r = @{ Read = $false; Method = ''; Service = ''; ServiceError = ''; Sites = @(); Pools = @{}; Error = '' }
    # The web service on this computer: its service manager. On another computer: the same WinRM session as the IIS read (the service
    # manager path can take tens of seconds when its ports are closed).
    if ($Local) {
        try { $r.Service = [string](Get-Service -Name 'W3SVC' -ErrorAction Stop).Status }
        catch { $r.ServiceError = ([string]$_.Exception.Message).Trim() }
    }
    $names = @{ 0 = 'Starting'; 1 = 'Started'; 2 = 'Stopping'; 3 = 'Stopped'; 4 = 'Unknown' }
    # DAY-3 N2-2: GetState's return value as an unsigned 32-bit number; anything but 0 to 4 is 'Unknown' (never an [int] overflow).
    $stateName = { param($o) $c = $(if ($null -eq $o -or $null -eq $o.ReturnValue) { [int64]-1 } else { [int64]$o.ReturnValue -band 0xFFFFFFFFL }); if ($c -ge 0 -and $c -le 4) { [string]$names[[int]$c] } else { 'Unknown' } }
    $cimError = ''
    $s = $null
    try {
        $q = @{ Namespace = 'root/WebAdministration'; OperationTimeoutSec = $OperationSeconds; ErrorAction = 'Stop' }
        if (-not $Local) {
            $s = New-CimSession -ComputerName $HostName -Authentication Kerberos -SessionOption (New-CimSessionOption -Protocol Wsman) -OperationTimeoutSec $OperationSeconds -ErrorAction Stop
            $q.CimSession = $s
            try {
                $w = Get-CimInstance -CimSession $s -ClassName 'Win32_Service' -Filter "Name='W3SVC'" -Property @('Name', 'State') -OperationTimeoutSec $OperationSeconds -ErrorAction Stop
                if ($null -ne $w) { $r.Service = $(if ([string]$w.State -eq 'Running') { 'Running' } else { [string]$w.State }) } else { $r.ServiceError = 'the host has no service W3SVC' }
            }
            catch { $r.ServiceError = ([string]$_.Exception.Message).Trim() }
        }
        $apps = @(Get-CimInstance @q -ClassName 'Application')
        $pools = @{}
        foreach ($p in @(Get-CimInstance @q -ClassName 'ApplicationPool')) {
            $st = Invoke-CimMethod -InputObject $p -MethodName 'GetState' -OperationTimeoutSec $OperationSeconds -ErrorAction Stop
            $pools[[string]$p.Name] = (& $stateName $st)
        }
        $sites = New-Object System.Collections.ArrayList
        foreach ($x in @(Get-CimInstance @q -ClassName 'Site')) {
            $st = Invoke-CimMethod -InputObject $x -MethodName 'GetState' -OperationTimeoutSec $OperationSeconds -ErrorAction Stop
            $myApps = @($apps | Where-Object { [string]$_.SiteName -eq [string]$x.Name } | ForEach-Object { @{ Path = [string]$_.Path; Pool = [string]$_.ApplicationPool } })
            $root = @($myApps | Where-Object { $_.Path -eq '/' } | ForEach-Object { $_.Pool }) | Select-Object -First 1
            [void]$sites.Add(@{ Name = [string]$x.Name; State = (& $stateName $st); RootPool = [string]$root; Apps = $myApps
                    Bindings = @(@($x.Bindings) | Where-Object { $null -ne $_ } | ForEach-Object { @{ Protocol = [string]$_.Protocol; Info = [string]$_.BindingInformation } }) })
        }
        $r.Sites = $sites.ToArray(); $r.Pools = $pools; $r.Method = 'CIM'; $r.Read = $true
    }
    catch { $cimError = ([string]$_.Exception.Message).Trim() }
    finally { if ($null -ne $s) { try { Remove-CimSession -CimSession $s -ErrorAction SilentlyContinue } catch { $null = $_ } } }
    if (-not $r.Read -and $Local) {
        try {
            Import-Module -Name 'WebAdministration' -ErrorAction Stop
            $pools = @{}
            foreach ($p in @(Get-ChildItem -LiteralPath 'IIS:\AppPools' -ErrorAction Stop)) { $pools[[string]$p.Name] = [string](Get-WebAppPoolState -Name $p.Name -ErrorAction Stop).Value }
            $sites = New-Object System.Collections.ArrayList
            foreach ($x in @(Get-Website -ErrorAction Stop)) {
                $myApps = @(@{ Path = '/'; Pool = [string]$x.applicationPool }) + @(Get-WebApplication -Site $x.Name -ErrorAction Stop | ForEach-Object { @{ Path = [string]$_.path; Pool = [string]$_.applicationPool } })
                [void]$sites.Add(@{ Name = [string]$x.Name; State = [string](Get-WebsiteState -Name $x.Name -ErrorAction Stop).Value; RootPool = [string]$x.applicationPool; Apps = $myApps
                        Bindings = @(@($x.bindings.Collection) | Where-Object { $null -ne $_ } | ForEach-Object { @{ Protocol = [string]$_.protocol; Info = [string]$_.bindingInformation } }) })
            }
            $r.Sites = $sites.ToArray(); $r.Pools = $pools; $r.Method = 'Module'; $r.Read = $true
        }
        catch { $r.Error = ([string]$_.Exception.Message).Trim() }
    }
    if (-not $r.Read -and -not $r.Error) { $r.Error = $cimError }
    return $r
}

function ConvertTo-MspkiWebReadReason {
    <#
    .SYNOPSIS
    Why an IIS read failed, in plain words (FIX-8). Pure.
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][AllowNull()][string]$Detail, [bool]$Local = $false)
    $d = ([string]$Detail).Trim().TrimEnd('.')
    if ($d -match '(?i)Invalid namespace|0x8004100e') { return 'the IIS management provider (WMI namespace root/WebAdministration) is not installed on that web server' }
    if ($d -match '(?i)insufficient permissions|Access is denied|access denied|0x80070005|refused|elevated status') {
        return $(if ($Local) { 'this account may not read the IIS configuration of this computer' } else { 'the web server refused this account' })
    }
    if ($d -match '(?i)WebAdministration.*(not loaded|was not found|no valid module)|module .*WebAdministration') { return 'the IIS management tools are not installed on this computer' }
    if ($d -match '(?i)WinRM|WS-Management|cannot complete the operation') { return 'the web server did not accept remote management (WinRM) from this computer' }
    if (-not $d) { return 'the read returned nothing' }
    return $d
}

function Get-MspkiWebHostState {
    <#
    .SYNOPSIS
    Reads the state of the web service, the IIS sites (with bindings and applications) and the application pools on one web server, with
    a hard time limit. Read-only. Cached per host for the run.

    .OUTPUTS
    { HostName; Local; Read; Method; Service; ServiceError; Sites; Pools; Detail; ElapsedMs }
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$HostName,
        [switch]$Local,
        [int]$TimeoutSeconds = 30
    )
    $key = 'iis|{0}' -f $HostName
    $cached = Get-MspkiProbeCacheEntry -Key $key
    if ($null -ne $cached) { return $cached }
    $o = [ordered]@{ HostName = $HostName; Local = [bool]$Local; Read = $false; Method = ''; Service = ''; ServiceError = ''; Sites = @(); Pools = @{}; Detail = ''; ElapsedMs = [int64]0 }
    $op = [math]::Max(10, [math]::Min(60, [int]($TimeoutSeconds / 2)))
    $run = Invoke-MspkiTimeLimitedScript -ScriptBlock $script:MspkiWebHostStateReader -TimeoutSeconds $TimeoutSeconds `
        -ArgumentList @($HostName, [bool]$Local, $op) -ProgressText 'Reading the state of the web site'
    $o.ElapsedMs = [int64]$run.ElapsedMs
    $raw = $null
    if ($run.Completed) { $raw = @($run.Output | Where-Object { $_ -is [hashtable] -and $_.ContainsKey('Read') -and $_.ContainsKey('Sites') }) | Select-Object -First 1 }
    if ($run.TimedOut) { $o.Detail = ('no answer within {0} s' -f $TimeoutSeconds) }
    elseif ($null -eq $raw) { $o.Detail = $(if (@($run.Errors).Count -gt 0) { (@($run.Errors) -join '; ') } else { 'the read returned nothing' }) }
    else {
        $o.Service = [string]$raw.Service; $o.ServiceError = [string]$raw.ServiceError
        if ($raw.Read -eq $true) { $o.Read = $true; $o.Method = [string]$raw.Method; $o.Sites = @($raw.Sites); $o.Pools = $raw.Pools }
        else { $o.Detail = [string]$raw.Error }
    }
    $res = [pscustomobject]$o
    Add-MspkiMethodOutcome -Method 'WebHost:IisState' -Outcome $(if ($res.Read) { 'Success' } elseif ($run.TimedOut) { 'Timeout' } else { 'NotRead' }) -ElapsedMs $res.ElapsedMs `
        -Detail $(if ($res.Read) { '{0}: {1} site(s), {2} pool(s) read' -f $HostName, @($res.Sites).Count, @($res.Pools.Keys).Count } else { '{0}: {1}' -f $HostName, (ConvertTo-MspkiWebReadReason -Detail $res.Detail -Local ([bool]$Local)) })
    Set-MspkiProbeCacheEntry -Key $key -Value $res
    return $res
}

function Get-MspkiWebHostOwnName {
    <#
    .SYNOPSIS
    The own name of the computer behind an address name that is only a second DNS record (LAB-7, seen live): remote management answers to the
    computer's own name, not to such a name. Returns that name, or an empty text.

    .DESCRIPTION
    A name counts only when all of this holds: the address name has no computer account; the other name comes from the reverse DNS of the same
    address and leads back to it; it is a full name in this forest's DNS domains; and the forest holds a computer account for it. Two or
    three searches for exactly these names in the global catalog, no enumeration. Cached for the run.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory = $true)][string]$HostName,
        [AllowEmptyCollection()][string[]]$Addresses = @(),
        [AllowEmptyCollection()][string[]]$ForestDomains = @(),
        [Parameter(Mandatory = $true)][string]$DomainController,
        [int]$TimeoutSeconds = 5
    )
    $key = 'ownname|{0}' -f $HostName
    $cached = Get-MspkiProbeCacheEntry -Key $key
    if ($null -ne $cached) { return [string]$cached.Name }
    $name = ''
    $wait = [math]::Max(5, $TimeoutSeconds * 2)
    if ([string](Get-MspkiHostComputerAccount -HostName $HostName -Server $DomainController -TimeoutSeconds $wait).State -eq 'NoAccount') {
        foreach ($a in @($Addresses | Where-Object { $_ } | Select-Object -First 2)) {
            $r = Resolve-MspkiDnsEntry -HostName $a -TimeoutMs ([math]::Max(1000, $TimeoutSeconds * 1000))
            if ($null -eq $r -or [string]$r.Status -ne 'Pass' -or @($r.Addresses) -notcontains $a) { continue }
            $own = ConvertTo-MspkiHostName ([string]$r.CanonicalName)
            if (-not $own -or $own -eq $HostName -or @($ForestDomains | Where-Object { $_ -and $own.EndsWith('.' + $_) }).Count -eq 0) { continue }
            if ([string](Get-MspkiHostComputerAccount -HostName $own -Server $DomainController -TimeoutSeconds $wait).State -eq 'AccountExists') { $name = $own; break }
        }
    }
    Set-MspkiProbeCacheEntry -Key $key -Value ([pscustomobject]@{ Name = $name })
    return $name
}

function Get-MspkiWebHostReadTarget {
    <#
    .SYNOPSIS
    Which computer to read for the host of a PKI address, and whether it may be read (D31). The address's host may be a DNS alias: the
    computer is its canonical name (the DNS answer of this run). Local is true when that computer is this one (its name, or an address of
    this computer). Allowed is false for a remote computer outside this forest's DNS domains (a remote read sends this account's Kerberos
    ticket; hard rule 4) and for a name that did not resolve.

    .OUTPUTS
    { HostName; Local; Allowed; Why; Addresses }
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$HostName, [AllowEmptyCollection()][string[]]$ForestDomains = @(), [int]$TimeoutSeconds = 5,
        # With a domain controller: when the name is only a second DNS record of a computer, that computer's own name is read (Get-MspkiWebHostOwnName).
        [AllowEmptyString()][string]$DomainController = '')
    $h = ConvertTo-MspkiHostName $HostName
    $e = Resolve-MspkiDnsEntry -HostName $h -TimeoutMs ([math]::Max(1000, $TimeoutSeconds * 1000))
    $o = [ordered]@{ HostName = $h; Local = $false; Allowed = $false; Why = ''; Addresses = @() }
    if ($null -eq $e -or [string]$e.Status -ne 'Pass') { $o.Why = 'its name did not resolve in this run'; return [pscustomobject]$o }
    $canon = $(if ([string]$e.CanonicalName) { ConvertTo-MspkiHostName ([string]$e.CanonicalName) } else { $h })
    $o.HostName = $canon; $o.Addresses = @($e.Addresses)
    $mine = @()
    $myName = ''
    try {
        $g = [System.Net.NetworkInformation.IPGlobalProperties]::GetIPGlobalProperties()
        $myName = ConvertTo-MspkiHostName ($(if ($g.DomainName) { '{0}.{1}' -f $g.HostName, $g.DomainName } else { $g.HostName }))
        foreach ($nic in [System.Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces()) {
            foreach ($a in $nic.GetIPProperties().UnicastAddresses) { $mine += $a.Address.IPAddressToString }
        }
    }
    catch { $null = $_ }
    $o.Local = ($canon -eq $myName -or $h -eq $myName -or @($o.Addresses | Where-Object { $_ -notmatch '^(127\.|::1$)' -and $mine -contains $_ }).Count -gt 0)
    if ($o.Local) { $o.Allowed = $true; return [pscustomobject]$o }
    $roots = @($ForestDomains | Where-Object { $_ } | ForEach-Object { ([string]$_).ToLowerInvariant().TrimEnd('.') })
    if (@($roots | Where-Object { $canon -eq $_ -or $canon.EndsWith('.' + $_) }).Count -gt 0) {
        $o.Allowed = $true
        if ($DomainController -and $canon -eq $h) {
            $own = Get-MspkiWebHostOwnName -HostName $h -Addresses @($o.Addresses) -ForestDomains $roots -DomainController $DomainController -TimeoutSeconds $TimeoutSeconds
            if ($own) { $o.HostName = $own }
        }
    }
    else { $o.Why = 'the computer is outside this forest''s DNS domains' }
    return [pscustomobject]$o
}

function Select-MspkiWebSiteForAddress {
    <#
    .SYNOPSIS
    The IIS site(s) of a state read that serve an address: a binding with the address's scheme and port, and either the address's own host
    name or no host name (a binding with the host name wins). Also the application pool that serves the address's path (the application
    with the longest matching path; else the site's root pool) and its state. Pure.

    .OUTPUTS
    { Sites; Pool; PoolState; Scheme; Port }
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$State, [Parameter(Mandatory = $true)][string]$Url)
    $u = $null
    $o = [ordered]@{ Sites = @(); Pool = ''; PoolState = ''; Scheme = ''; Port = 0 }
    if (-not [System.Uri]::TryCreate($Url, [System.UriKind]::Absolute, [ref]$u)) { return [pscustomobject]$o }
    $o.Scheme = $u.Scheme; $o.Port = $u.Port
    $exact = New-Object System.Collections.ArrayList
    $wild = New-Object System.Collections.ArrayList
    foreach ($s in @($State.Sites | Where-Object { $null -ne $_ })) {
        $kind = ''
        foreach ($b in @($s.Bindings | Where-Object { $null -ne $_ })) {
            if ([string]$b.Protocol -ne $u.Scheme) { continue }
            $m = [regex]::Match([string]$b.Info, '^(.*):(\d+):(.*)$')
            if (-not $m.Success -or [int]$m.Groups[2].Value -ne $u.Port) { continue }
            $hh = $m.Groups[3].Value.Trim().ToLowerInvariant()
            if ($hh -eq $u.Host.ToLowerInvariant()) { $kind = 'exact'; break }
            if (-not $hh) { $kind = 'wild' }
        }
        if ($kind -eq 'exact') { [void]$exact.Add($s) } elseif ($kind -eq 'wild') { [void]$wild.Add($s) }
    }
    if ($exact.Count -gt 0) { $o.Sites = [object[]]$exact.ToArray() } else { $o.Sites = [object[]]$wild.ToArray() }
    $first = @($o.Sites) | Select-Object -First 1
    if ($null -ne $first) {
        $path = $u.AbsolutePath.ToLowerInvariant()
        $best = $null
        foreach ($a in @($first.Apps | Where-Object { $null -ne $_ })) {
            $ap = ([string]$a.Path).ToLowerInvariant().TrimEnd('/')
            if ($ap -and -not ($path -eq $ap -or $path.StartsWith($ap + '/'))) { continue }
            if ($null -eq $best -or $ap.Length -gt ([string]$best.Path).TrimEnd('/').Length) { $best = $a }
        }
        $o.Pool = $(if ($null -ne $best -and [string]$best.Pool) { [string]$best.Pool } else { [string]$first.RootPool })
        if ($o.Pool -and $null -ne $State.Pools -and $State.Pools.ContainsKey($o.Pool)) { $o.PoolState = [string]$State.Pools[$o.Pool] }
    }
    return [pscustomobject]$o
}
