# Shared synthetic run for the Migration Planner tests (NIGHT-2 MIG-1, DAY-3 MIG-1 follow-ups, MIG-2). Dot-sourced inside a BeforeAll after
# TestHelpers.ps1 and Import-Module. example.test names only.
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
    param($Run, [string]$Server = 'ca01.corp.example.test', [string]$TargetHost = '', [string]$TargetOS = '')
    InModuleScope MspkiHealthCheck -Parameters @{ R = $Run; S = $Server; T = $TargetHost; O = $TargetOS; N = $script:Now } { param($R, $S, $T, $O, $N) New-MspkiMigrationPlan -Results $R -Server $S -TargetHost $T -TargetOS $O -Now $N }
}
$script:Rule = { param($Plan, [string]$Id) @($Plan.Plans[0].Rules | Where-Object { $_.Rule -eq $Id })[0] }
$script:Steps = { param($Plan) @($Plan.Plans[0].Runbook.Steps | ForEach-Object { $_.Id }) }
