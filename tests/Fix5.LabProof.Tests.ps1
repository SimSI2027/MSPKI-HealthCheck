#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.0.0' }
# What the lab proof of FIX-5 showed: faults that no test and no document had named, and the answers the product gave to them. Each case was planted live first.
# Example names only; the web server is a loopback one.
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:root = New-TestCertificate -Subject 'CN=Example Root CA, DC=example, DC=test' -DaysBefore 800 -DaysValid 3650
    $script:sub = New-TestCertificate -Subject 'CN=Example Issuing CA, DC=corp, DC=example, DC=test' -Signer $script:root.Full -DaysValid 900
    $script:third = New-TestCertificate -Subject 'CN=Another CA, DC=example, DC=test' -DaysValid 900
    $script:routes = [hashtable]::Synchronized(@{}); $script:server = Start-TestHttpServer -Routes $script:routes; $script:b = $script:server.Base
    $pack = { param([object[]]$Certs) $c = New-Object Security.Cryptography.X509Certificates.X509Certificate2Collection; foreach ($x in $Certs) { [void]$c.Add($x.Public) }; [byte[]]$c.Export([Security.Cryptography.X509Certificates.X509ContentType]::Pkcs7) }
    $ca = @{ 'Content-Type' = 'application/x-x509-ca-cert' }
    $script:routes['/bundle.crt'] = @{ Status = 200; Body = (& $pack @($script:root, $script:sub)); Headers = $ca }
    $script:routes['/strangers.crt'] = @{ Status = 200; Body = (& $pack @($script:root, $script:third)); Headers = $ca }
    $script:routes['/one.crt'] = @{ Status = 200; Body = $script:sub.Public.RawData; Headers = $ca }
    foreach ($u in '/refused/service.svc', '/asks/service.svc') { $script:routes[$u] = @{ Status = 403; Body = @() } }
    $script:routes['/asks/service.svc'] = @{ Status = 401; Body = @(); Headers = @{ 'WWW-Authenticate' = 'Negotiate' } }
    $script:Aia = { param([string]$Path)
        InModuleScope MspkiHealthCheck -Parameters @{ U = ($script:b + $Path); Sub = $script:sub.Public; Root = $script:root.Public } { param($U, $Sub, $Root)
            [void](Initialize-MspkiRun); Reset-MspkiLeadRegistry -LocalDomains @('corp.example.test')
            $lead = Add-MspkiLead -Url $U -Kind 'AIA' -Source 'test:source' -Origin 'test'
            Test-MspkiLeadEndpoint -Lead $lead -Url $U -ExpectedIssuer @($Sub.Subject) -KnownCertificate @{ $Sub.Thumbprint = $Sub; $Root.Thumbprint = $Root } -AuthoritativeCertificate @{ $Sub.Thumbprint = $Sub; $Root.Thumbprint = $Root } } }
    $script:Ces = { param([string]$Path, [string]$Auth = 'Kerberos')
        InModuleScope MspkiHealthCheck -Parameters @{ U = ($script:b + $Path); A = $Auth } { param($U, $A)
            Reset-MspkiLeadRegistry; Reset-MspkiProbeCache
            $lead = Add-MspkiLead -Url $U -Kind 'CES' -Source 'AD:EnrollmentServices:msPKI-Enrollment-Servers' -Origin 'test fixture' -RelatedCA 'Example-Sub-CA' -Confidence 'Referenced'
            $inv = [pscustomobject]@{ EnterpriseCAs = @([pscustomobject]@{ Name = 'Example-Sub-CA'; EnrollmentServers = @([pscustomobject]@{ Url = $U; AuthName = $A; AuthType = 2; Priority = 1; RenewalOnly = $false }) }); CepPolicies = @() }
            Test-MspkiEnrollmentEndpoint -Lead $lead -Url $lead.Url -Inventory $inv -TimeoutSeconds 3 } }
    $script:Redirect = { param([string]$From, [string]$To)
        $f = InModuleScope MspkiHealthCheck -Parameters @{ F = $From; T = $To } { param($F, $T) New-MspkiFinding -Stage Probe -Category CDP -Target 'pki.example.test' -Endpoint $F -Status Warning -StatusCode HTTP_REDIRECT -Sources 'T' -Message "$F answers HTTP 302 and redirects to $T; the redirect was not followed, so the CRL there was not checked." }
        Get-MspkiFindingDiagnosis -Finding $f -Recompute }
    $script:Likely = { param($D, [string]$Id) [string]@($D.Causes | Where-Object { $_.Id -eq $Id })[0].Likelihood }
}
AfterAll { Stop-TestHttpServer -Server $script:server }

Describe 'An address that sends the request on to another server' {
    It 'the same file on another server over plain HTTP: that redirect is the cause, and "HTTP to HTTPS" is ruled out' {
        $d = & $script:Redirect 'http://pki.example.test/pki/Example-Sub-CA.crl' 'http://old-web.example.test/pki/Example-Sub-CA.crl'
        $d.Conclusion | Should -Be 'Known'; $d.Causes[0].Id | Should -Be 'moved-content'; $d.Causes[0].Cause | Should -Match 'another server'
        & $script:Likely $d 'http-to-https' | Should -Be 'Ruled out'; & $script:Likely $d 'sign-in-page' | Should -Be 'Ruled out'
        ($d.Causes[0].Confirm -join ' ') | Should -Match 'Resolve-DnsName'
    }
    It 'the same address with https: unchanged' {
        $d = & $script:Redirect 'http://pki.example.test/pki/Example-Sub-CA.crl' 'https://pki.example.test/pki/Example-Sub-CA.crl'
        $d.Conclusion | Should -Be 'Known'; $d.Causes[0].Id | Should -Be 'http-to-https'; & $script:Likely $d 'moved-content' | Should -Be 'Ruled out'
    }
    It 'a page on another server: no cause is called the cause' {
        $d = & $script:Redirect 'http://pki.example.test/pki/Example-Sub-CA.crl' 'http://portal.example.test/login.aspx'
        $d.Conclusion | Should -Be 'SeveralFit'; & $script:Likely $d 'sign-in-page' | Should -Not -Be 'Ruled out'
    }
}
Describe 'A CA service that is stopped and disabled' {
    BeforeAll {
        $script:Stopped = { param([string]$Mode) InModuleScope MspkiHealthCheck -Parameters @{ M = $Mode } { param($M)
                Get-MspkiCaRpcFailureDiagnosis -HResult '800706BA' -ElapsedMs 12 -HostName 'sub-ca02.corp.example.test' -CAName 'Example-Sub-CA2' -ServiceState ([pscustomobject]@{ HostName = 'sub-ca02.corp.example.test'; Read = $true; State = 'Stopped'; Running = $false; ExitRead = $true; ExitCode = 0; SpecificExitCode = 0; StartMode = $M; ExitDetail = '' }) } }
    }
    It 'the message says "Disabled" and what that means; the script that starts the service is not offered, because it refuses a disabled one' {
        $x = & $script:Stopped 'Disabled'; $x.Message | Should -Match 'start type is Disabled'; $x.Message | Should -Match 'restart of the computer'; $x.StartRepairs | Should -BeFalse
        $y = & $script:Stopped 'Auto'; $y.Message | Should -Not -Match 'Disabled'; $y.StartRepairs | Should -BeTrue
        [IO.File]::ReadAllText((Join-Path $script:RepoRoot 'src\Discovery\CAProperty.ps1')) | Should -Match "Properties\['StartRepairs'\] -and \`$Diag\.StartRepairs\)"
    }
    It 'the guided step sets the start type first: a disabled service cannot be started' {
        $t = InModuleScope MspkiHealthCheck { @((Get-MspkiDiagnosisKnowledge).Topics['CA_SERVICE_STOPPED'].Causes | Where-Object { $_.Id -eq 'stopped-by-hand' })[0].Fix -join ' ' }
        $t | Should -Match 'start type.*then start Certificate Services'; $t | Should -Match 'on purpose'
    }
}
Describe 'An enrolment address for Windows sign-in that refuses instead of asking' {
    It 'HTTP 403 is a refusal: a warning with its own causes, never "authentication required"' {
        $r = & $script:Ces '/refused/service.svc'; $f = @($r.Findings | Where-Object { $_.StatusCode -eq 'HTTP_401_403' }); $f.Count | Should -Be 1
        $f[0].Status | Should -Be 'Warning'; $f[0].Severity | Should -Be 'Medium'; $f[0].Message | Should -Match 'refuses'; $f[0].Message | Should -Match 'does not ask for a sign-in'; $f[0].Message | Should -Not -Match 'authentication required'
        ($f[0].Evidence -join "`n") | Should -Not -Match 'Authentication required: yes'; $r.State | Should -Be 'Failing'
        $d = Get-MspkiFindingDiagnosis -Finding $f[0] -Recompute; $d.Topic | Should -Be 'CES_REFUSES_SIGN_IN'; $d.Conclusion | Should -Be 'SeveralFit'; $d.QuickLook | Should -Match '403\.7'
        @($d.Causes | ForEach-Object Id) | Should -Be @('client-certificate-demanded', 'address-rule', 'service-gone')
    }
    It 'HTTP 401 with a Windows sign-in, and HTTP 403 of an address for client certificates, stay the expected answer' {
        foreach ($x in @(& $script:Ces '/asks/service.svc'), @(& $script:Ces '/refused/service.svc' 'ClientCertificate')) { $f = @($x.Findings | Where-Object { $_.StatusCode -eq 'HTTP_401_403' }); $f[0].Status | Should -Be 'Information'; $f[0].Message | Should -Match 'the expected answer' }
    }
}
Describe 'A bundle (PKCS #7) at the address of a CA certificate' {
    It 'the right certificate is looked for in the whole bundle; the bundle is named, and no failure is claimed (Windows builds its chain from it)' {
        $r = & $script:Aia '/bundle.crt'; @($r.Findings | Where-Object { $_.Status -notin 'Pass', 'Information' }).Count | Should -Be 0
        $r.Certificate.Thumbprint | Should -Be $script:sub.Public.Thumbprint
        $f = @($r.Findings | Where-Object { $_.Message -match 'bundle' }); $f.Count | Should -Be 1; $f[0].Message | Should -Match 'bundle of 2 certificates \(PKCS #7\)'; $f[0].Message | Should -Match 'CN=Example Issuing CA'; $f[0].Notes | Should -Match 'Windows'
    }
    It 'a bundle without the right certificate is a failure that says so' {
        $f = @((& $script:Aia '/strangers.crt').Findings | Where-Object { $_.Status -eq 'Fail' }); $f.Count | Should -Be 1; $f[0].Message | Should -Match 'bundle of 2 certificates \(PKCS #7\), and none of them is'
    }
    It 'a single certificate reads as before' { @((& $script:Aia '/one.crt').Findings | Where-Object { $_.Message -match 'bundle' }).Count | Should -Be 0 }
}
Describe 'What the OCSP check did not try is said' {
    It 'only the GET form is sent, and the finding says so' {
        [IO.File]::ReadAllText((Join-Path $script:RepoRoot 'src\Analyzers\EndpointHealth.ps1')) | Should -Match 'the POST form, which some clients use, was not tried'
    }
}
