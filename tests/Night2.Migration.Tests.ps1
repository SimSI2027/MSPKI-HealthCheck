# NIGHT-2, slice MIG-1 (docs/MIGRATION-DESIGN.md, docs/MIG-1.md): the Migration Planner, scenario "Replace a server", CA role.
# Synthetic fixtures for every MIG-1 rule (MR-01, 02, 06, 07, 13, 14, 16, 17, 18; MR-19 and MR-20 always shown) with false-positive cases
# (an offline root, separated roles, alias-only addresses), the verdict and complexity, the runbook (rights per step, "Before you start"),
# the Migration view model, the exports and the before/after comparison. Static checks: the product never runs a runbook command, and
# migration results never change the exit code.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:SrcRoot = Join-Path (Split-Path -Parent $PSScriptRoot) 'src'
    $script:Now = [datetime]::new(2027, 1, 15, 12, 0, 0, [DateTimeKind]::Utc)
    $script:TpRoot = ('A' * 40); $script:TpIss = ('B' * 40); $script:TpOld = ('C' * 40)
    # One synthetic run: an offline root (Example Root CA) and an Enterprise issuing CA (Example Issuing CA) on ca01, a second CA on ca02.
    # $Mutate changes it per test.
    $script:NewRun = {
        param([scriptblock]$Mutate = $null)
        $iss = 'Example Issuing CA'; $h = 'ca01.corp.example.test'
        $ldapBase = 'CN=Public%20Key%20Services,CN=Services,CN=Configuration,DC=corp,DC=example,DC=test'
        $run = [pscustomobject]@{
            RunInfo   = [pscustomobject]@{ StartedUtc = $script:Now.ToString('yyyy-MM-ddTHH:mm:ssZ'); UserContext = 'CORP\pkiadmin'; IsAdmin = $true }
            Findings  = @()
            Inventory = [pscustomobject]@{
                EnterpriseCAs  = @(
                    [pscustomobject]@{ Name = $iss; DnsHostName = $h; Config = ($h + '\' + $iss); Templates = @('WebServer', 'ExampleOnlyHere'); Properties = [pscustomobject]@{ CATypeName = 'EnterpriseSubordinate'; KraCertCount = 0 } }
                    [pscustomobject]@{ Name = 'Example Other CA'; DnsHostName = 'ca02.corp.example.test'; Config = 'ca02.corp.example.test\Example Other CA'; Templates = @('WebServer'); Properties = [pscustomobject]@{ CATypeName = 'EnterpriseSubordinate'; KraCertCount = 0 } }
                )
                Hierarchy      = [pscustomobject]@{ Hierarchies = @([pscustomobject]@{ Nodes = @(
                                [pscustomobject]@{ Key = 'dn:cn=example root ca'; Name = 'Example Root CA'; CAName = ''; Kind = 'OfflineRoot'; Host = ''; Thumbprint = $script:TpRoot; SubjectKeyId = 'A1A1' }
                                [pscustomobject]@{ Key = 'ca:' + $iss; Name = $iss; CAName = $iss; Kind = 'EnterpriseSubordinate'; Host = $h; Thumbprint = $script:TpIss; SubjectKeyId = 'B2B2' }) }) }
                CACertificates = @()
                CdpObjects     = @([pscustomobject]@{ CAName = $iss; HostName = 'CA01'; KeyIndex = 0 })
                Leads          = @(
                    [pscustomobject]@{ Kind = 'CDP'; UrlType = 'Http'; Url = 'http://ca01.corp.example.test/CertEnroll/Example%20Issuing%20CA.crl'; Host = 'ca01.corp.example.test'; Sources = @('CA:' + $iss + ':CertCdpUrls') }
                    [pscustomobject]@{ Kind = 'AIA'; UrlType = 'Http'; Url = 'http://pki.corp.example.test/pki/issuing.crt'; Host = 'pki.corp.example.test'; Sources = @('CA:' + $iss + ':CertAiaUrls') }
                    [pscustomobject]@{ Kind = 'CDP'; UrlType = 'Ldap'; Url = ('ldap:///CN=Example%20Issuing%20CA,CN=CA01,CN=CDP,' + $ldapBase + '?certificateRevocationList?base?objectClass=cRLDistributionPoint'); Host = ''; Sources = @('CA:' + $iss + ':CertCdpUrls') }
                    [pscustomobject]@{ Kind = 'CDP'; UrlType = 'Http'; Url = 'http://web01.corp.example.test/pki/root.crl'; Host = 'web01.corp.example.test'; Sources = @('Cert:' + $script:TpIss + ':CDP') }
                    [pscustomobject]@{ Kind = 'AIA'; UrlType = 'Ldap'; Url = ('ldap:///CN=Example%20Root%20CA,CN=AIA,' + $ldapBase + '?cACertificate?base?objectClass=certificationAuthority'); Host = ''; Sources = @('Cert:' + $script:TpIss + ':AIA') }
                )
                CaSettings     = @([pscustomobject]@{ CA = $iss; Host = $h; Outcome = 'Read'; PolicyModule = 'CertificateAuthority_MicrosoftDefault.Policy'
                        Platform = [pscustomobject]@{ OsRead = $true; OsBuild = '26100'; CspRead = $true; CspProvider = 'Microsoft Software Key Storage Provider' }
                        Migration = [pscustomobject]@{ ExitModulesRead = $true; ExitModules = @('CertificateAuthority_MicrosoftDefault.Exit')
                            PeriodsRead = $true; Periods = [pscustomobject]@{ Validity = '2 Years'; Crl = '1 Weeks'; DeltaCrl = '1 Days' }
                            PublicationRead = $true; CrlPublicationUrls = @('65:C:\Windows\system32\CertSrv\CertEnroll\%3%8%9.crl'); CaCertPublicationUrls = @('1:C:\Windows\system32\CertSrv\CertEnroll\%1_%3%4.crt')
                            DatabaseRead = $true; Database = [pscustomobject]@{ DatabaseDirectory = 'C:\Windows\system32\CertLog'; LogDirectory = 'C:\Windows\system32\CertLog'; DatabaseBytes = [int64]1GB; LogBytes = [int64]10MB }
                            CaPolicy = [pscustomobject]@{ Read = $true; Present = $true; Path = 'C:\Windows\CAPolicy.inf'; Size = 300; LastModified = '2026-01-01T00:00:00Z' } } })
                EndpointTable  = [pscustomobject]@{ Rows = @() }
            }
            Graph     = [pscustomobject]@{ Entities = @(
                    [pscustomobject]@{ Id = 'cacert:' + $script:TpRoot.ToLowerInvariant(); Type = 'CACertificate'; Name = 'CN=Example Root CA'; Properties = [pscustomobject]@{ CAName = 'Example Root CA'; SubjectKeyId = 'A1A1'; AuthorityKeyId = 'A1A1'; SelfIssued = $true; Lifecycle = 'Current'; NotAfter = '2045-01-01T00:00:00Z'; KeyText = 'RSA 4096'; KeyClass = 'Classic'; SignatureText = 'sha256RSA'; Subject = 'CN=Example Root CA' } }
                    [pscustomobject]@{ Id = 'cacert:' + $script:TpIss.ToLowerInvariant(); Type = 'CACertificate'; Name = 'CN=Example Issuing CA'; Properties = [pscustomobject]@{ CAName = $iss; SubjectKeyId = 'B2B2'; AuthorityKeyId = 'A1A1'; SelfIssued = $false; Lifecycle = 'Current'; NotAfter = '2032-01-01T00:00:00Z'; KeyText = 'RSA 2048'; KeyClass = 'Classic'; SignatureText = 'sha256RSA'; Subject = 'CN=Example Issuing CA' } }
                    [pscustomobject]@{ Id = 'crl:a1a1:base'; Type = 'CRL'; Name = 'Base CRL of CN=Example Root CA'; Properties = [pscustomobject]@{ AuthorityKeyId = 'A1A1'; IsDelta = $false; NextUpdate = '2027-04-25T12:00:00Z'; ThisUpdate = '2026-10-25T12:00:00Z'; CrlNumber = '0A' } }
                    [pscustomobject]@{ Id = 'crl:b2b2:base'; Type = 'CRL'; Name = 'Base CRL of CN=Example Issuing CA'; Properties = [pscustomobject]@{ AuthorityKeyId = 'B2B2'; IsDelta = $false; NextUpdate = '2027-01-20T12:00:00Z'; ThisUpdate = '2027-01-13T12:00:00Z'; CrlNumber = '2F' } }
                    [pscustomobject]@{ Id = 'host:ca01.corp.example.test'; Type = 'Host'; Name = 'ca01.corp.example.test'; Properties = [pscustomobject]@{ Addresses = @('192.0.2.11'); DnsLookup = 'Found' } }
                    [pscustomobject]@{ Id = 'host:pki.corp.example.test'; Type = 'Host'; Name = 'pki.corp.example.test'; Properties = [pscustomobject]@{ Addresses = @('192.0.2.11'); CanonicalName = 'ca01.corp.example.test'; AliasChain = @('pki.corp.example.test', 'ca01.corp.example.test'); DnsLookup = 'Found' } }
                    [pscustomobject]@{ Id = 'host:web01.corp.example.test'; Type = 'Host'; Name = 'web01.corp.example.test'; Properties = [pscustomobject]@{ Addresses = @('192.0.2.20'); DnsLookup = 'Found' } }
                    [pscustomobject]@{ Id = 'host:cdn.corp.example.test'; Type = 'Host'; Name = 'cdn.corp.example.test'; Properties = [pscustomobject]@{ Addresses = @('192.0.2.20'); CanonicalName = 'web01.corp.example.test'; AliasChain = @('cdn.corp.example.test', 'web01.corp.example.test'); DnsLookup = 'Found' } }
                ) }
        }
        if ($null -ne $Mutate) { & $Mutate $run }
        return $run
    }
    $script:Plan = {
        param($Run, [string]$Server = 'ca01.corp.example.test', [string]$TargetHost = '')
        InModuleScope MspkiHealthCheck -Parameters @{ R = $Run; S = $Server; T = $TargetHost; N = $script:Now } { param($R, $S, $T, $N) New-MspkiMigrationPlan -Results $R -Server $S -TargetHost $T -Now $N }
    }
    $script:Rule = { param($Plan, [string]$Id) @($Plan.Plans[0].Rules | Where-Object { $_.Rule -eq $Id })[0] }
    $script:Steps = { param($Plan) @($Plan.Plans[0].Runbook.Steps | ForEach-Object { $_.Id }) }
}

Describe 'Picking a server' {
    It 'lists each host of an Enterprise CA and each offline root (no host name)' {
        $c = InModuleScope MspkiHealthCheck -Parameters @{ R = (& $script:NewRun) } { param($R) @(Get-MspkiMigrationCandidate -Results $R) }
        @($c | ForEach-Object { $_.Id }) | Should -Be @('server:ca01.corp.example.test', 'server:ca02.corp.example.test', 'offlineroot:example root ca')
        @($c | Where-Object Kind -eq 'OfflineRoot')[0].Host | Should -Be ''
    }
    It 'picks by short host name or CA name, and names the candidates when nothing matches' {
        (& $script:Plan (& $script:NewRun) 'ca01').Subject.Id | Should -Be 'server:ca01.corp.example.test'
        (& $script:Plan (& $script:NewRun) 'Example Root CA').Subject.Kind | Should -Be 'OfflineRoot'
        { & $script:Plan (& $script:NewRun) 'nothere' } | Should -Throw '*Servers a plan can be made for*ca01.corp.example.test*'
    }
}

Describe 'Facts and evidence states' {
    It 'refuses an Inaccessible fact without the right, and an Unresolved or Inferred fact without the reason' {
        InModuleScope MspkiHealthCheck {
            { New-MspkiMigrationFact -Id x -Name x -State Inaccessible } | Should -Throw '*right*'
            { New-MspkiMigrationFact -Id x -Name x -State Unresolved } | Should -Throw
            { New-MspkiMigrationFact -Id x -Name x -State Inferred } | Should -Throw
            (New-MspkiMigrationFact -Id x -Name x -State NotApplicable -Reason 'offline').State | Should -Be 'NotApplicable'
        }
    }
    It 'names the right when the CA-side settings were refused, and never guesses a value' {
        $p = & $script:Plan (& $script:NewRun { param($r) $r.Inventory.CaSettings[0].Outcome = 'Denied'; $r.Inventory.CaSettings[0].Migration = $null })
        $f = @($p.Plans[0].Facts | Where-Object Id -eq 'ca.database')[0]
        $f.State | Should -Be 'Inaccessible'
        $f.Right | Should -Match 'local Administrators on ca01\.corp\.example\.test'
        $f.Value | Should -BeNullOrEmpty
        (& $script:Rule $p 'MR-13').Result | Should -Be 'NotKnown'
        (& $script:Rule $p 'MR-13').Message | Should -Match 'needs local Administrators'
    }
    It 'says a result without the migration reads is from an older version' {
        $p = & $script:Plan (& $script:NewRun { param($r) $r.Inventory.CaSettings[0].Migration = $null })
        @($p.Plans[0].Facts | Where-Object Id -eq 'ca.capolicy')[0].Reason | Should -Match 'older|version without'
    }
}

Describe 'Address classification (MR-01, MR-02)' {
    BeforeAll {
        $script:Cls = { param([string]$Url) InModuleScope MspkiHealthCheck -Parameters @{ U = $Url; G = (& $script:NewRun).Graph } { param($U, $G) Get-MspkiMigrationAddressClass -Url $U -SourceHost 'ca01.corp.example.test' -SourceAddresses @('192.0.2.11') -HostIndex (Get-MspkiMigrationHostIndex -Graph $G) } }
    }
    It 'tells host name, short name, address, alias, alias elsewhere, other host and unresolved apart' {
        (& $script:Cls 'http://ca01.corp.example.test/x.crl').Class | Should -Be 'HostName'
        (& $script:Cls 'http://ca01/x.crl').Class | Should -Be 'HostName'
        (& $script:Cls 'http://192.0.2.11/x.crl').Class | Should -Be 'HostAddress'
        (& $script:Cls 'http://pki.corp.example.test/x.crl').Class | Should -Be 'Alias'
        (& $script:Cls 'http://cdn.corp.example.test/x.crl').Class | Should -Be 'AliasElsewhere'
        (& $script:Cls 'http://web01.corp.example.test/x.crl').Class | Should -Be 'OtherHost'
        (& $script:Cls 'http://unknown.corp.example.test/x.crl').Class | Should -Be 'Unresolved'
    }
    It 'flags a directory CDP path that names the host container, but not an AIA path whose CA name equals the host''s short name' {
        $b = 'CN=Public%20Key%20Services,CN=Services,CN=Configuration,DC=corp,DC=example,DC=test'
        (& $script:Cls ('ldap:///CN=Example%20Issuing%20CA,CN=CA01,CN=CDP,' + $b + '?certificateRevocationList')).Class | Should -Be 'DirectoryHostPath'
        (& $script:Cls ('ldap:///CN=CA01,CN=AIA,' + $b + '?cACertificate')).Class | Should -Be 'DirectoryPath'
        (& $script:Cls ('ldap:///CN=Example%20Issuing%20CA,CN=OTHERHOST,CN=CDP,' + $b + '?certificateRevocationList')).Class | Should -Be 'DirectoryPath'
    }
    It 'makes MR-01 a blocker for host-named addresses and MR-02 a prerequisite for the alias' {
        $p = & $script:Plan (& $script:NewRun)
        (& $script:Rule $p 'MR-01').Result | Should -Be 'Blocker'
        @((& $script:Rule $p 'MR-01').Evidence).Count | Should -Be 2
        (& $script:Rule $p 'MR-02').Result | Should -Be 'Prerequisite'
        & $script:Steps $p | Should -Contain 'S-08'
        & $script:Steps $p | Should -Contain 'X-10'
        & $script:Steps $p | Should -Contain 'R-03'
    }
    It 'false positive, alias-only addresses: no MR-01 blocker' {
        $p = & $script:Plan (& $script:NewRun { param($r) $r.Inventory.Leads = @($r.Inventory.Leads | Where-Object { $_.Url -like 'http://pki.*' -or $_.Url -like '*CN=AIA*' }) })
        (& $script:Rule $p 'MR-01').Result | Should -Be 'Info'
        (& $script:Rule $p 'MR-02').Result | Should -Be 'Prerequisite'
        & $script:Steps $p | Should -Not -Contain 'S-08'
    }
    It 'false positive, separated roles: addresses served by another web server are neither MR-01 nor MR-02' {
        $p = & $script:Plan (& $script:NewRun { param($r) foreach ($l in $r.Inventory.Leads) { if ($l.UrlType -eq 'Http') { $l.Url = $l.Url -replace '//(ca01|pki)\.', '//cdn.'; $l.Host = 'cdn.corp.example.test' } }; $r.Inventory.Leads = @($r.Inventory.Leads | Where-Object { $_.UrlType -eq 'Http' }) })
        (& $script:Rule $p 'MR-01').Result | Should -Be 'Info'
        (& $script:Rule $p 'MR-02').Result | Should -Be 'Info'
        @($p.Plans[0].Addresses | Where-Object Class -eq 'AliasElsewhere').Count | Should -BeGreaterThan 0
    }
    It 'gives the latest expiry: confirmed from carriers, an upper bound for configured addresses' {
        $p = & $script:Plan (& $script:NewRun) 'Example Root CA'
        $a = @($p.Plans[0].Addresses | Where-Object { $_.Url -like 'http://web01*' })[0]
        $a.LatestExpiry | Should -Be '2032-01-01T00:00:00Z'
        $a.LatestExpiryState | Should -Be 'Confirmed'
        $p2 = & $script:Plan (& $script:NewRun)
        @($p2.Plans[0].Addresses | Where-Object { $_.Url -like 'http://ca01*' })[0].LatestExpiryState | Should -Be 'Inferred'
    }
}

Describe 'Offline root (false-positive case: no enrolment object is not a fault)' {
    It 'marks the host rules not applicable and gives the CRL window (MR-14)' {
        $p = & $script:Plan (& $script:NewRun) 'Example Root CA'
        (& $script:Rule $p 'MR-01').Result | Should -Be 'NotApplicable'
        (& $script:Rule $p 'MR-02').Result | Should -Be 'NotApplicable'
        (& $script:Rule $p 'MR-18').Result | Should -Be 'NotApplicable'
        (& $script:Rule $p 'MR-14').Result | Should -Be 'Prerequisite'
        (& $script:Rule $p 'MR-14').Message | Should -Match '2027-04-25'
        @($p.Plans[0].Facts | Where-Object Id -eq 'ca.host')[0].State | Should -Be 'NotApplicable'
    }
    It 'builds the offline steps and leaves out the enterprise ones' {
        $s = & $script:Steps (& $script:Plan (& $script:NewRun) 'Example Root CA')
        $s | Should -Contain 'X-07'; $s | Should -Contain 'S-03'; $s | Should -Contain 'P-07'; $s | Should -Contain 'X-14'
        $s | Should -Not -Contain 'X-06'; $s | Should -Not -Contain 'S-02'; $s | Should -Not -Contain 'X-12'; $s | Should -Not -Contain 'V-01'
    }
    It 'names the offline root''s own administrators for the steps on it, never an online CA''s rights' {
        $p = & $script:Plan (& $script:NewRun) 'Example Root CA'
        $r = @($p.Plans[0].Runbook.BeforeYouStart.Rights | ForEach-Object { $_.Right + ' @ ' + $_.Where })
        $r | Should -Contain 'The offline root''s local Administrators @ the offline root (old and new), with no network'
        @($r | Where-Object { $_ -match 'CA Administrator|the source server|the target server' }).Count | Should -Be 0
    }
    It 'names the root''s CDP container from its directory address' {
        $p = & $script:Plan (& $script:NewRun { param($r) $r.Inventory.Leads += [pscustomobject]@{ Kind = 'CDP'; UrlType = 'Ldap'; Url = 'ldap:///CN=Example%20Root%20CA,CN=ROOTPC,CN=CDP,CN=Public%20Key%20Services,CN=Services,CN=Configuration,DC=corp,DC=example,DC=test?certificateRevocationList'; Host = ''; Sources = @('Cert:' + $script:TpIss + ':CDP') } }) 'Example Root CA'
        $p.Plans[0].Runbook.Placeholders.RootCdpContainer | Should -Be 'ROOTPC'
    }
    It 'makes an expired root CRL a blocker' {
        $p = & $script:Plan (& $script:NewRun { param($r) $r.Graph.Entities[2].Properties.NextUpdate = '2027-01-01T00:00:00Z' }) 'Example Root CA'
        (& $script:Rule $p 'MR-14').Result | Should -Be 'Blocker'
    }
}

Describe 'Configuration rules (MR-06, MR-07, MR-13)' {
    It 'MR-06: a custom exit module is a blocker and adds the module steps; the default is info' {
        (& $script:Rule (& $script:Plan (& $script:NewRun)) 'MR-06').Result | Should -Be 'Info'
        $p = & $script:Plan (& $script:NewRun { param($r) $r.Inventory.CaSettings[0].Migration.ExitModules = @('CertificateAuthority_MicrosoftDefault.Exit', 'Example.CustomExit') })
        (& $script:Rule $p 'MR-06').Result | Should -Be 'Blocker'
        (& $script:Rule $p 'MR-06').Message | Should -Match 'Example\.CustomExit'
        & $script:Steps $p | Should -Contain 'S-05'
        @($p.Plans[0].Runbook.Steps | Where-Object Id -eq 'S-05')[0].Command | Should -Match '<UNRESOLVED:'
    }
    It 'MR-07: CAPolicy.inf present adds the copy steps; absent leaves them out' {
        $p = & $script:Plan (& $script:NewRun)
        (& $script:Rule $p 'MR-07').Result | Should -Be 'Prerequisite'
        & $script:Steps $p | Should -Contain 'P-04'; & $script:Steps $p | Should -Contain 'S-06'
        $p2 = & $script:Plan (& $script:NewRun { param($r) $r.Inventory.CaSettings[0].Migration.CaPolicy.Present = $false })
        (& $script:Rule $p2 'MR-07').Result | Should -Be 'Info'
        & $script:Steps $p2 | Should -Not -Contain 'P-04'
    }
    It 'MR-13: 10 GB or more is a prerequisite' {
        (& $script:Rule (& $script:Plan (& $script:NewRun)) 'MR-13').Result | Should -Be 'Info'
        (& $script:Rule (& $script:Plan (& $script:NewRun { param($r) $r.Inventory.CaSettings[0].Migration.Database.DatabaseBytes = [int64]12GB })) 'MR-13').Result | Should -Be 'Prerequisite'
    }
}

Describe 'Identity and template rules (MR-16, MR-17, MR-18)' {
    It 'MR-16: a post-quantum key needs the right Windows build on the target' {
        $p = & $script:Plan (& $script:NewRun { param($r) $r.Graph.Entities[1].Properties.KeyClass = 'PostQuantum'; $r.Graph.Entities[1].Properties.KeyText = 'ML-DSA-65' })
        (& $script:Rule $p 'MR-16').Result | Should -Be 'Prerequisite'
        (& $script:Rule $p 'MR-16').Message | Should -Match 'KB5087539'
        (& $script:Rule (& $script:Plan (& $script:NewRun)) 'MR-16').Result | Should -Be 'Info'
    }
    It 'MR-17: a CA certificate near its end is a risk and adds the renewal decision' {
        $p = & $script:Plan (& $script:NewRun { param($r) $r.Graph.Entities[1].Properties.NotAfter = '2027-03-01T00:00:00Z' })
        (& $script:Rule $p 'MR-17').Result | Should -Be 'Risk'
        & $script:Steps $p | Should -Contain 'P-08'
    }
    It 'MR-18: templates only on this CA are a risk with the window unresolved; shared templates are not' {
        $p = & $script:Plan (& $script:NewRun)
        (& $script:Rule $p 'MR-18').Result | Should -Be 'Risk'
        (& $script:Rule $p 'MR-18').Evidence | Should -Be @('ExampleOnlyHere')
        (& $script:Rule $p 'MR-18').Message | Should -Match '<UNRESOLVED: cutover window length>'
        (& $script:Rule (& $script:Plan (& $script:NewRun { param($r) $r.Inventory.EnterpriseCAs[0].Templates = @('WebServer') })) 'MR-18').Result | Should -Be 'Info'
    }
    It 'MR-19 and MR-20 are always shown and never claimed complete; MR-19 says the paths are tested from this computer only' {
        $p = & $script:Plan (& $script:NewRun)
        (& $script:Rule $p 'MR-19').Message | Should -Match 'from the computer it runs on only'
        (& $script:Rule $p 'MR-20').Message | Should -Match 'never complete'
    }
}

Describe 'Verdict and complexity' {
    It 'takes the worst component, counts, and names the drivers' {
        $v = (& $script:Plan (& $script:NewRun)).Plans[0].Verdict
        $v.Overall | Should -Be 'Blocked'
        $v.OverallText | Should -Match '^Blocked: 1 blocker, 2 prerequisites, 1 risk$'
        @($v.Drivers | ForEach-Object { $_.Rule }) | Should -Contain 'MR-01'
        $v.Complexity | Should -Be 'High'
        $v.Partial | Should -BeFalse
    }
    It 'is Ready with Low complexity when nothing applies, and says when evidence is partial' {
        $clean = & $script:NewRun { param($r) $r.Inventory.Leads = @($r.Inventory.Leads | Where-Object { $_.Url -like '*CN=AIA*' }); $r.Inventory.EnterpriseCAs[0].Templates = @('WebServer'); $r.Inventory.CaSettings[0].Migration.CaPolicy.Present = $false }
        $v = (& $script:Plan $clean).Plans[0].Verdict
        $v.Overall | Should -Be 'Ready'
        $v.Complexity | Should -Be 'Low'
        $p = (& $script:Plan (& $script:NewRun { param($r) $r.Inventory.CaSettings[0].Outcome = 'Denied' })).Plans[0].Verdict
        $p.Partial | Should -BeTrue
        @($p.DriversNotKnown).Count | Should -BeGreaterThan 0
    }
}

Describe 'Runbook' {
    BeforeAll { $script:P1 = & $script:Plan (& $script:NewRun) 'ca01' 'ca03.corp.example.test' }
    It 'opens with "Before you start, you''ll need:" listing every right of its steps with a source' {
        $b = $script:P1.Plans[0].Runbook.BeforeYouStart
        $b.Title | Should -Be 'Before you start, you''ll need:'
        $used = @($script:P1.Plans[0].Runbook.Steps | ForEach-Object { $_.Rights } | ForEach-Object { $_.Right + ' | ' + $_.Where } | Select-Object -Unique)
        @($b.Rights | ForEach-Object { $_.Right + ' | ' + $_.Where }) | Sort-Object | Should -Be ($used | Sort-Object)
        foreach ($r in $b.Rights) { $r.Source | Should -Match '^(https://learn\.microsoft\.com/|docs/)'; $r.LeastPrivilege | Should -Not -BeNullOrEmpty; $r.Verified | Should -BeIn @('yes', 'verify') }
        @($b.Machines) | Should -Contain 'ca03.corp.example.test (the target, planned)'
    }
    It 'never asks for Domain Admins; Enterprise Admins only with its delegated alternative' {
        foreach ($r in @($script:P1.Plans[0].Runbook.Steps | ForEach-Object { $_.Rights })) { $r.Right | Should -Not -Match 'Domain Admins' }
        foreach ($r in @($script:P1.Plans[0].Runbook.BeforeYouStart.Rights | Where-Object { $_.Right -match 'Enterprise Admins' })) { $r.Right | Should -Match 'delegated'; $r.LeastPrivilege | Should -Match '(?i)delegat' }
    }
    It 'gives every step its machine, account, context, right, what, expected result, check and phase in the seven-phase order' {
        $order = @('Prepare', 'PreStage', 'Coexistence', 'Cutover', 'Validate', 'Rollback', 'Decommission')
        $last = -1; $n = 0
        foreach ($s in $script:P1.Plans[0].Runbook.Steps) {
            $n++; $s.Number | Should -Be $n
            foreach ($k in 'MachineText', 'Account', 'Context', 'What', 'Expected', 'Check') { [string]$s.$k | Should -Not -BeNullOrEmpty -Because ($s.Id + ' ' + $k) }
            @($s.Rights).Count | Should -BeGreaterThan 0
            $i = [array]::IndexOf($order, $s.Phase); $i | Should -BeGreaterOrEqual $last; $last = $i
        }
        @($script:P1.Plans[0].Runbook.Phases).Count | Should -Be 7
    }
    It 'fills values from evidence only, leaves no template placeholder and marks unresolved values' {
        $all = ConvertTo-Json -InputObject $script:P1.Plans[0].Runbook.Steps -Depth 6
        $all | Should -Not -Match '\{[A-Z][A-Za-z]+\}'
        (@($script:P1.Plans[0].Runbook.Steps | ForEach-Object { $_.What; $_.Command }) -join ' ') | Should -Match 'ca03\.corp\.example\.test'
        $all | Should -Match 'Example Issuing CA'
        @($script:P1.Plans[0].Runbook.Steps | Where-Object Unresolved).Count | Should -BeGreaterThan 0
        $p0 = & $script:Plan (& $script:NewRun)
        (@($p0.Plans[0].Runbook.Steps | ForEach-Object { $_.What; $_.Command; $_.Check }) -join ' ') | Should -Match '<NEW SERVER>'
    }
    It 'rewrites step references to their numbers' {
        $x = @($script:P1.Plans[0].Runbook.Steps | Where-Object Id -eq 'X-04')[0]
        $x.RollbackPoint | Should -Match 'R-01 \(#\d+\)'
    }
}

Describe 'Migration view model' {
    BeforeAll { $script:V = (& $script:Plan (& $script:NewRun)).Plans[0].View }
    It 'reuses the entity graph ids and marks the blockers' {
        @($script:V.Nodes | ForEach-Object { $_.Id }) | Should -Contain 'host:ca01.corp.example.test'
        @($script:V.Nodes | ForEach-Object { $_.Id }) | Should -Contain 'ca:ca01.corp.example.test\example issuing ca'
        @($script:V.Nodes | ForEach-Object { $_.Id }) | Should -Contain 'host:pki.corp.example.test'
        @($script:V.Nodes | Where-Object Blocker | ForEach-Object { $_.Kind } | Select-Object -Unique) | Should -Be @('Address')
    }
    It 'has the three states, an evidence state per node and edge, and steps per node' {
        foreach ($n in $script:V.Nodes) { $n.States.Now | Should -Not -BeNullOrEmpty; $n.States.During | Should -Not -BeNullOrEmpty; $n.States.After | Should -Not -BeNullOrEmpty; $n.Evidence | Should -BeIn @('Confirmed', 'Inferred', 'Unresolved', 'Inaccessible', 'NotApplicable') }
        foreach ($e in $script:V.Edges) { $e.Evidence | Should -BeIn @('Confirmed', 'Inferred', 'Unresolved', 'Inaccessible', 'NotApplicable') }
        @($script:V.Nodes | Where-Object { @($_.Steps).Count -gt 0 }).Count | Should -BeGreaterThan 3
    }
    It 'numbers the cutover badges 1..n without gaps and lists the step sequence' {
        $b = @($script:V.Nodes | Where-Object { $null -ne $_.Badge } | ForEach-Object { [int]$_.Badge } | Sort-Object)
        $b | Should -Be @(1..$b.Count)
        @($script:V.Sequence).Count | Should -Be @((& $script:Plan (& $script:NewRun)).Plans[0].Runbook.Steps).Count
    }
    It 'is deterministic: the same run gives the same view' {
        $a = ConvertTo-Json -InputObject (& $script:Plan (& $script:NewRun)).Plans[0].View -Depth 8
        $b = ConvertTo-Json -InputObject (& $script:Plan (& $script:NewRun)).Plans[0].View -Depth 8
        $a | Should -Be $b
    }
}

Describe 'Exports' {
    It 'writes Markdown, HTML and JSON with the runbook; HTML escapes every value' {
        $p = & $script:Plan (& $script:NewRun)
        $md = InModuleScope MspkiHealthCheck -Parameters @{ P = $p } { param($P) ConvertTo-MspkiMigrationMarkdown -Plan $P }
        $md | Should -Match '^# Migration plan: replace ca01\.corp\.example\.test'
        $md | Should -Match '### Before you start, you''ll need:'
        $md | Should -Match '```powershell'
        $html = InModuleScope MspkiHealthCheck -Parameters @{ P = $p } { param($P) ConvertTo-MspkiMigrationHtml -Plan $P }
        $html | Should -Match '&lt;NEW SERVER&gt;'
        $html | Should -Not -Match '<NEW SERVER>'
        $html | Should -Not -Match '(?i)<script'
        $dir = Join-Path $TestDrive 'out'; [void](New-Item -ItemType Directory -Path $dir)
        $files = InModuleScope MspkiHealthCheck -Parameters @{ P = $p; D = $dir } { param($P, $D) Mock Assert-MspkiOutputPath { param($Path) $Path }; Write-MspkiMigrationExport -Folder $D -Plan $P }
        @($files | ForEach-Object { Split-Path -Leaf $_ }) | Should -Be @('migration-plan.json', 'migration-plan.md', 'migration-plan.html')
        (Get-Content -Raw (Join-Path $dir 'migration-plan.json') | ConvertFrom-Json).Kind | Should -Be 'MspkiMigrationPlan'
    }
}

Describe 'Before and after' {
    It 'sees the same CA moved to a new host, addresses answering or not, and what disappeared' {
        $before = & $script:NewRun { param($r) $r.Inventory.EndpointTable.Rows = @([pscustomobject]@{ Url = 'http://ca01.corp.example.test/CertEnroll/Example%20Issuing%20CA.crl'; Result = 'Pass' }, [pscustomobject]@{ Url = 'http://pki.corp.example.test/pki/issuing.crt'; Result = 'Pass' }) }
        $after = & $script:NewRun { param($r)
            $r.RunInfo.StartedUtc = '2027-02-01T12:00:00Z'
            $r.Inventory.EnterpriseCAs[0].DnsHostName = 'ca03.corp.example.test'; $r.Inventory.EnterpriseCAs[0].Config = 'ca03.corp.example.test\Example Issuing CA'
            $r.Inventory.EnterpriseCAs[0].Templates = @('WebServer')
            $r.Inventory.EndpointTable.Rows = @([pscustomobject]@{ Url = 'http://ca01.corp.example.test/CertEnroll/Example%20Issuing%20CA.crl'; Result = 'Fail' }, [pscustomobject]@{ Url = 'http://pki.corp.example.test/pki/issuing.crt'; Result = 'Pass' })
            $r.Findings = @([pscustomobject]@{ Id = 'F0001'; Status = 'Warning'; StatusCode = 'CA_LEFTOVER_CDP'; Target = 'CA01'; Message = 'Leftover CDP container CA01 of Example Issuing CA' })
        }
        $c = InModuleScope MspkiHealthCheck -Parameters @{ B = $before; A = $after } { param($B, $A) Compare-MspkiMigrationRun -Before $B -After $A -CAName 'Example Issuing CA' }
        $item = { param($check) @($c.Items | Where-Object { $_.Check -like $check })[0] }
        (& $item 'CA key*').Result | Should -Be 'Same'
        (& $item 'Host of the CA*').Result | Should -Be 'Moved'
        (& $item 'CDP http://ca01*').Result | Should -Be 'StoppedAnswering'
        (& $item 'CDP http://ca01*').Ok | Should -BeFalse
        (& $item 'AIA http://pki*').Result | Should -Be 'Answering'
        (& $item 'Templates*').Result | Should -Be 'Disappeared'
        @($c.Items | Where-Object Result -eq 'Leftover').Count | Should -Be 1
        $c.Summary.NotOk | Should -BeGreaterThan 0
    }
}

Describe 'Static guarantees' {
    It 'reads the runbook data only with Import-PowerShellDataFile and never runs its text' {
        $hits = @(Get-ChildItem -Path $script:SrcRoot -Recurse -Include *.ps1, *.psm1 | Select-String -Pattern 'MigrationRunbook\.psd1' -SimpleMatch:$false)
        @($hits | ForEach-Object { $_.Filename } | Select-Object -Unique) | Should -Be @('MigrationPlan.ps1')
        foreach ($f in @(Get-ChildItem -Path (Join-Path $script:SrcRoot 'Model') -Filter 'Migration*.ps1') + @(Get-Item (Join-Path $script:SrcRoot 'Reporters\MigrationExport.ps1'))) {
            $t = Get-Content -Raw -LiteralPath $f.FullName
            $t | Should -Not -Match '(?i)Invoke-Expression|\biex\b|\[scriptblock\]::Create|Invoke-Command|Start-Process|&\s*\(?\s*(\[\w+\])?\s*\$\w+\.Command|\.Command\s*\.Invoke|NewScriptBlock'
        }
    }
    It 'keeps migration out of the findings and the exit code' {
        $t = Get-Content -Raw -LiteralPath (Join-Path $script:SrcRoot 'Start-MspkiHealthCheck.ps1')
        $t | Should -Match 'New-MspkiMigrationPlan'
        $t | Should -Not -Match '\$findings\.Add\([^)]*[Mm]igration'
    }
}
