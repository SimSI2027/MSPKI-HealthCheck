# BUILD-3 C2 (C3-01, C3-03, C3-04): the enrolment web services of the lab build (docs/LAB-BUILD.md section 9) as the product shows them.
# C3-04: a published CES address is named with its authentication type and the CA it fronts.
# C3-01: "sign-in required" is the expected anonymous answer of a Kerberos (401 Negotiate) or client-certificate (403) endpoint: it gets
#        the topic that says so, not the failure topic whose first cause is a broken delegation.
# C3-03: the policy service (CEP) is looked for at its standard addresses on the host of a published CES (a host proven by AD), including
#        the key-based-renewal path, and reported in one finding per host; a CEP path there that fails (5xx) is a Warning.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:Ces = 'enroll.corp.example.test'
    $script:Inv = {
        [pscustomobject]@{ CepPolicies = @(); EnterpriseCAs = @([pscustomobject]@{ Name = 'Example-Sub-CA2'; DnsHostName = 'sub-ca02.corp.example.test'
                    EnrollmentServers = @(
                        [pscustomobject]@{ Url = 'https://enroll.corp.example.test/Example-Sub-CA2_CES_Kerberos/service.svc/CES'; AuthName = 'Kerberos'; AuthType = 2; Priority = 1; RenewalOnly = $false }
                        [pscustomobject]@{ Url = 'https://enroll.corp.example.test/Example-Sub-CA2_CES_UsernamePassword/service.svc/CES'; AuthName = 'UserName'; AuthType = 4; Priority = 1; RenewalOnly = $false }
                        [pscustomobject]@{ Url = 'https://enroll.corp.example.test/Example-Sub-CA2_CES_Certificate/service.svc/CES'; AuthName = 'Certificate'; AuthType = 8; Priority = 1; RenewalOnly = $true }) }) }
    }
    # Probe one published CES address with the network layers mocked: DNS, TCP and TLS pass; HTTP gives $Status (and $Schemes).
    $script:Probe = {
        param([string]$Url, [int]$Status, [string[]]$Schemes = @())
        InModuleScope MspkiHealthCheck -Parameters @{ U = $Url; S = $Status; A = $Schemes; I = (& $script:Inv) } {
            param($U, $S, $A, $I)
            Reset-MspkiLeadRegistry; Reset-MspkiProbeCache
            Mock Resolve-MspkiDnsName { [pscustomobject]@{ Status = 'Pass'; StatusCode = 'OK'; Addresses = @('192.0.2.105'); Error = '' } }
            Mock Test-MspkiTcpPort { [pscustomobject]@{ Status = 'Pass'; StatusCode = 'OK'; Error = '' } }
            Mock Test-MspkiTlsEndpoint { [pscustomobject]@{ Code = 'OK'; ChainErrors = @(); NameMatch = $true; Subject = 'CN=enroll.corp.example.test'; Issuer = 'CN=Example-Sub-CA2'; NotAfter = '2027-12-01'; Protocol = 'Tls13'; Error = '' } }
            Mock Invoke-MspkiHttpGet { [pscustomobject]@{ HttpStatus = $S; Code = ('HTTP_{0}' -f $S); Hops = @([pscustomobject]@{ Url = $Url; HttpStatus = $S; Location = ''; Error = '' }); ProxyMode = 'none (direct connection)'; Redirected = $false; AuthSchemes = $A; Bytes = $null; ContentType = ''; Error = '' } }
            $lead = Add-MspkiLead -Url $U -Kind 'CES' -Source 'AD:EnrollmentServices:msPKI-Enrollment-Servers' -Origin 'Enrollment Services object of Example-Sub-CA2' -RelatedCA 'Example-Sub-CA2'
            $r = Test-MspkiEnrollmentEndpoint -Lead $lead -Url $U -Inventory $I -TimeoutSeconds 2
            foreach ($f in $r.Findings) { $f | Add-Member -NotePropertyName Topic -NotePropertyValue ((Get-MspkiFindingDiagnosis -Finding $f).Topic) -Force }
            $r
        }
    }
}

Describe 'C3-04 and C3-01: a published CES address says what it is and whether "sign-in required" is expected' {
    It 'Kerberos answering 401 Negotiate: auth type and CA in the message, the expected answer, no failure topic' {
        $r = & $script:Probe 'https://enroll.corp.example.test/Example-Sub-CA2_CES_Kerberos/service.svc/CES' 401 @('Negotiate')
        $f = @($r.Findings | Where-Object { $_.StatusCode -eq 'HTTP_401_403' })
        $f.Count | Should -Be 1
        $f[0].Status | Should -Be 'Information'
        $f[0].Confidence | Should -Be 'Referenced'
        $f[0].Message | Should -Match 'Kerberos'
        $f[0].Message | Should -Match 'Example-Sub-CA2'
        $f[0].Message | Should -Match 'expected answer'
        $f[0].Topic | Should -Be 'CES_CEP_SIGNIN_EXPECTED'
    }
    It 'client certificate answering 403: expected, renewal only named' {
        $r = & $script:Probe 'https://enroll.corp.example.test/Example-Sub-CA2_CES_Certificate/service.svc/CES' 403
        $f = @($r.Findings | Where-Object { $_.StatusCode -eq 'HTTP_401_403' })
        $f[0].Message | Should -Match 'client certificate'
        $f[0].Message | Should -Match 'renewal only'
        $f[0].Message | Should -Match 'expected answer'
        $f[0].Topic | Should -Be 'CES_CEP_SIGNIN_EXPECTED'
    }
    It 'a user-name endpoint answering 401 is NOT the expected answer and keeps the failure topic' {
        $r = & $script:Probe 'https://enroll.corp.example.test/Example-Sub-CA2_CES_UsernamePassword/service.svc/CES' 401 @('Negotiate')
        $f = @($r.Findings | Where-Object { $_.StatusCode -eq 'HTTP_401_403' })
        $f[0].Message | Should -Not -Match 'expected answer'
        $f[0].Topic | Should -Be 'CES_CEP_ENDPOINT_FAIL'
    }
    It 'the user-name endpoint answering 400 is a Pass that names its type and CA' {
        $r = & $script:Probe 'https://enroll.corp.example.test/Example-Sub-CA2_CES_UsernamePassword/service.svc/CES' 400
        $p = @($r.Findings | Where-Object { $_.Status -eq 'Pass' })
        $p.Count | Should -Be 1
        $p[0].Message | Should -Match 'user name and password'
        $p[0].Message | Should -Match 'Example-Sub-CA2'
    }
}

Describe 'C3-03: the policy service on the host of a published CES' {
    It 'registers the standard CEP addresses (Kerberos, user name, certificate, key-based renewal) on the CES host, tied to its CA' {
        $leads = InModuleScope MspkiHealthCheck -Parameters @{ I = (& $script:Inv) } {
            param($I)
            Reset-MspkiLeadRegistry
            foreach ($ca in $I.EnterpriseCAs) { foreach ($e in $ca.EnrollmentServers) { $null = Add-MspkiLead -Url $e.Url -Kind 'CES' -Source 'AD:EnrollmentServices:msPKI-Enrollment-Servers' -Origin 'x' -RelatedCA $ca.Name } }
            $null = Register-MspkiEnrollmentLead -Inventory $I
            @(Get-MspkiLead -Kind 'CEP')
        }
        $ces = @($leads | Where-Object { $_.Url -like 'https://enroll.corp.example.test/*' })
        $ces.Count | Should -Be 4
        @($ces | Where-Object { $_.Url -like '*KeyBasedRenewal_ADPolicyProvider_CEP_Certificate/service.svc/CEP' }).Count | Should -Be 1
        @($ces | Where-Object { @($_.Sources) -contains 'Constructed:CESHost' }).Count | Should -Be 4
        @($ces | Where-Object { @($_.RelatedCAs) -contains 'Example-Sub-CA2' }).Count | Should -Be 4
        # The key-based-renewal path is tried only on CES hosts (a CA host keeps its six standard candidates).
        @($leads | Where-Object { $_.Url -like 'https://sub-ca02.corp.example.test/KeyBasedRenewal_ADPolicyProvider_CEP_Certificate/*' }).Count | Should -Be 0
    }
    It 'reports one finding per CES host that lists what answered, and says CEP addresses are not in AD' {
        $f = InModuleScope MspkiHealthCheck -Parameters @{ I = (& $script:Inv) } {
            param($I)
            Reset-MspkiLeadRegistry; Reset-MspkiProbeCache
            foreach ($ca in $I.EnterpriseCAs) { foreach ($e in $ca.EnrollmentServers) { $null = Add-MspkiLead -Url $e.Url -Kind 'CES' -Source 'AD:EnrollmentServices:msPKI-Enrollment-Servers' -Origin 'x' -RelatedCA $ca.Name } }
            Mock Test-MspkiEnrollmentEndpoint {
                $o = [pscustomobject]@{ Findings = (New-Object System.Collections.ArrayList); Origin = 'ConstructedCandidate'; State = 'Unreachable'; Responding = $false; Url = $Url; Summary = 'HTTP 404' }
                if ($Lead.Kind -eq 'CES') { $o.Origin = 'Discovered'; $o.State = 'AuthRequired'; $o.Summary = 'HTTP 401' }
                elseif ($Url -like 'https://enroll.corp.example.test/ADPolicyProvider_CEP_Kerberos/*') { $o.State = 'AuthRequired'; $o.Summary = 'HTTP 401' }
                elseif ($Url -like 'https://enroll.corp.example.test/ADPolicyProvider_CEP_UsernamePassword/*') { $o.State = 'ConfirmedResponding'; $o.Responding = $true; $o.Summary = 'HTTP 400'; [void]$o.Findings.Add((New-MspkiFinding -Category 'CEP' -Target 'enroll.corp.example.test' -Status 'Pass' -StatusCode 'OK' -Message 'per-URL pass' -Sources 'Constructed:CESHost')) }
                elseif ($Url -like 'https://enroll.corp.example.test/KeyBasedRenewal_*') { $o.State = 'AuthRequired'; $o.Summary = 'HTTP 403' }
                $o
            }
            @(Invoke-MspkiEnrollmentServiceAnalysis -Discovery ([pscustomobject]@{ Inventory = $I }) -TimeoutSeconds 2)
        }
        $c = @($f | Where-Object { $_.Category -eq 'CEP' -and $_.Target -eq 'enroll.corp.example.test' })
        $c.Count | Should -Be 1
        $c[0].Status | Should -Be 'Information'
        $c[0].StatusCode | Should -Be 'OK'
        $c[0].Confidence | Should -Be 'Inferred'
        $c[0].RelatedCA | Should -Be 'Example-Sub-CA2'
        $c[0].Message | Should -Match 'policy service \(CEP\)'
        $c[0].Message | Should -Match 'Kerberos'
        $c[0].Message | Should -Match 'user name'
        $c[0].Message | Should -Match 'key-based renewal'
        ($c[0].Notes + ' ' + $c[0].Message) | Should -Match 'not in Active Directory'
        @($f | Where-Object { $_.Message -eq 'per-URL pass' }).Count | Should -Be 0
    }
    It 'a CEP address on the CES host that answers 503 is a Warning (installed but failing)' {
        $f = InModuleScope MspkiHealthCheck -Parameters @{ I = (& $script:Inv) } {
            param($I)
            Reset-MspkiLeadRegistry; Reset-MspkiProbeCache
            foreach ($ca in $I.EnterpriseCAs) { foreach ($e in $ca.EnrollmentServers) { $null = Add-MspkiLead -Url $e.Url -Kind 'CES' -Source 'AD:EnrollmentServices:msPKI-Enrollment-Servers' -Origin 'x' -RelatedCA $ca.Name } }
            Mock Test-MspkiEnrollmentEndpoint {
                $o = [pscustomobject]@{ Findings = (New-Object System.Collections.ArrayList); Origin = 'ConstructedCandidate'; State = 'Unreachable'; Responding = $false; Url = $Url; Summary = 'HTTP 404' }
                if ($Lead.Kind -eq 'CES') { $o.Origin = 'Discovered'; $o.State = 'AuthRequired'; $o.Summary = 'HTTP 401' }
                elseif ($Url -like 'https://enroll.corp.example.test/*') { $o.State = 'Failing'; $o.Summary = 'HTTP 503' }
                $o
            }
            @(Invoke-MspkiEnrollmentServiceAnalysis -Discovery ([pscustomobject]@{ Inventory = $I }) -TimeoutSeconds 2)
        }
        $w = @($f | Where-Object { $_.Category -eq 'CEP' -and $_.Target -eq 'enroll.corp.example.test' })
        $w.Count | Should -Be 1
        $w[0].Status | Should -Be 'Warning'
        $w[0].StatusCode | Should -Be 'HTTP_500'
        $w[0].Message | Should -Match '503'
    }
}
