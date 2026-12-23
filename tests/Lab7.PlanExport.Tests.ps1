# LAB-7 (C4B-09, C4-14): the written migration plan. Its facts table shows words, never raw JSON; the HTML page holds what the Markdown
# holds; a text from a file never becomes Markdown or HTML; a CA name goes into a command as one safe value. Plans come from the product.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    . (Join-Path $PSScriptRoot 'MigrationFixture.ps1')
    . (Join-Path $PSScriptRoot 'MigrationRealFiles.ps1')
    $script:Md = { param($P) InModuleScope MspkiHealthCheck -Parameters @{ P = $P } { param($P) ConvertTo-MspkiMigrationMarkdown -Plan $P } }
    $script:Html = { param($P) InModuleScope MspkiHealthCheck -Parameters @{ P = $P } { param($P) ConvertTo-MspkiMigrationHtml -Plan $P } }
    $script:Text = { param($P, [string]$Id) $f = @($P.Plans[0].Facts | Where-Object { $_.Id -eq $Id })[0]; InModuleScope MspkiHealthCheck -Parameters @{ F = $f } { param($F) Get-MspkiMigrationFactText -Fact $F } }
    # A plan with the settings as the product's own reads return them (every field), and one for an offline root with its imported file.
    $script:Full = & $script:Plan (& $script:NewRun { param($r)
            $s = $r.Inventory.CaSettings[0]
            $s.Platform = [pscustomobject]@{ OsRead = $true; OsBuild = '26100'; OsUbr = 32860; OsProductName = 'Windows Server 2025 Datacenter'; CspRead = $true; CspProvider = 'Microsoft Software Key Storage Provider'; CspProviderType = 0; CNGHashAlgorithm = 'SHA256'; CNGPublicKeyAlgorithm = 'RSA' }
            $s.Migration.Periods = [pscustomobject]@{ Validity = '2 Years'; Crl = '1 Weeks'; DeltaCrl = '1 Days'; CrlOverlap = '48 Hours'; DeltaCrlOverlap = '12 Hours'; Raw = [pscustomobject]@{ CRLPeriodUnits = 1; CRLPeriod = 'Weeks' } }
            $s.Migration.Database = [pscustomobject]@{ DatabaseDirectory = 'C:\Windows\system32\CertLog'; LogDirectory = 'D:\CertLog'; DatabaseBytes = [int64]2147483648; DatabaseFiles = 2; LogBytes = [int64]10485760; LogFiles = 11 } })
    $f = & $script:FileOf
    $run = & $script:RealRunOf
    $script:Root = InModuleScope MspkiHealthCheck -Parameters @{ R = $run; F = $f; N = $script:Now } { param($R, $F, $N) $e = Import-MspkiOfflineRootEvidence -Path $F -Results $R -Now $N; New-MspkiMigrationPlan -Results $R -Server 'Example Root CA' -Now $N -OfflineRootEvidence $e }
}

Describe 'The facts of a plan in words' {
    It 'the plan with an imported file uses it' { [string]$script:Root.OfflineRootEvidence.State | Should -Be 'Accepted' }
    It 'no fact is shown as raw data (<_>)' -ForEach @('Full', 'Root') {
        $p = Get-Variable -Name $_ -Scope Script -ValueOnly
        foreach ($f in @($p.Plans[0].Facts)) {
            $t = [string](& $script:Text $p $f.Id)
            $t | Should -Not -Match '[{}]|"\w+":|System\.|@\(' -Because $f.Id
            if ($f.State -in @('Confirmed', 'Inferred') -and $null -ne $f.Value) { $t | Should -Not -BeNullOrEmpty -Because $f.Id }
        }
        & $script:Md $p | Should -Not -Match '\{"|\[\{|":'
    }
    It '<Id>' -ForEach @(
        @{ Id = 'ca.type'; Like = 'Enterprise subordinate CA' }
        @{ Id = 'ca.cert'; Like = 'RSA 2048*valid until 2032-01-01*thumbprint BBBB*' }
        @{ Id = 'ca.generations'; Like = '*current*valid until*thumbprint*' }
        @{ Id = 'ca.periods'; Like = 'certificates for up to 2 years; base CRL every 1 week (overlap 48 hours); delta CRL every 1 day (overlap 12 hours)' }
        @{ Id = 'ca.publication'; Like = 'CRL: 65:C:\Windows\*; CA certificate: 1:C:\Windows\*' }
        @{ Id = 'ca.database'; Like = 'database in C:\Windows\system32\CertLog: 2 GB in 2 files; log in D:\CertLog: 10 MB in 11 files' }
        @{ Id = 'ca.capolicy'; Like = 'there: C:\Windows\CAPolicy.inf, 300 bytes, changed 2026-01-01' }
        @{ Id = 'ca.platform'; Like = 'Windows Server 2025 Datacenter, build 26100.32860; key provider Microsoft Software Key Storage Provider, hash SHA256' }
        @{ Id = 'ca.exitmodules'; Like = 'CertificateAuthority_MicrosoftDefault.Exit' }
        @{ Id = 'ca.templates'; Like = 'ExampleOnlyHere' }
        @{ Id = 'ca.crl'; Like = 'number 2F, next update 2027-01-20*' }
        @{ Id = 'ca.addresses'; Like = '* addresses: listed under Addresses' }
    ) { & $script:Text $script:Full $Id | Should -BeLike $Like }
    It 'the imported file: where and when, not a list of fields' {
        $t = & $script:Text $script:Root 'root.evidence'
        $t | Should -BeLike 'results file made on ROOTCA01 on 2027-01-12, 3 days before this plan, as administrator*'
        $t | Should -Not -Match 'Stale|SourceComputer|True|False'
    }
    It 'nothing is there: said, not left empty' {
        $p = & $script:Plan (& $script:NewRun { param($r) $r.Inventory.EnterpriseCAs[0].Templates = @('WebServer'); $r.Inventory.CaSettings[0].Migration.ExitModules = @(); $r.Inventory.CaSettings[0].Migration.CaPolicy.Present = $false })
        & $script:Text $p 'ca.templates' | Should -Be 'none'
        & $script:Text $p 'ca.exitmodules' | Should -Be 'none'
        & $script:Text $p 'ca.capolicy' | Should -Be 'not there (C:\Windows\CAPolicy.inf)'
    }
    It 'a long list is not cut short' {
        $p = & $script:Plan (& $script:NewRun { param($r) $r.Inventory.EnterpriseCAs[0].Templates = @(1..60 | ForEach-Object { 'ExampleTemplate{0:d3}' -f $_ }) })
        & $script:Md $p | Should -Match 'ExampleTemplate060 \| Confirmed'
    }
}