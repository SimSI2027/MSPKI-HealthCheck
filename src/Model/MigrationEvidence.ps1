# Offline-root evidence for the Migration Planner (owner decision D82, session MIG-3; docs/MIG-3.md). A results file made by running the
# product on the offline root itself may be imported as additional evidence for that root only: labelled with its source computer and date,
# read-only, never offering scripts, and shown as stale when it is older than 30 days. Pure: reads the one file it is given and nothing else.
# Nothing from the file becomes a finding of this run, a fix offer or a runbook command (owner decision D28: a file from disk is read-only).

$script:MspkiOfflineEvidenceStaleDays = 30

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
    is Foreign. Older than 30 days, or with a run date that cannot be read, is stale.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$Path, [Parameter(Mandatory = $true)]$Results, [datetime]$Now = (Get-MspkiUtcNow))
    $leaf = ''; try { $leaf = [IO.Path]::GetFileName($Path) } catch { $leaf = [string]$Path }
    $out = [pscustomobject][ordered]@{ State = 'Unreadable'; Reason = ''; File = $leaf; Root = ''; Thumbprint = ''; SourceComputer = ''; RunStartedUtc = ''; AgeDays = $null
        Stale = $true; Label = ''; OSVersion = ''; ToolVersion = ''; IsAdmin = $false; UserContext = '' }
    $doc = $null
    try { $doc = Read-MspkiResultsJson -Path $Path }
    catch { $out.Reason = ('The file {0} could not be read: {1}' -f $leaf, ([string]$_.Exception.Message).Trim()); return $out }
    if ($null -eq $doc -or [string](Get-MspkiMigrationProp $doc 'Schema') -notmatch '^mspki-healthcheck/\d+$') {
        $out.Reason = ('The file {0} is not a results file of this product (no "mspki-healthcheck" schema): it was not used.' -f $leaf); return $out
    }
    $ri = Get-MspkiMigrationProp $doc 'RunInfo'
    $computer = [string](Get-MspkiMigrationProp $ri 'ComputerName')
    if (-not $computer) { $out.Reason = ('The results file {0} names no computer, so its source cannot be shown: it was not used.' -f $leaf); return $out }
    $out.SourceComputer = $computer
    $out.OSVersion = [string](Get-MspkiMigrationProp $ri 'OSVersion'); $out.ToolVersion = [string](Get-MspkiMigrationProp $ri 'ToolVersion')
    $out.IsAdmin = [bool](Get-MspkiMigrationProp $ri 'IsAdmin'); $out.UserContext = [string](Get-MspkiMigrationProp $ri 'UserContext')
    # The run date and the age (stale past 30 days; a date that cannot be read is stale too).
    $started = $null
    $sv = Get-MspkiMigrationProp $ri 'StartedUtc'
    if ($sv -is [datetime]) { $started = $sv.ToUniversalTime() }
    else { $d = [datetime]::MinValue; if ([datetime]::TryParse([string]$sv, [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::AdjustToUniversal -bor [Globalization.DateTimeStyles]::AssumeUniversal, [ref]$d)) { $started = $d } }
    if ($null -ne $started) {
        $out.RunStartedUtc = $started.ToString('yyyy-MM-ddTHH:mm:ssZ')
        $out.AgeDays = [int][Math]::Floor(($Now.ToUniversalTime() - $started).TotalDays)
        $out.Stale = ($out.AgeDays -gt $script:MspkiOfflineEvidenceStaleDays)
        $out.Label = ('Evidence from {0}, {1:yyyy-MM-dd} ({2} days old{3}), read-only' -f $computer, $started, $out.AgeDays, $(if ($out.Stale) { ': stale' } else { '' }))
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
            if ((Get-MspkiMigrationProp $n 'Thumbprint')) { $tps[([string]$n.Thumbprint).ToUpperInvariant()] = $true }
            foreach ($e in @(Get-MspkiMigrationProp $graph 'Entities' | Where-Object { $_ -and [string]$_.Type -eq 'CACertificate' -and [string](Get-MspkiMigrationProp $_.Properties 'CAName') -ieq $nm })) {
                if ((Get-MspkiMigrationProp $e.Properties 'Lookalike')) { continue }
                $etp = ([string]$e.Id -replace '^cacert:', '').ToUpperInvariant()
                $tps[$etp] = $true; $names[$etp] = [string](Get-MspkiMigrationProp $e.Properties 'Subject')
            }
            [void]$roots.Add([pscustomobject]@{ Name = $nm; Thumbprints = $tps; Subjects = $names })
        }
    }
    $rootNames = (@($roots | ForEach-Object { $_.Name }) -join ', ')
    if ($roots.Count -eq 0) { $out.State = 'Foreign'; $out.Reason = ('This run found no offline root, so the results file from {0} cannot be evidence for one: it was not used.' -f $computer); return $out }
    $lc = Get-MspkiMigrationProp (Get-MspkiMigrationProp $doc 'Inventory') 'LocalCertificates'
    if ($null -eq $lc) { $out.State = 'Foreign'; $out.Reason = ('The results file from {0} holds no list of its computer''s certificates, so it cannot show that it was made on the offline root {1}: it was not used.' -f $computer, $rootNames); return $out }
    $inRootStoreOnly = $false; $otherName = ''
    foreach ($row in @(Get-MspkiMigrationProp $lc 'Rows' | Where-Object { $null -ne $_ })) {
        $tp = ([string](Get-MspkiMigrationProp $row 'Thumbprint')).ToUpperInvariant()
        $stores = (@(Get-MspkiMigrationProp $row 'Stores') | ForEach-Object { [string]$_ }) -join ', '
        foreach ($r in $roots) {
            if (-not $tp -or -not $r.Thumbprints.ContainsKey($tp)) { continue }
            # C4-08: the line must name the root's certificate too; a thumbprint written over another certificate's line is an edited file.
            $want = [string]$r.Subjects[$tp]; $has = [string](Get-MspkiMigrationProp $row 'Subject')
            if ($want -and (ConvertTo-MspkiLocalCommonName $want) -ine (ConvertTo-MspkiLocalCommonName $has)) { $otherName = $has; continue }
            if ($stores -match '(?i)LocalMachine\\My\b') {
                $out.State = 'Accepted'; $out.Root = $r.Name; $out.Thumbprint = $tp
                $out.Reason = ('The machine store of {0} holds the certificate {1} of the offline root {2}, where a CA keeps its own certificate.' -f $computer, $tp, $r.Name)
                return $out
            }
            $inRootStoreOnly = $true
        }
    }
    $out.State = 'Foreign'
    $out.Reason = $(if ($otherName) { ('The results file from {0} shows the thumbprint of {1} on a line that names another certificate ({2}), so the file has been changed: it was not used.' -f $computer, $rootNames, $otherName) }
        elseif ($inRootStoreOnly) { ('The results file from {0} shows the certificate of {1} only in a trusted root store, which every computer has; it does not show the root''s own machine store, so it was not used.' -f $computer, $rootNames) }
        else { ('The results file from {0} does not show any certificate of the offline root {1} in its machine store: it was not made on that root and was not used.' -f $computer, $rootNames) })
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
        UsedFor = ''; Stale = [bool]$Evidence.Stale; Note = '' }
    if ([string]$Evidence.State -ne 'Accepted') {
        $sum.Note = ('Not used: {0} Nothing from the file was used (read-only).' -f $Evidence.Reason)
        return [pscustomobject]@{ Facts = @($Facts); Summary = $sum }
    }
    if ([string]$Subject.Kind -ne 'OfflineRoot' -or [string]$Subject.Name -ine [string]$Evidence.Root) {
        $sum.Note = ('Not used: the file is evidence only for the offline root {0}, and this plan is for {1}. Nothing from the file was used (read-only).' -f $Evidence.Root, $Subject.Label)
        return [pscustomobject]@{ Facts = @($Facts); Summary = $sum }
    }
    $sum.UsedFor = [string]$Evidence.Root
    $sum.Note = ('{0}. Used only for the offline root {1}: no finding, no fix script and no command comes from it (read-only).' -f $Evidence.Label, $Evidence.Root)
    $src = ('Offline-root evidence: results file made on {0}{1} ({2}); {3}' -f $Evidence.SourceComputer, $(if ($Evidence.RunStartedUtc) { ' at ' + $Evidence.RunStartedUtc } else { '' }), $Evidence.File, $Evidence.Reason)
    $staleWhy = ('Read {0} on the root itself: stale (older than 30 days, or its date could not be read), so it may no longer be true. Run the product on the root again and import the new file.' -f $(if ($null -ne $Evidence.AgeDays) { '{0} days ago' -f $Evidence.AgeDays } else { 'at an unknown date' }))
    $state = $(if ($Evidence.Stale) { 'Inferred' } else { 'Confirmed' })
    $why = $(if ($Evidence.Stale) { $staleWhy } else { '' })
    $hostFact = New-MspkiMigrationFact -Id 'ca.host' -Name 'Host' -Value ([string]$Evidence.SourceComputer) -State $state -Source $src -Reason $why
    $evFact = New-MspkiMigrationFact -Id 'root.evidence' -Name 'Offline-root evidence' -State $state -Source $src -Reason $why -Value ([pscustomobject][ordered]@{
            SourceComputer = [string]$Evidence.SourceComputer; RunStartedUtc = [string]$Evidence.RunStartedUtc; AgeDays = $Evidence.AgeDays; Stale = [bool]$Evidence.Stale
            File = [string]$Evidence.File; Certificate = [string]$Evidence.Thumbprint; OSVersion = [string]$Evidence.OSVersion; ToolVersion = [string]$Evidence.ToolVersion
            RunAsAdministrator = [bool]$Evidence.IsAdmin; Label = [string]$Evidence.Label })
    $new = New-Object System.Collections.ArrayList
    foreach ($f in @($Facts)) { if ([string]$f.Id -eq 'ca.host') { [void]$new.Add($hostFact); [void]$new.Add($evFact) } else { [void]$new.Add($f) } }
    if (@($new | Where-Object { $_.Id -eq 'root.evidence' }).Count -eq 0) { [void]$new.Add($hostFact); [void]$new.Add($evFact) }
    return [pscustomobject]@{ Facts = @($new); Summary = $sum }
}
