# FIX-1 items 3.2 and 3.4 (AUDIT-5 A5-06, A5-12): report.html carries the coverage model and keeps refused, skipped and not applicable
# apart; "Not covered by this tool" names every reviewed pattern the tool does not evaluate. The lab shape (generic names): two CAs
# that refused the account; the report opened by "Open report" never said so and counted the refusals under "Skipped / N/A".

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    . (Join-Path $PSScriptRoot 'Batch2Fixture.ps1')
    $script:Html = {
        param($Findings, $Ri = (& $script:RunInfo), $Inv = (& $script:Inv))
        $Ri | Add-Member -NotePropertyName StartedUtc -NotePropertyValue '2026-11-29T22:51:00Z' -Force
        $Ri | Add-Member -NotePropertyName Tool -NotePropertyValue 'MSPKI Health Check' -Force
        $Ri | Add-Member -NotePropertyName ToolVersion -NotePropertyValue '0.1.0' -Force
        $Ri | Add-Member -NotePropertyName Forest -NotePropertyValue 'corp.example.test' -Force
        $full = @($Findings | ForEach-Object {
                $o = $_ | Select-Object *
                foreach ($n in 'Scope', 'Stage', 'Timestamp', 'DiscoveryStatus', 'DnsStatus', 'TcpStatus', 'HttpStatus', 'RedirectStatus', 'TlsStatus', 'ContentStatus', 'ChainStatus', 'Remediation') { if ($null -eq $o.PSObject.Properties[$n]) { $o | Add-Member -NotePropertyName $n -NotePropertyValue '' } }
                $o })
        InModuleScope MspkiHealthCheck -Parameters @{ F = $full; R = $Ri; I = $Inv } { param($F, $R, $I) Get-MspkiReportHtml -RunInfo $R -Inventory $I -Findings $F -ExitCode 6 }
    }
    $script:Text = { param([string]$Html) [System.Net.WebUtility]::HtmlDecode(($Html -replace '<[^>]+>', ' ')) -replace '\s+', ' ' }
}

Describe 'Item 3.2 (A5-06): report.html says what the run checked' {
    BeforeAll {
        $script:Lab = & $script:LabFindings
        $script:LabHtml = & $script:Html $script:Lab
        $script:LabText = & $script:Text $script:LabHtml
        $script:LabCov = & $script:Cov $script:Lab
    }

    It 'has a coverage section with the same numbers as the coverage model' {
        $script:LabHtml | Should -Match 'id="coverage"'
        $script:LabText | Should -Match ('{0} of {1} checks ran' -f [int]$script:LabCov.ChecksRan, [int]$script:LabCov.ChecksTotal)
    }

    It 'says that both CAs could not be read, and why, as the window and the summary do' {
        $script:LabText | Should -Match ([regex]::Escape([string]@($script:LabCov.Reasons)[0]))
        $script:LabText | Should -Match 'Example Root CA'
        $script:LabText | Should -Match 'the CA hosts turned down this account'
    }

    It 'lists every area with how many of its checks ran, and every check that did not fully run with its state in words' {
        foreach ($a in @($script:LabCov.Areas)) {
            $script:LabText | Should -Match ([regex]::Escape([string]$a.Name))
            foreach ($c in @($a.Checks | Where-Object { $_.State -in @('Partial', 'Refused', 'Failed', 'NotAttempted') })) { $script:LabText | Should -Match ([regex]::Escape([string]$c.What)) }
        }
        $script:LabText | Should -Match 'Refused'
    }

    It 'lists what this tool never checks' {
        $script:LabText | Should -Match 'Not covered by this tool'
        $script:LabText | Should -Match 'ESC6'
    }

    It 'says "every check ran" only when the coverage is full' {
        $fullText = & $script:Text (& $script:Html (& $script:FullFindings))
        $fullText | Should -Match 'Every check this tool makes ran'
        $script:LabText | Should -Not -Match 'Every check this tool makes ran'
    }

    It 'keeps refused, skipped and not applicable apart in the tiles (no "Skipped / N/A")' {
        $script:LabText | Should -Not -Match 'Skipped / N/A'
        $refused = @($script:Lab | Where-Object { $_.StatusCode -eq 'PERMISSION_DENIED' }).Count
        $skipped = @($script:Lab | Where-Object { $_.Status -eq 'Skipped' -and $_.StatusCode -ne 'PERMISSION_DENIED' }).Count
        $na = @($script:Lab | Where-Object { $_.Status -eq 'NotApplicable' }).Count
        $refused | Should -Be 2
        $script:LabHtml | Should -Match ('<b>{0}</b><span>Refused' -f $refused)
        $script:LabHtml | Should -Match ('<b>{0}</b><span>Skipped' -f $skipped)
        $script:LabHtml | Should -Match ('<b>{0}</b><span>Not applicable' -f $na)
        $script:LabHtml | Should -Match 'data-filter="Skipped" data-code="PERMISSION_DENIED"'
    }

    It 'names the three kinds apart for a service that could not be tested and a check skipped by design' {
        $f = @(& $script:FullFindings | Where-Object { $_.Category -ne 'IntuneConnector' }) + @(
            (& $script:F 'N9' 'CES' 'Skipped' 'NOT_TESTED' 'root-ca01.corp.example.test' 'Enrollment web services (CES and CEP) could not be tested on the CA host root-ca01.corp.example.test.' @('Constructed:CAHost'))
            (& $script:F 'IC2' 'IntuneConnector' 'Skipped' 'NOT_APPLICABLE' 'ndes01.corp.example.test' 'Whether the NDES host ndes01.corp.example.test runs the Intune Certificate Connector was not checked: by design.' @('Local:Win32_Service')))
        $text = & $script:Text (& $script:Html $f)
        $text | Should -Match 'could not be tested on root-ca01\.corp\.example\.test'
        $text | Should -Match 'Intune connector on another host'
    }
}

Describe 'Item 3.4 (A5-12): every reviewed pattern is checked, checked elsewhere, or listed as not covered' {
    It 'names ESC5, 6, 7, 10, 11, 12, 14, 15 and 16 under "Not covered by this tool"' {
        $cov = & $script:Cov (& $script:FullFindings)
        # FINISH-1 B2 (A6A-04) moved the CA-side settings (ESC6, 7, 11, 16) to the area that scores them, "CA hierarchy": for a result
        # written before the tool could read them, their "not covered" line is there. Every pattern must still be named in one of the two.
        $beyond = (@(@((& $script:AreaOf $cov 'Security').Beyond) + @((& $script:AreaOf $cov 'Hierarchy').Beyond) | ForEach-Object { [string]$_.Short + ' ' + [string]$_.Text }) -join ' ')
        foreach ($n in 5, 6, 7, 10, 11, 12, 14, 15, 16) { $beyond | Should -Match ('ESC{0}\b' -f $n) }
    }

    It 'names the patterns it does evaluate (ESC1, 2, 3, 4, 9, 13) in the template check, and ESC8 in the Web Enrollment check' {
        $cov = & $script:Cov (& $script:FullFindings)
        $tpl = @((& $script:AreaOf $cov 'Security').Checks | Where-Object { $_.Id -eq 'security.templates' })[0]
        foreach ($n in 1, 2, 3, 4, 9, 13) { $tpl.What | Should -Match ('ESC{0}\b' -f $n) }
        $web = @((& $script:AreaOf $cov 'Services').Checks | Where-Object { $_.Id -eq 'services.webenrollment' })[0]
        $web.What | Should -Match 'ESC8'
    }

    It 'does not let the longer list change what counts: the area and the run stay Full when every check ran' {
        $cov = & $script:Cov (& $script:FullFindings)
        (& $script:AreaOf $cov 'Security').State | Should -Be 'Full'
        $cov.State | Should -Be 'Full'
    }
}
