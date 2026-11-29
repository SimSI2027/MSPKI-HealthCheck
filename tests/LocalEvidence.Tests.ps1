# Tests for local evidence (WP4 / D3): Lifecycle events, how a certificate got here, trust-store coverage, the enrollment policy helpers
# and the analysis with every local read mocked (no real store, log or registry is touched). example.test names only.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:root = New-TestCertificate -Subject 'CN=Example Root CA, DC=example, DC=test'
    $script:issuing = New-TestCertificate -Subject 'CN=Example Issuing CA, DC=example, DC=test' -Signer $script:root.Full -WithAki
    $oid = [System.Security.Cryptography.CryptoConfig]::EncodeOID('1.3.6.1.4.1.311.21.8.1.7')
    $ext = New-Object System.Security.Cryptography.X509Certificates.X509Extension('1.3.6.1.4.1.311.21.7', (New-TestDer 0x30 (Join-TestBytes @($oid, (ConvertTo-TestDerInteger 100), (ConvertTo-TestDerInteger 2)))), $false)
    $script:leaf = New-TestCertificate -Subject 'CN=pc01.corp.example.test' -Signer $script:issuing.Full -IsCA $false -WithAki -Eku @('1.3.6.1.5.5.7.3.1') -Extensions @($ext)
    $script:foreign = New-TestCertificate -Subject 'CN=Other Device' -IsCA $false
    $script:lcXml = @'
<Event xmlns="http://schemas.microsoft.com/win/2004/08/events/event"><System><Provider Name="Microsoft-Windows-CertificateServicesClient-Lifecycle-System"/><EventID>1006</EventID><TimeCreated SystemTime="2026-11-05T13:25:56.000Z"/></System>
<UserData><CertNotificationData ProcessName="svchost.exe" AccountName="CORP\PC01$" Context="Machine"><Action>Enroll</Action><CertificateDetails Thumbprint="XTPX"><Template Name="ExampleRdp" OID="1.3.6.1.4.1.311.21.8.1.7"/><SubjectNames><SubjectName>CN=pc01.corp.example.test</SubjectName></SubjectNames><NotValidAfter>2027-02-03T13:15:56Z</NotValidAfter></CertificateDetails></CertNotificationData></UserData></Event>
'@
}

Describe 'Lifecycle events and certificate origin' {
    It 'reads a Lifecycle event: action, process, account, template and thumbprint' {
        $x = $script:lcXml -replace 'XTPX', 'ab cd ef'
        $e = InModuleScope MspkiHealthCheck -Parameters @{ X = $x } { param($X) ConvertFrom-MspkiLifecycleEventXml -Xml $X -Log 'Lifecycle-System' }
        $e.EventId | Should -Be 1006
        $e.Action | Should -Be 'Enroll'
        $e.Process | Should -Be 'svchost.exe'
        $e.Context | Should -Be 'Machine'
        $e.TemplateName | Should -Be 'ExampleRdp'
        $e.TemplateOid | Should -Be '1.3.6.1.4.1.311.21.8.1.7'
        $e.Thumbprint | Should -Be 'ABCDEF'
        $e.Time | Should -Be '2026-11-05T13:25:56Z'
    }

    It 'names the action from the event id when the event has no <Action>' {
        $x = ($script:lcXml -replace '<Action>Enroll</Action>', '') -replace '<EventID>1006</EventID>', '<EventID>1004</EventID>'
        (InModuleScope MspkiHealthCheck -Parameters @{ X = $x } { param($X) ConvertFrom-MspkiLifecycleEventXml -Xml $X }).Action | Should -Be 'Deleted'
    }

    It 'tells a policy enrollment, autoenrollment, a background enrollment and a manual request apart' {
        InModuleScope MspkiHealthCheck {
            $i = [pscustomobject]@{ TemplateName = ''; TemplateDisplay = 'ExampleRdp'; Issuer = 'CN=Example Issuing CA' }
            $bg = [pscustomobject]@{ Action = 'Enroll'; Process = 'svchost.exe'; Account = 'CORP\PC01$'; Context = 'Machine'; Time = '2026-11-05T13:25:56Z' }
            $o = Get-MspkiCertificateOrigin -Info $i -Events @($bg) -RdpTemplate 'ExampleRdp'
            $o.How | Should -Match 'Remote Desktop certificate policy'
            $o.Confidence | Should -Be 'Confirmed'
            (Get-MspkiCertificateOrigin -Info $i -Events @($bg) -AutoEnrollmentEnabled $true).How | Should -Match 'autoenrollment \(the policy is enabled'
            $g = Get-MspkiCertificateOrigin -Info $i -Events @($bg)
            $g.Confidence | Should -Be 'Inferred'
            $man = [pscustomobject]@{ Action = 'Enroll'; Process = 'mmc.exe'; Account = 'CORP\admin'; Context = 'Machine'; Time = '2026-07-23T20:00:08Z' }
            (Get-MspkiCertificateOrigin -Info $i -Events @($man)).How | Should -Match 'manual request'
            $none = Get-MspkiCertificateOrigin -Info $i -Events @()
            $none.Confidence | Should -Be 'Inferred'
            $none.How | Should -Match 'no Lifecycle event'
        }
    }
}

Describe 'Trust store coverage and policy helpers' {
    It 'passes when every published certificate is present, and warns with the missing ones otherwise' {
        InModuleScope MspkiHealthCheck {
            $exp = @([pscustomobject]@{ Thumbprint = 'AA'; Subject = 'CN=Example Root CA' }, [pscustomobject]@{ Thumbprint = 'BB'; Subject = 'CN=Example Issuing CA' })
            $ok = Test-MspkiTrustStoreCoverage -Container 'NTAuthCertificates' -Store 'Cert:\LocalMachine\NTAuth' -Expected $exp -Present @('AA', 'BB') -Enterprise @('AA')
            $ok.Status | Should -Be 'Pass'
            ($ok.Evidence -join "`n") | Should -Match 'Enterprise store, copied from AD'
            $bad = Test-MspkiTrustStoreCoverage -Container 'NTAuthCertificates' -Store 'Cert:\LocalMachine\NTAuth' -Expected $exp -Present @('AA')
            $bad.Status | Should -Be 'Warning'
            $bad.Message | Should -Match '1 of 2'
            $bad.Message | Should -Match 'Example Issuing CA'
            $bad.Remediation | Should -Match 'Nothing is changed by this tool'
        }
    }

    It 'converts the template cache time and explains the autoenrollment policy value' {
        InModuleScope MspkiHealthCheck {
            $ft = [BitConverter]::GetBytes(([DateTime]'2026-11-05T13:25:55Z').ToUniversalTime().ToFileTimeUtc())
            ConvertFrom-MspkiFileTimeBytes $ft | Should -Be '2026-11-05T13:25:55Z'
            ConvertFrom-MspkiFileTimeBytes ([byte[]](1, 2, 3)) | Should -Be ''
            Get-MspkiAutoEnrollmentPolicyText -Value $null | Should -Match 'not configured'
            Get-MspkiAutoEnrollmentPolicyText -Value 7 | Should -Match 'enabled: enroll and renew, update certificates that use templates, remove revoked'
            Get-MspkiAutoEnrollmentPolicyText -Value 0x8000 | Should -Match 'disabled'
        }
    }

    It 'reads the template and issuer key of a local certificate' {
        $i = InModuleScope MspkiHealthCheck -Parameters @{ C = $script:leaf.Public } { param($C) ConvertTo-MspkiLocalCertificateInfo -Certificate $C -Store 'Cert:\LocalMachine\My' }
        $i.TemplateOid | Should -Be '1.3.6.1.4.1.311.21.8.1.7'
        $i.TemplateMajorVersion | Should -Be 100
        $i.Aki | Should -Not -BeNullOrEmpty
        $i.IsCA | Should -BeFalse
        $i.Eku | Should -Be @('1.3.6.1.5.5.7.3.1')
    }
}

Describe 'Local evidence analysis' {
    BeforeAll {
        $script:runIt = {
            param([switch]$MissNtAuth, [switch]$DenyLog, [switch]$Expiring, [switch]$EnrollError, [switch]$Offline)
            $p = @{ Leaf = $script:leaf.Public; Foreign = $script:foreign.Public; Root = $script:root.Public; Issuing = $script:issuing.Public; Miss = [bool]$MissNtAuth; Deny = [bool]$DenyLog; Exp = [bool]$Expiring; Err = [bool]$EnrollError; Off = [bool]$Offline; Xml = $script:lcXml }
            InModuleScope MspkiHealthCheck -Parameters $p {
                param($Leaf, $Foreign, $Root, $Issuing, $Miss, $Deny, $Exp, $Err, $Off, $Xml)
                Reset-MspkiEntityGraph
                foreach ($c in @($Root, $Issuing)) { [void](Add-MspkiEntity -Type 'CACertificate' -Key $c.Thumbprint -Name $c.Subject -Properties @{ SubjectKeyId = (Get-MspkiCertificateSubjectKeyId -Certificate $c) }) }
                [void](Add-MspkiEntity -Type 'Template' -Key 'ExampleRdp' -Name 'ExampleRdp')
                $inv = [pscustomobject]@{ Templates = @([pscustomobject]@{ Name = 'ExampleRdp'; Oid = '1.3.6.1.4.1.311.21.8.1.7' })
                    CACertificates = @([pscustomobject]@{ Thumbprint = $Root.Thumbprint; CAName = 'Example Root CA'; InCertificationAuthorities = $true; InAIA = $true; InNTAuth = $true; Info = [pscustomobject]@{ Subject = $Root.Subject; SelfIssued = $true; NotAfter = '2099-01-01T00:00:00Z' } }
                        [pscustomobject]@{ Thumbprint = $Issuing.Thumbprint; CAName = 'Example Issuing CA'; InCertificationAuthorities = $false; InAIA = $true; InNTAuth = $true; Info = [pscustomobject]@{ Subject = $Issuing.Subject; SelfIssued = $false; NotAfter = '2099-01-01T00:00:00Z' } }) }
                # Off the domain network: no domain controller answered, so discovery found no CA and no template.
                if ($Off) { Reset-MspkiEntityGraph; $inv = [pscustomobject]@{ AdRead = $false; Templates = @(); CACertificates = @() } }
                Mock Read-MspkiLocalStore {
                    $certs = switch ($Name) { 'My' { if ($Location -eq 'LocalMachine') { @($Leaf, $Foreign) } else { @() } } 'Root' { @($Root) } 'CA' { @($Issuing) } 'NTAuth' { if ($Miss) { @($Root) } else { @($Root, $Issuing) } } }
                    [pscustomobject]@{ Store = ('Cert:\{0}\{1}' -f $Location, $Name); Certificates = @($certs); Error = $null }
                }
                Mock Get-MspkiEnterpriseStoreThumbprint { [pscustomobject]@{ Store = $Name; Thumbprints = @(); Exists = $true; Error = $null } }
                Mock Get-MspkiLifecycleEvent {
                    if ($Deny) { return [pscustomobject]@{ Events = @(); Logs = @([pscustomobject]@{ Name = 'Lifecycle-System'; Read = $false; Count = 0; Error = (New-MspkiErrorInfo -Class 'PermissionDenied' -Message 'Attempted to perform an unauthorized operation.') }) } }
                    $e = ConvertFrom-MspkiLifecycleEventXml -Xml ($Xml -replace 'XTPX', $Leaf.Thumbprint) -Log 'Lifecycle-System'
                    [pscustomobject]@{ Events = @($e); Logs = @([pscustomobject]@{ Name = 'Lifecycle-System'; Read = $true; Count = 1; Error = $null }) }
                }
                Mock Get-MspkiEnrollmentEvent {
                    $ev = @()
                    if ($Exp) { $ev = @([pscustomobject]@{ Time = '2026-11-01T00:00:00Z'; EventId = 64; Provider = 'Microsoft-Windows-CertificateServicesClient-AutoEnrollment'; Level = 'Warning'; Data = @{ Context = 'local system'; ObjId = ($Leaf.Thumbprint.ToLowerInvariant() -replace '(..)', '$1 ').Trim() }; Message = 'about to expire' }) }
                    if ($Err) { $ev = @([pscustomobject]@{ Time = '2026-11-02T00:00:00Z'; EventId = 13; Provider = 'Microsoft-Windows-CertificateServicesClient-CertEnroll'; Level = 'Error'; Data = @{ Context = 'local system' }; Message = 'Certificate enrollment failed' }) }
                    [pscustomobject]@{ Events = $ev; Read = $true; Error = $null }
                }
                Mock Get-MspkiEnrollmentPolicyState { [pscustomobject]@{ TemplateCache = @([pscustomobject]@{ Scope = 'Computer'; Path = 'HKLM\x'; Timestamp = '2026-11-05T13:25:55Z'; Templates = @('ExampleRdp'); Exists = $true; Error = $null }); AutoEnrollment = @(); RdpTemplate = [pscustomobject]@{ Path = 'HKLM\y'; Template = 'ExampleRdp'; Error = $null } } }
                $f = Invoke-MspkiLocalEvidenceAnalysis -Inventory $inv
                [pscustomobject]@{ Findings = @($f); Entities = @(Get-MspkiEntityList -Type 'LocalCertificate'); Relations = @(Get-MspkiRelation); Observations = @(Get-MspkiObservation) }
            }
        }
    }

    It 'explains a certificate from this PKI, links it to its issuer and template, and ignores a foreign one' {
        $r = & $script:runIt
        @($r.Entities).Count | Should -Be 1
        $id = $r.Entities[0].Id
        $r.Entities[0].Properties['Origin'] | Should -Match 'Remote Desktop certificate policy'
        @($r.Relations | Where-Object { $_.From -eq $id -and $_.Type -eq 'issuedBy' }).Count | Should -Be 1
        @($r.Relations | Where-Object { $_.From -eq $id -and $_.Type -eq 'references' -and $_.To -eq 'template:examplerdp' }).Count | Should -Be 1
        @($r.Observations | Where-Object { $_.EntityId -eq $id -and $_.Source -eq 'EventLog' }).Count | Should -Be 1
        @($r.Observations | Where-Object { $_.EntityId -eq 'template:examplerdp' -and $_.Source -eq 'LocalPolicy' }).Count | Should -BeGreaterOrEqual 1
        $how = @($r.Findings | Where-Object { $_.Message -like 'How *' })
        $how.Count | Should -Be 1
        $how[0].Confidence | Should -Be 'Confirmed'
        @($r.Findings | Where-Object { $_.Status -eq 'Warning' }).Count | Should -Be 0
        @($r.Findings | Where-Object { $_.Status -eq 'Pass' }).Count | Should -Be 3
    }

    It 'without Active Directory, still reports the Enterprise certificate with its chain from the local stores, and says how to see more' {
        $r = & $script:runIt -Offline
        @($r.Findings | Where-Object { $_.Message -like 'How *' }).Count | Should -Be 0
        $c = @($r.Findings | Where-Object { $_.Target -like ('*' + $script:leaf.Public.Thumbprint + '*') })
        $c.Count | Should -Be 1
        $c[0].Confidence | Should -Be 'Confirmed'
        ($c[0].Evidence -join "`n") | Should -Match 'Chain built from this computer''s stores: Example Issuing CA \(Cert:\\LocalMachine\\CA\) > Example Root CA \(Cert:\\LocalMachine\\Root\), a trusted root; every signature verified'
        ($c[0].Evidence -join "`n") | Should -Match 'Template: ExampleRdp \(1\.3\.6\.1\.4\.1\.311\.21\.8\.1\.7; the name from the Lifecycle event'
        @($r.Findings | Where-Object { $_.Target -like ('*' + $script:foreign.Public.Thumbprint + '*') }).Count | Should -Be 0 -Because 'a certificate without a template extension is not from an Enterprise CA'
        $s = @($r.Findings | Where-Object { $_.Target -eq 'This computer, without Active Directory' })
        $s.Count | Should -Be 1
        $s[0].Message | Should -Match '^Only this computer was checked: Active Directory could not be read\. Locally: 1 certificate'
        $s[0].Message | Should -Match 'Connect to the domain network \(or VPN\) and run again'
        @($r.Entities).Count | Should -Be 1
        @($r.Relations | Where-Object { $_.Type -eq 'issuedBy' -and $_.Confidence -eq 'Confirmed' }).Count | Should -Be 2
    }

    It 'with Active Directory read, adds nothing of the local-only report' {
        $r = & $script:runIt
        @($r.Findings | Where-Object { $_.Target -eq 'This computer, without Active Directory' }).Count | Should -Be 0
    }

    It 'builds a chain from local stores only and names where it breaks (missing issuer, untrusted root, wrong key)' {
        $p = @{ Leaf = $script:leaf.Public; Root = $script:root.Public; Issuing = $script:issuing.Public; Foreign = $script:foreign.Public }
        InModuleScope MspkiHealthCheck -Parameters $p {
            param($Leaf, $Root, $Issuing, $Foreign)
            $ok = Get-MspkiLocalChain -Certificate $Leaf -Pool @([pscustomobject]@{ Certificate = $Root; Store = 'R' }, [pscustomobject]@{ Certificate = $Issuing; Store = 'C' }) -RootThumbprints @($Root.Thumbprint)
            $ok.End | Should -Be 'TrustedRoot'
            @($ok.Steps).Count | Should -Be 2
            @($ok.Steps | Where-Object { $_.Signature -ne 'Valid' }).Count | Should -Be 0
            $miss = Get-MspkiLocalChain -Certificate $Leaf -Pool @([pscustomobject]@{ Certificate = $Root; Store = 'R' })
            $miss.End | Should -Be 'IssuerMissing'
            $miss.Text | Should -Match 'download it from the AIA URL'
            (Get-MspkiLocalChain -Certificate $Leaf -Pool @([pscustomobject]@{ Certificate = $Root; Store = 'R' }, [pscustomobject]@{ Certificate = $Issuing; Store = 'C' })).End | Should -Be 'UntrustedRoot'
            @(Get-MspkiLocalChain -Certificate $Leaf -Pool @([pscustomobject]@{ Certificate = $Foreign; Store = 'C' })).End | Should -Be 'IssuerMissing'
        }
    }

    It 'warns when an NTAuth certificate from AD is missing locally, and records it as expected but missing' {
        $r = & $script:runIt -MissNtAuth
        $w = @($r.Findings | Where-Object { $_.Status -eq 'Warning' -and $_.Target -eq 'Cert:\LocalMachine\NTAuth' })
        $w.Count | Should -Be 1
        $w[0].Message | Should -Match 'Example Issuing CA'
        @($r.Observations | Where-Object { $_.Kind -eq 'ExpectedMissing' -and $_.Location -eq 'Cert:\LocalMachine\NTAuth' }).Count | Should -Be 1
    }

    It 'reports an unreadable event log as permission denied and still explains the certificate (without the event)' {
        $r = & $script:runIt -DenyLog
        @($r.Findings | Where-Object { $_.StatusCode -eq 'PERMISSION_DENIED' }).Count | Should -Be 1
        $how = @($r.Findings | Where-Object { $_.Message -like 'How *' })
        $how[0].Confidence | Should -Be 'Inferred'
    }

    It 'reports an enrollment error event as ENROLLMENT_FAIL, not as a failure to retrieve something (audit 2 M8)' {
        $r = & $script:runIt -EnrollError
        $w = @($r.Findings | Where-Object { $_.Message -like 'Certificate enrollment on this computer reported a problem*' })
        $w.Count | Should -Be 1
        $w[0].StatusCode | Should -Be 'ENROLLMENT_FAIL'
        $w[0].Status | Should -Be 'Warning'
    }

    It 'warns when autoenrollment says a certificate that is still in the store is expiring' {
        $r = & $script:runIt -Expiring
        $w = @($r.Findings | Where-Object { $_.StatusCode -eq 'OBJECT_EXPIRING' })
        $w.Count | Should -Be 1
        $w[0].Status | Should -Be 'Warning'
    }
}

Describe 'Away from the office: the verdict follows the local chain (audit 4 H-1, M-5)' {
    BeforeAll {
        # Certificates built here with any issuer name, signing key and dates (the helper of TestHelpers clamps a child to its issuer).
        function New-LocalTestCert {
            param([string]$Subject, $Key = $null, [string]$IssuerName = '', $SigningKey = $null, $AuthorityKey = $null, [bool]$IsCA = $false,
                [object[]]$Extensions = @(), [double]$FromDays = -10, [double]$ToDays = 300)
            $x = 'System.Security.Cryptography.X509Certificates'
            $h = [System.Security.Cryptography.HashAlgorithmName]::SHA256
            if ($null -eq $Key) { $Key = [System.Security.Cryptography.RSA]::Create(2048) }
            if ($Key -is [System.Security.Cryptography.ECDsa]) { $req = New-Object "$x.CertificateRequest"($Subject, $Key, $h) }
            else { $req = New-Object "$x.CertificateRequest"($Subject, $Key, $h, [System.Security.Cryptography.RSASignaturePadding]::Pkcs1) }
            $req.CertificateExtensions.Add((New-Object "$x.X509BasicConstraintsExtension"($IsCA, $false, 0, $true)))
            $req.CertificateExtensions.Add((New-Object "$x.X509SubjectKeyIdentifierExtension"($req.PublicKey, $false)))
            if ($null -ne $AuthorityKey) { $req.CertificateExtensions.Add((New-Object "$x.X509Extension"('2.5.29.35', (New-TestDer -Tag 0x30 -Content (New-TestDer -Tag 0x80 -Content (Get-LocalTestKeyId $AuthorityKey))), $false))) }
            foreach ($e in $Extensions) { $req.CertificateExtensions.Add($e) }
            if (-not $IssuerName) { $IssuerName = $Subject }
            if ($null -eq $SigningKey) { $SigningKey = $Key }
            if ($SigningKey -is [System.Security.Cryptography.ECDsa]) { $gen = [System.Security.Cryptography.X509Certificates.X509SignatureGenerator]::CreateForECDsa($SigningKey) }
            else { $gen = [System.Security.Cryptography.X509Certificates.X509SignatureGenerator]::CreateForRSA($SigningKey, [System.Security.Cryptography.RSASignaturePadding]::Pkcs1) }
            $serial = New-Object byte[] 16; (New-Object System.Random).NextBytes($serial); $serial[0] = $serial[0] -band 0x7F
            $c = $req.Create((New-Object "$x.X500DistinguishedName"($IssuerName)), $gen, [DateTimeOffset]::UtcNow.AddDays($FromDays), [DateTimeOffset]::UtcNow.AddDays($ToDays), $serial)
            return (New-Object "$x.X509Certificate2"(, $c.RawData))
        }
        function Get-LocalTestKeyId {
            param($Key)
            $h = [System.Security.Cryptography.HashAlgorithmName]::SHA256
            if ($Key -is [System.Security.Cryptography.ECDsa]) { $r = New-Object System.Security.Cryptography.X509Certificates.CertificateRequest('CN=k', $Key, $h) }
            else { $r = New-Object System.Security.Cryptography.X509Certificates.CertificateRequest('CN=k', $Key, $h, [System.Security.Cryptography.RSASignaturePadding]::Pkcs1) }
            $hex = (New-Object System.Security.Cryptography.X509Certificates.X509SubjectKeyIdentifierExtension($r.PublicKey, $false)).SubjectKeyIdentifier
            $b = New-Object byte[] ($hex.Length / 2)
            for ($i = 0; $i -lt $b.Length; $i++) { $b[$i] = [Convert]::ToByte($hex.Substring($i * 2, 2), 16) }
            return , $b
        }
        $oid = [System.Security.Cryptography.CryptoConfig]::EncodeOID('1.3.6.1.4.1.311.21.8.1.7')
        $script:tpl = New-Object System.Security.Cryptography.X509Certificates.X509Extension('1.3.6.1.4.1.311.21.7', (New-TestDer 0x30 (Join-TestBytes @($oid, (ConvertTo-TestDerInteger 100), (ConvertTo-TestDerInteger 2)))), $false)
        $rootName = 'CN=Example Root CA, DC=example, DC=test'; $caName = 'CN=Example Issuing CA, DC=example, DC=test'
        $script:kRoot = [System.Security.Cryptography.RSA]::Create(2048); $script:kCa = [System.Security.Cryptography.RSA]::Create(2048)
        $script:cRoot = New-LocalTestCert -Subject $rootName -Key $script:kRoot -IsCA $true -FromDays -100 -ToDays 3000
        $script:cCa = New-LocalTestCert -Subject $caName -Key $script:kCa -IssuerName $rootName -SigningKey $script:kRoot -AuthorityKey $script:kRoot -IsCA $true -FromDays -90 -ToDays 2000
        $leafAt = { param($s, $sk, $ak, $iss, $from, $to) New-LocalTestCert -Subject ('CN={0}.corp.example.test' -f $s) -IssuerName $iss -SigningKey $sk -AuthorityKey $ak -Extensions @($script:tpl) -FromDays $from -ToDays $to }
        $kEc = [System.Security.Cryptography.ECDsa]::Create([System.Security.Cryptography.ECCurve+NamedCurves]::nistP256)
        $ecName = 'CN=Example EC Issuing CA, DC=example, DC=test'
        $script:cEc = New-LocalTestCert -Subject $ecName -Key $kEc -IssuerName $rootName -SigningKey $script:kRoot -AuthorityKey $script:kRoot -IsCA $true -FromDays -90 -ToDays 2000
        $kOld = [System.Security.Cryptography.RSA]::Create(2048); $oldName = 'CN=Example Old Issuing CA, DC=example, DC=test'
        $script:cOld = New-LocalTestCert -Subject $oldName -Key $kOld -IssuerName $rootName -SigningKey $script:kRoot -AuthorityKey $script:kRoot -IsCA $true -FromDays -90 -ToDays -5
        $kA = [System.Security.Cryptography.RSA]::Create(2048); $kB = [System.Security.Cryptography.RSA]::Create(2048)
        $script:cLoopA = New-LocalTestCert -Subject 'CN=Example Loop A' -Key $kA -IssuerName 'CN=Example Loop B' -SigningKey $kB -AuthorityKey $kB -IsCA $true
        $script:cLoopB = New-LocalTestCert -Subject 'CN=Example Loop B' -Key $kB -IssuerName 'CN=Example Loop A' -SigningKey $kA -AuthorityKey $kA -IsCA $true
        $attacker = [System.Security.Cryptography.RSA]::Create(2048)
        $script:cases = [ordered]@{
            Genuine        = & $leafAt 'genuine' $script:kCa $script:kCa $caName -10 300
            Forged         = & $leafAt 'forged' $attacker $script:kCa $caName -10 300
            WrongIssuer    = & $leafAt 'wrong' $script:kRoot $script:kCa $caName -10 300
            RsaOnEcCa      = & $leafAt 'rsa-on-ec' $attacker $kEc $ecName -10 300
            SelfSigned     = New-LocalTestCert -Subject 'CN=self.corp.example.test' -Extensions @($script:tpl)
            RootNotTrusted = & $leafAt 'untrusted' $script:kCa $script:kCa $caName -10 300
            ExpiredIssuer  = & $leafAt 'old-issuer' $kOld $kOld $oldName -10 300
            NotYetValid    = & $leafAt 'future' $script:kCa $script:kCa $caName 30 300
            Loop           = & $leafAt 'loop' $kA $kA 'CN=Example Loop A' -10 300
            ExpiredLeaf    = & $leafAt 'expired' $script:kCa $script:kCa $caName -100 -2
            IssuerMissing  = & $leafAt 'missing' $attacker $attacker 'CN=Example Unknown CA' -10 300
        }
        # One off-network run with the given personal, Root and CA stores (every read mocked); returns the findings and the graph.
        $script:runOff = {
            param($My, $RootStore, $CaStore)
            InModuleScope MspkiHealthCheck -Parameters @{ My = @($My); RootStore = @($RootStore); CaStore = @($CaStore) } {
                param($My, $RootStore, $CaStore)
                Reset-MspkiEntityGraph
                Mock Read-MspkiLocalStore {
                    $certs = switch ($Name) { 'My' { if ($Location -eq 'CurrentUser') { @($My) } else { @() } } 'Root' { @($RootStore) } 'CA' { @($CaStore) } default { @() } }
                    [pscustomobject]@{ Store = ('Cert:\{0}\{1}' -f $Location, $Name); Certificates = @($certs | Where-Object { $null -ne $_ }); Error = $null }
                }
                Mock Get-MspkiEnterpriseStoreThumbprint { [pscustomobject]@{ Store = $Name; Thumbprints = @(); Exists = $true; Error = $null } }
                Mock Get-MspkiLifecycleEvent { [pscustomobject]@{ Events = @(); Logs = @([pscustomobject]@{ Name = 'Lifecycle-System'; Read = $true; Count = 0; Error = $null }) } }
                Mock Get-MspkiEnrollmentEvent { [pscustomobject]@{ Events = @(); Read = $true; Error = $null } }
                Mock Get-MspkiEnrollmentPolicyState { [pscustomobject]@{ TemplateCache = @(); AutoEnrollment = @(); RdpTemplate = [pscustomobject]@{ Path = 'HKLM\y'; Template = ''; Error = $null } } }
                $f = @(Invoke-MspkiLocalEvidenceAnalysis -Inventory ([pscustomobject]@{ AdRead = $false; Templates = @(); CACertificates = @() }))
                $leaf = @($f | Where-Object { $_.Target -like ('*' + @($My)[0].Thumbprint + '*') })
                $sum = @($f | Where-Object { $_.Target -eq 'This computer, without Active Directory' })
                $lid = Get-MspkiEntityId -Type 'LocalCertificate' -Key @($My)[0].Thumbprint
                [pscustomobject]@{ Leaf = $leaf; Summary = $sum; Relations = @(Get-MspkiRelation); LeafRelations = @(Get-MspkiRelation | Where-Object { $_.From -eq $lid -and $_.Type -eq 'issuedBy' }); All = $f; Graph = (Get-MspkiEntityGraphExport) }
            }
        }
    }

    It '<Case>: <Status> / <Code>, confidence <Confidence>, <Attention> need attention, <Links> issuedBy link(s) from the certificate' -TestCases @(
        @{ Case = 'Genuine'; Status = 'Information'; Code = 'OK'; Confidence = 'Confirmed'; Attention = 0; Links = 1; Text = 'chains to a trusted root' }
        @{ Case = 'Forged'; Status = 'Fail'; Code = 'SIGNATURE_INVALID'; Confidence = 'Inferred'; Attention = 1; Links = 0; Text = 'signature does not verify' }
        @{ Case = 'WrongIssuer'; Status = 'Fail'; Code = 'SIGNATURE_INVALID'; Confidence = 'Inferred'; Attention = 1; Links = 0; Text = 'signature does not verify' }
        @{ Case = 'RsaOnEcCa'; Status = 'Fail'; Code = 'SIGNATURE_INVALID'; Confidence = 'Inferred'; Attention = 1; Links = 0; Text = 'signature does not verify' }
        @{ Case = 'SelfSigned'; Status = 'Warning'; Code = 'CHAIN_UNTRUSTED_ROOT'; Confidence = 'Inferred'; Attention = 1; Links = 0; Text = 'self-signed' }
        @{ Case = 'RootNotTrusted'; Status = 'Warning'; Code = 'CHAIN_UNTRUSTED_ROOT'; Confidence = 'Inferred'; Attention = 1; Links = 1; Text = 'not in the trusted Root store' }
        @{ Case = 'ExpiredIssuer'; Status = 'Warning'; Code = 'CHAIN_INVALID'; Confidence = 'Inferred'; Attention = 1; Links = 1; Text = 'has expired' }
        @{ Case = 'NotYetValid'; Status = 'Warning'; Code = 'CHAIN_INVALID'; Confidence = 'Inferred'; Attention = 1; Links = 1; Text = 'not valid before' }
        @{ Case = 'Loop'; Status = 'Warning'; Code = 'CHAIN_INVALID'; Confidence = 'Inferred'; Attention = 1; Links = 1; Text = 'looping' }
        @{ Case = 'ExpiredLeaf'; Status = 'Warning'; Code = 'OBJECT_EXPIRED'; Confidence = 'Confirmed'; Attention = 1; Links = 1; Text = 'expired on' }
        @{ Case = 'IssuerMissing'; Status = 'Warning'; Code = 'CHAIN_PARTIAL'; Confidence = 'Inferred'; Attention = 1; Links = 0; Text = 'not in this computer' }
    ) {
        $leaf = $script:cases[$Case]
        $root = @($script:cRoot); $ca = @($script:cCa, $script:cEc, $script:cOld, $script:cLoopA, $script:cLoopB)
        if ($Case -eq 'RootNotTrusted') { $root = @(); $ca = @($script:cCa, $script:cRoot) }
        $r = & $script:runOff @($leaf) $root $ca
        $r.Leaf.Count | Should -Be 1
        $f = $r.Leaf[0]
        $f.Status | Should -Be $Status
        $f.StatusCode | Should -Be $Code
        $f.Confidence | Should -Be $Confidence
        ($f.Message + ' ' + ($f.Evidence -join ' ')) | Should -Match ([regex]::Escape($Text))
        $f.Message | Should -Not -Match 'Only an AD CS' -Because 'anyone can put a template extension into a certificate'
        ($f.Evidence -join "`n") | Should -Not -Match 'Only an AD CS Enterprise CA writes'
        $r.Summary[0].Message | Should -Match ('\({0} need attention\)' -f $Attention)
        @($r.LeafRelations).Count | Should -Be $Links
        if ($Status -eq 'Fail') { $f.Severity | Should -Be 'High' }
    }

    It 'V-1: <Case> says every signature was verified, never that a signature could not be checked' -TestCases @(
        @{ Case = 'ExpiredIssuer' }
        @{ Case = 'NotYetValid' }
    ) {
        $r = & $script:runOff @($script:cases[$Case]) @($script:cRoot) @($script:cCa, $script:cOld)
        $f = $r.Leaf[0]
        $f.Message | Should -Not -Match 'could not be checked' -Because 'every signature in this chain was checked and verified'
        $f.Message | Should -Match 'every signature verified'
        $f.Confidence | Should -Be 'Inferred' -Because 'the chain is in date only in part, so it is not verified overall'
    }

    It 'V-2: a look-alike CA and its untrusted root are told apart from the real ones in the finding, on the map and in the details' {
        # The real chain (Example Root CA -> Example Issuing CA, root trusted) and a look-alike pair with the same names and other keys.
        $kLr = [System.Security.Cryptography.RSA]::Create(2048); $kLc = [System.Security.Cryptography.RSA]::Create(2048)
        $rn = $script:cRoot.Subject; $cn = $script:cCa.Subject
        $lRoot = New-LocalTestCert -Subject $rn -Key $kLr -IsCA $true -FromDays -100 -ToDays 3000
        $lCa = New-LocalTestCert -Subject $cn -Key $kLc -IssuerName $rn -SigningKey $kLr -AuthorityKey $kLr -IsCA $true -FromDays -90 -ToDays 2000
        $real = New-LocalTestCert -Subject 'CN=real.corp.example.test' -IssuerName $cn -SigningKey $script:kCa -AuthorityKey $script:kCa -Extensions @($script:tpl) -FromDays -10 -ToDays 300
        $fake = New-LocalTestCert -Subject 'CN=lookalike.corp.example.test' -IssuerName $cn -SigningKey $kLc -AuthorityKey $kLc -Extensions @($script:tpl) -FromDays -10 -ToDays 300
        $r = & $script:runOff @($fake, $real) @($script:cRoot) @($script:cCa, $lCa, $lRoot)
        $f = $r.Leaf[0]
        $f.StatusCode | Should -Be 'CHAIN_UNTRUSTED_ROOT'
        $f.Message | Should -Match 'untrusted look-alike' -Because 'the finding names the look-alike, not just the shared CA name'
        $f.Message | Should -Match ([regex]::Escape($lCa.Thumbprint.Substring(0, 8)))
        # The graph: the look-alike CA and root are marked; the real CA and root are not.
        $graph = $r.Graph | ConvertTo-Json -Depth 8 | ConvertFrom-Json

        $look = @($graph.Entities | Where-Object { $_.Type -eq 'CACertificate' -and $_.Properties.Trust -eq 'Untrusted look-alike' })
        $look.Count | Should -Be 2 -Because 'the look-alike issuing CA and the look-alike root both have a trusted twin with the same name'
        @($graph.Entities | Where-Object { $_.Type -eq 'CACertificate' -and -not $_.Properties.Trust }).Count | Should -Be 2 -Because 'the real CA and root stay unmarked'
        # The window: separate map nodes with a distinct second line and tooltip text, and an amber label in the details.
        foreach ($g in 'GuiModel.ps1', 'GuiView.ps1', 'GuiEntity.ps1', 'GuiMission.ps1', 'GuiState.ps1') { . (Join-Path $script:RepoRoot ('src\Gui\' + $g)) }
        $fs = @($r.All | ConvertTo-Json -Depth 8 | ConvertFrom-Json)
        $ix = New-MspkiGuiGraphIndex -Graph $graph -Findings $fs
        $st = @{}; foreach ($x in $fs) { $st[[string]$x.Id] = [string]$x.Status }
        $m = Get-MspkiGuiMapModel -Index $ix -FindingStatus $st
        $caNodes = @($m.Nodes | Where-Object { $_.Kind -eq 'CA' })
        $caNodes.Count | Should -Be 4 -Because 'a look-alike never shares the real CA''s node'
        $lookNodes = @($caNodes | Where-Object { $_.Sub -eq 'Untrusted look-alike' })
        $lookNodes.Count | Should -Be 2
        foreach ($n in $lookNodes) { $n.Tone | Should -BeIn @('Warn', 'Bad'); $n.Explain | Should -Match 'not the real CA' }
        @($caNodes | Where-Object { $_.Sub -ne 'Untrusted look-alike' } | Where-Object { $_.Tone -eq 'Warn' }).Count | Should -Be 0
        $p = Get-MspkiGuiEntityPane -Index $ix -Id ([string]$look[0].Id)
        $p.HasTrust | Should -BeTrue
        $p.TrustBadge | Should -Be 'Untrusted look-alike'
        $p.CopyText | Should -Match 'Untrusted look-alike'
        (Get-MspkiGuiEntityPane -Index $ix -Id ([string](@($graph.Entities | Where-Object { $_.Type -eq 'CACertificate' -and -not $_.Properties.Trust })[0].Id))).HasTrust | Should -BeFalse
    }

    It 'never creates an issuedBy link from a signature that failed, and only Valid signatures give Confirmed links' {
        foreach ($k in @('Forged', 'WrongIssuer', 'RsaOnEcCa')) {
            $r = & $script:runOff @($script:cases[$k]) @($script:cRoot) @($script:cCa, $script:cEc)
            @($r.Relations | Where-Object { $_.Type -eq 'issuedBy' }).Count | Should -Be 0 -Because "$k has a failed signature at its first step"
        }
        $g = & $script:runOff @($script:cases['Genuine']) @($script:cRoot) @($script:cCa)
        @($g.Relations | Where-Object { $_.Type -eq 'issuedBy' -and $_.Confidence -eq 'Confirmed' -and @($_.Sources) -contains 'LocalStore:SignatureVerified' }).Count | Should -Be 2
    }

    It 'makes no network request: AIA and CDP on loopback HTTP and LDAP, issuer missing locally (no download, probe P1)' {
        $srv = Start-TestHttpServer -Routes @{}
        $ldap = New-Object System.Net.Sockets.TcpListener([System.Net.IPAddress]::Loopback, 0)
        $ldap.Start()
        try {
            $lp = $ldap.LocalEndpoint.Port
            $x = 'System.Security.Cryptography.X509Certificates'
            $aia = New-Object "$x.X509Extension"('1.3.6.1.5.5.7.1.1', (New-TestAiaExtensionValue -CaIssuers @(($srv.Base + '/aia/ca.crt'), ('ldap://127.0.0.1:{0}/CN=Example%20Issuing%20CA' -f $lp)) -Ocsp @($srv.Base + '/ocsp')), $false)
            $cdp = New-Object "$x.X509Extension"('2.5.29.31', (New-TestCdpExtensionValue -Urls @(($srv.Base + '/cdp/ca.crl'), ('ldap://127.0.0.1:{0}/CN=Example%20Issuing%20CA' -f $lp))), $false)
            $leaf = New-LocalTestCert -Subject 'CN=nodownload.corp.example.test' -IssuerName 'CN=Example Issuing CA, DC=example, DC=test' -SigningKey $script:kCa -AuthorityKey $script:kCa -Extensions @($script:tpl, $aia, $cdp)
            foreach ($roots in @(@($script:cRoot), @())) {
                $r = & $script:runOff @($leaf) $roots @()
                $r.Leaf[0].StatusCode | Should -Be 'CHAIN_PARTIAL'
            }
            Start-Sleep -Milliseconds 300
            @($srv.Log).Count | Should -Be 0 -Because 'the away-from-the-office stage never downloads an issuer, a CRL or an OCSP answer'
            $ldap.Pending() | Should -BeFalse -Because 'no LDAP connection is made'
        }
        finally { Stop-TestHttpServer $srv; $ldap.Stop() }
    }
}
