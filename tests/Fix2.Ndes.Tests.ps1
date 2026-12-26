# FIX-2 B4 (N1-17 and the stopped NDES site): an NDES server stays in the run when its RA templates are unpublished (expected but missing,
# Warning), and a known NDES server that does not answer says plainly that SCEP is not reachable. Red on the old behaviour, then green.
# Fixed, awaiting independent verification.
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:enrollGuid = '0e10c968-78fb-11d2-90d4-00c04f79dc55'
    $script:svc = 'S-1-5-21-1111-2222-3333-1500'
    $script:ra = [pscustomobject]@{ Name = 'CEPEncryption'; DisplayName = 'CEP Encryption'; SchemaVersion = 1; NameFlag = [int64]1; EnrollmentFlag = [int64]0; RaSignature = 0
        Eku = @('1.3.6.1.4.1.311.20.2.1'); ApplicationPolicies = @(); RaApplicationPolicies = @(); AclError = ''
        Acl = @(@{ Sid = $script:svc; Principal = 'CORP\ndes-svc'; Type = 'Allow'; Mask = [int64]0x100; ObjectType = $script:enrollGuid; InheritOnly = $false; Inherited = $false; Rights = @('Enroll') }) }
}

Describe 'FIX-2 B4: N1-17, RA templates unpublished' {
    It 'keeps the principals of an RA template that no CA publishes (the template still names the NDES account)' {
        $r = InModuleScope MspkiHealthCheck -Parameters @{ T = $script:ra } { param($T) Get-MspkiNdesTemplatePrincipal -Templates @($T) -PublishedNames @() }
        @($r.Templates).Count | Should -Be 1
        @($r.Templates)[0].Published | Should -BeFalse
        @($r.Principals | Where-Object { $_.Sid -eq $script:svc }).Count | Should -Be 1
    }
    It 'is a Warning that names the NDES server when none of the RA templates is published' {
        $res = [pscustomobject]@{ Templates = @([pscustomobject]@{ Name = 'CEPEncryption'; Why = 'name'; Published = $false })
            Principals = @([pscustomobject]@{ Sid = $script:svc; Principal = 'CORP\ndes-svc'; Class = 'Candidate'; Templates = @('CEPEncryption'); Lookup = 'Found'
                    Account = [pscustomobject]@{ SamAccountName = 'ndes-svc'; Class = 'user'; Disabled = $false; Spns = @('HTTP/ndes01.corp.example.test') }; Hosts = @('ndes01.corp.example.test') })
            Hosts = @([pscustomobject]@{ Host = 'ndes01.corp.example.test'; Templates = @('CEPEncryption') }); Lookups = 1; Server = '' }
        $f = @(InModuleScope MspkiHealthCheck -Parameters @{ R = $res } { param($R) Get-MspkiNdesTemplateAccessFinding -Result $R })
        $f.Count | Should -Be 1
        $f[0].Status | Should -Be 'Warning'
        $f[0].Message | Should -Match 'no Enterprise CA publishes them'
        $f[0].Message | Should -Match 'still name the NDES server\(s\) ndes01\.corp\.example\.test'
        $d = InModuleScope MspkiHealthCheck -Parameters @{ F = $f[0] } { param($F) Get-MspkiFindingDiagnosis -Finding $F }
        $d.Topic | Should -Be 'NDES_RA_TEMPLATE_UNPUBLISHED'
        @($d.Causes)[0].Id | Should -Be 'unpublished-after-setup'
        $d.Conclusion | Should -Be 'SeveralFit' -Because 'a retired NDES server leaves the same traces (D114)'
        # LAB-5: this forest-wide finding does not read which NDES server needs the templates or which CA it uses, so it never carries
        # the cause RP-17 repairs (FixCoverage NotConfirmedHere); only the NDES host's own finding does.
        @(@($f[0].ConfirmedCauses) | Where-Object { $_ }).Count | Should -Be 0
    }
    It 'stays Information when no NDES host is named' {
        $res = [pscustomobject]@{ Templates = @([pscustomobject]@{ Name = 'CEPEncryption'; Why = 'name'; Published = $false }); Principals = @(); Hosts = @(); Lookups = 0; Server = '' }
        $f = @(InModuleScope MspkiHealthCheck -Parameters @{ R = $res } { param($R) Get-MspkiNdesTemplateAccessFinding -Result $R })
        $f[0].Status | Should -Be 'Information'
    }
}

Describe 'FIX-2 B4: a stopped NDES site is reported clearly' {
    It 'says first that SCEP is not reachable on the known NDES server, with what was tried, and gets its own topic' {
        Mock -ModuleName MspkiHealthCheck Get-MspkiNdesTransport { [pscustomobject]@{ Dns = [pscustomobject]@{ Status = 'Pass'; Addresses = @('192.0.2.4'); Error = '' }; Chosen = $null; Attempts = @('TCP 443: TIMEOUT', 'TCP 80: TIMEOUT'); FailCode = 'TIMEOUT'; FailLayer = 'Tcp'; Tls = $null } }
        $r = InModuleScope MspkiHealthCheck {
            Reset-MspkiLeadRegistry; Reset-MspkiProbeCache
            $lead = Add-MspkiLead -Url 'https://ndes01.corp.example.test/certsrv/mscep/mscep.dll' -Kind NDES -Source 'test:ndes' -Origin 'test fixture'
            $info = [pscustomobject]@{ Origin = 'Probable'; Lines = @('Enroll on the NDES RA template(s) CEPEncryption is held by ndes-svc (user)'); Sources = @('test:ndes'); RelatedCAs = @('Example-Sub-CA') }
            Test-MspkiNdesHost -Lead $lead -Info $info -TimeoutSeconds 1
        }
        $f = @($r.Findings)[0]
        $f.Status | Should -Be 'Warning'
        $f.Message | Should -Match 'SCEP is not reachable on this NDES server'
        $f.Message | Should -Match 'TCP 443: TIMEOUT; TCP 80: TIMEOUT'
        $d = InModuleScope MspkiHealthCheck -Parameters @{ F = $f } { param($F) Get-MspkiFindingDiagnosis -Finding $F }
        $d.Topic | Should -Be 'NDES_UNREACHABLE'
    }
}
