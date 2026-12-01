# FIX-5 B4: B2-04, B2-05 and B2-07 change what findings say about themselves (target, number of findings, the matrix text). Results
# written by earlier builds must still open, and History/compare must still pair their findings with the new ones.
# tests/fixtures/results-before-fix5.json was written by the build before these changes (FIX-4 code, keys "k1-"), generic names.
# Red on the old behaviour, then green. Fixed, awaiting independent verification.
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    foreach ($f in 'GuiModel.ps1', 'GuiView.ps1', 'GuiHistory.ps1') { . (Join-Path $script:RepoRoot ('src\Gui\' + $f)) }
    $script:oldPath = Join-Path $script:RepoRoot 'tests\fixtures\results-before-fix5.json'
    $script:read = { param([string]$Path) InModuleScope MspkiHealthCheck -Parameters @{ P = $Path } { param($P) ConvertFrom-MspkiResultsDocument -Document (ConvertFrom-MspkiJson -Text ([IO.File]::ReadAllText($P))) } }
    $script:dn = 'CN=Example-Sub-CA2, DC=corp, DC=example, DC=test'
    # The same CRL findings as a run of this build writes them (target = the CA's name), with keys set the way the engine sets them.
    $script:newRun = {
        InModuleScope MspkiHealthCheck {
            [void](Initialize-MspkiRun); Reset-MspkiFindingSequence
            $f = New-Object System.Collections.ArrayList
            $mk = { param($c, $t, $e, $s, $code, $m) New-MspkiFinding -Stage 'Analysis' -Category $c -Role 'CDPEndpoint' -Target $t -Endpoint $e -Status $s -StatusCode $code -Sources @('Cert:AA:CDP') -Confidence 'Confirmed' -Message $m -RelatedCA 'Example-Sub-CA2' }
            [void]$f.Add((& $mk 'CRL' 'Example-Sub-CA2' 'http://pki.corp.example.test/pki/Example-Sub-CA2.crl' 'Pass' 'OK' 'base CRL of Example-Sub-CA2 at ...: fine.'))
            [void]$f.Add((& $mk 'CRL' 'Example-Sub-CA2' 'http://pki.corp.example.test/pki/Example-Sub-CA2+.crl' 'Warning' 'OBJECT_EXPIRING' 'delta CRL of Example-Sub-CA2 at ...: 80% of its lifetime used, 2 h left.'))
            [void]$f.Add((& $mk 'CRL' 'Example-Sub-CA2' 'http://pki.corp.example.test/pki/Example-Sub-CA2+.crl' 'Warning' 'STALE_DATA' 'http://pki.corp.example.test/pki/Example-Sub-CA2+.crl serves delta CRL number 08 but the CA holds number 09: the CA made its newer CRL just now.'))
            $dns = @(foreach ($u in 'http://pki2.corp.example.test/pki/Example-Root-CA2.crl', 'http://pki2.corp.example.test/pki/Example-Root-CA2.crt', 'http://pki2.corp.example.test/pki/Example-Sub-CA2.crl', 'http://pki2.corp.example.test/pki/Example-Sub-CA2.crt', 'http://pki2.corp.example.test/pki/Example-Sub-CA2+.crl') {
                    $cat = $(if ($u -like '*.crt') { 'AIA' } else { 'CDP' })
                    New-MspkiFinding -Stage 'Probe' -Category $cat -Role $(if ($cat -eq 'AIA') { 'AIAEndpoint' } else { 'CDPEndpoint' }) -Target 'pki2.corp.example.test' -Endpoint $u -Status 'Fail' -StatusCode 'DNS_FAIL' -Sources @('Cert:AA:' + $cat) -Confidence 'Referenced' -Message 'pki2.corp.example.test does not resolve in DNS.' -Layers @{ DnsStatus = 'Fail' } })
            foreach ($x in @(Merge-MspkiSameHostFailure -Findings $dns)) { [void]$f.Add($x) }
            [void]$f.Add((New-MspkiFinding -Category 'CA' -Role 'IssuingCA' -Target 'Example-Sub-CA2' -Status 'Pass' -StatusCode 'OK' -Sources @('AD:EnrollmentServices') -Confidence 'Confirmed' -Message 'Enterprise CA Example-Sub-CA2 answered.'))
            foreach ($x in $f) { $x | Add-Member -NotePropertyName Diagnosis -NotePropertyValue (Get-MspkiFindingDiagnosis -Finding $x) -Force }
            [void](Set-MspkiFindingKey -Findings @($f))
            [pscustomobject]@{ Schema = 'mspki-healthcheck/2'; SchemaVersion = 2; FindingKeyVersion = 2; RunInfo = [pscustomobject]@{ Forest = 'corp.example.test'; Completed = $true }; Inventory = [pscustomobject]@{}; ExitCode = 4; Findings = @($f) }
        }
    }
}

Describe 'B2-05: one CA, one name' {
    It 'a CRL finding names the CA by its name, not by its full subject; the subject stays in the evidence' {
        $sub = New-TestCertificate -Subject $script:dn
        $crl = New-TestCrl -Issuer $sub -Number 3
        $f = InModuleScope MspkiHealthCheck -Parameters @{ B = $crl; C = $sub.Public } { param($B, $C)
            $rec = [pscustomobject]@{ Url = 'http://pki.corp.example.test/pki/Example-Sub-CA2.crl'; Crl = (ConvertFrom-MspkiCrl -Bytes $B); ExpectedIssuer = @()
                Lead = [pscustomobject]@{ Kind = 'CDP'; Id = 'L1'; RelatedCAs = @('Example-Sub-CA2'); Sources = @('Cert:AA:CDP'); Scope = 'Local'; Depth = 0 } }
            Test-MspkiCrlHealth -Record $rec -Certificates @($C) }
        $f.Target | Should -Be 'Example-Sub-CA2'
        $f.Message | Should -Match 'CRL of Example-Sub-CA2 at'
        ($f.Evidence -join "`n") | Should -Match ([regex]::Escape('Issuer: ' + $script:dn))
    }
    It 'the key of a CRL finding is the same whether its target was written as the subject (older builds) or the name' {
        $k = InModuleScope MspkiHealthCheck -Parameters @{ D = $script:dn } { param($D)
            $a = New-MspkiFinding -Category 'CRL' -Target $D -Endpoint 'http://x/a.crl' -Status 'Pass' -StatusCode 'OK' -Sources 't' -Message 'm'
            $b = New-MspkiFinding -Category 'CRL' -Target 'Example-Sub-CA2' -Endpoint 'http://x/a.crl' -Status 'Pass' -StatusCode 'OK' -Sources 't' -Message 'm'
            @((Get-MspkiFindingIdentity -Finding $a), (Get-MspkiFindingIdentity -Finding $b)) }
        $k[0] | Should -Be $k[1]
    }
}

Describe 'B2-07: one missing DNS record of a publication host is one failure' {
    It 'five identical "does not resolve" Fails for one host become one Fail that lists every address' {
        $m = InModuleScope MspkiHealthCheck {
            $dns = @(foreach ($u in 'http://pki2.corp.example.test/a.crl', 'http://pki2.corp.example.test/a.crt', 'http://pki2.corp.example.test/b.crl') {
                    New-MspkiFinding -Stage 'Probe' -Category 'CDP' -Target 'pki2.corp.example.test' -Endpoint $u -Status 'Fail' -StatusCode 'DNS_FAIL' -Sources 't' -Message 'pki2.corp.example.test does not resolve in DNS.' })
            $other = New-MspkiFinding -Stage 'Probe' -Category 'CDP' -Target 'pki.corp.example.test' -Endpoint 'http://pki.corp.example.test/c.crl' -Status 'Fail' -StatusCode 'DNS_FAIL' -Sources 't' -Message 'pki.corp.example.test does not resolve in DNS.'
            $warn = New-MspkiFinding -Stage 'Probe' -Category 'CDP' -Target 'pki2.corp.example.test' -Endpoint 'http://pki2.corp.example.test/d.crl' -Status 'Warning' -StatusCode 'DNS_FAIL' -Sources 't' -Message 'pki2.corp.example.test does not resolve in DNS.'
            @(Merge-MspkiSameHostFailure -Findings @($dns + $other + $warn)) }
        @($m).Count | Should -Be 3
        $one = @($m | Where-Object { $_.Target -eq 'pki2.corp.example.test' -and $_.Status -eq 'Fail' })
        $one.Count | Should -Be 1
        $one[0].Endpoint | Should -Be 'http://pki2.corp.example.test/a.crl'
        $one[0].Message | Should -Match '3 addresses'
        @($one[0].MergedFrom).Count | Should -Be 2
        ($one[0].Evidence -join "`n") | Should -Match 'http://pki2.corp.example.test/b.crl'
    }
    It 'the merged finding carries the keys the separate findings had, so History pairs them' {
        $doc = & $script:newRun
        $f = @($doc.Findings | Where-Object { $_.StatusCode -eq 'DNS_FAIL' })
        $f.Count | Should -Be 1
        @($f[0].MergedKeys).Count | Should -Be 4
        $old = & $script:read $script:oldPath
        $oldDns = @($old.Findings | Where-Object { $_.StatusCode -eq 'DNS_FAIL' } | ForEach-Object { $_.Key })
        @($oldDns | Where-Object { @(@($f[0].Key) + @($f[0].MergedKeys)) -contains $_ }).Count | Should -Be 5
    }
    It 'a current reference that does not answer is a note when its own finding reports it (was a Warning beside each Fail)' {
        $f = InModuleScope MspkiHealthCheck {
            $u = 'http://pki2.corp.example.test/a.crl'
            $lead = [pscustomobject]@{ Id = 'L1'; Kind = 'CDP'; Url = $u; Host = 'pki2.corp.example.test'; Scope = 'Local'; Depth = 0; Variants = @($u); Sources = @('Cert:C001:CDP'); Origins = @('test'); RelatedCAs = @('Example-Sub-CA2') }
            $probe = New-MspkiFinding -Stage 'Probe' -Category 'CDP' -Target 'pki2.corp.example.test' -Endpoint $u -Status 'Fail' -StatusCode 'DNS_FAIL' -Sources 't' -Message 'does not resolve' -Layers @{ DnsStatus = 'Fail' }
            $c = [pscustomobject]@{ Thumbprint = 'C001'; CAName = 'Example-Sub-CA2'; Lifecycle = 'Historical'; LifecycleConfidence = 'Confirmed'; LifecycleBasis = 't'; Info = [pscustomobject]@{ Subject = 'CN=C001'; NotAfter = '2099-01-01T00:00:00Z' } }
            $inv = [pscustomobject]@{ CACertificates = @($c); EnterpriseCAs = @([pscustomobject]@{ Name = 'Example-Sub-CA2'; Properties = [pscustomobject]@{ CertCdpUrls = @($u) } }) }
            $all = Test-MspkiStaleReference -Inventory $inv -Leads @($lead) -Findings @($probe)
            @($all | ForEach-Object { $_ } | Where-Object { $_.Category -eq 'StaleRef' -and $_.Endpoint -eq $u }) }
        @($f).Count | Should -Be 1
        $f[0].Status | Should -Not -Be 'Warning'
        $f[0].Message | Should -Not -Match 'UnreachableReference'
    }
}

Describe 'B4 compatibility: results of earlier builds still open and compare' {
    It 'an older results file opens; its CRL findings get the keys this build gives the same findings' {
        $old = & $script:read $script:oldPath
        @($old.Findings).Count | Should -Be 9
        $new = & $script:newRun
        foreach ($code in 'OK', 'OBJECT_EXPIRING', 'STALE_DATA') {
            $o = @($old.Findings | Where-Object { $_.Category -eq 'CRL' -and $_.StatusCode -eq $code })[0]
            $n = @($new.Findings | Where-Object { $_.Category -eq 'CRL' -and $_.StatusCode -eq $code })[0]
            $o.Key | Should -Be $n.Key -Because $code
            $o.Target | Should -Be $script:dn -Because 'what the older run wrote is shown as it was'
        }
        # A finding the change does not touch keeps the key the older build gave it.
        $raw = (ConvertFrom-MspkiJson -Text ([IO.File]::ReadAllText($script:oldPath))).Findings | Where-Object { $_.Category -eq 'CA' }
        @($old.Findings | Where-Object { $_.Category -eq 'CA' })[0].Key | Should -Be $raw.Key
    }
    It 'History compare pairs every finding of the older run with this build''s run: nothing new, nothing resolved' {
        $old = & $script:read $script:oldPath
        $new = & $script:newRun
        $s = [pscustomobject]@{ Completed = $true; SkipNetwork = $false; Forest = 'corp.example.test'; HasKeys = $true; Score = 80; Areas = @() }
        $c = Compare-MspkiGuiRun -Old $old -New $new -OldSummary $s -NewSummary $s
        @($c.NewProblems).Count | Should -Be 0
        @($c.Resolved).Count | Should -Be 0
        $c.StillOpen | Should -Be 7
    }
    It 'a results file of this build says which key rules it used' {
        $doc = InModuleScope MspkiHealthCheck {
            $o = Join-Path ([IO.Path]::GetTempPath()) ('fix5-key-' + [guid]::NewGuid().ToString('N')); New-Item -ItemType Directory $o | Out-Null; Set-MspkiOutputFolder -Path $o
            $p = Export-MspkiJson -Path (Join-Path $o 'results.json') -RunInfo ([pscustomobject]@{ Completed = $true }) -Inventory ([pscustomobject]@{}) -Findings @() -ExitCode 0
            $j = ConvertFrom-MspkiJson -Text ([IO.File]::ReadAllText($p)); Remove-Item $o -Recurse -Force; $j }
        [int]$doc.FindingKeyVersion | Should -Be 2
    }
}

Describe 'B2-04: the template matrix names the administrator groups' {
    It 'auto-enrollment held only by administrator groups (full control) is named as such, not "2 other account(s) or group(s)"' {
        $t = InModuleScope MspkiHealthCheck {
            $dom = 'S-1-5-21-1-2-3'
            $acl = @(
                [pscustomobject]@{ Sid = "$dom-512"; Type = 'Allow'; Mask = 0xF01FF; ObjectType = ''; InheritOnly = $false },
                [pscustomobject]@{ Sid = "$dom-519"; Type = 'Allow'; Mask = 0xF01FF; ObjectType = ''; InheritOnly = $false },
                [pscustomobject]@{ Sid = "$dom-513"; Type = 'Allow'; Mask = 0x100; ObjectType = '0e10c968-78fb-11d2-90d4-00c04f79dc55'; InheritOnly = $false })
            $tpl = [pscustomobject]@{ Name = 'Example-UserAuth'; Acl = $acl; AclError = '' }
            [pscustomobject]@{ Auto = (Get-MspkiTemplateRightSummary -Template $tpl -Right AutoEnroll); Enroll = (Get-MspkiTemplateRightSummary -Template $tpl -Right Enroll) } }
        $t.Auto | Should -Not -Match 'other account'
        $t.Auto | Should -Match 'Domain Admins'
        $t.Auto | Should -Match 'Enterprise Admins'
        $t.Auto | Should -Match 'administrator groups'
        $t.Enroll | Should -Match 'Domain Users'
    }
    It 'an account that is not an administrator group is still only counted, never named' {
        $t = InModuleScope MspkiHealthCheck {
            $acl = @([pscustomobject]@{ Sid = 'S-1-5-21-1-2-3-1105'; Type = 'Allow'; Mask = 0xF01FF; ObjectType = ''; InheritOnly = $false })
            Get-MspkiTemplateRightSummary -Template ([pscustomobject]@{ Name = 'x'; Acl = $acl; AclError = '' }) -Right AutoEnroll }
        $t | Should -Be '1 other account(s) or group(s)'
    }
}
