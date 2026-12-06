# FIX-6 D2 (AUDIT-6A A6A-27): a Certificate Services that is starting, stopping or paused when the run reads it is reported as read
# ("starting"), Inferred, after one re-read; never "not running ... Confirmed" as if the CA were down.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
}

Describe 'A6A-27: a service in a pending or paused state' {
    It 'StartPending is a Warning, Inferred, that says "starting" and that it was read twice' {
        $d = InModuleScope MspkiHealthCheck { Get-MspkiCaRpcFailureDiagnosis -HResult '0x800706BA' -ElapsedMs 40 -HostName 'sub-ca01.corp.example.test' -CAName 'Example-Sub-CA' -ServiceState ([pscustomobject]@{ HostName = 'sub-ca01.corp.example.test'; Read = $true; Running = $false; State = 'StartPending'; FirstState = 'StartPending'; ReadTwice = $true }) }
        $d.Status | Should -Be 'Warning'
        $d.Confidence | Should -Be 'Inferred'
        $d.Message | Should -Match 'was starting'
        $d.Message | Should -Not -Match 'is not running'
        ($d.Evidence -join ' ') | Should -Match 'read twice'
    }
    It 'Paused says "paused"; Stopped stays a Fail, Confirmed' {
        $p = InModuleScope MspkiHealthCheck { Get-MspkiCaRpcFailureDiagnosis -HResult '0x800706BA' -ElapsedMs 40 -HostName 'sub-ca01.corp.example.test' -CAName 'Example-Sub-CA' -ServiceState ([pscustomobject]@{ HostName = 'sub-ca01.corp.example.test'; Read = $true; Running = $false; State = 'Paused' }) }
        $p.Message | Should -Match 'was paused'
        $p.Confidence | Should -Be 'Inferred'
        $s = InModuleScope MspkiHealthCheck { Get-MspkiCaRpcFailureDiagnosis -HResult '0x800706BA' -ElapsedMs 40 -HostName 'sub-ca01.corp.example.test' -CAName 'Example-Sub-CA' -ServiceState ([pscustomobject]@{ HostName = 'sub-ca01.corp.example.test'; Read = $true; Running = $false; State = 'Stopped' }) }
        $s.Status | Should -Be 'Fail'
        $s.Confidence | Should -Be 'Confirmed'
    }
    # FIX-7 (VERIFY-1 V1-07): this test searched the source for a comment; it reads the state now. StartPending first, Running 3 s later.
    It 'the state reader reads a pending state once more before it answers (StartPending, then Running)' {
        $s = InModuleScope MspkiHealthCheck {
            Reset-MspkiProbeCache
            [void](Initialize-MspkiRun -Parameters @{})
            $script:F7Answers = @(@{ Read = $true; State = 'StartPending'; Error = '' }, @{ Read = $true; State = 'Running'; Error = '' }); $script:F7I = 0; $script:F7Slept = 0
            Mock Start-Sleep { $script:F7Slept++ }
            Mock Invoke-MspkiTimeLimitedScript { $a = $script:F7Answers[[math]::Min($script:F7I, 1)]; $script:F7I++; [pscustomobject]@{ Completed = $true; TimedOut = $false; ElapsedMs = 30; Errors = @(); Output = @($a) } }
            $r = Get-MspkiCaServiceState -HostName 'sub-ca01.corp.example.test'
            [void](Complete-MspkiRun -Completed $true)
            [pscustomobject]@{ R = $r; Reads = $script:F7I; Slept = $script:F7Slept }
        }
        $s.Reads | Should -Be 2
        $s.Slept | Should -Be 1
        $s.R.FirstState | Should -Be 'StartPending'
        $s.R.State | Should -Be 'Running'
        $s.R.Running | Should -BeTrue
        $s.R.ReadTwice | Should -BeTrue
    }
    It 'a CA read that failed while the service was StartPending, then Running, is read again and succeeds (V1-07: the path B3 found broken)' {
        $r = InModuleScope MspkiHealthCheck {
            Reset-MspkiProbeCache
            [void](Initialize-MspkiRun -Parameters @{})
            $script:F7Svc = @(@{ Read = $true; State = 'StartPending'; Error = '' }, @{ Read = $true; State = 'Running'; Error = '' }); $script:F7S = 0; $script:F7C = 0
            Mock Resolve-MspkiDnsName { [pscustomobject]@{ Status = 'Pass'; StatusCode = 'OK'; Addresses = @('192.0.2.10'); ElapsedMs = 1; Error = '' } }
            Mock Test-MspkiTcpPort { [pscustomobject]@{ Status = 'Pass'; StatusCode = 'OK'; ElapsedMs = 1; Error = '' } }
            Mock Start-Sleep { }
            Mock Invoke-MspkiTimeLimitedScript {
                if ($ArgumentList.Count -ge 2 -and $ArgumentList[1] -is [hashtable]) {
                    $script:F7C++
                    $a = $(if ($script:F7C -eq 1) { @{ Values = @{}; Errors = @{}; Count = -1; Fatal = @{ HResult = '800706BA'; Message = 'The RPC server is unavailable.' }; Trace = @(@{ Name = 'CAType'; Id = 10; Index = 0; DataType = 1; ResultType = 'error'; Size = 0; ElapsedMs = 19; HResult = '800706BA' }) } }
                        else { @{ Values = @{ CAType = 1; CAName = 'Example-Sub-CA'; SanitizedCAName = 'Example-Sub-CA'; DnsName = 'sub-ca01.corp.example.test' }; Errors = @{}; Count = 0; Fatal = $null; Trace = @() } })
                    return [pscustomobject]@{ Completed = $true; TimedOut = $false; ElapsedMs = 25; Errors = @(); Output = @($a) }
                }
                $s = $script:F7Svc[[math]::Min($script:F7S, 1)]; $script:F7S++
                return [pscustomobject]@{ Completed = $true; TimedOut = $false; ElapsedMs = 30; Errors = @(); Output = @($s) }
            }
            $ca = [pscustomobject]@{ Name = 'Example-Sub-CA'; CommonName = 'Example-Sub-CA'; DnsHostName = 'sub-ca01.corp.example.test'; Config = 'sub-ca01.corp.example.test\Example-Sub-CA' }
            $x = Get-MspkiCAProperty -CA $ca -TimeoutSeconds 5
            [void](Complete-MspkiRun -Completed $true)
            [pscustomobject]@{ Finding = @($x.Findings)[0]; Data = $x.Data; CaReads = $script:F7C; SvcReads = $script:F7S }
        }
        $r.CaReads | Should -Be 2
        $r.SvcReads | Should -Be 2
        $r.Data | Should -Not -BeNullOrEmpty
        $r.Finding.StatusCode | Should -Not -Be 'PERMISSION_DENIED'
        (@($r.Finding.Evidence) -join ' ') | Should -Match 'second attempt'
    }
}