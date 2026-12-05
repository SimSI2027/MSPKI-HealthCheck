# The direct question to the domain's own DNS servers (AUDIT-6B ruling B4-16; owner decision D25; docs/FIX-MODE.md section 12.6).
# "This computer cannot resolve a name" is a fact about this computer: its DNS servers, its suffixes, a local name-resolution rule.
# Whether the name exists is a question for the DNS servers of the name's own domain. This file asks them, read-only: for one host name
# the run already holds, one SOA query for its zone and one address query per server, DNS only (no hosts file, no NetBIOS, no LLMNR),
# with the in-box resolver cmdlet (Resolve-DnsName -Server). Hard rule 4: the servers are handed in by the caller and are domain
# controllers of this forest (Configuration partition plus live evidence); a DNS query sends no credentials. Off with -SkipNetwork.
# Nothing here judges a CA: the answer is one of the two facts Get-MspkiCaRetirementProof needs.

function Get-MspkiDomainDnsScript {
    # Self-contained script for the time-limited runspace. Data in, data out (hashtables of strings); nothing is written.
    # Per server: State = Resolves (an address or an alias came back), NameExists (the name is there, without an address record),
    # NoSuchName (the server holds the zone and says the name does not exist), NotAuthoritative (the server does not hold a zone of
    # this forest for the name, so its "no" proves nothing), NoAnswer (no answer in time, a server failure, anything else).
    return {
        param([string]$Name, [string]$Zone, [string[]]$Servers, [string[]]$Roots)
        $codeOf = {
            param($Err)
            $ex = $Err.Exception
            while ($null -ne $ex.InnerException -and -not ($ex -is [System.ComponentModel.Win32Exception])) { $ex = $ex.InnerException }
            if ($ex -is [System.ComponentModel.Win32Exception]) { return [int]$ex.NativeErrorCode }
            return 9999
        }
        $res = New-Object System.Collections.ArrayList
        foreach ($s in $Servers) {
            $o = @{ Server = $s; State = 'NoAnswer'; Detail = ''; ZoneName = '' }
            # 1. Does this server hold the zone of the name? Its SOA record must come back, for the zone itself or a zone above it,
            #    and that zone must lie inside a DNS domain of this forest. A zone outside the forest (a public zone the server only
            #    reaches by recursion, or a split-DNS name whose inside view this server does not hold) proves nothing here.
            $holds = $false
            try {
                $recs = @(Resolve-DnsName -Name $Zone -Type SOA -Server $s -DnsOnly -NoHostsFile -QuickTimeout -ErrorAction Stop)
                foreach ($r in @($recs | Where-Object { [string]$_.Type -eq 'SOA' })) {
                    $zn = ([string]$r.Name).TrimEnd('.').ToLowerInvariant()
                    if (-not $zn -or -not ($Zone -eq $zn -or $Zone.EndsWith('.' + $zn))) { continue }
                    $inForest = $false
                    foreach ($root in @($Roots)) { if ($root -and ($zn -eq $root -or $zn.EndsWith('.' + $root))) { $inForest = $true } }
                    if ($inForest) { $holds = $true; $o.ZoneName = $zn; break }
                }
                if (-not $holds) { $o.State = 'NotAuthoritative'; $o.Detail = 'did not answer with the SOA record of a zone of this forest for the name' }
            }
            catch {
                $c = & $codeOf $_
                if ($c -eq 9003) { $o.State = 'NotAuthoritative'; $o.Detail = 'does not know the zone' }
                else { $o.State = 'NoAnswer'; $o.Detail = ('no answer about the zone ({0})' -f ([string]$_.Exception.Message).Trim()) }
            }
            if ($holds) {
                $o.State = 'NoAnswer'
                $nameError = 0; $noData = 0; $failed = ''
                foreach ($t in 'A', 'AAAA') {
                    try {
                        $recs = @(Resolve-DnsName -Name $Name -Type $t -Server $s -DnsOnly -NoHostsFile -QuickTimeout -ErrorAction Stop)
                        $ans = @($recs | Where-Object { [string]$_.Section -eq 'Answer' -and @('A', 'AAAA', 'CNAME') -contains [string]$_.Type })
                        if ($ans.Count -gt 0) { $o.State = 'Resolves'; $o.Detail = ('resolves the name ({0} record)' -f [string]$ans[0].Type); break }
                        $noData++
                    }
                    catch {
                        $c = & $codeOf $_
                        if ($c -eq 9003) { $nameError++ } elseif ($c -eq 9501) { $noData++ } else { $failed = ([string]$_.Exception.Message).Trim() }
                    }
                }
                if ($o.State -ne 'Resolves') {
                    if ($failed) { $o.State = 'NoAnswer'; $o.Detail = ('no answer about the name ({0})' -f $failed) }
                    elseif ($nameError -eq 2) { $o.State = 'NoSuchName'; $o.Detail = ('holds the zone {0} and says the name does not exist' -f $o.ZoneName) }
                    elseif ($noData -gt 0) { $o.State = 'NameExists'; $o.Detail = 'holds the name, without an address record' }
                }
            }
            [void]$res.Add($o)
        }
        return $res.ToArray()
    }
}

function Get-MspkiDomainDnsState {
    <#
    .SYNOPSIS
    One state from the answers of the servers that were asked (pure): NoSuchName only when at least one server that holds the zone
    says the name does not exist and none resolves it or holds it; Resolves when one does and none says no; Mixed when they disagree;
    NoAnswer when no server gave either answer; NotAsked when none was asked.
    #>
    [CmdletBinding()]
    param([AllowNull()][AllowEmptyCollection()][object[]]$Answers = @())
    $list = @($Answers | Where-Object { $null -ne $_ })
    if ($list.Count -eq 0) { return 'NotAsked' }
    $no = @($list | Where-Object { [string]$_.State -eq 'NoSuchName' }).Count
    $yes = @($list | Where-Object { @('Resolves', 'NameExists') -contains [string]$_.State }).Count
    if ($no -gt 0 -and $yes -gt 0) { return 'Mixed' }
    if ($no -gt 0) { return 'NoSuchName' }
    if ($yes -gt 0) { return 'Resolves' }
    return 'NoAnswer'
}

function Get-MspkiDomainDnsAnswer {
    <#
    .SYNOPSIS
    Asks DNS servers of a host's own domain directly whether the host name exists (ruling B4-16). Read-only, bounded, cached.

    .DESCRIPTION
    At most three of the given servers are asked, each one SOA query for the zone (the host name without its first label) and one
    address query (A, then AAAA) for the name, DNS only. Returns { HostName; Zone; State; Servers; Answers ({ Server; State; Detail });
    Detail }. State: NoSuchName, Resolves, Mixed, NoAnswer (see Get-MspkiDomainDnsState) or NotAsked (-SkipNetwork, no server, a name
    without a domain, no DnsClient module). Only NoSuchName says anything about the host, and only together with the directory
    (Get-MspkiCaRetirementProof).

    .PARAMETER Servers
    DNS names of domain controllers of this forest (the caller takes them from the Configuration partition; hard rule 4).

    .PARAMETER Roots
    The DNS domains of this forest: a server counts as holding the zone only when the zone it answers for lies inside one of them.
    Without them nothing can be proven (every answer is NotAuthoritative).
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$HostName,
        [AllowEmptyCollection()][string[]]$Servers = @(),
        [AllowEmptyCollection()][string[]]$Roots = @(),
        [ValidateRange(100, 600000)][int]$TimeoutMs = 5000,
        [switch]$SkipNetwork
    )
    $h = ConvertTo-MspkiHostName $HostName
    $o = [ordered]@{ HostName = $h; Zone = ''; State = 'NotAsked'; Servers = @(); Answers = @(); Detail = '' }
    $labels = @($h -split '\.' | Where-Object { $_ })
    if ($labels.Count -lt 3) { $o.Detail = 'not asked: the host name has no DNS domain'; return [pscustomobject]$o }
    $o.Zone = ($labels[1..($labels.Count - 1)] -join '.')
    if ($SkipNetwork) { $o.Detail = 'not asked: the run was made with -SkipNetwork'; return [pscustomobject]$o }
    $ask = @($Servers | Where-Object { $_ } | ForEach-Object { ConvertTo-MspkiHostName $_ } | Where-Object { $_ -and $_ -ne $h } | Select-Object -Unique | Select-Object -First 3)
    if ($ask.Count -eq 0) { $o.Detail = 'not asked: no domain controller of this forest is known to ask'; return [pscustomobject]$o }
    if ($null -eq (Get-Command -Name 'Resolve-DnsName' -ErrorAction SilentlyContinue)) { $o.Detail = 'not asked: the DnsClient module (Resolve-DnsName) is not on this computer'; return [pscustomobject]$o }
    $key = 'domdns|' + $h + '|' + ($ask -join ',')
    $cached = Get-MspkiProbeCacheEntry -Key $key
    if ($null -ne $cached) { return $cached }
    $o.Servers = $ask
    $roots = @($Roots | Where-Object { $_ } | ForEach-Object { ([string]$_).Trim().TrimEnd('.').ToLowerInvariant() } | Select-Object -Unique)
    $limit = [int][Math]::Min(120, [Math]::Max(10, [Math]::Ceiling(($TimeoutMs / 1000.0) * 3 * $ask.Count)))
    $call = Invoke-MspkiTimeLimitedScript -ScriptBlock (Get-MspkiDomainDnsScript) -ArgumentList @($h, $o.Zone, [string[]]$ask, [string[]]$roots) -TimeoutSeconds $limit -ProgressText ('DNS servers of {0}: {1}' -f $o.Zone, $h)
    $answers = New-Object System.Collections.ArrayList
    foreach ($a in @($call.Output | ForEach-Object { $_ })) {
        if ($a -is [hashtable] -and $a.Server) { [void]$answers.Add([pscustomobject]@{ Server = [string]$a.Server; State = [string]$a.State; Detail = [string]$a.Detail }) }
    }
    $o.Answers = $answers.ToArray()
    $o.State = $(if ($answers.Count -eq 0) { 'NoAnswer' } else { Get-MspkiDomainDnsState -Answers $o.Answers })
    $said = (@($o.Answers | ForEach-Object { '{0} {1}' -f $_.Server, $_.Detail }) -join '; ')
    if (-not $said) { $said = $(if ($call.TimedOut) { ('no answer within {0} s' -f $limit) } elseif (@($call.Errors).Count -gt 0) { (@($call.Errors) -join '; ') } else { 'no answer' }) }
    $o.Detail = ('asked {0} DNS server(s) of this forest directly about {1}: {2}' -f $ask.Count, $h, $said)
    $r = [pscustomobject]$o
    Set-MspkiProbeCacheEntry -Key $key -Value $r
    Write-MspkiLog -Message ('Domain DNS {0}: {1}; {2}' -f $h, $r.State, $r.Detail)
    return $r
}
