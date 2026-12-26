# Local evidence analysis (ROADMAP D3, stage Analysis:LocalEvidence): how this computer's certificates got here (template, issuing CA,
# the Lifecycle event that installed them and the policy behind it), whether the AD trust containers reached this computer's stores, what
# autoenrollment reported, and the enrollment policy cache. Everything is linked into the entity graph. Reads only (see LocalEvidence.ps1).

function Get-MspkiCertificateOrigin {
    <#
    .SYNOPSIS
    How one certificate got onto this computer, from its Lifecycle events and the local policy. Pure: { How; Confidence; Installed; By }.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]$Info,
        [AllowEmptyCollection()][object[]]$Events = @(),
        [string]$RdpTemplate = '',
        [bool]$AutoEnrollmentEnabled = $false
    )
    $inst = @($Events | Where-Object { $_.Action -in @('Enroll', 'Installed', 'Replaced', 'Renew', 'Import') } | Sort-Object Time -Descending) | Select-Object -First 1
    $tname = $(if ($Info.TemplateName) { $Info.TemplateName } else { $Info.TemplateDisplay })
    if ($null -eq $inst -and @($Events | Where-Object { $null -ne $_ }).Count -gt 0) {
        # Audit 4 L-3: Lifecycle events exist, but with actions that do not say how it was installed (for example an export or archive).
        $acts = @($Events | Where-Object { $null -ne $_ } | ForEach-Object { [string]$_.Action } | Where-Object { $_ } | Sort-Object -Unique)
        $how = '{0}; a Lifecycle event on this computer names it (action {1}) but does not say how it was installed' -f $(if ($tname) { 'issued from the template {0} by {1}' -f $tname, $Info.Issuer } else { 'no template extension' }), $(if ($acts.Count) { $acts -join ', ' } else { 'not given' })
        return [pscustomobject][ordered]@{ How = $how; Confidence = 'Inferred'; Installed = ''; By = '' }
    }
    if ($null -eq $inst) {
        $how = $(if ($tname) { 'issued from the template {0} by {1}; no Lifecycle event on this computer says how it was installed (the log may have been cleared, or the certificate was imported)' -f $tname, $Info.Issuer } else { 'no template extension and no Lifecycle event: imported or requested outside the Windows enrollment client' })
        return [pscustomobject][ordered]@{ How = $how; Confidence = 'Inferred'; Installed = ''; By = '' }
    }
    $p = ([string]$inst.Process).ToLowerInvariant()
    $by = ('{0} as {1} ({2} context)' -f $inst.Process, $inst.Account, $inst.Context).Trim()
    $how = ''; $conf = 'Confirmed'
    if ($p -in @('svchost.exe', 'taskhostw.exe', 'taskhost.exe')) {
        if ($RdpTemplate -and $tname -and $RdpTemplate -ieq $tname) { $how = ('enrolled by Windows in the background for the Remote Desktop certificate policy (Group Policy names the template {0})' -f $RdpTemplate) }
        elseif ($AutoEnrollmentEnabled) { $how = 'enrolled by Windows in the background: autoenrollment (the policy is enabled on this computer)' }
        else { $how = 'enrolled by Windows in the background (autoenrollment or another policy-driven enrollment)'; $conf = 'Inferred' }
    }
    elseif ($p -eq 'mmc.exe') { $how = ('requested by {0} in the Certificates console (a manual request)' -f $inst.Account) }
    elseif ($p -eq 'certreq.exe') { $how = ('requested by {0} with certreq (a manual or scripted request)' -f $inst.Account) }
    elseif ($p) { $how = ('installed by {0} as {1}' -f $inst.Process, $inst.Account) }
    else { $how = ('installed ({0} event, no process recorded)' -f $inst.Action); $conf = 'Inferred' }
    if ($tname) { $how += ('; template {0}' -f $tname) }
    return [pscustomobject][ordered]@{ How = $how; Confidence = $conf; Installed = $inst.Time; By = $by }
}

function Test-MspkiTrustStoreCoverage {
    <#
    .SYNOPSIS
    Whether the CA certificates that AD publishes for clients reached this computer's store. Pure. Returns one finding.
    .PARAMETER Expected
    { Thumbprint; Subject } of the certificates that should be there (not expired).
    .PARAMETER Present
    Thumbprints in the local store (logical view: local, Group Policy and Enterprise physical stores).
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$Container,
        [Parameter(Mandatory = $true)][string]$Store,
        [AllowEmptyCollection()][object[]]$Expected = @(),
        [AllowEmptyCollection()][string[]]$Present = @(),
        [AllowEmptyCollection()][string[]]$Enterprise = @(),
        [string]$Why = '',
        [string[]]$EntityIds = @(),
        # FIX-4 D2 (B2-03): when the AD object last changed (ISO time; whenChanged). A change younger than one policy cycle explains a missing copy.
        [string]$ContainerChanged = '',
        [DateTime]$Now = (Get-MspkiUtcNow)
    )
    $missing = @($Expected | Where-Object { @($Present) -notcontains ([string]$_.Thumbprint).ToUpperInvariant() })
    $ev = @($Expected | ForEach-Object {
        $t = ([string]$_.Thumbprint).ToUpperInvariant()
        '{0} [{1}]: {2}' -f $_.Subject, $t, $(if (@($Present) -notcontains $t) { 'MISSING' } elseif (@($Enterprise) -contains $t) { 'present (Enterprise store, copied from AD)' } else { 'present (local or Group Policy store)' }) })
    $common = @{ Category = 'LocalEvidence'; Role = 'Computer'; Target = $Store; Sources = @(('Local:CertStore:{0}' -f $Store), ('AD:{0}' -f $Container)); Confidence = 'Confirmed'; Stage = 'Analysis'; Scope = 'Local'; EntityIds = $EntityIds }
    if ($missing.Count -gt 0) {
        if ($ContainerChanged) {
            $changed = $null
            try { $changed = [DateTime]::Parse($ContainerChanged, [System.Globalization.CultureInfo]::InvariantCulture, [System.Globalization.DateTimeStyles]'AdjustToUniversal, AssumeUniversal') } catch { $changed = $null }
            if ($null -ne $changed) {
                $age = $Now.ToUniversalTime() - $changed
                # Windows copies these objects at the Group Policy / autoenrollment refresh, about every 8 hours.
                if ($age.TotalHours -ge 0 -and $age.TotalHours -lt 8) { $ev = @($ev) + @(('{0} changed in AD {1} ago ({2:yyyy-MM-ddTHH:mm:ssZ}), less than one policy refresh cycle (about 8 hours): a new value may simply not be copied yet.' -f $Container, $(if ($age.TotalMinutes -lt 120) { '{0} minutes' -f [int][Math]::Floor($age.TotalMinutes) } else { '{0:0.#} hours' -f $age.TotalHours }), $changed)) }
                else { $ev = @($ev) + @(('{0} last changed in AD at {1:yyyy-MM-ddTHH:mm:ssZ}, more than one policy refresh cycle ago.' -f $Container, $changed)) }
            }
        }
        return (New-MspkiFinding @common -Status 'Warning' -StatusCode 'PUBLICATION_FAIL' -Severity 'Medium' `
            -Message ('{0} of {1} certificate(s) that AD publishes in {2} are not in this computer''s {3} store: {4}.' -f $missing.Count, @($Expected).Count, $Container, $Store, (($missing | ForEach-Object { $_.Subject }) -join '; ')) `
            -Evidence @($ev) -Notes $Why `
            -Remediation 'Windows copies these certificates from AD during the Group Policy / autoenrollment refresh (about every 8 hours). Check that this computer applies Group Policy and can read the Public Key Services container; an administrator can run "gpupdate /force". Nothing is changed by this tool.')
    }
    return (New-MspkiFinding @common -Status 'Pass' -StatusCode 'OK' -Message ('All {0} certificate(s) that AD publishes in {1} are in this computer''s {2} store.' -f @($Expected).Count, $Container, $Store) -Evidence @($ev))
}

function Get-MspkiLocalChain {
    <#
    .SYNOPSIS
    The chain of a certificate built from this computer's own stores only, with no download: each issuer is found by key id (Authority
    Key Identifier = Subject Key Identifier) or, without key ids, by name, and every link's signature is verified with the issuer's
    public key. Pure.

    .OUTPUTS
    { Steps; End; Missing; Text; SelfSigned }. Steps: one per issuer { Subject; Thumbprint; Store; NotAfter; Expired; Signature = Valid | Invalid |
    Unchecked }. End: TrustedRoot (a self-signed root in -RootThumbprints), UntrustedRoot, IssuerMissing (Missing = its name), Invalid
    (a signature does not verify) or TooLong.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][System.Security.Cryptography.X509Certificates.X509Certificate2]$Certificate,
        [object[]]$Pool = @(),
        [string[]]$RootThumbprints = @(),
        [DateTime]$Now = (Get-MspkiUtcNow),
        [int]$MaxDepth = 6
    )
    $steps = New-Object System.Collections.ArrayList
    $seen = @{}
    $cur = $Certificate
    $end = 'TooLong'
    $missing = ''
    $isSelf = { param($c) $s = ConvertTo-MspkiKeyIdHex (Get-MspkiCertificateSubjectKeyId -Certificate $c); $a = ConvertTo-MspkiKeyIdHex (Get-MspkiCertificateAuthorityKeyId -Certificate $c); ($c.Subject -eq $c.Issuer) -and (-not $a -or $a -eq $s) }
    for ($depth = 0; $depth -lt $MaxDepth; $depth++) {
        if (& $isSelf $cur) {
            $end = $(if (@($RootThumbprints) -contains $cur.Thumbprint.ToUpperInvariant()) { 'TrustedRoot' } else { 'UntrustedRoot' })
            break
        }
        $aki = ConvertTo-MspkiKeyIdHex (Get-MspkiCertificateAuthorityKeyId -Certificate $cur)
        $cands = @($Pool | Where-Object { $null -ne $_ -and $null -ne $_.Certificate } | Where-Object {
                if ($aki) { (ConvertTo-MspkiKeyIdHex (Get-MspkiCertificateSubjectKeyId -Certificate $_.Certificate)) -eq $aki } else { $_.Certificate.Subject -eq $cur.Issuer } })
        if ($cands.Count -eq 0) { $end = 'IssuerMissing'; $missing = $cur.Issuer; break }
        $pick = $null; $sig = 'Invalid'
        foreach ($c in $cands) {
            $v = (Test-MspkiSignature -SignedBytes $cur.RawData -Issuer $c.Certificate).Valid
            if ($v -eq $true) { $pick = $c; $sig = 'Valid'; break }
            if ($null -eq $v -and $null -eq $pick) { $pick = $c; $sig = 'Unchecked' }
        }
        if ($null -eq $pick) { $pick = $cands[0] }
        $ic = $pick.Certificate
        $tp = $ic.Thumbprint.ToUpperInvariant()
        $na = $ic.NotAfter.ToUniversalTime()
        [void]$steps.Add([pscustomobject]@{ Subject = $ic.Subject; Thumbprint = $tp; Store = [string]$pick.Store; NotAfter = $na.ToString('yyyy-MM-ddTHH:mm:ssZ'); Expired = ($na -lt $Now.ToUniversalTime()); Signature = $sig })
        if ($sig -eq 'Invalid') { $end = 'Invalid'; break }
        if ($seen.ContainsKey($tp)) { break }
        $seen[$tp] = $true
        $cur = $ic
    }
    $names = @($steps | ForEach-Object { '{0} ({1}{2})' -f (ConvertTo-MspkiLocalCommonName $_.Subject), $_.Store, $(if ($_.Expired) { ', EXPIRED' } else { '' }) })
    $path = $(if ($names.Count) { ' ' + ($names -join ' > ') } else { '' })
    $unchecked = @($steps | Where-Object { $_.Signature -eq 'Unchecked' }).Count -gt 0
    # A certificate that is its own issuer (no CA issued it): say so instead of an empty chain (audit 4 H-1).
    $selfSigned = ($steps.Count -eq 0 -and $end -in @('TrustedRoot', 'UntrustedRoot'))
    $text = switch ($end) {
        { $selfSigned } { 'none: the certificate is self-signed (no CA issued it){0}' -f $(if ($end -eq 'TrustedRoot') { '; it is itself in the trusted Root store' } else { '' }); break }
        'TrustedRoot' { 'built from this computer''s stores:{0}, a trusted root{1}' -f $path, $(if ($unchecked) { '; a signature could not be checked here' } else { '; every signature verified' }) }
        'UntrustedRoot' { 'built from this computer''s stores:{0}, a root that is NOT in the trusted Root store' -f $path }
        'IssuerMissing' { 'stops at {0}: that CA certificate is not in this computer''s stores, so Windows has to download it from the AIA URL in the certificate{1}' -f (ConvertTo-MspkiLocalCommonName $missing), $(if ($names.Count) { ' (found:' + $path + ')' } else { '' }) }
        'Invalid' { 'BROKEN: a signature does not verify with the issuer found in this computer''s stores:{0}' -f $path }
        default { 'longer than {0} certificates or looping:{1}' -f $MaxDepth, $path }
    }
    return [pscustomobject]@{ Steps = @($steps); End = $end; Missing = $missing; Text = $text; SelfSigned = $selfSigned }
}

function ConvertTo-MspkiLocalCommonName {
    <# .SYNOPSIS The CN of a distinguished name, or the name itself when it has none. Pure. #>
    param([string]$Name)
    if ($Name -match '(?:^|,\s*)CN=([^,]+)') { return $Matches[1].Trim() }
    return $Name
}

function Test-MspkiLocalTemplateUnpublished {
    <#
    .SYNOPSIS
    BUILD-3 C3-14: a valid certificate in a personal store of this computer whose template exists in AD but is published by no Enterprise
    CA (the template lists of the Enrollment Services objects) cannot be renewed by autoenrollment or a renewal request. Returns a Warning
    finding, or $null.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Info, $Template, [AllowEmptyCollection()][string[]]$PublishedNames = @(), [int]$CAsRead = 0,
        # The names of published templates that replace this one, or $null when the templates were not read.
        [AllowNull()][AllowEmptyCollection()][string[]]$SupersededBy = $null)
    if ($null -eq $Template -or $CAsRead -lt 1 -or $Info.Expired) { return $null }
    $name = [string]$Template.Name
    if (@($PublishedNames | Where-Object { $_ -ieq $name }).Count -gt 0) { return $null }
    $f = (New-MspkiFinding -Category 'LocalEvidence' -Role 'Computer' -Stage 'Analysis' -Scope 'Local' -Target ('{0} [{1}]' -f $Info.Subject, $Info.Thumbprint) `
        -Status 'Warning' -StatusCode 'NOT_CONFIGURED' -Severity 'Medium' -Confidence 'Confirmed' `
        -Sources @(('Local:CertStore:{0}' -f $Info.Store), 'Certificate:TemplateExtension', 'AD:EnrollmentServices:certificateTemplates') `
        -Message ('The certificate {0} ({1}) cannot be renewed: its template {2} is published by no Enterprise CA. It stays valid until {3}; after that this computer has no certificate of that kind.' -f $Info.Subject, $Info.Store, $name, ([string]$Info.NotAfter).Substring(0, 10)) `
        -Evidence @(('Template in the certificate: {0}{1}' -f $name, $(if ($Template.Oid) { ' (' + $Template.Oid + ')' } else { '' })), ('Enterprise CAs read: {0}; templates they publish: {1}' -f $CAsRead, $(if (@($PublishedNames).Count) { (@($PublishedNames) | Sort-Object) -join ', ' } else { 'none' })), ('Valid until {0}' -f $Info.NotAfter),
            $(if ($null -eq $SupersededBy) { 'Whether a published template supersedes it was not read.' } elseif (@($SupersededBy).Count) { 'Superseded: the published template(s) {0} replace this one, so it may be unpublished on purpose.' -f (@($SupersededBy) -join ', ') } else { 'No published template supersedes it.' })) `
        -Notes 'Autoenrollment and renewal requests need a CA that publishes the template. A template is often unpublished during a clean-up or a migration while certificates from it are still in use.')
    # FIX-6 (RP-35, D23): the template object and every CA's list were read in this run.
    # A template that a published one replaces is often unpublished on purpose: publishing it again is then the wrong repair, so no cause.
    if ($null -ne $SupersededBy -and @($SupersededBy).Count -eq 0) { Add-MspkiConfirmedCause -Finding $f -Cause 'template-unpublished-in-use' -Evidence ('The certificate {0} names the template {1}, whose object was read from AD, and none of the {2} Enterprise CA(s) read in this run publishes it. No published template supersedes it.' -f $Info.Subject, $name, $CAsRead) }
    return $f
}

function Invoke-MspkiLocalEvidenceAnalysis {
    <#
    .SYNOPSIS
    Stage Analysis:LocalEvidence: reads this computer's stores, Lifecycle and autoenrollment events and enrollment policy, links them to the
    discovered CAs and templates in the graph, and returns the findings.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Inventory, [DateTime]$Now = (Get-MspkiUtcNow))
    $out = New-Object System.Collections.ArrayList
    $mk = { param([hashtable]$P) $P['Category'] = 'LocalEvidence'; $P['Role'] = 'Computer'; $P['Stage'] = 'Analysis'; $P['Scope'] = 'Local'; New-MspkiFinding @P }
    $templates = @($Inventory.Templates | Where-Object { $null -ne $_ })
    $tByOid = @{}; $tByName = @{}
    foreach ($t in $templates) { if ($t.Oid) { $tByOid[[string]$t.Oid] = $t }; $tByName[([string]$t.Name).ToLowerInvariant()] = $t }
    $casRead = @($Inventory.EnterpriseCAs | Where-Object { $null -ne $_ }).Count
    $publishedNames = @($Inventory.EnterpriseCAs | Where-Object { $null -ne $_ } | ForEach-Object { @($_.Templates) } | Where-Object { $_ } | ForEach-Object { [string]$_ } | Select-Object -Unique)

    # Known CA keys: SKI of every CA certificate generation in the graph.
    $skiToCert = @{}
    foreach ($e in @(Get-MspkiEntityList -Type 'CACertificate')) { $k = ConvertTo-MspkiKeyIdHex ([string]$e.Properties['SubjectKeyId']); if ($k) { $skiToCert[$k] = $e.Id } }

    # Reads (each one recorded as a method outcome, failures as findings with permission and other errors kept apart).
    $stores = [ordered]@{}
    foreach ($s in @(@('CurrentUser', 'My'), @('LocalMachine', 'My'), @('LocalMachine', 'Root'), @('LocalMachine', 'CA'), @('LocalMachine', 'NTAuth'))) {
        $r = Read-MspkiLocalStore -Location $s[0] -Name $s[1]
        $stores[$r.Store] = $r
        # PQC-1: this computer's own certificates (the My stores) for the Quantum Readiness inventory; the trust stores are not inventory.
        if ($s[1] -eq 'My') { foreach ($c in @($r.Certificates)) { Add-MspkiCryptoSighting -Touchpoint 'ThisComputer' -Role 'Leaf' -Address $r.Store -Certificate $c } }
        if ($null -ne $r.Error) {
            Add-MspkiMethodOutcome -Method ('Local:CertStore:{0}' -f $r.Store) -Outcome $r.Error.Class -Detail $r.Error.Message
            [void]$out.Add((New-MspkiErrorFinding -ErrorInfo $r.Error -Category 'LocalEvidence' -Role 'Computer' -Target $r.Store -Sources ('Local:CertStore:{0}' -f $r.Store) -Action ('reading the certificate store {0}' -f $r.Store) -Scope 'Local'))
        }
        else { Add-MspkiMethodOutcome -Method ('Local:CertStore:{0}' -f $r.Store) -Outcome 'Success' -Detail ('{0} certificate(s)' -f @($r.Certificates).Count) }
    }
    $ent = @{}
    foreach ($n in @('Root', 'CA', 'NTAuth')) { $x = Get-MspkiEnterpriseStoreThumbprint -Name $n; $ent[$n] = @($x.Thumbprints) }
    $lc = Get-MspkiLifecycleEvent
    foreach ($l in @($lc.Logs)) {
        if ($l.Read) { Add-MspkiMethodOutcome -Method ('Local:EventLog:{0}' -f $l.Name) -Outcome 'Success' -Detail ('{0} event(s)' -f $l.Count) }
        else {
            Add-MspkiMethodOutcome -Method ('Local:EventLog:{0}' -f $l.Name) -Outcome $l.Error.Class -Detail $l.Error.Message
            [void]$out.Add((New-MspkiErrorFinding -ErrorInfo $l.Error -Category 'LocalEvidence' -Role 'Computer' -Target $l.Name -Sources ('Local:EventLog:{0}' -f $l.Name) -Action ('reading the event log {0}' -f $l.Name) -Scope 'Local'))
        }
    }
    $ae = Get-MspkiEnrollmentEvent
    if ($null -ne $ae.Error) {
        Add-MspkiMethodOutcome -Method 'Local:EventLog:Application:CertificateServicesClient' -Outcome $ae.Error.Class -Detail $ae.Error.Message
        [void]$out.Add((New-MspkiErrorFinding -ErrorInfo $ae.Error -Category 'LocalEvidence' -Role 'Computer' -Target 'Application log' -Sources 'Local:EventLog:Application' -Action 'reading the autoenrollment events in the Application log' -Scope 'Local'))
    }
    else { Add-MspkiMethodOutcome -Method 'Local:EventLog:Application:CertificateServicesClient' -Outcome 'Success' -Detail ('{0} event(s){1}' -f @($ae.Events).Count, $(if ([int]$ae.Unread -gt 0) { ', {0} record(s) could not be read' -f $ae.Unread } else { '' })) }
    $pol = Get-MspkiEnrollmentPolicyState
    $aeOn = @($pol.AutoEnrollment | Where-Object { $_.Configured -and (([int64]$_.AEPolicy -band 1) -ne 0) -and (([int64]$_.AEPolicy -band 0x8000) -eq 0) }).Count -gt 0
    $rdpT = [string]$pol.RdpTemplate.Template
    $lcByThumb = @{}
    foreach ($e in @($lc.Events | Where-Object { $_.Thumbprint })) { if (-not $lcByThumb.ContainsKey($e.Thumbprint)) { $lcByThumb[$e.Thumbprint] = New-Object System.Collections.ArrayList }; [void]$lcByThumb[$e.Thumbprint].Add($e) }

    # 1. Personal stores: certificates from this forest's PKI (issued by a discovered CA, or from a template that exists in AD).
    foreach ($sp in @('Cert:\CurrentUser\My', 'Cert:\LocalMachine\My')) {
        $st = $stores[$sp]
        if ($null -ne $st.Error) { continue }
        $other = 0
        foreach ($c in @($st.Certificates)) {
            $i = ConvertTo-MspkiLocalCertificateInfo -Certificate $c -Store $sp -Now $Now
            $tpl = $null
            if ($i.TemplateOid -and $tByOid.ContainsKey($i.TemplateOid)) { $tpl = $tByOid[$i.TemplateOid] }
            elseif ($i.TemplateName -and $tByName.ContainsKey($i.TemplateName.ToLowerInvariant())) { $tpl = $tByName[$i.TemplateName.ToLowerInvariant()] }
            $issuerId = $(if ($i.Aki -and $skiToCert.ContainsKey($i.Aki)) { $skiToCert[$i.Aki] } else { '' })
            if (-not $issuerId -and $null -eq $tpl) { $other++; continue }
            $i | Add-Member -NotePropertyName 'TemplateDisplay' -NotePropertyValue $(if ($null -ne $tpl) { [string]$tpl.Name } elseif ($i.TemplateOid) { $i.TemplateOid } else { '' }) -Force
            $evs = @(); if ($lcByThumb.ContainsKey($i.Thumbprint)) { $evs = @($lcByThumb[$i.Thumbprint]) }
            $o = Get-MspkiCertificateOrigin -Info $i -Events $evs -RdpTemplate $rdpT -AutoEnrollmentEnabled $aeOn
            $id = Add-MspkiEntity -Type 'LocalCertificate' -Key $i.Thumbprint -Name $i.Subject -Properties @{ Subject = $i.Subject; Issuer = $i.Issuer; NotBefore = $i.NotBefore; NotAfter = $i.NotAfter; Expired = $i.Expired
                Template = [string]$i.TemplateDisplay; TemplateOid = $i.TemplateOid; Eku = @($i.Eku); DnsNames = @($i.DnsNames); Origin = $o.How; Installed = $o.Installed; InstalledBy = $o.By }
            $e = Get-MspkiEntity -Id $id
            $e.Properties['Origin'] = $o.How
            if (@($e.Properties['Stores']) -notcontains $sp) { $e.Properties['Stores'] = @(@($e.Properties['Stores']) + $sp | Where-Object { $_ }) }
            Add-MspkiObservation -EntityId $id -Kind 'Seen' -Source 'LocalStore' -Location $sp -Confidence 'Confirmed' -Detail ('valid until {0}{1}' -f $i.NotAfter, $(if ($i.Expired) { ' (expired)' } else { '' }))
            foreach ($ev in $evs) { Add-MspkiObservation -EntityId $id -Kind 'Seen' -Source 'EventLog' -Location ('{0} event {1}' -f $ev.Log, $ev.EventId) -Confidence 'Confirmed' -Detail ('{0} by {1} as {2} at {3}' -f $ev.Action, $ev.Process, $ev.Account, $ev.Time) -Timestamp $ev.Time }
            if ($issuerId) { Add-MspkiRelation -From $id -Type 'issuedBy' -To $issuerId -Source 'Certificate:AuthorityKeyIdentifier' -Confidence 'Confirmed' }
            if ($null -ne $tpl) { Add-MspkiRelation -From $id -Type 'references' -To (Get-MspkiEntityId -Type 'Template' -Key $tpl.Name) -Source 'Certificate:TemplateExtension' -Confidence 'Confirmed' }
            $evd = @(('Store: {0}' -f $sp), ('Issuer: {0}{1}' -f $i.Issuer, $(if ($issuerId) { ' (a CA certificate found in this run)' } else { ' (not a CA certificate found in this run)' })),
                ('Template: {0}' -f $(if ($i.TemplateDisplay) { '{0}{1}' -f $i.TemplateDisplay, $(if ($i.TemplateOid) { ' (' + $i.TemplateOid + ')' } else { '' }) } else { 'none in the certificate' })),
                ('Valid: {0} to {1}{2}' -f $i.NotBefore, $i.NotAfter, $(if ($i.Expired) { ' (EXPIRED)' } else { '' })))
            if (@($i.DnsNames).Count) { $evd += ('DNS names: {0}' -f (@($i.DnsNames) -join ', ')) }
            foreach ($ev in $evs) { $evd += ('Lifecycle event {0} ({1}) at {2}: {3} by {4} as {5}, {6} context' -f $ev.EventId, $ev.Action, $ev.Time, $(if ($ev.TemplateName) { 'template ' + $ev.TemplateName } else { 'no template' }), $ev.Process, $ev.Account, $ev.Context) }
            if ($rdpT) { $evd += ('Remote Desktop certificate template policy: {0}' -f $rdpT) }
            [void]$out.Add((& $mk @{ Target = ('{0} [{1}]' -f $i.Subject, $i.Thumbprint); Status = 'Information'; StatusCode = 'OK'; Confidence = $o.Confidence
                Sources = @(('Local:CertStore:{0}' -f $sp), 'Local:EventLog:Lifecycle', 'Certificate:TemplateExtension')
                Message = ('How {0} ({1}) got here: {2}.' -f $i.Subject, $sp, $o.How); Evidence = $evd; EntityIds = @(@($id, $issuerId) | Where-Object { $_ }) }))
            $unpub = Test-MspkiLocalTemplateUnpublished -Info $i -Template $tpl -PublishedNames $publishedNames -CAsRead $casRead -SupersededBy @($templates | Where-Object { $publishedNames -contains [string]$_.Name -and $null -ne $_.PSObject.Properties['Supersedes'] -and $null -ne $tpl -and @($_.Supersedes) -contains [string]$tpl.Name } | ForEach-Object { [string]$_.Name })
            if ($null -ne $unpub) { $unpub.EntityIds = @(@($id) | Where-Object { $_ }); [void]$out.Add($unpub) }
        }
        if ($other -gt 0) { Write-MspkiLog -Message ('{0}: {1} certificate(s) from issuers outside this forest''s PKI (not analysed)' -f $sp, $other) }
    }

    # 2. Trust stores: did what AD publishes reach this computer? (Logical store view: local, Group Policy and Enterprise physical stores.)
    $caCerts = @($Inventory.CACertificates | Where-Object { $null -ne $_ -and $_.Thumbprint })
    $notExpired = { param($c) $na = $null; try { $na = [DateTime]::Parse([string]$c.Info.NotAfter, [System.Globalization.CultureInfo]::InvariantCulture, [System.Globalization.DateTimeStyles]'AdjustToUniversal, AssumeUniversal') } catch { }; ($null -eq $na -or $na -gt $Now) }
    $checks = @(
        @{ Container = 'Certification Authorities'; Store = 'Cert:\LocalMachine\Root'; Ent = 'Root'; Pick = { param($c) $c.InCertificationAuthorities }; Why = 'Clients trust an Enterprise root only once it is in their Root store; certificates that chain to a missing root fail on this computer.' }
        @{ Container = 'AIA'; Store = 'Cert:\LocalMachine\CA'; Ent = 'CA'; Pick = { param($c) $c.InAIA -and -not $c.Info.SelfIssued }; Why = 'Windows preloads the intermediate certificates from the AIA container so chains build without a download.' }
        @{ Container = 'NTAuthCertificates'; Store = 'Cert:\LocalMachine\NTAuth'; Ent = 'NTAuth'; Pick = { param($c) $c.InNTAuth }; Why = 'Smart card, certificate and Windows Hello logon (and some other authentications) accept only certificates whose issuing CA is in the NTAuth store of the computer that checks them.' }
    )
    foreach ($ch in $checks) {
        $st = $stores[$ch.Store]
        if ($null -ne $st.Error) { continue }
        $exp = @($caCerts | Where-Object { (& $ch.Pick $_) -and (& $notExpired $_) } | ForEach-Object { [pscustomobject]@{ Thumbprint = $_.Thumbprint; Subject = $(if ($_.Info.Subject) { $_.Info.Subject } else { $_.CAName }) } })
        if ($exp.Count -eq 0) { continue }
        $present = @($st.Certificates | ForEach-Object { $_.Thumbprint.ToUpperInvariant() })
        $ids = New-Object System.Collections.ArrayList
        foreach ($x in $exp) {
            $cid = Get-MspkiEntityId -Type 'CACertificate' -Key $x.Thumbprint
            if (-not (Test-MspkiEntity -Id $cid)) { continue }
            [void]$ids.Add($cid)
            $t = ([string]$x.Thumbprint).ToUpperInvariant()
            if ($present -contains $t) { Add-MspkiObservation -EntityId $cid -Kind 'Seen' -Source 'LocalStore' -Location $ch.Store -Confidence 'Confirmed' -Detail $(if (@($ent[$ch.Ent]) -contains $t) { 'Enterprise store (copied from AD)' } else { 'local or Group Policy store' }) }
            else { Add-MspkiObservation -EntityId $cid -Kind 'ExpectedMissing' -Source 'LocalStore' -Location $ch.Store -Confidence 'Confirmed' -Detail ('Published in AD {0}; not in this computer''s store' -f $ch.Container) }
        }
        $changedAt = [string](@($Inventory.Containers | Where-Object { $null -ne $_ -and [string]$_.Name -eq $ch.Container -and [string]$_.Kind -eq 'Object' } | ForEach-Object { $_.WhenChanged }) | Select-Object -First 1)
        [void]$out.Add((Test-MspkiTrustStoreCoverage -Container $ch.Container -Store $ch.Store -Expected $exp -Present $present -Enterprise @($ent[$ch.Ent]) -Why $ch.Why -EntityIds @($ids) -ContainerChanged $changedAt -Now $Now))
    }

    # 3. Lifecycle history and autoenrollment events.
    $readLogs = @($lc.Logs | Where-Object { $_.Read })
    if ($readLogs.Count -gt 0) {
        $byAction = @($lc.Events | Group-Object Action | Sort-Object Name | ForEach-Object { '{0} {1}' -f $_.Count, $_.Name })
        $times = @($lc.Events | Where-Object { $_.Time } | ForEach-Object { $_.Time } | Sort-Object)
        $ev = @($readLogs | ForEach-Object { $u = 0; if ($null -ne $_.PSObject.Properties['Unread']) { $u = [int]$_.Unread }; '{0}: {1} event(s) read{2}' -f $_.Name, $_.Count, $(if ($u -gt 0) { ', {0} record(s) could not be read' -f $u } else { '' }) })
        $unreadLc = 0; foreach ($l in $readLogs) { if ($null -ne $l.PSObject.Properties['Unread']) { $unreadLc += [int]$l.Unread } }
        if ($byAction.Count) { $ev += ('By action: {0}' -f ($byAction -join ', ')) }
        if ($times.Count) { $ev += ('Oldest {0}, newest {1}' -f $times[0], $times[-1]) }
        foreach ($e in @($lc.Events | Sort-Object Time -Descending | Select-Object -First 25)) { $ev += ('{0} {1}: {2} [{3}] template {4}, by {5} as {6}' -f $e.Time, $e.Action, (@($e.Subjects) | Select-Object -First 1), $e.Thumbprint, $(if ($e.TemplateName) { $e.TemplateName } else { '-' }), $e.Process, $e.Account) }
        [void]$out.Add((& $mk @{ Target = 'Certificate lifecycle events'; Status = 'Information'; StatusCode = 'OK'; Confidence = 'Confirmed'; Sources = @('Local:EventLog:Lifecycle')
            Message = ('Certificate lifecycle on this computer: {0} event(s) in the Lifecycle logs ({1}){2}.' -f @($lc.Events).Count, $(if ($byAction.Count) { $byAction -join ', ' } else { 'none' }), $(if ($unreadLc -gt 0) { '; {0} record(s) could not be read' -f $unreadLc } else { '' })); Evidence = $ev
            Notes = 'Windows writes one event when a certificate is enrolled, renewed, replaced, exported or deleted in a store, with the template, the process and the account. This is how the tool tells an autoenrolled certificate from a manual request.' }))
    }
    if ($ae.Read) {
        $all = @($ae.Events)
        $exp64 = @($all | Where-Object { $_.EventId -eq 64 })
        $fail = @($all | Where-Object { $_.Level -in @('Error', 'Warning') -and $_.EventId -ne 64 })
        foreach ($g in @($fail | Group-Object Provider, EventId)) {
            $last = @($g.Group | Sort-Object Time -Descending)[0]
            [void]$out.Add((& $mk @{ Target = ('{0} event {1}' -f $last.Provider, $last.EventId); Status = 'Warning'; StatusCode = 'ENROLLMENT_FAIL'; Severity = 'Low'; Confidence = 'Confirmed'; Sources = @('Local:EventLog:Application')
                Message = ('Certificate enrollment on this computer reported a problem {0} time(s), last at {1}: {2}' -f $g.Count, $last.Time, $last.Message)
                Evidence = @(@(('Provider {0}, event {1}, level {2}' -f $last.Provider, $last.EventId, $last.Level)) + @($last.Data.Keys | ForEach-Object { '{0} = {1}' -f $_, $last.Data[$_] }))
                Notes = 'Read from the Application log of this computer. The event text names the template and the CA when Windows knows them.' }))
        }
        $mine = @($stores['Cert:\CurrentUser\My'].Certificates) + @($stores['Cert:\LocalMachine\My'].Certificates) | Where-Object { $null -ne $_ } | ForEach-Object { $_.Thumbprint.ToUpperInvariant() }
        foreach ($g in @($exp64 | Group-Object { ([string]$_.Data['ObjId']).ToUpperInvariant() -replace '\s', '' })) {
            $tp = $g.Name
            $last = @($g.Group | Sort-Object Time -Descending)[0]
            if (-not $tp) {
                # Audit 4 L-2: the event names no certificate, so the run cannot tell which one or whether it is still in a store.
                [void]$out.Add((& $mk @{ Target = 'Autoenrollment expiry warning (no certificate named)'; Status = 'Warning'; StatusCode = 'OBJECT_EXPIRING'; Severity = 'Low'; Confidence = 'Confirmed'; Sources = @('Local:EventLog:Application')
                    Message = ('Autoenrollment warned {0} time(s) (last {1}) that a certificate is about to expire or has expired; the event does not name the certificate, so the tool cannot tell which one or whether it is still in a store.' -f $g.Count, $last.Time)
                    Evidence = @(('Context: {0}' -f $last.Data['Context']), ('Event text: {0}' -f $last.Message)) }))
                continue
            }
            $still = @($mine) -contains $tp
            [void]$out.Add((& $mk @{ Target = ('Certificate [{0}]' -f $tp); Status = $(if ($still) { 'Warning' } else { 'Information' }); StatusCode = $(if ($still) { 'OBJECT_EXPIRING' } else { 'OK' }); Severity = $(if ($still) { 'Low' } else { 'None' })
                Confidence = 'Confirmed'; Sources = @('Local:EventLog:Application', 'Local:CertStore')
                Message = $(if ($still) { 'Autoenrollment warned {0} time(s) (last {1}) that the certificate [{2}] is about to expire or has expired, and it is still in the store.' -f $g.Count, $last.Time, $tp } else { 'Autoenrollment warned {0} time(s) (last {1}) that the certificate [{2}] was about to expire; it is no longer in the store (renewed or removed).' -f $g.Count, $last.Time, $tp })
                Evidence = @(('Context: {0}' -f $last.Data['Context']), ('Event text: {0}' -f $last.Message)) }))
        }
    }

    # 4. Enrollment policy on this computer: template cache, autoenrollment policy, Remote Desktop template policy.
    $ev = @()
    foreach ($c in @($pol.TemplateCache)) {
        if ($null -ne $c.Error) { $ev += ('{0}: not readable ({1})' -f $c.Path, $c.Error.Message); continue }
        if (-not $c.Exists) { $ev += ('{0}: not present (no template downloaded for the {1} yet)' -f $c.Path, $c.Scope.ToLowerInvariant()); continue }
        $ev += ('{0}: {1} template(s), downloaded from AD at {2}' -f $c.Path, @($c.Templates).Count, $(if ($c.Timestamp) { $c.Timestamp } else { 'an unknown time' }))
        foreach ($tn in @($c.Templates)) {
            $tid = Get-MspkiEntityId -Type 'Template' -Key $tn
            if (Test-MspkiEntity -Id $tid) { Add-MspkiObservation -EntityId $tid -Kind 'Seen' -Source 'LocalPolicy' -Location $c.Path -Confidence 'Confirmed' -Detail ('{0} template cache (downloaded at {1})' -f $c.Scope, $c.Timestamp) }
        }
    }
    foreach ($a in @($pol.AutoEnrollment)) { $ev += ('Autoenrollment policy ({0}, {1}): {2}' -f $a.Scope.ToLowerInvariant(), $a.Path, $(if ($null -ne $a.Error) { 'not readable: ' + $a.Error.Message } else { Get-MspkiAutoEnrollmentPolicyText -Value $a.AEPolicy })) }
    $ev += ('Remote Desktop certificate template policy ({0}): {1}' -f $pol.RdpTemplate.Path, $(if ($rdpT) { $rdpT } else { 'not configured' }))
    if ($rdpT) {
        $tid = Get-MspkiEntityId -Type 'Template' -Key $rdpT
        if (Test-MspkiEntity -Id $tid) { Add-MspkiObservation -EntityId $tid -Kind 'Referenced' -Source 'LocalPolicy' -Location ($pol.RdpTemplate.Path + '\CertTemplateName') -Confidence 'Confirmed' -Detail 'Group Policy: Remote Desktop server certificate template' }
    }
    $hk = @($pol.TemplateCache | Where-Object { $_.Scope -eq 'Computer' }) | Select-Object -First 1
    [void]$out.Add((& $mk @{ Target = 'Enrollment policy on this computer'; Status = 'Information'; StatusCode = 'OK'; Confidence = 'Confirmed'; Sources = @('Local:Registry:CertificateTemplateCache', 'Local:Registry:AutoEnrollment', 'Local:Registry:TerminalServices')
        Message = ('Enrollment policy on this computer: template cache {0}; autoenrollment {1}; Remote Desktop template {2}.' -f $(if ($null -ne $hk -and $hk.Exists) { 'updated ' + $hk.Timestamp } else { 'not present' }), $(if ($aeOn) { 'enabled by policy' } else { 'not enabled by policy' }), $(if ($rdpT) { $rdpT } else { 'not set' }))
        Evidence = $ev; Notes = 'The template cache is what Windows downloaded from AD the last time autoenrollment ran; if its time is old, the autoenrollment refresh is not running on this computer. The CEP policy servers are reported in the CEP results.' }))

    # 5. Without Active Directory (not domain-joined, or no domain controller answered) the CAs and templates are unknown, so section 1
    # matched no certificate and section 2 had nothing to compare. What this computer still shows on its own: certificates from an AD CS
    # Enterprise CA (only those carry a certificate template extension), their chains from the local stores, the roots and NTAuth
    # certificates copied from AD at an earlier connection, and the enrollment history. Then how to see more.
    $adRead = $true   # an inventory that does not say (a test, an older caller) is taken as read
    if ($null -ne $Inventory.PSObject.Properties['AdRead']) { $adRead = [bool]$Inventory.AdRead }
    elseif ($null -ne $Inventory.PSObject.Properties['AdContext'] -and $null -ne $Inventory.AdContext) { $adRead = [bool]$Inventory.AdContext.Ready }
    if (-not $adRead) {
        # Audit 4 L-7: a domain controller that refused this account the read is not one that could not be reached; the advice differs.
        $refused = ($null -ne $Inventory.PSObject.Properties['AdReadIssue'] -and [string]$Inventory.AdReadIssue -eq 'Refused')
        $whyNot = $(if ($refused) { 'Active Directory refused this account the read of the PKI configuration (permission denied)' } else { 'Active Directory could not be read' })
        $seeMore = $(if ($refused) { 'Ask the directory owner why this account may not read the Public Key Services container (Authenticated Users can read it by default), then run again' } else { 'Connect to the domain network (or VPN) and run again' })
        $pool = New-Object System.Collections.ArrayList
        foreach ($sp in @('Cert:\LocalMachine\Root', 'Cert:\LocalMachine\CA')) { if ($null -eq $stores[$sp].Error) { foreach ($c in @($stores[$sp].Certificates)) { if ($null -ne $c) { [void]$pool.Add([pscustomobject]@{ Certificate = $c; Store = $sp }) } } } }
        $rootTps = @(); if ($null -eq $stores['Cert:\LocalMachine\Root'].Error) { $rootTps = @($stores['Cert:\LocalMachine\Root'].Certificates | Where-Object { $null -ne $_ } | ForEach-Object { $_.Thumbprint.ToUpperInvariant() }) }
        $soonDays = 30
        # Audit 4 V-2: a CA certificate in a chain that ends at an untrusted root is marked, so the map, the details and the finding tell it
        # from the real CA. When another certificate with the same name chains to a trusted root here, it is an untrusted look-alike.
        $trustedName = @{}
        $hasTrustedTwin = {
            param($subject)
            if (-not $trustedName.ContainsKey($subject)) {
                $hit = $false
                foreach ($pe in @($pool)) {
                    if ($pe.Certificate.Subject -ne $subject) { continue }
                    if ($rootTps -contains $pe.Certificate.Thumbprint.ToUpperInvariant()) { $hit = $true; break }
                    $pch = Get-MspkiLocalChain -Certificate $pe.Certificate -Pool @($pool) -RootThumbprints $rootTps -Now $Now
                    if ($pch.End -eq 'TrustedRoot' -and @($pch.Steps | Where-Object { $_.Signature -ne 'Valid' }).Count -eq 0) { $hit = $true; break }
                }
                $trustedName[$subject] = $hit
            }
            return [bool]$trustedName[$subject]
        }
        $nEnt = 0; $atRisk = 0; $ldapOnly = 0; $nVerified = 0
        $ownCa = New-Object System.Collections.ArrayList
        foreach ($sp in @('Cert:\CurrentUser\My', 'Cert:\LocalMachine\My')) {
            $st = $stores[$sp]
            if ($null -ne $st.Error) { continue }
            foreach ($c in @($st.Certificates | Where-Object { $null -ne $_ })) {
                $i = ConvertTo-MspkiLocalCertificateInfo -Certificate $c -Store $sp -Now $Now
                if (-not $i.TemplateOid -and -not $i.TemplateName) {
                    # FIX-4 of 2026-12-14 (C4-08): a standalone root's own certificate carries no template extension. In the machine store, where a CA
                    # keeps its own certificate, a self-signed CA certificate is listed as a fact, so a results file made on an offline root shows
                    # which root it was made on (the Migration Planner's evidence import reads that list). Never a problem finding.
                    if ($sp -eq 'Cert:\LocalMachine\My' -and $i.IsCA -and $i.Subject -and $i.Subject -eq $i.Issuer) {
                        $oid = Add-MspkiEntity -Type 'LocalCertificate' -Key $i.Thumbprint -Name $i.Subject -Properties @{ Subject = $i.Subject; Issuer = $i.Issuer; NotBefore = $i.NotBefore; NotAfter = $i.NotAfter; Expired = $i.Expired
                            Eku = @($i.Eku); DnsNames = @($i.DnsNames); Stores = @($sp); Origin = 'the self-signed certificate of a certification authority, in the machine store: where a CA keeps its own certificate' }
                        Add-MspkiObservation -EntityId $oid -Kind 'Seen' -Source 'LocalStore' -Location $sp -Confidence 'Confirmed' -Detail ('valid until {0}{1}' -f $i.NotAfter, $(if ($i.Expired) { ' (expired)' } else { '' }))
                        [void]$ownCa.Add(('Certificate of a certification authority on this computer: {0} [{1}], valid until {2}' -f $i.Subject, $i.Thumbprint, $i.NotAfter))
                    }
                    continue
                }
                $nEnt++
                $evs = @(); if ($lcByThumb.ContainsKey($i.Thumbprint)) { $evs = @($lcByThumb[$i.Thumbprint]) }
                # A version 2+ template is named in the certificate by OID only; the Lifecycle event of its enrollment also has the name.
                $evName = [string](@($evs | Where-Object { $_.TemplateName } | ForEach-Object { $_.TemplateName }) | Select-Object -First 1)
                $tplText = $(if ($i.TemplateName) { $i.TemplateName } elseif ($evName) { '{0} ({1}; the name from the Lifecycle event of its enrollment)' -f $evName, $i.TemplateOid } else { '{0} (the name is in AD)' -f $i.TemplateOid })
                $left = [math]::Floor(($c.NotAfter.ToUniversalTime() - $Now.ToUniversalTime()).TotalDays)
                $chain = Get-MspkiLocalChain -Certificate $c -Pool @($pool) -RootThumbprints $rootTps -Now $Now
                $cdp = @($i.Urls | Where-Object { $_ -like 'CDP: *' } | ForEach-Object { $_.Substring(5) })
                $onlyLdap = ($cdp.Count -gt 0 -and @($cdp | Where-Object { $_ -notmatch '^(?i)ldap://' }).Count -eq 0)
                if ($onlyLdap) { $ldapOnly++ }
                $cn = ConvertTo-MspkiLocalCommonName $i.Subject
                # Audit 4 H-1: the verdict follows the chain. A template extension says only what the certificate claims (anyone can put one
                # into a certificate); the chain from this computer's stores, with every signature checked, says whether the claim holds.
                $steps = @($chain.Steps)
                $expiredCa = @($steps | Where-Object { $_.Expired -and $_.Signature -ne 'Invalid' } | ForEach-Object { ConvertTo-MspkiLocalCommonName $_.Subject })
                $notYet = ($c.NotBefore.ToUniversalTime() -gt $Now.ToUniversalTime())
                # Verified: every signature checked and valid up to a root in the trusted Root store, and every CA certificate in date.
                $verified = ($chain.End -eq 'TrustedRoot' -and -not $chain.SelfSigned -and $steps.Count -gt 0 -and @($steps | Where-Object { $_.Signature -ne 'Valid' }).Count -eq 0 -and $expiredCa.Count -eq 0 -and -not $notYet)
                $claim = 'carries the template extension of an AD CS Enterprise CA'
                $problems = New-Object System.Collections.ArrayList   # { Status; Code; Severity; Text }, most serious first
                if ($chain.End -eq 'Invalid') {
                    $bad = @($steps | Where-Object { $_.Signature -eq 'Invalid' } | Select-Object -First 1)
                    [void]$problems.Add(@{ Status = 'Fail'; Code = 'SIGNATURE_INVALID'; Severity = 'High'; Text = ('its signature does not verify with the CA certificate {0} in this computer''s stores: it is not what it claims to be (a forged certificate, or one issued by another CA with the same name)' -f $(if ($bad.Count) { ConvertTo-MspkiLocalCommonName $bad[0].Subject } else { ConvertTo-MspkiLocalCommonName $i.Issuer })) })
                }
                if ($i.Expired) { [void]$problems.Add(@{ Status = 'Warning'; Code = 'OBJECT_EXPIRED'; Severity = 'Medium'; Text = ('it expired on {0}' -f $i.NotAfter) }) }
                if ($chain.SelfSigned) { [void]$problems.Add(@{ Status = 'Warning'; Code = 'CHAIN_UNTRUSTED_ROOT'; Severity = 'Medium'; Text = 'it is self-signed: no CA issued it, although it claims an Enterprise template' }) }
                elseif ($chain.End -eq 'UntrustedRoot') {
                    $twins = @($steps | Where-Object { $_.Signature -ne 'Invalid' -and (& $hasTrustedTwin $_.Subject) } | ForEach-Object { '{0} (thumbprint {1})' -f (ConvertTo-MspkiLocalCommonName $_.Subject), $_.Thumbprint.Substring(0, 8) })
                    $utext = 'its chain ends at a root that is not in this computer''s trusted Root store'
                    if ($twins.Count) { $utext += ('; it was issued through an untrusted look-alike: {0} has the same name as a CA that chains to a trusted root here, but another key' -f ($twins -join ', ')) }
                    [void]$problems.Add(@{ Status = 'Warning'; Code = 'CHAIN_UNTRUSTED_ROOT'; Severity = 'Medium'; Text = $utext })
                }
                if ($expiredCa.Count) { [void]$problems.Add(@{ Status = 'Warning'; Code = 'CHAIN_INVALID'; Severity = 'Medium'; Text = ('a CA certificate in its chain has expired ({0})' -f ($expiredCa -join ', ')) }) }
                if ($notYet) { [void]$problems.Add(@{ Status = 'Warning'; Code = 'CHAIN_INVALID'; Severity = 'Medium'; Text = ('it is not valid before {0}' -f $i.NotBefore) }) }
                if ($chain.End -eq 'TooLong') { [void]$problems.Add(@{ Status = 'Warning'; Code = 'CHAIN_INVALID'; Severity = 'Low'; Text = 'its chain is looping or longer than 6 certificates' }) }
                if ($chain.End -eq 'IssuerMissing') { [void]$problems.Add(@{ Status = 'Warning'; Code = 'CHAIN_PARTIAL'; Severity = 'Low'; Text = ('its issuer {0} is not in this computer''s stores, so the chain could not be checked here (Windows would have to download it)' -f (ConvertTo-MspkiLocalCommonName $chain.Missing)) }) }
                if (-not $i.Expired -and -not $notYet -and $left -le $soonDays) { [void]$problems.Add(@{ Status = 'Warning'; Code = 'OBJECT_EXPIRING'; Severity = 'Low'; Text = ('it expires in {0} day(s), on {1}; autoenrollment renews it only while this computer can reach a domain controller and the CA' -f $left, $i.NotAfter) }) }
                $status = 'Information'; $code = 'OK'; $sev = 'None'
                if ($problems.Count) { $status = $problems[0].Status; $code = $problems[0].Code; $sev = $problems[0].Severity; $atRisk++ }
                if ($verified) { $nVerified++ }
                # Audit 4 V-1: "could not be checked" only when a step really is Unchecked; an expired CA or a not-yet-valid certificate
                # spoils the chain's dates, not its signatures, and the problems above already say which date is wrong.
                $unchecked = @($steps | Where-Object { $_.Signature -eq 'Unchecked' }).Count
                $chainWords = $(if ($verified) { 'chains to a trusted root in this computer''s stores, every signature verified' }
                    elseif ($chain.End -eq 'TrustedRoot' -and -not $chain.SelfSigned -and $unchecked -gt 0) { 'chains to a trusted root in this computer''s stores, but a signature could not be checked here' }
                    elseif ($chain.End -eq 'TrustedRoot' -and -not $chain.SelfSigned -and $steps.Count -gt 0) { 'chains to a trusted root in this computer''s stores, every signature verified; only the dates are wrong' }
                    else { '' })
                $msg = $(if ($problems.Count) { 'The certificate {0} ({1}) {2}, but {3}.' -f $cn, $sp, $claim, (@($problems | ForEach-Object { $_.Text }) -join '; ') }
                    else { 'Certificate {0} ({1}) {2} and {3}; valid until {4}.' -f $cn, $sp, $claim, $chainWords, $i.NotAfter })
                if ($problems.Count -and $chainWords) { $msg += (' It {0}.' -f $chainWords) }
                if ($onlyLdap) { $msg += ' Its revocation list is published over LDAP only, which nothing outside the corporate network can reach.' }
                $evd = @(('Store: {0}' -f $sp), ('Issuer: {0}' -f $i.Issuer), ('Template: {0}. The certificate template extension is normally written by an AD CS Enterprise CA; only the chain shows whether this certificate really comes from one.' -f $tplText),
                    ('Valid: {0} to {1}{2}' -f $i.NotBefore, $i.NotAfter, $(if ($i.Expired) { ' (EXPIRED)' } else { ' ({0} day(s) left)' -f $left })),
                    ('Chain {0}' -f $chain.Text))
                if (@($i.DnsNames).Count) { $evd += ('DNS names: {0}' -f (@($i.DnsNames) -join ', ')) }
                foreach ($u in @($i.Urls)) { $evd += ('URL in the certificate, {0}' -f $u) }
                foreach ($ev in $evs) { $evd += ('Lifecycle event {0} ({1}) at {2}: by {3} as {4}, {5} context' -f $ev.EventId, $ev.Action, $ev.Time, $ev.Process, $ev.Account, $ev.Context) }
                # The graph: this certificate and the CA certificates of its local chain (the run found no CA in AD to link them to).
                $id = Add-MspkiEntity -Type 'LocalCertificate' -Key $i.Thumbprint -Name $i.Subject -Properties @{ Subject = $i.Subject; Issuer = $i.Issuer; NotBefore = $i.NotBefore; NotAfter = $i.NotAfter; Expired = $i.Expired
                    Template = $tplText; TemplateOid = $i.TemplateOid; Eku = @($i.Eku); DnsNames = @($i.DnsNames); Stores = @($sp) }
                Add-MspkiObservation -EntityId $id -Kind 'Seen' -Source 'LocalStore' -Location $sp -Confidence 'Confirmed' -Detail ('valid until {0}{1}' -f $i.NotAfter, $(if ($i.Expired) { ' (expired)' } else { '' }))
                # Links only where a signature was checked: Valid gives a Confirmed link, Unchecked (an algorithm this computer cannot verify
                # here) an Inferred one with a source that says so; a failed signature ends the chain with no link (audit 4 H-1).
                $ids = @($id); $from = $id
                foreach ($s in $steps) {
                    if ($s.Signature -eq 'Invalid') { break }
                    $cprops = @{ Subject = $s.Subject; NotAfter = $s.NotAfter }
                    if ($chain.End -eq 'UntrustedRoot' -and -not $chain.SelfSigned) {
                        if (& $hasTrustedTwin $s.Subject) { $cprops.Trust = 'Untrusted look-alike'; $cprops.TrustNote = 'Another CA certificate with this name chains to a trusted root on this computer; this one has another key and its chain ends at a root that is not trusted here. It is not the real CA.' }
                        else { $cprops.Trust = 'Root not trusted here'; $cprops.TrustNote = 'Its chain ends at a root that is not in this computer''s trusted Root store.' }
                        $cprops.Thumbprint = $s.Thumbprint
                    }
                    $cid = Add-MspkiEntity -Type 'CACertificate' -Key $s.Thumbprint -Name $s.Subject -Properties $cprops
                    Add-MspkiObservation -EntityId $cid -Kind 'Seen' -Source 'LocalStore' -Location $s.Store -Confidence 'Confirmed' -Detail ('valid until {0}' -f $s.NotAfter)
                    if ($s.Signature -eq 'Valid') { Add-MspkiRelation -From $from -Type 'issuedBy' -To $cid -Source 'LocalStore:SignatureVerified' -Confidence 'Confirmed' }
                    else { Add-MspkiRelation -From $from -Type 'issuedBy' -To $cid -Source 'LocalStore:SignatureUnchecked' -Confidence 'Inferred' }
                    $ids += $cid; $from = $cid
                }
                # Confirmed only when the chain verifies to a trusted root (or, for an expired certificate, when that much is still true).
                $conf = $(if ($verified) { 'Confirmed' } else { 'Inferred' })
                [void]$out.Add((& $mk @{ Target = ('{0} [{1}]' -f $i.Subject, $i.Thumbprint); Status = $status; StatusCode = $code; Severity = $sev; Confidence = $conf
                    Sources = @(('Local:CertStore:{0}' -f $sp), 'Certificate:TemplateExtension', 'Local:CertStore:LocalMachine\Root', 'Local:CertStore:LocalMachine\CA')
                    Message = $msg; Evidence = $evd; EntityIds = @($ids)
                    Notes = ('Read from this computer only: {0}, so the tool cannot say which CA in the forest issued it or whether the template still exists. {1} to see that.' -f $whyNot, $seeMore) }))
            }
        }
        $nRoot = @($ent['Root']).Count

        $nNt = @($ent['NTAuth']).Count
        $aeFail = @($ae.Events | Where-Object { $_.Level -in @('Error', 'Warning') -and $_.EventId -ne 64 })
        $hkTs = $(if ($null -ne $hk -and $hk.Exists) { [string]$hk.Timestamp } else { '' })
        $sum = @(
            ('{0} certificate(s) with the template extension of an AD CS Enterprise CA in the personal stores; {1} with a chain that verifies to a trusted root in this computer''s stores; {2} need attention (a broken or incomplete chain, expired, not yet valid, or expiring within {3} days); {4} with a revocation list over LDAP only' -f $nEnt, $nVerified, $atRisk, $soonDays, $ldapOnly),
            ('Enterprise Root store: {0} root certificate(s), and Enterprise NTAuth store: {1} certificate(s), copied from AD by Windows at an earlier connection to the domain' -f $nRoot, $nNt),
            ('Template cache: {0}' -f $(if ($hkTs) { 'last downloaded from AD at ' + $hkTs } else { 'not present' })),
            ('Autoenrollment: {0} by policy; {1} error or warning event(s) in the Application log{2}' -f $(if ($aeOn) { 'enabled' } else { 'not enabled' }), $aeFail.Count, $(if ($aeFail.Count) { ', last: ' + [string](@($aeFail | Sort-Object Time -Descending)[0].Message) } else { '' })),
            ('Certificate lifecycle events: {0}' -f @($lc.Events).Count)) + @($ownCa)
        [void]$out.Add((& $mk @{ Target = 'This computer, without Active Directory'; Status = 'Information'; StatusCode = 'OK'; Confidence = 'Confirmed'
            Sources = @('Local:CertStore', 'Local:EventLog', 'Local:Registry:CertificateTemplateCache')
            Message = ('Only this computer was checked: {4}. Locally: {0} certificate(s) with an Enterprise template ({1} need attention), {2} root(s) copied from AD earlier, template cache {3}. {5} to check the CAs, templates and publication.' -f $nEnt, $atRisk, $nRoot, $(if ($hkTs) { 'from ' + $hkTs } else { 'not present' }), $whyNot, $seeMore)
            Evidence = $sum
            Notes = 'Without Active Directory the tool cannot list the CAs, read their configuration, check the templates or test the CDP and AIA publication: those need the Configuration partition. Everything above was read from this computer''s certificate stores, event logs and registry.' }))
    }
    return $out.ToArray()
}
