# LAB-9, Part B: a CA was switched off in the lab with its CRL in every possible state (docs\LAB-9.md). With a CRL that ran out it did not start again,
# and every client that checks revocation refused its certificates at once. So the health check says by which date a root that is off must sign
# its next CRL, and the Timeline says it in one plain line under that CRL.
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    . (Join-Path $script:RepoRoot 'src\Gui\GuiModel.ps1')
    foreach ($f in 'GuiView.ps1', 'GuiEntity.ps1', 'GuiMission.ps1', 'GuiLifecycle.ps1') { . (Join-Path $script:RepoRoot ('src\Gui\' + $f)) }
    $script:cdp = 'http://pki.example.test/pki/Example-Root-CA.crl'
    $script:root = New-TestCertificate -Subject 'CN=Example-Root-CA' -DaysBefore 800 -DaysValid 3650
    $script:sub = New-TestCertificate -Subject 'CN=Example-Sub-CA' -Signer $script:root.Full -DaysValid 700 -WithAki -CdpUrls @($script:cdp)
    $script:ski = InModuleScope MspkiHealthCheck -Parameters @{ C = $script:root.Public } { param($C) Get-MspkiCertificateSubjectKeyId -Certificate $C }
    # The real way of a CRL: signed, read, put into the graph, judged by the hierarchy analysis, written to results and read back by the window.
    $script:Run = {
        param([int]$HoursBefore, [int]$HoursValid, [switch]$Online)
        $mk = { param($c, $n, $role, $self) [pscustomobject]@{ Thumbprint = $c.Thumbprint; CAName = $n; Role = $role; Lifecycle = 'Current'; InAIA = $true; InNTAuth = $true; Info = [pscustomobject]@{ KeyAlgorithm = 'RSA'; KeySize = 2048; SelfIssued = $self } } }
        $eca = @([pscustomobject]@{ Name = 'Example-Sub-CA'; CommonName = 'Example-Sub-CA'; DnsHostName = 'sub-ca01.example.test' })
        if ($Online) { $eca += [pscustomobject]@{ Name = 'Example-Root-CA'; CommonName = 'Example-Root-CA'; DnsHostName = 'root-ca01.example.test' } }
        $d = [pscustomobject]@{ Inventory = [pscustomobject]@{ CACertificates = @((& $mk $script:root.Public 'Example-Root-CA' 'EnterpriseRoot' $true), (& $mk $script:sub.Public 'Example-Sub-CA' 'EnterpriseSubordinate' $false)); EnterpriseCAs = $eca; Leads = @(); NdesHosts = @() }
            Certificates = @{ $script:root.Public.Thumbprint = $script:root.Public; $script:sub.Public.Thumbprint = $script:sub.Public } }
        Mock -ModuleName MspkiHealthCheck Get-MspkiLocalIssuedCertificate { @() }
        $r = InModuleScope MspkiHealthCheck -Parameters @{ D = $d; Bytes = (New-TestCrl -Issuer $script:root -AuthorityKeyIdHex $script:ski -HoursBefore $HoursBefore -HoursValid $HoursValid); Url = $script:cdp } { param($D, $Bytes, $Url)
            Reset-MspkiEntityGraph; Reset-MspkiProbeCache; Reset-MspkiLeadRegistry
            $lead = Add-MspkiLead -Url $Url -Kind 'CDP' -Source 'Test' -Trust 'Verified'
            Register-MspkiProbeResult -Lead $lead -Url $Url -Result ([pscustomobject]@{ Findings = (New-Object System.Collections.ArrayList); Certificate = $null; Validated = $false; Crl = (ConvertFrom-MspkiCrl -Bytes $Bytes); Url = $Url }) -KnownCertificates $D.Certificates -Tested:$true
            $f = @(Invoke-MspkiHierarchyAnalysis -Discovery $D -SkipNetwork | Where-Object { $_.Sources -contains 'Analysis:OfflineRoot' -or $_.Sources -contains 'Analysis:RootOutage' })
            [pscustomobject]@{ Findings = $f; Graph = (Get-MspkiEntityGraphExport) }
        }
        $r | ConvertTo-Json -Depth 12 | ConvertFrom-Json
    }
    $script:Rows = { param($R, $Range = $null)
        $index = New-MspkiGuiGraphIndex -Graph $R.Graph -Findings $R.Findings
        $m = Get-MspkiGuiLifecycleModel -Index $index -Now ([datetime]::UtcNow) -FindingNext (Get-MspkiGuiNextCrlMap -Findings $R.Findings)
        $list = Get-MspkiGuiTimelineItemList -Model $m -View Crls -Range $Range -Copies $true; foreach ($i in $list) { $i } }
    $script:Day = { param($d) ([datetime]$d).ToString('yyyy-MM-dd') }
}
Describe 'by which date a root must sign its next CRL' {
    It 'an offline root: the finding names the day, two weeks before the CRL runs out' {
        $f = @((& $script:Run 240 4400).Findings)[0]
        $end = [datetime]::UtcNow.AddHours(4160)
        $f.Status | Should -Be 'Pass'
        $f.Message | Should -Match ('Sign the next one by ' + (& $script:Day $end.AddDays(-14)))
        ($f.Evidence -join "`n") | Should -Match ('Sign the next CRL by: ' + (& $script:Day $end.AddDays(-14)))
        $f.Notes | Should -Match 'do not start'
    }
    It 'a CRL that lasts only days: the last quarter of its life, not a day in the past' {
        $f = @((& $script:Run 24 168).Findings)[0]
        ($f.Evidence -join "`n") | Should -Match ('Sign the next CRL by: ' + (& $script:Day ([datetime]::UtcNow.AddHours(144 - 42))))
    }
    It 'the lead time is not rounded to whole days: <Life> days of life give <Lead> hours, at any time of the day' -ForEach @(@{ Life = 1.5; Lead = 9 }, @{ Life = 7; Lead = 42 }, @{ Life = 7.5; Lead = 45 }, @{ Life = 180; Lead = 336 }) {
        $end = [datetime]::new(2026, 12, 27, 4, 0, 9, [System.DateTimeKind]::Utc)
        $by = InModuleScope MspkiHealthCheck -Parameters @{ E = $end; L = $Life } { param($E, $L) (Get-MspkiNextCrlEvidence -NextUpdate $E -LifeDays $L).By }
        ($end - $by).TotalHours | Should -Be $Lead
    }
    It 'an offline root whose CRL lasts <Valid> hours, with <Left> left, is <Want>: the last quarter of its life counts, not rounded to days' -ForEach @(@{ Valid = 36; Left = 6; Want = 'OBJECT_EXPIRING' }, @{ Valid = 168; Left = 46; Want = 'CONFIG_RISK' }) {
        $f = @((& $script:Run ($Valid - $Left) $Valid).Findings)[0]
        $f.Status | Should -Be 'Warning'; $f.StatusCode | Should -Be $Want
    }
    It 'a root that is switched on has the same day, for the case that it is switched off' {
        $f = @((& $script:Run 240 4400 -Online).Findings)[0]
        $f.Sources | Should -Contain 'Analysis:RootOutage'
        ($f.Evidence -join "`n") | Should -Match ('Sign the next CRL by: ' + (& $script:Day ([datetime]::UtcNow.AddHours(4160).AddDays(-14))))
    }
}
Describe 'the Timeline says it' {
    It 'under the CRL of an offline root: sign the next one by this day, and what happens after the last day' {
        $n = @(& $script:Rows (& $script:Run 240 4400) | Where-Object { $_.Kind -eq 'Note' -and $_.Title -eq 'Next CRL to sign' })
        $n.Count | Should -Be 1
        $end = [datetime]::UtcNow.AddHours(4160)
        $n[0].Outside | Should -Match ('^Sign the next CRL by ' + [regex]::Escape((Format-MspkiGuiTimelineDate -Date $end.AddDays(-14))))
        $n[0].Outside | Should -Match ('After ' + [regex]::Escape((Format-MspkiGuiTimelineDate -Date $end)) + ' the CAs under this root do not start')
        $n[0].Tone | Should -Be 'Good'
        $n[0].AutomationName | Should -Match 'Sign the next CRL by'
    }
    It 'a day that has passed says now, and a CRL that ran out says so' {
        $n = @(& $script:Rows (& $script:Run 160 168) | Where-Object Title -eq 'Next CRL to sign')[0]
        $n.Outside | Should -Match '^Sign the next CRL now'; $n.Tone | Should -Be 'Warn'
        $n = @(& $script:Rows (& $script:Run 200 180) | Where-Object Title -eq 'Next CRL to sign')[0]
        $n.Outside | Should -Match '^Sign a new CRL now.*do not start'; $n.Tone | Should -Be 'Bad'
    }
    It 'a root that is on: how long it can stay off' {
        $n = @(& $script:Rows (& $script:Run 240 4400 -Online) | Where-Object Title -eq 'If this root is off')[0]
        $n.Outside | Should -Match '^Start it by .* to sign its next CRL'
    }
    It 'a results file from before this has no such line, and nothing breaks' {
        $r = & $script:Run 240 4400; foreach ($f in $r.Findings) { $f.Evidence = @($f.Evidence | Where-Object { $_ -notmatch 'Sign the next' }) }
        @(& $script:Rows $r | Where-Object Kind -eq 'Note').Count | Should -Be 0
    }
    It 'the line of the run does not go through the words of such a row; every other row keeps it' {
        $rows = @(& $script:Rows (& $script:Run 240 4400) (Get-MspkiGuiTimelineRange -Now ([datetime]::UtcNow) -SpanDays 90)); $note = @($rows | Where-Object Kind -eq 'Note'); $note.Count | Should -BeGreaterThan 0
        $part = { param($v) if ($v -is [string]) { [double]($v.TrimEnd('*')) } else { [double]$v.Value } }
        foreach ($r in $note) { & $part $r.NowR | Should -Be 0 }
        foreach ($r in @($rows | Where-Object { $_.Kind -in 'Row', 'Copy' })) { & $part $r.NowR | Should -BeGreaterThan 0 }
    }
}