# CA-side settings (FIX-2 B1, owner decision D11): judges what Get-MspkiCaConfiguration read from each Enterprise CA host.
# CA auditing (AuditFilter), ESC6 (EDITF_ATTRIBUTESUBJECTALTNAME2), ESC11 (IF_ENFORCEENCRYPTICERTREQUEST), ESC16 (the SID security
# extension in DisableExtensionList) and ESC7 (Manage CA / Issue and Manage Certificates in the CA's own permissions).
# Pure apart from SID-to-name lookups (cached, budgeted). Every value is a direct read: Confirmed. Whether a delegated right is
# intended cannot be read: such findings are ReviewRequired.

# Bit and category of the CA audit filter, in order (an array: an ordered dictionary indexed by an integer reads by position).
$script:MspkiCaAuditBits = @(
    @(1, 'start and stop of Certificate Services'),
    @(2, 'back up and restore of the CA database'),
    @(4, 'certificate requests and issuance'),
    @(8, 'revocation and CRL publication'),
    @(16, 'changes to CA security'),
    @(32, 'key archival and recovery'),
    @(64, 'changes to CA configuration')
)
$script:MspkiEditfSan2 = 0x00040000           # EDITF_ATTRIBUTESUBJECTALTNAME2
$script:MspkiEditfRenewOnBehalf = 0x04000000   # EDITF_ENABLERENEWONBEHALFOF (BUILD-3 C3-17: key-based renewal through CES)
$script:MspkiIfEnforceEncrypt = 0x00000200    # IF_ENFORCEENCRYPTICERTREQUEST
$script:MspkiSidExtensionOid = '1.3.6.1.4.1.311.25.2'
$script:MspkiCaRightManage = 0x1              # CA_ACCESS_ADMIN (Manage CA)
$script:MspkiCaRightOfficer = 0x2             # CA_ACCESS_OFFICER (Issue and Manage Certificates)
$script:MspkiCaRightRead = 0x100               # CA_ACCESS_READ (Read; a renewal-only CES reads the CA configuration with it, BUILD-4 C3-18)

function Test-MspkiCaDefaultManager {
    # The principals that hold CA management rights on a default Enterprise CA: Administrators, Domain Admins, Enterprise Admins, SYSTEM.
    param([string]$Sid)
    if ($Sid -in @('S-1-5-32-544', 'S-1-5-18')) { return $true }
    return ($Sid -match '^S-1-5-21-\d+-\d+-\d+-(512|519)$')
}

function Get-MspkiCaPermissionEntry {
    <#
    .SYNOPSIS
    The Allow and Deny entries of a CA's own security descriptor (registry value Security) that carry Manage CA or Issue and Manage
    Certificates: { Sid; Name; Type (Allow/Deny); Rights (text); Mask; Broad; Default }. Empty for unreadable data.
    #>
    [CmdletBinding()]
    param([AllowNull()][byte[]]$Bytes)
    $out = New-Object System.Collections.ArrayList
    if ($null -eq $Bytes -or $Bytes.Length -lt 20) { return @() }
    try { $sd = New-Object System.Security.AccessControl.RawSecurityDescriptor -ArgumentList @($Bytes, 0) } catch { return @() }
    if ($null -eq $sd.DiscretionaryAcl) { return @() }
    foreach ($ace in $sd.DiscretionaryAcl) {
        if ($null -eq $ace.SecurityIdentifier) { continue }
        $mask = [int64]$ace.AccessMask
        $r = @()
        if ($mask -band $script:MspkiCaRightManage) { $r += 'Manage CA' }
        if ($mask -band $script:MspkiCaRightOfficer) { $r += 'Issue and Manage Certificates' }
        if ($r.Count -eq 0) { continue }
        $sid = [string]$ace.SecurityIdentifier.Value
        $type = $(if ([string]$ace.AceType -like 'AccessDenied*') { 'Deny' } else { 'Allow' })
        [void]$out.Add([pscustomobject][ordered]@{ Sid = $sid; Name = (Resolve-MspkiSid -Sid $sid); Type = $type; Rights = ($r -join ', '); Mask = $mask
                Broad = [bool](Get-MspkiBroadPrincipal -Sid $sid); Default = (Test-MspkiCaDefaultManager -Sid $sid) })
    }
    return @($out)
}

function Get-MspkiCaReadEntry {
    <#
    .SYNOPSIS
    The Allow and Deny entries of a CA's own security descriptor that carry the Read right (CA_ACCESS_READ): { Sid; Type }. Empty for
    unreadable data. BUILD-4 E4 (C3-18).
    #>
    [CmdletBinding()]
    param([AllowNull()][byte[]]$Bytes)
    $out = New-Object System.Collections.ArrayList
    if ($null -eq $Bytes -or $Bytes.Length -lt 20) { return @() }
    try { $sd = New-Object System.Security.AccessControl.RawSecurityDescriptor -ArgumentList @($Bytes, 0) } catch { return @() }
    if ($null -eq $sd.DiscretionaryAcl) { return @() }
    foreach ($ace in $sd.DiscretionaryAcl) {
        if ($null -eq $ace.SecurityIdentifier -or -not (([int64]$ace.AccessMask) -band $script:MspkiCaRightRead)) { continue }
        [void]$out.Add([pscustomobject][ordered]@{ Sid = [string]$ace.SecurityIdentifier.Value; Type = $(if ([string]$ace.AceType -like 'AccessDenied*') { 'Deny' } else { 'Allow' }) })
    }
    return @($out)
}

function Test-MspkiCaConfiguration {
    <#
    .SYNOPSIS
    Findings for one CA from its CA-side settings read (Get-MspkiCaConfiguration). Read: one finding per problem, one Pass for what is
    clean; not read: one finding that says why ("needs rights", no answer, -SkipNetwork, no such CA on the host).
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$CA, [Parameter(Mandatory = $true)]$Configuration)
    $c = $Configuration
    $name = [string]$CA.Name
    $hostName = [string]$c.HostName
    $role = 'Unknown'
    if ($null -ne $CA.PSObject.Properties['Properties'] -and $null -ne $CA.Properties -and $null -ne $CA.Properties.PSObject.Properties['CATypeName']) {
        $role = Get-MspkiCARoleFromType -CATypeName ([string]$CA.Properties.CATypeName)
    }
    $common = @{ Category = 'CA'; Role = $role; Target = $name; Endpoint = $hostName; RelatedCA = $name; Scope = 'Local'; Stage = 'Discovery'
        Sources = @('AD:EnrollmentServices', $script:MspkiCaConfigSource) }
    $what = 'auditing; ESC6, ESC7, ESC11, ESC16'
    $findings = New-Object System.Collections.ArrayList
    $keyPath = 'HKLM\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration\{0}' -f $name
    switch ([string]$c.Outcome) {
        'Skipped' {
            $why = $(if ([string]$c.Detail -eq '-SkipNetwork') { ' because -SkipNetwork was used' } else { ': ' + [string]$c.Detail })
            [void]$findings.Add((New-MspkiFinding @common -Status 'Skipped' -StatusCode 'NOT_APPLICABLE' -Confidence 'Confirmed' -Layers @{ DiscoveryStatus = 'Skipped' } `
                -Message ('The CA-side settings of {0} ({1}) were not read{2}.' -f $name, $what, $why)))
            return @($findings)
        }
        'Denied' {
            [void]$findings.Add((New-MspkiFinding @common -Status 'Skipped' -StatusCode 'PERMISSION_DENIED' -Confidence 'Confirmed' -Layers @{ DiscoveryStatus = 'PermissionDenied' } `
                -Message ('Needs rights: the CA-side settings of {0} ({1}) were not read: the CA host {2} refused this account remote management (WinRM) access. Reading them needs {3}.' -f $name, $what, $hostName, (Get-MspkiRightPhrase -Kind LocalAdmin -Name $hostName -Role 'the CA host')) `
                -Evidence @(('Read tried: WMI registry provider (StdRegProv) over WinRM on {0}, read-only; answer: {1}' -f $hostName, ([string]$c.Detail).TrimEnd('.'))) `
                -Notes ('Reading these settings needs {0} (remote management with WinRM and a read of the CA''s registry there). Nothing else in the run depends on it. These settings were not judged: this is neither a pass nor a fault.' -f (Get-MspkiRightPhrase -Kind LocalAdmin -Name $hostName -Role 'the CA host'))))
            return @($findings)
        }
        'NoAnswer' {
            # BUILD-3 F4 (C3-22): a host whose name does not exist is not a WinRM problem; the CA finding reports the DNS failure.
            if ([string]$c.Detail -match 'Cannot find the computer|No such host is known|could not be resolved|cannot be resolved') {
                [void]$findings.Add((New-MspkiFinding @common -Status 'Skipped' -StatusCode 'NOT_TESTED' -Confidence 'Confirmed' -Layers @{ DiscoveryStatus = 'Timeout' } `
                    -Message ('The CA-side settings of {0} ({1}) could not be read: the CA host {2} was not found: its name does not resolve.' -f $name, $what, $hostName) `
                    -Evidence @(('Read tried: WMI registry provider (StdRegProv) on {0}; answer: {1}' -f $hostName, ([string]$c.Detail).TrimEnd('.'))) `
                    -Notes 'These settings were not judged. The finding for this CA reports that its host does not resolve.'))
                return @($findings)
            }
            [void]$findings.Add((New-MspkiFinding @common -Status 'Skipped' -StatusCode 'NOT_TESTED' -Confidence 'Confirmed' -Layers @{ DiscoveryStatus = 'Timeout' } `
                -Message ('The CA-side settings of {0} ({1}) could not be read: remote management (WinRM) on the CA host {2} did not answer.' -f $name, $what, $hostName) `
                -Evidence @(('Read tried: WMI registry provider (StdRegProv) over WinRM on {0}; answer: {1}' -f $hostName, ([string]$c.Detail).TrimEnd('.'))) `
                -Notes 'These settings were not judged. WinRM (TCP 5985) is on by default on Windows Server; a firewall or a policy may close it.'))
            return @($findings)
        }
        'NoCaKey' {
            [void]$findings.Add((New-MspkiFinding @common -Status 'Warning' -StatusCode 'CONFIG_MISMATCH' -Confidence 'Confirmed' -Severity 'Medium' -Layers @{ DiscoveryStatus = 'Warning' } `
                -Message ('The CA host {0} has no Certification Authority named {1} in its configuration, although the Enrollment Services object in AD names this host for it.' -f $hostName, $name) `
                -Evidence @(('Registry key not found: {0} on {1}' -f $keyPath, $hostName), ('Active CA on that host: {0}' -f $(if ($c.ActiveCa) { $c.ActiveCa } else { 'none' })))))
            return @($findings)
        }
        'Read' { }
        default {
            [void]$findings.Add((New-MspkiErrorFinding -ErrorInfo (New-MspkiErrorInfo -Class 'Error' -Message ([string]$c.Detail)) -Category 'CA' -Target $name -Endpoint $hostName `
                -RelatedCA $name -Sources @('AD:EnrollmentServices', $script:MspkiCaConfigSource) -Scope 'Local' -Action 'reading the CA-side settings on the CA host'))
            return @($findings)
        }
    }
    $readEv = 'Read from {0} in this run (WMI StdRegProv over WinRM, read-only): {1}' -f $hostName, $keyPath
    $clean = New-Object System.Collections.ArrayList
    # FIX-5 B6: the raw values behind each clean check go to the Pass's evidence, not into its message.
    $cleanEv = New-Object System.Collections.ArrayList
    # FIX-6 (D23): the cause each CA-side repair script fixes is confirmed on the finding just added: the value was read on the CA host.
    $stamp = { param([string]$Cause, [string]$Ev) Add-MspkiConfirmedCause -Finding $findings[$findings.Count - 1] -Cause $Cause -Evidence $Ev }
    $msPolicy = ([string]$c.PolicyModule -eq 'CertificateAuthority_MicrosoftDefault.Policy')
    # Auditing.
    $af = $null; if ($c.AuditFilterRead) { $af = [int64]$c.AuditFilter }
    $afText = $(if ($c.AuditFilterMissing -or $null -eq $af) { 'not set' } else { '{0} (0x{0:X})' -f $af })
    $missing = @($script:MspkiCaAuditBits | Where-Object { $null -eq $af -or -not ($af -band [int64]$_[0]) } | ForEach-Object { [string]$_[1] })
    $auditNote = 'The CA writes its audit events only when the Windows audit policy "Audit Certification Services" (Object Access) is also on for Success and Failure on the CA host. That policy cannot be read from here; check it on the CA host with: auditpol /get /subcategory:"Certification Services".'
    if (-not $c.AuditFilterRead -and -not $c.AuditFilterMissing) {
        # FIX-6 (AUDIT-6B A6B-39): a value that could not be read is not a value that is not set.
        [void]$findings.Add((New-MspkiFinding @common -Status 'Skipped' -StatusCode 'NOT_TESTED' -Confidence 'Confirmed' -Rule 'ca-audit-not-read' -Layers @{ DiscoveryStatus = 'Skipped' } `
            -Message ('CA auditing on {0} was not judged: its audit filter could not be read on the CA host (the registry provider did not return that one value).' -f $name) `
            -Evidence @($readEv, 'AuditFilter: not read') -Notes $auditNote))
    }
    elseif ($null -eq $af -or $af -eq 0) {
        [void]$findings.Add((New-MspkiFinding @common -Status 'Warning' -StatusCode 'NOT_CONFIGURED' -Confidence 'Confirmed' -Severity 'Medium' -Layers @{ DiscoveryStatus = 'Pass' } `
            -Message ('CA auditing is off on {0}: its audit filter is {1}, so the CA records no audit events for certificate requests, issuance, revocation, or changes to its security and configuration.' -f $name, $afText) `
            -Evidence @($readEv, ('AuditFilter: {0}' -f $afText)) -Notes $auditNote))
        & $stamp -Cause 'ca-audit-filter-incomplete' -Ev ('The audit filter of {0} was read on {1} in this run: {2}.' -f $name, $hostName, $afText)
    }
    elseif ($missing.Count -gt 0) {
        [void]$findings.Add((New-MspkiFinding @common -Status 'Warning' -StatusCode 'NOT_CONFIGURED' -Confidence 'Confirmed' -Severity 'Low' -Layers @{ DiscoveryStatus = 'Pass' } `
            -Message ('CA auditing on {0} covers only part of the CA events (audit filter {1}); not audited: {2}.' -f $name, $afText, ($missing -join '; ')) `
            -Evidence @($readEv, ('AuditFilter: {0}' -f $afText)) -Notes $auditNote))
        & $stamp -Cause 'ca-audit-filter-incomplete' -Ev ('The audit filter of {0} was read on {1} in this run: {2}; not audited: {3}.' -f $name, $hostName, $afText, ($missing -join '; '))
    }
    else {
        # FIX-6 (AUDIT-6B A6B-25): the CA's own filter is complete; the Windows audit policy that must also be on was not read.
        # FIX-15 (owner decision D62, CHECK-3A C3-06): so "CA auditing" is not a Pass: it is its own finding, "Partly checked", naming the
        # half that was not read. Information, an administrator-only check: it never changes the exit code (D19, D27).
        [void]$findings.Add((New-MspkiFinding @common -Status 'Information' -StatusCode 'NOT_TESTED' -Confidence 'Confirmed' -Rule 'ca-audit-partly-checked' -Layers @{ DiscoveryStatus = 'Pass' } `
            -Message ('Partly checked: CA auditing on {0}: its audit filter selects every CA event category ({1}); not read: the Windows audit policy "Audit Certification Services" on the CA host, which must also be on for the CA to write its audit events.' -f $name, $afText) `
            -Evidence @($readEv, ('AuditFilter: {0}' -f $afText), 'Not read: the Windows audit policy of the CA host (Object Access: Audit Certification Services, Success and Failure); this tool does not read the local security policy of a host. To check it on the CA host (read only): auditpol /get /subcategory:"Certification Services".') -Notes $auditNote))
    }
    # ESC6.
    if ($c.EditFlagsRead) {
        $ef = [int64]$c.EditFlags
        if ($ef -band $script:MspkiEditfSan2) {
            [void]$findings.Add((New-MspkiFinding @common -Status 'Fail' -StatusCode 'CONFIG_RISK' -Confidence 'Confirmed' -Severity 'High' -Layers @{ DiscoveryStatus = 'Pass' } `
                -Message ('{0} accepts subject alternative names from request attributes (policy flag EDITF_ATTRIBUTESUBJECTALTNAME2 is set): review pattern ESC6.' -f $name) `
                -Evidence @($readEv, ('Policy module: {0}; EditFlags: 0x{1:X} (EDITF_ATTRIBUTESUBJECTALTNAME2 = 0x40000 set)' -f $c.PolicyModule, $ef)) `
                -Notes 'With this flag any requester can name any identity in a request for any template that allows enrollment and client authentication. Since the May 2022 updates (KB5014754) strong certificate mapping limits sign-in abuse on domain controllers in Full Enforcement mode, but the flag still lets certificates carry names the template does not allow.'))
            if ($msPolicy) { & $stamp -Cause 'ca-esc6-flag-set' -Ev ('The policy flags of {0} (Microsoft default policy module) were read on {1} in this run: EditFlags 0x{2:X}, EDITF_ATTRIBUTESUBJECTALTNAME2 set.' -f $name, $hostName, $ef) }
        }
        else { [void]$clean.Add('ESC6: the CA does not accept subject alternative names from request attributes (EDITF_ATTRIBUTESUBJECTALTNAME2 is not set)'); [void]$cleanEv.Add(('Policy module: {0}; EditFlags: 0x{1:X}' -f $c.PolicyModule, $ef)) }
        # BUILD-3 C3-17: a CES published for key-based renewal needs the CA to accept renewals on behalf of another subject.
        $kbrUrls = @()
        if ($null -ne $CA.PSObject.Properties['EnrollmentServers']) { $kbrUrls = @($CA.EnrollmentServers | Where-Object { $null -ne $_ -and $null -ne $_.PSObject.Properties['KeyBasedRenewal'] -and $_.KeyBasedRenewal -eq $true } | ForEach-Object { [string]$_.Url }) }
        if ($kbrUrls.Count -gt 0) {
            if ($ef -band $script:MspkiEditfRenewOnBehalf) { [void]$clean.Add('key-based renewal: the CA accepts renewals on behalf of another subject (EDITF_ENABLERENEWONBEHALFOF), which the published key-based-renewal CES needs') }
            else {
                [void]$findings.Add((New-MspkiFinding @common -Status 'Warning' -StatusCode 'CONFIG_MISMATCH' -Confidence 'Confirmed' -Severity 'Medium' -Layers @{ DiscoveryStatus = 'Pass' } `
                    -Message ('{0} has a CES published for key-based renewal, but the CA does not accept renewals on behalf of another subject (policy flag EDITF_ENABLERENEWONBEHALFOF is not set): every key-based renewal through it fails.' -f $name) `
                    -Evidence @(@($readEv, ('Policy module: {0}; EditFlags: 0x{1:X} (EDITF_ENABLERENEWONBEHALFOF = 0x4000000 not set)' -f $c.PolicyModule, $ef)) + @($kbrUrls | ForEach-Object { 'Key-based renewal CES published on the CA''s Enrollment Services object: ' + $_ })) `
                    -Notes 'In key-based renewal mode the CES submits the renewal itself, signed with the client''s existing key, in the client''s name (MS-WCCE: renewal on behalf of another subject). Without the flag the CA refuses those requests; new enrolments through other endpoints are not affected.'))
                if ($msPolicy) { & $stamp -Cause 'ca-kbr-flag-missing' -Ev ('The policy flags of {0} (Microsoft default policy module) were read on {1} in this run: EditFlags 0x{2:X}, EDITF_ENABLERENEWONBEHALFOF not set, and a key-based-renewal CES is published for it.' -f $name, $hostName, $ef) }
            }
        }
        else {
            # BUILD-4 E4 (C3-07): the flag is shown even when no key-based-renewal CES is published for the CA.
            [void]$cleanEv.Add(('EDITF_ENABLERENEWONBEHALFOF (key-based renewal): {0}; no CES for key-based renewal is published for this CA' -f $(if ($ef -band $script:MspkiEditfRenewOnBehalf) { 'set' } else { 'not set' })))
        }
    }
    # CHECK-5 C5-20: the service is paused. Measured in the lab: a paused CA still answers and still handles requests, so this is never
    # called an outage.
    if ($null -ne $c.PSObject.Properties['ServiceState'] -and [string]$c.ServiceState -eq 'Paused') {
        [void]$findings.Add((New-MspkiFinding @common -Status 'Warning' -StatusCode 'CONFIG_MISMATCH' -Confidence 'Confirmed' -Severity 'Low' -Rule 'ca-service-paused' -Layers @{ DiscoveryStatus = 'Warning' } `
            -Message ('Certificate Services on {0} ({1}) is paused. A paused CA can still answer and issue, so users may notice nothing; the pause ends when the service is resumed or started again.' -f $hostName, $name) `
            -Evidence @(('Service CertSvc on {0}: Paused (Win32_Service over WinRM, read-only, in this run)' -f $hostName)) `
            -Notes 'A service is paused by a person, a script or a backup program, never by a fault of the CA itself. Monitoring shows it as not running.'))
    }
    # CHECK-5 C5-20: request handling of the policy module (0 hold, 1 issue, 2 refuse, 3 as the request says; 0x100 holds first).
    if ($null -ne $c.PSObject.Properties['RequestDispositionRead'] -and $c.RequestDispositionRead -and $msPolicy) {
        $rd = [int64]$c.RequestDisposition; $low = $rd -band 0xFF
        $does = $(if ($low -eq 2) { 'refuses every request' } elseif (($rd -band 0x100) -or $low -eq 0) { 'holds every request until a CA manager approves it' } else { '' })
        if ($does) {
            [void]$findings.Add((New-MspkiFinding @common -Status 'Warning' -StatusCode 'CONFIG_MISMATCH' -Confidence 'Confirmed' -Severity 'Medium' -Rule 'ca-request-handling' -Layers @{ DiscoveryStatus = 'Pass' } `
                -Message ('{0} {1}: that is the request handling set on the CA. Automatic enrollment, renewal and devices get no certificate from it {2}.' -f $name, $does, $(if ($low -eq 2) { 'while it is set' } else { 'until somebody approves each request' })) `
                -Evidence @($readEv, ('Policy module: {0}; RequestDisposition: 0x{1:X} (the CA {2})' -f $c.PolicyModule, $rd, $does)) `
                -Notes 'Some organisations set this on purpose for a CA that issues only a few certificates by hand. For a CA that serves users and computers it is almost always a mistake.'))
        }
        else { [void]$clean.Add('request handling: the CA does not hold or refuse every request'); [void]$cleanEv.Add(('RequestDisposition: 0x{0:X}' -f $rd)) }
    }
    # ESC11.
    if ($c.InterfaceFlagsRead) {
        $ifl = [int64]$c.InterfaceFlags
        if (-not ($ifl -band $script:MspkiIfEnforceEncrypt)) {
            [void]$findings.Add((New-MspkiFinding @common -Status 'Warning' -StatusCode 'CONFIG_RISK' -Confidence 'Confirmed' -Severity 'High' -Layers @{ DiscoveryStatus = 'Pass' } `
                -Message ('{0} does not require encrypted certificate requests over RPC (interface flag IF_ENFORCEENCRYPTICERTREQUEST is not set): review pattern ESC11.' -f $name) `
                -Evidence @($readEv, ('InterfaceFlags: 0x{0:X} (IF_ENFORCEENCRYPTICERTREQUEST = 0x200 not set)' -f $ifl)) `
                -Notes 'Without this flag an NTLM sign-in relayed from another computer can be used to request certificates over RPC (as ESC8 does over HTTP).'))
            & $stamp -Cause 'ca-esc11-not-enforced' -Ev ('The interface flags of {0} were read on {1} in this run: InterfaceFlags 0x{2:X}, IF_ENFORCEENCRYPTICERTREQUEST not set.' -f $name, $hostName, $ifl)
        }
        else { [void]$clean.Add('ESC11: encrypted certificate requests over RPC are required'); [void]$cleanEv.Add(('InterfaceFlags: 0x{0:X} (IF_ENFORCEENCRYPTICERTREQUEST = 0x200 set)' -f $ifl)) }
    }
    # ESC16.
    if ($c.DisableExtensionListRead) {
        if (@($c.DisableExtensionList | Where-Object { ([string]$_).Trim() -eq $script:MspkiSidExtensionOid }).Count -gt 0) {
            [void]$findings.Add((New-MspkiFinding @common -Status 'Warning' -StatusCode 'CONFIG_RISK' -Confidence 'Confirmed' -Severity 'High' -Layers @{ DiscoveryStatus = 'Pass' } `
                -Message ('{0} leaves the security identifier (SID) extension out of every certificate it issues (DisableExtensionList names {1}): review pattern ESC16.' -f $name, $script:MspkiSidExtensionOid) `
                -Evidence @($readEv, ('Policy module: {0}; DisableExtensionList: {1}' -f $c.PolicyModule, (@($c.DisableExtensionList) -join ', '))) `
                -Notes 'Domain controllers in Full Enforcement mode refuse certificates without the SID extension for sign-in unless an explicit strong mapping exists; in Compatibility mode this acts like ESC9 for every template.'))
            if ($msPolicy) { & $stamp -Cause 'ca-esc16-sid-extension-disabled' -Ev ('The DisableExtensionList of {0} (Microsoft default policy module) was read on {1} in this run and names {2}.' -f $name, $hostName, $script:MspkiSidExtensionOid) }
        }
        else { [void]$clean.Add('ESC16: the SID security extension is not disabled') }
    }
    # ESC7.
    if ($c.SecurityRead -and $null -ne $c.Security) {
        $entries = @(Get-MspkiCaPermissionEntry -Bytes ([byte[]]$c.Security))
        $allow = @($entries | Where-Object { $_.Type -eq 'Allow' })
        $broad = @($allow | Where-Object { $_.Broad })
        $other = @($allow | Where-Object { -not $_.Broad -and -not $_.Default })
        $fmt = { param($e) '{0} ({1}): {2}' -f $e.Name, $e.Sid, $e.Rights }
        $deny = @($entries | Where-Object { $_.Type -eq 'Deny' } | ForEach-Object { 'Deny: ' + (& $fmt $_) })
        $ev = @($readEv, 'CA permissions holding Manage CA or Issue and Manage Certificates:') + @($allow | ForEach-Object { '  ' + (& $fmt $_) }) + $deny
        if ($broad.Count -gt 0) {
            # FIX-6 (A6B-07, D23): each broad group is named with its SID (the repair script takes one SID), and the cause "a broad group
            # holds CA management rights" is confirmed: the CA's own security was read and a group that holds everyone of the domain or
            # more is never an intended CA manager. A named delegate (the Warning below) is not: whether it is intended cannot be read.
            $broadFail = New-MspkiFinding @common -Status 'Fail' -StatusCode 'CONFIG_RISK' -Confidence 'Confirmed' -Severity 'High' -Layers @{ DiscoveryStatus = 'Pass' } `
                -Message ('Broad groups hold CA management rights on {0}: {1}: review pattern ESC7.' -f $name, (($broad | Sort-Object Sid -Unique | ForEach-Object { $s = $_.Sid; '{0} [{1}] ({2})' -f $_.Name, $s, ((@($broad | Where-Object { $_.Sid -eq $s } | ForEach-Object { $_.Rights -split ', ' }) | Sort-Object -Unique) -join ', ') }) -join '; ')) `
                -Evidence $ev -Notes 'Manage CA lets the holder change any CA setting (for example turn on the ESC6 flag or add certificate managers); Issue and Manage Certificates lets the holder approve pending requests.'
            Add-MspkiConfirmedCause -Finding $broadFail -Cause 'ca-manager-broad-group' -Evidence ('The CA''s own security (registry value Security on {0}) was read in this run: {1} hold(s) {2}.' -f $hostName, ((@($broad | ForEach-Object { '{0} ({1})' -f $_.Name, $_.Sid }) | Sort-Object -Unique) -join ', '), ((@($broad | ForEach-Object { $_.Rights -split ', ' }) | Sort-Object -Unique) -join ' and '))
            [void]$findings.Add($broadFail)
        }
        $manage = @($other | Where-Object { $_.Mask -band $script:MspkiCaRightManage })
        $officer = @($other | Where-Object { -not ($_.Mask -band $script:MspkiCaRightManage) })
        if ($manage.Count -gt 0) {
            [void]$findings.Add((New-MspkiFinding @common -Status 'Warning' -StatusCode 'CONFIG_RISK' -Confidence 'Confirmed' -Severity 'ReviewRequired' -Layers @{ DiscoveryStatus = 'Pass' } `
                -Message ('Principals other than the built-in administrator groups hold Manage CA on {0}: {1}: review pattern ESC7.' -f $name, (($manage | ForEach-Object { '{0} ({1})' -f $_.Name, $_.Rights }) -join '; ')) `
                -Evidence $ev -Notes 'Whether this delegation is intended cannot be read. Group members are not expanded: review who is in each group named.'))
        }
        if ($officer.Count -gt 0) {
            [void]$findings.Add((New-MspkiFinding @common -Status 'Information' -StatusCode 'CONFIG_RISK' -Confidence 'Confirmed' -Severity 'ReviewRequired' -Layers @{ DiscoveryStatus = 'Pass' } `
                -Message ('Delegated certificate managers on {0}: {1} hold Issue and Manage Certificates: review pattern ESC7 (delegated certificate manager).' -f $name, (($officer | ForEach-Object { $_.Name }) -join '; ')) `
                -Evidence $ev -Notes 'Certificate managers are a normal delegated role; they can approve pending requests and revoke certificates. Keep the list short and named.'))
        }
        if ($broad.Count -eq 0 -and $other.Count -eq 0) { [void]$clean.Add('ESC7: only the built-in administrator groups hold Manage CA or Issue and Manage Certificates') }
    }
    $unread = @()
    if (-not $c.EditFlagsRead) { $unread += 'policy flags (ESC6)' }
    if (-not $c.InterfaceFlagsRead) { $unread += 'interface flags (ESC11)' }
    if (-not $c.DisableExtensionListRead) { $unread += 'disabled extensions (ESC16)' }
    if (-not $c.SecurityRead) { $unread += 'CA permissions (ESC7)' }
    if ($clean.Count -gt 0) {
        $msg = 'CA-side settings of {0} read on its host: {1}.' -f $name, (@($clean) -join '; ')
        [void]$findings.Add((New-MspkiFinding @common -Status 'Pass' -StatusCode 'OK' -Confidence 'Confirmed' -Layers @{ DiscoveryStatus = 'Pass' } -Message $msg `
            -Evidence (@($readEv) + @($cleanEv)) -Notes $(if ($unread.Count) { 'Not found on the host (so not judged): ' + ($unread -join ', ') + '.' } else { '' })))
    }
    return @($findings)
}

function New-MspkiCaSettingSummary {
    # What the run keeps of one CA-side settings read (Inventory.CaSettings).
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$CA, [Parameter(Mandatory = $true)]$Configuration, $ReadGrants = $null)
    return [pscustomobject][ordered]@{ CA = [string]$CA.Name; Host = [string]$Configuration.HostName; Outcome = [string]$Configuration.Outcome
                AuditFilter = $Configuration.AuditFilter; EditFlags = $Configuration.EditFlags; InterfaceFlags = $Configuration.InterfaceFlags; PolicyModule = [string]$Configuration.PolicyModule
                DisableExtensionList = @($Configuration.DisableExtensionList); ElapsedMs = $Configuration.ElapsedMs
                ReadGrants = $readGrants
                # PQC-1 (Quantum Readiness, PQ-06 and PQ-07): the host's Windows build and the CA's key provider, when they were read.
                Platform = [pscustomobject][ordered]@{ OsRead = [bool]$Configuration.OsRead; OsBuild = [string]$Configuration.OsBuild; OsUbr = $Configuration.OsUbr; OsProductName = [string]$Configuration.OsProductName
                    OsDisplayVersion = [string]$Configuration.OsDisplayVersion; OsEditionID = [string]$Configuration.OsEditionID; OsInstallationType = [string]$Configuration.OsInstallationType
                    CspRead = [bool]$Configuration.CspRead; CspProvider = [string]$Configuration.CspProvider; CspProviderType = $Configuration.CspProviderType
                    CNGHashAlgorithm = [string]$Configuration.CNGHashAlgorithm; CNGPublicKeyAlgorithm = [string]$Configuration.CNGPublicKeyAlgorithm; HashAlgorithm = $Configuration.HashAlgorithm }
                # NIGHT-2 (D66): what a CA move needs (Migration Planner); $null when not read. Never a finding, never the exit code.
                Migration = $(if ($null -ne $Configuration.PSObject.Properties['Migration']) { $Configuration.Migration } else { $null }) }
}
function Get-MspkiLocalStandaloneRootSetting {
    <#
    .SYNOPSIS
    D84: the settings of the CA on THIS computer when it is a standalone root: { Findings; Summary }. Nothing when there is no such CA here.
    .DESCRIPTION
    An offline root has no object in AD, so the rule for Enterprise CAs never reaches it. A local Administrator's run reads its settings
    (read-only, on this computer only) and states them as information: they are for planning a move, and the checks made for Enterprise CAs
    are not applied to a root that is kept switched off. Without that right nothing is read: "Could not check", naming the right and the host.
    Never a Warning, never a confirmed cause for a fix script, never a change of the exit code (an administrator-only read).
    #>
    [CmdletBinding()]
    param([AllowEmptyCollection()][object[]]$EnterpriseCAs = @(), [bool]$IsAdministrator = $false, [int]$TimeoutSeconds = 5)
    $none = [pscustomobject]@{ Findings = @(); Summary = @() }
    $me = Get-MspkiLocalComputerIdentity
    # A host that AD names for an Enterprise CA is read by the rule above.
    if (@($EnterpriseCAs | Where-Object { $null -ne $_ -and [string]$_.DnsHostName -and (Test-MspkiIsLocalHost -HostName ([string]$_.DnsHostName) -ComputerName $me.ComputerName -DnsDomain $me.DnsDomain) }).Count -gt 0) { return $none }
    $id = Get-MspkiLocalCaIdentity
    if ([string]$id.State -eq 'None' -or ([string]$id.State -eq 'Read' -and [string]$id.TypeId -ne '3')) { return $none }
    $hostName = [string]$me.ComputerName
    $right = Get-MspkiRightPhrase -Kind LocalAdmin -Name $hostName -Role 'this computer'
    $common = @{ Category = 'CA'; Endpoint = $hostName; Scope = 'Local'; Stage = 'Discovery'; Confidence = 'Confirmed'; Sources = @('Local:Registry', $script:MspkiCaConfigSource) }
    if ([string]$id.State -ne 'Read') {
        $refused = ([string]$id.State -eq 'Refused')
        $f = New-MspkiFinding @common -Target $hostName -Role 'Unknown' -Status 'Skipped' -StatusCode $(if ($refused) { 'PERMISSION_DENIED' } else { 'NOT_TESTED' }) -Layers @{ DiscoveryStatus = $(if ($refused) { 'PermissionDenied' } else { 'Skipped' }) } `
            -Message ('Could not check the Certification Authority on this computer ({0}): its configuration could not be opened, so what kind of CA it is and its settings are not known.{1}' -f $hostName, $(if ($refused) { ' Reading it needs {0}.' -f $right } else { '' })) `
            -Evidence @(('Read tried: the local registry key of Certificate Services, read-only; answer: {0}' -f [string]$id.Detail))
        return [pscustomobject]@{ Findings = @($f); Summary = @() }
    }
    $name = [string]$id.Name
    $ca = [pscustomobject]@{ Name = $name; DnsHostName = $hostName }
    $common.Target = $name; $common.RelatedCA = $name; $common.Role = 'StandaloneRoot'
    if (-not $IsAdministrator) {
        Add-MspkiMethodOutcome -Method 'CAHost:Configuration' -Outcome 'PermissionDenied' -Detail ('{0}: the settings of {1} need {2}' -f $hostName, $name, $right)
        $f = New-MspkiFinding @common -Status 'Skipped' -StatusCode 'PERMISSION_DENIED' -Layers @{ DiscoveryStatus = 'PermissionDenied' } `
            -Message ('Could not check the settings of the standalone root CA {0} on this computer: reading them needs {1}, in a window started as administrator.' -f $name, $right) `
            -Evidence @(('The CA on this computer: {0}, a standalone root (local registry, read-only). Its settings were not read.' -f $name))
        return [pscustomobject]@{ Findings = @($f); Summary = @([pscustomobject][ordered]@{ CA = $name; Host = $hostName; Outcome = 'Denied'; LocalStandaloneRoot = $true; ReadGrants = $null; Platform = $null; Migration = $null }) }
    }
    $cfg = Get-MspkiCaConfiguration -CA $ca -TimeoutSeconds $TimeoutSeconds -Local
    $row = New-MspkiCaSettingSummary -CA $ca -Configuration $cfg -ReadGrants $(if ($cfg.SecurityRead) { , @(Get-MspkiCaReadEntry -Bytes $cfg.Security) } else { $null })
    $row | Add-Member -NotePropertyName 'LocalStandaloneRoot' -NotePropertyValue $true
    if ([string]$cfg.Outcome -ne 'Read') {
        $f = New-MspkiFinding @common -Status 'Skipped' -StatusCode $(if ([string]$cfg.Outcome -eq 'Denied') { 'PERMISSION_DENIED' } else { 'NOT_TESTED' }) -Layers @{ DiscoveryStatus = 'Skipped' } `
            -Message ('Could not check the settings of the standalone root CA {0} on this computer ({1}): {2}. Reading them needs {3}.' -f $name, $hostName, ([string]$cfg.Detail).TrimEnd('.'), $right) `
            -Evidence @('Read tried: the in-box WMI registry provider (StdRegProv) on this computer, read-only.')
        return [pscustomobject]@{ Findings = @($f); Summary = @($row) }
    }
    $say = { param([string]$Label, $Value) '{0}: {1}' -f $Label, $(if ($null -ne $Value -and [string]$Value) { [string]$Value } else { 'not read' }) }
    $m = $cfg.Migration
    $ev = @('Read on this computer in this run (WMI StdRegProv, read-only): HKLM\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration\{0}' -f $name)
    $ev += & $say 'New certificates are valid for' $(if ($null -ne $m) { $m.Periods.Validity })
    $ev += & $say 'CRL period' $(if ($null -ne $m) { $m.Periods.Crl })
    $ev += & $say 'Delta CRL period' $(if ($null -ne $m) { $m.Periods.DeltaCrl })
    if ($null -ne $m -and $m.PublicationRead) {
        $ev += @($m.CrlPublicationUrls | Where-Object { $_ } | ForEach-Object { 'CRL publication address: {0}' -f $_ }) + @($m.CaCertPublicationUrls | Where-Object { $_ } | ForEach-Object { 'CA certificate publication address: {0}' -f $_ })
    }
    else { $ev += 'Publication addresses: not read' }
    $ev += & $say 'Key provider' $(if ($cfg.CspRead) { $cfg.CspProvider })
    $ev += & $say 'Signing hash' $cfg.CNGHashAlgorithm
    $ev += & $say 'Audit filter' $(if ($cfg.AuditFilterRead) { [string]$cfg.AuditFilter } elseif ($cfg.AuditFilterMissing) { 'not set' })
    $f = New-MspkiFinding @common -Status 'Information' -StatusCode 'OK' -Layers @{ DiscoveryStatus = 'Pass' } -Evidence $ev `
        -Message ('The settings of the standalone root CA {0} were read on this computer ({1}), read-only. They are facts for planning; nothing was judged.' -f $name, $hostName)
    return [pscustomobject]@{ Findings = @($f); Summary = @($row) }
}

function Invoke-MspkiCaConfigurationAnalysis {
    <#
    .SYNOPSIS
    Reads and judges the CA-side settings of every Enterprise CA: { Findings; Summary (per CA: outcome and the values read) }.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Discovery, [int]$TimeoutSeconds = 5, [switch]$SkipNetwork,
        # D84: the account is a local Administrator here (elevated): needed to read the settings of a standalone root on this computer.
        [bool]$IsAdministrator = $false)
    $findings = New-Object System.Collections.ArrayList
    $sum = New-Object System.Collections.ArrayList
    foreach ($ca in @($Discovery.Inventory.EnterpriseCAs | Where-Object { $_ -and $_.Name })) {
        Assert-MspkiNotCancelled
        $cfg = Get-MspkiCaConfiguration -CA $ca -TimeoutSeconds $TimeoutSeconds -SkipNetwork:$SkipNetwork
        foreach ($f in @(Test-MspkiCaConfiguration -CA $ca -Configuration $cfg)) { [void]$findings.Add($f) }
        # Not $(if ...): a subexpression would turn an empty list into nothing. $null = not read.
        $readGrants = $null; if ($cfg.SecurityRead) { $readGrants = @(Get-MspkiCaReadEntry -Bytes $cfg.Security) }
        [void]$sum.Add((New-MspkiCaSettingSummary -CA $ca -Configuration $cfg -ReadGrants $readGrants))
    }
    $local = Get-MspkiLocalStandaloneRootSetting -EnterpriseCAs @($Discovery.Inventory.EnterpriseCAs) -IsAdministrator $IsAdministrator -TimeoutSeconds $TimeoutSeconds
    foreach ($f in @($local.Findings)) { [void]$findings.Add($f) }
    foreach ($x in @($local.Summary)) { [void]$sum.Add($x) }
    return [pscustomobject][ordered]@{ Findings = @($findings); Summary = @($sum) }
}
