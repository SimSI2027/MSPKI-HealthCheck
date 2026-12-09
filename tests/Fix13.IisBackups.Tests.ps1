# FIX-13 F12-1 (owner decision D56; D32): RP-16, RP-19, RP-28, RP-32 and RP-34 took an "appcmd add backup" into IIS's own backup store
# (%windir%\System32\inetsrv\backup) on top of their D32 folder, so every run left one behind there (the source of VERIFY-2 V2-07).
# Now each backs up only to its D32 folder (%ProgramData%\MSPKI-HealthCheck\Backups\<RP-id>-<time>, -BackupPath to override,
# Administrators and SYSTEM only): a copy of applicationHost.config and the record it took before, checked before any change, and the
# script says so. RP-21 and RP-22 did this in FIX-12 (tests/Fix12.IisBackups.Tests.ps1).
# Static checks of the catalog text: the product never runs a script.

BeforeAll {
    $root = Split-Path -Parent $PSScriptRoot
    $script:Cat = @{}
    foreach ($f in Get-ChildItem (Join-Path $root 'src\Knowledge') -Filter 'FixScripts.*.psd1') {
        foreach ($e in (Import-PowerShellDataFile $f.FullName).Entries) { $script:Cat[[string]$e.Id] = $e }
    }
}

Describe 'D56: the five IIS entries back up only to their D32 folder' {
    It '<_> never writes into IIS''s own backup store, and no text tells the user to restore from it' -ForEach @('RP-16', 'RP-19', 'RP-28', 'RP-32', 'RP-34') {
        $e = $script:Cat[$_]
        [string]$e.Script | Should -Not -Match 'add backup'
        [string]$e.Script | Should -Not -Match 'restore backup'
        [string]$e.Script | Should -Not -Match 'IIS configuration backup'
        [string]$e.HowToUndo | Should -Not -Match 'restore backup|IIS backup|IIS configuration backup'
        [string]$e.Safety | Should -Not -Match 'IIS configuration backup'
        [string](@($e.Parameters | Where-Object { [string]$_.Name -eq 'BackupPath' })[0].Description) | Should -Not -Match 'IIS configuration backup'
    }
    It '<_> keeps the D32 -BackupPath parameter (so tests/Fix8.Backups checks it too)' -ForEach @('RP-16', 'RP-19', 'RP-28', 'RP-32', 'RP-34') {
        $e = $script:Cat[$_]
        @($e.Parameters | Where-Object { [string]$_.Name -eq 'BackupPath' }).Count | Should -Be 1
        [string]$e.Script | Should -Match ('\[string\]\$BackupPath = \(Join-Path \$env:ProgramData \(''MSPKI-HealthCheck\\Backups\\{0}-' -f $_)
    }
    It '<_> copies the IIS configuration into the folder on a line of its own, checks it, and says where it is before any change' -ForEach @('RP-16', 'RP-19', 'RP-28', 'RP-32', 'RP-34') {
        $s = [string]$script:Cat[$_].Script
        $copy = "Copy-Item -LiteralPath (Join-Path `$env:windir 'System32\inetsrv\config\applicationHost.config') -Destination `$BackupPath"
        $s | Should -Match ('(?m)^' + [regex]::Escape($copy) + '\r?$')
        $s | Should -Match ([regex]::Escape("Test-Path (Join-Path `$BackupPath 'applicationHost.config')"))
        $s | Should -Match 'the backup could not be written; nothing was changed'
        $said = $s.IndexOf("Write-Output ('Backup written to {0}' -f `$BackupPath)")
        $said | Should -BeGreaterThan 0
        $change = [regex]::Match($s, '(?m)^# 3\.').Index
        $change | Should -BeGreaterThan 0
        $s.IndexOf($copy) | Should -BeLessThan $change
        $said | Should -BeLessThan $change
    }
    It '<_> says in its help where the backup goes and that nothing goes to IIS''s own store' -ForEach @('RP-16', 'RP-19', 'RP-28', 'RP-32', 'RP-34') {
        $s = [string]$script:Cat[$_].Script
        $help = $s.Substring(0, $s.IndexOf('#>'))
        $help | Should -Match ([regex]::Escape(('Backup: %ProgramData%\MSPKI-HealthCheck\Backups\{0}-<time> (or -BackupPath), with access for Administrators and SYSTEM only' -f $_)))
        $help | Should -Match 'nothing is written to IIS''s own backup store'
    }
    It '<_> prints its undo command whole: no double-quoted string expands $_ (FIX-13 live cycle of RP-32)' -ForEach @('RP-16', 'RP-19', 'RP-28', 'RP-32', 'RP-34') {
        $tokens = $null; $errors = $null
        $ast = [System.Management.Automation.Language.Parser]::ParseInput([string]$script:Cat[$_].Script, [ref]$tokens, [ref]$errors)
        $bad = @($ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.ExpandableStringExpressionAst] -and
                    @($n.NestedExpressions | Where-Object { $_.Extent.Text -match '^\$_(\.|$)' }).Count -gt 0 }, $true))
        @($bad | ForEach-Object { $_.Extent.StartLineNumber }) | Should -BeNullOrEmpty
    }
    It 'RP-32''s printed undo binds the old certificate again with the binding test intact' {
        $tokens = $null; $errors = $null
        $ast = [System.Management.Automation.Language.Parser]::ParseInput([string]$script:Cat['RP-32'].Script, [ref]$tokens, [ref]$errors)
        # The string's value after escapes: with `$_ escaped it has no variable left, so the parser makes it a string constant.
        $undo = @($ast.FindAll({ param($n) ($n -is [System.Management.Automation.Language.StringConstantExpressionAst] -or $n -is [System.Management.Automation.Language.ExpandableStringExpressionAst]) -and
                    [string]$n.Value -like 'Undo: Import-Module WebAdministration; Remove-Item*AddSslCertificate*' }, $true))
        $undo.Count | Should -Be 1
        $undo[0] | Should -BeOfType ([System.Management.Automation.Language.StringConstantExpressionAst])
        $undo[0].Value | Should -Match ([regex]::Escape('Where-Object {{ $_.bindingInformation -eq ''{4}'' }}'))
    }
    It 'RP-28''s exit text after a change names the backup folder only' {
        $s = [string]$script:Cat['RP-28'].Script
        $s | Should -Not -Match '\$bk\b'
        $s | Should -Match ([regex]::Escape("The state before the change is in {0}."))
    }
}
