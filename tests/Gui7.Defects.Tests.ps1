# GUI-7 Priority 1: the defects of VERIFY-1 Part E (W-xx) and V1-24, the pure side: the words and the rules, without a window.
# Each test fails on the behaviour before GUI-7. The window side is tests\Gui7.DefectsWindow.Tests.ps1. Example names only.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    foreach ($f in 'GuiModel.ps1', 'GuiView.ps1', 'GuiEntity.ps1', 'GuiMission.ps1', 'GuiLifecycle.ps1', 'GuiPki.ps1', 'GuiMap.ps1', 'GuiMapPage.ps1', 'GuiLearn.ps1', 'GuiFix.ps1', 'GuiSnapshot.ps1') { . (Join-Path $script:RepoRoot ('src\Gui\' + $f)) }
    $script:Hint = [string][char]0x200B
    $script:Gap3 = [pscustomobject]@{
        HeadlineTail = '2 checks were refused to this account: the CA-side settings of 2 CAs; the NDES template settings of ndes01.corp.example.test.'
        Short = 'Not read: 3 checks.'; Text = 'Not read: the CA-side settings of 2 CAs; the CA database of 2 CAs; the NDES template settings of ndes01.corp.example.test.'
        Items = @(
            [pscustomobject]@{ Key = 'caside'; Name = 'the CA-side settings'; NeedsRights = $true; Text = 'the CA-side settings of 2 CAs' }
            [pscustomobject]@{ Key = 'cadb'; Name = 'the CA database'; NeedsRights = $false; Text = 'the CA database of 2 CAs' }
            [pscustomobject]@{ Key = 'ndesside'; Name = 'the NDES template settings'; NeedsRights = $true; Text = 'the NDES template settings of ndes01.corp.example.test' }
        )
    }
}

Describe 'W-08, W-09: the headline and the score column count the same checks' {
    It 'counts every check that was not read in the headline, and says how many of them were refused' {
        Get-MspkiGuiAdminGapHeadline -Gap $script:Gap3 | Should -Be '3 checks were not read: the CA-side settings of 2 CAs; the CA database of 2 CAs; the NDES template settings of ndes01.corp.example.test. 2 of them were refused to this account.'
    }
    It 'keeps the model''s sentence when every check that was not read was refused' {
        $g = [pscustomobject]@{ HeadlineTail = '1 check was refused to this account: the CA-side settings of 2 CAs.'; Items = @($script:Gap3.Items[0]) }
        Get-MspkiGuiAdminGapHeadline -Gap $g | Should -Be '1 check was refused to this account: the CA-side settings of 2 CAs.'
    }
    It 'names several unread checks under the ring without their long "of ..." part (no eight-line paragraph, no host name broken in the middle)' {
        Get-MspkiGuiAdminGapShort -Gap $script:Gap3 | Should -Be 'Not read: the CA-side settings; the CA database; the NDES template settings.'
    }
    It 'names one unread check whole, and leaves out a long host name' {
        Get-MspkiGuiAdminGapShort -Gap ([pscustomobject]@{ Short = 'x'; Items = @($script:Gap3.Items[0]) }) | Should -Be 'Not read: the CA-side settings of 2 CAs.'
        Get-MspkiGuiAdminGapShort -Gap ([pscustomobject]@{ Short = 'x'; Items = @($script:Gap3.Items[2]) }) | Should -Be 'Not read: the NDES template settings.'
    }
}

Describe 'W-10: the Findings grid at the minimum window size' {
    It 'gives the message the room of the severity and confidence columns (both are pills in the details pane)' {
        $p = Get-MspkiGuiGridColumnPlan -Width 600
        $p.Severity | Should -Be 0
        $p.Confidence | Should -Be 0
        $p.ConfidenceIcon | Should -Be 0
        (600 - 22 - $p.Status - $p.Target - $p.Category) | Should -BeGreaterOrEqual 290
    }
}

Describe 'W-07, W-17, W-26: Discovery coverage and the mark of "not available here"' {
    BeforeAll {
        $ri = [pscustomobject]@{ Methods = @(
                [pscustomobject]@{ Method = 'AD:EnrollmentServices'; Outcome = 'Success'; Detail = '2 object(s)'; ElapsedMs = 12 }
                [pscustomobject]@{ Method = 'CA:Database'; Outcome = 'Unsupported'; Detail = 'CertificateAuthority.View is not registered on this computer'; ElapsedMs = 3 }
                [pscustomobject]@{ Method = 'CAHost:Settings'; Outcome = 'PermissionDenied'; Detail = 'sub-ca02.corp.example.test: 0x80070005'; ElapsedMs = 40 }
            ) }
        $f = & (Get-Module MspkiHealthCheck) {
            $x = New-MspkiFinding -Sources @('CAHost:Settings') -Confidence 'Confirmed' -Stage 'Discovery' -Evidence @('Test data.') -Category 'CA' -Target 'sub-ca02.corp.example.test' -Status 'Skipped' -StatusCode 'PERMISSION_DENIED' -Message 'The CA-side settings could not be read: needs rights.'
            $x.Id = 'F9001'; $x
        }
        $script:Cov = Get-MspkiGuiCoverage -RunInfo $ri -Findings @($f)
    }
    It 'counts the words the badges show ("not available here"), never a class that no badge shows ("failed")' {
        $script:Cov.Text | Should -Match '1 not available here'
        $script:Cov.Text | Should -Not -Match 'failed'
    }
    It 'marks "not available here" with the component glyph, in the "could not check" tone, and keeps the lock for a refusal' {
        $u = @($script:Cov.Items | Where-Object { $_.Outcome -eq 'Unsupported' })[0]
        $u.Pill.Text | Should -Be 'Not available here'
        $u.Pill.Glyph | Should -Be ([string][char]0xE950)
        $u.Pill.Tone | Should -Be 'Admin'
        $d = @($script:Cov.Items | Where-Object { $_.Outcome -eq 'PermissionDenied' })[0]
        $d.Pill.Glyph | Should -Be ([string][char]0xE72E)
    }
    It 'gives a finding that could not run for a missing component the component glyph too' {
        $un = [pscustomobject]@{ Status = 'Skipped'; StatusCode = 'UNSUPPORTED' }
        $pd = [pscustomobject]@{ Status = 'Skipped'; StatusCode = 'PERMISSION_DENIED' }
        (Get-MspkiGuiFindingPill -Finding $un).Glyph | Should -Be ([string][char]0xE950)
        (Get-MspkiGuiFindingPill -Finding $un).Text | Should -Be 'Could not check'
        (Get-MspkiGuiFindingPill -Finding $pd).Glyph | Should -Be ([string][char]0xE72E)
    }
    It 'links the row of a read on a CA host to the finding that explains it ("Why and what to do")' {
        $d = @($script:Cov.Items | Where-Object { $_.Outcome -eq 'PermissionDenied' })[0]
        $d.HasFinding | Should -BeTrue
        $d.FindingTag | Should -Be 'F9001'
    }
}

Describe 'W-14, W-16, W-33: values in the narrow details pane' {
    It 'shows each place an address was found in on its own line, a certificate by its common name and the start of its thumbprint' {
        $t = Format-MspkiGuiFoundIn -Text 'certificate CN=Example Issuing CA, DC=corp, DC=example, DC=test (0A1B2C3D4E5F60718293A4B5C6D7E8F901234567); CA properties of Example Issuing CA'
        $lines = @($t -split "`n")
        $lines.Count | Should -Be 2
        $lines[0] | Should -Be ([string][char]0x2022 + ' certificate Example Issuing CA (0A1B2C3D' + [string][char]0x2026 + ')')
        $lines[1] | Should -Be ([string][char]0x2022 + ' CA properties of Example Issuing CA')
        Format-MspkiGuiFoundIn -Text 'CA properties of Example Issuing CA' | Should -Be 'CA properties of Example Issuing CA'
    }
    It 'says the result of an address in words and shows a status code only when it adds something (never "Pass (code OK)")' {
        $row = @{ Url = 'http://pki.example.test/CertEnroll/a.crl'; Host = 'pki.example.test'; Contacted = $true; ResultText = 'Pass'; Tone = 'Good'; Glyph = ''; StatusCode = 'OK'
            FoundIn = 'certificate CN=Example Issuing CA, DC=example, DC=test (0A1B2C3D4E5F60718293A4B5C6D7E8F901234567); CA properties of Example Issuing CA'; CAs = 'Example Issuing CA'; KindText = 'CRL'; FindingIds = '' }
        $pane = Get-MspkiGuiAddressPane -Row $row
        $facts = @($pane.Sections | ForEach-Object { $_.Facts })
        @($facts | Where-Object { $_.Name -eq 'Result' })[0].Value | Should -Be 'Pass'
        @($facts | Where-Object { $_.Name -eq 'Status code' }).Count | Should -Be 0
        $fi = @($facts | Where-Object { $_.Name -eq 'Found in' })[0]
        @($fi.Shown -split "`n").Count | Should -Be 2
        $fi.Value | Should -Match '0A1B2C3D4E5F60718293A4B5C6D7E8F901234567'
        $pane.CopyText | Should -Match '0A1B2C3D4E5F60718293A4B5C6D7E8F901234567'
        $row.ResultText = 'Failing'; $row.StatusCode = 'HTTP_404'
        $facts = @((Get-MspkiGuiAddressPane -Row $row).Sections | ForEach-Object { $_.Facts })
        @($facts | Where-Object { $_.Name -eq 'Result' })[0].Value | Should -Be 'Failing'
        @($facts | Where-Object { $_.Name -eq 'Status code' })[0].Value | Should -Be 'HTTP_404'
    }
    It 'lets an address wrap after a slash of its path, never inside "://" and never inside a word' {
        $u = 'http://root-ca01.corp.example.test/CertEnroll/Example-Root-CA.crl'
        $s = Format-MspkiGuiBreakText -Text $u
        $s | Should -Match ([regex]::Escape('test/' + $script:Hint + 'CertEnroll/' + $script:Hint + 'Example'))
        $s | Should -Not -Match ([regex]::Escape(':' + $script:Hint))
        $s | Should -Not -Match ([regex]::Escape('/' + $script:Hint + '/'))
        Remove-MspkiGuiBreakHint -Text $s | Should -Be $u
    }
    It 'lets an encoded address wrap before "%20", never between "%" and "20"' {
        $u = 'http://pki.example.test/CertEnroll/Example%20Issuing%20CA.crl'
        $s = Format-MspkiGuiBreakText -Text $u
        $s | Should -Match ([regex]::Escape('Example' + $script:Hint + '%20Issuing' + $script:Hint + '%20CA.'))
        $s | Should -Not -Match ([regex]::Escape('%' + $script:Hint))
        Remove-MspkiGuiBreakHint -Text $s | Should -Be $u
    }
    It 'lets a distinguished name of an object''s properties wrap after a comma (the Objects page showed "DC=exa" / "mple")' {
        $s = Format-MspkiGuiBreakText -Text 'CN=Example Issuing CA,CN=AIA,CN=Public Key Services,CN=Services,CN=Configuration,DC=corp,DC=example,DC=test'
        $s | Should -Match ([regex]::Escape(',' + $script:Hint + 'DC=example'))
    }
}

Describe 'W-18: the badge of an object the run knows only through another object' {
    It 'never says "Seen or named in 0 places"' {
        Get-MspkiGuiSeenBadge -Seen 0 -Related 1 | Should -Be 'Known through 1 linked object'
        Get-MspkiGuiSeenBadge -Seen 0 -Related 0 | Should -Be 'No place recorded'
        Get-MspkiGuiSeenBadge -Seen 2 -Related 5 | Should -Be 'Seen or named in 2 places'
    }
}

Describe 'W-19: addresses that would carry the same words on the map' {
    It 'tells three enrollment addresses of one host apart by their folder' {
        $p = Get-MspkiGuiMapDistinctPart -Urls @('https://enroll.corp.example.test/A_CES_Kerberos/service.svc/CES', 'https://enroll.corp.example.test/B_CES_Kerberos/service.svc/CES', 'https://enroll.corp.example.test/C_CES_Kerberos/service.svc/CES')
        @($p | Sort-Object -Unique).Count | Should -Be 3
        @($p | Where-Object { -not $_ }).Count | Should -Be 0
    }
    It 'tells the base and the delta CRL of one directory object apart in plain words' {
        $p = Get-MspkiGuiMapDistinctPart -Urls @('ldap:///CN=Example-Sub-CA2,CN=sub-ca02,CN=CDP,CN=Public%20Key%20Services,CN=Services,CN=Configuration,DC=corp,DC=example,DC=test?certificateRevocationList?base?objectClass=cRLDistributionPoint', 'ldap:///CN=Example-Sub-CA2,CN=sub-ca02,CN=CDP,CN=Public%20Key%20Services,CN=Services,CN=Configuration,DC=corp,DC=example,DC=test?deltaRevocationList?base?objectClass=cRLDistributionPoint')
        $p[0] | Should -Be 'base CRL'
        $p[1] | Should -Be 'delta CRL'
    }
    It 'tells two directory objects of two hosts apart by the host container, and numbers what nothing else tells apart' {
        $p = Get-MspkiGuiMapDistinctPart -Urls @('ldap:///CN=Example-Sub-CA2,CN=sub-ca02,CN=CDP,DC=example,DC=test', 'ldap:///CN=Example-Sub-CA2,CN=sub-ca03,CN=CDP,DC=example,DC=test')
        $p[0] | Should -Be 'sub-ca02'; $p[1] | Should -Be 'sub-ca03'
        $q = Get-MspkiGuiMapDistinctPart -Urls @('http://pki.example.test/a.crl', 'http://pki.example.test/a.crl')
        $q[0] | Should -Be '1 of 2'; $q[1] | Should -Be '2 of 2'
    }
}

Describe 'W-12: the help under a value of a fix script' {
    It 'leaves out the catalog''s made-up example under a value that came from this finding, and keeps it under a value to fill' {
        $d = 'The DNS name of the domain whose Cert Publishers group should hold the CA, from the finding, for example corp.example.test.'
        Get-MspkiGuiFixValueHelp -Description $d -Kind 'Finding' | Should -Be 'The DNS name of the domain whose Cert Publishers group should hold the CA, from the finding.'
        Get-MspkiGuiFixValueHelp -Description $d -Kind 'Fill' | Should -Be $d
        Get-MspkiGuiFixValueHelp -Description 'The computer name of the CES server (the server whose IIS runs the applications), for example ces01.corp.example.test. The script reads there which account the pools run as.' -Kind 'Finding' | Should -Be 'The computer name of the CES server (the server whose IIS runs the applications). The script reads there which account the pools run as.'
        Get-MspkiGuiFixValueHelp -Description 'The IPv4 address of a computer that cannot reach the CA (for example the computer the health check ran on).' -Kind 'Finding' | Should -Be 'The IPv4 address of a computer that cannot reach the CA.'
    }
}

Describe 'W-22, W-25, W-29: small rules' {
    It 'shows the minimap only where the view has room for it (not at the minimum window size)' {
        Test-MspkiGuiMiniMapRoom -ViewWidth 600 -ViewHeight 360 | Should -BeFalse
        Test-MspkiGuiMiniMapRoom -ViewWidth 1100 -ViewHeight 700 | Should -BeTrue
        Test-MspkiGuiMiniMapRoom -ViewWidth 1076 -ViewHeight 385 | Should -BeTrue -Because 'a 1360 x 860 window with the read-only bar of a results file'
        Test-MspkiGuiMiniMapRoom -ViewWidth 720 -ViewHeight 330 | Should -BeFalse -Because 'the minimap would take more than a tenth of the view'
    }
    It 'does not name "Held down by" in the first step of the tour (it is not on screen when nothing limits the score)' {
        @(Get-MspkiGuiTourStop)[0].Text | Should -Not -Match 'Held down by'
        @(Get-MspkiGuiTourStop)[0].Text | Should -Match 'limits the score'
    }
    It 'gives "Runs out first" rows that read the same their end date' {
        $rows = @(
            [pscustomobject]@{ Title = 'dev01.corp.example.test - This computer' }
            [pscustomobject]@{ Title = 'dev01.corp.example.test - This computer' }
            [pscustomobject]@{ Title = 'Example Issuing CA - Example' }
        )
        $out = @(Get-MspkiGuiDistinctNextTitle -Items $rows -Ends @('3 Jan 2027', '9 Mar 2027', '1 Jun 2030'))
        $out[0].Title | Should -Match 'ends 3 Jan 2027$'
        $out[1].Title | Should -Match 'ends 9 Mar 2027$'
        $out[2].Title | Should -Be 'Example Issuing CA - Example'
    }
}

Describe 'V1-24: the review tool stages its frames from the data on show' {
    BeforeAll {
        $script:Graph = [pscustomobject]@{
            Entities = @(
                [pscustomobject]@{ Id = 'ca:1'; Type = 'CA'; Name = 'Example Issuing CA'; Properties = [pscustomobject]@{ Kind = 'Enterprise' } }
                [pscustomobject]@{ Id = 'ep:2'; Type = 'Endpoint'; Name = 'x'; Properties = [pscustomobject]@{ Url = 'http://pki.example.test/CertEnroll/b.crl' } }
                [pscustomobject]@{ Id = 'ep:1'; Type = 'Endpoint'; Name = 'y'; Properties = [pscustomobject]@{ Url = 'ldap:///CN=x,DC=example,DC=test' } }
                [pscustomobject]@{ Id = 'ep:3'; Type = 'Endpoint'; Name = 'z'; Properties = [pscustomobject]@{ Url = 'http://pki.example.test/CertEnroll/a.crt' } }
                [pscustomobject]@{ Id = 'host:1'; Type = 'Host'; Name = 'dc01.corp.example.test'; Properties = $null }
            )
            Relations = @([pscustomobject]@{ From = 'ca:1'; Type = 'references'; To = 'ep:2' })
            Observations = @([pscustomobject]@{ EntityId = 'ca:1'; Kind = 'Seen' }, [pscustomobject]@{ EntityId = 'host:1'; Kind = 'Seen' })
        }
    }
    It 'names an address of the set on show in "Now checking" (never a fixture address)' {
        Get-MspkiGuiSnapshotLiveTarget -Graph $script:Graph | Should -Be 'HTTP pki.example.test/CertEnroll/a.crt'
        Get-MspkiGuiSnapshotLiveTarget -Graph ([pscustomobject]@{ Entities = @() }) | Should -Be ''
    }
    It 'stages "no CA" without a CA in the graph, so the map of the frame draws none, and leaves the data on show as it was' {
        $data = [pscustomobject]@{ Inventory = [pscustomobject]@{ EnterpriseCAs = @('x') }; Findings = @([pscustomobject]@{ Category = 'CA' }, [pscustomobject]@{ Category = 'CRL' }); Graph = $script:Graph }
        $none = Get-MspkiGuiSnapshotNoCaData -Data $data
        @($none.Graph.Entities | Where-Object { $_.Type -in @('CA', 'CACertificate', 'Endpoint') }).Count | Should -Be 0
        @($none.Graph.Entities).Count | Should -Be 1
        @($none.Graph.Relations).Count | Should -Be 0
        @($none.Graph.Observations).Count | Should -Be 1
        @($none.Inventory.EnterpriseCAs).Count | Should -Be 0
        @($none.Findings).Count | Should -Be 1
        @($data.Graph.Entities).Count | Should -Be 5
        @($data.Inventory.EnterpriseCAs).Count | Should -Be 1
    }
    It 'lists in History the runs that lie beside the results file on show' {
        Get-MspkiGuiSnapshotHistoryRoot -ResultsFile 'C:\Data\out\runs\20260101-090000\results.json' | Should -Be 'C:\Data\out\runs'
        Get-MspkiGuiSnapshotHistoryRoot -ResultsFile '' | Should -Be ''
    }
}

Describe 'GUI-7 Priority 2 (rubric A10): nothing is cut without a way to read it' {
    BeforeAll { $script:Xaml = [System.IO.File]::ReadAllText((Join-Path $script:RepoRoot 'src\Gui\MainWindow.xaml')) }
    It 'folds "What was found" only where "Show more" is offered (a shorter message in a narrow pane is shown whole)' {
        $m = [regex]::Match($script:Xaml, '(?s)<TextBox Text="\{Binding Message, Mode=OneWay\}".*?</TextBox>')
        $m.Success | Should -BeTrue
        $m.Value | Should -Match '(?s)<MultiDataTrigger>.*Binding MessageIsLong\}" Value="True".*ElementName=ChkMoreMsg\}" Value="False".*<Setter Property="MaxHeight" Value="58"/>.*</MultiDataTrigger>'
        # No unconditional fold: the only MaxHeight is the one inside the trigger.
        ([regex]::Matches($m.Value, 'MaxHeight')).Count | Should -Be 1
    }
    It 'wraps the counts of a History row instead of ending them in an ellipsis' {
        $m = [regex]::Match($script:Xaml, '<TextBlock Text="\{Binding Counts\}"[^>]*>')
        $m.Success | Should -BeTrue
        $m.Value | Should -Match 'TextWrapping="Wrap"'
        $m.Value | Should -Not -Match 'TextTrimming'
    }
}