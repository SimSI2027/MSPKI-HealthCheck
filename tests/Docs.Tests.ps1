# The testers' guide and the README describe the window as it is (audit 4 M-4): every page with its shortcut, the newest features, and
# none of the old window's words. The pages and their order are read from the window itself (MainWindow.xaml).

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    $script:testing = [System.IO.File]::ReadAllText((Join-Path $script:RepoRoot 'docs\TESTING.md'))
    $script:readme = [System.IO.File]::ReadAllText((Join-Path $script:RepoRoot 'README.md'))
    $xaml = [System.IO.File]::ReadAllText((Join-Path $script:RepoRoot 'src\Gui\MainWindow.xaml'))
    $script:tabs = @{}
    foreach ($m in [regex]::Matches($xaml, '<TabItem x:Name="(Tab\w+)" Header="([^"]+)"')) { $script:tabs[$m.Groups[1].Value] = $m.Groups[2].Value }
    # GUI-1: one table (Get-MspkiGuiPageList) gives the pages in the order of the navigation pane with the shortcut of each place; the key
    # handler, the navigation tooltips and the palette read it. The navigation pane names its pages in the same order (Tag = the page).
    . (Join-Path $script:RepoRoot 'src\Gui\GuiPalette.ps1')
    $script:pageList = @(Get-MspkiGuiPageList)
    $script:navOrder = @([regex]::Matches($xaml, '<ListBoxItem (?:x:Name="\w+" )?Tag="(Tab\w+)"') | ForEach-Object { $_.Groups[1].Value })
}

Describe 'docs\TESTING.md and README.md match the window (audit 4 M-4)' {
    It 'the window has twelve pages; the navigation pane lists them in the order of the page table' {
        $script:tabs.Count | Should -Be 12
        $script:pageList.Count | Should -Be 12
        $script:navOrder | Should -Be @($script:pageList | ForEach-Object { $_.Tab })
        foreach ($p in $script:pageList) { $script:tabs[$p.Tab] | Should -Be $p.Title }
        @($script:pageList | ForEach-Object { $_.Shortcut }) | Should -Be @('Ctrl+1', 'Ctrl+2', 'Ctrl+3', 'Ctrl+4', 'Ctrl+5', 'Ctrl+6', 'Ctrl+7', 'Ctrl+8', 'Ctrl+9', 'Ctrl+Shift+Q', 'Ctrl+Shift+M', 'F1')
        # Ctrl+0 fits the map, so the two planning pages after the ninth place have a letter (MIG-GUI, owner decision): Q and M with Ctrl+Shift.
        ($script:pageList | Where-Object { $_.Tab -eq 'TabQuantum' }).Position | Should -Be 10
        ($script:pageList | Where-Object { $_.Tab -eq 'TabMigration' }).Position | Should -Be 11
        $script:pageList[-1].Tab | Should -Be 'TabLearn' -Because 'Learn stays the last page'
    }

    It '<Doc> names every page with its own shortcut' -TestCases @(@{ Doc = 'TESTING' }, @{ Doc = 'README' }) {
        $text = $(if ($Doc -eq 'TESTING') { $script:testing } else { $script:readme })
        foreach ($p in $script:pageList) {
            # Every page has a key of its own since the two planning pages got a letter (a page without one would say "none" and how to reach it).
            $key = $(if ($p.Shortcut) { [regex]::Escape($p.Shortcut) } else { 'none[^|]*Ctrl\+K[^|]*' })
            $row = '(?m)^\|\s*' + [regex]::Escape($p.Title) + '\s*\|\s*' + $key + '\s*\|'
            $text | Should -Match $row -Because ('the page "{0}" is {1} in the window' -f $p.Title, $p.Shortcut)
        }
    }

    It '<Doc> describes the Quantum Readiness page truthfully (FIX-3B, C3B-01)' -TestCases @(
        @{ Doc = 'README.md' }, @{ Doc = 'docs\TESTING.md' }, @{ Doc = 'docs\CHANGELOG.md' }, @{ Doc = 'docs\USER-GUIDE.md' }, @{ Doc = 'docs\HOWTO\quantum-readiness.md' }
    ) {
        # One line of words: a sentence may break over two lines of the file.
        $all = [System.IO.File]::ReadAllText((Join-Path $script:RepoRoot $Doc)) -replace '[ \t]*\r?\n[ \t>]*', ' '
        $all | Should -Not -Match '(?i)not have a\s+\**Quantum Readiness page|Quantum Readiness page\**\s+yet|coming in the next GUI session'
        $all | Should -Not -Match '(?i)ten pages|every page is one key away|each one key away'
        $all | Should -Match '\*{0,2}Quantum Readiness\*{0,2} page'
        $all | Should -Match '(?i)tenth page' -Because 'it is the tenth page in the navigation pane'
        $all | Should -Match 'Ctrl\+Shift\+Q' -Because 'that key opens it (it has no Ctrl+number key: Ctrl+0 fits the map)'
        $all | Should -Match '(?i)partial' -Because 'the page says when its evidence is partial'
        $all | Should -Match '(?i)exact right' -Because 'the page names the right that is missing'
        $all | Should -Match '(?i)never changes the (health |PKI )?score or the exit code'
        $all | Should -Match '(?i)no fix scripts'
    }

    It '<Doc> describes the "Plan a migration" page truthfully (MIG-GUI; closes C4-16)' -TestCases @(
        @{ Doc = 'README.md' }, @{ Doc = 'docs\TESTING.md' }, @{ Doc = 'docs\USER-GUIDE.md' }, @{ Doc = 'docs\CHANGELOG.md' }
    ) {
        $all = [System.IO.File]::ReadAllText((Join-Path $script:RepoRoot $Doc)) -replace '[ \t]*\r?\n[ \t>]*', ' '
        $all | Should -Match '\*{0,2}Plan a migration\*{0,2}' -Because 'the page is named as the window names it'
        $all | Should -Match 'Ctrl\+Shift\+M' -Because 'that key opens it'
        $all | Should -Match '(?i)plans and never acts' -Because 'the page says so on every step'
        $all | Should -Match '(?i)Migration view' -Because 'the plan is also a view of the Discovery map'
        $all | Should -Match '(?i)Now, During cutover and After' -Because 'the three states of that view'
        $all | Should -Match '(?i)one step at a time' -Because 'the runbook is copied step by step and never run'
        $all | Should -Match '(?i)offline root' -Because 'the file made on the root can be brought in'
        # The page is not described as something it is not: it runs nothing and it is no fix.
        $all | Should -Not -Match '(?i)the planner (runs|executes|performs|carries out) (the|a|each|every) (step|command|migration|move)'
        $all | Should -Not -Match '(?i)one-click (migration|move)|migrates (the|your) CA for you'
    }

    It '<Doc> says how the plan is made from the command line, and that it never changes the score or the exit code' -TestCases @(@{ Doc = 'README.md' }, @{ Doc = 'docs\USER-GUIDE.md' }) {
        $all = [System.IO.File]::ReadAllText((Join-Path $script:RepoRoot $Doc)) -replace '[ \t]*\r?\n[ \t>]*', ' '
        $entry = [System.IO.File]::ReadAllText((Join-Path $script:RepoRoot 'Invoke-MspkiHealthCheck.ps1'))
        # Every option the document names for the planner is an option of the entry script, and the main one is named.
        $all | Should -Match '-MigrationPlan\b'
        foreach ($m in [regex]::Matches($all, '-Migration[A-Za-z]+')) { $entry | Should -Match ('\[string\]\$' + [regex]::Escape($m.Value.Substring(1)) + '\b') -Because ('{0} names the option {1}' -f $Doc, $m.Value) }
        foreach ($file in 'migration-plan.md', 'migration-plan.html', 'migration-plan.json') { $all | Should -Match ([regex]::Escape($file)) }
        $all | Should -Match '(?i)(migration plan|planner|plan)[^.]{0,120}never change[s]? the (health |PKI )?score or the exit code|never change[s]? the (exit code or the score|score or the exit code)[^.]{0,200}(migration|plan)'
    }

    It 'every document that counts the pages counts twelve' {
        foreach ($d in 'README.md', 'docs\TESTING.md', 'docs\USER-GUIDE.md') { [System.IO.File]::ReadAllText((Join-Path $script:RepoRoot $d)) | Should -Match '(?i)\btwelve pages\b' -Because $d; [System.IO.File]::ReadAllText((Join-Path $script:RepoRoot $d)) | Should -Not -Match '(?i)\beleven pages\b' -Because $d }
    }

    It 'the changelog and the user guide give the number of scripts that follow the exit-code convention as the catalog has it' {
        $n = 0; $total = 0; $not = @()
        foreach ($f in Get-ChildItem -LiteralPath (Join-Path $script:RepoRoot 'src\Knowledge') -Filter 'FixScripts.*.psd1') {
            foreach ($e in @((Import-PowerShellDataFile -LiteralPath $f.FullName).Entries)) { $total++; if ([string]$e.Script -match '(?m)\bexit \$|exit\s+2') { $n++ } else { $not += [string]$e.Id } }
        }
        foreach ($d in 'docs\CHANGELOG.md', 'docs\USER-GUIDE.md') {
            $text = [System.IO.File]::ReadAllText((Join-Path $script:RepoRoot $d))
            $text | Should -Match ('\b{0} of the {1}\b' -f $n, $total) -Because $d
            foreach ($id in $not) { $text | Should -Match ('(?s)\b{0} of the {1}\b.{{0,600}}{2}' -f $n, $total, $id.Substring(3)) -Because ('{0} names {1} as one that does not' -f $d, $id) }
        }
    }
    It 'TESTING.md has a step for every feature a tester should try' {
        foreach ($w in @('Ctrl+K', 'tour', 'What to do about it', 'Discovery map', 'Timeline', 'What changed', 'Compare', 'Executive summary',
                'Explain', 'Learn', 'theme', 'high contrast', 'Keyboard only', 'Away from the office', 'Run as an administrator', 'F6')) {
            $script:testing | Should -Match ([regex]::Escape($w)) -Because "testers must be told how to try $w"
        }
    }

    It '<Doc> keeps none of the old window''s words' -TestCases @(@{ Doc = 'TESTING' }, @{ Doc = 'README' }) {
        $text = $(if ($Doc -eq 'TESTING') { $script:testing } else { $script:readme })
        foreach ($old in @('never run against a real AD CS', 'Summary tab', 'Run Log tab', 'Ctrl+1 to Ctrl+8', 'Discovery Map tab', 'ready for an audit')) {
            $text | Should -Not -Match ([regex]::Escape($old))
        }
    }

    It 'README describes Add-Type as it is: in-box assemblies only, nothing compiled' {
        $script:readme | Should -Not -Match 'no `Add-Type`,'
        $script:readme | Should -Match 'no `Add-Type` that compiles code'
    }
}

Describe 'DATA-MODEL and the demo site''s How page describe away from the office and the whole boundary (audit 4 L-8)' {
    It 'DATA-MODEL.md documents the local certificates, their chain links and why AD was not read' {
        $dm = [System.IO.File]::ReadAllText((Join-Path $script:RepoRoot 'docs\DATA-MODEL.md'))
        foreach ($w in @('CurrentUser\My', 'template extension', 'LocalStore:SignatureVerified', 'LocalStore:SignatureUnchecked', 'Inventory.AdRead', 'AdReadIssue')) {
            $dm | Should -Match ([regex]::Escape($w)) -Because "DATA-MODEL must say $w"
        }
        $dm | Should -Not -Match 'certificates issued by a discovered CA \(public part only\); more with D3'
    }

    It 'the How page names every kind of input the demo replaces (tools\dev\demo-site\Boundary.psd1)' {
        $b = Import-PowerShellDataFile -LiteralPath (Join-Path $script:RepoRoot 'tools\dev\demo-site\Boundary.psd1')
        $how = [regex]::Match([System.IO.File]::ReadAllText((Join-Path $script:RepoRoot 'site\assets\app.js')), "replaces only its input and output boundary \(([^)]+)\)").Groups[1].Value
        $how | Should -Not -BeNullOrEmpty
        $words = @{ 'Get-MspkiLdapObject' = 'directory reads'; 'Invoke-MspkiTimeLimitedScript' = 'CA calls'; 'Resolve-MspkiDnsName' = 'DNS'; 'Test-MspkiTcpPort' = 'TCP'
            'Test-MspkiTlsEndpoint' = 'TLS'; 'Invoke-MspkiHttpRequest' = 'HTTP'; 'Read-MspkiLocalStore' = 'certificate stores'; 'Get-MspkiLifecycleEvent' = 'event logs'
            'Get-MspkiEnrollmentPolicyState' = 'enrollment policy'; 'Get-MspkiLocalServiceInfo' = 'services'; 'ConvertTo-MspkiAccountName' = 'account lookups'; 'Get-MspkiUtcNow' = 'clock' }
        foreach ($k in $words.Keys) {
            if (@($b.Replaced) -contains $k) { $how | Should -Match ([regex]::Escape($words[$k])) -Because ('the demo replaces {0}' -f $k) }
        }
    }
}

Describe 'Repository and Pages hardening that lives in the repository (audit 4 L-9)' {
    It 'Dependabot keeps the pinned GitHub Actions current (weekly version updates)' {
        $p = Join-Path $script:RepoRoot '.github\dependabot.yml'
        Test-Path -LiteralPath $p | Should -BeTrue
        $y = [System.IO.File]::ReadAllText($p)
        $y | Should -Match '(?m)^version:\s*2\s*$'
        $y | Should -Match '(?m)^\s*-\s*package-ecosystem:\s*"?github-actions"?\s*$'
        $y | Should -Match '(?m)^\s*directory:\s*"?/"?\s*$'
        $y | Should -Match '(?m)^\s*interval:\s*"?weekly"?\s*$'
    }

    It 'DEMO-SITE.md records the GitHub Pages header limits and the settings only the owner can change' {
        $d = [System.IO.File]::ReadAllText((Join-Path $script:RepoRoot 'docs\DEMO-SITE.md'))
        foreach ($w in @('X-Frame-Options', 'frame-ancestors', 'X-Content-Type-Options', 'branch protection', 'SHA', 'Dependabot')) {
            $d | Should -Match ([regex]::Escape($w)) -Because "DEMO-SITE.md must say $w"
        }
    }
}

Describe 'The owner''s keyboard-focus checklist (REVIEW-FINAL F-43)' {
    It 'TESTING.md has the checklist: example data, what focus looks like, numbered key presses with what to see, light and dark' {
        $s = [regex]::Match($script:testing, '(?s)## For the project owner: the keyboard-focus check.*?(?=\n## )').Value
        $s | Should -Not -BeNullOrEmpty
        $s | Should -Match ([regex]::Escape('tests\fixtures\demo-results.json'))
        $s | Should -Match 'What focus looks like'
        @([regex]::Matches($s, '(?m)^\| \d+ \| ')).Count | Should -BeGreaterOrEqual 12
        foreach ($k in @('F6', 'Tab', 'Ctrl+K', 'Esc', 'Alt+Left', 'Space', 'Enter')) { $s | Should -Match ([regex]::Escape($k)) }
        $s | Should -Match 'light and in dark'
    }
}

Describe 'docs\TESTING.md for the test round under way (release, version, signed scripts, exact headline)' {
    It 'step 14 quotes the away-from-the-office headline and the refused headline exactly as the window makes them' {
        foreach ($f in 'GuiModel.ps1', 'GuiView.ps1', 'GuiMission.ps1') { . (Join-Path $script:RepoRoot ('src\Gui\' + $f)) }
        $away = Get-MspkiGuiHeadline -AdRead $false -Completed $true -AdIssue 'Unreachable'
        $refused = Get-MspkiGuiHeadline -AdRead $false -Completed $true -AdIssue 'Refused'
        $flat = $script:testing -replace '\s*\r?\n\s*', ' '
        $flat | Should -Match ([regex]::Escape('"' + $away + '"'))
        $flat | Should -Match ([regex]::Escape('"' + $refused + '"'))
        $flat | Should -Not -Match 'asks you to connect \(or turn on VPN\)' -Because 'the headline does not mention VPN'
    }

    It 'says where to get the release, how to check its SHA-256, how to unblock it and how to see the version' {
        foreach ($w in @('releases', 'v0.1.0-test2', 'SHA256SUMS.txt', 'Get-FileHash', 'Unblock-File', 'Ctrl+K', 'about')) {
            $script:testing | Should -Match ([regex]::Escape($w))
        }
    }

    It 'If something goes wrong covers companies that allow only signed scripts, without a bypass' {
        $script:testing | Should -Match 'AllSigned'
        $script:testing | Should -Match 'AppLocker'
        $script:testing | Should -Match 'not signed'
        $script:testing | Should -Match 'Never bypass the policy'
    }
}

Describe 'Test round 1 plan and the tester feedback issue template' {
    BeforeAll {
        $script:round = [System.IO.File]::ReadAllText((Join-Path $script:RepoRoot 'docs\TEST-ROUND-1.md'))
        $script:issue = [System.IO.File]::ReadAllText((Join-Path $script:RepoRoot '.github\ISSUE_TEMPLATE\tester-feedback.md'))
    }
    It 'TEST-ROUND-1.md puts privacy first and covers version, testers, setup, tasks, reporting, severity, timeline and exit criteria' {
        $first = ($script:round -split '## Purpose')[0]
        $first | Should -Match 'results\.json'
        $first | Should -Match 'Never post them publicly'
        $first | Should -Match 'privately with the project owner'
        foreach ($w in @('v0.1.0-test1', 'PKI administrator', 'security reviewer', 'manager', 'away from the office', 'step 15', 'Get-FileHash',
                'Unblock', 'Tell your security team', '1, 3, 4, 4b, 9, 13 and 16', '30 minutes', 'false alarm', 'Looks', 'Ease', 'Usefulness',
                'use this weekly', 'one thing', 'Blocker', 'High', 'Medium', 'Low', 'Polish', 'Timeline', 'No Blocker and no High',
                'average ease score is 4 or higher', 'false positive is explained or fixed')) {
            $script:round | Should -Match ([regex]::Escape($w)) -Because "the plan must cover $w"
        }
    }
    It 'the issue template starts with the privacy warning and asks for descriptions, never real names or files' {
        $body = ($script:issue -split '(?m)^---\s*$')[2]
        $body.TrimStart() | Should -Match '^> \*\*.*PRIVACY'
        foreach ($w in @('Version', 'TESTING.md step', 'What you did', 'expected', 'What you saw', 'Looks', 'Ease', 'Usefulness', 'no real names')) {
            $script:issue | Should -Match ([regex]::Escape($w))
        }
    }
}

Describe 'The owner''s session and the release conditions are recorded as confirmed (2026-11-29)' {
    It 'REVIEW-FINAL records F-43 done with its date and keeps F-44 pending (accepted for the round), never done' {
        $rf = [System.IO.File]::ReadAllText((Join-Path $script:RepoRoot 'docs\REVIEW-FINAL.md'))
        $rf | Should -Match '\| F-43 \| \*\*Done \(2026-11-29\)\*\*'
        $rf | Should -Match '\| F-44 \| \*\*Pending \(accepted for test round 1\)\*\*'
        $rf | Should -Not -Match '\| F-44 \| \*\*Done'
        $rf | Should -Match 'Light \| 1 to 15 \| All OK \| 2026-11-29'
        $rf | Should -Match 'Dark \| 1, 6, 12 \| All OK \| 2026-11-29'
    }
    It 'README says audit 4 passed with conditions and that they are met, and names the MIT licence' {
        $script:readme | Should -Match 'with conditions'
        $script:readme | Should -Match 'conditions are now met'
        $script:readme | Should -Match 'MIT'
        Get-Content -Raw (Join-Path $script:RepoRoot 'LICENSE') | Should -Match '(?s)^MIT License.*Copyright \(c\) 2026 ED'
    }
    It 'TESTING marks the owner''s check done with its date; the round plan keeps F-44 as a task and an exit criterion' {
        $script:testing | Should -Match '\*\*Done on 2026-11-29\*\*'
        $round = [System.IO.File]::ReadAllText((Join-Path $script:RepoRoot 'docs\TEST-ROUND-1.md'))
        $round | Should -Match 'high-contrast check \(F-44\)'
        $round | Should -Match 'has not been done yet'
    }
}

# NIGHT-5 A3 and A4: what testers read is about the round under way, and no document claims something the build does not do.
Describe 'The documents of test round 2 (NIGHT-5 A3, A4)' {
    BeforeAll {
        $script:docText = { param($Doc) [System.IO.File]::ReadAllText((Join-Path $script:RepoRoot $Doc)) }
        $script:flat = { param($Doc) (& $script:docText $Doc) -replace '[ \t]*\r?\n[ \t>]*', ' ' }
        $script:status = [regex]::Match((& $script:docText 'README.md'), '(?s)## Status.*?(?=\r?\n## )').Value -replace '\s+', ' '
        # The pages the release zip ships, read from the release script (string constants only, nothing is run).
        $ast = [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $script:RepoRoot 'tools\dev\New-MspkiRelease.ps1'), [ref]$null, [ref]$null)
        $script:shipped = @($ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.StringConstantExpressionAst] -and $n.Value -match '^(docs/[\w/.-]+|README)\.md$' }, $true) | ForEach-Object { $_.Value } | Sort-Object -Unique)
    }

    It 'README names the release, the last independent check and its result, and lists no closed fix as open' {
        $script:status | Should -Match 'v0\.1\.0-test2'
        $script:status | Should -Match 'CHECK-5\.md.*2026-12-26.*ready after the listed fixes.*29 findings'
        $script:status | Should -Match 'FIX-5\.md'
        $script:status | Should -Not -Match 'CHECK-3C' -Because 'a newer independent check exists'
        $script:status | Should -Not -Match '(?i)still open|are still to|ready for a test release after a list of fixes'
        $script:status | Should -Match '(?i)not (yet )?been checked independently' -Because 'the latest fixes were tested, not independently checked'
    }

    It 'README and the user guide say what the blind check of the product means for a reader (limits first)' {
        $lim = [regex]::Match((& $script:docText 'README.md'), '(?s)### Known limitations.*?(?=\r?\n## )').Value -replace '\s+', ' '
        $guide = [regex]::Match((& $script:docText 'docs\USER-GUIDE.md'), '(?s)## 5\. Reading a finding.*?(?=\r?\n## )').Value -replace '\s+', ' '
        foreach ($x in $lim, $guide) { $x | Should -Match '10 of 16'; $x | Should -Match '1 of 16'; $x | Should -Match 'Several causes fit'; $x | Should -Match '(?i)no finding does not mean' }
        $lim | Should -Not -Match 'D\d{2,3}\b|FIX-\d'
    }

    It 'README links the guide of this round, and its title and first section name the round and the version' {
        (& $script:docText 'README.md') | Should -Match '\[[^\]]*round 2[^\]]*\]\(docs/TESTING\.md\)'
        $g = & $script:docText 'docs\TESTING.md'
        @($g -split '\r?\n')[0] | Should -Match '(?i)test round 2'
        $s = [regex]::Match($g, '(?s)## Test round 2 at a glance.*?(?=\r?\n## )').Value -replace '\s+', ' '
        foreach ($w in 'v0.1.0-test2', '30 minutes', 'never post', 'Quantum Readiness', 'contrast theme', 'Tester feedback', 'privately') { $s | Should -Match ([regex]::Escape($w)) -Because $w }
    }

    It 'the plan of round 1 is titled as the earlier round and sends a reader to the guide of this one' {
        $r = & $script:docText 'docs\TEST-ROUND-1.md'
        @($r -split '\r?\n')[0] | Should -Match '(?i)earlier round'
        ($r -split '## Purpose')[0] | Should -Match '\]\(TESTING\.md\)'
        $r | Should -Not -Match '(?i)the next 0\.1\.x test release'
    }

    It 'the feedback template names no round, and asks for the version' {
        $t = & $script:docText '.github\ISSUE_TEMPLATE\tester-feedback.md'
        $t | Should -Not -Match '(?i)test round \d'
        $t | Should -Match '(?m)^title: ".*<short description>"'
        $t | Should -Match '(?m)^\*\*Version\*\*'
    }

    It 'no document says that the report or the result files show a shorter version than the window' {
        foreach ($d in 'README.md', 'docs\TESTING.md', 'docs\USER-GUIDE.md', 'docs\CHANGELOG.md', 'docs\RELEASE-NOTES-0.1.0-test2.md') {
            (& $script:flat $d) | Should -Not -Match '(?i)result files show the version as' -Because $d
            (& $script:flat $d) | Should -Not -Match '(?i)not yet released' -Because $d
        }
        (& $script:flat 'docs\RELEASE-NOTES-0.1.0-test2.md') | Should -Match '(?i)report, the result files, the exports and the run log' -Because 'the notes say where the version is shown'
    }

    It 'no shipped page holds the SHA-256 of a zip: a file inside the zip cannot name the hash of that zip' {
        $script:shipped.Count | Should -BeGreaterThan 8
        foreach ($d in @($script:shipped) + 'docs/RELEASE-NOTES-0.1.0-test2.md') { (& $script:docText $d) | Should -Not -Match '\b[0-9a-fA-F]{64}\b' -Because $d }
    }
}