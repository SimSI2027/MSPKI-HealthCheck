# FIX-4C (CHECK-4B C4B-08): a CA that was uninstalled properly leaves its certificate in NTAuth (trusted for sign-in) while its Enrollment
# Services entry is gone. The NTAuth check then said Pass. Now it never does: a Warning names the certificate with the evidence that its
# CA is gone, and when the Enterprise CAs were not all read it says "could not check" with the right and the domain controller.
# Real data shapes: real certificates, the product's own merge of discovery (Merge-MspkiCACertificate), its own exports of the inventory,
# its own error findings, the whole hierarchy analysis and the diagnosis. example.test names only.
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:cRoot = New-TestCertificate -Subject 'CN=Example Root CA, DC=example, DC=test' -DaysBefore 800 -DaysValid 7300
    $script:cIss = New-TestCertificate -Subject 'CN=Example Issuing CA, DC=corp, DC=example, DC=test' -Signer $script:cRoot.Full -WithAki -DaysValid 3650
    $script:cOld = New-TestCertificate -Subject 'CN=Example Old CA, DC=corp, DC=example, DC=test' -Signer $script:cRoot.Full -WithAki -DaysValid 3650
    $script:cGone = New-TestCertificate -Subject 'CN=Example Expired CA, DC=corp, DC=example, DC=test' -Signer $script:cRoot.Full -WithAki -DaysBefore 500 -DaysValid -10
    # A renewal of Example Issuing CA with the same key (an older generation: the CA's entry holds only the current one).
    $script:cIssOld = New-TestCertificate -Subject 'CN=Example Issuing CA, DC=corp, DC=example, DC=test' -Signer $script:cRoot.Full -WithAki -DaysBefore 700 -DaysValid 1500 -Key $script:cIss.Key
    # A lookalike: the full subject of Example Issuing CA, another key.
    $script:cLook = New-TestCertificate -Subject 'CN=Example Issuing CA, DC=corp, DC=example, DC=test' -Signer $script:cRoot.Full -WithAki -DaysValid 900
    $script:Pks = 'CN=Public Key Services,CN=Services,CN=Configuration,DC=corp,DC=example,DC=test'
    $script:Dc = 'dc01.corp.example.test'

    # One run's discovery: Enterprise CAs (their Enrollment Services entries) and the certificates in the AD containers, merged by the product.
    $script:Analyse = {
        param([string[]]$EnterpriseCAs = @('Example Issuing CA'), [object[]]$NtAuth = @(), [object[]]$Aia = @(), [object[]]$Cdp = @(), [object[]]$DiscoveryFindings = @())
        $certByCa = @{ 'Example Issuing CA' = $script:cIss.Public; 'Example Old CA' = $script:cOld.Public }
        $cas = @(foreach ($n in $EnterpriseCAs) {
                $h = ('{0}.corp.example.test' -f ($n -replace '\W', '').ToLowerInvariant())
                [pscustomobject][ordered]@{ Name = $n; CommonName = $n; DisplayName = $n; DnsHostName = $h; Config = ($h + '\' + $n); DistinguishedName = ('CN={0},CN=Enrollment Services,{1}' -f $n, $script:Pks)
                    Templates = @('WebServer'); EnrollmentServers = @(); Flags = 10; WhenCreated = ''; WhenChanged = ''; Certificates = @($certByCa[$n]); CertificateErrors = @() } })
        $ad = @(
            [pscustomobject]@{ Source = 'AD:CertificationAuthorities'; ObjectName = 'Example Root CA'; Certificate = $script:cRoot.Public }
            [pscustomobject]@{ Source = 'AD:AIA'; ObjectName = 'Example Root CA'; Certificate = $script:cRoot.Public }
            foreach ($c in $Aia) { [pscustomobject]@{ Source = 'AD:AIA'; ObjectName = ([regex]::Match($c.Subject, 'CN=([^,]+)').Groups[1].Value); Certificate = $c } }
            foreach ($c in $NtAuth) { [pscustomobject]@{ Source = 'AD:NTAuthCertificates'; ObjectName = 'NTAuthCertificates'; Certificate = $c } })
        $cdpObjects = @(foreach ($n in $Cdp) { [pscustomobject]@{ CAName = $n; HostName = 'CAOLD'; KeyIndex = 0 } })
        $fs = InModuleScope MspkiHealthCheck -Parameters @{ Cas = $cas; Ad = $ad; Cdp = $cdpObjects; Df = @($DiscoveryFindings); Pks = $script:Pks; Dc = $script:Dc } {
            param($Cas, $Ad, $Cdp, $Df, $Pks, $Dc)
            Reset-MspkiEntityGraph; Reset-MspkiProbeCache
            Mock Get-MspkiLocalIssuedCertificate { @() }
            $entries = @(Merge-MspkiCACertificate -EnterpriseCAs $Cas -CAProperties @{} -AdEntries $Ad)
            $certMap = @{}; foreach ($e in $entries) { $certMap[$e.Thumbprint] = $e.Certificate }
            $inv = [pscustomobject]@{ AdRead = $true; AdContext = [pscustomobject]@{ DomainController = $Dc; PksDN = $Pks; Ready = $true }
                EnterpriseCAs = @($Cas | ForEach-Object { ConvertTo-MspkiEnterpriseCAExport -CA $_ }); CACertificates = @($entries | ForEach-Object { ConvertTo-MspkiCACertificateExport -Entry $_ })
                CdpObjects = @($Cdp); Leads = @(); NdesHosts = @() }
            $d = [pscustomobject]@{ Inventory = $inv; Certificates = $certMap; CAProperties = @{} }
            $out = @(Invoke-MspkiHierarchyAnalysis -Discovery $d -Findings $Df -SkipNetwork)
            [void](Add-MspkiFindingDiagnosis -Findings $out)
            , $out
        }
        return @($fs)
    }
    $script:Nt = { param($Fs) @($Fs | Where-Object { @($_.Sources) -contains 'AD:NTAuthCertificates' -and $_.Category -eq 'Hierarchy' }) }
    $script:Pass = { param($Fs) @(& $script:Nt $Fs | Where-Object { $_.Status -eq 'Pass' -and $_.Target -eq 'NTAuthCertificates' }) }
    $script:Owner = { param($Fs, $Cert) @(& $script:Nt $Fs | Where-Object { $_.Target -like ('*' + $Cert.Thumbprint + '*') -and $_.Status -ne 'Pass' }) }
}

Describe 'C4B-08: a CA that is gone but still trusted for sign-in is never a Pass' {
    It 'baseline: every certificate in NTAuth belongs to an Enterprise CA: Pass, and it says so' {
        $fs = & $script:Analyse -EnterpriseCAs @('Example Issuing CA', 'Example Old CA') -NtAuth @($script:cIss.Public, $script:cOld.Public) -Aia @($script:cIss.Public, $script:cOld.Public)
        @(& $script:Pass $fs).Count | Should -Be 1
        (& $script:Pass $fs)[0].Message | Should -Match 'each belongs to an Enterprise CA of this forest'
        @(& $script:Nt $fs | Where-Object Status -ne 'Pass').Count | Should -Be 0
    }
    It 'uninstalled properly (no Enrollment Services entry; NTAuth, AIA and CDP kept): a Warning naming the certificate, with the evidence, and no Pass' {
        $fs = & $script:Analyse -NtAuth @($script:cIss.Public, $script:cOld.Public) -Aia @($script:cIss.Public, $script:cOld.Public) -Cdp @('Example Old CA')
        @(& $script:Pass $fs).Count | Should -Be 0
        $o = @(& $script:Owner $fs $script:cOld.Public)
        $o.Count | Should -Be 1
        $o[0].Status | Should -Be 'Warning'
        $o[0].Message | Should -Match '^NTAuth still trusts the certificate of Example Old CA \(valid to \d{4}-\d{2}-\d{2}\) for sign-in, but no Enterprise CA of this forest has it'
        $o[0].Target | Should -Match ([regex]::Escape($script:cOld.Public.Subject))
        $ev = ($o[0].Evidence -join "`n")
        $ev | Should -Match ('Thumbprint \(SHA-1\): ' + $script:cOld.Public.Thumbprint)
        $ev | Should -Match 'In NTAuth \(trusted for sign-in\): yes; in AIA: yes'
        $ev | Should -Match 'Enterprise CAs of this forest read in this run from Enrollment Services \(1\): Example Issuing CA\. None has this certificate'
        $ev | Should -Match 'The CDP container still has an entry named Example Old CA'
        $o[0].Notes | Should -Match 'may be there on purpose'
        @(& $script:Owner $fs $script:cIss.Public).Count | Should -Be 0
    }
    It 'its diagnosis explains it: the CA uninstalled first, added on purpose second, with Microsoft''s decommissioning guide; no fix script' {
        $fs = & $script:Analyse -NtAuth @($script:cIss.Public, $script:cOld.Public) -Aia @($script:cIss.Public, $script:cOld.Public) -Cdp @('Example Old CA')
        $o = @(& $script:Owner $fs $script:cOld.Public)[0]
        $o.Diagnosis.Topic | Should -Be 'NTAUTH_CA_GONE'
        @($o.Diagnosis.Causes)[0].Id | Should -Be 'ca-uninstalled-ntauth-kept'
        @($o.Diagnosis.Causes | ForEach-Object Id) | Should -Contain 'ntauth-added-on-purpose'
        ($o.Diagnosis | ConvertTo-Json -Depth 8) | Should -Match 'decommission-enterprise-certification-authority'
        $cov = Import-PowerShellDataFile (Join-Path $script:RepoRoot 'src\Knowledge\FixCoverage.psd1')
        $cov.Topics['NTAUTH_CA_GONE'].Coverage | Should -Be 'Guided'
    }
    It 'also cleaned from AIA: one finding for the certificate (the owner finding), not the advice to publish it to AIA' {
        $fs = & $script:Analyse -NtAuth @($script:cIss.Public, $script:cOld.Public) -Aia @($script:cIss.Public)
        $o = @(& $script:Owner $fs $script:cOld.Public)
        $o.Count | Should -Be 1
        $o[0].Message | Should -Match 'no Enterprise CA of this forest has it'
        ($o[0].Evidence -join "`n") | Should -Match 'in AIA: no'
        @(& $script:Pass $fs).Count | Should -Be 0
    }
    It 'the Enrollment Services container could not be read: "could not check" with the right and the domain controller, and no Pass' {
        $err = InModuleScope MspkiHealthCheck -Parameters @{ Pks = $script:Pks } { param($Pks)
            New-MspkiErrorFinding -ErrorInfo (Get-MspkiErrorInfo (New-Object System.UnauthorizedAccessException('Access is denied.'))) -Category 'CA' -Target 'Enrollment Services' -Endpoint ('CN=Enrollment Services,' + $Pks) -Sources 'AD:EnrollmentServices' -Action 'listing Enterprise CAs' -NotFoundCode 'NOT_CONFIGURED' -Scope 'Local' }
        $err.Status | Should -Be 'Skipped' -Because 'a refusal is Skipped/PERMISSION_DENIED, the shape discovery writes'
        $fs = & $script:Analyse -EnterpriseCAs @() -NtAuth @($script:cIss.Public) -Aia @($script:cIss.Public) -DiscoveryFindings @($err)
        @(& $script:Pass $fs).Count | Should -Be 0
        $o = @(& $script:Owner $fs $script:cIss.Public)
        $o.Count | Should -Be 1
        $o[0].Status | Should -Be 'Skipped'; $o[0].StatusCode | Should -Be 'NOT_TESTED'
        $o[0].Message | Should -Match ('It needs the Read permission on CN=Enrollment Services,' + [regex]::Escape($script:Pks) + ' in Active Directory, through the domain controller ' + [regex]::Escape($script:Dc))
        ($o[0].Evidence -join "`n") | Should -Match 'Not read: Enrollment Services:'
        $o[0].Diagnosis.Topic | Should -Be 'NTAUTH_OWNER_NOT_CHECKED'
    }
    It 'a certificate on an Enrollment Services entry that could not be decoded: "could not check" too, never "gone"' {
        $cas = @('Example Issuing CA')
        $fs = & $script:Analyse -EnterpriseCAs $cas -NtAuth @($script:cIss.Public, $script:cOld.Public) -Aia @($script:cIss.Public, $script:cOld.Public) -DiscoveryFindings @(
            (InModuleScope MspkiHealthCheck -Parameters @{ Pks = $script:Pks } { param($Pks)
                New-MspkiErrorFinding -ErrorInfo (Get-MspkiErrorInfo (New-Object System.Security.Cryptography.CryptographicException('ASN1 bad tag value met.'))) -Category 'CA' -Target ('CN=Example Old CA,CN=Enrollment Services,' + $Pks) -Sources 'AD:EnrollmentServices' -Action 'decoding an Enrollment Services object' -Scope 'Local' }))
        $o = @(& $script:Owner $fs $script:cOld.Public)
        $o.Count | Should -Be 1
        $o[0].StatusCode | Should -Be 'NOT_TESTED'
        $o[0].Message | Should -Not -Match 'seems to be gone'
    }
    It 'not flagged: an older generation of a CA that stays (same key), an expired certificate, and a lookalike (it has its own warning)' {
        $fs = & $script:Analyse -NtAuth @($script:cIss.Public, $script:cIssOld.Public, $script:cGone.Public) -Aia @($script:cIss.Public, $script:cIssOld.Public, $script:cGone.Public)
        $seen = (@(& $script:Nt $fs | ForEach-Object { '{0} {1}: {2}' -f $_.Status, $_.Target, $_.Message }) -join ' || ')
        @(& $script:Owner $fs $script:cIssOld.Public).Count | Should -Be 0 -Because ('the older generation: ' + $seen)
        @(& $script:Owner $fs $script:cGone.Public).Count | Should -Be 0 -Because ('the expired one: ' + $seen)
        @(& $script:Pass $fs).Count | Should -Be 1 -Because $seen
        $fs2 = & $script:Analyse -NtAuth @($script:cIss.Public, $script:cLook.Public) -Aia @($script:cIss.Public, $script:cLook.Public)
        @($fs2 | Where-Object { $_.Message -match 'no Enterprise CA of this forest has it' }).Count | Should -Be 0
        @($fs2 | Where-Object { $_.Message -match 'lookalike leftover' }).Count | Should -BeGreaterThan 0
    }
    It 'read-only and plain words: no internal label in the new texts, and the rights phrase is the engine''s own' {
        $fs = & $script:Analyse -NtAuth @($script:cIss.Public, $script:cOld.Public) -Aia @($script:cIss.Public, $script:cOld.Public)
        $o = @(& $script:Owner $fs $script:cOld.Public)[0]
        foreach ($t in @($o.Message, $o.Notes, $o.Remediation) + @($o.Evidence)) { $t | Should -Not -Match '\b(C4B-\d+|FIX-4C|CHECK-4B|RP-\d+|D\d{2,3}|ROADMAP)\b' }
        InModuleScope MspkiHealthCheck { Get-MspkiRightPhrase -Kind AdRead -Name 'CN=X' -Role 'dc01.corp.example.test' } | Should -Be 'the Read permission on CN=X in Active Directory, through the domain controller dc01.corp.example.test'
    }
}
