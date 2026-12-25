#Requires -Version 5.1
# Migration Planner, slice MIG-2 (DAY-3; docs/MIGRATION-DESIGN.md sections 8 and 19): the other roles on a server, Web Enrolment, Online
# Responder (OCSP), CEP, CES, NDES and web publishing, with rules MR-03 to MR-05, MR-08 to MR-12 and MR-15. PURE: built from the run's own
# evidence (the entity graph, the inventory) and the administrator-only reads of src/Discovery/MigrationRoleReads.ps1 stored in
# Inventory.MigrationReads. Never a finding, never the exit code.

function Get-MspkiMigrationHostOf {
    # The server an address's host name leads to: the canonical name of an alias (CNAME), otherwise the name itself. With the evidence state.
    param([string]$Name, [hashtable]$HostIndex)
    $n = ([string]$Name).ToLowerInvariant().TrimEnd('.')
    if (-not $n) { return $null }
    $e = $null; if ($HostIndex.ContainsKey($n)) { $e = $HostIndex[$n] }
    $canon = ''; if ($null -ne $e) { $canon = ([string](Get-MspkiMigrationProp (Get-MspkiMigrationProp $e 'Properties') 'CanonicalName')).ToLowerInvariant() }
    if ($canon -and $canon -ne $n) { return [pscustomobject]@{ Host = $canon; Via = $n; State = 'Confirmed'; Why = ('{0} is an alias (CNAME) of {1}' -f $n, $canon) } }
    return [pscustomobject]@{ Host = $n; Via = ''; State = 'Confirmed'; Why = '' }
}

function Get-MspkiMigrationIisRole {
    # The PKI roles that the IIS applications of a server show (the IIS read): Web Enrolment and NDES (their paths are in
    # src/Probes/NdesProbe.ps1), OCSP (/ocsp), CEP (/ADPolicyProvider_CEP_*), CES (*_CES_*). Returns { Role; Line } per application. Pure.
    param($Iis)
    if ($null -eq $Iis -or -not [bool](Get-MspkiMigrationProp $Iis 'Read')) { return @() }
    foreach ($site in @($Iis.Sites)) {
        foreach ($app in @(Get-MspkiMigrationProp $site 'Apps')) {
            $path = [string](Get-MspkiMigrationProp $app 'Path')
            # The paths below the Web Enrollment root (Web Enrollment itself, NDES) are named in src/Probes/NdesProbe.ps1 only.
            $role = Get-MspkiEnrollmentApplicationRole -Path $path
            if (-not $role) { $role = switch -regex ($path) { '(?i)^/ocsp$' { 'OCSP' } '(?i)^/ADPolicyProvider_CEP_' { 'CEP' } '(?i)_CES_[^/]+$' { 'CES' } default { '' } } }
            if ($role) { [pscustomobject]@{ Role = $role; Line = ('IIS application {0} in site {1} (pool {2}, state {3})' -f $path, [string]$site.Name, [string](Get-MspkiMigrationProp $app 'Pool'), [string]$site.State) } }
        }
    }
}

function Get-MspkiMigrationRoleIndex {
    <#
    .SYNOPSIS
    Every PKI role this run found, by the server that runs it (MIG-2): CA (Enrollment Services), WebEnrollment, OCSP, CES, CEP, NDES (the
    services of the entity graph) and WebPublishing (the servers behind the HTTP CDP and AIA addresses of the CAs and certificates). An
    alias leads to its canonical server; other names with exactly the same addresses are listed as AlsoKnownAs (Inferred). Pure.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Results)
    $inv = Get-MspkiMigrationProp $Results 'Inventory'; $graph = Get-MspkiMigrationProp $Results 'Graph'
    $hidx = Get-MspkiMigrationHostIndex -Graph $graph
    $idx = [ordered]@{}
    $add = { param([string]$hostName, [string]$role, [string]$url, [string]$state, [string]$why)
        $h = $hostName.ToLowerInvariant(); if (-not $h) { return }
        if (-not $idx.Contains($h)) { $idx[$h] = [pscustomobject][ordered]@{ Host = $h; AlsoKnownAs = @(); Roles = New-Object System.Collections.ArrayList } }
        $ex = @($idx[$h].Roles | Where-Object { $_.Role -eq $role })[0]
        if ($null -eq $ex) { $ex = [pscustomobject][ordered]@{ Role = $role; Urls = New-Object System.Collections.ArrayList; State = $state; Evidence = New-Object System.Collections.ArrayList }; [void]$idx[$h].Roles.Add($ex) }
        if ($url -and -not $ex.Urls.Contains($url)) { [void]$ex.Urls.Add($url) }
        if ($why -and -not $ex.Evidence.Contains($why)) { [void]$ex.Evidence.Add($why) }
        if ($state -eq 'Confirmed') { $ex.State = 'Confirmed' }
    }
    foreach ($ca in @(Get-MspkiMigrationProp $inv 'EnterpriseCAs')) {
        $h = [string](Get-MspkiMigrationProp $ca 'DnsHostName'); if ($h) { & $add $h 'CA' '' 'Confirmed' ('CA ' + [string]$ca.Name + ' (AD: Enrollment Services)') }
    }
    $map = @{ WebEnrollment = 'WebEnrollment'; OCSP = 'OCSP'; CES = 'CES'; CEP = 'CEP'; NDES = 'NDES' }
    foreach ($e in @(Get-MspkiMigrationProp $graph 'Entities' | Where-Object { $_ -and [string]$_.Type -eq 'Service' })) {
        $p = Get-MspkiMigrationProp $e 'Properties'; $k = [string](Get-MspkiMigrationProp $p 'Kind')
        if (-not $map.ContainsKey($k)) { continue }
        $url = [string](Get-MspkiMigrationProp $p 'Url'); $hn = [string](Get-MspkiMigrationProp $p 'HostName')
        if (-not $hn -and $url) { try { $hn = ([Uri]$url).Host } catch { $hn = '' } }
        $to = Get-MspkiMigrationHostOf -Name $hn -HostIndex $hidx; if ($null -eq $to) { continue }
        & $add $to.Host $map[$k] $url $to.State $(if ($to.Via) { ('{0} at {1} ({2})' -f (Get-MspkiMigrationWord -Kind Role -Value $map[$k]), $url, $to.Why) } else { ('{0} at {1}' -f (Get-MspkiMigrationWord -Kind Role -Value $map[$k]), $url) })
    }
    foreach ($l in @(Get-MspkiMigrationProp $inv 'Leads')) {
        if ($null -eq $l -or [string]$l.UrlType -ne 'Http' -or [string]$l.Kind -notin @('CDP', 'AIA')) { continue }
        $src = @(@($l.Sources) | Where-Object { [string]$_ -match '^(CA:.+:Cert(Cdp|Aia)Urls|Cert:[0-9A-Fa-f]{40}:(CDP|AIA))$' })
        if ($src.Count -eq 0) { continue }
        $hn = [string]$l.Host; if (-not $hn) { try { $hn = ([Uri][string]$l.Url).Host } catch { $hn = '' } }
        $to = Get-MspkiMigrationHostOf -Name $hn -HostIndex $hidx; if ($null -eq $to) { continue }
        & $add $to.Host 'WebPublishing' ([string]$l.Url) 'Inferred' ('serves {0} {1} (rule: a server behind an HTTP CDP or AIA address publishes those files)' -f [string]$l.Kind, [string]$l.Url)
    }
    # Other names with exactly the same addresses (an A record of its own that is not an alias): listed, never merged silently.
    foreach ($h in @($idx.Keys)) {
        $e = $null; if ($hidx.ContainsKey($h)) { $e = $hidx[$h] }
        $a = @(Get-MspkiMigrationProp (Get-MspkiMigrationProp $e 'Properties') 'Addresses' | ForEach-Object { [string]$_ } | Sort-Object -Unique)
        if ($a.Count -eq 0) { continue }
        $aka = New-Object System.Collections.ArrayList
        foreach ($k in @($hidx.Keys | Sort-Object)) {
            if ($k -eq $h -or $k -notmatch '\.') { continue }
            $o = $hidx[$k]; $op = Get-MspkiMigrationProp $o 'Properties'
            if ([string](Get-MspkiMigrationProp $op 'CanonicalName')) { continue }
            $b = @(Get-MspkiMigrationProp $op 'Addresses' | ForEach-Object { [string]$_ } | Sort-Object -Unique)
            if ($b.Count -and (($a -join ',') -eq ($b -join ','))) { if (-not $aka.Contains($k)) { [void]$aka.Add($k) } }
        }
        $idx[$h].AlsoKnownAs = @($aka)
    }
    return $idx
}

function Get-MspkiMigrationDependent {
    <#
    .SYNOPSIS
    LAB-7 (MR-21): the services on OTHER servers that work with a CA of this server and keep its server name in their own settings: CES
    (the value CAConfig of each application), NDES (its registry, MSCEP\CAInfo), Web Enrolment, and an Online Responder that the CA's
    certificates name. From the entity graph's "enrollsVia" relations and the OCSP addresses the CA prints. Pure.

    .OUTPUTS
    { Role; Host; CA; Urls; Modes; Delegation; State; Evidence }
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Results, [Parameter(Mandatory = $true)]$Subject)
    $inv = Get-MspkiMigrationProp $Results 'Inventory'; $graph = Get-MspkiMigrationProp $Results 'Graph'
    $h = ([string]$Subject.Host).ToLowerInvariant(); $out = [ordered]@{}
    if (-not $h) { return @() }
    $hidx = Get-MspkiMigrationHostIndex -Graph $graph
    $add = { param([string]$role, $to, [string]$ca, [string]$url, [string]$state, [string]$mode, [bool]$delegation, [string]$why)
        if ($null -eq $to -or -not $to.Host -or $to.Host -eq $h) { return }
        $k = ($role + '|' + $to.Host + '|' + $ca).ToLowerInvariant()
        if (-not $out.Contains($k)) { $out[$k] = [pscustomobject][ordered]@{ Role = $role; Host = $to.Host; CA = $ca; Urls = New-Object System.Collections.ArrayList; Modes = New-Object System.Collections.ArrayList; Delegation = $false; State = $state; Evidence = New-Object System.Collections.ArrayList } }
        $e = $out[$k]
        if ($url -and -not $e.Urls.Contains($url)) { [void]$e.Urls.Add($url) }
        if ($mode -and -not $e.Modes.Contains($mode)) { [void]$e.Modes.Add($mode) }
        if ($delegation) { $e.Delegation = $true }
        if ($why -and -not $e.Evidence.Contains($why)) { [void]$e.Evidence.Add($why) }
    }
    $svc = @{}; foreach ($e in @(Get-MspkiMigrationProp $graph 'Entities' | Where-Object { $_ -and [string]$_.Type -eq 'Service' })) { $svc[[string]$e.Id] = $e }
    foreach ($caName in @($Subject.CAs)) {
        $ca = @(Get-MspkiMigrationProp $inv 'EnterpriseCAs' | Where-Object { $_ -and [string]$_.Name -ieq [string]$caName })[0]
        if ($null -eq $ca) { continue }
        $caIds = @(('ca:' + [string](Get-MspkiMigrationProp $ca 'Config')).ToLowerInvariant(), ('ca:' + [string]$caName).ToLowerInvariant())
        $set = @{}; foreach ($s in @(Get-MspkiMigrationProp $ca 'EnrollmentServers' | Where-Object { $_ -and [string](Get-MspkiMigrationProp $_ 'Url') })) { $set[([string]$s.Url).ToLowerInvariant()] = $s }
        foreach ($r in @(Get-MspkiMigrationProp $graph 'Relations' | Where-Object { $_ -and [string]$_.Type -eq 'enrollsVia' -and $caIds -contains ([string]$_.To).ToLowerInvariant() })) {
            if (-not $svc.ContainsKey([string]$r.From)) { continue }
            $p = Get-MspkiMigrationProp $svc[[string]$r.From] 'Properties'; $kind = [string](Get-MspkiMigrationProp $p 'Kind')
            if ($kind -notin @('CES', 'NDES', 'WebEnrollment')) { continue }
            $url = [string](Get-MspkiMigrationProp $p 'Url'); $hn = [string](Get-MspkiMigrationProp $p 'HostName'); if (-not $hn -and $url) { try { $hn = ([Uri]$url).Host } catch { $hn = '' } }
            $mode = ''; $deleg = $false
            if ($kind -eq 'CES' -and $set.ContainsKey($url.ToLowerInvariant())) {
                $s = $set[$url.ToLowerInvariant()]
                $mode = Get-MspkiMigrationCesMode -Server $s
                $deleg = ([string](Get-MspkiMigrationProp $s 'AuthName') -in @('Kerberos', 'Certificate') -and -not [bool](Get-MspkiMigrationProp $s 'RenewalOnly'))
            }
            & $add $kind (Get-MspkiMigrationHostOf -Name $hn -HostIndex $hidx) ([string]$caName) $url 'Confirmed' $mode $deleg ('{0} at {1} works with {2}' -f (Get-MspkiMigrationWord -Kind Role -Value $kind), $(if ($url) { $url } else { $hn }), $caName)
        }
        foreach ($l in @(Get-MspkiMigrationProp $inv 'Leads' | Where-Object { $_ -and [string]$_.Kind -eq 'OCSP' -and @($_.Sources) -contains ('CA:' + $caName + ':CertAiaOcspUrls') })) {
            $hn = [string](Get-MspkiMigrationProp $l 'Host'); if (-not $hn) { try { $hn = ([Uri][string]$l.Url).Host } catch { $hn = '' } }
            & $add 'OCSP' (Get-MspkiMigrationHostOf -Name $hn -HostIndex $hidx) ([string]$caName) ([string]$l.Url) 'Inferred' '' $false ('{0} at {1} answers for the certificates of {2} (its revocation configurations are not read in a plan for this server)' -f (Get-MspkiMigrationWord -Kind Role -Value 'OCSP'), [string]$l.Url, $caName)
        }
    }
    return @($out.Values)
}

function Get-MspkiMigrationUsedCa {
    # The CAs that the enrolment services on ONE server work with (entity graph, "enrollsVia"), with their configuration strings; for CES also
    # the authentication type of each address (from the CA's Enrollment Services object). LAB-7. Pure.
    param([Parameter(Mandatory = $true)]$Results, [AllowEmptyString()][string]$HostName = '', [string[]]$AlsoNames = @())
    if (-not $HostName) { return @() }
    $names = @(@($HostName) + @($AlsoNames) | Where-Object { $_ })
    $inv = Get-MspkiMigrationProp $Results 'Inventory'; $graph = Get-MspkiMigrationProp $Results 'Graph'; $hidx = Get-MspkiMigrationHostIndex -Graph $graph
    $mine = @{}
    foreach ($e in @(Get-MspkiMigrationProp $graph 'Entities' | Where-Object { $_ -and [string]$_.Type -eq 'Service' })) {
        $p = Get-MspkiMigrationProp $e 'Properties'; $hn = [string](Get-MspkiMigrationProp $p 'HostName'); if (-not $hn) { try { $hn = ([Uri][string](Get-MspkiMigrationProp $p 'Url')).Host } catch { $hn = '' } }
        $to = Get-MspkiMigrationHostOf -Name $hn -HostIndex $hidx; if ($null -ne $to -and $names -contains $to.Host) { $mine[[string]$e.Id] = $true }
    }
    $ids = @(Get-MspkiMigrationProp $graph 'Relations' | Where-Object { $_ -and [string]$_.Type -eq 'enrollsVia' -and $mine.ContainsKey([string]$_.From) } | ForEach-Object { ([string]$_.To).ToLowerInvariant() } | Select-Object -Unique)
    return @(Get-MspkiMigrationProp $inv 'EnterpriseCAs' | Where-Object { $_ -and $ids -contains ('ca:' + [string](Get-MspkiMigrationProp $_ 'Config')).ToLowerInvariant() } | Sort-Object { [string]$_.Name } | ForEach-Object {
            $modes = @(Get-MspkiMigrationProp $_ 'EnrollmentServers' | Where-Object { $_ } | ForEach-Object {
                    $s = $_; try { $hn = ([Uri][string]$s.Url).Host } catch { $hn = '' }; $to = Get-MspkiMigrationHostOf -Name $hn -HostIndex $hidx
                    if ($null -ne $to -and $names -contains $to.Host) { Get-MspkiMigrationCesMode -Server $s } } | Select-Object -Unique)
            [pscustomobject][ordered]@{ Name = [string]$_.Name; Config = [string]$_.Config; CesModes = $modes } })
}

function Get-MspkiMigrationCesMode {
    # The words that install one CES address again: its authentication type, and the two switches of a renewal-only address.
    param([Parameter(Mandatory = $true)]$Server)
    $t = [string](Get-MspkiMigrationProp $Server 'AuthName')
    if ([bool](Get-MspkiMigrationProp $Server 'RenewalOnly')) { $t += ' with -RenewalOnly' + $(if ([bool](Get-MspkiMigrationProp $Server 'KeyBasedRenewal')) { ' -AllowKeyBasedRenewal' } else { '' }) }
    return $t
}

function Get-MspkiMigrationRoleFacts {
    <#
    .SYNOPSIS
    The facts of the roles on the subject server (MIG-2): the roles and their evidence, IIS, the Online Responder's revocation
    configurations, NDES (service account, SPNs, IIS_IUSRS, RA certificates), the shares named in the CA's publication addresses, and the
    addresses of other CAs that name this server. Each read that was not made or was refused names the right (D69); a value that cannot
    be read becomes a checklist item (D66). Pure.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Results, [Parameter(Mandatory = $true)]$Subject, [datetime]$Now = (Get-MspkiUtcNow))
    $inv = Get-MspkiMigrationProp $Results 'Inventory'; $graph = Get-MspkiMigrationProp $Results 'Graph'
    $h = ([string]$Subject.Host).ToLowerInvariant()
    $right = Get-MspkiRightPhrase -Kind LocalAdmin -Name $(if ($h) { $h } else { '' }) -Role 'the server'
    $idx = Get-MspkiMigrationRoleIndex -Results $Results
    $entry = $(if ($h -and $idx.Contains($h)) { $idx[$h] } else { $null })
    $roles = New-Object System.Collections.ArrayList
    foreach ($r0 in @($(if ($null -ne $entry) { @($entry.Roles) } else { @() }))) { [void]$roles.Add($r0) }
    $reads = @(Get-MspkiMigrationProp $inv 'MigrationReads' | Where-Object { $_ -and ([string]$_.HostName).ToLowerInvariant() -eq $h })[0]
    if ($null -ne $reads -and [string](Get-MspkiMigrationProp $reads 'ReadFrom')) { $right = Get-MspkiRightPhrase -Kind LocalAdmin -Name ([string]$reads.ReadFrom) -Role 'the server' }
    # IIS (the existing read, D31; stored by the run when it planned this server): its applications confirm roles the directory and the
    # probes may not show (a CEP application is never in the directory).
    $iis = @(Get-MspkiMigrationProp $inv 'MigrationIis' | Where-Object { $_ -and ([string]$_.HostName).ToLowerInvariant() -eq $h })[0]
    foreach ($ir in @(Get-MspkiMigrationIisRole -Iis $iis)) {
        $ex = @($roles | Where-Object { $_.Role -eq $ir.Role })[0]
        if ($null -eq $ex) { [void]$roles.Add([pscustomobject][ordered]@{ Role = $ir.Role; Urls = @(); State = 'Confirmed'; Evidence = @($ir.Line) }) }
        else { $ex.State = 'Confirmed'; $ex.Evidence = @(@($ex.Evidence) + $ir.Line | Select-Object -Unique) }
    }
    # LAB-9: IIS shows the enrolment service here, and its address uses a name with an address record of its own and exactly this server's addresses:
    # that address is this server's. The same address alone, without the IIS read, proves nothing.
    $akaProven = @()
    if ($null -ne $entry) {
        foreach ($ro in @($roles | Where-Object { $_.Role -in @('CES', 'CEP') -and @($_.Urls).Count -eq 0 })) {
            foreach ($n in @($entry.AlsoKnownAs)) {
                $other = $(if ($idx.Contains($n)) { @($idx[$n].Roles | Where-Object { $_.Role -eq $ro.Role })[0] } else { $null })
                if ($null -ne $other -and @($other.Urls).Count) { $ro.Urls = @(@($ro.Urls) + @($other.Urls)); $ro.Evidence = @(@($ro.Evidence) + ('{0} has the same address as this server' -f $n)); $akaProven += $n }
            }
        }
    }
    $has = { param($r) @($roles | Where-Object { $_.Role -eq $r }).Count -gt 0 }
    $readState = { param($part)
        if ($null -eq $reads) { return [pscustomobject]@{ State = 'Unresolved'; Why = ('Not read in this run: the role reads are made only when a run plans this server''s migration, and need {0}.' -f $right); Right = $right } }
        if ($reads.Outcome -eq 'Denied' -or ($null -ne $part -and [string]$part.Detail -eq 'Denied')) { return [pscustomobject]@{ State = 'Inaccessible'; Why = ('Refused: needs {0}.' -f $right); Right = $right } }
        if ($reads.Outcome -ne 'Read') { return [pscustomobject]@{ State = 'Unresolved'; Why = ('Not read: {0} ({1}).' -f $(if ($reads.Outcome -eq 'NoAnswer') { 'remote management (WinRM) did not answer' } else { 'the read failed' }), [string]$reads.Detail); Right = $right } }
        if ($null -eq $part) { return [pscustomobject]@{ State = 'Unresolved'; Why = ('Not read in this run (the run did not know this role when it read the server); needs {0}.' -f $right); Right = $right } }
        if (-not [bool]$part.Read) { return [pscustomobject]@{ State = 'Unresolved'; Why = ('Not read: {0}.' -f $(if ($part.Detail) { [string]$part.Detail } else { 'no answer' })); Right = $right } }
        return [pscustomobject]@{ State = 'Confirmed'; Why = ''; Right = '' }
    }
    # OCSP
    $ocsp = $null
    if (& $has 'OCSP') { $st = & $readState (Get-MspkiMigrationProp $reads 'Ocsp'); $ocsp = [pscustomobject][ordered]@{ State = $st.State; Why = $st.Why; Right = $st.Right; Configs = @($(if ($st.State -eq 'Confirmed') { @($reads.Ocsp.Configs) } else { @() })) } }
    # NDES: the account that identifies this host (SPN HTTP/<host>), its SPNs, the RA certificates of the NDES service, IIS_IUSRS.
    $ndes = $null
    if (& $has 'NDES') {
        $ents = @(Get-MspkiMigrationProp $graph 'Entities'); $rels = @(Get-MspkiMigrationProp $graph 'Relations')
        $acctIds = @($rels | Where-Object { $_ -and [string]$_.Type -eq 'identifies' -and [string]$_.To -eq ('host:' + $h) -and [string]$_.From -like 'account:*' } | ForEach-Object { [string]$_.From } | Select-Object -Unique)
        $accts = @($ents | Where-Object { $_ -and $acctIds -contains [string]$_.Id })
        $svc = 'service:ndes:' + $h
        $raIds = @($rels | Where-Object { $_ -and [string]$_.Type -eq 'certificateOf' -and [string]$_.To -eq $svc } | ForEach-Object { [string]$_.From } | Select-Object -Unique)
        $ra = @($ents | Where-Object { $_ -and $raIds -contains [string]$_.Id } | ForEach-Object { $p = $_.Properties; [pscustomobject][ordered]@{ Thumbprint = [string](Get-MspkiMigrationProp $p 'Thumbprint'); Template = [string](Get-MspkiMigrationProp $p 'Template'); NotAfter = [string](Get-MspkiMigrationProp $p 'NotAfter') } })
        $acc = @($accts | ForEach-Object { $p = $_.Properties; [pscustomobject][ordered]@{ Name = [string](Get-MspkiMigrationProp $p 'SamAccountName'); Spns = @(Get-MspkiMigrationProp $p 'Spns' | ForEach-Object { [string]$_ }) } } | Where-Object { $_.Name })
        $iu = Get-MspkiMigrationProp $reads 'IisUsers'; $st = & $readState $iu
        $members = @($(if ($st.State -eq 'Confirmed') { @($iu.Members) } else { @() }))
        $inGroup = $null
        if ($st.State -eq 'Confirmed' -and $acc.Count) { $inGroup = (@($acc | Where-Object { $n = $_.Name; @($members | Where-Object { ($_ -split '\\')[-1] -ieq $n }).Count -gt 0 }).Count -eq $acc.Count) }
        $ndes = [pscustomobject][ordered]@{ Accounts = $acc; AccountState = $(if ($acc.Count) { 'Confirmed' } else { 'Unresolved' }); RaCertificates = $ra; IisUsersState = $st.State; IisUsersWhy = $st.Why; IisUsersRight = $st.Right; IisUsers = $members; AccountInIisUsers = $inGroup }
    }

    # Addresses of any CA, printed in its certificates or carried by a certificate this run read, that lead to this server by its name or
    # its address (MR-01 for roles: an OCSP or CES address of another CA that names this server).
    $hidx = Get-MspkiMigrationHostIndex -Graph $graph
    $srcAddr = @(); if ($h -and $hidx.ContainsKey($h)) { $srcAddr = @(Get-MspkiMigrationProp $hidx[$h].Properties 'Addresses' | ForEach-Object { [string]$_ }) }
    $caCert = @{}
    foreach ($e in @(Get-MspkiMigrationProp $graph 'Entities' | Where-Object { $_ -and [string]$_.Type -eq 'CACertificate' })) {
        $n = [string](Get-MspkiMigrationProp $e.Properties 'CAName'); $na = ConvertTo-MspkiMigrationDate (Get-MspkiMigrationProp $e.Properties 'NotAfter')
        if ($n -and $null -ne $na -and ([string](Get-MspkiMigrationProp $e.Properties 'Lifecycle') -in @('Current', '')) -and (-not $caCert.ContainsKey($n.ToLowerInvariant()) -or $na -gt $caCert[$n.ToLowerInvariant()])) { $caCert[$n.ToLowerInvariant()] = $na }
    }
    $certNa = @{}; foreach ($e in @(Get-MspkiMigrationProp $graph 'Entities' | Where-Object { $_ -and [string]$_.Type -eq 'CACertificate' })) { $certNa[([string]$e.Id -replace '^cacert:', '').ToUpperInvariant()] = ConvertTo-MspkiMigrationDate (Get-MspkiMigrationProp $e.Properties 'NotAfter') }
    $addresses = New-Object System.Collections.ArrayList
    if ($h) {
        foreach ($l in @(Get-MspkiMigrationProp $inv 'Leads')) {
            if ($null -eq $l -or -not $l.Url -or [string]$l.Kind -notin @('CDP', 'AIA', 'OCSP')) { continue }
            $printedBy = @(); $carriers = @()
            foreach ($s in @($l.Sources)) { $s = [string]$s; if ($s -match '^CA:(.+):Cert(Cdp|Aia|AiaOcsp)Urls$') { $printedBy += $Matches[1] } elseif ($s -match '^Cert:([0-9A-Fa-f]{40}):(CDP|AIA|OCSP)$') { $carriers += $Matches[1].ToUpperInvariant() } }
            if ($printedBy.Count -eq 0 -and $carriers.Count -eq 0) { continue }
            $cls = Get-MspkiMigrationAddressClass -Url ([string]$l.Url) -SourceHost $h -SourceAddresses $srcAddr -HostIndex $hidx
            if ($cls.Class -notin @('HostName', 'HostAddress', 'Alias')) { continue }
            $latest = $null; $lstate = 'Unresolved'; $why = 'No certificate that carries it was read in this run.'
            foreach ($t in $carriers) { if ($certNa.ContainsKey($t) -and $null -ne $certNa[$t] -and ($null -eq $latest -or $certNa[$t] -gt $latest)) { $latest = $certNa[$t]; $lstate = 'Confirmed'; $why = 'The latest expiry of the CA certificates this run read that carry it.' } }
            foreach ($c in $printedBy) { $k = $c.ToLowerInvariant(); if ($caCert.ContainsKey($k) -and ($null -eq $latest -or $caCert[$k] -gt $latest)) { $latest = $caCert[$k]; $lstate = 'Inferred'; $why = ('Upper bound: CA {0} prints it in the certificates it issues, and a Windows CA does not issue past its own certificate''s expiry.' -f $c) } }
            [void]$addresses.Add([pscustomobject][ordered]@{
                    Id = ('endpoint:' + ([string]$l.Url).ToLowerInvariant()); Url = [string]$l.Url; Kind = [string]$l.Kind; UrlType = [string]$l.UrlType; Host = [string]$l.Host
                    Configured = ($printedBy.Count -gt 0); CarriedBy = @($carriers); PrintedBy = @($printedBy | Select-Object -Unique)
                    Class = $cls.Class; ClassState = $cls.State; ClassDetail = $cls.Detail; ResolvesTo = $cls.ResolvesTo
                    LatestExpiry = $(if ($null -ne $latest) { $latest.ToString('yyyy-MM-ddTHH:mm:ssZ') } else { '' }); LatestExpiryState = $lstate; LatestExpiryWhy = $why
                })
        }
    }
    # Shares named in the publication addresses of the CAs on this server (UNC \\host\share\...), with their permissions when read.
    $shares = New-Object System.Collections.ArrayList
    $akaList = @($(if ($null -ne $entry) { @($entry.AlsoKnownAs) } else { @() }))
    foreach ($tgt in @(Get-MspkiMigrationShareTarget -Results $Results -SubjectHost $h -AlsoKnownAs $akaList)) {
        $sh = $tgt.Host; $sn = $tgt.Share; $u = $tgt.Url; $set = [pscustomobject]@{ CA = $tgt.CA }
        $mineHost = ($sh -eq $h -or ($sh -notmatch '\.' -and $h.Split('.')[0] -eq $sh) -or @($akaList | Where-Object { $_ -eq $sh -or ($sh -notmatch '\.' -and ([string]$_).Split('.')[0] -eq $sh) }).Count)
        $rdHost = $(if ($mineHost) { $h } else { (ConvertTo-MspkiHostName $sh).ToLowerInvariant() })
        $rd = @(Get-MspkiMigrationProp $inv 'MigrationReads' | Where-Object { $_ -and ([string]$_.HostName).ToLowerInvariant() -eq $rdHost })[0]
            $one = @(Get-MspkiMigrationProp $rd 'Shares' | Where-Object { $_ -and [string]$_.Name -ieq $sn })[0]
            $shRight = Get-MspkiRightPhrase -Kind LocalAdmin -Name $(if ($null -ne $rd -and [string](Get-MspkiMigrationProp $rd 'ReadFrom')) { [string]$rd.ReadFrom } else { ConvertTo-MspkiHostName $sh })
            $state = 'Unresolved'; $why = ('Not read in this run: the share permissions are read only when a run plans this server''s migration, and need {0}.' -f $shRight)
            if ($null -ne $rd) {
                if ($rd.Outcome -eq 'Denied' -or ($null -ne $one -and [string]$one.Detail -eq 'Denied')) { $state = 'Inaccessible'; $why = ('Refused: needs {0}.' -f $shRight) }
                elseif ($null -ne $one -and [bool]$one.Read) { $state = 'Confirmed'; $why = [string]$one.Detail }
                else { $why = ('Not read: {0}.' -f $(if ($null -ne $one -and $one.Detail) { [string]$one.Detail } else { [string]$rd.Detail })) }
            }
            [void]$shares.Add([pscustomobject][ordered]@{ Host = $sh; Share = $sn; Url = [string]$u; CA = [string]$set.CA; State = $state; Why = $why; Right = $(if ($state -ne 'Confirmed') { $shRight } else { '' }); Entries = @($(if ($state -eq 'Confirmed') { @($one.Entries) } else { @() })) })
    }
    return [pscustomobject][ordered]@{
        Host = $h; AlsoKnownAs = @($(if ($null -ne $entry) { @($entry.AlsoKnownAs) } else { @() })); Roles = @($roles); RoleNames = @($roles | ForEach-Object { $_.Role })
        Dependents = @(Get-MspkiMigrationDependent -Results $Results -Subject $Subject)
        UsedCAs = @(Get-MspkiMigrationUsedCa -Results $Results -HostName $h -AlsoNames $akaProven)
        Ocsp = $ocsp; Ndes = $ndes; Iis = $iis; Addresses = @($addresses | Sort-Object Kind, Url); Shares = @($shares); Right = $right
        Intune = (Get-MspkiMigrationProp $inv 'IntuneConnector')
    }
}

function Test-MspkiMigrationRoleRule {
    <#
    .SYNOPSIS
    The MIG-2 rules on the roles of one server: MR-08 (several roles), MR-09 (CEP or CES that may serve another forest), MR-10 (NDES),
    MR-11 (OCSP), MR-15 (web publishing paths); and on the CA's facts when the server runs a CA: MR-03 (hardware key provider), MR-04
    (legacy CryptoAPI provider), MR-05 (key archival), MR-12 (the enrolment object's host name). Same result shape as Test-MspkiMigrationRule.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$RoleFacts, $CaFacts = $null)
    $kb = Get-MspkiMigrationKnowledge
    $out = New-Object System.Collections.ArrayList
    $mk = { param($id, $component, $result, $msg, $evidence, $state)
        [void]$out.Add([pscustomobject][ordered]@{ Rule = $id; Title = [string]$kb.Rules[$id].Title; Component = $component; Result = $result; Message = $msg; Evidence = @($evidence); EvidenceState = $state; Card = [string]$kb.Rules[$id].Card; AssignedTo = ''; Coexistence = @(); Cases = @() })
    }
    $roles = @($RoleFacts.RoleNames)
    $names = (Get-MspkiMigrationKnowledge).Words.Role
    $roleEv = @($RoleFacts.Roles | ForEach-Object { '{0} [{1}]: {2}' -f $names[[string]$_.Role], (Get-MspkiMigrationWord -Kind Evidence -Value $_.State), ((@($_.Evidence)) -join '; ') })
    # CA-side rules (MR-03, 04, 05, 12) when the server runs a CA.
    if ($null -ne $CaFacts) {
        $f = { param($id) Get-MspkiMigrationFactValue $CaFacts $id }
        $off = [bool]$CaFacts.Offline
        $plat = & $f 'ca.platform'
        $prov = [string](Get-MspkiMigrationProp $plat.Value 'CspProvider')
        if ($plat.State -ne 'Confirmed' -or -not $prov) {
            $why = $(if ($off) { 'An offline root''s key provider cannot be read from the network: check it on the root (its CA configuration, value CSP\Provider; the registry export in step X-03 holds it).' } elseif ($plat.Right) { 'Not read: needs ' + $plat.Right + '.' } else { 'Not read: ' + ([string]$plat.Reason).TrimEnd('.') + '.' })
            & $mk 'MR-03' 'Identity' 'NotKnown' ('Whether the CA key is in a hardware security module is not known. ' + $why) @() $(if ($plat.State) { $plat.State } else { 'Unresolved' })
            & $mk 'MR-04' 'Identity' 'NotKnown' ('Whether the CA key uses a legacy CryptoAPI provider is not known. ' + $why) @() $(if ($plat.State) { $plat.State } else { 'Unresolved' })
        }
        else {
            if ($prov -notmatch '^Microsoft ') { & $mk 'MR-03' 'Identity' 'Prerequisite' ('The CA key provider is {0}, not a Microsoft software provider: a hardware security module. The key moves with the vendor''s key-migration procedure (the runbook marks those steps as vendor steps); the target needs the vendor''s client and access to the module first.' -f $prov) @('Key provider: ' + $prov) 'Confirmed' }
            else { & $mk 'MR-03' 'Identity' 'Info' ('The CA key provider is {0}: the key moves in the CA backup (password protected).' -f $prov) @('Key provider: ' + $prov) 'Confirmed' }
            if ($prov -match '(?i)Cryptographic Provider|Base Provider|\bCSP\b') { & $mk 'MR-04' 'Identity' 'Info' ('The CA key uses a legacy CryptoAPI provider ({0}). It moves as it is, but this CA can never use algorithms that need a CNG provider (post-quantum ones included: see Quantum Readiness); moving the key to a CNG provider is a separate change, not part of this move.' -f $prov) @('Key provider: ' + $prov) 'Confirmed' }
            else { & $mk 'MR-04' 'Identity' 'Info' ('The CA key uses a CNG provider ({0}).' -f $prov) @('Key provider: ' + $prov) 'Confirmed' }
        }
        $kra = & $f 'ca.kra'
        if ($kra.State -eq 'NotApplicable') { & $mk 'MR-05' 'Database' 'NotApplicable' $kra.Reason @() 'NotApplicable' }
        elseif ($kra.State -ne 'Confirmed') { & $mk 'MR-05' 'Database' 'NotKnown' ('Whether key archival is on is not known: ' + ([string]$kra.Reason).TrimEnd('.') + '.') @() $kra.State }
        elseif ([int]$kra.Value -gt 0) { & $mk 'MR-05' 'Database' 'Prerequisite' ('Key archival is set up ({0} key recovery agent certificate(s)). The archived keys travel in the CA database; after the move, recover one test key on the target (step V-21) before the source is decommissioned.' -f $kra.Value) @('Key recovery agent certificates: ' + $kra.Value) 'Confirmed' }
        else { & $mk 'MR-05' 'Database' 'Info' 'No key recovery agent certificate: no archived keys to test.' @() 'Confirmed' }
        if ($off) { & $mk 'MR-12' 'Directory' 'NotApplicable' 'An offline root has no Enrollment Services object.' @() 'NotApplicable' }
        else { & $mk 'MR-12' 'Directory' 'Info' 'The Enrollment Services object takes the target''s host name when the CA is installed there (step X-06); the old host''s leftovers in the directory are removed in step D-03 (the health check lists them as stale references).' @('Host now: ' + $RoleFacts.Host) 'Confirmed' }
    }
    # MR-21 (LAB-7): services on other servers that keep this CA's server name in their own settings.
    if ($null -ne $CaFacts) {
        $dep = @($RoleFacts.Dependents | Where-Object { $_ -and [string]$_.CA -ieq [string]$CaFacts.CA })
        if ([bool]$CaFacts.Offline) { & $mk 'MR-21' 'Roles' 'NotApplicable' 'No service works with an offline root by its server name.' @() 'NotApplicable' }
        elseif ($dep.Count) {
            $line = @($dep | ForEach-Object { '{0} on {1}' -f $names[[string]$_.Role], $_.Host })
            & $mk 'MR-21' 'Roles' 'Prerequisite' ('{0} service(s) on other servers work with this CA and keep its server name in their own settings: {1}. When the CA runs on a server with another name, each of them has to be set to the new name ({2}), or it stops working at the cutover or soon after.' -f $dep.Count, ($line -join '; '), ((@($dep | ForEach-Object { 'step ' + @{ CES = 'X-29'; NDES = 'X-30'; OCSP = 'X-31'; WebEnrollment = 'X-35' }[[string]$_.Role] } | Select-Object -Unique)) -join ', ')) @($dep | ForEach-Object { @($_.Evidence) }) $(if (@($dep | Where-Object { $_.State -ne 'Confirmed' }).Count) { 'Inferred' } else { 'Confirmed' })
            $out[$out.Count - 1].Cases = @(@($dep | ForEach-Object { [string]$_.Role }) + @($(if (@($dep | Where-Object { $_.Delegation }).Count) { 'Delegation' })) | Where-Object { $_ } | Sort-Object -Unique)
        }
        else { & $mk 'MR-21' 'Roles' 'Info' 'This run found no service on another server that works with this CA. Services it cannot see (a script, a connector, a service that did not answer) are on the consumer checklist.' @() 'Inferred' }
    }
    if ($null -ne $CaFacts -and [bool]$CaFacts.Offline) {
        foreach ($id in 'MR-08', 'MR-09', 'MR-10', 'MR-11', 'MR-15') { & $mk $id $(if ($id -eq 'MR-15') { 'Publishing' } else { 'Roles' }) 'NotApplicable' 'An offline root runs no other role and publishes nothing over the network itself.' @() 'NotApplicable' }
        return @($out)
    }
    # MR-08: several roles on one server. On a CA server, publishing the CA's files over its own web server moves with the CA (MR-01, MR-02)
    # and is not counted as a separate role (it stays in the list and has its own step).
    $counted = @($(if ($roles -contains 'CA') { @($roles | Where-Object { $_ -ne 'WebPublishing' }) } else { @($roles) }))
    if ($counted.Count -ge 2) { & $mk 'MR-08' 'Roles' 'Prerequisite' ('{0} roles run on this server: {1}. Plan each role''s move (the runbook has a section per role), and decide for each whether it moves with the server or is separated onto its own server (step P-20).' -f $counted.Count, ((@($counted | ForEach-Object { $names[$_] })) -join ', ')) $roleEv 'Inferred' }
    elseif ($counted.Count -eq 1) { & $mk 'MR-08' 'Roles' 'Info' ('One role found on this server: {0}{1}.' -f $names[$counted[0]], $(if ($roles -contains 'WebPublishing' -and $counted[0] -eq 'CA') { ' (its own files are published by its web server, which moves with it)' } else { '' })) $roleEv 'Inferred' }
    else { & $mk 'MR-08' 'Roles' 'NotKnown' 'No PKI role of this run leads to this server.' @() 'Unresolved' }
    # MR-09: CEP or CES (another forest cannot be seen from here).
    if (@($roles | Where-Object { $_ -in @('CES', 'CEP') }).Count) { & $mk 'MR-09' 'Roles' 'Risk' 'This server runs the enrolment web services (CEP or CES). Whether clients of another forest or untrusted network use them cannot be seen from this forest: if they do, the trust, the firewall rules and selective authentication must be checked again for the new server (checklist step P-21).' @($RoleFacts.Roles | Where-Object { $_.Role -in @('CES', 'CEP') } | ForEach-Object { @($_.Urls) }) 'Unresolved' }
    # L8-29: CES is in the directory, CEP never is. Only the web server itself shows that no CEP runs here.
    elseif ($null -eq $RoleFacts.Iis -or -not [bool](Get-MspkiMigrationProp $RoleFacts.Iis 'Read')) { & $mk 'MR-09' 'Roles' 'Info' ('No enrolment web service (CES) of this server is in the directory. Whether the policy web service (CEP) runs here is not known: it is never in the directory, and this run did not read this server''s web server. That needs {0}. Look in IIS Manager for an application whose name starts with ADPolicyProvider_CEP.' -f [string]$RoleFacts.Right) @() 'Inferred' }
    else { & $mk 'MR-09' 'Roles' 'NotApplicable' 'No enrolment web service (CEP or CES) on this server.' @() 'NotApplicable' }
    # MR-10: NDES.
    $nd = $RoleFacts.Ndes
    if ($null -eq $nd) { & $mk 'MR-10' 'Roles' 'NotApplicable' 'No NDES on this server.' @() 'NotApplicable' }
    else {
        $ev = @()
        $ev += $(if (@($nd.Accounts).Count) { @($nd.Accounts | ForEach-Object { 'Service account {0} (from its SPN), SPNs: {1}' -f $_.Name, ((@($_.Spns)) -join ', ') }) } else { 'Service account: <UNRESOLVED: no account in the directory names this host in an SPN>' })
        $ev += @($nd.RaCertificates | ForEach-Object { 'RA certificate {0} ({1}), valid until {2}' -f $_.Thumbprint, $_.Template, ([string]$_.NotAfter).Substring(0, [Math]::Min(10, ([string]$_.NotAfter).Length)) })
        $ev += $(if ($nd.IisUsersState -eq 'Confirmed') { 'IIS_IUSRS on this server: ' + $(if (@($nd.IisUsers).Count) { (@($nd.IisUsers)) -join ', ' } else { 'no members' }) } else { 'IIS_IUSRS: ' + $nd.IisUsersWhy })
        $ev += @($nd.Accounts | Where-Object { $_.Name -like '*$' } | ForEach-Object { '{0} is a group managed service account: on the target, allow the target''s computer account to retrieve its password and give no password when configuring NDES' -f $_.Name })
        $ev += 'Intune certificate connector pointing at this server: checklist (this tool sees only the computer it runs on)'
        $gap = $(if ($nd.AccountInIisUsers -eq $false) { ' The service account is NOT in IIS_IUSRS on this server today: add it on the target (Microsoft''s NDES requirement).' } else { '' })
        & $mk 'MR-10' 'Roles' 'Prerequisite' ('NDES moves with its service account: the same account on the target, its HTTP SPN moved to the new host name, the account in IIS_IUSRS there, new RA certificates enrolled for the target, and every Intune connector or device profile that names this server re-pointed.' + $gap) $ev $(if ($nd.AccountState -eq 'Confirmed' -and $nd.IisUsersState -eq 'Confirmed') { 'Confirmed' } else { 'Inferred' })
    }
    # MR-11: OCSP.
    $oc = $RoleFacts.Ocsp
    if ($null -eq $oc) { & $mk 'MR-11' 'Roles' 'NotApplicable' 'No Online Responder on this server.' @() 'NotApplicable' }
    elseif ($oc.State -eq 'Confirmed') {
        $ev = @($oc.Configs | ForEach-Object { 'Revocation configuration {0}: CA {1}, signing template {2}' -f $_.Name, $(if ($_.CAConfig) { $_.CAConfig } else { '<UNRESOLVED: not read>' }), $(if ($_.SigningTemplate) { $_.SigningTemplate } else { '<UNRESOLVED: not read>' }) })
        & $mk 'MR-11' 'Roles' 'Prerequisite' ('The Online Responder has {0} revocation configuration(s). Each is created again on the target, and its signing certificate is enrolled by the target (its computer account needs Enroll on the signing template).' -f @($oc.Configs).Count) $ev 'Confirmed'
    }
    else { & $mk 'MR-11' 'Roles' 'Prerequisite' ('The Online Responder''s revocation configurations were not read: ' + $oc.Why + ' Checklist: list them in Online Responder Management on the source and create each again on the target.') @() $oc.State }
    # MR-15: web publishing paths (shares in the CA's publication addresses) and the web folder.
    $sh = @($RoleFacts.Shares)
    if ($sh.Count) {
        $ev = @($sh | ForEach-Object { if ($_.State -eq 'Confirmed') { '\\{0}\{1} (CA {2}): share permissions {3}' -f $_.Host, $_.Share, $_.CA, $(if (@($_.Entries).Count) { (@($_.Entries | ForEach-Object { $_.Trustee })) -join ', ' } else { 'none read' }) } else { '\\{0}\{1} (CA {2}): {3}' -f $_.Host, $_.Share, $_.CA, $_.Why } })
        & $mk 'MR-15' 'Publishing' 'Prerequisite' ($(if ($roles -contains 'CA') { 'The CA publishes to {0} share(s). The target''s computer account needs the same share and folder (NTFS) permissions the source''s account has there; folder permissions are not read by this tool (checklist).' } else { 'CAs publish to {0} share(s) on this server. The target needs the same shares, with the same share and folder (NTFS) permissions for each publishing CA''s computer account; folder permissions are not read by this tool (checklist).' }) -f $sh.Count) $ev $(if (@($sh | Where-Object { $_.State -ne 'Confirmed' }).Count) { 'Inferred' } else { 'Confirmed' })
    }
    elseif (($roles -contains 'WebPublishing') -and -not ($roles -contains 'CA')) {
        & $mk 'MR-15' 'Publishing' 'Prerequisite' 'This server''s web folder receives CRLs and CA certificates from the CAs (by a share or a copy job this tool cannot see from here). The target needs the same folder, the same web paths and the same write permissions for each publishing CA''s computer account (checklist).' @($RoleFacts.Roles | Where-Object { $_.Role -eq 'WebPublishing' } | ForEach-Object { @($_.Urls) }) 'Inferred'
    }
    else { & $mk 'MR-15' 'Publishing' 'Info' 'No publication address of a CA on this server names a share.' @() 'Confirmed' }
    return @($out)
}
