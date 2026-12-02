# "Which CA serves what" (REQUIREMENTS CT-01 to CT-04): one row per certificate template, one column per Enterprise CA. Pure functions over
# the inventory and the findings; nothing is read or written here. Works for a normal domain user: the AD lists (Enrollment Services,
# certificateTemplates) are readable by every authenticated user and give Referenced cells; the CA's own list (GetCAProperty, the request
# interface the run already uses) is added when the CA answered and gives Confirmed cells.

$script:MspkiMatrixCellText = @{
    Confirmed  = 'Published (the CA confirms)'
    Referenced = 'Published (AD says so; the CA was not read)'
    AdOnly     = 'AD lists it, the CA does not offer it'
    CaOnly     = 'The CA offers it, AD does not list it'
    None       = ''
}
$script:MspkiAutoEnrollGuid = 'a05b8cc2-17bc-4802-a710-e7c15ab866a2'

function Test-MspkiAceAutoEnroll {
    # True when an Allow ACE (not inherit-only) grants the Autoenroll extended right: full control, all extended rights, or the Autoenroll GUID.
    param([Parameter(Mandatory = $true)]$Ace)
    if ($Ace.Type -ne 'Allow' -or $Ace.InheritOnly) { return $false }
    $m = [int64]$Ace.Mask
    if ((($m -band 0x10000000) -ne 0) -or (($m -band 0xF01FF) -eq 0xF01FF)) { return $true }
    if (($m -band 0x100) -eq 0) { return $false }
    return ([string]$Ace.ObjectType -eq '' -or ([string]$Ace.ObjectType).ToLowerInvariant() -eq $script:MspkiAutoEnrollGuid)
}

function Get-MspkiTemplateRightSummary {
    <#
    .SYNOPSIS
    Who may enroll (or auto-enroll) from a template, summarised: the broad groups by their well-known name, every other principal only as a
    count. No account name and no SID goes into the summary (results.json keeps named principals out, audit 2 L3). Deny entries are
    mentioned, not subtracted: effective access is not computed.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Template, [Parameter(Mandatory = $true)][ValidateSet('Enroll', 'AutoEnroll')][string]$Right)
    if ([string]$Template.AclError -or $null -eq $Template.PSObject.Properties['Acl']) { return 'not read (the security descriptor was not returned to this account)' }
    $broad = New-Object System.Collections.ArrayList
    $admins = New-Object System.Collections.ArrayList
    $others = @{}
    $deny = 0
    foreach ($a in @($Template.Acl | Where-Object { $null -ne $_ })) {
        $grant = $false
        if ($Right -eq 'Enroll') { $grant = Test-MspkiAceGrant -Ace $a -Right Enroll } else { $grant = Test-MspkiAceAutoEnroll -Ace $a }
        if (-not $grant) {
            if ($a.Type -eq 'Deny' -and -not $a.InheritOnly) {
                $covers = $false
                if ($Right -eq 'Enroll') { $covers = Test-MspkiAceGrant -Ace $a -Right Enroll -AnyType } else { $covers = Test-MspkiAceAutoEnroll -Ace ([pscustomobject]@{ Type = 'Allow'; InheritOnly = $false; Mask = $a.Mask; ObjectType = $a.ObjectType }) }
                if ($covers) { $deny++ }
            }
            continue
        }
        $label = Get-MspkiBroadPrincipal -Sid ([string]$a.Sid)
        $adminLabel = Get-MspkiAdminGroupName -Sid ([string]$a.Sid)
        if ($label) { if (-not $broad.Contains($label)) { [void]$broad.Add($label) } }
        elseif ($adminLabel) { if (-not $admins.Contains($adminLabel)) { [void]$admins.Add($adminLabel) } }
        else { $others[[string]$a.Sid] = $true }
    }
    $parts = @($broad | Sort-Object)
    # B2-04 (FIX-5 B4): well-known administrator groups are named (they are groups, not accounts), so a template that only they can
    # auto-enroll from no longer reads as if "other accounts" could.
    if ($admins.Count -gt 0) {
        $an = @($admins | Sort-Object)
        $list = $(if ($an.Count -eq 1) { $an[0] } elseif ($an.Count -eq 2) { '{0} and {1}' -f $an[0], $an[1] } else { '{0} and {1}' -f (($an[0..($an.Count - 2)]) -join ', '), $an[-1] })
        $parts += ('{0} ({1})' -f $list, $(if ($an.Count -eq 1) { 'an administrator group' } else { 'administrator groups' }))
    }
    if ($others.Count -gt 0) { $parts += ('{0} other account(s) or group(s)' -f $others.Count) }
    if ($parts.Count -eq 0) { $text = 'nobody (no Allow entry grants it)' } else { $text = $parts -join ', ' }
    if ($deny -gt 0) { $text += ('; {0} Deny entr{1} also present (effective access not computed)' -f $deny, $(if ($deny -eq 1) { 'y is' } else { 'ies are' })) }
    return $text
}

function Get-MspkiTemplateMatrix {
    <#
    .SYNOPSIS
    Builds the CA and template matrix: { TemplatesRead; CAs; Templates; Counts }. Each template row carries its facts (CT-02), one cell per
    Enterprise CA (state Confirmed, Referenced, AdOnly, CaOnly or None, with a text) and links to its non-passing findings by Id and Key.
    #>
    [CmdletBinding()]
    param([AllowNull()]$Inventory, [AllowEmptyCollection()][object[]]$Findings = @())
    $out = [pscustomobject][ordered]@{ TemplatesRead = $false; CAs = @(); Templates = @(); Counts = [pscustomobject][ordered]@{ Templates = 0; CAs = 0; PublishedNowhere = 0; CAsPublishingNothing = 0; Disagreements = 0; MissingObjects = 0 } }
    if ($null -eq $Inventory) { return $out }
    $out.TemplatesRead = ($Inventory.TemplatesRead -eq $true)
    $cas = @($Inventory.EnterpriseCAs | Where-Object { $_ -and $_.Name })
    # Per CA: the two lists, lower-cased.
    $lists = @{}
    $caRows = New-Object System.Collections.ArrayList
    foreach ($ca in $cas) {
        $ad = @{}; foreach ($n in @($ca.Templates | Where-Object { $_ })) { $ad[([string]$n).ToLowerInvariant()] = [string]$n }
        $caRead = $false; $own = @{}
        if ($null -ne $ca.Properties -and $null -ne $ca.Properties.PSObject.Properties['Templates']) {
            $caRead = $true
            foreach ($t in @($ca.Properties.Templates | Where-Object { $_ -and $_.Name })) { $own[([string]$t.Name).ToLowerInvariant()] = [string]$t.Name }
        }
        $lists[[string]$ca.Name] = @{ AD = $ad; CA = $own; CaRead = $caRead }
        $dis = 0
        if ($caRead) { $dis = @($ad.Keys | Where-Object { -not $own.ContainsKey($_) }).Count + @($own.Keys | Where-Object { -not $ad.ContainsKey($_) }).Count }
        $nothing = ($ad.Count -eq 0 -and (-not $caRead -or $own.Count -eq 0))
        [void]$caRows.Add([pscustomobject][ordered]@{
            Name = [string]$ca.Name; Config = [string]$ca.Config; ListSource = $(if ($caRead) { 'AD and the CA' } else { 'AD only (the CA was not read)' })
            AdCount = $ad.Count; CaCount = $(if ($caRead) { $own.Count } else { $null }); Disagreements = $dis; PublishesNothing = $nothing
        })
    }
    # Every template object, plus any published name that has no object.
    $objects = [ordered]@{}
    foreach ($t in @($Inventory.Templates | Where-Object { $_ -and $_.Name })) { $objects[([string]$t.Name).ToLowerInvariant()] = $t }
    $names = [ordered]@{}
    foreach ($k in $objects.Keys) { $names[$k] = [string]$objects[$k].Name }
    foreach ($cn in $lists.Keys) { foreach ($side in 'AD', 'CA') { foreach ($k in $lists[$cn][$side].Keys) { if (-not $names.Contains($k)) { $names[$k] = [string]$lists[$cn][$side][$k] } } } }
    # Non-passing template findings, by template name.
    $risk = @{}
    foreach ($f in @($Findings | Where-Object { $null -ne $_ -and $_.Category -eq 'Template' -and $_.Status -in @('Fail', 'Warning', 'Error') })) {
        $k = ([string]$f.Target).ToLowerInvariant()
        if (-not $risk.ContainsKey($k)) { $risk[$k] = New-Object System.Collections.ArrayList }
        $key = ''; if ($null -ne $f.PSObject.Properties['Key']) { $key = [string]$f.Key }
        [void]$risk[$k].Add([pscustomobject][ordered]@{ Id = [string]$f.Id; Key = $key; Status = [string]$f.Status; StatusCode = [string]$f.StatusCode; Message = [string]$f.Message })
    }
    $rows = New-Object System.Collections.ArrayList
    foreach ($k in ($names.Keys | Sort-Object)) {
        $t = $null; if ($objects.Contains($k)) { $t = $objects[$k] }
        $cells = New-Object System.Collections.ArrayList
        $on = 0
        foreach ($ca in $cas) {
            $l = $lists[[string]$ca.Name]
            $inAd = $l.AD.ContainsKey($k); $inCa = $l.CA.ContainsKey($k)
            $state = 'None'
            if ($l.CaRead) {
                if ($inAd -and $inCa) { $state = 'Confirmed' } elseif ($inAd) { $state = 'AdOnly' } elseif ($inCa) { $state = 'CaOnly' }
            }
            elseif ($inAd) { $state = 'Referenced' }
            if ($state -ne 'None') { $on++ }
            [void]$cells.Add([pscustomobject][ordered]@{ CA = [string]$ca.Name; State = $state; Text = $script:MspkiMatrixCellText[$state] })
        }
        $row = [ordered]@{ Name = [string]$names[$k]; ObjectFound = $null; DisplayName = ''; SchemaVersion = $null; Oid = ''; Purposes = ''; Validity = ''; Renewal = ''
            SubjectFrom = ''; ManagerApproval = $null; RaSignatures = $null; MinimalKeySize = $null; Enroll = ''; AutoEnroll = ''; AclRead = $null; KeyBasedRenewal = $null
            PublishedOn = $on; Cells = @($cells); Risks = @() }
        if ($out.TemplatesRead) { $row.ObjectFound = ($null -ne $t) }
        if ($null -ne $t) {
            $fact = Get-MspkiTemplateFact -Template $t
            $row.DisplayName = [string]$t.DisplayName
            $row.SchemaVersion = [int]$t.SchemaVersion
            $row.Oid = [string]$t.Oid
            $row.Purposes = $(if ($fact.NoEku) { 'any purpose (the template has no EKU)' } else { $fact.EkuText })
            if ($null -ne $t.PSObject.Properties['ValidityText']) { $row.Validity = [string]$t.ValidityText; $row.Renewal = [string]$t.RenewalText }
            # BUILD-4 E4 (C3-07): CT_FLAG_ALLOW_PREVIOUS_APPROVAL_KEYBASEDRENEWAL_VALIDATE_REENROLLMENT (msPKI-Enrollment-Flag 0x10000):
            # a valid existing certificate of this template approves a re-enrolment (key-based renewal, for example through a CES).
            $row.KeyBasedRenewal = ((([int64](0 + $t.EnrollmentFlag)) -band 0x10000) -ne 0)
            if ($row.KeyBasedRenewal) { $row.Renewal = (@(@($row.Renewal) + 'key-based renewal allowed (a valid existing certificate approves re-enrolment)') | Where-Object { $_ }) -join '; ' }
            if (@($fact.Supplies).Count -gt 0) { $row.SubjectFrom = ('the request (the enrollee supplies the {0})' -f (@($fact.Supplies | ForEach-Object { ($_ -split ' \(')[0] }) -join ' and ')) }
            else { $row.SubjectFrom = 'built from Active Directory' }
            $row.ManagerApproval = [bool]$fact.ManagerApproval
            $row.RaSignatures = [int]$fact.RaSignatures
            if ($null -ne $t.PSObject.Properties['MinimalKeySize']) { $row.MinimalKeySize = [int]$t.MinimalKeySize }
            $row.Enroll = Get-MspkiTemplateRightSummary -Template $t -Right Enroll
            $row.AutoEnroll = Get-MspkiTemplateRightSummary -Template $t -Right AutoEnroll
            $row.AclRead = (-not [string]$t.AclError -and $null -ne $t.PSObject.Properties['Acl'])
        }
        if ($risk.ContainsKey($k)) { $row.Risks = @($risk[$k]) }
        [void]$rows.Add([pscustomobject]$row)
    }
    $out.CAs = @($caRows)
    $out.Templates = @($rows)
    $out.Counts.Templates = $rows.Count
    $out.Counts.CAs = $caRows.Count
    $out.Counts.PublishedNowhere = @($rows | Where-Object { $_.PublishedOn -eq 0 }).Count
    $out.Counts.CAsPublishingNothing = @($caRows | Where-Object { $_.PublishesNothing }).Count
    $out.Counts.Disagreements = [int](@($caRows | Measure-Object -Property Disagreements -Sum).Sum)
    $out.Counts.MissingObjects = @($rows | Where-Object { $_.ObjectFound -eq $false }).Count
    return $out
}

function ConvertTo-MspkiTemplateMatrixCsv {
    <#
    .SYNOPSIS
    The CSV text of template-matrix.csv: one row per template, the template facts, then one column per CA with the cell text. Same quoting
    and formula neutralisation as findings.csv.
    #>
    [CmdletBinding()]
    param([AllowNull()]$Matrix)
    $sb = New-Object System.Text.StringBuilder
    $cas = @(); if ($null -ne $Matrix) { $cas = @($Matrix.CAs | ForEach-Object { [string]$_.Name }) }
    $head = @('Template', 'Display name', 'Schema version', 'Object in AD', 'Purposes', 'Validity', 'Renewal', 'Subject from', 'Manager approval', 'Authorised signatures',
        'Minimum key size', 'May enroll', 'May auto-enroll', 'Published on (CAs)', 'Findings') + @($cas | ForEach-Object { 'CA: ' + $_ })
    [void]$sb.Append((($head | ForEach-Object { ConvertTo-MspkiCsvField $_ }) -join ',')).Append("`r`n")
    if ($null -eq $Matrix) { return $sb.ToString() }
    $yn = { param($v) if ($null -eq $v) { '' } elseif ($v) { 'yes' } else { 'no' } }
    foreach ($r in @($Matrix.Templates)) {
        $cellText = @{}; foreach ($c in @($r.Cells)) { $cellText[[string]$c.CA] = [string]$c.Text }
        $vals = @($r.Name, $r.DisplayName, $r.SchemaVersion, (& $yn $r.ObjectFound), $r.Purposes, $r.Validity, $r.Renewal, $r.SubjectFrom, (& $yn $r.ManagerApproval), $r.RaSignatures,
            $r.MinimalKeySize, $r.Enroll, $r.AutoEnroll, $r.PublishedOn, (@($r.Risks | ForEach-Object { '{0} {1} {2}' -f $_.Id, $_.Status, $_.StatusCode }) -join '; ')) + @($cas | ForEach-Object { $cellText[$_] })
        [void]$sb.Append((($vals | ForEach-Object { ConvertTo-MspkiCsvField $_ }) -join ',')).Append("`r`n")
    }
    return $sb.ToString()
}
