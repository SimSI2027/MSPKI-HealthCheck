# NIGHT-3 Part 1 item 3: the shared parts of the catalog scripts (tests/CatalogBlocks.ps1), tested on their own. Each case writes a small
# script file to TestDrive (param block, the shared parts, a few lines of scenario) and runs it as a file, as a user runs a saved fix script,
# so that its "exit" ends only that script. Get-Service, certutil, Get-ItemProperty and Start-Sleep are fakes: no service, CA or registry
# value is read or touched.

BeforeAll {
    . (Join-Path $PSScriptRoot 'CatalogBlocks.ps1')
    $script:Make = {
        param([string]$Body, [switch]$Restart)
        $parts = @('[CmdletBinding()]', 'param([string]$BackupPath = ''C:\Example\Backup'')', '$ErrorActionPreference = ''Stop''', $script:CatalogResultBlock)
        if ($Restart) { $parts += $script:CatalogCaRestartBlock }
        $parts += $Body
        $path = Join-Path $TestDrive (([guid]::NewGuid().ToString('N')) + '.ps1')
        [System.IO.File]::WriteAllText($path, ($parts -join "`r`n"), (New-Object System.Text.UTF8Encoding($true)))
        $path
    }
    # Svc: the service states read one after another (the last one stays). After a Stop() the queue becomes StopTo, after a Start() StartTo.
    # Pings: the exit codes of certutil -ping one after another (the last one stays).
    $script:Run = {
        param([string]$Path, [string[]]$Svc = @('Running'), [string[]]$StopTo = @('Stopped'), [string[]]$StartTo = @('Running'), [int[]]$Pings = @(0))
        $fk = @{ Q = @($Svc); Waits = 0; Pings = New-Object System.Collections.ArrayList; Calls = New-Object System.Collections.ArrayList; PingQ = @($Pings) }
        function Step-Svc { $v = $fk.Q[0]; if ($fk.Q.Count -gt 1) { $fk.Q = @($fk.Q | Select-Object -Skip 1) }; $v }
        function Get-Service { param([Parameter(Position = 0)][string]$Name)
            $o = [pscustomobject]@{ Name = $Name; Status = (Step-Svc) }
            $o | Add-Member -MemberType ScriptMethod -Name Stop -Value { [void]$fk.Calls.Add('Stop'); $fk.Q = @($StopTo) }
            $o | Add-Member -MemberType ScriptMethod -Name Start -Value { [void]$fk.Calls.Add('Start'); $fk.Q = @($StartTo) }
            $o }
        function Start-Sleep { param([int]$Seconds) if ($Seconds -eq 2) { $fk.Waits++ } }
        function Get-ItemProperty { param([Parameter(Position = 0)]$Path) [pscustomobject]@{ Active = 'Example-Sub-CA' } }
        function certutil { [void]$fk.Pings.Add(($args -join ' ')); $v = $fk.PingQ[0]; if ($fk.PingQ.Count -gt 1) { $fk.PingQ = @($fk.PingQ | Select-Object -Skip 1) }; $global:LASTEXITCODE = $v; 'CertUtil: done' }
        $global:LASTEXITCODE = -99
        $out = New-Object System.Collections.ArrayList; $err = ''
        try { & $Path | ForEach-Object { [void]$out.Add([string]$_) } } catch { $err = [string]$_ }
        [pscustomobject]@{ Lines = @($out); Code = $global:LASTEXITCODE; Error = $err; Waits = $fk.Waits; Pings = @($fk.Pings); Calls = @($fk.Calls) }
    }
}

Describe 'Result block: one "Result:" line and the exit code, never an error block' {
    It 'Exit-Result 0 prints the line and ends with exit code 0; nothing after it runs' {
        $r = & $script:Run (& $script:Make "Exit-Result 0 'Result: nothing to do - all set.'`r`nWrite-Output 'NOT REACHED'")
        $r.Lines | Should -Be @('Result: nothing to do - all set.')
        $r.Code | Should -Be 0
        $r.Error | Should -BeNullOrEmpty
    }
    It 'Exit-Result 1 before any change: exit code 1, the plain sentence only' {
        $r = & $script:Run (& $script:Make "Exit-Result 1 'Result: not fixed - no such CA. Nothing was changed.'")
        $r.Lines | Should -Be @('Result: not fixed - no such CA. Nothing was changed.')
        $r.Code | Should -Be 1
    }
    It 'an unexpected error before the change: "not fixed ... Nothing was changed", exit code 1, no error record' {
        $r = & $script:Run (& $script:Make "Write-Output 'Before: x'`r`nthrow 'the directory did not answer'")
        $r.Error | Should -BeNullOrEmpty
        $r.Lines[-1] | Should -Be 'Result: not fixed - an unexpected error: the directory did not answer Nothing was changed.'
        $r.Code | Should -Be 1
    }
    It 'a non-terminating error of a cmdlet is caught the same way (ErrorActionPreference Stop)' {
        $r = & $script:Run (& $script:Make "Get-Item -LiteralPath 'C:\Example\does-not-exist-n3'")
        $r.Error | Should -BeNullOrEmpty
        $r.Lines[-1] | Should -Match '^Result: not fixed - an unexpected error: .+ Nothing was changed\.$'
        $r.Code | Should -Be 1
    }
    It 'an unexpected error after the change began: "stopped partway", the backup folder, the undo line, exit code 2' {
        $r = & $script:Run (& $script:Make "`$undo = 'Undo: put it back'`r`n`$changed = `$true`r`nthrow 'the write failed'")
        $r.Error | Should -BeNullOrEmpty
        $r.Lines[-2] | Should -Be 'Result: stopped partway - an unexpected error after the change began: the write failed The state before the change is in C:\Example\Backup.'
        $r.Lines[-1] | Should -Be 'Undo: put it back'
        $r.Code | Should -Be 2
    }
    It 'Exit-Result prints the undo line after the result once there is one (fixed: exit code 0)' {
        $r = & $script:Run (& $script:Make "`$undo = 'Undo: put it back'`r`n`$changed = `$true`r`nExit-Result 0 'Result: fixed - done.'")
        $r.Lines | Should -Be @('Result: fixed - done.', 'Undo: put it back')
        $r.Code | Should -Be 0
    }
}

Describe 'CA restart block: settle before, a time limit on every step, and the CA must answer (D45)' {
    It 'the precheck waits for a pending state to settle, then goes on when the service runs' {
        $r = & $script:Run (& $script:Make ($script:CatalogCaRunningCheck + "`r`nExit-Result 0 'Result: nothing to do - checked.'") -Restart) -Svc @('StartPending', 'StartPending', 'Running')
        $r.Code | Should -Be 0
        $r.Waits | Should -Be 2
        $r.Calls.Count | Should -Be 0
    }
    It 'the precheck refuses a stopped CA (exit code 1, nothing changed, no start issued)' {
        $r = & $script:Run (& $script:Make ($script:CatalogCaRunningCheck + "`r`nExit-Result 0 'NOT REACHED'") -Restart) -Svc @('Stopped')
        $r.Code | Should -Be 1
        $r.Lines[-1] | Should -Match '^Result: not fixed - Certificate Services is not running \(Stopped\).*Nothing was changed\.$'
        $r.Calls.Count | Should -Be 0
    }
    It 'the precheck gives a state that does not settle 60 seconds (30 reads 2 seconds apart), then refuses' {
        $r = & $script:Run (& $script:Make ($script:CatalogCaRunningCheck + "`r`nExit-Result 0 'NOT REACHED'") -Restart) -Svc @('StopPending')
        $r.Code | Should -Be 1
        $r.Waits | Should -Be 30
        $r.Lines[-1] | Should -Match 'StopPending'
    }
    It 'a restart: stop, wait for Stopped, start, wait for Running, then ask the CA until it answers (here the third ping)' {
        $body = "`$changed = `$true`r`n`$why = Restart-CaService`r`nif (`$why) { Exit-Result 2 ('Result: stopped partway - ' + `$why) }`r`nExit-Result 0 'Result: fixed - the CA answers.'"
        $r = & $script:Run (& $script:Make $body -Restart) -StopTo @('StopPending', 'Stopped') -StartTo @('StartPending', 'Running') -Pings @(1, 1, 0)
        $r.Calls | Should -Be @('Stop', 'Start')
        $r.Pings.Count | Should -Be 3
        $r.Pings[0] | Should -Match '-config [^ ]+\\Example-Sub-CA -ping'
        $r.Lines[-1] | Should -Be 'Result: fixed - the CA answers.'
        $r.Code | Should -Be 0
    }
    It 'the CA does not answer within 60 seconds: 30 pings, then one plain sentence and exit code 2' {
        $body = "`$changed = `$true`r`n`$why = Restart-CaService`r`nif (`$why) { Exit-Result 2 ('Result: stopped partway - ' + `$why) }`r`nExit-Result 0 'NOT REACHED'"
        $r = & $script:Run (& $script:Make $body -Restart) -Pings @(1)
        $r.Pings.Count | Should -Be 30
        $r.Lines[-1] | Should -Be 'Result: stopped partway - Certificate Services runs but the CA did not answer within 60 seconds; see the Application log (source CertificationAuthority).'
        $r.Code | Should -Be 2
        $r.Error | Should -BeNullOrEmpty
    }
    It 'the service does not stop within 60 seconds: no start is issued, the CA is not asked' {
        $body = "`$changed = `$true`r`n`$why = Restart-CaService`r`nif (`$why) { Exit-Result 2 ('Result: stopped partway - ' + `$why) }`r`nExit-Result 0 'NOT REACHED'"
        $r = & $script:Run (& $script:Make $body -Restart) -StopTo @('StopPending')
        $r.Calls | Should -Be @('Stop')
        $r.Pings.Count | Should -Be 0
        $r.Lines[-1] | Should -Match 'did not stop within 60 seconds \(state: StopPending\)'
        $r.Code | Should -Be 2
    }
    It 'the service does not reach Running within 60 seconds after the start: the CA is not asked' {
        $body = "`$changed = `$true`r`n`$why = Restart-CaService`r`nif (`$why) { Exit-Result 2 ('Result: stopped partway - ' + `$why) }`r`nExit-Result 0 'NOT REACHED'"
        $r = & $script:Run (& $script:Make $body -Restart) -StartTo @('Stopped')
        $r.Calls | Should -Be @('Stop', 'Start')
        $r.Pings.Count | Should -Be 0
        $r.Lines[-1] | Should -Match 'is Stopped, not Running, 60 seconds after the start'
        $r.Code | Should -Be 2
    }
    It 'the shared parts parse and use no Restart-Service and no Start-Service (both wait without a time limit)' {
        foreach ($t in @($script:CatalogResultBlock, $script:CatalogCaRestartBlock, $script:CatalogCaRunningCheck)) {
            $e = $null; [void][System.Management.Automation.Language.Parser]::ParseInput($t, [ref]$null, [ref]$e)
            @($e).Count | Should -Be 0
            $t | Should -Not -Match 'Restart-Service|Start-Service|Stop-Service'
        }
    }
}
