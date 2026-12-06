# BUILD-3 F4 (C3-20, C3-21): the directory entries a retired CA leaves behind (Enrollment Services object, AIA, CDP, KRA, NTAuth value,
# Certification Authorities) are each named for what they are when the CA's host does not answer, explained, and mapped to a topic with a
# clean-up fix script. Review only: the analyzer changes nothing, and a CA that answers gets no leftover finding.
# FINISH-1 A4 (AUDIT-6B A6B-01, ruling B4-16): "the host is gone" now needs proof (the domain's DNS servers, asked directly, have no record
# and the directory holds no computer account); these tests hand that proof in. The case without proof: tests/Finish1.Retirement.Tests.ps1.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:Now = [datetime]::new(2026, 12, 2, 0, 0, 0, [DateTimeKind]::Utc)
    $script:Pks = 'CN=Public Key Services,CN=Services,CN=Configuration,DC=corp,DC=example,DC=test'
    $script:Inv = {
        param([string]$NotAfter = '2029-12-02T00:00:00Z', [bool]$Root = $false)
        $info = [pscustomobject]@{ Subject = 'CN=Example-Old-CA'; SubjectKeyId = 'G1'; AuthorityKeyId = ''; NotAfter = $NotAfter; SelfIssued = $true }
        [pscustomobject]@{
            EnterpriseCAs = @([pscustomobject]@{ Name = 'Example-Old-CA'; DnsHostName = 'old-ca01.corp.example.test'; Config = 'old-ca01.corp.example.test\Example-Old-CA'; WhenChanged = '2026-12-01'; Properties = $null
                    DistinguishedName = ('CN=Example-Old-CA,CN=Enrollment Services,{0}' -f $script:Pks) })
            CACertificates = @([pscustomobject]@{ CAName = 'Example-Old-CA'; Thumbprint = 'C7E4'; Lifecycle = 'Current'; InAIA = $true; InNTAuth = $true; InCertificationAuthorities = $Root; Info = $info })
            CdpObjects = @([pscustomobject]@{ CAName = 'Example-Old-CA'; Name = 'Example-Old-CA'; HostName = 'OLD-CA01'; HasBase = $true; DistinguishedName = ('CN=Example-Old-CA,CN=OLD-CA01,CN=CDP,{0}' -f $script:Pks) })
            Kra = @([pscustomobject]@{ Name = 'Example-Old-CA'; DistinguishedName = ('CN=Example-Old-CA,CN=KRA,{0}' -f $script:Pks); Certificates = @() })
        }
    }
    $script:DnsFail = New-MspkiFinding -Category 'CA' -Target 'Example-Old-CA' -Status 'Fail' -StatusCode 'DNS_FAIL' -Sources 'x' -Message 'The CA host old-ca01.corp.example.test does not resolve in DNS from this computer.'
    $script:Proven = @{ 'Example-Old-CA' = [pscustomobject]@{
            Dns       = [pscustomobject]@{ State = 'NoSuchName'; Servers = @('dc01.corp.example.test'); Detail = 'asked 1 DNS server(s) of this forest directly about old-ca01.corp.example.test: dc01.corp.example.test holds the zone corp.example.test and says the name does not exist' }
            Directory = [pscustomobject]@{ State = 'NoAccount'; Detail = 'the global catalog was searched for the DNS host name: no computer account' } } }
    $script:Run = { param($Inv, $F) InModuleScope MspkiHealthCheck -Parameters @{ I = $Inv; F = @($F); T = $script:Now; H = $script:Proven } { param($I, $F, $T, $H) Test-MspkiStaleReference -Inventory $I -Leads @() -Findings $F -Now $T -HostFacts $H } | ForEach-Object { $_ } }
    $script:Topic = { param($f) InModuleScope MspkiHealthCheck -Parameters @{ F = $f } { param($F) (Resolve-MspkiDiagnosisTopic -Finding $F).Topic } }
}

Describe 'F4: leftovers of a CA whose host is gone' {
    It 'names each directory entry for what it is, with the CA and the object' {
        $out = @(& $script:Run (& $script:Inv) $script:DnsFail)
        $left = @($out | Where-Object { $_.StatusCode -eq 'STALE_REFERENCE' -and ($_.Evidence -join ' ') -match 'Leftover kind:' })
        foreach ($k in 'AIA object', 'CDP object', 'KRA object', 'NTAuth') { @($left | Where-Object { $_.Message -like "*$k*" }).Count | Should -Be 1 -Because $k }
        foreach ($f in $left) { $f.RelatedCA | Should -Be 'Example-Old-CA'; $f.Category | Should -Be 'StaleRef'; $f.Confidence | Should -Be 'Confirmed'; $f.Message | Should -Match 'host no longer exists' }
        @($left | Where-Object { $_.Message -like '*NTAuth*' })[0].Status | Should -Be 'Warning'
        @($left | Where-Object { $_.Message -like '*CDP object*' })[0].Target | Should -Match '^CN=Example-Old-CA,CN=OLD-CA01,CN=CDP'
    }
    It 'says AIA and CDP stay while certificates it issued can still be valid' {
        $out = @(& $script:Run (& $script:Inv) $script:DnsFail)
        $aia = @($out | Where-Object { $_.StatusCode -eq 'STALE_REFERENCE' -and ($_.Evidence -join ' ') -match 'Leftover kind:' -and $_.Message -like '*AIA object*' })[0]
        $aia.Status | Should -Be 'Information'
        ($aia.Evidence -join ' ') | Should -Match 'keep'
    }
    It 'adds the Certification Authorities entry for a root' {
        $out = @(& $script:Run (& $script:Inv -Root $true) $script:DnsFail)
        @($out | Where-Object { $_.StatusCode -eq 'STALE_REFERENCE' -and ($_.Evidence -join ' ') -match 'Leftover kind:' -and $_.Message -like '*Certification Authorities*' }).Count | Should -Be 1
    }
    It 'maps every kind, and the CA object itself, to its own topic' {
        $out = @(& $script:Run (& $script:Inv -Root $true) $script:DnsFail)
        $topics = @($out | Where-Object { $_.StatusCode -eq 'STALE_REFERENCE' -and ($_.Evidence -join ' ') -match 'Leftover kind:' } | ForEach-Object { & $script:Topic $_ } | Sort-Object)
        $topics | Should -Be @('CA_LEFTOVER_AIA', 'CA_LEFTOVER_CDP', 'CA_LEFTOVER_KRA', 'CA_LEFTOVER_NTAUTH', 'CA_LEFTOVER_ROOT')
        $obj = @($out | Where-Object { $_.Message -like 'The Enterprise CA object*' })[0]
        & $script:Topic $obj | Should -Be 'STALE_CA_OBJECT'
    }
    It 'reports no leftover for a CA that answers, or whose host failure is only a permission problem' {
        $inv = & $script:Inv; $inv.EnterpriseCAs[0].Properties = [pscustomobject]@{ CAType = 1 }
        @(& $script:Run $inv @() | Where-Object { $_.StatusCode -eq 'STALE_REFERENCE' -and ($_.Evidence -join ' ') -match 'Leftover kind:' }).Count | Should -Be 0
        $perm = New-MspkiFinding -Category 'CA' -Target 'Example-Old-CA' -Status 'Error' -StatusCode 'PERMISSION_DENIED' -Sources 'x' -Message 'Access denied.'
        @(& $script:Run (& $script:Inv) $perm | Where-Object { $_.StatusCode -eq 'STALE_REFERENCE' -and ($_.Evidence -join ' ') -match 'Leftover kind:' }).Count | Should -Be 0
    }
}

Describe 'F4 (C3-22): a CA host whose name does not exist is not blamed on WinRM' {
    It 'says the host was not found, not that remote management did not answer' {
        $cfg = [pscustomobject]@{ CA = 'Example-Old-CA'; HostName = 'old-ca01.corp.example.test'; Outcome = 'NoAnswer'
            Detail = 'WinRM cannot process the request. The following error occurred while using Kerberos authentication: Cannot find the computer old-ca01.corp.example.test. Verify that the computer exists on the network and that the name provided is spelled correctly' }
        $ca = [pscustomobject]@{ Name = 'Example-Old-CA'; DnsHostName = 'old-ca01.corp.example.test'; Properties = $null }
        $f = @(InModuleScope MspkiHealthCheck -Parameters @{ CA = $ca; C = $cfg } { param($CA, $C) Test-MspkiCaConfiguration -CA $CA -Configuration $C })
        $f.Count | Should -Be 1
        $f[0].StatusCode | Should -Be 'NOT_TESTED'
        $f[0].Message | Should -Match 'was not found: its name does not resolve'
        $f[0].Message | Should -Not -Match 'WinRM'
    }
}

Describe 'FIX-6 (F6-04): WinRM''s own words for a name that does not resolve' {
    It 'the CA-side reader calls "the server name cannot be resolved" no answer, and the finding says the host was not found' {
        $o = InModuleScope MspkiHealthCheck {
            Mock New-CimSession { throw 'The WinRM client cannot process the request because the server name cannot be resolved.' }
            & $script:MspkiCaConfigReader 'old-ca01.corp.example.test' 'Example-Old-CA' 5
        }
        $o.Outcome | Should -Be 'NoAnswer'
        $cfg = [pscustomobject]@{ CA = 'Example-Old-CA'; HostName = 'old-ca01.corp.example.test'; Outcome = 'NoAnswer'; Detail = $o.Detail }
        $ca = [pscustomobject]@{ Name = 'Example-Old-CA'; DnsHostName = 'old-ca01.corp.example.test'; Properties = $null }
        $f = @(InModuleScope MspkiHealthCheck -Parameters @{ CA = $ca; C = $cfg } { param($CA, $C) Test-MspkiCaConfiguration -CA $CA -Configuration $C })
        $f[0].StatusCode | Should -Be 'NOT_TESTED'
        $f[0].Message | Should -Match 'was not found: its name does not resolve'
    }
    It 'the NDES template reader calls it no answer too' {
        $o = InModuleScope MspkiHealthCheck {
            Mock New-CimSession { throw 'The WinRM client cannot process the request because the server name cannot be resolved.' }
            & $script:MspkiNdesConfigReader 'ndes01.corp.example.test' 5
        }
        $o.Outcome | Should -Be 'NoAnswer'
    }
}
