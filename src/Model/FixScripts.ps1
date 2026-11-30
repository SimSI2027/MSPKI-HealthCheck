# "Copy fix script" catalog (REQUIREMENTS section 11.1, FS-01 to FS-05; FIX-3 Part D): loads src/Knowledge/FixScripts.*.psd1 and says
# which proven fix scripts apply to a finding. The catalog is DATA, read with Import-PowerShellDataFile only. This file never runs,
# loads, dot-sources or writes a script text: it reads the entries' ids and their AppliesTo rules, and results.json gets the ids of the
# matching entries. The window shows and copies a script; the user reviews it and runs it (hard rule 1: the product changes nothing).

$script:MspkiFixScriptCatalog = $null
$script:MspkiFixScriptFields = @('Id', 'Title', 'ScriptName', 'AppliesTo', 'WhyItHappens', 'WhyTheFixWorks', 'RightsNeeded', 'WhereToRun', 'Parameters',
    'HowToVerify', 'HowToUndo', 'RiskLevel', 'RestartImpact', 'ProvenOn', 'Proof', 'Offerable', 'NotOfferableWhy', 'Script')
# FIX-4 B1: the texts a stranger needs before running a script against a production PKI; each must be filled for an entry to be offered.
$script:MspkiFixScriptTexts = @('Title', 'ScriptName', 'WhyItHappens', 'WhyTheFixWorks', 'RightsNeeded', 'WhereToRun', 'Script', 'HowToVerify',
    'HowToUndo', 'RiskLevel', 'RestartImpact', 'ProvenOn')
# The five lab steps (REQUIREMENTS FX-20e, FS-03), each with a date: inject, detect, fix, verify and undo.
$script:MspkiFixScriptProofSteps = @('Injected', 'Detected', 'Fixed', 'Verified', 'Undone')
# Findings that may carry a fix: every finding that is not a pass and not "not applicable". A refusal is reported as Skipped with
# PERMISSION_DENIED ("could not check"), and its repair (RP-05) is in the catalog; the AppliesTo rules decide which findings match.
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
    Whether a catalog entry may be offered to a user (FIX-4 B1). Pure; reads the entry's fields, never its script as code.

    .DESCRIPTION
    Offerable means all of: every text a stranger needs is filled (why it happens, why the fix works, rights, where to run, the script,
    how to verify, how to undo, risk level, restart impact, proven date) and every parameter is described; the risk level is "Low",
    "Medium" or "High" followed by ": " and why; the restart impact is "None: why" or "Restarts <what>: about <how long>; <who
    notices>" (docs/FIX-MODE.md section 3); at least one AppliesTo rule
    names a field (the entry is mapped to a finding); the script has its numbered precheck, backup, change and verify steps in that order;
    and the lab proof has a date for inject, detect, fix, verify and undo. Returns Offerable and the list of what is missing.
    The catalog also MARKS each entry (Offerable, NotOfferableWhy); the matcher needs both the mark and this test.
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

function Get-MspkiFixScriptMatch {
    <#
    .SYNOPSIS
    The offerable catalog entries whose AppliesTo rules match a finding (any one rule is enough). A pass or a "not applicable" never
    matches. An entry is considered only when it is marked Offerable and Test-MspkiFixScriptOfferable agrees (FIX-4 B1): an entry that
    is not offerable is never attached to a finding. Returns the entries; nothing in them is run.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Finding, [AllowEmptyCollection()][object[]]$Catalog = $null)
    if ($null -eq $Catalog) { $Catalog = @(Get-MspkiFixScriptCatalog) }
    if ($script:MspkiFixScriptNever -contains [string]$Finding.Status) { return @() }
    $hits = New-Object System.Collections.ArrayList
    foreach ($e in @($Catalog)) {
        if ($null -eq $e -or $e -isnot [hashtable]) { continue }
        if ($e['Offerable'] -ne $true -or -not (Test-MspkiFixScriptOfferable -Entry $e).Offerable) { continue }
        foreach ($r in @($e.AppliesTo)) {
            if ($r -is [hashtable] -and (Test-MspkiFixScriptRule -Finding $Finding -Rule $r)) { [void]$hits.Add($e); break }
        }
    }
    return @($hits)
}

function Add-MspkiFindingFixScript {
    <#
    .SYNOPSIS
    Adds FixScripts (the ids of the matching catalog entries) to every finding that has a match, for results.json. Returns how many
    findings got one. Runs after the diagnosis (rules may name its topic). A failure never stops a run: it goes to the run log.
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
