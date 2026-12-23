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
Describe 'The HTML page holds what the Markdown holds' {
    BeforeAll { $script:H = & $script:Html $script:Full; $script:Enc = { param($t) [System.Net.WebUtility]::HtmlEncode([string]$t) } }
    It 'every right of every step with its least-privilege way and its source' {
        foreach ($s in @($script:Full.Plans[0].Runbook.Steps)) {
            $at = $script:H.IndexOf('({0})</span></p>' -f $s.Id); $at | Should -BeGreaterThan 0 -Because $s.Id
            $part = $script:H.Substring($at, $script:H.IndexOf('</div>', $at) - $at)
            foreach ($r in @($s.Rights)) { foreach ($x in @($r.Right, $r.Where, $r.LeastPrivilege, $r.Source)) { $part.Contains((& $script:Enc $x)) | Should -BeTrue -Because ('{0}: {1}' -f $s.Id, $x) } }
        }
    }
    It 'the facts with their words, states and sources' {
        $script:H | Should -Match '<h3>Facts</h3>'
        foreach ($f in @($script:Full.Plans[0].Facts)) { $script:H.Contains(('<td>{0}</td><td>{1}</td>' -f (& $script:Enc $f.Name), (& $script:Enc (& $script:Text $script:Full $f.Id)))) | Should -BeTrue -Because $f.Id }
    }
    It 'the verdict per component and the step sequence' {
        foreach ($c in @($script:Full.Plans[0].Verdict.Components)) { $script:H.Contains(('<td>{0}</td><td>{1}</td>' -f (& $script:Enc $c.Component), (& $script:Enc $c.VerdictText))) | Should -BeTrue -Because $c.Component }
        $seq = $script:H.Substring($script:H.IndexOf('<h3>Migration view: step sequence</h3>'))
        $seq = $seq.Substring(0, $seq.IndexOf('</table>'))
        [regex]::Matches($seq, '<tr><td>').Count | Should -Be @($script:Full.Plans[0].View.Sequence).Count
        $seq | Should -Match 'Key of Example Issuing CA'
    }
    It 'the same headings as the Markdown, for each part of a CA' {
        $md = & $script:Md $script:Full
        $a = @([regex]::Matches($md, '(?m)^### (.+?)\r?$') | ForEach-Object { $_.Groups[1].Value })
        $b = @([regex]::Matches($script:H, '<h3>(.+?)</h3>') | ForEach-Object { [System.Net.WebUtility]::HtmlDecode($_.Groups[1].Value) })
        ($b -join '|') | Should -Be ($a -join '|')
    }
}

Describe 'A text from a file or the directory stays text' {
    It 'a computer name with marks from an imported file' {
        $f = & $script:FileOf -Computer '<b>R</b>[x](http://a.example.test)*y*'
        $run = & $script:RealRunOf
        $p = InModuleScope MspkiHealthCheck -Parameters @{ R = $run; F = $f; N = $script:Now } { param($R, $F, $N) $e = Import-MspkiOfflineRootEvidence -Path $F -Results $R -Now $N; New-MspkiMigrationPlan -Results $R -Server 'Example Root CA' -Now $N -OfflineRootEvidence $e }
        $md = & $script:Md $p
        $md | Should -Match 'R' ; $md | Should -Not -Match '(?<!\\)<b(?!ACKUP)'
        $md | Should -Not -Match '(?<!\\)\[x'
        $md | Should -Not -Match '(?<!\\)\*y'
        & $script:Html $p | Should -Not -Match '<b>R'
    }
    It 'no line of the Markdown holds an open angle bracket outside a command block, so a placeholder is not lost as a tag' {
        $md = [regex]::Replace((& $script:Md $script:Full), '(?s)```.*?```', '')
        $md | Should -Match '\\<NEW SERVER\\>'
        $md | Should -Not -Match '(?<!\\)<'
    }
    It 'Markdown text: <In>' -ForEach @(
        @{ In = 'a|b'; Out = 'a\|b' }, @{ In = '\\web01\PKI$\a.crl'; Out = '\\\web01\PKI$\a.crl' }, @{ In = 'C:\Windows\CertLog'; Out = 'C:\Windows\CertLog' }
        @{ In = 'IIS_IUSRS'; Out = 'IIS_IUSRS' }, @{ In = '_x_ and `y`'; Out = '\_x\_ and \`y\`' }, @{ In = 'a &lt; b & c'; Out = 'a \&lt; b & c' }, @{ In = "one`r`ntwo"; Out = 'one two' }
    ) { InModuleScope MspkiHealthCheck -Parameters @{ T = $In } { param($T) ConvertTo-MspkiMigrationMdText $T } | Should -BeExactly $Out }
}

Describe 'A CA name goes into a command as one safe value' {
    BeforeAll {
        $script:Named = { param([string]$Name)
            & $script:Plan (& $script:NewRun { param($r)
                    foreach ($e in @($r.Inventory.EnterpriseCAs[0], $r.Inventory.CaSettings[0], $r.Inventory.CdpObjects[0])) { foreach ($q in 'Name', 'CA', 'CAName') { if ($e.PSObject.Properties[$q]) { $e.$q = $Name } } }
                    $r.Inventory.EnterpriseCAs[0].Config = 'ca01.corp.example.test\' + $Name
                    foreach ($n in @($r.Inventory.Hierarchy.Hierarchies[0].Nodes)) { if ($n.CAName) { $n.CAName = $Name; $n.Name = $Name } }
                    foreach ($x in @($r.Graph.Entities)) { if ($x.Type -eq 'CACertificate' -and $x.Properties.CAName -eq 'Example Issuing CA') { $x.Properties.CAName = $Name } }
                    foreach ($l in @($r.Inventory.Leads)) { $l.Sources = @($l.Sources | ForEach-Object { $_.Replace('Example Issuing CA', $Name) }) } }) }
        # The words of a command as PowerShell reads them: strings (with what they mean) and variables.
        $script:ReadCommand = { param([string]$Text)
            $err = $null; $ast = [System.Management.Automation.Language.Parser]::ParseInput($Text, [ref]$null, [ref]$err)
            [pscustomobject]@{ Errors = @($err).Count
                Strings = @($ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.StringConstantExpressionAst] -or $n -is [System.Management.Automation.Language.ExpandableStringExpressionAst] }, $true) | ForEach-Object { [string]$_.Value })
                Nested = @($ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.ExpandableStringExpressionAst] }, $true)).Count } }
    }
    It 'a name with a dollar sign, a quote or a backtick (<_>)' -ForEach @('Example $env:TEMP CA', 'Example $(Get-Date) CA', 'Example `A` CA', "Example O'Brien CA") {
        $name = $_; $p = & $script:Named $name
        $c = & $script:ReadCommand (@($p.Plans[0].Runbook.Steps | Where-Object { $_.Id -eq 'P-03' })[0].Command)
        $c.Errors | Should -Be 0; $c.Nested | Should -Be 0
        $c.Strings | Should -Contain ('ca01.corp.example.test\' + $name)
        $x = @($p.Plans[0].Runbook.Steps | Where-Object { $_.Id -eq 'V-03' })[0].Command
        $x.Contains($name) -or $x.Contains(($name -replace '([`$"])', '`$1')) | Should -BeTrue
        (& $script:ReadCommand ($x -replace '<RUN FOLDER>', 'x')).Nested | Should -Be 0
    }
    It 'a name with a double quote reaches certutil as one value' {
        $p = & $script:Named 'Example "A" CA'
        $c = & $script:ReadCommand (@($p.Plans[0].Runbook.Steps | Where-Object { $_.Id -eq 'P-03' })[0].Command)
        $c.Errors | Should -Be 0
        $c.Strings | Should -Contain 'ca01.corp.example.test\Example \"A\" CA'
    }
    It 'an ordinary name is written as it is' {
        $p = & $script:Plan (& $script:NewRun)
        @($p.Plans[0].Runbook.Steps | Where-Object { $_.Id -eq 'P-03' })[0].Command | Should -BeLike '*-config "ca01.corp.example.test\Example Issuing CA" -catemplates*'
        @($p.Plans[0].Runbook.Steps | Where-Object { $_.Id -eq 'X-06' })[0].Command | Should -BeLike '*"<BACKUP FOLDER>\Example Issuing CA.p12"*'
    }
    It 'the backup file of a name that cannot be a file name is not guessed' {
        $p = & $script:Named 'Example "A" CA'
        @($p.Plans[0].Runbook.Steps | Where-Object { $_.Id -eq 'X-06' })[0].Command | Should -BeLike '*"<BACKUP FOLDER>\<THE .P12 FILE IN IT>"*'
    }
    It 'every value from the estate stands inside quotes in the runbook data' {
        $kb = InModuleScope MspkiHealthCheck { Get-MspkiMigrationKnowledge }
        $bad = @(foreach ($s in @($kb.Steps)) {
                $c = [string]$s.Command
                foreach ($m in @([regex]::Matches($c, '\{(CAName|Config|PlanSubject|NdesAccountsFirst|Domain|SourceLabel|BackupKeyFile)\}'))) {
                    if ($c -notmatch '^(certutil|setspn|Add-|Remove-|Install-|New-|Set-|On a DNS server of the zone: |\.\\)') { continue }
                    if (([regex]::Matches($c.Substring(0, $m.Index), '"').Count % 2) -eq 0) { '{0} {1}' -f $s.Id, $m.Value } } })
        $bad -join ', ' | Should -BeNullOrEmpty
    }
}
