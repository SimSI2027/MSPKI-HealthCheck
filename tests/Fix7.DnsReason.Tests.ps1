# FIX-7 V1-20: no "DNS answered" reason unless DNS actually answered. For a CA host that only this computer could not resolve, the
# diagnosis ranked "the record was never created or was removed" first "because DNS answered, but with no address for the name": a fixed
# text fired by the words "does not resolve", while no DNS server had answered (Windows says "No such host is known" in both cases).
# Now the forest's own DNS servers, asked directly, are linked onto the CA finding and the reasons rest on what they said. Fails on the
# old behaviour. Example names only (example.test).

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:Now = [datetime]::new(2026, 12, 6, 0, 0, 0, [DateTimeKind]::Utc)
    $script:Inv = [pscustomobject]@{
        EnterpriseCAs  = @([pscustomobject]@{ Name = 'Example-Sub-CA2'; DnsHostName = 'sub-ca02.corp.example.test'; Config = 'sub-ca02.corp.example.test\Example-Sub-CA2'; WhenChanged = '2026-11-30'; Properties = $null
                DistinguishedName = 'CN=Example-Sub-CA2,CN=Enrollment Services,CN=Public Key Services,CN=Services,CN=Configuration,DC=corp,DC=example,DC=test' })
        CACertificates = @([pscustomobject]@{ CAName = 'Example-Sub-CA2'; Thumbprint = 'C2C2'; Lifecycle = 'Current'; InAIA = $true; InNTAuth = $true; InCertificationAuthorities = $false
                Info = [pscustomobject]@{ Subject = 'CN=Example-Sub-CA2'; NotAfter = '2036-11-30T00:00:00Z'; SelfIssued = $false } })
    }
    # The CA probe's finding exactly as the engine writes it when this computer cannot resolve the CA host.
    $script:NewDnsFail = { & (Get-Module MspkiHealthCheck) { New-MspkiFinding -Category 'CA' -Target 'Example-Sub-CA2' -Status 'Fail' -StatusCode 'DNS_FAIL' -Confidence 'Referenced' -Sources @('AD:EnrollmentServices', 'CA:GetCAProperty') `
                -Message 'The CA host sub-ca02.corp.example.test does not resolve in DNS from this computer.' -Layers @{ DiscoveryStatus = 'Pass'; DnsStatus = 'Fail' } -Evidence @('DNS: Fail after 8 ms. No such host is known') } }
    # Runs the stale-reference analysis with the given answer of the forest's DNS servers, then diagnoses the CA finding and the note.
    $script:Diagnose = {
        param([string]$DnsState, [string]$DirState = 'AccountExists')
        $ca = & $script:NewDnsFail
        $facts = @{ 'Example-Sub-CA2' = [pscustomobject]@{ Dns = [pscustomobject]@{ State = $DnsState; Servers = @('dc01.corp.example.test'); Detail = ('asked 1 DNS server(s) of this forest directly about sub-ca02.corp.example.test: {0}' -f $DnsState) }
                Directory = [pscustomobject]@{ State = $DirState; Detail = ('the global catalog: {0}' -f $DirState) } } }
        $out = @(InModuleScope MspkiHealthCheck -Parameters @{ I = $script:Inv; F = @($ca); T = $script:Now; H = $facts } { param($I, $F, $T, $H) Test-MspkiStaleReference -Inventory $I -Leads @() -Findings $F -Now $T -HostFacts $H } | ForEach-Object { $_ })
        $note = @($out | Where-Object { [string]$_.Category -eq 'StaleRef' -and [string]$_.StatusCode -eq 'DNS_FAIL' -and [string]$_.Target -eq 'Example-Sub-CA2' })[0]
        $dCa = InModuleScope MspkiHealthCheck -Parameters @{ F = $ca } { param($F) Get-MspkiFindingDiagnosis -Finding $F }
        $dNote = $(if ($null -ne $note) { InModuleScope MspkiHealthCheck -Parameters @{ F = $note } { param($F) Get-MspkiFindingDiagnosis -Finding $F } } else { $null })
        [pscustomobject]@{ Ca = $ca; CaDiag = $dCa; Note = $note; NoteDiag = $dNote }
    }
    $script:Reasons = { param($Diag) (@($Diag.Causes | ForEach-Object { @($_.Because) }) -join ' | ') }
}

Describe 'V1-20: the DNS reason rests on what DNS answered' {
    It 'the VERIFY-1 case (no DNS server of the forest answered): no "DNS answered" reason; "this computer cannot reach DNS" ranks first' {
        $r = & $script:Diagnose 'NoAnswer'
        $r.CaDiag.Topic | Should -Be 'DNS_NO_ANSWER'
        (& $script:Reasons $r.CaDiag) | Should -Not -Match 'DNS answered'
        $r.CaDiag.Causes[0].Id | Should -Be 'wrong-dns-server'
        (@($r.CaDiag.Causes[0].Because) -join ' ') | Should -Match 'no DNS server of this forest answered'
        ($r.Ca.Evidence -join "`n") | Should -Match 'Linked: no DNS server of this forest answered a direct question about the name sub-ca02\.corp\.example\.test'
    }
    It 'the stale-reference note ranks "this computer''s DNS" first when the domain''s DNS servers could not be asked, not "record missing"' {
        $r = & $script:Diagnose 'NoAnswer'
        $r.NoteDiag.Causes[0].Id | Should -Be 'this-computer-dns'
    }
    It 'the forest''s DNS servers say "no such name": then, and only then, the missing record ranks first, with that reason' {
        $r = & $script:Diagnose 'NoSuchName'
        $r.CaDiag.Causes[0].Id | Should -Be 'no-record'
        (@($r.CaDiag.Causes[0].Because) -join ' ') | Should -Match 'answered that the name does not exist'
    }
    It 'the forest''s DNS servers resolve the name: only this computer cannot, and "record missing" is pushed down' {
        $r = & $script:Diagnose 'Resolves'
        $r.CaDiag.Causes[0].Id | Should -Be 'wrong-dns-server'
        (@($r.CaDiag.Causes[0].Because) -join ' ') | Should -Match 'resolve the name: only this computer cannot'
        @($r.CaDiag.Causes | ForEach-Object { $_.Id })[-1] | Should -Be 'no-record'
    }
    It 'a CA finding with no direct answer at all (older results) states no reason it does not have' {
        $ca = & $script:NewDnsFail
        $d = InModuleScope MspkiHealthCheck -Parameters @{ F = $ca } { param($F) Get-MspkiFindingDiagnosis -Finding $F }
        (& $script:Reasons $d) | Should -Not -Match 'DNS answered'
    }
    It 'an answer with no address (the resolver returned an empty list) still gives "DNS answered, but with no address"' {
        $f = & (Get-Module MspkiHealthCheck) { New-MspkiFinding -Category 'CDP' -Target 'pki.example.test' -Status 'Fail' -StatusCode 'DNS_FAIL' -Sources @('x') -Message 'pki.example.test does not resolve.' -Evidence @('DNS: Fail after 3 ms. No addresses returned.') }
        $d = InModuleScope MspkiHealthCheck -Parameters @{ F = $f } { param($F) Get-MspkiFindingDiagnosis -Finding $F }
        (& $script:Reasons $d) | Should -Match 'DNS answered, but with no address'
    }
}
