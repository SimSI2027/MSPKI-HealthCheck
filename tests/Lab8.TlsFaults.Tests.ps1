# A faulty web certificate on an enrollment address, planted live in a lab: expired, made out to another name, and self-signed. The product saw each of them, but as a
# Warning without a severity that the Overview did not show, and with raw code words in the sentence ("TLS to it failed (OBJECT_EXPIRED)"). An expired certificate, or one
# without the name of the address, is refused by EVERY client. The handshake results below have the fields of the product's own TLS probe.
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:tls = {
        param([string]$Code, [string]$Subject = 'CN=enroll.corp.example.test', [string]$Issuer = 'CN=Example-Sub-CA2, DC=corp, DC=example, DC=test', [string]$NotAfter = '2099-01-01T00:00:00Z', [string[]]$Chain = @(), [string[]]$Names = @('enroll.corp.example.test'))
        [pscustomobject][ordered]@{ Probe = 'TLS'; Target = 'enroll.corp.example.test:443'; Status = 'Fail'; Code = $Code; Protocol = 'Tls13'; NameMatch = ($Code -ne 'TLS_NAME_MISMATCH'); ChainErrors = @($Chain); Subject = $Subject; Issuer = $Issuer
            Thumbprint = ('AB' * 20); NotAfter = $NotAfter; Error = ''; ElapsedMs = 12; FromCache = $false; DnsNames = @($Names); ServerClosed = $false; ServerCertificate = $null; ChainCertificates = @(); OfferedProtocols = 'Tls12, Tls13' }
    }
    # The finding of one address of each kind, with its diagnosis, as a run makes it.
    $script:probe = {
        param($Tls, [string]$Kind = 'CES')
        Mock -ModuleName MspkiHealthCheck Resolve-MspkiDnsName { [pscustomobject]@{ Status = 'Pass'; StatusCode = 'OK'; Addresses = @('192.0.2.30'); Error = '' } }
        Mock -ModuleName MspkiHealthCheck Test-MspkiTcpPort { [pscustomobject]@{ Status = 'Pass'; StatusCode = 'OK'; Error = '' } }
        $script:tlsAnswer = $Tls
        Mock -ModuleName MspkiHealthCheck Test-MspkiTlsEndpoint { $script:tlsAnswer }
        InModuleScope MspkiHealthCheck -Parameters @{ K = $Kind } {
            param($K)
            [void](Initialize-MspkiRun); Reset-MspkiLeadRegistry -LocalDomains @('corp.example.test'); Reset-MspkiProbeCache; Set-MspkiWebProbeOption
            if ($K -eq 'CES') {
                $lead = Add-MspkiLead -Url 'https://enroll.corp.example.test/Example-Sub-CA2_CES_Kerberos/service.svc' -Kind 'CES' -Source 'AD:EnrollmentServices:msPKI-Enrollment-Servers' -Origin 'test fixture' -Confidence 'Referenced'
                $f = @((Test-MspkiEnrollmentEndpoint -Lead $lead -Url $lead.Url -Inventory $null -TimeoutSeconds 3).Findings)
            }
            else {
                $lead = Add-MspkiLead -Url 'https://enroll.corp.example.test/pki/Example-Sub-CA2.crl' -Kind 'CDP' -Source 'test:source' -Origin 'test fixture'
                $f = @((Test-MspkiLeadEndpoint -Lead $lead -Url $lead.Url).Findings)
            }
            [void](Add-MspkiFindingDiagnosis -Findings $f)
            $f
        }
    }
}

Describe 'An enrollment address whose web certificate every client refuses' {
    It '<Name>: a failure of Medium severity, said in plain words, with the right first cause' -ForEach @(
        @{ Name = 'the certificate has expired'; Code = 'OBJECT_EXPIRED'; NotAfter = '2026-01-24T01:14:11Z'; Names = @('enroll.corp.example.test'); Chain = @('NotTimeValid'); Says = 'its web certificate expired on 2026-01-24 01:14 UTC, so every client refuses the connection'; Cause = 'renewal-missed' }
        @{ Name = 'the certificate is made out to another name'; Code = 'TLS_NAME_MISMATCH'; NotAfter = '2099-01-01T00:00:00Z'; Names = @('other.corp.example.test'); Chain = @(); Says = 'its web certificate is made out to other.corp.example.test, not to enroll.corp.example.test'; Cause = 'tls-binding' }
    ) {
        $f = @(& $script:probe (& $script:tls $Code -NotAfter $NotAfter -Names $Names -Chain $Chain))
        $f.Count | Should -Be 1
        $f[0].Status | Should -Be 'Fail'
        $f[0].Severity | Should -Be 'Medium'
        $f[0].StatusCode | Should -Be $Code
        $f[0].Message | Should -Match ([regex]::Escape($Says))
        $f[0].Message | Should -Match 'Nobody can enroll through this address\.$'
        $f[0].Message | Should -Not -Match 'OBJECT_EXPIRED|TLS_[A-Z]'
        $f[0].Diagnosis.Causes[0].Id | Should -Be $Cause
    }
    It 'a certificate that is not valid yet is not called expired' {
        $f = @(& $script:probe (& $script:tls 'OBJECT_EXPIRED' -Chain @('NotTimeValid')))
        $f[0].Message | Should -Match 'its web certificate is not valid yet'
    }
}

Describe 'The policy service (CEP) on a host that no request can reach' {
    BeforeAll {
        # The whole enrollment-service analysis of one CA whose published CES host fails at <Layer>; $Plain collects the requests that were still sent.
        $script:analyse = {
            param($Tls, [string]$Layer = 'TLS')
            Mock -ModuleName MspkiHealthCheck Resolve-MspkiDnsName { [pscustomobject]@{ Status = 'Pass'; StatusCode = 'OK'; Addresses = @('192.0.2.30'); Error = '' } }
            $script:tcpAnswer = $(if ($Layer -eq 'TCP') { [pscustomobject]@{ Status = 'Fail'; StatusCode = 'TCP_FAIL'; Error = 'refused' } } else { [pscustomobject]@{ Status = 'Pass'; StatusCode = 'OK'; Error = '' } })
            Mock -ModuleName MspkiHealthCheck Test-MspkiTcpPort { $script:tcpAnswer }
            $script:tlsAnswer = $Tls
            Mock -ModuleName MspkiHealthCheck Test-MspkiTlsEndpoint { $script:tlsAnswer }
            Mock -ModuleName MspkiHealthCheck Test-MspkiEnrollmentPlainHttp { New-MspkiFinding -Category 'CES' -Target 'plain' -Status 'Information' -StatusCode 'OK' -Sources 'test' -Message 'plain HTTP was asked' }
            InModuleScope MspkiHealthCheck {
                [void](Initialize-MspkiRun); Reset-MspkiLeadRegistry -LocalDomains @('corp.example.test'); Reset-MspkiProbeCache; Set-MspkiWebProbeOption
                $url = 'https://enroll.corp.example.test/Example-Sub-CA2_CES_Kerberos/service.svc/CES'
                $inv = [pscustomobject]@{ CepPolicies = @(); EnterpriseCAs = @([pscustomobject]@{ Name = 'Example-Sub-CA2'; DnsHostName = 'enroll.corp.example.test'; EnrollmentServers = @([pscustomobject]@{ Url = $url; AuthName = 'Kerberos'; AuthType = 2; Priority = 1; RenewalOnly = $false }) }) }
                $inv.EnterpriseCAs[0].DnsHostName = 'sub-ca02.corp.example.test'
                [void](Add-MspkiLead -Url $url -Kind 'CES' -Source 'AD:EnrollmentServices:msPKI-Enrollment-Servers' -Origin 'x' -RelatedCA 'Example-Sub-CA2')
                @(Invoke-MspkiEnrollmentServiceAnalysis -Discovery ([pscustomobject]@{ Inventory = $inv }) -TimeoutSeconds 2)
            }
        }
    }
    It 'is reported as not asked when <Name>, never as "no policy service answered", and plain HTTP is not tried' -ForEach @(
        @{ Name = 'the web certificate has expired'; Layer = 'TLS'; Code = 'OBJECT_EXPIRED' }
        @{ Name = 'the web certificate has another name'; Layer = 'TLS'; Code = 'TLS_NAME_MISMATCH' }
        @{ Name = 'the port is closed'; Layer = 'TCP'; Code = 'OBJECT_EXPIRED' }
    ) {
        $f = & $script:analyse (& $script:tls $Code -NotAfter '2026-01-24T01:14:11Z' -Names @('other.corp.example.test')) -Layer $Layer
        $c = @($f | Where-Object { $_.Category -eq 'CEP' -and $_.Target -eq 'enroll.corp.example.test' })
        $c.Count | Should -Be 1
        $c[0].Status | Should -Be 'Skipped'
        $c[0].Message | Should -Match 'could not be asked'
        $c[0].Message | Should -Not -Match 'No enrollment policy service'
        @($f | Where-Object { $_.Message -eq 'plain HTTP was asked' }).Count | Should -Be 0
        $x = InModuleScope MspkiHealthCheck -Parameters @{ F = $f } { param($F) Get-MspkiExitCode -Findings $F }
        $x | Should -Be 4 -Because 'the published address fails; the run itself is complete, so not 5'
    }
}

Describe 'An enrollment address whose server shows no certificate at all' {
    It 'has "no usable certificate" as its first cause, not "untrusted, expired or another name"' {
        $f = @(& $script:probe (& $script:tls 'TLS_HANDSHAKE_FAIL' -Subject '' -Issuer '' -NotAfter '' -Names @()))
        $f[0].Status | Should -Be 'Fail'
        $f[0].Diagnosis.Causes[0].Id | Should -Be 'no-certificate'
    }
}

Describe 'An enrollment address whose web certificate this computer does not trust' {
    It 'a self-signed certificate is named as one, and stays a Warning, now with a severity' {
        $f = @(& $script:probe (& $script:tls 'TLS_UNTRUSTED_ROOT' -Issuer 'CN=enroll.corp.example.test' -Chain @('UntrustedRoot')))
        $f[0].Status | Should -Be 'Warning'
        $f[0].Severity | Should -Be 'Medium'
        $f[0].Message | Should -Match 'its web certificate is self-signed \(no CA issued it\), and this computer does not trust it'
        $f[0].Message | Should -Not -Match 'TLS_[A-Z]'
        $f[0].Diagnosis.Causes[0].Id | Should -Be 'tls-binding'
    }
    It 'a certificate of a CA that this computer does not trust names that CA' {
        $f = @(& $script:probe (& $script:tls 'TLS_UNTRUSTED_ROOT' -Chain @('UntrustedRoot')))
        $f[0].Message | Should -Match 'does not trust the CA that issued its web certificate \(CN=Example-Sub-CA2, DC=corp'
    }
}

Describe 'A CRL address on https says the same words' {
    It 'names the reason and shows no code word' {
        $f = @(& $script:probe (& $script:tls 'OBJECT_EXPIRED' -NotAfter '2026-01-24T01:14:11Z' -Chain @('NotTimeValid')) -Kind 'CDP')
        $f[0].Status | Should -Be 'Fail'
        $f[0].Message | Should -Be 'The CRL was not downloaded from enroll.corp.example.test: its web certificate expired on 2026-01-24 01:14 UTC, so every client refuses the connection.'
    }
}
