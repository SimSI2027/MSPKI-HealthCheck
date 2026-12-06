# BUILD-3 F3: "Decommission readiness" of a CA from the data the run already has: valid certificates it issued (issued-certificate
# inventory), CA certificates it issued, templates only it publishes, this computer's certificates from it, services that depend on it or run
# on its host, directory entries that name it, and what could not be checked; a plain verdict. Read-only and honest about coverage.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:Now = [datetime]::new(2026, 12, 2, 0, 0, 0, [DateTimeKind]::Utc)
    $script:Info = { param($subject, $ski, $aki, $na, [bool]$self = $false) [pscustomobject]@{ Subject = $subject; SubjectKeyId = $ski; AuthorityKeyId = $aki; NotAfter = $na; SelfIssued = $self } }
    $script:Inv = {
        param([bool]$IssuedRead = $true, [int]$Valid = 3)
        $sum = [pscustomobject]@{ Total = 5; Issued = 4; Revoked = 1; Expired = 1; Valid = $Valid; LatestValidNotAfter = '2028-07-21T02:55:37Z'
            ValidByTemplate = @([pscustomobject]@{ Template = 'Example-RDPServerAuth'; Count = $Valid; LatestNotAfter = '2028-07-21T02:55:37Z' }) }
        [pscustomobject]@{
            EnterpriseCAs = @(
                [pscustomobject]@{ Name = 'Example-Sub-CA'; DnsHostName = 'sub-ca01.corp.example.test'; DistinguishedName = 'CN=Example-Sub-CA,CN=Enrollment Services,CN=Public Key Services,CN=Services,CN=Configuration,DC=corp,DC=example,DC=test'
                    Templates = @('Example-RDPServerAuth', 'WebServer'); EnrollmentServers = @([pscustomobject]@{ Url = 'https://ces01.corp.example.test/Example-Sub-CA_CES_Kerberos/service.svc/CES'; AuthName = 'Kerberos' }) }
                [pscustomobject]@{ Name = 'Example-Root-CA'; DnsHostName = 'root-ca01.corp.example.test'; DistinguishedName = 'CN=Example-Root-CA,CN=Enrollment Services,CN=Public Key Services,CN=Services,CN=Configuration,DC=corp,DC=example,DC=test'; Templates = @('SubCA'); EnrollmentServers = @() }
                [pscustomobject]@{ Name = 'Example-Sub-CA2'; DnsHostName = 'sub-ca02.corp.example.test'; DistinguishedName = 'CN=Example-Sub-CA2,CN=Enrollment Services,CN=Public Key Services,CN=Services,CN=Configuration,DC=corp,DC=example,DC=test'; Templates = @('WebServer'); EnrollmentServers = @() })
            CACertificates = @(
                [pscustomobject]@{ CAName = 'Example-Root-CA'; Thumbprint = 'AA'; InAIA = $true; InNTAuth = $true; InCertificationAuthorities = $true; Info = (& $script:Info 'CN=Example-Root-CA' 'R1' '' '2031-06-02T00:00:00Z' $true) }
                [pscustomobject]@{ CAName = 'Example-Sub-CA'; Thumbprint = 'BB'; InAIA = $true; InNTAuth = $true; InCertificationAuthorities = $false; Info = (& $script:Info 'CN=Example-Sub-CA' 'S1' 'R1' '2028-07-20T00:00:00Z') })
            CdpObjects = @([pscustomobject]@{ CAName = 'Example-Sub-CA'; DistinguishedName = 'CN=Example-Sub-CA,CN=sub-ca01,CN=CDP,CN=Public Key Services,CN=Services,CN=Configuration,DC=corp,DC=example,DC=test' })
            Kra = @([pscustomobject]@{ Name = 'Example-Sub-CA'; DistinguishedName = 'CN=Example-Sub-CA,CN=KRA,CN=Public Key Services,CN=Services,CN=Configuration,DC=corp,DC=example,DC=test' })
            TemplateMatrix = [pscustomobject]@{ Templates = @(
                    [pscustomobject]@{ Name = 'Example-RDPServerAuth'; Cells = @([pscustomobject]@{ CA = 'Example-Sub-CA'; State = 'Confirmed' }, [pscustomobject]@{ CA = 'Example-Sub-CA2'; State = 'None' }) }
                    [pscustomobject]@{ Name = 'WebServer'; Cells = @([pscustomobject]@{ CA = 'Example-Sub-CA'; State = 'Confirmed' }, [pscustomobject]@{ CA = 'Example-Sub-CA2'; State = 'Confirmed' }) }) }
            LocalCertificates = [pscustomobject]@{ Rows = @([pscustomobject]@{ Subject = 'CN=web01.corp.example.test'; IssuedBy = 'Example-Sub-CA'; Expired = $false; Stores = 'Cert:\LocalMachine\My'; Template = 'Example-RDPServerAuth'; NotAfter = '2027-02-03T00:00:00Z' }) }
            IssuedCertificates = $(if ($IssuedRead) { [pscustomobject]@{ CAs = @([pscustomobject]@{ CA = 'Example-Sub-CA'; Status = 'Read'; Summary = $sum }, [pscustomobject]@{ CA = 'Example-Sub-CA2'; Status = 'Read'; Summary = [pscustomobject]@{ Valid = 0; LatestValidNotAfter = ''; ValidByTemplate = @() } }) } } else { $null })
        }
    }
    $script:Ocsp = New-MspkiFinding -Category 'OCSP' -Target 'root-ca01.corp.example.test' -Endpoint 'http://root-ca01.corp.example.test/ocsp' -RelatedCA 'Example-Sub-CA, Example-Sub-CA2' -Status 'Pass' -StatusCode 'OK' -Sources 'x' -Message 'The OCSP responder answers.'
    $script:Run = { param($Inv, [string[]]$Names = @()) InModuleScope MspkiHealthCheck -Parameters @{ I = $Inv; F = @($script:Ocsp); N = $Names; T = $script:Now } { param($I, $F, $N, $T) Get-MspkiDecommissionReadiness -Inventory $I -Findings $F -CAName $N -Now $T } }
}

Describe 'F3: decommission readiness' {
    It 'a CA in use is "not ready", with every kind of blocking dependency named' {
        $r = & $script:Run (& $script:Inv)
        $c = @($r.CAs | Where-Object { $_.CA -eq 'Example-Sub-CA' })[0]
        $c.Verdict | Should -Be 'NotReady'
        $kinds = @($c.Items | ForEach-Object Kind | Select-Object -Unique)
        foreach ($k in 'ValidCertificates', 'TemplatesOnlyHere', 'LocalCertificates', 'Services', 'DirectoryEntries') { $kinds | Should -Contain $k }
        (@($c.Items | Where-Object Kind -eq 'ValidCertificates')[0].Detail) | Should -Match 'Example-RDPServerAuth 3'
        (@($c.Items | Where-Object Kind -eq 'TemplatesOnlyHere')[0].Detail) | Should -Be 'Example-RDPServerAuth'
        @($c.Items | Where-Object { $_.Kind -eq 'Services' -and $_.Name -clike '*(CES,*' }).Count | Should -Be 1
        @($c.Items | Where-Object { $_.Kind -eq 'DirectoryEntries' -and $_.Detail -match 'Keep it until 2028-07-21' }).Count | Should -BeGreaterThan 0
        @($c.Items | Where-Object { $_.Kind -eq 'DirectoryEntries' -and $_.Blocking }).Count | Should -Be 0
    }
    It 'the root names its issued sub CA, and the responder on its host that serves other CAs' {
        $c = @((& $script:Run (& $script:Inv)).CAs | Where-Object { $_.CA -eq 'Example-Root-CA' })[0]
        $c.Verdict | Should -Be 'NotReady'
        @($c.Items | Where-Object { $_.Kind -eq 'IssuedCA' -and $_.Name -eq 'Example-Sub-CA' }).Count | Should -Be 1
        @($c.Items | Where-Object { $_.Kind -eq 'Services' -and $_.Name -like 'Online Responder on this CA*' }).Count | Should -Be 1
    }
    It 'a CA with nothing blocking is "ready except" its directory clean-up' {
        $c = @((& $script:Run (& $script:Inv)).CAs | Where-Object { $_.CA -eq 'Example-Sub-CA2' })[0]
        @($c.Items | Where-Object Blocking | Where-Object { $_.Kind -ne 'Services' }).Count | Should -Be 0
    }
    It 'without the issued-certificate inventory it says what could not be checked and never "nothing found"' {
        $r = & $script:Run (& $script:Inv -IssuedRead $false)
        foreach ($c in $r.CAs) {
            $c.Verdict | Should -Not -Be 'NothingFound'
            # FIX-6 (AUDIT-6B A6B-23): no "ready" wording without the inventory: Not known, unless something already blocks.
            $c.Verdict | Should -BeIn @('NotReady', 'NotKnown')
            if ($c.Verdict -eq 'NotKnown') { $c.VerdictText | Should -Match '^Not known: the certificates it issued were not read' }
            ($c.NotChecked -join ' ') | Should -Match 'issued-certificate inventory was not asked for'
        }
    }
    It 'FIX-6 (AUDIT-6B A6B-23): a CA with nothing blocking whose issued certificates were not read is "Not known", never "ready"' {
        $inv = [pscustomobject]@{
            EnterpriseCAs = @([pscustomobject]@{ Name = 'Example-Lone-CA'; DnsHostName = 'lone-ca.corp.example.test'; DistinguishedName = 'CN=Example-Lone-CA,CN=Enrollment Services,CN=Public Key Services,CN=Services,CN=Configuration,DC=corp,DC=example,DC=test'; Templates = @(); EnrollmentServers = @() })
            CACertificates = @(); CdpObjects = @(); Kra = @(); TemplateMatrix = [pscustomobject]@{ Templates = @() }; LocalCertificates = [pscustomobject]@{ Rows = @() }; IssuedCertificates = $null }
        $c = @((InModuleScope MspkiHealthCheck -Parameters @{ I = $inv; T = $script:Now } { param($I, $T) Get-MspkiDecommissionReadiness -Inventory $I -Findings @() -Now $T }).CAs)[0]
        @($c.Items | Where-Object Blocking).Count | Should -Be 0
        $c.Verdict | Should -Be 'NotKnown'
        $c.VerdictText | Should -Match '^Not known: the certificates it issued were not read'
        $c.Meaning | Should -Not -Match 'Nothing found that this CA must keep serving'
    }
    It 'limits the result to the CA names asked for' {
        $r = & $script:Run (& $script:Inv) @('example-sub-ca2')
        @($r.CAs).Count | Should -Be 1
        $r.CAs[0].CA | Should -Be 'Example-Sub-CA2'
        $r.Requested | Should -Be 'example-sub-ca2'
    }
    It 'writes a CSV row per item and a report section with the verdict' {
        $r = & $script:Run (& $script:Inv)
        $csv = InModuleScope MspkiHealthCheck -Parameters @{ R = $r } { param($R) ConvertTo-MspkiDecommissionCsv -Readiness $R }
        $rows = @($csv | ConvertFrom-Csv)
        $rows.Count | Should -BeGreaterThan 10
        @($rows[0].PSObject.Properties.Name) | Should -Be @('CA', 'Verdict', 'Kind', 'Item', 'Detail', 'Blocks retirement')
        $html = InModuleScope MspkiHealthCheck -Parameters @{ I = [pscustomobject]@{ DecommissionReadiness = $r } } { param($I) New-MspkiHtmlDecommission -Inventory $I }
        $html | Should -Match '<section id="decommission"><h2>Decommission readiness</h2>'
        $html | Should -Match 'Not ready'
        $html | Should -Match 'blocks retirement'
        $old = InModuleScope MspkiHealthCheck { New-MspkiHtmlDecommission -Inventory ([pscustomobject]@{}) }
        $old | Should -Match 'Not in this result'
    }
}

Describe 'F3: the issued-certificate summary counts what is still valid' {
    It 'counts valid certificates by template with the latest expiry, excluding revoked and expired ones' {
        $rows = @(
            [pscustomobject]@{ Status = 'Issued'; Template = 'A'; Requester = 'x'; NotAfter = '2027-01-01T00:00:00Z' }
            [pscustomobject]@{ Status = 'Issued'; Template = 'A'; Requester = 'x'; NotAfter = '2028-01-01T00:00:00Z' }
            [pscustomobject]@{ Status = 'Revoked'; Template = 'A'; Requester = 'x'; NotAfter = '2029-01-01T00:00:00Z' }
            [pscustomobject]@{ Status = 'Issued'; Template = 'B'; Requester = 'x'; NotAfter = '2026-01-01T00:00:00Z' })
        $s = InModuleScope MspkiHealthCheck -Parameters @{ R = $rows; T = $script:Now } { param($R, $T) Get-MspkiIssuedCertificateSummary -Rows $R -Now $T }
        $s.Valid | Should -Be 2
        $s.LatestValidNotAfter | Should -Be '2028-01-01T00:00:00Z'
        @($s.ValidByTemplate).Count | Should -Be 1
        $s.ValidByTemplate[0].Template | Should -Be 'A'
        $s.ValidByTemplate[0].Count | Should -Be 2
    }
}
