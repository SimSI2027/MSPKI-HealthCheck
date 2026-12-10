<#
.SYNOPSIS
Developer-only commit guard (owner decision D70): refuses a commit message whose subject holds a byte-order mark, a zero-width or another
invisible character. Never shipped; the product never references it.

.DESCRIPTION
Called by the local commit-msg hook with the message file git passes to it:
    powershell.exe -NoProfile -File tools/dev/Test-MspkiCommitMessage.ps1 -Path "$1"
The subject is the first line that holds anything but ASCII spaces and tabs (git removes leading blank lines). The file is read as raw
bytes, so a byte-order mark at the start is seen (a normal text read would drop it silently).
Invisible: every character of Unicode category Format (byte-order mark, zero-width space, joiners, bidi marks, soft hyphen), Control,
line and paragraph separators, every space separator except the ASCII space (no-break, thin, ideographic), and the blank fillers that
render as nothing (combining grapheme joiner, Hangul fillers, braille blank, object replacement). Exit 0 = accepted, 1 = refused.
It prints the code point and position only, never the message.
#>
[CmdletBinding()]
param([Parameter(Mandatory = $true)][string]$Path)

$blankFillers = @(0x034F, 0x115F, 0x1160, 0x17B4, 0x17B5, 0x180E, 0x2800, 0x3164, 0xFFA0, 0xFFFC)
if (-not (Test-Path -LiteralPath $Path)) { Write-Output ('commit-guard: message file not found: {0}' -f $Path); exit 1 }
$text = [System.Text.UTF8Encoding]::new($false).GetString([System.IO.File]::ReadAllBytes($Path))
$subject = $null
foreach ($line in ($text -split "`n")) {
    $l = $line.TrimEnd("`r")
    if ($l.Trim(@([char]32, [char]9)).Length -gt 0) { $subject = $l; break }
}
if ($null -eq $subject) { Write-Output 'commit-guard: the message has no subject. Commit refused.'; exit 1 }

$found = New-Object System.Collections.ArrayList
for ($i = 0; $i -lt $subject.Length; $i++) {
    $ch = $subject[$i]
    $code = [int]$ch
    $cat = [System.Globalization.CharUnicodeInfo]::GetUnicodeCategory($ch)
    $invisible = ($cat -eq [System.Globalization.UnicodeCategory]::Format -or $cat -eq [System.Globalization.UnicodeCategory]::Control -or
        $cat -eq [System.Globalization.UnicodeCategory]::LineSeparator -or $cat -eq [System.Globalization.UnicodeCategory]::ParagraphSeparator -or
        ($cat -eq [System.Globalization.UnicodeCategory]::SpaceSeparator -and $code -ne 32) -or $blankFillers -contains $code)
    if ($code -eq 9) { $invisible = $true }
    if ($invisible) {
        $name = $(switch ($code) { 0xFEFF { 'byte-order mark' } 0x200B { 'zero-width space' } 0x200C { 'zero-width non-joiner' } 0x200D { 'zero-width joiner' }
                0x2060 { 'word joiner' } 0x00A0 { 'no-break space' } 0x00AD { 'soft hyphen' } default { [string]$cat } })
        [void]$found.Add(('U+{0:X4} ({1}) at position {2}' -f $code, $name, ($i + 1)))
    }
}
if ($found.Count -gt 0) {
    Write-Output ('commit-guard: the subject holds {0} invisible character(s): {1}. Commit refused: write the subject again in plain text (D70).' -f $found.Count, ($found -join '; '))
    exit 1
}
exit 0
