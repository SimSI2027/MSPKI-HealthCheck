# Causes that were explained wrongly in the last check of the lab: a CA that refuses requests (C5-16), a CA service that ended with an error
# (C5-17), an OCSP address that answers 403 or 404 (C5-18), a known NDES server that never answers (C5-19), a CRL saved as text and TLS versions
# that do not fit (C5-21). The evidence lines have the shape of the product's own findings. Example names only.
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:Ids = { param($f) @(@($f.ConfirmedCauses) | Where-Object { $_ } | ForEach-Object { [string]$_.Cause }) }
    $script:Cause = { param($d, $id) @($d.Causes | Where-Object { $_.Id -eq $id })[0] }
    # A CA that does not answer, through the product's own read of the CA; the network, the CA and its service manager answer from here.
    $script:ReadCa = { param([string]$Code, [string]$Text, $Exit = $null, $Specific = 0, [string]$Mode = 'Auto', [string]$State = 'Stopped')
        InModuleScope MspkiHealthCheck -Parameters @{ C = $Code; T = $Text; X = $Exit; Sp = $Specific; M = $Mode; St = $State } { param($C, $T, $X, $Sp, $M, $St)
            Mock Resolve-MspkiDnsName { [pscustomobject]@{ Status = 'Pass'; StatusCode = 'OK'; Addresses = @('192.0.2.20'); Error = ''; ElapsedMs = 1 } }
            Mock Test-MspkiTcpPort { [pscustomobject]@{ Status = 'Pass'; StatusCode = 'OK'; Error = ''; ElapsedMs = 1 } }
            Mock Start-Sleep { }
            Mock Invoke-MspkiTimeLimitedScript { [pscustomobject]@{ Completed = $true; TimedOut = $false; ElapsedMs = 40; Errors = @(); Output = @(@{ Fatal = [pscustomobject]@{ HResult = $C; Message = $T }; Trace = @([pscustomobject]@{ ElapsedMs = 12 }) }) } }
            Mock Write-MspkiCaPropertyTrace { }
            Mock Get-MspkiCaServiceState { [pscustomobject]@{ HostName = 'sub-ca01.corp.example.test'; Read = $true; State = $St; Running = ($St -eq 'Running'); ExitRead = ($null -ne $X); ExitCode = $X; SpecificExitCode = $Sp; StartMode = $M; ExitDetail = 'Access is denied.' } }
            $ca = [pscustomobject]@{ Name = 'Example-Sub-CA'; Config = 'sub-ca01.corp.example.test\Example-Sub-CA'; DnsHostName = 'sub-ca01.corp.example.test'; Certificates = @() }
            @((Get-MspkiCAProperty -CA $ca).Findings)[0] } }
    $script:Down = { param($Exit, $Specific = 0, $Mode = 'Auto') & $script:ReadCa '800706BA' 'The RPC server is unavailable.' $Exit $Specific $Mode }
    $script:Ocsp = { param([string]$Answer, [string]$Code, [string]$More = '')
        $ev = @("Answer: $Answer ($Code), Content-Type text/html, 1 bytes, after 4 ms"); if ($More) { $ev += $More }
        $f = InModuleScope MspkiHealthCheck -Parameters @{ A = $Answer; C = $Code; E = $ev } { param($A, $C, $E) New-MspkiFinding -Stage Probe -Category OCSP -Target 'ocsp.example.test' -Endpoint 'http://ocsp.example.test/ocsp' -Status Fail -StatusCode $C -Confidence Confirmed -Sources 'T' -Evidence $E -Message ('The OCSP responder at http://ocsp.example.test/ocsp returns an error to a valid OCSP request for Example-Sub-CA: {0}.' -f $A) }
        Get-MspkiFindingDiagnosis -Finding $f -Recompute }
}
Describe 'A CA that refuses requests is not a defect of this tool' {
    It 'says that the CA answered and refused, as a warning that everybody can read, and names the two settings that do it' {
        $f = & $script:ReadCa '80094011' 'The permissions on this certification authority do not allow the current user to enroll for certificates.'
        "$($f.Status) $($f.StatusCode) $($f.Confidence)" | Should -Be 'Warning PERMISSION_DENIED Confirmed'
        $f.Message | Should -Match 'answered and refused'; $f.Message | Should -Match 'cannot enroll through this CA'; $f.Message | Should -Not -Match 'Unexpected error'
        $d = Get-MspkiFindingDiagnosis -Finding $f -Recompute
        $d.Topic | Should -Be 'CA_REFUSES_REQUESTS'; $d.Conclusion | Should -Be 'SeveralFit'; @($d.Causes | ForEach-Object Id) | Should -Be @('no-remote-requests', 'no-request-right'); $d.QuickLook | Should -Match 'InterfaceFlags'
    }
    It 'names the setting as the cause when an administrator''s run read it on the CA host; without the flag it is ruled out' {
        foreach ($c in @(@{ F = '0x643'; End = 'Known'; Say = 'Most likely' }, @{ F = '0x641'; End = 'OneLeft'; Say = 'Ruled out' })) {
            $f = & $script:ReadCa '80094011' 'x'
            InModuleScope MspkiHealthCheck -Parameters @{ A = $f; V = $c.F } { param($A, $V)
                $s = New-MspkiFinding -Category CA -Target 'Example-Sub-CA' -Status Pass -StatusCode OK -Sources 'CAHost:WMI:StdRegProv' -Message 'CA-side settings read.' -Evidence @("InterfaceFlags: $V (IF_ENFORCEENCRYPTICERTREQUEST = 0x200 set)")
                [void](Add-MspkiFindingCorrelation -Findings @($A, $s)) }
            $d = Get-MspkiFindingDiagnosis -Finding $f -Recompute
            $d.Conclusion | Should -Be $c.End -Because $c.F; (& $script:Cause $d 'no-remote-requests').Likelihood | Should -Be $c.Say
        }
    }
}
Describe 'A CA service that ended with an error was not "stopped for maintenance"' {
    It 'exit code <Exit> (<Specific>): <First>, script <Script>' -ForEach @(
        @{ Exit = 0; Specific = 0; Mode = 'Manual'; First = 'stopped-by-hand'; End = 'Known'; Script = $true; Says = 'a normal stop' }
        @{ Exit = 1077; Specific = 0; Mode = 'Manual'; First = 'stopped-by-hand'; End = 'Known'; Script = $true; Says = 'nobody has tried to start it' }
        @{ Exit = 3; Specific = 0; Mode = 'Auto'; First = 'key-or-database'; End = 'Known'; Script = $false; Says = 'a folder was not found' }
        @{ Exit = 1066; Specific = 0x8009001 * 16 + 6; Mode = 'Auto'; First = 'key-or-database'; End = 'Known'; Script = $false; Says = 'the key of the CA was not found' }
        @{ Exit = 1066; Specific = 0x8009201 * 16 + 3; Mode = 'Auto'; First = 'startup-revocation'; End = 'Known'; Script = $false; Says = 'the revocation server was offline' }
    ) {
        $f = & $script:Down $Exit $Specific $Mode
        "$($f.Status) $($f.StatusCode)" | Should -Be 'Fail SERVICE_STOPPED'; ($f.Evidence -join "`n") | Should -Match $Says
        (& $script:Ids $f) -contains 'ca-service-stopped' | Should -Be $Script
        $d = Get-MspkiFindingDiagnosis -Finding $f -Recompute
        $d.Conclusion | Should -Be $End; $d.Causes[0].Id | Should -Be $First
    }
    It 'a service that ended unexpectedly (1067): maintenance is ruled out, no cause is named, no script' {
        $f = & $script:Down 1067; & $script:Ids $f | Should -BeNullOrEmpty
        $d = Get-MspkiFindingDiagnosis -Finding $f -Recompute
        $d.Conclusion | Should -Be 'SeveralFit'; (& $script:Cause $d 'stopped-by-hand').Likelihood | Should -Be 'Ruled out'
    }
    It 'an exit code that was not read: several causes fit, no script' {
        $f = & $script:Down $null; & $script:Ids $f | Should -BeNullOrEmpty
        (Get-MspkiFindingDiagnosis -Finding $f -Recompute).Conclusion | Should -Be 'SeveralFit'
    }
}
Describe 'An OCSP address that answers 403 or 404 does not mean that the responder is stopped' {
    It '<Answer>: open causes are <Open>' -ForEach @(
        @{ Answer = 'HTTP 403'; Code = 'HTTP_401_403'; More = ''; Open = @('https-required', 'access-rule') }
        @{ Answer = 'HTTP 401'; Code = 'HTTP_401_403'; More = ''; Open = @('access-rule') }
        @{ Answer = 'HTTP 404'; Code = 'HTTP_404'; More = ''; Open = @('site-not-serving-name', 'application-missing') }
        @{ Answer = 'HTTP 500'; Code = 'HTTP_500'; More = ''; Open = @('service-stopped', 'config-broken') }
        @{ Answer = 'HTTP 500'; Code = 'HTTP_500'; More = 'Online Responder service (OCSPSvc) on ocsp.example.test: Running (read from the host''s service manager in this run).'; Open = @('config-broken') }
    ) {
        $d = & $script:Ocsp $Answer $Code $More
        $d.Topic | Should -Be 'OCSP_ERROR_STATUS'
        @($d.Causes | Where-Object { $_.Likelihood -ne 'Ruled out' } | ForEach-Object Id) | Should -Be $Open
        $d.Causes[0].Id | Should -Be $Open[0]; $d.QuickLook | Should -Match 'HTTP 403 or 404'
    }
}
Describe 'A CRL saved as text, and TLS versions that do not fit' {
    It 'says that the file is Base64 text, and names that as the cause' {
        $ca = New-TestCertificate -Subject 'CN=Example-Sub-CA' -DaysValid 700
        $b64 = [Convert]::ToBase64String([byte[]](New-TestCrl -Issuer $ca -Number 3), 'InsertLineBreaks')
        foreach ($t in "-----BEGIN X509 CRL-----`r`n$b64`r`n-----END X509 CRL-----`r`n", $b64) {
            $f = InModuleScope MspkiHealthCheck -Parameters @{ B = [Text.Encoding]::ASCII.GetBytes($t) } { param($B)
                Mock Resolve-MspkiDnsName { [pscustomobject]@{ Status = 'Pass'; StatusCode = 'OK'; Addresses = @('192.0.2.10'); Error = '' } }
                Mock Test-MspkiTcpPort { [pscustomobject]@{ Status = 'Pass'; StatusCode = 'OK'; Error = '' } }
                Mock Invoke-MspkiHttpGet { [pscustomobject]@{ Code = 'OK'; HttpStatus = 200; Bytes = $B; ContentType = 'application/pkix-crl'; Hops = @(); Redirected = $false; ProxyMode = 'none'; Error = '' } }
                Reset-MspkiProbeCache; $lead = [pscustomobject]@{ Kind = 'CDP'; Id = 'L1'; Host = 'pki.example.test'; Trust = 'Verified'; Scope = 'Local'; RelatedCAs = @('Example-Sub-CA'); Sources = @('T'); UrlType = 'Http'; Variants = @('http://pki.example.test/pki/a.crl') }
                @((Test-MspkiLeadEndpoint -Lead $lead -Url 'http://pki.example.test/pki/a.crl' -KnownCertificate @{} -AuthoritativeCertificate @{}).Findings) | Where-Object { $_.Status -eq 'Fail' } | Select-Object -First 1 }
            $f.Message | Should -Match 'the file is Base64 text and not a binary file'
            $d = Get-MspkiFindingDiagnosis -Finding $f -Recompute; $d.Conclusion | Should -Be 'Known'; $d.Causes[0].Id | Should -Be 'text-copy'
        }
    }
    It 'an enrolment host that ends the handshake: old TLS versions stand beside the missing certificate, and only this computer is spoken for' {
        $f = InModuleScope MspkiHealthCheck { New-MspkiFinding -Stage Probe -Category CES -Target 'ces.example.test' -Endpoint 'https://ces.example.test/x/service.svc/CES' -Status Fail -StatusCode TLS_HANDSHAKE_FAIL -Sources 'T' -Layers @{ TcpStatus = 'Pass'; TlsStatus = 'Fail' } -Message 'CES endpoint ces.example.test accepts connections, but the server ends the TLS handshake before it presents a certificate: this computer cannot connect.' -Evidence @('TLS error: An existing connection was forcibly closed by the remote host') }
        $d = Get-MspkiFindingDiagnosis -Finding $f -Recompute; $d.Conclusion | Should -Be 'SeveralFit'
        @($d.Causes | Select-Object -First 2 | ForEach-Object Id) | Should -Be @('no-certificate', 'tls-versions'); $d.QuickLook | Should -Match 'TLS 1\.2'
        $src = [IO.File]::ReadAllText((Join-Path $script:RepoRoot 'src\Analyzers\EnrollmentServices.ps1')); $src | Should -Not -Match 'no client can connect'; $src | Should -Match 'TLS versions this computer offered'
    }
}
Describe 'A known NDES server that never answers a SCEP request is a warning' {
    BeforeAll {
        $script:Ndes = { param([string]$Origin, [string]$Code, [int]$Http)
            InModuleScope MspkiHealthCheck -Parameters @{ O = $Origin; C = $Code; H = $Http } { param($O, $C, $H)
                $script:waited = 0
                Mock Get-MspkiNdesTransport { [pscustomobject]@{ Dns = [pscustomobject]@{ Status = 'Pass'; Addresses = @('192.0.2.30'); Error = '' }; Attempts = @('TCP 80: Pass'); Tls = $null; Chosen = [pscustomobject]@{ Scheme = 'http'; Port = 80 }; FailLayer = ''; FailCode = '' } }
                Mock Send-MspkiNdesRequest { if ($Name -eq 'GetCACaps') { $script:waited = $TimeoutMs }; [pscustomobject]@{ Code = $C; HttpStatus = $H; Bytes = @(); ContentType = ''; Redirected = $false; ProxyMode = 'none'; Url = 'http://ndes01.example.test/'; Error = '' } }
                $lead = [pscustomobject]@{ Url = 'http://ndes01.example.test/certsrv/mscep/'; Host = 'ndes01.example.test'; Scope = 'Local'; Origins = @('T') }
                $info = [pscustomobject]@{ Origin = $O; RelatedCAs = @('Example-Sub-CA'); Lines = @(); Sources = @('T') }
                [pscustomobject]@{ F = @((Test-MspkiNdesHost -Lead $lead -Info $info).Findings)[0]; Waited = $script:waited } } }
    }
    It '<Origin>, <Code>: <Status>' -ForEach @(
        @{ Origin = 'Probable'; Code = 'TIMEOUT'; Http = 0; Status = 'Warning'; Topic = 'NDES_NO_SCEP_ANSWER' }
        @{ Origin = 'Referenced'; Code = 'TIMEOUT'; Http = 0; Status = 'Fail'; Topic = 'NDES_NO_SCEP_ANSWER' }
        @{ Origin = 'Probable'; Code = 'HTTP_404'; Http = 404; Status = 'Information'; Topic = '' }
        @{ Origin = 'Candidate'; Code = 'TIMEOUT'; Http = 0; Status = 'Information'; Topic = '' }
    ) {
        $r = & $script:Ndes $Origin $Code $Http
        $r.F.Status | Should -Be $Status
        if ($Topic) {
            $r.Waited | Should -Be 30000 -Because 'an idle NDES application needs up to half a minute to start'
            $r.F.Message | Should -Match 'devices cannot enroll'; $r.F.Severity | Should -Not -Be 'None'
            $d = Get-MspkiFindingDiagnosis -Finding $r.F -Recompute; $d.Topic | Should -Be $Topic; $d.Conclusion | Should -Be 'SeveralFit'; $d.QuickLook | Should -Match 'certutil -ping'
        }
    }
}
Describe 'A known NDES server that answers one SCEP request with an error and the other not at all' {
    BeforeAll {
        $script:Mixed = { param([string]$Origin, [string]$Code, [int]$Http, [string]$Code2, [int]$Http2)
            InModuleScope MspkiHealthCheck -Parameters @{ O = $Origin; C = $Code; H = $Http; C2 = $Code2; H2 = $Http2 } { param($O, $C, $H, $C2, $H2)
                Mock Get-MspkiNdesTransport { [pscustomobject]@{ Dns = [pscustomobject]@{ Status = 'Pass'; Addresses = @('192.0.2.30'); Error = '' }; Attempts = @('TCP 80: Pass'); Tls = $null; Chosen = [pscustomobject]@{ Scheme = 'http'; Port = 80 }; FailLayer = ''; FailCode = '' } }
                Mock Send-MspkiNdesRequest { [pscustomobject]@{ Code = $(if ($Name -eq 'GetCACaps') { $C } else { $C2 }); HttpStatus = $(if ($Name -eq 'GetCACaps') { $H } else { $H2 }); Bytes = @(); ContentType = ''; Redirected = $false; ProxyMode = 'none'; Url = 'http://ndes01.example.test/'; Error = '' } }
                $lead = [pscustomobject]@{ Url = 'http://ndes01.example.test/certsrv/mscep/'; Host = 'ndes01.example.test'; Scope = 'Local'; Origins = @('T') }
                @((Test-MspkiNdesHost -Lead $lead -Info ([pscustomobject]@{ Origin = $O; RelatedCAs = @('Example-Sub-CA'); Lines = @(); Sources = @('T') })).Findings)[0] } }
    }
    It 'is the same outage, whichever of the two came first (<Code>, then <Code2>)' -ForEach @(@{ Code = 'HTTP_500'; Http = 500; Code2 = 'TIMEOUT'; Http2 = 0 }, @{ Code = 'TIMEOUT'; Http = 0; Code2 = 'HTTP_500'; Http2 = 500 }) {
        $f = & $script:Mixed 'Probable' $Code $Http $Code2 $Http2
        $f.Status | Should -Be 'Warning'; $f.Message | Should -Match 'devices cannot enroll'; $f.Message | Should -Match 'HTTP 500'; $f.Message | Should -Match 'no answer within 30 seconds'
        $d = Get-MspkiFindingDiagnosis -Finding $f -Recompute; $d.Topic | Should -Be 'NDES_NO_SCEP_ANSWER'; @($d.Causes | ForEach-Object Id) | Should -Contain 'ca-not-reachable-from-ndes'
    }
    It 'a host that answers "not found" to one of them stays an information line' { (& $script:Mixed 'Probable' 'TIMEOUT' 0 'HTTP_404' 404).Status | Should -Be 'Information' }
}
Describe 'A CA that refused the request is not counted as read' {
    It 'the coverage page says why' {
        $f = & $script:ReadCa '80094011' 'x'
        $c = InModuleScope MspkiHealthCheck -Parameters @{ F = $f } { param($F) @(Get-MspkiCoverageCaFacts -Inventory ([pscustomobject]@{ EnterpriseCAs = @([pscustomobject]@{ Name = 'Example-Sub-CA'; CertificateThumbprints = @() }) }) -Findings @($F))[0] }
        ($c | ConvertTo-Json -Depth 4) | Should -Match 'the CA refused the request of this account'
    }
}