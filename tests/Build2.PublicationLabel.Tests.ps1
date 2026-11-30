# BUILD-2 D2 (B2-08, B2-11): a CRL or CA certificate served over HTTP with a wrong Content-Type, or a CA certificate served as Base64 text
# instead of DER, is reported (Warning, Low); the IIS default types and the RFC types are not. Seen live in BUILD-2 Part C (scenario C3) and
# in the build itself. Loopback server only. Red on the old behaviour (no such finding), then green. Fixed, awaiting independent verification.
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:ca = New-TestCertificate -Subject 'CN=Example-Sub-CA2'
    $script:crl = New-TestCrl -Issuer $script:ca
    $script:routes = [hashtable]::Synchronized(@{})
    $script:server = Start-TestHttpServer -Routes $script:routes
    $b64 = [Text.Encoding]::ASCII.GetBytes("-----BEGIN CERTIFICATE-----`r`n" + [Convert]::ToBase64String($script:ca.Public.RawData, 'InsertLineBreaks') + "`r`n-----END CERTIFICATE-----`r`n")
    $script:routes['/ok.crl'] = @{ Status = 200; Body = $script:crl; Headers = @{ 'Content-Type' = 'application/pkix-crl' } }
    $script:routes['/plain.crl'] = @{ Status = 200; Body = $script:crl; Headers = @{ 'Content-Type' = 'text/plain' } }
    $script:routes['/ok.crt'] = @{ Status = 200; Body = $script:ca.Public.RawData; Headers = @{ 'Content-Type' = 'application/pkix-cert' } }
    $script:routes['/iis.crt'] = @{ Status = 200; Body = $script:ca.Public.RawData; Headers = @{ 'Content-Type' = 'application/x-x509-ca-cert' } }
    $script:routes['/html.crt'] = @{ Status = 200; Body = $script:ca.Public.RawData; Headers = @{ 'Content-Type' = 'text/html' } }
    $script:routes['/b64.crt'] = @{ Status = 200; Body = $b64; Headers = @{ 'Content-Type' = 'application/pkix-cert' } }
    $script:probe = {
        param([string]$Path, [string]$Kind)
        InModuleScope MspkiHealthCheck -Parameters @{ U = ($script:server.Base + $Path); K = $Kind } {
            param($U, $K)
            [void](Initialize-MspkiRun); Reset-MspkiLeadRegistry; Reset-MspkiProbeCache; Set-MspkiWebProbeOption
            $lead = Add-MspkiLead -Url $U -Kind $K -Source 'AD:test' -Origin 'test'
            @((Test-MspkiLeadEndpoint -Lead $lead -Url $lead.Url).Findings)
        }
    }
    $script:label = { param($fs) , @($fs | Where-Object { $_.Status -eq 'Warning' -and $_.Message -match 'Content-Type|Base64' }) }
}
AfterAll { Stop-TestHttpServer -Server $script:server }

Describe 'B2-08: Content-Type of CRL and CA certificate downloads' {
    It 'reports a CRL served as text/plain (Warning, Low, Confirmed) and still reads the CRL' {
        $fs = & $script:probe '/plain.crl' 'CDP'
        @($fs | Where-Object { $_.Status -eq 'Pass' -and $_.Message -match 'returns a base CRL' }).Count | Should -Be 1
        $w = & $script:label $fs
        $w.Count | Should -Be 1
        $w[0].Severity | Should -Be 'Low'
        $w[0].Confidence | Should -Be 'Confirmed'
        $w[0].Message | Should -Match 'text/plain'
        $w[0].Message | Should -Match 'application/pkix-crl'
        $d = InModuleScope MspkiHealthCheck -Parameters @{ F = $w[0] } { param($F) Get-MspkiFindingDiagnosis -Finding $F -Recompute }
        $d.Topic | Should -Be 'HTTP_CONTENT_LABEL'
    }
    It 'reports a CA certificate served as text/html' {
        (& $script:label (& $script:probe '/html.crt' 'AIA')).Count | Should -Be 1
    }
    It 'accepts the RFC types and the IIS default for .crt' {
        (& $script:label (& $script:probe '/ok.crl' 'CDP')).Count | Should -Be 0
        (& $script:label (& $script:probe '/ok.crt' 'AIA')).Count | Should -Be 0
        (& $script:label (& $script:probe '/iis.crt' 'AIA')).Count | Should -Be 0
    }
}

Describe 'B2-11: a CA certificate served as Base64 text instead of DER' {
    It 'reports it (Warning) although Windows can read it' {
        $w = & $script:label (& $script:probe '/b64.crt' 'AIA')
        $w.Count | Should -Be 1
        $w[0].Message | Should -Match 'Base64'
        $w[0].Message | Should -Match 'DER'
    }
}
