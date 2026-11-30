# FIX-1 item 2.6 (PD-10) and the NTAuth sentences of AUDIT-5 A5-09: the leftover-certificate finding must not get vaguer when more can
# be read. The lab shape (generic names): the issuing CA was installed, removed and installed again under the same name with a new key.
# The certificate of the first installation stayed in NTAuth (not in AIA). While the CA could not be read it was called "Historical";
# once the CA was read (its own list holds ONE signing certificate) the product called it "Unknown", said the CA had 2 certificates and
# added a second warning without advice. "Published in AD under the CA's name, not among the CA's own signing certificates" is the
# strongest evidence of a leftover: one finding (the NTAuth one), stated more precisely than before.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:Root = New-TestCertificate -Subject 'CN=Example-Root-CA, DC=corp, DC=example, DC=test' -DaysBefore 200 -DaysValid 3650 -CAVersion 0
    $script:Old = New-TestCertificate -Subject 'CN=Example-Sub-CA, DC=corp, DC=example, DC=test' -Signer $script:Root.Full -DaysBefore 140 -DaysValid 730 -CAVersion 0
    $script:Cur = New-TestCertificate -Subject 'CN=Example-Sub-CA, DC=corp, DC=example, DC=test' -Signer $script:Root.Full -DaysBefore 130 -DaysValid 730 -CAVersion 0
    $script:CaObj = [pscustomobject]@{ Name = 'Example-Sub-CA'; CommonName = 'Example-Sub-CA'; DnsHostName = 'sub-ca01.corp.example.test'; Config = 'sub-ca01.corp.example.test\Example-Sub-CA'
        DistinguishedName = 'CN=Example-Sub-CA,CN=Enrollment Services,CN=Public Key Services,CN=Services,CN=Configuration,DC=corp,DC=example,DC=test'
        Certificates = @($script:Cur.Public); CertificateErrors = @(); Templates = @('WebServer'); EnrollmentServers = @() }
    $script:Ad = @(
        [pscustomobject]@{ Certificate = $script:Cur.Public; Source = 'AD:AIA'; ObjectName = 'Example-Sub-CA' }
        [pscustomobject]@{ Certificate = $script:Cur.Public; Source = 'AD:NTAuthCertificates'; ObjectName = 'NTAuthCertificates' }
        [pscustomobject]@{ Certificate = $script:Old.Public; Source = 'AD:NTAuthCertificates'; ObjectName = 'NTAuthCertificates' }
        [pscustomobject]@{ Certificate = $script:Root.Public; Source = 'AD:AIA'; ObjectName = 'Example-Root-CA' }
        [pscustomobject]@{ Certificate = $script:Root.Public; Source = 'AD:NTAuthCertificates'; ObjectName = 'NTAuthCertificates' }
    )
    # What the CA itself reports when it can be read: ONE signing certificate (the current one).
    $script:Props = [pscustomobject]@{ CATypeName = 'EnterpriseSubordinate'; SigningCertCount = 1; Templates = @([pscustomobject]@{ Name = 'WebServer'; Oid = '' }); PropertyErrors = @()
        SigningCertificates = @([pscustomobject]@{ Index = 0; Certificate = $script:Cur.Public; StateName = 'Valid'; CAVersion = 'V0.0'; CrlStateName = 'Valid' }) }
    $script:Merge = {
        param([bool]$CaRead)
        InModuleScope MspkiHealthCheck -Parameters @{ Ca = $script:CaObj; Ad = $script:Ad; P = $(if ($CaRead) { @{ 'Example-Sub-CA' = $script:Props } } else { @{} }) } {
            param($Ca, $Ad, $P)
            [void](Initialize-MspkiRun)
            @(Merge-MspkiCACertificate -EnterpriseCAs @($Ca) -CAProperties $P -AdEntries $Ad)
        }
    }
    $script:OldTp = $script:Old.Public.Thumbprint
}

Describe 'Item 2.6 (PD-10): a certificate in AD that the CA itself does not list' {
    It 'is never "Unknown" once the CA was read: it is a leftover of an earlier installation, confirmed by the CA''s own list' {
        $e = @((& $script:Merge $true) | Where-Object { $_.Thumbprint -eq $script:OldTp })[0]
        $e.Lifecycle | Should -Not -Be 'Unknown'
        $e.Lifecycle | Should -Be 'Historical'
        $e.LifecycleConfidence | Should -Be 'Confirmed'
        $e.LifecycleBasis | Should -Match 'not among the CA''s own signing certificates'
        $e.LifecycleBasis | Should -Match 'earlier installation'
        $e.Leftover | Should -BeTrue
    }

    It 'is not described more vaguely with the CA read than without it' {
        $unread = @((& $script:Merge $false) | Where-Object { $_.Thumbprint -eq $script:OldTp })[0]
        $read = @((& $script:Merge $true) | Where-Object { $_.Thumbprint -eq $script:OldTp })[0]
        $unread.Lifecycle | Should -Be 'Historical'
        $rank = @{ Confirmed = 3; Referenced = 2; Inferred = 1; Unknown = 0 }
        $rank[[string]$read.LifecycleConfidence] | Should -BeGreaterOrEqual $rank[[string]$unread.LifecycleConfidence]
        $read.Lifecycle | Should -Be $unread.Lifecycle
    }

    It 'says that the CA has one signing certificate and names the leftover apart from it' {
        $entries = & $script:Merge $true
        $f = InModuleScope MspkiHealthCheck -Parameters @{ Ca = $script:CaObj; P = $script:Props; E = $entries } { param($Ca, $P, $E) New-MspkiEnterpriseCAFinding -CA $Ca -Properties $P -Certificates $E }
        $f.Message | Should -Match '1 CA certificate\(s\)'
        $f.Message | Should -Not -Match '2 CA certificate'
        (@($f.Evidence) -join "`n") | Should -Match 'not among the CA''s own signing certificates: 1'
    }

    It 'adds no second warning ("no clear current/historical split") beside the NTAuth finding' {
        $entries = & $script:Merge $true
        $inv = [pscustomobject]@{ CACertificates = @($entries); EnterpriseCAs = @(($script:CaObj | Select-Object *, @{ n = 'Properties'; e = { $script:Props } })) }
        $out = InModuleScope MspkiHealthCheck -Parameters @{ I = $inv } { param($I) @(Test-MspkiAdContainerConsistency -Inventory $I) }
        @($out | Where-Object { $_.Message -match 'no clear current/historical split' }).Count | Should -Be 0
        @($out | Where-Object { $_.Status -in @('Warning', 'Fail') -and -not $_.Remediation -and -not $_.Notes }).Count | Should -Be 0
    }
}

Describe 'Item 2.6 and A5-09: the NTAuth finding says what the run can support' {
    BeforeAll {
        $script:Nt = {
            param([bool]$CaRead)
            $entries = & $script:Merge $CaRead
            InModuleScope MspkiHealthCheck -Parameters @{ E = $entries } {
                param($E)
                Reset-MspkiEntityGraph
                $certs = @($E | ForEach-Object { [pscustomobject]@{ Thumbprint = $_.Thumbprint; Subject = $_.Info.Subject; NotBefore = [datetime]$_.Info.NotBefore; NotAfter = [datetime]$_.Info.NotAfter; InNTAuth = $_.InNTAuth; InAIA = $_.InAIA
                            Lifecycle = $_.Lifecycle; LifecycleConfidence = $_.LifecycleConfidence; LifecycleBasis = $_.LifecycleBasis; CAName = $_.CAName; CAVersion = $_.Generation; CertIndex = $_.ComIndex
                            Leftover = $(if ($null -ne $_.PSObject.Properties['Leftover']) { [bool]$_.Leftover } else { $false }) } })
                $f = @(Test-MspkiNtAuthAiaMatch -CACertificates $certs | Where-Object { $_.Status -eq 'Warning' })
                [void](Add-MspkiFindingDiagnosis -Findings $f)
                $f
            }
        }
    }

    It 'with the CA read: one warning that names the leftover of an earlier installation, with that cause first and "Most likely"' {
        $f = @(& $script:Nt $true)
        $f.Count | Should -Be 1
        $f[0].Message | Should -Match 'in NTAuth but not in the AIA'
        $f[0].Message | Should -Match 'the CA itself does not list'
        $f[0].Message | Should -Match 'earlier installation'
        (@($f[0].Evidence) -join "`n") | Should -Match 'not among the CA''s own signing certificates'
        $first = @($f[0].Diagnosis.Causes)[0]
        $first.Id | Should -Be 'earlier-installation'
        $first.Likelihood | Should -Be 'Most likely'
        ($first.Because -join ' ') | Should -Match 'does not list'
        $f[0].Remediation | Should -Not -BeNullOrEmpty
    }

    It 'with the CA not read: never claims that the CA does not list the certificate, and does not argue for a renewal' {
        $f = @(& $script:Nt $false)
        $f.Count | Should -Be 1
        $f[0].Message | Should -Not -Match 'the CA itself does not list'
        (@($f[0].Evidence) + @($f[0].Notes)) -join "`n" | Should -Not -Match 'usually an older CA certificate that was renewed'
        foreach ($c in @($f[0].Diagnosis.Causes)) {
            ($c.Because -join ' ') | Should -Not -Match 'the CA (itself )?does not list'
            if (-not $c.Supported) { $c.Cause | Should -Not -Match 'the CA itself does not list that certificate\.$' }
        }
        # Both installations carry CA version V0.0, which the run did read from the certificates: that still supports "reinstalled".
        @($f[0].Diagnosis.Causes)[0].Id | Should -Be 'earlier-installation'
    }
}
