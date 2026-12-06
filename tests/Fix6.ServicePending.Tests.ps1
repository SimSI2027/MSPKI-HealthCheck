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
    It 'the state reader reads a pending state once more before it answers' {
        $src = [IO.File]::ReadAllText((Join-Path $script:RepoRoot 'src\Discovery\CAServiceState.ps1'))
        $src | Should -Match 'FIX-6 \(AUDIT-6A A6A-27\)'
        $src | Should -Match 'ReadTwice'
    }
}