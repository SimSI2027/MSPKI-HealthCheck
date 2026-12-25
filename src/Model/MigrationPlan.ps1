#Requires -Version 5.1
# Migration Planner, scenario "Replace a server", CA role (NIGHT-2, slice MIG-1; design: docs/MIGRATION-DESIGN.md, record: docs/MIG-1.md).
# PURE: it reads the results of a run (live or loaded from disk) and returns a plan. It reads nothing on the network, writes nothing and
# never runs a command: the runbook commands are text for a person (design section 2). Migration results never change the PKI score or
# the exit code (they are not findings).
# Evidence states (design section 6): Confirmed (read in this run), Inferred (derived from confirmed facts by the rule named), Unresolved
# (expected, not found; says what is missing), Inaccessible (needs a right this account did not have; names the right), NotApplicable
# (with the reason).

$script:MspkiMigrationStates = @('Confirmed', 'Inferred', 'Unresolved', 'Inaccessible', 'NotApplicable')
$script:MspkiMigrationKnowledgeCache = $null

function Get-MspkiMigrationKnowledge {
    <#
    .SYNOPSIS
    The Migration Planner's data files (src/Knowledge/Migration.psd1 and MigrationRunbook.psd1), read once with Import-PowerShellDataFile.
    #>
    [CmdletBinding()]
    param()
    if ($null -eq $script:MspkiMigrationKnowledgeCache) {
        $dir = Join-Path (Split-Path -Parent $PSScriptRoot) 'Knowledge'
        $k = Import-PowerShellDataFile -LiteralPath (Join-Path $dir 'Migration.psd1')
        $r = Import-PowerShellDataFile -LiteralPath (Join-Path $dir 'MigrationRunbook.psd1')
        $k['Steps'] = @($r.Steps); $k['RoleRemoval'] = $r.RoleRemoval; $k['Snippets'] = $r.Snippets
        $script:MspkiMigrationKnowledgeCache = $k
    }
    return $script:MspkiMigrationKnowledgeCache
}

function Get-MspkiMigrationWord {
    <#
    .SYNOPSIS
    The plain words for one code of a migration plan, from the one table that the written plan, the comparison, the map data and the window
    share (src/Knowledge/Migration.psd1, Words; a phase has its title in Phases). A value that is not in the table comes back as it is.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][ValidateSet('Address', 'Result', 'Evidence', 'Until', 'Case', 'Verdict', 'Complexity', 'Role', 'CaType', 'Node', 'Link', 'Comparison', 'Phase')][string]$Kind,
        [AllowEmptyString()][AllowNull()][string]$Value)
    $kb = Get-MspkiMigrationKnowledge
    if ($Kind -eq 'Phase') { $p = @($kb.Phases | Where-Object { [string]$_.Id -eq $Value })[0]; if ($null -ne $p) { return [string]$p.Title }; return $Value }
    if ($Value -and $kb.Words[$Kind].ContainsKey($Value)) { return [string]$kb.Words[$Kind][$Value] }
    return $Value
}

function New-MspkiMigrationFact {
    <#
    .SYNOPSIS
    One fact of a migration plan with its evidence state. Inaccessible needs the right that unlocks it; Unresolved and NotApplicable need
    the reason (what is missing, or why it does not apply).
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$Id,
        [Parameter(Mandatory = $true)][string]$Name,
        [AllowNull()]$Value = $null,
        [Parameter(Mandatory = $true)][ValidateSet('Confirmed', 'Inferred', 'Unresolved', 'Inaccessible', 'NotApplicable')][string]$State,
        [string]$Source = '',
        [string]$Right = '',
        [string]$Reason = ''
    )
    if ($State -eq 'Inaccessible' -and -not $Right) { throw ('Fact {0}: Inaccessible must name the right that unlocks it.' -f $Id) }
    if ($State -in @('Unresolved', 'NotApplicable') -and -not $Reason) { throw ('Fact {0}: {1} must say why.' -f $Id, $State) }
    if ($State -eq 'Inferred' -and -not $Reason) { throw ('Fact {0}: Inferred must name the rule it was derived by.' -f $Id) }
    return [pscustomobject][ordered]@{ Id = $Id; Name = $Name; Value = $Value; State = $State; Source = $Source; Right = $Right; Reason = $Reason }
}

function Get-MspkiMigrationProp {
    # Null-safe property read for objects loaded from JSON or built live.
    param($Object, [string]$Name)
    if ($null -eq $Object) { return $null }
    if ($Object -is [hashtable]) { if ($Object.ContainsKey($Name)) { return $Object[$Name] } else { return $null } }
    $p = $Object.PSObject.Properties[$Name]
    if ($null -eq $p) { return $null }
    return $p.Value
}

function ConvertTo-MspkiMigrationDate {
    param($Value)
    if ($null -eq $Value -or [string]$Value -eq '') { return $null }
    if ($Value -is [datetime]) { return ([datetime]$Value).ToUniversalTime() }
    $d = [datetime]::MinValue
    if ([datetime]::TryParse([string]$Value, [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::AdjustToUniversal -bor [Globalization.DateTimeStyles]::AssumeUniversal, [ref]$d)) { return $d }
    return $null
}

function Get-MspkiMigrationRunStart {
    # When the run started (RunInfo.StartedUtc; StartedAt in older or hand-made results).
    param($Results)
    $ri = Get-MspkiMigrationProp $Results 'RunInfo'
    $v = Get-MspkiMigrationProp $ri 'StartedUtc'
    if ($null -eq $v -or [string]$v -eq '') { $v = Get-MspkiMigrationProp $ri 'StartedAt' }
    if ($v -is [datetime]) { return ([datetime]$v).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ') }
    return [string]$v
}

function Get-MspkiMigrationShortName([string]$HostName) {
    if (-not $HostName) { return '' }
    return ($HostName -split '\.')[0]
}

function Get-MspkiMigrationCandidate {
    <#
    .SYNOPSIS
    The PKI servers a plan can be made for: each host of an Enterprise CA of the run (from its Enrollment Services object), and each
    offline root of the hierarchy (no host name: it is picked by its CA name).
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Results)
    $inv = Get-MspkiMigrationProp $Results 'Inventory'
    $out = New-Object System.Collections.ArrayList
    $byHost = [ordered]@{}
    foreach ($ca in @(Get-MspkiMigrationProp $inv 'EnterpriseCAs')) {
        if ($null -eq $ca -or -not (Get-MspkiMigrationProp $ca 'Name')) { continue }
        $h = ([string](Get-MspkiMigrationProp $ca 'DnsHostName')).ToLowerInvariant()
        if (-not $h) { continue }
        if (-not $byHost.Contains($h)) { $byHost[$h] = New-Object System.Collections.ArrayList }
        [void]$byHost[$h].Add([string]$ca.Name)
    }
    # MIG-2 (DAY-3): every server that runs another PKI role is a candidate too (Web Enrolment, OCSP, CEP, CES, NDES, web publishing).
    $ri = Get-MspkiMigrationRoleIndex -Results $Results
    $roleOf = { param($h) @($(if ($ri.Contains($h)) { @($ri[$h].Roles | ForEach-Object { [string]$_.Role }) } else { @() })) }
    $akaOf = { param($h) @($(if ($ri.Contains($h)) { @($ri[$h].AlsoKnownAs) } else { @() })) }
    foreach ($h in $byHost.Keys) {
        [void]$out.Add([pscustomobject][ordered]@{ Id = 'server:' + $h; Kind = 'Server'; Name = $h; Host = $h; CAs = @($byHost[$h]); Roles = @(& $roleOf $h); AlsoKnownAs = @(& $akaOf $h); Label = ('{0} (CA: {1})' -f $h, (@($byHost[$h]) -join ', ')) })
    }
    foreach ($h in @($ri.Keys | Sort-Object)) {
        if ($byHost.Contains($h)) { continue }
        $r = @(& $roleOf $h)
        [void]$out.Add([pscustomobject][ordered]@{ Id = 'server:' + $h; Kind = 'Server'; Name = $h; Host = $h; CAs = @(); Roles = $r; AlsoKnownAs = @(& $akaOf $h); Label = ('{0} (roles: {1})' -f $h, ((@($r | ForEach-Object { Get-MspkiMigrationWord -Kind Role -Value $_ })) -join ', ')) })
    }
    $hier = Get-MspkiMigrationProp $inv 'Hierarchy'
    foreach ($hh in @(Get-MspkiMigrationProp $hier 'Hierarchies')) {
        foreach ($n in @(Get-MspkiMigrationProp $hh 'Nodes')) {
            if ([string](Get-MspkiMigrationProp $n 'Kind') -ne 'OfflineRoot') { continue }
            $nm = [string](Get-MspkiMigrationProp $n 'Name')
            if (-not $nm -or @($out | Where-Object { $_.Id -eq ('offlineroot:' + $nm.ToLowerInvariant()) }).Count) { continue }
            [void]$out.Add([pscustomobject][ordered]@{ Id = 'offlineroot:' + $nm.ToLowerInvariant(); Kind = 'OfflineRoot'; Name = $nm; Host = ''; CAs = @($nm); Roles = @('CA'); AlsoKnownAs = @(); Label = ('{0} (offline root: no host name)' -f $nm) })
        }
    }
    return @($out)
}

function Resolve-MspkiMigrationSubject {
    <#
    .SYNOPSIS
    Picks the server to plan for by its host name (full or short), its candidate id, or the name of a CA on it (an offline root by its
    CA name). Throws with the list of candidates when nothing or more than one matches.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Results, [Parameter(Mandatory = $true)][string]$Name)
    $c = @(Get-MspkiMigrationCandidate -Results $Results)
    $n = $Name.Trim()
    $hit = @($c | Where-Object { $_.Id -ieq $n -or ($_.Host -and ($_.Host -ieq $n -or (Get-MspkiMigrationShortName $_.Host) -ieq $n)) -or (@($_.CAs | Where-Object { $_ -ieq $n }).Count -gt 0) })
    # MIG-2: another name with exactly the same addresses (listed by the role index) picks the server when nothing else matches.
    if ($hit.Count -eq 0) { $hit = @($c | Where-Object { @($_.AlsoKnownAs | Where-Object { $_ -ieq $n -or (Get-MspkiMigrationShortName $_) -ieq $n }).Count -gt 0 }) }
    if ($hit.Count -eq 1) { return $hit[0] }
    $list = (@($c | ForEach-Object { $_.Label }) -join '; ')
    if ($hit.Count -eq 0) { throw ('No PKI server of this run matches "{0}". Servers a plan can be made for: {1}. If you mean an offline root: {2}' -f $Name, $(if ($list) { $list } else { 'none' }), $script:MspkiOfflineRootNextStep.Replace(', run the health check again and import the file again', ' and run the health check again')) }
    throw ('"{0}" matches more than one server: {1}. Give the full host name.' -f $Name, ((@($hit | ForEach-Object { $_.Label })) -join '; '))
}

function Get-MspkiMigrationHostIndex {
    # Host entities of the entity graph by every name they answer to (name, query name, alias chain), lower case.
    param($Graph)
    $idx = @{}
    foreach ($e in @(Get-MspkiMigrationProp $Graph 'Entities')) {
        if ([string](Get-MspkiMigrationProp $e 'Type') -ne 'Host') { continue }
        $p = Get-MspkiMigrationProp $e 'Properties'
        foreach ($k in @([string]$e.Name, [string](Get-MspkiMigrationProp $p 'QueryName'))) { if ($k -and -not $idx.ContainsKey($k.ToLowerInvariant())) { $idx[$k.ToLowerInvariant()] = $e } }
    }
    return $idx
}

function Get-MspkiMigrationAddressClass {
    <#
    .SYNOPSIS
    How an address depends on the server being replaced (rules MR-01 and MR-02):
    HostName (names the host), HostAddress (the host's IP address), DirectoryHostPath (a directory address whose path names the host's short
    name, as the CDP container does), Alias (another name that resolves to the host), DirectoryPath (a directory address not tied to the
    host), AliasElsewhere / OtherHost (served by another server), Unresolved (this run could not resolve the name).
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$Url,
        [string]$SourceHost = '',
        [string[]]$SourceAddresses = @(),
        [hashtable]$HostIndex = @{}
    )
    $u = $null
    try { $u = [Uri]$Url } catch { $u = $null }
    $src = $SourceHost.ToLowerInvariant(); $short = (Get-MspkiMigrationShortName $src)
    $mk = { param($c, $s, $d, $to) [pscustomobject][ordered]@{ Class = $c; State = $s; Detail = $d; ResolvesTo = $to } }
    if ($null -eq $u -or -not $u.IsAbsoluteUri) { return (& $mk 'Unresolved' 'Unresolved' 'The address could not be read as a URL.' '') }
    $h = ([string]$u.Host).ToLowerInvariant()
    if ($u.Scheme -ieq 'ldap' -and -not $h) {
        $dn = [Uri]::UnescapeDataString(([string]$u.AbsolutePath).TrimStart('/'))
        if ($short -and $dn -imatch ('^\s*CN=[^,]+,\s*CN=' + [regex]::Escape($short) + '\s*,\s*CN=CDP\s*,')) {
            return (& $mk 'DirectoryHostPath' 'Inferred' ('A directory address with no server in it, but its path names the container CN={0}: the CA publishes there under the short name of its host, so a CA on a host with another name publishes to another container.' -f $short) '')
        }
        return (& $mk 'DirectoryPath' 'Confirmed' 'A directory address with no server in it: any domain controller answers it, and it does not name this host.' '')
    }
    if (-not $h) { return (& $mk 'Unresolved' 'Unresolved' 'The address names no host.' '') }
    $ip = $null
    if ([System.Net.IPAddress]::TryParse($h.Trim('[', ']'), [ref]$ip)) {
        if (@($SourceAddresses | Where-Object { $_ -ieq $h.Trim('[', ']') }).Count) { return (& $mk 'HostAddress' 'Confirmed' ('The address names the IP address {0} of this host.' -f $h) $src) }
        return (& $mk 'OtherHost' 'Confirmed' ('The address names the IP address {0}, not an address of this host.' -f $h) '')
    }
    if ($src -and ($h -eq $src -or $h -eq $short)) { return (& $mk 'HostName' 'Confirmed' ('The address names this host ({0}).' -f $h) $src) }
    $e = $null; if ($HostIndex.ContainsKey($h)) { $e = $HostIndex[$h] }
    if ($null -eq $e) { return (& $mk 'Unresolved' 'Unresolved' ('This run did not resolve {0}: where it points is not known.' -f $h) '') }
    $p = Get-MspkiMigrationProp $e 'Properties'
    $canon = ([string](Get-MspkiMigrationProp $p 'CanonicalName')).ToLowerInvariant()
    $chain = @(Get-MspkiMigrationProp $p 'AliasChain' | ForEach-Object { ([string]$_).ToLowerInvariant() })
    $addr = @(Get-MspkiMigrationProp $p 'Addresses' | ForEach-Object { [string]$_ })
    $lookup = [string](Get-MspkiMigrationProp $p 'DnsLookup')
    if ($lookup -and $lookup -ne 'Found' -and -not $canon -and $addr.Count -eq 0) { return (& $mk 'Unresolved' 'Unresolved' ('This run could not resolve {0} ({1}).' -f $h, $lookup) '') }
    if ($canon -and $canon -ne $h) {
        if ($src -and ($canon -eq $src -or $chain -contains $src)) { return (& $mk 'Alias' 'Confirmed' ('{0} is an alias (CNAME) of this host: {1}.' -f $h, ($chain -join ' -> ')) $src) }
        return (& $mk 'AliasElsewhere' 'Confirmed' ('{0} is an alias of {1}, not of this host: moving this server does not move it.' -f $h, $canon) $canon)
    }
    if ($src -and $SourceAddresses.Count -gt 0 -and $addr.Count -gt 0 -and @($addr | Where-Object { $SourceAddresses -contains $_ }).Count -eq $addr.Count) {
        return (& $mk 'Alias' 'Inferred' ('{0} has its own address record, and every address it resolves to ({1}) is an address of this host (rule: same addresses as the host).' -f $h, ($addr -join ', ')) $src)
    }
    if ($addr.Count -eq 0 -and -not $canon) { return (& $mk 'Unresolved' 'Unresolved' ('This run has no address for {0}.' -f $h) '') }
    return (& $mk 'OtherHost' 'Confirmed' ('{0} is another server{1}.' -f $h, $(if ($addr.Count) { ' (' + ($addr -join ', ') + ')' } else { '' })) $(if ($canon) { $canon } else { $h }))
}

function Get-MspkiMigrationCaFacts {
    <#
    .SYNOPSIS
    The CA-role facts of one CA of the subject: identity, certificates, addresses (configured and printed in certificates this run read),
    templates, the CA-side settings (administrator-only, owner decision D11 as widened in NIGHT-2) and the CRL. Every fact carries its state.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Results, [Parameter(Mandatory = $true)]$Subject, [Parameter(Mandatory = $true)][string]$CAName, [datetime]$Now = (Get-MspkiUtcNow))
    $inv = Get-MspkiMigrationProp $Results 'Inventory'; $graph = Get-MspkiMigrationProp $Results 'Graph'
    $offline = ($Subject.Kind -eq 'OfflineRoot')
    $hostName = [string]$Subject.Host
    $adminRight = 'local Administrators on {0} (the CA-side settings are read over remote management, WinRM)' -f $(if ($hostName) { $hostName } else { 'the CA host' })
    $ca = @(Get-MspkiMigrationProp $inv 'EnterpriseCAs' | Where-Object { $_ -and [string]$_.Name -ieq $CAName })[0]
    $props = Get-MspkiMigrationProp $ca 'Properties'
    $node = $null
    foreach ($hh in @(Get-MspkiMigrationProp (Get-MspkiMigrationProp $inv 'Hierarchy') 'Hierarchies')) {
        foreach ($n in @(Get-MspkiMigrationProp $hh 'Nodes')) { if ([string](Get-MspkiMigrationProp $n 'Name') -ieq $CAName -or [string](Get-MspkiMigrationProp $n 'CAName') -ieq $CAName) { $node = $n } }
    }
    # Certificates of the CA (generations, lookalikes left out: D59) and the certificates it issued that this run read.
    $look = @{}
    foreach ($c in @(Get-MspkiMigrationProp $inv 'CACertificates')) { if ((Get-MspkiMigrationProp $c 'Lookalike') -or (Get-MspkiMigrationProp $c 'LookalikeOf')) { $look[([string]$c.Thumbprint).ToUpperInvariant()] = $true } }
    $certs = @(Get-MspkiMigrationProp $graph 'Entities' | Where-Object { $_ -and [string]$_.Type -eq 'CACertificate' })
    $tpOf = { param($e) ([string]$e.Id -replace '^cacert:', '').ToUpperInvariant() }
    $own = @($certs | Where-Object { [string](Get-MspkiMigrationProp $_.Properties 'CAName') -ieq $CAName -and -not $look.ContainsKey((& $tpOf $_)) })
    if ($own.Count -eq 0 -and $null -ne $node -and (Get-MspkiMigrationProp $node 'Thumbprint')) { $own = @($certs | Where-Object { (& $tpOf $_) -eq ([string]$node.Thumbprint).ToUpperInvariant() }) }
    $keyIds = @{}; foreach ($e in $own) { $k = [string](Get-MspkiMigrationProp $e.Properties 'SubjectKeyId'); if ($k) { $keyIds[$k.ToUpperInvariant()] = $true } }
    if ($null -ne $node -and (Get-MspkiMigrationProp $node 'SubjectKeyId')) { $keyIds[([string]$node.SubjectKeyId).ToUpperInvariant()] = $true }
    $ownTp = @{}; foreach ($e in $own) { $ownTp[(& $tpOf $e)] = $true }
    $issued = @($certs | Where-Object { $ak = [string](Get-MspkiMigrationProp $_.Properties 'AuthorityKeyId'); $ak -and $keyIds.ContainsKey($ak.ToUpperInvariant()) -and -not $ownTp.ContainsKey((& $tpOf $_)) })
    $current = @($own | Sort-Object @{ Expression = { $l = [string](Get-MspkiMigrationProp $_.Properties 'Lifecycle'); if ($l -eq 'Current') { 0 } else { 1 } } }, @{ Expression = { ConvertTo-MspkiMigrationDate (Get-MspkiMigrationProp $_.Properties 'NotAfter') }; Descending = $true })[0]
    $facts = New-Object System.Collections.ArrayList
    $add = { param($f) [void]$facts.Add($f) }
    $caType = [string](Get-MspkiMigrationProp $props 'CATypeName')
    if ($offline) { $caType = 'StandaloneRoot' }
    & $add (New-MspkiMigrationFact -Id 'ca.name' -Name 'CA name' -Value $CAName -State 'Confirmed' -Source $(if ($offline) { 'Hierarchy (offline root, from its certificate)' } else { 'AD: Enrollment Services' }))
    if ($caType) { & $add (New-MspkiMigrationFact -Id 'ca.type' -Name 'CA type' -Value $caType -State $(if ($offline) { 'Inferred' } else { 'Confirmed' }) -Source $(if ($offline) { 'Hierarchy' } else { 'CA: GetCAProperty CAType' }) -Reason $(if ($offline) { 'An offline root has no enrolment object: it is a standalone root (rule: a self-signed CA certificate with no Enrollment Services object).' } else { '' })) }
    else { & $add (New-MspkiMigrationFact -Id 'ca.type' -Name 'CA type' -State 'Unresolved' -Reason 'The CA did not answer this run, so its type was not read.') }
    if ($offline) { & $add (New-MspkiMigrationFact -Id 'ca.host' -Name 'Host' -State 'NotApplicable' -Reason 'An offline root is not on the network: it has no host name in the directory.') }
    else { & $add (New-MspkiMigrationFact -Id 'ca.host' -Name 'Host' -Value $hostName -State 'Confirmed' -Source 'AD: Enrollment Services dNSHostName') }
    if ($ca) { & $add (New-MspkiMigrationFact -Id 'ca.config' -Name 'Configuration string' -Value ([string]$ca.Config) -State 'Confirmed' -Source 'AD: Enrollment Services') }
    if ($null -ne $current) {
        $p = $current.Properties
        & $add (New-MspkiMigrationFact -Id 'ca.cert' -Name 'Current CA certificate' -Value ([pscustomobject][ordered]@{ Thumbprint = (& $tpOf $current); Subject = [string](Get-MspkiMigrationProp $p 'Subject'); NotAfter = [string](Get-MspkiMigrationProp $p 'NotAfter'); SubjectKeyId = [string](Get-MspkiMigrationProp $p 'SubjectKeyId'); Key = [string](Get-MspkiMigrationProp $p 'KeyText'); KeyClass = [string](Get-MspkiMigrationProp $p 'KeyClass'); Signature = [string](Get-MspkiMigrationProp $p 'SignatureText') }) -State 'Confirmed' -Source ('Certificate ' + (& $tpOf $current)))
    }
    else { & $add (New-MspkiMigrationFact -Id 'ca.cert' -Name 'Current CA certificate' -State 'Unresolved' -Reason 'No certificate of this CA was read in this run.') }
    & $add (New-MspkiMigrationFact -Id 'ca.generations' -Name 'Certificate generations' -Value @($own | ForEach-Object { [pscustomobject][ordered]@{ Thumbprint = (& $tpOf $_); NotAfter = [string](Get-MspkiMigrationProp $_.Properties 'NotAfter'); Lifecycle = [string](Get-MspkiMigrationProp $_.Properties 'Lifecycle') } }) -State 'Confirmed' -Source 'CA certificates (identified by key)')
    # The CA-side settings (administrator-only).
    $set = @(Get-MspkiMigrationProp $inv 'CaSettings' | Where-Object { $_ -and [string]$_.CA -ieq $CAName })[0]
    $outcome = [string](Get-MspkiMigrationProp $set 'Outcome')
    $mig = Get-MspkiMigrationProp $set 'Migration'
    $setRead = ($outcome -eq 'Read')
    $unreadWhy = { param($what)
        if ($offline) { return ('An offline root is not on the network: read {0} on the root itself' -f $what) }
        if ($null -eq $set) { return ('This result has no CA-side settings for this CA (an older result, or the read was not made): {0} not known.' -f $what) }
        switch ($outcome) { 'NoAnswer' { return ('Remote management (WinRM) on {0} did not answer: {1} not read.' -f $hostName, $what) } 'Skipped' { return ('The run was started without network checks: {0} not read.' -f $what) } default { return ('{0} could not be read ({1}).' -f $what, $outcome) } }
    }
    $settingFact = { param([string]$id, [string]$name, $value, [bool]$read, [string]$what)
        if ($setRead -and $read) { return (New-MspkiMigrationFact -Id $id -Name $name -Value $value -State 'Confirmed' -Source ('CA host {0}: registry (WMI StdRegProv)' -f $hostName)) }
        if ($outcome -eq 'Denied' -and -not $offline) { return (New-MspkiMigrationFact -Id $id -Name $name -State 'Inaccessible' -Right $adminRight) }
        if ($setRead -and $null -eq $mig -and $id -notin @('ca.policymodule', 'ca.platform')) { return (New-MspkiMigrationFact -Id $id -Name $name -State 'Unresolved' -Reason ('This result does not hold {0}: it was written by a version without the migration reads.' -f $what)) }
        if ($setRead -and -not $read) { return (New-MspkiMigrationFact -Id $id -Name $name -State 'Unresolved' -Reason ('The CA host answered but did not return {0}.' -f $what)) }
        return (New-MspkiMigrationFact -Id $id -Name $name -State 'Unresolved' -Reason (& $unreadWhy $what))
    }
    & $add (& $settingFact 'ca.policymodule' 'Policy module' ([string](Get-MspkiMigrationProp $set 'PolicyModule')) ([bool](Get-MspkiMigrationProp $set 'PolicyModule')) 'the policy module')
    & $add (& $settingFact 'ca.exitmodules' 'Exit modules' @(Get-MspkiMigrationProp $mig 'ExitModules') ([bool](Get-MspkiMigrationProp $mig 'ExitModulesRead')) 'the exit modules')
    & $add (& $settingFact 'ca.periods' 'Validity and CRL periods' (Get-MspkiMigrationProp $mig 'Periods') ([bool](Get-MspkiMigrationProp $mig 'PeriodsRead')) 'the validity and CRL periods')
    & $add (& $settingFact 'ca.publication' 'Publication addresses (with tokens)' ([pscustomobject][ordered]@{ Crl = @(Get-MspkiMigrationProp $mig 'CrlPublicationUrls'); CaCert = @(Get-MspkiMigrationProp $mig 'CaCertPublicationUrls') }) ([bool](Get-MspkiMigrationProp $mig 'PublicationRead')) 'the publication addresses')
    & $add (& $settingFact 'ca.database' 'Database and log' (Get-MspkiMigrationProp $mig 'Database') ([bool](Get-MspkiMigrationProp $mig 'DatabaseRead')) 'the database and log location and size')
    $cp = Get-MspkiMigrationProp $mig 'CaPolicy'
    & $add (& $settingFact 'ca.capolicy' 'CAPolicy.inf' $cp ([bool](Get-MspkiMigrationProp $cp 'Read')) 'CAPolicy.inf')
    $plat = Get-MspkiMigrationProp $set 'Platform'
    & $add (& $settingFact 'ca.platform' 'Source Windows and key provider' $plat ([bool](Get-MspkiMigrationProp $plat 'OsRead') -or [bool](Get-MspkiMigrationProp $plat 'CspRead')) 'the Windows build and key provider')
    $kra = Get-MspkiMigrationProp $props 'KraCertCount'
    if ($offline) { & $add (New-MspkiMigrationFact -Id 'ca.kra' -Name 'Key archival' -State 'NotApplicable' -Reason 'An offline root issues no end-entity certificates: no key archival.') }
    elseif ($null -ne $kra) { & $add (New-MspkiMigrationFact -Id 'ca.kra' -Name 'Key recovery agent certificates' -Value ([int]$kra) -State 'Confirmed' -Source 'CA: GetCAProperty KraCertCount') }
    else { & $add (New-MspkiMigrationFact -Id 'ca.kra' -Name 'Key recovery agent certificates' -State 'Unresolved' -Reason 'The CA did not answer this run.') }
    # Addresses: configured on the CA (printed in the certificates it issues from now on) and printed in certificates it issued that this
    # run read (live until those certificates expire).
    $issuedTp = @{}; foreach ($e in $issued) { $issuedTp[(& $tpOf $e)] = $e }
    $srcAddr = @()
    $hidx = Get-MspkiMigrationHostIndex -Graph $graph
    if ($hostName -and $hidx.ContainsKey($hostName.ToLowerInvariant())) { $srcAddr = @(Get-MspkiMigrationProp $hidx[$hostName.ToLowerInvariant()].Properties 'Addresses' | ForEach-Object { [string]$_ }) }
    $caNotAfter = $null; if ($null -ne $current) { $caNotAfter = ConvertTo-MspkiMigrationDate (Get-MspkiMigrationProp $current.Properties 'NotAfter') }
    $addresses = New-Object System.Collections.ArrayList
    foreach ($l in @(Get-MspkiMigrationProp $inv 'Leads')) {
        if ($null -eq $l -or -not $l.Url) { continue }
        $kind = [string]$l.Kind
        if ($kind -notin @('CDP', 'AIA', 'OCSP')) { continue }
        $configured = $false; $carriers = New-Object System.Collections.ArrayList
        foreach ($s in @($l.Sources)) {
            $s = [string]$s
            if ($s -imatch ('^CA:' + [regex]::Escape($CAName) + ':Cert(Cdp|Aia|AiaOcsp)Urls$')) { $configured = $true }
            elseif ($s -match '^Cert:([0-9A-Fa-f]{40}):(CDP|AIA|OCSP)$' -and $issuedTp.ContainsKey($Matches[1].ToUpperInvariant())) { [void]$carriers.Add($issuedTp[$Matches[1].ToUpperInvariant()]) }
        }
        if (-not $configured -and $carriers.Count -eq 0) { continue }
        $cls = Get-MspkiMigrationAddressClass -Url ([string]$l.Url) -SourceHost $hostName -SourceAddresses $srcAddr -HostIndex $hidx
        $latest = $null; $latestState = 'Unresolved'; $latestWhy = ''
        foreach ($c in $carriers) { $na = ConvertTo-MspkiMigrationDate (Get-MspkiMigrationProp $c.Properties 'NotAfter'); if ($null -ne $na -and ($null -eq $latest -or $na -gt $latest)) { $latest = $na } }
        if ($null -ne $latest) { $latestState = 'Confirmed'; $latestWhy = 'The latest expiry of the CA certificates this run read that carry it.' }
        if ($configured -and $null -ne $caNotAfter -and ($null -eq $latest -or $caNotAfter -gt $latest)) { $latest = $caNotAfter; $latestState = 'Inferred'; $latestWhy = 'Upper bound: the CA prints it in the certificates it issues, and a Windows CA does not issue past its own certificate''s expiry. The exact date needs the CA database (-IncludeIssuedCertificates, the CA''s Read permission).' }
        if ($null -eq $latest) { $latestWhy = 'No certificate that carries it was read in this run.' }
        [void]$addresses.Add([pscustomobject][ordered]@{
                Id = ('endpoint:' + ([string]$l.Url).ToLowerInvariant()); Url = [string]$l.Url; Kind = $kind; UrlType = [string]$l.UrlType; Host = [string]$l.Host
                Configured = $configured; CarriedBy = @($carriers | ForEach-Object { (& $tpOf $_) })
                Class = $cls.Class; ClassState = $cls.State; ClassDetail = $cls.Detail; ResolvesTo = $cls.ResolvesTo
                LatestExpiry = $(if ($null -ne $latest) { $latest.ToString('yyyy-MM-ddTHH:mm:ssZ') } else { '' }); LatestExpiryState = $latestState; LatestExpiryWhy = $latestWhy
            })
    }
    $addrState = 'Confirmed'; $addrWhy = ''
    if (-not $offline -and -not (Get-MspkiMigrationProp $ca 'Properties')) { $addrState = 'Unresolved'; $addrWhy = 'The CA did not answer this run, so the addresses it prints in new certificates are not known; only certificates this run read were used.' }
    if ($addresses.Count -eq 0) { $addrState = 'Unresolved'; $addrWhy = 'No address of this CA was found in this run.' }
    & $add (New-MspkiMigrationFact -Id 'ca.addresses' -Name 'Addresses (AIA, CDP, OCSP)' -Value @($addresses | Sort-Object Kind, Url) -State $addrState -Source 'CA properties and the certificates this run read' -Reason $addrWhy)
    # Templates: the ones this CA publishes, and the ones no other CA of the run publishes.
    if ($offline) { & $add (New-MspkiMigrationFact -Id 'ca.templates' -Name 'Templates only on this CA' -State 'NotApplicable' -Reason 'An offline root publishes no templates.') }
    elseif ($null -ne $ca) {
        $mine = @($ca.Templates | ForEach-Object { [string]$_ } | Where-Object { $_ })
        $others = @{}; foreach ($o in @(Get-MspkiMigrationProp $inv 'EnterpriseCAs' | Where-Object { $_ -and [string]$_.Name -ine $CAName })) { foreach ($t in @($o.Templates)) { $others[([string]$t).ToLowerInvariant()] = $true } }
        $only = @($mine | Where-Object { -not $others.ContainsKey($_.ToLowerInvariant()) } | Sort-Object)
        & $add (New-MspkiMigrationFact -Id 'ca.templates' -Name 'Templates only on this CA' -Value $only -State 'Confirmed' -Source ('AD: certificateTemplates of every Enrollment Services object ({0} published here)' -f $mine.Count))
    }
    # CRL of the CA (for an offline root: the window the move must finish in, MR-14).
    $crl = $null
    foreach ($e in @(Get-MspkiMigrationProp $graph 'Entities' | Where-Object { $_ -and [string]$_.Type -eq 'CRL' })) {
        $ak = ([string](Get-MspkiMigrationProp $e.Properties 'AuthorityKeyId')).ToUpperInvariant()
        if ($ak -and $keyIds.ContainsKey($ak) -and -not (Get-MspkiMigrationProp $e.Properties 'IsDelta')) {
            $nu = ConvertTo-MspkiMigrationDate (Get-MspkiMigrationProp $e.Properties 'NextUpdate')
            if ($null -ne $nu -and ($null -eq $crl -or $nu -gt $crl.NextUpdate)) { $crl = [pscustomobject]@{ NextUpdate = $nu; ThisUpdate = [string](Get-MspkiMigrationProp $e.Properties 'ThisUpdate'); Number = [string](Get-MspkiMigrationProp $e.Properties 'CrlNumber') } }
        }
    }
    if ($null -ne $crl) { & $add (New-MspkiMigrationFact -Id 'ca.crl' -Name 'Current base CRL' -Value ([pscustomobject][ordered]@{ NextUpdate = $crl.NextUpdate.ToString('yyyy-MM-ddTHH:mm:ssZ'); ThisUpdate = $crl.ThisUpdate; Number = $crl.Number; DaysLeft = [int][Math]::Floor(($crl.NextUpdate - $Now).TotalDays) }) -State 'Confirmed' -Source 'A CRL downloaded in this run and matched to the CA by key') }
    else { & $add (New-MspkiMigrationFact -Id 'ca.crl' -Name 'Current base CRL' -State 'Unresolved' -Reason 'No CRL of this CA was downloaded in this run.') }
    $ldapContainer = ''
    foreach ($a in $addresses) { if ($a.UrlType -eq 'Ldap' -and $a.Kind -eq 'CDP') { $dn = [Uri]::UnescapeDataString(([string]([Uri]$a.Url).AbsolutePath).TrimStart('/')); if ($dn -match '^CN=[^,]+,CN=([^,]+),CN=CDP,') { $ldapContainer = $Matches[1]; break } } }
    return [pscustomobject][ordered]@{ CA = $CAName; Offline = $offline; Facts = @($facts); Addresses = @($addresses); Issued = @($issued | ForEach-Object { (& $tpOf $_) }); CdpContainer = $ldapContainer }
}

function Get-MspkiMigrationSizeText {
    param($Bytes)
    $b = [double]$Bytes; $inv = [System.Globalization.CultureInfo]::InvariantCulture
    foreach ($u in @(@('GB', 1GB), @('MB', 1MB), @('KB', 1KB))) { if ($b -ge $u[1]) { return ('{0} {1}' -f [Math]::Round($b / $u[1], 1).ToString($inv), $u[0]) } }
    return ('{0} bytes' -f $b.ToString($inv))
}

function Get-MspkiMigrationPeriodText([string]$Period) {
    # A CA period as it is stored ("1 Weeks", "2 Years") in plain words ("1 week", "2 years").
    if ($Period -notmatch '^\s*(\d+)\s+([A-Za-z]+?)s?\s*$') { return $Period }
    return ('{0} {1}{2}' -f $Matches[1], $Matches[2].ToLowerInvariant(), $(if ($Matches[1] -ne '1') { 's' }))
}

function Get-MspkiMigrationFactText {
    <#
    .SYNOPSIS
    The value of one fact of a migration plan in plain words, for the written plan and the window: never the raw data. Empty when the fact
    has no value (its state and reason say why). A value whose shape is not known is listed as "name: value" pairs.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][AllowNull()]$Fact)
    if ($null -eq $Fact -or [string]$Fact.State -notin @('Confirmed', 'Inferred')) { return '' }
    $v = $Fact.Value
    $p = { param([string]$n) [string](Get-MspkiMigrationProp $v $n) }
    $day = { param($t) $s = [string]$t; if ($s -match '^\d{4}-\d\d-\d\d') { $s.Substring(0, 10) } elseif ($s) { $s } else { 'an unknown date' } }
    $list = { param($items) $l = @($items | Where-Object { $null -ne $_ -and [string]$_ -ne '' }); if ($l.Count) { $l -join ', ' } else { 'none' } }
    switch ([string]$Fact.Id) {
        'ca.type' { return (Get-MspkiMigrationWord -Kind CaType -Value ([string]$v)) }
        'ca.exitmodules' { return (& $list @($v)) }
        'ca.templates' { return (& $list @($v)) }
        'ca.addresses' { $n = @($v).Count; return ('{0} address{1}: listed under Addresses' -f $n, $(if ($n -ne 1) { 'es' })) }
        'ca.cert' { return ('{0}, signature {1}, valid until {2}, thumbprint {3}' -f (& $p 'Key'), (& $p 'Signature'), (& $day (& $p 'NotAfter')), (& $p 'Thumbprint')) }
        'ca.generations' {
            $g = @(@($v) | Where-Object { $null -ne $_ } | ForEach-Object { '{0}: valid until {1}, thumbprint {2}' -f $(if ([string]$_.Lifecycle -eq 'Current') { 'current' } else { 'earlier' }), (& $day $_.NotAfter), [string]$_.Thumbprint })
            return $(if ($g.Count) { $g -join '; ' } else { 'none read' })
        }
        'ca.periods' {
            $x = { param([string]$n) $t = Get-MspkiMigrationPeriodText (& $p $n); if ($t -and $t -notmatch '^0 ') { ' (overlap ' + $t + ')' } else { '' } }
            $d = & $p 'DeltaCrl'
            return ('certificates for up to {0}; base CRL every {1}{2}; {3}' -f (Get-MspkiMigrationPeriodText (& $p 'Validity')), (Get-MspkiMigrationPeriodText (& $p 'Crl')), (& $x 'CrlOverlap'), $(if (-not $d -or $d -match '^\s*0\s') { 'no delta CRL' } else { 'delta CRL every ' + (Get-MspkiMigrationPeriodText $d) + (& $x 'DeltaCrlOverlap') }))
        }
        'ca.publication' { return ('CRL: {0}; CA certificate: {1} (as the CA stores them: the number holds the options, %1 to %14 are filled in by the CA)' -f (& $list @(Get-MspkiMigrationProp $v 'Crl')), (& $list @(Get-MspkiMigrationProp $v 'CaCert'))) }
        'ca.database' {
            $one = { param($what, $dir, $bytes, $files) '{0} in {1}: {2}{3}' -f $what, (& $p $dir), (Get-MspkiMigrationSizeText (Get-MspkiMigrationProp $v $bytes)), $(if ((& $p $files)) { ' in {0} file{1}' -f (& $p $files), $(if ((& $p $files) -ne '1') { 's' }) }) }
            return ((& $one 'database' 'DatabaseDirectory' 'DatabaseBytes' 'DatabaseFiles') + '; ' + (& $one 'log' 'LogDirectory' 'LogBytes' 'LogFiles'))
        }
        'ca.capolicy' {
            if (-not [bool](Get-MspkiMigrationProp $v 'Present')) { return ('not there ({0})' -f (& $p 'Path')) }
            return ('there: {0}, {1} bytes, changed {2}' -f (& $p 'Path'), (& $p 'Size'), (& $day (& $p 'LastModified')))
        }
        'ca.platform' {
            $parts = @()
            if ([bool](Get-MspkiMigrationProp $v 'OsRead')) { $n = & $p 'OsProductName'; $parts += ('{0}{1}{2}' -f $(if ($n) { $n + ', build ' } else { 'Windows build ' }), (& $p 'OsBuild'), $(if ((& $p 'OsUbr')) { '.' + (& $p 'OsUbr') })) } else { $parts += 'Windows version not read' }
            if ([bool](Get-MspkiMigrationProp $v 'CspRead')) { $parts += ('key provider {0}{1}' -f (& $p 'CspProvider'), $(if ((& $p 'CNGHashAlgorithm')) { ', hash ' + (& $p 'CNGHashAlgorithm') })) } else { $parts += 'key provider not read' }
            return ($parts -join '; ')
        }
        'ca.crl' { $d = [int](Get-MspkiMigrationProp $v 'DaysLeft'); return ('number {0}, next update {1} ({2})' -f (& $p 'Number'), (& $day (& $p 'NextUpdate')), $(if ($d -lt 0) { 'already past' } else { '{0} day{1} after this plan' -f $d, $(if ($d -ne 1) { 's' }) })) }
        'root.evidence' {
            $age = Get-MspkiMigrationProp $v 'AgeDays'
            return ('results file made on {0} on {1}{2}, as {3}; file {4}' -f (& $p 'SourceComputer'), (& $day (& $p 'RunStartedUtc')), $(if ($null -ne $age -and [int]$age -ge 0) { ', {0} day{1} before this plan' -f [int]$age, $(if ([int]$age -ne 1) { 's' }) }), $(if ([bool](Get-MspkiMigrationProp $v 'RunAsAdministrator')) { 'administrator' } else { 'a user who is not an administrator' }), (& $p 'File'))
        }
    }
    if ($null -eq $v) { return '' }
    if ($v -is [bool]) { return $(if ($v) { 'yes' } else { 'no' }) }
    if ($v -is [string] -or $v -is [ValueType]) { return [string]$v }
    $flat = { param($o) if ($null -eq $o) { '' } elseif ($o -is [string] -or $o -is [ValueType]) { [string]$o } elseif ($o -is [System.Collections.IEnumerable]) { (@($o | ForEach-Object { & $flat $_ })) -join ', ' } else { (@($o.PSObject.Properties | ForEach-Object { $_.Name + ' ' + (& $flat $_.Value) })) -join '; ' } }
    return [string](& $flat $v)
}

function Get-MspkiMigrationFactValue {
    param($Facts, [string]$Id)
    return @($Facts.Facts | Where-Object { $_.Id -eq $Id })[0]
}

function Get-MspkiWindowsServerYear {
    # The Windows Server version as a number that can be compared (2016, 2019, ...), from a build number or from a text; 0 = not known. LAB-7. Pure.
    param([string]$Build = '', [string]$Text = '')
    $b = 0; if ([int]::TryParse($Build, [ref]$b) -and $b -gt 0) {
        foreach ($p in @(@(29500, 2028), @(26100, 2025), @(20348, 2022), @(17763, 2019), @(14393, 2016), @(9200, 2012), @(6001, 2008))) { if ($b -ge $p[0]) { return $p[1] } }
        return 0
    }
    $m = [regex]::Match([string]$Text, '\b(2008|2012|2016|2019|2022|2025|2028)\b'); if ($m.Success) { return [int]$m.Groups[1].Value }
    return 0
}

function Get-MspkiMigrationTargetOsVerdict {
    <#
    .SYNOPSIS
    DAY-3 D72 (MR-16): whether the PLANNED target Windows (the user's -MigrationTargetOS text, never verified) can use a post-quantum CA
    key: Capable (Windows Server 2028, or Windows Server 2025 at build 26100.32860 / KB5087539 or later), NotCapable (Windows Server 2022 or
    older), Unknown (nothing given, Windows Server 2025 without its update level, or text this function cannot read). Pure.
    #>
    [CmdletBinding()]
    param([string]$TargetOS = '')
    $t = [string]$TargetOS
    if (-not $t.Trim()) { return 'Unknown' }
    if ($t -match '(?i)\b2028\b') { return 'Capable' }
    if ($t -match '(?i)\b2025\b|\b26100\b') {
        if ($t -match '(?i)KB5087539') { return 'Capable' }
        $m = [regex]::Match($t, '26100\.(\d+)')
        if ($m.Success) { if ([int64]$m.Groups[1].Value -ge 32860) { return 'Capable' } else { return 'NotCapable' } }
        return 'Unknown'
    }
    if ($t -match '(?i)\b(2022|2019|2016|2012|2008|2003)\b') { return 'NotCapable' }
    return 'Unknown'
}

function Get-MspkiMigrationCoexistence {
    <#
    .SYNOPSIS
    DAY-3 D71 (MR-01): the coexistence items of the addresses that name the source host and appear inside issued certificates (the CA
    prints them in the certificates it issues, or a certificate this run read carries them), each with its standard remedy and its end
    date (the latest expiry of the certificates that carry it). An address that is only published to is never in the address list (it is
    neither printed by the CA nor carried by a certificate), so it is never a coexistence item. Pure.
    Cases: Directory (a directory CDP path that names the host's short name: the new CA also publishes there, publication only),
    Name (an address with the host name: the old name keeps resolving to the new server), Address (the host's IP address: the new server
    takes it over).
    #>
    [CmdletBinding()]
    param([AllowEmptyCollection()][object[]]$Addresses = @(), [string]$TargetHost = '')
    $out = New-Object System.Collections.ArrayList
    $target = $(if ($TargetHost) { $TargetHost } else { '<NEW SERVER>' })
    foreach ($a in @($Addresses | Where-Object { $null -ne $_ -and $_.Class -in @('HostName', 'HostAddress', 'DirectoryHostPath') } | Sort-Object Kind, Url)) {
        if ($null -ne $a.PSObject.Properties['InCertificates'] -and -not [bool]$a.InCertificates) { continue }
        $until = $(if ($a.LatestExpiry) { ([string]$a.LatestExpiry).Substring(0, 10) } else { '<UNRESOLVED: latest expiry of the certificates that carry it>' })
        $untilState = $(if ($a.LatestExpiry) { [string]$a.LatestExpiryState } else { 'Unresolved' })
        $untilText = $until + $(if ($untilState -eq 'Inferred') { ' (upper bound: the CA certificate''s expiry)' } else { '' })
        $u = $null; try { $u = [Uri][string]$a.Url } catch { $u = $null }
        $case = ''; $remedy = ''; $where = ''
        switch ([string]$a.Class) {
            'DirectoryHostPath' {
                $case = 'Directory'
                $dn = [Uri]::UnescapeDataString(([string]$u.AbsolutePath).TrimStart('/'))
                $where = $(if ($dn -match '^CN=[^,]+,CN=([^,]+),CN=CDP,') { $Matches[1] } else { '' })
                $remedy = 'The new CA also publishes its CRLs to the old directory location CN={0},CN=CDP (publication only: never included in new certificates) until {1}.' -f $where, $untilText
            }
            'HostName' {
                $case = 'Name'
                $where = ([string]$u.Host).ToLowerInvariant()
                $to = $(if ($u.Scheme -ieq 'ldap') { 'a domain controller' } else { 'the new server ' + $target })
                $remedy = 'The old name {0} keeps resolving to {1} (an alias, CNAME, once the source and its own DNS record are gone) until {2}, and {3} answers the same path ({4}).' -f $where, $to, $untilText, $(if ($u.Scheme -ieq 'ldap') { 'the directory' } else { 'the new server' }), [Uri]::UnescapeDataString([string]$u.AbsolutePath)
            }
            'HostAddress' {
                $case = 'Address'
                $where = ([string]$u.Host).Trim('[', ']')
                $remedy = 'The new server {0} takes over the old address {1} (after the source is off) until {2}, and answers the same path ({3}).' -f $target, $where, $untilText, [Uri]::UnescapeDataString([string]$u.AbsolutePath)
            }
        }
        [void]$out.Add([pscustomobject][ordered]@{ Node = [string]$a.Id; Url = [string]$a.Url; Kind = [string]$a.Kind; Case = $case; Where = $where; Until = $until; UntilState = $untilState; Remedy = $remedy })
    }
    return @($out)
}

function Test-MspkiMigrationRule {
    <#
    .SYNOPSIS
    The CA-role rules of MIG-1 (MR-01, 02, 06, 07, 13, 14, 16, 17, 18, and the always-shown MR-19 and MR-20) on the facts of one CA.
    Result: Blocker, Prerequisite, Risk, Info, NotApplicable (with the reason) or NotKnown (the evidence it needs was not read: names it).
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Facts, [datetime]$Now = (Get-MspkiUtcNow), [int]$RenewalWarningDays = 0, [string]$TargetHost = '', [string]$TargetOS = '', [switch]$RoleOnly)
    $kb = Get-MspkiMigrationKnowledge
    $out = New-Object System.Collections.ArrayList
    $mk = { param($id, $component, $result, $msg, $evidence, $state, $coex = @())
        [void]$out.Add([pscustomobject][ordered]@{ Rule = $id; Title = [string]$kb.Rules[$id].Title; Component = $component; Result = $result; Message = $msg; Evidence = @($evidence); EvidenceState = $state; Card = [string]$kb.Rules[$id].Card; AssignedTo = ''
                Coexistence = @($coex | Where-Object { $null -ne $_ }); Cases = @(@($coex | Where-Object { $null -ne $_ } | ForEach-Object { $_.Case }) | Sort-Object -Unique) })
    }
    $f = { param($id) Get-MspkiMigrationFactValue $Facts $id }
    $off = [bool]$Facts.Offline
    $addr = @($Facts.Addresses)
    # MR-01: addresses that name the host, printed in issued certificates.
    $named = @($addr | Where-Object { $_.Class -in @('HostName', 'HostAddress', 'DirectoryHostPath') })
    if ($off) { & $mk 'MR-01' 'Addresses' 'NotApplicable' 'An offline root has no host name in its addresses: its CRL and certificate are served by other servers.' @() 'NotApplicable' }
    elseif ($named.Count) {
        # DAY-3 D71: a prerequisite with a standard remedy per case, never a blocker; each address is a coexistence item until its date.
        $coex = @(Get-MspkiMigrationCoexistence -Addresses $named -TargetHost $TargetHost)
        $ev = @($coex | ForEach-Object { '{0} {1}: {2}' -f $_.Kind, $_.Url, $_.Remedy })
        $st = $(if (@($named | Where-Object { $_.ClassState -ne 'Confirmed' -or $_.LatestExpiryState -ne 'Confirmed' }).Count) { 'Inferred' } else { 'Confirmed' })
        $caseText = @{ Directory = 'the new CA also publishes to the old directory location, publication only'; Name = 'the old name keeps resolving to the new server (alias)'; Address = 'the new server takes over the old address' }
        $how = (@($coex | ForEach-Object { $_.Case } | Sort-Object -Unique | ForEach-Object { $caseText[$_] }) -join '; ')
        $last = @($coex | Where-Object { $_.UntilState -ne 'Unresolved' } | Sort-Object Until -Descending)[0]
        & $mk 'MR-01' 'Addresses' 'Prerequisite' ('{0} address(es) on this server name the host itself and are inside issued certificates, so they must keep answering until the last certificate carrying them expires ({1}). Standard remedy: {2}. The runbook has the steps with their dates; the Migration view shows each address as a coexistence item.' -f $named.Count, $(if ($null -ne $last) { $last.Until + $(if ($last.UntilState -eq 'Inferred') { ', upper bound' } else { '' }) } else { '<UNRESOLVED: latest expiry>' }), $how) $ev $st $coex
    }
    elseif (@($addr | Where-Object { $_.Class -eq 'Unresolved' }).Count) {
        & $mk 'MR-01' 'Addresses' 'NotKnown' 'Some addresses could not be resolved in this run, so whether they lead to this host is not known.' @($addr | Where-Object { $_.Class -eq 'Unresolved' } | ForEach-Object { '{0}: {1}' -f $_.Url, $_.ClassDetail }) 'Unresolved'
    }
    else { & $mk 'MR-01' 'Addresses' 'Info' 'No address inside certificates (CRL, CA certificate, OCSP) names this server: none of them must be kept alive for the old name.' @($addr | ForEach-Object { '{0}: {1}' -f $_.Url, (Get-MspkiMigrationWord -Kind Address -Value $_.Class) }) 'Confirmed' }
    # MR-02: aliases that point at this host.
    $al = @($addr | Where-Object { $_.Class -eq 'Alias' })
    if ($off) { & $mk 'MR-02' 'Addresses' 'NotApplicable' 'An offline root has no host for an alias to point at.' @() 'NotApplicable' }
    elseif ($al.Count) { & $mk 'MR-02' 'Addresses' 'Prerequisite' ('{0} address(es) use an alias that points at this host: move the alias at cutover (low risk).' -f $al.Count) @($al | ForEach-Object { '{0}: {1}' -f $_.Url, $_.ClassDetail }) $(if (@($al | Where-Object { $_.ClassState -ne 'Confirmed' }).Count) { 'Inferred' } else { 'Confirmed' }) }
    # LAB-9: files behind such an address are on this server: the runbook then has the step that serves them from the target.
    if ($al.Count -and -not $off -and @($al | Where-Object { $_.Kind -in @('CDP', 'AIA') -and [string]$_.Url -match '^(?i)https?://' }).Count) { $out[$out.Count - 1].Cases = @('Files') }
    if (-not $al.Count -and -not $off) { & $mk 'MR-02' 'Addresses' 'Info' 'No address inside certificates (CRL, CA certificate, OCSP) uses an alias of this server.' @() 'Confirmed' }
    # MIG-2: a server with no CA gets the address rules and the role rules only (Test-MspkiMigrationRoleRule).
    if (-not $RoleOnly) {
    # MR-06: modules that are not the Microsoft default.
    $pm = & $f 'ca.policymodule'; $em = & $f 'ca.exitmodules'
    if ($off) { & $mk 'MR-06' 'Configuration' 'NotKnown' 'The offline root''s modules cannot be read from the network: check the active policy and exit modules in the CA''s registry on the root itself.' @() 'Unresolved' }
    elseif ($pm.State -ne 'Confirmed' -or $em.State -ne 'Confirmed') {
        $miss = @(@($pm, $em) | Where-Object { $_.State -ne 'Confirmed' })
        & $mk 'MR-06' 'Configuration' 'NotKnown' ('Not read: {0}.' -f ((@($miss | ForEach-Object { '{0} ({1})' -f $_.Name, $(if ($_.Right) { 'needs ' + $_.Right } else { ([string]$_.Reason).TrimEnd('.') }) })) -join '; ')) @() $miss[0].State
    }
    else {
        $custom = @(@([string]$pm.Value) + @($em.Value) | Where-Object { $_ -and $_ -notmatch '^CertificateAuthority_MicrosoftDefault\.(Policy|Exit)$' })
        if ($custom.Count) { & $mk 'MR-06' 'Configuration' 'Blocker' ('Module(s) that are not the Microsoft default: {0}. Each must be installed and registered on the target before the CA starts there; a blocker until you know where its installer comes from (this tool cannot see it).' -f ($custom -join ', ')) @('Policy module: ' + [string]$pm.Value, 'Exit modules: ' + ((@($em.Value)) -join ', ')) 'Confirmed' }
        else { & $mk 'MR-06' 'Configuration' 'Info' 'The Microsoft default policy and exit modules only: nothing to install for them.' @('Policy module: ' + [string]$pm.Value, 'Exit modules: ' + $(if (@($em.Value).Count) { (@($em.Value)) -join ', ' } else { 'none' })) 'Confirmed' }
    }
    # MR-07: CAPolicy.inf.
    $cp = & $f 'ca.capolicy'
    if ($cp.State -ne 'Confirmed') { & $mk 'MR-07' 'Configuration' 'NotKnown' ('Whether CAPolicy.inf exists on the source was not read: {0}. Check %windir%\CAPolicy.inf on it.' -f $(if ($cp.Right) { 'needs ' + $cp.Right } else { ([string]$cp.Reason).TrimEnd('.') })) @() $cp.State }
    elseif ([bool](Get-MspkiMigrationProp $cp.Value 'Present')) { & $mk 'MR-07' 'Configuration' 'Prerequisite' 'CAPolicy.inf is on the source: copy it to the target before the role is configured.' @(('{0}, {1} bytes, changed {2}' -f [string]$cp.Value.Path, $cp.Value.Size, [string]$cp.Value.LastModified)) 'Confirmed' }
    else { & $mk 'MR-07' 'Configuration' 'Info' 'No CAPolicy.inf on the source: nothing to copy.' @([string]$cp.Value.Path + ': not there') 'Confirmed' }
    # MR-13: database and log size.
    $db = & $f 'ca.database'
    if ($off) { & $mk 'MR-13' 'Database' 'NotKnown' 'The offline root''s database cannot be read from the network: check its size on the root (%windir%\System32\CertLog).' @() 'Unresolved' }
    elseif ($db.State -ne 'Confirmed') { & $mk 'MR-13' 'Database' 'NotKnown' ('Database and log size not read: {0}.' -f $(if ($db.Right) { 'needs ' + $db.Right } else { ([string]$db.Reason).TrimEnd('.') })) @() $db.State }
    else {
        $tot = [double](Get-MspkiMigrationProp $db.Value 'DatabaseBytes') + [double](Get-MspkiMigrationProp $db.Value 'LogBytes')
        & $mk 'MR-13' 'Database' $(if ($tot -ge 10GB) { 'Prerequisite' } else { 'Info' }) ('Database and logs: {0} in all. The target needs that much free space plus room to grow; the backup and restore take longer the larger it is.' -f (Get-MspkiMigrationSizeText $tot)) @(('Database folder {0}: {1} bytes' -f [string]$db.Value.DatabaseDirectory, $db.Value.DatabaseBytes), ('Log folder {0}: {1} bytes' -f [string]$db.Value.LogDirectory, $db.Value.LogBytes)) 'Confirmed'
    }
    # MR-14: offline root CRL window.
    $crl = & $f 'ca.crl'
    if (-not $off) { & $mk 'MR-14' 'CRL' 'NotApplicable' 'Not an offline root: the CA publishes its CRLs itself and keeps doing so on the target.' @() 'NotApplicable' }
    elseif ($crl.State -ne 'Confirmed') { & $mk 'MR-14' 'CRL' 'NotKnown' ('The offline root''s current CRL was not read: {0}. Find its "next update" date before planning the move.' -f ([string]$crl.Reason).TrimEnd('.')) @() 'Unresolved' }
    else {
        $days = [int]$crl.Value.DaysLeft
        # DAY-3 D72: an expired CRL has a known in-place remedy (publish a new one on the root before the move): a prerequisite, not a blocker.
        $res = $(if ($days -lt 0) { 'Prerequisite' } elseif ($days -lt 30) { 'Risk' } else { 'Prerequisite' })
        & $mk 'MR-14' 'CRL' $res ('The move must finish, and a new CRL be published from the new root, before {0} ({1} days from now).{2}' -f $crl.Value.NextUpdate.Substring(0, 10), $days, $(if ($days -lt 0) { ' The current CRL has already expired: publish a new CRL on the current root first (step P-07), then plan the move inside its new validity.' } else { '' })) @('CRL number ' + $crl.Value.Number + ', next update ' + $crl.Value.NextUpdate) 'Confirmed'
    }
    # MR-16: the target's Windows supports the CA's algorithms.
    $cert = & $f 'ca.cert'
    if ($cert.State -ne 'Confirmed') { & $mk 'MR-16' 'Identity' 'NotKnown' 'The CA certificate was not read, so its algorithm is not known.' @() 'Unresolved' }
    else {
        $pq = ([string]$cert.Value.KeyClass -eq 'PostQuantum') -or ([string]$cert.Value.Key -match '(?i)ML-DSA|SLH-DSA')
        if ($pq) {
            # DAY-3 D72: the planned target (never verified) decides between Blocker (it cannot use the key: no in-place remedy, pick another
            # Windows), Info (it can) and Prerequisite (not given, or its update level is not known).
            $tv = Get-MspkiMigrationTargetOsVerdict -TargetOS $TargetOS
            $need = 'The target needs Windows Server 2025 at build 26100.32860 or later (KB5087539) or a Windows Server 2028 build; an older target cannot load the key.'
            $ev16 = @('Key: ' + $cert.Value.Key, 'Signature: ' + $cert.Value.Signature, $(if ($TargetOS) { 'Planned target Windows (not verified): ' + $TargetOS } else { 'Planned target Windows: not given' }))
            switch ($tv) {
                'NotCapable' { & $mk 'MR-16' 'Identity' 'Blocker' ('The CA key is post-quantum ({0}) and the planned target ({1}) cannot use it: the move cannot start on that Windows. {2} Choose such a target.' -f $cert.Value.Key, $TargetOS, $need) $ev16 'Confirmed' }
                'Capable' { & $mk 'MR-16' 'Identity' 'Info' ('The CA key is post-quantum ({0}); the planned target ({1}) supports it. Check its build on the target itself before the cutover (step S-01).' -f $cert.Value.Key, $TargetOS) $ev16 'Inferred' }
                default { & $mk 'MR-16' 'Identity' 'Prerequisite' ('The CA key is post-quantum ({0}). {1}' -f $cert.Value.Key, $need) $ev16 'Confirmed' }
            }
        }
        else {
            # LAB-7: a CA database does not go back to an older Windows. The target is the user's text, never verified; not a blocker (D72): another target solves it.
            $pf = (& $f 'ca.platform'); $ys = $(if ($pf.State -eq 'Confirmed') { $yn = Get-MspkiWindowsServerYear -Text ([string](Get-MspkiMigrationProp $pf.Value 'OsProductName')); if ($yn) { $yn } else { Get-MspkiWindowsServerYear -Build ([string](Get-MspkiMigrationProp $pf.Value 'OsBuild')) } } else { 0 }); $yt = Get-MspkiWindowsServerYear -Text $TargetOS
            if ($ys -and $yt -and $yt -lt $ys) {
                & $mk 'MR-16' 'Identity' 'Prerequisite' ('The planned target ({0}) is older than the Windows of this server (Windows Server {1}). The database of a CA on a newer Windows cannot be restored on an older one, so the CA would not start: choose a target with the same Windows Server version or a newer one. The CA key ({2}) itself is supported by every version in support.' -f $TargetOS, $ys, $cert.Value.Key) @(('Key: ' + $cert.Value.Key), ('This server: Windows Server {0}' -f $ys), ('Planned target Windows (not verified): ' + $TargetOS), 'Source: https://learn.microsoft.com/en-us/answers/questions/1437694/migrating-ad-cs-to-an-older-version-of-windows') 'Inferred'
            }
            else { & $mk 'MR-16' 'Identity' 'Info' ('The CA key ({0}) is supported by every Windows Server version in support.' -f $cert.Value.Key) @('Key: ' + $cert.Value.Key) 'Confirmed' }
        }
    }
    # MR-17: CA certificate near renewal.
    if ($cert.State -eq 'Confirmed') {
        $na = ConvertTo-MspkiMigrationDate $cert.Value.NotAfter
        $warn = $RenewalWarningDays; if ($warn -le 0) { $warn = $(if ($off -or [string](Get-MspkiMigrationProp (& $f 'ca.type') 'Value') -match 'Root') { 730 } else { 180 }) }
        $left = [int][Math]::Floor(($na - $Now).TotalDays)
        if ($left -le $warn) { & $mk 'MR-17' 'Identity' 'Risk' ('The CA certificate is valid for {0} more days (until {1}): renew it before the move or after it, never during it.' -f $left, $na.ToString('yyyy-MM-dd')) @('Thumbprint ' + $cert.Value.Thumbprint) 'Confirmed' }
        else { & $mk 'MR-17' 'Identity' 'Info' ('The CA certificate is valid for {0} more days: no renewal near the move.' -f $left) @('Valid until ' + $na.ToString('yyyy-MM-dd')) 'Confirmed' }
    }
    else { & $mk 'MR-17' 'Identity' 'NotKnown' 'The CA certificate was not read, so its expiry is not known.' @() 'Unresolved' }
    # MR-18: templates only on this CA.
    $tp = & $f 'ca.templates'
    if ($tp.State -eq 'NotApplicable') { & $mk 'MR-18' 'Templates' 'NotApplicable' $tp.Reason @() 'NotApplicable' }
    elseif (@($tp.Value).Count) { & $mk 'MR-18' 'Templates' 'Risk' ('{0} template(s) are published by no other CA: enrolment for them stops from the moment the old CA stops until the new one starts. The window length cannot be measured from here: <UNRESOLVED: cutover window length>.' -f @($tp.Value).Count) @($tp.Value) 'Confirmed' }
    else { & $mk 'MR-18' 'Templates' 'Info' 'Every template this CA publishes is also published by another CA: enrolment can go there during the cutover.' @() 'Confirmed' }
    }
    # MR-19 and MR-20: always shown, never claimed complete.
    & $mk 'MR-19' 'Network' 'Info' ([string]$kb.NetworkNote) @() 'NotApplicable'
    & $mk 'MR-20' 'Consumers' 'Info' 'Consumers outside the PKI cannot be discovered by a read-only tool: go through the checklist. It is never complete.' @($kb.Consumers) 'NotApplicable'
    return @($out)
}

function Get-MspkiMigrationVerdict {
    <#
    .SYNOPSIS
    Per-component verdict (Ready, ReadyWithPrerequisites, Blocked, NotEnoughEvidence), the overall verdict (the worst, with counts) and
    the complexity (Low, Medium, High, VeryHigh) from named drivers (design section 9), never from a component count alone.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][object[]]$Rules, [Parameter(Mandatory = $true)]$Facts)
    $rank = @{ Ready = 0; ReadyWithPrerequisites = 1; NotEnoughEvidence = 2; Blocked = 3 }
    $comp = [ordered]@{}
    foreach ($r in $Rules) {
        $c = [string]$r.Component
        if (-not $comp.Contains($c)) { $comp[$c] = 'Ready' }
        $v = switch ([string]$r.Result) { 'Blocker' { 'Blocked' } 'NotKnown' { 'NotEnoughEvidence' } 'Prerequisite' { 'ReadyWithPrerequisites' } default { 'Ready' } }
        if ($rank[$v] -gt $rank[$comp[$c]]) { $comp[$c] = $v }
    }
    $overall = 'Ready'; foreach ($k in $comp.Keys) { if ($rank[$comp[$k]] -gt $rank[$overall]) { $overall = $comp[$k] } }
    $n = @{}; foreach ($k in 'Blocker', 'Prerequisite', 'Risk', 'NotKnown') { $n[$k] = @($Rules | Where-Object { $_.Result -eq $k }).Count }
    $parts = @(); if ($n.Blocker) { $parts += ('{0} blocker{1}' -f $n.Blocker, $(if ($n.Blocker -ne 1) { 's' })) }
    if ($n.Prerequisite) { $parts += ('{0} prerequisite{1}' -f $n.Prerequisite, $(if ($n.Prerequisite -ne 1) { 's' })) }
    if ($n.Risk) { $parts += ('{0} risk{1}' -f $n.Risk, $(if ($n.Risk -ne 1) { 's' })) }
    if ($n.NotKnown) { $parts += ('{0} not known' -f $n.NotKnown) }
    $summary = (Get-MspkiMigrationWord -Kind Verdict -Value $overall) + $(if ($parts.Count) { ': ' + ($parts -join ', ') } else { '' })
    # Complexity drivers (design section 9). Weight 2 = a driver that changes how the move is done; 1 = one that adds work.
    $drivers = New-Object System.Collections.ArrayList
    $unknown = New-Object System.Collections.ArrayList
    $rule = { param($id) @($Rules | Where-Object { $_.Rule -eq $id })[0] }
    $r01 = & $rule 'MR-01'; if ($r01.Result -in @('Blocker', 'Prerequisite')) { [void]$drivers.Add([pscustomobject]@{ Driver = 'Host-name addresses in live certificates (coexistence until the last one expires)'; Weight = 2; Rule = 'MR-01' }) } elseif ($r01.Result -eq 'NotKnown') { [void]$unknown.Add('Host-name addresses (some addresses unresolved)') }
    $r06 = & $rule 'MR-06'; if ($r06.Result -eq 'Blocker') { [void]$drivers.Add([pscustomobject]@{ Driver = 'Custom policy or exit module'; Weight = 2; Rule = 'MR-06' }) } elseif ($r06.Result -eq 'NotKnown') { [void]$unknown.Add('Custom modules (not read)') }
    # MIG-2 (DAY-3): the key archival and key provider drivers come from MR-05 and MR-03; the roles from MR-08 to MR-11 and MR-15.
    $r05 = & $rule 'MR-05'; if ($r05.Result -eq 'Prerequisite') { [void]$drivers.Add([pscustomobject]@{ Driver = 'Key archival (archived keys travel in the database; test a recovery)'; Weight = 1; Rule = 'MR-05' }) } elseif ($r05.Result -eq 'NotKnown') { [void]$unknown.Add('Key archival (not read)') }
    $r03 = & $rule 'MR-03'; if ($r03.Result -eq 'Prerequisite') { [void]$drivers.Add([pscustomobject]@{ Driver = 'Key in a hardware security module (the vendor''s key migration)'; Weight = 2; Rule = 'MR-03' }) } elseif ($r03.Result -eq 'NotKnown' -and -not $Facts.Offline) { [void]$unknown.Add('Key provider, hardware security module or not (not read)') }
    $r08 = & $rule 'MR-08'; if ($r08.Result -eq 'Prerequisite') { [void]$drivers.Add([pscustomobject]@{ Driver = 'Several roles on the server'; Weight = 1; Rule = 'MR-08' }) }
    $r09 = & $rule 'MR-09'; if ($r09.Result -eq 'Risk') { [void]$drivers.Add([pscustomobject]@{ Driver = 'Enrolment web services that other forests may use'; Weight = 1; Rule = 'MR-09' }) }
    $r10 = & $rule 'MR-10'; if ($r10.Result -eq 'Prerequisite') { [void]$drivers.Add([pscustomobject]@{ Driver = 'NDES (service account, SPN, RA certificates, Intune connectors)'; Weight = 2; Rule = 'MR-10' }) }
    $r11 = & $rule 'MR-11'; if ($r11.Result -eq 'Prerequisite') { [void]$drivers.Add([pscustomobject]@{ Driver = $(if (@($r11.Evidence).Count -gt 1) { 'Online Responder serving several CAs' } else { 'Online Responder' }); Weight = $(if (@($r11.Evidence).Count -gt 1) { 2 } else { 1 }); Rule = 'MR-11' }) }
    $r21 = & $rule 'MR-21'; if ($null -ne $r21 -and $r21.Result -eq 'Prerequisite') { [void]$drivers.Add([pscustomobject]@{ Driver = 'Services on other servers that work with this CA'; Weight = 1; Rule = 'MR-21' }) }
    $r15 = & $rule 'MR-15'; if ($r15.Result -eq 'Prerequisite') { [void]$drivers.Add([pscustomobject]@{ Driver = 'Publishing paths (shares and folder permissions)'; Weight = 1; Rule = 'MR-15' }) }
    $r13 = & $rule 'MR-13'; if ($r13.Result -eq 'Prerequisite') { [void]$drivers.Add([pscustomobject]@{ Driver = 'Large database (10 GB or more)'; Weight = 1; Rule = 'MR-13' }) } elseif ($r13.Result -eq 'NotKnown') { [void]$unknown.Add('Database size (not read)') }
    $r14 = & $rule 'MR-14'; if ($r14.Result -in @('Risk', 'Blocker') -or ($r14.Result -eq 'Prerequisite' -and [string]$r14.Message -match 'already expired')) { [void]$drivers.Add([pscustomobject]@{ Driver = 'Offline root CRL window under 30 days'; Weight = 2; Rule = 'MR-14' }) } elseif ($r14.Result -eq 'Prerequisite') { [void]$drivers.Add([pscustomobject]@{ Driver = 'Offline root: the move has a CRL deadline'; Weight = 1; Rule = 'MR-14' }) }
    $r16 = & $rule 'MR-16'; if ($r16.Result -eq 'Prerequisite') { [void]$drivers.Add([pscustomobject]@{ Driver = $(if ($r16.Message -match 'is older than the Windows of this server') { 'The planned Windows is older than the one of this server' } else { 'Post-quantum key: the target''s Windows build matters' }); Weight = 1; Rule = 'MR-16' }) }
    $r18 = & $rule 'MR-18'; if ($r18.Result -eq 'Risk') { [void]$drivers.Add([pscustomobject]@{ Driver = 'Templates only this CA publishes (enrolment pauses at cutover)'; Weight = 1; Rule = 'MR-18' }) }
    $w = 0; foreach ($d in $drivers) { $w += [int]$d.Weight }
    $cx = $(if ($w -ge 6) { 'VeryHigh' } elseif ($w -ge 3) { 'High' } elseif ($w -ge 1) { 'Medium' } else { 'Low' })
    return [pscustomobject][ordered]@{
        Overall = $overall; OverallText = $summary; Counts = [pscustomobject][ordered]@{ Blockers = $n.Blocker; Prerequisites = $n.Prerequisite; Risks = $n.Risk; NotKnown = $n.NotKnown }
        Components = @($comp.Keys | ForEach-Object { [pscustomobject][ordered]@{ Component = $_; Verdict = $comp[$_]; VerdictText = (Get-MspkiMigrationWord -Kind Verdict -Value $comp[$_]) } })
        Complexity = $cx; ComplexityText = (Get-MspkiMigrationWord -Kind Complexity -Value $cx); Drivers = @($drivers); DriversNotKnown = @($unknown)
        Partial = ($unknown.Count -gt 0 -or $n.NotKnown -gt 0)
    }
}
