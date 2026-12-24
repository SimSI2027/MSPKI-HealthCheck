<#
.SYNOPSIS
Developer-only: builds the testers' release zip of one commit, reproducibly, writes SHA256SUMS, and checks the zip's contents (allowed
files only, the private name guard, the repository's host / address / e-mail scan, the forbidden code patterns, no private key, no
reference to tools\dev). Never shipped; the product never references it.

.DESCRIPTION
The files come from the commit itself (git archive), never from the working tree, so the same commit and version give the same bytes:
entries sorted, every time stamp the commit's time, text with CRLF line ends (core.autocrlf pinned). The zip holds one folder,
MSPKI-HealthCheck\, with only what testers need: the two entry scripts, src\, README.md, docs\TESTING.md, docs\TEST-ROUND-1.md,
docs\USER-GUIDE.md, docs\CHANGELOG.md, the how-to pages, every file README.md or the user guide links to, images and animations included (owner decisions D80 and D86),
tests\fixtures\demo-results.json (the example data of the keyboard check) and LICENSE (MIT; required). It adds one file,
src\BuildInfo.psd1 (Version, Commit, Built: data only, read by the window's Ctrl+K About).

The checks read their patterns from tests\Hygiene.Tests.ps1 (string constants only, nothing is run) so that the zip is held to the same
rules as the repository. The name guard reads the private name map; the build stops if it is missing. Nothing outside -OutFolder is
written; nothing is published (the GitHub Release is made by hand after the owner's go).

.PARAMETER Version
The release version, for example 0.1.0-test1. It must start with the module's ModuleVersion at that commit.

.PARAMETER Commit
The commit to build (default HEAD). It must be a commit on which the working tree has no bearing: the files come from git.

.PARAMETER OutFolder
Where the zip and SHA256SUMS go (default out\release\<Version> in the repository; out\ is git-ignored).

.PARAMETER NameMap
The private real-to-generic name map (never committed). Default C:\ClaudeCode\private\NAME-MAP.txt.

.PARAMETER CheckZip
Only check an existing zip (no build). Used by tests\Release.Tests.ps1 with planted zips.

.EXAMPLE
.\tools\dev\New-MspkiRelease.ps1 -Version 0.1.0-test1
#>
[CmdletBinding()]
param(
    [string]$Version = '',
    [string]$Commit = 'HEAD',
    [string]$OutFolder = '',
    [string]$NameMap = 'C:\ClaudeCode\private\NAME-MAP.txt',
    [string]$CheckZip = ''
)
$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
$top = 'MSPKI-HealthCheck'
# NIGHT-4 (owner decision D80): every document that README.md or the user guide links to ships, so no link in the zip is dead. The
# pages below are the ones they link (and the check further down fails the build when a shipped page links a document that is missing).
$linkedDocs = @('docs/AUDIT-4.md', 'docs/AUDIT-4-VERIFY.md', 'docs/CHECK-3A.md', 'docs/FIX-15.md', 'docs/PROGRESS.md', 'docs/REQUIREMENTS.md', 'docs/ROADMAP.md', 'docs/HOWTO/quantum-readiness.md')
# FIX-3C (owner decision D86): the images and animations those pages show. Nothing else of the site folder ships.
# MIG-GUI: README shows one frame of the "Plan a migration" page (the fictional demo world).
$linkedMedia = @('site/assets/media/discovery.gif', 'docs/img/mig-gui/answer.png')
$allowed = '^' + $top + '/(Invoke-MspkiHealthCheck\.ps1|Start-MspkiHealthCheckGui\.ps1|README\.md|LICENSE(\.(txt|md))?|docs/TESTING\.md|docs/TEST-ROUND-1\.md|docs/USER-GUIDE\.md|docs/CHANGELOG\.md|docs/HOWTO/watch-list\.md|' + ((@($linkedDocs + $linkedMedia) | ForEach-Object { [regex]::Escape($_) }) -join '|') + '|tests/fixtures/demo-results\.json|src/[^\\]+)$'
$required = @('Invoke-MspkiHealthCheck.ps1', 'Start-MspkiHealthCheckGui.ps1', 'README.md', 'docs/TESTING.md', 'docs/TEST-ROUND-1.md', 'docs/USER-GUIDE.md', 'docs/CHANGELOG.md', 'docs/HOWTO/watch-list.md', 'tests/fixtures/demo-results.json', 'src/MspkiHealthCheck.psd1', 'src/MspkiHealthCheck.psm1', 'src/BuildInfo.psd1', 'LICENSE') + $linkedDocs + $linkedMedia

function Get-ReleaseHygieneRule {
    # The repository's own scan patterns, read as string constants from tests\Hygiene.Tests.ps1 (no code is run).
    $ast = [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $repo 'tests\Hygiene.Tests.ps1'), [ref]$null, [ref]$null)
    $r = @{ Forbidden = [ordered]@{} }
    foreach ($a in $ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.AssignmentStatementAst] }, $true)) {
        if ($a.Left -isnot [System.Management.Automation.Language.VariableExpressionAst]) { continue }
        $name = $a.Left.VariablePath.UserPath -replace '^(?i)script:', ''
        $right = $a.Right
        if ($right -is [System.Management.Automation.Language.CommandExpressionAst]) { $right = $right.Expression }
        elseif ($right -is [System.Management.Automation.Language.PipelineAst] -and $right.PipelineElements.Count -eq 1 -and $right.PipelineElements[0] -is [System.Management.Automation.Language.CommandExpressionAst]) { $right = $right.PipelineElements[0].Expression }
        if ($name -in @('hostCi', 'hostLc', 'hostAllowed', 'ipv4', 'ipAllowed', 'email', 'emailAllowed') -and $right -is [System.Management.Automation.Language.StringConstantExpressionAst]) { $r[$name] = $right.Value }
        if ($name -eq 'forbidden') {
            if ($right -is [System.Management.Automation.Language.ConvertExpressionAst]) { $right = $right.Child }
            foreach ($kv in $right.KeyValuePairs) {
                $v = $kv.Item2
                if ($v -is [System.Management.Automation.Language.PipelineAst]) { $v = $v.PipelineElements[0].Expression }
                if ($kv.Item1 -is [System.Management.Automation.Language.StringConstantExpressionAst] -and $v -is [System.Management.Automation.Language.StringConstantExpressionAst]) { $r.Forbidden[$kv.Item1.Value] = $v.Value }
            }
        }
    }
    foreach ($k in @('hostCi', 'hostLc', 'hostAllowed', 'ipv4', 'ipAllowed', 'email', 'emailAllowed')) { if (-not $r[$k]) { throw ('tests\Hygiene.Tests.ps1 no longer defines ${0} as a string; update New-MspkiRelease.ps1' -f $k) } }
    if ($r.Forbidden.Count -lt 10) { throw 'tests\Hygiene.Tests.ps1: the forbidden patterns could not be read; update New-MspkiRelease.ps1' }
    return $r
}

function Get-ReleaseCodeText {
    # The code of a PowerShell file without comments, method calls joined, as tests\Hygiene.Tests.ps1 reads it.
    param([string]$Text)
    $tokens = $null; $errors = $null
    [void][System.Management.Automation.Language.Parser]::ParseInput($Text, [ref]$tokens, [ref]$errors)
    $j = (@($tokens | Where-Object { $_.Kind -ne [System.Management.Automation.Language.TokenKind]::Comment } | ForEach-Object { $_.Text }) -join ' ')
    $j = [regex]::Replace($j, '\s*\.\s*(?=[A-Za-z_])', '.')
    return [regex]::Replace($j, '([A-Za-z0-9_])\s+\(', '$1(')
}

function Test-MspkiReleaseZip {
    # Every check over the zip's contents; returns the problems (empty = clean). Names from the map are never printed, only their shape.
    param([string]$Path, [string]$MapFile)
    $problems = New-Object System.Collections.Generic.List[string]
    if (-not (Test-Path -LiteralPath $MapFile -PathType Leaf)) { $problems.Add('name guard: the name map was not found, so the guard cannot run'); return , $problems }
    $names = @([System.IO.File]::ReadAllLines($MapFile) | Where-Object { $_.Trim() -and -not $_.TrimStart().StartsWith('#') } | ForEach-Object { ($_ -split '=>')[0].Trim().ToLowerInvariant() } | Where-Object { $_ } | Sort-Object -Unique)
    if ($names.Count -eq 0) { $problems.Add('name guard: the name map holds no names'); return , $problems }
    $rule = Get-ReleaseHygieneRule
    $zip = [System.IO.Compression.ZipFile]::OpenRead($Path)
    try {
        $seen = @{}; $docText = @{}
        foreach ($e in $zip.Entries) {
            $p = $e.FullName
            if ($p.EndsWith('/')) { continue }
            $seen[$p] = $true
            if ($p -notmatch $allowed) { $problems.Add(('not allowed in the release: {0}' -f $p)); continue }
            if ($p -match '(?i)\.(pfx|p12|pvk|key|pem|snk)$') { $problems.Add(('a private-key file type: {0}' -f $p)) }
            $ms = New-Object System.IO.MemoryStream
            $s = $e.Open(); try { $s.CopyTo($ms) } finally { $s.Dispose() }
            $bytes = $ms.ToArray()
            $text = (New-Object System.Text.UTF8Encoding($false, $false)).GetString($bytes)
            if ($p -match '\.md$') { $docText[$p] = $text }
            $low = ($p + "`n" + $text).ToLowerInvariant().Replace([string][char]0, '')
            foreach ($n in $names) { if ($low.Contains($n)) { $problems.Add(('name guard: a real name (shape {0}, {1} chars) is in {2}' -f ($n -replace '[a-z]', 'x' -replace '[0-9]', 'n'), $n.Length, $p)) } }
            if ($text -match '-----BEGIN [A-Z ]*PRIVATE KEY-----') { $problems.Add(('a private key in {0}' -f $p)) }
            # FIX-3C (D86): an image is not text; the scans below would read chance matches in its bytes. The name guard above read it.
            if ($p -match '(?i)\.(gif|png|jpe?g|webp)$') { continue }
            # NIGHT-4 (D80): the linked records (progress, roadmap, audits) are the repository's own history and name its developer
            # folder in prose; every other file, all code included, must not.
            $isLinkedRecord = (@($linkedDocs | Where-Object { ($top + '/' + $_) -eq $p }).Count -gt 0)
            if (-not $isLinkedRecord -and $text -match '(?i)tools[\\/]dev\b') { $problems.Add(('a reference to tools\dev in {0}' -f $p)) }
            foreach ($rx in @($rule.hostCi, $rule.hostLc)) { foreach ($m in [regex]::Matches($text, $rx)) { if ($m.Groups[1].Value -notmatch $rule.hostAllowed) { $problems.Add(('a host name that is not reserved in {0}: {1}' -f $p, $m.Groups[1].Value)) } } }
            foreach ($m in [regex]::Matches($text, $rule.ipv4)) { if ($m.Value -notmatch $rule.ipAllowed) { $problems.Add(('an IP address in {0}: {1}' -f $p, $m.Value)) } }
            foreach ($m in [regex]::Matches($text, $rule.email)) { if ($m.Value -notmatch $rule.emailAllowed) { $problems.Add(('an e-mail address in {0}: {1}' -f $p, $m.Value)) } }
            if ($p -match '\.(ps1|psm1|psd1)$') {
                $leaf = Split-Path -Leaf $p
                $code = Get-ReleaseCodeText -Text $text
                foreach ($k in $rule.Forbidden.Keys) {
                    # The same exceptions as tests\Hygiene.Tests.ps1 "uses no forbidden pattern".
                    if ($k -eq 'Base64 decoding' -and $leaf -eq 'BinaryData.ps1') { continue }
                    if ($k -eq 'credentials to mscep_admin' -and $leaf -eq 'NdesProbe.ps1') { continue }
                    if ($k -eq 'certutil' -and $leaf -like 'Diagnosis*.psd1') { continue }
                    if ($k -eq 'certificate loading' -and $leaf -eq 'Certificate.ps1') { continue }
                    # FIX-3: the fix-script catalog is data (shown and copied, never run); only its change patterns are allowed.
                    if ($leaf -like 'FixScripts.*.psd1' -and $k -in @('certutil', 'registry writes', 'service changes', 'AD writes', 'certificate loading')) { continue }
                    # DAY-3 D73: the Migration Planner's runbook is data like the catalog (shown and copied one step at a time, never run). By
                    # full path, never by name; certutil and service changes only (tests\Day3.RunbookData.Tests.ps1, tests\Release.Tests.ps1).
                    if ($p -eq ($top + '/src/Knowledge/MigrationRunbook.psd1') -and $k -in @('certutil', 'service changes')) { continue }
                    $t = $code
                    if ($k -eq 'download' -and $leaf -like 'FixScripts.*.psd1') { $t = $t -replace '(?i)Invoke-WebRequest', '' }
                    if ($k -eq 'certificate loading' -and $leaf -eq 'WebProbes.ps1') { $t = $t -replace '(?i)X509Certificate2\s*\(\s*\$cert\s*\)', '' }
                    if ($k -eq 'Add-Type' -and $leaf -eq 'JsonReader.ps1') { $t = $t -replace '(?i)Add-Type\s+-AssemblyName\s+System\.Web\.Extensions\b', '' }
                    if ($t -match $rule.Forbidden[$k]) { $problems.Add(('forbidden pattern "{0}" in {1}' -f $k, $p)) }
                }
            }
            if ($p -eq ($top + '/src/BuildInfo.psd1')) {
                $b = [System.Management.Automation.Language.Parser]::ParseInput($text, [ref]$null, [ref]$null)
                $ok = $false
                $h = $b.Find({ param($n) $n -is [System.Management.Automation.Language.HashtableAst] }, $true)
                if ($null -ne $h) { $ok = (@($h.KeyValuePairs | Where-Object { $_.Item2.Extent.Text -notmatch "^'[^'$]*'$" }).Count -eq 0) -and ($b.EndBlock.Statements.Count -eq 1) }
                if (-not $ok) { $problems.Add('src/BuildInfo.psd1 is not a hashtable of plain strings') }
            }
        }
        foreach ($r in $required) { if (-not $seen.ContainsKey($top + '/' + $r)) { $problems.Add(('missing from the release: {0}' -f $r)) } }
        # FIX-6 (AUDIT-6A A6A-19): every relative link of a shipped page names a file that ships too. NIGHT-4 (D80): every shipped page,
        # README.md and the how-to pages included. FIX-3C (D86): images and animations too, also when an HTML src or href names them.
        foreach ($d in @($docText.Keys)) {
            foreach ($m in [regex]::Matches($docText[$d], '\]\(([^)#\s]+)|(?i:\b(?:src|href)\s*=\s*"([^"#]+))')) {
                $target = $m.Groups[1].Value + $m.Groups[2].Value
                if ($target -match '^(?i)(https?|mailto):') { continue }
                $full = ($d.Substring(0, $d.LastIndexOf('/') + 1) + $target) -replace '/[^/]+/\.\./', '/'
                if (-not $seen.ContainsKey($full)) { $problems.Add(('{0} links {1}, which is not in the release' -f $d, $target)) }
            }
        }
    }
    finally { $zip.Dispose() }
    return , $problems
}

if ($CheckZip) {
    $pr = Test-MspkiReleaseZip -Path (Resolve-Path -LiteralPath $CheckZip).Path -MapFile $NameMap
    foreach ($x in $pr) { Write-Output ('PROBLEM: ' + $x) }
    if ($pr.Count) { Write-Output ('Release check: {0} problem(s).' -f $pr.Count); exit 1 }
    Write-Output 'Release check: clean.'
    exit 0
}

if ($Version -notmatch '^\d+\.\d+\.\d+(-[0-9A-Za-z.]+)?$') { throw 'Give -Version like 0.1.0-test1.' }
$git = { param([string[]]$A) $o = & git -C $repo @A; if ($LASTEXITCODE -ne 0) { throw ('git {0} failed' -f ($A -join ' ')) }; $o }
$sha = [string](& $git @('rev-parse', '--verify', ($Commit + '^{commit}')))
$sha = $sha.Trim()
$time = [long](& $git @('log', '-1', '--format=%ct', $sha))
$stamp = [DateTimeOffset]::FromUnixTimeSeconds($time)
$manifest = [string]((& $git @('show', ($sha + ':src/MspkiHealthCheck.psd1'))) -join "`n")
$mv = [regex]::Match($manifest, "ModuleVersion\s*=\s*'([^']+)'").Groups[1].Value
if (-not $Version.StartsWith($mv)) { throw ('Version {0} does not start with the module version {1} of that commit.' -f $Version, $mv) }
if (-not $OutFolder) { $OutFolder = Join-Path $repo ('out\release\' + $Version) }
New-Item -ItemType Directory -Force -Path $OutFolder | Out-Null
$name = 'MSPKI-HealthCheck-v{0}.zip' -f $Version
$zipPath = Join-Path $OutFolder $name
$tmp = Join-Path $OutFolder ('archive-' + $sha.Substring(0, 12) + '.zip')
# FIX-6 (AUDIT-6A A6A-19): the testers' page links the user guide and the changelog, so both ship.
# PQC-1 finish: the user guide links the watch-list how-to (DOCS-1), so it ships too.
$paths = @('Invoke-MspkiHealthCheck.ps1', 'Start-MspkiHealthCheckGui.ps1', 'README.md', 'docs/TESTING.md', 'docs/TEST-ROUND-1.md', 'docs/USER-GUIDE.md', 'docs/CHANGELOG.md', 'docs/HOWTO/watch-list.md', 'tests/fixtures/demo-results.json', 'src') + $linkedDocs + $linkedMedia
$tree = @(& $git @('ls-tree', '--name-only', $sha))
foreach ($l in @('LICENSE', 'LICENSE.txt', 'LICENSE.md')) { if ($tree -contains $l) { $paths += $l } }
& git -C $repo -c core.autocrlf=true -c core.eol=crlf archive --format=zip ('--prefix=' + $top + '/') -o $tmp $sha -- @paths
if ($LASTEXITCODE -ne 0) { throw 'git archive failed' }
try {
    $entries = New-Object 'System.Collections.Generic.SortedDictionary[string,byte[]]' ([StringComparer]::Ordinal)
    $src = [System.IO.Compression.ZipFile]::OpenRead($tmp)
    try {
        foreach ($e in $src.Entries) {
            if ($e.FullName.EndsWith('/')) { continue }
            $ms = New-Object System.IO.MemoryStream; $s = $e.Open(); try { $s.CopyTo($ms) } finally { $s.Dispose() }
            $entries[$e.FullName] = $ms.ToArray()
        }
    }
    finally { $src.Dispose() }
    $bi = "# Written by the release script; DATA ONLY (read with Import-PowerShellDataFile by the window's Ctrl+K About).`r`n@{ Version = '{0}'; Commit = '{1}'; Built = '{2}' }`r`n"
    $bi = $bi.Replace('{0}', $Version).Replace('{1}', $sha).Replace('{2}', $stamp.UtcDateTime.ToString('yyyy-MM-dd'))
    $entries[$top + '/src/BuildInfo.psd1'] = (New-Object System.Text.UTF8Encoding($false)).GetBytes($bi)
    if (Test-Path -LiteralPath $zipPath) { Remove-Item -LiteralPath $zipPath -Force }
    $fs = [System.IO.File]::Open($zipPath, [System.IO.FileMode]::CreateNew)
    try {
        $z = New-Object System.IO.Compression.ZipArchive($fs, [System.IO.Compression.ZipArchiveMode]::Create, $true)
        try {
            foreach ($k in $entries.Keys) {
                $en = $z.CreateEntry($k, [System.IO.Compression.CompressionLevel]::Optimal)
                $en.LastWriteTime = New-Object DateTimeOffset($stamp.UtcDateTime.Ticks, [TimeSpan]::Zero)
                $w = $en.Open(); try { $w.Write($entries[$k], 0, $entries[$k].Length) } finally { $w.Dispose() }
            }
        }
        finally { $z.Dispose() }
    }
    finally { $fs.Dispose() }
}
finally { if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp -Force } }

$problems = Test-MspkiReleaseZip -Path $zipPath -MapFile $NameMap
if ($problems.Count) {
    foreach ($x in $problems) { Write-Output ('PROBLEM: ' + $x) }
    Remove-Item -LiteralPath $zipPath -Force
    throw ('The release check found {0} problem(s); no zip was kept.' -f $problems.Count)
}
$hash = (Get-FileHash -LiteralPath $zipPath -Algorithm SHA256).Hash.ToLowerInvariant()
[System.IO.File]::WriteAllText((Join-Path $OutFolder 'SHA256SUMS'), ('{0}  {1}' -f $hash, $name) + "`n", (New-Object System.Text.UTF8Encoding($false)))
[pscustomobject]@{ Zip = $zipPath; Sha256 = $hash; Commit = $sha; Version = $Version; Files = $entries.Count; Built = $stamp.UtcDateTime.ToString('yyyy-MM-dd') }
