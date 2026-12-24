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
        param([object[]]$Crls = @(), [switch]$NoCaUnder, [switch]$OfflineRoot)
        $all = @(& $script:mk $script:root.Public 'Example-Root-CA' 'EnterpriseRoot' $true); $certs = @{ $script:root.Public.Thumbprint = $script:root.Public }
        if (-not $NoCaUnder) { $all += (& $script:mk $script:sub.Public 'Example-Sub-CA' 'EnterpriseSubordinate' $false); $certs[$script:sub.Public.Thumbprint] = $script:sub.Public }
        $eca = @([pscustomobject]@{ Name = 'Example-Sub-CA'; CommonName = 'Example-Sub-CA'; DnsHostName = 'sub-ca01.example.test' })
        if (-not $OfflineRoot) { $eca += [pscustomobject]@{ Name = 'Example-Root-CA'; CommonName = 'Example-Root-CA'; DnsHostName = 'root-ca01.example.test' } }
        $d = [pscustomobject]@{ Inventory = [pscustomobject]@{ CACertificates = $all; EnterpriseCAs = $eca; Leads = @(); NdesHosts = @() }; Certificates = $certs }
        Mock -ModuleName MspkiHealthCheck Get-MspkiLocalIssuedCertificate { @() }
        @(InModuleScope MspkiHealthCheck -Parameters @{ D = $d; Crls = $Crls; Url = $script:cdp } { param($D, $Crls, $Url)
                Reset-MspkiEntityGraph; Reset-MspkiProbeCache; Reset-MspkiLeadRegistry
                foreach ($b in $Crls) {
                    $crl = ConvertFrom-MspkiCrl -Bytes $b.Bytes
                    $lead = Add-MspkiLead -Url $Url -Kind $(if ($crl.IsDelta) { 'FreshestCRL' } else { 'CDP' }) -Source 'Test' -Trust 'Verified'
                    if ($null -eq $lead) { $lead = @(Get-MspkiLead)[0] }
                    Register-MspkiProbeResult -Lead $lead -Url $Url -Result ([pscustomobject]@{ Findings = (New-Object System.Collections.ArrayList); Certificate = $null; Validated = $false; Crl = $crl; Url = $Url }) -KnownCertificates $D.Certificates -Tested:$true
                }
                Invoke-MspkiHierarchyAnalysis -Discovery $D -SkipNetwork | Where-Object { $_.Sources -contains 'Analysis:RootOutage' } })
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
    It 'a daily delta CRL is named in the evidence' {
        $f = @(& $script:Analyze -Crls @(@{ Bytes = (New-TestCrl -Issuer $script:root -AuthorityKeyIdHex $script:ski -HoursBefore 24 -HoursValid 180 -Number 2) }, @{ Bytes = (New-TestCrl -Issuer $script:root -AuthorityKeyIdHex $script:ski -HoursBefore 10 -HoursValid 36 -Number 3 -Delta -BaseNumber 2) }))
        ($f[0].Evidence -join "`n") | Should -Match 'Delta CRL: lasts 36 hours'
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