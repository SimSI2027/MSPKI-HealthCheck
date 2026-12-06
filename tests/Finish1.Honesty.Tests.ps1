# FINISH-1 B2: the AUDIT-6A Mediums about honesty on screen (pure side). Each test fails on the old behaviour.
#   A6A-08  "What to do next" said "Nothing is failing yet" beside a failure the run recorded.
# Example names only (example.test).

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    foreach ($f in @('GuiModel.ps1', 'GuiView.ps1', 'GuiEntity.ps1', 'GuiMap.ps1', 'GuiMission.ps1', 'GuiSummary.ps1', 'GuiPki.ps1')) { . (Join-Path $script:RepoRoot ('src\Gui\' + $f)) }
    $script:F = {
        param([string]$Id, [string]$Cat, [string]$Status, [string]$Code, [string]$Msg, [string]$Sev = 'Medium', [string]$Target = '', [string]$Conf = 'Confirmed', [string[]]$Sources = @('t'))
        [pscustomobject]@{ Id = $Id; Category = $Cat; Status = $Status; Severity = $Sev; StatusCode = $Code; Target = $Target; Message = $Msg; Sources = $Sources
            Evidence = @(); Confidence = $Conf; EntityIds = @(); Notes = ''; Role = ''; Endpoint = ''; RelatedCA = '' }
    }
    $script:Verdicts = @('Act now', 'Plan a fix', 'Accept and document', 'Ask the PKI owner')
    $script:Topics = @{}
    foreach ($file in Get-ChildItem (Join-Path $script:RepoRoot 'src\Knowledge') -Filter 'Diagnosis.Topics.*.psd1') {
        $d = Import-PowerShellDataFile -LiteralPath $file.FullName
        $t = $(if ($d.ContainsKey('Topics')) { $d.Topics } else { $d })
        foreach ($k in $t.Keys) { $script:Topics[[string]$k] = $t[$k] }
    }
}

Describe 'A6A-08: a verdict never says "nothing is failing yet" beside a failure' {
    It 'every verdict in the knowledge base is one of the four the window knows (an unknown one was dropped without a word)' {
        $script:Topics.Count | Should -BeGreaterThan 100
        foreach ($k in $script:Topics.Keys) {
            $t = $script:Topics[$k]
            if ($t -is [hashtable] -and $t.ContainsKey('Verdict')) {
                [string]$t.Verdict | Should -BeIn $script:Verdicts -Because $k
                [string]$t.VerdictWhy | Should -Not -BeNullOrEmpty -Because $k
            }
        }
    }
    It 'a topic that says every request fails is "Act now" with its own reason' {
        $f = & $script:F 'S1' 'CES' 'Warning' 'CONFIG_MISMATCH' 'x'
        $d = [pscustomobject]@{ Topic = 'CES_SPN_DUPLICATE'; Verdict = [string]$script:Topics['CES_SPN_DUPLICATE'].Verdict; VerdictWhy = [string]$script:Topics['CES_SPN_DUPLICATE'].VerdictWhy }
        $v = Get-MspkiGuiActionVerdict -Finding $f -Diagnosis $d
        $v.Verdict | Should -Be 'Act now'
        $v.Why | Should -Match 'fails for every client'
    }
    It 'an enrolment that failed on this computer is not "nothing is failing yet" (the audit''s action)' {
        $f = & $script:F 'E1' 'LocalEvidence' 'Warning' 'ENROLLMENT_FAIL' 'Certificate enrollment on this computer reported a problem 3 time(s), last at 2026-11-30T08:00:00Z: the service answered with a fault.' 'Low' 'Microsoft-Windows-CertificateServicesClient-CertEnroll event 13'
        $a = Get-MspkiGuiNextAction -Findings @($f) -Max 5
        $a.Total | Should -Be 1
        $i = @($a.Items)[0]
        $i.Title | Should -Be 'This computer reported an enrollment problem'
        $i.Verdict | Should -BeIn $script:Verdicts
        $i.VerdictWhy | Should -Not -Match 'Nothing is failing'
        $i.VerdictWhy | Should -Match 'already failed'
    }
    It 'the fallback reads the status code: a warning that records a failure does not say "nothing is failing yet"' {
        foreach ($code in 'DNS_FAIL', 'TCP_FAIL', 'TLS_FAIL', 'PUBLICATION_FAIL', 'ENROLLMENT_FAIL', 'SERVICE_FAILING', 'OBJECT_EXPIRED', 'SIGNATURE_INVALID') {
            $v = Get-MspkiGuiActionVerdict -Finding (& $script:F 'X' 'AIA' 'Warning' $code 'x')
            $v.Verdict | Should -Be 'Plan a fix' -Because $code
            $v.Why | Should -Not -Match 'Nothing is failing' -Because $code
            $v.Why | Should -Match 'already fails' -Because $code
        }
        # A warning about a risk or a date that has not come keeps the old sentence.
        foreach ($code in 'CONFIG_RISK', 'OBJECT_EXPIRING', 'CONFIG_MISMATCH') {
            (Get-MspkiGuiActionVerdict -Finding (& $script:F 'X' 'AIA' 'Warning' $code 'x')).Why | Should -Match '^Nothing is failing yet' -Because $code
        }
    }
    It 'a test per verdict: each of the four is reachable and carries one line of reason' {
        $got = @{}
        $got[(Get-MspkiGuiActionVerdict -Finding (& $script:F 'X' 'CRL' 'Fail' 'OBJECT_EXPIRED' 'x')).Verdict] = 1
        $got[(Get-MspkiGuiActionVerdict -Finding (& $script:F 'X' 'CRL' 'Error' 'ERROR' 'x')).Verdict] = 1
        $got[(Get-MspkiGuiActionVerdict -Finding (& $script:F 'X' 'AIA' 'Warning' 'TIMEOUT' 'x')).Verdict] = 1
        $got[(Get-MspkiGuiActionVerdict -Finding (& $script:F 'X' 'CDP' 'Warning' 'CONFIG_RISK' 'x') -Diagnosis ([pscustomobject]@{ Verdict = 'Accept and document'; VerdictWhy = 'y' })).Verdict] = 1
        @($got.Keys | Sort-Object) | Should -Be @($script:Verdicts | Sort-Object)
    }
}

Describe 'A6A-04: the area that holds the refused checks does not read complete' {
    BeforeAll {
        $script:Cas = @('Example-Root-CA', 'Example-Sub-CA')
        $script:Reg = @('CAHost:WMI:StdRegProv')
        $script:Base = @(
            (& $script:F 'H1' 'Hierarchy' 'Pass' 'OK' 'Chain of Example-Sub-CA is complete.' 'None' 'Example-Sub-CA')
            (& $script:F 'R1' 'CRL' 'Pass' 'OK' 'x' 'None' 'CN=Example-Sub-CA')
            (& $script:F 'P1' 'AIA' 'Pass' 'OK' 'x' 'None' 'http://pki.example.test/a.crt')
            (& $script:F 'T1' 'Template' 'Pass' 'OK' 'Reviewed 12 templates.' 'None' 'Certificate Templates')
            (& $script:F 'D1' 'ADContainer' 'Pass' 'OK' 'x' 'None' 'CN=AIA')
        )
        $script:Refused = @($script:Base) + @(foreach ($n in $script:Cas) { & $script:F ('U-' + $n) 'CA' 'Skipped' 'PERMISSION_DENIED' ('Needs rights: the CA-side settings of {0} were not read.' -f $n) 'None' $n 'Confirmed' $script:Reg })
        $script:Data = [pscustomobject]@{
            RunInfo   = [pscustomobject]@{ StartedUtc = '2026-12-05T09:00:00Z'; Forest = 'example.test'; Domain = 'corp.example.test'; UserContext = 'CORP\user'; ComputerName = 'PC01'; ToolVersion = '0.1.0'; Completed = $true
                Parameters = [pscustomobject]@{ SkipNetwork = $false }; Methods = @() }
            Inventory = [pscustomobject]@{ AdRead = $true; EnterpriseCAs = @($script:Cas | ForEach-Object { [pscustomobject]@{ Name = $_; CommonName = $_; DnsHostName = 'ca.corp.example.test' } }) }
            Findings  = @($script:Refused); Graph = $null; ResultsPath = ''
        }
        $script:Cov = Get-MspkiGuiCoverageOf -Data $script:Data
        $script:Score = Get-MspkiGuiHealthScore -Findings @($script:Refused) -Completed $true -HasCa $true -AdRead $true -Coverage $script:Cov
    }
    It 'files the CA-side settings check under the area that scores its findings (category CA: "CA hierarchy")' {
        $scoreArea = @(Get-MspkiGuiScoreAreaList | Where-Object { $_.Categories -contains 'CA' })[0].Key
        $scoreArea | Should -Be 'Hierarchy'
        $holder = @($script:Cov.Areas | Where-Object { @($_.Checks | Where-Object { [string]$_.Id -eq 'security.caside' }).Count -gt 0 } | ForEach-Object { [string]$_.Key })
        $holder | Should -Be @('Hierarchy')
    }
    It 'the window''s area line and the summary''s say the same: not every check of the area ran' {
        $a = @($script:Score.Areas | Where-Object { $_.Key -eq 'Hierarchy' })[0]
        $a.NotChecked | Should -Be 2
        $a.CoverageState | Should -Not -Be 'Full'
        $a.CoverageShort | Should -Not -Match '^All \d+ checks ran'
        $a.Detail | Should -Not -Be 'All checks passed'
        $a.Partial | Should -BeTrue
        $a.ChecksRan | Should -BeLessThan $a.ChecksTotal
        # Enrollment security no longer carries a check whose findings it does not hold.
        $s = @($script:Score.Areas | Where-Object { $_.Key -eq 'Security' })[0]
        $s.CoverageText | Should -Not -Match 'CA-side settings'
    }
}

Describe 'A6A-09: an enrolment that failed on this computer shows in "Enrollment services"' {
    BeforeAll {
        $script:Enrol = @(1..3 | ForEach-Object { & $script:F ('E' + $_) 'LocalEvidence' 'Warning' 'ENROLLMENT_FAIL' 'Certificate enrollment on this computer reported a problem 1 time(s): the service answered with a fault.' 'Low' ('CertEnroll event 1' + $_) })
        $script:Clean = @(
            (& $script:F 'H1' 'Hierarchy' 'Pass' 'OK' 'x' 'None' 'Example-Sub-CA')
            (& $script:F 'S1' 'CES' 'Pass' 'OK' 'x' 'None' 'https://ces.corp.example.test/')
            (& $script:F 'L1' 'LocalEvidence' 'Warning' 'OBJECT_EXPIRING' 'A certificate in the computer store expires soon.' 'Low' 'CN=pc01')
        )
    }
    It 'the area holds them, is scored for them and says so' {
        $with = Get-MspkiGuiHealthScore -Findings (@($script:Clean) + @($script:Enrol)) -Completed $true -HasCa $true -AdRead $true
        $a = @($with.Areas | Where-Object { $_.Key -eq 'Services' })[0]
        $a.Warn | Should -Be 3
        $a.Count | Should -Be 4
        $a.Score | Should -BeLessThan 100
        $a.Detail | Should -Be '3 warnings'
        # Without them the area is clean; other evidence about this computer stays outside the score, as before.
        $without = Get-MspkiGuiHealthScore -Findings @($script:Clean) -Completed $true -HasCa $true -AdRead $true
        @($without.Areas | Where-Object { $_.Key -eq 'Services' })[0].Score | Should -Be 100
        @($without.Areas | Where-Object { $_.Key -eq 'Services' })[0].Count | Should -Be 1
    }
    It 'one rule says which area a finding belongs to (score, "What to do next", the Findings filter)' {
        $svc = @(Get-MspkiGuiScoreAreaList | Where-Object { $_.Key -eq 'Services' })[0]
        Test-MspkiGuiAreaMember -Area $svc -Category 'LocalEvidence' -StatusCode 'ENROLLMENT_FAIL' | Should -BeTrue
        Test-MspkiGuiAreaMember -Area $svc -Category 'LocalEvidence' -StatusCode 'OBJECT_EXPIRING' | Should -BeFalse
        Test-MspkiGuiAreaMember -Area $svc -Category 'CES' -StatusCode 'OK' | Should -BeTrue
        Test-MspkiGuiAreaMember -Area $svc -Category 'CRL' -StatusCode 'ENROLLMENT_FAIL' | Should -BeFalse
        (Get-MspkiGuiAreaOfFinding -Category 'LocalEvidence' -StatusCode 'ENROLLMENT_FAIL').Key | Should -Be 'Services'
        Get-MspkiGuiAreaOfFinding -Category 'LocalEvidence' -StatusCode 'OBJECT_EXPIRING' | Should -BeNullOrEmpty
        $a = Get-MspkiGuiNextAction -Findings @($script:Enrol) -Max 5
        @($a.Items)[0].AreaName | Should -Match 'Enrollment services'
    }
    It 'the PKI services page does not say "no service has a finding" beside them' {
        $t = Get-MspkiGuiServiceSummaryText -Found 2 -Total 6 -WithNotes 0 -EnrollmentProblems 3
        $t | Should -Not -Match 'no service has a finding that needs attention\.$'
        $t | Should -Match 'this computer reported 3 enrollment problems'
        Get-MspkiGuiServiceSummaryText -Found 2 -Total 6 -WithNotes 0 -EnrollmentProblems 0 | Should -Match 'no service has a finding that needs attention\.$'
        Get-MspkiGuiServiceSummaryText -Found 2 -Total 6 -WithNotes 1 -EnrollmentProblems 1 | Should -Match '1 with findings that need attention.+this computer reported 1 enrollment problem \(listed in Findings\)\.$'
    }
}

Describe 'A6A-06: "issued certificates not read" gives the reason the run recorded, in one word per state' {
    BeforeAll {
        $script:Ic = {
            param([object[]]$Cas)
            [pscustomobject]@{ IssuedCertificates = [pscustomobject]@{ Requested = $true; MaxRows = 50000; CAs = @($Cas) } }
        }
        $script:Ca = { param([string]$Name, [string]$Status, [string]$Reason = '', [int]$Rows = 0) $o = [pscustomobject]@{ CA = $Name; Status = $Status; Rows = $Rows; Summary = $null }; if ($Reason) { $o | Add-Member -NotePropertyName Reason -NotePropertyValue $Reason }; $o }
    }
    It 'does not give a cause the data rules out (the audit: network checks were on, the CA had an address)' {
        $v = Get-MspkiGuiIssuedView -Inventory (& $script:Ic @((& $script:Ca 'Example-Sub-CA' 'NotRead' 'CaNotRead')))
        $row = @($v.CaRows)[0]
        $row.Text | Should -Not -Match 'network checks were off'
        $row.Text | Should -Match 'not running, did not answer, or refused this account'
        $off = @((Get-MspkiGuiIssuedView -Inventory (& $script:Ic @((& $script:Ca 'Example-Sub-CA' 'NotRead' 'NetworkOff')))).CaRows)[0]
        $off.Text | Should -Match 'network checks were turned off'
        $off.Text | Should -Not -Match 'did not answer'
        # A results file written before the reason was recorded claims neither.
        $old = @((Get-MspkiGuiIssuedView -Inventory (& $script:Ic @((& $script:Ca 'Example-Sub-CA' 'NotRead')))).CaRows)[0]
        $old.Text | Should -Not -Match 'network checks|did not answer'
        $old.Text | Should -Match 'the finding of this CA'
    }
    It 'one word per state, the same in the list of the view, in the details pane and for the whole view' {
        $want = [ordered]@{ Unsupported = 'Component missing'; PermissionDenied = 'Needs rights'; Timeout = 'Timed out'; NotRead = 'Not read'; Error = 'Check failed' }
        foreach ($st in $want.Keys) {
            # One CA was read, the other is in the state under test: the view lists both, and so does the pane beside the table.
            $v = Get-MspkiGuiIssuedView -Inventory (& $script:Ic @((& $script:Ca 'Example-Root-CA' 'Read' '' 5), (& $script:Ca 'Example-Sub-CA' $st)))
            $row = @($v.CaRows | Where-Object { $_.Name -eq 'Example-Sub-CA' })[0]
            $row.StatusPill.Text | Should -Be $want[$st] -Because $st
            (Get-MspkiGuiIssuedCaState -Status $st).Word | Should -Be $want[$st] -Because $st
            $pane = Get-MspkiGuiIssuedSummaryPane -View $v
            $byCa = @($pane.Sections | Where-Object { [string]$_.Title -like 'By CA*' })[0]
            $link = @($byCa.Links | Where-Object { $_.Name -eq 'Example-Sub-CA' })[0]
            $link.Pill.Text | Should -Be $want[$st] -Because ('pane, ' + $st)
            $link.Pill.Tone | Should -Be $row.StatusPill.Tone -Because ('pane tone, ' + $st)
        }
        # The whole view: every CA refused, or the component is missing.
        (Get-MspkiGuiIssuedStatePane -View (Get-MspkiGuiIssuedView -Inventory (& $script:Ic @((& $script:Ca 'A' 'PermissionDenied'), (& $script:Ca 'B' 'PermissionDenied'))))).Pills[0].Text | Should -Be 'Needs rights'
        (Get-MspkiGuiIssuedStatePane -View (Get-MspkiGuiIssuedView -Inventory (& $script:Ic @((& $script:Ca 'A' 'Unsupported'))))).Pills[0].Text | Should -Be 'Component missing'
    }
    It 'the hierarchy''s Issued column says why under "Not read": refused and component missing do not read the same' {
        $inv = & $script:Ic @((& $script:Ca 'A' 'PermissionDenied'), (& $script:Ca 'B' 'Unsupported'), (& $script:Ca 'C' 'NotRead' 'CaNotRead'), (& $script:Ca 'D' 'Read' '' 12), (& $script:Ca 'E' 'Timeout'))
        $a = Get-MspkiGuiIssuedCaFact -Inventory $inv -CaName 'A'
        $b = Get-MspkiGuiIssuedCaFact -Inventory $inv -CaName 'B'
        $a.Text | Should -Be 'Not read'; $b.Text | Should -Be 'Not read'
        $a.Why | Should -Be 'refused'
        $b.Why | Should -Be 'no component'
        (Get-MspkiGuiIssuedCaFact -Inventory $inv -CaName 'C').Why | Should -Be 'CA not read'
        (Get-MspkiGuiIssuedCaFact -Inventory $inv -CaName 'C').Tip | Should -Match 'not running, did not answer, or refused this account'
        (Get-MspkiGuiIssuedCaFact -Inventory $inv -CaName 'E').Why | Should -Be 'timed out'
        (Get-MspkiGuiIssuedCaFact -Inventory $inv -CaName 'D').Why | Should -Be ''
        $xaml = [IO.File]::ReadAllText((Join-Path $script:RepoRoot 'src\Gui\MainWindow.xaml'))
        $xaml | Should -Match 'Text="\{Binding IssuedWhy\}"'
    }
    It 'the engine records why a CA''s database was not read' {
        $r = InModuleScope MspkiHealthCheck {
            $ca = [pscustomobject]@{ Name = 'Example-Sub-CA'; Config = 'ca01.corp.example.test\Example-Sub-CA'; Properties = $null }
            @((Get-MspkiIssuedCertificateInventory -CA $ca -Inventory $null -SkipNetwork), (Get-MspkiIssuedCertificateInventory -CA $ca -Inventory $null))
        }
        $r[0].Status | Should -Be 'NotRead'; $r[0].Reason | Should -Be 'NetworkOff'
        $r[1].Status | Should -Be 'NotRead'; $r[1].Reason | Should -Be 'CaNotRead'
    }
}

Describe 'A6A-05: a root that signed no CA of this forest is not called "your offline root, expected off"' {
    BeforeAll {
        $script:cert = {
            param([string]$Cn, [string]$Role, [string]$Ski, [string]$Aki = '', [string]$CaName = '', [string]$IssuerCn = '', [string]$Dc = ', DC=corp, DC=example, DC=test')
            $subject = 'CN=' + $Cn + $Dc
            $issuer = $(if ($IssuerCn) { 'CN=' + $IssuerCn + $Dc } else { $subject })
            [pscustomobject]@{
                Thumbprint = ('AA' + $Ski).PadRight(40, '0').Substring(0, 40); CAName = $CaName; Role = $Role; Lifecycle = 'Current'; Leftover = $false; Generation = 'V0.0'
                Info = [pscustomobject]@{ Subject = $subject; Issuer = $issuer; SubjectKeyId = $Ski; AuthorityKeyId = $Aki; SelfIssued = (-not $IssuerCn); IsCA = $true
                    NotBefore = '2026-01-01T00:00:00Z'; NotAfter = '2031-01-01T00:00:00Z'; DaysLeft = 900; KeyAlgorithm = 'RSA'; KeySize = 4096; SignatureAlgorithm = 'sha256RSA'; Thumbprint = ('AA' + $Ski).PadRight(40, '0').Substring(0, 40) }
            }
        }
        $script:ca = {
            param([string]$Name, [string]$HostName, [string]$Type = 'Enterprise Subordinate CA')
            [pscustomobject]@{ Name = $Name; CommonName = $Name; DnsHostName = $HostName; Config = ('{0}\{1}' -f $HostName, $Name); Templates = @('User'); Properties = [pscustomobject]@{ CATypeName = $Type; ParentCA = '' } }
        }
        # An Enterprise root, an offline root with a sub CA of this forest under it, and a partner's root published only in AD.
        $script:Inv = [pscustomobject]@{
            EnterpriseCAs  = @((& $script:ca 'Example-Root-CA' 'root-ca01.corp.example.test' 'Enterprise Root CA'), (& $script:ca 'Example-Sub-CA2' 'sub-ca02.corp.example.test'))
            CACertificates = @(
                (& $script:cert 'Example-Root-CA' 'EnterpriseRoot' '1000' '' 'Example-Root-CA'),
                (& $script:cert 'Example-Root-CA2' 'StandaloneRoot' '2000' '' '' '' ''),
                (& $script:cert 'Example-Sub-CA2' 'EnterpriseSubordinate' '2222' '2000' 'Example-Sub-CA2' 'Example-Root-CA2'),
                (& $script:cert 'Partner Root CA' 'StandaloneRoot' '9000' '' '' '' ', O=Partner Example'))
        }
        $script:H = Get-MspkiCaHierarchy -Inventory $script:Inv
        $script:Node = { param([string]$Name) @($script:H.Hierarchies | ForEach-Object { $_.Nodes } | Where-Object { $_.Name -eq $Name })[0] }
    }
    It 'the model: "offline root" only when a CA of this forest chains to it' {
        $own = & $script:Node 'Example-Root-CA2'
        $own.Kind | Should -Be 'OfflineRoot'; $own.ExpectedOff | Should -BeTrue
        $p = & $script:Node 'Partner Root CA'
        $p.Kind | Should -Be 'PublishedRoot'
        $p.KindText | Should -Be 'Root published in AD (no CA of this forest under it)'
        $p.ExpectedOff | Should -BeFalse
        $script:H.Counts.OfflineRoots | Should -Be 1
        $script:H.Counts.PublishedRoots | Should -Be 1
        @($script:H.Hierarchies | Where-Object { $_.Root -eq 'Partner Root CA' })[0].Offline | Should -BeFalse
    }
    It 'the window: the row, the summary line and the pane say what the run knows, not "expected to be off"' {
        $v = Get-MspkiGuiPkiHierarchyView -Inventory $script:Inv -Findings @() -RunInfo $null
        $row = @($v.Rows | Where-Object { $_.Name -eq 'Partner Root CA' })[0]
        $row.ExpectedOff | Should -BeFalse
        $row.ShownPill.Text | Should -Not -Match 'Expected'
        $row.Say | Should -Not -Match 'expected to be off'
        $row.Say | Should -Match 'Root published in AD \(no CA of this forest under it\)'
        $v.Summary | Should -Match '1 offline root \(expected to be off\)'
        $v.Summary | Should -Match '1 root published in AD with no CA under it'
        $pane = Get-MspkiGuiPkiCaPane -Row $row -Inventory $script:Inv
        $pane.Note | Should -Not -Match 'that is how it should be'
        $pane.Note | Should -Match 'no CA found in this run was issued by it'
        $pane.Note | Should -Match 'does not say whether it is switched on or off'
    }
    It 'the engine: a CRL that was not read is a note for such a root, and still a warning for a root with a CA of this forest under it' {
        $r = InModuleScope MspkiHealthCheck {
            @((Test-MspkiOfflineRootCrl -RootName 'Partner Root CA' -HasCaUnder $false), (Test-MspkiOfflineRootCrl -RootName 'Example-Root-CA2'))
        }
        $r[0].Status | Should -Be 'Information'
        $r[0].Message | Should -Not -Match 'offline root|issuing CAs'
        $r[0].Message | Should -Match 'No CA certificate found in this run was issued by it'
        $r[1].Status | Should -Be 'Warning'
        $r[1].Message | Should -Match 'offline root'
    }
}

Describe 'A6A-13: a CA reads the same on the Objects page as in the hierarchy' {
    BeforeAll {
        $script:CaId = 'ca:ca01.corp.example.test\example-sub-ca'
        $script:Graph = [pscustomobject]@{
            Entities     = @([pscustomobject]@{ Id = $script:CaId; Type = 'CA'; Name = 'Example-Sub-CA'; Properties = [pscustomobject]@{ Config = 'ca01.corp.example.test\Example-Sub-CA' } })
            Observations = @(); Relations = @()
        }
        $script:Mk13 = {
            param([string]$Id, [string]$Status, [string]$Code, [string[]]$Sources)
            [pscustomobject]@{ Id = $Id; Category = 'CA'; Status = $Status; Severity = 'None'; StatusCode = $Code; Target = 'Example-Sub-CA'; Message = 'x'; Sources = $Sources
                Evidence = @(); Confidence = 'Confirmed'; EntityIds = @($script:CaId); Notes = ''; Role = ''; Endpoint = ''; RelatedCA = 'Example-Sub-CA' }
        }
        # A CA that was read and is fine (a pass and two notes), plus the optional read of its database that was not made.
        $script:Fs13 = @(
            (& $script:Mk13 'C1' 'Pass' 'OK' @('CA:ICertRequest'))
            (& $script:Mk13 'C2' 'Information' 'OK' @('CA:ICertRequest'))
            (& $script:Mk13 'C3' 'Information' 'OK' @('AD:EnrollmentServices'))
            (& $script:Mk13 'C4' 'Skipped' 'UNSUPPORTED' @('CA:CertificateAuthority.View'))
        )
        $script:Ix13 = New-MspkiGuiGraphIndex -Graph $script:Graph -Findings $script:Fs13
        $script:Rows13 = @{}; $list13 = ConvertTo-MspkiGuiRowList -Findings $script:Fs13; foreach ($row in $list13) { $script:Rows13[[string]$row.Id] = $row }
    }
    It 'the hierarchy says "Healthy" with the notes; the optional read is not the CA''s status' {
        $pill = Get-MspkiGuiCaStatusPill -Findings @($script:Fs13 | Where-Object { -not (Test-MspkiGuiOptionalRead -Finding $_) })
        $pill.Text | Should -Match '^Healthy'
        $pill.Text | Should -Match '2 notes'
    }
    It 'Objects says the same: all four findings are counted, the state is "healthy", not "skipped"' {
        $row = @(Get-MspkiGuiObjectList -Index $script:Ix13 -RowById $script:Rows13 | Where-Object { $_.Id -eq $script:CaId })[0]
        $row.FindingCount | Should -Be 4
        $row.FindingPill.Text | Should -Be '4 findings'
        $row.WorstStatus | Should -Not -Be 'Skipped'
        $row.FindingPill.Tone | Should -Be 'Good'
        $row.SubText | Should -Not -Match 'skipped'
        $row.SubText | Should -Match 'healthy'
        $row.SubText | Should -Match '2 notes'
        $row.NeedsAttention | Should -BeFalse
    }
    It 'a real problem still wins, and another object keeps its own rule' {
        $fs = @($script:Fs13) + @((& $script:Mk13 'C5' 'Warning' 'CONFIG_RISK' @('CA:ICertRequest')))
        $rows = @{}; $list = ConvertTo-MspkiGuiRowList -Findings $fs; foreach ($row in $list) { $rows[[string]$row.Id] = $row }
        $row = @(Get-MspkiGuiObjectList -Index (New-MspkiGuiGraphIndex -Graph $script:Graph -Findings $fs) -RowById $rows | Where-Object { $_.Id -eq $script:CaId })[0]
        $row.WorstStatus | Should -Be 'Warning'
        $row.NeedsAttention | Should -BeTrue
    }
}

Describe 'A6A-14: the "With findings" chip of the template matrix counts every row that shows a warning in the Findings column' {
    BeforeAll {
        $script:Matrix14 = [pscustomobject]@{
            CAs       = @([pscustomobject]@{ Name = 'Example-Sub-CA'; CaCount = 2; AdCount = 2 })
            Templates = @(
                [pscustomobject]@{ Name = 'Example-Gone'; ObjectFound = $false; DisplayName = ''; Purposes = ''; Oid = ''; Cells = @([pscustomobject]@{ CA = 'Example-Sub-CA'; State = 'Confirmed' }); Risks = @() }
                [pscustomobject]@{ Name = 'Example-UserAuth'; ObjectFound = $true; DisplayName = 'Example User'; Purposes = 'Client Authentication'; Oid = '1.3.6.1.4.1.311.21.8.1.2.3'; Cells = @([pscustomobject]@{ CA = 'Example-Sub-CA'; State = 'Confirmed' }); Risks = @() }
            )
        }
        $script:T14 = New-MspkiGuiPkiMatrixTable -Matrix $script:Matrix14
    }
    It 'the row with the warning cell is counted and found by the chip' {
        $ghost = @($script:T14.Table.Select("Name = 'Example-Gone'"))[0]
        [string]$ghost['RiskText'] | Should -Be 'No object in AD'
        [string]$ghost['RiskTone'] | Should -Be 'Warn'
        $script:T14.Counts.WithRisks | Should -Be 1
        $found = @($script:T14.Table.Select((Get-MspkiGuiPkiMatrixFilter -Chip 'Risks')))
        $found.Count | Should -Be 1
        [string]$found[0]['Name'] | Should -Be 'Example-Gone'
        # The chip with a search still filters both.
        @($script:T14.Table.Select((Get-MspkiGuiPkiMatrixFilter -Chip 'Risks' -Text 'user'))).Count | Should -Be 0
    }
    It 'the cell has a tooltip with its whole text, and the chip says what it counts' {
        $xaml = [IO.File]::ReadAllText((Join-Path $script:RepoRoot 'src\Gui\MainWindow.xaml'))
        $xaml | Should -Match 'Text="\{Binding \[RiskText\]\}"[^>]*ToolTip="\{Binding \[RiskText\]\}"'
        $xaml | Should -Match 'x:Name="ChipPkiRisk"[^>]*ToolTip="[^"]*no template object in Active Directory'
    }
}

Describe 'A6A-20: "the CA database reader is not on this computer" is one status, whichever read met it' {
    BeforeAll {
        $ca = [pscustomobject]@{ Name = 'Example Issuing CA'; Config = 'ca01.corp.example.test\Example Issuing CA'; Properties = [pscustomobject]@{ ConfigUsed = '' } }
        $r = InModuleScope MspkiHealthCheck -Parameters @{ C = $ca } {
            param($C)
            Mock Invoke-MspkiTimeLimitedScript { [pscustomobject]@{ Completed = $true; TimedOut = $false; ElapsedMs = 5; Errors = @(); Output = @(@{ Rows = @(); Errors = @(); Fatal = @{ HResult = '80040154'; Message = 'Class not registered' }; Trace = @() }) } }
            Get-MspkiNdesCaEvidence -CA $C -TimeoutSeconds 3
        }
        $script:Ndes20 = @($r.Findings)[0]
        # What the issued-certificate inventory reports for the same missing component (tests/Night1.IssuedCertificates.Tests.ps1).
        $script:Issued20 = New-MspkiFinding -Category 'CA' -Target 'Example Issuing CA' -Status 'Skipped' -StatusCode 'UNSUPPORTED' -Confidence 'Confirmed' -Sources @('CA:CertificateAuthority.View') `
            -Message 'The certificates issued by Example Issuing CA were not read: the CA database reader (part of the AD CS management tools) is not installed on this computer.'
    }
    It 'the NDES evidence read and the issued inventory give the same status and code' {
        [string]$script:Ndes20.Status | Should -Be ([string]$script:Issued20.Status)
        [string]$script:Ndes20.StatusCode | Should -Be ([string]$script:Issued20.StatusCode)
        $src = [IO.File]::ReadAllText((Join-Path $script:RepoRoot 'src\Discovery\IssuedCertificates.ps1'))
        $src | Should -Match "(?s)'Unsupported' \{.{0,400}?-Status 'Skipped' -StatusCode 'UNSUPPORTED'"
    }
    It 'the window calls both "Could not check", never one of them "Skipped"' {
        $a = Get-MspkiGuiFindingStatusKey -Finding $script:Ndes20
        $b = Get-MspkiGuiFindingStatusKey -Finding $script:Issued20
        $a | Should -Be 'CouldNotCheck'
        $a | Should -Be $b
        (ConvertTo-MspkiGuiRow -Finding $script:Ndes20).StatusWord | Should -Be 'Could not check'
    }
    It 'a normal user''s run is not "incomplete" for it (D19, D27), and the advice is the one about the CA database' {
        InModuleScope MspkiHealthCheck -Parameters @{ F = $script:Ndes20 } { param($F) Test-MspkiIncompleteFinding -Finding $F } | Should -BeFalse
        InModuleScope MspkiHealthCheck -Parameters @{ F = $script:Ndes20 } { param($F) Get-MspkiExitCode -Findings @($F) } | Should -Not -Be 5
        (Get-MspkiFindingDiagnosis -Finding $script:Ndes20 -Recompute).Topic | Should -Be 'CA_DB_NOT_READ'
        Test-MspkiGuiOptionalRead -Finding $script:Ndes20 | Should -BeTrue
        Test-MspkiGuiExpectedGap -Finding $script:Ndes20 | Should -BeTrue
    }
}

Describe 'A6A-28: "component missing" says one thing about where the component comes from' {
    It 'does not call the component "in-box" and "part of the management tools" in one sentence' {
        $issued = [pscustomobject]@{ Requested = $true; CAs = @([pscustomobject]@{ CA = 'Example-Sub-CA'; Status = 'Unsupported'; Rows = 0; Reason = '' }); Rows = 0 }
        $src = [IO.File]::ReadAllText((Join-Path $script:RepoRoot 'src\Gui\GuiPki.ps1'))
        $src | Should -Not -Match 'in-box certificate database view'
        $src | Should -Match 'the CA database view of the AD CS management tools, which is not on this computer'
    }
}
