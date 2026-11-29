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

Describe 'B-4: the CRLs every CA publishes to AD are checked, even when the CA cannot be read' {
    It 'registers the base and delta CRL objects of each known CA as CDP leads; an unknown object is never fetched' {
        $r = InModuleScope MspkiHealthCheck {
            Reset-MspkiLeadRegistry
            $pks = 'CN=Public Key Services,CN=Services,CN=Configuration,DC=corp,DC=example,DC=test'
            $inv = [pscustomobject]@{
                EnterpriseCAs = @([pscustomobject]@{ Name = 'Example Issuing CA'; Properties = $null; EnrollmentServers = @() })
                CACertificates = @()
                CdpObjects = @(
                    [pscustomobject]@{ DistinguishedName = "CN=Example Issuing CA,CN=ca01,CN=CDP,$pks"; Name = 'Example Issuing CA'; CAName = 'Example Issuing CA'; KeyIndex = 0; HostName = 'ca01'; HasBase = $true; HasDelta = $true },
                    [pscustomobject]@{ DistinguishedName = "CN=Example Issuing CA(1),CN=ca01,CN=CDP,$pks"; Name = 'Example Issuing CA(1)'; CAName = 'Example Issuing CA'; KeyIndex = 1; HostName = 'ca01'; HasBase = $true; HasDelta = $false },
                    [pscustomobject]@{ DistinguishedName = "CN=Retired CA,CN=old01,CN=CDP,$pks"; Name = 'Retired CA'; CAName = 'Retired CA'; KeyIndex = 0; HostName = 'old01'; HasBase = $true; HasDelta = $true })
            }
            Register-MspkiDiscoveredLead -Discovery ([pscustomobject]@{ Inventory = $inv; Certificates = @{} })
            $leads = @(Get-MspkiLead)
            [pscustomobject]@{
                Leads = $leads
                Grades = @($leads | ForEach-Object { [pscustomobject]@{ Url = $_.Url; Review = (Get-MspkiLeadGrading -Lead $_ -Inventory $inv).ReviewOnly } })
            }
        }
        $urls = @($r.Leads | ForEach-Object { [string]$_.Url })
        $urls.Count | Should -Be 3
        @($urls | Where-Object { $_ -match 'Retired CA' }).Count | Should -Be 0
        @($r.Leads | Where-Object { $_.Kind -eq 'CDP' }).Count | Should -Be 2
        @($r.Leads | Where-Object { $_.Kind -eq 'FreshestCRL' -and $_.Url -match 'deltaRevocationList' }).Count | Should -Be 1
        @($r.Leads | ForEach-Object { @($_.RelatedCAs) } | Select-Object -Unique) | Should -Be @('Example Issuing CA')
        # The current (highest-index) key's CRL is graded normally; the older key's CRL is a review item when it is stale.
        @($r.Grades | Where-Object { $_.Url -match 'CA\(1\)' })[0].Review | Should -BeFalse
        @($r.Grades | Where-Object { $_.Url -notmatch 'CA\(1\)' -and $_.Url -match 'certificateRevocationList' })[0].Review | Should -BeTrue
    }
}

Describe 'Item 4: Web Enrollment that refuses over HTTP and fails over HTTPS is "not usable"' {
    It 'grades HTTP 403 plus a failing HTTPS handshake as a Warning that says not usable, never "answers"' {
        $f = @(InModuleScope MspkiHealthCheck {
            $http403 = [pscustomobject]@{ Url = 'http://ca01.corp.example.test/certsrv/'; HttpStatus = 403; AuthSchemes = @(); Code = 'HTTP_401_403' }
            $httpsTls = [pscustomobject]@{ Url = 'https://ca01.corp.example.test/certsrv/'; HttpStatus = 0; AuthSchemes = @(); Code = 'TLS_HANDSHAKE_FAIL' }
            @(Test-MspkiWebEnrollment -HostName 'ca01.corp.example.test' -Http $http403 -Https $httpsTls)
        })
        $f.Count | Should -Be 1
        $f[0].Status | Should -Be 'Warning'
        $f[0].Message | Should -Match 'not usable'
        $f[0].Message | Should -Not -Match 'answers on'
        $f[0].Notes | Should -Match 'not an NTLM relay target'
        (InModuleScope MspkiHealthCheck -Parameters @{ F = $f[0] } { param($F) Resolve-MspkiDiagnosisTopic -Finding $F }).Topic | Should -Be 'WEB_ENROLLMENT_UNUSABLE'
    }
    It 'still says "answers" when one scheme lets a user in (a sign-in prompt over HTTPS)' {
        $f = InModuleScope MspkiHealthCheck {
            $http403 = [pscustomobject]@{ Url = 'http://ca01.corp.example.test/certsrv/'; HttpStatus = 403; AuthSchemes = @(); Code = 'HTTP_401_403' }
            $https401 = [pscustomobject]@{ Url = 'https://ca01.corp.example.test/certsrv/'; HttpStatus = 401; AuthSchemes = @('Negotiate'); Code = 'HTTP_401_403' }
            @(Test-MspkiWebEnrollment -HostName 'ca01.corp.example.test' -Http $http403 -Https $https401)
        }
        $f[0].Status | Should -Be 'Information'
        $f[0].Message | Should -Match 'answers on'
    }
    It 'shows "Not usable" on the PKI services card' {
        $g = ConvertFrom-MspkiJson -Text @'
{ "Entities": [
    { "Id": "service:webenrollment:x", "Type": "Service", "Name": "Web Enrollment on ca01.corp.example.test", "Properties": { "Kind": "WebEnrollment", "Url": "http://ca01.corp.example.test/certsrv/", "Usable": false } }
  ],
  "Observations": [ { "EntityId": "service:webenrollment:x", "Kind": "Seen", "Source": "HTTP", "Location": "http://ca01.corp.example.test/certsrv/", "Confidence": "Inferred", "Detail": "HTTP 403", "Timestamp": "2026-11-22T00:00:00Z" } ],
  "Relations": [] }
'@
        $ix = New-MspkiGuiGraphIndex -Graph $g -Findings @()
        $s = @(Get-MspkiGuiServiceSection -Index $ix -Rows @() | Where-Object { $_.Kind -eq 'WebEnrollment' })[0]
        $s.StatePill.Text | Should -Be 'Not usable'
        $s.Instances[0].StatePill.Text | Should -Be 'Not usable'
        $s.InstancesTitle | Should -Be 'Installed, not usable'
    }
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

Describe 'B-12: TESTING.md agrees with the window' {
    It 'says five actions, lists Unknown confidence and quotes the not-scored wording the window uses' {
        $t = [System.IO.File]::ReadAllText((Join-Path $script:RepoRoot 'docs\TESTING.md'))
        $t | Should -Not -Match 'up to three actions'
        $t | Should -Match 'up to five actions'
        $t | Should -Match '\*\*Unknown\*\*'
        $t | Should -Not -Match 'Not scored: Active Directory was not read'
    }
}

Describe 'P3: the headline does not say an unread CA''s CRLs and certificates were not checked' {
    It 'says only what the CA publishes was checked' {
        $h = Get-MspkiGuiHeadline -Health ([pscustomobject]@{ Level = 'Amber'; Title = 'Needs attention' }) -Actions ([pscustomobject]@{ Total = 1; Items = @([pscustomobject]@{ Title = 'A CRL has expired' }) }) `
            -Score ([pscustomobject]@{ HasScore = $true; Overall = 80 }) -UnreadCa @('Example Root CA', 'Example Issuing CA')
        $h | Should -Not -Match 'CRLs and certificates were not checked'
        $h | Should -Match '2 CAs could not be read \(Example Root CA, Example Issuing CA\), so only what they publish \(in Active Directory and at their addresses\) was checked\.'
    }
}

Describe 'G5: a finding lists only the layers its check tested' {
    It 'shows Discovery: Pass alone, not seven "Not tested" lines' {
        $f = [pscustomobject]@{ Id = 'F-1'; Category = 'Run'; Role = 'Run'; Status = 'Information'; StatusCode = 'OK'; Severity = 'None'; Confidence = 'Confirmed'; Target = 'dc01.corp.example.test'
            Message = 'Using domain controller dc01.corp.example.test.'; Sources = @('AD:RootDSE'); Evidence = @(); Notes = ''; Remediation = ''; DiscoveryStatus = 'Pass' }
        $d = Get-MspkiGuiFindingDetail -Finding $f
        @($d.Layers).Count | Should -Be 1
        @($d.Layers)[0].Name | Should -Be 'Discovery'
        $d.HasLayers | Should -BeTrue
    }
}

Describe 'Batch 1 refinements found by the full suite' {
    It 'B-4: a one-byte placeholder in deltaRevocationList is not a delta CRL (no lead, no false PUBLICATION_FAIL)' {
        InModuleScope MspkiHealthCheck {
            Test-MspkiLdapCrlValue -Values @(, [byte[]]@(0)) | Should -BeFalse
            Test-MspkiLdapCrlValue -Values @() | Should -BeFalse
            Test-MspkiLdapCrlValue -Values @(, [byte[]]@(48, 130, 1, 10)) | Should -BeTrue
        }
    }
    It 'Item 4: HTTP 403 with HTTPS 403 is not called unusable (an HTTPS restriction may be deliberate)' {
        $f = @(InModuleScope MspkiHealthCheck {
            $http403 = [pscustomobject]@{ Url = 'http://ca01.corp.example.test/certsrv/'; HttpStatus = 403; AuthSchemes = @(); Code = 'HTTP_401_403' }
            $https403 = [pscustomobject]@{ Url = 'https://ca01.corp.example.test/certsrv/'; HttpStatus = 403; AuthSchemes = @(); Code = 'HTTP_401_403' }
            @(Test-MspkiWebEnrollment -HostName 'ca01.corp.example.test' -Http $http403 -Https $https403)
        })
        $f[0].Status | Should -Be 'Information'
        $f[0].Message | Should -Not -Match 'not usable'
    }
}
