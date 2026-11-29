# Audit 4 verification gaps (docs/AUDIT-4-VERIFY.md): V-4 (no raw path under the user profile in snapshot mode) and V-5 (when Active
# Directory refused the read, every window text says so, with the reason). Pure helpers and source checks; example.test only.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    $script:Gui = Join-Path $script:RepoRoot 'src\Gui'
    foreach ($f in 'GuiModel.ps1', 'GuiView.ps1', 'GuiEntity.ps1', 'GuiMission.ps1', 'GuiState.ps1', 'GuiHistory.ps1') { . (Join-Path $script:Gui $f) }
    # Calls a window helper with -AdIssue only when it has that parameter, so the same test runs (and fails on the text) on older code.
    $script:With = { param($Cmd, [hashtable]$P, [string]$Issue) if ((Get-Command $Cmd).Parameters.ContainsKey('AdIssue')) { $P.AdIssue = $Issue }; & $Cmd @P }
    $script:Refused = [pscustomobject]@{ Inventory = [pscustomobject]@{ AdRead = $false; AdReadIssue = 'Refused' } }
    $script:Away = [pscustomobject]@{ Inventory = [pscustomobject]@{ AdRead = $false } }
}

Describe 'V-5: Active Directory refused the read' {
    It 'the headline, the score, the PKI services note and the map subtitle say it was refused, with the reason, never "connect to the domain network"' {
        $issue = Get-MspkiGuiAdReadIssue -Data $script:Refused
        $texts = @(
            (& $script:With 'Get-MspkiGuiHeadline' @{ AdRead = $false; Completed = $true } $issue)
            (& $script:With 'Get-MspkiGuiHeadline' @{ AdRead = $false; Completed = $true; AsOf = '20 Nov 2026, 09:29 UTC' } $issue)
            (& $script:With 'Get-MspkiGuiHealthScore' @{ Findings = @(); AdRead = $false } $issue).Reason
            @(& $script:With 'Get-MspkiGuiServiceSection' @{ Index = $null; Rows = @(); AdRead = $false } $issue | Where-Object { $_.StateWhy -match 'Active Directory' } | ForEach-Object { $_.StateWhy })[0]
        )
        if (Get-Command Get-MspkiGuiMapSubtitle -ErrorAction SilentlyContinue) { $texts += Get-MspkiGuiMapSubtitle -Data $script:Refused }
        foreach ($t in $texts) {
            $t | Should -Not -Match 'domain network' -Because 'the computer reached a domain controller, which refused the read'
            $t | Should -Match 'refused this account'
        }
        $texts[0] | Should -Match 'permission denied'
        $texts[0] | Should -Match 'directory owner'
    }

    It 'away from the office the same texts still ask to connect to the domain network' {
        $issue = Get-MspkiGuiAdReadIssue -Data $script:Away
        (& $script:With 'Get-MspkiGuiHeadline' @{ AdRead = $false; Completed = $true } $issue) | Should -Be 'Only this computer was checked: Active Directory could not be read. Connect to the domain network and run again to see the PKI.'
        Get-MspkiGuiMapSubtitle -Data $script:Away | Should -Match 'Connect to the domain network'
        (& $script:With 'Get-MspkiGuiHealthScore' @{ Findings = @(); AdRead = $false } $issue).Reason | Should -Match '^Active Directory could not be read'
    }

    It 'no window file writes "connect to the domain network" itself: the one shared reason does (source check)' {
        $hits = @(Get-ChildItem $script:Gui -Filter '*.ps1' | Where-Object { $_.Name -ne 'GuiModel.ps1' } | Select-String -Pattern 'Connect to the domain network' -SimpleMatch)
        @($hits | ForEach-Object { '{0}:{1}' -f $_.Filename, $_.LineNumber }) | Should -BeNullOrEmpty
    }
}

Describe 'V-4: no raw path under the user profile in snapshot mode' {
    BeforeEach { $script:MspkiGui = @{ SnapshotMode = $true } }
    AfterEach { $script:MspkiGui = $null }

    It 'the opened-run note and the History texts show a neutral path' {
        $prof = [Environment]::GetEnvironmentVariable('USERPROFILE')
        $user = Split-Path $prof -Leaf
        $res = Join-Path $prof 'Tools\MSPKI-HealthCheck\out\20261121-093015\results.json'
        $out = Join-Path $prof 'Tools\MSPKI-HealthCheck\out'
        $texts = @(
            (Get-MspkiGuiEarlierRunNote -When ([datetime]'2026-11-21T09:30:15Z') -ResultsPath $res)
            (Get-MspkiGuiHistoryEmptyText -RunCount 0 -Pending 0 -Unreadable 0 -OutputRoot $out)
            (Get-MspkiGuiHistoryEmptyText -RunCount 3 -Pending 0 -Unreadable 3 -OutputRoot $out)
        )
        foreach ($t in $texts) {
            $t | Should -Not -Match ([regex]::Escape('\' + $user + '\')) -Because 'a snapshot must not carry the user name'
            $t | Should -Match '%USERPROFILE%'
        }
        $script:MspkiGui = @{ SnapshotMode = $false }
        Get-MspkiGuiEarlierRunNote -When $null -ResultsPath $res | Should -Match ([regex]::Escape($res)) -Because 'a normal window shows the real path'
    }

    It 'every shown text that formats the output folder or a results path goes through Format-MspkiGuiShownPath (source check)' {
        $bad = New-Object System.Collections.ArrayList
        foreach ($f in Get-ChildItem $script:Gui -Filter '*.ps1') {
            $n = 0
            foreach ($line in [IO.File]::ReadAllLines($f.FullName)) {
                $n++
                if ($line -match '-AllowedRoot') { continue }
                if ($line -match "'[^']*\{\d\}[^']*'\s*-f\s" -and $line -match '\$g\.OutputRoot|\$data\.ResultsPath' -and $line -notmatch 'Format-MspkiGuiShownPath') { [void]$bad.Add(('{0}:{1}' -f $f.Name, $n)) }
            }
        }
        @($bad) | Should -BeNullOrEmpty
    }
}

Describe 'Test round 1: the version a tester reports (Ctrl+K, About)' {
    It 'a release stamp gives the version, commit and build date; a copy without it says it is a development copy' {
        . (Join-Path $script:Gui 'GuiPalette.ps1')
        $src = Join-Path $TestDrive 'src'; New-Item -ItemType Directory -Path $src | Out-Null
        $dev = Get-MspkiGuiBuildInfo -SrcRoot $src -ModuleVersion '0.1.0'
        $dev.Release | Should -BeFalse
        Get-MspkiGuiAboutText -Build $dev | Should -Match 'MSPKI Health Check 0\.1\.0, development copy'
        Set-Content -LiteralPath (Join-Path $src 'BuildInfo.psd1') -Value "@{ Version = '0.1.0-test1'; Commit = '0123456789abcdef0123456789abcdef01234567'; Built = '2026-11-29' }" -Encoding UTF8
        $rel = Get-MspkiGuiBuildInfo -SrcRoot $src -ModuleVersion '0.1.0'
        $rel.Release | Should -BeTrue
        $run = [pscustomobject]@{ StartedUtc = '2026-11-21T09:30:15Z'; ToolVersion = '0.1.0' }
        $t = Get-MspkiGuiAboutText -Build $rel -RunInfo $run -PsVersion '5.1.26100.1'
        $t | Should -Match '0\.1\.0-test1, commit 0123456789ab, built 2026-11-29'
        $t | Should -Match 'Run on show: 21 Nov 2026, 09:30 UTC'
        $t | Should -Match 'Windows PowerShell 5\.1'
        Set-Content -LiteralPath (Join-Path $src 'BuildInfo.psd1') -Value "@{ Version = 'x; Remove-Item'; Commit = 'not-hex' }" -Encoding UTF8
        (Get-MspkiGuiBuildInfo -SrcRoot $src -ModuleVersion '0.1.0').Version | Should -Be '0.1.0' -Because 'a stamp that is not a plain version is ignored'
        @(Get-MspkiGuiPaletteCommand | Where-Object { $_.Action -eq 'cmd:about' }).Count | Should -Be 1
        [IO.File]::ReadAllText((Join-Path $script:Gui 'GuiApp.ps1')) | Should -Match "'about' \{"
    }
}
