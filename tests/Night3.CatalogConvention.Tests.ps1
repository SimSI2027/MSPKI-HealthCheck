# NIGHT-3 Part 1 (owner decisions F11-2 and D45): every revised catalog script follows the exit-code convention and carries the shared parts
# of tests/CatalogBlocks.ps1 word for word. 0 = fixed or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the backup
# or the printed undo line). No script ends with an error block: no "throw", every "exit" is the result block's. A script that restarts
# Certificate Services waits for the CA to answer (D45). Static checks on the script text (AST); the behaviour of the shared parts is tested
# in tests/Night3.CatalogHelpers.Tests.ps1, and each script's behaviour in the lab (docs/NIGHT-3.md).

BeforeDiscovery {
    # The entries revised in NIGHT-3 (grows entry by entry). Restart: the entry restarts Certificate Services.
    $script:Revised = @(
        @{ Id = 'RP-42'; Restart = $false }
        @{ Id = 'RP-04'; Restart = $false }
        @{ Id = 'RP-38'; Restart = $false }
        @{ Id = 'RP-39'; Restart = $false }
        @{ Id = 'RP-40'; Restart = $false }
        @{ Id = 'RP-12'; Restart = $false }
        @{ Id = 'RP-35'; Restart = $false }
        @{ Id = 'RP-11'; Restart = $false }
        @{ Id = 'RP-22'; Restart = $false }
        @{ Id = 'RP-13'; Restart = $false }
        @{ Id = 'RP-09'; Restart = $true }
        @{ Id = 'RP-08'; Restart = $true }
        @{ Id = 'RP-36'; Restart = $true }
        @{ Id = 'RP-26'; Restart = $true }
        @{ Id = 'RP-07'; Restart = $true }
        @{ Id = 'RP-18'; Restart = $false }
        @{ Id = 'RP-10'; Restart = $false }
        @{ Id = 'RP-21'; Restart = $false }
        @{ Id = 'RP-17'; Restart = $false }
        @{ Id = 'RP-02'; Restart = $false }
        @{ Id = 'RP-05'; Restart = $true }
        @{ Id = 'RP-06'; Restart = $true }
        @{ Id = 'RP-14'; Restart = $false }
        @{ Id = 'RP-23'; Restart = $false }
        @{ Id = 'RP-25'; Restart = $false }
        @{ Id = 'RP-29'; Restart = $false }
        @{ Id = 'RP-30'; Restart = $false }
        @{ Id = 'RP-31'; Restart = $false }
        @{ Id = 'RP-32'; Restart = $false }
        @{ Id = 'RP-41'; Restart = $false }
        @{ Id = 'RP-43'; Restart = $false }
        @{ Id = 'RP-44'; Restart = $false }
        @{ Id = 'RP-45'; Restart = $false }
        @{ Id = 'RP-37'; Restart = $false }
        @{ Id = 'RP-20'; Restart = $false }   # NIGHT-4 item 1
        @{ Id = 'RP-16'; Restart = $false }   # FIX-4 of 2026-12-14 (F3B-8, owner decision D104)
        @{ Id = 'RP-34'; Restart = $false }   # the same session (F3B-9)
    )
}

BeforeAll {
    . (Join-Path $PSScriptRoot 'CatalogBlocks.ps1')
    $script:Entries = @{}
    foreach ($f in Get-ChildItem (Join-Path (Split-Path -Parent $PSScriptRoot) 'src\Knowledge') -Filter 'FixScripts.*.psd1') { foreach ($e in @((Import-PowerShellDataFile $f.FullName).Entries)) { $script:Entries[[string]$e.Id] = $e } }
    $script:Norm = { param([string]$t) $t.Replace("`r`n", "`n").Trim() }
    $script:Ast = { param([string]$Id) $e = $null; $a = [System.Management.Automation.Language.Parser]::ParseInput([string]$script:Entries[$Id].Script, [ref]$null, [ref]$e); @($e).Count | Should -Be 0; $a }
    # The Exit-Result calls of a script: code (the first argument as written) and the text of the second, with their offsets.
    $script:Calls = {
        param($Ast)
        @($Ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.CommandAst] -and $n.GetCommandName() -eq 'Exit-Result' }, $true) | ForEach-Object {
            $el = @($_.CommandElements)
            [pscustomobject]@{ Code = $(if ($el.Count -gt 1) { $el[1].Extent.Text } else { '' }); Text = $(if ($el.Count -gt 2) { $el[2].Extent.Text } else { '' }); Offset = $_.Extent.StartOffset }
        })
    }
}

Describe 'NIGHT-3: the revised scripts follow the exit-code convention' {
    It '<Id>: carries the result block word for word and the "Exit code:" header line' -ForEach $script:Revised {
        $s = & $script:Norm ([string]$script:Entries[$Id].Script)
        $s.Contains((& $script:Norm $script:CatalogResultBlock)) | Should -BeTrue
        $s | Should -Match ('(?m)^' + [regex]::Escape($script:CatalogExitHeader))
    }
    It '<Id>: no throw statement, and no exit outside the result block' -ForEach $script:Revised {
        $a = & $script:Ast $Id
        @($a.FindAll({ param($n) $n -is [System.Management.Automation.Language.ThrowStatementAst] }, $true)).Count | Should -Be 0
        $exits = @($a.FindAll({ param($n) $n -is [System.Management.Automation.Language.ExitStatementAst] }, $true))
        foreach ($x in $exits) {
            $p = $x.Parent; $inside = $false
            while ($null -ne $p) { if (($p -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $p.Name -eq 'Exit-Result') -or $p -is [System.Management.Automation.Language.TrapStatementAst]) { $inside = $true; break }; $p = $p.Parent }
            $inside | Should -BeTrue -Because $x.Extent.Text
        }
    }
    It '<Id>: no bare "return" at the top level (every ending goes through Exit-Result)' -ForEach $script:Revised {
        $a = & $script:Ast $Id
        foreach ($r in @($a.FindAll({ param($n) $n -is [System.Management.Automation.Language.ReturnStatementAst] }, $true))) {
            $p = $r.Parent; $inFn = $false
            while ($null -ne $p) { if ($p -is [System.Management.Automation.Language.FunctionDefinitionAst] -or $p -is [System.Management.Automation.Language.ScriptBlockExpressionAst]) { $inFn = $true; break }; $p = $p.Parent }
            $inFn | Should -BeTrue -Because $r.Extent.Text
        }
    }
    It '<Id>: every Exit-Result prints a "Result:" line; 1 says nothing was changed; 2 says stopped partway; ends with "Result: fixed"' -ForEach $script:Revised {
        $calls = & $script:Calls (& $script:Ast $Id)
        $calls.Count | Should -BeGreaterThan 2
        foreach ($c in $calls) {
            $c.Text | Should -Match 'Result: ' -Because $c.Text
            if ($c.Code -eq '1') { $c.Text | Should -Match '(?i)nothing was changed|nothing changed' -Because $c.Text }
            if ($c.Code -eq '2') { $c.Text | Should -Match 'stopped partway' -Because $c.Text }
            $c.Code | Should -BeIn @('0', '1', '2', '$code', '$(if ($changed) { 2 } else { 1 })') -Because $c.Text
        }
        @($calls | Where-Object { $_.Code -eq '0' -and $_.Text -match 'Result: fixed' }).Count | Should -BeGreaterThan 0
        @($calls | Where-Object { $_.Code -eq '0' -and $_.Text -match 'Result: nothing to do' }).Count | Should -BeGreaterThan 0
    }
    It '<Id>: "changed" is set before the first change, and no "not fixed, nothing was changed" (1) follows it' -ForEach $script:Revised {
        $s = [string]$script:Entries[$Id].Script
        $set = [regex]::Match($s, '(?m)^\s*\$changed = \$true')
        $set.Success | Should -BeTrue
        $a = & $script:Ast $Id
        foreach ($c in (& $script:Calls $a)) { if ($c.Offset -gt $set.Index) { $c.Code | Should -Not -Be '1' -Because $c.Text } }
    }
    It '<Id>: a script that restarts Certificate Services carries the CA restart block, refuses a stopped CA and uses no Restart-Service' -ForEach $script:Revised {
        $s = & $script:Norm ([string]$script:Entries[$Id].Script)
        if ($Restart) {
            $s.Contains((& $script:Norm $script:CatalogCaRestartBlock)) | Should -BeTrue
            $s.Contains((& $script:Norm $script:CatalogCaRunningCheck)) | Should -BeTrue
            $s | Should -Match 'Restart-CaService'
        }
        # As a command (the printed undo line is text for the user and may name it).
        $cmds = @((& $script:Ast $Id).FindAll({ param($n) $n -is [System.Management.Automation.Language.CommandAst] -and @('Restart-Service', 'Start-Service', 'Stop-Service') -contains $n.GetCommandName() -and $n.Extent.Text -match 'CertSvc' }, $true))
        $cmds.Count | Should -Be 0
    }
}

Describe 'NIGHT-3: RP-21 checks the folder before it changes anything' {
    # Found in NIGHT-3's live cycle: appcmd accepts any path under a site, so a mistyped folder got a map no address uses (exit 2).
    It 'refuses (exit 1) an unknown site and a test address outside the folder, both before the backup' {
        $s = [string]$script:Entries['RP-21'].Script
        $backup = $s.IndexOf('# 2. Backup')
        $backup | Should -BeGreaterThan 0
        $site = $s.IndexOf('list site $site')
        $site | Should -BeGreaterThan 0
        $site | Should -BeLessThan $backup
        $folder = $s.IndexOf('is not in the folder')
        $folder | Should -BeGreaterThan 0
        $folder | Should -BeLessThan $backup
        $s | Should -Match "Exit-Result 1 \('Result: not fixed - the test address \{0\} is not in the folder \{1\}, so the change could not be checked\. Nothing was changed\.'"
        $s | Should -Match "Exit-Result 1 \('Result: not fixed - there is no IIS site"
    }
}
Describe 'NIGHT-4 item 1: RP-20 waits for the CA to answer before it publishes, and refuses an answer it does not repair' {
    BeforeAll { $script:R20 = [string]$script:Entries['RP-20'].Script }
    It 'carries the shared service and CA-answer readers word for word and asks the CA before certutil -crl' {
        $blk = & $script:Norm $script:CatalogCaRestartBlock
        $s = & $script:Norm $script:R20
        foreach ($fn in 'Get-SvcState', 'Wait-SvcState', 'Wait-CaAnswer') {
            $m = [regex]::Match($blk, '(?ms)^function ' + $fn + '\b[^\n]*\}$|^function ' + $fn + '\b.*?^\}')
            $m.Success | Should -BeTrue -Because $fn
            $s.Contains($m.Value) | Should -BeTrue -Because $fn
        }
        $ask = $script:R20.IndexOf('Wait-CaAnswer)')
        $ask | Should -BeGreaterThan 0
        $ask | Should -BeLessThan $script:R20.IndexOf('& certutil.exe -crl')
        $script:R20 | Should -Match "Wait-SvcState @\('Running', 'Stopped'\)"
    }
    It 'says nothing to do (0) only for an address that answers 200, and refuses (1) any other answer' {
        $script:R20 | Should -Match "if \(\`$before -eq 200\) \{ Exit-Result 0 \('Result: nothing to do"
        $script:R20 | Should -Match "if \(\`$before -ne 404\) \{ Exit-Result 1 \('Result: not fixed - "
    }
}

Describe 'NIGHT-3 Part 2 (F15-2, owner decision D60): RP-37''s undo gives back every value it removed' {
    BeforeAll { $script:R37 = [string]$script:Entries['RP-37'].Script }
    It 'backs up every value of the object to one record and its whole security descriptor, before the change' {
        $set = $script:R37.IndexOf('$changed = $true')
        $set | Should -BeGreaterThan 0
        $script:R37.IndexOf('Export-Clixml') | Should -BeGreaterThan 0
        $script:R37.IndexOf('Export-Clixml') | Should -BeLessThan $set
        $script:R37 | Should -Match 'foreach \(\$n in @\(\$Entry\.Properties\.PropertyNames'
        $script:R37 | Should -Match "GetSecurityDescriptorSddlForm\('All'\)"
        $script:R37 | Should -Not -Match "foreach \(\`$n in @\('cACertificate', 'cACertificateDN'"
    }
    It 'names what no undo can give back before anything is changed' {
        $set = $script:R37.IndexOf('$changed = $true')
        $named = $script:R37.IndexOf("Write-Output ('Undo cannot restore:")
        $named | Should -BeGreaterThan 0
        $named | Should -BeLessThan $set
        foreach ($a in @('objectGUID', 'whenCreated', 'whenChanged', 'uSNCreated', 'uSNChanged')) { $script:R37 | Should -Match ('{0}\s+= ''the directory' -f $a) }
    }
    It 'prints an undo that re-creates the object from the record and sets the security descriptor through psbase' {
        $line = @($script:R37 -split "`n" | Where-Object { $_ -match '^\$undo = "Undo: ' })
        $line.Count | Should -Be 1
        $line[0] | Should -Match 'Import-Clixml'
        $line[0] | Should -Match 'psbase\.ObjectSecurity\.SetSecurityDescriptorSddlForm'
        $line[0] | Should -Not -Match '`\$n\.ObjectSecurity'
        $script:R37 | Should -Not -Match '\$o\.ObjectSecurity'
    }
    It 'escapes the CA name in every directory path and search filter (RFC 4514, RFC 4515)' {
        $script:R37 | Should -Match "\`$rdn = 'CN=' \+ \(ConvertTo-RdnValue \`$cn\)"
        $script:R37 | Should -Match 'ConvertTo-FilterValue \$CAName'
        $script:R37 | Should -Match 'ConvertTo-FilterValue \$cn'
        $script:R37 | Should -Not -Match "'CN=\{0\},CN=Enrollment Services,\{1\}' -f \`$CAName"
    }
}

Describe 'FIX-4 of 2026-12-14 (item 1.6): how many entries follow the exit-code convention, and what the user guide says about it' {
    It 'is every entry but RP-33 (withdrawn): no throw, every code 0, 1 or 2, an "Exit code:" header and one trap that gives the code' {
        $other = @(foreach ($id in @($script:Entries.Keys | Sort-Object)) {
                $s = [string]$script:Entries[$id].Script
                $a = [System.Management.Automation.Language.Parser]::ParseInput($s, [ref]$null, [ref]$null)
                $throws = @($a.FindAll({ param($n) $n -is [System.Management.Automation.Language.ThrowStatementAst] }, $true)).Count
                $traps = @($a.FindAll({ param($n) $n -is [System.Management.Automation.Language.TrapStatementAst] }, $true)).Count
                $exits = @($a.FindAll({ param($n) $n -is [System.Management.Automation.Language.ExitStatementAst] }, $true) | ForEach-Object { $_.Extent.Text } | Sort-Object -Unique)
                $wrong = @($exits | Where-Object { $_ -notin @('exit 0', 'exit 1', 'exit 2', 'exit $Code') })
                if ($throws -gt 0 -or $traps -ne 1 -or $exits.Count -eq 0 -or $wrong.Count -gt 0 -or $s -notmatch '(?m)^#?\s*Exit code') { $id }
            })
        $script:Entries.Count | Should -Be 44
        ($other -join ' ') | Should -Be 'RP-33'
        [string]$script:Entries['RP-33'].State | Should -Be 'Withdrawn'
    }
    It 'is what the user guide says' {
        $g = [System.IO.File]::ReadAllText((Join-Path (Split-Path -Parent $PSScriptRoot) 'docs\USER-GUIDE.md')) -replace '\s+', ' '
        $g | Should -Match '43 of the 44 entries use these codes\. The other one is \*\*RP-33\*\*'
    }
}
