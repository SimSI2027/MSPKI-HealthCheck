# FIX-5 (CHECK-5 C5-05, C5-13, C5-22, C5-23 and LAB-9 L9-3): what the guides and the causes tell people to type works when it is typed as
# written, and the lines of the engine that no test noticed have one. example.test names only.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    . (Join-Path $PSScriptRoot 'MigrationFixture.ps1')
    Import-Module $script:ModulePath -Force
    $script:HowTo = (Get-ChildItem -LiteralPath (Join-Path $script:RepoRoot 'docs') -Directory | Where-Object { $_.Name -ieq 'howto' })[0].FullName
    $script:Guides = @(Get-ChildItem -LiteralPath $script:HowTo -Filter '*.md') + @(Get-Item -LiteralPath (Join-Path $script:RepoRoot 'docs\LAB-BUILD.md'))
    # Every sentence of the causes: the strings of the data files, one by one.
    $script:Advice = @(foreach ($f in Get-ChildItem -LiteralPath (Join-Path $script:RepoRoot 'src\Knowledge') -Filter 'Diagnosis*.psd1') {
            $ast = [System.Management.Automation.Language.Parser]::ParseFile($f.FullName, [ref]$null, [ref]$null)
            foreach ($s in $ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.StringConstantExpressionAst] }, $true)) { [pscustomobject]@{ File = $f.Name; Line = $s.Extent.StartLineNumber; Text = [string]$s.Value } }
        })
}

Describe 'C5-22: a CRL is published only after the CA answers again' {
    BeforeAll {
        # From a restart of Certificate Services to the next certutil -crl: is there a wait between the two?
        $script:NoWait = {
            param([string]$Text)
            foreach ($m in [regex]::Matches($Text, '(?is)(Restart-Service\s+(-Name\s+)?CertSvc|restart (Certificate Services|the CA service))(?<between>.{0,600}?)(certutil -crl\b|publish a CRL)')) { if ($m.Groups['between'].Value -notmatch '(?i)certutil -ping') { $m.Value -replace '\s+', ' ' } }
        }
    }
    It 'the rule itself finds the old order and accepts the new one' {
        @(& $script:NoWait "Restart-Service CertSvc`ncertutil -crl").Count | Should -Be 1
        @(& $script:NoWait "Restart-Service CertSvc`ndo { Start-Sleep 2; certutil -ping } until (`$LASTEXITCODE -eq 0)`ncertutil -crl").Count | Should -Be 0
    }
    It 'in every guide' { @(foreach ($g in $script:Guides) { & $script:NoWait ([IO.File]::ReadAllText($g.FullName)) | ForEach-Object { '{0}: {1}' -f $g.Name, $_ } }) | Should -BeNullOrEmpty }
    It 'in every cause' { @(foreach ($a in $script:Advice) { & $script:NoWait $a.Text | ForEach-Object { '{0}:{1}: {2}' -f $a.File, $a.Line, $_ } }) | Should -BeNullOrEmpty }
}

Describe 'C5-23: whose memory "certutil -urlcache" empties' {
    It 'every text that names the command says that the services of the computer have their own' {
        $named = @($script:Advice | Where-Object { $_.Text -match 'urlcache' }); $named.Count | Should -BeGreaterThan 0
        @($named | Where-Object { $_.Text -notmatch '(?i)\bservices\b' -or $_.Text -notmatch '(?i)restart that computer' } | ForEach-Object { '{0}:{1}' -f $_.File, $_.Line }) | Should -BeNullOrEmpty
        foreach ($g in $script:Guides) { $t = [IO.File]::ReadAllText($g.FullName); if ($t -match 'urlcache \* delete') { $t | Should -Match '(?is)\*services\*.{0,120}urlcache \* delete' -Because $g.Name } }
    }
}

Describe 'L9-3: a responder that keeps failing after its signing certificate ran out' {
    It 'the cause says that the service must be restarted' {
        @($script:Advice | Where-Object { $_.Text -match 'ran out while the CA was off' -and $_.Text -match 'restart the Online Responder service' }).Count | Should -BeGreaterOrEqual 2
    }
}

Describe 'C5-13: the guide for testers' {
    BeforeAll { $script:Testing = [IO.File]::ReadAllText((Join-Path $script:RepoRoot 'docs\TESTING.md')) }
    It 'names every file that a run writes into its folder' {
        $src = [IO.File]::ReadAllText(@(Get-ChildItem -LiteralPath (Join-Path $script:RepoRoot 'src') -Recurse -Filter 'Export-MspkiReport.ps1')[0].FullName)
        $names = @([regex]::Matches($src, "'([\w-]+\.(csv|json|html))'") | ForEach-Object { $_.Groups[1].Value } | Sort-Object -Unique); $names.Count | Should -BeGreaterThan 6
        $table = [regex]::Match($script:Testing, '(?s)## The run folder.*?(?=\r?\n## )').Value
        @(@($names) + 'results.json' + 'run.log' + 'ca-certificate-<name>-<number>.cer' | Where-Object { -not $table.Contains('`' + $_ + '`') }) | Should -BeNullOrEmpty
    }
    It 'gives the pages in the order of the window' {
        $script:Testing | Should -Match 'page by page \(Findings, CAs and templates, Discovery map, then back to CAs and templates\)'
        $script:Testing | Should -Match '\| 3 \| \*\*Enter\*\* \| The page CAs and templates opens\.'
    }
}

Describe 'C5-05: lines that no test noticed' {
    It 'the addresses a CA writes today decide the "over HTTP" check, not those of an older certificate' {
        $old = 'ldap:///CN=Example%20Issuing%20CA,CN=ca02,CN=CDP,DC=corp,DC=example,DC=test?certificateRevocationList?base?objectClass=cRLDistributionPoint'
        $root = New-TestCertificate -Subject 'CN=Example Issuing CA, DC=corp, DC=example, DC=test' -DaysBefore 800 -DaysValid 3650
        $sub = New-TestCertificate -Subject 'CN=Example Lower CA, DC=corp, DC=example, DC=test' -Signer $root.Full -DaysValid 700 -WithAki -CdpUrls @($old)
        $mk = { param($c, $n, $self) [pscustomobject]@{ Thumbprint = $c.Thumbprint; CAName = $n; Role = 'EnterpriseRoot'; Lifecycle = 'Current'; InAIA = $true; InNTAuth = $true; Info = [pscustomobject]@{ KeyAlgorithm = 'RSA'; KeySize = 2048; SelfIssued = $self } } }
        $d = [pscustomobject]@{
            Inventory = [pscustomobject]@{ CACertificates = @((& $mk $root.Public 'Example Issuing CA' $true), (& $mk $sub.Public 'Example Lower CA' $false)); Leads = @(); NdesHosts = @()
                EnterpriseCAs = @([pscustomobject]@{ Name = 'Example Issuing CA'; CommonName = 'Example Issuing CA'; DnsHostName = 'ca02.example.test' }) }
            CAProperties = @{ 'Example Issuing CA' = [pscustomobject]@{ SigningCertificates = @([pscustomobject]@{ Index = 0; CdpUrls = @($old, 'http://pki.example.test/issuing.crl'); AiaUrls = @(); OcspUrls = @() }) } }
            Certificates = @{ $root.Public.Thumbprint = $root.Public; $sub.Public.Thumbprint = $sub.Public } }
        Mock -ModuleName MspkiHealthCheck Get-MspkiLocalIssuedCertificate { @() }
        $fs = @(InModuleScope MspkiHealthCheck -Parameters @{ D = $d } { param($D) Reset-MspkiEntityGraph; Reset-MspkiProbeCache; Invoke-MspkiHierarchyAnalysis -Discovery $D -Findings @() -SkipNetwork })
        $f = @($fs | Where-Object { $_.Category -eq 'CDP' -and $_.Sources -contains 'Analysis:Hierarchy' -and $_.Target -eq 'Example Issuing CA' })
        $f.Count | Should -Be 1
        $f[0].Message | Should -Match '^An earlier certificate issued by Example Issuing CA' -Because 'the CA already writes an HTTP address into new certificates'
        ($f[0].Evidence -join "`n") | Should -Match 'http://pki\.example\.test/issuing\.crl'
    }
    It 'none of the tested addresses gave a usable CRL while others were not tested: said as far as it is known' {
        $f = InModuleScope MspkiHealthCheck { Test-MspkiRetrievalOrder -IssuerName 'Example Issuing CA' -Kind 'CDP' -Urls @('http://pki.example.test/a.crl', 'http://pki.example.test/b.crl') -UrlOutcome @{ 'http://pki.example.test/a.crl' = 'Failed' } }
        $f.Status | Should -Be 'Fail'; $f.Confidence | Should -Be 'Referenced'
        $f.Message | Should -Be '1 of the 2 CDP URLs of Example Issuing CA could be tested from here, and none of them returned a usable CRL.'
        $g = InModuleScope MspkiHealthCheck { Test-MspkiRetrievalOrder -IssuerName 'Example Issuing CA' -Kind 'CDP' -Urls @('http://pki.example.test/a.crl') -UrlOutcome @{ 'http://pki.example.test/a.crl' = 'Failed' } }
        $g.Confidence | Should -Be 'Confirmed'; $g.Message | Should -Match 'did not return a usable CRL'
    }
    It 'a good answer does not prove that the responder service runs (IIS keeps answers in memory)' {
        @($script:Advice | Where-Object { $_.Text -match 'A good answer does not prove that the service runs' }).Count | Should -Be 1
    }
    It 'the plan says that the setup command asks and waits' {
        $step = @((Import-PowerShellDataFile -LiteralPath (Join-Path $script:RepoRoot 'src\Knowledge\MigrationRunbook.psd1')).Steps | Where-Object { [string]$_.Why -match 'Are you sure\?' }); $step.Count | Should -BeGreaterThan 0
        [string]$step[0].Why | Should -Match '"Are you sure\?" and waits: answer Yes\.'
    }
    It 'the plan makes every folder the CA publishes to, except the one that comes with the role' {
        $run = & $script:NewRun { param($r) $r.Inventory.CaSettings[0].Migration.CrlPublicationUrls = @('65:C:\Windows\system32\CertSrv\CertEnroll\%3%8%9.crl', '65:D:\CertSrv\CertEnroll\%3%8%9.crl') }
        $text = ((& $script:Plan $run 'ca01').Plans[0] | ConvertTo-Json -Depth 12)
        $text | Should -Match 'New-Item[^\r\n]{0,200}D:\\\\CertSrv\\\\CertEnroll' -Because 'a folder of that name on another disk does not come with the role'
        $text | Should -Not -Match "New-Item[^\r\n]{0,60}'C:\\\\Windows\\\\system32\\\\CertSrv\\\\CertEnroll"
    }
}
