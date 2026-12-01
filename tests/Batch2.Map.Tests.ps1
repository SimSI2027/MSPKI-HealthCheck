# Batch 2 item 3: map honesty. Guessed CEP/CES addresses that never answered are not "Addresses the CAs publish": they sit in one dashed,
# collapsed "Candidates (not confirmed)" group with the reason. A host is a "Web host" only when a web server answered on it, and the
# "Published addresses" tile does not count guesses. example.test only.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $gui = Join-Path $script:RepoRoot 'src\Gui'
    foreach ($f in @('GuiModel.ps1', 'GuiView.ps1', 'GuiEntity.ps1', 'GuiMap.ps1', 'GuiMission.ps1')) { . (Join-Path $gui $f) }
    # Two CAs. The root's host runs a web server (an HTTP answer seen there); the issuing CA's host has none. Three CES/CEP addresses were
    # only constructed on the issuing CA's host and never answered; one CEP address constructed on the root's host answered.
    $script:Graph = ConvertFrom-MspkiJson -Text @'
{ "Entities": [
    { "Id": "forest:corp.example.test", "Type": "Forest", "Name": "corp.example.test", "Properties": {} },
    { "Id": "ca:ca01.corp.example.test\\example root ca", "Type": "CA", "Name": "Example Root CA", "Properties": { "CAType": "EnterpriseRoot" } },
    { "Id": "ca:ca02.corp.example.test\\example issuing ca", "Type": "CA", "Name": "Example Issuing CA", "Properties": { "CAType": "EnterpriseSubordinate" } },
    { "Id": "endpoint:ldap:///cn=example issuing ca,cn=cdp", "Type": "Endpoint", "Name": "ldap:///CN=Example Issuing CA,CN=CDP", "Properties": { "Url": "ldap:///CN=Example Issuing CA,CN=CDP", "Kinds": ["CDP"] } },
    { "Id": "endpoint:web://ca02.corp.example.test/ces_kerberos/service.svc", "Type": "Endpoint", "Name": "https://ca02.corp.example.test/CES_Kerberos/service.svc", "Properties": { "Url": "https://ca02.corp.example.test/CES_Kerberos/service.svc", "Kinds": ["CES"] } },
    { "Id": "endpoint:web://ca02.corp.example.test/ces_certificate/service.svc", "Type": "Endpoint", "Name": "https://ca02.corp.example.test/CES_Certificate/service.svc", "Properties": { "Url": "https://ca02.corp.example.test/CES_Certificate/service.svc", "Kinds": ["CES"] } },
    { "Id": "endpoint:web://ca02.corp.example.test/cep_kerberos/service.svc", "Type": "Endpoint", "Name": "https://ca02.corp.example.test/CEP_Kerberos/service.svc", "Properties": { "Url": "https://ca02.corp.example.test/CEP_Kerberos/service.svc", "Kinds": ["CEP"] } },
    { "Id": "endpoint:web://ca01.corp.example.test/cep_kerberos/service.svc", "Type": "Endpoint", "Name": "https://ca01.corp.example.test/CEP_Kerberos/service.svc", "Properties": { "Url": "https://ca01.corp.example.test/CEP_Kerberos/service.svc", "Kinds": ["CEP"] } },
    { "Id": "endpoint:web://ca02.corp.example.test/certenroll/example issuing ca.crl", "Type": "Endpoint", "Name": "http://ca02.corp.example.test/CertEnroll/Example Issuing CA.crl", "Properties": { "Url": "http://ca02.corp.example.test/CertEnroll/Example Issuing CA.crl", "Kinds": ["CDP"] } },
    { "Id": "host:ca01.corp.example.test", "Type": "Host", "Name": "ca01.corp.example.test", "Properties": { "HttpServer": "Microsoft-IIS/10.0" } },
    { "Id": "host:ca02.corp.example.test", "Type": "Host", "Name": "ca02.corp.example.test", "Properties": {} }
  ],
  "Observations": [
    { "EntityId": "endpoint:ldap:///cn=example issuing ca,cn=cdp", "Kind": "Seen", "Source": "LDAP", "Location": "x", "Confidence": "Confirmed", "Detail": "CRL", "Timestamp": "2026-11-22T00:00:00Z" },
    { "EntityId": "endpoint:web://ca02.corp.example.test/ces_kerberos/service.svc", "Kind": "Referenced", "Source": "Constructed", "Location": "x", "Confidence": "Inferred", "Detail": "CES", "Timestamp": "2026-11-22T00:00:00Z" },
    { "EntityId": "endpoint:web://ca02.corp.example.test/ces_certificate/service.svc", "Kind": "Referenced", "Source": "Constructed", "Location": "x", "Confidence": "Inferred", "Detail": "CES", "Timestamp": "2026-11-22T00:00:00Z" },
    { "EntityId": "endpoint:web://ca02.corp.example.test/cep_kerberos/service.svc", "Kind": "Referenced", "Source": "Constructed", "Location": "x", "Confidence": "Inferred", "Detail": "CEP", "Timestamp": "2026-11-22T00:00:00Z" },
    { "EntityId": "endpoint:web://ca01.corp.example.test/cep_kerberos/service.svc", "Kind": "Referenced", "Source": "Constructed", "Location": "x", "Confidence": "Inferred", "Detail": "CEP", "Timestamp": "2026-11-22T00:00:00Z" },
    { "EntityId": "endpoint:web://ca01.corp.example.test/cep_kerberos/service.svc", "Kind": "Seen", "Source": "HTTP", "Location": "x", "Confidence": "Inferred", "Detail": "HTTP 200", "Timestamp": "2026-11-22T00:00:00Z" },
    { "EntityId": "endpoint:web://ca02.corp.example.test/certenroll/example issuing ca.crl", "Kind": "Referenced", "Source": "Certificate", "Location": "x", "Confidence": "Confirmed", "Detail": "CDP", "Timestamp": "2026-11-22T00:00:00Z" }
  ],
  "Relations": [
    { "From": "ca:ca02.corp.example.test\\example issuing ca", "Type": "references", "To": "endpoint:ldap:///cn=example issuing ca,cn=cdp", "Sources": ["AD:CDP"], "Confidence": "Referenced" },
    { "From": "ca:ca02.corp.example.test\\example issuing ca", "Type": "references", "To": "endpoint:web://ca02.corp.example.test/ces_kerberos/service.svc", "Sources": ["Constructed:CAHost"], "Confidence": "Referenced" },
    { "From": "ca:ca02.corp.example.test\\example issuing ca", "Type": "references", "To": "endpoint:web://ca02.corp.example.test/ces_certificate/service.svc", "Sources": ["Constructed:CAHost"], "Confidence": "Referenced" },
    { "From": "ca:ca02.corp.example.test\\example issuing ca", "Type": "references", "To": "endpoint:web://ca02.corp.example.test/cep_kerberos/service.svc", "Sources": ["Constructed:CAHost"], "Confidence": "Referenced" },
    { "From": "ca:ca01.corp.example.test\\example root ca", "Type": "references", "To": "endpoint:web://ca01.corp.example.test/cep_kerberos/service.svc", "Sources": ["Constructed:CAHost"], "Confidence": "Referenced" },
    { "From": "ca:ca02.corp.example.test\\example issuing ca", "Type": "references", "To": "endpoint:web://ca02.corp.example.test/certenroll/example issuing ca.crl", "Sources": ["Cert:AB:CDP"], "Confidence": "Confirmed" },
    { "From": "endpoint:web://ca02.corp.example.test/ces_kerberos/service.svc", "Type": "hostedOn", "To": "host:ca02.corp.example.test", "Sources": ["URL"], "Confidence": "Referenced" },
    { "From": "endpoint:web://ca02.corp.example.test/ces_certificate/service.svc", "Type": "hostedOn", "To": "host:ca02.corp.example.test", "Sources": ["URL"], "Confidence": "Referenced" },
    { "From": "endpoint:web://ca02.corp.example.test/cep_kerberos/service.svc", "Type": "hostedOn", "To": "host:ca02.corp.example.test", "Sources": ["URL"], "Confidence": "Referenced" },
    { "From": "endpoint:web://ca01.corp.example.test/cep_kerberos/service.svc", "Type": "hostedOn", "To": "host:ca01.corp.example.test", "Sources": ["URL"], "Confidence": "Referenced" },
    { "From": "endpoint:web://ca02.corp.example.test/certenroll/example issuing ca.crl", "Type": "hostedOn", "To": "host:ca02.corp.example.test", "Sources": ["URL"], "Confidence": "Referenced" }
  ] }
'@
    $script:Ix = New-MspkiGuiGraphIndex -Graph $script:Graph -Findings @()
    $script:Model = Get-MspkiGuiMapModel -Index $script:Ix
    $script:NodeOf = { param([string]$Id) @($script:Model.Nodes | Where-Object { $_.Id -eq $Id })[0] }
}

Describe 'Item 3: guessed addresses are candidates, not published addresses' {
    It 'never puts a guessed address that did not answer in the column of published addresses' {
        $eps = @($script:Model.Nodes | Where-Object { $_.Kind -eq 'Endpoint' } | ForEach-Object { [string]$_.Id })
        $eps | Should -Not -Contain 'endpoint:web://ca02.corp.example.test/ces_kerberos/service.svc'
        $eps | Should -Not -Contain 'endpoint:web://ca02.corp.example.test/ces_certificate/service.svc'
        $eps | Should -Not -Contain 'endpoint:web://ca02.corp.example.test/cep_kerberos/service.svc'
        # A published LDAP CDP stays; a constructed address that answered is a real service and stays too.
        $eps | Should -Contain 'endpoint:ldap:///cn=example issuing ca,cn=cdp'
        $eps | Should -Contain 'endpoint:web://ca01.corp.example.test/cep_kerberos/service.svc'
    }

    It 'groups them in one dashed, collapsed "Candidates (not confirmed)" node with the reason and every address' {
        $c = & $script:NodeOf 'candidates'
        $c | Should -Not -BeNullOrEmpty
        $c.Label | Should -Be 'Candidates (not confirmed)'
        $c.Candidate | Should -BeTrue
        $c.Expandable | Should -BeFalse
        @($c.Members).Count | Should -Be 3
        # GUI-2 (A5-31): the second line is short so that it is never cut; the kinds are in the full name (the tooltip).
        $c.Sub | Should -Be '3 guessed addresses, none answered'
        $c.FullName | Should -Be 'Candidates (not confirmed): 3 guessed CEP/CES addresses, none answered'
        $c.Explain | Should -Match 'Not published by any CA'
        $c.Explain | Should -Match 'None of these 3 addresses answered'
        $c.Explain | Should -Match ([regex]::Escape('https://ca02.corp.example.test/CES_Kerberos/service.svc'))
        $l = @($script:Model.Links | Where-Object { $_.To -eq 'candidates' })
        $l.Count | Should -Be 1
        $l[0].Kind | Should -Be 'candidate'
        $l[0].Text | Should -Match 'does not name these addresses'
    }

    It 'puts the candidates group at the bottom of its column, apart from the published addresses' {
        $m = Get-MspkiGuiMapModel -Index $script:Ix
        [void](Set-MspkiGuiMapOrder -Model $m)
        $c = @($m.Nodes | Where-Object { $_.Id -eq 'candidates' })[0]
        $col = @($m.Nodes | Where-Object { [int]$_.Layer -eq [int]$c.Layer })
        [int]$c.Order | Should -Be (($col | ForEach-Object { [int]$_.Order } | Measure-Object -Maximum).Maximum)
    }

    It 'calls a host a "Web host" only when a web server answered on it' {
        (& $script:NodeOf 'host:ca01.corp.example.test').Sub | Should -Be 'Web host'
        (& $script:NodeOf 'host:ca02.corp.example.test').Sub | Should -Be 'Host'
    }

    It 'does not count guessed addresses as published addresses on the Overview tile' {
        $inv = [pscustomobject]@{ AdRead = $true; EnterpriseCAs = @(); Leads = @(
                [pscustomobject]@{ Url = 'ldap:///CN=Example Issuing CA,CN=CDP'; Sources = @('AD:CDP') },
                [pscustomobject]@{ Url = 'https://ca02.corp.example.test/CES_Kerberos/service.svc'; Sources = @('Constructed:CAHost') },
                [pscustomobject]@{ Url = 'https://ca02.corp.example.test/CEP_Kerberos/service.svc'; Sources = @('Constructed:CAHost') }) }
        $s = Get-MspkiGuiSummary -RunInfo ([pscustomobject]@{ Completed = $true }) -Inventory $inv -Findings @()
        $t = @($s.Kpis | Where-Object { $_.Label -eq 'Published addresses' })[0]
        [int]$t.Value | Should -Be 1
        $t.Sub | Should -Match '2 guessed addresses not counted'
    }
}
