# FIX-10 (FIX-9 defect F9-2): the RP-15 script and a pool or site in a passing state (Stopping, Starting). The catalog text is run here
# against fakes of the IIS commands, of Start-Sleep and of the script's own web request: no IIS, service or network is touched, and the only
# files are in TestDrive.

BeforeAll {
    $root = Split-Path -Parent $PSScriptRoot
    $entry = @((Import-PowerShellDataFile (Join-Path $root 'src\Knowledge\FixScripts.Web.psd1')).Entries) | Where-Object { $_.Id -eq 'RP-15' }
    $text = [string]$entry.Script
    # The script's own request function is taken out, so that the fake below answers instead of the local web server.
    $errs = $null; $ast = [System.Management.Automation.Language.Parser]::ParseInput($text, [ref]$null, [ref]$errs)
    $fn = $ast.Find({ param($a) $a -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $a.Name -eq 'Get-UrlStatus' }, $true)
    # FIX-11: the script ends with "exit <code>", so it runs as a script file in TestDrive (an exit inside a script block would end the test run).
    $script:File = Join-Path $TestDrive 'RP-15.ps1'
    [System.IO.File]::WriteAllText($script:File, $text.Remove($fn.Extent.StartOffset, $fn.Extent.EndOffset - $fn.Extent.StartOffset), (New-Object System.Text.UTF8Encoding($true)))
    $script:RefusedText = 'The service cannot accept control messages at this time. (Exception from HRESULT: 0x80070425)'

    # Pool, Site: the states read one after another; the last one stays. PoolAfter, SiteAfter: the same after a start command.
    $script:Run = {
        param([string[]]$Pool = @('Stopped'), [string[]]$Site = @('Started'), [string[]]$PoolAfter = @('Started'), [string[]]$SiteAfter = @('Started'),
            [switch]$PoolStartRefused, [int]$Http = 200, [switch]$NewBackupFolder)
        $w = @{ Pool = $Pool; Site = $Site; Starts = @(); Waits = 0; Error = '' }
        $refusedText = $script:RefusedText   # the fakes run below the script file, where $script: is that file's scope
        $dir = Join-Path $TestDrive ([guid]::NewGuid().ToString('N'))
        if (-not $NewBackupFolder) { [void][System.IO.Directory]::CreateDirectory($dir) }
        function Import-Module { }
        function Test-Path { param([Parameter(Position = 0)]$Path, $LiteralPath, $PathType) if ([string]$Path -like 'IIS:*') { return $true }; Microsoft.PowerShell.Management\Test-Path @PSBoundParameters }
        function Start-Sleep { param([int]$Seconds) if ($Seconds -eq 2) { $w.Waits++ } }
        function Step-Fake([string]$Key) { $v = $w[$Key][0]; if ($w[$Key].Count -gt 1) { $w[$Key] = @($w[$Key] | Select-Object -Skip 1) }; if ($v -eq 'Error') { throw $refusedText }; $w["Last$Key"] = $v; [pscustomobject]@{ Value = $v } }
        function Get-WebAppPoolState { param($Name) Step-Fake 'Pool' }
        function Get-WebsiteState { param($Name) Step-Fake 'Site' }
        function Start-WebAppPool { param($Name) if ('Stopping', 'Starting' -contains $w['LastPool']) { throw $refusedText }   # as IIS does (F9-2)
            $w.Starts += 'pool'; $w.Pool = $PoolAfter; if ($PoolStartRefused) { throw $refusedText } }
        function Start-Website { param($Name) $w.Starts += 'site'; $w.Site = $SiteAfter }
        function Get-UrlStatus([string]$Url) { $Http }
        $out = @()
        $global:LASTEXITCODE = -99
        try { & $script:File -BackupPath $dir | ForEach-Object { $out += [string]$_ } } catch { $w.Error = [string]$_ }
        [pscustomobject]@{ Lines = $out; All = (($out + $w.Error) -join "`n"); Result = @($out | Where-Object { $_ -like 'Result:*' }); Starts = $w.Starts; Waits = $w.Waits; Error = $w.Error; Code = $global:LASTEXITCODE; Folder =(Microsoft.PowerShell.Management\Test-Path -LiteralPath $dir) }
    }
}

Describe 'F9-2: RP-15 waits for a settled state before it starts anything' {
    It 'a pool that stays <_>: waits 60 s in 2 s steps, says one sentence and changes nothing' -ForEach @('Stopping', 'Starting') {
        $r = & $script:Run -Pool @($_) -NewBackupFolder
        $r.Error | Should -BeNullOrEmpty
        $r.Starts.Count | Should -Be 0
        $r.Folder | Should -BeFalse
        $r.Waits | Should -Be 30
        $r.Lines.Count | Should -Be 1
        $r.Lines[0] | Should -Match ('^Result: not fixed - the application pool SCEP .*' + $_ + '.*nothing was changed')
    }
    It 'a web site that stays Stopping: nothing is changed' {
        $r = & $script:Run -Site @('Stopping') -NewBackupFolder
        $r.Error | Should -BeNullOrEmpty
        $r.Starts.Count | Should -Be 0
        $r.Folder | Should -BeFalse
        $r.Lines.Count | Should -Be 1
        $r.Lines[0] | Should -Match '^Result: not fixed - the web site Default Web Site .*nothing was changed'
    }
    It 'a pool whose state cannot be read: nothing is changed and no error text of IIS is shown' {
        $r = & $script:Run -Pool @('Error') -NewBackupFolder
        $r.Error | Should -BeNullOrEmpty
        $r.Starts.Count | Should -Be 0
        $r.All | Should -Not -Match '0x8|HRESULT'
        $r.Result[0] | Should -Match 'nothing was changed'
    }
    It 'a pool that finishes stopping is then started (the FIX-9 refix)' {
        $r = & $script:Run -Pool @('Stopping', 'Stopping', 'Stopped')
        $r.Error | Should -BeNullOrEmpty
        $r.Starts | Should -Be @('pool')
        $r.Result[0] | Should -Match '^Result: fixed'
    }
    It 'a pool that finishes starting by itself: nothing to do' {
        $r = & $script:Run -Pool @('Starting', 'Started')
        $r.Starts.Count | Should -Be 0
        $r.Result[0] | Should -Match '^Result: nothing to do'
    }
}

Describe 'F9-2: after a start RP-15 waits for Started and reports in plain words' {
    It 'waits while the pool is Starting, then says fixed' {
        $r = & $script:Run -PoolAfter @('Starting', 'Starting', 'Starting', 'Started')
        $r.Error | Should -BeNullOrEmpty
        $r.Waits | Should -Be 3
        $r.Result[0] | Should -Match '^Result: fixed'
    }
    It 'a pool that never reaches Started: stopped partway (exit code 2, FIX-11), after 60 s' {
        $r = & $script:Run -PoolAfter @('Stopped')
        $r.Error | Should -BeNullOrEmpty
        $r.Waits | Should -Be 30
        $r.Result.Count | Should -Be 1
        $r.Result[0] | Should -Match '^Result: stopped partway - .*application pool is Stopped'
        $r.Code | Should -Be 2
    }
    It 'a start that IIS refuses: no raw error reaches the user' {
        $r = & $script:Run -PoolStartRefused -PoolAfter @('Stopped')
        $r.Error | Should -BeNullOrEmpty
        $r.All | Should -Not -Match '0x8|HRESULT|control messages'
        $r.Result[0] | Should -Match '^Result: stopped partway - '
    }
    It 'a refused start of a pool that comes up anyway: fixed' {
        $r = & $script:Run -PoolStartRefused -PoolAfter @('Starting', 'Started')
        $r.Error | Should -BeNullOrEmpty
        $r.Result[0] | Should -Match '^Result: fixed'
    }
    It 'both started but SCEP does not answer: stopped partway (exit code 2, FIX-11), without a made-up status number' {
        $r = & $script:Run -Http -1
        $r.Error | Should -BeNullOrEmpty
        $r.All | Should -Not -Match 'HTTP -1'
        $r.Result[0] | Should -Match '^Result: stopped partway - .*SCEP'
        $r.Code | Should -Be 2
    }
}
