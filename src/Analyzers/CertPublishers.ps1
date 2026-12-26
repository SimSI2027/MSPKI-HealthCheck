# BUILD-4 E4 (B4-12): every Enterprise CA should be a member of the Cert Publishers group of every domain of the forest whose users and
# computers it issues certificates to. The group (a domain local group, relative ID 517) holds the write right on the userCertificate
# attribute of that domain's users and computers; setup adds the CA only to the group of its own domain. Read-only: base reads of each
# domain object and its group on a domain controller of that domain (the selected one, or a domain controller of the forest from the
# Configuration partition, rule 4), and one global catalog search for each CA's computer account. A normal user can read all of it.
# Source (paraphrased): Microsoft Learn "Certification Authority configuration to publish certificates in Active Directory of a trusted
# domain" (knowledge source S38).

function ConvertTo-MspkiLdapBinaryFilter {
    <#
    .SYNOPSIS
    The LDAP filter form of a binary value (each byte as \xx), for example an objectSid.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][byte[]]$Bytes)
    return (-join @($Bytes | ForEach-Object { '\{0:x2}' -f $_ }))
}

function Read-MspkiCertPublishersGroup {
    <#
    .SYNOPSIS
    The Cert Publishers group of one domain (found by its relative ID 517, so the name may be localised): { Domain; Status (Found /
    NotFound / Error); GroupDN; Name; Members (DNs, direct members only); Error }.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$Domain, [string]$Server = '', [int]$TimeoutSeconds = 10)
    $dn = 'DC=' + (($Domain.Trim('.') -split '\.') -join ',DC=')
    try {
        $d = @(Get-MspkiLdapObject -Server $Server -BaseDN $dn -Scope Base -Properties @('objectSid') -TimeoutSeconds $TimeoutSeconds)
        # Not $(if ...): a subexpression would unroll the byte array into separate bytes.
        $sb = $null; if ($d.Count) { $sb = @($d[0]['objectsid'])[0] }
        if ($sb -isnot [byte[]]) { return [pscustomobject]@{ Domain = $Domain; Status = 'Error'; GroupDN = ''; Name = ''; Members = @(); Error = 'The domain object returned no SID.' } }
        $sid = New-Object System.Security.Principal.SecurityIdentifier(('{0}-517' -f (New-Object System.Security.Principal.SecurityIdentifier($sb, 0)).Value))
        $bytes = New-Object byte[] $sid.BinaryLength; $sid.GetBinaryForm($bytes, 0)
        $g = @(Get-MspkiLdapObject -Server $Server -BaseDN $dn -Scope Subtree -Filter ('(objectSid={0})' -f (ConvertTo-MspkiLdapBinaryFilter -Bytes $bytes)) -Properties @('distinguishedName', 'sAMAccountName', 'member') -TimeoutSeconds $TimeoutSeconds)
        if ($g.Count -eq 0) { return [pscustomobject]@{ Domain = $Domain; Status = 'NotFound'; GroupDN = ''; Name = ''; Members = @(); Error = 'No group with the relative ID 517 was found.' } }
        # A group inside this group can hold the CA (members of other domains are not seen here): asked once, so "not a member" is a fact.
        $gdn = [string]@($g[0]['distinguishedname'])[0]; $nested = -1
        try { $nested = @(Get-MspkiLdapObject -Server $Server -BaseDN $dn -Scope Subtree -Filter ('(&(objectCategory=group)(memberOf={0}))' -f (ConvertTo-MspkiLdapFilterValue $gdn)) -Properties @('distinguishedName') -TimeoutSeconds $TimeoutSeconds).Count } catch [System.OperationCanceledException] { throw } catch { $nested = -1 }
        return [pscustomobject]@{ Domain = $Domain; Status = 'Found'; NestedGroups = $nested; DomainDN = $dn; GroupDN = $gdn; Name = [string]@($g[0]['samaccountname'])[0]
            Members = @($g[0]['member'] | ForEach-Object { [string]$_ }); Error = ''; Sid = $sid.Value }
    }
    catch [System.OperationCanceledException] { throw }
    catch { return [pscustomobject]@{ Domain = $Domain; Status = 'Error'; GroupDN = ''; Name = ''; Members = @(); Error = (Get-MspkiErrorInfo $_).Message } }
}

function Test-MspkiCertPublishersMembership {
    <#
    .SYNOPSIS
    Pure: for each Enterprise CA ({ Name; Host; ComputerDN; Error }) and each domain's Cert Publishers group (Read-MspkiCertPublishersGroup
    results), a Warning per domain whose group does not hold the CA's computer account, a Pass when every group read holds it, and a
    Skipped NOT_TESTED where the CA's account or a group could not be read.
    #>
    [CmdletBinding()]
    param([AllowEmptyCollection()][object[]]$CAs = @(), [AllowEmptyCollection()][object[]]$Groups = @())
    $out = New-Object System.Collections.ArrayList
    $src = @('AD:EnrollmentServices', 'AD:GC:computer', 'AD:Domain:CertPublishers')
    foreach ($ca in @($CAs | Where-Object { $null -ne $_ })) {
        $common = @{ Stage = 'Analysis'; Category = 'CA'; Role = 'IssuingCA'; Target = [string]$ca.Name; Endpoint = [string]$ca.Host; RelatedCA = [string]$ca.Name; Scope = 'Local'; Sources = $src; Layers = @{ DiscoveryStatus = 'Pass' } }
        if (-not $ca.ComputerDN) {
            [void]$out.Add((New-MspkiFinding @common -Status 'Skipped' -StatusCode 'NOT_TESTED' -Confidence 'Unknown' -Rule 'cert-publishers-not-checked' `
                -Message ('Whether {0} is a member of the Cert Publishers group of each domain was not checked: its computer account ({1}) was not found: {2}' -f $ca.Name, $ca.Host, $(if ($ca.Error) { $ca.Error } else { 'no computer with that host name in the global catalog' })) `
                -Evidence @(('CA host: {0}' -f $ca.Host))))
            continue
        }
        $ok = New-Object System.Collections.ArrayList; $missing = New-Object System.Collections.ArrayList; $unread = New-Object System.Collections.ArrayList
        foreach ($g in @($Groups | Where-Object { $null -ne $_ })) {
            if ($g.Status -ne 'Found') { [void]$unread.Add(('{0}: {1}' -f $g.Domain, $g.Error)); continue }
            $isMember = @($g.Members | Where-Object { $_ -ieq [string]$ca.ComputerDN }).Count -gt 0
            # FIX-6 (AUDIT-6B A6B-32): a member through a nested group counts (the CA computer's token groups, when they were read).
            if (-not $isMember -and $null -ne $ca.PSObject.Properties['TokenSids'] -and $null -ne $g.PSObject.Properties['Sid'] -and @($ca.TokenSids) -contains [string]$g.Sid) { $isMember = $true }
            if ($isMember) { [void]$ok.Add($g) } else { [void]$missing.Add($g) }
        }
        $ownDomain = ConvertFrom-MspkiDistinguishedName -DistinguishedName ([string]$ca.ComputerDN)
        $toDs = @($ca.PublishToDs | Where-Object { $_ })
        foreach ($g in $missing) {
            # The group matters when the CA stores certificates in the directory: templates with the "publish to Active Directory"
            # enrolment flag (CT_FLAG_PUBLISH_TO_DS, 0x8). Its own domain's group is set by setup, so a CA missing there is always wrong.
            $own = ($ownDomain -and [string]$g.Domain -ieq $ownDomain)
            $msg = ('{0} is not a member of the Cert Publishers group of {1}: it cannot publish the certificates it issues to the user and computer objects of {1}.' -f $ca.Name, $g.Domain)
            # FIX-6 (A6B-32): "not a member" of its own domain's group is Confirmed only when the CA computer's token groups (nested
            # groups of its own domain included) were read; with direct members alone it is Inferred, and no cause is stamped.
            $tokRead = ($null -ne $ca.PSObject.Properties['TokenSids'] -and @($ca.TokenSids).Count -gt 0)
            if ($own) { $st = 'Warning'; $conf = $(if ($tokRead) { 'Confirmed' } else { 'Inferred' }); $msg += ' It is the CA''s own domain, where setup adds it.' }
            # FIX-12 (VERIFY-2 V2-05): the membership of another domain's group is read the same way whether or not the CA publishes templates
            # that store certificates in AD (its direct members and the CA's account), so both findings are Confirmed on that read and carry
            # the cause. Whether users or computers of that domain enrol on such templates is not known from here: the message states the
            # loss only as a condition, and the evidence says so.
            elseif ($toDs.Count -gt 0) { $st = 'Warning'; $conf = 'Confirmed'; $msg += (' It publishes {0} template(s) that store certificates in AD ({1}); users or computers of {2} that enrol on them get no directory copy.' -f $toDs.Count, ($toDs -join ', '), $g.Domain) }
            else { $st = 'Information'; $conf = 'Confirmed'; $msg += ' None of its published templates stores certificates in AD today, so nothing is lost yet; add it before such a template is published.' }
            # Can one of the direct members be a group that holds the CA? No, when every member is the computer account of a known CA, or the
            # domain says that no group is a member and no member comes from another domain.
            $others = @($g.Members | Where-Object { $x = [string]$_; $x -and @($CAs | Where-Object { $null -ne $_ -and [string]$_.ComputerDN -ieq $x }).Count -eq 0 })
            $nestOut = ($others.Count -eq 0 -or ($null -ne $g.PSObject.Properties['NestedGroups'] -and [int]$g.NestedGroups -eq 0 -and @($others | Where-Object { -not ([string]$_).EndsWith(',' + [string]$g.DomainDN, [System.StringComparison]::OrdinalIgnoreCase) }).Count -eq 0))
            $cpFinding = (New-MspkiFinding @common -Status $st -StatusCode 'CONFIG_MISMATCH' -Confidence $conf -Severity $(if ($st -eq 'Warning') { 'Medium' } else { 'Low' }) `
                -Message $msg `
                -Evidence @(@(('CA computer account: {0} (host {1}; its domain {2})' -f $ca.ComputerDN, $ca.Host, $ownDomain), ('Group: {0} ({1}), {2} direct member(s); the CA is not one of them' -f $g.GroupDN, $g.Name, @($g.Members).Count),
                    ('Published templates that store certificates in AD (enrolment flag 0x8): {0}' -f $(if ($toDs.Count) { $toDs -join ', ' } else { 'none' })),
                    $(if (-not $own -and $toDs.Count -gt 0) { 'Whether users or computers of {0} enrol on these templates is not known from here; the membership itself was read in this run.' -f $g.Domain } else { '' }),
                    $(if ($own -and $tokRead) { 'The CA computer''s token groups (its groups of its own domain, nested ones included) were read in this run: none of them is this group.' } elseif ($nestOut) { 'Nested membership ruled out: none of the direct members is a group.' } else { 'A direct member may be a group that holds the CA: only direct membership was read, so this is not ruled out.' }),
                    ('Domain: {0}' -f $g.Domain)) | Where-Object { $_ }) `
                -Notes 'Certificates are still issued; only their copy in the directory (userCertificate) is missing, so features that look certificates up in AD (for example EFS recovery agents, S/MIME address books, credential roaming) do not see them.')
            # FINISH-1 (D23): confirmed here and only here: the group of that domain was read (Status Found, its direct members listed)
            # and the CA's computer account, also read, is not one of them. Its own domain without the token groups is Inferred (A6B-32):
            # Add-MspkiConfirmedCause stamps nothing on it (AUDIT-6A A6A-17).
            if ($nestOut -or ($own -and $tokRead)) { Add-MspkiConfirmedCause -Finding $cpFinding -Cause 'ca-not-in-cert-publishers' -Evidence ('The direct members of the Cert Publishers group of {0} ({1}) and the computer account of {2} were read in this run: the account is not among the {3} direct member(s), and not in a group among them.' -f $g.Domain, $g.GroupDN, $ca.Name, @($g.Members).Count) }
            [void]$out.Add($cpFinding)
        }
        foreach ($u in $unread) {
            # Not read because of -SkipNetwork is the user's own choice, not a check that could not be completed (ExitCode.ps1).
            [void]$out.Add((New-MspkiFinding @common -Status 'Skipped' -StatusCode $(if ($u -like '*-SkipNetwork*') { 'NOT_APPLICABLE' } else { 'NOT_TESTED' }) -Confidence 'Unknown' -Rule 'cert-publishers-not-checked' `
                -Message ('Whether {0} is a member of the Cert Publishers group of {1} was not checked: {2}' -f $ca.Name, ($u -split ':', 2)[0], ($u -split ':', 2)[1].Trim()) `
                -Evidence @(('CA computer account: {0}' -f $ca.ComputerDN))))
        }
        if ($missing.Count -eq 0 -and $ok.Count -gt 0) {
            [void]$out.Add((New-MspkiFinding @common -Status 'Pass' -StatusCode 'OK' -Confidence 'Confirmed' `
                -Message ('{0} is a member of the Cert Publishers group of {1} domain(s) of the forest ({2}).' -f $ca.Name, $ok.Count, ((@($ok) | ForEach-Object { $_.Domain }) -join ', ')) `
                -Evidence (@(('CA computer account: {0}' -f $ca.ComputerDN)) + @($ok | ForEach-Object { 'Member of {0}' -f $_.GroupDN }))))
        }
    }
    return , $out.ToArray()
}

function Invoke-MspkiCertPublishersReview {
    <#
    .SYNOPSIS
    Reads each domain's Cert Publishers group and each Enterprise CA's computer account, then runs Test-MspkiCertPublishersMembership.
    With -SkipNetwork only the domain of the selected domain controller is read; other domains are reported as not checked.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Inventory, [switch]$SkipNetwork, [int]$TimeoutSeconds = 5)
    $ctx = $Inventory.AdContext
    if ($null -eq $ctx) { return @() }
    $cas = @($Inventory.EnterpriseCAs | Where-Object { $null -ne $_ -and $_.DnsHostName })
    if ($cas.Count -eq 0) { return @() }
    $t = [Math]::Max(5, $TimeoutSeconds * 2)
    $server = [string]$ctx.DomainController
    $own = ([string]$ctx.Domain).ToLowerInvariant()
    $dcs = @(Get-MspkiLeadDomainController | ForEach-Object { $_ } | Where-Object { $_ })
    $groups = New-Object System.Collections.ArrayList
    foreach ($dom in @($ctx.ForestDomains | Where-Object { $_ } | ForEach-Object { ([string]$_).ToLowerInvariant() } | Sort-Object -Unique)) {
        if (Test-MspkiCancelled) { break }
        if ($dom -eq $own) { [void]$groups.Add((Read-MspkiCertPublishersGroup -Domain $dom -Server $server -TimeoutSeconds $t)); continue }
        if ($SkipNetwork) { [void]$groups.Add([pscustomobject]@{ Domain = $dom; Status = 'Error'; GroupDN = ''; Name = ''; Members = @(); Error = 'the run was made with -SkipNetwork, which contacts no domain controller but the selected one' }); continue }
        $dc = @($dcs | Where-Object { ([string]$_).ToLowerInvariant().EndsWith('.' + $dom) }) | Select-Object -First 1
        if (-not $dc) { [void]$groups.Add([pscustomobject]@{ Domain = $dom; Status = 'Error'; GroupDN = ''; Name = ''; Members = @(); Error = ('no domain controller of {0} is known in this forest''s configuration' -f $dom) }); continue }
        [void]$groups.Add((Read-MspkiCertPublishersGroup -Domain $dom -Server $dc -TimeoutSeconds $t))
    }
    $caList = New-Object System.Collections.ArrayList
    foreach ($ca in $cas) {
        $dn = ''; $err = ''
        try {
            $r = @(Get-MspkiLdapObject -Server $server -BaseDN '' -GlobalCatalog -Scope Subtree -Filter ('(&(objectCategory=computer)(dNSHostName={0}))' -f (ConvertTo-MspkiLdapFilterValue -Value ([string]$ca.DnsHostName))) -Properties @('distinguishedName') -TimeoutSeconds $t)
            if ($r.Count -eq 1) { $dn = [string]@($r[0]['distinguishedname'])[0] } elseif ($r.Count -gt 1) { $err = ('{0} computer accounts carry that host name' -f $r.Count) }
        }
        catch [System.OperationCanceledException] { throw }
        catch { $err = (Get-MspkiErrorInfo $_).Message }
        $mine = @($ca.Templates | ForEach-Object { [string]$_ })
        # The CA certificate templates (CA, SubCA, CrossCA, CAExchange) publish to the Configuration partition, not to users or computers.
        $toDs = @($Inventory.Templates | Where-Object { $null -ne $_ -and $mine -contains [string]$_.Name -and (([int64](0 + $_.EnrollmentFlag)) -band 0x8) -and @('CA', 'SubCA', 'CrossCA', 'CAExchange') -notcontains [string]$_.Name } | ForEach-Object { [string]$_.Name } | Sort-Object -Unique)
        # FIX-6 (A6B-32): the CA computer's token groups (nested membership in its own domain), read where the account lives.
        $tok = @()
        if ($dn -and -not $SkipNetwork) { $tg = Read-MspkiTokenGroup -DistinguishedName $dn -TimeoutSeconds $t; if ($tg.Status -eq 'Found') { $tok = @($tg.Sids) } }
        [void]$caList.Add([pscustomobject]@{ Name = [string]$ca.Name; Host = [string]$ca.DnsHostName; ComputerDN = $dn; Error = $err; PublishToDs = $toDs; TokenSids = $tok })
    }
    return (Test-MspkiCertPublishersMembership -CAs @($caList) -Groups @($groups))
}
