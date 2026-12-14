# FIX-15 (owner decision D59; CHECK-3A C3-01 High and C3-02 Low): a CA's certificate generations are identified from the CA's own
# certificates and keys, never by subject name alone. A certificate that only copies a CA's subject is a lookalike leftover, never a
# generation. The OCSP request is built only from the CA's current certificate that is valid now and chains to a trusted root.
# The live shape (CHECK-3A F12-7, generic names): one test certificate with Example-Sub-CA2's exact subject, newer than the CA's own
# certificate, signed by an issuer nobody knows, was added to NTAuth. The run then called it "generation 2 of Example-Sub-CA2" and built
# its OCSP request from it, so a healthy responder answered "unauthorized" and the run reported a Confirmed Fail (exit 4).
# Red on the old behaviour (subject-only merge; newest same-name certificate as OCSP issuer), then green.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:Root = New-TestCertificate -Subject 'CN=Example-Root-CA2' -DaysBefore 400 -DaysValid 3650
    $script:Cur = New-TestCertificate -Subject 'CN=Example-Sub-CA2' -Signer $script:Root.Full -DaysBefore 60 -DaysValid 730 -WithAki
    $script:Stranger = New-TestCertificate -Subject 'CN=Example Test Leftover Issuer' -DaysBefore 10 -DaysValid 60
    # The lookalike: the CA's exact subject, its own key, newer than the CA's certificate, issued by an issuer the run does not know.
    $script:Look = New-TestCertificate -Subject 'CN=Example-Sub-CA2' -Signer $script:Stranger.Full -DaysBefore 2 -DaysValid 30 -WithAki
    $script:CaObj = [pscustomobject]@{ Name = 'Example-Sub-CA2'; CommonName = 'Example-Sub-CA2'; DnsHostName = 'sub-ca02.corp.example.test'; Config = 'sub-ca02.corp.example.test\Example-Sub-CA2'
        DistinguishedName = 'CN=Example-Sub-CA2,CN=Enrollment Services,CN=Public Key Services,CN=Services,CN=Configuration,DC=corp,DC=example,DC=test'
        Certificates = @($script:Cur.Public); CertificateErrors = @(); Templates = @('WebServer'); EnrollmentServers = @() }
    $script:Props = [pscustomobject]@{ CATypeName = 'EnterpriseSubordinate'; SigningCertCount = 1; Templates = @(); PropertyErrors = @()
        SigningCertificates = @([pscustomobject]@{ Index = 0; Certificate = $script:Cur.Public; StateName = 'Valid'; CAVersion = 'V0.0'; CrlStateName = 'Valid' }) }
    $script:BaseAd = @(
        [pscustomobject]@{ Certificate = $script:Cur.Public; Source = 'AD:AIA'; ObjectName = 'Example-Sub-CA2' }
        [pscustomobject]@{ Certificate = $script:Cur.Public; Source = 'AD:NTAuthCertificates'; ObjectName = 'NTAuthCertificates' }
        [pscustomobject]@{ Certificate = $script:Root.Public; Source = 'AD:CertificationAuthorities'; ObjectName = 'Example-Root-CA2' }
        [pscustomobject]@{ Certificate = $script:Root.Public; Source = 'AD:AIA'; ObjectName = 'Example-Root-CA2' }
    )
    $script:Merge = {
        param([bool]$CaRead, [object[]]$Extra = @(), $CaObject = $script:CaObj, $Properties = $script:Props)
        InModuleScope MspkiHealthCheck -Parameters @{ Ca = $CaObject; Ad = (@($script:BaseAd) + @($Extra)); P = $(if ($CaRead) { @{ 'Example-Sub-CA2' = $Properties } } else { @{} }) } {
            param($Ca, $Ad, $P)
            [void](Initialize-MspkiRun)
            @(Merge-MspkiCACertificate -EnterpriseCAs @($Ca) -CAProperties $P -AdEntries $Ad)
        }
    }
    $script:LookNt = [pscustomobject]@{ Certificate = $script:Look.Public; Source = 'AD:NTAuthCertificates'; ObjectName = 'NTAuthCertificates' }
    # The entries as the analyzers get them (inventory data plus the certificate object).
    $script:WithCert = {
        param([object[]]$Entries)
        $map = @{}; foreach ($c in @($script:Root.Public, $script:Cur.Public, $script:Look.Public, $script:Stranger.Public)) { $map[$c.Thumbprint] = $c }
        foreach ($e in $Entries) { $o = [ordered]@{}; foreach ($p in $e.PSObject.Properties) { $o[$p.Name] = $p.Value }; if (-not $o['Certificate']) { $o['Certificate'] = $map[$e.Thumbprint] }; [pscustomobject]$o }
    }
    # The generation objects Invoke-MspkiHierarchyAnalysis builds.
    $script:Gens = {
        param([object[]]$Entries)
        InModuleScope MspkiHealthCheck -Parameters @{ E = @(& $script:WithCert $Entries) } {
            param($E)
            $g = @(foreach ($e in $E) {
                    $c = $e.Certificate
                    [pscustomobject]@{ Thumbprint = $c.Thumbprint; Subject = $c.Subject; Issuer = $c.Issuer; NotBefore = $c.NotBefore.ToUniversalTime(); NotAfter = $c.NotAfter.ToUniversalTime()
                        KeyAlgorithm = $e.Info.KeyAlgorithm; KeySize = $e.Info.KeySize; KeyText = ''; SignatureAlgorithm = $c.SignatureAlgorithm.FriendlyName; SignatureOid = $c.SignatureAlgorithm.Value
                        SelfIssued = [bool]$e.Info.SelfIssued; Lifecycle = $e.Lifecycle; LifecycleConfidence = $e.LifecycleConfidence; LifecycleBasis = $e.LifecycleBasis
                        CAVersion = [string]$e.Info.CAVersion; CertIndex = $e.Info.CertIndex; CAName = $e.CAName
                        Ski = (ConvertTo-MspkiKeyIdHex (Get-MspkiCertificateSubjectKeyId -Certificate $c)); Aki = (ConvertTo-MspkiKeyIdHex (Get-MspkiCertificateAuthorityKeyId -Certificate $c)); Certificate = $c
                        InAIA = [bool]$e.InAIA; InNTAuth = [bool]$e.InNTAuth; Parents = @(); Role = [string]$e.Role; Leftover = [bool]$e.Leftover
                        Lookalike = [bool]$e.Lookalike; LookalikeOf = [string]$e.LookalikeOf; InCertificationAuthorities = [bool]$e.InCertificationAuthorities }
                })
            foreach ($x in $g) { if (-not $x.SelfIssued) { $x.Parents = @($g | Where-Object { $_.Thumbprint -ne $x.Thumbprint -and $x.Aki -and $_.Ski -eq $x.Aki }) } }
            $g
        }
    }
    $script:LookTp = $script:Look.Public.Thumbprint
    $script:Known = @{ ($script:Cur.Public.Thumbprint) = $script:Cur.Public; ($script:Look.Public.Thumbprint) = $script:Look.Public; ($script:Root.Public.Thumbprint) = $script:Root.Public }
    $script:RootTrusted = [scriptblock]::Create(('param($tp) $tp -eq ''{0}''' -f $script:Root.Public.Thumbprint))
}

Describe 'C3-02 (D59): a certificate that only copies a CA''s subject is a lookalike, never a generation' {
    It 'with the CA read: not tied to the CA, marked a lookalike of it, and a confirmed leftover' {
        $e = @((& $script:Merge $true @($script:LookNt)) | Where-Object { $_.Thumbprint -eq $script:LookTp })[0]
        $e.CAName | Should -BeNullOrEmpty
        $e.Lookalike | Should -BeTrue
        $e.LookalikeOf | Should -Be 'Example-Sub-CA2'
        $e.Leftover | Should -BeTrue
        $e.Lifecycle | Should -Not -Be 'Current'
        $e.LifecycleConfidence | Should -Be 'Confirmed'
        $e.LifecycleBasis | Should -Match 'not among the CA''s own signing certificates'
    }
    It 'with the CA not read: still a lookalike (no key of the CA), but never said to be missing from the CA''s own list' {
        $e = @((& $script:Merge $false @($script:LookNt)) | Where-Object { $_.Thumbprint -eq $script:LookTp })[0]
        $e.CAName | Should -BeNullOrEmpty
        $e.Lookalike | Should -BeTrue
        $e.Leftover | Should -BeFalse
        $e.Lifecycle | Should -Not -Be 'Current'
        $e.LifecycleBasis | Should -Not -Match 'not among the CA''s own signing certificates'
        $e.LifecycleBasis | Should -Match 'without any of its keys'
    }
    It 'keeps the CA''s own certificate as its current generation' {
        $e = @((& $script:Merge $true @($script:LookNt)) | Where-Object { $_.Thumbprint -eq $script:Cur.Public.Thumbprint })[0]
        $e.CAName | Should -Be 'Example-Sub-CA2'
        $e.Lifecycle | Should -Be 'Current'
        $e.Lookalike | Should -BeFalse
    }
    It 'ties a renewal with the same key (found only in NTAuth) to the CA by its key' {
        $renew = New-TestCertificate -Subject 'CN=Example-Sub-CA2' -Signer $script:Root.Full -Key $script:Cur.Key -DaysBefore 20 -DaysValid 700
        $e = @((& $script:Merge $false @([pscustomobject]@{ Certificate = $renew.Public; Source = 'AD:NTAuthCertificates'; ObjectName = 'NTAuthCertificates' })) | Where-Object { $_.Thumbprint -eq $renew.Public.Thumbprint })[0]
        $e.CAName | Should -Be 'Example-Sub-CA2'
        $e.Lookalike | Should -BeFalse
        $e.AssociationBasis | Should -Match 'same public key'
    }
    It 'ties an older generation with another key that the current certificate names as its previous CA certificate' {
        $old = New-TestCertificate -Subject 'CN=Example-Sub-CA2' -Signer $script:Root.Full -DaysBefore 300 -DaysValid 700
        $cur2 = New-TestCertificate -Subject 'CN=Example-Sub-CA2' -Signer $script:Root.Full -DaysBefore 50 -DaysValid 700 -PreviousHashHex $old.Public.Thumbprint
        $ca2 = $script:CaObj | Select-Object *; $ca2.Certificates = @($cur2.Public)
        $ad = @([pscustomobject]@{ Certificate = $old.Public; Source = 'AD:NTAuthCertificates'; ObjectName = 'NTAuthCertificates' })
        $all = InModuleScope MspkiHealthCheck -Parameters @{ Ca = $ca2; Ad = $ad } { param($Ca, $Ad) [void](Initialize-MspkiRun); @(Merge-MspkiCACertificate -EnterpriseCAs @($Ca) -CAProperties @{} -AdEntries $Ad) }
        $e = @($all | Where-Object { $_.Thumbprint -eq $old.Public.Thumbprint })[0]
        $e.CAName | Should -Be 'Example-Sub-CA2'
        $e.Lookalike | Should -BeFalse
        $e.AssociationBasis | Should -Match 'previous CA certificate'
        $e.Lifecycle | Should -Be 'Historical'
    }
    It 'the hierarchy check reports no "generation" for the lookalike, and one lookalike finding with its own topic instead' {
        $gens = & $script:Gens (& $script:Merge $true @($script:LookNt))
        $out = InModuleScope MspkiHealthCheck -Parameters @{ G = $gens } { param($G)
            Reset-MspkiEntityGraph
            $f = @(Test-MspkiCaGeneration -Generations $G) + @(Test-MspkiCaLookalike -Generations $G)
            [void](Add-MspkiFindingDiagnosis -Findings $f)
            $f }
        $gen = @($out | Where-Object { $_.Message -match 'CA certificate generation' -and $_.Target -match $script:LookTp })
        $gen.Count | Should -Be 0
        @($out | Where-Object { $_.Message -match 'generation 2 of Example-Sub-CA2' }).Count | Should -Be 0
        $l = @($out | Where-Object { $_.Target -match $script:LookTp })
        $l.Count | Should -Be 1
        $l[0].Status | Should -Be 'Warning'
        $l[0].Message | Should -Match 'lookalike leftover, not a generation'
        $l[0].Message | Should -Match 'Example-Sub-CA2'
        $l[0].Diagnosis.Topic | Should -Be 'CA_CERT_LOOKALIKE'
        @($l[0].Diagnosis.Causes).Count | Should -BeGreaterThan 0
    }
    It 'the NTAuth finding still names it a leftover with the retirement proof, so RP-04 stays offered for it' {
        $gens = & $script:Gens (& $script:Merge $true @($script:LookNt))
        $f = @(InModuleScope MspkiHealthCheck -Parameters @{ G = $gens } { param($G) Reset-MspkiEntityGraph; @(Test-MspkiNtAuthAiaMatch -CACertificates $G | Where-Object { $_.Status -eq 'Warning' }) })
        $f.Count | Should -Be 1
        $f[0].Message | Should -Match 'the CA itself does not list'
        @($f[0].ConfirmedCauses | ForEach-Object { $_.Cause }) | Should -Contain 'ca-installation-retired'
    }
    # REL-2D (CHECK-3B C3B-16): a certificate with only the CA's common name (another suffix: an earlier installation, another forest).
    It 'the NTAuth check never calls a foreign certificate with only the CA''s common name a certificate of that CA' -TestCases @(@{ Read = $true }, @{ Read = $false }) {
        param($Read)
        $cur = New-TestCertificate -Subject 'CN=Example-Sub-CA2, DC=corp, DC=example, DC=test' -Signer $script:Root.Full -DaysBefore 60 -DaysValid 730 -WithAki
        $ca = $script:CaObj | Select-Object *; $ca.Certificates = @($cur.Public)
        $pr = $script:Props | Select-Object *; $pr.SigningCertificates = @([pscustomobject]@{ Index = 0; Certificate = $cur.Public; StateName = 'Valid'; CAVersion = 'V0.0'; CrlStateName = 'Valid' })
        $ad = @($script:LookNt, [pscustomobject]@{ Certificate = $cur.Public; Source = 'AD:AIA'; ObjectName = 'Example-Sub-CA2' }, [pscustomobject]@{ Certificate = $cur.Public; Source = 'AD:NTAuthCertificates'; ObjectName = 'NTAuthCertificates' })
        $entries = @(& $script:Merge $Read $ad $ca $pr)
        foreach ($e in $entries) { if ($e.Thumbprint -eq $cur.Public.Thumbprint) { $e | Add-Member -NotePropertyName Certificate -NotePropertyValue $cur.Public -Force } }
        $gens = & $script:Gens $entries
        $out = @(InModuleScope MspkiHealthCheck -Parameters @{ G = $gens } { param($G) Reset-MspkiEntityGraph; $f = @(Test-MspkiNtAuthAiaMatch -CACertificates $G | Where-Object { $_.Status -eq 'Warning' }); [void](Add-MspkiFindingDiagnosis -Findings $f); $f })
        $l = @($out | Where-Object { $_.Target -match $script:LookTp })
        $l.Count | Should -Be 1
        $l[0].Message | Should -Not -Match '(current certificate|generation) of Example-Sub-CA2'
        $l[0].Message | Should -Match 'only the common name of Example-Sub-CA2'
        $l[0].StatusCode | Should -Be 'CONFIG_MISMATCH'; $l[0].Severity | Should -Be 'Medium'
        ($l[0].Remediation + ' ' + (@($l[0].Diagnosis.Causes | ForEach-Object { $_.Fix }) -join ' ')) | Should -Not -Match 'dspublish|[Pp]ublish (it|the current)' -Because 'publishing a stranger''s certificate in AIA would make it worse'
        $l[0].Diagnosis.Topic | Should -Be 'CA_CERT_LOOKALIKE'
        @($l[0].ConfirmedCauses | Where-Object { $null -ne $_ }).Count | Should -Be 0 -Because 'no removal script is offered for it'
    }
    It 'no per-certificate finding calls the lookalike a (historical) CA certificate of the CA' {
        $entries = @(& $script:WithCert (& $script:Merge $true @($script:LookNt)))
        $out = InModuleScope MspkiHealthCheck -Parameters @{ E = $entries } { param($E)
            @(Test-MspkiCACertificateHealth -Entries $E -TrustTest { param($tp) $true }) + @($E | ForEach-Object { New-MspkiCACertificateFinding -Entry $_ }) }
        $mine = @($out | Where-Object { ($_.Target + ' ' + $_.RelatedCA) -match $script:LookTp -or $_.Message -match 'Lookalike' })
        @($mine | Where-Object { $_.Message -match 'Historical CA certificate|CA certificate .*of .*Example-Sub-CA2' }).Count | Should -Be 0
        @($mine | Where-Object { $_.Message -match '^Lookalike certificate with the subject of Example-Sub-CA2 \(not a certificate of that CA' }).Count | Should -Be 1
        # The CA's own certificate is still graded.
        @($out | Where-Object { $_.Message -match 'Chain of Example-Sub-CA2 is complete' }).Count | Should -Be 1
    }
    It 'the report map labels it a lookalike, never "replaced"' {
        $f = Join-Path $PSScriptRoot '..\src\Reporters\ReportModel.ps1'
        $t = [IO.File]::ReadAllText((Resolve-Path $f))
        $t | Should -Match "Lookalike certificate ' \+ \[string\]\[char\]0x00B7 \+ ' not a certificate of"
    }
    It 'the Enterprise CA finding counts one CA certificate and names the lookalike apart' {
        $entries = & $script:Merge $true @($script:LookNt)
        $f = InModuleScope MspkiHealthCheck -Parameters @{ Ca = $script:CaObj; P = $script:Props; E = $entries } { param($Ca, $P, $E) New-MspkiEnterpriseCAFinding -CA $Ca -Properties $P -Certificates $E }
        $f.Message | Should -Match '1 CA certificate\(s\)'
        (@($f.Evidence) -join "`n") | Should -Match $script:LookTp
    }
}

Describe 'C3-01 (D59): the OCSP request names the CA''s current certificate that is valid now and chains to a trusted root' {
    BeforeAll {
        $script:Lead = [pscustomobject]@{ RelatedCAs = @('Example-Sub-CA2'); Trust = 'Authoritative' }
        $script:Pick = {
            param([object[]]$Entries, [scriptblock]$Trust)
            InModuleScope MspkiHealthCheck -Parameters @{ E = @(& $script:WithCert $Entries); T = $Trust; L = $script:Lead; K = $script:Known } { param($E, $T, $L, $K)
                [void](Initialize-MspkiRun)
                $script:MspkiOcspIssuerSet = Get-MspkiOcspIssuerSet -Entries $E -TrustTest $T
                [pscustomobject]@{ Issuer = (Get-MspkiOcspIssuerCertificate -Lead $L -KnownCertificate $K); List = @(Get-MspkiOcspIssuerCertificateList -Lead $L -KnownCertificate $K)
                    Reason = (Get-MspkiOcspNotSentReason -Lead $L -KnownCertificate $K) }
            }
        }
    }
    It 'uses the CA''s current certificate, not a newer lookalike with the same name in NTAuth' {
        $r = & $script:Pick (& $script:Merge $true @($script:LookNt)) $script:RootTrusted
        $r.Issuer.Thumbprint | Should -Be $script:Cur.Public.Thumbprint
        @($r.List).Count | Should -Be 1
        @($r.List)[0].Thumbprint | Should -Be $script:Cur.Public.Thumbprint
    }
    It 'also with the CA not read (current from its Enrollment Services object)' {
        $r = & $script:Pick (& $script:Merge $false @($script:LookNt)) $script:RootTrusted
        $r.Issuer.Thumbprint | Should -Be $script:Cur.Public.Thumbprint
    }
    It 'sends no request when the current certificate chains to a root this computer does not trust, and says why' {
        $r = & $script:Pick (& $script:Merge $true @($script:LookNt)) { param($tp) $false }
        $r.Issuer | Should -BeNullOrEmpty
        $r.Reason | Should -Match 'does not trust'
    }
    It 'sends no request when the current certificate is not valid now' {
        $exp = New-TestCertificate -Subject 'CN=Example-Sub-CA2' -Signer $script:Root.Full -DaysBefore 300 -DaysValid -5
        $ca = $script:CaObj | Select-Object *; $ca.Certificates = @($exp.Public)
        $p = $script:Props | Select-Object *; $p.SigningCertificates = @([pscustomobject]@{ Index = 0; Certificate = $exp.Public; StateName = 'Expired'; CAVersion = 'V0.0'; CrlStateName = 'Valid' })
        $entries = & $script:Merge $true @($script:LookNt) $ca $p
        $entries = @($entries | ForEach-Object { $o = [ordered]@{}; foreach ($q in $_.PSObject.Properties) { $o[$q.Name] = $q.Value }; if ($_.Thumbprint -eq $exp.Public.Thumbprint) { $o['Certificate'] = $exp.Public }; [pscustomobject]$o })
        $r = & $script:Pick $entries $script:RootTrusted
        $r.Issuer | Should -BeNullOrEmpty
        $r.Reason | Should -Match 'not valid now'
    }
    It 'never uses a lookalike, even when it is the only certificate with the name' {
        $only = @(& $script:Merge $true @($script:LookNt) | Where-Object { $_.Thumbprint -ne $script:Cur.Public.Thumbprint })
        $r = & $script:Pick $only $script:RootTrusted
        $r.Issuer | Should -BeNullOrEmpty
    }
    It 'with no issuer set for the run (not built), no request is built from the certificates the run merely knows' {
        $r = InModuleScope MspkiHealthCheck -Parameters @{ L = $script:Lead; K = $script:Known } { param($L, $K) [void](Initialize-MspkiRun); Get-MspkiOcspIssuerCertificate -Lead $L -KnownCertificate $K }
        $r | Should -BeNullOrEmpty
    }
}

Describe 'C3-01 live shape: a healthy responder stays healthy when a newer lookalike is in NTAuth' {
    BeforeAll {
        $script:routes = [hashtable]::Synchronized(@{})
        $script:server = Start-TestHttpServer -Routes $script:routes
        # A good BasicOCSPResponse for a request about the CA's own certificate, signed with the CA's key; the responder knows no other CA.
        $req = InModuleScope MspkiHealthCheck -Parameters @{ I = $script:Cur.Public } { param($I) New-MspkiOcspRequest -IssuerCertificate $I -SerialHex '01' }
        $rd = InModuleScope MspkiHealthCheck -Parameters @{ Q = $req; N = ((Get-Date).ToUniversalTime().AddDays(7).ToString('yyyyMMddHHmmss') + 'Z'); P = ((Get-Date).ToUniversalTime().ToString('yyyyMMddHHmmss') + 'Z') } { param($Q, $N, $P)
            $t = { param([int]$tag, [byte[]]$c) New-MspkiDerTlv -Tag $tag -Content $c }
            $time = { param([string]$s) New-MspkiDerTlv -Tag 0x18 -Content ([Text.Encoding]::ASCII.GetBytes($s)) }
            $hex = { param([string]$h) [byte[]]@(for ($i = 0; $i -lt $h.Length; $i += 2) { [Convert]::ToByte($h.Substring($i, 2), 16) }) }
            $alg = [byte[]](0x30, 0x09, 0x06, 0x05, 0x2B, 0x0E, 0x03, 0x02, 0x1A, 0x05, 0x00)
            $certId = & $t 0x30 (Join-MspkiBytes @($alg, (& $t 0x04 (& $hex $Q.NameHashHex)), (& $t 0x04 (& $hex $Q.KeyHashHex)), (& $t 0x02 ([byte[]](0x01)))))
            $single = & $t 0x30 (Join-MspkiBytes @($certId, ([byte[]](0x80, 0x00)), (& $time $P), (& $t 0xA0 (& $time $N))))
            , (& $t 0x30 (Join-MspkiBytes @((& $t 0xA1 ([byte[]](0x30, 0x00))), (& $time $P), (& $t 0x30 $single))))
        }
        $basic = New-TestOcspBasicResponse -ResponseData ([byte[]]$rd) -Signer $script:Cur.Full
        $oid = [byte[]](0x06, 0x09, 0x2B, 0x06, 0x01, 0x05, 0x05, 0x07, 0x30, 0x01, 0x01)
        $good = New-TestDer -Tag 0x30 -Content (Join-TestBytes @(([byte[]](0x0A, 0x01, 0x00)), (New-TestDer -Tag 0xA0 -Content (New-TestDer -Tag 0x30 -Content (Join-TestBytes @($oid, (New-TestDer -Tag 0x04 -Content $basic)))))))
        $path = InModuleScope MspkiHealthCheck -Parameters @{ Q = $req } { param($Q) ([Uri](Get-MspkiOcspGetUrl -ResponderUrl 'http://x/ocsp' -RequestBytes $Q.Bytes)).PathAndQuery }
        $script:routes[$path] = @{ Status = 200; Body = $good; Headers = @{ 'Content-Type' = 'application/ocsp-response' } }
        # Any other request (the lookalike's key) gets "unauthorized", as the live responder answered.
        $lookReq = InModuleScope MspkiHealthCheck -Parameters @{ I = $script:Look.Public } { param($I) New-MspkiOcspRequest -IssuerCertificate $I -SerialHex '01' }
        $lookPath = InModuleScope MspkiHealthCheck -Parameters @{ Q = $lookReq } { param($Q) ([Uri](Get-MspkiOcspGetUrl -ResponderUrl 'http://x/ocsp' -RequestBytes $Q.Bytes)).PathAndQuery }
        $script:routes[$lookPath] = @{ Status = 200; Body = ([byte[]](0x30, 0x03, 0x0A, 0x01, 0x06)); Headers = @{ 'Content-Type' = 'application/ocsp-response' } }
    }
    AfterAll { Stop-TestHttpServer -Server $script:server }
    It 'is Pass (the request names the CA''s own key), not a Confirmed "unauthorized" Fail' {
        $entries = @(& $script:WithCert (& $script:Merge $true @($script:LookNt)))
        $f = InModuleScope MspkiHealthCheck -Parameters @{ U = ($script:server.Base + '/ocsp'); E = $entries; T = $script:RootTrusted; K = $script:Known } { param($U, $E, $T, $K)
            [void](Initialize-MspkiRun); Reset-MspkiLeadRegistry; Reset-MspkiProbeCache; Set-MspkiWebProbeOption; $script:MspkiOcspTestSerial = '01'
            $script:MspkiOcspIssuerSet = Get-MspkiOcspIssuerSet -Entries $E -TrustTest $T
            $lead = Add-MspkiLead -Url $U -Kind OCSP -Source 'CA:Example-Sub-CA2:CertAiaOcspUrls' -Origin 'test' -RelatedCA 'Example-Sub-CA2' -Trust 'Authoritative'
            $r = @((Test-MspkiLeadEndpoint -Lead $lead -Url $lead.Url -KnownCertificate $K).Findings | Where-Object { $_.StatusCode -ne 'STALE_DATA' })
            $script:MspkiOcspTestSerial = $null
            $r }
        @($f).Count | Should -Be 1
        $f[0].Status | Should -Be 'Pass'
        (@($f[0].Evidence) -join "`n") | Should -Match ([regex]::Escape($script:Cur.Public.Thumbprint))
        (@($f[0].Evidence) -join "`n") | Should -Match 'OCSP request issuer: the current certificate of Example-Sub-CA2'
        (@($f[0].Evidence) -join "`n") | Should -Not -Match ([regex]::Escape($script:LookTp))
    }
}
