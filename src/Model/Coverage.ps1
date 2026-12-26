# Coverage model (batch 2, item 1): for every score area, what this run checked, partly checked, was refused or did not attempt, and what
# this tool never checks. Built only from the run's own facts (findings, discovery methods, inventory), so it is the same for the engine
# (results.json "Coverage") and for a results file written before the field existed. The window, the headline, the score band, the
# Timeline and the executive summary all read it: one set of coverage facts (docs/GUI-EXPERIENCE.md section 6).
# Pure: no I/O.

$script:MspkiCoverageSchemaVersion = 1

# Check states. Ran, Partial, Refused (the account was turned down), Failed (tried and did not work: unreachable, service not running, cause
# not known) and NotAttempted (never tried) count towards an area's total; NotApplicable (nothing to check) and Beyond (this tool never
# makes this check from here) are listed but do not count.
$script:MspkiCoverageCounted = @('Ran', 'Partial', 'Refused', 'Failed', 'NotAttempted')

function Get-MspkiCoverageCaFacts {
    <#
    .SYNOPSIS
    Per Enterprise CA: whether this run read the CA itself, why not, and whether its CRLs and certificate were checked where it publishes them.
    #>
    [CmdletBinding()]
    param([AllowEmptyCollection()][object[]]$Findings = @(), $Inventory = $null)
    $cas = @()
    if ($null -ne $Inventory -and $null -ne $Inventory.PSObject.Properties['EnterpriseCAs']) { $cas = @($Inventory.EnterpriseCAs | Where-Object { $null -ne $_ }) }
    $out = New-Object System.Collections.ArrayList
    foreach ($ca in $cas) {
        $name = [string]$ca.Name
        $cn = $(if ($null -ne $ca.PSObject.Properties['CommonName'] -and [string]$ca.CommonName) { [string]$ca.CommonName } else { $name })
        $unread = @($Findings | Where-Object {
                $null -ne $_ -and [string]$_.Category -eq 'CA' -and ([string]$_.Status -in @('Skipped', 'Error', 'Fail') -or [string]$_.StatusCode -in @('CA_NO_ANSWER', 'PERMISSION_DENIED')) -and [string]$_.Target -eq $name -and
                @($_.Sources | ForEach-Object { [string]$_ }) -contains 'CA:GetCAProperty'
            })[0]
        $why = ''; $whyText = ''
        if ($null -ne $unread) {
            # FIX-1 item 1.1: one reason per class, by status code: refused, CA service not running, cause not known, not tried, unreachable.
            switch ([string]$unread.StatusCode) {
                'PERMISSION_DENIED' { $why = 'Refused'; $whyText = $(if ([string]$unread.Status -eq 'Warning') { 'the CA refused the request of this account' } else { 'the CA host turned down this account' }) }
                'SERVICE_STOPPED' { $why = 'ServiceStopped'; $whyText = 'Certificate Services is not running on the CA host' }
                'CA_NO_ANSWER' { $why = 'Unknown'; $whyText = 'the CA did not answer and the cause is not known (its service may be stopped, or its host refuses this account)' }
                'NOT_APPLICABLE' { $why = 'NotTried'; $whyText = 'network checks were turned off' }
                'NOT_TESTED' { $why = 'NotTried'; $whyText = 'it was not tried' }
                default { $why = 'Unreachable'; $whyText = 'the CA could not be reached from this computer' }
            }
        }
        $cnRx = '^(CN=)?' + [regex]::Escape($cn) + '(,|$)'   # B2-05: subject (older results) or name
        $crl = @($Findings | Where-Object { $null -ne $_ -and [string]$_.Category -eq 'CRL' -and [string]$_.Status -in @('Pass', 'Warning', 'Fail', 'Critical') -and [string]$_.Target -match $cnRx })
        $thumbs = @()
        if ($null -ne $ca.PSObject.Properties['CertificateThumbprints']) { $thumbs = @($ca.CertificateThumbprints | Where-Object { $_ }) }
        $chain = @($Findings | Where-Object { $null -ne $_ -and [string]$_.Category -eq 'Hierarchy' -and [string]$_.Message -like ('Chain of {0}*' -f $name) })
        [void]$out.Add([pscustomobject][ordered]@{
            Name = $name; Read = ($null -eq $unread); Why = $why; WhyText = $whyText
            CrlChecked = ($crl.Count -gt 0); CrlCount = $crl.Count; CertChecked = ($thumbs.Count -gt 0 -and $chain.Count -gt 0)
        })
    }
    return $out.ToArray()
}

function New-MspkiCoverageCheck {
    # One check of an area: Id, What (the check in words), State, Detail (what was seen or why not), Done / Gap (short phrases).
    param([string]$Id, [string]$What, [string]$State, [string]$Detail = '', [string]$Done = '', [string]$Gap = '')
    return [pscustomobject][ordered]@{ Id = $Id; What = $What; State = $State; Detail = $Detail; Done = $Done; Gap = $Gap
        Counted = ($script:MspkiCoverageCounted -contains $State) }
}

function Get-MspkiCoverageCaCheck {
    # A check that needs each CA read: Ran when every CA was read, Partial when some were, Refused / NotAttempted when none was.
    param([string]$Id, [string]$What, [object[]]$Cas, [string]$Done, [string]$Gap)
    if ($Cas.Count -eq 0) { return (New-MspkiCoverageCheck -Id $Id -What $What -State 'NotApplicable' -Detail 'No Enterprise CA was found.') }
    $unread = @($Cas | Where-Object { -not $_.Read })
    if ($unread.Count -eq 0) { return (New-MspkiCoverageCheck -Id $Id -What $What -State 'Ran' -Done $Done) }
    $names = ($unread | ForEach-Object { $_.Name }) -join ', '
    $whys = @($unread | ForEach-Object { $_.WhyText } | Select-Object -Unique)
    $whyText = $(if ($whys.Count -eq 1 -and $unread.Count -gt 1) { ConvertTo-MspkiCoveragePluralWhy $whys[0] } else { $whys -join '; ' })
    # Refused: the account was turned down. Failed: the read was tried and did not work (service not running, unreachable, cause not
    # known). NotAttempted: it was never tried (network checks off).
    $state = $(if ($unread.Count -lt $Cas.Count) { 'Partial' } elseif (@($unread | Where-Object { $_.Why -eq 'Refused' }).Count -eq $unread.Count) { 'Refused' }
        elseif (@($unread | Where-Object { $_.Why -eq 'NotTried' }).Count -eq $unread.Count) { 'NotAttempted' } else { 'Failed' })
    $detail = '{0} for {1}: {2}.' -f $Gap, $names, $whyText; $detail = $detail.Substring(0, 1).ToUpperInvariant() + $detail.Substring(1)
    # FIX-6 (AUDIT-6B A6B-47): a check that ran for some CAs says for how many, and its gap names the others, so the two halves of the
    # area text no longer contradict each other ("each CA's settings read" beside "CA settings not read").
    if ($state -eq 'Partial') { return (New-MspkiCoverageCheck -Id $Id -What $What -State $state -Detail $detail -Done ('{0} for {1} of {2} CAs' -f $Done, ($Cas.Count - $unread.Count), $Cas.Count) -Gap ('{0} for {1} ({2})' -f $Gap, $names, $whyText)) }
    return (New-MspkiCoverageCheck -Id $Id -What $What -State $state -Detail $detail -Done $Done -Gap ('{0} ({1})' -f $Gap, $whyText))
}

function Get-MspkiAdminOnlyGap {
    <#
    .SYNOPSIS
    The administrator-only checks this run did not complete (owner decisions D19 and D27; AUDIT-6B ruling G2): the CA-side settings
    and the CA database reads. Pure, from the findings, so it is the same for a results file written before the field existed.

    .DESCRIPTION
    Returns { NotRead; NeedsRights; Items ({ Key; Name; Cas; NeedsRights; Why; Text }); Text; Short; HeadlineTail }. NotRead counts the
    checks (0 to 2), not the CAs. Text names what was not read and why, in one sentence; HeadlineTail is set only when rights are the
    reason ("1 check was refused to this account: ..."). A health score computed without these checks is partial: they can only add
    findings to an area that is already scored, so the full score is the same or lower (docs/GUI-EXPERIENCE.md section 6).
    #>
    [CmdletBinding()]
    param([AllowEmptyCollection()][AllowNull()][object[]]$Findings = @())
    $all = @($Findings | Where-Object { $null -ne $_ })
    $items = New-Object System.Collections.ArrayList
    $add = {
        param([string]$Key, [string]$Name, [object[]]$Set, [string]$RightKind, [string]$Role, [switch]$ByHost)
        $gap = @($Set | Where-Object { [string]$_.Status -in @('Skipped', 'Error') })
        if ($gap.Count -eq 0) { return }
        # FIX-7 V1-11: settings read on a host that is not a CA (the NDES template settings) are named by that host, not by its CA.
        $cas = @($gap | ForEach-Object { $(if (-not $ByHost -and $null -ne $_.PSObject.Properties['RelatedCA'] -and [string]$_.RelatedCA) { [string]$_.RelatedCA } else { [string]$_.Target }) } | Where-Object { $_ } | Select-Object -Unique)
        $rights = (@($gap | Where-Object { [string]$_.StatusCode -eq 'PERMISSION_DENIED' }).Count -gt 0)
        $of = $(if ($cas.Count -eq 1) { $cas[0] } elseif ($ByHost) { $(if ($cas.Count -eq 0) { 'the hosts' } else { '{0} hosts' -f $cas.Count }) } elseif ($cas.Count -eq 0) { 'the CAs' } else { '{0} CAs' -f $cas.Count })
        [void]$items.Add([pscustomobject][ordered]@{ Key = $Key; Name = $Name; Cas = [string[]]$cas; NeedsRights = $rights; Why = $(if ($rights) { Format-MspkiCoverageRightWhy -Denied @($gap | Where-Object { [string]$_.StatusCode -eq 'PERMISSION_DENIED' }) -Kind $RightKind -Role $Role } else { '' }); Text = ('{0} of {1}' -f $Name, $of) })
    }
    $has = { param($f, [string]$s) @($f.Sources | ForEach-Object { [string]$_ }) -contains $s }
    & $add 'caside' 'the CA-side settings' @($all | Where-Object { [string]$_.Category -eq 'CA' -and (& $has $_ 'CAHost:WMI:StdRegProv') }) 'LocalAdmin' 'each CA host'
    & $add 'cadb' 'the CA database' @($all | Where-Object { & $has $_ 'CA:CertificateAuthority.View' }) 'CaRead' 'each CA'
    # FIX-6 (B4-15): the templates an NDES server uses, read from its registry.
    & $add 'ndesside' 'the NDES template settings' @($all | Where-Object { [string]$_.Category -eq 'NDES' -and (& $has $_ 'NdesHost:WMI:StdRegProv') }) 'LocalAdmin' 'each NDES host' -ByHost
    $list = @($items.ToArray())
    $rightsItems = @($list | Where-Object { $_.NeedsRights })
    $text = ''; $short = ''; $tail = ''
    if ($list.Count -gt 0) {
        $text = 'Not read: ' + ((@($list | ForEach-Object { $(if ($_.Why) { '{0} ({1})' -f $_.Text, $_.Why } else { $_.Text }) }) -join '; ')) + '.'
        $short = 'Not read: ' + ((@($list | ForEach-Object { $_.Text }) -join '; ')) + '.'
    }
    # FIX-7 V1-23: the hosts refused this account, which is true whether or not the account is an administrator (a CA host of another
    # domain refuses an administrator of this one); the reason, an administrator of those hosts, stays in Text.
    if ($rightsItems.Count -gt 0) { $tail = '{0}: {1}.' -f $(if ($rightsItems.Count -eq 1) { '1 check was refused to this account' } else { '{0} checks were refused to this account' -f $rightsItems.Count }), (@($rightsItems | ForEach-Object { $_.Text }) -join '; ') }
    return [pscustomobject][ordered]@{ NotRead = $list.Count; NeedsRights = $rightsItems.Count; Items = $list; Text = $text; Short = $short; HeadlineTail = $tail }
}

function Get-MspkiRunCoverage {
    <#
    .SYNOPSIS
    What this run checked per score area: every check with its state (Ran, Partial, Refused, NotAttempted, NotApplicable, Beyond), the
    area's state (Full, Partial, NotChecked, NotApplicable) and counts, the per-CA facts and the overall state with its reasons. Pure.

    .DESCRIPTION
    Areas and their keys are the window's score areas (docs/GUI-EXPERIENCE.md section 6). An area is Full only when every counted check
    ran. "Beyond" lists what this tool never checks (for example the CA's own registry flags), so a reader knows, but it does not make an
    area partial. The overall state is Full only when the run finished and every area with checks is Full.
    #>
    [CmdletBinding()]
    param([AllowEmptyCollection()][object[]]$Findings = @(), $RunInfo = $null, $Inventory = $null)
    $all = @($Findings | Where-Object { $null -ne $_ })
    $completed = $true
    if ($null -ne $RunInfo -and $null -ne $RunInfo.PSObject.Properties['Completed'] -and $null -ne $RunInfo.Completed) { $completed = (ConvertTo-MspkiCoverageBool $RunInfo.Completed) }
    $skipNet = $false
    if ($null -ne $RunInfo -and $null -ne $RunInfo.PSObject.Properties['Parameters'] -and $null -ne $RunInfo.Parameters -and $null -ne $RunInfo.Parameters.PSObject.Properties['SkipNetwork']) { $skipNet = (ConvertTo-MspkiCoverageBool $RunInfo.Parameters.SkipNetwork) }
    $methods = @()
    if ($null -ne $RunInfo -and $null -ne $RunInfo.PSObject.Properties['Methods']) { $methods = @($RunInfo.Methods | Where-Object { $null -ne $_ }) }
    $adRead = $true
    if ($null -ne $Inventory -and $null -ne $Inventory.PSObject.Properties['AdRead'] -and $null -ne $Inventory.AdRead) { $adRead = (ConvertTo-MspkiCoverageBool $Inventory.AdRead) }
    $adIssue = ''
    if ($null -ne $Inventory -and $null -ne $Inventory.PSObject.Properties['AdReadIssue']) { $adIssue = [string]$Inventory.AdReadIssue }
    $cas = @(Get-MspkiCoverageCaFacts -Findings $all -Inventory $Inventory)
    $of = { param([string[]]$Cats) @($all | Where-Object { $Cats -contains [string]$_.Category }) }
    $method = { param([string]$Name) @($methods | Where-Object { [string]$_.Method -eq $Name }) }
    $stopped = $(if ($completed) { 'it did not run' } else { 'the run stopped before it' })
    $netOff = 'network checks were turned off'
    # A check whose evidence is a set of findings: Ran when there is any, else NotAttempted with the reason.
    $byFindings = {
        param([string]$Id, [string]$What, [object[]]$Have, [string]$Done, [string]$Gap, [bool]$Network = $false)
        if ($Have.Count -gt 0) { return (New-MspkiCoverageCheck -Id $Id -What $What -State 'Ran' -Done $Done) }
        $why = $(if ($Network -and $skipNet) { $netOff } else { $stopped })
        return (New-MspkiCoverageCheck -Id $Id -What $What -State 'NotAttempted' -Detail ('{0}: {1}.' -f $Gap, $why) -Gap ('{0} ({1})' -f $Gap, $why))
    }
    $areas = New-Object System.Collections.ArrayList
    $addArea = {
        param([string]$Key, [string]$Name, [object[]]$Checks, [string[]]$Beyond = @())
        [void]$areas.Add([pscustomobject]@{ Key = $Key; Name = $Name; Checks = @($Checks); Beyond = @($Beyond | ForEach-Object { $p = ([string]$_) -split ' :: ', 2; [pscustomobject]@{ Short = $p[0]; Text = $(if ($p.Count -gt 1) { $p[1] } else { $p[0] }) } }) })
    }
    if (-not $adRead) {
        $why = $(if ($adIssue -eq 'Refused') { 'Active Directory refused this account' } else { 'Active Directory could not be read' })
        foreach ($a in @(@('Hierarchy', 'CA hierarchy'), @('Revocation', 'Revocation'), @('Publication', 'Publication'), @('Security', 'Enrollment security'), @('Services', 'Enrollment services'), @('Directory', 'Directory'))) {
            & $addArea $a[0] $a[1] @((New-MspkiCoverageCheck -Id ($a[0].ToLowerInvariant() + '.ad') -What 'The PKI configuration in Active Directory' -State 'NotAttempted' -Detail ('Nothing in this area was checked: {0}.' -f $why) -Gap ('not checked ({0})' -f $why)))
        }
    }
    else {
        $noCa = ($cas.Count -eq 0)
        # CA hierarchy
        $chainF = @($all | Where-Object { [string]$_.Category -eq 'Hierarchy' -and ([string]$_.Message -like 'Chain of *' -or @($_.Sources | ForEach-Object { [string]$_ }) -contains 'Analysis:Generations') })
        $caCertsRead = @(@(& $method 'AD:CertificationAuthorities:cACertificate') + @(& $method 'AD:AIA:cACertificate') + @(& $method 'AD:EnrollmentServices:pKIEnrollmentService') | Where-Object { [string]$_.Outcome -eq 'Success' }).Count -gt 0
        if ($methods.Count -eq 0) { $caCertsRead = $true }
        # FINISH-1 B2 (AUDIT-6A A6A-04): this check is filed under "CA hierarchy", the area that scores its findings (category CA).
        # Under "Enrollment security" the area that held the refused checks read "All 3 checks ran" in the window while the summary
        # said "8 not checked". The id keeps its name (security.caside): stored results and the parity table use it.
        # FIX-2 B1 (owner decision D11): the CA-side settings are a check of their own when the run tried them (findings with the
        # CA-host registry source). A results file written before FIX-2 has none: the line stays under "not covered" as it was then.
        $caSideF = @($all | Where-Object { [string]$_.Category -eq 'CA' -and @($_.Sources | ForEach-Object { [string]$_ }) -contains 'CAHost:WMI:StdRegProv' })
        $caSideWhat = 'CA-side settings on each CA host: auditing, request flags, RPC encryption, CA permissions (ESC6, ESC7, ESC11, ESC16)'
        $caSideBeyond = @()
        $caSide = $null
        if ($caSideF.Count -eq 0) {
            if ($noCa) { $caSide = New-MspkiCoverageCheck -Id 'security.caside' -What $caSideWhat -State 'NotApplicable' -Detail 'No Enterprise CA was found.' }
            else { $caSideBeyond = @('CA-side settings (ESC6, ESC7, ESC11, ESC16) :: CA-side settings: request flags, CA permissions (Manage CA, Manage Certificates), RPC encryption, disabled extensions and auditing. This run did not read them (results written before the tool could); the PKI owner can check them on the CA.') }
        }
        else {
            $caNames = @($caSideF | ForEach-Object { [string]$_.Target } | Select-Object -Unique)
            $notRead = @($caSideF | Where-Object { [string]$_.Status -in @('Skipped', 'Error') } | ForEach-Object { [string]$_.Target } | Select-Object -Unique)
            $deniedCa = @($caSideF | Where-Object { [string]$_.StatusCode -eq 'PERMISSION_DENIED' } | ForEach-Object { [string]$_.Target } | Select-Object -Unique)
            $offCa = @($caSideF | Where-Object { [string]$_.StatusCode -eq 'NOT_APPLICABLE' } | ForEach-Object { [string]$_.Target } | Select-Object -Unique)
            if ($notRead.Count -eq 0) { $caSide = New-MspkiCoverageCheck -Id 'security.caside' -What $caSideWhat -State 'Ran' -Done 'each CA''s CA-side settings read' }
            else {
                $why = $(if ($deniedCa.Count -eq $notRead.Count) { '{0} (this account was refused)' -f (Format-MspkiCoverageRightWhy -Denied @($caSideF | Where-Object { [string]$_.StatusCode -eq 'PERMISSION_DENIED' }) -Kind 'LocalAdmin' -Role 'each CA host') } elseif ($offCa.Count -eq $notRead.Count) { $netOff } else { 'not read (see the CA findings)' })
                $state = $(if ($notRead.Count -lt $caNames.Count) { 'Partial' } elseif ($deniedCa.Count -eq $notRead.Count) { 'Refused' } elseif ($offCa.Count -eq $notRead.Count) { 'NotAttempted' } else { 'Failed' })
                $caSide = New-MspkiCoverageCheck -Id 'security.caside' -What $caSideWhat -State $state -Detail ('CA-side settings not read for {0}: {1}.' -f ($notRead -join ', '), $why) `
                    -Done 'CA-side settings read' -Gap ('CA-side settings not read ({0})' -f $why)
            }
        }
        $h = @(
            $(if ($caCertsRead) { New-MspkiCoverageCheck -Id 'hierarchy.cacerts' -What 'CA certificates read from Active Directory' -State 'Ran' -Done 'CA certificates read from Active Directory' }
              else { New-MspkiCoverageCheck -Id 'hierarchy.cacerts' -What 'CA certificates read from Active Directory' -State 'Refused' -Detail 'The CA certificates in Active Directory could not be read.' -Gap 'CA certificates in Active Directory not read' })
            $(if ($noCa -and $chainF.Count -eq 0) { New-MspkiCoverageCheck -Id 'hierarchy.chains' -What 'Chains built and every signature verified' -State 'NotApplicable' -Detail 'No Enterprise CA was found.' }
              else { & $byFindings 'hierarchy.chains' 'Chains built and every signature verified' $chainF 'chains built and signatures verified' 'chains not built' })
            (Get-MspkiCoverageCaCheck -Id 'hierarchy.caread' -What 'Each CA''s own settings read (its certificates, addresses and templates)' -Cas $cas -Done 'each CA''s own settings read' -Gap 'CA settings not read')
        )
        if ($null -ne $caSide) { $h += $caSide }
        & $addArea 'Hierarchy' 'CA hierarchy' $h @($caSideBeyond)
        # Revocation
        $crlCheck = $(if ($noCa) { & $byFindings 'revocation.crls' 'Current CRLs fetched, signature-checked and graded' @(& $of @('CRL')) 'CRLs checked' 'CRLs not checked' }
            else {
                $miss = @($cas | Where-Object { -not $_.CrlChecked })
                if ($miss.Count -eq 0) { New-MspkiCoverageCheck -Id 'revocation.crls' -What 'Each CA''s current CRLs fetched, signature-checked and graded' -State 'Ran' -Done ('CRLs of {0} checked' -f $(if ($cas.Count -eq 1) { 'the CA' } elseif ($cas.Count -eq 2) { 'both CAs' } else { 'all {0} CAs' -f $cas.Count })) }
                else {
                    $st = $(if ($miss.Count -lt $cas.Count) { 'Partial' } else { 'NotAttempted' })
                    $why = $(if ($skipNet) { $netOff } elseif (-not $completed) { 'the run stopped before they were fetched' } else { 'no CRL of it was found where it publishes them' })
                    New-MspkiCoverageCheck -Id 'revocation.crls' -What 'Each CA''s current CRLs fetched, signature-checked and graded' -State $st -Detail ('No CRL checked for {0}: {1}.' -f (($miss | ForEach-Object { $_.Name }) -join ', '), $why) -Gap ('CRLs of {0} not checked' -f (($miss | ForEach-Object { $_.Name }) -join ', '))
                }
            })
        $ocspF = @(& $of @('OCSP'))
        $ocsp = $(if ($skipNet) { New-MspkiCoverageCheck -Id 'revocation.ocsp' -What 'Online Responders (OCSP) tested' -State 'NotAttempted' -Detail ('Online Responders not tested: {0}.' -f $netOff) -Gap ('OCSP not tested ({0})' -f $netOff) }
            elseif ($ocspF.Count -gt 0) { New-MspkiCoverageCheck -Id 'revocation.ocsp' -What 'Online Responders (OCSP) tested' -State 'Ran' -Done 'Online Responders tested' }
            elseif (-not $completed) { New-MspkiCoverageCheck -Id 'revocation.ocsp' -What 'Online Responders (OCSP) tested' -State 'NotAttempted' -Detail ('Online Responders not tested: {0}.' -f $stopped) -Gap ('OCSP not tested ({0})' -f $stopped) }
            else { New-MspkiCoverageCheck -Id 'revocation.ocsp' -What 'Online Responders (OCSP) tested' -State 'NotApplicable' -Detail 'No Online Responder address was found.' })
        & $addArea 'Revocation' 'Revocation' @($crlCheck, (Get-MspkiCoverageCaCheck -Id 'revocation.caside' -What 'CRL numbers compared with what each CA itself reports' -Cas $cas -Done 'CRL numbers compared with each CA' -Gap 'CRL numbers not compared with the CAs'), $ocsp)
        # Publication
        $addrF = @($all | Where-Object { [string]$_.Category -in @('AIA', 'CDP') -and [string]$_.Status -ne 'Skipped' })
        $idF = @(& $of @('Identity'))
        & $addArea 'Publication' 'Publication' @(
            (& $byFindings 'publication.addresses' 'AIA and CRL addresses tested from this computer' $addrF 'AIA and CRL addresses tested' 'addresses not tested' $true)
            (Get-MspkiCoverageCaCheck -Id 'publication.caurls' -What 'The addresses each CA writes into new certificates (its URL settings)' -Cas $cas -Done 'each CA''s URL settings read' -Gap 'addresses the CAs write into new certificates not read')
            (& $byFindings 'publication.hosts' 'PKI host names, DNS records and TLS certificates' $idF 'host names, DNS and TLS checked' 'hosts not checked' $true)
        )
        # Enrollment security
        $review = @($all | Where-Object { [string]$_.Category -eq 'Template' -and [string]$_.Target -eq 'Certificate Templates' -and [string]$_.Message -like 'Reviewed *' })
        $tplRead = $true
        if ($null -ne $Inventory -and $null -ne $Inventory.PSObject.Properties['TemplatesRead'] -and $null -ne $Inventory.TemplatesRead) { $tplRead = [bool]$Inventory.TemplatesRead }
        $unreadSd = 0
        foreach ($m in @(& $method 'AD:CertificateTemplates:pKICertificateTemplate')) { $mm = [regex]::Match([string]$m.Detail, '(\d+) without a readable security descriptor'); if ($mm.Success) { $unreadSd = [int]$mm.Groups[1].Value } }
        $patterns = 'ESC1, ESC2, ESC3, ESC4, ESC9, ESC13'
        foreach ($r in $review) { foreach ($line in @($r.Evidence)) { $pm = [regex]::Match([string]$line, '^Patterns evaluated: ([^.]+)\.'); if ($pm.Success) { $patterns = $pm.Groups[1].Value } } }
        $pcount = @($patterns -split ',\s*' | Where-Object { $_ }).Count
        $tplWhat = 'Templates reviewed for {0} risky patterns ({1})' -f $pcount, $patterns
        $tpl = $(if ($review.Count -gt 0 -and $unreadSd -eq 0) { New-MspkiCoverageCheck -Id 'security.templates' -What $tplWhat -State 'Ran' -Done ('{0} template patterns checked ({1})' -f $pcount, $patterns) }
            elseif ($review.Count -gt 0) { New-MspkiCoverageCheck -Id 'security.templates' -What $tplWhat -State 'Partial' -Detail ('{0} templates could not be reviewed: their permissions were not readable.' -f $unreadSd) -Done ('{0} template patterns checked' -f $pcount) -Gap ('{0} templates'' permissions not readable' -f $unreadSd) }
            elseif (-not $tplRead) { New-MspkiCoverageCheck -Id 'security.templates' -What $tplWhat -State 'Refused' -Detail 'The certificate templates in Active Directory could not be read.' -Gap 'templates not read' }
            else { New-MspkiCoverageCheck -Id 'security.templates' -What $tplWhat -State 'NotAttempted' -Detail ('Templates not reviewed: {0}.' -f $stopped) -Gap ('templates not reviewed ({0})' -f $stopped) })
        $secChecks = @($tpl, (Get-MspkiCoverageCaCheck -Id 'security.catemplates' -What 'Which templates each CA really offers (the CA''s own list)' -Cas $cas -Done 'each CA''s own template list read' -Gap 'the CAs'' own template lists not read'))
        & $addArea 'Security' 'Enrollment security' $secChecks (@(
            'AD object permissions (ESC5) :: Permissions on the PKI objects in Active Directory (ESC5) and effective permissions through group nesting: not evaluated.'
            # FIX-1 item 3.4 (A5-12): every reviewed pattern is either evaluated (named in the template check), checked elsewhere (ESC8,
            # in the Web Enrollment check) or listed here.
            'Domain controller and CA host settings (ESC10, ESC12) :: Certificate mapping and Schannel settings on domain controllers (ESC10) and access to a CA key through the CA host (ESC12). They live in the registry and on the hosts, which this tool does not read.'
            # FIX-2 B2: ESC15 is evaluated by the template review since FIX-2 (named in its "Patterns evaluated" line); older results keep the old line.
            $(if ($patterns -match 'ESC15') { 'Certificate mappings (ESC14) :: Explicit certificate mappings on accounts (ESC14): not evaluated. (ESC15 is evaluated with the templates; whether a CA has the November 2024 updates is not read.)' }
              else { 'Certificate mappings and request policies (ESC14, ESC15) :: Explicit certificate mappings on accounts (ESC14) and old (version 1) templates that accept application policies from the request (ESC15): not evaluated.' })
            'Windows audit policy on the CA hosts :: Whether the Windows audit policy "Audit Certification Services" is on for the CA hosts: it lives in the hosts'' local security policy, which this tool does not read. The CA''s own audit filter is read with the CA-side settings.'
        ))
        # Enrollment services
        $ndesF = @(& $of @('NDES'))
        $ndesDb = @($ndesF | Where-Object { @($_.Sources | ForEach-Object { [string]$_ }) -contains 'CA:CertificateAuthority.View' })
        $ndesOther = @($ndesF | Where-Object { @($_.Sources | ForEach-Object { [string]$_ }) -notcontains 'CA:CertificateAuthority.View' })
        $dbSkipped = @($ndesDb | Where-Object { [string]$_.Status -in @('Skipped', 'Error') })
        $dbCheck = $(if ($noCa) { New-MspkiCoverageCheck -Id 'services.ndesdb' -What 'NDES requests in each CA''s database' -State 'NotApplicable' -Detail 'No Enterprise CA was found.' }
            elseif ($dbSkipped.Count -eq 0 -and ($ndesDb.Count -gt 0 -or $ndesOther.Count -gt 0)) { New-MspkiCoverageCheck -Id 'services.ndesdb' -What 'NDES requests in each CA''s database' -State 'Ran' -Done 'each CA''s database read for NDES requests' }
            elseif ($dbSkipped.Count -eq 0) { New-MspkiCoverageCheck -Id 'services.ndesdb' -What 'NDES requests in each CA''s database' -State 'NotAttempted' -Detail ('The CA databases were not read for NDES requests: {0}.' -f $stopped) -Gap ('CA databases not read for NDES ({0})' -f $stopped) }
            else {
                $denied = @($dbSkipped | Where-Object { [string]$_.StatusCode -eq 'PERMISSION_DENIED' })
                # FIX-1 (found in the live runs): the reason is the one the findings give. "The CA itself could not be read" was said also
                # when the CAs were read and only the database reader is missing on this computer, and that reason was then left out of
                # the list, so "17 of 19 checks ran" came with one reason.
                $noReader = @($dbSkipped | Where-Object { [string]$_.Message -match 'not installed on this computer' })
                # FIX-6 (AUDIT-6B A6B-42): each reason with its own count, when there is more than one.
                $other = $dbSkipped.Count - $denied.Count - @($noReader | Where-Object { [string]$_.StatusCode -ne 'PERMISSION_DENIED' }).Count
                $parts = @()
                if ($denied.Count -gt 0) { $parts += ('{0}: this account may not read the CA database ({1})' -f (Format-MspkiCoverageCount $denied.Count 'CA'), (Format-MspkiCoverageRightWhy -Denied $denied -Kind 'CaRead' -Role 'each CA')) }
                if ($noReader.Count -gt 0) { $parts += ('{0}: the CA database reader is not installed on this computer' -f (Format-MspkiCoverageCount $noReader.Count 'CA')) }
                if ($other -gt 0) { $parts += ('{0}: the CA itself could not be read' -f (Format-MspkiCoverageCount $other 'CA')) }
                $why = $(if ($parts.Count -eq 1) { ($parts[0] -split ': ', 2)[1] } else { $parts -join '; ' })
                $st = $(if ($dbSkipped.Count -lt $cas.Count) { 'Partial' } elseif ($denied.Count -gt 0) { 'Refused' } else { 'NotAttempted' })
                New-MspkiCoverageCheck -Id 'services.ndesdb' -What 'NDES requests in each CA''s database' -State $st -Detail ('The CA database was not read for NDES requests on {0}: {1}.' -f (Format-MspkiCoverageCount $dbSkipped.Count 'CA'), $why) -Gap ('CA databases not read for NDES ({0})' -f $why)
            })
        $intF = @(& $of @('IntuneConnector'))
        # The connector on another host is never looked for (by design): NOT_APPLICABLE since FIX-1, UNSUPPORTED in results written before.
        $intRemote = @($intF | Where-Object { [string]$_.Status -eq 'Skipped' -and [string]$_.StatusCode -in @('UNSUPPORTED', 'NOT_APPLICABLE') })
        $int = $(if ($intF.Count -gt 0 -and $intRemote.Count -eq $intF.Count) { New-MspkiCoverageCheck -Id 'services.intune' -What 'Intune Certificate Connector looked for' -State 'Beyond' -Detail 'Whether another host runs the Intune Certificate Connector: this tool does not read the services of other computers.' }
            else { & $byFindings 'services.intune' 'Intune Certificate Connector looked for' $intF 'Intune connector looked for' 'Intune connector not looked for' })
        $beyondSvc = @()
        if ($int.State -eq 'Beyond') { $beyondSvc += ('Intune connector on another host :: ' + $int.Detail) }
        & $addArea 'Services' 'Enrollment services' @(
            (& $byFindings 'services.webenrollment' 'Web Enrollment looked for on each CA host (ESC8: Windows sign-in offered over plain HTTP is reported)' @(& $of @('WebEnrollment')) 'Web Enrollment looked for' 'Web Enrollment not looked for' $true)
            $(  # FIX-1 item 2.3 (PD-6): a host whose HTTPS does not work could not be asked; the check is then partial, not "ran".
                $cesF = @(& $of @('CES', 'CEP'))
                $cesNt = @($cesF | Where-Object { [string]$_.StatusCode -eq 'NOT_TESTED' })
                if ($cesNt.Count -gt 0) {
                    $ntHosts = (@($cesNt | ForEach-Object { [string]$_.Target } | Select-Object -Unique) -join ', ')
                    New-MspkiCoverageCheck -Id 'services.cescep' -What 'Enrollment web services (CES, CEP) looked for' -State $(if ($cesNt.Count -lt $cesF.Count) { 'Partial' } else { 'Failed' }) `
                        -Detail ('CES and CEP could not be tested on {0}: HTTPS on that host does not work from this computer.' -f $ntHosts) -Done 'CES and CEP looked for where they could be asked' -Gap ('CES and CEP not tested on {0} (HTTPS there does not work)' -f $ntHosts)
                }
                else { & $byFindings 'services.cescep' 'Enrollment web services (CES, CEP) looked for' $cesF 'CES and CEP looked for' 'CES and CEP not looked for' })
            (& $byFindings 'services.ndes' 'NDES looked for and its SCEP answers tested' $ndesOther 'NDES looked for and tested' 'NDES not looked for')
            $dbCheck
            $int
        ) $beyondSvc
        # Directory
        $contOk = (@(@(& $method 'AD:PublicKeyServices') | Where-Object { [string]$_.Outcome -eq 'Success' }).Count -gt 0) -or ($methods.Count -eq 0)
        $contDenied = @($methods | Where-Object { [string]$_.Method -like 'AD:*' -and [string]$_.Outcome -eq 'PermissionDenied' })
        $nt = @(& $method 'AD:NTAuthCertificates')
        $ntOk = ($nt.Count -eq 0 -and $methods.Count -eq 0) -or (@($nt | Where-Object { [string]$_.Outcome -eq 'Success' }).Count -gt 0)
        $staleF = @(& $of @('StaleRef'))
        & $addArea 'Directory' 'Directory' @(
            $(if ($contOk -and $contDenied.Count -eq 0) { New-MspkiCoverageCheck -Id 'directory.containers' -What 'PKI containers in Active Directory read' -State 'Ran' -Done 'PKI containers read' }
              elseif ($contOk) { New-MspkiCoverageCheck -Id 'directory.containers' -What 'PKI containers in Active Directory read' -State 'Partial' -Detail ('{0} refused this account.' -f (Format-MspkiCoverageCount $contDenied.Count 'directory read')) -Gap 'some PKI containers refused this account' }
              else { New-MspkiCoverageCheck -Id 'directory.containers' -What 'PKI containers in Active Directory read' -State 'Refused' -Detail 'The Public Key Services container could not be read.' -Gap 'PKI containers not read' })
            $(if ($ntOk) { New-MspkiCoverageCheck -Id 'directory.ntauth' -What 'NTAuth store compared with the CA certificates' -State 'Ran' -Done 'NTAuth compared' }
              else { New-MspkiCoverageCheck -Id 'directory.ntauth' -What 'NTAuth store compared with the CA certificates' -State 'Refused' -Detail 'The NTAuth store could not be read.' -Gap 'NTAuth not read' })
            $(if ($noCa) { & $byFindings 'directory.stale' 'Each CA registered in Active Directory confirmed by the CA itself' $staleF 'stale references reviewed' 'stale references not reviewed' }
              else { Get-MspkiCoverageCaCheck -Id 'directory.stale' -What 'Each CA registered in Active Directory confirmed by the CA itself' -Cas $cas -Done 'every registered CA confirmed' -Gap 'registered CAs not confirmed by the CAs themselves' })
        )
    }
    # Area states and texts.
    foreach ($a in $areas) {
        $counted = @($a.Checks | Where-Object { $_.Counted })
        $ran = @($counted | Where-Object { $_.State -eq 'Ran' }).Count
        $some = @($counted | Where-Object { $_.State -in @('Ran', 'Partial') }).Count
        $state = $(if ($counted.Count -eq 0) { 'NotApplicable' } elseif ($ran -eq $counted.Count) { 'Full' } elseif ($some -gt 0) { 'Partial' } else { 'NotChecked' })
        $gaps = @($counted | Where-Object { $_.State -ne 'Ran' } | ForEach-Object { $(if ($_.Gap) { $_.Gap } else { $_.What }) })
        $done = @($counted | Where-Object { $_.State -in @('Ran', 'Partial') -and $_.Done } | ForEach-Object { $_.Done })
        $short = $(switch ($state) {
                'Full' { $(if ($counted.Count -eq 1) { 'The 1 check ran' } else { 'All {0} checks ran' -f $counted.Count }) }
                'NotApplicable' { 'Nothing to check' }
                default { '{0} of {1} checks ran; {2}' -f $ran, $counted.Count, $gaps[0] }
            })
        $parts = @()
        if ($done.Count -gt 0) { $parts += ($done -join '; ') }
        if ($gaps.Count -gt 0) { $parts += ($gaps -join '; ') }
        if (@($a.Beyond).Count -gt 0) { $parts += ('not covered by this tool: {0}' -f ((@($a.Beyond) | ForEach-Object { $_.Short }) -join '; ')) }
        $text = $(if ($parts.Count -gt 0) { ($parts -join '; ') } else { $short })
        $text = $text.Substring(0, 1).ToUpperInvariant() + $text.Substring(1) + '.'
        $a | Add-Member -NotePropertyName State -NotePropertyValue $state
        $a | Add-Member -NotePropertyName Ran -NotePropertyValue $ran
        $a | Add-Member -NotePropertyName Total -NotePropertyValue $counted.Count
        $a | Add-Member -NotePropertyName Short -NotePropertyValue $short
        $a | Add-Member -NotePropertyName Text -NotePropertyValue $text
    }
    $reasons = New-Object System.Collections.ArrayList
    if (-not $completed) { [void]$reasons.Add('the run did not finish') }
    if (-not $adRead) { [void]$reasons.Add($(if ($adIssue -eq 'Refused') { 'Active Directory refused this account' } else { 'Active Directory could not be read' })) }
    $unreadCa = @($cas | Where-Object { -not $_.Read })
    if ($unreadCa.Count -gt 0) {
        $w = @($unreadCa | ForEach-Object { $_.WhyText } | Select-Object -Unique)
        if ($w.Count -eq 1 -and $unreadCa.Count -gt 1) { $w = @(ConvertTo-MspkiCoveragePluralWhy $w[0]) }
        $lead = $(if ($unreadCa.Count -eq 1) { '{0} could not be read' -f $unreadCa[0].Name } else { '{0} CAs could not be read ({1})' -f $unreadCa.Count, (($unreadCa | ForEach-Object { $_.Name }) -join ', ') })
        [void]$reasons.Add(('{0}: {1}' -f $lead, ($w -join '; ')))
    }
    if ($skipNet) { [void]$reasons.Add($netOff) }
    foreach ($a in $areas) {
        foreach ($c in @($a.Checks | Where-Object { $_.Counted -and $_.State -ne 'Ran' -and $_.Id -notlike '*.ad' -and $_.Id -notin @('hierarchy.caread', 'revocation.caside', 'publication.caurls', 'security.catemplates', 'directory.stale') })) {
            if ($c.Detail -match 'network checks were turned off|the run stopped|the CA itself could not be read' -and $c.Detail -notmatch 'not installed on this computer|may not read the CA database') { continue }
            $t = ([string]$c.Detail).TrimEnd('.')
            if ($t -and -not $reasons.Contains($t)) { [void]$reasons.Add($t) }
        }
    }
    $scoredAreas = @($areas | Where-Object { $_.State -ne 'NotApplicable' })
    $state = $(if (-not $adRead) { 'NotChecked' } elseif ($completed -and @($scoredAreas | Where-Object { $_.State -ne 'Full' }).Count -eq 0) { 'Full' } else { 'Partial' })
    $ranAll = [int](@($areas | ForEach-Object { $_.Ran }) | Measure-Object -Sum).Sum
    $totAll = [int](@($areas | ForEach-Object { $_.Total }) | Measure-Object -Sum).Sum
    # FIX-6 (AUDIT-6B A6B-47): checks that ran for part of the PKI (some CAs) are counted apart from those that did not run at all.
    $partAll = [int]@($areas | ForEach-Object { @($_.Checks | Where-Object { $_.Counted -and $_.State -eq 'Partial' }) }).Count
    return [pscustomobject][ordered]@{
        SchemaVersion = $script:MspkiCoverageSchemaVersion
        State = $state; Completed = $completed; AdRead = $adRead; ChecksRan = $ranAll; ChecksTotal = $totAll; ChecksPartial = $partAll
        Text = $(if ($state -eq 'Full') { 'Every check this tool makes ran ({0} of {0}).' -f $totAll } elseif ($partAll -gt 0) { '{0} of {1} checks ran; {2} more ran for part of the PKI.' -f $ranAll, $totAll, $partAll } else { '{0} of {1} checks ran.' -f $ranAll, $totAll })
        Reasons = [string[]]@($reasons)
        Cas = @($cas)
        Areas = @($areas)
        # FINISH-1 B1 (D27): the administrator-only checks that were not read, named, so a score that rests on fewer checks says so.
        AdminOnly = (Get-MspkiAdminOnlyGap -Findings $all)
    }
}

function ConvertTo-MspkiCoveragePluralWhy {
    # The reason one CA was not read, said for several CAs that share it.
    param([string]$Why)
    return ($Why -replace '^the CA host ', 'the CA hosts ' -replace '^the CA could', 'the CAs could' -replace '^the CA did not answer', 'the CAs did not answer' `
            -replace 'its service may be stopped, or its host refuses', 'their service may be stopped, or their hosts refuse' -replace 'on the CA host$', 'on the CA hosts')
}

function Format-MspkiCoverageRightWhy {
    <#
    .SYNOPSIS
    DAY-3 N2-1 (D64): the exact right a refused read needs, with the hosts or CAs it was refused on: "needs local Administrators on
    <host>" (the CA-side and NDES settings, read over remote management; the host is the finding's Endpoint, or its Target for a host
    finding) or "needs the Read permission on the CA <CA>" (the CA database). Pure.
    #>
    [CmdletBinding()]
    param([AllowEmptyCollection()][object[]]$Denied = @(), [ValidateSet('LocalAdmin', 'CaRead')][string]$Kind = 'LocalAdmin', [string]$Role = 'the host')
    $names = @($Denied | Where-Object { $null -ne $_ } | ForEach-Object {
            if ($Kind -eq 'CaRead') { $(if ($null -ne $_.PSObject.Properties['RelatedCA'] -and [string]$_.RelatedCA) { [string]$_.RelatedCA } else { [string]$_.Target }) }
            elseif ([string]$_.Category -eq 'CA' -and $null -ne $_.PSObject.Properties['Endpoint'] -and [string]$_.Endpoint) { [string]$_.Endpoint }
            elseif ([string]$_.Category -eq 'CA' -and [string]$_.Target) { 'the CA host of ' + [string]$_.Target }
            else { [string]$_.Target }
        } | Where-Object { $_ } | Sort-Object -Unique)
    if ($names.Count -eq 0) { return ('needs {0}' -f (Get-MspkiRightPhrase -Kind $Kind -Role $Role)) }
    if ($names.Count -eq 1) { return ('needs {0}' -f (Get-MspkiRightPhrase -Kind $Kind -Name $names[0])) }
    # Several: the right once, then every host or CA it is needed on.
    if ($Kind -eq 'CaRead') { return ('needs the Read permission on each of these CAs: {0}' -f ($names -join ', ')) }
    return ('needs local Administrators on each of these hosts: {0}' -f ($names -join ', '))
}

function Format-MspkiCoverageCount {
    param([int]$Count, [string]$Singular)
    if ($Count -eq 1) { return ('1 {0}' -f $Singular) }
    return ('{0} {1}s' -f $Count, $Singular)
}

function ConvertTo-MspkiCoverageBool {
    # A flag from results.json: a real boolean, or the text "True" / "False" (run parameters are written as text).
    param($Value)
    if ($Value -is [bool]) { return $Value }
    $s = ([string]$Value).Trim()
    if ($s -eq 'False' -or $s -eq '0' -or $s -eq '') { return $false }
    return $true
}
