# FIX-12 V2-02 (W-19 not closed in the window): two or more addresses of one kind on one host carried "System.String[]" on their map node,
# because the caller wrapped Get-MspkiGuiMapDistinctPart's one-array return in @() (count 1, element 0 = the whole array). Gui7.Defects
# tested the function alone; this test reads the node labels the map model itself makes. example.test only.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $gui = Join-Path $script:RepoRoot 'src\Gui'
    foreach ($f in @('GuiModel.ps1', 'GuiView.ps1', 'GuiEntity.ps1', 'GuiMap.ps1', 'GuiMission.ps1')) { . (Join-Path $gui $f) }
    # One CA; its base and delta CRL objects in the directory (one CDP object), and three CEP addresses on one host.
    $ldapBase = 'ldap:///CN=Example-Sub-CA2,CN=sub-ca02,CN=CDP,CN=Public%20Key%20Services,CN=Services,CN=Configuration,DC=corp,DC=example,DC=test?certificateRevocationList?base?objectClass=cRLDistributionPoint'
    $ldapDelta = 'ldap:///CN=Example-Sub-CA2,CN=sub-ca02,CN=CDP,CN=Public%20Key%20Services,CN=Services,CN=Configuration,DC=corp,DC=example,DC=test?deltaRevocationList?base?objectClass=cRLDistributionPoint'
    $cep = @('https://enroll.corp.example.test/A_CEP_Kerberos/service.svc/CEP', 'https://enroll.corp.example.test/B_CEP_Kerberos/service.svc/CEP', 'https://enroll.corp.example.test/C_CEP_Kerberos/service.svc/CEP')
    $ca = 'ca:sub-ca02.corp.example.test\example-sub-ca2'
    $ents = New-Object System.Collections.ArrayList
    $rels = New-Object System.Collections.ArrayList
    [void]$ents.Add([pscustomobject]@{ Id = 'forest:corp.example.test'; Type = 'Forest'; Name = 'corp.example.test'; Properties = [pscustomobject]@{} })
    [void]$ents.Add([pscustomobject]@{ Id = $ca; Type = 'CA'; Name = 'Example-Sub-CA2'; Properties = [pscustomobject]@{ CAType = 'EnterpriseSubordinate' } })
    [void]$ents.Add([pscustomobject]@{ Id = 'host:enroll.corp.example.test'; Type = 'Host'; Name = 'enroll.corp.example.test'; Properties = [pscustomobject]@{ HttpServer = 'Microsoft-IIS/10.0' } })
    $i = 0
    foreach ($u in @($ldapBase, $ldapDelta)) { $i++; $id = 'endpoint:ldap' + $i; [void]$ents.Add([pscustomobject]@{ Id = $id; Type = 'Endpoint'; Name = $u; Properties = [pscustomobject]@{ Url = $u; Kinds = @('CDP') } }); [void]$rels.Add([pscustomobject]@{ From = $ca; Type = 'references'; To = $id; Sources = @('AD:CDP'); Confidence = 'Referenced' }) }
    $i = 0
    foreach ($u in $cep) { $i++; $id = 'endpoint:cep' + $i; [void]$ents.Add([pscustomobject]@{ Id = $id; Type = 'Endpoint'; Name = $u; Properties = [pscustomobject]@{ Url = $u; Kinds = @('CEP') } }); [void]$rels.Add([pscustomobject]@{ From = $ca; Type = 'references'; To = $id; Sources = @('AD:CEP'); Confidence = 'Referenced' }); [void]$rels.Add([pscustomobject]@{ From = $id; Type = 'hostedOn'; To = 'host:enroll.corp.example.test'; Sources = @('URL'); Confidence = 'Referenced' }) }
    $graph = [pscustomobject]@{ Entities = @($ents); Observations = @(); Relations = @($rels) }
    $script:Model = Get-MspkiGuiMapModel -Index (New-MspkiGuiGraphIndex -Graph $graph -Findings @())
    $script:Ends = @($script:Model.Nodes | Where-Object { $_.Kind -eq 'Endpoint' })
}

Describe 'V2-02: the map nodes of same-kind addresses carry the part that tells them apart' {
    It 'never shows a type name on a node' {
        $script:Ends.Count | Should -Be 5
        foreach ($n in $script:Model.Nodes) {
            [string]$n.Label | Should -Not -Match 'System\.'
            [string]$n.Sub | Should -Not -Match 'System\.'
        }
    }
    It 'names the base and the delta CRL of one directory object' {
        $s = @($script:Ends | ForEach-Object { [string]$_.Sub })
        @($s | Where-Object { $_ -match 'base CRL$' }).Count | Should -Be 1
        @($s | Where-Object { $_ -match 'delta CRL$' }).Count | Should -Be 1
    }
    It 'tells the three addresses of one host apart by their folder' {
        $s = @($script:Ends | Where-Object { [string]$_.Url -match 'CEP' } | ForEach-Object { [string]$_.Sub })
        $s.Count | Should -Be 3
        @($s | Sort-Object -Unique).Count | Should -Be 3
        foreach ($x in 'A_CEP_Kerberos', 'B_CEP_Kerberos', 'C_CEP_Kerberos') { @($s | Where-Object { $_.EndsWith($x) }).Count | Should -Be 1 -Because $x }
    }
}
