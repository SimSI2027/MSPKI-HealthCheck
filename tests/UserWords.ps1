# Helpers for tests/Fix3b.PlainWords.Tests.ps1 (owner decision D92): every text a user can read, taken from the files themselves, and the
# internal labels that may not be in it. Dot-sourced by the test; reads files only.

# The internal labels: decision and rule numbers, session names, finding and requirement numbers, the names of project papers.
# (Case-sensitive. The catalog's own entry numbers, RP-nn, and the codes of the quantum findings, PQ-nn, are names a user sees on
# purpose: the backup folder and the finding carry them.)
$script:MspkiInternalLabelPatterns = [ordered]@{
    'decision number'    = '(?i:\bowner\s+decisions?\b)|(?<!\{\d:)\bD[1-9]\d{0,2}\b(?![-:.]\d)|(?i:\bchief of staff\b)'
    'rule number'        = '(?i:\bhard rules?\b)|\b[Rr]ules? \d+\b'
    'project plan'       = '\bROADMAP\b|\bPROGRESS\.md\b|(?i:\bcoverage gap\b)'
    'project paper'      = '(?i:\bplaybook\b)|\b(?:REQUIREMENTS|SCENARIOS|FIX-MODE|GUI-DESIGN|GUI-EXPERIENCE|LAB-BUILD|LAB-FACTS|LAB-SECRETS|NAME-MAP|NAMING|DEMO-WORLD|REF-INVENTORY|KNOWLEDGE-SOURCES|REMEDIATION-PLAYBOOK|MIGRATION-DESIGN|MIGRATION-EVIDENCE|PARITY|RESEARCH|LEDGER)\.(?:md|txt)\b|\b(?:FIX-MODE|REMEDIATION-PLAYBOOK|KNOWLEDGE-SOURCES|DEMO-WORLD|REF-INVENTORY|MIGRATION-DESIGN|MIGRATION-EVIDENCE|LAB-BUILD|LAB-FACTS|LAB-SECRETS|NAME-MAP|GUI-DESIGN|GUI-EXPERIENCE|PQC-DESIGN|PQC-COVERAGE|DATA-MODEL)\b'
    'requirement number' = '\bREQUIREMENTS\b|\b(?:FS|FX|PW|GX|DS|UX|SC|NF|FR)-\d+[a-z]?\b'
    'session name'       = '\b(?:FIX|NIGHT|GUI|PQC|BUILD|CHECK|VERIFY|LAB|LAB-BATCH|FINISH|AUDIT|DAY|WAVE|MIG|RECOVER|DOCS|TRUST-FW|TEST-ROUND|REVIEW-GUI)-\d+[A-Z]?\b|\bAudit \d\b'
    'finding number'     = '(?<!A-)\b[A-Z]{1,2}\d{1,2}[A-Z]?-\d{1,2}\b|\b(?!S-1\b)[A-Z]-\d{1,2}\b(?!-)|\b[Rr]uling\b'
}

$script:MspkiRunbookStepIds = $null

function Get-MspkiInternalLabel {
    # The internal labels in one text: @{ Kind; Label }. Nothing when the text is clean.
    param([AllowEmptyString()][string]$Text)
    foreach ($k in $script:MspkiInternalLabelPatterns.Keys) {
        foreach ($m in [regex]::Matches([string]$Text, $script:MspkiInternalLabelPatterns[$k])) { [pscustomobject]@{ Kind = $k; Label = $m.Value } }
    }
}

function Get-MspkiCodeText {
    # Every string of a script or data file that a user could read: the parsed string values, never a comment. A string that is wholly a
    # .NET number format ("D4") is code, not words. With -Help also the comment-based help (Get-Help shows it).
    param([string]$Path, [switch]$Help)
    $errors = $null; $tokens = $null
    $ast = [System.Management.Automation.Language.Parser]::ParseFile($Path, [ref]$tokens, [ref]$errors)
    $kinds = { param($n) $n -is [System.Management.Automation.Language.StringConstantExpressionAst] -or $n -is [System.Management.Automation.Language.ExpandableStringExpressionAst] }
    foreach ($s in $ast.FindAll($kinds, $true)) {
        if ([string]$s.StringConstantType -eq 'BareWord') { continue }
        if ([string]$s.Value -cmatch '^D\d{1,3}$') { continue }
        [pscustomobject]@{ Line = $s.Extent.StartLineNumber; Where = 'string'; Text = [string]$s.Value }
    }
    if ($Help) {
        foreach ($t in @($tokens | Where-Object { [string]$_.Kind -eq 'Comment' -and $_.Text.StartsWith('<#') })) { [pscustomobject]@{ Line = $t.Extent.StartLineNumber; Where = 'help'; Text = $t.Text } }
    }
}

function Get-MspkiXamlText {
    # Every attribute value and text node of a XAML file (never a comment).
    param([string]$Path)
    $x = New-Object System.Xml.XmlDocument
    $x.PreserveWhitespace = $true
    $x.Load($Path)
    foreach ($n in $x.SelectNodes('//@* | //text()')) {
        $owner = $(if ($n.NodeType -eq 'Attribute') { $n.OwnerElement.LocalName + '.' + $n.LocalName } else { $n.ParentNode.LocalName })
        if ($n.Value.Trim()) { [pscustomobject]@{ Line = 0; Where = $owner; Text = $n.Value } }
    }
}

function Get-MspkiDataText {
    # Every string value of a data object (hashtables, arrays, objects), with its path. Skip names the keys that are not walked.
    param($Data, [string]$At = '', [string[]]$Skip = @())
    if ($null -eq $Data) { return }
    if ($Data -is [string]) { if ($Data) { [pscustomobject]@{ Line = 0; Where = $At; Text = $Data } }; return }
    if ($Data -is [System.Collections.IDictionary]) {
        foreach ($k in @($Data.Keys)) { if ($Skip -notcontains [string]$k) { Get-MspkiDataText -Data $Data[$k] -At ('{0}.{1}' -f $At, $k) -Skip $Skip } }
        return
    }
    if ($Data -is [System.Collections.IEnumerable]) { $i = 0; foreach ($v in $Data) { Get-MspkiDataText -Data $v -At ('{0}[{1}]' -f $At, $i) -Skip $Skip; $i++ }; return }
    if ($Data -is [System.Management.Automation.PSCustomObject]) {
        foreach ($p in $Data.PSObject.Properties) { if ($Skip -notcontains $p.Name) { Get-MspkiDataText -Data $p.Value -At ('{0}.{1}' -f $At, $p.Name) -Skip $Skip } }
    }
}

function Get-MspkiRunbookStepId {
    # The step numbers that src\Knowledge\MigrationRunbook.psd1 defines (read once); nothing when the file is not there.
    if ($null -eq $script:MspkiRunbookStepIds) {
        $f = Join-Path $PSScriptRoot '..\src\Knowledge\MigrationRunbook.psd1'
        $script:MspkiRunbookStepIds = @(if (Test-Path -LiteralPath $f) { [regex]::Matches([System.IO.File]::ReadAllText($f), "\bId\s*=\s*'([A-Z]-\d{2})'") | ForEach-Object { $_.Groups[1].Value } })
    }
    return $script:MspkiRunbookStepIds
}

function Get-MspkiUserWordHit {
    # Every internal label in a list of texts, as "file:line [where] kind: label in <words around it>".
    param([string]$File, [object[]]$Texts)
    foreach ($t in @($Texts)) {
        if ($null -eq $t) { continue }
        foreach ($h in @(Get-MspkiInternalLabel -Text $t.Text)) {
            # The Migration Planner numbers the steps of its runbook (P-01, X-05) and shows those numbers in the plan: in its own files a step
            # that the runbook defines is a user's word. Any other number there is still a hit.
            if ($File -like 'Migration*' -and (Get-MspkiRunbookStepId) -ccontains $h.Label) { continue }
            $at = $t.Text.IndexOf($h.Label, [System.StringComparison]::Ordinal)
            $from = [Math]::Max(0, $at - 50)
            $around = ($t.Text.Substring($from, [Math]::Min(120, $t.Text.Length - $from)) -replace '\s+', ' ')
            '{0}:{1} [{2}] {3}: {4} in "{5}"' -f $File, $t.Line, $t.Where, $h.Kind, $h.Label, $around
        }
    }
}
