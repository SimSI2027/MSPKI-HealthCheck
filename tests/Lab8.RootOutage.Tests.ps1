# Lived through in the lab: a root CA was switched off for a week, its CRL ran out, and the issuing CA under it, restarted during that week, did not start its service again
# (error 0x80092013). The root had the settings Windows gives every CA: a CRL every week. The health check had said nothing about it before. For a root that is an online
# Enterprise CA it now says how long the CAs under it can do without the root.
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:cdp = 'http://pki.example.test/pki/Example-Root-CA.crl'
    $script:root = New-TestCertificate -Subject 'CN=Example-Root-CA' -DaysBefore 800 -DaysValid 3650
    $script:sub = New-TestCertificate -Subject 'CN=Example-Sub-CA' -Signer $script:root.Full -DaysValid 700 -WithAki -CdpUrls @($script:cdp)
    $script:ski = InModuleScope MspkiHealthCheck -Parameters @{ C = $script:root.Public } { param($C) Get-MspkiCertificateSubjectKeyId -Certificate $C }
    $script:mk = { param($c, $n, $role, $self) [pscustomobject]@{ Thumbprint = $c.Thumbprint; CAName = $n; Role = $role; Lifecycle = 'Current'; InAIA = $true; InNTAuth = $true
            Info = [pscustomobject]@{ KeyAlgorithm = 'RSA'; KeySize = 2048; SelfIssued = $self } } }
    # The hierarchy analysis on a root and (or not) one CA under it, with the root's CRLs as the run downloaded them.
    $script:Analyze = {
        param([object[]]$Crls = @(), [switch]$NoCaUnder, [switch]$OfflineRoot, [switch]$Gone, [string]$Sources = 'Analysis:RootOutage')
        $all = @(& $script:mk $script:root.Public 'Example-Root-CA' 'EnterpriseRoot' $true); $certs = @{ $script:root.Public.Thumbprint = $script:root.Public }
        if (-not $NoCaUnder) { $all += (& $script:mk $script:sub.Public 'Example-Sub-CA' 'EnterpriseSubordinate' $false); $certs[$script:sub.Public.Thumbprint] = $script:sub.Public }
        if ($Gone) { $all += (& $script:mk $script:Gone.Public 'Example-Old-CA' 'EnterpriseSubordinate' $false); $certs[$script:Gone.Public.Thumbprint] = $script:Gone.Public }
        $eca = @([pscustomobject]@{ Name = 'Example-Sub-CA'; CommonName = 'Example-Sub-CA'; DnsHostName = 'sub-ca01.example.test' })
        if (-not $OfflineRoot) { $eca += [pscustomobject]@{ Name = 'Example-Root-CA'; CommonName = 'Example-Root-CA'; DnsHostName = 'root-ca01.example.test' } }
        $d = [pscustomobject]@{ Inventory = [pscustomobject]@{ CACertificates = $all; EnterpriseCAs = $eca; Leads = @(); NdesHosts = @() }; Certificates = $certs }
        Mock -ModuleName MspkiHealthCheck Get-MspkiLocalIssuedCertificate { @() }
        @(InModuleScope MspkiHealthCheck -Parameters @{ D = $d; Crls = $Crls; Url = $script:cdp; Sources = $Sources } { param($D, $Crls, $Url, $Sources)
                Reset-MspkiEntityGraph; Reset-MspkiProbeCache; Reset-MspkiLeadRegistry
                foreach ($b in $Crls) {
                    $crl = ConvertFrom-MspkiCrl -Bytes $b.Bytes
                    $lead = Add-MspkiLead -Url $Url -Kind $(if ($crl.IsDelta) { 'FreshestCRL' } else { 'CDP' }) -Source 'Test' -Trust 'Verified'
                    if ($null -eq $lead) { $lead = @(Get-MspkiLead)[0] }
                    Register-MspkiProbeResult -Lead $lead -Url $Url -Result ([pscustomobject]@{ Findings = (New-Object System.Collections.ArrayList); Certificate = $null; Validated = $false; Crl = $crl; Url = $Url }) -KnownCertificates $D.Certificates -Tested:$true
                }
                Invoke-MspkiHierarchyAnalysis -Discovery $D -SkipNetwork | Where-Object { $_.Sources -contains $Sources } })
    }
    $script:Causes = { param($F) InModuleScope MspkiHealthCheck -Parameters @{ F = $F } { param($F) Get-MspkiFindingDiagnosis -Finding $F } }
}
Describe 'how long the CAs under an online root can do without it' {
    It 'a CRL of a week is a warning that names the root, the CAs under it and the days' {
        $f = @(& $script:Analyze -Crls @(@{ Bytes = (New-TestCrl -Issuer $script:root -AuthorityKeyIdHex $script:ski -HoursBefore 24 -HoursValid 180) }))
        $f.Count | Should -Be 1
        "$($f[0].Status) $($f[0].StatusCode) $($f[0].Severity) $($f[0].Confidence)" | Should -Be 'Warning CONFIG_RISK Low Confirmed'
        $f[0].Message | Should -Match 'Example-Root-CA .*7\.5 days'; $f[0].Message | Should -Match 'Example-Sub-CA'
        ($f[0].Evidence -join "`n") | Should -Match 'Next update'
    }
    It 'says why, and how to repair it: first what helps now, then what stops it from coming back' {
        $d = & $script:Causes (@(& $script:Analyze -Crls @(@{ Bytes = (New-TestCrl -Issuer $script:root -AuthorityKeyIdHex $script:ski -HoursBefore 24 -HoursValid 180) }))[0])
        $d.Topic | Should -Be 'ROOT_CRL_DEPENDENCE'
        [string]@($d.Causes)[0].Id | Should -Be 'root-with-default-periods'
        ($d.Summary + ' ' + (@($d.Causes)[0].Fix -join ' ')) | Should -Match '0x80092013'
        (@($d.Causes)[0].Fix -join ' ') | Should -Match 'CRLPeriodUnits.*CRLDeltaPeriodUnits 0'
    }
    It 'the delta CRL counts: a CA does not start with an expired delta CRL, however long the base CRL is still valid (<Days> days)' -TestCases @(@{ Days = 7.5 }, @{ Days = 183 }) {
        param($Days)
        $f = @(& $script:Analyze -Crls @(@{ Bytes = (New-TestCrl -Issuer $script:root -AuthorityKeyIdHex $script:ski -HoursBefore 24 -HoursValid ($Days * 24) -Number 2) }, @{ Bytes = (New-TestCrl -Issuer $script:root -AuthorityKeyIdHex $script:ski -HoursBefore 10 -HoursValid 36 -Number 3 -Delta -BaseNumber 2) }))
        "$($f[0].Status) $($f[0].StatusCode)" | Should -Be 'Warning CONFIG_RISK'
        $f[0].Message | Should -Match 'last only 36 hours'; $f[0].Message | Should -Match 'delta CRL'
        ($f[0].Evidence -join "`n") | Should -Match 'Delta CRL: lasts 36 hours'
        (& $script:Causes $f[0]).Topic | Should -Be 'ROOT_CRL_DEPENDENCE'
    }
    It 'a CRL of a few hours is said in hours' {
        $f = @(& $script:Analyze -Crls @(@{ Bytes = (New-TestCrl -Issuer $script:root -AuthorityKeyIdHex $script:ski -HoursBefore 1 -HoursValid 3) }))
        $f[0].Message | Should -Match 'last only 3 hours\.'
    }
    It 'a CRL that lasts for months passes' {
        $f = @(& $script:Analyze -Crls @(@{ Bytes = (New-TestCrl -Issuer $script:root -AuthorityKeyIdHex $script:ski -HoursBefore 24 -HoursValid 4400) }))
        $f.Count | Should -Be 1; "$($f[0].Status) $($f[0].StatusCode)" | Should -Be 'Pass OK'
    }
    It 'nothing is said when no CA is under the root, when its CRL was not read, or when the root is not an Enterprise CA (it has its own check)' {
        $crl = @{ Bytes = (New-TestCrl -Issuer $script:root -AuthorityKeyIdHex $script:ski -HoursBefore 24 -HoursValid 180) }
        @(& $script:Analyze -Crls @($crl) -NoCaUnder).Count | Should -Be 0
        @(& $script:Analyze).Count | Should -Be 0
        @(& $script:Analyze -Crls @($crl) -OfflineRoot).Count | Should -Be 0
    }
}
Describe 'an offline root that also signs a delta CRL' {
    BeforeAll {
        $script:Offline = { param([hashtable]$More) InModuleScope MspkiHealthCheck -Parameters @{ More = $More } { param($More)
                $n = [datetime]::UtcNow; $a = @{ RootName = 'Example-Root-CA2'; ThisUpdate = $n.AddDays(-2); NextUpdate = $n.AddDays(180); Now = $n }; foreach ($k in $More.Keys) { $a[$k] = $n.AddDays($More[$k]) }; Test-MspkiOfflineRootCrl @a } }
    }
    It 'a long base CRL alone passes' { (& $script:Offline @{}).Status | Should -Be 'Pass' }
    It 'a delta CRL of days makes it a warning: the root must be started that often' {
        $f = & $script:Offline @{ DeltaThisUpdate = -2; DeltaNextUpdate = 5 }
        "$($f.Status) $($f.StatusCode)" | Should -Be 'Warning CONFIG_RISK'; $f.Message | Should -Match 'last only 7\.0 days'; $f.Message | Should -Match 'delta CRL'
        (& $script:Causes $f).Topic | Should -Be 'OFFLINE_ROOT_CRL_SHORT'
    }
    It 'an expired delta CRL is as bad as an expired base CRL' {
        $f = & $script:Offline @{ DeltaThisUpdate = -9; DeltaNextUpdate = -1 }
        "$($f.Status) $($f.StatusCode)" | Should -Be 'Critical OBJECT_EXPIRED'; $f.Message | Should -Match 'delta CRL of the offline root Example-Root-CA2'
    }
    It 'the hierarchy analysis hands the delta CRL over' {
        $d = @(& $script:Analyze -OfflineRoot -Sources 'Analysis:OfflineRoot' -Crls @(@{ Bytes = (New-TestCrl -Issuer $script:root -AuthorityKeyIdHex $script:ski -HoursBefore 24 -HoursValid 4400 -Number 2) }, @{ Bytes = (New-TestCrl -Issuer $script:root -AuthorityKeyIdHex $script:ski -HoursBefore 10 -HoursValid 36 -Number 3 -Delta -BaseNumber 2) }))
        $d.Count | Should -Be 1; $d[0].StatusCode | Should -Be 'CONFIG_RISK'
    }
}
Describe 'an expired delta CRL' {
    It 'says that the base CRL does not help; an expired base CRL does not say it' {
        $msg = { param([switch]$Delta) InModuleScope MspkiHealthCheck -Parameters @{ B = $(if ($Delta) { New-TestCrl -Issuer $script:root -HoursBefore 40 -HoursValid 36 -Number 3 -Delta -BaseNumber 2 } else { New-TestCrl -Issuer $script:root -HoursBefore 200 -HoursValid 180 }); C = $script:root.Public; Url = $script:cdp; D = [bool]$Delta } {
                param($B, $C, $Url, $D)
                Reset-MspkiLeadRegistry; $lead = Add-MspkiLead -Url $Url -Kind $(if ($D) { 'FreshestCRL' } else { 'CDP' }) -Source 'Test' -Trust 'Verified'; if ($null -eq $lead) { $lead = @(Get-MspkiLead)[0] }
                (Test-MspkiCrlHealth -Record ([pscustomobject]@{ Url = $Url; Lead = $lead; Crl = (ConvertFrom-MspkiCrl -Bytes $B); ExpectedIssuer = @(); ReviewOnly = $false; ReviewReason = '' }) -Certificates @($C)).Message } }
        (& $msg -Delta) | Should -Match 'has expired .*base CRL .* does not help'; (& $msg) | Should -Not -Match 'does not help'
    }
}
Describe 'a CA that is gone, with its certificate still in the directory' {
    It 'is not counted among the CAs that do not start without the root; the evidence names it' {
        $gone = New-TestCertificate -Subject 'CN=Example-Old-CA' -Signer $script:root.Full -DaysValid 700 -WithAki -CdpUrls @($script:cdp)
        $script:Gone = $gone
        $f = @(& $script:Analyze -Gone -Crls @(@{ Bytes = (New-TestCrl -Issuer $script:root -AuthorityKeyIdHex $script:ski -HoursBefore 24 -HoursValid 180) }))[0]
        $f.Message | Should -Match 'Example-Sub-CA'; $f.Message | Should -Not -Match 'Example-Old-CA'
        ($f.Evidence -join "`n") | Should -Match 'known only by a certificate: Example-Old-CA'
    }
}
