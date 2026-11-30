# "Copy fix script" catalog (REQUIREMENTS section 11.1, FS-01 to FS-05; FIX-3 Part D): loads src/Knowledge/FixScripts.*.psd1 and says
# which proven fix scripts apply to a finding. The catalog is DATA, read with Import-PowerShellDataFile only. This file never runs,
# loads, dot-sources or writes a script text: it reads the entries' ids and their AppliesTo rules, and results.json gets the ids of the
# matching entries. The window shows and copies a script; the user reviews it and runs it (hard rule 1: the product changes nothing).

$script:MspkiFixScriptCatalog = $null
$script:MspkiFixScriptFields = @('Id', 'Title', 'ScriptName', 'AppliesTo', 'WhyItHappens', 'WhyTheFixWorks', 'RightsNeeded', 'WhereToRun', 'Parameters',
    'HowToVerify', 'HowToUndo', 'RiskLevel', 'RestartImpact', 'ProvenOn', 'Script')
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
    The catalog entries whose AppliesTo rules match a finding (any one rule is enough). A pass or a "not applicable" never matches.
    Returns the entries; nothing in them is run.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Finding, [AllowEmptyCollection()][object[]]$Catalog = $null)
    if ($null -eq $Catalog) { $Catalog = @(Get-MspkiFixScriptCatalog) }
    if ($script:MspkiFixScriptNever -contains [string]$Finding.Status) { return @() }
    $hits = New-Object System.Collections.ArrayList
    foreach ($e in @($Catalog)) {
        if ($null -eq $e) { continue }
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
