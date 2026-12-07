# "Copy fix script", the part a person reads (GUI-2; REQUIREMENTS FS-01, FS-02, FS-06; docs/GUI-DESIGN.md section 12). Pure: from a
# finding and the catalog (src/Knowledge/FixScripts.*.psd1) it builds what the window and report.html show: why the fault happens, why
# the fix works, risk and restart impact, rights, where to run, the values (filled from the finding only when the catalog names an exact
# source for them), the script text, how to verify and undo, the lab proof, and the texts that are copied or saved.
# A script text is DATA here: it is put into strings that are shown, copied or written to a file under the run folder. Nothing in this
# file, and nothing that calls it, runs, loads, dot-sources or compiles a script text (hard rule 1; tests/Fix3.FixScripts.Tests.ps1).

$script:MspkiFixCoverage = $null
# What security software may report (AUDIT-6B A6B-17): said on the fix-script screen, in the report and in the copied text.
$script:MspkiFixScriptSecurityNote = 'This script changes a PKI server with in-box Windows tools (services, the registry, the directory and the like). Endpoint protection and other security software on such a server may report or stop changes like these. Tell your security team before you run it, so that it is not stopped between the change and the verify step.'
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
    A value as one PowerShell literal for a command line that is shown and copied: in single quotes, with every character that ends
    a single-quoted string doubled. Windows PowerShell ends such a string at the apostrophe AND at the typographic quotes U+2018 to
    U+201B, so all five are doubled (AUDIT-6A A6A-01: a name from Active Directory with one typographic quote would otherwise break
    the line, and a crafted name would run as extra statements in an elevated window). The in-box escaper does exactly this.
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][string]$Value)
    return "'" + [System.Management.Automation.Language.CodeGeneration]::EscapeSingleQuotedStringContent([string]$Value) + "'"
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

function Get-MspkiFixRetiredPhrase {
    <#
    .SYNOPSIS
    What a removal script's user confirms as retired, in words (owner decision D25): the CA itself, or only an earlier installation of a
    CA that runs today. The words come from the cause registry (field Retired; {0} is the CA's name). Without a name: "the CA".
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param([AllowEmptyString()][string]$Cause = '', [AllowEmptyString()][string]$Name = '')
    $pattern = ''
    $def = $(if ($Cause) { Get-MspkiFixCause -Id $Cause } else { $null })
    if ($null -ne $def -and $def.ContainsKey('Retired')) { $pattern = ([string]$def['Retired']).Trim() }
    if (-not $pattern.Contains('{0}')) { $pattern = '{0}' }
    $n = $Name.Trim(); if (-not $n) { $n = 'the CA' }
    return $pattern.Replace('{0}', $n)
}

function Get-MspkiFixScriptView {
    <#
    .SYNOPSIS
    The fix scripts that are offered on a finding, each as everything the screen and the report show (docs/GUI-DESIGN.md section 12.3).
    Only what the gate lets through (Get-MspkiFixScriptMatch: an Offerable entry whose cause this run confirmed); an empty array when
    there is none. Each view states the cause it repairs and the run's evidence for it before anything else (owner decision D23).

    .PARAMETER Finding
    A finding of a run (live, or from a results file).

    .PARAMETER Catalog
    The catalog entries to use instead of the product's own (tests use this).

    .PARAMETER SavedReport
    The finding comes from a results file opened from disk, not from a check run live in this window on this computer: nothing is
    offered, whatever the file says it confirmed (owner decision D28, FIX-7 V1-01).
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Finding, [AllowEmptyCollection()][object[]]$Catalog = $null, [switch]$SavedReport)
    if ($SavedReport) { return @() }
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
    # The causes this run confirmed, with the evidence sentence of each (the gate already required the entry's cause to be among them).
    $confirmed = @{}
    foreach ($c in @(Get-MspkiFindingConfirmedCause -Finding $f)) { $confirmed[[string]$c.Cause] = [string]$c.Evidence }
    $isNote = ([string]$f.Status -eq 'Information')
    foreach ($e in $entries) {
        # --- the cause this script repairs, and what this run observed (stated first, everywhere) ---
        $causeId = [string]$e['Repairs']
        $causeDef = Get-MspkiFixCause -Id $causeId
        if ($null -eq $causeDef -or -not $confirmed.ContainsKey($causeId)) { continue }
        $statement = ([string]$causeDef['Statement']).Trim()
        $causeEvidence = ([string]$confirmed[$causeId]).Trim()
        # A removal script (owner decision D25): the user confirms in words, by typing the CA's name, before anything is copied or saved.
        $isRemoval = ([string]$e['Class'] -ceq 'Removal')
        $confirmName = ''
        if ($isRemoval) {
            $ca = $f.PSObject.Properties['RelatedCA']
            if ($null -ne $ca) { $confirmName = ([string]$ca.Value).Trim() }
            if (-not $confirmName -or $confirmName -match '[\r\n]') { continue }
        }
        # What exactly the user confirms as retired: the CA, or only an earlier installation of a CA that runs today (cause data).
        $retiredWhat = $(if ($isRemoval) { Get-MspkiFixRetiredPhrase -Cause $causeId -Name $confirmName } else { '' })
        $retiredKind = $(if ($isRemoval) { Get-MspkiFixRetiredPhrase -Cause $causeId -Name '' } else { '' })
        $removalRisk = ''
        if ($isRemoval) {
            $removalRisk = ([string]$causeDef['RemovalRisk']).Trim()
            if (-not $removalRisk) { $removalRisk = 'This script removes directory data of {0}. Removing data of a CA that is still in use breaks it for every client. Copy and Save stay off until you confirm in words.' }
            $removalRisk = $removalRisk.Replace('{0}', $confirmName)
        }
        # An optional change: the catalog says so, or the finding is a note (nothing is failing).
        $optional = ([bool]$e['Optional'] -or $isNote)
        $optionalText = $(if ($optional) { 'Optional: this finding is a note and nothing is failing. Decide whether you want the change.' } else { '' })
        # --- values ---
        $params = New-Object System.Collections.ArrayList
        $left = New-Object System.Collections.ArrayList
        $cmdArgs = New-Object System.Collections.ArrayList
        foreach ($p in @($e['Parameters'])) {
            if ($p -isnot [hashtable]) { continue }
            $name = [string]$p['Name']
            $kind = 'Fill'; $shown = '<REPLACE-ME:{0}>' -f $name
            $kindText = 'You must fill this'
            $value = Get-MspkiFixScriptFill -Finding $f -Rule $p['FillFrom']
            if ($null -ne $value) { $kind = 'Finding'; $kindText = 'From this finding'; $shown = ConvertTo-MspkiFixScriptLiteral -Value $value }
            elseif ([bool]$p['Decide'] -and [regex]::IsMatch([string]$e['Script'], ('(?i)\[switch\]\s*\$' + [regex]::Escape($name) + '\b'))) {
                # FIX-8 (VERIFY-1 V1-12): a switch the user must decide (the script refuses without it while the condition it confirms
                # cannot be read). Written -Name:<REPLACE-ME:...> so the line does not run until the user writes $true or $false.
                $kind = 'Decide'; $kindText = 'You must decide'; $shown = '<REPLACE-ME:$true or $false>'
            }
            elseif (-not [bool]$p['Required']) {
                # Not on the command line: the script's own default applies. A value without a default is said in words, never shown
                # as an empty string (AUDIT-6A A6A-23): a switch is off, another optional value is not set.
                $kind = 'Default'; $kindText = 'Script default'
                if ([string]$p['Default']) { $shown = [string]$p['Default'] }
                elseif ([regex]::IsMatch([string]$e['Script'], ('(?i)\[switch\]\s*\$' + [regex]::Escape($name) + '\b'))) { $kindText = 'Optional switch'; $shown = 'Off unless you add -{0}' -f $name }
                else { $kindText = 'Optional value'; $shown = 'Not set unless you add -{0}' -f $name }
            }
            if ($kind -eq 'Fill' -or $kind -eq 'Decide') { [void]$left.Add($name) }
            if ($kind -eq 'Decide') { [void]$cmdArgs.Add(('-{0}:{1}' -f $name, $shown)) }
            elseif ($kind -ne 'Default') { [void]$cmdArgs.Add(('-{0} {1}' -f $name, $shown)) }
            [void]$params.Add([pscustomobject][ordered]@{
                    Name = $name; Kind = $kind; Shown = $shown; Description = [string]$p['Description']; Required = [bool]$p['Required']
                    KindText = $kindText
                    Tone = $(switch ($kind) { 'Finding' { 'Good' } 'Default' { 'Neutral' } default { 'Warn' } })
                    Say = ('{0}: {1}. {2}. {3}' -f $name, $shown, $kindText, [string]$p['Description'])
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
        # What the hurried reader sees (AUDIT-6B A6B-15). No pill is green: a change to a production PKI is never "safe", so a Low
        # rating is shown in the neutral tone. A removal script is shown as High whatever the catalog rates it: the tool cannot take
        # a removal back.
        $riskPill = '{0} risk' -f $riskLevel
        $riskTone = $(switch ($riskLevel) { 'Low' { 'Neutral' } 'Medium' { 'Warn' } default { 'Bad' } })
        if ($isRemoval) {
            $riskWhy = ('A removal cannot be taken back by the tool: to undo it, the removed data is published again by hand from the backup the script writes. Rated in the lab as {0}. {1}' -f $riskLevel, $riskWhy).Trim()
            $riskLevel = 'High'; $riskPill = 'Removal: High risk'; $riskTone = 'Bad'
        }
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
        # GUI-7 W-04 (VERIFY-1 V1-27): the name of the development session that ran the proof is not shown to a user (the catalog keeps it).
        if ($proof -is [hashtable]) { $proofLine = 'Injected {0}, detected {1}, fixed {2}, verified {3}, undone {4}.' -f $proof['Injected'], $proof['Detected'], $proof['Fixed'], $proof['Verified'], $proof['Undone'] }
        $hostText = ''
        $hv = Get-MspkiFixScriptFill -Finding $f -Rule $e['HostFrom']
        if ($null -ne $hv) { $hostText = [string]$hv }
        # --- the texts that are copied or saved: a comment header, then the script as the catalog holds it (never rewritten) ---
        $body = ([string]$e['Script']) -replace "`r?`n", $nl
        $head = New-Object System.Collections.ArrayList
        [void]$head.Add('# MSPKI Health Check: fix script, copied for you to review and run yourself (never run by the tool).')
        [void]$head.Add(('# Finding: {0} [{1}] {2}' -f $id, [string]$f.Status, ($short -replace '[\r\n]+', ' ')))
        [void]$head.Add(('# Repairs this cause: {0}' -f ($statement -replace '[\r\n]+', ' ')))
        [void]$head.Add(('# Confirmed by this run: {0}' -f ($causeEvidence -replace '[\r\n]+', ' ')))
        if ($optional) { [void]$head.Add(('# {0}' -f $optionalText)) }
        if ($isRemoval) { [void]$head.Add(('# REMOVAL SCRIPT. The window released this text only after the name of the CA was typed to confirm that {0} is retired. If that is not so, do not run it.' -f $retiredWhat)) }
        [void]$head.Add(('# Catalog entry: {0} "{1}", proven in a lab on {2}.' -f [string]$e['Id'], [string]$e['Title'], [string]$e['ProvenOn']))
        [void]$head.Add(('# Risk: {0}. Restart impact: {1}' -f ([string]$e['RiskLevel'] -replace '[\r\n]+', ' ').Trim().TrimEnd('.'), ($restart -replace '[\r\n]+', ' ')))
        [void]$head.Add(('# Security software: {0}' -f $script:MspkiFixScriptSecurityNote))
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
                Cause = $causeId; CauseStatement = $statement; CauseEvidence = $causeEvidence
                RepairsLine = ('Repairs: {0}' -f $statement); ConfirmedLine = ('Confirmed by this run: {0}' -f $causeEvidence)
                Class = [string]$e['Class']; IsRemoval = $isRemoval; ConfirmName = $confirmName
                RetiredWhat = $retiredWhat; RetiredKind = $retiredKind
                ConfirmHeading = $(if ($isRemoval) { 'Removal script: confirm that {0} is retired' -f $retiredKind } else { '' })
                ConfirmPrompt = $(if ($isRemoval) { 'Type the name of the CA to confirm that {0} is retired: {1}' -f $retiredWhat, $confirmName } else { '' })
                ConfirmWhy = $removalRisk
                Optional = $optional; OptionalText = $optionalText
                WhatIsWrong = $message; WhyItHappens = [string]$e['WhyItHappens']; WhyTheFixWorks = [string]$e['WhyTheFixWorks']; Safety = [string]$e['Safety']
                RiskLevel = $riskLevel; RiskWhy = $riskWhy; RiskPill = $riskPill; RiskTone = $riskTone
                SecurityNote = $script:MspkiFixScriptSecurityNote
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
    What a finding offers for its repair (docs/GUI-DESIGN.md section 12.1; docs/FIX-MODE.md section 12.7). State:
    One or Several (fix scripts for causes this run confirmed, in Views; with Several nothing is chosen for the user);
    UnderRevision (a proven script for this problem is being revised: use the guided steps);
    NotConfirmed (a script exists for one cause of this problem, but this run did not confirm that cause);
    Guided (guided steps only, with why there is no script); NothingToRepair (with why);
    None (a passing finding, a note without an offer, or a finding without a diagnosis: nothing is shown).
    A withdrawn entry is never mentioned. Heading, Text and Why are the card's words.
    With -SavedReport (owner decision D28, FIX-7 V1-01: results opened from a file, not a check run live in this window on this
    computer) nothing is offered, whatever the file says it confirmed; where a script could have been offered (an offerable entry is
    about this finding, or the file names a confirmed cause) the state is SavedReport, one plain line that says why and what to do.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Finding, [AllowEmptyCollection()][object[]]$Catalog = $null, [switch]$SavedReport)
    $r = [ordered]@{ State = 'None'; Count = 0; Heading = ''; Text = ''; Why = ''; Views = @(); HasCard = $false; HasScript = $false }
    $f = $Finding
    if ([string]$f.Status -in @('Pass', 'NotApplicable')) { return [pscustomobject]$r }
    if ($null -eq $Catalog) { try { $Catalog = @(Get-MspkiFixScriptCatalog) } catch { $Catalog = @() } }
    $views = @(Get-MspkiFixScriptView -Finding $f -Catalog $Catalog -SavedReport:$SavedReport)
    if ($views.Count -gt 0) {
        $r.Views = $views; $r.Count = $views.Count; $r.HasCard = $true; $r.HasScript = $true
        if ($views.Count -eq 1) { $r.State = 'One'; $r.Heading = 'Fix script for a confirmed cause' }
        else { $r.State = 'Several'; $r.Heading = '{0} fix scripts, each for a cause this run confirmed' -f $views.Count; $r.Text = 'Choose by the cause each one repairs. Nothing is chosen for you.' }
        return [pscustomobject]$r
    }
    # A note (Information) without an offer gets no repair card: a normal state is not a repair to do (A6A-07).
    if ([string]$f.Status -eq 'Information') { return [pscustomobject]$r }
    $none = 'No fix script is offered for this finding.'
    # The entries that are about this finding (never an offer): under revision first, then "the cause was not confirmed".
    $related = @()
    try { $related = @(Get-MspkiFixScriptRelated -Finding $f -Catalog $Catalog) } catch { $related = @() }
    if ($SavedReport) {
        $claims = @(Get-MspkiFindingConfirmedCause -Finding $f).Count
        if ($claims -gt 0 -or @($related | Where-Object { [string]$_['State'] -ceq 'Offerable' }).Count -gt 0) {
            $r.State = 'SavedReport'; $r.HasCard = $true
            $r.Heading = 'No fix script in a report opened from a file.'
            $r.Why = 'Fix scripts are offered only for causes confirmed by a check run in this window on this computer.'
            $r.Text = 'Run the check now to see what can be fixed.'
            return [pscustomobject]$r
        }
    }
    if (@($related | Where-Object { [string]$_['State'] -ceq 'UnderRevision' }).Count -gt 0) {
        $r.State = 'UnderRevision'; $r.Heading = $none; $r.Why = 'A proven script for this problem is being revised.'; $r.Text = 'Use the guided steps below.'; $r.HasCard = $true
        return [pscustomobject]$r
    }
    $open = @($related | Where-Object { [string]$_['State'] -ceq 'Offerable' -and $null -ne (Get-MspkiFixCause -Id ([string]$_['Repairs'])) })
    if ($open.Count -gt 0) {
        $statements = @($open | ForEach-Object { ([string](Get-MspkiFixCause -Id ([string]$_['Repairs']))['Statement']).Trim().TrimEnd('.') } | Select-Object -Unique)
        $r.State = 'NotConfirmed'; $r.Heading = $none; $r.HasCard = $true
        $r.Why = $(if ($statements.Count -eq 1) { 'A script exists for one cause of this problem ({0}), but this run did not confirm that cause.' -f $statements[0] }
            else { 'Scripts exist for {0} causes of this problem ({1}), but this run did not confirm any of them.' -f $statements.Count, ($statements -join '; ') })
        $r.Text = 'Follow the guided steps below to find the cause.'
        return [pscustomobject]$r
    }
    $topic = ''
    if ($null -ne $f.PSObject.Properties['Diagnosis'] -and $null -ne $f.Diagnosis -and $null -ne $f.Diagnosis.PSObject.Properties['Topic']) { $topic = [string]$f.Diagnosis.Topic }
    if (-not $topic) { return [pscustomobject]$r }
    $c = Get-MspkiFixCoverage -Topic $topic
    if ($null -eq $c) { return [pscustomobject]$r }
    switch ([string]$c['Coverage']) {
        'NothingToRepair' { $r.State = 'NothingToRepair'; $r.Heading = 'Nothing to repair.'; $r.Why = [string]$c['Why'] }
        'Guided' { $r.State = 'Guided'; $r.Heading = $none; $r.Why = [string]$c['Why']; $r.Text = 'Follow the guided steps below.' }
        'NothingYet' { $r.State = 'Guided'; $r.Heading = $none; $r.Why = 'A safe script is possible, but none has been proven in a lab yet.'; $r.Text = 'Follow the guided steps below.' }
        default {
            # The coverage table names a script for this topic, but no entry is about what this finding says: guided steps.
            $r.State = 'Guided'; $r.Heading = $none; $r.Text = 'Follow the guided steps below.'
            $r.Why = 'No script fits what this finding says.'
        }
    }
    $r.HasCard = $true
    return [pscustomobject]$r
}