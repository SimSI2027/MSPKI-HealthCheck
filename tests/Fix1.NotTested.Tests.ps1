# FIX-1 item 2.3 (PD-6): a role that could not be tested is "could not test", distinct from "not discovered".
# The lab shape (generic names): the root CA host carries enrollment web services, but its HTTPS binding is broken (every TLS handshake
# is closed), so the standard CES and CEP addresses on that host could not be asked at all. The issuing CA host has no web server on 443.
# Before this fix both hosts were counted together as "candidates did not answer" (NOT_DISCOVERED) and the coverage said the check ran.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    foreach ($f in 'GuiModel.ps1') { . (Join-Path $script:RepoRoot ('src\Gui\' + $f)) }
    . (Join-Path $PSScriptRoot 'Batch2Fixture.ps1')
    $script:Run = {
        InModuleScope MspkiHealthCheck {
            [void](Initialize-MspkiRun); Reset-MspkiLeadRegistry -LocalDomains @('corp.example.test'); Reset-MspkiProbeCache
            Mock Resolve-MspkiDnsName { [pscustomobject]@{ Status = 'Pass'; StatusCode = 'OK'; Addresses = @('192.0.2.10'); ElapsedMs = 1; Error = '' } }
            # root-ca01: port 443 open, TLS handshake closed. sub-ca01: nothing on 443.
            Mock Test-MspkiTcpPort {
                if ($HostName -like 'root-ca01*') { return [pscustomobject]@{ Status = 'Pass'; StatusCode = 'OK'; ElapsedMs = 1; Error = '' } }
                [pscustomobject]@{ Status = 'Timeout'; StatusCode = 'TIMEOUT'; ElapsedMs = 5000; Error = 'no answer' }
            }
            Mock Test-MspkiTlsEndpoint { [pscustomobject]@{ Code = 'TLS_HANDSHAKE_FAIL'; ChainErrors = @(); NameMatch = $null; Subject = ''; Issuer = ''; NotAfter = $null; Protocol = ''; Error = 'The connection was closed by the server during the handshake.' } }
            Mock Invoke-MspkiHttpGet { throw 'no HTTP request may be sent after a failed handshake or a closed port' }
            $d = [pscustomobject]@{ Inventory = [pscustomobject]@{ CepPolicies = @()
                    EnterpriseCAs = @(
                        [pscustomobject]@{ Name = 'Example-Root-CA'; DnsHostName = 'root-ca01.corp.example.test'; Config = 'root-ca01.corp.example.test\Example-Root-CA'; EnrollmentServers = @() }
                        [pscustomobject]@{ Name = 'Example-Sub-CA'; DnsHostName = 'sub-ca01.corp.example.test'; Config = 'sub-ca01.corp.example.test\Example-Sub-CA'; EnrollmentServers = @() }) } }
            @(Invoke-MspkiEnrollmentServiceAnalysis -Discovery $d -TimeoutSeconds 3)
        }
    }
}

Describe 'Item 2.3 (PD-6): enrollment web services that could not be tested' {
    BeforeAll { $script:Out = & $script:Run }

    It 'reports the host with broken HTTPS as "could not be tested" (Skipped, NOT_TESTED), naming the host and the reason' {
        $f = @($script:Out | Where-Object { $_.StatusCode -eq 'NOT_TESTED' })
        $f.Count | Should -Be 1
        $f[0].Status | Should -Be 'Skipped'
        $f[0].Category | Should -Be 'CES'
        $f[0].Target | Should -Be 'root-ca01.corp.example.test'
        $f[0].Message | Should -Match 'could not be tested'
        $f[0].Message | Should -Match 'HTTPS'
        $f[0].Message | Should -Match 'not known'
        $f[0].TlsStatus | Should -Be 'Fail'
        (@($f[0].Evidence) -join "`n") | Should -Match 'TLS_HANDSHAKE_FAIL'
        (@($f[0].Evidence) -join "`n") | Should -Match 'root-ca01\.corp\.example\.test/ADPolicyProvider_CEP_Kerberos'
    }

    It 'keeps "did not answer" for the host where nothing listens, and does not count the untested addresses there' {
        $n = @($script:Out | Where-Object { $_.StatusCode -eq 'NOT_DISCOVERED' -and $_.Target -eq 'Constructed candidates' })
        $n.Count | Should -Be 1
        $n[0].Message | Should -Match '^6 constructed'
        (@($n[0].Evidence) -join "`n") | Should -Not -Match 'root-ca01'
        (@($n[0].Evidence) -join "`n") | Should -Match 'sub-ca01'
    }

    It 'is shown as "Could not check" in the window, not as "Skipped" or "not found"' {
        $f = @($script:Out | Where-Object { $_.StatusCode -eq 'NOT_TESTED' })[0]
        Get-MspkiGuiStatusKey -Status $f.Status -StatusCode $f.StatusCode | Should -Be 'CouldNotCheck'
    }

    It 'gets causes and next steps that point at the broken HTTPS of that host' {
        $f = @($script:Out | Where-Object { $_.StatusCode -eq 'NOT_TESTED' })[0]
        $d = Get-MspkiFindingDiagnosis -Finding $f
        $d.Topic | Should -Be 'SERVICE_NOT_TESTED'
        @($d.Causes)[0].Id | Should -Be 'https-broken'
    }

    It 'makes the coverage of that check partial, with the host and the reason, instead of "ran"' {
        $nt = [pscustomobject]@{ Id = 'N9'; Category = 'CES'; Status = 'Skipped'; Severity = 'None'; StatusCode = 'NOT_TESTED'; Target = 'root-ca01.corp.example.test'; Message = 'x'; Sources = @('Constructed:CAHost')
            Evidence = @(); Confidence = 'Confirmed'; EntityIds = @(); Notes = ''; Role = 'CESEndpoint'; Endpoint = ''; RelatedCA = 'Example Root CA' }
        $cov = & $script:Cov (@(& $script:FullFindings) + @($nt))
        $c = @((& $script:AreaOf $cov 'Services').Checks | Where-Object { $_.Id -eq 'services.cescep' })[0]
        $c.State | Should -Be 'Partial'
        $c.Detail | Should -Match 'root-ca01\.corp\.example\.test'
        $c.Detail | Should -Match 'could not be tested'
        $cov.State | Should -Be 'Partial'
        $full = & $script:Cov (& $script:FullFindings)
        @((& $script:AreaOf $full 'Services').Checks | Where-Object { $_.Id -eq 'services.cescep' })[0].State | Should -Be 'Ran'
    }

    It 'counts as an incomplete run for the exit code (a check the tool makes could not be completed)' {
        InModuleScope MspkiHealthCheck -Parameters @{ F = @($script:Out) } { param($F) Get-MspkiExitCode -Findings $F | Should -Be 5 }
    }
}
