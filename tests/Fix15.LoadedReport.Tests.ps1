# FIX-15 (owner decision D61; CHECK-3A C3-03): a results file that is edited or partly unreadable still gets a read-only report of
# everything readable, with one plain line naming what could not be read. Never a crash or a blank report. CHECK-3A's probe: a forged
# finding whose Diagnosis has no Causes stopped Export-MspkiHtml ("Cannot index into a null array"). Red on the old behaviour, then green.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:Build = {
        param([string]$Case)
        InModuleScope MspkiHealthCheck -Parameters @{ C = $Case } {
            param($C)
            [void](Initialize-MspkiRun)
            $ri = [pscustomobject]@{ Tool = 'MSPKI Health Check'; ToolVersion = '0.1.0'; StartedUtc = '2026-12-09T00:00:00Z'; Completed = $true; Methods = @(); StageTimings = @(); Limits = @() }
            $ok = New-MspkiFinding -Category 'CDP' -Status 'Warning' -StatusCode 'STALE_DATA' -Target 'pki.example.test' -Sources 'x' -Message 'A readable finding about pki.example.test.'
            $two = New-MspkiFinding -Category 'CDP' -Status 'Warning' -StatusCode 'STALE_DATA' -Target 'pki.example.test' -Sources 'x' -Message 'A second finding.'
            $inv = $null; $fs = @($ok, $two)
            switch ($C) {
                'bare-diagnosis' { $two | Add-Member -NotePropertyName Diagnosis -NotePropertyValue ([pscustomobject]@{ Topic = 'CRL_EXPIRING'; Title = 'A title kept'; Summary = 'S' }) -Force }
                'not-findings' { $fs = @($ok, 'garbage', 42, $two) }
                'status-array' { $two.Status = @('Warning', 'Fail') }
                'no-runinfo' { $ri = $null }
                'diagnosis-text' { $two | Add-Member -NotePropertyName Diagnosis -NotePropertyValue 'not a diagnosis' -Force }
            }
            $err = ''; $html = ''
            try { $html = Get-MspkiReportHtml -RunInfo $ri -Inventory $inv -Findings $fs -SavedReport } catch { $err = $_.Exception.Message }
            [pscustomobject]@{ Html = $html; Error = $err; Ok = $ok.Id; Two = $two.Id }
        }
    }
    $script:ReadOnlyLine = 'This report was rebuilt from a results file, so it shows no fix script'
}

Describe 'D61 / C3-03: a damaged results file still gets a read-only report' {
    It 'a Diagnosis without Causes (the CHECK-3A probe): no crash, both findings shown, the diagnosis title kept' {
        $r = & $script:Build 'bare-diagnosis'
        $r.Error | Should -BeNullOrEmpty
        $r.Html | Should -Match ([regex]::Escape($script:ReadOnlyLine))
        $r.Html | Should -Match 'A readable finding about pki\.example\.test'
        $r.Html | Should -Match 'A second finding'
        $r.Html | Should -Match 'A title kept'
    }
    It 'entries that are not findings: the readable findings are shown, and one plain line names what was left out' {
        $r = & $script:Build 'not-findings'
        $r.Error | Should -BeNullOrEmpty
        $r.Html | Should -Match 'A readable finding about pki\.example\.test'
        $r.Html | Should -Match 'A second finding'
        ([regex]::Matches($r.Html, 'Not everything in this results file could be read')).Count | Should -Be 1
        $r.Html | Should -Match '2 entries in the findings list that are not findings'
    }
    It 'a status that is not one value: the finding is shown and named in the line' {
        $r = & $script:Build 'status-array'
        $r.Error | Should -BeNullOrEmpty
        $r.Html | Should -Match 'A second finding'
        $r.Html | Should -Match ('Not everything in this results file could be read.*{0} \(its status\)' -f [regex]::Escape($r.Two))
    }
    It 'no run details: the report is still built and says the run details could not be read' {
        $r = & $script:Build 'no-runinfo'
        $r.Error | Should -BeNullOrEmpty
        $r.Html | Should -Match 'A readable finding about pki\.example\.test'
        $r.Html | Should -Match 'Not everything in this results file could be read.*the run details'
    }
    It 'a diagnosis that is not an object: the finding is shown without it and named in the line' {
        $r = & $script:Build 'diagnosis-text'
        $r.Error | Should -BeNullOrEmpty
        $r.Html | Should -Match 'A second finding'
        $r.Html | Should -Match ('{0} \(its probable causes\)' -f [regex]::Escape($r.Two))
    }
    It 'an intact file gets no such line' {
        $r = & $script:Build 'none'
        $r.Error | Should -BeNullOrEmpty
        $r.Html | Should -Not -Match 'Not everything in this results file could be read'
    }
    It 'the window''s route (Export-MspkiHtml -SavedReport) writes the file for a damaged input' {
        $dir = Join-Path $TestDrive 'ro'; New-Item -ItemType Directory -Path $dir | Out-Null
        $p = InModuleScope MspkiHealthCheck -Parameters @{ D = $dir } { param($D)
            $f = New-MspkiFinding -Category 'CDP' -Status 'Warning' -StatusCode 'STALE_DATA' -Target 'pki.example.test' -Sources 'x' -Message 'Written.'
            $f | Add-Member -NotePropertyName Diagnosis -NotePropertyValue ([pscustomobject]@{ Topic = 'CRL_EXPIRING'; Title = 'T' }) -Force
            $folder = New-MspkiOutputFolder -Root $D
            Export-MspkiHtml -Path (Join-Path $folder 'report.html') -RunInfo $null -Findings @($f, 'x') -SavedReport }
        Test-Path $p | Should -BeTrue
        [IO.File]::ReadAllText($p) | Should -Match 'Written\.'
    }
}
