# NIGHT-2 item 2 (ROADMAP F15-4; the principle of owner decision D59): a certificate in an AD object (AIA, Certification Authorities,
# NTAuth) is tied to a CA by the CA's own keys, never by the object's name. Before: an AIA object named after a CA (display name or
# directory name) tied every certificate in it to that CA, so a certificate placed there that only has the CA's name became a "generation"
# of the CA. Now the object name is kept as evidence, the certificate is tied only by key (same public key as a certificate the CA
# publishes) or by the CA's previous-CA-certificate hash, and an untied certificate in a CA's object is named a lookalike of it.
# Red on the old behaviour, then green.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:Root = New-TestCertificate -Subject 'CN=Example-Root-CA2' -DaysBefore 400 -DaysValid 3650
    $script:Cur = New-TestCertificate -Subject 'CN=Example-Sub-CA2' -Signer $script:Root.Full -DaysBefore 60 -DaysValid 730 -WithAki
    $script:Stranger = New-TestCertificate -Subject 'CN=Example Test Leftover Issuer' -DaysBefore 10 -DaysValid 60
    $script:Look = New-TestCertificate -Subject 'CN=Example-Sub-CA2' -Signer $script:Stranger.Full -DaysBefore 2 -DaysValid 30 -WithAki
    $script:Other = New-TestCertificate -Subject 'CN=Example Unrelated CA' -Signer $script:Stranger.Full -DaysBefore 5 -DaysValid 90 -WithAki
    $script:Dir = 'Example-Sub-CA2'
    $script:CaObj = [pscustomobject]@{ Name = 'Example-Sub-CA2'; CommonName = $script:Dir; DnsHostName = 'sub-ca02.corp.example.test'; Config = 'sub-ca02.corp.example.test\Example-Sub-CA2'
        DistinguishedName = 'CN=Example-Sub-CA2,CN=Enrollment Services,CN=Public Key Services,CN=Services,CN=Configuration,DC=corp,DC=example,DC=test'
        Certificates = @($script:Cur.Public); CertificateErrors = @(); Templates = @('WebServer'); EnrollmentServers = @() }
    $script:Props = [pscustomobject]@{ CATypeName = 'EnterpriseSubordinate'; SigningCertCount = 1; Templates = @(); PropertyErrors = @()
        SigningCertificates = @([pscustomobject]@{ Index = 0; Certificate = $script:Cur.Public; StateName = 'Valid'; CAVersion = 'V0.0'; CrlStateName = 'Valid' }) }
    $script:Merge = {
        param([bool]$CaRead, [object[]]$Ad, $CaObject = $script:CaObj)
        InModuleScope MspkiHealthCheck -Parameters @{ Ca = $CaObject; Ad = $Ad; P = $(if ($CaRead) { @{ 'Example-Sub-CA2' = $script:Props } } else { @{} }) } {
            param($Ca, $Ad, $P)
            [void](Initialize-MspkiRun)
            @(Merge-MspkiCACertificate -EnterpriseCAs @($Ca) -CAProperties $P -AdEntries $Ad)
        }
    }
    $script:Aia = { param($c, [string]$Name = $script:Dir) [pscustomobject]@{ Certificate = $c; Source = 'AD:AIA'; ObjectName = $Name } }
}

Describe 'F15-4: AD objects tie certificates to a CA by key, not by name' {
    It 'keeps the CA''s own certificate in its AIA object as the CA''s, published in AIA' {
        $e = @((& $script:Merge $false @((& $script:Aia $script:Cur.Public))) | Where-Object { $_.Thumbprint -eq $script:Cur.Public.Thumbprint })[0]
        $e.CAName | Should -Be 'Example-Sub-CA2'
        $e.InAIA | Should -BeTrue
        $e.Lookalike | Should -BeFalse
    }
    It 'does not tie a certificate with the CA''s subject but another key to the CA because it sits in the CA''s AIA object (CA read)' {
        $e = @((& $script:Merge $true @((& $script:Aia $script:Cur.Public), (& $script:Aia $script:Look.Public))) | Where-Object { $_.Thumbprint -eq $script:Look.Public.Thumbprint })[0]
        $e.CAName | Should -BeNullOrEmpty
        $e.Lookalike | Should -BeTrue
        $e.LookalikeOf | Should -Be 'Example-Sub-CA2'
        $e.Lifecycle | Should -Not -Be 'Current'
    }
    It 'does not tie it either when the CA was not read' {
        $e = @((& $script:Merge $false @((& $script:Aia $script:Look.Public))) | Where-Object { $_.Thumbprint -eq $script:Look.Public.Thumbprint })[0]
        $e.CAName | Should -BeNullOrEmpty
        $e.Lookalike | Should -BeTrue
    }
    It 'does not tie a certificate of another subject and key to the CA by the object''s name, and names it a lookalike by the object' {
        $e = @((& $script:Merge $true @((& $script:Aia $script:Other.Public))) | Where-Object { $_.Thumbprint -eq $script:Other.Public.Thumbprint })[0]
        $e.CAName | Should -BeNullOrEmpty
        $e.Lookalike | Should -BeTrue
        $e.LookalikeOf | Should -Be 'Example-Sub-CA2'
        $e.RoleBasis | Should -Match 'AD object named after Example-Sub-CA2'
        @($e.ObjectNames) | Should -Contain 'Example-Sub-CA2'
        $f = InModuleScope MspkiHealthCheck -Parameters @{ E = $e } { param($E) New-MspkiCACertificateFinding -Entry $E }
        $f.Message | Should -Match '^Certificate in the AD object of Example-Sub-CA2 \(not a certificate of that CA'
    }
    It 'ties an older generation in the AIA object by the previous-CA-certificate hash, never by the object name' {
        $old = New-TestCertificate -Subject 'CN=Example-Sub-CA2' -Signer $script:Root.Full -DaysBefore 300 -DaysValid 700
        $cur2 = New-TestCertificate -Subject 'CN=Example-Sub-CA2' -Signer $script:Root.Full -DaysBefore 50 -DaysValid 700 -PreviousHashHex $old.Public.Thumbprint
        $ca2 = $script:CaObj | Select-Object *; $ca2.Certificates = @($cur2.Public)
        $e = @((& $script:Merge $false @((& $script:Aia $old.Public)) $ca2) | Where-Object { $_.Thumbprint -eq $old.Public.Thumbprint })[0]
        $e.CAName | Should -Be 'Example-Sub-CA2'
        $e.AssociationBasis | Should -Match 'previous CA certificate'
        $e.AssociationBasis | Should -Not -Match 'has the CA''s name'
        $e.Lifecycle | Should -Be 'Historical'
    }
    It 'ties a certificate with the CA''s key by that key, also under the CA''s sanitised directory name' {
        $ca3 = $script:CaObj | Select-Object *; $ca3.Name = 'Example, Sub+CA2'; $ca3.CommonName = 'Example!002c Sub!002bCA2'
        $renew = New-TestCertificate -Subject 'CN=Example-Sub-CA2' -Signer $script:Root.Full -Key $script:Cur.Key -DaysBefore 20 -DaysValid 700
        $all = InModuleScope MspkiHealthCheck -Parameters @{ Ca = $ca3; Ad = @([pscustomobject]@{ Certificate = $renew.Public; Source = 'AD:AIA'; ObjectName = 'Example!002c Sub!002bCA2' }) } {
            param($Ca, $Ad) [void](Initialize-MspkiRun); @(Merge-MspkiCACertificate -EnterpriseCAs @($Ca) -CAProperties @{} -AdEntries $Ad) }
        $e = @($all | Where-Object { $_.Thumbprint -eq $renew.Public.Thumbprint })[0]
        $e.CAName | Should -Be 'Example, Sub+CA2'
        $e.AssociationBasis | Should -Match 'same public key'
        $e.InAIA | Should -BeTrue
    }
    It 'never uses an object''s name as the basis of a tie (the code)' {
        $t = [IO.File]::ReadAllText((Join-Path $PSScriptRoot '..\src\Discovery\CACertificates.ps1'))
        $t | Should -Not -Match 'has the CA''''s name'
    }
}
