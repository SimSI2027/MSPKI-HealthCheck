# FIX-12 V2-06 and V2-07 (owner decision D32; D44): RP-21 and RP-22 took their backup with "appcmd add backup" into IIS's own backup store
# (%windir%\System32\inetsrv\backup), which no D32 folder holds and which stays behind after every cycle. Now each writes its backup to the
# D32 folder (%ProgramData%\MSPKI-HealthCheck\Backups\<RP-id>-<time>, -BackupPath to override, Administrators and SYSTEM only), says so,
# and stops before any change when the backup cannot be written. The full D32 checks of tests/Fix8.Backups.Tests.ps1 then apply to both.
# Static checks of the catalog text: the product never runs a script.

BeforeAll {
    $root = Split-Path -Parent $PSScriptRoot
    $script:Cat = @{}
    foreach ($f in Get-ChildItem (Join-Path $root 'src\Knowledge') -Filter 'FixScripts.*.psd1') {
        foreach ($e in (Import-PowerShellDataFile $f.FullName).Entries) { $script:Cat[[string]$e.Id] = $e }
    }
}

Describe 'V2-06: RP-21 and RP-22 write their backup to the D32 folder' {
    It '<_> has the -BackupPath parameter of D32 (so tests/Fix8.Backups checks it too)' -ForEach @('RP-21', 'RP-22') {
        $e = $script:Cat[$_]
        @($e.Parameters | Where-Object { [string]$_.Name -eq 'BackupPath' }).Count | Should -Be 1
        [string]$e.Script | Should -Match ('\[string\]\$BackupPath = \(Join-Path \$env:ProgramData \(''MSPKI-HealthCheck\\Backups\\{0}-' -f $_)
    }
    It '<_> no longer writes into IIS''s own backup store' -ForEach @('RP-21', 'RP-22') {
        $e = $script:Cat[$_]
        [string]$e.Script | Should -Not -Match 'add backup'
        [string]$e.Script | Should -Not -Match 'restore backup'
        [string]$e.HowToUndo | Should -Not -Match 'restore backup'
        [string]$e.Safety | Should -Not -Match 'full IIS configuration backup'
    }
    It '<_> copies the IIS configuration and the section it changes into the folder, checks both, and says where they are' -ForEach @('RP-21', 'RP-22') {
        $s = [string]$script:Cat[$_].Script
        $s | Should -Match ([regex]::Escape("Copy-Item -LiteralPath (Join-Path `$env:windir 'System32\inetsrv\config\applicationHost.config') -Destination `$BackupPath"))
        # Live cycle L1: the copy line and the next statement were joined on one line, so the copy got a stray argument and the script
        # stopped before any change. Each ends its own line.
        $s | Should -Match ('(?m)' + [regex]::Escape("-Destination `$BackupPath") + '\r?$')
        $s | Should -Match 'the backup could not be written; nothing was changed'
        $s | Should -Match ([regex]::Escape("Write-Output ('Backup written to {0}' -f `$BackupPath)"))
        $written = $s.IndexOf("Write-Output ('Backup written to {0}' -f `$BackupPath)")
        $written | Should -BeLessThan ([regex]::Match($s, '(?m)^\s*# 3\.').Index)
    }
    It '<_> prints an undo that puts the one setting back, and names the copy of the whole configuration' -ForEach @('RP-21', 'RP-22') {
        $e = $script:Cat[$_]
        [string]$e.Script | Should -Match 'Undo:'
        [string]$e.HowToUndo | Should -Match 'Undo:'
        [string]$e.HowToUndo | Should -Match 'applicationHost\.config'
    }
    It 'RP-21''s undo puts back the content types the folder served before (read before the change)' {
        $s = [string]$script:Cat['RP-21'].Script
        $s | Should -Match 'fileExtension="\{0\}" mimeType="\(\[\^"\]\+\)"'
        $s | Should -Match ([regex]::Escape('$undo'))
    }
}
