# GUI-1 Part C: the rubric failures of AUDIT-5 (A5-03, A5-14, A5-30) as behaviour. Before these fixes the Overview headline was one
# 55-word paragraph in title type, and an area with a warning showed a green tick. Example names only.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    foreach ($f in 'GuiModel.ps1', 'GuiView.ps1', 'GuiEntity.ps1', 'GuiMission.ps1', 'GuiPki.ps1') { . (Join-Path $script:RepoRoot ('src\Gui\' + $f)) }
    $script:f = {
        param([string]$Id, [string]$Category, [string]$Status, [string]$Code = 'OK', [string]$Severity = 'Medium')
        [pscustomobject]@{ Id = $Id; Category = $Category; Status = $Status; StatusCode = $Code; Severity = $Severity; Target = 'Example-Sub-CA'; RelatedCA = 'Example-Sub-CA'; Endpoint = ''; Sources = @('AD'); Confidence = 'Confirmed'; Message = 'm' }
    }
}

Describe 'The Overview headline is a short line, with the detail one line below (A5-14)' {
    It 'keeps "n actions need attention. Most urgent: ..." as the headline and moves the rest to the detail' {
        $full = '2 actions need attention. Most urgent: Revocation and CA certificate data is published only over LDAP. Also not checked: the CA database was not read for NDES requests on 3 CAs: the CA database reader is not installed on this computer.'
        $p = Split-MspkiGuiHeadline -Text $full
        $p.Title | Should -Be '2 actions need attention. Most urgent: Revocation and CA certificate data is published only over LDAP.'
        $p.Detail | Should -Be 'Also not checked: the CA database was not read for NDES requests on 3 CAs: the CA database reader is not installed on this computer.'
        $p.AsOf | Should -Be ''
        (@($p.Title -split '\s+').Count -lt 20) | Should -BeTrue
    }

    It 'says when an earlier run is from on its own small line, not inside the headline' {
        $p = Split-MspkiGuiHeadline -Text 'As of 30 Nov 2026, 16:02 UTC: 2 actions need attention. Most urgent: The CRL has expired. Example-Root-CA could not be read, so only what it publishes was checked.'
        $p.AsOf | Should -Be 'As of 30 Nov 2026, 16:02 UTC'
        $p.Title | Should -Be '2 actions need attention. Most urgent: The CRL has expired.'
        $p.Detail | Should -Be 'Example-Root-CA could not be read, so only what it publishes was checked.'
    }

    It 'keeps a one-sentence headline whole, and splits any other text after its first sentence' {
        (Split-MspkiGuiHeadline -Text 'Everything checked is healthy.').Title | Should -Be 'Everything checked is healthy.'
        (Split-MspkiGuiHeadline -Text 'Everything checked is healthy.').Detail | Should -Be ''
        $p = Split-MspkiGuiHeadline -Text 'Nothing this run checked needs attention, but not enough was checked to call it healthy. Example-Sub-CA could not be read (the CA refused this account).'
        $p.Title | Should -Be 'Nothing this run checked needs attention, but not enough was checked to call it healthy.'
        $p.Detail | Should -Be 'Example-Sub-CA could not be read (the CA refused this account).'
        $q = Split-MspkiGuiHeadline -Text 'Partial run: 1 action needs attention. Most urgent: NDES returns a server error. The run stopped early.'
        $q.Title | Should -Be 'Partial run: 1 action needs attention. Most urgent: NDES returns a server error.'
        (Split-MspkiGuiHeadline -Text '').Title | Should -Be ''
    }

    It 'loses no word of the sentence the run built' {
        $full = 'As of 30 Nov 2026, 16:02 UTC: 2 actions need attention. Most urgent: The CRL has expired. Also not checked: x.'
        $p = Split-MspkiGuiHeadline -Text $full
        (@($p.AsOf + ':', $p.Title.Substring(0, 1).ToLowerInvariant() + $p.Title.Substring(1), $p.Detail) -join ' ') | Should -Be $full
    }
}

Describe 'A green tick means all good (A5-30)' {
    It 'an area with one warning scores 90 and shows a warning mark, not a tick' {
        $s = Get-MspkiGuiHealthScore -Findings @((& $script:f 'F1' 'AIA' 'Warning' 'CONFIG_RISK'), (& $script:f 'F2' 'AIA' 'Pass')) -Completed $true -HasCa $true
        $a = @($s.Areas | Where-Object { $_.Name -eq 'Publication' })[0]
        $a.Score | Should -Be 90
        $a.Glyph | Should -Be ([string][char]0xE7BA)
        $a.GlyphTone | Should -Be 'Warn'
    }

    It 'an area with only passes keeps its tick' {
        $s = Get-MspkiGuiHealthScore -Findings @((& $script:f 'F2' 'AIA' 'Pass')) -Completed $true -HasCa $true
        $a = @($s.Areas | Where-Object { $_.Name -eq 'Publication' })[0]
        $a.Glyph | Should -Be ([string][char]0xE73E)
        $a.GlyphTone | Should -Be 'Good'
    }
}

Describe 'Nothing in the Findings grid is cut at full HD, and its words are for people (A5-14, A5-17)' {
    It 'gives the status and category columns room for their longest words on a wide grid' {
        $p = Get-MspkiGuiGridColumnPlan -Width 1500
        ([int]$p.Status -ge 150) | Should -BeTrue -Because '"Could not check" with its mark needs about 150 px'
        ([int]$p.Category -ge 130) | Should -BeTrue -Because '"Enrollment services" and "Intune connector" need about 130 px'
        $q = Get-MspkiGuiGridColumnPlan -Width 760
        ([int]$q.Status -ge 150) | Should -BeTrue
        ([int]$q.ConfidenceIcon -ge 52) | Should -BeTrue -Because 'the narrow confidence column has a header'
    }
    It 'shows a category in words in the row and keeps the engine''s name for filters' {
        $row = ConvertTo-MspkiGuiRow -Finding (& $script:f 'F9' 'WebEnrollment' 'Warning' 'HTTP_NO_TLS')
        $row.Category | Should -Be 'WebEnrollment'
        $row.CategoryText | Should -Be 'Web enrollment'
        (ConvertTo-MspkiGuiRow -Finding (& $script:f 'F8' 'ADDependency' 'Pass')).CategoryText | Should -Be 'Directory access'
        (ConvertTo-MspkiGuiRow -Finding (& $script:f 'F7' 'CRL' 'Pass')).CategoryText | Should -Be 'CRL'
    }
}

Describe 'The PKI services page opens on a service (review R14)' {
    It 'picks the first service of a kind with findings that need attention, then any service, then a finding' {
        $quiet = [pscustomobject]@{ RiskCount = 0; Instances = @([pscustomobject]@{ Tag = 'ent:svc-a' }); Findings = @() }
        $loud = [pscustomobject]@{ RiskCount = 2; Instances = @([pscustomobject]@{ Tag = 'ent:svc-b' }); Findings = @([pscustomobject]@{ Id = 'F1' }) }
        $only = [pscustomobject]@{ RiskCount = 1; Instances = @(); Findings = @([pscustomobject]@{ Id = 'F2' }) }
        Get-MspkiGuiServiceDefaultTag -Sections @($quiet, $loud) | Should -Be 'ent:svc-b'
        Get-MspkiGuiServiceDefaultTag -Sections @($quiet, $only) | Should -Be 'ent:svc-a'
        Get-MspkiGuiServiceDefaultTag -Sections @($only) | Should -Be 'F2'
        Get-MspkiGuiServiceDefaultTag -Sections @() | Should -Be ''
    }
}

Describe 'The engine''s one-word kinds are not shown as they are (A5-17)' {
    It 'names a service in words in its pane title' {
        $ix = [pscustomobject]@{ Entities = @{ 's1' = [pscustomobject]@{ Name = 'WebEnrollment on ca01'; Type = 'Service' }; 'h1' = [pscustomobject]@{ Name = 'WebEnrollment'; Type = 'Host' } } }
        Get-MspkiGuiEntityName -Index $ix -Id 's1' | Should -Be 'Web Enrollment on ca01'
        Get-MspkiGuiEntityName -Index $ix -Id 'h1' | Should -Be 'WebEnrollment' -Because 'only a service name carries the kind word'
    }
    It 'puts kinds in words' {
        Get-MspkiGuiKindWord -Text 'WebEnrollment' | Should -Be 'Web Enrollment'
        Get-MspkiGuiKindWord -Text 'CDP, FreshestCRL' | Should -Be 'CDP, Delta CRL (freshest CRL)'
        Get-MspkiGuiKindWord -Text 'NDES' | Should -Be 'NDES'
    }
}

Describe 'The Overview groups its CA cards by hierarchy (B1)' {
    BeforeAll {
        $node = { param($Key, $Name, $Kind, $Depth, $Parent, [bool]$Ent) [pscustomobject]@{ Key = $Key; Name = $Name; CAName = $(if ($Ent) { $Name } else { '' }); Kind = $Kind; Depth = $Depth; ParentKey = $Parent; IssuerName = ''; Enterprise = $Ent } }
        $script:h2 = [pscustomobject]@{ Hierarchies = @(
                [pscustomobject]@{ Root = 'Example-Root-CA'; RootKind = 'EnterpriseRoot'; Offline = $false; Nodes = @((& $node 'ca:Example-Root-CA' 'Example-Root-CA' 'EnterpriseRoot' 0 '' $true), (& $node 'ca:Example-Sub-CA' 'Example-Sub-CA' 'EnterpriseSubordinate' 1 'ca:Example-Root-CA' $true)) },
                [pscustomobject]@{ Root = 'Example-Root-CA2'; RootKind = 'OfflineRoot'; Offline = $true; Nodes = @((& $node 'dn:CN=Example-Root-CA2' 'Example-Root-CA2' 'OfflineRoot' 0 '' $false), (& $node 'ca:Example-Sub-CA2' 'Example-Sub-CA2' 'EnterpriseSubordinate' 1 'dn:CN=Example-Root-CA2' $true)) }) }
        $script:h1 = [pscustomobject]@{ Hierarchies = @($script:h2.Hierarchies[1]) }
    }
    It 'orders the cards root first, hierarchy by hierarchy, whatever order the directory listed the CAs in' {
        $p = @(Get-MspkiGuiCaCardPlace -Hierarchy $script:h2 -Names @('Example-Sub-CA2', 'Example-Sub-CA', 'Example-Root-CA'))
        (@($p | ForEach-Object { $_.Name }) -join ',') | Should -Be 'Example-Root-CA,Example-Sub-CA,Example-Sub-CA2'
    }
    It 'says on each card which hierarchy the CA is in and which CA issued it' {
        $p = @(Get-MspkiGuiCaCardPlace -Hierarchy $script:h2 -Names @('Example-Sub-CA2', 'Example-Sub-CA', 'Example-Root-CA'))
        $p[0].Place | Should -Be ('Hierarchy 1 of 2 {0} root of its hierarchy' -f [char]0x00B7)
        $p[1].Place | Should -Be ('Hierarchy 1 of 2 {0} issued by Example-Root-CA' -f [char]0x00B7)
        $p[2].Place | Should -Be ('Hierarchy 2 of 2 {0} issued by Example-Root-CA2 (offline root CA, expected to be off)' -f [char]0x00B7)
    }
    It 'does not number a single hierarchy, and leaves a CA it does not know without a place' {
        $p = @(Get-MspkiGuiCaCardPlace -Hierarchy $script:h1 -Names @('Example-Other-CA', 'Example-Sub-CA2'))
        $p[0].Name | Should -Be 'Example-Sub-CA2'
        $p[0].Place | Should -Be 'Issued by Example-Root-CA2 (offline root CA, expected to be off)'
        $p[1].Name | Should -Be 'Example-Other-CA'
        $p[1].Place | Should -Be ''
        @(Get-MspkiGuiCaCardPlace -Hierarchy $null -Names @('Example-Sub-CA')).Count | Should -Be 1
    }
}

Describe 'Discovery coverage reads as a sentence (A5-03 polish)' {
    It 'does not turn a plural marker into a reason, and names the missing component in words' {
        $ri = [pscustomobject]@{ Methods = @(
                [pscustomobject]@{ Method = 'CA:CertificateAuthority.View'; Outcome = 'Unsupported'; Detail = 'CertificateAuthority.View is not registered on this computer'; ElapsedMs = 3 },
                [pscustomobject]@{ Method = 'CA:CertificateAuthority.View:Issued'; Outcome = 'Unsupported'; Detail = 'ca01.corp.example.test\Example-Sub-CA: 0 row(s), 0 page(s), status Unsupported'; ElapsedMs = 2 }) }
        $text = (@((Get-MspkiGuiCoverage -RunInfo $ri -Findings @()).Items) | ForEach-Object { [string]$_.Reason }) -join ' | '
        $text | Should -Not -BeNullOrEmpty
        $text | Should -Not -Match '; s\)' -Because 'that was "row(s)" read as a reason'
        $text | Should -Not -Match '\(s\)'
        $text | Should -Not -Match 'certificateAuthority' -Because 'a class name is not lower-cased into a sentence'
        $text | Should -Match 'the CA database reader \(part of the AD CS management tools\) is not installed on this computer'
    }
    It 'keeps a real reason in brackets' {
        $ri = [pscustomobject]@{ Methods = @([pscustomobject]@{ Method = 'CA:GetCAProperty'; Outcome = 'Error'; Detail = 'ca01.corp.example.test\Example-Sub-CA: Failed (the handle is invalid)'; ElapsedMs = 3 }) }
        (@((Get-MspkiGuiCoverage -RunInfo $ri -Findings @()).Items)[0].Reason) | Should -Match 'the handle is invalid'
    }
}

Describe 'Rubric round 1 of GUI-1: what the frames showed' {
    It 'keeps an area note to what fits: the reason in brackets stays in the tooltip when the note is long' {
        $long = '2 of 3 checks ran; CA settings not read (the CA did not answer and the cause is not known (its service may be stopped, or its host refuses this account))'
        Get-MspkiGuiAreaNote -Text $long | Should -Be '2 of 3 checks ran; CA settings not read'
        Get-MspkiGuiAreaNote -Text 'All 3 checks ran' | Should -Be 'All 3 checks ran'
        $fits = '4 of 5 checks ran; CA databases not read for NDES (this account may not read the CA database)'
        Get-MspkiGuiAreaNote -Text $fits | Should -Be $fits -Because 'two lines hold it'
        Get-MspkiGuiAreaNote -Text '' | Should -Be ''
    }
    It 'names the dependent service on a CA card, never an empty name before "on"' {
        $ca = [pscustomobject]@{ Name = 'Example-Sub-CA'; DnsHostName = 'ca01.corp.example.test'; Templates = @() }
        $dep = [pscustomobject]@{ Id = 'D1'; Category = 'CES'; Status = 'Warning'; StatusCode = 'TLS_CERT_EXPIRING'; Severity = 'Medium'; Target = 'enroll.corp.example.test'; RelatedCA = 'Example-Sub-CA'; Endpoint = ''; Sources = @('AD'); Confidence = 'Confirmed'; Message = 'm' }
        $card = Get-MspkiGuiCaCard -CA $ca -Findings @($dep)
        $card.Facts | Should -Match 'CES on enroll\.corp\.example\.test'
        $card.Facts | Should -Not -Match '\(\s+on '
    }
    It 'leaves the message room in the Findings grid at the minimum size' {
        $p = Get-MspkiGuiGridColumnPlan -Width 585
        $fixed = [int]$p.Status + [int]$p.Target + [int]$p.Category + [int]$p.Severity + [int]$p.Confidence + [int]$p.ConfidenceIcon
        ((585 - 22 - $fixed) -ge 150) | Should -BeTrue -Because ('the message column gets what is left: {0} px' -f (585 - 22 - $fixed))
    }
}