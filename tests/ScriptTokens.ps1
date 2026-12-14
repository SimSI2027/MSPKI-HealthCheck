# Helpers for tests/Fix3b.ProvenText.Tests.ps1 (owner decision D89): when is a catalog script still the script that was proven live? Only when
# it differs from its proven text in nothing but comments and the literal text of message statements, added or changed. Dot-sourced by the
# tests; reads texts, runs nothing.

function Get-MspkiScriptTextHash {
    # SHA-256 of a script text, with line ends as LF and no blank end, so that the same text has one hash on every computer. Lower-case hex.
    param([AllowEmptyString()][string]$Text)
    $sha = [System.Security.Cryptography.SHA256]::Create()
    try { return (($sha.ComputeHash([System.Text.Encoding]::UTF8.GetBytes(($Text -replace "`r`n", "`n").TrimEnd())) | ForEach-Object { $_.ToString('x2') }) -join '') } finally { $sha.Dispose() }
}

function Get-MspkiScriptMessage {
    # The message statements of a parsed script: Write-Host, Write-Warning or Write-Output with one or more plain quoted strings and
    # nothing else, standing alone as a statement (no pipeline, no redirection, not the value of something). Write-Output inside a function or
    # a script block is NOT a message: what it writes can be the value that the rest of the script uses. Nor is any of them a message where the
    # script asks $? next, or inside a loop whose condition asks $?: the test would then judge the message (REL-2D, C3C-08).
    param([Parameter(Mandatory = $true)]$Ast)
    $asks = { param($n) $n -is [System.Management.Automation.Language.VariableExpressionAst] -and [string]$n.VariablePath -eq '?' }
    $found = New-Object System.Collections.ArrayList
    $isCommand = { param($n) $n -is [System.Management.Automation.Language.CommandAst] }
    foreach ($c in $Ast.FindAll($isCommand, $true)) {
        $name = [string]$c.GetCommandName()
        if ($name -notin @('Write-Host', 'Write-Warning', 'Write-Output') -or $c.CommandElements.Count -lt 2 -or $c.Redirections.Count -gt 0 -or [string]$c.InvocationOperator -ne 'Unknown') { continue }
        $args1 = @($c.CommandElements | Select-Object -Skip 1)
        if (@($args1 | Where-Object { $_ -isnot [System.Management.Automation.Language.StringConstantExpressionAst] -or [string]$_.StringConstantType -eq 'BareWord' }).Count -gt 0) { continue }
        $pipe = $c.Parent
        if ($pipe -isnot [System.Management.Automation.Language.PipelineAst] -or $pipe.PipelineElements.Count -ne 1) { continue }
        if ($pipe.Parent -isnot [System.Management.Automation.Language.StatementBlockAst] -and $pipe.Parent -isnot [System.Management.Automation.Language.NamedBlockAst]) { continue }
        $up = $pipe.Parent; $used = $false
        while ($null -ne $up) {
            # Inside a function or a script block, or inside a statement whose output is taken ($x = if (...) { ... }, $( ... ), @( ... )).
            if ($name -eq 'Write-Output' -and ($up -is [System.Management.Automation.Language.FunctionDefinitionAst] -or $up -is [System.Management.Automation.Language.ScriptBlockExpressionAst])) { $used = $true; break }
            if ($up -is [System.Management.Automation.Language.AssignmentStatementAst] -or $up -is [System.Management.Automation.Language.SubExpressionAst] -or $up -is [System.Management.Automation.Language.ArrayExpressionAst] -or $up -is [System.Management.Automation.Language.HashtableAst]) { $used = $true; break }
            if ($up -is [System.Management.Automation.Language.LoopStatementAst] -and $null -ne $up.Condition -and $null -ne $up.Condition.Find($asks, $true)) { $used = $true; break }
            $up = $up.Parent
        }
        if (-not $used) { [void]$found.Add($pipe) }
    }
    # The statement that runs next in the text (messages do not count): when it asks $?, the message before it is code.
    $starts = @{}; foreach ($m in $found) { $starts[[int]$m.Extent.StartOffset] = $true }
    $next = @($Ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.PipelineBaseAst] }, $true) | Where-Object { -not $starts.ContainsKey([int]$_.Extent.StartOffset) } | Sort-Object { $_.Extent.StartOffset })
    foreach ($m in $found) {
        $after = $null; foreach ($s in $next) { if ($s.Extent.StartOffset -ge $m.Extent.EndOffset) { $after = $s; break } }
        if ($null -eq $after -or $null -eq $after.Find($asks, $true)) { $m }
    }
}

function Get-MspkiScriptCode {
    # The code of a script text as a list of tokens, without comments and message statements: { Tokens; Messages; Errors }. Line ends and
    # semicolons count as one separator each (a comment line must not look like a change). A "#requires" line is code, not a comment.
    param([AllowEmptyString()][string]$Text)
    $tokens = $null; $errors = $null
    $ast = [System.Management.Automation.Language.Parser]::ParseInput(($Text -replace "`r`n", "`n"), [ref]$tokens, [ref]$errors)
    $messages = @(Get-MspkiScriptMessage -Ast $ast)
    $spans = @($messages | ForEach-Object { , @($_.Extent.StartOffset, $_.Extent.EndOffset) })
    $out = New-Object System.Collections.ArrayList
    # A message before param(...) leaves every token in place, but the script has no parameters any more (REL-2D, C3C-08).
    [void]$out.Add(('Parameters {0}' -f @($ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.ParamBlockAst] }, $true)).Count))
    $sep = [string][char]10
    foreach ($t in $tokens) {
        $kind = [string]$t.Kind
        if ($kind -eq 'EndOfInput') { continue }
        if ($kind -eq 'Comment') { if ($t.Text -match '(?i)^#requires\b') { [void]$out.Add('Requires ' + $t.Text) }; continue }
        $inside = $false
        foreach ($s in $spans) { if ($t.Extent.StartOffset -ge $s[0] -and $t.Extent.EndOffset -le $s[1]) { $inside = $true; break } }
        if ($inside) { continue }
        if ($kind -in @('NewLine', 'Semi')) {
            # One separator for any run of them; none right after an opening bracket or at the start.
            if ($out.Count -eq 1 -or $out[$out.Count - 1] -ceq $sep -or $out[$out.Count - 1] -match '^(LCurly|LParen|AtCurly|AtParen|DollarParen) ') { continue }
            [void]$out.Add($sep); continue
        }
        if ($kind -in @('RCurly', 'RParen') -and $out.Count -gt 0 -and $out[$out.Count - 1] -ceq $sep) { $out.RemoveAt($out.Count - 1) }
        [void]$out.Add($kind + ' ' + $t.Text)
    }
    while ($out.Count -gt 0 -and $out[$out.Count - 1] -ceq $sep) { $out.RemoveAt($out.Count - 1) }
    return [pscustomobject]@{ Tokens = [string[]]$out.ToArray(); Messages = $messages.Count; Errors = @($errors).Count }
}

function Compare-MspkiProvenScript {
    # '' when the current text differs from the proven text only as D89 allows; otherwise one sentence naming the first other difference.
    param([AllowEmptyString()][string]$Proven, [AllowEmptyString()][string]$Current)
    $a = Get-MspkiScriptCode -Text $Proven; $b = Get-MspkiScriptCode -Text $Current
    if ($a.Errors -gt 0 -or $b.Errors -gt 0) { return 'one of the two texts does not parse' }
    $n = [Math]::Min($a.Tokens.Count, $b.Tokens.Count)
    for ($i = 0; $i -lt $n; $i++) { if ($a.Tokens[$i] -cne $b.Tokens[$i]) { return ('token {0} differs: proven "{1}", now "{2}"' -f $i, $a.Tokens[$i].Trim(), $b.Tokens[$i].Trim()) } }
    if ($a.Tokens.Count -ne $b.Tokens.Count) { return ('the code has {0} tokens, the proven text has {1}' -f $b.Tokens.Count, $a.Tokens.Count) }
    if ($b.Messages -lt $a.Messages) { return ('{0} message statement(s) of the proven text are gone' -f ($a.Messages - $b.Messages)) }
    return ''
}
