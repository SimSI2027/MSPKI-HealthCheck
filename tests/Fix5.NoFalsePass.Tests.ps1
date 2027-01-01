# A check says Pass only when nothing it knows speaks against it (CHECK-5 C5-02, C5-06, C5-07, C5-12, C5-15, and the places found when all of them were read again).
# Every case runs the product's own function on real certificates and CRLs. Example names only; nothing goes over the network.
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:root = New-TestCertificate -Subject 'CN=Example-Root-CA' -DaysBefore 800 -DaysValid 3650
    $script:sub = New-TestCertificate -Subject 'CN=Example-Sub-CA' -Signer $script:root.Full -DaysValid 700 -WithAki
    $script:Online = { param($From, $To, $DeltaFrom = $null, $DeltaTo = $null)
        InModuleScope MspkiHealthCheck -Parameters @{ F = $From; T = $To; Df = $DeltaFrom; Dt = $DeltaTo } { param($F, $T, $Df, $Dt)
            Test-MspkiOnlineRootCrl -RootName 'Example-Root-CA' -ThisUpdate $F -NextUpdate $T -DeltaThisUpdate $Df -DeltaNextUpdate $Dt -CasUnder @('Example-Sub-CA') } }
    $script:Offline = { param($From, $To)
        InModuleScope MspkiHealthCheck -Parameters @{ F = $From; T = $To } { param($F, $T) Test-MspkiOfflineRootCrl -RootName 'Example-Root-CA' -ThisUpdate $F -NextUpdate $T } }
    # What one web address returns, through the product's own endpoint check; the network functions answer from here.
    $script:Serve = { param([byte[]]$Bytes, [string]$Kind, [hashtable]$Known = @{}, [string[]]$Sources = @('Test'), [string[]]$Expected = @())
        $lead = [pscustomobject]@{ Kind = $Kind; Id = 'L1'; Host = 'pki.example.test'; Trust = 'Verified'; Scope = 'Local'; RelatedCAs = @('Example-Sub-CA'); Sources = $Sources; UrlType = 'Http'; Variants = @('http://pki.example.test/pki/file') }
        InModuleScope MspkiHealthCheck -Parameters @{ B = $Bytes; L = $lead; K = $Known; E = $Expected } { param($B, $L, $K, $E)
            Mock Resolve-MspkiDnsName { [pscustomobject]@{ Status = 'Pass'; StatusCode = 'OK'; Addresses = @('192.0.2.10'); Error = '' } }
            Mock Test-MspkiTcpPort { [pscustomobject]@{ Status = 'Pass'; StatusCode = 'OK'; Error = '' } }
            Mock Invoke-MspkiHttpGet { [pscustomobject]@{ Code = 'OK'; HttpStatus = 200; Bytes = $B; ContentType = $(if ($L.Kind -eq 'AIA') { 'application/pkix-cert' } else { 'application/pkix-crl' }); Hops = @(); Redirected = $false; ProxyMode = 'none'; Error = '' } }
            Reset-MspkiProbeCache; $auth = @{}; foreach ($c in $K.Values) { $auth[(Get-MspkiSha256Hex -Bytes $c.RawData)] = $c }
            @((Test-MspkiLeadEndpoint -Lead $L -Url 'http://pki.example.test/pki/file' -KnownCertificate $K -AuthoritativeCertificate $auth -ExpectedIssuer $E).Findings) } }
}
Describe 'the CRL of an online root: what is left of it counts, not how long it was made to last (C5-02)' {
    It 'a CRL that has run out is never a Pass, and the sentence "can start and be checked" is not said' {
        $f = & $script:Online ([DateTime]::UtcNow.AddDays(-182)) ([DateTime]::UtcNow.AddDays(-2))
        "$($f.Status) $($f.StatusCode)" | Should -Be 'Critical OBJECT_EXPIRED'
        $f.Message | Should -Match 'ran out'; $f.Message | Should -Match 'Example-Sub-CA'; $f.Message | Should -Not -Match 'can start and be checked'
    }
    It 'a CRL that starts tomorrow is never a Pass' {
        $f = & $script:Online ([DateTime]::UtcNow.AddDays(1)) ([DateTime]::UtcNow.AddDays(181))
        "$($f.Status) $($f.StatusCode)" | Should -Be 'Warning CLOCK_SKEW'; $f.Message | Should -Match 'not valid yet'
    }
    It 'a CRL that runs out in six hours is no Pass, and says the six hours' {
        $f = & $script:Online ([DateTime]::UtcNow.AddDays(-179.75)) ([DateTime]::UtcNow.AddHours(6.02))
        "$($f.Status) $($f.StatusCode)" | Should -Be 'Information OBJECT_EXPIRING'; $f.Message | Should -Match '6 hours'
    }
    It 'an expired delta CRL counts too, although the base CRL is valid for months' {
        $f = & $script:Online ([DateTime]::UtcNow.AddDays(-20)) ([DateTime]::UtcNow.AddDays(160)) ([DateTime]::UtcNow.AddDays(-45)) ([DateTime]::UtcNow.AddDays(-1))
        "$($f.Status) $($f.StatusCode)" | Should -Be 'Critical OBJECT_EXPIRED'; $f.Message | Should -Match 'delta CRL'
    }
    It 'a CRL with months left passes and names the day it runs out' {
        $to = [DateTime]::UtcNow.AddDays(170); $f = & $script:Online ([DateTime]::UtcNow.AddDays(-10)) $to
        "$($f.Status) $($f.StatusCode)" | Should -Be 'Pass OK'; $f.Message | Should -Match ([regex]::Escape($to.ToString('yyyy-MM-dd'))); $f.Message | Should -Match '170 days'
    }
    It 'the CRL of an offline root that starts tomorrow is no Pass either' {
        $f = & $script:Offline ([DateTime]::UtcNow.AddDays(1)) ([DateTime]::UtcNow.AddDays(181))
        "$($f.Status) $($f.StatusCode)" | Should -Be 'Warning CLOCK_SKEW'; $f.Message | Should -Match 'not valid yet'
    }
}
Describe 'a root that is nowhere in the directory (C5-12)' {
    BeforeAll {
        $script:Ad = { param([bool]$RootThere)
            $mk = { param($tp, $n, $s, $i, $self, $inRoots) [pscustomobject]@{ Thumbprint = $tp; CAName = $n; Role = 'EnterpriseSubordinate'; Lifecycle = 'Current'; LifecycleConfidence = 'Confirmed'; LifecycleBasis = 'x'; Generation = 'V0.0'
                    Sources = @('AD:AIA', 'CA:GetCAProperty'); InAIA = $true; InCertificationAuthorities = $inRoots; InNTAuth = $true; InEnrollmentServices = $true
                    Info = [pscustomobject]@{ Subject = $s; Issuer = $i; SelfIssued = $self; NotAfter = '2030-01-01T00:00:00Z' } } }
            $e = @(& $mk 'AA' 'Example-Sub-CA' 'CN=Example-Sub-CA' 'CN=Example-Root-CA' $false $false); if ($RootThere) { $e += (& $mk 'BB' '' 'CN=Example-Root-CA' 'CN=Example-Root-CA' $true $true) }
            $inv = [pscustomobject]@{ CACertificates = $e; TemplatesRead = $false; Templates = @(); EnterpriseCAs = @([pscustomobject]@{ Name = 'Example-Sub-CA'; Templates = @(); CertificateThumbprints = @('AA'); Properties = $null }) }
            @(InModuleScope MspkiHealthCheck -Parameters @{ I = $inv } { param($I) Test-MspkiAdContainerConsistency -Inventory $I }) }
    }
    It 'is a warning that says so, never "its root is published"' {
        $f = @(& $script:Ad $false); @($f | Where-Object { $_.Message -match 'and its root are published' }).Count | Should -Be 0
        $w = @($f | Where-Object { $_.Status -eq 'Warning' }); $w.Count | Should -Be 1
        $w[0].Message | Should -Match 'root'; $w[0].Notes | Should -Match 'Group Policy'
        @($w[0].ConfirmedCauses | Where-Object { $_ }).Count | Should -Be 0
    }
    It 'a root in the container for trusted roots still passes' { @(& $script:Ad $true | Where-Object { $_.Status -eq 'Pass' -and $_.Message -match 'and its root are published' }).Count | Should -Be 1 }
}
Describe 'the wrong kind of CRL at an address (C5-15)' {
    It 'a delta CRL at the address of the base CRL is a failure of that address, with the reason' {
        $f = @(& $script:Serve (New-TestCrl -Issuer $script:root -Number 4 -Delta -BaseNumber 2) 'CDP')
        @($f | Where-Object { $_.Status -eq 'Pass' }).Count | Should -Be 0
        $x = @($f | Where-Object { $_.Status -eq 'Fail' }); $x.Count | Should -Be 1; $x[0].StatusCode | Should -Be 'CONTENT_MISMATCH'; $x[0].Message | Should -Match 'delta CRL'; $x[0].Message | Should -Match 'base CRL'
    }
    It 'a base CRL at the address of the delta CRL is no Pass' {
        @(& $script:Serve (New-TestCrl -Issuer $script:root -Number 4) 'FreshestCRL' | Where-Object { $_.Status -eq 'Pass' }).Count | Should -Be 0
    }
    It 'the causes are those of a swapped kind, never "the CA certificate was renewed" or "the file of another CA"' {
        foreach ($f in @(& $script:Serve (New-TestCrl -Issuer $script:root -Number 4 -Delta -BaseNumber 2) 'CDP') + @(& $script:Serve (New-TestCrl -Issuer $script:root -Number 4) 'FreshestCRL')) {
            if ($f.Status -notin 'Fail', 'Warning') { continue }
            $d = Get-MspkiFindingDiagnosis -Finding $f -Recompute; $d.Topic | Should -Be 'CRL_KIND_SWAPPED'; $d.Conclusion | Should -Be 'SeveralFit'; $d.QuickLook | Should -Match 'CRLPublicationURLs'
            @($d.Causes | ForEach-Object Id) | Should -Be @('one-name-for-both', 'copied-to-wrong-name') }
    }
    It 'each kind at its own address passes' {
        @(& $script:Serve (New-TestCrl -Issuer $script:root -Number 4) 'CDP' | Where-Object { $_.Status -eq 'Pass' }).Count | Should -Be 1
        @(& $script:Serve (New-TestCrl -Issuer $script:root -Number 4 -Delta -BaseNumber 2) 'FreshestCRL' | Where-Object { $_.Status -eq 'Pass' }).Count | Should -Be 1
    }
    It 'the comparison with the CA never calls it "published correctly"' {
        $delta = New-TestCrl -Issuer $script:root -Number 12 -Delta -BaseNumber 9
        $r = InModuleScope MspkiHealthCheck -Parameters @{ D = $delta } { param($D)
            $own = [pscustomobject]@{ CAName = 'Example-Root-CA'; Config = 'ca01.example.test\Example-Root-CA'; Index = 0; Kind = 'Delta'; Crl = (ConvertFrom-MspkiCrl -Bytes $D); PublishStatus = 0 }
            $rec = [pscustomobject]@{ Url = 'http://pki.example.test/pki/base.crl'; Crl = (ConvertFrom-MspkiCrl -Bytes $D); ExpectedIssuer = @(); Lead = [pscustomobject]@{ Kind = 'CDP'; Id = 'L1'; RelatedCAs = @('Example-Root-CA'); Sources = @('Cert:AA:CDP'); Scope = 'Local' } }
            Test-MspkiCaCrlPublication -CaCrls @($own) -Records @($rec) -Certificates @() }
        @($r.Findings | Where-Object { $_.Endpoint -like 'http*' -and $_.Status -eq 'Pass' }).Count | Should -Be 0
    }
}
Describe 'the hash a CA signs with (C5-06)' {
    BeforeAll {
        # The same CRL with another signature algorithm written into it: the check reads the algorithm of what the CA itself handed out.
        $script:Hash = { param([byte]$Last)
            $b = [byte[]](New-TestCrl -Issuer $script:root -Number 3); $oid = [byte[]](0x2A, 0x86, 0x48, 0x86, 0xF7, 0x0D, 0x01, 0x01, 0x0B)
            for ($i = 0; $i -le $b.Length - 9; $i++) { $same = $true; for ($j = 0; $j -lt 9; $j++) { if ($b[$i + $j] -ne $oid[$j]) { $same = $false; break } }; if ($same) { $b[$i + 8] = $Last } }
            InModuleScope MspkiHealthCheck -Parameters @{ B = $b } { param($B)
                Reset-MspkiProbeCache
                $inv = [pscustomobject]@{ EnterpriseCAs = @([pscustomobject]@{ Name = 'Example-Root-CA' }); CACertificates = @() }
                @(Test-MspkiCaSigningHash -Inventory $inv -CAProperties @{ 'Example-Root-CA' = [pscustomobject]@{ SigningCertificates = @([pscustomobject]@{ BaseCrl = (ConvertFrom-MspkiCrl -Bytes $B); DeltaCrl = $null }) } }) } }
    }
    It 'an algorithm the product does not know is "not known", never a Pass' {
        $f = @(& $script:Hash 0x7D); @($f | Where-Object { $_.Status -eq 'Pass' }).Count | Should -Be 0; $f.Count | Should -Be 1; $f[0].Message | Should -Match 'not known'
        InModuleScope MspkiHealthCheck -Parameters @{ F = $f[0] } { param($F) Test-MspkiIncompleteFinding -Finding $F } | Should -BeFalse -Because 'a gap in the table of the product is not a fault of the PKI'
    }
    It '<Name> is weak, as MD5 is' -TestCases @(@{ Name = 'MD2'; Last = 0x02 }, @{ Name = 'MD4'; Last = 0x03 }, @{ Name = 'MD5'; Last = 0x04 }) {
        param($Name, $Last)
        $f = @(& $script:Hash $Last); $f.Count | Should -Be 1; $f[0].Status | Should -Be 'Warning'; $f[0].Message | Should -Match $Name
    }
    It 'SHA-256 passes' { (& $script:Hash 0x0B)[0].Status | Should -Be 'Pass' }
}
Describe 'a CA certificate at an address (C5-07)' {
    It 'whose key could not be verified is no Pass' {
        $f = @(& $script:Serve $script:sub.Public.RawData 'AIA' @{} @('Test') @($script:sub.Public.Subject))
        @($f | Where-Object { $_.Status -eq 'Pass' }).Count | Should -Be 0; @($f | Where-Object { $_.Message -match 'could not be verified' })[0].Status | Should -Be 'Information'
    }
    It 'that has run out is a warning, not "the address returns the CA certificate"' {
        $old = New-TestCertificate -Subject 'CN=Example-Old-CA' -DaysBefore 800 -DaysValid -10
        $f = @(& $script:Serve $old.Public.RawData 'AIA' @{ ($old.Public.Thumbprint) = $old.Public }); $f[0].Status | Should -Be 'Warning'; $f[0].StatusCode | Should -Be 'OBJECT_EXPIRED'
    }
    It 'that is known and valid passes' { @(& $script:Serve $script:sub.Public.RawData 'AIA' @{ ($script:sub.Public.Thumbprint) = $script:sub.Public })[0].Status | Should -Be 'Pass' }
}
Describe 'the places found when every Pass was read again' {
    It 'a CA certificate that is not valid yet is no Pass' {
        $c = New-TestCertificate -Subject 'CN=Example-New-CA' -DaysBefore -3 -DaysValid 900
        $f = @(InModuleScope MspkiHealthCheck -Parameters @{ C = $c.Public } { param($C)
                $e = [pscustomobject]@{ Certificate = $C; Info = (Get-MspkiCertificateInfo -Certificate $C); CAName = 'Example-New-CA'; Role = 'EnterpriseRoot'; Lifecycle = 'Current'; LifecycleConfidence = 'Confirmed'; LifecycleBasis = 'x'; Sources = @('CA:GetCAProperty'); Thumbprint = $C.Thumbprint }
                Test-MspkiCACertificateHealth -Entries @($e) -TrustTest { param($t) $true } } | ForEach-Object { $_ } | Where-Object { $_.Category -eq 'CA' })
        $f[0].Status | Should -Be 'Warning'; $f[0].StatusCode | Should -Be 'CLOCK_SKEW'; $f[0].Message | Should -Match 'not valid yet'
    }
    It 'a name whose lookup timed out does not "resolve"' {
        $f = @(InModuleScope MspkiHealthCheck { Test-MspkiSanDnsName -Subject 'CN=web01' -Thumbprint ('A' * 40) -Where 'x' -Names @('web01.example.test', 'app.example.test') -Dns @{ 'web01.example.test' = [pscustomobject]@{ StatusCode = 'OK' }; 'app.example.test' = [pscustomobject]@{ StatusCode = 'TIMEOUT'; Error = 'no answer' } } })
        @($f | Where-Object { $_.Status -eq 'Pass' }).Count | Should -Be 0; $f.Count | Should -Be 1; $f[0].Status | Should -Be 'Information'; $f[0].Message | Should -Match 'app\.example\.test'
    }
    It 'an OCSP address that refuses a plain request (HTTP <Code>) is no Pass' -TestCases @(@{ Code = 401 }, @{ Code = 403 }) {
        param($Code)
        $f = InModuleScope MspkiHealthCheck -Parameters @{ S = $Code } { param($S) Test-MspkiOcspResponderUse -HostName 'ca01.example.test' -Http ([pscustomobject]@{ Url = 'http://ca01.example.test/ocsp/'; HttpStatus = $S; ElapsedMs = 9 }) -OcspUrls @('http://ca01.example.test/ocsp') }
        $f.Status | Should -Be 'Information'; $f.Message | Should -Match "HTTP $Code"
    }
    It 'a CA certificate with a signature algorithm nobody here knows is not counted as "no weak cryptography"' {
        $f = @(InModuleScope MspkiHealthCheck {
                $inv = [pscustomobject]@{ AdRead = $true; TemplatesRead = $true; Templates = @(); EnterpriseCAs = @(); CACertificates = @([pscustomobject]@{ CAName = 'Example-Sub-CA'; Thumbprint = 'AA'; Sources = @('AD:AIA')
                            Info = [pscustomobject]@{ Subject = 'CN=Example-Sub-CA'; Issuer = 'CN=Example-Root-CA'; NotAfter = '2040-01-01T00:00:00Z'; SignatureOid = '1.2.840.113549.1.1.125'; SignatureAlgorithm = '1.2.840.113549.1.1.125'; KeyAlgorithm = 'RSA'; KeySize = 4096; KeyText = 'RSA 4096'; SelfIssued = $false } }) }
                Test-MspkiWeakCryptography -Inventory $inv } | Where-Object { $_.Target -eq 'Weak-today cryptography' })
        $f.Count | Should -Be 1; $f[0].Status | Should -Be 'Information'; $f[0].Message | Should -Match 'not known'
    }
}
