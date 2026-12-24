# An old copy of a CRL on a web server, planted live in a lab: the CA had published newer ones, the web folder still served the old file, which had not expired yet.
# The product saw it, but graded it "no severity", blamed the rights in Active Directory, said that "no HTTP address returned" the CRL (the address had just returned
# one) and ended with exit code 5, "incomplete". The findings below come from the product's own comparison, with real CRLs.
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:ca = New-TestCertificate -Subject 'CN=Example Issuing CA, DC=corp, DC=example, DC=test' -DaysBefore 800 -DaysValid 3650 -CAVersion 0
    $script:web = 'http://pki.corp.example.test/pki/Example-Issuing-CA.crl'
    $script:ldap = 'ldap:///CN=Example-Issuing-CA,CN=sub-ca01,CN=CDP,CN=Public%20Key%20Services,CN=Services,CN=Configuration,DC=corp,DC=example,DC=test'

    # The CA holds $Own; the web address and the directory serve what they serve. Every finding of the comparison, of the two addresses and of the protocol check.
    $script:run = {
        param([byte[]]$Own, [byte[]]$OnWeb, [byte[]]$InDirectory)
        InModuleScope MspkiHealthCheck -Parameters @{ Own = $Own; W = $OnWeb; D = $InDirectory; WebUrl = $script:web; LdapUrl = $script:ldap; Ca = $script:ca.Public } {
            param($Own, $W, $D, $WebUrl, $LdapUrl, $Ca)
            [void](Initialize-MspkiRun); Reset-MspkiLeadRegistry -LocalDomains @('corp.example.test')
            $caCrl = [pscustomobject]@{ CAName = 'Example Issuing CA'; Config = 'sub-ca01.corp.example.test\Example Issuing CA'; Index = 0; Kind = 'Base'; Crl = (ConvertFrom-MspkiCrl -Bytes $Own); PublishStatus = 5 }
            $recs = @(foreach ($x in @(@($WebUrl, $W), @($LdapUrl, $D))) {
                    [pscustomobject]@{ Url = $x[0]; Lead = (Add-MspkiLead -Url $x[0] -Kind 'CDP' -Source 'test:source' -Origin 'test'); Crl = (ConvertFrom-MspkiCrl -Bytes $x[1]); ExpectedIssuer = @($Ca.Subject) } })
            $f = @((Test-MspkiCaCrlPublication -CaCrls @($caCrl) -Records $recs -Certificates @($Ca)).Findings) + @($recs | ForEach-Object { Test-MspkiCrlHealth -Record $_ -Certificates @($Ca) })
            $f += Test-MspkiPublicationProtocol -IssuerName 'Example Issuing CA' -Kind 'CDP' -Urls @($LdapUrl, $WebUrl) -UrlOutcome (Get-MspkiRetrievalOutcome -Findings $f)
            [void](Add-MspkiFindingDiagnosis -Findings $f)
            [pscustomobject]@{ All = $f; Exit = (Get-MspkiExitCode -Findings $f); Copy = @($f | Where-Object { $_.Endpoint -eq $WebUrl -and $_.StatusCode -ne 'OK' }); Protocol = @($f | Where-Object { $_.Message -match 'publishes its CRL \(CDP\) over HTTP' }) }
        }
    }
    $script:crl = { param([int]$Number, [double]$HoursBefore, [double]$HoursValid = 240) [byte[]](New-TestCrl -Issuer $script:ca -Number $Number -CAVersion 0 -HoursBefore $HoursBefore -HoursValid $HoursValid) }
}

Describe 'A web server that serves an older CRL than the CA holds' {
    It 'later than the grace period: a Warning of Medium severity, and the first cause is the web copy, not a right in Active Directory' {
        $own = & $script:crl 12 6
        $r = & $script:run $own (& $script:crl 11 100) $own
        $r.Copy.Count | Should -Be 1
        $r.Copy[0].Status | Should -Be 'Warning'
        $r.Copy[0].StatusCode | Should -Be 'PUBLICATION_FAIL'
        $r.Copy[0].Severity | Should -Be 'Medium'
        $r.Copy[0].Diagnosis.Causes[0].Id | Should -Be 'web-copy-not-updated'
    }
    It 'the run is complete (exit code 3), and nothing says that the address returned no CRL' {
        $own = & $script:crl 12 6
        $r = & $script:run $own (& $script:crl 11 100) $own
        $r.Exit | Should -Be 3
        $r.Protocol.Count | Should -Be 1
        $r.Protocol[0].Status | Should -Be 'Pass'
        ($r.All | ForEach-Object Message) -join "`n" | Should -Not -Match 'no HTTP address returned'
    }
    It 'inside the grace period it stays a Warning of low severity, with the same first cause' {
        $own = & $script:crl 12 0.2
        $r = & $script:run $own (& $script:crl 11 100) $own
        $r.Copy[0].StatusCode | Should -Be 'STALE_DATA'
        $r.Copy[0].Severity | Should -Be 'Low'
        $r.Copy[0].Diagnosis.Causes[0].Id | Should -Be 'web-copy-not-updated'
        $r.Exit | Should -Be 3
    }
    It 'an old copy that has expired is a failure, and the protocol check says that no usable CRL came, without calling the run incomplete' {
        $own = & $script:crl 12 6
        $r = & $script:run $own (& $script:crl 11 300 240) $own
        @($r.Copy | Where-Object StatusCode -eq 'PUBLICATION_FAIL')[0].Status | Should -Be 'Fail'
        $r.Protocol[0].Message | Should -Match 'no HTTP address returned a usable one from here'
        $r.Protocol[0].StatusCode | Should -Be 'RETRIEVAL_FAIL'
        $r.Exit | Should -Be 4
    }
    It 'an older CRL in Active Directory keeps its own first cause' {
        $own = & $script:crl 12 6
        $r = & $script:run $own $own (& $script:crl 11 100)
        $d = @($r.All | Where-Object { $_.Endpoint -like 'ldap:*' -and $_.StatusCode -eq 'PUBLICATION_FAIL' })
        $d.Count | Should -Be 1
        $d[0].Diagnosis.Causes[0].Id | Should -Be 'ad-permissions'
        @($d[0].ConfirmedCauses | ForEach-Object Cause) | Should -Contain 'ad-crl-older-than-ca'
    }
}

Describe 'A web server that serves an expired CRL while the CA holds a new one' {
    BeforeAll {
        $script:link = { param($Findings) InModuleScope MspkiHealthCheck -Parameters @{ F = @($Findings) } { param($F) $i = 0; foreach ($x in $F) { $i++; $x.Id = 'F{0:d4}' -f $i }; [void](Add-MspkiFindingCorrelation -Findings $F); [void](Add-MspkiFindingDiagnosis -Findings $F) } }
    }
    It 'the first cause is the copy, not a CA that could not publish; the comparison follows from the expired copy' {
        $own = & $script:crl 12 6
        $r = & $script:run $own (& $script:crl 11 300 240) $own; & $script:link $r.All
        $x = @($r.All | Where-Object { $_.StatusCode -eq 'OBJECT_EXPIRED' -and $_.Endpoint -eq $script:web })[0]
        $x.Diagnosis.Causes[0].Id | Should -Be 'copy-not-refreshed'
        ($x.Evidence -join "`n") | Should -Match 'Linked: the CA itself holds the newer base CRL number 0?C'
        @($r.All | Where-Object StatusCode -eq 'PUBLICATION_FAIL')[0].FollowsFrom | Should -Be $x.Id
    }
    It 'when the CA holds the same expired CRL, the first cause stays the publication' {
        $old = & $script:crl 11 300 240
        $r = & $script:run $old $old $old; & $script:link $r.All
        $x = @($r.All | Where-Object { $_.StatusCode -eq 'OBJECT_EXPIRED' -and $_.Endpoint -eq $script:web })[0]
        $x.Diagnosis.Causes[0].Id | Should -Be 'publication-stopped'
    }
}

Describe 'What to do next: equal points' {
    It 'the more severe action comes first' {
        . (Join-Path $script:RepoRoot 'src\Gui\GuiModel.ps1'); . (Join-Path $script:RepoRoot 'src\Gui\GuiView.ps1'); . (Join-Path $script:RepoRoot 'src\Gui\GuiState.ps1'); . (Join-Path $script:RepoRoot 'src\Gui\GuiMission.ps1')
        $f = InModuleScope MspkiHealthCheck {
            $n = 0; $mk = { param($cat, $code, $sev, $msg) $x = New-MspkiFinding -Category $cat -Role 'Unknown' -Stage 'Probe' -Target 'web01.corp.example.test' -Status 'Fail' -StatusCode $code -Severity $sev -Confidence 'Confirmed' -Sources @('Test') -Message $msg; $x }
            $l = @((& $mk 'CES' 'OBJECT_EXPIRED' 'Medium' 'its web certificate expired'), (& $mk 'CES' 'OBJECT_EXPIRED' 'Medium' 'its web certificate expired'), (& $mk 'CES' 'OBJECT_EXPIRED' 'Medium' 'its web certificate expired'), (& $mk 'CA' 'SERVICE_STOPPED' 'High' 'Certificate Services on the CA host sub-ca01 is not running'))
            foreach ($x in $l) { $n++; $x.Id = 'F{0:d4}' -f $n }; $l }
        $a = @((Get-MspkiGuiNextAction -Findings $f).Items)
        $a[0].Priority | Should -Be $a[1].Priority -Because 'this is the case of equal points'
        $a[0].Tag | Should -Be 'F0004'
    }
}
