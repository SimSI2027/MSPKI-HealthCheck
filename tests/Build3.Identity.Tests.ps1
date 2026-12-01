# BUILD-3 C2 (C3-02): a service alias with its own A record (the Microsoft-recommended way for Kerberos) at the same address as its host
# got Warning "Reverse DNS names another host" with the first cause "the address belonged to another server earlier". When the name
# that the PTR record gives resolves forward to the very same address, the two names are one server: no Warning, and the identity
# summary says whose second name it is. A PTR naming a host that does NOT have this address (or is not known) still warns.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:mkId = {
        param([string]$Name, [string[]]$A, [string[]]$PtrNames)
        [pscustomobject]@{ Target = $Name; QueryName = $Name; Chain = @($Name); A = $A; AAAA = @(); Lookup = 'Found'; Method = 'DnsClient'; Error = ''
            Ptr = @($A | ForEach-Object { [pscustomobject]@{ Address = $_; Lookup = 'Found'; Names = $PtrNames } }) }
    }
    $script:Run = {
        param($Id, [hashtable]$Known)
        @(InModuleScope MspkiHealthCheck -Parameters @{ Id = $Id; K = $Known } { param($Id, $K) Test-MspkiHostIdentity -HostName $Id.Target -Identity $Id -KnownHosts $K })
    }
}

Describe 'C3-09: a PTR name the run does not know is looked up (DNS only) before it is called "another host"' {
    It 'adds the forward identity of every PTR name that is not yet known, and nothing else' {
        $alias = & $script:mkId 'enroll.corp.example.test' @('192.0.2.105') @('cepces01.corp.example.test')
        $r = InModuleScope MspkiHealthCheck -Parameters @{ A = $alias } {
            param($A)
            Mock Resolve-MspkiDnsIdentity { foreach ($n in $HostName) { [pscustomobject]@{ Target = $n; QueryName = $n; Chain = @($n); A = @('192.0.2.105'); AAAA = @(); Ptr = @(); Lookup = 'Found'; Method = 'DnsClient'; Error = '' } } }
            $ids = @{ 'enroll.corp.example.test' = $A }
            Add-MspkiPtrHostIdentity -Identities $ids -TimeoutMs 1000
            [pscustomobject]@{ Keys = @($ids.Keys | Sort-Object); Calls = 1 }
            Should -Invoke Resolve-MspkiDnsIdentity -Times 1 -Exactly -ParameterFilter { @($HostName) -contains 'cepces01.corp.example.test' -and @($HostName).Count -eq 1 }
        }
        $r.Keys | Should -Be @('cepces01.corp.example.test', 'enroll.corp.example.test')
    }
}

Describe 'C3-02: an alias with its own A record is not "another host"' {
    It 'no Warning when the PTR name resolves to the same address; the summary names the host' {
        $alias = & $script:mkId 'enroll.corp.example.test' @('192.0.2.105') @('cepces01.corp.example.test')
        $hostId = & $script:mkId 'cepces01.corp.example.test' @('192.0.2.105') @('cepces01.corp.example.test')
        $f = & $script:Run $alias @{ 'cepces01.corp.example.test' = $hostId }
        @($f | Where-Object { $_.Status -eq 'Warning' }).Count | Should -Be 0
        $s = @($f | Where-Object { $_.Message -like 'Identity of*' })
        $s.Count | Should -Be 1
        $s[0].Message | Should -Match 'second name of cepces01\.corp\.example\.test'
        ($s[0].Evidence -join ' ') | Should -Match 'cepces01\.corp\.example\.test resolves to the same address'
    }
    It 'still warns when the PTR name resolves to another address' {
        $alias = & $script:mkId 'enroll.corp.example.test' @('192.0.2.105') @('old-web.corp.example.test')
        $old = & $script:mkId 'old-web.corp.example.test' @('192.0.2.77') @('old-web.corp.example.test')
        $f = & $script:Run $alias @{ 'old-web.corp.example.test' = $old }
        $w = @($f | Where-Object { $_.Status -eq 'Warning' -and $_.StatusCode -eq 'CONFIG_MISMATCH' })
        $w.Count | Should -Be 1
        $w[0].Message | Should -Match 'names another host'
    }
    It 'still warns when the PTR name is not known to the run (nothing proves it is the same server)' {
        $alias = & $script:mkId 'enroll.corp.example.test' @('192.0.2.105') @('cepces01.corp.example.test')
        $f = & $script:Run $alias @{}
        @($f | Where-Object { $_.Status -eq 'Warning' -and $_.Message -match 'names another host' }).Count | Should -Be 1
    }
}
