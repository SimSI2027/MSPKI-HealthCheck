# Offline-root evidence for the Migration Planner (owner decision D82, session MIG-3; docs/MIG-3.md). A results file made by running the
# product on the offline root itself may be imported as additional evidence for that root only: labelled with its source computer and date,
# read-only, never offering scripts, and shown as stale when it is older than 30 days. Pure: reads the one file it is given and nothing else.
# Nothing from the file becomes a finding of this run, a fix offer or a runbook command (owner decision D28: a file from disk is read-only).

$script:MspkiOfflineEvidenceStaleDays = 30

# FIX-4C (C4B-05): the limit of the import, said wherever an imported file is shown. The import checks that a file is complete, made by this
# product and fits this run; a file changed consistently in every place passes those checks, and nothing on the domain side can tell.
$script:MspkiOfflineEvidenceLimit = 'A file forged with care, consistently in every place, cannot be told from a genuine one: the import only checks that the file is complete, was written by this product and fits this run. So what the plan takes from it is only as trustworthy as the file: use a file you made on the root yourself, or one from a person you trust, kept where no one else could change it.'

# LAB-7 (C4C-05): the next step when a root is not known to the run. Many forests hand a root out by Group Policy only; the run then sees no
# certificate of it in the directory and does not list it as an offline root.
$script:MspkiOfflineRootNextStep = 'an offline root is known only by its certificate in Active Directory. The PKI owner can publish that certificate there (container Certification Authorities), run the health check again and import the file again. Every computer of the forest then trusts that root, which is right only for a root of this PKI.'

# FIX-4 of 2026-12-14 (C4-09): the largest file the planner reads. A real results file is a few megabytes.
$script:MspkiMigrationFileMaxBytes = 100MB

function Get-MspkiMigrationShortText {
    # A value taken from a file, as one short line: no control characters, at most $Max characters.
    param([AllowNull()]$Value, [int]$Max = 120)
    $t = ([string]$Value -replace '[\x00-\x1F\x7F]+', ' ').Trim()
    if ($t.Length -gt $Max) { $t = $t.Substring(0, $Max) + '...' }
    return $t
}

function Read-MspkiMigrationFile {
    <#
    .SYNOPSIS
    Reads a results file given to the Migration Planner: { Ok; Doc; Reason; File }. Never throws. Reason is one plain sentence that never
    holds the file's own text or a system error text. A file over -MaxBytes is refused by its size, before it is read.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][AllowEmptyString()][string]$Path, [long]$MaxBytes = $script:MspkiMigrationFileMaxBytes)
    $leaf = ''; try { $leaf = [IO.Path]::GetFileName($Path) } catch { $leaf = '' }
    if (-not $leaf) { $leaf = $Path }
    $leaf = Get-MspkiMigrationShortText $leaf
    $no = { param([string]$Why) [pscustomobject]@{ Ok = $false; Doc = $null; File = $leaf; Reason = ('The file {0} could not be read: {1}.' -f $leaf, $Why) } }
    $text = $null
    try {
        $full = [IO.Path]::GetFullPath($Path)
        if ([IO.Directory]::Exists($full)) { return (& $no 'it is a folder, not a file') }
        $fi = New-Object IO.FileInfo($full)
        if (-not $fi.Exists) { return (& $no 'it was not found') }
        if ($fi.Length -gt $MaxBytes) { return (& $no ('it is too large ({0}); a results file of this product is a few megabytes, and the limit is {1}' -f $(if ($fi.Length -ge 1MB) { '{0:0} MB' -f ($fi.Length / 1MB) } else { '{0} bytes' -f $fi.Length }), $(if ($MaxBytes -ge 1MB) { '{0:0} MB' -f ($MaxBytes / 1MB) } else { '{0} bytes' -f $MaxBytes }))) }
        $text = [IO.File]::ReadAllText($full, [Text.Encoding]::UTF8)
    }
    catch {
        $x = $_.Exception; while ($null -ne $x.InnerException) { $x = $x.InnerException }
        if ($x -is [UnauthorizedAccessException] -or $x -is [Security.SecurityException]) { return (& $no 'this account may not open it') }
        # 32 and 33: the file is open, or partly locked, elsewhere.
        if ($x -is [IO.IOException] -and (($x.HResult -band 0xFFFF) -in @(32, 33))) { return (& $no 'it is in use by another program') }
        if ($x -is [ArgumentException] -or $x -is [NotSupportedException] -or $x -is [IO.PathTooLongException]) { return (& $no 'that is not a valid file name') }
        return (& $no 'Windows could not open it')
    }
    if (-not $text.Trim()) { return (& $no 'it is empty') }
    $doc = $null
    try { $doc = ConvertFrom-MspkiJson -Text $text } catch { return (& $no 'it is not complete, valid JSON, so it is damaged or cut off, or it is another kind of file') }
    $text = $null
    if ($doc -isnot [pscustomobject] -or [string](Get-MspkiMigrationProp $doc 'Schema') -notmatch '^mspki-healthcheck/\d+$') {
        return [pscustomobject]@{ Ok = $false; Doc = $null; File = $leaf; Reason = ('The file {0} is not a results file of this product (no "mspki-healthcheck" schema): it was not used.' -f $leaf) }
    }
    return [pscustomobject]@{ Ok = $true; Doc = $doc; File = $leaf; Reason = '' }
}

function Import-MspkiOfflineRootEvidence {
    <#
    .SYNOPSIS
    Reads a results file made on an offline root and checks that it belongs to an offline root of this run. Returns { State (Accepted,
    Foreign or Unreadable); Reason; File; Root; Thumbprint; SourceComputer; RunStartedUtc; AgeDays; Stale; Label; OSVersion; ToolVersion;
    IsAdmin; UserContext }. Never throws.

    .DESCRIPTION
    Accepted only when the file's own list of its computer's certificates shows a certificate of an offline root of this run in that
    computer's machine store (Cert:\LocalMachine\My), where a CA keeps its own certificate: a copy in the trusted root store is on every
    computer and proves nothing. The match is by thumbprint against the root's certificates as this run identified them (by key, D59).
    A file that cannot be read, is not a results file of this product, or names no computer is Unreadable; a file from another computer
    is Foreign. Older than 30 days, dated in the future (that computer's clock is wrong), or with a run date that cannot be read, is stale.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$Path, [Parameter(Mandatory = $true)]$Results, [datetime]$Now = (Get-MspkiUtcNow), [long]$MaxBytes = $script:MspkiMigrationFileMaxBytes)
    $read = Read-MspkiMigrationFile -Path $Path -MaxBytes $MaxBytes
    $leaf = $read.File
    $out = [pscustomobject][ordered]@{ State = 'Unreadable'; Reason = ''; File = $leaf; Root = ''; Thumbprint = ''; SourceComputer = ''; RunStartedUtc = ''; AgeDays = $null
        Stale = $true; Label = ''; OSVersion = ''; ToolVersion = ''; IsAdmin = $false; UserContext = ''; Limit = $script:MspkiOfflineEvidenceLimit }
    if (-not $read.Ok) { $out.Reason = $read.Reason; return $out }
    $doc = $read.Doc
    $ri = Get-MspkiMigrationProp $doc 'RunInfo'
    $computer = Get-MspkiMigrationShortText (Get-MspkiMigrationProp $ri 'ComputerName') 80
    if (-not $computer) { $out.Reason = ('The results file {0} names no computer, so its source cannot be shown: it was not used.' -f $leaf); return $out }
    $out.SourceComputer = $computer
    $out.OSVersion = Get-MspkiMigrationShortText (Get-MspkiMigrationProp $ri 'OSVersion'); $out.ToolVersion = Get-MspkiMigrationShortText (Get-MspkiMigrationProp $ri 'ToolVersion')
    $out.IsAdmin = [bool](Get-MspkiMigrationProp $ri 'IsAdmin'); $out.UserContext = Get-MspkiMigrationShortText (Get-MspkiMigrationProp $ri 'UserContext')
    # The run date and the age (stale past 30 days; a date that cannot be read is stale too).
    $started = $null
    $sv = Get-MspkiMigrationProp $ri 'StartedUtc'
    if ($sv -is [datetime]) { $started = $sv.ToUniversalTime() }
    else { $d = [datetime]::MinValue; if ([datetime]::TryParse([string]$sv, [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::AdjustToUniversal -bor [Globalization.DateTimeStyles]::AssumeUniversal, [ref]$d)) { $started = $d } }
    if ($null -ne $started) {
        $out.RunStartedUtc = $started.ToString('yyyy-MM-ddTHH:mm:ssZ')
        $out.AgeDays = [int][Math]::Floor(($Now.ToUniversalTime() - $started).TotalDays)
        # C4-11: up to a day ahead is a clock or time zone slip and counts as today; further ahead that computer's clock is wrong, so the age is not known.
        $ahead = ($started - $Now.ToUniversalTime()).TotalDays
        if ($ahead -gt 1) {
            $out.AgeDays = $null; $out.Stale = $true
            $out.Label = ('Evidence from {0}, {1:yyyy-MM-dd} (dated in the future, so that computer''s clock was wrong: stale), read-only' -f $computer, $started)
        }
        else {
            $out.AgeDays = [Math]::Max(0, $out.AgeDays)
            $out.Stale = ($out.AgeDays -gt $script:MspkiOfflineEvidenceStaleDays)
            $out.Label = ('Evidence from {0}, {1:yyyy-MM-dd} ({2} days old{3}), read-only' -f $computer, $started, $out.AgeDays, $(if ($out.Stale) { ': stale' } else { '' }))
        }
    }
    else { $out.Stale = $true; $out.Label = ('Evidence from {0}, run date not readable (date not readable: stale), read-only' -f $computer) }
    # The offline roots of this run and their certificates (identified by key: the hierarchy node and the CA certificates of that CA).
    $roots = New-Object System.Collections.ArrayList
    $inv = Get-MspkiMigrationProp $Results 'Inventory'; $graph = Get-MspkiMigrationProp $Results 'Graph'
    foreach ($hh in @(Get-MspkiMigrationProp (Get-MspkiMigrationProp $inv 'Hierarchy') 'Hierarchies')) {
        foreach ($n in @(Get-MspkiMigrationProp $hh 'Nodes')) {
            if ([string](Get-MspkiMigrationProp $n 'Kind') -ne 'OfflineRoot') { continue }
            $nm = [string](Get-MspkiMigrationProp $n 'Name'); if (-not $nm) { continue }
            $tps = @{}; $names = @{}
            $nodeTp = ([string](Get-MspkiMigrationProp $n 'Thumbprint')).ToUpperInvariant()
            if ($nodeTp) { $tps[$nodeTp] = $true }
            # FIX-4C (C4B-06): in real results an offline root's certificate carries no CA name (it has no Enrollment Services object), so its
            # certificate is also found by the thumbprint of the hierarchy node. Its name then comes from that certificate, or from the node.
            foreach ($e in @(Get-MspkiMigrationProp $graph 'Entities' | Where-Object { $_ -and [string]$_.Type -eq 'CACertificate' })) {
                if ((Get-MspkiMigrationProp $e.Properties 'Lookalike')) { continue }
                $etp = ([string]$e.Id -replace '^cacert:', '').ToUpperInvariant()
                $eca = [string](Get-MspkiMigrationProp $e.Properties 'CAName')
                if (-not (($eca -and $eca -ieq $nm) -or ($nodeTp -and $etp -eq $nodeTp))) { continue }
                $tps[$etp] = $true; $names[$etp] = [string](Get-MspkiMigrationProp $e.Properties 'Subject')
            }
            if ($nodeTp -and -not $names[$nodeTp]) { $names[$nodeTp] = [string](Get-MspkiMigrationProp $n 'Subject') }
            [void]$roots.Add([pscustomobject]@{ Name = $nm; Thumbprints = $tps; Subjects = $names })
        }
    }
    $rootNames = (@($roots | ForEach-Object { $_.Name }) -join ', ')
    if ($roots.Count -eq 0) { $out.State = 'Foreign'; $out.Reason = ('This run found no offline root, so the results file from {0} cannot be evidence for one: it was not used. If that computer is an offline root of this PKI: {1}' -f $computer, $script:MspkiOfflineRootNextStep); return $out }
    $lc = Get-MspkiMigrationProp (Get-MspkiMigrationProp $doc 'Inventory') 'LocalCertificates'
    if ($null -eq $lc) { $out.State = 'Foreign'; $out.Reason = ('The results file from {0} holds no list of its computer''s certificates, so it cannot show that it was made on the offline root {1}: it was not used.' -f $computer, $rootNames); return $out }
    $inRootStoreOnly = ''; $otherName = ''; $otherRoot = ''; $unnamed = ''; $noName = ''
    foreach ($row in @(Get-MspkiMigrationProp $lc 'Rows' | Where-Object { $null -ne $_ })) {
        $tp = ([string](Get-MspkiMigrationProp $row 'Thumbprint')).ToUpperInvariant()
        $stores = (@(Get-MspkiMigrationProp $row 'Stores') | ForEach-Object { [string]$_ }) -join ', '
        foreach ($r in $roots) {
            if (-not $tp -or -not $r.Thumbprints.ContainsKey($tp)) { continue }
            # C4-08: the line must name the root's certificate too; a thumbprint written over another certificate's line is an edited file.
            # C4B-06: when this run holds no name for that certificate the line cannot be checked, so the file is refused, never let through.
            $want = [string]$r.Subjects[$tp]; $has = [string](Get-MspkiMigrationProp $row 'Subject')
            if (-not $want) { $unnamed = ('{0} ({1})' -f $r.Name, $tp); continue }
            if (-not $has.Trim()) { $noName = $r.Name; continue }
            if ((ConvertTo-MspkiLocalCommonName $want) -ine (ConvertTo-MspkiLocalCommonName $has)) { $otherName = Get-MspkiMigrationShortText $has; $otherRoot = $r.Name; continue }
            if ($stores -match '(?i)LocalMachine\\My\b') {
                $out.State = 'Accepted'; $out.Root = $r.Name; $out.Thumbprint = $tp
                $out.Reason = ('The machine store of {0} holds the certificate {1} of the offline root {2}, where a CA keeps its own certificate.' -f $computer, $tp, $r.Name)
                return $out
            }
            $inRootStoreOnly = $r.Name
        }
    }
    $out.State = 'Foreign'
    $out.Reason = $(if ($otherName) { ('The results file from {0} shows the thumbprint of {1} on a line that names another certificate ({2}), so the file has been changed: it was not used.' -f $computer, $otherRoot, $otherName) }
        elseif ($noName) { ('The results file from {0} shows the thumbprint of {1} on a line without a certificate name, so the file has been changed: it was not used.' -f $computer, $noName) }
        elseif ($unnamed) { ('The results file from {0} shows the certificate of the offline root {1}, but this run does not hold that certificate''s name, so the file cannot be checked against it: it was not used.' -f $computer, $unnamed) }
        elseif ($inRootStoreOnly) { ('The results file from {0} shows the certificate of {1} only in a trusted root store, which every computer has; it does not show the root''s own machine store, so it was not used.' -f $computer, $inRootStoreOnly) }
        else { ('The results file from {0} does not show any certificate of {1} of this run ({2}) in its machine store: it was not made on {3} and was not used. If that computer is another offline root of this PKI: {4}' -f $computer, $(if ($roots.Count -eq 1) { 'the offline root' } else { 'an offline root' }), $rootNames, $(if ($roots.Count -eq 1) { 'that root' } else { 'one of them' }), $script:MspkiOfflineRootNextStep) })
    return $out
}

function Add-MspkiOfflineRootEvidenceFact {
    <#
    .SYNOPSIS
    Applies accepted offline-root evidence to the facts of a plan for that root (and only that root): the computer the root's key lives on
    (ca.host) and the evidence itself (root.evidence), each labelled with the source computer and date; Inferred with the reason when the
    evidence is stale. Returns { Facts; Summary } where Summary is the plan's OfflineRootEvidence line.
    #>
    [CmdletBinding()]
    param([AllowNull()]$Evidence, [Parameter(Mandatory = $true)]$Subject, [AllowEmptyCollection()][object[]]$Facts = @())
    if ($null -eq $Evidence) { return [pscustomobject]@{ Facts = @($Facts); Summary = $null } }
    $sum = [pscustomobject][ordered]@{ State = [string]$Evidence.State; File = [string]$Evidence.File; Label = [string]$Evidence.Label; Reason = [string]$Evidence.Reason
        UsedFor = ''; Stale = [bool]$Evidence.Stale; Note = ''; Limit = $script:MspkiOfflineEvidenceLimit }
    if ([string]$Evidence.State -ne 'Accepted') {
        $sum.Note = ('Not used: {0} Nothing from the file was used (read-only).' -f $Evidence.Reason)
        return [pscustomobject]@{ Facts = @($Facts); Summary = $sum }
    }
    if ([string]$Subject.Kind -ne 'OfflineRoot' -or [string]$Subject.Name -ine [string]$Evidence.Root) {
        $sum.Note = ('Not used: the file is evidence only for the offline root {0}, and this plan is for {1}. Nothing from the file was used (read-only).' -f $Evidence.Root, $Subject.Label)
        return [pscustomobject]@{ Facts = @($Facts); Summary = $sum }
    }
    $sum.UsedFor = [string]$Evidence.Root
    $sum.Note = ('{0}. Used only for the offline root {1}: no finding, no fix script and no command comes from it (read-only). {2}' -f $Evidence.Label, $Evidence.Root, $script:MspkiOfflineEvidenceLimit)
    $src = ('Offline-root evidence: results file made on {0}{1} ({2}); {3}' -f $Evidence.SourceComputer, $(if ($Evidence.RunStartedUtc) { ' at ' + $Evidence.RunStartedUtc } else { '' }), $Evidence.File, $Evidence.Reason)
    $staleWhy = ('Read {0} on the root itself: stale (older than 30 days, dated in the future, or its date could not be read), so it may no longer be true. Run the product on the root again and import the new file.' -f $(if ($null -ne $Evidence.AgeDays) { '{0} days ago' -f $Evidence.AgeDays } else { 'at an unknown date' }))
    $state = $(if ($Evidence.Stale) { 'Inferred' } else { 'Confirmed' })
    # C4B-05: a fact taken from the file is only as trustworthy as the file, so its reason says so, Confirmed or not.
    $why = $(if ($Evidence.Stale) { $staleWhy + ' ' + $script:MspkiOfflineEvidenceLimit } else { $script:MspkiOfflineEvidenceLimit })
    $hostFact = New-MspkiMigrationFact -Id 'ca.host' -Name 'Host' -Value ([string]$Evidence.SourceComputer) -State $state -Source $src -Reason $why
    $evFact = New-MspkiMigrationFact -Id 'root.evidence' -Name 'Offline-root evidence' -State $state -Source $src -Reason $why -Value ([pscustomobject][ordered]@{
            SourceComputer = [string]$Evidence.SourceComputer; RunStartedUtc = [string]$Evidence.RunStartedUtc; AgeDays = $Evidence.AgeDays; Stale = [bool]$Evidence.Stale
            File = [string]$Evidence.File; Certificate = [string]$Evidence.Thumbprint; OSVersion = [string]$Evidence.OSVersion; ToolVersion = [string]$Evidence.ToolVersion
            RunAsAdministrator = [bool]$Evidence.IsAdmin; Label = [string]$Evidence.Label; Limit = $script:MspkiOfflineEvidenceLimit })
    $new = New-Object System.Collections.ArrayList
    foreach ($f in @($Facts)) { if ([string]$f.Id -eq 'ca.host') { [void]$new.Add($hostFact); [void]$new.Add($evFact) } else { [void]$new.Add($f) } }
    if (@($new | Where-Object { $_.Id -eq 'root.evidence' }).Count -eq 0) { [void]$new.Add($hostFact); [void]$new.Add($evFact) }
    return [pscustomobject]@{ Facts = @($new); Summary = $sum }
}
