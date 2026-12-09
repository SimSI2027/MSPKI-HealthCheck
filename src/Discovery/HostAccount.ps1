# The search for a host's computer account (AUDIT-6B ruling B4-16; owner decision D25; docs/FIX-MODE.md section 12.6): the second of
# the two facts that together prove a CA host no longer exists (Get-MspkiCaRetirementProof). Read-only: two searches in the global
# catalog of the selected domain controller. "No account" is claimed only when the same search, by the same account, finds the domain
# controller's own computer account: an account that cannot see computer accounts proves nothing by finding none.

function Get-MspkiHostComputerAccount {
    <#
    .SYNOPSIS
    Whether the forest holds a computer account for a DNS host name. Returns { HostName; State; Detail }: AccountExists, NoAccount, or
    NotSearched (-SkipNetwork, no domain controller, the search failed, or this account cannot see computer accounts there).

    .DESCRIPTION
    One global catalog search for a computer whose dNSHostName is the name or that carries the service name HOST/<name>. When it finds
    nothing, a control search for the domain controller's own account decides between NoAccount and NotSearched.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$HostName,
        [AllowEmptyString()][string]$Server = '',
        [ValidateRange(1, 600)][int]$TimeoutSeconds = 10,
        [switch]$SkipNetwork
    )
    $h = ConvertTo-MspkiHostName $HostName
    $o = [ordered]@{ HostName = $h; State = 'NotSearched'; Detail = '' }
    if ($SkipNetwork) { $o.Detail = 'not searched: the run was made with -SkipNetwork'; return [pscustomobject]$o }
    if (-not $Server) { $o.Detail = 'not searched: no domain controller is selected'; return [pscustomobject]$o }
    if (-not $h) { $o.Detail = 'not searched: the CA object names no host'; return [pscustomobject]$o }
    $find = {
        param([string]$Name, [bool]$WithServiceName)
        $v = ConvertTo-MspkiLdapFilterValue -Value $Name
        $filter = $(if ($WithServiceName) { '(&(objectCategory=computer)(|(dNSHostName={0})(servicePrincipalName=HOST/{0})))' -f $v } else { '(&(objectCategory=computer)(dNSHostName={0}))' -f $v })
        @(Get-MspkiLdapObject -Server $Server -BaseDN '' -GlobalCatalog -Scope Subtree -Filter $filter -Properties @('distinguishedName') -TimeoutSeconds $TimeoutSeconds)
    }
    try {
        $hit = @(& $find $h $true)
        if ($hit.Count -gt 0) {
            $o.State = 'AccountExists'
            $o.Detail = ('the global catalog on {0} holds {1} computer account(s) for {2}: {3}' -f $Server, $hit.Count, $h, [string]@($hit[0]['distinguishedname'])[0])
        }
        else {
            $control = @(& $find (ConvertTo-MspkiHostName $Server) $false)
            if ($control.Count -gt 0) {
                $o.State = 'NoAccount'
                $o.Detail = ('the global catalog on {0} was searched for the DNS host name and the host service name of {1}: no computer account (the same search finds the domain controller''s own account)' -f $Server, $h)
            }
            else {
                $o.Detail = ('not searched: this account cannot see computer accounts in the global catalog on {0} (the control search for the domain controller''s own account found nothing), so finding none proves nothing' -f $Server)
            }
        }
    }
    catch [System.OperationCanceledException] { throw }
    catch { $o.State = 'NotSearched'; $o.Detail = ('not searched: {0}' -f (Get-MspkiErrorInfo $_).Message) }
    Write-MspkiLog -Message ('Computer account of {0}: {1}; {2}' -f $h, $o.State, $o.Detail)
    return [pscustomobject]$o
}

function Get-MspkiCaHostFact {
    <#
    .SYNOPSIS
    The two facts about the host of an Enterprise CA that this computer could not resolve: what the DNS servers of the forest say when
    asked directly (Get-MspkiDomainDnsAnswer), and whether the directory holds a computer account for it (Get-MspkiHostComputerAccount).
    Returns { Dns; Directory }. Read-only; contacts only domain controllers of this forest.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$CA, [AllowNull()]$Inventory, [int]$TimeoutSeconds = 5, [switch]$SkipNetwork)
    $selected = ''
    if ($null -ne $Inventory -and $null -ne $Inventory.PSObject.Properties['AdContext'] -and $null -ne $Inventory.AdContext) { $selected = [string]$Inventory.AdContext.DomainController }
    $hostName = ConvertTo-MspkiHostName ([string]$CA.DnsHostName)
    $dns = Get-MspkiForestDnsAnswer -HostName $hostName -Inventory $Inventory -TimeoutSeconds $TimeoutSeconds -SkipNetwork:$SkipNetwork
    $dir = Get-MspkiHostComputerAccount -HostName $hostName -Server $selected -TimeoutSeconds ([Math]::Max(5, $TimeoutSeconds * 2)) -SkipNetwork:$SkipNetwork
    return [pscustomobject]@{ Dns = $dns; Directory = $dir }
}

function Get-MspkiForestDnsAnswer {
    <#
    .SYNOPSIS
    What the DNS servers of this forest say about a host name when asked directly (Get-MspkiDomainDnsAnswer): the domain controllers
    of the host's own domain first, then the selected one, then the rest of the forest (at most three are asked). The forest's DNS
    domains bound what can be proven. Read-only; contacts only domain controllers of this forest. Shared by the CA host facts and the
    missing-alias cause (FIX-6).
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$HostName, [AllowNull()]$Inventory, [int]$TimeoutSeconds = 5, [switch]$SkipNetwork)
    $ctx = $null
    if ($null -ne $Inventory -and $null -ne $Inventory.PSObject.Properties['AdContext']) { $ctx = $Inventory.AdContext }
    $selected = ''; $roots = @()
    if ($null -ne $ctx) { $selected = [string]$ctx.DomainController; $roots = @($ctx.ForestDomains | Where-Object { $_ } | ForEach-Object { [string]$_ }) }
    $h = ConvertTo-MspkiHostName $HostName
    $zone = ''
    $i = $h.IndexOf('.')
    if ($i -gt 0) { $zone = $h.Substring($i + 1) }
    $dcs = @(Get-MspkiLeadDomainController | ForEach-Object { $_ } | Where-Object { $_ } | ForEach-Object { ConvertTo-MspkiHostName ([string]$_) })
    $servers = @(@($dcs | Where-Object { $zone -and $_.EndsWith('.' + $zone) }) + @($(if ($selected) { ConvertTo-MspkiHostName $selected })) + @($dcs) | Where-Object { $_ } | Select-Object -Unique)
    return (Get-MspkiDomainDnsAnswer -HostName $h -Servers $servers -Roots $roots -TimeoutMs ($TimeoutSeconds * 1000) -SkipNetwork:$SkipNetwork)
}

function Get-MspkiHostOperatingSystem {
    <#
    .SYNOPSIS
    PQC-1 (PQ-10): the operating system that AD records for the computer accounts of the given PKI hosts. Returns one row per host:
    { HostName; Found; OperatingSystem; Version; Build; Detail }.

    .DESCRIPTION
    Bounded (hard rule 4): only host names this run already proved to be PKI hosts are passed in (CA hosts, hosts that serve PKI addresses,
    NDES, CEP and CES hosts, and this computer); the forest's computers are never enumerated. One global catalog search on the selected
    domain controller for the dNSHostName values, attributes operatingSystem and operatingSystemVersion only. A normal user can read them.
    #>
    [CmdletBinding()]
    param(
        [string[]]$HostName = @(),
        [AllowEmptyString()][string]$Server = '',
        [ValidateRange(1, 600)][int]$TimeoutSeconds = 10,
        [switch]$SkipNetwork
    )
    $names = @($HostName | Where-Object { $_ } | ForEach-Object { ConvertTo-MspkiHostName ([string]$_) } | Where-Object { $_ -and $_.Contains('.') } | Select-Object -Unique)
    $rows = [ordered]@{}
    foreach ($n in $names) { $rows[$n] = [pscustomobject][ordered]@{ HostName = $n; Found = $false; OperatingSystem = ''; Version = ''; Build = 0; Detail = 'not searched' } }
    if ($names.Count -eq 0) { return @() }
    if (-not $Server) { foreach ($r in $rows.Values) { $r.Detail = 'not searched: no domain controller is selected' }; return @($rows.Values) }
    $filter = '(&(objectCategory=computer)(|{0}))' -f (($names | ForEach-Object { '(dNSHostName={0})' -f (ConvertTo-MspkiLdapFilterValue -Value $_) }) -join '')
    try {
        # The global catalog finds the account in any domain of the forest; it does not carry operatingSystem, so each account is then read
        # (base scope, two attributes) in its own domain: on the selected domain controller for its domain, otherwise through the domain's
        # DNS name, which reaches a domain controller of this forest (hard rule 4). With -SkipNetwork only the selected one is asked.
        $hits = @(Get-MspkiLdapObject -Server $Server -BaseDN '' -GlobalCatalog -Scope Subtree -Filter $filter -Properties @('dNSHostName', 'distinguishedName') -TimeoutSeconds $TimeoutSeconds)
        foreach ($r in $rows.Values) { $r.Detail = 'no computer account with this DNS host name in the global catalog' }
        $myDomain = ''; $i = $Server.IndexOf('.'); if ($i -gt 0) { $myDomain = $Server.Substring($i + 1).ToLowerInvariant() }
        foreach ($h in $hits) {
            $hn = ConvertTo-MspkiHostName ([string]@($h['dnshostname'])[0])
            if (-not $hn -or -not $rows.Contains($hn)) { continue }
            $r = $rows[$hn]
            $r.Found = $true
            $dn = [string]@($h['distinguishedname'])[0]
            $dom = ((@([regex]::Matches($dn, '(?i)(?:^|,)DC=([^,]+)') | ForEach-Object { $_.Groups[1].Value })) -join '.').ToLowerInvariant()
            $srv = $(if (-not $dom -or $dom -eq $myDomain) { $Server } elseif ($SkipNetwork) { '' } else { $dom })
            if (-not $srv) { $r.Detail = 'found in the global catalog; its domain was not asked (-SkipNetwork)'; continue }
            try {
                $o = @(Get-MspkiLdapObject -Server $srv -BaseDN $dn -Scope Base -Properties @('operatingSystem', 'operatingSystemVersion') -TimeoutSeconds $TimeoutSeconds)
                if ($o.Count -gt 0) {
                    $r.OperatingSystem = [string]@($o[0]['operatingsystem'])[0]; $r.Version = [string]@($o[0]['operatingsystemversion'])[0]
                    if ($r.Version -match '\((\d+)\)') { $r.Build = [int]$Matches[1] }
                    $r.Detail = ('computer object read on {0}' -f $srv)
                }
            }
            catch [System.OperationCanceledException] { throw }
            catch { $r.Detail = ('found in the global catalog; its operating system was not read: {0}' -f (Get-MspkiErrorInfo $_).Message) }
        }
    }
    catch [System.OperationCanceledException] { throw }
    catch { foreach ($r in $rows.Values) { $r.Detail = ('not searched: {0}' -f (Get-MspkiErrorInfo $_).Message) } }
    return @($rows.Values)
}