# FIX-8 (owner decision D32; VERIFY-1 V1-08): every catalog script that takes a backup writes it to
# %ProgramData%\MSPKI-HealthCheck\Backups\<RP-id>-<yyyyMMdd-HHmmss>\ by default, with a -BackupPath parameter to override; on creation the
# folder grants access to Administrators and SYSTEM only; the script prints the path and stops before changing anything if the backup fails.
# Static checks of the catalog text (the product never runs a script; the live cycles of FIX-8 prove the folder's access list on real hosts).

BeforeDiscovery {
    $root = Split-Path -Parent $PSScriptRoot
    $script:Ids = @()
    foreach ($f in Get-ChildItem (Join-Path $root 'src\Knowledge') -Filter 'FixScripts.*.psd1') {
        foreach ($e in (Import-PowerShellDataFile $f.FullName).Entries) {
            if ([string]$e.Script -match '\$Backup(Folder|Path)\b' -or @($e.Parameters | Where-Object { [string]$_.Name -match '^Backup' }).Count -gt 0) { $script:Ids += [string]$e.Id }
        }
    }
}

BeforeAll {
    $root = Split-Path -Parent $PSScriptRoot
    $script:Cat = @{}
    foreach ($f in Get-ChildItem (Join-Path $root 'src\Knowledge') -Filter 'FixScripts.*.psd1') {
        foreach ($e in (Import-PowerShellDataFile $f.FullName).Entries) { $script:Cat[[string]$e.Id] = $e }
    }
}

Describe 'D32: the backup of every catalog script that takes one' {
    It 'finds the entries that take a backup (more than 40)' -ForEach @(@{ N = $script:Ids.Count }) {
        $N | Should -BeGreaterThan 40
    }
    It '<_> has a -BackupPath parameter, and no -BackupFolder' -ForEach $script:Ids {
        $e = $script:Cat[$_]
        @($e.Parameters | Where-Object { [string]$_.Name -eq 'BackupPath' }).Count | Should -Be 1
        @($e.Parameters | Where-Object { [string]$_.Name -eq 'BackupFolder' }).Count | Should -Be 0
        [string]$e.Script | Should -Match '(?m)^\s*\[string\]\$BackupPath = '
        [string]$e.Script | Should -Not -Match '\$BackupFolder\b'
    }
    It '<_> defaults to %ProgramData%\MSPKI-HealthCheck\Backups\ plus its id and the time, in the script and in its metadata' -ForEach $script:Ids {
        $e = $script:Cat[$_]
        $want = [regex]::Escape(('(Join-Path $env:ProgramData (''MSPKI-HealthCheck\Backups\{0}-{{0:yyyyMMdd-HHmmss}}'' -f (Get-Date)))' -f $_))
        [string]$e.Script | Should -Match ('\[string\]\$BackupPath = ' + $want)
        [string](@($e.Parameters | Where-Object { [string]$_.Name -eq 'BackupPath' })[0].Default) | Should -Match ('^' + $want + '$')
        [string]$e.Script | Should -Not -Match 'MspkiFixBackup'
        [string]$e.Script | Should -Not -Match '\[string\]\$Backup\w* = \(Join-Path \$env:TEMP'
    }
    It '<_> creates the folder with access for Administrators and SYSTEM only (inheritance off), before any change' -ForEach $script:Ids {
        $s = [string]$script:Cat[$_].Script
        $s | Should -Match ([regex]::Escape('$acl.SetAccessRuleProtection($true, $false)'))
        $s | Should -Match ([regex]::Escape("@('S-1-5-32-544', 'S-1-5-18')"))
        $s | Should -Match ([regex]::Escape('[System.IO.Directory]::CreateDirectory($BackupPath, $acl)'))
        # Only those two accounts: no other identity is added to the folder's access list.
        $b = [regex]::Match($s, '(?s)\$acl = New-Object System\.Security\.AccessControl\.DirectorySecurity.*?CreateDirectory\(\$BackupPath, \$acl\)').Value
        $b | Should -Not -BeNullOrEmpty
        @([regex]::Matches($b, 'S-1-5-[0-9-]+') | ForEach-Object { $_.Value } | Sort-Object -Unique) | Should -Be @('S-1-5-18', 'S-1-5-32-544')
        @([regex]::Matches($b, 'AddAccessRule')).Count | Should -Be 1
        $create = $s.IndexOf('[System.IO.Directory]::CreateDirectory($BackupPath, $acl)')
        $change = [regex]::Match($s, '(?m)^\s*# 3\.').Index
        $change | Should -BeGreaterThan 0
        $create | Should -BeLessThan $change
    }
    It '<_> prints the path and stops before any change when the folder cannot be made' -ForEach $script:Ids {
        $s = [string]$script:Cat[$_].Script
        $s | Should -Match ([regex]::Escape("Write-Output ('Backup folder: {0}' -f `$BackupPath)"))
        $s | Should -Match 'the backup folder \{0\} could not be created; nothing was changed'
        $print = $s.IndexOf("Write-Output ('Backup folder: {0}' -f `$BackupPath)")
        $print | Should -BeLessThan ([regex]::Match($s, '(?m)^\s*# 3\.').Index)
    }
    It '<_> keeps the variables of the backup block apart from the script''s own (live cycle L6: $sid overwrote -Sid)' -ForEach $script:Ids {
        # PowerShell variable names ignore case: a variable the block assigns must not be read or written anywhere else in the script.
        $s = [string]$script:Cat[$_].Script
        $m = [regex]::Match($s, '(?s)if \(-not \(Test-Path -LiteralPath \$BackupPath\)\) \{.*?CreateDirectory\(\$BackupPath, \$\w+\)\r?\n\}')
        $m.Success | Should -BeTrue
        $errs = $null; $ast = [System.Management.Automation.Language.Parser]::ParseInput($m.Value, [ref]$null, [ref]$errs)
        $mine = @($ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.VariableExpressionAst] }, $true) | ForEach-Object { $_.VariablePath.UserPath } | Where-Object { $_ -notin @('BackupPath', 'true', 'false', 'null') } | Sort-Object -Unique)
        $mine.Count | Should -BeGreaterThan 0
        $rest = $s.Remove($m.Index, $m.Length)
        $errs = $null; $rast = [System.Management.Automation.Language.Parser]::ParseInput($rest, [ref]$null, [ref]$errs)
        $used = @($rast.FindAll({ param($n) $n -is [System.Management.Automation.Language.VariableExpressionAst] }, $true) | ForEach-Object { $_.VariablePath.UserPath.ToLowerInvariant() } | Sort-Object -Unique)
        foreach ($v in $mine) { $used | Should -Not -Contain $v.ToLowerInvariant() -Because ('{0}: ${1} of the backup block is also a variable of the script' -f $_, $v) }
    }
}