# DAY-3 item 6 (owner decision D73, ROADMAP N2-3): src\Knowledge\MigrationRunbook.psd1 is documentation data, treated like the fix catalog.
# It is never executed and never assembled into a script file by the product (each step's command is copied on its own); it passes the
# catalog's content-safety scans; its commands never hold a password (they prompt). CLAUDE.md rule 6 holds the clarification; the release
# builder (tools\dev\New-MspkiRelease.ps1) exempts that one path only (its planted-zip cases are in tests\Release.Tests.ps1).

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    . (Join-Path $PSScriptRoot 'MigrationFixture.ps1')
    $script:RunbookFile = Join-Path $script:RepoRoot 'src\Knowledge\MigrationRunbook.psd1'
    $script:Steps = @((Import-PowerShellDataFile -LiteralPath $script:RunbookFile).Steps)
    $script:Texts = { param($s) @('What', 'Why', 'Command', 'CommandManagedAccount', 'Expected', 'Check', 'Rollback' | ForEach-Object { [string]$s[$_] }) }
    $script:Builder = [System.IO.File]::ReadAllText((Join-Path $script:RepoRoot 'tools\dev\New-MspkiRelease.ps1'))
}

Describe 'The runbook data passes the fix catalog''s content-safety scans (D73)' {
    It 'reads as data only (Import-PowerShellDataFile accepts nothing but literals)' {
        { Import-PowerShellDataFile -LiteralPath $script:RunbookFile } | Should -Not -Throw
        $script:Steps.Count | Should -BeGreaterThan 40
    }
    It 'keeps the AV/EDR rules in every step text: the catalog''s pattern list (FS-04)' {
        # The same list as tests\Fix3.FixScripts.Tests.ps1 "keeps the AV/EDR rules in every script text".
        $bad = '(?i)Invoke-Expression|\biex\b|-EncodedCommand|FromBase64|Add-Type|DownloadString|DownloadFile|Net\.WebClient|Start-BitsTransfer|ExecutionPolicy|WindowStyle\s+Hidden|Get-Credential|ConvertTo-SecureString|PrivateKey|ExportPkcs12|\[scriptblock\]::Create|NewScriptBlock'
        foreach ($s in $script:Steps) { foreach ($t in (& $script:Texts $s)) { $t | Should -Not -Match $bad -Because $s.Id } }
    }
    It 'holds none of the real names of the private name map and no value of the lab secrets file' {
        $map = 'C:\ClaudeCode\private\NAME-MAP.txt'; $sec = 'C:\ClaudeCode\private\LAB-SECRETS.md'
        if (-not (Test-Path -LiteralPath $map) -or -not (Test-Path -LiteralPath $sec)) { Set-ItResult -Skipped -Because 'the private files are not on this computer'; return }
        $t = [System.IO.File]::ReadAllText($script:RunbookFile)
        $names = @([System.IO.File]::ReadAllLines($map) | Where-Object { $_.Trim() -and -not $_.TrimStart().StartsWith('#') } | ForEach-Object { ($_ -split '=>')[0].Trim().ToLowerInvariant() } | Where-Object { $_ })
        @($names | Where-Object { $t.ToLowerInvariant().Contains($_) }).Count | Should -Be 0 -Because 'the runbook data holds no real name (not printed)'
        $tokens = @([System.IO.File]::ReadAllLines($sec) | ForEach-Object { $_ -split '[\s`"''|]+' } | ForEach-Object { $_.Trim('(', ')', ',', '.', ';', ':', '[', ']', '*') } |
                Where-Object { $_.Length -ge 8 -and $_ -match '[A-Za-z]' -and $_ -match '[0-9]|[^\w\-\\/.]' -and $_ -notmatch '^\d{4}-\d{2}-\d{2}' -and $_ -notmatch '^(https?://|[A-Za-z]:\\|\\\\)' } | Select-Object -Unique)
        @($tokens | Where-Object { $t.Contains($_) }).Count | Should -Be 0 -Because 'the runbook data holds no lab secret (not printed)'
    }
}

Describe 'No password in a runbook command: they prompt (D73)' {
    It 'every password parameter takes Read-Host -AsSecureString, certutil -p takes only *, and no plain-text secret form appears' {
        foreach ($s in $script:Steps) {
            foreach ($t in (& $script:Texts $s)) {
                foreach ($m in [regex]::Matches($t, '(?i)-\w*Password\s+(\S+(?:\s+\S+)?)')) { $m.Groups[1].Value | Should -Match '^\(Read-Host\s+-AsSecureString' -Because ($s.Id + ': ' + $m.Value) }
                foreach ($m in [regex]::Matches($t, '(?i)certutil[^;|]*?\s-p\s+(\S+)')) { $m.Groups[1].Value | Should -Be '*' -Because ($s.Id + ': certutil -p must prompt') }
                $t | Should -Not -Match '(?i)-AsPlainText|/p:\S|\bpassword\s*=|\bpwd\s*=|-p\s+"[^*"]' -Because $s.Id
            }
        }
    }
    It 'the scan itself catches a written password (self-test)' {
        $bad = @('Backup-CARoleService -Path x -Password "Example1!"', 'certutil -backupKey -p Example1! x', 'Install-AdcsCertificationAuthority -CertFilePassword $pw')
        foreach ($t in $bad) {
            $hit = $false
            foreach ($m in [regex]::Matches($t, '(?i)-\w*Password\s+(\S+(?:\s+\S+)?)')) { if ($m.Groups[1].Value -notmatch '^\(Read-Host\s+-AsSecureString') { $hit = $true } }
            foreach ($m in [regex]::Matches($t, '(?i)certutil[^;|]*?\s-p\s+(\S+)')) { if ($m.Groups[1].Value -ne '*') { $hit = $true } }
            $hit | Should -BeTrue -Because $t
        }
    }
}

Describe 'Never executed, never assembled into a script file (D73)' {
    It 'the exports are documents only (JSON, Markdown, HTML), and each command sits in its own block, one step at a time' {
        $p = & $script:Plan (& $script:NewRun) 'ca01' 'ca03.corp.example.test'
        $dir = Join-Path $TestDrive 'out'; [void](New-Item -ItemType Directory -Path $dir)
        $files = InModuleScope MspkiHealthCheck -Parameters @{ P = $p; D = $dir } { param($P, $D) Mock Assert-MspkiOutputPath { param($Path) $Path }; Write-MspkiMigrationExport -Folder $D -Plan $P }
        foreach ($f in @($files)) { [System.IO.Path]::GetExtension($f) | Should -BeIn @('.json', '.md', '.html') }
        @(Get-ChildItem -LiteralPath $dir -Recurse -File | Where-Object { $_.Extension -match '^\.(ps1|psm1|psd1|bat|cmd|vbs|js|wsf)$' }).Count | Should -Be 0
        $md = [System.IO.File]::ReadAllText((Join-Path $dir 'migration-plan.md'))
        $withCommand = @($p.Plans[0].Runbook.Steps | Where-Object { $_.Command })
        ([regex]::Matches($md, '```powershell')).Count | Should -Be $withCommand.Count
    }
    It 'no product code writes a script file or joins the step commands into one text' {
        foreach ($f in @(Get-ChildItem -Path (Join-Path $script:RepoRoot 'src') -Recurse -Include *.ps1, *.psm1)) {
            $t = [System.IO.File]::ReadAllText($f.FullName)
            $t | Should -Not -Match '(?i)(Write-MspkiOutputFile|WriteAllText|Out-File|Set-Content)[^\r\n]*\.(ps1|psm1|bat|cmd|vbs)\b' -Because $f.Name
            $t | Should -Not -Match '(?i)Steps\s*\|\s*ForEach-Object\s*\{\s*\$_\.Command\s*\}\s*\)\s*-join' -Because $f.Name
        }
    }
}

Describe 'CLAUDE.md rule 6 and the release builder name that one file only (D73)' {
    It 'CLAUDE.md rule 6 has the runbook clarification' {
        $c = [System.IO.File]::ReadAllText((Join-Path $script:RepoRoot 'CLAUDE.md'))
        $c | Should -Match '(?s)\*Clarification \(DAY-3, D73\):\*\s+`src/Knowledge/MigrationRunbook\.psd1` is DATA'
    }
    It 'the builder''s runbook exception is chosen by full path and covers certutil and service changes only' {
        $lines = @($script:Builder -split "`r?`n" | Where-Object { $_ -match 'MigrationRunbook' -and $_ -notmatch '^\s*#' })
        $lines.Count | Should -Be 1
        $lines[0] | Should -Match ([regex]::Escape("`$p -eq (`$top + '/src/Knowledge/MigrationRunbook.psd1')"))
        $lines[0] | Should -Match ([regex]::Escape("`$k -in @('certutil', 'service changes')"))
        $lines[0] | Should -Not -Match '\$leaf|-like|-match'
    }
}
