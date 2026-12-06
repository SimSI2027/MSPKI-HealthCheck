# BUILD-3 C2 (C3-05): behind the anonymous answer of a published CES the product reads, in AD, the account that owns the service name of
# the host (HTTP/<host>), its state and its delegation to the CA it fronts. These are the faults D5 (SPN missing, duplicate), D6
# (delegation removed) and D7 (account disabled) of the lab plan; before this change every one of them was invisible.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:Inv = {
        param([object[]]$Endpoints)
        if (-not $Endpoints) {
            $Endpoints = @(
                [pscustomobject]@{ Url = 'https://enroll.corp.example.test/Example-Sub-CA2_CES_Kerberos/service.svc/CES'; AuthName = 'Kerberos'; AuthType = 2; Priority = 1; RenewalOnly = $false }
                [pscustomobject]@{ Url = 'https://enroll.corp.example.test/Example-Sub-CA2_CES_UsernamePassword/service.svc/CES'; AuthName = 'UserName'; AuthType = 4; Priority = 1; RenewalOnly = $false }
                [pscustomobject]@{ Url = 'https://enroll.corp.example.test/Example-Sub-CA2_CES_Certificate/service.svc/CES'; AuthName = 'Certificate'; AuthType = 8; Priority = 1; RenewalOnly = $true })
        }
        [pscustomobject]@{ CepPolicies = @(); AdContext = [pscustomobject]@{ DomainController = 'dc01.corp.example.test'; DefaultNC = 'DC=corp,DC=example,DC=test' }
            EnterpriseCAs = @([pscustomobject]@{ Name = 'Example-Sub-CA2'; DnsHostName = 'sub-ca02.corp.example.test'; EnrollmentServers = $Endpoints }) }
    }
    # The directory as the lab build left it, changed per test by $Owners (SPN holders) and $Account (the owner's attributes).
    $script:Run = {
        param([object[]]$Owners, [hashtable]$Account, [object[]]$Endpoints)
        $inv = & $script:Inv $Endpoints
        InModuleScope MspkiHealthCheck -Parameters @{ I = $inv; O = $Owners; A = $Account } {
            param($I, $O, $A)
            Reset-MspkiLeadRegistry; Reset-MspkiProbeCache
            Mock Test-MspkiEnrollmentEndpoint { [pscustomobject]@{ Findings = (New-Object System.Collections.ArrayList); Origin = 'Discovered'; State = 'AuthRequired'; Responding = $false; Url = $Url; Summary = 'HTTP 401' } }
            Mock Resolve-MspkiDnsName { [pscustomobject]@{ Status = 'Pass'; StatusCode = 'OK'; Addresses = @('192.0.2.105'); Error = '' } }
            Mock Find-MspkiServicePrincipalOwner { [pscustomobject]@{ Status = 'Found'; Owners = @($O | Where-Object { $o = $_; @($Spn | Where-Object { $s = $_; @($o.Spns | Where-Object { $_ -ieq $s }).Count -gt 0 }).Count -gt 0 }); Scope = 'the forest (global catalog)'; Error = '' } }
            Mock Read-MspkiDirectoryAccount { $x = [pscustomobject]@{ Status = 'Found'; Error = ''; DN = $DistinguishedName; Sam = 'svc-cepces'; Classes = @('top', 'person', 'user'); Uac = 0x1010200; UacComputed = 0
                    DelegateTo = @('HOST/sub-ca02', 'HOST/sub-ca02.corp.example.test', 'rpcss/sub-ca02', 'rpcss/sub-ca02.corp.example.test'); Sid = 'S-1-5-21-1-2-3-1161'; PwdLastSet = '2026-12-01T22:00:00Z'; DnsHostName = ''; Rbcd = $null }
                foreach ($k in $A.Keys) { $x.$k = $A[$k] }; $x }
            $f = @(@(Invoke-MspkiEnrollmentServiceAnalysis -Discovery ([pscustomobject]@{ Inventory = $I }) -TimeoutSeconds 2) | ForEach-Object { $_ })
            foreach ($x in $f) { $x | Add-Member -NotePropertyName Topic -NotePropertyValue ((Get-MspkiFindingDiagnosis -Finding $x).Topic) -Force; $x | Add-Member -NotePropertyName First -NotePropertyValue (@((Get-MspkiFindingDiagnosis -Finding $x).Causes)[0].Id) -Force }
            @($f | Where-Object { $_.Stage -eq 'Analysis' -and $_.Category -eq 'CES' })
        }
    }
    $script:Svc = [pscustomobject]@{ DN = 'CN=CEP CES Service,OU=CEP_CES,DC=corp,DC=example,DC=test'; Sam = 'svc-cepces'; Classes = @('user'); Spns = @('HTTP/enroll.corp.example.test') }
    $script:Dup = [pscustomobject]@{ DN = 'CN=Test SPN,CN=Users,DC=corp,DC=example,DC=test'; Sam = 'test-spn'; Classes = @('user'); Spns = @('HTTP/enroll.corp.example.test') }
}

Describe 'C3-05: the account behind a published CES' {
    It 'the healthy lab build: one Pass that names the account, its SPN and its delegation to the CA (Inferred)' {
        $f = @(& $script:Run @($script:Svc) @{})
        $f.Count | Should -Be 1
        $f[0].Status | Should -Be 'Pass'
        $f[0].Confidence | Should -Be 'Inferred'
        $f[0].Message | Should -Match 'svc-cepces'
        $f[0].Message | Should -Match 'HTTP/enroll\.corp\.example\.test'
        $f[0].Message | Should -Match 'HOST and rpcss of sub-ca02\.corp\.example\.test'
        $f[0].Message | Should -Match 'any authentication protocol'
        $f[0].RelatedCA | Should -Be 'Example-Sub-CA2'
    }
    It 'D5a: no account holds the SPN while a Kerberos endpoint is published: Warning with the SPN topic' {
        $f = @(& $script:Run @() @{})
        $f.Count | Should -Be 1
        $f[0].Status | Should -Be 'Warning'
        $f[0].StatusCode | Should -Be 'NOT_CONFIGURED'
        $f[0].Message | Should -Match 'No account in Active Directory holds the service name HTTP/enroll\.corp\.example\.test'
        $f[0].Topic | Should -Be 'CES_SPN_MISSING'
        # FIX-6 (RP-29, D23): the forest-wide search found no holder, so the missing SPN is the run's own confirmed fact.
        @($f[0].ConfirmedCauses | ForEach-Object Cause) | Should -Contain 'ces-spn-missing'
    }
    It 'D5b: the SPN on two accounts is a Fail (duplicate) naming both' {
        $f = @(& $script:Run @($script:Svc, $script:Dup) @{})
        $f[0].Status | Should -Be 'Fail'
        $f[0].StatusCode | Should -Be 'CONFIG_MISMATCH'
        @($f[0].ConfirmedCauses | Where-Object { $null -ne $_ }).Count | Should -Be 0   # a duplicate is not a missing SPN (RP-29 refuses it)
        $f[0].Message | Should -Match 'svc-cepces'
        $f[0].Message | Should -Match 'test-spn'
        $f[0].Topic | Should -Be 'CES_SPN_DUPLICATE'
    }
    It 'D6: delegation removed: Warning with the delegation topic' {
        $f = @(& $script:Run @($script:Svc) @{ DelegateTo = @(); Uac = 0x10200 })
        $f[0].Status | Should -Be 'Warning'
        $f[0].Message | Should -Match 'may not act for clients at the CA'
        $f[0].Topic | Should -Be 'CES_DELEGATION_MISSING'
    }
    It 'FIX-6 (AUDIT-6B A6B-26): user name and password endpoints need no delegation (Microsoft Learn, CES overview): no warning' {
        $eps = @([pscustomobject]@{ Url = 'https://enroll.corp.example.test/Example-Sub-CA2_CES_UsernamePassword/service.svc/CES'; AuthName = 'UserName'; AuthType = 4; Priority = 1; RenewalOnly = $false })
        $f = @(& $script:Run @($script:Svc) @{ DelegateTo = @(); Uac = 0x10200 } $eps)
        @($f | Where-Object { $_.Message -match 'may not act for clients at the CA' }).Count | Should -Be 0
        ($f.Evidence -join "`n") | Should -Match 'user name and password .* no delegation'
    }
    # FIX-6 (AUDIT-6B A6B-32): the account's role is inferred from a service name: a Warning, not a Fail.
    It 'D7: the account disabled (or locked out) is a Warning with the account topic' {
        $f = @(& $script:Run @($script:Svc) @{ Uac = 0x1010202 })
        $f[0].Status | Should -Be 'Warning'
        $f[0].Message | Should -Match 'is disabled'
        $f[0].Topic | Should -Be 'CES_ACCOUNT_DISABLED'
        $g = @(& $script:Run @($script:Svc) @{ UacComputed = 0x10 })
        $g[0].Message | Should -Match 'locked out'
    }
    It 'a client-certificate endpoint that is not renewal-only needs "any authentication protocol"' {
        $eps = @([pscustomobject]@{ Url = 'https://enroll.corp.example.test/Example-Sub-CA2_CES_Certificate/service.svc/CES'; AuthName = 'Certificate'; AuthType = 8; Priority = 1; RenewalOnly = $false })
        $f = @(& $script:Run @($script:Svc) @{ Uac = 0x10200 } $eps)
        @($f | Where-Object { $_.Status -eq 'Warning' -and $_.Message -match 'any authentication protocol' }).Count | Should -Be 1
    }
    It 'renewal-only endpoints alone need no delegation' {
        $eps = @([pscustomobject]@{ Url = 'https://enroll.corp.example.test/Example-Sub-CA2_CES_Certificate/service.svc/CES'; AuthName = 'Certificate'; AuthType = 8; Priority = 1; RenewalOnly = $true })
        $f = @(& $script:Run @($script:Svc) @{ DelegateTo = @(); Uac = 0x10200 } $eps)
        $f[0].Status | Should -Be 'Pass'
        $f[0].Message | Should -Match 'renewal-only'
    }
    It 'unconstrained delegation is a Warning (risk) of its own' {
        $f = @(& $script:Run @($script:Svc) @{ DelegateTo = @(); Uac = 0x90200 })
        @($f | Where-Object { $_.StatusCode -eq 'CONFIG_RISK' -and $_.Topic -eq 'CES_DELEGATION_UNCONSTRAINED' }).Count | Should -Be 1
    }
}

Describe 'C3-12: no account verdict for a CES host that does not resolve' {
    It 'a published address on a retired host gets its own DNS Fail only, not "no account holds the SPN"' {
        $eps = @([pscustomobject]@{ Url = 'https://ces-old.corp.example.test/Example-Sub-CA2_CES_Kerberos/service.svc/CES'; AuthName = 'Kerberos'; AuthType = 2; Priority = 1; RenewalOnly = $false })
        $inv = & $script:Inv $eps
        $f = InModuleScope MspkiHealthCheck -Parameters @{ I = $inv } {
            param($I)
            Reset-MspkiLeadRegistry; Reset-MspkiProbeCache
            Mock Test-MspkiEnrollmentEndpoint { [pscustomobject]@{ Findings = (New-Object System.Collections.ArrayList); Origin = 'Discovered'; State = 'Unreachable'; Responding = $false; Url = $Url; Summary = 'DNS DNS_FAIL' } }
            Mock Resolve-MspkiDnsName { [pscustomobject]@{ Status = 'Fail'; StatusCode = 'DNS_FAIL'; Addresses = @(); Error = 'name does not exist' } }
            Mock Find-MspkiServicePrincipalOwner { [pscustomobject]@{ Status = 'Found'; Owners = @(); Scope = 'the forest (global catalog)'; Error = '' } }
            @(@(Invoke-MspkiEnrollmentServiceAnalysis -Discovery ([pscustomobject]@{ Inventory = $I }) -TimeoutSeconds 2) | ForEach-Object { $_ } | Where-Object { $_.Stage -eq 'Analysis' -and $_.Category -eq 'CES' })
        }
        @($f).Count | Should -Be 0
    }
}

Describe 'C3-05: global catalog searches stay on the selected domain controller' {
    It 'the connection spec of a global catalog search is GC://<server> with no base DN' {
        $s = InModuleScope MspkiHealthCheck { Get-MspkiLdapConnectionSpec -Server 'dc01.corp.example.test' -BaseDN '' -GlobalCatalog }
        $s.Path | Should -Be 'GC://dc01.corp.example.test'
    }
    It 'a plain LDAP search still needs a base DN' {
        { InModuleScope MspkiHealthCheck { Get-MspkiLdapObject -Server 'dc01.corp.example.test' -BaseDN '' -Scope Base } } | Should -Throw '*base DN is required*'
    }
}
