# FIX-7 V1-15: when a CA host resolves but does not accept RPC (TCP 135) from this computer, the run reads the state of Certificate
# Services another way: through the host's service manager, whose path is TCP 445 (one more port of a CA host proven by AD, read-only).
# With rights it can then say "the service runs; the path from this computer is blocked". Without rights, or when TCP 445 does not
# answer either, it says what was not read and why, never a guess. Fails on the old behaviour. Example names only (example.test).

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force

    # One CA read through Get-MspkiCAProperty with TCP 135 failing. $Smb is the status of TCP 445; $Service is what the service-state
    # reader answers (a hashtable as the reader returns it).
    $script:ReadCa = {
        param([string]$Tcp135 = 'Timeout', [string]$Smb = 'Pass', $Service = $null)
        InModuleScope MspkiHealthCheck -Parameters @{ T = $Tcp135; S = $Smb; V = $Service } {
            param($T, $S, $V)
            Reset-MspkiProbeCache
            [void](Initialize-MspkiRun -Parameters @{})
            $script:F7Ports = New-Object System.Collections.ArrayList; $script:F7Svc = $V; $script:F7T = $T; $script:F7S = $S; $script:F7SvcCalls = 0
            Mock Resolve-MspkiDnsName { [pscustomobject]@{ Status = 'Pass'; StatusCode = 'OK'; Addresses = @('192.0.2.10'); ElapsedMs = 1; Error = '' } }
            Mock Test-MspkiTcpPort {
                [void]$script:F7Ports.Add([int]$Port)
                $st = $(if ($Port -eq 135) { $script:F7T } else { $script:F7S })
                [pscustomobject]@{ Target = ('{0}:{1}' -f $HostName, $Port); Status = $st; StatusCode = $(if ($st -eq 'Pass') { 'OK' } elseif ($st -eq 'Timeout') { 'TIMEOUT' } else { 'TCP_FAIL' }); ElapsedMs = 5000; Error = $(if ($st -eq 'Pass') { '' } else { 'No TCP connection within 5000 ms.' }) }
            }
            Mock Invoke-MspkiTimeLimitedScript {
                $script:F7SvcCalls++
                if ($null -eq $script:F7Svc) { return [pscustomobject]@{ Completed = $true; TimedOut = $false; ElapsedMs = 40; Errors = @(); Output = @(@{ Read = $false; State = ''; Error = 'Cannot open Service Control Manager on computer. This operation might require other privileges.' }) } }
                return [pscustomobject]@{ Completed = $true; TimedOut = $false; ElapsedMs = 40; Errors = @(); Output = @($script:F7Svc) }
            }
            $ca = [pscustomobject]@{ Name = 'Example-Sub-CA2'; CommonName = 'Example-Sub-CA2'; DnsHostName = 'sub-ca02.corp.example.test'; Config = 'sub-ca02.corp.example.test\Example-Sub-CA2' }
            $r = Get-MspkiCAProperty -CA $ca -TimeoutSeconds 5
            [void](Complete-MspkiRun -Completed $true)
            [pscustomobject]@{ Finding = @($r.Findings)[0]; Ports = @($script:F7Ports); ServiceReads = $script:F7SvcCalls }
        }
    }
}

Describe 'V1-15: the service state when the CA host does not accept RPC from this computer' {
    It 'reads it through the service manager and says the service runs and the path is blocked' {
        $r = & $script:ReadCa -Service @{ Read = $true; State = 'Running'; Error = '' }
        $r.Ports | Should -Contain 445
        $r.ServiceReads | Should -BeGreaterThan 0
        $r.Finding.Status | Should -Be 'Fail'
        $r.Finding.Message | Should -Match 'Certificate Services runs on the CA host sub-ca02\.corp\.example\.test'
        $r.Finding.Message | Should -Match 'path .* is blocked'
        (@($r.Finding.Evidence) -join "`n") | Should -Match 'Running \(read from the host''s service manager'
        @($r.Finding.Sources) | Should -Contain 'CAHost:ServiceState'
    }
    It 'the diagnosis then ranks a firewall first, not a stopped service' {
        $r = & $script:ReadCa -Tcp135 'Fail' -Service @{ Read = $true; State = 'Running'; Error = '' }
        $d = InModuleScope MspkiHealthCheck -Parameters @{ F = $r.Finding } { param($F) Get-MspkiFindingDiagnosis -Finding $F -Recompute }
        [string]@($d.Causes)[0].Id | Should -Match 'firewall'
    }
    It 'ranks the path first also when TCP 135 was actively refused (a refusal alone would point at a stopped service)' {
        InModuleScope MspkiHealthCheck {
            $f = New-MspkiFinding -Category 'CA' -Target 'Example-Sub-CA2' -Endpoint 'sub-ca02.corp.example.test\Example-Sub-CA2' -Status 'Fail' -StatusCode 'TCP_FAIL' -Confidence 'Referenced' -Sources @('AD:EnrollmentServices', 'CA:GetCAProperty', 'CAHost:ServiceState') `
                -Message 'Certificate Services runs on the CA host sub-ca02.corp.example.test, but the host does not accept RPC connections (TCP 135) from this computer: the path from this computer to the CA is blocked.' `
                -Evidence @('TCP 135: Fail after 3 ms. No connection could be made because the target machine actively refused it')
            $d = Get-MspkiFindingDiagnosis -Finding $f -Recompute
            [string]@($d.Causes)[0].Id | Should -Be 'firewall'
        }
    }
    It 'says it was not read, and why, when the account has no rights there' {
        $r = & $script:ReadCa
        $r.Finding.Message | Should -Match 'does not accept RPC connections \(TCP 135\)'
        (@($r.Finding.Evidence) -join "`n") | Should -Match 'could not be read with this account'
    }
    It 'says a stopped service as read, and that TCP 135 belongs to Windows itself' {
        $r = & $script:ReadCa -Service @{ Read = $true; State = 'Stopped'; Error = '' }
        (@($r.Finding.Evidence) -join "`n") | Should -Match ': Stopped \(read'
        (@($r.Finding.Evidence) -join "`n") | Should -Match 'endpoint mapper'
    }
    It 'does not ask the service manager when TCP 445 does not answer either, and says so' {
        $r = & $script:ReadCa -Smb 'Timeout'
        $r.ServiceReads | Should -Be 0
        (@($r.Finding.Evidence) -join "`n") | Should -Match 'TCP 445 .* did not answer either'
    }
}
