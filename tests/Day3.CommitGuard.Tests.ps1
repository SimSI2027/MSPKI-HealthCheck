# DAY-3 item 3 (owner decision D70): a commit message whose subject holds a byte-order mark, a zero-width or another invisible character
# is rejected (tools\dev\Test-MspkiCommitMessage.ps1, called by the local commit-msg hook). Three pushed commits already carry a byte-order
# mark in their subject; pushed history is not rewritten, so the history check allows exactly those three by full hash.
# Red before the guard existed, then green.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    $script:Guard = Join-Path $script:RepoRoot 'tools\dev\Test-MspkiCommitMessage.ps1'
    $script:Dir = Join-Path ([System.IO.Path]::GetTempPath()) ('mspki-guard-' + [guid]::NewGuid().ToString('N'))
    [void](New-Item -ItemType Directory -Path $script:Dir)
    $script:Check = {
        # Writes the message bytes exactly as given (no BOM added) and runs the guard in its own process, as the hook does.
        param([string]$Text, [switch]$WithBom)
        $f = Join-Path $script:Dir ([guid]::NewGuid().ToString('N') + '.txt')
        $bytes = [System.Text.UTF8Encoding]::new($false).GetBytes($Text)
        if ($WithBom) { $bytes = [byte[]](@(0xEF, 0xBB, 0xBF) + $bytes) }
        [System.IO.File]::WriteAllBytes($f, $bytes)
        $out = & powershell.exe -NoProfile -File $script:Guard -Path $f
        [pscustomobject]@{ Exit = $LASTEXITCODE; Output = (@($out) -join "`n") }
    }
}

AfterAll { Remove-Item -LiteralPath $script:Dir -Recurse -Force -ErrorAction SilentlyContinue }

Describe 'The commit guard (D70)' {
    It 'exists as a developer tool' {
        Test-Path -LiteralPath $script:Guard | Should -BeTrue
    }
    It 'accepts a plain subject, and visible non-ASCII letters and signs' {
        (& $script:Check "DAY-3 item 3: commit guard`n`nBody text.`n").Exit | Should -Be 0
        (& $script:Check ("Caf{0} r{1}sum{1}: A {2} B {3} C`n" -f [char]0xE9, [char]0xE9, [char]0x00B7, [char]0x2014)).Exit | Should -Be 0
    }
    It 'rejects a byte-order mark before the subject' {
        $r = & $script:Check "NIGHT-2 item 3: decisions`n" -WithBom
        $r.Exit | Should -Be 1
        $r.Output | Should -Match 'U\+FEFF'
    }
    It 'rejects a zero-width space, joiner and non-joiner and a word joiner in the subject' {
        foreach ($c in 0x200B, 0x200C, 0x200D, 0x2060) {
            $r = & $script:Check ("Fix{0} item`n" -f [char]$c)
            $r.Exit | Should -Be 1 -Because ('U+{0:X4}' -f $c)
            $r.Output | Should -Match ('U\+{0:X4}' -f $c)
        }
    }
    It 'rejects other invisible characters: bidi marks, soft hyphen, no-break and other spaces, fillers, control characters' {
        foreach ($c in 0x200E, 0x202E, 0x00AD, 0x00A0, 0x2009, 0x3000, 0x3164, 0x115F, 0x2800, 0x034F, 0x0007, 0xFFFC) {
            (& $script:Check ("Item {0}one`n" -f [char]$c)).Exit | Should -Be 1 -Because ('U+{0:X4}' -f $c)
        }
    }
    It 'rejects a BOM in the middle of the subject, a subject of invisible characters only, and a message with no subject' {
        (& $script:Check ("Item{0} one`n" -f [char]0xFEFF)).Exit | Should -Be 1
        (& $script:Check ("{0}`n`nBody.`n" -f [char]0x200B)).Exit | Should -Be 1
        (& $script:Check "`n`n").Exit | Should -Be 1
    }
    It 'takes the first line with text as the subject, as git does after removing leading blank lines' {
        (& $script:Check "`n`nSubject after blank lines`n").Exit | Should -Be 0
    }
    It 'judges the subject only: an invisible character in the body is not its business' {
        (& $script:Check ("Clean subject`n`nBody with a no-break{0}space.`n" -f [char]0x00A0)).Exit | Should -Be 0
    }
    It 'never prints the message itself, only the code point and position' {
        $r = & $script:Check ("Secretword{0}`n" -f [char]0x200B)
        $r.Output | Should -Not -Match 'Secretword'
        $r.Output | Should -Match 'position 11'
    }
}

Describe 'History: no new commit subject with an invisible character (D70)' {
    It 'only the three pushed commits from before the guard carry one' -Skip:(-not (Get-Command git -ErrorAction SilentlyContinue)) {
        # Pushed before D70 and never rewritten (D70): their subjects start with a byte-order mark.
        $allowed = @('1a1d9d821a', '4a7b6c4fb9', '48a1c9bcd4')
        $psi = New-Object System.Diagnostics.ProcessStartInfo('git', 'log --all --format=%H%x09%s')
        $psi.RedirectStandardOutput = $true; $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true
        $psi.StandardOutputEncoding = [System.Text.UTF8Encoding]::new($false); $psi.WorkingDirectory = $script:RepoRoot
        $pr = [System.Diagnostics.Process]::Start($psi); $out = $pr.StandardOutput.ReadToEnd(); $pr.WaitForExit()
        $bad = foreach ($l in ($out -split "`n")) {
            $parts = $l -split "`t", 2
            if ($parts.Count -lt 2) { continue }
            $hit = $false
            foreach ($ch in $parts[1].ToCharArray()) {
                $cat = [System.Globalization.CharUnicodeInfo]::GetUnicodeCategory($ch)
                if ($cat -in @('Format', 'Control', 'LineSeparator', 'ParagraphSeparator') -or ($cat -eq 'SpaceSeparator' -and [int]$ch -ne 32)) { $hit = $true }
            }
            if ($hit -and $allowed -notcontains $parts[0].Substring(0, 10)) { $parts[0] }
        }
        @($bad) | Should -BeNullOrEmpty
    }
}
