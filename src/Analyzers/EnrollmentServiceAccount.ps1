# BUILD-3 C2 (C3-05): what makes a published Certificate Enrollment Web Service (CES) work or fail behind its anonymous answer, read
# from Active Directory with the running account's rights (a normal user can read all of it): which account owns the Kerberos service
# name of the host in the CES address (HTTP/<host>, or HOST/<host> of a computer), whether that account is enabled and not locked out,
# and whether it may act for clients at the CA that the CES fronts (constrained delegation to HOST and rpcss of the CA host, with
# protocol transition where a client-certificate endpoint needs it; or resource-based delegation on the CA computer). Read-only:
# global catalog searches for the service name and base reads of the owner and the CA computer on the selected domain controller.
# Sources (paraphrased): Microsoft Learn "Configure the Certificate Enrollment Web Service role service" (SPN, delegation to HOST and
# rpcss, "Kerberos only" vs "any authentication protocol", renewal-only mode without delegation); docs/LAB-BUILD.md section 9.

$script:MspkiCesAccountProperties = @('distinguishedName', 'objectClass', 'sAMAccountName', 'userAccountControl', 'msDS-User-Account-Control-Computed',
    'msDS-AllowedToDelegateTo', 'servicePrincipalName', 'objectSid', 'pwdLastSet', 'dNSHostName')

function Find-MspkiServicePrincipalOwner {
    <#
    .SYNOPSIS
    The accounts (forest-wide, global catalog of the selected domain controller) that hold one of the given service principal names.
    Returns { Status (Found / Error); Owners = @({ DN; Sam; Classes; Spns }); Scope; Error }.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string[]]$Spn, [string]$Server = '', [string]$DomainDN = '', [int]$TimeoutSeconds = 10)
    $parts = @($Spn | ForEach-Object { '(servicePrincipalName={0})' -f (ConvertTo-MspkiLdapFilterValue -Value $_) })
    $filter = '(|{0})' -f ($parts -join '')
    $props = @('distinguishedName', 'objectClass', 'sAMAccountName', 'servicePrincipalName')
    $scope = 'the forest (global catalog)'
    $recs = $null
    try { $recs = @(Get-MspkiLdapObject -Server $Server -BaseDN '' -GlobalCatalog -Scope Subtree -Filter $filter -Properties $props -TimeoutSeconds $TimeoutSeconds) }
    catch {
        # No global catalog answered: the domain of the selected domain controller is searched instead, and the result says so.
        if (-not $DomainDN) { return [pscustomobject]@{ Status = 'Error'; Owners = @(); Scope = ''; Error = (Get-MspkiErrorInfo $_).Message } }
        try { $recs = @(Get-MspkiLdapObject -Server $Server -BaseDN $DomainDN -Scope Subtree -Filter $filter -Properties $props -TimeoutSeconds $TimeoutSeconds); $scope = 'the domain of the selected domain controller only (no global catalog answered)' }
        catch { return [pscustomobject]@{ Status = 'Error'; Owners = @(); Scope = ''; Error = (Get-MspkiErrorInfo $_).Message } }
    }
    $owners = @($recs | ForEach-Object {
            [pscustomobject]@{ DN = [string](@($_['distinguishedname'])[0]); Sam = [string](@($_['samaccountname'])[0]); Classes = @($_['objectclass'] | ForEach-Object { [string]$_ }); Spns = @($_['serviceprincipalname'] | ForEach-Object { [string]$_ }) } })
    return [pscustomobject]@{ Status = 'Found'; Owners = $owners; Scope = $scope; Error = '' }
}

function Read-MspkiDirectoryAccount {
    <#
    .SYNOPSIS
    One account (or computer) by DN, base read on the selected domain controller, as { Status; Sam; Classes; Uac; UacComputed;
    DelegateTo; Sid; PwdLastSet; DnsHostName; Rbcd (raw bytes or $null) }. Status Found / NotFound / Error.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$DistinguishedName, [string]$Server = '', [int]$TimeoutSeconds = 10, [switch]$WithRbcd, [switch]$NoReferralRetry)
    $props = @($script:MspkiCesAccountProperties); if ($WithRbcd) { $props += 'msDS-AllowedToActOnBehalfOfOtherIdentity' }
    try {
        $r = @(Get-MspkiLdapObject -Server $Server -BaseDN $DistinguishedName -Scope Base -Properties $props -TimeoutSeconds $TimeoutSeconds)
        if ($r.Count -eq 0) { return [pscustomobject]@{ Status = 'NotFound'; Error = 'No object returned.' } }
        $x = $r[0]
        # The unary comma keeps a byte array (objectSid, the RBCD descriptor) whole; without it the script block unrolls it (BUILD-4 C3-18).
        $one = { param($n) $v = @($x[$n]); if ($v.Count) { , $v[0] } else { $null } }
        $sid = ''; $sb = & $one 'objectsid'; if ($sb -is [byte[]]) { try { $sid = (New-Object System.Security.Principal.SecurityIdentifier($sb, 0)).Value } catch { $sid = '' } }
        $pls = ''; $p = & $one 'pwdlastset'; if ($null -ne $p) { try { $pls = [DateTime]::FromFileTimeUtc([long]$p).ToString('yyyy-MM-ddTHH:mm:ssZ') } catch { $pls = '' } }
        return [pscustomobject]@{ Status = 'Found'; Error = ''; DN = $DistinguishedName; ReadFrom = $Server; Sam = [string](& $one 'samaccountname'); Classes = @($x['objectclass'] | ForEach-Object { [string]$_ })
            Uac = [int64](0 + (& $one 'useraccountcontrol')); UacComputed = [int64](0 + (& $one 'msds-user-account-control-computed'))
            DelegateTo = @($x['msds-allowedtodelegateto'] | ForEach-Object { [string]$_ }); Sid = $sid; PwdLastSet = $pls; DnsHostName = [string](& $one 'dnshostname')
            Rbcd = (& $one 'msds-allowedtoactonbehalfofotheridentity') }
    }
    catch {
        $hr = 0; $e = $_.Exception
        while ($null -ne $e) { if ($e -is [System.Runtime.InteropServices.COMException]) { $hr = $e.ErrorCode }; $e = $e.InnerException }
        if ($hr -eq -2147016656) { return [pscustomobject]@{ Status = 'NotFound'; Error = 'There is no such object on the server.' } }
        if (Test-MspkiLdapReferralError $_) {
            # BUILD-4 B4-08: the object lives in another domain of the forest. The referral itself is never chased (it could name any
            # host); the object is read again from a domain controller of the forest (Configuration partition, rule 4) whose name is
            # in the domain that the DN names. Without one the referral stays the answer, in plain words.
            $dom = ConvertFrom-MspkiDistinguishedName -DistinguishedName $DistinguishedName
            $dc = @(Get-MspkiLeadDomainController | ForEach-Object { $_ } | Where-Object { $_ -and $dom -and ([string]$_).ToLowerInvariant().EndsWith('.' + $dom) -and $_ -ne $Server }) | Select-Object -First 1
            if ($dc -and -not $NoReferralRetry) { return (Read-MspkiDirectoryAccount -DistinguishedName $DistinguishedName -Server $dc -TimeoutSeconds $TimeoutSeconds -WithRbcd:$WithRbcd -NoReferralRetry) }
            return [pscustomobject]@{ Status = 'Error'; Error = ('the object is in the domain {0}, and the domain controller {1} referred the read there; no domain controller of {0} is known in this forest''s configuration to read it from.' -f $dom, $(if ($Server) { $Server } else { 'of this computer' })) }
        }
        return [pscustomobject]@{ Status = 'Error'; Error = (Get-MspkiErrorInfo $_).Message }
    }
}

function Read-MspkiTokenGroup {
    <#
    .SYNOPSIS
    The security groups of one account, nested ones included (constructed attribute tokenGroups, base read on the domain controller that
    holds the account): { Status (Found / Error); Sids; Error }. BUILD-4 E4 (C3-18).
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$DistinguishedName, [string]$Server = '', [int]$TimeoutSeconds = 10)
    try {
        $r = @(Get-MspkiLdapObject -Server $Server -BaseDN $DistinguishedName -Scope Base -Properties @('tokenGroups') -TimeoutSeconds $TimeoutSeconds)
        if ($r.Count -eq 0) { return [pscustomobject]@{ Status = 'Error'; Sids = @(); Error = 'No object returned.' } }
        $sids = New-Object System.Collections.ArrayList
        foreach ($b in @($r[0]['tokengroups'])) { if ($b -is [byte[]]) { try { [void]$sids.Add((New-Object System.Security.Principal.SecurityIdentifier($b, 0)).Value) } catch { } } }
        if ($sids.Count -eq 0) { return [pscustomobject]@{ Status = 'Error'; Sids = @(); Error = 'The domain controller returned no token groups (this account may not read them).' } }
        return [pscustomobject]@{ Status = 'Found'; Sids = @($sids); Error = '' }
    }
    catch { return [pscustomobject]@{ Status = 'Error'; Sids = @(); Error = (Get-MspkiErrorInfo $_).Message } }
}

function Test-MspkiCaReadRight {
    <#
    .SYNOPSIS
    Whether the CA security entries with the Read right (Get-MspkiCaReadEntry) give it to an account: { Granted; Via; Denied }.
    A Deny for any SID of the account wins. BUILD-4 E4 (C3-18).
    #>
    [CmdletBinding()]
    param([object[]]$Grants = @(), [string[]]$Sids = @())
    $deny = @($Grants | Where-Object { $_ -and $_.Type -eq 'Deny' -and $Sids -contains [string]$_.Sid } | ForEach-Object { [string]$_.Sid })
    $allow = @($Grants | Where-Object { $_ -and $_.Type -eq 'Allow' -and $Sids -contains [string]$_.Sid } | ForEach-Object { [string]$_.Sid })
    return [pscustomobject]@{ Granted = ($allow.Count -gt 0 -and $deny.Count -eq 0); Via = @($allow); Denied = @($deny) }
}

function Test-MspkiRbcdGrant {
    <#
    .SYNOPSIS
    True when a resource-based delegation descriptor (msDS-AllowedToActOnBehalfOfOtherIdentity) allows the given SID.
    #>
    [CmdletBinding()]
    param($Descriptor, [string]$Sid)
    if ($null -eq $Descriptor -or -not ($Descriptor -is [byte[]]) -or -not $Sid) { return $false }
    try {
        $sd = New-Object System.Security.AccessControl.RawSecurityDescriptor($Descriptor, 0)
        foreach ($ace in @($sd.DiscretionaryAcl)) { if ($ace.AceType -eq 'AccessAllowed' -and $ace.SecurityIdentifier.Value -eq $Sid) { return $true } }
    }
    catch { return $false }
    return $false
}

function Test-MspkiCesServiceAccount {
    <#
    .SYNOPSIS
    The service-account findings for every host named by a published CES address (BUILD-3 C3-05).
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Inventory, [int]$TimeoutSeconds = 5)
    $out = New-Object System.Collections.ArrayList
    $ctx = $Inventory.AdContext
    $server = $(if ($null -ne $ctx -and $ctx.DomainController) { [string]$ctx.DomainController } else { '' })
    $domainDN = $(if ($null -ne $ctx -and $ctx.DefaultNC) { [string]$ctx.DefaultNC } else { '' })
    $t = [Math]::Max(5, $TimeoutSeconds * 2)
    # host -> { Endpoints = @({ Auth; RenewalOnly; Url; CA }) ; CAs = @(CA objects) }
    $byHost = [ordered]@{}
    foreach ($ca in @($Inventory.EnterpriseCAs | Where-Object { $null -ne $_ })) {
        foreach ($e in @($ca.EnrollmentServers | Where-Object { $_ -and $_.Url })) {
            $n = ConvertTo-MspkiNormalizedUrl -Url ([string]$e.Url)
            if (-not $n.Valid -or -not $n.Host) { continue }
            $h = ([string]$n.Host).ToLowerInvariant()
            if (-not $byHost.Contains($h)) { $byHost[$h] = @{ Endpoints = (New-Object System.Collections.ArrayList); CAs = (New-Object System.Collections.ArrayList) } }
            [void]$byHost[$h].Endpoints.Add([pscustomobject]@{ Auth = (Get-MspkiEnrollmentAuthText -AuthName ([string]$e.AuthName)); RenewalOnly = ($e.RenewalOnly -eq $true); Url = [string]$e.Url; CA = [string]$ca.Name })
            if (@($byHost[$h].CAs | Where-Object { $_.Name -eq $ca.Name }).Count -eq 0) { [void]$byHost[$h].CAs.Add($ca) }
        }
    }
    foreach ($h in $byHost.Keys) {
        if (Test-MspkiCancelled) { break }
        # C3-12: a host that does not resolve is reported by its address finding (a retired host); its service account is not judged.
        $dns = Resolve-MspkiDnsName -HostName $h -TimeoutMs ([Math]::Max(1000, $TimeoutSeconds * 1000))
        if ($dns.Status -ne 'Pass') { continue }
        $eps = @($byHost[$h].Endpoints)
        $cas = @($byHost[$h].CAs)
        $caNames = (@($cas | ForEach-Object { $_.Name }) -join ', ')
        $epText = (@($eps | ForEach-Object { '{0}{1}' -f $_.Auth, $(if ($_.RenewalOnly) { ' (renewal only)' } else { '' }) }) -join ', ')
        $kerberos = @($eps | Where-Object { $_.Auth -eq 'Kerberos' }).Count -gt 0
        # FIX-6 (AUDIT-6B A6B-26): an endpoint with user name and password authentication needs no delegation (the CES signs in to the CA
        # with the user's own credentials; Microsoft Learn, Certificate Enrollment Web Service overview), nor does a renewal-only one.
        $needsDelegation = @($eps | Where-Object { -not $_.RenewalOnly -and $_.Auth -ne 'user name and password' }).Count -gt 0
        $needsTransition = @($eps | Where-Object { $_.Auth -eq 'client certificate' -and -not $_.RenewalOnly }).Count -gt 0
        $src = @('AD:EnrollmentServices:msPKI-Enrollment-Servers', 'AD:GC:servicePrincipalName', 'AD:Account:userAccountControl/msDS-AllowedToDelegateTo')
        $ev = New-Object System.Collections.ArrayList
        [void]$ev.Add(('CES addresses on {0} published by {1}: {2}' -f $h, $caNames, $epText))
        if (@($eps | Where-Object { $_.Auth -eq 'user name and password' }).Count -gt 0) { [void]$ev.Add('Endpoints with user name and password authentication need no delegation: the CES passes the user''s own credentials to the CA (Microsoft Learn, Certificate Enrollment Web Service overview).') }
        $mk = {
            param([string]$St, [string]$Code, [string]$Conf, [string]$Msg, [string]$Notes, [string]$Sev = '')
            $p = @{ Stage = 'Analysis'; Category = 'CES'; Role = 'CESEndpoint'; Target = $h; RelatedCA = $caNames; Status = $St; StatusCode = $Code; Confidence = $Conf
                Sources = $src; Scope = 'Local'; Layers = @{ DiscoveryStatus = 'Pass' }; Message = $Msg; Evidence = [string[]]@($ev); Notes = $Notes }
            if ($Sev) { $p.Severity = $Sev }
            New-MspkiFinding @p
        }
        $spns = @(('HTTP/{0}' -f $h), ('HOST/{0}' -f $h))
        $look = Find-MspkiServicePrincipalOwner -Spn $spns -Server $server -DomainDN $domainDN -TimeoutSeconds $t
        if ($look.Status -ne 'Found') {
            [void]$ev.Add(('Search for {0}: {1}' -f ($spns -join ', '), $look.Error))
            [void]$out.Add((& $mk 'Skipped' 'NOT_TESTED' 'Unknown' ('The account behind the CES on {0} ({1}) could not be looked up in Active Directory: {2}' -f $h, $caNames, $look.Error) 'Without the owner of the service name the tool cannot check the service account, its SPN or its delegation to the CA.'))
            continue
        }
        [void]$ev.Add(('Searched: {0} in {1}' -f ($spns -join ', '), $look.Scope))
        $httpOwners = @($look.Owners | Where-Object { @($_.Spns | Where-Object { $_ -ieq ('HTTP/{0}' -f $h) }).Count -gt 0 })
        $hostOwners = @($look.Owners | Where-Object { @($_.Spns | Where-Object { $_ -ieq ('HOST/{0}' -f $h) }).Count -gt 0 })
        foreach ($o in $httpOwners) { [void]$ev.Add(('HTTP/{0} is held by {1} ({2})' -f $h, $o.Sam, $o.DN)) }
        foreach ($o in $hostOwners) { [void]$ev.Add(('HOST/{0} is held by {1} ({2})' -f $h, $o.Sam, $o.DN)) }
        if ($httpOwners.Count -gt 1) {
            [void]$out.Add((& $mk 'Fail' 'CONFIG_MISMATCH' 'Confirmed' ('The service name HTTP/{0} of the CES for {1} is registered on {2} accounts ({3}): a duplicate SPN. Domain controllers cannot issue a Kerberos ticket for it, so Kerberos sign-in to this CES fails.' -f $h, $caNames, $httpOwners.Count, (@($httpOwners | ForEach-Object { $_.Sam }) -join ', ')) 'A service principal name must belong to exactly one account in the forest. With two owners the KDC refuses the ticket (KDC_ERR_PRINCIPAL_NOT_UNIQUE); clients then fall back to NTLM where it is allowed, or fail.' 'High'))
            continue
        }
        $owner = $null; $via = ''
        if ($httpOwners.Count -eq 1) { $owner = $httpOwners[0]; $via = 'HTTP/{0}' -f $h }
        elseif ($hostOwners.Count -ge 1) { $owner = $hostOwners[0]; $via = 'HOST/{0} (the computer itself: its application pools run as the built-in identity)' -f $h }
        if ($null -eq $owner) {
            $st = $(if ($kerberos) { 'Warning' } else { 'Information' })
            $msg = 'No account in Active Directory holds the service name HTTP/{0} (nor HOST/{0}) of the CES for {1}.' -f $h, $caNames
            if ($kerberos) { $msg += ' Kerberos sign-in to its Kerberos endpoint cannot work: clients fail or fall back to NTLM where it is allowed.' }
            else { $msg += ' No Kerberos endpoint is published there; the account that runs the service (and its delegation to the CA) cannot be identified from here.' }
            $nf = & $mk $st 'NOT_CONFIGURED' 'Confirmed' $msg 'Clients ask the domain controller for a ticket to HTTP/<host name in the address>. An alias (a name that is not a computer) has no HOST/ name of its own, so the account that runs the application pools needs that SPN.' $(if ($kerberos) { 'Medium' } else { '' })
            # FIX-6 (RP-29, D23): a forest-wide search found no holder while a Kerberos endpoint is published: the missing SPN is confirmed.
            if ($kerberos -and [string]$look.Scope -eq 'the forest (global catalog)') { Add-MspkiConfirmedCause -Finding $nf -Cause 'ces-spn-missing' -Evidence ('The global catalog was searched in this run and no account in the forest holds HTTP/{0} or HOST/{0}, while a CES address on {0} offers Kerberos sign-in.' -f $h) }
            [void]$out.Add($nf)
            continue
        }
        $acct = Read-MspkiDirectoryAccount -DistinguishedName $owner.DN -Server $server -TimeoutSeconds $t
        if ($acct.Status -ne 'Found') {
            [void]$ev.Add(('Read {0}: {1}' -f $owner.DN, $acct.Error))
            [void]$out.Add((& $mk 'Skipped' 'NOT_TESTED' 'Unknown' ('The account {0} that holds {1} (the CES for {2}) could not be read: {3}' -f $owner.Sam, $via, $caNames, $acct.Error) 'Its state and its delegation to the CA were not checked.'))
            continue
        }
        if ($acct.ReadFrom -and $acct.ReadFrom -ne $server) { [void]$ev.Add(('Read {0} from {1}, a domain controller of its own domain (the selected domain controller referred the read there)' -f $owner.DN, $acct.ReadFrom)) }
        $kind = $(if ($acct.Classes -contains 'msDS-GroupManagedServiceAccount') { 'group managed service account' } elseif ($acct.Classes -contains 'computer') { 'computer account' } else { 'user account' })
        [void]$ev.Add(('Account {0}: {1}; userAccountControl 0x{2:X}; password last set {3}' -f $acct.Sam, $kind, $acct.Uac, $(if ($acct.PwdLastSet) { $acct.PwdLastSet } else { 'not read' })))
        [void]$ev.Add(('Constrained delegation (msDS-AllowedToDelegateTo): {0}' -f $(if (@($acct.DelegateTo).Count) { @($acct.DelegateTo) -join ', ' } else { 'none' })))
        $disabled = (($acct.Uac -band 0x2) -ne 0)
        $locked = (($acct.UacComputed -band 0x10) -ne 0)
        if ($disabled -or $locked) {
            $why = $(if ($disabled) { 'disabled' } else { 'locked out' })
            # FIX-6 (AUDIT-6B A6B-32): the account's role is inferred from a service name, so this is a Warning, not a Fail.
            [void]$out.Add((& $mk 'Warning' 'SERVICE_FAILING' 'Inferred' ('The account {0} that holds {1} for the CES of {2} is {3}: application pools that run as it cannot start, and Kerberos tickets for it are refused, so the CES (and a policy service under the same account) stops working.' -f $acct.Sam, $via, $caNames, $why) ('That this account runs the application pools is inferred from the SPN it holds (Kerberos only works when it does). ' + 'A disabled or locked-out pool identity shows as HTTP 503 at the service addresses.') 'High'))
            continue
        }
        $risks = New-Object System.Collections.ArrayList
        if (($acct.Uac -band 0x80000) -ne 0) { [void]$risks.Add('unconstrained') }
        $problems = New-Object System.Collections.ArrayList
        $good = New-Object System.Collections.ArrayList
        foreach ($ca in $cas) {
            $caHost = ([string]$ca.DnsHostName).ToLowerInvariant()
            if (-not $caHost) { [void]$problems.Add(('the host of {0} is not known, so delegation to it cannot be checked' -f $ca.Name)); continue }
            if ($caHost -eq $h -or (($acct.Classes -contains 'computer') -and $acct.DnsHostName -and $acct.DnsHostName.ToLowerInvariant() -eq $caHost)) { [void]$good.Add(('{0}: the CES runs on the CA host itself, no delegation needed' -f $ca.Name)); continue }
            if (-not $needsDelegation) { [void]$good.Add(('{0}: only renewal-only or user-name-and-password endpoints, which need no delegation' -f $ca.Name)); continue }
            $short = ($caHost -split '\.')[0]
            $has = { param($svc) @($acct.DelegateTo | Where-Object { $_ -ieq ('{0}/{1}' -f $svc, $caHost) -or $_ -ieq ('{0}/{1}' -f $svc, $short) }).Count -gt 0 }
            $hostOk = & $has 'HOST'; $rpcOk = & $has 'rpcss'
            if ($risks -contains 'unconstrained') { [void]$good.Add(('{0}: allowed through unconstrained delegation' -f $ca.Name)); continue }
            if ($hostOk -and $rpcOk) {
                $trans = (($acct.Uac -band 0x1000000) -ne 0)
                if ($needsTransition -and -not $trans) { [void]$problems.Add(('{0}: constrained delegation to HOST and rpcss of {1} is set, but "use any authentication protocol" is not, which the client-certificate endpoint needs' -f $ca.Name, $caHost)) }
                else { [void]$good.Add(('{0}: constrained delegation to HOST and rpcss of {1}{2}' -f $ca.Name, $caHost, $(if ($trans) { ', any authentication protocol' } else { ', Kerberos only' }))) }
                continue
            }
            # Resource-based constrained delegation on the CA computer is the other documented way.
            $caComp = $null
            $cs = @(Find-MspkiServicePrincipalOwner -Spn @(('HOST/{0}' -f $caHost)) -Server $server -DomainDN $domainDN -TimeoutSeconds $t)
            if ($cs.Count -and $cs[0].Status -eq 'Found' -and @($cs[0].Owners).Count -eq 1) { $caComp = Read-MspkiDirectoryAccount -DistinguishedName $cs[0].Owners[0].DN -Server $server -TimeoutSeconds $t -WithRbcd }
            if ($null -ne $caComp -and $caComp.Status -eq 'Found' -and (Test-MspkiRbcdGrant -Descriptor $caComp.Rbcd -Sid $acct.Sid)) { [void]$good.Add(('{0}: resource-based delegation on the computer {1} allows {2}' -f $ca.Name, $caHost, $acct.Sam)); continue }
            $missing = @(); if (-not $hostOk) { $missing += 'HOST' }; if (-not $rpcOk) { $missing += 'rpcss' }
            [void]$problems.Add(('{0}: no delegation to {1} of {2} (and no resource-based delegation on that computer could be read)' -f $ca.Name, ($missing -join ' and '), $caHost))
        }
        foreach ($g in $good) { [void]$ev.Add(('Delegation: {0}' -f $g)) }
        foreach ($p in $problems) { [void]$ev.Add(('Delegation: {0}' -f $p)) }
        # BUILD-4 E4 (C3-18): a renewal-only CES reads the CA's configuration as its own account, so that account needs the CA's Read
        # right. The CA security comes from the CA-side settings (an administrator-only read, D11/D19): without it, only a note.
        $noRead = New-Object System.Collections.ArrayList
        $roCas = @($eps | Where-Object { $_.RenewalOnly } | ForEach-Object { [string]$_.CA } | Sort-Object -Unique)
        if ($roCas.Count -gt 0) {
            $settings = @(); if ($null -ne $Inventory.PSObject.Properties['CaSettings']) { $settings = @($Inventory.CaSettings) }
            $tok = $null
            foreach ($cn in $roCas) {
                $s = @($settings | Where-Object { $null -ne $_ -and [string]$_.CA -eq $cn }) | Select-Object -First 1
                if ($null -eq $s -or [string]$s.Outcome -ne 'Read' -or $null -eq $s.PSObject.Properties['ReadGrants'] -or $null -eq $s.ReadGrants) {
                    $cnHost = [string](@(@($Inventory.EnterpriseCAs) | Where-Object { $null -ne $_ -and [string]$_.Name -eq $cn }) | Select-Object -First 1 | ForEach-Object { $_.DnsHostName })
                    [void]$ev.Add(('Read on {0}: not checked (the CA security is read with the CA-side settings, which need {1})' -f $cn, (Get-MspkiRightPhrase -Kind LocalAdmin -Name $cnHost -Role ('the CA host of ' + $cn)))); continue
                }
                if ($null -eq $tok) {
                    $tokServer = $server; if ($acct.ReadFrom) { $tokServer = [string]$acct.ReadFrom }
                    $tok = Read-MspkiTokenGroup -DistinguishedName $owner.DN -Server $tokServer -TimeoutSeconds $t
                    if ($tok.Status -ne 'Found') { [void]$ev.Add(('Groups of {0} (tokenGroups): not read ({1}); only the account itself, Everyone and Authenticated Users were compared' -f $acct.Sam, $tok.Error)) }
                }
                $r = Test-MspkiCaReadRight -Grants @($s.ReadGrants) -Sids (@($acct.Sid, 'S-1-1-0', 'S-1-5-11') + @($tok.Sids))
                if ($r.Granted) { [void]$ev.Add(('Read on {0}: granted through {1}' -f $cn, (@($r.Via) -join ', '))) }
                else {
                    $why = $(if (@($r.Denied).Count) { 'denied through ' + (@($r.Denied) -join ', ') } else { 'no entry of the CA security gives it to the account or a group in its token' })
                    [void]$ev.Add(('Read on {0}: missing ({1}); entries with Read: {2}' -f $cn, $why, $(if (@($s.ReadGrants).Count) { (@($s.ReadGrants | ForEach-Object { '{0} {1}' -f $_.Type, $_.Sid }) -join ', ') } else { 'none' })))
                    [void]$noRead.Add(('{0} ({1})' -f $cn, $why))
                }
            }
        }
        if ($noRead.Count -gt 0) {
            [void]$out.Add((& $mk 'Warning' 'NOT_CONFIGURED' 'Inferred' ('The account {0} that runs the renewal-only CES on {1} has no Read right on {2}: the CES reads the CA''s configuration as this account, so it cannot serve key-based renewals for that CA.' -f $acct.Sam, $h, ($noRead -join '; ')) 'Seen in the lab (BUILD-3 B8 and D12): without Read the CES logs an error that it cannot read the CA configuration and every renewal through it fails. After the right is given, the CES keeps what it read until its application pool is recycled. That this account runs the service is inferred from the SPN it holds.' 'Medium'))
        }
        if ($risks -contains 'unconstrained') {
            [void]$out.Add((& $mk 'Warning' 'CONFIG_RISK' 'Confirmed' ('The account {0} that runs the CES for {1} is trusted for unconstrained delegation: anyone who controls it can act as any user who signs in to it, anywhere in the forest.' -f $acct.Sam, $caNames) 'Microsoft documents constrained delegation to HOST and rpcss of the CA host for CES. Unconstrained delegation works too, but turns a web-facing service account into a forest-wide impersonation risk.' 'High'))
        }
        if ($problems.Count -gt 0) {
            [void]$out.Add((& $mk 'Warning' 'NOT_CONFIGURED' 'Inferred' ('The account {0} that runs the CES on {1} may not act for clients at the CA: {2}. Requests through this CES then fail at the CA with "access denied", although its addresses answer.' -f $acct.Sam, $h, ($problems -join '; ')) 'CES passes each request to the CA as the client, so its account needs constrained delegation to HOST and rpcss of the CA host (Microsoft: "Kerberos only" for Windows sign-in, "any authentication protocol" for client certificates), unless the CES runs on the CA host or only accepts key-based renewals. That this account runs the service is inferred from the SPN it holds.' 'Medium'))
        }
        elseif ($risks.Count -eq 0) {
            [void]$out.Add((& $mk 'Pass' 'OK' 'Inferred' ('The CES on {0} ({1}) runs as {2} ({3}, holds {4}), which is enabled and may act for clients at the CA: {5}.' -f $h, $epText, $acct.Sam, $kind, $via, ($good -join '; ')) 'That this account runs the application pools is inferred from the SPN it holds. Whether an enrolment really succeeds is proven only by an enrolment; the tool never signs in to an enrollment service.'))
        }
    }
    return $out.ToArray()
}
