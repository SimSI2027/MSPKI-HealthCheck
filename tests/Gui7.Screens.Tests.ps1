# GUI-7 Priority 3: the screens the window was missing, the pure side (the models; no window): the watch-list, a results file opened
# from disk, "Confirmed through an address you listed", this computer's certificates, the CA certificate sheet, the thresholds and
# the rights table. The window side is tests\Gui7.ScreensWindow.Tests.ps1. Example names only.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    foreach ($f in 'GuiModel.ps1', 'GuiView.ps1', 'GuiEntity.ps1', 'GuiMission.ps1', 'GuiLifecycle.ps1', 'GuiPki.ps1', 'GuiLearn.ps1', 'GuiState.ps1', 'GuiCerts.ps1') { . (Join-Path $script:RepoRoot ('src\Gui\' + $f)) }
    . (Join-Path $script:RepoRoot 'tools\dev\demo-site\EstateSample.ps1')
    $script:Folder = Join-Path $TestDrive 'out\estate'
    [void][System.IO.Directory]::CreateDirectory($script:Folder)
    $doc = ConvertFrom-MspkiJson -Text ([System.IO.File]::ReadAllText((Join-Path $script:FixturePath 'demo-results-v2.json'), [System.Text.Encoding]::UTF8))
    $script:Doc = Add-MspkiEstateSample -Document $doc -World Example -Folder $script:Folder -IssuedRows 20 -Certificates
    $script:Inv = $script:Doc.Inventory
}

Describe 'Watch-list: what may stand on the list (the engine''s own reader decides)' {
    It 'takes a host, host:port, an IP address and an https:// address' {
        foreach ($a in 'portal.corp.example.test', 'portal.corp.example.test:8443', '192.0.2.10', 'https://portal.corp.example.test/app/page?x=1') {
            $r = Add-MspkiGuiWatchAddress -List @() -Address $a
            $r.Added | Should -BeTrue -Because $a
            @($r.List).Count | Should -Be 1
        }
    }
    It 'refuses an address with a user name or password, and never returns them' {
        $r = Add-MspkiGuiWatchAddress -List @() -Address 'https://operator:Secret-123@portal.corp.example.test/'
        $r.Added | Should -BeFalse
        $r.Reason | Should -Match 'user name or password'
        @($r.List).Count | Should -Be 0
        ($r | ConvertTo-Json -Depth 4) | Should -Not -Match 'Secret-123|operator'
    }
    It 'refuses an empty box, another scheme and nonsense, each with a plain reason' {
        (Add-MspkiGuiWatchAddress -List @() -Address '  ').Reason | Should -Match 'Type an address first'
        (Add-MspkiGuiWatchAddress -List @() -Address 'ftp://files.corp.example.test/').Reason | Should -Match 'Only TLS addresses are watched'
        (Add-MspkiGuiWatchAddress -List @() -Address 'not a host name').Reason | Should -Match 'Not added'
    }
    It 'keeps each host and port once, whatever the spelling' {
        $one = (Add-MspkiGuiWatchAddress -List @() -Address 'PORTAL.corp.example.test').List
        $r = Add-MspkiGuiWatchAddress -List $one -Address 'https://portal.corp.example.test/'
        $r.Added | Should -BeFalse
        $r.Reason | Should -Match 'already on your list'
        (Add-MspkiGuiWatchAddress -List $one -Address 'portal.corp.example.test:8443').Added | Should -BeTrue -Because 'another port is another address'
    }
    It 'removes by host and port, and reads a saved list through the same check' {
        $list = @('portal.corp.example.test', 'fw01.corp.example.test:8443')
        @(Remove-MspkiGuiWatchAddress -List $list -Key 'fw01.corp.example.test:8443') | Should -Be @('portal.corp.example.test')
        @(ConvertTo-MspkiGuiWatchList -Value @('portal.corp.example.test', 'https://u:p@x.corp.example.test/', 'portal.corp.example.test', 'ftp://x.corp.example.test', $null)) | Should -Be @('portal.corp.example.test')
    }
    It 'never holds more than the maximum' {
        $list = @(1..50 | ForEach-Object { 'host{0}.corp.example.test' -f $_ })
        $r = Add-MspkiGuiWatchAddress -List $list -Address 'one-more.corp.example.test'
        $r.Added | Should -BeFalse
        $r.Reason | Should -Match '50 addresses at most'
    }
    It 'saves the list with the window settings and reads it back' {
        $root = Join-Path $TestDrive 'out\settings'
        [void][System.IO.Directory]::CreateDirectory($root)
        $s = Read-MspkiGuiSettings -OutputRoot $root
        @($s.WatchAddresses).Count | Should -Be 0
        $s.WatchAddresses = [string[]]@('portal.corp.example.test', '192.0.2.10:8443')
        Save-MspkiGuiSettings -Settings $s -AllowedRoot $root | Should -BeTrue
        @((Read-MspkiGuiSettings -OutputRoot $root).WatchAddresses) | Should -Be @('portal.corp.example.test', '192.0.2.10:8443')
    }
}

Describe 'Watch-list: the rows and the details of an address' {
    BeforeAll {
        $script:View = Get-MspkiGuiWatchView -Saved @('intranet.corp.example.test', 'new.corp.example.test') -Inventory $script:Inv
    }
    It 'lists the user''s own addresses first, then what the results on show hold' {
        @($script:View.Rows).Count | Should -Be 5
        $script:View.Rows[0].Address | Should -Be 'intranet.corp.example.test'
        $script:View.Rows[0].Saved | Should -BeTrue
        $script:View.Rows[0].Checked | Should -Be 'Run'
        $script:View.Rows[1].StatusPill.Text | Should -Be 'Not checked yet'
        @($script:View.Rows | Where-Object { -not $_.Saved }).Count | Should -Be 3
        $script:View.Summary | Should -Match '5 addresses'
        $script:View.Summary | Should -Match '2 on your list'
        $script:View.Summary | Should -Match '3 need attention'
    }
    It 'says in one line what the certificate is, when it ends, and whether this computer trusts it and the name matches' {
        $ok = $script:View.Rows | Where-Object { $_.Address -like 'https://portal.*' }
        $ok.Line | Should -Match 'portal\.corp\.example\.test'
        $ok.Line | Should -Match 'valid until \d+ \w{3} \d{4} \(212 days left\)'
        $ok.Line | Should -Match 'trusted on this computer'
        $ok.Line | Should -Match 'name matches'
        $bad = $script:View.Rows | Where-Object { $_.Address -like 'fw01.*' }
        $bad.Line | Should -Match 'not trusted on this computer'
        $bad.Line | Should -Match 'name does not match'
        ($script:View.Rows | Where-Object { $_.Address -eq '192.0.2.10' }).StatusPill.Text | Should -Be 'Could not read'
    }
    It 'offers "Check again" and "Remove" only for an address on the user''s own list' {
        $mine = $script:View.Rows[0]; $theirs = $script:View.Rows | Where-Object { -not $_.Saved } | Select-Object -First 1
        $mine.CanCheck | Should -BeTrue; $mine.CanRemove | Should -BeTrue; $mine.CanAdd | Should -BeFalse
        $theirs.CanCheck | Should -BeFalse; $theirs.CanRemove | Should -BeFalse; $theirs.CanAdd | Should -BeTrue
    }
    It 'shows subject, alternative names, issuer chain, expiry against the thresholds, trust and name match in the pane' {
        $row = $script:View.Rows | Where-Object { $_.Address -like 'https://portal.*' }
        $p = Get-MspkiGuiWatchPane -Row $row
        $p.Kind | Should -Be 'Pki'; $p.Sub | Should -Be 'Watch'
        $titles = @($p.Sections | ForEach-Object { $_.Title })
        $titles | Should -Contain 'The certificate this address presents'
        $titles | Should -Contain 'Issuer chain and expiry against the thresholds'
        $titles | Should -Contain 'Checked from this computer'
        $cert = @($p.Sections[0].Facts | ForEach-Object { $_.Name })
        foreach ($n in 'Issued to', 'Subject', 'Alternative names (DNS)', 'Issued by', 'Valid from', 'Valid until', 'Serial number', 'Thumbprint (SHA-1)') { $cert | Should -Contain $n }
        ($p.Sections[0].Facts | Where-Object { $_.Name -eq 'Alternative names (DNS)' }).Value | Should -Be 'portal.corp.example.test, www.corp.example.test'
        $chain = $p.Sections[1].Facts
        @($chain).Count | Should -Be 3
        $chain[0].Name | Should -Be 'Server'; $chain[0].Value | Should -Match 'outside the warning threshold of 30 days'
        $chain[1].Name | Should -Be 'Issuing CA'; $chain[1].Value | Should -Match 'Example-Sub-CA2.*outside the warning threshold of 180 days'
        $chain[2].Name | Should -Be 'Root CA'; $chain[2].Value | Should -Match 'outside the warning threshold of 730 days'
        $here = $p.Sections[2].Facts
        ($here | Where-Object { $_.Name -eq 'Trusted here' }).Value | Should -Match '^Yes'
        ($here | Where-Object { $_.Name -eq 'Name matches' }).Value | Should -Match '^Yes: portal\.corp\.example\.test is in the certificate \(DNS name\)'
        $p.CopyText | Should -Match '^https://portal\.corp\.example\.test/'
    }
    It 'grades the chain against the thresholds of this window, not only the defaults' {
        $row = $script:View.Rows | Where-Object { $_.Address -like 'https://portal.*' }
        $p = Get-MspkiGuiWatchPane -Row $row -Thresholds @{ IssuingCaWarningDays = 2000; IssuingCaCriticalDays = 90 }
        $p.Sections[1].Facts[1].Value | Should -Match 'inside the warning threshold of 2000 days'
    }
    It 'lists every problem of a failing address and says why an unread one has no certificate' {
        $p = Get-MspkiGuiWatchPane -Row ($script:View.Rows | Where-Object { $_.Address -like 'fw01.*' })
        ($p.Sections | Where-Object { $_.Title -like 'What needs attention*' }).Title | Should -Be 'What needs attention (2)'
        ($p.Sections | Where-Object { $_.Title -eq 'Checked from this computer' }).Facts[0].Value | Should -Match '^No: UntrustedRoot'
        $u = Get-MspkiGuiWatchPane -Row ($script:View.Rows | Where-Object { $_.Address -eq '192.0.2.10' })
        ($u.Sections | Where-Object { $_.Title -eq 'Why there is no certificate to show' }).Text | Should -Match 'no TCP connection to port 443'
    }
    It 'marks a result of "Check again" as newer than the run and leaves the run''s findings alone' {
        $fresh = @{ 'intranet.corp.example.test:443' = [pscustomobject]@{ Row = (@($script:Inv.WatchList.Rows)[0]); At = '14:05' } }
        $v = Get-MspkiGuiWatchView -Saved @('intranet.corp.example.test') -Inventory $script:Inv -Fresh $fresh
        $v.Rows[0].Checked | Should -Be 'Now'
        $v.Rows[0].When | Should -Be 'Checked again at 14:05'
        (Get-MspkiGuiWatchPane -Row $v.Rows[0]).Note | Should -Match 'findings and the score of the run on show are not changed'
    }
    It 'has a plain empty state before any address is listed' {
        $v = Get-MspkiGuiWatchView -Saved @() -Inventory $null
        $v.HasRows | Should -BeFalse
        $v.EmptyTitle | Should -Be 'No address on your watch-list yet'
        $v.EmptyText | Should -Match 'no sign-in is ever sent'
    }
}

Describe 'A results file opened from disk (D27, D28): the read-only bar' {
    It 'says what is on show, and in one plain line why fix scripts are off, with "Run the check now"' {
        $b = Get-MspkiGuiReadOnlyBar -When '17 Nov 2026, 08:00 UTC'
        $b.Title | Should -Be 'Read-only report.'
        $b.When | Should -Be 'An earlier run from 17 Nov 2026, 08:00 UTC, opened from a file.'
        $b.Name | Should -Be ($b.Title + ' ' + $b.When + ' ' + $b.Text)
        $b.Text | Should -Be 'Fix scripts are off, because they are offered only for a check run in this window on this computer.'
        $b.Button | Should -Be 'Run the check now'
        ([regex]::Matches($b.Text, '\.')).Count | Should -Be 1 -Because 'one plain line'
    }
}

Describe '"Confirmed through an address you listed" (D34), for a beginner' {
    It 'explains a confirmation: whose address, the three things the run proved, and that it added nothing' {
        $f = [pscustomobject]@{ Message = 'NDES on ndes01.corp.example.test answers. Confirmed through an address you listed (http://ndes01.corp.example.test/scep).' }
        $n = Get-MspkiGuiListedAddressNote -Finding $f
        $n.Confirmed | Should -BeTrue
        $n.Title | Should -Be 'Confirmed through an address you listed'
        $n.Address | Should -Be 'http://ndes01.corp.example.test/scep'
        $n.Lead | Should -Match 'one you put on your watch-list'
        @($n.Steps).Count | Should -Be 3
        @($n.Steps | Where-Object { $_.Tone -eq 'Good' }).Count | Should -Be 3
        $n.Foot | Should -Match 'never adds a server to the run'
        $n.Foot | Should -Match 'no sign-in was sent'
    }
    It 'explains a listed address that did not confirm the host: the step that failed, and what was not reached' {
        $f = [pscustomobject]@{ Message = 'Probable NDES host. An address you listed (http://ndes01.corp.example.test/scep) did not confirm this host as the NDES server it names: step (b) failed: GetCACaps at the listed address answered HTTP 404, not a SCEP capability list. The host stays probable.' }
        $n = Get-MspkiGuiListedAddressNote -Finding $f
        $n.Confirmed | Should -BeFalse
        $n.Title | Should -Be 'An address you listed did not confirm this server'
        @($n.Steps | ForEach-Object { $_.Tone }) | Should -Be @('Good', 'Warn', 'Neutral')
        $n.Steps[1].Text | Should -Be 'Not proved: GetCACaps at the listed address answered HTTP 404, not a SCEP capability list.'
        $n.Steps[2].Text | Should -Match '^Not reached: '
        $n.Foot | Should -Match 'stays "probable"'
    }
    It 'adds nothing to any other finding' {
        Get-MspkiGuiListedAddressNote -Finding ([pscustomobject]@{ Message = 'The CRL is valid.' }) | Should -BeNullOrEmpty
        Get-MspkiGuiListedAddressNote -Finding $null | Should -BeNullOrEmpty
    }
    It 'is part of the finding''s details' {
        $f = New-MspkiFinding -Stage 'Probe' -Category 'NDES' -Role 'NDESEndpoint' -Target 'ndes01.corp.example.test' -Status 'Pass' -StatusCode 'OK' -Confidence 'Confirmed' -Sources @('AD:Templates', 'User:WatchAddress') -Scope 'Local' `
            -Message 'NDES on ndes01.corp.example.test answers. Confirmed through an address you listed (http://ndes01.corp.example.test/scep).'
        $d = Get-MspkiGuiFindingDetail -Finding $f
        $d.HasListed | Should -BeTrue
        $d.Listed.Address | Should -Be 'http://ndes01.corp.example.test/scep'
        (Get-MspkiGuiFindingDetail -Finding (New-MspkiFinding -Category 'CRL' -Role 'IssuingCA' -Target 'x' -Status 'Pass' -StatusCode 'OK' -Confidence 'Confirmed' -Sources 'AD:CDP' -Message 'Fine.')).HasListed | Should -BeFalse
    }
}

Describe 'This computer''s certificates' {
    It 'lists them the soonest to expire first, each with a status in words' {
        $v = Get-MspkiGuiLocalCertView -Inventory $script:Inv
        @($v.Rows).Count | Should -Be 4
        @($v.Rows | ForEach-Object { $_.StatusPill.Text }) | Should -Be @('Expired', 'Expires soon', 'Valid', 'Valid')
        $v.Rows[0].Title | Should -Be 'ws01-old.corp.example.test'
        $v.Rows[1].Line | Should -Match 'issued by Example-Sub-CA2'
        $v.Rows[1].Line | Should -Match 'template Example-UserAuth'
        $v.Rows[1].Line | Should -Match '9 days left, as of the run'
        $v.Summary | Should -Match '4 certificates from this forest''s PKI'
        $v.Summary | Should -Match '1 expired, 1 expiring within 30 days'
    }
    It 'shows who issued it, the template, the validity, the store and how it got there' {
        $v = Get-MspkiGuiLocalCertView -Inventory $script:Inv
        $p = Get-MspkiGuiLocalCertPane -Row $v.Rows[2]
        $p.Sub | Should -Be 'Local'
        $names = @($p.Sections | ForEach-Object { $_.Facts } | ForEach-Object { $_.Name })
        foreach ($n in 'Issued to', 'Issued by (CA)', 'Template', 'Valid from', 'Valid until', 'Thumbprint (SHA-1)', 'Stores', 'How it got here') { $names | Should -Contain $n }
        $p.Sections[1].More | Should -Match 'No private key is read or shown'
    }
    It 'says so when there is none, and when an older results file has no list' {
        $none = [pscustomobject]@{ LocalCertificates = [pscustomobject]@{ Rows = @(); Counts = [pscustomobject]@{ Certificates = 0; Expired = 0; Expiring30 = 0; FromDiscoveredCa = 0 } } }
        (Get-MspkiGuiLocalCertView -Inventory $none).EmptyTitle | Should -Be 'No certificate from this forest''s PKI on this computer'
        (Get-MspkiGuiLocalCertView -Inventory ([pscustomobject]@{ Other = 1 })).EmptyTitle | Should -Be 'This results file has no list of this computer''s certificates'
    }
}

Describe 'The CA certificate sheet' {
    It 'shows the certificate of a CA by its thumbprint: subject, issuer, validity, key identifiers and thumbprint' {
        $c = @($script:Inv.CACertificates | Where-Object { $_.CAName -eq 'Example-Sub-CA2' })[0]
        $s = Get-MspkiGuiCaCertSheet -Inventory $script:Inv -Thumbprint ([string]$c.Thumbprint)
        $s.Kind | Should -Be 'CaCert'
        $s.Title | Should -Be 'Example-Sub-CA2'
        $names = @($s.Sections[0].Facts | ForEach-Object { $_.Name })
        foreach ($n in 'Subject', 'Issuer', 'Valid from', 'Valid until', 'Thumbprint (SHA-1)') { $names | Should -Contain $n }
        $s.Intro | Should -Match 'a private key is never read'
        $s.HasPrimary | Should -BeFalse
        $s.CopyText | Should -Match 'CA certificate: Example-Sub-CA2'
    }
    It 'lists every certificate of a renewed CA, the newest first' {
        $inv = [pscustomobject]@{ CACertificates = @(
                [pscustomobject]@{ Thumbprint = 'AA01'; CAName = 'Example Issuing CA 01'; Lifecycle = 'Superseded'; Info = [pscustomobject]@{ Subject = 'CN=Example Issuing CA 01'; Issuer = 'CN=Example Root CA'; NotBefore = '2018-01-01T00:00:00Z'; NotAfter = '2023-01-01T00:00:00Z' } }
                [pscustomobject]@{ Thumbprint = 'AA02'; CAName = 'Example Issuing CA 01'; Lifecycle = 'Current'; Info = [pscustomobject]@{ Subject = 'CN=Example Issuing CA 01'; Issuer = 'CN=Example Root CA'; NotBefore = '2022-06-01T00:00:00Z'; NotAfter = '2032-06-01T00:00:00Z' } }
            ); CaCertificateFiles = @([pscustomobject]@{ Thumbprint = 'AA02'; CAName = 'Example Issuing CA 01'; File = 'ca-certificate-Example-Issuing-CA-01-AA02.cer' }) }
        $s = Get-MspkiGuiCaCertSheet -Inventory $inv -Thumbprint 'AA01' -OutputFolder 'C:\Data\out\run1'
        @($s.Sections).Count | Should -Be 2
        $s.Sections[0].Title | Should -Be 'Certificate 1 of 2 (current)'
        ($s.Sections[0].Facts | Where-Object { $_.Name -eq 'Saved as' }).Value | Should -Be 'C:\Data\out\run1\ca-certificate-Example-Issuing-CA-01-AA02.cer'
        $s.Intro | Should -Match 'This CA has 2 certificates'
    }
    It 'returns nothing for a certificate the run does not hold' {
        Get-MspkiGuiCaCertSheet -Inventory $script:Inv -Thumbprint 'NO-SUCH' | Should -BeNullOrEmpty
    }
    It 'offers the sheet from the CA''s pane only when the run holds its certificate' {
        $view = Get-MspkiGuiPkiHierarchyView -Inventory $script:Inv -Findings @($script:Doc.Findings) -RunInfo $script:Doc.RunInfo
        $row = @($view.Rows | Where-Object { $_.Node.Thumbprint })[0]
        $pane = Get-MspkiGuiPkiCaPane -Row $row -Inventory $script:Inv
        $pane.HasCert | Should -BeTrue
        $pane.CertTag | Should -Be ('pkicert:' + [string]$row.Node.Thumbprint)
        $none = @($view.Rows | Where-Object { -not $_.Node.Thumbprint })[0]
        if ($null -ne $none) { (Get-MspkiGuiPkiCaPane -Row $none -Inventory $script:Inv).HasCert | Should -BeFalse }
    }
}

Describe 'Threshold options' {
    It 'offers the nine values a run takes, with their defaults, units and help' {
        $s = Get-MspkiGuiThresholdSheet
        @($s.Fields).Count | Should -Be 9
        @($s.Fields | ForEach-Object { $_.Key }) | Should -Be @('IssuingCaWarningDays', 'IssuingCaCriticalDays', 'RootCaWarningDays', 'RootCaCriticalDays', 'IssuingCrlWarningPercent', 'IssuingCrlCriticalPercent', 'RootCrlWarningPercent', 'RootCrlCriticalPercent', 'CrlPublicationGraceMinutes')
        @($s.Fields | ForEach-Object { $_.Text }) | Should -Be @('180', '90', '730', '365', '75', '95', '75', '95', '60')
        $s.PrimaryText | Should -Be 'Use these values'
        $s.Intro | Should -Match 'never saved'
        @($s.Fields | Where-Object { -not $_.Help -or -not $_.AutomationName }).Count | Should -Be 0
    }
    It 'has the engine''s own defaults' {
        $d = Get-MspkiThreshold
        foreach ($f in (Get-MspkiGuiThresholdSheet).Fields) { [int]$f.Text | Should -Be ([int]$d[$f.Key]) -Because $f.Key }
    }
    It 'takes whole numbers inside their range, and a critical value on the right side of its warning value' {
        $ok = Test-MspkiGuiThresholdInput -Text @{ IssuingCaWarningDays = ' 200 '; IssuingCaCriticalDays = '100' }
        $ok.Ok | Should -BeTrue
        $ok.Values.IssuingCaWarningDays | Should -Be 200
        $ok.Values.RootCaWarningDays | Should -Be 730
        @($ok.Changed) | Should -Be @('IssuingCaWarningDays', 'IssuingCaCriticalDays')
        $bad = Test-MspkiGuiThresholdInput -Text @{ IssuingCaWarningDays = '100'; IssuingCaCriticalDays = '200'; RootCrlWarningPercent = 'x'; RootCaWarningDays = '0'; IssuingCrlWarningPercent = '96' }
        $bad.Ok | Should -BeFalse
        $bad.Values.Count | Should -Be 0
        $bad.Errors.IssuingCaCriticalDays | Should -Match 'lower than the warning value \(100\)'
        $bad.Errors.RootCrlWarningPercent | Should -Match 'whole number from 1 to 100'
        $bad.Errors.RootCaWarningDays | Should -Match 'from 1 to 7300'
        $bad.Errors.IssuingCrlCriticalPercent | Should -Match 'higher than the warning value \(96\)'
    }
    It 'marks a refused value on the sheet and keeps what was typed' {
        $s = Get-MspkiGuiThresholdSheet -Typed @{ IssuingCaWarningDays = 'abc' } -Errors @{ IssuingCaWarningDays = 'Type a whole number from 1 to 3650.' }
        $f = $s.Fields | Where-Object { $_.Key -eq 'IssuingCaWarningDays' }
        $f.Text | Should -Be 'abc'; $f.HasError | Should -BeTrue
    }
    It 'shows the values of the run on show to read, not to change' {
        $s = Get-MspkiGuiThresholdSheet -ReadOnly -RunValues ([pscustomobject]@{ IssuingCaWarningDays = 200; RootCaWarningDays = 730 })
        $s.ReadOnly | Should -BeTrue; $s.HasPrimary | Should -BeFalse
        ($s.Fields | Where-Object { $_.Key -eq 'IssuingCaWarningDays' }).Text | Should -Be '200'
        ($s.Fields | Where-Object { $_.Key -eq 'RootCrlWarningPercent' }).Text | Should -Be 'Not recorded'
        @($s.Fields | Where-Object { $_.IsEdit }).Count | Should -Be 0
    }
    It 'says in the run options what this window changed' {
        Get-MspkiGuiThresholdSummary -Values @{} | Should -Match '^Defaults'
        Get-MspkiGuiThresholdSummary -Values @{ IssuingCaWarningDays = 200; RootCaWarningDays = 730 } | Should -Be '1 changed for this window: issuing CA certificate: warn 200.'
    }
}

Describe 'Which right unlocks which check' {
    BeforeAll {
        $script:Rights = Get-MspkiRightsTable -Findings @($script:Doc.Findings) -RunInfo $script:Doc.RunInfo -Inventory $script:Inv
        $script:Sheet = Get-MspkiGuiRightsSheet -Rows $script:Rights -HasRun $true
    }
    It 'has one row per check of the checks'' own required-rights data' {
        $data = Import-PowerShellDataFile -LiteralPath (Join-Path $script:RepoRoot 'src\Knowledge\Rights.psd1')
        @($script:Sheet.Rights).Count | Should -Be @($data.Checks).Count
        @($script:Sheet.Rights | Where-Object { -not $_.What -or -not $_.Right -or -not $_.Who }).Count | Should -Be 0
    }
    It 'says who is expected to complete each check, and what happened in this run' {
        $admin = @($script:Sheet.Rights | Where-Object { $_.UserPill.Text -eq 'Administrator' })
        $admin.Count | Should -Be 4
        $admin[0].UserText | Should -Match 'never changes the exit code'
        @($script:Sheet.Rights | Where-Object { $_.HasRun }).Count | Should -Be @($script:Sheet.Rights).Count
        $script:Sheet.Intro | Should -Match '4 of the 21 checks need an administrator'
        $script:Sheet.Intro | Should -Match 'not a calculation of what your account may do'
    }
    It 'says the read states of the issued-certificate row in words' {
        $rows = @([pscustomobject]@{ Id = 'issued'; What = 'Issued-certificate inventory'; Right = 'x'; WhoByDefault = 'y'; NormalUser = 'No'; ThisRun = 'read, permissiondenied' })
        $s = Get-MspkiGuiRightsSheet -Rows $rows -HasRun $true
        $s.Rights[0].RunPill.Text | Should -Be 'Read; refused to this account'
        $s.Rights[0].RunPill.Tone | Should -Be 'Admin'
        (Get-MspkiGuiRightsSheet -Rows @([pscustomobject]@{ Id = 'issued'; What = 'w'; Right = 'x'; WhoByDefault = 'y'; NormalUser = 'No'; ThisRun = 'not asked for (opt-in)' }) -HasRun $true).Rights[0].RunPill.Text | Should -Be 'Not asked for (opt-in)'
    }
    It 'works before any run: the needs without the outcome' {
        $s = Get-MspkiGuiRightsSheet -Rows (Get-MspkiRightsTable) -HasRun $false
        @($s.Rights).Count | Should -Be 21
        @($s.Rights | Where-Object { $_.HasRun }).Count | Should -Be 0
        $s.Intro | Should -Match 'Run the health check to see what happened'
    }
    It 'copies as plain text' {
        $script:Sheet.CopyText | Should -Match 'Which right unlocks which check'
        $script:Sheet.CopyText | Should -Match 'Normal domain user: No'
    }
}

Describe 'The palette knows the new screens' {
    It 'offers the watch-list, this computer, the thresholds and the rights table' {
        . (Join-Path $script:RepoRoot 'src\Gui\GuiPalette.ps1')
        $a = @(Get-MspkiGuiPaletteCommand | ForEach-Object { $_.Action })
        foreach ($c in 'cmd:watchlist', 'cmd:localcerts', 'cmd:thresholds', 'cmd:runthresholds', 'cmd:rights') { $a | Should -Contain $c }
    }
}

Describe 'GUI-7 Priority 4: the read-only bar keeps to one line in a low window' {
    It 'leaves the date to the tooltip below 780 px of height and shows it from there on' {
        Test-MspkiGuiReadOnlyBarShort -ViewHeight 720 | Should -BeTrue
        Test-MspkiGuiReadOnlyBarShort -ViewHeight 700 | Should -BeTrue
        Test-MspkiGuiReadOnlyBarShort -ViewHeight 780 | Should -BeFalse
        Test-MspkiGuiReadOnlyBarShort -ViewHeight 864 | Should -BeFalse
    }
    It 'says nothing before the window is laid out' { Test-MspkiGuiReadOnlyBarShort -ViewHeight 0 | Should -BeFalse }
}
