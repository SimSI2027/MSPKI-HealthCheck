# Test round 0 fixes (docs/TEST-ROUND-0-AUTOMATED.md, Fix log): pure helpers of the engine and the window. example.test only.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $gui = Join-Path $script:RepoRoot 'src\Gui'
    foreach ($f in @('GuiModel.ps1', 'GuiView.ps1', 'GuiEntity.ps1', 'GuiMap.ps1', 'GuiMission.ps1')) { . (Join-Path $gui $f) }

    # A forest with a root, an issuing CA and an NDES server that answers HTTP 500 to every SCEP request (lab shape of round 0).
    $script:ndesGraph = ConvertFrom-MspkiJson -Text @'
{ "Entities": [
    { "Id": "forest:corp.example.test", "Type": "Forest", "Name": "corp.example.test", "Properties": {} },
    { "Id": "ca:ca01.corp.example.test\\example issuing ca", "Type": "CA", "Name": "Example Issuing CA", "Properties": { "CAType": "EnterpriseSubordinate" } },
    { "Id": "service:ndes:ndes01.corp.example.test", "Type": "Service", "Name": "NDES / SCEP on ndes01.corp.example.test", "Properties": { "Kind": "NDES", "HostName": "ndes01.corp.example.test", "Classification": "FailingEndpoint" } },
    { "Id": "host:ndes01.corp.example.test", "Type": "Host", "Name": "ndes01.corp.example.test", "Properties": {} }
  ],
  "Observations": [
    { "EntityId": "service:ndes:ndes01.corp.example.test", "Kind": "Seen", "Source": "HTTP", "Location": "ndes01.corp.example.test", "Confidence": "Inferred", "Detail": "Answers every SCEP request with a server error (HTTP 500)", "Timestamp": "2026-11-22T00:00:00Z" }
  ],
  "Relations": [ { "From": "service:ndes:ndes01.corp.example.test", "Type": "hostedOn", "To": "host:ndes01.corp.example.test", "Sources": ["t"], "Confidence": "Inferred" } ] }
'@
    $f = [pscustomobject]@{ Id = 'F-1'; Category = 'NDES'; Role = 'NDESEndpoint'; Status = 'Fail'; Severity = 'None'; Confidence = 'Inferred'; StatusCode = 'SERVICE_FAILING'; Target = 'ndes01.corp.example.test'
        EntityIds = @('service:ndes:ndes01.corp.example.test', 'host:ndes01.corp.example.test')
        Message = 'NDES on ndes01.corp.example.test is failing: it answers every SCEP request with a server error (GetCACaps HTTP 500, GetCACert HTTP 500), so devices cannot get certificates through it.'; Notes = ''; Evidence = @(); Sources = @('t') }
    $script:ndesFinding = $f
    $script:ndesRow = [pscustomobject]@{ Id = 'F-1'; Category = 'NDES'; Status = 'Fail'; StatusRank = (Get-MspkiGuiRank -Kind Status -Value 'Fail'); StatusPill = (Get-MspkiGuiStatusPill -Value 'Fail'); Message = $f.Message; Finding = $f }
    $script:ndesIndex = New-MspkiGuiGraphIndex -Graph $script:ndesGraph -Findings @($f)
}

Describe 'B-3: a failing NDES is shown as failing everywhere' {
    It 'PKI services card: Failing, not "Named, not confirmed"' {
        $s = @(Get-MspkiGuiServiceSection -Index $script:ndesIndex -Rows @($script:ndesRow) | Where-Object { $_.Kind -eq 'NDES' })[0]
        $s.StatePill.Text | Should -Be 'Failing'
        $s.StatePill.Tone | Should -Be 'Bad'
        $s.StateWhy | Should -Match 'server error'
        $s.Instances[0].StatePill.Text | Should -Match '^Failing'
        $s.InstancesTitle | Should -Not -Match 'not confirmed'
    }
    It 'discovery map: an NDES node, failing, linked to the issuing CA and to its host; the search "ndes" finds it' {
        $m = Get-MspkiGuiMapModel -Index $script:ndesIndex -FindingStatus @{ 'F-1' = 'Fail' }
        $n = @($m.Nodes | Where-Object { $_.Id -eq 'service:ndes:ndes01.corp.example.test' })[0]
        $n | Should -Not -BeNullOrEmpty
        $n.Tone | Should -Be 'Bad'
        @($m.Links | Where-Object { $_.Kind -eq 'enrolls' -and $_.To -eq $n.Id }).Count | Should -Be 1
        @($m.Links | Where-Object { $_.Kind -eq 'hostedOn' -and $_.From -eq $n.Id -and $_.To -eq 'host:ndes01.corp.example.test' }).Count | Should -Be 1
        @($m.Nodes | Where-Object { Test-MspkiGuiMapNodeMatch -Node $_ -Text 'ndes' }).Count | Should -BeGreaterThan 0
        # The CA is context, not the failing object.
        @($m.Nodes | Where-Object { $_.Kind -eq 'CA' })[0].Tone | Should -Not -Be 'Bad'
    }
    It '"What to do next": first action, with the NDES walkthrough' {
        $a = Get-MspkiGuiNextAction -Findings @($script:ndesFinding)
        @($a.Items)[0].Title | Should -Match 'NDES'
        $d = Get-MspkiFindingDiagnosis -Finding $script:ndesFinding
        $d.Topic | Should -Be 'NDES_SERVER_ERROR'
        @($d.Causes).Count | Should -BeGreaterThan 2
        (@($d.Causes | ForEach-Object { $_.Cause }) -join ' ') | Should -Match 'private key'
    }
}
