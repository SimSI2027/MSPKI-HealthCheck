# AD PKI container objects (REQUIREMENTS 5.4, second half): template objects against the lists of published
# templates, the KRA container and OID group links. Review only; nothing here recommends deleting an object.
# Pure functions over the inventory.

function Get-MspkiPublishedTemplateMap {
    <#
    .SYNOPSIS
    Maps each published template name (lower case) to the CAs that publish it and where that was seen
    (AD = certificateTemplates on the Enrollment Services object, CA = the CA's own list).
    #>
    [CmdletBinding()]
    param([AllowNull()]$Inventory)
    $map = @{}
    if ($null -eq $Inventory) { return $map }
    foreach ($ca in @($Inventory.EnterpriseCAs)) {
        $seen = @{}
        foreach ($n in @($ca.Templates | Where-Object { $_ })) { $seen[([string]$n).ToLowerInvariant()] = @{ Name = [string]$n; AD = $true; CA = $false } }
        if ($null -ne $ca.Properties) {
            foreach ($t in @($ca.Properties.Templates | Where-Object { $_ -and $_.Name })) {
                $k = ([string]$t.Name).ToLowerInvariant()
                if ($seen.ContainsKey($k)) { $seen[$k].CA = $true } else { $seen[$k] = @{ Name = [string]$t.Name; AD = $false; CA = $true } }
            }
        }
        foreach ($k in $seen.Keys) {
            if (-not $map.ContainsKey($k)) { $map[$k] = @{ Name = $seen[$k].Name; Cas = (New-Object System.Collections.ArrayList); AD = $false; CA = $false } }
            [void]$map[$k].Cas.Add([string]$ca.Name)
            if ($seen[$k].AD) { $map[$k].AD = $true }
            if ($seen[$k].CA) { $map[$k].CA = $true }
        }
    }
    return $map
}

function Find-MspkiTemplateElsewhere {
    <#
    .SYNOPSIS
    Asks up to two other domain controllers of this forest whether they hold a template object of these names. A template that was just made
    and has not been replicated yet looks like a deleted one on a single domain controller. Read-only, one search each.

    .OUTPUTS
    { State ('Found', 'Absent', 'OnlyOne' = the forest has no other domain controller, 'Unknown' = nobody could be asked); Asked; Found (names) }
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string[]]$Names, [Parameter(Mandatory = $true)]$Inventory, [int]$TimeoutSeconds = 10)
    $out = [pscustomobject]@{ State = 'Unknown'; Asked = @(); Found = @() }
    $ctx = $null; if ($null -ne $Inventory.PSObject.Properties['AdContext']) { $ctx = $Inventory.AdContext }
    $all = @(Get-MspkiLeadDomainController | ForEach-Object { $_ } | Where-Object { $_ } | ForEach-Object { ConvertTo-MspkiHostName ([string]$_) } | Select-Object -Unique)
    if ($null -eq $ctx -or $null -eq $ctx.PSObject.Properties['ConfigNC'] -or -not [string]$ctx.ConfigNC -or $all.Count -eq 0) { return $out }
    $used = ConvertTo-MspkiHostName ([string]$ctx.DomainController)
    $others = @($all | Where-Object { $_ -ne $used })
    if ($others.Count -eq 0) { $out.State = 'OnlyOne'; return $out }
    $filter = '(|{0})' -f (-join @($Names | ForEach-Object { '(cn={0})' -f (ConvertTo-MspkiLdapFilterValue $_) }))
    foreach ($dc in @($others | Select-Object -First 2)) {
        try {
            $hit = @(Get-MspkiLdapObject -Server $dc -BaseDN ('CN=Certificate Templates,CN=Public Key Services,CN=Services,{0}' -f [string]$ctx.ConfigNC) -Scope OneLevel -Filter $filter -Properties @('cn') -TimeoutSeconds $TimeoutSeconds)
            $out.Asked = @($out.Asked) + $dc
            foreach ($h in $hit) { $cn = [string]@($h['cn'])[0]; if ($cn -and @($out.Found) -notcontains $cn) { $out.Found = @($out.Found) + $cn } }
        }
        catch [System.OperationCanceledException] { throw }
        catch { Write-MspkiLog -Level Warning -Message ('Templates on another domain controller not read: {0}' -f $_.Exception.Message) }
    }
    if (@($out.Found).Count -gt 0) { $out.State = 'Found' } elseif (@($out.Asked).Count -gt 0) { $out.State = 'Absent' }
    return $out
}

function Test-MspkiAdContainerObject {
    <#
    .SYNOPSIS
    Reviews the template, KRA and OID containers against what the CAs publish and report.

    .DESCRIPTION
    (1) A template name published by a CA that has no template object. (2) Template objects that no CA publishes
    (one summary, information only: most forests keep unpublished default templates). (3) KRA certificates that
    are missing or expired, and CAs that report fewer usable KRA certificates than configured. (4) OID objects
    whose msDS-OIDToGroupLink does not resolve to a group. A failed read is never reported as "missing".
    #>
    [CmdletBinding()]
    param([AllowNull()]$Inventory, [DateTime]$Now = (Get-MspkiUtcNow))
    $findings = New-Object System.Collections.ArrayList
    if ($null -eq $Inventory) { return , $findings.ToArray() }
    $common = @{ Stage = 'Analysis'; Scope = 'Local' }

    # (1) and (2): templates
    if ($Inventory.TemplatesRead -eq $true) {
        $objects = @{}
        foreach ($t in @($Inventory.Templates)) { $objects[([string]$t.Name).ToLowerInvariant()] = $t }
        $published = Get-MspkiPublishedTemplateMap -Inventory $Inventory
        foreach ($ca in @($Inventory.EnterpriseCAs)) {
            $missing = @()
            foreach ($k in ($published.Keys | Sort-Object)) {
                if (@($published[$k].Cas) -contains $ca.Name -and -not $objects.ContainsKey($k)) { $missing += $published[$k] }
            }
            if ($missing.Count -gt 0) {
                $ev = @($missing | ForEach-Object {
                    $where = @(); if ($_.AD) { $where += 'AD (Enrollment Services)' }; if ($_.CA) { $where += 'CA (GetCAProperty)' }
                    'Published template with no template object: {0} (listed by {1})' -f $_.Name, ($where -join ' and ') })
                $ev += ('Template objects read from CN=Certificate Templates: {0}' -f $objects.Count)
                $else = Find-MspkiTemplateElsewhere -Names @($missing | ForEach-Object { [string]$_.Name }) -Inventory $Inventory
                $ev += $(switch ($else.State) {
                    'Found' { 'Another domain controller ({0}) holds {1}: the object has not been replicated everywhere yet.' -f (@($else.Asked) -join ', '), (@($else.Found) -join ', ') }
                    'Absent' { 'Also missing on another domain controller of the forest ({0}): this is not a replication delay.' -f (@($else.Asked) -join ', ') }
                    'OnlyOne' { 'The forest has one domain controller, so this is not a replication delay.' }
                    default { 'No other domain controller could be asked, so a replication delay is not ruled out.' }
                })
                $conf = 'Referenced'
                if (@($missing | Where-Object { $_.CA }).Count -eq $missing.Count) { $conf = 'Confirmed' }
                $tplFinding = (New-MspkiFinding @common -Category 'Template' -Role 'Template' -Target $ca.Name -RelatedCA $ca.Name -Status 'Warning' `
                    -StatusCode 'NOT_DISCOVERED' -Confidence $conf -Sources @('AD:EnrollmentServices:certificateTemplates', 'AD:CertificateTemplates') `
                    -Layers @{ DiscoveryStatus = 'Warning' } `
                    -Message ('{0} publishes {1} template name(s) for which no template object exists in AD.' -f $ca.Name, $missing.Count) -Evidence $ev `
                    -Notes 'Review only. The CA cannot issue from a template whose object is missing. This can follow a template that was changed in AD while the CA list was not updated.')
                # FINISH-1 (D23): confirmed only when the CA's own published list was read in this run and names every one of these
                # templates (an AD-only list can be behind the CA), and the Certificate Templates container was read and holds objects.
                if ($conf -eq 'Confirmed' -and $objects.Count -gt 0 -and $else.State -in @('Absent', 'OnlyOne')) {
                    Add-MspkiConfirmedCause -Finding $tplFinding -Cause 'template-name-without-object' -Evidence ('The published template list of {0} (read from the CA) and the Certificate Templates container ({1} objects) were both read in this run: {2} is on the list and no object has that name. {3}' -f $ca.Name, $objects.Count, ((@($missing) | ForEach-Object { [string]$_.Name }) -join ', '), $(if ($else.State -eq 'Absent') { 'Another domain controller of the forest does not hold it either.' } else { 'The forest has no other domain controller.' }))
                }
                [void]$findings.Add($tplFinding)
            }
        }
        if (@($Inventory.EnterpriseCAs).Count -gt 0) {
            $unpublished = @($Inventory.Templates | Where-Object { -not $published.ContainsKey(([string]$_.Name).ToLowerInvariant()) } | ForEach-Object { $_.Name } | Sort-Object)
            if ($unpublished.Count -gt 0) {
                $ev = @($unpublished | ForEach-Object { 'Template object published by no Enterprise CA: {0}' -f $_ })
                $ev += ('Enterprise CAs compared: {0}' -f @($Inventory.EnterpriseCAs).Count)
                [void]$findings.Add((New-MspkiFinding @common -Category 'Template' -Role 'Template' -Target 'Certificate Templates' -Status 'Information' `
                    -StatusCode 'NOT_CONFIGURED' -Confidence 'Referenced' -Sources @('AD:CertificateTemplates', 'AD:EnrollmentServices:certificateTemplates') `
                    -Layers @{ DiscoveryStatus = 'Pass' } `
                    -Message ('{0} of {1} template object(s) are published by no Enterprise CA.' -f $unpublished.Count, @($Inventory.Templates).Count) -Evidence $ev `
                    -Notes 'Review only. Unpublished templates are normal (the default templates are kept in AD). They are reviewed with a lower severity.'))
            }
        }
    }

    # (2b) An Enterprise CA that publishes no template (REQUIREMENTS CT-03). The AD list comes from the Enrollment Services object, which
    # every authenticated user may read, so it does not depend on the template objects. A CA that offers templates AD does not list is the
    # disagreement finding (AdContainerConsistency), not this one.
    foreach ($ca in @($Inventory.EnterpriseCAs | Where-Object { $_ -and $_.Name })) {
        $adList = @($ca.Templates | Where-Object { $_ })
        if ($adList.Count -gt 0) { continue }
        $caRead = ($null -ne $ca.Properties -and $null -ne $ca.Properties.PSObject.Properties['Templates'])
        $own = @(); if ($caRead) { $own = @($ca.Properties.Templates | Where-Object { $_ -and $_.Name }) }
        if ($own.Count -gt 0) { continue }
        $ev = @(('certificateTemplates on the Enrollment Services object of {0}: empty' -f $ca.Name))
        if ($caRead) { $ev += 'Templates the CA itself reports it can issue (GetCAProperty): none' } else { $ev += 'The CA''s own template list was not read in this run (the CA did not answer this account), so only the AD list is known.' }
        [void]$findings.Add((New-MspkiFinding @common -Category 'Template' -Role 'Template' -Target $ca.Name -RelatedCA $ca.Name -Endpoint ([string]$ca.DistinguishedName) -Status 'Warning' `
            -StatusCode 'NOT_CONFIGURED' -Confidence $(if ($caRead) { 'Confirmed' } else { 'Referenced' }) `
            -Sources $(if ($caRead) { @('AD:EnrollmentServices:certificateTemplates', 'CA:GetCAProperty') } else { @('AD:EnrollmentServices:certificateTemplates') }) `
            -Layers @{ DiscoveryStatus = 'Warning' } -Evidence $ev `
            -Message ('The Enterprise CA {0} publishes no certificate template, so no client can enroll from it.' -f $ca.Name) `
            -Notes 'Review only. Expected right after the CA was installed with no default templates, or for a CA that is being retired; otherwise templates were removed from its list by mistake. A CA with no template can still renew its own certificate and publish CRLs.'))
    }

    # (3) KRA
    if ($Inventory.KraRead -eq $true) {
        $validKra = 0
        foreach ($k in @($Inventory.Kra)) {
            $certs = @($k.Certificates)
            $live = @($certs | Where-Object { -not $_.Expired })
            $validKra += $live.Count
            $ev = @(('KRA object: {0}' -f $k.DistinguishedName), ('Certificates on the object: {0}' -f $certs.Count))
            foreach ($c in $certs) { $ev += ('Certificate {0} [{1}] valid until {2}{3}' -f $c.Subject, $c.Thumbprint, $c.NotAfter, $(if ($c.Expired) { ' (expired)' } else { '' })) }
            foreach ($e in @($k.CertificateErrors)) { $ev += ('Unreadable value: {0}' -f $e) }
            if ($certs.Count -eq 0) {
                # AD CS creates one KRA object per CA at install time; it holds a certificate only after a key recovery agent was added.
                # An empty object is the normal state when key archival is not used. The CA-side check below (KraCertCount from the CA)
                # is what shows a real problem.
                [void]$findings.Add((New-MspkiFinding @common -Category 'ADContainer' -Role 'ADContainer' -Target $k.Name -Endpoint $k.DistinguishedName -Status 'Information' `
                    -StatusCode 'NOT_CONFIGURED' -Confidence 'Confirmed' -Sources 'AD:KRA' -Layers @{ DiscoveryStatus = 'Pass' } `
                    -Message ('The KRA object {0} holds no key recovery agent certificate (normal when key archival is not used).' -f $k.Name) -Evidence $ev `
                    -Notes 'Information only. It matters only when the CA is configured to archive keys: the CA property KraCertCount is checked separately when the CA answers.'))
            }
            elseif ($live.Count -eq 0) {
                [void]$findings.Add((New-MspkiFinding @common -Category 'ADContainer' -Role 'ADContainer' -Target $k.Name -Endpoint $k.DistinguishedName -Status 'Warning' `
                    -StatusCode 'OBJECT_EXPIRED' -Confidence 'Confirmed' -Sources 'AD:KRA' -Layers @{ DiscoveryStatus = 'Pass'; ContentStatus = 'Fail' } `
                    -Message ('Every certificate of the KRA object {0} has expired.' -f $k.Name) -Evidence $ev `
                    -Notes 'Review only. A CA cannot encrypt archived keys to an expired key recovery agent certificate.'))
            }
            else {
                [void]$findings.Add((New-MspkiFinding @common -Category 'ADContainer' -Role 'ADContainer' -Target $k.Name -Endpoint $k.DistinguishedName -Status 'Pass' `
                    -StatusCode 'OK' -Confidence 'Confirmed' -Sources 'AD:KRA' -Layers @{ DiscoveryStatus = 'Pass'; ContentStatus = 'Pass' } `
                    -Message ('The KRA object {0} holds {1} certificate(s) that have not expired.' -f $k.Name, $live.Count) -Evidence $ev))
            }
        }
        foreach ($ca in @($Inventory.EnterpriseCAs)) {
            $p = $ca.Properties
            if ($null -eq $p -or $null -eq $p.KraCertCount -or [int]$p.KraCertCount -le 0) { continue }
            $used = 0
            if ($null -ne $p.KraCertUsedCount) { $used = [int]$p.KraCertUsedCount }
            if ($used -lt [int]$p.KraCertCount) {
                [void]$findings.Add((New-MspkiFinding @common -Category 'ADContainer' -Role 'ADContainer' -Target $ca.Name -RelatedCA $ca.Name -Status 'Warning' `
                    -StatusCode 'NOT_DISCOVERED' -Confidence 'Confirmed' -Sources @('CA:GetCAProperty', 'AD:KRA') -Layers @{ DiscoveryStatus = 'Warning' } `
                    -Message ('{0} is configured with {1} key recovery agent certificate(s) but can use only {2}.' -f $ca.Name, $p.KraCertCount, $used) `
                    -Evidence @(('CA reports KRA certificates configured: {0}' -f $p.KraCertCount), ('CA reports KRA certificates it can use: {0}' -f $used),
                        ('Non-expired certificates in the KRA container: {0}' -f $validKra)) `
                    -Notes 'Review only. A KRA certificate the CA cannot find or that has expired is not used when archiving keys.'))
            }
        }
    }

    # (4) OID group links
    if ($Inventory.OidRead -eq $true) {
        $linked = @($Inventory.OidObjects | Where-Object { $_.GroupLink })
        $ok = New-Object System.Collections.ArrayList
        foreach ($o in $linked) {
            $label = $o.DisplayName
            if (-not $label) { $label = $o.Name }
            $ev = @(('OID object: {0}' -f $o.DistinguishedName), ('OID: {0}' -f $o.Oid), ('msDS-OIDToGroupLink: {0}' -f $o.GroupLink))
            if ($o.GroupResolved -eq $true) { [void]$ok.Add(('{0} ({1}) -> {2}' -f $label, $o.Oid, $o.GroupName)); continue }
            if ($o.GroupResolved -eq $false) {
                $ev += ('Lookup of the group: {0}' -f $o.GroupError)
                [void]$findings.Add((New-MspkiFinding @common -Category 'ADContainer' -Role 'ADContainer' -Target $label -Endpoint $o.DistinguishedName -Status 'Warning' `
                    -StatusCode 'NOT_DISCOVERED' -Confidence 'Confirmed' -Sources 'AD:OID:msDS-OIDToGroupLink' -Layers @{ DiscoveryStatus = 'Pass'; ContentStatus = 'Fail' } `
                    -Message ('The OID {0} is linked to a group that does not resolve.' -f $label) -Evidence $ev `
                    -Notes 'Review only. Holders of a certificate with this issuance policy get no group membership from a link that does not resolve.'))
                continue
            }
            # Not looked up successfully: keep the permission problem apart from an infrastructure problem.
            $ev += ('Lookup of the group: {0}' -f $o.GroupError)
            if ($o.GroupError -like 'PermissionDenied*') { $st = 'Skipped'; $code = 'PERMISSION_DENIED' } else { $st = 'Error'; $code = 'RETRIEVAL_FAIL' }
            [void]$findings.Add((New-MspkiFinding @common -Category 'ADContainer' -Role 'ADContainer' -Target $label -Endpoint $o.DistinguishedName -Status $st `
                -StatusCode $code -Confidence 'Unknown' -Sources 'AD:OID:msDS-OIDToGroupLink' -Layers @{ DiscoveryStatus = 'Error' } `
                -Message ('The group linked to the OID {0} could not be looked up, so the link was not judged.' -f $label) -Evidence $ev))
        }
        if ($ok.Count -gt 0) {
            [void]$findings.Add((New-MspkiFinding @common -Category 'ADContainer' -Role 'ADContainer' -Target 'OID' -Status 'Pass' -StatusCode 'OK' -Confidence 'Confirmed' `
                -Sources 'AD:OID:msDS-OIDToGroupLink' -Layers @{ DiscoveryStatus = 'Pass' } `
                -Message ('{0} OID group link(s) resolve to a group.' -f $ok.Count) -Evidence @($ok | ForEach-Object { 'Link: {0}' -f $_ })))
        }
    }
    return , $findings.ToArray()
}
