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
    $ctx = $null
    if ($null -ne $Inventory -and $null -ne $Inventory.PSObject.Properties['AdContext']) { $ctx = $Inventory.AdContext }
    $selected = ''; $roots = @()
    if ($null -ne $ctx) { $selected = [string]$ctx.DomainController; $roots = @($ctx.ForestDomains | Where-Object { $_ } | ForEach-Object { [string]$_ }) }
    $hostName = ConvertTo-MspkiHostName ([string]$CA.DnsHostName)
    $zone = ''
    $i = $hostName.IndexOf('.')
    if ($i -gt 0) { $zone = $hostName.Substring($i + 1) }
    # Domain controllers of the host's own domain first, then the selected one, then the rest of the forest.
    $dcs = @(Get-MspkiLeadDomainController | ForEach-Object { $_ } | Where-Object { $_ } | ForEach-Object { ConvertTo-MspkiHostName ([string]$_) })
    $servers = @(@($dcs | Where-Object { $zone -and $_.EndsWith('.' + $zone) }) + @($(if ($selected) { ConvertTo-MspkiHostName $selected })) + @($dcs) | Where-Object { $_ } | Select-Object -Unique)
    $dns = Get-MspkiDomainDnsAnswer -HostName $hostName -Servers $servers -Roots $roots -TimeoutMs ($TimeoutSeconds * 1000) -SkipNetwork:$SkipNetwork
    $dir = Get-MspkiHostComputerAccount -HostName $hostName -Server $selected -TimeoutSeconds ([Math]::Max(5, $TimeoutSeconds * 2)) -SkipNetwork:$SkipNetwork
    return [pscustomobject]@{ Dns = $dns; Directory = $dir }
}
