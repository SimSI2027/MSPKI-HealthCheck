# FIX-7 V1-18: a CA that is starting is reported as starting, not as a permission problem. Certificate Services says "Running" to the
# service manager a moment before its interface answers; a CA read in that window failed at once with "RPC server unavailable", and the
# administrator was told "the CA host turned down this account's request". Now such a quick failure is read once more after a short wait.
# Fails on the old behaviour. Example names only (example.test).

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force

    # One CA read through Get-MspkiCAProperty. The time-limited runner answers the CA reader with the next answer of $CaAnswers (the last
    # one repeats) and the service-state reader with $ServiceAnswer. Start-Sleep is recorded, not slept.
    $script:ReadCa = {
        param([object[]]$CaAnswers, $ServiceAnswer = $null)
        InModuleScope MspkiHealthCheck -Parameters @{ CaAnswers = $CaAnswers; ServiceAnswer = $ServiceAnswer } {
            param($CaAnswers, $ServiceAnswer)
            Reset-MspkiProbeCache
            [void](Initialize-MspkiRun -Parameters @{})
            $script:F7Calls = New-Object System.Collections.ArrayList
            $script:F7Ca = $CaAnswers; $script:F7Svc = $ServiceAnswer; $script:F7N = 0
            Mock Resolve-MspkiDnsName { [pscustomobject]@{ Status = 'Pass'; StatusCode = 'OK'; Addresses = @('192.0.2.10'); ElapsedMs = 1; Error = '' } }
            Mock Test-MspkiTcpPort { [pscustomobject]@{ Status = 'Pass'; StatusCode = 'OK'; ElapsedMs = 1; Error = '' } }
            Mock Start-Sleep { [void]$script:F7Calls.Add('Sleep') }
            Mock Invoke-MspkiTimeLimitedScript {
                $isCa = ($ArgumentList.Count -ge 2 -and $ArgumentList[1] -is [hashtable])
                [void]$script:F7Calls.Add($(if ($isCa) { 'CA' } else { 'Service' }))
                if ($isCa) {
                    $a = $script:F7Ca[[math]::Min($script:F7N, $script:F7Ca.Count - 1)]; $script:F7N++
                    return [pscustomobject]@{ Completed = $true; TimedOut = $false; ElapsedMs = 25; Errors = @(); Output = @($a) }
                }
                if ($null -eq $script:F7Svc) { return [pscustomobject]@{ Completed = $true; TimedOut = $false; ElapsedMs = 40; Errors = @(); Output = @(@{ Read = $false; State = ''; Error = 'Access is denied.' }) } }
                return [pscustomobject]@{ Completed = $true; TimedOut = $false; ElapsedMs = 40; Errors = @(); Output = @($script:F7Svc) }
            }
            $ca = [pscustomobject]@{ Name = 'Example-Sub-CA2'; CommonName = 'Example-Sub-CA2'; DnsHostName = 'sub-ca02.corp.example.test'; Config = 'sub-ca02.corp.example.test\Example-Sub-CA2' }
            $r = Get-MspkiCAProperty -CA $ca -TimeoutSeconds 5
            [void](Complete-MspkiRun -Completed $true)
            [pscustomobject]@{ Finding = @($r.Findings)[0]; Data = $r.Data; Calls = @($script:F7Calls) }
        }
    }
    $script:Fast = { @{ Values = @{}; Errors = @{}; Count = -1; Fatal = @{ HResult = '800706BA'; Message = 'The RPC server is unavailable.' }
            Trace = @(@{ Name = 'CAType'; Id = 10; Index = 0; DataType = 1; ResultType = 'error'; Size = 0; ElapsedMs = 19; HResult = '800706BA' }) } }
    $script:Ok = { @{ Values = @{ CAType = 1; CAName = 'Example-Sub-CA2'; SanitizedCAName = 'Example-Sub-CA2'; DnsName = 'sub-ca02.corp.example.test' }; Errors = @{}; Count = 0; Fatal = $null; Trace = @() } }
    $script:Running = @{ Read = $true; State = 'Running'; Error = '' }
}

Describe 'V1-18: a CA read in the moment after Certificate Services started' {
    It 'the administrator''s case: a quick "RPC unavailable" while the service runs is read again, and the CA that answers then is read, not "refused"' {
        $r = & $script:ReadCa -CaAnswers @((& $script:Fast), (& $script:Ok)) -ServiceAnswer $script:Running
        $r.Finding.StatusCode | Should -Be 'OK'
        $r.Finding.Status | Should -Be 'Information'
        $r.Finding.Message | Should -Not -Match 'turned down'
        $r.Data | Should -Not -BeNullOrEmpty
        ($r.Finding.Evidence -join "`n") | Should -Match 'second attempt[^\n]*answered'
        ($r.Finding.Evidence -join "`n") | Should -Match 'still starting'
        @($r.Calls | Where-Object { $_ -eq 'CA' }).Count | Should -Be 2
        @($r.Calls | Where-Object { $_ -eq 'Sleep' }).Count | Should -Be 1
        (InModuleScope MspkiHealthCheck { $script:MspkiCaStartRetryMs }) | Should -Be 3000
    }
    It 'the normal user''s case (service state not readable) is read again too' {
        $r = & $script:ReadCa -CaAnswers @((& $script:Fast), (& $script:Ok))
        $r.Finding.StatusCode | Should -Be 'OK'
        $r.Finding.Message | Should -Not -Match 'cannot tell'
    }
    It 'a real refusal stays a refusal, read twice, and the evidence says what the second attempt rules out' {
        $r = & $script:ReadCa -CaAnswers @((& $script:Fast), (& $script:Fast)) -ServiceAnswer $script:Running
        $r.Finding.StatusCode | Should -Be 'PERMISSION_DENIED'
        @($r.Calls | Where-Object { $_ -eq 'CA' }).Count | Should -Be 2
        ($r.Finding.Evidence -join "`n") | Should -Match 'second attempt'
        ($r.Finding.Evidence -join "`n") | Should -Match 'run the check again'
    }
    It 'a CA whose service is read as stopped is not read again (one CA read, no wait)' {
        $r = & $script:ReadCa -CaAnswers @((& $script:Fast), (& $script:Ok)) -ServiceAnswer @{ Read = $true; State = 'Stopped'; Error = '' }
        $r.Finding.StatusCode | Should -Be 'SERVICE_STOPPED'
        @($r.Calls | Where-Object { $_ -eq 'CA' }).Count | Should -Be 1
        @($r.Calls | Where-Object { $_ -eq 'Sleep' }).Count | Should -Be 0
    }
    It 'a CA that answers at once is read once, with no wait and no service read' {
        $r = & $script:ReadCa -CaAnswers @((& $script:Ok))
        $r.Finding.StatusCode | Should -Be 'OK'
        $r.Calls | Should -Be @('CA')
    }
}
