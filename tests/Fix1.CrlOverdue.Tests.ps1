# FIX-1 item 1.3 (PD-4, AUDIT-5 A5-02): a CRL past its Next CRL Publish time, with no newer CRL seen, is a finding of the engine
# (PUBLICATION_OVERDUE, Warning). The Timeline, the CA card, report.html and the executive summary state the same thing.
# The lab shape (generic names): a 14-day delta CRL the CA planned to replace after 7 days, read about 35 hours after that time, because
# the CA's service was stopped. Before this fix: Timeline "New CRL overdue", finding Pass, CA card "CRL healthy", reports silent.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    foreach ($f in 'GuiModel.ps1', 'GuiView.ps1', 'GuiEntity.ps1', 'GuiMission.ps1', 'GuiLifecycle.ps1', 'GuiSummary.ps1') { . (Join-Path $script:RepoRoot ('src\Gui\' + $f)) }

    $script:Root = New-TestCertificate -Subject 'CN=Example-Root-CA, DC=corp, DC=example, DC=test' -DaysBefore 200 -DaysValid 3650 -CAVersion 0
    $script:Sub = New-TestCertificate -Subject 'CN=Example-Sub-CA, DC=corp, DC=example, DC=test' -Signer $script:Root.Full -DaysBefore 130 -DaysValid 730 -CAVersion 0
    $script:DeltaUrl = 'ldap:///CN=Example-Sub-CA,CN=sub-ca01,CN=CDP,CN=Public%20Key%20Services,CN=Services,CN=Configuration,DC=corp,DC=example,DC=test?deltaRevocationList?base?objectClass=cRLDistributionPoint'
    # One CRL record as the endpoint stage hands it to the CRL check.
    $script:Rec = {
        param([double]$HoursBefore, [double]$HoursValid, [double]$NextPublishHours, [switch]$Base, [int]$Number = 21)
        $bytes = New-TestCrl -Issuer $script:Sub -HoursBefore $HoursBefore -HoursValid $HoursValid -Number $Number -Delta:(-not $Base) -BaseNumber 20 -CAVersion 0 -NextPublishHours $NextPublishHours
        InModuleScope MspkiHealthCheck -Parameters @{ B = $bytes; U = $script:DeltaUrl; K = $(if ($Base) { 'CDP' } else { 'FreshestCRL' }) } {
            param($B, $U, $K)
            [pscustomobject]@{ Crl = (ConvertFrom-MspkiCrl -Bytes $B); Url = $U; ExpectedIssuer = @()
                Lead = [pscustomobject]@{ Kind = $K; RelatedCAs = @('Example-Sub-CA'); Sources = @('AD:CDP:cRLDistributionPoint'); Scope = 'Local' } }
        }
    }
    $script:Check = {
        param($Record, [string]$NewestNumber = '')
        InModuleScope MspkiHealthCheck -Parameters @{ R = $Record; C = @($script:Sub.Public, $script:Root.Public); N = $NewestNumber } {
            param($R, $C, $N)
            if ($N) { Test-MspkiCrlHealth -Record $R -Certificates $C -NewestNumber $N } else { Test-MspkiCrlHealth -Record $R -Certificates $C }
        }
    }
    # The lab's delta CRL: published 8 days 11 hours ago, valid 14 days, next publish planned after 7 days.
    $script:LabDelta = { & $script:Rec -HoursBefore 203 -HoursValid 336.3 -NextPublishHours 168.2 }
}

Describe 'Item 1.3: the engine reports a CRL that the CA should have replaced' {
    It 'grades the lab''s delta CRL (35 hours past its next-publish time, 60 % of its lifetime used) as a Warning, not a Pass' {
        $f = & $script:Check (& $script:LabDelta)
        $f.StatusCode | Should -Be 'PUBLICATION_OVERDUE'
        $f.Status | Should -Be 'Warning'
        $f.Severity | Should -Be 'Medium'
        $f.Confidence | Should -Be 'Confirmed'
        $f.Category | Should -Be 'CRL'
        $f.RelatedCA | Should -Be 'Example-Sub-CA'
        $f.Message | Should -Match 'delta CRL'
        $f.Message | Should -Match 'planned to publish the next one'
        $f.Message | Should -Match 'no newer'
        (@($f.Evidence) -join "`n") | Should -Match 'Next CRL publish: \d{4}-\d\d-\d\dT'
        (@($f.Evidence) -join "`n") | Should -Match 'overdue by 3\d\.\d h'
    }

    It 'does the same for a base CRL' {
        $f = & $script:Check (& $script:Rec -HoursBefore 203 -HoursValid 336.3 -NextPublishHours 168.2 -Base)
        $f.StatusCode | Should -Be 'PUBLICATION_OVERDUE'
        $f.Message | Should -Match 'base CRL'
    }

    It 'stays Pass before the next-publish time and inside the grace period after it, and shows the time in the evidence' {
        $before = & $script:Check (& $script:Rec -HoursBefore 100 -HoursValid 336.3 -NextPublishHours 168.2)
        $before.Status | Should -Be 'Pass'
        (@($before.Evidence) -join "`n") | Should -Match 'Next CRL publish: '
        $grace = & $script:Check (& $script:Rec -HoursBefore 168.7 -HoursValid 336.3 -NextPublishHours 168.2)
        $grace.Status | Should -Be 'Pass' -Because 'half an hour late is inside the 60 minute grace period'
    }

    It 'keeps an expired CRL as the more serious finding (past its next update)' {
        $f = & $script:Check (& $script:Rec -HoursBefore 340 -HoursValid 336.3 -NextPublishHours 168.2)
        $f.StatusCode | Should -Be 'OBJECT_EXPIRED'
        $f.Status | Should -Be 'Critical'
        $f.Severity | Should -Be 'High'
    }

    It 'does not call a copy overdue when this run saw a newer CRL elsewhere (that copy is stale, a different finding)' {
        $f = & $script:Check (& $script:LabDelta) -NewestNumber '16'
        $f.StatusCode | Should -Not -Be 'PUBLICATION_OVERDUE'
    }

    It 'counts as a warning for the exit code' {
        $f = & $script:Check (& $script:LabDelta)
        InModuleScope MspkiHealthCheck -Parameters @{ F = @($f) } { param($F) Get-MspkiExitCode -Findings $F | Should -Be 3 }
    }
}

Describe 'Item 1.3: causes of an overdue CRL' {
    It 'lists "the CA service is not running" first, as the most common cause, when nothing else was seen' {
        $f = & $script:Check (& $script:LabDelta)
        $d = Get-MspkiFindingDiagnosis -Finding $f
        $d.Topic | Should -Be 'CRL_PUBLICATION_OVERDUE'
        @($d.Causes)[0].Id | Should -Be 'ca-service-not-running'
        @($d.Causes)[0].Likelihood | Should -Be 'Most common'
        $d.Verdict | Should -Be 'Act now'
    }

    It 'links the two findings both ways when the same CA could not be read in the same run; only the CA''s finding then has proof (D114)' {
        $f = & $script:Check (& $script:LabDelta)
        $c = New-MspkiFinding -Category 'CA' -Target 'Example-Sub-CA' -Endpoint 'sub-ca01.corp.example.test\Example-Sub-CA' -RelatedCA 'Example-Sub-CA' -Status 'Warning' -StatusCode 'CA_NO_ANSWER' `
            -Confidence 'Unknown' -Sources @('AD:EnrollmentServices', 'CA:GetCAProperty') -Message 'The CA Example-Sub-CA on sub-ca01.corp.example.test could not be read, and this run cannot tell why.'
        InModuleScope MspkiHealthCheck -Parameters @{ F = @($c, $f) } { param($F) [void](Add-MspkiFindingDiagnosis -Findings $F) }
        @($f.Diagnosis.Causes)[0].Id | Should -Be 'ca-service-not-running'
        $f.Diagnosis.Conclusion | Should -Be 'SeveralFit' -Because 'a CA that could not be read may still run'
        (@($f.Evidence) -join "`n") | Should -Match ('Linked:[^\n]*Example-Sub-CA[^\n]*' + [regex]::Escape([string]$c.Id))
        # PD-1: for the unread CA the overdue CRL is what separates "service not running" from "this account refused".
        @($c.Diagnosis.Causes)[0].Id | Should -Be 'certsvc-not-running'
        @($c.Diagnosis.Causes)[0].Likelihood | Should -Be 'Most likely'
        (@($c.Evidence) -join "`n") | Should -Match ('Linked:[^\n]*past its next-publish time[^\n]*' + [regex]::Escape([string]$f.Id))
    }
}

Describe 'Item 1.3: the Timeline, the CA card, the report and the summary agree with the finding' {
    BeforeAll {
        $script:Finding = & $script:Check (& $script:LabDelta)
        $rec = & $script:LabDelta
        $crl = $rec.Crl
        $script:CrlId = 'crl:aabbccdd:delta'
        $script:Finding.EntityIds = [string[]]@($script:CrlId, 'ca:sub-ca01.corp.example.test\example-sub-ca')
        $iso = { param($d) $d.ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ') }
        $script:Graph = [pscustomobject]@{
            Entities = @(
                [pscustomobject]@{ Id = 'ca:sub-ca01.corp.example.test\example-sub-ca'; Type = 'CA'; Name = 'Example-Sub-CA'; Properties = [pscustomobject]@{ PropertiesRead = $false } }
                [pscustomobject]@{ Id = 'cacert:11'; Type = 'CACertificate'; Name = 'CN=Example-Sub-CA, DC=corp, DC=example, DC=test'; Properties = [pscustomobject]@{ Subject = 'CN=Example-Sub-CA, DC=corp, DC=example, DC=test'; NotBefore = (& $iso $script:Sub.Public.NotBefore); NotAfter = (& $iso $script:Sub.Public.NotAfter); Lifecycle = 'Current'; Generation = 'V0.0' } }
                [pscustomobject]@{ Id = $script:CrlId; Type = 'CRL'; Name = 'Delta CRL of CN=Example-Sub-CA, DC=corp, DC=example, DC=test'; Properties = [pscustomobject]@{ IsDelta = $true; Issuer = $crl.Issuer; CrlNumber = $crl.CrlNumber
                        ThisUpdate = (& $iso $crl.ThisUpdate); NextUpdate = (& $iso $crl.NextUpdate); NextPublish = (& $iso $crl.NextPublish) } }
            )
            Relations = @(
                [pscustomobject]@{ From = 'cacert:11'; Type = 'certificateOf'; To = 'ca:sub-ca01.corp.example.test\example-sub-ca' }
                [pscustomobject]@{ From = $script:CrlId; Type = 'signedBy'; To = 'cacert:11' }
            )
            Observations = @()
        }
        $script:Model = {
            param($Finding, [datetime]$Now = [DateTime]::UtcNow, $Graph = $script:Graph)
            $fs = @($Finding | Where-Object { $null -ne $_ })
            $ix = New-MspkiGuiGraphIndex -Graph $Graph -Findings $fs
            $st = @{}; foreach ($x in $fs) { $st[[string]$x.Id] = [string]$x.Status }
            Get-MspkiGuiLifecycleModel -Index $ix -FindingStatus $st -Now $Now -RunInfo ([pscustomobject]@{ Parameters = [pscustomobject]@{ CrlPublicationGraceMinutes = '60' } })
        }
        $script:Ca = [pscustomobject]@{ Name = 'Example-Sub-CA'; CommonName = 'Example-Sub-CA'; DnsHostName = 'sub-ca01.corp.example.test'; Config = 'sub-ca01.corp.example.test\Example-Sub-CA'; Properties = $null; Templates = @(); EnrollmentServers = @() }
    }

    It 'Timeline: the row says "New CRL overdue" and carries the engine finding' {
        $m = & $script:Model $script:Finding
        $row = @($m.Groups | ForEach-Object { $_.Crls })[0]
        $row.State | Should -Be 'New CRL overdue'
        $row.Tone | Should -Be 'Warn'
        @($row.Findings) | Should -Contain ([string]$script:Finding.Id)
    }

    It 'Timeline: uses the engine''s grace period, so it never says "overdue" where the finding says Pass' {
        $rec = & $script:Rec -HoursBefore 168.7 -HoursValid 336.3 -NextPublishHours 168.2
        $f = & $script:Check $rec
        $f.Status | Should -Be 'Pass'
        $f.EntityIds = [string[]]@($script:CrlId)
        $g = $script:Graph | ConvertTo-Json -Depth 6 | ConvertFrom-Json
        $e = @($g.Entities | Where-Object { $_.Id -eq $script:CrlId })[0]
        $e.Properties.ThisUpdate = $rec.Crl.ThisUpdate.ToString('yyyy-MM-ddTHH:mm:ssZ'); $e.Properties.NextUpdate = $rec.Crl.NextUpdate.ToString('yyyy-MM-ddTHH:mm:ssZ'); $e.Properties.NextPublish = $rec.Crl.NextPublish.ToString('yyyy-MM-ddTHH:mm:ssZ')
        $m = & $script:Model $f -Graph $g
        @($m.Groups | ForEach-Object { $_.Crls })[0].State | Should -Be 'Valid'
    }

    It 'CA card: says "New CRL overdue" as a warning, never "CRL healthy"' {
        $card = Get-MspkiGuiCaCard -CA $script:Ca -Findings @($script:Finding)
        $card.CrlPill.Text | Should -Be 'New CRL overdue'
        $card.CrlPill.Tone | Should -Be 'Warn'
    }

    It 'report.html: lists the finding as a warning with its message' {
        $f = $script:Finding
        InModuleScope MspkiHealthCheck -Parameters @{ F = @($f) } { param($F) [void](Add-MspkiFindingDiagnosis -Findings $F) }
        $html = InModuleScope MspkiHealthCheck -Parameters @{ F = @($f) } {
            param($F)
            Get-MspkiReportHtml -RunInfo ([pscustomobject]@{ RunId = 'r1'; StartedUtc = '2026-11-30T00:40:46Z'; Completed = $true; Computer = 'web01'; ToolVersion = '0.1.0'; Methods = @(); Limits = @(); Stages = @() }) -Inventory $null -Findings $F -ExitCode 3
        }
        $html | Should -Match 'planned to publish the next one'
        $html | Should -Match 'data-status="Warning"'
        $html | Should -Match 'The CA has not published a new CRL on time'
    }

    It 'executive summary: names it among the things to do, with a verdict' {
        $f = $script:Finding
        InModuleScope MspkiHealthCheck -Parameters @{ F = @($f) } { param($F) [void](Add-MspkiFindingDiagnosis -Findings $F) }
        $s = Get-MspkiGuiHealthScore -Findings @($f)
        $html = ConvertTo-MspkiGuiExecutiveSummaryHtml -Score $s -Actions (Get-MspkiGuiNextAction -Findings @($f)) -Findings @($f)
        $html | Should -Match 'The CA has not published a new CRL on time'
        $html | Should -Match 'Act now'
        @($s.Areas | Where-Object { $_.Key -eq 'Revocation' })[0].Warn | Should -Be 1
    }
}
