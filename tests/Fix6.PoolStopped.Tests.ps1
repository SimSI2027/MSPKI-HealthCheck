# FIX-6 Part C (ROADMAP engine gaps ocsp-pool-stopped, ces-pool-stopped; ndes-pool-stopped is in Ndes.Tests.ps1): the answer itself
# confirms a stopped application pool. When no worker process takes a request, the HTTP driver of Windows (HTTP.sys) answers 503
# itself and names itself in the Server header (Microsoft-HTTPAPI/2.0). A 503 that IIS or the application sends names IIS instead and
# stays a symptom: no cause is stamped from it (D23).

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:CauseIds = { param($f) @(@($f.ConfirmedCauses) | Where-Object { $_ } | ForEach-Object { [string]$_.Cause }) }
    $script:Driver = 'Microsoft-HTTPAPI/2.0'
    $script:Iis = 'Microsoft-IIS/10.0'
    $script:Use = {
        param([int]$Status, [string]$Server)
        InModuleScope MspkiHealthCheck -Parameters @{ S = $Status; V = $Server } { param($S, $V)
            Test-MspkiOcspResponderUse -HostName 'root-ca01.corp.example.test' -Http ([pscustomobject]@{ Url = 'http://root-ca01.corp.example.test/ocsp/'; HttpStatus = $S; ElapsedMs = 3; Server = $V }) `
                -OcspUrls @('http://root-ca01.corp.example.test/ocsp') }
    }
    $script:Ca = New-TestCertificate -Subject 'CN=Example-Sub-CA, DC=example, DC=test' -IsCA $true
    $script:Answer = {
        param([int]$Status, [string]$Server)
        InModuleScope MspkiHealthCheck -Parameters @{ S = $Status; V = $Server; C = $script:Ca.Public } { param($S, $V, $C)
            Reset-MspkiProbeCache
            Mock Get-MspkiOcspIssuerCertificate { $C }
            Mock Invoke-MspkiHttpGet { [pscustomobject]@{ Url = 'http://sub-ca01.corp.example.test/ocsp/x'; HttpStatus = $S; Code = $(if ($S -ge 500) { 'HTTP_500' } else { 'HTTP_OTHER' }); Server = $V; ContentType = 'text/html'; Bytes = $null; ElapsedMs = 4; Error = ''; Hops = @() } }
            $lead = [pscustomobject]@{ Url = 'http://sub-ca01.corp.example.test/ocsp'; Trust = 'Verified'; Sources = @('Cert:AIA:OCSP'); Scope = 'Local'; RelatedCAs = @('Example-Sub-CA'); Kind = 'OCSP' }
            Test-MspkiOcspResponderAnswer -Lead $lead -Url 'http://sub-ca01.corp.example.test/ocsp' -TimeoutMs 2000
        }
    }
    $script:Ces = {
        param([int]$Status, [string]$Server, [switch]$Constructed)
        InModuleScope MspkiHealthCheck -Parameters @{ S = $Status; V = $Server; K = [bool]$Constructed } { param($S, $V, $K)
            Reset-MspkiLeadRegistry; Reset-MspkiProbeCache
            Mock Resolve-MspkiDnsName { [pscustomobject]@{ Status = 'Pass'; StatusCode = 'OK'; Addresses = @('192.0.2.105'); Error = '' } }
            Mock Test-MspkiTcpPort { [pscustomobject]@{ Status = 'Pass'; StatusCode = 'OK'; Error = '' } }
            Mock Test-MspkiTlsEndpoint { [pscustomobject]@{ Code = 'OK'; ChainErrors = @(); NameMatch = $true; Subject = 'CN=enroll.corp.example.test'; Issuer = 'CN=Example-Sub-CA2'; NotAfter = '2027-12-01'; Protocol = 'Tls13'; Error = '' } }
            Mock Invoke-MspkiHttpGet { [pscustomobject]@{ HttpStatus = $S; Code = 'HTTP_500'; Server = $V; Hops = @([pscustomobject]@{ Url = $Url; HttpStatus = $S; Location = ''; Error = ''; Server = $V }); ProxyMode = 'none (direct connection)'; Redirected = $false; AuthSchemes = @(); Bytes = $null; ContentType = ''; Error = '' } }
            $u = 'https://enroll.corp.example.test/Example-Sub-CA2_CES_Kerberos/service.svc/CES'
            if ($K) { $lead = Add-MspkiLead -Url $u -Kind 'CES' -Source 'Constructed:StandardPath' -Origin 'standard path on an Enterprise CA host' -RelatedCA 'Example-Sub-CA2' -Constructed }
            else { $lead = Add-MspkiLead -Url $u -Kind 'CES' -Source 'AD:EnrollmentServices:msPKI-Enrollment-Servers' -Origin 'Enrollment Services object of Example-Sub-CA2' -RelatedCA 'Example-Sub-CA2' }
            $inv = [pscustomobject]@{ CepPolicies = @(); EnterpriseCAs = @([pscustomobject]@{ Name = 'Example-Sub-CA2'; DnsHostName = 'sub-ca02.corp.example.test'
                        EnrollmentServers = @([pscustomobject]@{ Url = $u; AuthName = 'Kerberos'; AuthType = 2; Priority = 1; RenewalOnly = $false }) }) }
            Test-MspkiEnrollmentEndpoint -Lead $lead -Url $u -Inventory $inv -TimeoutSeconds 2
        }
    }
}

Describe 'Get-MspkiHttpDriverUnavailable: the 503 that HTTP.sys sends itself' {
    It 'names a 503 whose Server header is the HTTP driver, and nothing else' {
        InModuleScope MspkiHealthCheck {
            Get-MspkiHttpDriverUnavailable -Http ([pscustomobject]@{ Url = 'http://x.example.test/ocsp/'; HttpStatus = 503; Server = 'Microsoft-HTTPAPI/2.0' }) | Should -Match 'Microsoft-HTTPAPI/2\.0'
            Get-MspkiHttpDriverUnavailable -Http ([pscustomobject]@{ HttpStatus = 503; Server = 'Microsoft-IIS/10.0' }) | Should -Be ''
            Get-MspkiHttpDriverUnavailable -Http ([pscustomobject]@{ HttpStatus = 500; Server = 'Microsoft-HTTPAPI/2.0' }) | Should -Be ''
            Get-MspkiHttpDriverUnavailable -Http ([pscustomobject]@{ HttpStatus = 503; Server = '' }) | Should -Be ''
            Get-MspkiHttpDriverUnavailable -Http ([pscustomobject]@{ HttpStatus = 503 }) | Should -Be ''
            Get-MspkiHttpDriverUnavailable -Http $null | Should -Be ''
        }
    }
}

Describe 'ocsp-pool-stopped' {
    It 'a referenced responder address answered 503 by the HTTP driver: Confirmed, cause stamped, the Server header in the evidence' {
        $f = & $script:Use 503 $script:Driver
        $f.StatusCode | Should -Be 'SERVICE_FAILING'
        & $script:CauseIds $f | Should -Be @('ocsp-pool-stopped')
        (@($f.ConfirmedCauses)[0].Evidence) | Should -Match 'Microsoft-HTTPAPI'
    }
    It 'the same 503 sent by IIS stays a symptom' {
        @(& $script:CauseIds (& $script:Use 503 $script:Iis)).Count | Should -Be 0
        @(& $script:CauseIds (& $script:Use 503 '')).Count | Should -Be 0
    }
    It 'the real OCSP request answered 503 by the HTTP driver: cause stamped; by IIS: none' {
        $f = & $script:Answer 503 $script:Driver
        $f.StatusCode | Should -Be 'SERVICE_FAILING'
        & $script:CauseIds $f | Should -Be @('ocsp-pool-stopped')
        @(& $script:CauseIds (& $script:Answer 503 $script:Iis)).Count | Should -Be 0
        @(& $script:CauseIds (& $script:Answer 500 $script:Driver)).Count | Should -Be 0
    }
}

Describe 'ces-pool-stopped' {
    It 'a published CES address answered 503 by the HTTP driver: Confirmed, cause stamped' {
        $r = & $script:Ces 503 $script:Driver
        $f = @($r.Findings | Where-Object { $_.StatusCode -eq 'HTTP_500' })[0]
        $f.Confidence | Should -Be 'Confirmed'
        & $script:CauseIds $f | Should -Be @('ces-pool-stopped')
        ($f.Evidence -join "`n") | Should -Match 'Microsoft-HTTPAPI'
    }
    It 'a 503 from IIS, or any 500, keeps the address''s own confidence and stamps nothing' {
        foreach ($c in @(@(503, $script:Iis), @(500, $script:Driver), @(503, ''))) {
            $r = & $script:Ces $c[0] $c[1]
            $f = @($r.Findings | Where-Object { $_.StatusCode -eq 'HTTP_500' })[0]
            $f.Confidence | Should -Be 'Referenced'
            @(& $script:CauseIds $f).Count | Should -Be 0
        }
    }
}
