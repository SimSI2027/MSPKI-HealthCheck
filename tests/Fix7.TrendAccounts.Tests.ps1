# FIX-7 V1-05 (owner decision D27): the score over time (History strip) and the executive summary never mix accounts. They draw only the
# runs like the run on show (same account, same administrator-only checks read), say which account, mark "or lower" scores and count the
# runs left out. The History comparison names both accounts when they differ. Fails on the old behaviour.
# Example names only (example.test).

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    foreach ($f in @('GuiModel.ps1', 'GuiView.ps1', 'GuiEntity.ps1', 'GuiMap.ps1', 'GuiMission.ps1', 'GuiSummary.ps1', 'GuiPki.ps1', 'GuiLifecycle.ps1', 'GuiHistory.ps1')) { . (Join-Path $script:RepoRoot ('src\Gui\' + $f)) }
    $script:Run = {
        param([int]$Day, [string]$User, [int]$Score, [bool]$Std)
        [pscustomobject]@{ Path = ('C:\out\run{0:00}\results.json' -f $Day); Folder = ('run{0:00}' -f $Day); Error = ''; Started = [datetime]::new(2026, 11, $Day, 9, 0, 0, [DateTimeKind]::Utc)
            Forest = 'corp.example.test'; Domain = 'corp.example.test'; User = $User; Computer = 'dev01'; Completed = $true; SkipNetwork = $false; Score = $Score; Band = 'Healthy'; Tone = 'Good'
            Areas = @(); Total = 10; Fail = 0; Warn = 1; NotChecked = 0; HasGraph = $true; HasKeys = $true; ToolVersion = '0.1.0'
            OrLower = $Std; AdminText = $(if ($Std) { 'Not read: the CA-side settings of Example-Sub-CA2 (needs an administrator of the CA hosts).' } else { '' })
            AdminKey = $(if ($Std) { 'caside:Example-Sub-CA2' } else { '' }); ChecksRan = 20; ChecksTotal = 20 }
    }
    # Admin runs on days 1, 3, 5 (84, 85, 86); normal-user runs on days 2, 4, 6 (89, 90, 91). The run on show is the newest (a normal user's).
    $script:Runs = @(
        (& $script:Run 1 'CORP\pki-admin' 84 $false), (& $script:Run 2 'CORP\std-user' 89 $true), (& $script:Run 3 'CORP\pki-admin' 85 $false)
        (& $script:Run 4 'CORP\std-user' 90 $true), (& $script:Run 5 'CORP\pki-admin' 86 $false), (& $script:Run 6 'corp\STD-USER' 91 $true)
    )
}

Describe 'V1-05: the History strip draws only runs like the one on show' {
    It 'a normal user''s run on show: only the three normal-user runs are points, named, marked "or lower"; three left out' {
        $v = Get-MspkiGuiHistoryRow -Runs $script:Runs -Forest 'corp.example.test' -CurrentPath 'C:\out\run06\results.json'
        @($v.Trend).Count | Should -Be 3
        @($v.Trend | ForEach-Object { $_.Score }) -join ',' | Should -Be '89,90,91'
        $v.TrendWho | Should -Be 'corp\STD-USER'
        $v.TrendLeftOut | Should -Be 3
        $v.TrendOrLower | Should -BeTrue
        $v.TrendNote | Should -Match 'by corp\\STD-USER'
        $v.TrendNote | Should -Match 'or lower'
        $v.TrendNote | Should -Match '3 runs by another account or that read other checks left out'
    }
    It 'an administrator''s run on show: only the administrator''s runs, no "or lower"' {
        $v = Get-MspkiGuiHistoryRow -Runs $script:Runs -Forest 'corp.example.test' -CurrentPath 'C:\out\run05\results.json'
        @($v.Trend | ForEach-Object { $_.Score }) -join ',' | Should -Be '84,85,86'
        $v.TrendOrLower | Should -BeFalse
        $v.TrendNote | Should -Match '^3 runs by CORP\\pki-admin'
    }
    It 'the same account that read other administrator-only checks is not on the same line' {
        $runs = @($script:Runs) + @((& $script:Run 7 'CORP\std-user' 80 $true))
        $runs[6].AdminKey = 'caside:Example-Sub-CA2|cadb:Example-Sub-CA2'
        $v = Get-MspkiGuiHistoryRow -Runs $runs -Forest 'corp.example.test' -CurrentPath 'C:\out\run06\results.json'
        @($v.Trend | ForEach-Object { $_.Score }) -join ',' | Should -Be '89,90,91'
        $v.TrendLeftOut | Should -Be 4
    }
}

Describe 'V1-05: the executive summary says the same' {
    BeforeAll {
        $script:Score = [pscustomobject]@{ HasScore = $true; Overall = 91; Band = 'Healthy'; Tone = 'Good'; Areas = @(); Penalties = @(); Partial = $false; Reasons = @() }
    }
    It 'from the window''s trend: one line of the normal user''s runs, named, "or lower", the left-out runs counted' {
        $v = Get-MspkiGuiHistoryRow -Runs $script:Runs -Forest 'corp.example.test' -CurrentPath 'C:\out\run06\results.json'
        $html = ConvertTo-MspkiGuiExecutiveSummaryHtml -Score $script:Score -Forest 'corp.example.test' -Trend @($v.Trend) -TrendLeftOut ([int]$v.TrendLeftOut)
        $html | Should -Match 'Score over the last 3 runs, from 89 to 91'
        $html | Should -Match 'by corp\\STD-USER'
        $html | Should -Match ([string][char]0x2264 + '89')
        $html | Should -Match 'or lower'
        $html | Should -Match '3 runs by another account or that read other checks are left out'
    }
    It 'a mixed trend handed in from elsewhere is never drawn as one line' {
        $mixed = @(
            [pscustomobject]@{ Score = 84; Who = 'CORP\pki-admin'; OrLower = $false }, [pscustomobject]@{ Score = 89; Who = 'CORP\std-user'; OrLower = $true }
            [pscustomobject]@{ Score = 85; Who = 'CORP\pki-admin'; OrLower = $false }, [pscustomobject]@{ Score = 90; Who = 'CORP\std-user'; OrLower = $true }
        )
        $html = ConvertTo-MspkiGuiExecutiveSummaryHtml -Score $script:Score -Forest 'corp.example.test' -Trend $mixed
        $html | Should -Match 'Score over the last 2 runs, from 89 to 90'
        $html | Should -Not -Match 'from 84'
        $html | Should -Match '2 runs by another account'
    }
}

Describe 'V1-05: the History comparison says which account made each run' {
    It 'names both accounts when they differ, and not when they are the same' {
        $doc = { param([string]$p) [pscustomobject]@{ ResultsPath = $p; Findings = @(); Graph = $null } }
        $c = Compare-MspkiGuiRun -Old (& $doc 'a') -New (& $doc 'b') -OldSummary $script:Runs[4] -NewSummary $script:Runs[5]
        (@($c.Notes) -join ' ') | Should -Match 'older by CORP\\pki-admin, the newer by corp\\STD-USER'
        $c.Comparable | Should -BeFalse
        $c2 = Compare-MspkiGuiRun -Old (& $doc 'a') -New (& $doc 'b') -OldSummary $script:Runs[3] -NewSummary $script:Runs[5]
        (@($c2.Notes) -join ' ') | Should -Not -Match 'different accounts'
    }
}
