# FINISH-1 A4 (Blocker A6B-01, High A6B-02, A6B-03, A6B-22; ruling B4-16; owner decision D25): a running CA or a live service is never
# called a leftover, and no removal script is offered, because THIS COMPUTER cannot resolve or reach a name.
# The fixture is exactly the case AUDIT-6B proved live (Part E): a running Enterprise CA, a name-resolution fault on the scanning
# computer only (the CA probe fails with DNS_FAIL), the CA certificate still valid, AIA, CDP, KRA and NTAuth entries in the directory.
# The old behaviour: Warning "registered in AD, but its host does not answer", one "leftover" finding per directory entry, and removal
# scripts on all of them. Generic names only (example.test).

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    . (Join-Path $script:RepoRoot 'src\Gui\GuiModel.ps1')
    . (Join-Path $script:RepoRoot 'src\Gui\GuiFix.ps1')
    $script:Now = [datetime]::new(2026, 12, 5, 0, 0, 0, [DateTimeKind]::Utc)
    $script:Pks = 'CN=Public Key Services,CN=Services,CN=Configuration,DC=corp,DC=example,DC=test'
    $script:Inv = {
        param([string]$NotAfter = '2031-12-05T00:00:00Z')
        $info = [pscustomobject]@{ Subject = 'CN=Example-Sub-CA'; SubjectKeyId = 'K1'; AuthorityKeyId = 'K0'; NotAfter = $NotAfter; SelfIssued = $false }
        [pscustomobject]@{
            EnterpriseCAs  = @([pscustomobject]@{ Name = 'Example-Sub-CA'; DnsHostName = 'sub-ca01.corp.example.test'; Config = 'sub-ca01.corp.example.test\Example-Sub-CA'; WhenChanged = '2026-11-01'; Properties = $null
                    DistinguishedName = ('CN=Example-Sub-CA,CN=Enrollment Services,{0}' -f $script:Pks) })
            CACertificates = @([pscustomobject]@{ CAName = 'Example-Sub-CA'; Thumbprint = 'A1B2'; Lifecycle = 'Current'; InAIA = $true; InNTAuth = $true; InCertificationAuthorities = $false; Info = $info })
            CdpObjects     = @([pscustomobject]@{ CAName = 'Example-Sub-CA'; Name = 'Example-Sub-CA'; HostName = 'SUB-CA01'; HasBase = $true; DistinguishedName = ('CN=Example-Sub-CA,CN=SUB-CA01,CN=CDP,{0}' -f $script:Pks) })
            Kra            = @([pscustomobject]@{ Name = 'Example-Sub-CA'; DistinguishedName = ('CN=Example-Sub-CA,CN=KRA,{0}' -f $script:Pks); Certificates = @() })
        }
    }
    # What the CA probe reports when this computer cannot resolve the CA host.
    $script:DnsFail = & (Get-Module MspkiHealthCheck) { New-MspkiFinding -Category 'CA' -Target 'Example-Sub-CA' -Status 'Fail' -StatusCode 'DNS_FAIL' -Sources 'x' -Message 'The CA host sub-ca01.corp.example.test does not resolve in DNS from this computer.' }
    $script:Run = {
        param($Inv, $Facts)
        InModuleScope MspkiHealthCheck -Parameters @{ I = $Inv; F = @($script:DnsFail); T = $script:Now; H = $Facts } { param($I, $F, $T, $H) Test-MspkiStaleReference -Inventory $I -Leads @() -Findings $F -Now $T -HostFacts $H } | ForEach-Object { $_ }
    }
    $script:Dns = { param([string]$State, [string]$Detail = '') [pscustomobject]@{ State = $State; Servers = @('dc01.corp.example.test'); Detail = $(if ($Detail) { $Detail } else { 'asked 1 DNS server of corp.example.test: ' + $State }) } }
    $script:Dir = { param([string]$State, [string]$Detail = '') [pscustomobject]@{ State = $State; Detail = $(if ($Detail) { $Detail } else { 'global catalog search: ' + $State }) } }
    $script:Facts = { param($Dns, $Directory) @{ 'Example-Sub-CA' = [pscustomobject]@{ Dns = $Dns; Directory = $Directory } } }
    $script:Leftovers = { param($Out) @($Out | Where-Object { $_.StatusCode -eq 'STALE_REFERENCE' -and (@($_.Evidence) -join ' ') -match 'Leftover kind:' }) }
    $script:Words = { param($Out) (@($Out | ForEach-Object { [string]$_.Message; @($_.Evidence) -join ' '; [string]$_.Notes }) -join "`n") }
    # Everything the product could offer on a set of findings (with their diagnosis topic, as the run stores it).
    $script:Offers = {
        param($Out)
        @(foreach ($f in @($Out)) {
                $d = InModuleScope MspkiHealthCheck -Parameters @{ F = $f } { param($F) Get-MspkiFindingDiagnosis -Finding $F }
                if ($null -ne $d) { $f | Add-Member -NotePropertyName Diagnosis -NotePropertyValue $d -Force }
                InModuleScope MspkiHealthCheck -Parameters @{ F = $f } { param($F) Get-MspkiFixScriptMatch -Finding $F | ForEach-Object { [string]$_.Id } }
            })
    }
}

Describe 'The audit''s live case: a running CA whose name only this computer cannot resolve' {
    # Each row is a set of facts that is NOT proof of retirement. The first is the audit's case as the old build saw it: no second fact at all.
    It 'is never called a leftover, retired or gone, and gets no removal script, when <Name>' -ForEach @(
        @{ Name = 'nothing but the failed lookup on this computer is known'; Dns = $null; Dir = $null }
        @{ Name = 'the domain''s own DNS servers resolve the name'; Dns = 'Resolves'; Dir = 'AccountExists' }
        @{ Name = 'the domain''s DNS servers resolve the name and the directory search found no account'; Dns = 'Resolves'; Dir = 'NoAccount' }
        @{ Name = 'the domain''s DNS servers have no record but the computer account exists'; Dns = 'NoSuchName'; Dir = 'AccountExists' }
        @{ Name = 'the domain''s DNS servers have no record and the directory could not be searched'; Dns = 'NoSuchName'; Dir = 'NotSearched' }
        @{ Name = 'no DNS server of the domain answered and the directory holds no account'; Dns = 'NoAnswer'; Dir = 'NoAccount' }
        @{ Name = 'the domain''s DNS servers do not agree'; Dns = 'Mixed'; Dir = 'NoAccount' }
        @{ Name = 'the run was made without network probes'; Dns = 'NotAsked'; Dir = 'NotSearched' }
    ) {
        $facts = $(if ($null -eq $Dns) { $null } else { & $script:Facts (& $script:Dns $Dns) (& $script:Dir $Dir) })
        $out = @(& $script:Run (& $script:Inv) $facts)
        # No "leftover" finding for any directory entry of the CA.
        (& $script:Leftovers $out).Count | Should -Be 0
        # One finding about the CA object: a note about this computer, not a warning about the CA.
        $obj = @($out | Where-Object { $_.Message -like 'The Enterprise CA object*' })
        $obj.Count | Should -Be 1
        $obj[0].Status | Should -Be 'Information'
        $obj[0].StatusCode | Should -Be 'DNS_FAIL'
        $obj[0].Message | Should -Match 'this computer cannot resolve'
        $obj[0].Message | Should -Match 'not judged a leftover'
        # The words "retired", "gone", "leftover of" and "does not answer" never describe this CA.
        $words = & $script:Words $out
        $words | Should -Not -Match 'looks retired|retired or gone|is gone|no longer exists|host does not answer'
        # The finding says which facts were missing.
        (@($obj[0].Evidence) -join ' ') | Should -Match 'Not proof of retirement: '
        # No confirmed cause, so nothing can be offered: not on the CA object and not on anything else.
        @($out | Where-Object { $null -ne $_.PSObject.Properties['ConfirmedCauses'] }).Count | Should -Be 0
        @(& $script:Offers $out).Count | Should -Be 0
        # And the topic is not "the object of a retired CA".
        $topic = InModuleScope MspkiHealthCheck -Parameters @{ F = $obj[0] } { param($F) (Resolve-MspkiDiagnosisTopic -Finding $F).Topic }
        $topic | Should -Not -Be 'STALE_CA_OBJECT'
        $topic | Should -Be 'CA_HOST_NOT_RESOLVED_HERE'
    }
    It 'shows no fix card with a script and no removal wording in the window model' {
        $out = @(& $script:Run (& $script:Inv) $null)
        $null = & $script:Offers $out
        foreach ($f in $out) {
            $card = Get-MspkiGuiFixCard -Finding $f
            $card.IsScript | Should -BeFalse -Because $f.Message
            @($card.Rows).Count | Should -Be 0
        }
        (Get-MspkiGuiFixMap -Findings $out).Count | Should -Be 0
    }
    It 'counts the CA as unreachable from here, not as a stale candidate' {
        $out = @(& $script:Run (& $script:Inv) $null)
        $sum = @($out | Where-Object { $_.Message -like 'Reference review:*' })[0]
        $sum.Message | Should -Match '1 unreachable, 0 stale candidate'
    }
}

Describe 'Positive proof: the host of the CA no longer exists (ruling B4-16)' {
    BeforeAll {
        $script:Proven = & $script:Facts (& $script:Dns 'NoSuchName' 'asked 2 DNS servers of corp.example.test directly: both say the name does not exist') (& $script:Dir 'NoAccount' 'global catalog search for the DNS host name: no computer account')
    }
    It 'says so only when the domain''s DNS servers, asked directly, have no record AND the directory holds no computer account' {
        $out = @(& $script:Run (& $script:Inv) $script:Proven)
        $obj = @($out | Where-Object { $_.Message -like 'The Enterprise CA object*' })[0]
        $obj.Status | Should -Be 'Warning'
        $obj.Confidence | Should -Be 'Confirmed'
        $obj.Message | Should -Be 'The Enterprise CA object Example-Sub-CA is registered in AD, but its host does not answer (DNS): the host sub-ca01.corp.example.test no longer exists. The DNS servers of its domain, asked directly, have no record of it, and the directory holds no computer account for it.'
        (@($obj.Evidence) -join ' ') | Should -Match 'DNS of the domain, asked directly: asked 2 DNS servers'
        (@($obj.Evidence) -join ' ') | Should -Match 'Computer account in the directory: global catalog search'
        InModuleScope MspkiHealthCheck -Parameters @{ F = $obj } { param($F) (Resolve-MspkiDiagnosisTopic -Finding $F).Topic } | Should -Be 'STALE_CA_OBJECT'
    }
    It 'names each directory entry of that CA, and carries the proven cause with its evidence' {
        $out = @(& $script:Run (& $script:Inv) $script:Proven)
        $left = @(& $script:Leftovers $out)
        foreach ($k in 'AIA object', 'CDP object', 'KRA object', 'NTAuth') { @($left | Where-Object { $_.Message -like "*$k*" }).Count | Should -Be 1 -Because $k }
        foreach ($f in @($left) + @($out | Where-Object { $_.Message -like 'The Enterprise CA object*' })) {
            $f.Confidence | Should -Be 'Confirmed'
            @($f.ConfirmedCauses | ForEach-Object { [string]$_.Cause }) | Should -Be @('ca-host-retired')
            [string]@($f.ConfirmedCauses)[0].Evidence | Should -Be 'The DNS servers of the domain, asked directly, say that sub-ca01.corp.example.test does not exist, and the directory holds no computer account with that DNS host name. This run found no CRL of the CA whose next one is not overdue.'
        }
    }
    It 'offers only the removal scripts that are offerable, each on its own leftover (FIX-12, owner decision D44: RP-38, RP-39, RP-40)' {
        # FINISH-1 pinned "no script" while every removal entry was withdrawn or under revision (D26). FIX-12 made RP-38, RP-39 and RP-40
        # Offerable after one ghost-CA cycle each, and LAB-7 (D107) RP-37 (the Enterprise CA object) and RP-41 (NTAuth) after their directory cycle.
        $out = @(& $script:Run (& $script:Inv) $script:Proven)
        $ids = @(& $script:Offers $out | Sort-Object -Unique)
        $ids | Should -Be @('RP-37', 'RP-38', 'RP-39', 'RP-40', 'RP-41')
        foreach ($k in @(@{ Kind = 'AIA'; Id = 'RP-38' }, @{ Kind = 'CDP'; Id = 'RP-39' }, @{ Kind = 'KRA'; Id = 'RP-40' }, @{ Kind = 'NTAuth'; Id = 'RP-41' })) {
            foreach ($f in @($out | Where-Object { @($_.Evidence) -contains ('Leftover kind: ' + $k.Kind) })) { @(& $script:Offers @($f)) | Should -Be @($k.Id) }
        }
        # The Enterprise CA object's own finding carries the same cause and gets its own script only (it goes last).
        $obj = @($out | Where-Object { $_.Message -like 'The Enterprise CA object*' })
        $obj.Count | Should -Be 1
        @(& $script:Offers $obj) | Should -Be @('RP-37')
    }
    It 'keeps the certificate-expiry case as it was: a candidate, review only, and never a confirmed cause' {
        # Every CA certificate expired and the host does not answer: a stale-reference candidate (Inferred), with no proof of retirement.
        $out = @(& $script:Run (& $script:Inv -NotAfter '2020-01-01T00:00:00Z') $null)
        $obj = @($out | Where-Object { $_.Message -like 'The Enterprise CA object*' })[0]
        $obj.StatusCode | Should -Be 'STALE_REFERENCE'
        $obj.Confidence | Should -Be 'Inferred'
        $left = @(& $script:Leftovers $out)
        $left.Count | Should -BeGreaterThan 0
        foreach ($f in $left) { $f.Confidence | Should -Be 'Inferred'; $f.PSObject.Properties['ConfirmedCauses'] | Should -BeNullOrEmpty }
        (& $script:Words $out) | Should -Not -Match 'looks retired|retired or gone'
        (& $script:Words $out) | Should -Match 'every CA certificate of it has expired'
        @(& $script:Offers $out).Count | Should -Be 0
    }
}

Describe 'The direct question to the domain''s DNS servers (the aggregation, pure)' {
    It 'is "no such name" only when every server that knows the zone says so: <Name>' -ForEach @(
        @{ Name = 'two servers, both say the name does not exist'; A = @('NoSuchName', 'NoSuchName'); Want = 'NoSuchName' }
        @{ Name = 'one says so, one did not answer'; A = @('NoSuchName', 'NoAnswer'); Want = 'NoSuchName' }
        @{ Name = 'one says so, one resolves it'; A = @('NoSuchName', 'Resolves'); Want = 'Mixed' }
        @{ Name = 'one says so, one holds the name without an address'; A = @('NoSuchName', 'NameExists'); Want = 'Mixed' }
        @{ Name = 'both resolve it'; A = @('Resolves', 'Resolves'); Want = 'Resolves' }
        @{ Name = 'the name exists without an address'; A = @('NameExists'); Want = 'Resolves' }
        @{ Name = 'no server answered'; A = @('NoAnswer', 'NoAnswer'); Want = 'NoAnswer' }
        @{ Name = 'a server that does not hold the zone said no'; A = @('NotAuthoritative'); Want = 'NoAnswer' }
        @{ Name = 'no server was asked'; A = @(); Want = 'NotAsked' }
    ) {
        $answers = @($A | ForEach-Object { [pscustomobject]@{ Server = 'dc01.corp.example.test'; State = $_; Detail = '' } })
        (InModuleScope MspkiHealthCheck -Parameters @{ A = $answers } { param($A) Get-MspkiDomainDnsState -Answers $A }) | Should -Be $Want
    }
    It 'asks nothing with -SkipNetwork, without a server, or for a name without a domain' {
        InModuleScope MspkiHealthCheck {
            (Get-MspkiDomainDnsAnswer -HostName 'sub-ca01.corp.example.test' -Servers @('dc01.corp.example.test') -SkipNetwork).State | Should -Be 'NotAsked'
            (Get-MspkiDomainDnsAnswer -HostName 'sub-ca01.corp.example.test' -Servers @()).State | Should -Be 'NotAsked'
            (Get-MspkiDomainDnsAnswer -HostName 'sub-ca01' -Servers @('dc01.corp.example.test')).State | Should -Be 'NotAsked'
        }
    }
    It 'asks only servers it was given, at most three, and only the zone and the one name' {
        InModuleScope MspkiHealthCheck {
            Mock Invoke-MspkiTimeLimitedScript { [pscustomobject]@{ Output = @(@{ Server = 'dc01.corp.example.test'; State = 'NoSuchName'; Detail = 'x' }); TimedOut = $false; Errors = @() } }
            Reset-MspkiProbeCache
            $r = Get-MspkiDomainDnsAnswer -HostName 'Sub-CA01.corp.example.test' -Servers @('dc01.corp.example.test', 'dc02.corp.example.test', 'dc03.corp.example.test', 'dc04.corp.example.test')
            $r.State | Should -Be 'NoSuchName'
            $r.Zone | Should -Be 'corp.example.test'
            Should -Invoke Invoke-MspkiTimeLimitedScript -Times 1 -Exactly -ParameterFilter { $ArgumentList[0] -eq 'sub-ca01.corp.example.test' -and $ArgumentList[1] -eq 'corp.example.test' -and @($ArgumentList[2]).Count -eq 3 }
        }
    }
}

Describe 'The search for the host''s computer account' {
    It 'answers NoAccount only when the global catalog was searched, sees computer accounts, and has none for the host' {
        InModuleScope MspkiHealthCheck {
            Mock Get-MspkiLdapObject { if ($Filter -like '*dc01.corp.example.test*') { @(@{ distinguishedname = @('CN=DC01,OU=Domain Controllers,DC=corp,DC=example,DC=test') }) } else { @() } }
            (Get-MspkiHostComputerAccount -HostName 'sub-ca01.corp.example.test' -Server 'dc01.corp.example.test').State | Should -Be 'NoAccount'
        }
    }
    It 'answers AccountExists when an account carries the name' {
        InModuleScope MspkiHealthCheck {
            Mock Get-MspkiLdapObject { @(@{ distinguishedname = @('CN=X,DC=corp,DC=example,DC=test') }) }
            (Get-MspkiHostComputerAccount -HostName 'sub-ca01.corp.example.test' -Server 'dc01.corp.example.test').State | Should -Be 'AccountExists'
        }
    }
    It 'answers NotSearched when the search fails, when this account cannot see computer accounts at all, and with -SkipNetwork' {
        InModuleScope MspkiHealthCheck {
            Mock Get-MspkiLdapObject { throw 'The server is not operational.' }
            (Get-MspkiHostComputerAccount -HostName 'sub-ca01.corp.example.test' -Server 'dc01.corp.example.test').State | Should -Be 'NotSearched'
            Mock Get-MspkiLdapObject { @() }
            $r = Get-MspkiHostComputerAccount -HostName 'sub-ca01.corp.example.test' -Server 'dc01.corp.example.test'
            $r.State | Should -Be 'NotSearched'
            $r.Detail | Should -Match 'cannot see computer accounts'
            (Get-MspkiHostComputerAccount -HostName 'sub-ca01.corp.example.test' -Server 'dc01.corp.example.test' -SkipNetwork).State | Should -Be 'NotSearched'
            (Get-MspkiHostComputerAccount -HostName 'sub-ca01.corp.example.test' -Server '').State | Should -Be 'NotSearched'
        }
    }
}
