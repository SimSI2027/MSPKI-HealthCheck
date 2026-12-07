# FIX-11 (owner decision F10-2 and the exit-code decision): RP-01, RP-19, RP-24 and RP-28 get RP-15's settle wait (up to 60 s, a read every
# 2 s, before anything is changed; up to 60 s for the final state after a start), and all five scripts end with the catalog's exit code:
# 0 = fixed or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway (the state before the change is in the backup).
# The catalog text is saved to TestDrive and run there as a script file (so that its "exit" ends only that script) against fakes of the
# service, IIS, certutil and appcmd commands, of Start-Sleep and Get-Date, and of the script's own web request. No service, IIS site,
# configuration or network is touched; the only files are in TestDrive.

BeforeDiscovery {
    # Key: the fake state the case is about (svc = the Windows service; site; pool:<name>). Down/Up: its stopped and running state names.
    $script:Cases = @(
        @{ Id = 'RP-01'; Key = 'svc'; Down = 'Stopped'; Up = 'Running'; Pending = @('StopPending', 'StartPending'); Params = @{}; Http = 200; Ping = 1; Bad = 200; PreThrow = 'Get-CimInstance'; PostThrow = 'certutil' }
        @{ Id = 'RP-15'; Key = 'pool:SCEP'; Down = 'Stopped'; Up = 'Started'; Pending = @('Stopping', 'Starting'); Params = @{}; Http = 200; Ping = 0; Bad = 503; PreThrow = 'Get-UrlStatus'; PostThrow = 'Get-UrlStatus:after' }
        @{ Id = 'RP-19'; Key = 'pool:OCSPISAPIAppPool'; Down = 'Stopped'; Up = 'Started'; Pending = @('Stopping', 'Starting'); Params = @{}; Http = 500; Ping = 0; Bad = 503; PreThrow = 'Get-UrlStatus'; PostThrow = 'Get-UrlStatus:after' }
        @{ Id = 'RP-24'; Key = 'site'; Down = 'Stopped'; Up = 'Started'; Pending = @('Stopping', 'Starting'); Params = @{ TestUrl = 'http://pki.example.test/pki/Example-Sub-CA.crl' }; Http = 200; Ping = 0; Bad = 404; PreThrow = 'Get-UrlStatus'; PostThrow = 'Get-UrlStatus:after' }
        @{ Id = 'RP-28'; Key = 'pool:WSEnrollmentServer'; Down = 'Stopped'; Up = 'Started'; Pending = @('Stopping', 'Starting'); Params = @{ HostName = 'cepces.example.test' }; Http = 401; Ping = 0; Bad = 503; PreThrow = 'Get-UrlStatus'; PostThrow = 'Get-UrlStatus:after' }
    )
    $script:Pending = @(foreach ($c in $script:Cases) { foreach ($p in $c.Pending) { $x = $c.Clone(); $x.State = $p; $x } })
    $script:Settle = @($script:Cases | Where-Object { $_.Id -ne 'RP-15' })   # RP-15's settle wait has its own tests (Fix10.Rp15States)
}

BeforeAll {
    $script:Root = Split-Path -Parent $PSScriptRoot
    $script:Refused = 'The service cannot accept control messages at this time. (Exception from HRESULT: 0x80070425)'
    $script:Entries = @{}
    foreach ($f in Get-ChildItem (Join-Path $script:Root 'src\Knowledge') -Filter 'FixScripts.*.psd1') { foreach ($e in @((Import-PowerShellDataFile $f.FullName).Entries)) { $script:Entries[[string]$e.Id] = $e } }
    # The catalog text of one entry as a script file. Its own web request and directory lookup are taken out (the fakes answer instead), and
    # appcmd.exe is replaced by a fake so that no IIS configuration backup is made on this computer.
    $script:Load = {
        param([string]$Id)
        $text = [string]$script:Entries[$Id].Script
        $errs = $null; $ast = [System.Management.Automation.Language.Parser]::ParseInput($text, [ref]$null, [ref]$errs)
        $fns = @($ast.FindAll({ param($a) $a -is [System.Management.Automation.Language.FunctionDefinitionAst] -and @('Get-UrlStatus', 'Get-AccountState') -contains $a.Name }, $true) | Sort-Object { $_.Extent.StartOffset } -Descending)
        foreach ($fn in $fns) { $text = $text.Remove($fn.Extent.StartOffset, $fn.Extent.EndOffset - $fn.Extent.StartOffset) }
        $text = $text.Replace('"$env:windir\system32\inetsrv\appcmd.exe"', 'Invoke-FakeAppcmd').Replace("Join-Path `$env:windir 'System32\inetsrv\appcmd.exe'", "'Invoke-FakeAppcmd'")
        if ($text -match 'inetsrv\\appcmd') { throw "$Id still names appcmd.exe" }
        $path = Join-Path $TestDrive ($Id + '.ps1')
        [System.IO.File]::WriteAllText($path, $text, (New-Object System.Text.UTF8Encoding($true)))
        $path
    }
    # States: key => the states read one after another (the last one stays). After: key => the same after a start of that key.
    # Refuse: keys whose start is refused (the state still changes to After). Throw: fake commands that fail ('<name>:after' only once
    # something was started). Missing: IIS paths that do not exist.
    $script:Run = {
        param([string]$Id, [hashtable]$States = @{}, [hashtable]$After = @{}, [hashtable]$Params = @{}, [string[]]$Refuse = @(), [string[]]$Throw = @(),
            [string[]]$Missing = @(), [int]$Http = 200, [int]$Ping = 0, [int[]]$PingSeq = @(), [string]$Mode = 'Auto', [switch]$NewBackupFolder)
        $path = & $script:Load $Id
        $refusedText = $script:Refused   # the fakes run below the catalog script, where $script: is that script's scope
        $fk11 = @{ Q = @{}; After = $After; Starts = New-Object System.Collections.ArrayList; Waits = 0; Last = @{}; Clock = [datetime]'2026-12-07T10:00:00'; PingQ = @($PingSeq); Pings = 0 }
        foreach ($k in $States.Keys) { $fk11.Q[$k] = @($States[$k]) }
        $dir = Join-Path $TestDrive ([guid]::NewGuid().ToString('N'))
        if (-not $NewBackupFolder) { [void][System.IO.Directory]::CreateDirectory($dir) }
        function Get-FakeDefault([string]$Key) { if ($Key -eq 'svc') { 'Running' } else { 'Started' } }
        function Step-Fake([string]$Key) {
            if (-not $fk11.Q.ContainsKey($Key)) { $fk11.Q[$Key] = @(Get-FakeDefault $Key) }
            $v = $fk11.Q[$Key][0]; if ($fk11.Q[$Key].Count -gt 1) { $fk11.Q[$Key] = @($fk11.Q[$Key] | Select-Object -Skip 1) }
            if ($v -eq 'Error') { throw $refusedText }
            $fk11.Last[$Key] = $v; $v
        }
        function Invoke-FakeStart([string]$Key) {
            if (@('Stopping', 'Starting', 'StopPending', 'StartPending') -contains $fk11.Last[$Key]) { throw $refusedText }   # as IIS and the service manager do
            [void]$fk11.Starts.Add($Key)
            $fk11.Q[$Key] = @(if ($fk11.After.ContainsKey($Key)) { $fk11.After[$Key] } else { Get-FakeDefault $Key })
            if ($Refuse -contains $Key) { throw $refusedText }
        }
        function Assert-FakeThrow([string]$Name) { if ($Throw -contains $Name -or ($Throw -contains ($Name + ':after') -and $fk11.Starts.Count -gt 0)) { throw ('fake failure of ' + $Name) } }
        function Import-Module { }
        function Test-Path { param([Parameter(Position = 0)]$Path, $LiteralPath, $PathType) if ([string]$Path -like 'IIS:*') { return ($Missing -notcontains [string]$Path) }; Microsoft.PowerShell.Management\Test-Path @PSBoundParameters }
        function Start-Sleep { param([int]$Seconds) if ($Seconds -eq 2) { $fk11.Waits++ } }
        function Get-Date { $fk11.Clock = $fk11.Clock.AddSeconds(1); $fk11.Clock }
        function Get-Service { param([Parameter(Position = 0)][string]$Name)
            Assert-FakeThrow 'Get-Service'
            $o = [pscustomobject]@{ Name = $Name; Status = (Step-Fake 'svc') }
            $o | Add-Member -MemberType ScriptMethod -Name Start -Value { Invoke-FakeStart 'svc' }
            $o }
        function Start-Service { param([Parameter(Position = 0)]$Name) Invoke-FakeStart 'svc' }
        function Get-CimInstance { param($ClassName, $Filter) Assert-FakeThrow 'Get-CimInstance'; [pscustomobject]@{ StartMode = $Mode } }
        function Get-ItemProperty { param([Parameter(Position = 0)]$Path, $Name) if ([string]$Path -like 'HKLM:*') { return [pscustomobject]@{ Active = 'Example-Sub-CA' } }; [pscustomobject]@{ identityType = 'ApplicationPoolIdentity'; userName = '' } }
        function Set-ItemProperty { [void]$fk11.Starts.Add('credential') }
        function Get-Item { param([Parameter(Position = 0)]$Path) if ([string]$Path -like 'IIS:*') { return [pscustomobject]@{ applicationPool = 'DefaultAppPool' } }; Microsoft.PowerShell.Management\Get-Item -Path $Path }
        function Get-WebAppPoolState { param($Name) [pscustomobject]@{ Value = (Step-Fake ('pool:' + $Name)) } }
        function Get-WebsiteState { param($Name) [pscustomobject]@{ Value = (Step-Fake 'site') } }
        function Start-WebAppPool { param($Name) Invoke-FakeStart ('pool:' + $Name) }
        function Start-Website { param($Name) Invoke-FakeStart 'site' }
        function Restart-WebAppPool { param($Name) [void]$fk11.Starts.Add('recycle:' + $Name) }
        function Get-WebApplication { param($Site) @([pscustomobject]@{ path = '/Example-Sub-CA_CES_Kerberos'; applicationPool = 'WSEnrollmentServer' }, [pscustomobject]@{ path = '/ADPolicyProvider_CEP_Kerberos'; applicationPool = 'WSEnrollmentPolicyServer' }) }
        function Invoke-FakeAppcmd { $global:LASTEXITCODE = 0 }
        function sc.exe { 'SERVICE_NAME: CertSvc' }
        function certutil { Assert-FakeThrow 'certutil'; $fk11.Pings++; $v = $Ping; if ($fk11.PingQ.Count -gt 0) { $v = $fk11.PingQ[0]; if ($fk11.PingQ.Count -gt 1) { $fk11.PingQ = @($fk11.PingQ | Select-Object -Skip 1) } }; $global:LASTEXITCODE = $v; 'CertUtil: -ping command completed.' }
        function Get-UrlStatus([string]$Url) { Assert-FakeThrow 'Get-UrlStatus'; $Http }
        $global:LASTEXITCODE = -99
        $out = New-Object System.Collections.ArrayList; $err = ''
        try { & $path @Params -BackupPath $dir | ForEach-Object { [void]$out.Add([string]$_) } } catch { $err = [string]$_ }
        $code = $global:LASTEXITCODE
        [pscustomobject]@{ Lines = @($out); All = ((@($out) + $err) -join "`n"); Result = @($out | Where-Object { $_ -like 'Result:*' }); Starts = @($fk11.Starts); Waits = $fk11.Waits; Pings = $fk11.Pings
            Error = $err; Code = $code; Folder = (Microsoft.PowerShell.Management\Test-Path -LiteralPath $dir); Backup = $dir }
    }
}

Describe 'FIX-11: the exit code of the five scripts (0 fixed or nothing to do, 1 not fixed and nothing changed, 2 stopped partway)' {
    It '<Id>: says so in its header, next to the outcomes it prints' -ForEach $script:Cases {
        [string]$script:Entries[$Id].Script | Should -Match '(?m)^Exit code: 0 = fixed, or nothing to do; 1 = not fixed, nothing was changed; 2 = stopped partway'
    }
    It '<Id>: stopped and settled: started, "Result: fixed", exit code 0' -ForEach $script:Cases {
        $r = & $script:Run $Id -States @{ $Key = @($Down) } -Params $Params -Http $Http -Ping 0
        $r.Error | Should -BeNullOrEmpty
        $r.Starts | Should -Contain $Key
        $r.Result.Count | Should -Be 1
        $r.Result[0] | Should -Match '^Result: fixed'
        $r.Code | Should -Be 0
    }
    It '<Id>: already running: "Result: nothing to do", no backup folder, exit code 0' -ForEach $script:Cases {
        $r = & $script:Run $Id -Params $Params -Http $Http -NewBackupFolder
        $r.Error | Should -BeNullOrEmpty
        $r.Starts.Count | Should -Be 0
        $r.Folder | Should -BeFalse
        $r.Result[0] | Should -Match '^Result: nothing to do'
        $r.Code | Should -Be 0
    }
    It '<Id>: a check after the start that fails: "Result: stopped partway", exit code 2' -ForEach $script:Cases {
        $r = & $script:Run $Id -States @{ $Key = @($Down) } -Params $Params -Http $Bad -Ping $Ping
        $r.Error | Should -BeNullOrEmpty
        $r.Starts | Should -Contain $Key
        $r.Result.Count | Should -Be 1
        $r.Result[0] | Should -Match '^Result: stopped partway - '
        $r.Code | Should -Be 2
    }
    It '<Id>: an unexpected error before anything is started: one "Result: not fixed" line, nothing started, exit code 1' -ForEach $script:Cases {
        $r = & $script:Run $Id -States @{ $Key = @($Down) } -Params $Params -Http $Http -Throw @($PreThrow)
        $r.Error | Should -BeNullOrEmpty
        $r.Starts.Count | Should -Be 0
        $r.Result.Count | Should -Be 1
        $r.Result[0] | Should -Match '^Result: not fixed - .*Nothing was changed'
        $r.Code | Should -Be 1
    }
    It '<Id>: an unexpected error after a start: one "Result: stopped partway" line naming the backup folder, exit code 2' -ForEach $script:Cases {
        $r = & $script:Run $Id -States @{ $Key = @($Down) } -Params $Params -Http $Http -Throw @($PostThrow)
        $r.Error | Should -BeNullOrEmpty
        $r.Starts | Should -Contain $Key
        $r.Result.Count | Should -Be 1
        $r.Result[0] | Should -Match '^Result: stopped partway - '
        $r.Result[0] | Should -Match ([regex]::Escape($r.Backup))
        $r.Code | Should -Be 2
    }
    It '<Id>: a refusal in the precheck: exit code 1, nothing started' -ForEach $script:Cases {
        $missing = $(if ($Id -eq 'RP-28') { @('IIS:\Sites\Default Web Site') } elseif ($Key -like 'pool:*') { @('IIS:\AppPools\' + $Key.Substring(5)) } else { @('IIS:\Sites\Default Web Site') })
        $r = & $script:Run $Id -States @{ $Key = @($Down) } -Params $Params -Http $Http -Missing $missing -Mode $(if ($Id -eq 'RP-01') { 'Disabled' } else { 'Auto' })
        $r.Error | Should -BeNullOrEmpty
        $r.Starts.Count | Should -Be 0
        $r.Result.Count | Should -Be 1
        $r.Result[0] | Should -Match '^Result: not fixed - '
        $r.Code | Should -Be 1
    }
}

Describe 'FIX-11 (F10-2): RP-01, RP-19, RP-24 and RP-28 wait for a settled state before they change anything' {
    It '<Id>: a <Key> that stays <State>: reads every 2 s for 60 s, one "not fixed" sentence, no backup folder, nothing started, exit code 1' -ForEach $script:Pending {
        if ($Id -eq 'RP-15') { Set-ItResult -Skipped -Because 'RP-15 has the same tests in Fix10.Rp15States (its exit code is tested above)'; return }
        $r = & $script:Run $Id -States @{ $Key = @($State) } -Params $Params -Http $Http -NewBackupFolder
        $r.Error | Should -BeNullOrEmpty
        $r.Starts.Count | Should -Be 0
        $r.Folder | Should -BeFalse
        $r.Waits | Should -Be 30
        $r.Lines.Count | Should -Be 1
        $r.Lines[0] | Should -Match ('^Result: not fixed - .*' + $State + '.*nothing was changed')
        $r.Code | Should -Be 1
    }
    It '<Id>: a <Key> that finishes stopping is then started: fixed, exit code 0' -ForEach $script:Settle {
        $r = & $script:Run $Id -States @{ $Key = @($Pending[0], $Pending[0], $Down) } -Params $Params -Http $Http
        $r.Error | Should -BeNullOrEmpty
        $r.Starts | Should -Contain $Key
        $r.Waits | Should -BeGreaterOrEqual 1   # RP-01's existence check takes the first state read
        $r.Result[0] | Should -Match '^Result: fixed'
        $r.Code | Should -Be 0
    }
    It '<Id>: a <Key> that finishes starting by itself: nothing to do, exit code 0' -ForEach $script:Settle {
        $r = & $script:Run $Id -States @{ $Key = @($Pending[1], $Up) } -Params $Params -Http $Http
        $r.Starts.Count | Should -Be 0
        $r.Result[0] | Should -Match '^Result: nothing to do'
        $r.Code | Should -Be 0
    }
    It '<Id>: a state that cannot be read counts as not settled: nothing is changed and no raw error is shown' -ForEach @($script:Settle | Where-Object { $_.Key -ne 'svc' }) {
        $r = & $script:Run $Id -States @{ $Key = @('Error') } -Params $Params -Http $Http -NewBackupFolder
        $r.Error | Should -BeNullOrEmpty
        $r.Starts.Count | Should -Be 0
        $r.All | Should -Not -Match '0x8|HRESULT|control messages'
        $r.Result[0] | Should -Match 'nothing was changed'
        $r.Code | Should -Be 1
    }
    It 'RP-19: a web site that stays Stopping: nothing is changed, exit code 1' {
        $r = & $script:Run 'RP-19' -States @{ 'pool:OCSPISAPIAppPool' = @('Stopped'); site = @('Stopping') } -Http 500 -NewBackupFolder
        $r.Starts.Count | Should -Be 0
        $r.Folder | Should -BeFalse
        $r.Result[0] | Should -Match '^Result: not fixed - the web site Default Web Site .*nothing was changed'
        $r.Code | Should -Be 1
    }
    It 'RP-24: a web service (W3SVC) that stays StopPending: nothing is changed, exit code 1' {
        $r = & $script:Run 'RP-24' -States @{ svc = @('StopPending'); site = @('Stopped') } -Params @{ TestUrl = 'http://pki.example.test/pki/Example-Sub-CA.crl' } -NewBackupFolder
        $r.Starts.Count | Should -Be 0
        $r.Folder | Should -BeFalse
        $r.Waits | Should -Be 30
        $r.Result[0] | Should -Match '^Result: not fixed - .*W3SVC.*StopPending.*nothing was changed'
        $r.Code | Should -Be 1
    }
    It 'RP-24: an application pool that stays Stopping: nothing is changed, exit code 1' {
        $r = & $script:Run 'RP-24' -States @{ 'pool:DefaultAppPool' = @('Stopping') } -Params @{ TestUrl = 'http://pki.example.test/pki/Example-Sub-CA.crl' } -NewBackupFolder
        $r.Starts.Count | Should -Be 0
        $r.Result[0] | Should -Match '^Result: not fixed - .*DefaultAppPool.*Stopping.*nothing was changed'
        $r.Code | Should -Be 1
    }
    It 'RP-24: web service stopped and the site unreadable until it runs: the service first, then the site once settled; fixed' {
        $r = & $script:Run 'RP-24' -States @{ svc = @('Stopped'); site = @('Error', 'Stopping', 'Stopped') } -Params @{ TestUrl = 'http://pki.example.test/pki/Example-Sub-CA.crl' }
        $r.Error | Should -BeNullOrEmpty
        $r.Starts | Should -Be @('svc', 'site')
        $r.Result[0] | Should -Match '^Result: fixed'
        $r.Code | Should -Be 0
    }
    It 'RP-28: the second pool still Stopping: nothing is changed, exit code 1' {
        $r = & $script:Run 'RP-28' -States @{ 'pool:WSEnrollmentServer' = @('Stopped'); 'pool:WSEnrollmentPolicyServer' = @('Stopping') } -Params @{ HostName = 'cepces.example.test' } -Http 401 -NewBackupFolder
        $r.Starts.Count | Should -Be 0
        $r.Folder | Should -BeFalse
        $r.Result[0] | Should -Match '^Result: not fixed - .*WSEnrollmentPolicyServer.*Stopping.*nothing was changed'
        $r.Code | Should -Be 1
    }
    It 'RP-28: the site still Starting: nothing is changed, exit code 1' {
        $r = & $script:Run 'RP-28' -States @{ site = @('Starting'); 'pool:WSEnrollmentServer' = @('Stopped') } -Params @{ HostName = 'cepces.example.test' } -Http 401 -NewBackupFolder
        $r.Starts.Count | Should -Be 0
        $r.Result[0] | Should -Match '^Result: not fixed - .*web site.*Starting.*nothing was changed'
        $r.Code | Should -Be 1
    }
    It 'RP-01: the CA answers a few seconds after its service runs: the script asks again until it answers, then says fixed (FIX-11 live finding)' {
        $r = & $script:Run 'RP-01' -States @{ svc = @('Stopped') } -PingSeq @(1, 1, 0)
        $r.Error | Should -BeNullOrEmpty
        $r.Pings | Should -Be 3
        $r.Result.Count | Should -Be 1
        $r.Result[0] | Should -Match '^Result: fixed'
        $r.Code | Should -Be 0
    }
    It 'RP-01: a CA that never answers: asked for 60 s (30 times), then stopped partway, exit code 2' {
        $r = & $script:Run 'RP-01' -States @{ svc = @('Stopped') } -Ping 1
        $r.Pings | Should -Be 30
        $r.Result[0] | Should -Match '^Result: stopped partway - CertSvc runs but the CA does not answer'
        $r.Code | Should -Be 2
    }
    It 'RP-28 -Recycle: running pools are restarted, then waited for; fixed, exit code 0' {
        $p = @{ HostName = 'cepces.example.test'; Recycle = $true }
        $r = & $script:Run 'RP-28' -Params $p -Http 401
        $r.Error | Should -BeNullOrEmpty
        $r.Starts | Should -Be @('recycle:WSEnrollmentServer', 'recycle:WSEnrollmentPolicyServer')
        $r.Result[0] | Should -Match '^Result: fixed'
        $r.Code | Should -Be 0
    }
    It 'RP-28: everything runs but an address fails and nothing was started: not fixed, nothing changed, exit code 1' {
        $r = & $script:Run 'RP-28' -Params @{ HostName = 'cepces.example.test' } -Http 503
        $r.Starts.Count | Should -Be 0
        $r.Result[0] | Should -Match '^Result: not fixed - .*nothing was changed'
        $r.Code | Should -Be 1
    }
}

Describe 'FIX-11 (F10-2): after a start the four scripts wait up to 60 s for the final state and report it' {
    It '<Id>: waits while the <Key> is still starting, then says fixed' -ForEach $script:Settle {
        $r = & $script:Run $Id -States @{ $Key = @($Down) } -After @{ $Key = @($Pending[1], $Pending[1], $Pending[1], $Up) } -Params $Params -Http $Http
        $r.Error | Should -BeNullOrEmpty
        $r.Waits | Should -BeGreaterOrEqual 3
        $r.Result[0] | Should -Match '^Result: fixed'
        $r.Code | Should -Be 0
    }
    It '<Id>: a start that never reaches its final state: 60 s, one "stopped partway" line with the state, exit code 2' -ForEach $script:Cases {
        $r = & $script:Run $Id -States @{ $Key = @($Down) } -After @{ $Key = @($Pending[1]) } -Params $Params -Http $Http
        $r.Error | Should -BeNullOrEmpty
        $r.Starts | Should -Contain $Key
        $r.Waits | Should -BeGreaterOrEqual 30
        $r.Result.Count | Should -Be 1
        $r.Result[0] | Should -Match ('^Result: stopped partway - .*' + $Pending[1])
        $r.Code | Should -Be 2
    }
    It '<Id>: a start that is refused: no raw error reaches the user; the state read after it decides' -ForEach $script:Settle {
        $r = & $script:Run $Id -States @{ $Key = @($Down) } -After @{ $Key = @($Pending[1], $Up) } -Refuse @($Key) -Params $Params -Http $Http
        $r.Error | Should -BeNullOrEmpty
        $r.All | Should -Not -Match '0x8|HRESULT|control messages'
        $r.Result[0] | Should -Match '^Result: fixed'
        $r.Code | Should -Be 0
    }
}
