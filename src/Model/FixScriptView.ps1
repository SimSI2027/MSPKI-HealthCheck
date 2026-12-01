# "Copy fix script", the part a person reads (GUI-2; REQUIREMENTS FS-01, FS-02, FS-06; docs/GUI-DESIGN.md section 12). Pure: from a
# finding and the catalog (src/Knowledge/FixScripts.*.psd1) it builds what the window and report.html show: why the fault happens, why
# the fix works, risk and restart impact, rights, where to run, the values (filled from the finding only when the catalog names an exact
# source for them), the script text, how to verify and undo, the lab proof, and the texts that are copied or saved.
# A script text is DATA here: it is put into strings that are shown, copied or written to a file under the run folder. Nothing in this
# file, and nothing that calls it, runs, loads, dot-sources or compiles a script text (hard rule 1; tests/Fix3.FixScripts.Tests.ps1).

$script:MspkiFixCoverage = $null
$script:MspkiFixScriptHonest = 'A proof in a lab is not a guarantee for your environment. Read the script, and try it where a mistake is cheap, before you run it in production. This tool never runs it.'

function Get-MspkiFixCoverage {
    <#
    .SYNOPSIS
    What a user gets for a diagnosis topic when no proven script fits (src/Knowledge/FixCoverage.psd1, the table of docs/FIX-MODE.md
    section 11 as data): { Coverage = Offerable | Guided | NothingYet | NothingToRepair; Why; When }, or $null for an unknown topic.

    .PARAMETER Topic
    The diagnosis topic of a finding.

    .PARAMETER Path
    A data file to read instead of the product's own (tests use this).
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][string]$Topic = '', [string]$Path = '')
    if ($Path -or $null -eq $script:MspkiFixCoverage) {
        $file = $(if ($Path) { $Path } else { Join-Path $script:MspkiKnowledgeRoot 'FixCoverage.psd1' })
        $data = @{}
        try { $data = (Import-PowerShellDataFile -LiteralPath $file).Topics } catch { $data = @{} }
        if ($Path) { if ($Topic -and $data.ContainsKey($Topic)) { return $data[$Topic] }; return $null }
        $script:MspkiFixCoverage = $data
    }
    if ($Topic -and $script:MspkiFixCoverage.ContainsKey($Topic)) { return $script:MspkiFixCoverage[$Topic] }
    return $null
}

function ConvertTo-MspkiFixScriptLiteral {
    <#
    .SYNOPSIS
    A value as one PowerShell literal for a command line that is shown and copied: in single quotes, with a quote inside doubled.
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][string]$Value)
    return "'" + ([string]$Value).Replace("'", "''") + "'"
}

function Get-MspkiFixScriptFill {
    <#
    .SYNOPSIS
    The value a finding states for certain, by a catalog rule { Field; Pattern; UrlDecode }: the named field of the finding (Target,
    Endpoint, RelatedCA or Message) must match the pattern, and the pattern's first group is the value. No match, an empty value or a
    value with a line break gives $null: nothing is ever guessed. Pure.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Finding, [AllowNull()]$Rule)
    if ($Rule -isnot [hashtable]) { return $null }
    $field = [string]$Rule['Field']
    if ($field -notin @('Target', 'Endpoint', 'RelatedCA', 'Message')) { return $null }
    $pattern = [string]$Rule['Pattern']
    if (-not $pattern) { return $null }
    $prop = $Finding.PSObject.Properties[$field]
    if ($null -eq $prop -or $null -eq $prop.Value) { return $null }
    $text = [string]$prop.Value
    if (-not $text) { return $null }
    $m = $null
    try { $m = [regex]::Match($text, $pattern) } catch { return $null }
    if (-not $m.Success -or $m.Groups.Count -lt 2) { return $null }
    $v = [string]$m.Groups[1].Value
    if ($Rule.ContainsKey('UrlDecode') -and $Rule['UrlDecode']) { try { $v = [System.Uri]::UnescapeDataString($v) } catch { return $null } }
    $v = $v.Trim()
    if (-not $v -or $v -match '[\r\n]') { return $null }
    return $v
}

function Get-MspkiFixScriptView {
    <#
    .SYNOPSIS
    The proven fix scripts that fit a finding, each as everything the screen and the report show (docs/GUI-DESIGN.md section 12.3).
    Only offerable entries whose rule fits the finding (Get-MspkiFixScriptMatch); an empty array when there is none.

    .PARAMETER Finding
    A finding of a run (live, or from a results file).

    .PARAMETER Catalog
    The catalog entries to use instead of the product's own (tests use this).
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Finding, [AllowEmptyCollection()][object[]]$Catalog = $null)
    $f = $Finding
    if ($null -eq $Catalog) { try { $Catalog = @(Get-MspkiFixScriptCatalog) } catch { return @() } }
    $entries = @()
    try { $entries = @(Get-MspkiFixScriptMatch -Finding $f -Catalog $Catalog) } catch { $entries = @() }
    $inv = [System.Globalization.CultureInfo]::InvariantCulture
    $nl = "`r`n"
    $id = [string]$f.Id
    $message = ([string]$f.Message).Trim()
    $short = $message; if ($short.Length -gt 200) { $short = $short.Substring(0, 197).TrimEnd() + '...' }
    $out = New-Object System.Collections.ArrayList
    foreach ($e in $entries) {
        # --- values ---
        $params = New-Object System.Collections.ArrayList
        $left = New-Object System.Collections.ArrayList
        $cmdArgs = New-Object System.Collections.ArrayList
        foreach ($p in @($e['Parameters'])) {
            if ($p -isnot [hashtable]) { continue }
            $name = [string]$p['Name']
            $kind = 'Fill'; $shown = '<REPLACE-ME:{0}>' -f $name
            $value = Get-MspkiFixScriptFill -Finding $f -Rule $p['FillFrom']
            if ($null -ne $value) { $kind = 'Finding'; $shown = ConvertTo-MspkiFixScriptLiteral -Value $value }
            elseif (-not [bool]$p['Required']) { $kind = 'Default'; $shown = $(if ([string]$p['Default']) { [string]$p['Default'] } else { "''" }) }
            if ($kind -eq 'Fill') { [void]$left.Add($name) }
            if ($kind -ne 'Default') { [void]$cmdArgs.Add(('-{0} {1}' -f $name, $shown)) }
            [void]$params.Add([pscustomobject][ordered]@{
                    Name = $name; Kind = $kind; Shown = $shown; Description = [string]$p['Description']; Required = [bool]$p['Required']
                    KindText = $(switch ($kind) { 'Finding' { 'From this finding' } 'Default' { 'Script default' } default { 'You must fill this' } })
                    Tone = $(switch ($kind) { 'Finding' { 'Good' } 'Default' { 'Neutral' } default { 'Warn' } })
                    Say = ('{0}: {1}. {2}. {3}' -f $name, $shown, $(switch ($kind) { 'Finding' { 'From this finding' } 'Default' { 'Script default' } default { 'You must fill this' } }), [string]$p['Description'])
                })
        }
        $scriptName = [string]$e['ScriptName']
        $command = ('.\{0} {1}' -f $scriptName, ($cmdArgs -join ' ')).TrimEnd()
        $leftText = $(if ($left.Count -eq 0) { 'Nothing to fill: every value comes from this finding or has a default in the script.' }
            else { '{0} value{1} left to fill: {2}.' -f $left.Count, $(if ($left.Count -eq 1) { '' } else { 's' }), ($left -join ', ') })
        # --- risk and restart impact (the catalog's forms: "Low: why", "None: why" or "Restarts <what>: about <how long>; <who notices>") ---
        $risk = [regex]::Match([string]$e['RiskLevel'], '^(Low|Medium|High):\s*(.*)$', [System.Text.RegularExpressions.RegexOptions]::Singleline)
        $riskLevel = $(if ($risk.Success) { $risk.Groups[1].Value } else { 'High' })
        $riskWhy = $(if ($risk.Success) { $risk.Groups[2].Value.Trim() } else { [string]$e['RiskLevel'] })
        # (Shown as a sentence of its own beside the pill, so it begins with a capital letter; the words are the catalog's.)
        if ($riskWhy.Length -gt 0) { $riskWhy = $riskWhy.Substring(0, 1).ToUpperInvariant() + $riskWhy.Substring(1) }
        $restart = [string]$e['RestartImpact']
        $rm = [regex]::Match($restart, '^((?:Restarts|Recycles) [^:]+):\s*(.*)$', [System.Text.RegularExpressions.RegexOptions]::Singleline)
        $restartKind = $(if ($rm.Success) { 'Restart' } else { 'None' })
        $restartWhy = $(if ($rm.Success) { $rm.Groups[2].Value.Trim() } else { ($restart -replace '^None:\s*', '').Trim() })
        if ($restartWhy.Length -gt 0) { $restartWhy = $restartWhy.Substring(0, 1).ToUpperInvariant() + $restartWhy.Substring(1) }
        # --- lab proof ---
        $proof = $e['Proof']
        $provenDate = [string]([regex]::Match([string]$e['ProvenOn'], '^\d{4}-\d{2}-\d{2}').Value)
        $provenText = 'Proven in a lab'
        $d = [datetime]::MinValue
        if ($provenDate -and [datetime]::TryParseExact($provenDate, 'yyyy-MM-dd', $inv, [System.Globalization.DateTimeStyles]::None, [ref]$d)) { $provenText = 'Proven in a lab on {0}' -f $d.ToString('d MMM yyyy', $inv) }
        $proofLine = ''
        if ($proof -is [hashtable]) { $proofLine = 'Injected {0}, detected {1}, fixed {2}, verified {3}, undone {4} (session {5}).' -f $proof['Injected'], $proof['Detected'], $proof['Fixed'], $proof['Verified'], $proof['Undone'], $proof['Session'] }
        $hostText = ''
        $hv = Get-MspkiFixScriptFill -Finding $f -Rule $e['HostFrom']
        if ($null -ne $hv) { $hostText = [string]$hv }
        # --- the texts that are copied or saved: a comment header, then the script as the catalog holds it (never rewritten) ---
        $body = ([string]$e['Script']) -replace "`r?`n", $nl
        $head = New-Object System.Collections.ArrayList
        [void]$head.Add('# MSPKI Health Check: fix script, copied for you to review and run yourself (never run by the tool).')
        [void]$head.Add(('# Finding: {0} [{1}] {2}' -f $id, [string]$f.Status, ($short -replace '[\r\n]+', ' ')))
        [void]$head.Add(('# Catalog entry: {0} "{1}", proven in a lab on {2}.' -f [string]$e['Id'], [string]$e['Title'], [string]$e['ProvenOn']))
        [void]$head.Add(('# Risk: {0}. Restart impact: {1}' -f ([string]$e['RiskLevel'] -replace '[\r\n]+', ' '), ($restart -replace '[\r\n]+', ' ')))
        [void]$head.Add(('# Rights needed: {0}' -f ([string]$e['RightsNeeded'] -replace '[\r\n]+', ' ')))
        [void]$head.Add(('# Where to run it: {0}{1}' -f ([string]$e['WhereToRun'] -replace '[\r\n]+', ' '), $(if ($hostText) { ' In this finding: {0}.' -f $hostText } else { '' })))
        [void]$head.Add(('# Save this text as {0} and run it like this:' -f $scriptName))
        [void]$head.Add(('#   {0}' -f $command))
        if ($left.Count -gt 0) { [void]$head.Add(('# {0} Replace every <REPLACE-ME:...> before you run it.' -f $leftText)) }
        else { [void]$head.Add(('# {0}' -f $leftText)) }
        [void]$head.Add('# Review the script before you run it. A proof in a lab is not a guarantee for your environment.')
        [void]$head.Add('')
        $copyScript = ($head -join $nl) + $nl + $body
        $first = 'the fix "{0}" (catalog entry {1}) for finding {2}:' -f [string]$e['Title'], [string]$e['Id'], $id
        $safeId = (($id -replace '[^A-Za-z0-9._-]+', '-').Trim('-')); if (-not $safeId) { $safeId = 'finding' }
        $base = [System.IO.Path]::GetFileNameWithoutExtension(($scriptName -replace '[^A-Za-z0-9._-]+', '-'))
        if (-not $base) { $base = 'Fix-' + ([string]$e['Id'] -replace '[^A-Za-z0-9-]', '') }
        [void]$out.Add([pscustomobject][ordered]@{
                Id = [string]$e['Id']; Title = [string]$e['Title']; ScriptName = $scriptName; FindingId = $id
                WhatIsWrong = $message; WhyItHappens = [string]$e['WhyItHappens']; WhyTheFixWorks = [string]$e['WhyTheFixWorks']; Safety = [string]$e['Safety']
                RiskLevel = $riskLevel; RiskWhy = $riskWhy; RiskPill = ('{0} risk' -f $riskLevel); RiskTone = $(switch ($riskLevel) { 'Low' { 'Good' } 'Medium' { 'Warn' } default { 'Bad' } })
                RestartKind = $restartKind; RestartWhy = $restartWhy; RestartPill = $(if ($rm.Success) { $rm.Groups[1].Value } else { 'No restart' }); RestartTone = $(if ($rm.Success) { 'Warn' } else { 'Neutral' })
                RightsNeeded = [string]$e['RightsNeeded']; WhereToRun = [string]$e['WhereToRun']; HostInFinding = $hostText
                Parameters = $params.ToArray(); LeftToFill = $left.Count; LeftNames = [string[]]$left.ToArray(); LeftText = $leftText; LeftTone = $(if ($left.Count -eq 0) { 'Good' } else { 'Warn' })
                Command = $command; Script = $body; ScriptLines = @($body -split "`r`n").Count
                HowToVerify = [string]$e['HowToVerify']; HowToUndo = [string]$e['HowToUndo']
                ProvenOn = $provenDate; ProvenText = $provenText; ProofLine = $proofLine; Honest = $script:MspkiFixScriptHonest
                CopyScript = $copyScript
                CopyVerify = ('How to verify {0}{1}{2}' -f $first, $nl, [string]$e['HowToVerify'])
                CopyUndo = ('How to undo {0}{1}{2}' -f $first, $nl, [string]$e['HowToUndo'])
                FileName = ('{0}-{1}.ps1' -f $base, $safeId)
            })
    }
    return $out.ToArray()
}

function Get-MspkiFixScriptState {
    <#
    .SYNOPSIS
    What a finding offers for its repair (docs/GUI-DESIGN.md section 12.1): State One or Several (proven scripts, in Views), Guided
    (guided steps only, with why there is no script), NothingToRepair (with why), or None (a passing finding, or one without a
    diagnosis: nothing is shown). Heading, Text and Why are the card's words.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Finding, [AllowEmptyCollection()][object[]]$Catalog = $null)
    $r = [ordered]@{ State = 'None'; Count = 0; Heading = ''; Text = ''; Why = ''; Views = @(); HasCard = $false; HasScript = $false }
    $f = $Finding
    if ([string]$f.Status -in @('Pass', 'NotApplicable')) { return [pscustomobject]$r }
    $views = @(Get-MspkiFixScriptView -Finding $f -Catalog $Catalog)
    if ($views.Count -gt 0) {
        $r.Views = $views; $r.Count = $views.Count; $r.HasCard = $true; $r.HasScript = $true
        if ($views.Count -eq 1) { $r.State = 'One'; $r.Heading = 'Proven fix script' }
        else { $r.State = 'Several'; $r.Heading = '{0} proven fix scripts' -f $views.Count; $r.Text = 'Each repairs a different cause: confirm the cause first (the causes are below).' }
        return [pscustomobject]$r
    }
    $topic = ''
    if ($null -ne $f.PSObject.Properties['Diagnosis'] -and $null -ne $f.Diagnosis -and $null -ne $f.Diagnosis.PSObject.Properties['Topic']) { $topic = [string]$f.Diagnosis.Topic }
    if (-not $topic) { return [pscustomobject]$r }
    $c = Get-MspkiFixCoverage -Topic $topic
    if ($null -eq $c) { return [pscustomobject]$r }
    switch ([string]$c['Coverage']) {
        'NothingToRepair' { $r.State = 'NothingToRepair'; $r.Heading = 'Nothing to repair.'; $r.Why = [string]$c['Why'] }
        'Guided' { $r.State = 'Guided'; $r.Heading = 'No proven fix script for this finding.'; $r.Why = [string]$c['Why']; $r.Text = 'Follow the guided steps below.' }
        'NothingYet' { $r.State = 'Guided'; $r.Heading = 'No proven fix script for this finding.'; $r.Why = 'A safe script is possible, but none has been proven in a lab yet.'; $r.Text = 'Follow the guided steps below.' }
        'Offerable' {
            # The topic has a proven script, but not for what this finding says (another cause, or another shape of it).
            $when = [string]$c['When']
            $r.State = 'Guided'; $r.Heading = 'No proven fix script for this finding.'; $r.Text = 'Follow the guided steps below.'
            $r.Why = $(if ($when) { 'A proven script exists for another case of this problem ({0}{1}).' -f $when.Substring(0, 1).ToLowerInvariant(), $when.Substring(1).TrimEnd('.') } else { 'The proven script for this kind of problem does not fit what this finding says.' })
        }
        default { return [pscustomobject]$r }
    }
    $r.HasCard = $true
    return [pscustomobject]$r
}
