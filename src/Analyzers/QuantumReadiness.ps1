# Quantum Readiness (PQC-1, docs/PQC-DESIGN.md): an inventory of the cryptography in the discovered PKI, a readiness stage with one next
# step, a fact per hierarchy, PQ-01 to PQ-12 planning findings and a presentation-ready model for the window page.
# Reads only what this run already holds (inventory, crypto sightings, the probe cache): it sends nothing and changes nothing.
# Never changes the PKI score or the exit code (D53): every finding carries the source 'Analysis:QuantumReadiness'.

$script:MspkiQrSource = 'Analysis:QuantumReadiness'
$script:MspkiQrKnowledgePath = Join-Path (Split-Path -Parent $PSScriptRoot) 'Knowledge\QuantumReadiness.psd1'
$script:MspkiQrKnowledge = $null
$script:MspkiQrDeprecated = [DateTime]::new(2031, 1, 1, 0, 0, 0, [DateTimeKind]::Utc)    # "after 2030" (NIST IR 8547)
$script:MspkiQrDisallowed = [DateTime]::new(2036, 1, 1, 0, 0, 0, [DateTimeKind]::Utc)    # "after 2035"
$script:MspkiQrClassRank = @{ PostQuantum = 1; Composite = 2; QuantumVulnerable = 3; Unknown = 4; WeakToday = 5 }
# What "weak today" covers, in the words of finding PQ-03. FIX-15 (owner decision D63): DSA at every size.
$script:MspkiQrWeakTodayText = 'a SHA-1 or MD5 signature, RSA under 2048 bits, a curve under 256 bits, or DSA, not approved for new signatures (FIPS 186-5)'
$script:MspkiQrWs2025Build = 26100
$script:MspkiQrWs2025Ubr = 32860                     # KB5087539, May 12, 2026 (verified on Microsoft Support, PQC-1)

function Get-MspkiQuantumKnowledge {
    # The Quantum Readiness knowledge file (data only), read once per session.
    [CmdletBinding()]
    param()
    if ($null -eq $script:MspkiQrKnowledge) { $script:MspkiQrKnowledge = Import-PowerShellDataFile -LiteralPath $script:MspkiQrKnowledgePath }
    return $script:MspkiQrKnowledge
}

function Get-MspkiQuantumOverallClass {
    # The class of an item: the worse of its key and signature classes (a missing one is ignored). Pure.
    [CmdletBinding()]
    param([AllowEmptyString()][string]$KeyClass, [AllowEmptyString()][string]$SignatureClass)
    $c = @(@($KeyClass, $SignatureClass) | Where-Object { $_ })
    if ($c.Count -eq 0) { return 'Unknown' }
    return @($c | Sort-Object { [int]$script:MspkiQrClassRank[$_] } -Descending)[0]
}

function ConvertTo-MspkiQuantumDn {
    # A distinguished name in one comparable spelling (case and spaces after commas ignored). Pure.
    [CmdletBinding()]
    param([AllowEmptyString()][string]$Name)
    return (([string]$Name) -replace ',\s+', ',').Trim().ToLowerInvariant()
}

function Format-MspkiQuantumAdminRight {
    # DAY-3 N2-1: "local Administrators on <host>" for each CA host that was not read (one phrase per host, joined). Pure.
    [CmdletBinding()]
    param([AllowEmptyCollection()][string[]]$Hosts = @())
    $h = @($Hosts | Where-Object { $_ } | Sort-Object -Unique)
    if ($h.Count -eq 0) { return (Get-MspkiRightPhrase -Kind LocalAdmin -Role 'each CA host') }
    return ((@($h | ForEach-Object { Get-MspkiRightPhrase -Kind LocalAdmin -Name $_ }) -join '; '))
}

function Get-MspkiQuantumPlatformVerdict {
    <#
    .SYNOPSIS
    Owner decision D52 for one CA host: can it issue ML-DSA? Returns { State (Capable, NotCapable, CouldNotCheck); Text; Basis }. Pure.

    .DESCRIPTION
    Windows Server 2025 (build 26100) is capable from update level 32860 (KB5087539) on. A later Windows Server build is the next release
    (Windows Server 2028), labelled "preview" while the host reports a pre-release channel. A CA whose own certificate already has an
    ML-DSA (or other post-quantum) key proves the platform by existence. Anything else, or a platform that was not read, says so plainly.
    #>
    [CmdletBinding()]
    param($Platform, [string]$Outcome = '', [bool]$HasPostQuantumCaCertificate = $false, [string]$HostName = '', [switch]$SkipNetwork)
    $adminRight = Get-MspkiRightPhrase -Kind LocalAdmin -Name $HostName -Role 'the CA host'
    $r = [pscustomobject][ordered]@{ State = 'CouldNotCheck'; Text = ''; Basis = '' }
    $os = ''
    if ($null -ne $Platform -and [bool]$Platform.OsRead -and [string]$Platform.OsBuild) {
        $build = 0; [void][int]::TryParse([string]$Platform.OsBuild, [ref]$build)
        $ubr = $(if ($null -ne $Platform.OsUbr) { [int64]$Platform.OsUbr } else { -1 })
        $full = $(if ($ubr -ge 0) { '{0}.{1}' -f $build, $ubr } else { '{0}' -f $build })
        $named = [string]$Platform.OsProductName
        if ($build -eq $script:MspkiQrWs2025Build) {
            $os = 'Windows Server 2025, build {0}' -f $full
            if ($ubr -ge $script:MspkiQrWs2025Ubr) { $r.State = 'Capable'; $r.Text = '{0}: KB5087539 (26100.32860) or later is installed, so this host can run an ML-DSA CA.' -f $os }
            elseif ($ubr -ge 0) { $r.State = 'NotCapable'; $r.Text = '{0}: below 26100.32860, so KB5087539 (May 2026) or a later cumulative update is not installed; AD CS on this host cannot issue ML-DSA yet.' -f $os }
            else { $r.State = 'CouldNotCheck'; $r.Text = '{0}: the update level (UBR) was not readable, so whether KB5087539 is installed is unknown.' -f $os }
        }
        elseif ($build -gt $script:MspkiQrWs2025Build) {
            $pre = ([string]$Platform.OsDisplayVersion -match '(?i)^(dev|canary|beta|preview)') -or ($named -match '(?i)preview|insider')
            $os = 'Windows Server 2028 build {0}{1}' -f $full, $(if ($pre) { ' (preview)' } else { '' })
            if ($named -and $named -notmatch '2028') { $os += (' (the host names itself "{0}")' -f $named) }
            $r.State = 'Capable'; $r.Text = '{0}: a Windows Server build after Windows Server 2025, which includes ML-DSA in AD CS.' -f $os
        }
        elseif ($build -gt 0) {
            $os = $(if ($named) { '{0}, build {1}' -f $named, $full } else { 'Windows build {0}' -f $full })
            $r.State = 'NotCapable'; $r.Text = '{0}: older than Windows Server 2025, so AD CS on this host cannot issue ML-DSA.' -f $os
        }
        $r.Basis = 'read on the CA host (HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion)'
    }
    else {
        $why = switch ($Outcome) {
            'Denied' { 'Could not check: reading the CA host''s build and update level needs {0}.' -f $adminRight }
            'NoAnswer' { 'Could not check: the CA host did not answer the read of its build and update level.' }
            'Skipped' { $(if ($SkipNetwork) { 'Could not check: this run made no network requests, so the CA host was not read.' } elseif (-not $HostName) { 'Could not check: the CA object in Active Directory names no host.' } else { 'Could not check: the CA host was not read in this run.' }) }
            'NoCaKey' { 'Could not check: the host holds no configuration of this CA, so nothing was read there.' }
            'Error' { 'Could not check: the read of the CA host failed.' }
            default { 'Could not check: the CA host''s build and update level were not read.' }
        }
        $r.Text = $why
    }
    if ($HasPostQuantumCaCertificate) {
        # Proof by existence: the CA already signs with a post-quantum key.
        if ($r.State -eq 'NotCapable') { $r.Text += ' Yet its CA certificate already has a post-quantum key: check which host really runs this CA.' }
        $r.State = 'Capable'
        if (-not $os) {
            $note = $(switch ($Outcome) { 'Denied' { ' (the host''s build was not read: it needs {0})' -f $adminRight } 'NoAnswer' { ' (the host''s build was not read: no answer)' } default { '' } })
            $r.Text = 'Its CA certificate already has a post-quantum key, so this CA issues post-quantum certificates' + $note + '.'
        }
        if (-not $r.Basis) { $r.Basis = 'its CA certificate (read from AD by any account)' }
    }
    return $r
}

function Get-MspkiQuantumTemplateProfile {
    <#
    .SYNOPSIS
    What a template offers for post-quantum certificates (design PQ-08, PQ-09). Returns { Name; Algorithm; PostQuantum; Capable;
    Compatibility; Provider; Purpose; Encrypts; Reasons }. Pure.

    .DESCRIPTION
    Microsoft Learn ("Configure certificate templates for ML-DSA"): an ML-DSA template needs Windows Server 2008 or later compatibility
    (schema version 3 or later), a CNG key storage provider and the Signature purpose. PostQuantum: the template already names a
    post-quantum algorithm. Encrypts: its purpose includes encryption or key agreement (no post-quantum path in AD CS yet).
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Template)
    $schema = [int]$Template.SchemaVersion
    $cs = $null; if ($null -ne $Template.PSObject.Properties['CryptoSettings']) { $cs = $Template.CryptoSettings }
    $alg = $(if ($null -ne $cs -and [string]$cs.AsymmetricAlgorithm) { [string]$cs.AsymmetricAlgorithm } else { '' })
    $providers = @(); if ($null -ne $Template.PSObject.Properties['Providers']) { $providers = @($Template.Providers | Where-Object { $_ }) }
    $keySpec = $null; if ($null -ne $Template.PSObject.Properties['KeySpec']) { $keySpec = $Template.KeySpec }
    $pkf = $null; if ($null -ne $Template.PSObject.Properties['KeyFlag']) { $pkf = $Template.KeyFlag }
    $serverVer = $(if ($null -ne $pkf) { ([int64]$pkf -band 0x0F000000) -shr 24 } else { -1 })
    $ksp = $(if ($providers.Count -eq 0) { $schema -ge 3 } else { @($providers | Where-Object { $_ -match '(?i)Key Storage Provider|Platform Crypto Provider' }).Count -gt 0 -and @($providers | Where-Object { $_ -notmatch '(?i)Key Storage Provider|Platform Crypto Provider' }).Count -eq 0 })
    $provider = $(if ($providers.Count -gt 0) { $providers -join '; ' } elseif ($schema -ge 3) { 'any key storage provider' } else { 'any cryptographic service provider' })
    $ku = $null; if ($null -ne $cs -and $null -ne $cs.KeyUsage) { $ku = [int64]$cs.KeyUsage }
    # msPKI-Key-Usage (CNG): 1 decrypt, 2 sign, 4 key agreement. pKIDefaultKeySpec: 1 key exchange (signature and encryption), 2 signature.
    $purpose = 'Unknown'
    if ($null -ne $ku) {
        $sign = (($ku -band 2) -ne 0) -or $ku -eq 0xFFFFFF; $enc = (($ku -band 5) -ne 0) -or $ku -eq 0xFFFFFF
        $purpose = $(if ($sign -and $enc) { 'Signature and encryption' } elseif ($enc) { 'Encryption' } elseif ($sign) { 'Signature' } else { 'Unknown' })
    }
    elseif ($null -ne $keySpec) { $purpose = $(if ([int]$keySpec -eq 2) { 'Signature' } elseif ([int]$keySpec -eq 1) { 'Signature and encryption' } else { 'Unknown' }) }
    $compat = $(if ($schema -le 2) { 'Windows Server 2003' } elseif ($serverVer -ge 2) { 'Windows Server 2008 or later' } else { 'schema version {0}' -f $schema })
    $reasons = New-Object System.Collections.ArrayList
    if ($schema -lt 3) { [void]$reasons.Add('Windows Server 2003 compatibility (schema version {0})' -f $schema) }
    if (-not $ksp) { [void]$reasons.Add('a legacy cryptographic service provider ({0})' -f $provider) }
    if ($purpose -ne 'Signature') { [void]$reasons.Add('purpose {0}, not Signature' -f $purpose.ToLowerInvariant()) }
    $pq = ($alg -match '(?i)^(ML-DSA|SLH-DSA|ML-KEM)')
    return [pscustomobject][ordered]@{
        Name = [string]$Template.Name; DisplayName = [string]$Template.DisplayName; SchemaVersion = $schema; Algorithm = $alg; PostQuantum = $pq
        Capable = ($pq -or $reasons.Count -eq 0); Compatibility = $compat; Provider = $provider; Purpose = $purpose
        Encrypts = ($purpose -in @('Encryption', 'Signature and encryption')); Reasons = @($reasons)
    }
}

function New-MspkiQuantumFinding {
    <#
    .SYNOPSIS
    One PQ finding with its planning card (what was found, why it matters, what to plan, sources) from the knowledge file. Always the
    QuantumReadiness category and the Analysis:QuantumReadiness source, so it never changes the score or the exit code (D53).
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$Id,
        [Parameter(Mandatory = $true)][string]$Target,
        [Parameter(Mandatory = $true)][string]$Message,
        [string]$Status = 'Information',
        [string]$Code = 'OK',
        [string]$Severity = 'Information',
        [string]$Confidence = 'Confirmed',
        [string[]]$Evidence = @(),
        [string[]]$Sources = @(),
        [string]$RelatedCA = '',
        [string[]]$Items = @(),
        [string[]]$CauseIds = @()
    )
    $k = Get-MspkiQuantumKnowledge
    $card = $k.Findings[$Id]
    $src = @{}; foreach ($s in $k.Sources) { $src[$s.Id] = $s }
    $links = @(foreach ($sid in @($card.Sources)) { if ($src.ContainsKey($sid)) { [pscustomobject][ordered]@{ Id = $sid; Title = $src[$sid].Title; Publisher = $src[$sid].Publisher; Url = $src[$sid].Url } } })
    $notes = 'Quantum Readiness ({0}): planning information. It never changes the PKI score or the exit code. Why it matters: {1} What to plan: {2}' -f $Id, $card.Why, $card.Plan
    $f = New-MspkiFinding -Category 'QuantumReadiness' -Target $Target -Status $Status -StatusCode $Code -Severity $Severity -Confidence $Confidence `
        -Sources (@($script:MspkiQrSource) + @($Sources | Where-Object { $_ })) -Message $Message -Stage 'Analysis' -Role 'Run' -Scope 'Local' `
        -Evidence (@($Evidence) + @($Items | ForEach-Object { 'Item: ' + $_ })) -Notes $notes -RelatedCA $RelatedCA -Rule $Id
    $causes = @($card.Causes)
    if ($CauseIds.Count -gt 0) { $causes = @(@($causes | Where-Object { $CauseIds -contains $_.Id }) + @($causes | Where-Object { $CauseIds -notcontains $_.Id })) }
    $rank = 0
    $diag = [pscustomobject][ordered]@{
        Topic = $Id; Title = [string]$card.Title; Summary = [string]$card.Why; Basis = 'Typical'; Verdict = ''; VerdictWhy = ''
        BasisNote = 'Quantum Readiness is planning information, not a fault: the reasons are ranked by how common they are, and "Fix" is what to plan.'
        Causes = @(foreach ($c in $causes) { $rank++; [pscustomobject][ordered]@{ Rank = $rank; Id = [string]$c.Id; Cause = [string]$c.Cause; Likelihood = $(if ($rank -eq 1) { 'Most common' } else { 'Possible' }); Supported = $false; Because = @(); Confirm = @($c.Confirm); Fix = @($c.Fix); FixOwner = 'PKI owner' } })
        Sources = $links; Match = 'QuantumReadiness'; Knowledge = [string]$k.Version
    }
    $f | Add-Member -NotePropertyName 'Diagnosis' -NotePropertyValue $diag -Force
    $f | Add-Member -NotePropertyName 'Quantum' -NotePropertyValue ([pscustomobject][ordered]@{ Id = $Id; Title = [string]$card.Title; WhatWasFound = $Message
            WhyItMatters = [string]$card.Why; WhatToPlan = [string]$card.Plan; Items = @($Items); Sources = $links }) -Force
    return $f
}

function Get-MspkiQuantumInventoryRow {
    # One row of the cryptographic inventory (design section 10) from a crypto sighting or an equivalent object. Pure.
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Sighting, [AllowEmptyString()][string]$Hierarchy = '')
    $s = $Sighting
    $to = $s.NotAfter
    $class = Get-MspkiQuantumOverallClass -KeyClass ([string]$s.KeyClass) -SignatureClass ([string]$s.SignatureClass)
    return [pscustomobject][ordered]@{
        Touchpoint = [string]$s.Touchpoint; Hierarchy = $Hierarchy; Item = [string]$s.Item; Role = [string]$s.Role; Subject = [string]$s.Subject; Issuer = [string]$s.Issuer
        KeyFamily = [string]$s.KeyFamily; KeyParameter = [string]$s.KeyText; KeyClass = [string]$s.KeyClass
        SignatureFamily = [string]$s.SignatureFamily; SignatureHash = [string]$s.SignatureHash; SignatureAlgorithm = [string]$s.SignatureText; SignatureClass = [string]$s.SignatureClass
        Class = $class; ClassLabel = (Get-MspkiCryptoClassLabel -Class $class)
        ValidFrom = $(if ($s.NotBefore) { ([DateTime]$s.NotBefore).ToString('yyyy-MM-ddTHH:mm:ssZ') } else { '' })
        ValidTo = $(if ($to) { ([DateTime]$to).ToString('yyyy-MM-ddTHH:mm:ssZ') } else { '' })
        After2030 = $(if ($to) { [DateTime]$to -ge $script:MspkiQrDeprecated } else { $null })
        After2035 = $(if ($to) { [DateTime]$to -ge $script:MspkiQrDisallowed } else { $null })
        SourceAddress = [string]$s.Address; SizeBytes = [int]$s.SizeBytes; KeyOid = [string]$s.KeyOid; SignatureOid = [string]$s.SignatureOid
        Thumbprint = [string]$s.Thumbprint; RelatedCA = [string]$s.RelatedCA
    }
}

function ConvertTo-MspkiQuantumSighting {
    # A CA certificate of the inventory (its Info object) in the shape of a crypto sighting. Pure.
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Info, [string]$Touchpoint, [string]$Role, [string]$Address = '', [string]$RelatedCA = '')
    $i = $Info
    $kc = [string]$i.KeyClass; $sc = [string]$i.SignatureClass
    $k = $null; $s = $null
    try { $k = Get-MspkiCryptoAlgorithm -Oid ([string]$i.KeyOid) } catch { $k = $null }
    try { $sx = Get-MspkiSignatureCrypto -Oid ([string]$i.SignatureOid) } catch { $sx = $null }
    return [pscustomobject][ordered]@{ Touchpoint = $Touchpoint; Item = 'Certificate'; Role = $Role; Address = $Address; RelatedCA = $RelatedCA
        Subject = [string]$i.Subject; Issuer = [string]$i.Issuer; Thumbprint = [string]$i.Thumbprint
        NotBefore = $(if ($i.NotBefore) { ([DateTime]$i.NotBefore).ToUniversalTime() } else { $null }); NotAfter = $(if ($i.NotAfter) { ([DateTime]$i.NotAfter).ToUniversalTime() } else { $null })
        SizeBytes = 0; KeyOid = [string]$i.KeyOid; KeyFamily = $(if ($null -ne $k) { [string]$k.Family } else { '' }); KeyText = [string]$i.KeyText; KeyClass = $kc; KeyCategory = 0
        SignatureOid = [string]$i.SignatureOid; SignatureFamily = $(if ($null -ne $sx) { [string]$sx.Family } else { '' }); SignatureText = [string]$i.SignatureText
        SignatureHash = $(if ($null -ne $sx) { [string]$sx.Hash } else { '' }); SignatureClass = $sc; SignatureCategory = 0; SelfIssued = [bool]$i.SelfIssued; Extra = '' }
}

function Get-MspkiQuantumUnreadText {
    # Why CA hosts were not read, in words: the exact right for each host that refused, and for the others the reason of each (it did not
    # answer, the run made no network requests, the read failed ...). The stage line and the cards PQ-06 and PQ-07 all use it, so they
    # cannot disagree (FIX-3C, C3C-03). -Need: how the sentence asks for the right ({0} = the right). -Missing: what is said of a host that
    # was read but did not give the value ({0} = the host). Pure.
    [CmdletBinding()]
    param([AllowEmptyCollection()][object[]]$Platforms = @(), [string]$Need = 'reading the build and update level needs {0}',
        [string]$Missing = 'the update level of {0} was not readable', [switch]$SkipNetwork)
    $parts = New-Object System.Collections.ArrayList
    $denied = @($Platforms | Where-Object { $_.Outcome -eq 'Denied' } | ForEach-Object { [string]$_.Host })
    if ($denied.Count -gt 0) { [void]$parts.Add(($Need -f (Format-MspkiQuantumAdminRight -Hosts $denied))) }
    foreach ($x in @($Platforms | Where-Object { $_.Outcome -ne 'Denied' })) {
        $h = $(if ($x.Host) { [string]$x.Host } else { 'the host of ' + [string]$x.CA })
        $why = $(if ($x.Outcome -eq 'NoAnswer') { '{0} did not answer' -f $h } elseif ($x.Read -or $x.Outcome -eq 'Read') { $Missing -f $h } elseif ($SkipNetwork) { 'this run made no network requests' }
            elseif (-not $x.Host) { 'the CA object of {0} in Active Directory names no host' -f [string]$x.CA } elseif ($x.Outcome -eq 'NoCaKey') { '{0} holds no configuration of the CA {1}' -f $h, [string]$x.CA }
            elseif ($x.Outcome -eq 'Error') { 'the read of {0} failed' -f $h } else { '{0} was not read in this run' -f $h })
        if (-not $parts.Contains($why)) { [void]$parts.Add($why) }
    }
    return ($parts -join '; ')
}

function Get-MspkiQuantumStageCriteria {
    <#
    .SYNOPSIS
    The criteria of the four readiness stages (design section 6), each met ($true), not met ($false) or "could not check" ($null), always
    with the evidence. Returns { Stage1; Stage2; Stage3; Stage4; Partial }. Pure.

    .DESCRIPTION
    "Not met" is said only when this run holds the evidence for it. What was not read is "could not check" and says why: the exact right
    and host when the read was refused, no answer, no network requests in this run, or an algorithm this Windows cannot verify. Partial:
    reasons of this kind that decide a criterion of stage 2 or 3 and that the coverage of the run does not already give.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]$Inventory,
        [AllowEmptyCollection()][object[]]$CaRows = @(),
        [AllowEmptyCollection()][object[]]$Rows = @(),
        [AllowEmptyCollection()][object[]]$Platforms = @(),
        [AllowEmptyCollection()][object[]]$Templates = @(),
        [AllowEmptyCollection()][object[]]$HierarchyFacts = @(),
        [AllowEmptyCollection()][object[]]$Findings = @(),
        [AllowEmptyString()][string]$WatchAddress = '',
        # PQC-2 (PQ1-2): what the issued-certificate reader counted: { CAs; Read; Others; Self; Short }; $null when it was not asked for.
        # Short (C4-02): one sentence for every CA whose certificates were read only in part.
        $Issued = $null,
        [switch]$SkipNetwork
    )
    $new = { param($Text, $Met, $Evidence) [pscustomobject]@{ Text = $Text; Met = $Met; Evidence = $Evidence } }
    $partial = New-Object System.Collections.ArrayList
    $adText = 'the PKI containers of Active Directory were not read: it needs a domain account with the Read permission on CN=Public Key Services in the Configuration partition (every domain user has it by default) and a domain controller that answers'
    $noNet = 'this run made no network requests'
    $isPq = { param($c) [string]$c -in @('PostQuantum', 'Composite') }
    # REL-2D (C3C-05): the list of Enterprise CAs could not be read although Active Directory answered: "none found" is then not known.
    $caListWhy = ''
    $caList = @($Findings | Where-Object { $null -ne $_ -and [string]$_.Category -eq 'CA' -and [string]$_.Target -eq 'Enrollment Services' -and [string]$_.StatusCode -notin @('NOT_DISCOVERED', 'NOT_CONFIGURED', 'OK') })
    if ($caList.Count -gt 0) {
        $caListWhy = $(if ([string]$caList[0].StatusCode -eq 'PERMISSION_DENIED') { 'the list of Enterprise CAs was not read: it needs a domain account with the Read permission on CN=Enrollment Services, under CN=Public Key Services in the Configuration partition (every domain user has it by default)' }
            else { 'the list of Enterprise CAs was not read: the read of CN=Enrollment Services in Active Directory failed' })
    }

    # --- Stage 1 ---
    $unknown = @($CaRows | Where-Object { $_.Class -eq 'Unknown' }).Count
    $t1 = 'Every CA certificate found has a key and signature algorithm this product can name'
    $s1 = $(if ($CaRows.Count -gt 0) { & $new $t1 ($unknown -eq 0) ('{0} CA certificate(s), {1} unknown' -f $CaRows.Count, $unknown) }
        elseif (-not $Inventory.AdRead) { & $new $t1 $null $adText }
        else { & $new $t1 $false 'no CA certificate was found' })

    # --- Stage 2 ---
    $capable = @($Platforms | Where-Object { $_.State -eq 'Capable' })
    $unread = @($Platforms | Where-Object { $_.State -eq 'CouldNotCheck' })
    $t2a = 'At least one CA platform can issue ML-DSA'
    $s2a = $(if ($capable.Count -gt 0) { & $new $t2a $true (@($capable | ForEach-Object { $_.CA }) -join ', ') }
        elseif ($unread.Count -gt 0) { & $new $t2a $null ('{0} of {1} CA host(s) could not be checked: {2}' -f $unread.Count, $Platforms.Count, (Get-MspkiQuantumUnreadText -Platforms $unread -SkipNetwork:$SkipNetwork)) }
        elseif ($Platforms.Count -gt 0) { & $new $t2a $false ('{0} CA host(s) read, none can issue ML-DSA' -f $Platforms.Count) }
        elseif (-not $Inventory.AdRead) { & $new $t2a $null $adText }
        elseif ($caListWhy) { & $new $t2a $null $caListWhy }
        else { & $new $t2a $false 'no Enterprise CA was found' })

    $t2b = 'At least one template can issue post-quantum certificates (Windows Server 2008 compatibility or later, CNG, Signature purpose)'
    $able = @($Templates | Where-Object { $_.Capable }).Count
    # A template that lacks nothing but a readable purpose could be one: that is not a "no".
    $unsure = @($Templates | Where-Object { -not $_.Capable -and $_.Purpose -eq 'Unknown' -and @($_.Reasons).Count -eq 1 })
    $s2b = $(if (-not $Inventory.TemplatesRead) { & $new $t2b $null 'the certificate templates were not read: it needs a domain account with the Read permission on CN=Certificate Templates, under CN=Public Key Services in the Configuration partition (every domain user has it by default), and a domain controller that answers' }
        elseif ($able -gt 0) { & $new $t2b $true ('{0} template(s)' -f $able) }
        elseif ($unsure.Count -gt 0) { & $new $t2b $null ('the purpose of {0} template(s) could not be read: {1}' -f $unsure.Count, (@($unsure | Select-Object -First 5 | ForEach-Object { $_.Name }) -join ', ')) }
        else { & $new $t2b $false ('0 of {0} template(s)' -f $Templates.Count) })

    # Which CAs publish both their certificate and their CRL over HTTP, as the CA itself says: Yes, No, or Unknown when the CA was not read
    # or did not give one of the two lists (REL-2D, C3C-05), unless the other list alone already says No.
    $http = @{}; $notGiven = @{}
    foreach ($ca in @($Inventory.EnterpriseCAs | Where-Object { $null -ne $_ })) {
        $sc = $(if ($null -ne $ca.Properties) { @($ca.Properties.SigningCertificates | Where-Object { $null -ne $_ }) | Select-Object -Last 1 } else { $null })
        if ($null -eq $sc) { $http[[string]$ca.Name] = 'Unknown'; continue }
        $failed = @($(if ($null -ne $ca.Properties.PSObject.Properties['PropertyErrors']) { $ca.Properties.PropertyErrors }) | Where-Object { $null -ne $_ } | ForEach-Object { [string]$_.Property })
        $at = $(if ($null -ne $sc.PSObject.Properties['Index']) { '[{0}]' -f $sc.Index } else { '' })
        $lists = @(foreach ($pair in @('CertAiaUrls', $sc.AiaUrls), @('CertCdpUrls', $sc.CdpUrls)) {
                if (@($pair[1] | Where-Object { [string]$_ -match '^(?i)https?://' }).Count -gt 0) { 'Yes' } elseif ($failed -contains ($pair[0] + $at)) { 'Unknown' } else { 'No' } })
        $http[[string]$ca.Name] = $(if ($lists -contains 'No') { 'No' } elseif ($lists -contains 'Unknown') { 'Unknown' } else { 'Yes' })
        if ($http[[string]$ca.Name] -eq 'Unknown') { $notGiven[[string]$ca.Name] = $true }
    }
    $caUnread = { param([string[]]$Names)
        (@(foreach ($n in $Names) {
                    $refused = @($Findings | Where-Object { $null -ne $_ -and [string]$_.Category -eq 'CA' -and [string]$_.StatusCode -eq 'PERMISSION_DENIED' -and @($_.Sources) -match '^CA:' -and ([string]$_.Target -eq $n -or [string]$_.RelatedCA -eq $n) }).Count -gt 0
                    $(if ($notGiven.ContainsKey($n)) { '{0}: the CA answered, but did not give them' -f $n } elseif ($SkipNetwork) { '{0}: {1}' -f $n, $noNet } elseif ($refused) { '{0}: it needs {1}' -f $n, (Get-MspkiRightPhrase -Kind CaRead -Name $n) } else { '{0}: the CA did not answer' -f $n })
                }) -join '; ') }
    $t2c = 'CA certificates and CRLs of a capable CA are published over HTTP'
    $good = @($capable | Where-Object { $http[[string]$_.CA] -eq 'Yes' })
    $maybe = @($Platforms | Where-Object { $_.State -ne 'NotCapable' -and $http[[string]$_.CA] -ne 'No' })
    $s2c = $(if ($good.Count -gt 0) { & $new $t2c $true (@($good | ForEach-Object { $_.CA }) -join ', ') }
        elseif ($maybe.Count -gt 0) {
            $why = New-Object System.Collections.ArrayList
            $onHttp = @($maybe | Where-Object { $http[[string]$_.CA] -eq 'Yes' }); $noUrl = @($maybe | Where-Object { $http[[string]$_.CA] -eq 'Unknown' })
            $noBuild = @($maybe | Where-Object { $_.State -eq 'CouldNotCheck' })
            if ($onHttp.Count -gt 0) { [void]$why.Add(('published over HTTP by {0}' -f (@($onHttp | ForEach-Object { $_.CA }) -join ', '))) }
            if ($noUrl.Count -gt 0) { [void]$why.Add(('the publication addresses were not read ({0})' -f (& $caUnread @($noUrl | ForEach-Object { [string]$_.CA })))) }
            if ($noBuild.Count -gt 0) { [void]$why.Add(('whether {0} can issue ML-DSA could not be checked: {1}' -f (@($noBuild | ForEach-Object { $_.CA }) -join ', '), (Get-MspkiQuantumUnreadText -Platforms $noBuild -SkipNetwork:$SkipNetwork))) }
            if (@($noUrl | Where-Object { $_.State -eq 'Capable' }).Count -gt 0) { [void]$partial.Add(('the publication addresses of {0} CA(s) were not read ({1})' -f $noUrl.Count, (& $caUnread @($noUrl | ForEach-Object { [string]$_.CA })))) }
            & $new $t2c $null ($why -join '; ')
        }
        elseif ($capable.Count -gt 0) { & $new $t2c $false ('{0} can issue ML-DSA, but does not publish both over HTTP' -f (@($capable | ForEach-Object { $_.CA }) -join ', ')) }
        elseif ($Platforms.Count -gt 0) { & $new $t2c $false 'no CA that could issue ML-DSA publishes both over HTTP' }
        elseif (-not $Inventory.AdRead) { & $new $t2c $null $adText }
        elseif ($caListWhy) { & $new $t2c $null $caListWhy }
        else { & $new $t2c $false 'no Enterprise CA was found' })

    # --- Stage 3: the three lines are about one pilot hierarchy, the one that is furthest along ---
    $t3 = @('A post-quantum hierarchy with a complete, verified chain from a post-quantum root', 'Its CRLs are published and were fetched over HTTP in this run', 'At least one post-quantum template is published on its issuing CA')
    $best = $null
    foreach ($hf in @($HierarchyFacts | Where-Object { $_.Fact -eq 'PostQuantum' -and $_.RootKind })) {
        $issuing = @($hf.CAs | Where-Object { $_ } | ForEach-Object { [string]$_ })
        $chain = @($Findings | Where-Object { $null -ne $_ -and [string]$_.Category -eq 'Hierarchy' -and $issuing -contains [string]$_.Target -and [string]$_.Message -match '(?i)^(Chain of |Not checked: this Windows can''t verify the signature algorithm in the chain of |The signatures in the chain of )' })
        $open = @($chain | Where-Object { [string]$_.StatusCode -eq 'UNSUPPORTED' })
        $x = [pscustomobject]@{ Root = [string]$hf.Root; Lines = @(); Limit = '' }
        $l1 = $(if (@($chain | Where-Object { [string]$_.StatusCode -eq 'OK' -and [string]$_.Message -match '(?i) is complete' }).Count -gt 0) { & $new $t3[0] $true ('{0}: chain complete and verified' -f $hf.Root) }
            elseif ($open.Count -gt 0) {
                $alg = [regex]::Match((@($open[0].Evidence) -join "`n"), 'this Windows can''t verify ([^\r\n]+?)\.(?:\s|$)')
                $limit = $(if ($alg.Success) { 'this Windows can''t verify {0}' -f $alg.Groups[1].Value } elseif ([string]$open[0].Message -match '^Not checked: this Windows') { 'this Windows can''t verify the signature algorithm' } else { 'the signatures could not be checked on this computer' })
                $x.Limit = 'the chain of the hierarchy {0} was not checked: {1}' -f $hf.Root, $limit
                & $new $t3[0] $null ('{0}: chain not checked: {1}' -f $hf.Root, $limit)
            }
            elseif ($chain.Count -gt 0) { & $new $t3[0] $false ('{0}: {1}' -f $hf.Root, ([string]$chain[0].Message).TrimEnd('.')) }
            elseif ($issuing.Count -eq 0 -and $caListWhy) { & $new $t3[0] $null ('{0}: {1}' -f $hf.Root, $caListWhy) }
            elseif ($issuing.Count -eq 0) { & $new $t3[0] $false ('{0}: no issuing CA of this hierarchy was found' -f $hf.Root) }
            else { & $new $t3[0] $null ('{0}: this run has no result for the chain of {1}' -f $hf.Root, ($issuing -join ', ')) })
        $crls = @($Rows | Where-Object { $_.Hierarchy -eq $hf.Root -and $_.Touchpoint -eq 'CDP' -and $_.SourceAddress -match '^(?i)https?://' -and (& $isPq $_.SignatureClass) }).Count
        $l2 = $(if ($crls -gt 0) { & $new $t3[1] $true ('{0}: {1} post-quantum CRL(s) fetched over HTTP' -f $hf.Root, $crls) }
            elseif ($SkipNetwork) { & $new $t3[1] $null ('{0}: {1}' -f $hf.Root, $noNet) }
            else { & $new $t3[1] $false ('{0}: none of its CRLs was fetched over HTTP in this run' -f $hf.Root) })
        $tpl = @($Templates | Where-Object { $_.PostQuantum -and @($_.PublishedOn | Where-Object { $issuing -contains [string]$_ }).Count -gt 0 } | ForEach-Object { [string]$_.Name })
        $l3 = $(if ($tpl.Count -gt 0) { & $new $t3[2] $true ('{0}: {1}' -f $hf.Root, ($tpl -join ', ')) }
            elseif (-not $Inventory.TemplatesRead) { & $new $t3[2] $null ([string]$s2b.Evidence) }
            elseif ($issuing.Count -eq 0 -and $caListWhy) { & $new $t3[2] $null ('{0}: {1}' -f $hf.Root, $caListWhy) }
            else { & $new $t3[2] $false ('{0}: no post-quantum template is published on its CAs' -f $hf.Root) })
        $x.Lines = @($l1, $l2, $l3)
        $rank = { param($y) 10 * @($y.Lines | Where-Object { $_.Met -eq $true }).Count + @($y.Lines | Where-Object { $null -eq $_.Met }).Count }
        if ($null -eq $best -or (& $rank $x) -gt (& $rank $best)) { $best = $x }
    }
    if ($null -ne $best) { $s3 = @($best.Lines); if ($best.Limit) { [void]$partial.Add($best.Limit) } }
    else {
        $open = @($HierarchyFacts | Where-Object { $_.Fact -eq 'Unclassified' })
        $s3 = @(foreach ($x in $t3) {
                if (-not $Inventory.AdRead) { & $new $x $null $adText }
                elseif ($open.Count -gt 0) { & $new $x $null ('{0} of {1} hierarchies could not be classified: {2}' -f $open.Count, $HierarchyFacts.Count, (@($open | ForEach-Object { $_.Root }) -join ', ')) }
                else { & $new $x $false ('no post-quantum hierarchy among the {0} found' -f $HierarchyFacts.Count) }
            })
    }

    # --- Stage 4: certificates in use, presented by a watched address or a PKI service, or (PQC-2, PQ1-2) still valid and issued by a CA to a
    # requester other than this computer, the running account and the servers of this PKI. A post-quantum certificate in this computer's own
    # store, or issued to one of these, shows that enrollment works, which is pilot work, not use outside the pilot. "Not met" needs both
    # places read: without the issued certificates this run cannot know that there is none. ---
    $t4 = 'Post-quantum or composite certificates in use outside the pilot (presented by a watched address or a PKI service, or still valid and issued by a CA to a requester other than this computer, the running account and the servers of this PKI)'
    $seen = @($Rows | Where-Object { $_.Touchpoint -in @('WatchList', 'TLS') })
    $inUse = @($seen | Where-Object { & $isPq $_.Class }).Count
    $local = @($Rows | Where-Object { $_.Touchpoint -eq 'ThisComputer' -and (& $isPq $_.Class) }).Count
    $icRead = $(if ($null -ne $Issued) { [int]$Issued.Read } else { 0 }); $icCut = @($(if ($null -ne $Issued -and $null -ne $Issued.PSObject.Properties['Short']) { $Issued.Short }) | Where-Object { $_ }); $icAll = ($null -ne $Issued -and [int]$Issued.CAs -gt 0 -and $icRead -eq [int]$Issued.CAs -and $icCut.Count -eq 0)
    $icText = $(if ($icRead -gt 0) { '{0} valid post-quantum certificate(s) issued to other requesters, {1} to this computer, the running account or a server of this PKI (pilot evidence)' -f [int]$Issued.Others, [int]$Issued.Self } else { 'issued certificates were not read' })
    if ($icRead -gt 0 -and $icRead -lt [int]$Issued.CAs) { $icText += '; the issued certificates of {0} of {1} CA(s) were not read' -f ([int]$Issued.CAs - $icRead), [int]$Issued.CAs }
    if ($icCut.Count -gt 0) { $icText += '; ' + ($icCut -join '; ') }
    $open4 = $(if ($seen.Count -eq 0) { $(if ($SkipNetwork) { $noNet } else { 'this run saw no certificate of a watched address or a PKI service' }) }
        elseif ($WatchAddress -and @($seen | Where-Object { $_.Touchpoint -eq 'WatchList' }).Count -eq 0) { 'no watched address gave a certificate in this run' } else { '' })
    $counts = '{0} in use, {1} certificate(s) seen; {2}; {3} on this computer (counted as pilot evidence)' -f $inUse, $seen.Count, $icText, $local
    # REL-2D (C3C-05): the watched addresses (those that have a certificate to show) that gave none in this run.
    $answered = @($seen | Where-Object { $_.Touchpoint -eq 'WatchList' } | ForEach-Object { (ConvertTo-MspkiWatchTarget -Address ([string]$_.SourceAddress)).Url })
    $silent = @(@($WatchAddress -split ',\s*' | Where-Object { $_ } | ForEach-Object { ConvertTo-MspkiWatchTarget -Address $_ }) | Where-Object { $_.Valid -and $answered -notcontains $_.Url } | ForEach-Object { [string]$_.Address })
    $s4 = $(if ($inUse -gt 0 -or ($icRead -gt 0 -and [int]$Issued.Others -gt 0)) { & $new $t4 $true $counts }
        elseif ($open4) { & $new $t4 $null ('{0}; {1}' -f $open4, $icText) }
        elseif ($silent.Count -gt 0) { & $new $t4 $null ('{0}; no certificate from {1} watched address(es): {2}' -f $counts, $silent.Count, (@($silent | Select-Object -First 5) -join ', ')) }
        elseif (-not $icAll) { & $new $t4 $null $counts }
        else { & $new $t4 $false $counts })
    return [pscustomobject]@{ Stage1 = @($s1); Stage2 = @($s2a, $s2b, $s2c); Stage3 = @($s3); Stage4 = @($s4); Partial = @($partial)
        # What the later stages were judged on, for the sentence that keeps the fact when an earlier stage holds the PKI back (D100).
        PilotRoot = $(if ($null -ne $best) { [string]$best.Root } else { '' })
        InUse = [Math]::Max(@($seen | Where-Object { & $isPq $_.Class } | Group-Object { '{0}|{1}|{2}|{3}' -f $_.Subject, $_.Issuer, $_.ValidFrom, $_.ValidTo }).Count, $(if ($icRead -gt 0) { [int]$Issued.Others } else { 0 })) }
}

function Get-MspkiQuantumStageNumber {
    <#
    .SYNOPSIS
    The readiness stage from the criteria: the last stage of the unbroken run from stage 1 whose lines are all met (owner decision D100).
    A line that is not met or could not be checked ends the run, whatever the later stages show. Pure.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Criteria)
    $n = 0
    foreach ($list in @(, @($Criteria.Stage1)) + @(, @($Criteria.Stage2)) + @(, @($Criteria.Stage3)) + @(, @($Criteria.Stage4))) {
        if (@($list | Where-Object { $_.Met -ne $true }).Count -gt 0) { break }
        $n++
    }
    return $n
}

function Invoke-MspkiQuantumReadinessAnalysis {
    <#
    .SYNOPSIS
    Builds the Quantum Readiness section of a run: { Findings; Model }. Reads only this run's data (no network, no writes).

    .OUTPUTS
    Findings: PQ-01 to PQ-12 (category QuantumReadiness; exit-neutral). Model: the presentation-ready data the window page, the report and
    the QuantumInventory export use (Stage, Stages, Timeline, Hierarchies, Inventory, Templates, Platforms, Cards, LearningCards,
    Coverage, Counts, ExecutiveLine).
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]$Discovery,
        $Findings = @(),
        [int]$TimeoutSeconds = 5,
        [switch]$SkipNetwork,
        [DateTime]$Now = (Get-MspkiUtcNow)
    )
    $k = Get-MspkiQuantumKnowledge
    $inv = $Discovery.Inventory
    $out = New-Object System.Collections.ArrayList
    $coverage = New-Object System.Collections.ArrayList
    $addCov = { param($t, $state, $detail, $account) [void]$coverage.Add([pscustomobject][ordered]@{ Touchpoint = $t; State = $state; Detail = $detail; Account = $account }) }
    $params = @{}; try { $params = Get-MspkiRunValue -Name 'Parameters' } catch { $params = @{} }; if ($null -eq $params) { $params = @{} }

    # --- Hierarchies (pure; the same builder the window and the report use) ---
    $hier = $null
    try { $hier = Get-MspkiCaHierarchy -Inventory $inv } catch { $hier = $null }
    $tpToRoot = @{}; $dnToRoot = @{}; $nodeByTp = @{}
    foreach ($h in @($(if ($null -ne $hier) { $hier.Hierarchies } else { @() }))) {
        foreach ($n in @($h.Nodes)) {
            if ($n.Thumbprint) { $tpToRoot[[string]$n.Thumbprint] = [string]$h.Root; $nodeByTp[[string]$n.Thumbprint] = $n }
            if ($n.Subject) { $dnToRoot[(ConvertTo-MspkiQuantumDn $n.Subject)] = [string]$h.Root }
        }
    }
    $rootOf = { param($tp, $subject, $issuer)
        if ($tp -and $tpToRoot.ContainsKey($tp)) { return $tpToRoot[$tp] }
        $d1 = ConvertTo-MspkiQuantumDn $subject; if ($d1 -and $dnToRoot.ContainsKey($d1)) { return $dnToRoot[$d1] }
        $d2 = ConvertTo-MspkiQuantumDn $issuer; if ($d2 -and $dnToRoot.ContainsKey($d2)) { return $dnToRoot[$d2] }
        return '' }

    # --- 1. Inventory rows: every touchpoint (design section 3) ---
    $rows = New-Object System.Collections.ArrayList
    $caInfo = @{}
    foreach ($c in @($inv.CACertificates | Where-Object { $null -ne $_ -and $null -ne $_.Info })) {
        $tp = [string]$c.Thumbprint; $caInfo[$tp] = $c
        $adSrc = @(@($c.Sources) | Where-Object { [string]$_ -like 'AD:*' } | ForEach-Object { ([string]$_).Substring(3) })
        $touch = $(if ($adSrc.Count -gt 0) { 'AD' } else { 'CA' })
        $addr = $(if ($adSrc.Count -gt 0) { 'AD containers: ' + ($adSrc -join ', ') } else { 'CA properties' })
        $role = $(if ([bool]$c.Info.SelfIssued) { 'Root' } else { 'CA' })
        $s = ConvertTo-MspkiQuantumSighting -Info $c.Info -Touchpoint $touch -Role $role -Address $addr -RelatedCA ([string]$c.CAName)
        [void]$rows.Add((Get-MspkiQuantumInventoryRow -Sighting $s -Hierarchy (& $rootOf $tp $c.Info.Subject $c.Info.Issuer)))
    }
    foreach ($kra in @($inv.Kra | Where-Object { $null -ne $_ })) {
        foreach ($x in @($kra.Certificates | Where-Object { $_ -is [System.Security.Cryptography.X509Certificates.X509Certificate2] })) {
            Add-MspkiCryptoSighting -Touchpoint 'AD' -Role 'KRA' -Address 'AD container: KRA' -Certificate $x
        }
    }
    # The CRLs each CA holds itself (CA properties, read by any account that may ask the CA).
    foreach ($ca in @($inv.EnterpriseCAs | Where-Object { $null -ne $_ -and $null -ne $_.Properties })) {
        foreach ($sc in @($ca.Properties.SigningCertificates | Where-Object { $null -ne $_ })) {
            foreach ($crl in @($sc.BaseCrl, $sc.DeltaCrl)) {
                if ($null -eq $crl -or $crl -is [string] -or -not $crl.PSObject.Properties['SignatureAlgorithm']) { continue }
                Add-MspkiCryptoSighting -Touchpoint 'CA' -Address ([string]$ca.Config) -RelatedCA ([string]$ca.Name) -Crl $crl
            }
        }
    }
    # TLS certificates the run's own probes received (CA hosts, PKI web hosts, CEP, CES, NDES); watched addresses are counted separately.
    $hostRole = @{}
    foreach ($ca in @($inv.EnterpriseCAs | Where-Object { $null -ne $_ -and $_.DnsHostName })) { $hostRole[([string]$ca.DnsHostName).ToLowerInvariant()] = 'CA host' }
    foreach ($l in @($inv.Leads | Where-Object { $null -ne $_ -and $_.Host })) {
        $hn = ([string]$l.Host).ToLowerInvariant()
        if (-not $hostRole.ContainsKey($hn)) { $hostRole[$hn] = $(switch ([string]$l.Kind) { 'CEP' { 'CEP' } 'CES' { 'CES' } 'NDES' { 'NDES' } 'OCSP' { 'OCSP' } default { 'PKI web' } }) }
    }
    foreach ($n in @($inv.NdesHosts | Where-Object { $_ })) { $hn = $(if ($n -is [string]) { $n } else { [string]$n.Host }); if ($hn) { $hostRole[$hn.ToLowerInvariant()] = 'NDES' } }
    $watched = @{}; foreach ($w in @(Get-MspkiCryptoSighting | Where-Object { $_.Touchpoint -eq 'WatchList' })) { $watched[[string]$w.Thumbprint] = $true }
    $tlsSeen = 0
    foreach ($t in @(Get-MspkiProbeCacheEntryList -Prefix 'tls|')) {
        if ($null -eq $t -or $null -eq $t.PSObject.Properties['ServerCertificate'] -or $null -eq $t.ServerCertificate) { continue }
        if ($watched.ContainsKey([string]$t.ServerCertificate.Thumbprint)) { continue }
        $hn = ([string]$t.Target -split ':')[0].ToLowerInvariant()
        if (-not $hostRole.ContainsKey($hn)) { continue }
        Add-MspkiCryptoSighting -Touchpoint 'TLS' -Role ('TLS ({0})' -f $hostRole[$hn]) -Address ('https://{0}' -f [string]$t.Target) -Certificate $t.ServerCertificate
        $tlsSeen++
    }
    $sightings = @(Get-MspkiCryptoSighting)
    foreach ($s in $sightings) {
        $h = & $rootOf ([string]$s.Thumbprint) ([string]$s.Subject) ([string]$s.Issuer)
        if ($s.Item -ne 'Certificate') { $h = & $rootOf '' ([string]$s.Issuer) '' }
        [void]$rows.Add((Get-MspkiQuantumInventoryRow -Sighting $s -Hierarchy $h))
    }

    # --- Coverage (design section 3; docs/PQC-COVERAGE.md) ---
    $cntT = { param($t) @($rows | Where-Object { $_.Touchpoint -eq $t }).Count }
    & $addCov 'AD containers' $(if ($inv.AdRead) { 'Read' } else { 'NotRead' }) ('{0} CA certificate(s) with key and signature algorithm' -f @($inv.CACertificates).Count) 'Normal user'
    & $addCov 'Certificate templates' $(if ($inv.TemplatesRead) { 'Read' } else { 'NotRead' }) ('{0} template(s): schema version, provider list, purpose, algorithm' -f @($inv.Templates).Count) 'Normal user'
    & $addCov 'AIA addresses' $(if ((& $cntT 'AIA') -gt 0) { 'Read' } else { 'NotRead' }) ('{0} CA certificate copy(ies) downloaded' -f (& $cntT 'AIA')) 'Normal user'
    & $addCov 'CDP addresses' $(if ((& $cntT 'CDP') -gt 0) { 'Read' } else { 'NotRead' }) ('{0} CRL(s) downloaded{1}' -f (& $cntT 'CDP'), $(if ((& $cntT 'CA') -gt 0) { '; {0} read from the CAs themselves' -f (& $cntT 'CA') } else { '' })) 'Normal user'
    & $addCov 'OCSP' $(if ((& $cntT 'OCSP') -gt 0) { 'Read' } else { 'NotRead' }) ('{0} OCSP answer(s) and responder certificate(s); the signature of an answer is named, not verified, when Windows has no in-box check for its algorithm' -f (& $cntT 'OCSP')) 'Normal user'
    & $addCov 'TLS (CA, PKI web, CEP, CES, NDES hosts)' $(if ($tlsSeen -gt 0) { 'Read' } else { 'NotRead' }) ('{0} server certificate(s) from this run''s own handshakes' -f $tlsSeen) 'Normal user'
    & $addCov 'NDES (GetCACert)' $(if ((& $cntT 'NDES') -gt 0) { 'Read' } else { 'NotRead' }) ('{0} CA and RA certificate(s)' -f (& $cntT 'NDES')) 'Normal user'
    $wl = [string]$params['WatchAddress']
    & $addCov 'Watch-list addresses' $(if (-not $wl) { 'NotUsed' } elseif ((& $cntT 'WatchList') -gt 0) { 'Read' } else { 'NotRead' }) $(if (-not $wl) { 'no watch-list in this run' } else { '{0} certificate(s)' -f (& $cntT 'WatchList') }) 'Normal user'
    & $addCov 'This computer''s certificates' $(if ((& $cntT 'ThisComputer') -gt 0) { 'Read' } else { 'NotRead' }) ('{0} certificate(s) in CurrentUser\My and LocalMachine\My' -f (& $cntT 'ThisComputer')) 'Normal user'
    # PQC-2 (PQ1-2): the issued-certificate reader (opt-in) counts each CA's certificates per key algorithm family and level.
    $ic = $(if ($null -ne $inv.PSObject.Properties['IssuedCertificates']) { $inv.IssuedCertificates } else { $null })
    $icCas = @($(if ($null -ne $ic) { @($ic.CAs | Where-Object { $null -ne $_ }) } else { @() }))
    $icRead = @($icCas | Where-Object { $null -ne $_.Summary })
    $icCounted = 0; foreach ($x in $icRead) { $icCounted += [int]$x.Summary.Total }
    # FIX-4 of 2026-12-14 (C4-02): a read that was cut short is not a read of all. The oldest certificates come first, so the newest are missing.
    $icShort = @(foreach ($x in @($icRead | Where-Object { [string]$_.Status -ne 'Read' })) {
            if ([string]$x.Status -eq 'Cancelled') { '{0}: the read was cancelled after {1} certificate(s), so its newest certificates are not counted' -f $x.CA, [int]$x.Summary.Total }
            else { '{0}: only the first {1} were read (the row limit of this run), so its newest certificates are not counted' -f $x.CA, [int]$x.Summary.Total } })
    $icState = $(if ($null -eq $ic) { 'NotUsed' } elseif ($icCas.Count -gt 0 -and $icRead.Count -eq $icCas.Count -and $icShort.Count -eq 0) { 'Read' } elseif ($icRead.Count -gt 0) { 'Partial' }
        elseif (@($icCas | Where-Object { [string]$_.Status -eq 'PermissionDenied' }).Count -gt 0) { 'NeedsRights' } else { 'NotRead' })
    $icDetail = $(if ($null -eq $ic) { 'Not asked for in this run (the issued-certificate reader is opt-in: -IncludeIssuedCertificates).' }
        else { '{0} certificate(s) of {1} of {2} CA(s) counted per algorithm family and level{3}' -f $icCounted, $icRead.Count, $icCas.Count, $(if ($icRead.Count -lt $icCas.Count) { '; not read: ' + ((@($icCas | Where-Object { $null -eq $_.Summary } | ForEach-Object { '{0} ({1})' -f $_.CA, $_.Status })) -join ', ') } else { '' }) + $(if ($icShort.Count -gt 0) { '; ' + ($icShort -join '; ') } else { '' }) })
    & $addCov 'Issued certificates' $icState $icDetail 'Rights to the CA database'
    $issuedAlgorithms = @(foreach ($x in $icRead) { foreach ($a in @($x.Summary.ByAlgorithm | Where-Object { $null -ne $_ })) {
                [pscustomobject][ordered]@{ CA = [string]$x.CA; Family = [string]$a.Family; Algorithm = [string]$a.Algorithm; NistCategory = [int]$a.NistCategory; Class = [string]$a.Class
                    ClassLabel = (Get-MspkiCryptoClassLabel -Class ([string]$a.Class)); Count = [int]$a.Count; Valid = [int]$a.Valid } } })
    $pqIssuedOthers = 0; $pqIssuedSelf = 0
    foreach ($x in $icRead) { $pv = $x.Summary.PostQuantumValid; if ($null -ne $pv) { $pqIssuedOthers += [int]$pv.FromOthers; $pqIssuedSelf += [int]$pv.FromThisComputerOrAccount } }

    # --- 2. Platforms (PQ-06, PQ-07) ---
    $settings = @{}; foreach ($cs in @($inv.CaSettings | Where-Object { $null -ne $_ })) { $settings[[string]$cs.CA] = $cs }
    $platforms = New-Object System.Collections.ArrayList
    foreach ($ca in @($inv.EnterpriseCAs | Where-Object { $null -ne $_ -and $_.Name })) {
        $cs = $settings[[string]$ca.Name]
        $pl = $(if ($null -ne $cs -and $null -ne $cs.PSObject.Properties['Platform']) { $cs.Platform } else { $null })
        $pqCa = $false
        foreach ($tp in @($ca.CertificateThumbprints)) { if ($caInfo.ContainsKey([string]$tp) -and [string]$caInfo[[string]$tp].Info.KeyClass -in @('PostQuantum', 'Composite')) { $pqCa = $true } }
        $v = Get-MspkiQuantumPlatformVerdict -Platform $pl -Outcome $(if ($null -ne $cs) { [string]$cs.Outcome } else { 'Skipped' }) -HasPostQuantumCaCertificate $pqCa -HostName ([string]$ca.DnsHostName) -SkipNetwork:$SkipNetwork
        $prov = 'Unknown'; $provText = 'not read'
        if ($null -ne $pl -and [bool]$pl.CspRead) {
            $pn = [string]$pl.CspProvider
            $prov = $(if ($null -ne $pl.CspProviderType -and [int64]$pl.CspProviderType -ne 0) { 'LegacyCsp' } elseif ($pn -eq 'Microsoft Software Key Storage Provider') { 'SoftwareKsp' } elseif ($pn -eq 'Microsoft Platform Crypto Provider') { 'PlatformKsp' } else { 'OtherKsp' })
            $provText = $(switch ($prov) { 'LegacyCsp' { 'legacy CSP: {0} (provider type {1})' -f $pn, $pl.CspProviderType } 'SoftwareKsp' { 'CNG software key storage provider ({0})' -f $pn } 'PlatformKsp' { 'CNG key storage provider in the TPM ({0})' -f $pn } default { 'CNG key storage provider {0} (usually an HSM)' -f $pn } })
        }
        [void]$platforms.Add([pscustomobject][ordered]@{ CA = [string]$ca.Name; Host = [string]$ca.DnsHostName; State = $v.State; Text = $v.Text; Basis = $v.Basis
                Provider = $prov; ProviderText = $provText; PublicKeyAlgorithm = $(if ($null -ne $pl) { [string]$pl.CNGPublicKeyAlgorithm } else { '' })
                HashAlgorithm = $(if ($null -ne $pl) { [string]$pl.CNGHashAlgorithm } else { '' }); Read = ($null -ne $pl -and [bool]$pl.OsRead); Outcome = $(if ($null -ne $cs) { [string]$cs.Outcome } else { 'Skipped' }) })
    }
    $platRead = @($platforms | Where-Object { $_.Read }).Count
    & $addCov 'CA server (build, update level, key provider)' $(if ($platforms.Count -eq 0) { 'NotRead' } elseif ($platRead -eq $platforms.Count) { 'Read' } elseif (@($platforms | Where-Object { $_.Outcome -eq 'Denied' }).Count -gt 0) { 'NeedsRights' } else { 'Partial' }) ('{0} of {1} CA host(s) read' -f $platRead, $platforms.Count) 'Administrator only'

    # --- 3. Templates (PQ-08, PQ-09) ---
    $published = @{}
    foreach ($ca in @($inv.EnterpriseCAs | Where-Object { $null -ne $_ })) { foreach ($t in @($ca.Templates | Where-Object { $_ })) { if (-not $published.ContainsKey([string]$t)) { $published[[string]$t] = New-Object System.Collections.ArrayList }; [void]$published[[string]$t].Add([string]$ca.Name) } }
    $templates = @(foreach ($t in @($inv.Templates | Where-Object { $null -ne $_ })) {
        $p = Get-MspkiQuantumTemplateProfile -Template $t
        $p | Add-Member -NotePropertyName 'PublishedOn' -NotePropertyValue @($(if ($published.ContainsKey($p.Name)) { @($published[$p.Name]) } else { @() })) -Force
        $p })

    # --- 4. Hierarchy facts (design section 5) ---
    $hierFacts = New-Object System.Collections.ArrayList
    $crlRows = @($rows | Where-Object { $_.Item -in @('CRL', 'DeltaCRL') })
    foreach ($h in @($(if ($null -ne $hier) { $hier.Hierarchies } else { @() }))) {
        $chips = New-Object System.Collections.ArrayList
        $elements = New-Object System.Collections.ArrayList
        foreach ($n in @($h.Nodes)) {
            $c = $(if ($n.Thumbprint -and $caInfo.ContainsKey([string]$n.Thumbprint)) { $caInfo[[string]$n.Thumbprint] } else { $null })
            if ($null -eq $c) { continue }
            $i = $c.Info
            [void]$elements.Add([pscustomobject]@{ Name = [string]$n.Name; Depth = [int]$n.Depth; Info = $i })
            [void]$chips.Add([pscustomobject][ordered]@{ Name = [string]$n.Name; Role = [string]$n.KindText; Depth = [int]$n.Depth; Thumbprint = [string]$n.Thumbprint
                    KeyText = [string]$i.KeyText; SignatureText = [string]$i.SignatureText; KeyClass = [string]$i.KeyClass; SignatureClass = [string]$i.SignatureClass
                    Class = (Get-MspkiQuantumOverallClass -KeyClass ([string]$i.KeyClass) -SignatureClass ([string]$i.SignatureClass))
                    Text = ('{0} / {1}' -f $i.KeyText, $i.SignatureText); NotAfter = $(if ($i.NotAfter) { ([DateTime]$i.NotAfter).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ') } else { '' }) })
        }
        $crls = @($crlRows | Where-Object { $_.Hierarchy -eq [string]$h.Root })
        $sigClasses = @(@($elements | ForEach-Object { [string]$_.Info.SignatureClass }) + @($crls | ForEach-Object { [string]$_.SignatureClass }))
        $allClasses = @($sigClasses + @($elements | ForEach-Object { [string]$_.Info.KeyClass }))
        $pqLike = { param($c) $c -in @('PostQuantum', 'Composite') }
        $fact = 'Classical'; $weak = ''; $note = ''
        $unknown = @($elements | Where-Object { [string]$_.Info.KeyClass -eq 'Unknown' -or [string]$_.Info.SignatureClass -eq 'Unknown' })
        if ($elements.Count -eq 0) { $fact = 'Unclassified'; $note = 'No CA certificate of this hierarchy was read.' }
        elseif ($unknown.Count -gt 0) { $fact = 'Unclassified'; $note = ('{0} uses an algorithm this product cannot name, so the hierarchy is not classified (never guessed).' -f $unknown[0].Name) }
        elseif (@($elements | Where-Object { -not (& $pqLike ([string]$_.Info.SignatureClass)) }).Count -eq 0) {
            $fact = 'PostQuantum'
            $badCrl = @($crls | Where-Object { -not (& $pqLike ([string]$_.SignatureClass)) })
            if ($badCrl.Count -gt 0) { $fact = 'Mixed'; $weak = ('the CRL {0} is signed with {1}' -f $badCrl[0].Subject, $badCrl[0].SignatureAlgorithm) }
            elseif ($crls.Count -eq 0) { $note = 'Every certificate signature from the root down is post-quantum; no CRL of this hierarchy was read in this run, so the CRL signatures are not confirmed.' }
        }
        elseif (@($allClasses | Where-Object { & $pqLike $_ }).Count -gt 0) {
            $fact = 'Mixed'
            $w = @($elements | Sort-Object Depth | Where-Object { -not (& $pqLike ([string]$_.Info.SignatureClass)) })[0]
            $weak = ('{0} is signed with {1}' -f $w.Name, $w.Info.SignatureText)
        }
        [void]$hierFacts.Add([pscustomobject][ordered]@{ Root = [string]$h.Root; RootKind = [string]$h.RootKind; Fact = $fact
                FactLabel = $(switch ($fact) { 'PostQuantum' { 'Post-quantum' } 'Mixed' { 'Mixed' } 'Classical' { 'Classical' } default { 'Not classified' } })
                WeakestLink = $weak; Note = $note; Chain = @($chips); CrlCount = $crls.Count
                CrlSignatures = @($crls | ForEach-Object { [string]$_.SignatureAlgorithm } | Select-Object -Unique)
                CAs = @($h.Nodes | Where-Object { [bool]$_.Enterprise } | ForEach-Object { [string]$_.CAName }) })
    }

    # --- 5. Timeline: every CA certificate as a bar (design section 8, item 2) ---
    $bars = @($rows | Where-Object { $_.Touchpoint -in @('AD', 'CA') -and $_.Item -eq 'Certificate' -and $_.Role -in @('Root', 'CA') } | Sort-Object Hierarchy, @{ Expression = { $_.Role -ne 'Root' } }, ValidTo | ForEach-Object {
            [pscustomobject][ordered]@{ Id = $_.Thumbprint; Name = $(if ($_.RelatedCA) { $_.RelatedCA } else { (Get-MspkiCommonName -DistinguishedName $_.Subject) }); Subject = $_.Subject; Hierarchy = $_.Hierarchy
                Role = $_.Role; Class = $_.Class; ClassLabel = $_.ClassLabel; KeyText = $_.KeyParameter; SignatureText = $_.SignatureAlgorithm
                ValidFrom = $_.ValidFrom; ValidTo = $_.ValidTo; After2030 = $_.After2030; After2035 = $_.After2035 } })

    # --- 6. Findings PQ-01 to PQ-12 ---
    $caRows = @($rows | Where-Object { $_.Touchpoint -in @('AD', 'CA') -and $_.Item -eq 'Certificate' -and $_.Role -in @('Root', 'CA') })
    $nowUtc = $Now.ToUniversalTime()
    $live = @($caRows | Where-Object { -not $_.ValidTo -or [DateTime]$_.ValidTo -gt $nowUtc })
    $qv = @($live | Where-Object { $_.KeyClass -in @('QuantumVulnerable', 'WeakToday') -or $_.SignatureClass -in @('QuantumVulnerable', 'WeakToday') })
    $fmt = { param($r) '{0} ({1}{2}; key {3}, signature {4}; valid until {5})' -f $(if ($r.RelatedCA) { $r.RelatedCA } else { $r.Subject }), $r.Role, $(if ($r.Hierarchy) { ', hierarchy ' + $r.Hierarchy } else { '' }), $r.KeyParameter, $r.SignatureAlgorithm, $r.ValidTo }
    foreach ($grp in @($qv | Group-Object Hierarchy)) {
        $hn = $(if ($grp.Name) { $grp.Name } else { 'no hierarchy found' })
        $a30 = @($grp.Group | Where-Object { $_.After2030 } | Sort-Object @{ Expression = { $_.Role -ne 'Root' } }, ValidTo)
        $a35 = @($grp.Group | Where-Object { $_.After2035 } | Sort-Object @{ Expression = { $_.Role -ne 'Root' } }, ValidTo)
        if ($a30.Count -gt 0) {
            [void]$out.Add((New-MspkiQuantumFinding -Id 'PQ-01' -Target ('Hierarchy {0}' -f $hn) -Code 'CONFIG_RISK' -Severity 'ReviewRequired' -Sources @('AD:CertificationAuthorities', 'AD:AIA') `
                -Message ('{0} quantum-vulnerable CA certificate(s) of the hierarchy {1} stay valid after 2030, when NIST deprecates their signature algorithms.' -f $a30.Count, $hn) `
                -Items @($a30 | ForEach-Object { & $fmt $_ })))
        }
        if ($a35.Count -gt 0) {
            $roots = @($a35 | Where-Object { $_.Role -eq 'Root' }).Count
            [void]$out.Add((New-MspkiQuantumFinding -Id 'PQ-02' -Target ('Hierarchy {0}' -f $hn) -Code 'CONFIG_RISK' -Severity 'ReviewRequired' -Sources @('AD:CertificationAuthorities', 'AD:AIA') `
                -Message ('{0} quantum-vulnerable CA certificate(s) of the hierarchy {1} stay valid after 2035, when NIST disallows their signature algorithms{2}.' -f $a35.Count, $hn, $(if ($roots -gt 0) { ' ({0} of them root(s): roots first)' -f $roots } else { '' })) `
                -Items @($a35 | ForEach-Object { & $fmt $_ })))
        }
    }
    $weakRows = @($rows | Where-Object { $_.KeyClass -eq 'WeakToday' -or $_.SignatureClass -eq 'WeakToday' } | Where-Object { -not $_.ValidTo -or [DateTime]$_.ValidTo -gt $nowUtc })
    if ($weakRows.Count -gt 0) {
        # PQC-2 (owner decision D81): the weak-today health check (CA certificates and published templates, Test-MspkiWeakCryptography) and
        # the CA generation check report these as health findings, which count in the score; this section links to them and never does.
        $hc = @($Findings | Where-Object { $null -ne $_ -and [string]$_.Category -in @('Hierarchy', 'Template') -and [string]$_.Status -in @('Warning', 'Fail') -and
                [string]$_.Message -match '(?i)^Weak today:|RSA key of \d+ bits|SHA-1|MD5' } | ForEach-Object { [string]$_.Id })
        [void]$out.Add((New-MspkiQuantumFinding -Id 'PQ-03' -Target 'Weak today' -Code 'CONFIG_RISK' -Severity 'ReviewRequired' `
            -Message ('{0} item(s) are weak today ({1}): a problem now, not in 2030.' -f $weakRows.Count, $script:MspkiQrWeakTodayText) `
            -Evidence @($(if ($hc.Count -gt 0) { 'The health checks report this (they count in the score; this section never does): finding(s) {0}. They cover CA certificates and published templates; TLS, CRL and OCSP items are shown here only.' -f ($hc -join ', ') } else { 'The weak-today health check covers CA certificates and published templates and reports none of these items (TLS, CRL and OCSP items are shown here only); this section never changes the score.' })) `
            -Items @($weakRows | Select-Object -First 50 | ForEach-Object { '{0} at {1}: {2} / {3}' -f $_.Subject, $_.Touchpoint, $_.KeyParameter, $_.SignatureAlgorithm })))
    }
    $unk = @($rows | Where-Object { $_.KeyClass -eq 'Unknown' -or $_.SignatureClass -eq 'Unknown' })
    if ($unk.Count -gt 0) {
        [void]$out.Add((New-MspkiQuantumFinding -Id 'PQ-04' -Target 'Unknown algorithms' -Code 'UNSUPPORTED' -Severity 'Information' -Confidence 'Confirmed' `
            -Message ('{0} item(s) use an algorithm identifier this product cannot name; each is shown with its raw identifier and counted as neither post-quantum nor classical.' -f $unk.Count) `
            -Items @($unk | Select-Object -First 50 | ForEach-Object { '{0} at {1}: key {2}, signature {3}' -f $_.Subject, $_.Touchpoint, $(if ($_.KeyClass -eq 'Unknown') { $_.KeyOid } else { $_.KeyParameter }), $(if ($_.SignatureClass -eq 'Unknown') { $_.SignatureOid } else { $_.SignatureAlgorithm }) })))
    }
    foreach ($hf in @($hierFacts | Where-Object { $_.Fact -eq 'Mixed' })) {
        [void]$out.Add((New-MspkiQuantumFinding -Id 'PQ-05' -Target ('Hierarchy {0}' -f $hf.Root) -Code 'CONFIG_RISK' -Severity 'ReviewRequired' `
            -Message ('The hierarchy {0} is mixed: it has post-quantum elements, but its weakest link is classical ({1}).' -f $hf.Root, $hf.WeakestLink) `
            -Items @($hf.Chain | ForEach-Object { '{0}: {1}' -f $_.Name, $_.Text })))
    }
    $capable = @($platforms | Where-Object { $_.State -eq 'Capable' })
    $unread = @($platforms | Where-Object { $_.State -eq 'CouldNotCheck' })
    # FIX-3C (C3C-03): a card says why something was not read, in the stage line's words. "Needs rights" is the code only when a host refused.
    $unreadCode = { param($list) $(if (@($list | Where-Object { $_.Outcome -eq 'Denied' }).Count -gt 0) { 'PERMISSION_DENIED' } elseif ($SkipNetwork) { 'NOT_APPLICABLE' } else { 'NOT_TESTED' }) }
    $p6items = @($platforms | ForEach-Object { '{0} on {1}: {2}' -f $_.CA, $_.Host, $_.Text })
    if ($capable.Count -gt 0) {
        [void]$out.Add((New-MspkiQuantumFinding -Id 'PQ-06' -Target 'CA platforms' -Code 'OK' -Severity 'Information' -Sources @('CAHost:WMI:StdRegProv', 'AD:EnrollmentServices') `
            -Message ('{0} of {1} CA platform(s) can issue ML-DSA{2}.' -f $capable.Count, $platforms.Count, $(if ($unread.Count -gt 0) { '; {0} could not be checked' -f $unread.Count } else { '' })) -Items $p6items))
    }
    elseif ($platforms.Count -gt 0 -and $unread.Count -eq $platforms.Count) {
        [void]$out.Add((New-MspkiQuantumFinding -Id 'PQ-06' -Target 'CA platforms' -Status 'Skipped' -Code (& $unreadCode $unread) -Severity 'Information' -Sources @('CAHost:WMI:StdRegProv') `
            -Message ('Could not check whether any of the {0} CA platform(s) can issue ML-DSA: {1}.' -f $platforms.Count, (Get-MspkiQuantumUnreadText -Platforms $unread -Need 'reading a CA host''s build and update level needs {0}' -SkipNetwork:$SkipNetwork)) -Items $p6items -CauseIds @('not-read')))
    }
    elseif ($platforms.Count -gt 0) {
        [void]$out.Add((New-MspkiQuantumFinding -Id 'PQ-06' -Target 'CA platforms' -Code 'NOT_CONFIGURED' -Severity 'ReviewRequired' -Sources @('CAHost:WMI:StdRegProv') `
            -Message ('None of the {0} CA platform(s) read can issue ML-DSA{1}.' -f ($platforms.Count - $unread.Count), $(if ($unread.Count -gt 0) { '; {0} could not be checked' -f $unread.Count } else { '' })) -Items $p6items))
    }
    $legacy = @($platforms | Where-Object { $_.Provider -eq 'LegacyCsp' })
    $provRead = @($platforms | Where-Object { $_.Provider -ne 'Unknown' }); $provUnread = @($platforms | Where-Object { $_.Provider -eq 'Unknown' })
    $provMissing = 'the key provider was not readable on {0}'
    if ($legacy.Count -gt 0) {
        [void]$out.Add((New-MspkiQuantumFinding -Id 'PQ-07' -Target 'CA key providers' -Code 'CONFIG_RISK' -Severity 'ReviewRequired' -Sources @('CAHost:WMI:StdRegProv') `
            -Message ('{0} CA(s) keep their key in a legacy CSP and can never use post-quantum algorithms; a new CA is the path.' -f $legacy.Count) -Items @($legacy | ForEach-Object { '{0}: {1}' -f $_.CA, $_.ProviderText })))
    }
    elseif ($provRead.Count -gt 0) {
        [void]$out.Add((New-MspkiQuantumFinding -Id 'PQ-07' -Target 'CA key providers' -Code 'OK' -Severity 'Information' -Sources @('CAHost:WMI:StdRegProv') `
            -Message ('None of the {0} CA key provider(s) read is a legacy CSP{1}.' -f $provRead.Count, $(if ($provRead.Count -lt $platforms.Count) { '; {0} could not be checked ({1})' -f $provUnread.Count, (Get-MspkiQuantumUnreadText -Platforms $provUnread -Need 'it needs {0}' -Missing $provMissing -SkipNetwork:$SkipNetwork) } else { '' })) `
            -Items @($platforms | ForEach-Object { '{0}: {1}' -f $_.CA, $_.ProviderText })))
    }
    elseif ($platforms.Count -gt 0) {
        [void]$out.Add((New-MspkiQuantumFinding -Id 'PQ-07' -Target 'CA key providers' -Status 'Skipped' -Code (& $unreadCode $provUnread) -Severity 'Information' -Sources @('CAHost:WMI:StdRegProv') `
            -Message ('Could not check the key providers of the {0} CA(s): {1}.' -f $platforms.Count, (Get-MspkiQuantumUnreadText -Platforms $provUnread -Need 'reading them needs {0}' -Missing $provMissing -SkipNetwork:$SkipNetwork))))
    }
    if ($inv.TemplatesRead) {
        $cap = @($templates | Where-Object { $_.Capable }); $pqT = @($templates | Where-Object { $_.PostQuantum }); $t2003 = @($templates | Where-Object { $_.SchemaVersion -le 2 })
        $items = @(@($pqT | ForEach-Object { '{0}: post-quantum ({1}){2}' -f $_.Name, $_.Algorithm, $(if (@($_.PublishedOn).Count -gt 0) { ', published on ' + (@($_.PublishedOn) -join ', ') } else { ', not published' }) }) +
            @($cap | Where-Object { -not $_.PostQuantum } | Select-Object -First 20 | ForEach-Object { '{0}: could offer ML-DSA ({1}, {2}, purpose {3})' -f $_.Name, $_.Compatibility, $_.Provider, $_.Purpose }))
        [void]$out.Add((New-MspkiQuantumFinding -Id 'PQ-08' -Target 'Certificate templates' -Code $(if ($cap.Count -gt 0) { 'OK' } else { 'NOT_CONFIGURED' }) -Severity $(if ($cap.Count -gt 0) { 'Information' } else { 'ReviewRequired' }) -Sources @('AD:CertificateTemplates') `
            -Message ('{0} of {1} template(s) can issue post-quantum certificates ({2} already name a post-quantum algorithm); {3} are at Windows Server 2003 compatibility and can never offer ML-DSA.' -f $cap.Count, $templates.Count, $pqT.Count, $t2003.Count) -Items $items))
        $encPub = @($templates | Where-Object { $_.Encrypts -and @($_.PublishedOn).Count -gt 0 })
        if ($encPub.Count -gt 0) {
            [void]$out.Add((New-MspkiQuantumFinding -Id 'PQ-09' -Target 'Encryption templates' -Code 'OK' -Severity 'Information' -Sources @('AD:CertificateTemplates') `
                -Message ('{0} published template(s) encrypt or exchange keys: no post-quantum path in AD CS yet (ML-DSA signs only). Wait and watch.' -f $encPub.Count) `
                -Items @($encPub | Select-Object -First 30 | ForEach-Object { '{0}: purpose {1}' -f $_.Name, $_.Purpose })))
        }
    }
    # PQ-10: the PKI hosts this run proved and this computer, never the forest's computers (hard rule 4; owner decision D54, PQ1-1).
    # The wider estate is the administrator's to check with their own management tools: the finding, the card and the model say so.
    $rpScope = 'Covers only the PKI servers this run read and this computer: the product never lists the computers of the forest. Check the rest of the estate with your own management tools.'
    $hostsForOs = @(@($hostRole.Keys) + @($(try { $me = Get-MspkiLocalComputerIdentity; if ($me.DnsDomain) { ('{0}.{1}' -f $me.ComputerName, $me.DnsDomain).ToLowerInvariant() } else { '' } } catch { '' })) | Where-Object { $_ } | Select-Object -Unique)
    $dc = ''; try { $dc = [string]$inv.AdContext.DomainController } catch { $dc = '' }
    $osRows = @()
    if ($dc) { try { $osRows = @(Get-MspkiHostOperatingSystem -HostName $hostsForOs -Server $dc -TimeoutSeconds $TimeoutSeconds -SkipNetwork:$SkipNetwork) } catch { $osRows = @() } }
    $osFound = @($osRows | Where-Object { $_.Found })
    & $addCov 'AD computer objects (PKI hosts only)' $(if ($osFound.Count -gt 0) { 'Read' } else { 'NotRead' }) ('{0} of {1} PKI host(s) found in the global catalog; the forest''s other computers are never listed' -f $osFound.Count, $hostsForOs.Count) 'Normal user'
    if ($osFound.Count -gt 0) {
        $canV = @($osFound | Where-Object { $_.Build -ge $script:MspkiQrWs2025Build })
        [void]$out.Add((New-MspkiQuantumFinding -Id 'PQ-10' -Target 'Relying parties (PKI hosts)' -Code 'OK' -Severity 'Information' -Confidence 'Inferred' -Sources @('AD:ComputerObject') `
            -Message ('{0} of {1} PKI host(s) run a Windows family (build 26100 or later) that can validate ML-DSA once updated. The operating system version alone does not prove the update level. This covers only the PKI servers this run read and this computer; check the rest of your estate (build and update level of every computer that will validate post-quantum certificates) with your own management tools.' -f $canV.Count, $osFound.Count) `
            -Items @($osFound | ForEach-Object { '{0}: {1} {2}' -f $_.HostName, $_.OperatingSystem, $_.Version })))
    }
    foreach ($hf in @($hierFacts | Where-Object { $_.Fact -eq 'PostQuantum' -or ($_.Fact -eq 'Mixed' -and @($_.Chain | Where-Object { $_.KeyClass -in @('PostQuantum', 'Composite') }).Count -gt 0) })) {
        $hr = @($rows | Where-Object { $_.Hierarchy -eq $hf.Root })
        $pub = @($hr | Where-Object { $_.Touchpoint -in @('AIA', 'CDP') })
        $http = @($pub | Where-Object { $_.SourceAddress -match '^(?i)https?://' }); $ldap = @($pub | Where-Object { $_.SourceAddress -match '^(?i)ldap://' })
        $sizes = @($hr | Where-Object { $_.SizeBytes -gt 0 -and $_.Touchpoint -in @('AIA', 'CDP') } | ForEach-Object { '{0} ({1}) at {2}: {3:N0} bytes' -f $_.Subject, $_.Item, $_.SourceAddress, $_.SizeBytes })
        $ldapOnly = ($ldap.Count -gt 0 -and $http.Count -eq 0)
        [void]$out.Add((New-MspkiQuantumFinding -Id 'PQ-11' -Target ('Hierarchy {0}' -f $hf.Root) -Code $(if ($ldapOnly) { 'CONFIG_RISK' } else { 'OK' }) -Severity $(if ($ldapOnly) { 'ReviewRequired' } else { 'Information' }) -Sources @('HTTP', 'LDAP') `
            -Message ('Post-quantum hierarchy {0} found: {1} CA certificate and CRL copy(ies) fetched over HTTP and {2} over LDAP in this run{3}.' -f $hf.Root, $http.Count, $ldap.Count, $(if ($ldapOnly) { '; distribution is LDAP-only, so clients outside the domain cannot fetch them' } elseif ($pub.Count -eq 0) { '; none of its publication addresses was fetched' } else { '' })) `
            -Items $sizes -CauseIds $(if ($ldapOnly) { @('ldap-only') } else { @() })))
        $ocsp = @($hr | Where-Object { $_.Touchpoint -eq 'OCSP' -and $_.Item -eq 'OcspResponse' })
        $ocspAll = @($rows | Where-Object { $_.Touchpoint -eq 'OCSP' -and $_.Item -eq 'OcspResponse' -and @($hf.CAs) -contains $_.RelatedCA })
        $ocspAns = @(@($ocsp) + @($ocspAll) | Sort-Object SourceAddress -Unique)
        [void]$out.Add((New-MspkiQuantumFinding -Id 'PQ-12' -Target ('Hierarchy {0}' -f $hf.Root) -Code 'OK' -Severity 'Information' -Sources @('HTTP:OCSP') `
            -Message $(if ($ocspAns.Count -gt 0) { 'An OCSP responder answers for the post-quantum hierarchy {0}; its answers are signed with {1}.' -f $hf.Root, ((@($ocspAns | ForEach-Object { $_.SignatureAlgorithm } | Select-Object -Unique)) -join ', ') } else { 'No OCSP responder answered for the post-quantum hierarchy {0} in this run; its clients use the CRLs.' -f $hf.Root }) `
            -Items @($ocspAns | ForEach-Object { '{0}: {1}' -f $_.SourceAddress, $_.SignatureAlgorithm }) -CauseIds $(if ($ocspAns.Count -eq 0) { @('no-responder') } else { @() })))
    }

    # --- 7. Readiness stage (design section 6) ---
    $partial = New-Object System.Collections.ArrayList
    if (-not $inv.AdRead) { [void]$partial.Add('the AD PKI containers were not read') }
    if (-not $inv.TemplatesRead) { [void]$partial.Add('the certificate templates were not read') }
    if ($platforms.Count -gt 0 -and $platRead -lt $platforms.Count) {
        [void]$partial.Add(('the build and key provider of {0} of {1} CA host(s) were not read ({2})' -f ($platforms.Count - $platRead), $platforms.Count, (Get-MspkiQuantumUnreadText -Platforms @($platforms | Where-Object { -not $_.Read }) -Need 'it needs {0}' -SkipNetwork:$SkipNetwork)))
    }
    # Each line met, not met or "could not check", always with its evidence (FIX-3B, C3B-11).
    $criteria = Get-MspkiQuantumStageCriteria -Inventory $inv -CaRows $caRows -Rows @($rows) -Platforms @($platforms) -Templates @($templates) -HierarchyFacts @($hierFacts) `
        -Findings @($Findings | Where-Object { $null -ne $_ }) -WatchAddress $wl -SkipNetwork:$SkipNetwork `
        -Issued $(if ($null -ne $ic) { [pscustomobject]@{ CAs = $icCas.Count; Read = $icRead.Count; Others = $pqIssuedOthers; Self = $pqIssuedSelf; Short = $icShort } } else { $null })
    $c1 = @($criteria.Stage1); $c2 = @($criteria.Stage2); $c3 = @($criteria.Stage3); $c4 = @($criteria.Stage4)
    foreach ($r in @($criteria.Partial)) { [void]$partial.Add([string]$r) }
    $met = { param($list) @($list | Where-Object { $_.Met -ne $true }).Count -eq 0 }
    # FIX-4 of 2026-12-14 (owner decision D100, F3B-3): a stage counts only when every stage before it is met. What a later stage already
    # shows is kept as a sentence of its own, and the page says which stage holds the PKI back, and whether it is not met or was not read.
    $stageNum = Get-MspkiQuantumStageNumber -Criteria $criteria
    $stInfo = @($k.Stages | Where-Object { [int]$_.Number -eq $stageNum })[0]
    $already = New-Object System.Collections.ArrayList
    if ($stageNum -lt 1 -and (& $met $c2)) { [void]$already.Add('A CA, a template and the web addresses are already ready for post-quantum certificates.') }
    if ($stageNum -lt 2 -and (& $met $c3)) { [void]$already.Add(('A post-quantum pilot hierarchy is already in place: {0}.' -f $criteria.PilotRoot)) }
    if ($stageNum -lt 3 -and (& $met $c4)) { [void]$already.Add($(if ([int]$criteria.InUse -eq 1) { '1 post-quantum certificate is already in use.' } else { '{0} post-quantum certificates are already in use.' -f [int]$criteria.InUse })) }
    $held = ''; $nextStep = [string]$stInfo.Next
    if ($already.Count -gt 0) {
        $hold = @($k.Stages | Where-Object { [int]$_.Number -eq ($stageNum + 1) })[0]
        $holdLines = switch ([int]$hold.Number) { 1 { $c1 } 2 { $c2 } 3 { $c3 } }
        $stays = $(if ($stageNum -gt 0) { 'the stage stays at {0}' -f $stageNum } else { 'no stage is reached' })
        if (@($holdLines | Where-Object { $null -ne $_.Met -and $_.Met -ne $true }).Count -gt 0) {
            $held = 'Stage {0}, {1}, is not met yet, so {2}: a stage counts only when every stage before it is met.' -f $hold.Number, $hold.Name, $stays
        }
        else {
            $held = 'Stage {0}, {1}, could not be checked in full, so {2}{3}.' -f $hold.Number, $hold.Name, $stays, $(if ($stageNum -gt 0) { ', the highest one this run could prove' } else { '' })
            $nextStep = 'Next: have stage {0}, {1}, checked in full. What this run could not read, and what unlocks it, is listed with this stage.' -f $hold.Number, $hold.Name
        }
    }
    $stageText = $(if ($stageNum -gt 0) { 'Stage {0}, {1}' -f $stageNum, $stInfo.Name } else { 'Stage 1 not reached' })
    if ($partial.Count -gt 0) { $stageText += (' (partial: {0})' -f ($partial -join '; ')) }
    $stages = @(foreach ($s in @($k.Stages | Where-Object { [int]$_.Number -ge 1 })) {
        $crit = switch ([int]$s.Number) { 1 { $c1 } 2 { $c2 } 3 { $c3 } 4 { $c4 } }
        [pscustomobject][ordered]@{ Number = [int]$s.Number; Name = [string]$s.Name; Meaning = [string]$s.Meaning; Reached = ([int]$s.Number -le $stageNum); Current = ([int]$s.Number -eq $stageNum); CriteriaMet = (& $met $crit); Criteria = @($crit) } })

    # --- 8. Counts, executive line, cards ---
    $counts = [pscustomobject][ordered]@{
        Items = $rows.Count; CaCertificates = $caRows.Count; CaQuantumVulnerable = $qv.Count
        CaAfter2030 = @($qv | Where-Object { $_.After2030 }).Count; CaAfter2035 = @($qv | Where-Object { $_.After2035 }).Count
        CaPostQuantum = @($caRows | Where-Object { $_.Class -in @('PostQuantum', 'Composite') }).Count
        ByClass = [pscustomobject]@{ PostQuantum = @($rows | Where-Object { $_.Class -eq 'PostQuantum' }).Count; Composite = @($rows | Where-Object { $_.Class -eq 'Composite' }).Count
            QuantumVulnerable = @($rows | Where-Object { $_.Class -eq 'QuantumVulnerable' }).Count; WeakToday = @($rows | Where-Object { $_.Class -eq 'WeakToday' }).Count; Unknown = @($rows | Where-Object { $_.Class -eq 'Unknown' }).Count }
        Hierarchies = $hierFacts.Count; PostQuantumHierarchies = @($hierFacts | Where-Object { $_.Fact -eq 'PostQuantum' }).Count; Findings = $out.Count
    }
    $exec = 'Quantum readiness: {0}. {1} of {2} CA certificate(s) are quantum-vulnerable; {3} stay valid after 2035.' -f $stageText, $counts.CaQuantumVulnerable, $counts.CaCertificates, $counts.CaAfter2035
    if ($already.Count -gt 0) { $exec += ' ' + ($already -join ' ') }
    $src = @{}; foreach ($s in $k.Sources) { $src[$s.Id] = $s }
    $learning = @(foreach ($lc in @($k.LearningCards)) { [pscustomobject][ordered]@{ Id = [string]$lc.Id; Title = [string]$lc.Title; Text = [string]$lc.Text
                Findings = @(@($lc.FindingIds) | Where-Object { $_ } | ForEach-Object { [string]$_ })
                Sources =@(foreach ($sid in @($lc.SourceIds)) { if ($src.ContainsKey($sid)) { [pscustomobject][ordered]@{ Title = $src[$sid].Title; Publisher = $src[$sid].Publisher; Url = $src[$sid].Url } } }) } })
    $cards = @(foreach ($f in $out) { $q = $f.Quantum; [pscustomobject][ordered]@{ FindingId = [string]$f.Id; Id = $q.Id; Title = $q.Title; Target = [string]$f.Target; Status = [string]$f.Status
                Severity = [string]$f.Severity; WhatWasFound = $q.WhatWasFound; WhyItMatters = $q.WhyItMatters; WhatToPlan = $q.WhatToPlan; Items = @($q.Items); Sources = @($q.Sources) } })
    $model = [pscustomobject][ordered]@{
        SchemaVersion = 1; Knowledge = [string]$k.Version; GeneratedFor = 'window page, report and QuantumInventory export'
        Stage = [pscustomobject][ordered]@{ Number = $stageNum; Name = $(if ($stageNum -gt 0) { [string]$stInfo.Name } else { 'Not started' }); Text = $stageText; Partial = ($partial.Count -gt 0); PartialReasons = @($partial); NextStep = $nextStep; Held = $held; Already = @($already) }
        Stages = @($stages)
        Timeline = [pscustomobject][ordered]@{ From = [int]$k.Timeline.From; To = [int]$k.Timeline.To; Lines = @($k.Timeline.Lines | ForEach-Object { [pscustomobject][ordered]@{ Year = [int]$_.Year; Label = [string]$_.Label } }); Bars = @($bars) }
        Hierarchies = @($hierFacts)
        Inventory = [pscustomobject][ordered]@{ Columns = @('Touchpoint', 'Hierarchy', 'Subject', 'Issuer', 'Role', 'KeyFamily', 'KeyParameter', 'SignatureFamily', 'SignatureHash', 'SignatureAlgorithm', 'Class', 'ValidFrom', 'ValidTo', 'After2030', 'After2035', 'SourceAddress'); Rows = @($rows) }
        Templates = @($templates); Platforms = @($platforms); RelyingParties = @($osRows); RelyingPartiesScope = $rpScope
        IssuedAlgorithms = @($issuedAlgorithms)
        Cards = @($cards); LearningCards = @($learning)
        Classes = @($k.Classes | ForEach-Object { [pscustomobject][ordered]@{ Id = [string]$_.Id; Label = [string]$_.Label; Icon = [string]$_.Icon; Meaning = [string]$_.Meaning } })
        Coverage = @($coverage); Counts = $counts; ExecutiveLine = $exec
    }
    return [pscustomobject]@{ Findings = @($out); Model = $model }
}
