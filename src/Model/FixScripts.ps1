# "Copy fix script" catalog (REQUIREMENTS section 11.1, FS-01 to FS-06; FIX-3 Part D; FINISH-1: docs/FIX-MODE.md section 12): loads
# src/Knowledge/FixScripts.*.psd1 and says which fix scripts are offered on a finding. The catalog is DATA, read with
# Import-PowerShellDataFile only. This file never runs, loads, dot-sources or writes a script text.
# THE GATE (owner decision D23): Get-MspkiFixScriptMatch offers an entry only when its State is Offerable, it passes the shape test, the
# finding is not a pass, and the finding's ConfirmedCauses (written only by Add-MspkiConfirmedCause, where the engine read the fact)
# holds the cause the entry repairs. Status code, category, topic and message (AppliesTo) can never offer a script (they narrow a Removal entry to the object it removes, FIX-12); otherwise they only say which
# findings an entry is ABOUT, for two honest lines (Get-MspkiFixScriptRelated). Every screen, report, copied text, saved file and
# count takes its entries from Get-MspkiFixScriptMatch and from nowhere else.

$script:MspkiFixScriptCatalog = $null
$script:MspkiFixScriptFields = @('Id', 'Title', 'ScriptName', 'AppliesTo', 'WhyItHappens', 'WhyTheFixWorks', 'RightsNeeded', 'WhereToRun', 'Parameters',
    'HowToVerify', 'HowToUndo', 'RiskLevel', 'RestartImpact', 'ProvenOn', 'Proof', 'State', 'StateWhy', 'Repairs', 'Class', 'Script')
# The three states of an entry (owner decision D26): only Offerable is ever offered. The class: Removal needs a retirement proof (D25).
$script:MspkiFixScriptStates = @('Offerable', 'UnderRevision', 'Withdrawn')
$script:MspkiFixScriptClasses = @('Repair', 'Removal')
# FIX-4 B1: the texts a stranger needs before running a script against a production PKI; each must be filled for an entry to be offered.
$script:MspkiFixScriptTexts = @('Title', 'ScriptName', 'WhyItHappens', 'WhyTheFixWorks', 'RightsNeeded', 'WhereToRun', 'Script', 'HowToVerify',
    'HowToUndo', 'RiskLevel', 'RestartImpact', 'ProvenOn')
# The five lab steps (REQUIREMENTS FX-20e, FS-03), each with a date: inject, detect, fix, verify and undo.
$script:MspkiFixScriptProofSteps = @('Injected', 'Detected', 'Fixed', 'Verified', 'Undone')
# Findings that never carry a fix: a pass and "not applicable". For every other finding the confirmed causes decide.
$script:MspkiFixScriptNever = @('Pass', 'NotApplicable')

function Get-MspkiFixScriptCatalog {
    <#
    .SYNOPSIS
    The fix-script catalog: every entry of src/Knowledge/FixScripts.*.psd1, in Id order, read once per session.

    .PARAMETER Path
    A folder to read instead of the product's own (tests use this).

    .PARAMETER Reload
    Read the files again even when they were read before.
    #>
    [CmdletBinding()]
    param([string]$Path = '', [switch]$Reload)
    $useDefault = [string]::IsNullOrEmpty($Path)
    if ($useDefault -and -not $Reload -and $null -ne $script:MspkiFixScriptCatalog) { return $script:MspkiFixScriptCatalog }
    $root = $(if ($useDefault) { $script:MspkiKnowledgeRoot } else { $Path })
    $list = New-Object System.Collections.ArrayList
    $seen = @{}
    foreach ($file in @(Get-ChildItem -LiteralPath $root -Filter 'FixScripts.*.psd1' -File | Sort-Object Name)) {
        $data = Import-PowerShellDataFile -LiteralPath $file.FullName
        foreach ($e in @($data.Entries)) {
            if ($null -eq $e) { continue }
            $id = [string]$e.Id
            if ($seen.ContainsKey($id)) { throw ('Fix-script catalog: entry "{0}" is in {1} and in {2}.' -f $id, $seen[$id], $file.Name) }
            $seen[$id] = $file.Name
            [void]$list.Add($e)
        }
    }
    $out = @($list | Sort-Object { [string]$_.Id })
    if ($useDefault) { $script:MspkiFixScriptCatalog = $out }
    return $out
}

function Test-MspkiFixScriptOfferable {
    <#
    .SYNOPSIS
    Whether a catalog entry has the shape of an offerable entry (FIX-4 B1; FINISH-1). Pure; reads the entry's fields, never its script
    as code. The shape is necessary, never enough: the entry's State and the finding's confirmed cause decide (Get-MspkiFixScriptMatch).

    .DESCRIPTION
    Offerable means all of: every text a stranger needs is filled (why it happens, why the fix works, rights, where to run, the script,
    how to verify, how to undo, risk level, restart impact, proven date) and every parameter is described; the risk level is "Low",
    "Medium" or "High" followed by ": " and why; the restart impact is "None: why" or "Restarts <what>: about <how long>; <who
    notices>" (docs/FIX-MODE.md section 3); at least one AppliesTo rule
    names a field (the entry is mapped to a finding); the script has its numbered precheck, backup, change and verify steps in that order;
    and the lab proof has a date for inject, detect, fix, verify and undo; it names the one cause it repairs (Repairs, an id of
    src/Knowledge/FixCauses.psd1) and its class (Repair or Removal); and a Removal entry repairs a cause of class Retirement.
    Returns Offerable and the list of what is missing. The catalog also gives each entry a State; the matcher needs both.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][hashtable]$Entry)
    $missing = New-Object System.Collections.ArrayList
    foreach ($k in $script:MspkiFixScriptTexts) { if ([string]::IsNullOrWhiteSpace([string]$Entry[$k])) { [void]$missing.Add($k) } }
    foreach ($p in @($Entry['Parameters'])) {
        if ($null -eq $p) { continue }
        if ([string]::IsNullOrWhiteSpace([string]$p['Description'])) { [void]$missing.Add(('Parameters.{0}.Description' -f [string]$p['Name'])) }
    }
    if (-not [string]::IsNullOrWhiteSpace([string]$Entry['RiskLevel']) -and [string]$Entry['RiskLevel'] -notmatch '^(Low|Medium|High): \S') { [void]$missing.Add('RiskLevel (Low, Medium or High, then ": " and why)') }
    # docs/FIX-MODE.md section 3: "None", or the service that restarts, about how long, and who notices.
    if (-not [string]::IsNullOrWhiteSpace([string]$Entry['RestartImpact']) -and [string]$Entry['RestartImpact'] -notmatch '^(None: \S.*|(Restarts|Recycles) [^:]+: about [^;]+; \S.*)$') { [void]$missing.Add('RestartImpact ("None: why", or "Restarts <what>: about <how long>; <who notices>")') }
    $rules = @(@($Entry['AppliesTo']) | Where-Object { $_ -is [hashtable] -and $_.Count -gt 0 })
    if ($rules.Count -eq 0) { [void]$missing.Add('AppliesTo (not mapped to a finding)') }
    $s = [string]$Entry['Script']
    if ($s) {
        $at = @('# 1. Precheck', '# 2. Backup', '# 3. Change', '# 4. Verify') | ForEach-Object { $s.IndexOf($_) }
        if (@($at | Where-Object { $_ -lt 0 }).Count -gt 0 -or -not ($at[0] -lt $at[1] -and $at[1] -lt $at[2] -and $at[2] -lt $at[3])) { [void]$missing.Add('Script (steps 1. Precheck, 2. Backup, 3. Change, 4. Verify in order)') }
    }
    $proof = $Entry['Proof']
    if ($proof -isnot [hashtable]) { [void]$missing.Add('Proof') }
    else {
        foreach ($k in $script:MspkiFixScriptProofSteps) { if ([string]$proof[$k] -notmatch '^\d{4}-\d{2}-\d{2}$') { [void]$missing.Add(('Proof.{0}' -f $k)) } }
        if ([string]::IsNullOrWhiteSpace([string]$proof['Session'])) { [void]$missing.Add('Proof.Session') }
    }
    $cause = $null
    if ([string]::IsNullOrWhiteSpace([string]$Entry['Repairs'])) { [void]$missing.Add('Repairs (the one cause the script repairs, an id of FixCauses.psd1)') }
    else { $cause = Get-MspkiFixCause -Id ([string]$Entry['Repairs']); if ($null -eq $cause) { [void]$missing.Add(('Repairs ("{0}" is not a cause of FixCauses.psd1)' -f [string]$Entry['Repairs'])) } }
    $class = [string]$Entry['Class']
    if ($script:MspkiFixScriptClasses -cnotcontains $class) { [void]$missing.Add('Class (Repair or Removal)') }
    elseif ($class -ceq 'Removal' -and $null -ne $cause -and [string]$cause['Class'] -cne 'Retirement') { [void]$missing.Add('Class (a Removal entry must repair a cause of class Retirement: owner decision D25)') }
    return [pscustomobject]@{ Offerable = ($missing.Count -eq 0); Missing = @($missing) }
}

function Test-MspkiFixScriptRule {
    <#
    .SYNOPSIS
    True when one AppliesTo rule matches a finding: every field the rule names must match (StatusCode, Category, the diagnosis Topic,
    MessageLike as a wildcard over the message). A rule that names nothing matches nothing. Pure.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Finding, [Parameter(Mandatory = $true)][hashtable]$Rule)
    $named = 0
    if ($Rule.ContainsKey('StatusCode')) { $named++; if ([string]$Finding.StatusCode -ne [string]$Rule.StatusCode) { return $false } }
    if ($Rule.ContainsKey('Category')) { $named++; if ([string]$Finding.Category -ne [string]$Rule.Category) { return $false } }
    if ($Rule.ContainsKey('Topic')) {
        $named++
        $topic = ''
        if ($null -ne $Finding.PSObject.Properties['Diagnosis'] -and $null -ne $Finding.Diagnosis -and $null -ne $Finding.Diagnosis.PSObject.Properties['Topic']) { $topic = [string]$Finding.Diagnosis.Topic }
        if ($topic -ne [string]$Rule.Topic) { return $false }
    }
    if ($Rule.ContainsKey('MessageLike')) { $named++; if (-not ([string]$Finding.Message -like [string]$Rule.MessageLike)) { return $false } }
    return ($named -gt 0)
}

function Get-MspkiFixScriptRelated {
    <#
    .SYNOPSIS
    The catalog entries that are ABOUT a finding: one of their AppliesTo rules fits its status code, category, topic or message. This
    never offers anything (owner decision D23). It exists for two honest lines when nothing is offered: "a proven script for this
    problem is being revised" (State UnderRevision) and "this run did not confirm the cause a script repairs" (State Offerable).
    A pass or a "not applicable" finding has none. Returns the entries; nothing in them is run.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Finding, [AllowEmptyCollection()][object[]]$Catalog = $null)
    if ($null -eq $Catalog) { $Catalog = @(Get-MspkiFixScriptCatalog) }
    if ($script:MspkiFixScriptNever -contains [string]$Finding.Status) { return @() }
    $hits = New-Object System.Collections.ArrayList
    foreach ($e in @($Catalog)) {
        if ($null -eq $e -or $e -isnot [hashtable]) { continue }
        foreach ($r in @($e.AppliesTo)) {
            if ($r -is [hashtable] -and (Test-MspkiFixScriptRule -Finding $Finding -Rule $r)) { [void]$hits.Add($e); break }
        }
    }
    return @($hits)
}

function Get-MspkiFixScriptMatch {
    <#
    .SYNOPSIS
    THE GATE (owner decisions D23, D25, D26; docs/FIX-MODE.md section 12.2): the catalog entries that are offered on a finding. An
    entry is offered only when ALL hold: its State is exactly "Offerable"; it passes Test-MspkiFixScriptOfferable; the finding is not a
    pass and not "not applicable"; and the finding's ConfirmedCauses (Get-MspkiFindingConfirmedCause) holds the cause the entry names
    in Repairs. A Removal entry also needs the finding to name the CA (RelatedCA) that the user must confirm in words, and to be about
    the object that the entry removes (one of its AppliesTo rules fits the finding: FIX-12, the removal entries of a retired CA share one
    cause, so the cause alone would offer the AIA removal on the CDP leftover and every removal on the CA object itself).
    Status code, category, topic and message never offer an entry by themselves; they only narrow a Removal entry. Returns the entries;
    nothing in them is run.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Finding, [AllowEmptyCollection()][object[]]$Catalog = $null)
    if ($null -eq $Catalog) { $Catalog = @(Get-MspkiFixScriptCatalog) }
    if ($script:MspkiFixScriptNever -contains [string]$Finding.Status) { return @() }
    $confirmed = @(Get-MspkiFindingConfirmedCause -Finding $Finding | ForEach-Object { [string]$_.Cause })
    if ($confirmed.Count -eq 0) { return @() }
    $hits = New-Object System.Collections.ArrayList
    foreach ($e in @($Catalog)) {
        if ($null -eq $e -or $e -isnot [hashtable]) { continue }
        if ([string]$e['State'] -cne 'Offerable') { continue }
        $cause = [string]$e['Repairs']
        if (-not $cause -or $confirmed -cnotcontains $cause) { continue }
        if (-not (Test-MspkiFixScriptOfferable -Entry $e).Offerable) { continue }
        if ([string]$e['Class'] -ceq 'Removal') {
            $ca = $Finding.PSObject.Properties['RelatedCA']
            if ($null -eq $ca -or [string]::IsNullOrWhiteSpace([string]$ca.Value)) { continue }
            $about = $false
            foreach ($r in @($e['AppliesTo'])) { if ($r -is [hashtable] -and (Test-MspkiFixScriptRule -Finding $Finding -Rule $r)) { $about = $true; break } }
            if (-not $about) { continue }
        }
        [void]$hits.Add($e)
    }
    return @($hits)
}

function Test-MspkiFixScriptButtonEligible {
    <#
    .SYNOPSIS
    Whether a catalog entry may ever become a one-click fix (Fix mode, docs/FIX-MODE.md sections 3 and 12.6). Never for a Removal entry
    (owner decision D25), never for an entry that is not Offerable or lacks the shape. True says only "not excluded": Fix mode has its
    own conditions (FX-20). Pure.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][hashtable]$Entry)
    if ([string]$Entry['Class'] -cne 'Repair') { return $false }
    if ([string]$Entry['State'] -cne 'Offerable') { return $false }
    return [bool](Test-MspkiFixScriptOfferable -Entry $Entry).Offerable
}
function Add-MspkiFindingFixScript {
    <#
    .SYNOPSIS
    Adds FixScripts (the ids of the offered catalog entries: Get-MspkiFixScriptMatch) to every finding that has one, for results.json.
    Returns how many findings got one. Runs after the analyzers stamped their confirmed causes. A failure never stops a run: it goes to
    the run log.
    #>
    [CmdletBinding()]
    param([AllowEmptyCollection()][object[]]$Findings = @())
    $catalog = $null
    try { $catalog = @(Get-MspkiFixScriptCatalog) } catch {
        Write-MspkiLog -Level Warning -Message ('Fix-script catalog not loaded: {0}' -f $_.Exception.Message)
        return 0
    }
    $added = 0
    foreach ($f in @($Findings)) {
        if ($null -eq $f) { continue }
        try {
            $ids = @(Get-MspkiFixScriptMatch -Finding $f -Catalog $catalog | ForEach-Object { [string]$_.Id })
            if ($ids.Count -gt 0) { $f | Add-Member -NotePropertyName 'FixScripts' -NotePropertyValue ([string[]]$ids) -Force; $added++ }
        }
        catch { Write-MspkiLog -Level Warning -Message ('Fix scripts for {0} not matched: {1}' -f [string]$f.Id, $_.Exception.Message) }
    }
    return $added
}
