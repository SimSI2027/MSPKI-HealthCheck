# FIX-5 C1: the old toolkit's remaining views as engine data and report sections (docs/PARITY.md): the addresses of a run with each layer's
# result (PW-3, PW-4: Inventory.EndpointTable, endpoints.csv, report "Addresses the run found"), this computer's certificates (PW-6:
# Inventory.LocalCertificates, local-certificates.csv, report "This computer's certificates"), which right unlocks which check (PW-8:
# src/Knowledge/Rights.psd1, report "Which right unlocks which check") and the CA certificates as .cer files in the run folder (PW-1).
# Red before the change (the functions did not exist), then green. Generic names only.
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:Inv = [pscustomobject]@{
        Leads = @(
            [pscustomobject]@{ Id = 'L0001'; Kind = 'CDP'; Url = 'http://pki.corp.example.test/pki/Example-Sub-CA2.crl'; Host = 'pki.corp.example.test'; Scope = 'Local'; Variants = @('http://pki.corp.example.test/pki/Example-Sub-CA2.crl'); Origins = @('certificate CN=Example-Sub-CA2'); RelatedCAs = @('Example-Sub-CA2'); Sources = @('Cert:AA:CDP') },
            [pscustomobject]@{ Id = 'L0002'; Kind = 'OCSP'; Url = 'http://root-ca01.corp.example.test/ocsp'; Host = 'root-ca01.corp.example.test'; Scope = 'Local'; Variants = @('http://root-ca01.corp.example.test/ocsp'); Origins = @('CA Example-Sub-CA2 (URL settings)'); RelatedCAs = @('Example-Sub-CA2'); Sources = @('CA:Example-Sub-CA2:CertAiaOcspUrls') },
            [pscustomobject]@{ Id = 'L0003'; Kind = 'AIA'; Url = 'http://elsewhere.example.test/x.crt'; Host = 'elsewhere.example.test'; Scope = 'External'; Variants = @('http://elsewhere.example.test/x.crt'); Origins = @('a certificate'); RelatedCAs = @(); Sources = @('Cert:BB:AIA') })
    }
    $script:Fs = InModuleScope MspkiHealthCheck {
        @((New-MspkiFinding -Stage 'Probe' -Category 'CDP' -Target 'pki.corp.example.test' -Endpoint 'http://pki.corp.example.test/pki/Example-Sub-CA2.crl' -Status 'Pass' -StatusCode 'OK' -Sources 't' -Message 'read' -Layers @{ DnsStatus = 'Pass'; TcpStatus = 'Pass'; HttpStatus = 'Pass'; ContentStatus = 'Pass' }),
          (New-MspkiFinding -Stage 'Probe' -Category 'OCSP' -Target 'root-ca01.corp.example.test' -Endpoint 'http://root-ca01.corp.example.test/ocsp' -Status 'Fail' -StatusCode 'SERVICE_FAILING' -Sources 't' -Message 'answers HTTP 503' -Layers @{ DnsStatus = 'Pass'; TcpStatus = 'Pass'; HttpStatus = 'Fail' })) }
}

Describe 'PW-3, PW-4: the addresses of a run' {
    It 'has one row per address with where it was found, whether it was contacted and each layer''s result' {
        $t = InModuleScope MspkiHealthCheck -Parameters @{ I = $script:Inv; F = $script:Fs } { param($I, $F) Get-MspkiEndpointTable -Inventory $I -Findings $F }
        @($t.Rows).Count | Should -Be 3
        $cdp = @($t.Rows | Where-Object { $_.Kind -eq 'CDP' })[0]
        $cdp.Contacted | Should -BeTrue; $cdp.Dns | Should -Be 'Pass'; $cdp.Content | Should -Be 'Pass'; $cdp.Result | Should -Be 'Pass'
        $cdp.FoundIn | Should -Match 'Example-Sub-CA2'
        $o = @($t.Rows | Where-Object { $_.Kind -eq 'OCSP' })[0]
        $o.Http | Should -Be 'Fail'; $o.Result | Should -Be 'Fail'; $o.StatusCode | Should -Be 'SERVICE_FAILING'; @($o.FindingIds).Count | Should -Be 1
        $x = @($t.Rows | Where-Object { $_.Kind -eq 'AIA' })[0]
        $x.Contacted | Should -BeFalse; $x.Result | Should -Be 'Not checked'
        $t.Counts.Addresses | Should -Be 3; $t.Counts.Contacted | Should -Be 2; $t.Counts.Failing | Should -Be 1
    }
    It 'writes endpoints.csv rows in plain words' {
        $csv = InModuleScope MspkiHealthCheck -Parameters @{ I = $script:Inv; F = $script:Fs } { param($I, $F) ConvertTo-MspkiEndpointCsv -Table (Get-MspkiEndpointTable -Inventory $I -Findings $F) }
        ($csv -split "`r`n")[0] | Should -Match '^"Kind","Address","Host","Scope","Found in","CAs","Contacted by this run","DNS","TCP","TLS","HTTP or LDAP","Content","Result","Status code","Findings"$'
        $csv | Should -Match '"OCSP responder","http://root-ca01.corp.example.test/ocsp"'
    }
    It 'is a section of report.html, also for an older result without the table (rebuilt from the leads)' {
        $h = InModuleScope MspkiHealthCheck -Parameters @{ I = $script:Inv; F = $script:Fs } { param($I, $F) New-MspkiHtmlEndpoints -Inventory $I -Findings $F }
        $h | Should -Match '<section id="endpoints"><h2>Addresses the run found</h2>'
        $h | Should -Match 'root-ca01.corp.example.test/ocsp'
    }
}

Describe 'PW-6: this computer''s certificates' {
    BeforeAll {
        $script:Graph = [pscustomobject]@{
            Entities = @(
                [pscustomobject]@{ Id = 'localcert:aa11'; Type = 'LocalCertificate'; Name = 'CN=web01'; Properties = [pscustomobject]@{ Subject = 'CN=web01.corp.example.test'; Issuer = 'CN=Example-Sub-CA2'; NotBefore = '2026-01-01T00:00:00Z'; NotAfter = '2026-12-20T00:00:00Z'; Template = 'Example-TLSWebServer'; Stores = @('LocalMachine\My'); Origin = 'autoenrollment'; DnsNames = @('web01.corp.example.test') } },
                [pscustomobject]@{ Id = 'localcert:bb22'; Type = 'LocalCertificate'; Name = 'CN=old'; Properties = [pscustomobject]@{ Subject = 'CN=old'; Issuer = 'CN=Example-Sub-CA'; NotBefore = '2024-01-01T00:00:00Z'; NotAfter = '2025-01-01T00:00:00Z'; Template = 'User'; Stores = @('CurrentUser\My'); Origin = '' } },
                [pscustomobject]@{ Id = 'cacert:cc33'; Type = 'CACertificate'; Name = 'CN=Example-Sub-CA2'; Properties = [pscustomobject]@{} },
                [pscustomobject]@{ Id = 'ca:sub-ca02\example-sub-ca2'; Type = 'CA'; Name = 'Example-Sub-CA2'; Properties = [pscustomobject]@{} })
            Relations = @(
                [pscustomobject]@{ From = 'localcert:aa11'; Type = 'issuedBy'; To = 'cacert:cc33' },
                [pscustomobject]@{ From = 'cacert:cc33'; Type = 'certificateOf'; To = 'ca:sub-ca02\example-sub-ca2' })
        }
    }
    It 'lists the certificates with the CA that issued them, soonest expiry first; no private key data' {
        $l = InModuleScope MspkiHealthCheck -Parameters @{ G = $script:Graph } { param($G) Get-MspkiLocalCertificateList -Graph $G -Now ([DateTime]'2026-12-01T00:00:00Z') }
        @($l.Rows).Count | Should -Be 2
        $l.Rows[0].Subject | Should -Be 'CN=old'; $l.Rows[0].Expired | Should -BeTrue
        $l.Rows[1].IssuedBy | Should -Be 'Example-Sub-CA2'; $l.Rows[1].DaysLeft | Should -Be 19; $l.Rows[1].Template | Should -Be 'Example-TLSWebServer'
        $l.Counts.Expired | Should -Be 1; $l.Counts.Expiring30 | Should -Be 1; $l.Counts.FromDiscoveredCa | Should -Be 1
        ($l.Rows | ConvertTo-Json -Depth 3) | Should -Not -Match '(?i)private|key'
    }
    It 'writes local-certificates.csv and a report section' {
        $r = InModuleScope MspkiHealthCheck -Parameters @{ G = $script:Graph } { param($G)
            $l = Get-MspkiLocalCertificateList -Graph $G
            [pscustomobject]@{ Csv = (ConvertTo-MspkiLocalCertificateCsv -List $l); Html = (New-MspkiHtmlLocalCertificates -Inventory ([pscustomobject]@{ LocalCertificates = $l })) } }
        ($r.Csv -split "`r`n")[0] | Should -Match '^"Subject","Issued by \(CA\)"'
        $r.Html | Should -Match '<section id="local-certificates">'
        $r.Html | Should -Match 'Example-TLSWebServer'
    }
}

Describe 'PW-8: which right unlocks which check' {
    It 'has a row for every check of the coverage model, and "No" exactly for the checks only an administrator can complete' {
        $data = Import-PowerShellDataFile -LiteralPath (Join-Path $script:RepoRoot 'src\Knowledge\Rights.psd1')
        $ids = @($data.Checks | ForEach-Object { [string]$_.Id })
        $cov = InModuleScope MspkiHealthCheck -Parameters @{ P = (Join-Path $script:FixturePath 'demo-results-v2.json') } { param($P) (ConvertFrom-MspkiResultsDocument -Document (ConvertFrom-MspkiJson -Text ([IO.File]::ReadAllText($P)))).Coverage }
        foreach ($c in @($cov.Areas | ForEach-Object { $_.Checks })) { $ids | Should -Contain ([string]$c.Id) }
        @($data.Checks | Where-Object { $_.NormalUser -eq 'No' } | ForEach-Object { $_.Id } | Sort-Object) | Should -Be @('issued', 'revocation.caside', 'security.caside', 'services.ndesdb')
        foreach ($c in $data.Checks) { $c.Right | Should -Not -BeNullOrEmpty; $c.WhoByDefault | Should -Not -BeNullOrEmpty }
    }
    It 'is a section of report.html with this run''s state per check' {
        $h = InModuleScope MspkiHealthCheck { New-MspkiHtmlRights -Findings @() -RunInfo ([pscustomobject]@{ UserContext = 'CORP\std-user'; IsAdmin = $false }) -Inventory $null }
        $h | Should -Match '<section id="rights"><h2>Which right unlocks which check</h2>'
        $h | Should -Match 'CORP\\std-user \(not an administrator\)'
        $h | Should -Not -Match 'D19|owner decision'
    }
}

Describe 'PW-1: the CA certificates as files in the run folder' {
    It 'writes the public certificate as DER .cer inside the output folder only, and nothing that is not a .cer' {
        $c = New-TestCertificate -Subject 'CN=Example-Sub-CA2'
        $o = Join-Path $TestDrive 'out-pw1'; New-Item -ItemType Directory $o | Out-Null
        $r = InModuleScope MspkiHealthCheck -Parameters @{ O = $o; C = $c.Public } { param($O, $C)
            Set-MspkiOutputFolder -Path $O
            Write-MspkiOutputCertificate -Path (Join-Path $O 'ca-certificate-Example-Sub-CA2-1234.cer') -Certificate $C
            $bad = $null; try { Write-MspkiOutputCertificate -Path (Join-Path $O 'x.txt') -Certificate $C } catch { $bad = $_.Exception.Message }
            $out = $null; try { Write-MspkiOutputCertificate -Path (Join-Path $env:TEMP 'pw1-outside.cer') -Certificate $C } catch { $out = $_.Exception.Message }
            [pscustomobject]@{ Bad = $bad; Outside = $out } }
        $bytes = [IO.File]::ReadAllBytes((Join-Path $o 'ca-certificate-Example-Sub-CA2-1234.cer'))
        ($bytes -join ',') | Should -Be (([byte[]]$c.Public.RawData) -join ',')
        $r.Bad | Should -Match '\.cer'
        $r.Outside | Should -Not -BeNullOrEmpty
        Test-Path (Join-Path $env:TEMP 'pw1-outside.cer') | Should -BeFalse
    }
}
