# FIX-1 item 1.1 (PD-1, PD-9, AUDIT-5 A5-04): a CA that cannot be read. The product keeps apart: access refused, CA service not running
# or not answering, host unreachable. When the evidence cannot tell them apart it says so (CA_NO_ANSWER, cause unknown) and never claims
# "this account was turned down" or "not a CA outage". The lab shape (generic names): a quick 0x800706BA after TCP 135 answered was a
# stopped CA service on one host and a real DCOM refusal on the other, for the same account, in the same run.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    foreach ($f in 'GuiModel.ps1', 'GuiView.ps1') { . (Join-Path $script:RepoRoot ('src\Gui\' + $f)) }
    . (Join-Path $PSScriptRoot 'Batch2Fixture.ps1')

    # One CA read through Get-MspkiCAProperty. The time-limited runner is the only thing mocked: it answers the CA reader (its second
    # argument is the property table) with $CaAnswer and anything else (the service-state reader) with $ServiceAnswer.
    $script:ReadCa = {
        param([hashtable]$CaAnswer, $ServiceAnswer = $null, [int]$ElapsedMs = 30, [switch]$TimedOut)
        InModuleScope MspkiHealthCheck -Parameters @{ CaAnswer = $CaAnswer; ServiceAnswer = $ServiceAnswer; ElapsedMs = $ElapsedMs; TimedOut = [bool]$TimedOut } {
            param($CaAnswer, $ServiceAnswer, $ElapsedMs, $TimedOut)
            Reset-MspkiProbeCache
            [void](Initialize-MspkiRun -Parameters @{})
            $script:Fix1Calls = New-Object System.Collections.ArrayList
            $script:Fix1Ca = $CaAnswer; $script:Fix1Svc = $ServiceAnswer; $script:Fix1Ms = $ElapsedMs; $script:Fix1TimedOut = $TimedOut
            Mock Resolve-MspkiDnsName { [pscustomobject]@{ Status = 'Pass'; StatusCode = 'OK'; Addresses = @('192.0.2.10'); ElapsedMs = 1; Error = '' } }
            Mock Test-MspkiTcpPort { [pscustomobject]@{ Status = 'Pass'; StatusCode = 'OK'; ElapsedMs = 1; Error = '' } }
            Mock Invoke-MspkiTimeLimitedScript {
                $isCa = ($ArgumentList.Count -ge 2 -and $ArgumentList[1] -is [hashtable])
                [void]$script:Fix1Calls.Add($(if ($isCa) { 'CA' } else { 'Service:' + [string]$ArgumentList[0] }))
                if ($isCa) {
                    if ($script:Fix1TimedOut) { return [pscustomobject]@{ Completed = $false; TimedOut = $true; ElapsedMs = 20000; Errors = @(); Output = @() } }
                    return [pscustomobject]@{ Completed = $true; TimedOut = $false; ElapsedMs = $script:Fix1Ms; Errors = @(); Output = @($script:Fix1Ca) }
                }
                if ($null -eq $script:Fix1Svc) { return [pscustomobject]@{ Completed = $true; TimedOut = $false; ElapsedMs = 40; Errors = @(); Output = @(@{ Read = $false; State = ''; Error = 'Cannot find any service with service name ''CertSvc''.' }) } }
                return [pscustomobject]@{ Completed = $true; TimedOut = $false; ElapsedMs = 40; Errors = @(); Output = @($script:Fix1Svc) }
            }
            $ca = [pscustomobject]@{ Name = 'Example-Sub-CA'; CommonName = 'Example-Sub-CA'; DnsHostName = 'sub-ca01.corp.example.test'; Config = 'sub-ca01.corp.example.test\Example-Sub-CA' }
            $r = Get-MspkiCAProperty -CA $ca -TimeoutSeconds 5
            $ri = Complete-MspkiRun -Completed $true
            [pscustomobject]@{ Finding = @($r.Findings)[0]; Data = $r.Data; Calls = @($script:Fix1Calls); Methods = @($script:MspkiRun.Methods) }
        }
    }
    $script:Fast = { param([int]$Ms = 9) @{ Values = @{}; Errors = @{}; Count = -1; Fatal = @{ HResult = '800706BA'; Message = 'The RPC server is unavailable.' }
            Trace = @(@{ Name = 'CAType'; Id = 10; Index = 0; DataType = 1; ResultType = 'error'; Size = 0; ElapsedMs = $Ms; HResult = '800706BA' }) } }
}

Describe 'A quick "RPC server unavailable" from a CA host: refused, service stopped, or unknown' {
    It 'says the cause is unknown when the service state could not be read (the lab''s stopped CA, normal user)' {
        $r = & $script:ReadCa -CaAnswer (& $script:Fast)
        $f = $r.Finding
        $f.StatusCode | Should -Be 'CA_NO_ANSWER'
        $f.Status | Should -Be 'Warning'
        $f.Confidence | Should -Not -Be 'Confirmed'
        $f.Message | Should -Not -Match 'turned down this account'
        $f.Message | Should -Not -Match 'not a network or CA outage'
        $f.Message | Should -Match 'cannot tell|could not tell|not known'
        ($f.Evidence -join "`n") | Should -Match 'service state[^\n]*could not be read'
        ($f.Notes + ' ' + $f.Remediation) | Should -Not -Match 'not a network or CA outage'
    }

    It 'asks only the CA host for the state of Certificate Services, once, and only after the CA read failed' {
        $r = & $script:ReadCa -CaAnswer (& $script:Fast)
        @($r.Calls | Where-Object { $_ -like 'Service:*' }) | Should -Be @('Service:sub-ca01.corp.example.test')
        $r.Calls[0] | Should -Be 'CA'
    }

    It 'reports a stopped CA service as Confirmed (SERVICE_STOPPED, Fail) when the account could read the service state (the lab''s stopped CA, administrator)' {
        $r = & $script:ReadCa -CaAnswer (& $script:Fast) -ServiceAnswer @{ Read = $true; State = 'Stopped'; Error = '' }
        $f = $r.Finding
        $f.StatusCode | Should -Be 'SERVICE_STOPPED'
        $f.Status | Should -Be 'Fail'
        $f.Confidence | Should -Be 'Confirmed'
        $f.Severity | Should -Be 'High'
        $f.Message | Should -Match 'not running'
        $f.Message | Should -Not -Match 'turned down this account'
        ($f.Evidence -join "`n") | Should -Match 'Stopped'
        $f.Sources | Should -Contain 'CAHost:ServiceState'
    }

    It 'keeps "refused" (Inferred) only when the service is known to be running, and never adds "not a CA outage" without that proof' {
        $r = & $script:ReadCa -CaAnswer (& $script:Fast) -ServiceAnswer @{ Read = $true; State = 'Running'; Error = '' }
        $f = $r.Finding
        $f.StatusCode | Should -Be 'PERMISSION_DENIED'
        $f.Status | Should -Be 'Skipped'
        $f.Confidence | Should -Be 'Inferred'
        $f.Message | Should -Match 'turned down this account'
        ($f.Evidence -join "`n") | Should -Match 'Certificate Services[^\n]*Running'
    }

    It 'records a method outcome of the same class as the finding, never "Unreachable" beside "refused" (A5-04, PD-9)' {
        $refused = & $script:ReadCa -CaAnswer (& $script:Fast) -ServiceAnswer @{ Read = $true; State = 'Running'; Error = '' }
        @($refused.Methods | Where-Object { $_.Method -eq 'CA:GetCAProperty' })[0].Outcome | Should -Be 'PermissionDenied'
        $stopped = & $script:ReadCa -CaAnswer (& $script:Fast) -ServiceAnswer @{ Read = $true; State = 'Stopped'; Error = '' }
        @($stopped.Methods | Where-Object { $_.Method -eq 'CA:GetCAProperty' })[0].Outcome | Should -Be 'ServiceStopped'
        $unknown = & $script:ReadCa -CaAnswer (& $script:Fast)
        @($unknown.Methods | Where-Object { $_.Method -eq 'CA:GetCAProperty' })[0].Outcome | Should -Be 'NoAnswer'
    }

    It 'reports a stopped service as such also when the CA call was slow or timed out' {
        $slow = & $script:ReadCa -CaAnswer (& $script:Fast 21000) -ElapsedMs 21000 -ServiceAnswer @{ Read = $true; State = 'Stopped'; Error = '' }
        $slow.Finding.StatusCode | Should -Be 'SERVICE_STOPPED'
        $to = & $script:ReadCa -CaAnswer @{} -TimedOut -ServiceAnswer @{ Read = $true; State = 'Stopped'; Error = '' }
        $to.Finding.StatusCode | Should -Be 'SERVICE_STOPPED'
    }

    It 'keeps a slow failure with a running service as "not answering" (RPC_FAIL), with the service state as evidence' {
        $r = & $script:ReadCa -CaAnswer (& $script:Fast 21000) -ElapsedMs 21000 -ServiceAnswer @{ Read = $true; State = 'Running'; Error = '' }
        $r.Finding.StatusCode | Should -Be 'RPC_FAIL'
        ($r.Finding.Evidence -join "`n") | Should -Match 'Certificate Services[^\n]*Running'
    }

    It 'does not ask for the service state when the CA itself said "access denied" (a proven refusal)' {
        $r = & $script:ReadCa -CaAnswer @{ Values = @{}; Errors = @{}; Count = -1; Fatal = @{ HResult = '80070005'; Message = 'Access is denied.' } }
        $r.Finding.StatusCode | Should -Be 'PERMISSION_DENIED'
        @($r.Calls | Where-Object { $_ -like 'Service:*' }).Count | Should -Be 0
    }
}

Describe 'The service-state reader' {
    It 'is a read-only in-box query of one named service on one host (static check)' {
        $text = Get-Content -LiteralPath (Join-Path $script:RepoRoot 'src\Discovery\CAServiceState.ps1') -Raw
        $text | Should -Match 'Get-Service'
        $text | Should -Not -Match '(?i)\b(Start|Stop|Restart|Set|Suspend|Resume|New|Remove)-Service\b'
        $text | Should -Not -Match '(?i)Invoke-Command|Enter-PSSession|New-PSSession|Invoke-WmiMethod|Invoke-CimMethod|sc\.exe'
    }

    It 'turns any failure of the query into "not read", never into a state' {
        InModuleScope MspkiHealthCheck {
            Reset-MspkiProbeCache
            Mock Invoke-MspkiTimeLimitedScript { [pscustomobject]@{ Completed = $false; TimedOut = $true; ElapsedMs = 30000; Errors = @(); Output = @() } }
            $s = Get-MspkiCaServiceState -HostName 'sub-ca01.corp.example.test'
            $s.Read | Should -BeFalse
            $s.State | Should -Be ''
            $s.Detail | Should -Match 'no answer'
            Mock Invoke-MspkiTimeLimitedScript { [pscustomobject]@{ Completed = $true; TimedOut = $false; ElapsedMs = 5; Errors = @(); Output = @(@{ Values = @{}; Fatal = @{ HResult = '800706BA' } }) } }
            Reset-MspkiProbeCache
            (Get-MspkiCaServiceState -HostName 'sub-ca01.corp.example.test').Read | Should -BeFalse
        }
    }
}

Describe 'Diagnosis of an unread CA' {
    BeforeAll {
        $script:NewCa = {
            param([string]$Code, [string]$Status, [string]$Msg, [string[]]$Ev = @())
            New-MspkiFinding -Category 'CA' -Target 'Example-Sub-CA' -Status $Status -StatusCode $Code -Sources @('AD:EnrollmentServices', 'CA:GetCAProperty') -Message $Msg -Evidence $Ev -RelatedCA 'Example-Sub-CA'
        }
    }
    It 'lists "service not running" and "this account is refused" as causes of CA_NO_ANSWER, and calls neither "most likely" without evidence' {
        $d = Get-MspkiFindingDiagnosis -Finding (& $script:NewCa 'CA_NO_ANSWER' 'Warning' 'The CA Example-Sub-CA on sub-ca01.corp.example.test could not be read, and this run cannot tell why.')
        $d.Topic | Should -Be 'CA_NO_ANSWER'
        $ids = @($d.Causes | ForEach-Object { $_.Id })
        $ids | Should -Contain 'certsvc-not-running'
        $ids | Should -Contain 'dcom-refused'
        $d.Basis | Should -Be 'Typical'
        @($d.Causes | Where-Object { $_.Likelihood -eq 'Most likely' }).Count | Should -Be 0
    }
    It 'gives a stopped service its own topic with "start the service" as an owner action' {
        $d = Get-MspkiFindingDiagnosis -Finding (& $script:NewCa 'SERVICE_STOPPED' 'Fail' 'Certificate Services on the CA host sub-ca01.corp.example.test is not running (state: Stopped), so the CA Example-Sub-CA was not read.')
        $d.Topic | Should -Be 'CA_SERVICE_STOPPED'
        $d.Verdict | Should -Be 'Act now'
        (@($d.Causes | ForEach-Object { $_.Fix }) -join ' ') | Should -Match 'Start'
    }
    It 'no longer tells the reader of a refusal that "the network and the CA service are fine"' {
        $d = Get-MspkiFindingDiagnosis -Finding (& $script:NewCa 'PERMISSION_DENIED' 'Skipped' 'The CA host sub-ca01.corp.example.test turned down this account''s request to read the CA, so the CA was not read.')
        $d.Topic | Should -Be 'RPC_ACCESS_DENIED'
        $d.Summary | Should -Not -Match 'the CA service are fine|CA service is fine'
    }
}

Describe 'Coverage and the window say the same as the finding' {
    It 'gives the coverage model a reason per class: refused, service not running, cause unknown' {
        $mk = { param($Code, $Status) @(& $script:FullFindings) + @((& $script:F 'X1' 'CA' $Status $Code 'Example Issuing CA' 'x' @('AD:EnrollmentServices', 'CA:GetCAProperty'))) }
        $unknown = @((& $script:Cov (& $mk 'CA_NO_ANSWER' 'Warning')).Cas | Where-Object { $_.Name -eq 'Example Issuing CA' })[0]
        $unknown.Read | Should -BeFalse
        $unknown.Why | Should -Be 'Unknown'
        $unknown.WhyText | Should -Not -Match 'turned down|could not be reached'
        $unknown.WhyText | Should -Match 'cause is not known'
        $stopped = @((& $script:Cov (& $mk 'SERVICE_STOPPED' 'Fail')).Cas | Where-Object { $_.Name -eq 'Example Issuing CA' })[0]
        $stopped.Why | Should -Be 'ServiceStopped'
        $stopped.WhyText | Should -Match 'Certificate Services is not running'
        $refused = @((& $script:Cov (& $mk 'PERMISSION_DENIED' 'Skipped')).Cas | Where-Object { $_.Name -eq 'Example Issuing CA' })[0]
        $refused.Why | Should -Be 'Refused'
    }

    It 'never prints "Unreachable" or "the RPC server is unavailable" for a refusal in the coverage list, also for results written before this fix' {
        $f = [pscustomobject]@{ Id = 'F0007'; Category = 'CA'; Status = 'Skipped'; StatusCode = 'PERMISSION_DENIED'; Severity = 'None'; Confidence = 'Inferred'; Target = 'Example-Root-CA'
            Endpoint = 'root-ca01.corp.example.test\Example-Root-CA'; Message = 'The CA host root-ca01.corp.example.test turned down this account''s request to read the CA, so the CA was not read.'
            Sources = @('AD:EnrollmentServices', 'CA:GetCAProperty'); Evidence = @(); Notes = ''; RelatedCA = 'Example-Root-CA'; EntityIds = @() }
        foreach ($outcome in @('Unreachable', 'PermissionDenied')) {
            $ri = [pscustomobject]@{ Methods = @([pscustomobject]@{ Method = 'CA:GetCAProperty'; Outcome = $outcome; ElapsedMs = 22
                        Detail = 'root-ca01.corp.example.test\Example-Root-CA -> Failed 0x800706BA in 22 ms (CCertRequest::GetCAProperty: The RPC server is unavailable. 0x800706ba (WIN32: 1722 RPC_S_SERVER_UNAVAILABLE)): 0x800706BA' }) }
            $row = @((Get-MspkiGuiCoverage -RunInfo $ri -Findings @($f)).Items | Where-Object { $_.Method -eq 'CA:GetCAProperty' })[0]
            $row.Pill.Text | Should -Not -Be 'Unreachable' -Because $outcome
            $row.Reason | Should -Not -Match 'RPC server is unavailable' -Because $outcome
            $row.Reason | Should -Match 'Refused' -Because $outcome
        }
    }

    It 'words the two new outcomes in the coverage list' {
        $mk = { param($Outcome) [pscustomobject]@{ Methods = @([pscustomobject]@{ Method = 'CA:GetCAProperty'; Outcome = $Outcome; ElapsedMs = 22; Detail = 'sub-ca01.corp.example.test\Example-Sub-CA -> Failed 0x800706BA in 22 ms: 0x800706BA' }) } }
        $a = @((Get-MspkiGuiCoverage -RunInfo (& $mk 'ServiceStopped') -Findings @()).Items)[0]
        $a.Pill.Text | Should -Be 'Service not running'
        $a.Reason | Should -Match 'Certificate Services is not running'
        $b = @((Get-MspkiGuiCoverage -RunInfo (& $mk 'NoAnswer') -Findings @()).Items)[0]
        $b.Pill.Text | Should -Be 'No answer'
        $b.Reason | Should -Match 'cause is not known'
        $b.Reason | Should -Not -Match 'RPC server is unavailable'
    }
}
