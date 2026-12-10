# The PKI containers under CN=Public Key Services,CN=Services,<Configuration NC>, and the CA
# certificates published in Certification Authorities, AIA and NTAuthCertificates.

$script:MspkiPkiContainers = @(
    @{ Name = 'Enrollment Services';       Rdn = 'CN=Enrollment Services';       Kind = 'Container'; Source = 'AD:EnrollmentServices' }
    @{ Name = 'Certification Authorities'; Rdn = 'CN=Certification Authorities'; Kind = 'Container'; Source = 'AD:CertificationAuthorities' }
    @{ Name = 'AIA';                       Rdn = 'CN=AIA';                       Kind = 'Container'; Source = 'AD:AIA' }
    @{ Name = 'CDP';                       Rdn = 'CN=CDP';                       Kind = 'Container'; Source = 'AD:CDP' }
    @{ Name = 'Certificate Templates';     Rdn = 'CN=Certificate Templates';     Kind = 'Container'; Source = 'AD:CertificateTemplates' }
    @{ Name = 'OID';                       Rdn = 'CN=OID';                       Kind = 'Container'; Source = 'AD:OID' }
    @{ Name = 'KRA';                       Rdn = 'CN=KRA';                       Kind = 'Container'; Source = 'AD:KRA' }
    @{ Name = 'NTAuthCertificates';        Rdn = 'CN=NTAuthCertificates';        Kind = 'Object';    Source = 'AD:NTAuthCertificates' }
)

function Get-MspkiPkiContainer {
    <#
    .SYNOPSIS
    Checks that each PKI container exists and counts its child objects (one-level, names only).
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]$Context,
        [int]$TimeoutSeconds = 5
    )
    $findings = New-Object System.Collections.ArrayList
    $list = New-Object System.Collections.ArrayList
    $server = $Context.DomainController
    $t = [math]::Max(10, $TimeoutSeconds * 3)

    # Public Key Services itself: if it is missing, AD CS was never installed in this forest.
    $sw = (New-MspkiStopwatch)
    try {
        $null = @(Get-MspkiLdapObject -Server $server -BaseDN $Context.PksDN -Scope Base -Properties @('cn') -TimeoutSeconds $t)
        Add-MspkiMethodOutcome -Method 'AD:PublicKeyServices' -Outcome 'Success' -ElapsedMs $sw.ElapsedMilliseconds
    }
    catch {
        $ei = Get-MspkiErrorInfo $_
        Add-MspkiMethodOutcome -Method 'AD:PublicKeyServices' -Outcome $ei.Class -Detail $ei.Message -ElapsedMs $sw.ElapsedMilliseconds
        $f = New-MspkiErrorFinding -ErrorInfo $ei -Category 'ADContainer' -Role 'ADContainer' -Target 'Public Key Services' `
            -Endpoint $Context.PksDN -Sources 'AD:Configuration' -Action 'reading the Public Key Services container' `
            -NotFoundCode 'NOT_CONFIGURED' -Scope 'Local' `
            -Notes 'Without this container there are no Enterprise CAs, templates or AD-published CA certificates in this forest.'
        [void]$findings.Add($f)
        # Answered: a domain controller replied (the container is missing), as opposed to no directory answering at all.
        # ReadIssue (audit 4 L-7): a refused read (permission denied) is kept apart from a directory that could not be reached.
        $issue = $(if ($ei.Class -eq 'NotFound') { '' } elseif ($ei.Class -eq 'PermissionDenied') { 'Refused' } else { 'Unreachable' })
        return [pscustomobject]@{ Data = [pscustomobject]@{ PksExists = $false; Answered = ($ei.Class -eq 'NotFound'); ReadIssue = $issue; Containers = @() }; Findings = @($findings) }
    }

    foreach ($c in $script:MspkiPkiContainers) {
        $dn = '{0},{1}' -f $c.Rdn, $Context.PksDN
        $item = [ordered]@{ Name = $c.Name; DistinguishedName = $dn; Kind = $c.Kind; Exists = $null; ChildCount = $null;
                            WhenChanged = ''; Outcome = '' }
        $sw = (New-MspkiStopwatch)
        try {
            $base = @(Get-MspkiLdapObject -Server $server -BaseDN $dn -Scope Base -Properties @('cn', 'whenChanged', 'cACertificate') -TimeoutSeconds $t)
            $item.Exists = $true
            if ($base.Count -gt 0) { $item.WhenChanged = ConvertTo-MspkiIsoTime (Get-MspkiLdapValue -Record $base[0] -Name 'whenChanged') }
            if ($c.Kind -eq 'Container') {
                $kids = @(Get-MspkiLdapObject -Server $server -BaseDN $dn -Scope OneLevel -Properties @('cn') -TimeoutSeconds $t)
                $item.ChildCount = $kids.Count
                $what = '{0} child object(s)' -f $kids.Count
            }
            else {
                $item.ChildCount = (Get-MspkiLdapValues -Record $base[0] -Name 'cACertificate').Count
                $what = '{0} certificate(s) in cACertificate' -f $item.ChildCount
            }
            $item.Outcome = 'Success'
            Add-MspkiMethodOutcome -Method $c.Source -Outcome 'Success' -Detail $what -ElapsedMs $sw.ElapsedMilliseconds
            [void]$findings.Add((New-MspkiFinding -Category 'ADContainer' -Role 'ADContainer' -Target $c.Name -Endpoint $dn `
                -Status 'Information' -StatusCode 'OK' -Confidence 'Confirmed' -Sources $c.Source -Scope 'Local' `
                -Message ('{0}: present, {1}.' -f $c.Name, $what) -Layers @{ DiscoveryStatus = 'Pass' } `
                -Evidence @(('Distinguished name: {0}' -f $dn), ('whenChanged: {0}' -f $item.WhenChanged))))
        }
        catch {
            $ei = Get-MspkiErrorInfo $_
            $item.Outcome = $ei.Class
            if ($ei.Class -eq 'NotFound') { $item.Exists = $false }
            Add-MspkiMethodOutcome -Method $c.Source -Outcome $ei.Class -Detail $ei.Message -ElapsedMs $sw.ElapsedMilliseconds
            [void]$findings.Add((New-MspkiErrorFinding -ErrorInfo $ei -Category 'ADContainer' -Role 'ADContainer' -Target $c.Name `
                -Endpoint $dn -Sources $c.Source -Action ('reading the {0} container' -f $c.Name) `
                -NotFoundCode 'NOT_CONFIGURED' -Scope 'Local'))
        }
        [void]$list.Add([pscustomobject]$item)
    }
    return [pscustomobject]@{ Data = [pscustomobject]@{ PksExists = $true; Answered = $true; ReadIssue = ''; Containers = @($list) }; Findings = @($findings) }
}

function Test-MspkiLdapCrlValue {
    <#
    .SYNOPSIS
    True when one value of a CRL attribute (certificateRevocationList, deltaRevocationList) holds more than a byte: a CA without delta
    CRLs keeps a one-byte placeholder in AD, which is not a CRL.
    #>
    [CmdletBinding()]
    param([AllowNull()][AllowEmptyCollection()][object[]]$Values = @())
    foreach ($v in @($Values)) {
        if ($v -is [byte[]] -and $v.Length -gt 1) { return $true }
        if ($v -is [string] -and $v.Length -gt 1) { return $true }
    }
    return $false
}

function Get-MspkiAdCdpObject {
    <#
    .SYNOPSIS
    The CRL objects (cRLDistributionPoint) under CN=CDP in the Configuration partition: one per CA key, holding the base and delta CRL
    the CA publishes to AD. Any authenticated user may read them, so they are checked even when a CA itself cannot be read (test round
    0, B-4).

    .OUTPUTS
    Data: list of { DistinguishedName, Name (the object's cn, the CA name with an optional "(n)" key index), CAName (cn without the
    index), KeyIndex, HostName (the parent container, the CA's host short name), HasBase, HasDelta }. Findings: a read failure only.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Context, [int]$TimeoutSeconds = 5)
    $dn = 'CN=CDP,{0}' -f $Context.PksDN
    $t = [math]::Max(10, $TimeoutSeconds * 3)
    $sw = (New-MspkiStopwatch)
    try {
        $rows = @(Get-MspkiLdapObject -Server $Context.DomainController -BaseDN $dn -Scope Subtree -Filter '(objectClass=cRLDistributionPoint)' `
            -Properties @('cn', 'distinguishedName', 'certificateRevocationList', 'deltaRevocationList') -TimeoutSeconds $t)
        $list = foreach ($r in $rows) {
            $cn = [string](Get-MspkiLdapValue -Record $r -Name 'cn')
            $odn = [string](Get-MspkiLdapValue -Record $r -Name 'distinguishedName')
            if (-not $cn -or -not $odn) { continue }
            $ca = $cn; $idx = 0
            if ($cn -match '^(.*)\((\d+)\)$') { $ca = $Matches[1]; $idx = [int]$Matches[2] }
            # FIX-15 (C3-05): a CA name may hold an escaped comma (RFC 4514), so the first name is read escape by escape.
            $parent = ''; if ($odn -match '^CN=(?:\\.|[^,\\])+,CN=((?:\\.|[^,\\])+),CN=CDP,') { $parent = $Matches[1] }
            [pscustomobject]@{ DistinguishedName = $odn; Name = $cn; CAName = $ca; KeyIndex = $idx; HostName = $parent
                # A CA without delta CRLs keeps an empty placeholder value (one zero byte) in AD: only a value with content is a CRL.
                HasBase = (Test-MspkiLdapCrlValue -Values (Get-MspkiLdapValues -Record $r -Name 'certificateRevocationList'))
                HasDelta = (Test-MspkiLdapCrlValue -Values (Get-MspkiLdapValues -Record $r -Name 'deltaRevocationList')) }
        }
        Add-MspkiMethodOutcome -Method 'AD:CDP:Objects' -Outcome 'Success' -Detail ('{0} CRL object(s)' -f @($list).Count) -ElapsedMs $sw.ElapsedMilliseconds
        return [pscustomobject]@{ Data = @($list); Findings = @() }
    }
    catch {
        $ei = Get-MspkiErrorInfo $_
        Add-MspkiMethodOutcome -Method 'AD:CDP:Objects' -Outcome $ei.Class -Detail $ei.Message -ElapsedMs $sw.ElapsedMilliseconds
        $f = New-MspkiErrorFinding -ErrorInfo $ei -Category 'ADContainer' -Role 'ADContainer' -Target 'CDP' -Endpoint $dn -Sources 'AD:CDP' `
            -Action 'reading the CRL objects in the CDP container' -NotFoundCode 'NOT_CONFIGURED' -Scope 'Local'
        return [pscustomobject]@{ Data = @(); Findings = @($f) }
    }
}

function Get-MspkiAdCACertificate {
    <#
    .SYNOPSIS
    Reads the CA certificates published in Certification Authorities, AIA and NTAuthCertificates.

    .OUTPUTS
    Data: list of entries { Source, ObjectName, Certificate }. Findings: read failures and values that
    are not certificates.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]$Context,
        [int]$TimeoutSeconds = 5
    )
    $findings = New-Object System.Collections.ArrayList
    $entries = New-Object System.Collections.ArrayList
    $server = $Context.DomainController
    $t = [math]::Max(10, $TimeoutSeconds * 3)
    $sources = @(
        @{ Name = 'Certification Authorities'; Rdn = 'CN=Certification Authorities'; Scope = 'OneLevel'
           Filter = '(objectClass=certificationAuthority)'; Source = 'AD:CertificationAuthorities' }
        @{ Name = 'AIA'; Rdn = 'CN=AIA'; Scope = 'OneLevel'
           Filter = '(objectClass=certificationAuthority)'; Source = 'AD:AIA' }
        @{ Name = 'NTAuthCertificates'; Rdn = 'CN=NTAuthCertificates'; Scope = 'Base'
           Filter = '(objectClass=*)'; Source = 'AD:NTAuthCertificates' }
    )
    foreach ($s in $sources) {
        $dn = '{0},{1}' -f $s.Rdn, $Context.PksDN
        $sw = (New-MspkiStopwatch)
        try {
            $recs = @(Get-MspkiLdapObject -Server $server -BaseDN $dn -Scope $s.Scope -Filter $s.Filter `
                -Properties @('cn', 'cACertificate', 'distinguishedName') -TimeoutSeconds $t)
            $n = 0
            foreach ($r in $recs) {
                $obj = [string](Get-MspkiLdapValue -Record $r -Name 'cn')
                foreach ($raw in (Get-MspkiLdapValues -Record $r -Name 'cACertificate')) {
                    try {
                        $cert = New-MspkiCertificate -Bytes ([byte[]]$raw)
                        [void]$entries.Add([pscustomobject]@{ Source = $s.Source; ObjectName = $obj; Certificate = $cert })
                        $n++
                    }
                    catch {
                        [void]$findings.Add((New-MspkiFinding -Category 'ADContainer' -Role 'ADContainer' -Target $obj `
                            -Endpoint $dn -Status 'Warning' -StatusCode 'CONTENT_WRONG_TYPE' -Confidence 'Referenced' `
                            -Sources $s.Source -Scope 'Local' -Layers @{ DiscoveryStatus = 'Pass'; ContentStatus = 'Fail' } `
                            -Message ('A cACertificate value on {0} in {1} is not a readable certificate.' -f $obj, $s.Name) `
                            -Evidence @(('Error: {0}' -f (Get-MspkiErrorInfo $_).Message))))
                    }
                }
            }
            Add-MspkiMethodOutcome -Method ($s.Source + ':cACertificate') -Outcome 'Success' `
                -Detail ('{0} certificate(s)' -f $n) -ElapsedMs $sw.ElapsedMilliseconds
        }
        catch {
            $ei = Get-MspkiErrorInfo $_
            Add-MspkiMethodOutcome -Method ($s.Source + ':cACertificate') -Outcome $ei.Class -Detail $ei.Message -ElapsedMs $sw.ElapsedMilliseconds
            # A missing container is already reported by Get-MspkiPkiContainer.
            if ($ei.Class -ne 'NotFound') {
                [void]$findings.Add((New-MspkiErrorFinding -ErrorInfo $ei -Category 'ADContainer' -Role 'ADContainer' `
                    -Target $s.Name -Endpoint $dn -Sources $s.Source -Scope 'Local' `
                    -Action ('reading CA certificates from {0}' -f $s.Name)))
            }
        }
    }
    return [pscustomobject]@{ Data = @($entries); Findings = @($findings) }
}
