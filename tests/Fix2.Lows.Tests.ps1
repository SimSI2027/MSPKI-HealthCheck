# FIX-2 B7: the NIGHT-1 Lows N1-01, N1-02, N1-04 and N1-06 (N1-05 and N1-12 are in Fix2.Ranking.Tests.ps1). Each test failed on the old
# behaviour, then the code was changed. Fixed, awaiting independent verification. Generic names only.
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:gen = {
        param([string]$Subject, [string]$Issuer, [bool]$Self, [string]$Role = '', [string]$Ski = '', [string]$Aki = '')
        $now = (Get-Date).ToUniversalTime()
        [pscustomobject]@{ Thumbprint = ('{0:X8}' -f [math]::Abs($Subject.GetHashCode())); Subject = $Subject; Issuer = $Issuer; NotBefore = $now.AddDays(-10); NotAfter = $now.AddDays(7300)
            KeyAlgorithm = 'RSA'; KeySize = 4096; SignatureAlgorithm = 'sha256RSA'; SignatureOid = '1.2.840.113549.1.1.11'; SelfIssued = $Self; Lifecycle = 'Current'
            CAName = (($Subject -split ',')[0] -replace '^CN=', ''); Parents = @(); Ski = $Ski; Aki = $Aki; Role = $Role; InAIA = $true; InNTAuth = $false }
    }
}

Describe 'FIX-2 B7 (N1-01): an offline standalone root that issued nothing here yet' {
    It 'is described as a trusted standalone root, meant to be offline, with no subordinate published yet' {
        $r = & $script:gen 'CN=Example-Root-CA2' 'CN=Example-Root-CA2' $true 'StandaloneRoot' 'AA'
        $f = @(InModuleScope MspkiHealthCheck -Parameters @{ G = @($r) } { param($G) Test-MspkiCaGeneration -Generations $G })
        $f.Count | Should -Be 1
        $f[0].Status | Should -Be 'Pass'
        $f[0].Role | Should -Be 'StandaloneRoot'
        $f[0].Message | Should -Match 'standalone root that this forest trusts, meant to be offline; no subordinate CA under it is published here yet'
        ($f[0].Evidence -join "`n") | Should -Match 'does not contact it'
    }
    It 'keeps the normal wording once a subordinate CA certificate under it is in AD' {
        $r = & $script:gen 'CN=Example-Root-CA2' 'CN=Example-Root-CA2' $true 'StandaloneRoot' 'AA'
        $s = & $script:gen 'CN=Example-Sub-CA2' 'CN=Example-Root-CA2' $false 'EnterpriseSubordinate' 'BB' 'AA'
        $f = @(InModuleScope MspkiHealthCheck -Parameters @{ G = @($r, $s) } { param($G) Test-MspkiCaGeneration -Generations $G })
        @($f | Where-Object { $_.Message -match 'meant to be offline' }).Count | Should -Be 0
    }
}

Describe 'FIX-2 B7 (N1-02): one certificate fact, one confidence' {
    It 'a passing validity has the confidence of the certificate''s source, not the lower confidence of an inferred lifecycle' {
        $c = New-TestCertificate -Subject 'CN=Example-Root-CA2' -DaysValid 7300
        $info = InModuleScope MspkiHealthCheck -Parameters @{ C = $c.Public } { param($C) Get-MspkiCertificateInfo -Certificate $C }
        $e = [pscustomobject]@{ Thumbprint = $c.Public.Thumbprint; CAName = 'Example-Root-CA2'; Role = 'StandaloneRoot'; Lifecycle = 'Current'; LifecycleConfidence = 'Inferred'
            LifecycleBasis = 'test'; Sources = @('AD:CertificationAuthorities'); Info = $info; Certificate = $c.Public }
        $f = @(InModuleScope MspkiHealthCheck -Parameters @{ E = $e } { param($E) Test-MspkiCACertificateHealth -Entries @($E) -TrustTest { param($tp) $true } } | ForEach-Object { $_ })
        $v = @($f | Where-Object { $_.Category -eq 'CA' -and $_.Message -match 'valid for' })[0]
        $v.Status | Should -Be 'Pass'
        $v.Confidence | Should -Be 'Referenced'
        $chain = @($f | Where-Object { $_.Category -eq 'Hierarchy' })[0]
        $v.Confidence | Should -Be $chain.Confidence
    }
}

Describe 'FIX-2 B7 (N1-04): a CA that cannot be read' {
    It 'says that its AIA and CDP design was not judged, instead of silently dropping the check' {
        $f = @(InModuleScope MspkiHealthCheck {
                Reset-MspkiLeadRegistry
                $ca = [pscustomobject]@{ Name = 'Example-Sub-CA'; DnsHostName = 'sub-ca01.corp.example.test'; Certificates = @(); Templates = @() }
                $inv = [pscustomobject]@{ EnterpriseCAs = @($ca); Leads = @(); CertificationAuthorities = @(); NTAuth = @(); CACertificates = @() }
                $d = [pscustomobject]@{ Inventory = $inv; CAProperties = @{}; Certificates = @{} }
                Invoke-MspkiHierarchyAnalysis -Discovery $d -Findings @() -SkipNetwork
            })
        $n = @($f | Where-Object { $_.Message -match 'AIA and CDP design of Example-Sub-CA was not judged' })
        $n.Count | Should -Be 1
        $n[0].Status | Should -Be 'Information'
        (InModuleScope MspkiHealthCheck -Parameters @{ F = $n[0] } { param($F) Get-MspkiFindingDiagnosis -Finding $F }).Topic | Should -Be 'CA_URLS_NOT_JUDGED'
    }
}

Describe 'FIX-2 B7 (N1-06): no reverse zone, a DNS alias' {
    It 'counts addresses, not names: an alias with its host''s address is not one more host needing a PTR record' {
        $f = InModuleScope MspkiHealthCheck {
            [void](Initialize-MspkiRun); Reset-MspkiProbeCache; Reset-MspkiEntityGraph
            $hosts = @('web01.corp.example.test', 'pki.corp.example.test', 'sub-ca01.corp.example.test')
            foreach ($h in $hosts) { [void](Add-MspkiHostEntity -HostName $h) }
            Mock Resolve-MspkiDnsIdentity {
                foreach ($h in $HostName) {
                    $a = $(if ($h -like 'sub-ca01*') { '192.0.2.6' } else { '192.0.2.12' })
                    [pscustomobject]@{ Target = $h; QueryName = $h; Chain = @($h); A = @($a); AAAA = @(); Lookup = 'Found'; Method = 'DnsClient'; Error = ''; FromCache = $false
                        Ptr = @([pscustomobject]@{ Address = $a; Lookup = 'NoRecord'; Names = @(); Error = '' }) }
                }
            }
            Mock Invoke-MspkiTimeLimitedScript {
                $out = foreach ($z in @($ArgumentList[0])) { @{ Zone = $z; State = 'NameError'; SoaName = ''; ErrorCode = 9003; Error = 'DNS name does not exist' } }
                [pscustomobject]@{ Completed = $true; TimedOut = $false; ElapsedMs = 20; Errors = @(); Output = @($out) }
            }
            @(Invoke-MspkiEndpointIdentityAnalysis -Inventory ([pscustomobject]@{ AdContext = $null; EnterpriseCAs = @() }) -TimeoutSeconds 3)
        }
        $p = @($f | Where-Object { $_.Category -eq 'Identity' -and $_.StatusCode -eq 'NOT_CONFIGURED' })
        $p.Count | Should -Be 1
        $p[0].Message | Should -Match 'the 2 PKI host addresses \(3 names'
        $p[0].Message | Should -Not -Match '3 PKI hosts'
        ($p[0].Evidence -join "`n") | Should -Match 'PTR 192\.0\.2\.12: no record \((web01|pki)\.corp\.example\.test, (web01|pki)\.corp\.example\.test\)'
    }
}

Describe 'FIX-6 (AUDIT-6B A6B-40): a CA that cannot be read, judged from a certificate it issued' {
    BeforeAll {
        $script:ca = New-TestCertificate -Subject 'CN=Example-Sub-CA'
        $script:other = New-TestCertificate -Subject 'CN=Example-Sub-CA'
        $script:leaf = New-TestCertificate -Subject 'CN=web01.corp.example.test' -Signer $script:ca.Full -CdpUrls @('ldap:///CN=Example-Sub-CA,CN=sub-ca01,CN=CDP,CN=Public Key Services,CN=Services,CN=Configuration,DC=corp,DC=example,DC=test?certificateRevocationList?base?objectClass=cRLDistributionPoint') -AiaUrls @('ldap:///CN=Example-Sub-CA,CN=AIA,CN=Public Key Services,CN=Services,CN=Configuration,DC=corp,DC=example,DC=test?cACertificate?base?objectClass=certificationAuthority')
        $script:forged = New-TestCertificate -Subject 'CN=web02.corp.example.test' -Signer $script:other.Full -CdpUrls @('http://pki.example.test/x.crl')
    }
    It 'takes the AIA and CDP addresses from a certificate whose signature verifies with the CA certificate, and says where it was found' {
        $r = InModuleScope MspkiHealthCheck -Parameters @{ C = $script:ca.Public; L = $script:leaf.Public; F = $script:forged.Public } { param($C, $L, $F)
            Get-MspkiIssuedCertificateUrlSource -CAName 'Example-Sub-CA' -CACertificates @($C) -Candidates @([pscustomobject]@{ Certificate = $F; Where = 'served by web02.corp.example.test:443' }, [pscustomobject]@{ Certificate = $L; Where = 'LocalMachine\My on this computer' }) }
        $r | Should -Not -BeNullOrEmpty
        @($r.CDP)[0] | Should -Match '^ldap:///CN=Example-Sub-CA'
        @($r.AIA).Count | Should -Be 1
        $r.From | Should -Match 'web01\.corp\.example\.test.*LocalMachine\\My on this computer.*signature verified'
    }
    It 'uses nothing when no candidate verifies with the CA certificate' {
        $r = InModuleScope MspkiHealthCheck -Parameters @{ C = $script:ca.Public; F = $script:forged.Public } { param($C, $F)
            Get-MspkiIssuedCertificateUrlSource -CAName 'Example-Sub-CA' -CACertificates @($C) -Candidates @([pscustomobject]@{ Certificate = $F; Where = 'x' }) }
        $r | Should -BeNullOrEmpty
    }
    It 'the "not judged" note says exactly where it looked' {
        $f = @(InModuleScope MspkiHealthCheck {
                Reset-MspkiLeadRegistry
                $ca = [pscustomobject]@{ Name = 'Example-Sub-CA'; DnsHostName = 'sub-ca01.corp.example.test'; Certificates = @(); Templates = @() }
                $inv = [pscustomobject]@{ EnterpriseCAs = @($ca); Leads = @(); CertificationAuthorities = @(); NTAuth = @(); CACertificates = @() }
                Invoke-MspkiHierarchyAnalysis -Discovery ([pscustomobject]@{ Inventory = $inv; CAProperties = @{}; Certificates = @{} }) -Findings @() -SkipNetwork
            })
        @($f | Where-Object { $_.Message -match 'was not judged' })[0].Message | Should -Match 'no certificate it issued, with a signature that verifies, was found on this computer or among the server certificates'
    }
}
