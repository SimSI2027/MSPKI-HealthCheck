# DAY-3 item 5 (owner decisions D71 and D72; docs/MIGRATION-DESIGN.md section 17).
# D71: an old address that appears inside issued certificates is a PREREQUISITE with a standard remedy, not a blocker: LDAP = the new CA
# also publishes to the old directory location (publication only) until the latest expiry; a host name = the old name keeps resolving to
# the new server (alias or CNAME) until then; the host's IP address = the new server takes the address over. The remedy is in the runbook
# with its date and the address is a coexistence item in the Migration view. An address that is only published to is not MR-01.
# D72: "Blocked" only when the move cannot start and no known in-place remedy exists: MR-06 (custom module, source unknown) and MR-16
# (planned target Windows cannot use the CA's key algorithm). Red on the NIGHT-2 engine, then green.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    . (Join-Path $PSScriptRoot 'MigrationFixture.ps1')
    $script:Ldap = 'ldap:///CN=Example%20Issuing%20CA,CN=CA01,CN=CDP,CN=Public%20Key%20Services,CN=Services,CN=Configuration,DC=corp,DC=example,DC=test?certificateRevocationList?base?objectClass=cRLDistributionPoint'
    $script:Only = {
        # Keeps only the leads whose URL matches, so one case is looked at alone.
        param([string]$Like) & $script:NewRun ([scriptblock]::Create(('param($r) $r.Inventory.Leads = @($r.Inventory.Leads | Where-Object {{ $_.Url -like ''{0}'' }})' -f $Like)))
    }
    $script:Step = { param($Plan, [string]$Id) @($Plan.Plans[0].Runbook.Steps | Where-Object { $_.Id -eq $Id })[0] }
}

Describe 'MR-01 is a prerequisite with a standard remedy (D71)' {
    It 'directory CDP path in issued certificates: prerequisite, publication-only remedy with its date' {
        $p = & $script:Plan (& $script:Only 'ldap:///CN=Example%20Issuing%20CA,CN=CA01,*')
        $r = & $script:Rule $p 'MR-01'
        $r.Result | Should -Be 'Prerequisite'
        $r.Message | Should -Match 'publication only'
        $r.Message | Should -Match '2032-01-01'
        @($r.Coexistence | Where-Object { $_ }).Count | Should -Be 1
        $r.Coexistence[0].Case | Should -Be 'Directory'
        $r.Coexistence[0].Until | Should -Be '2032-01-01'
        $r.Coexistence[0].UntilState | Should -Be 'Inferred'
        $r.Coexistence[0].Remedy | Should -Match 'CN=CA01,CN=CDP'
    }
    It 'directory remedy in the runbook: the old container named literally, publish only, never in new certificates; removed after the date' {
        $p = & $script:Plan (& $script:Only 'ldap:///CN=Example%20Issuing%20CA,CN=CA01,*') 'ca01' 'ca03.corp.example.test'
        $x = & $script:Step $p 'X-11'
        $x | Should -Not -BeNullOrEmpty
        $x.Command | Should -Match 'Add-CACrlDistributionPoint'
        $x.Command | Should -Match 'CN=CA01,CN=CDP'
        $x.Command | Should -Not -Match '%2'
        $x.Command | Should -Match '-PublishToServer'
        $x.Command | Should -Not -Match 'AddToCertificateCdp|AddToFreshestCrl|AddToCrlIdp'
        ($x.What + ' ' + $x.Why) | Should -Match '2032-01-01'
        & $script:Steps $p | Should -Contain 'X-15'
        $d = & $script:Step $p 'D-04'
        $d.Command | Should -Match 'Remove-CACrlDistributionPoint'
        $d.What | Should -Match '2032-01-01'
        (& $script:Step $p 'D-03').What | Should -Match 'CN=CA01.*2032-01-01'
        & $script:Steps $p | Should -Not -Contain 'X-16'
    }
    It 'HTTP address with the host name: the old name keeps resolving to the new server until the date' {
        $p = & $script:Plan (& $script:Only 'http://ca01.*') 'ca01' 'ca03.corp.example.test'
        $r = & $script:Rule $p 'MR-01'
        $r.Result | Should -Be 'Prerequisite'
        $r.Coexistence[0].Case | Should -Be 'Name'
        $r.Coexistence[0].Remedy | Should -Match 'ca01\.corp\.example\.test.*(alias|CNAME)'
        $x = & $script:Step $p 'X-16'
        $x | Should -Not -BeNullOrEmpty
        $x.Command | Should -Match 'CName'
        $x.Command | Should -Match 'ca03\.corp\.example\.test'
        & $script:Steps $p | Should -Contain 'S-09'
        & $script:Steps $p | Should -Not -Contain 'X-11'
        & $script:Steps $p | Should -Contain 'R-04'
    }
    It 'the host''s IP address: the new server takes the address over until the date' {
        $run = & $script:NewRun { param($r) $r.Inventory.Leads = @([pscustomobject]@{ Kind = 'AIA'; UrlType = 'Http'; Url = 'http://192.0.2.11/pki/issuing.crt'; Host = '192.0.2.11'; Sources = @('CA:Example Issuing CA:CertAiaUrls') }) }
        $p = & $script:Plan $run
        $r = & $script:Rule $p 'MR-01'
        $r.Result | Should -Be 'Prerequisite'
        $r.Coexistence[0].Case | Should -Be 'Address'
        $r.Coexistence[0].Remedy | Should -Match '192\.0\.2\.11'
        & $script:Steps $p | Should -Contain 'X-17'
    }
    It 'a confirmed date comes from the certificates read that carry the address' {
        $run = & $script:NewRun { param($r) $r.Inventory.Leads = @([pscustomobject]@{ Kind = 'CDP'; UrlType = 'Http'; Url = 'http://ca01.corp.example.test/CertEnroll/old.crl'; Host = 'ca01.corp.example.test'; Sources = @('Cert:' + $script:TpIss + ':CDP') }) }
        $p = & $script:Plan $run 'Example Root CA'
        # The offline root has no host name: MR-01 does not apply there; the address belongs to the root only through a certificate.
        (& $script:Rule $p 'MR-01').Result | Should -Be 'NotApplicable'
    }
    It 'shows each old address as a coexistence item in the Migration view, never as a blocker' {
        $p = & $script:Plan (& $script:NewRun) 'ca01' 'ca03.corp.example.test'
        $v = $p.Plans[0].View
        @($v.Nodes | Where-Object Blocker).Count | Should -Be 0
        @($v.Coexistence | Where-Object { $_ }).Count | Should -Be 2
        foreach ($c in $v.Coexistence) {
            $n = @($v.Nodes | Where-Object { $_.Id -eq $c.Node })[0]
            $n.Kind | Should -Be 'Address'
            $n.Coexistence.Until | Should -Be $c.Until
            $n.States.After | Should -Match ('Coexistence until ' + [regex]::Escape($c.Until))
            @($c.Steps).Count | Should -BeGreaterThan 0
        }
        @($v.Edges | Where-Object { $_.Type -like 'coexistence*' }).Count | Should -Be 2
    }
    It 'the NIGHT-2 fixture is now "Ready with prerequisites" and keeps the old-address driver' {
        $v = (& $script:Plan (& $script:NewRun)).Plans[0].Verdict
        $v.Overall | Should -Be 'ReadyWithPrerequisites'
        $v.OverallText | Should -Be 'Ready with prerequisites: 3 prerequisites, 1 risk'
        @($v.Drivers | ForEach-Object { $_.Rule }) | Should -Contain 'MR-01'
    }
}

Describe 'MR-01 false positives (D71)' {
    It 'a publication-only directory address (never in certificates) is not MR-01' {
        $run = & $script:NewRun { param($r)
            $r.Inventory.Leads = @([pscustomobject]@{ Kind = 'CDP'; UrlType = 'Ldap'; Url = $script:Ldap; Host = ''; Sources = @('AD:CDP') })
            $r.Inventory.CaSettings[0].Migration.CrlPublicationUrls = @('65:ldap:///CN=%7%8,CN=%2,CN=CDP,CN=Public Key Services,CN=Services,%6%10') }
        $p = & $script:Plan $run
        (& $script:Rule $p 'MR-01').Result | Should -Be 'Info'
        @((& $script:Rule $p 'MR-01').Coexistence | Where-Object { $_ }).Count | Should -Be 0
        & $script:Steps $p | Should -Not -Contain 'X-11'
        @($p.Plans[0].View.Coexistence | Where-Object { $_ }).Count | Should -Be 0
    }
    It 'an alias-based HTTP address is MR-02 (move the alias), never a coexistence item' {
        $p = & $script:Plan (& $script:Only 'http://pki.*')
        (& $script:Rule $p 'MR-01').Result | Should -Be 'Info'
        (& $script:Rule $p 'MR-02').Result | Should -Be 'Prerequisite'
        @($p.Plans[0].View.Coexistence | Where-Object { $_ }).Count | Should -Be 0
        & $script:Steps $p | Should -Not -Contain 'X-16'
    }
    It 'an address served by another web server (separated roles) is neither' {
        $run = & $script:NewRun { param($r) $r.Inventory.Leads = @([pscustomobject]@{ Kind = 'CDP'; UrlType = 'Http'; Url = 'http://cdn.corp.example.test/pki/x.crl'; Host = 'cdn.corp.example.test'; Sources = @('CA:Example Issuing CA:CertCdpUrls') }) }
        $p = & $script:Plan $run
        (& $script:Rule $p 'MR-01').Result | Should -Be 'Info'
        @($p.Plans[0].View.Coexistence | Where-Object { $_ }).Count | Should -Be 0
    }
}

Describe '"Blocked" only when no known in-place remedy exists (D72)' {
    It 'an expired offline-root CRL is a prerequisite with its remedy, not a blocker' {
        $p = & $script:Plan (& $script:NewRun { param($r) $r.Graph.Entities[2].Properties.NextUpdate = '2027-01-01T00:00:00Z' }) 'Example Root CA'
        $r = & $script:Rule $p 'MR-14'
        $r.Result | Should -Be 'Prerequisite'
        $r.Message | Should -Match 'publish a new CRL'
    }
    It 'MR-16: a post-quantum key with a planned target that cannot use it is a blocker' {
        $pq = { param($r) $r.Graph.Entities[1].Properties.KeyClass = 'PostQuantum'; $r.Graph.Entities[1].Properties.KeyText = 'ML-DSA-65' }
        (& $script:Rule (& $script:Plan (& $script:NewRun $pq) 'ca01' '' 'Windows Server 2022') 'MR-16').Result | Should -Be 'Blocker'
        (& $script:Rule (& $script:Plan (& $script:NewRun $pq) 'ca01' '' 'Windows Server 2025') 'MR-16').Result | Should -Be 'Prerequisite'
        (& $script:Rule (& $script:Plan (& $script:NewRun $pq) 'ca01' '' 'Windows Server 2025 (build 26100.32860)') 'MR-16').Result | Should -Be 'Info'
        (& $script:Rule (& $script:Plan (& $script:NewRun $pq) 'ca01' '' '') 'MR-16').Result | Should -Be 'Prerequisite'
        # The source runs build 26100: a classic key is never blocked; the older target is a prerequisite (LAB-7), a target as new as the source is not.
        (& $script:Rule (& $script:Plan (& $script:NewRun) 'ca01' '' 'Windows Server 2022') 'MR-16').Result | Should -Be 'Prerequisite'
        (& $script:Rule (& $script:Plan (& $script:NewRun) 'ca01' '' 'Windows Server 2025') 'MR-16').Result | Should -Be 'Info'
    }
    It 'MR-06 with a module of unknown source stays a blocker' {
        $p = & $script:Plan (& $script:NewRun { param($r) $r.Inventory.CaSettings[0].Migration.ExitModules = @('Example.CustomExit') })
        (& $script:Rule $p 'MR-06').Result | Should -Be 'Blocker'
    }
    It 'only the listed blocking conditions can ever block, and the design lists the same ones' {
        $kb = InModuleScope MspkiHealthCheck { Get-MspkiMigrationKnowledge }
        @($kb.BlockingConditions | ForEach-Object { $_.Rule } | Sort-Object) | Should -Be @('MR-06', 'MR-16')
        $worst = & $script:NewRun { param($r)
            $r.Graph.Entities[2].Properties.NextUpdate = '2026-01-01T00:00:00Z'
            $r.Graph.Entities[1].Properties.NotAfter = '2027-02-01T00:00:00Z'
            $r.Inventory.CaSettings[0].Migration.Database.DatabaseBytes = [int64]50GB }
        foreach ($s in 'ca01', 'Example Root CA') {
            foreach ($r in @((& $script:Plan $worst $s).Plans[0].Rules | Where-Object Result -eq 'Blocker')) { $r.Rule | Should -BeIn @('MR-06', 'MR-16') }
        }
        $design = [System.IO.File]::ReadAllText((Join-Path $script:RepoRoot 'docs\MIGRATION-DESIGN.md'))
        $design | Should -Match '(?s)Blocked \(D72\).*MR-06.*MR-16.*Nothing else blocks'
    }
}
