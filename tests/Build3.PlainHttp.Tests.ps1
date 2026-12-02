# BUILD-3 Part D (C3-13): a published HTTPS CES address whose same path also answers over plain HTTP with a Windows sign-in challenge (the
# relay exposure behind ESC8, KB5005413) was never seen: only the published https address was asked. Now the http variant of each
# published https address is asked once (anonymous GET, TCP 80 first). Windows sign-in or a service answer over HTTP is a Warning that
# routes to ESC8; a closed port 80 or "SSL required" (403) gives nothing.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:Run = {
        param([string]$Tcp80, [int]$HttpStatus, [string[]]$Schemes = @())
        InModuleScope MspkiHealthCheck -Parameters @{ T = $Tcp80; S = $HttpStatus; A = $Schemes } {
            param($T, $S, $A)
            Reset-MspkiLeadRegistry; Reset-MspkiProbeCache
            Mock Test-MspkiEnrollmentEndpoint { [pscustomobject]@{ Findings = (New-Object System.Collections.ArrayList); Origin = (Get-MspkiEnrollmentOrigin -Lead $Lead); State = 'AuthRequired'; Responding = $false; Url = $Url; Summary = 'HTTP 401' } }
            Mock Test-MspkiCesServiceAccount { @() }
            Mock Test-MspkiTcpPort { [pscustomobject]@{ Status = $T; StatusCode = $(if ($T -eq 'Pass') { 'OK' } else { 'TCP_FAIL' }); Error = '' } }
            Mock Invoke-MspkiHttpGet { [pscustomobject]@{ HttpStatus = $S; Code = ('HTTP_{0}' -f $S); Hops = @([pscustomobject]@{ Url = $Url; HttpStatus = $S; Location = ''; Error = '' }); ProxyMode = 'none'; Redirected = $false; AuthSchemes = $A; Bytes = $null; ContentType = ''; Error = '' } }
            $inv = [pscustomobject]@{ CepPolicies = @(); AdContext = $null; EnterpriseCAs = @([pscustomobject]@{ Name = 'Example-Sub-CA2'; DnsHostName = 'sub-ca02.corp.example.test'
                        EnrollmentServers = @([pscustomobject]@{ Url = 'https://enroll.corp.example.test/Example-Sub-CA2_CES_Kerberos/service.svc/CES'; AuthName = 'Kerberos'; AuthType = 2; Priority = 1; RenewalOnly = $false }) }) }
            $null = Add-MspkiLead -Url 'https://enroll.corp.example.test/Example-Sub-CA2_CES_Kerberos/service.svc/CES' -Kind 'CES' -Source 'AD:EnrollmentServices:msPKI-Enrollment-Servers' -Origin 'x' -RelatedCA 'Example-Sub-CA2'
            $f = @(@(Invoke-MspkiEnrollmentServiceAnalysis -Discovery ([pscustomobject]@{ Inventory = $inv }) -TimeoutSeconds 2) | ForEach-Object { $_ } | Where-Object { $_.StatusCode -eq 'CONFIG_RISK' })
            foreach ($x in $f) { $x | Add-Member -NotePropertyName Topic -NotePropertyValue ((Get-MspkiFindingDiagnosis -Finding $x).Topic) -Force }
            $f
        }
    }
}

Describe 'C3-13: Windows sign-in over plain HTTP on a published CES address' {
    It '401 Negotiate on the http variant is a Warning (ESC8) that names the address and the sign-in' {
        $f = @(& $script:Run 'Pass' 401 @('Negotiate'))
        $f.Count | Should -Be 1
        $f[0].Status | Should -Be 'Warning'
        $f[0].Endpoint | Should -Be 'http://enroll.corp.example.test/Example-Sub-CA2_CES_Kerberos/service.svc/CES'
        $f[0].Message | Should -Match 'served over HTTP, not HTTPS'
        ($f[0].Evidence -join ' ') | Should -Match 'Negotiate'
        $f[0].Topic | Should -Be 'ESC8'
    }
    It 'nothing when port 80 is closed' {
        @(& $script:Run 'Fail' 0).Count | Should -Be 0
    }
    It 'nothing when HTTP answers "SSL required" (403)' {
        @(& $script:Run 'Pass' 403).Count | Should -Be 0
    }
}
