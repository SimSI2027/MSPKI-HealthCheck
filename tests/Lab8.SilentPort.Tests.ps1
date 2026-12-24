# Seen in the lab: four servers of the PKI answered on no web port. The run waited the whole time limit for each of them at the port, and then again for every standard web path on
# the same port: 80 of 140 seconds were spent waiting, and with a time limit of 30 seconds many minutes. A port that let no connection in is not asked a second time in the same run.
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    # The port question with the given outcome (as the network gives it), then a web address on that port. Returns the answer and how often the web server was asked.
    $script:Ask = {
        param([bool]$Silent = $true, [int]$WindowsError = 0, [int]$PortMs = 300, [int]$WebMs = 300, [switch]$Proxy, [string]$Url = 'http://sub-ca01.example.test/certsrv/', [switch]$NoPort)
        InModuleScope MspkiHealthCheck -Parameters @{ Silent = $Silent; PortMs = $PortMs; WebMs = $WebMs; Proxy = [bool]$Proxy; Url = $Url; NoPort = [bool]$NoPort; WindowsError = $WindowsError } {
            param($Silent, $PortMs, $WebMs, $Proxy, $Url, $NoPort, $WindowsError)
            Reset-MspkiProbeCache; $script:lab8Web = 0; $script:lab8Silent = $Silent; $script:lab8Err = $WindowsError
            Mock New-Object { $c = [pscustomobject]@{}; $c | Add-Member ScriptMethod BeginConnect { param($a, $b, $x, $y) 'pending' }; $c | Add-Member ScriptMethod EndConnect { param($a) if ($script:lab8Err) { throw [System.Net.Sockets.SocketException]::new($script:lab8Err) } }; $c | Add-Member ScriptMethod Close { }; $c } -ParameterFilter { [string]$TypeName -eq 'System.Net.Sockets.TcpClient' }
            Mock Wait-MspkiAsyncResult { if ($script:lab8Silent) { Start-Sleep -Milliseconds $TimeoutMs; $false } else { $true } }
            Mock Invoke-MspkiHttpRequest { $script:lab8Web++; [pscustomobject]@{ Answered = $false; FailStatus = 'Timeout'; Error = 'The operation has timed out'; StatusCode = 0; Location = ''; Server = ''; AuthSchemes = @(); ContentType = ''; Bytes = $null; TooLarge = $false; Late = ''; IisSubStatus = '' } }
            Mock Get-MspkiWebProbeOption { [pscustomobject]@{ UseSystemProxy = $Proxy; ProxyMode = 'test' } }
            $p = $null; if (-not $NoPort) { $p = Test-MspkiTcpPort -HostName 'sub-ca01.example.test' -Port 80 -TimeoutMs $PortMs }
            $r = Invoke-MspkiHttpGet -Url $Url -TimeoutMs $WebMs -MaxRedirects 0 -DiscardBody
            [pscustomobject]@{ Code = $r.Code; Error = $r.Error; Status = $r.HttpStatus; Asked = $script:lab8Web; Port = $p }
        }
    }
}
Describe 'a port that let no connection in is asked once per run' {
    It 'a web address on that port gets the answer of the port question, and says so' {
        $r = & $script:Ask; $r.Asked | Should -Be 0; $r.Code | Should -Be 'TIMEOUT'; $r.Status | Should -Be 0; $r.Error | Should -Match 'No TCP connection within \d+ ms.*asked once'
    }
    It 'it is asked when the port answered' { (& $script:Ask -Silent $false).Asked | Should -Be 1 }
    It 'it is asked when the port was not tried before' { (& $script:Ask -NoPort).Asked | Should -Be 1 }
    It 'it is asked when it is on another port' { (& $script:Ask -Url 'https://sub-ca01.example.test/certsrv/').Asked | Should -Be 1 }
    It 'it is asked when it may wait longer than the port question did' { (& $script:Ask -PortMs 200 -WebMs 900).Asked | Should -Be 1 }
    It 'it is asked when a proxy makes the connection' { (& $script:Ask -Proxy).Asked | Should -Be 1 }
}
Describe 'Windows gives up on a silent port after 21 seconds, before a long time limit' {
    # WSAETIMEDOUT (10060), as Windows reports it with a time limit of 30 seconds
    BeforeAll { $script:r = & $script:Ask -Silent $false -WindowsError 10060 -PortMs 30000 -WebMs 30000 }
    It 'the port is silent, like after a shorter time limit' { "$($r.Port.Status) $($r.Port.StatusCode) $($r.Port.Refused)" | Should -Be 'Timeout TIMEOUT False'; $r.Port.Error | Should -Match 'No TCP connection.*Windows' }
    It 'a web address on it is not waited for again' { $r.Asked | Should -Be 0; $r.Code | Should -Be 'TIMEOUT' }
    It 'a refused connection stays a failure' { $x = & $script:Ask -Silent $false -WindowsError 10061; "$($x.Port.Status) $($x.Port.StatusCode) $($x.Port.Refused)" | Should -Be 'Fail TCP_FAIL True' }
}
