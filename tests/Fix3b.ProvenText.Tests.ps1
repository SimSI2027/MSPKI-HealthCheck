# FIX-3B, owner decision D89 (the text-only rule): every Offerable fix script is still the script that was proven live. Its proof record names
# the commit of the proven text (Commit) and the hash of the proven (ProvenHash) and of the current text (TextHash). The current text may
# differ from the proven text only in comments and in the literal text of message statements; anything else needs a new live cycle.
# After a text-only change: run this file, and put the hash it names into TextHash. Never change Commit or ProvenHash without a live cycle.

BeforeDiscovery {
    $script:HasGit = [bool](Get-Command git -ErrorAction SilentlyContinue)
}

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    . (Join-Path $PSScriptRoot 'ScriptTokens.ps1')
    $script:Files = @(Get-ChildItem -LiteralPath (Join-Path $script:RepoRoot 'src\Knowledge') -Filter 'FixScripts.*.psd1' -File)
    $script:Entries = @(foreach ($f in $script:Files) { foreach ($e in @((Import-PowerShellDataFile -LiteralPath $f.FullName).Entries)) { [pscustomobject]@{ Id = [string]$e.Id; File = $f.Name; State = [string]$e.State; Script = [string]$e.Script; Proof = $e.Proof } } })
    # The entries the rule is about: every Offerable one, and any other whose record already names its proven text.
    $script:Ruled = @($script:Entries | Where-Object { $_.State -ceq 'Offerable' -or $_.Proof.ContainsKey('Commit') })
    $script:Base = "param([string]`$Name = 'x')`n# a comment`nfunction Get-It { Write-Output 'value' }`n`$v = Get-It`nif (`$v) { Write-Output 'Result: fixed'; Set-Thing -Name `$Name }`nWrite-Output ('Done {0}' -f `$v)`n"
}

Describe 'The comparison itself' {
    It 'allows <What>' -ForEach @(
        @{ What = 'the same text'; From = ''; To = '' }
        @{ What = 'a changed comment'; From = '# a comment'; To = '# another comment' }
        @{ What = 'an added comment line and block'; From = '# a comment'; To = "# a comment`n# one more`n<# and a block #>" }
        @{ What = 'a removed comment'; From = "# a comment`n"; To = '' }
        @{ What = 'a comment at the end of a line'; From = '$v = Get-It'; To = '$v = Get-It   # read it' }
        @{ What = 'the changed literal text of a message'; From = "'Result: fixed'"; To = "'Result: fixed and checked'" }
        @{ What = 'an added Write-Warning with a literal text'; From = '$v = Get-It'; To = "Write-Warning 'Run it only there.'`n`$v = Get-It" }
        @{ What = 'an added Write-Host and Write-Output as statements of their own'; From = '$v = Get-It'; To = "Write-Host 'a'; Write-Output 'b'`n`$v = Get-It" }
    ) {
        $now = $script:Base; if ($From) { $now = $now.Replace($From, $To); $now | Should -Not -BeExactly $script:Base }
        Compare-MspkiProvenScript -Proven $script:Base -Current $now | Should -BeExactly ''
    }
    It 'refuses <What>' -ForEach @(
        @{ What = 'another command'; From = 'Set-Thing'; To = 'Remove-Thing' }
        @{ What = 'another default value'; From = "'x'"; To = "'y'" }
        @{ What = 'an added statement'; From = '$v = Get-It'; To = "`$v = Get-It`nSet-Thing" }
        @{ What = 'a statement put into a comment'; From = '$v = Get-It'; To = '# $v = Get-It' }
        @{ What = 'the value a function writes'; From = "Write-Output 'value'"; To = "Write-Output 'other'" }
        @{ What = 'a message added inside a function'; From = "Write-Output 'value'"; To = "Write-Output 'note'; Write-Output 'value'" }
        @{ What = 'a message with a computed text'; From = '$v = Get-It'; To = "Write-Warning (`"x`" + (Set-Thing))`n`$v = Get-It" }
        @{ What = 'a message with an expanding text'; From = '$v = Get-It'; To = "Write-Warning `"`$(Set-Thing)`"`n`$v = Get-It" }
        @{ What = 'the format of a computed message'; From = "'Done {0}'"; To = "'Finished {0}'" }
        @{ What = 'a message that goes into a pipeline'; From = '$v = Get-It'; To = "Write-Output 'x' | Set-Thing`n`$v = Get-It" }
        @{ What = 'a message whose output is kept'; From = '$v = Get-It'; To = "`$v = Get-It`n`$w = if (`$v) { Write-Output 'x' }" }
        @{ What = 'a message that writes to a file'; From = '$v = Get-It'; To = "Write-Output 'x' > c:\f.txt`n`$v = Get-It" }
        @{ What = 'a removed message'; From = "Write-Output 'Result: fixed'; "; To = '' }
        @{ What = 'a #requires line'; From = '# a comment'; To = '#Requires -RunAsAdministrator' }
        @{ What = 'two statements joined on one line'; From = "`$v = Get-It`nif"; To = '$v = Get-It if' }
    ) {
        $now = $script:Base.Replace($From, $To); $now | Should -Not -BeExactly $script:Base
        Compare-MspkiProvenScript -Proven $script:Base -Current $now | Should -Not -BeExactly ''
    }
    # REL-2D (CHECK-3C C3C-08): three changes that only look like text and alter what a script does.
    It 'refuses <What>' -ForEach @(
        @{ What = 'a message before param(...): the parameters stop working'; Proven = ''; Now = "Write-Host 'Read this first.'`n{0}" }
        @{ What = 'a message between a command and the $? test after it'; Proven = "Set-Thing`nif (-not `$?) { exit 1 }`n"; Now = "Set-Thing`nWrite-Host 'done'`nif (-not `$?) { exit 1 }`n" }
        @{ What = 'the same with a comment and a second message between'; Proven = "Set-Thing`n`$ok = `$?`n"; Now = "Set-Thing`nWrite-Host 'a'`n# note`nWrite-Warning 'b'`n`$ok = `$?`n" }
        @{ What = 'a message at the end of the block before the $? test'; Proven = "if (`$v) { Set-Thing }`nif (`$?) { exit 0 }`n"; Now = "if (`$v) { Set-Thing; Write-Host 'x' }`nif (`$?) { exit 0 }`n" }
        @{ What = 'a message in a loop that asks $?'; Proven = "while (-not `$?) { Set-Thing }`n"; Now = "while (-not `$?) { Set-Thing; Write-Host 'x' }`n" }
        @{ What = 'a changed Write-Output value inside a hashtable argument'; Proven = "Set-Thing @{{ A = if (`$v) {{ Write-Output 'one' }} }}`n" -f 0; Now = "Set-Thing @{{ A = if (`$v) {{ Write-Output 'two' }} }}`n" -f 0 }
    ) {
        $was = $(if ($Proven) { $Proven } else { $script:Base }); $now = $(if ($Proven) { $Now } else { $Now.Replace('{0}', $script:Base) })
        Compare-MspkiProvenScript -Proven $was -Current $now | Should -Not -BeExactly ''
        Compare-MspkiProvenScript -Proven $now -Current $now | Should -BeExactly '' -Because 'a text equals itself'
    }
    It 'still allows a message where nothing asks $?' {
        Compare-MspkiProvenScript -Proven "Set-Thing`n`$v = 1`nif (`$?) { exit 0 }`n" -Current "Set-Thing`nWrite-Host 'x'`n`$v = 1`nif (`$?) { exit 0 }`n" | Should -BeExactly ''
    }
    It 'gives one hash for a text, whatever its line ends' {
        Get-MspkiScriptTextHash -Text "a`r`nb`r`n" | Should -BeExactly (Get-MspkiScriptTextHash -Text "a`nb")
        Get-MspkiScriptTextHash -Text 'a' | Should -Match '^[0-9a-f]{64}$'
        Get-MspkiScriptTextHash -Text 'a' | Should -Not -Be (Get-MspkiScriptTextHash -Text 'A')
    }
}

Describe 'D89: every Offerable entry is still the script that was proven' {
    It 'names the commit of its proven text and both hashes in its proof record' {
        @($script:Ruled | Where-Object { $_.State -ceq 'Offerable' }).Count | Should -Be 27
        $bad = @(foreach ($e in $script:Ruled) {
                if ([string]$e.Proof['Commit'] -notmatch '^[0-9a-f]{40}$') { '{0}: no Commit' -f $e.Id }
                foreach ($k in 'ProvenHash', 'TextHash') { if ([string]$e.Proof[$k] -notmatch '^[0-9a-f]{64}$') { '{0}: no {1}' -f $e.Id, $k } }
            })
        $bad | Should -BeNullOrEmpty -Because ($bad -join '; ')
    }
    It 'holds the text its record names (TextHash)' {
        $bad = @(foreach ($e in $script:Ruled) { $h = Get-MspkiScriptTextHash -Text $e.Script; if ($h -cne [string]$e.Proof['TextHash']) { '{0}: the text has the hash {1}' -f $e.Id, $h } })
        $bad | Should -BeNullOrEmpty -Because ($bad -join '; ')
    }
    It 'differs from its proven text only in comments and literal messages (the proven text is read from its commit)' -Skip:(-not $script:HasGit) {
        $old = [Console]::OutputEncoding; $cache = @{}; $checked = 0
        Push-Location -LiteralPath $script:RepoRoot
        try {
            [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false)
            $bad = @(foreach ($e in $script:Ruled) {
                    $commit = [string]$e.Proof['Commit']; $key = '{0}|{1}' -f $commit, $e.File
                    if (-not $cache.ContainsKey($key)) {
                        $cache[$key] = @{}
                        $text = (@(& git show ('{0}:src/Knowledge/{1}' -f $commit, $e.File) 2>$null) -join "`n")
                        if ($text) {
                            $p = Join-Path $TestDrive 'proven.psd1'
                            [System.IO.File]::WriteAllText($p, $text, (New-Object System.Text.UTF8Encoding($false)))
                            foreach ($x in @((Import-PowerShellDataFile -LiteralPath $p).Entries)) { $cache[$key][[string]$x.Id] = [string]$x.Script }
                        }
                    }
                    $proven = [string]$cache[$key][$e.Id]
                    if (-not $proven) { '{0}: no text at commit {1}' -f $e.Id, $commit; continue }
                    if ((Get-MspkiScriptTextHash -Text $proven) -cne [string]$e.Proof['ProvenHash']) { '{0}: the text at commit {1} does not have the ProvenHash' -f $e.Id, $commit; continue }
                    $d = Compare-MspkiProvenScript -Proven $proven -Current $e.Script
                    if ($d) { '{0}: {1}' -f $e.Id, $d }
                    $checked++
                })
        }
        finally { [Console]::OutputEncoding = $old; Pop-Location }
        $bad | Should -BeNullOrEmpty -Because ($bad -join '; ')
        $checked | Should -Be $script:Ruled.Count
        $checked | Should -BeGreaterOrEqual 27
    }
    It 'every commit named is part of the history of this branch' -Skip:(-not $script:HasGit) {
        Push-Location -LiteralPath $script:RepoRoot
        try { $bad = @(foreach ($c in @($script:Ruled | ForEach-Object { [string]$_.Proof['Commit'] } | Select-Object -Unique)) { & git merge-base --is-ancestor $c HEAD 2>$null; if (-not $c -or $LASTEXITCODE -ne 0) { 'commit "{0}"' -f $c } }) } finally { Pop-Location }
        $bad | Should -BeNullOrEmpty -Because ($bad -join ', ')
    }
}

Describe 'C3B-18 and D91: RP-37''s record names the cycle that proved its text' {
    BeforeAll { $script:Rp37 = @($script:Entries | Where-Object { $_.Id -ceq 'RP-37' })[0] }
    It 'names the cycle of 2026-12-10, every step of it, and the commit of the text that ran' {
        [string]$script:Rp37.Proof.Session | Should -BeExactly 'NIGHT-3'
        foreach ($k in 'Injected', 'Detected', 'Fixed', 'Verified', 'Undone') { [string]$script:Rp37.Proof[$k] | Should -BeExactly '2026-12-10' -Because $k }
        [string]$script:Rp37.Proof['Commit'] | Should -Match '^a59cb03'
        [string]$script:Rp37.Proof.UndoHow | Should -Match 'hash-equal'
    }
    It 'is held to the text-only rule like an Offerable entry' { @($script:Ruled | ForEach-Object { $_.Id }) | Should -Contain 'RP-37' }
    It 'says in the header of a copied script the day of that cycle' {
        $file = Join-Path $script:RepoRoot 'src\Knowledge\FixScripts.Directory.psd1'
        [string]@((Import-PowerShellDataFile -LiteralPath $file).Entries | Where-Object { $_.Id -eq 'RP-37' })[0].ProvenOn | Should -BeExactly '2026-12-10'
    }
    It 'keeps its state: only an owner decision changes it' { $script:Rp37.State | Should -BeExactly 'UnderRevision' }
}
