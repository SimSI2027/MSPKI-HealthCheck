# FIX-3B, finding C3B-13 (owner decision D92): no decision number, rule number, session name, finding number or other internal label in any
# text a user can read: the window (code and XAML), the engine's messages, the report, the exports, the knowledge texts, the copied scripts
# and every other text of the fix-script catalog. The scan takes the texts from the files (tests/UserWords.ps1), so a new string is covered
# the day it is written. Comments of the product's own code are not user texts; comments inside a catalog script are (the user copies them).

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    . (Join-Path $PSScriptRoot 'UserWords.ps1')
    $script:Code = @(Get-ChildItem -LiteralPath (Join-Path $script:RepoRoot 'src') -Recurse -File | Where-Object { $_.Extension -in @('.ps1', '.psm1', '.psd1') })
    # REL-2D (C3C-09): two names of project papers still stand in the scripts: "playbook" (their first lines, and one message of RP-20) and, in
    # a comment of five removal scripts, the Fix mode document. Taking them out changes the text hash in the proof record of every proven
    # entry, which waits for the owner. Only there, only these two.
    $script:KnownPaper = '\[\.(Script|CopyScript)\] project paper: ([Pp]laybook|FIX-MODE\.md) in '
    $script:CatalogFiles = @($script:Code | Where-Object { $_.Name -like 'FixScripts.*.psd1' })
}

Describe 'The scan finds what it must find (so that a clean result means something)' {
    It 'finds <Kind> in "<Text>"' -ForEach @(
        @{ Kind = 'decision number'; Text = 'AD CS includes ML-DSA (owner decision D52).' }
        @{ Kind = 'decision number'; Text = 'never tested further (D12)' }
        @{ Kind = 'rule number'; Text = 'the other computers are not listed (hard rule 4)' }
        @{ Kind = 'rule number'; Text = 'so no request goes to it (rule 4).' }
        @{ Kind = 'project plan'; Text = 'candidate health check on the ROADMAP' }
        @{ Kind = 'requirement number'; Text = 'not graded as a failure (REQUIREMENTS 4.2)' }
        @{ Kind = 'requirement number'; Text = 'see FS-06' }
        @{ Kind = 'session name'; Text = 'proven on 2026-12-06 (FIX-8)' }
        @{ Kind = 'session name'; Text = 'a mistyped folder (NIGHT-3)' }
        @{ Kind = 'finding number'; Text = 'see V1-09' }
        @{ Kind = 'finding number'; Text = 'found by C3B-11 and A6B-12' }
        @{ Kind = 'finding number'; Text = 'the backup of IIS itself is not used (F12-1)' }
        @{ Kind = 'finding number'; Text = 'see F3B-8 and PQ1-8' }
        @{ Kind = 'decision number'; Text = 'as decided in D100' }
        @{ Kind = 'decision number'; Text = 'never tested further (D127).' }
        @{ Kind = 'project paper'; Text = 'the playbook says how' }
        @{ Kind = 'project paper'; Text = 'see FIX-MODE and SCENARIOS.md' }
        @{ Kind = 'project paper'; Text = 'more in docs/KNOWLEDGE-SOURCES.md' }
    ) {
        @(Get-MspkiInternalLabel -Text $Text | ForEach-Object { $_.Kind }) | Should -Contain $Kind
    }
    It 'leaves alone what a user knows: <_>' -ForEach @(
        'ask the PKI owner; it is the PKI owner''s decision', 'catalog entry RP-16', 'finding PQ-03', 'ML-DSA-65 and P-256', 'the SID S-1-5-32-574', 'SHA-256, RFC 4514, KB5087539',
        'F0012', '^[A-Z0-9]+$', '{0:D4}', 'FIPS 186-5', 'NIST IR 8547', 'Windows Server 2025, build 26100.32860', 'D0365', 'see docs\TESTING.md and README.md', 'ISO 3166-1', 'TLS 1.2, X.509 v3'
    ) {
        @(Get-MspkiInternalLabel -Text $_).Count | Should -Be 0
    }
    It 'in the Migration Planner''s files a step that its runbook defines is a user''s word; another number, or the same number elsewhere, is not' {
        $row = { param($x) @([pscustomobject]@{ Line = 1; Where = 'string'; Text = $x }) }
        @(Get-MspkiUserWordHit -File 'MigrationPlan.ps1' -Texts (& $row 'publish a new CRL first (step P-07)')).Count | Should -Be 0
        @(Get-MspkiUserWordHit -File 'MigrationPlan.ps1' -Texts (& $row 'see P-99')).Count | Should -Be 1
        @(Get-MspkiUserWordHit -File 'GuiView.ps1' -Texts (& $row 'see P-07')).Count | Should -Be 1
    }
    It 'reads strings but not comments of product code, and the comments of a catalog script' {
        $file = Join-Path $TestDrive 'x.ps1'
        [System.IO.File]::WriteAllText($file, "# owner decision D1`r`n`$a = 'plain'`r`n`$b = ""see D2 `$a""`r`n`$c = @'`r`nsee D3`r`n'@`r`n")
        $t = @(Get-MspkiCodeText -Path $file | ForEach-Object { $_.Text })
        $t.Count | Should -Be 3
        @($t | ForEach-Object { Get-MspkiInternalLabel -Text $_ } | ForEach-Object { $_.Label }) | Should -Be @('D2', 'D3')
        @(Get-MspkiDataText -Data @{ Script = "# owner decision D32`nGet-Item ." ; Proof = @{ Session = 'FIX-8' } } -Skip @('Proof')).Count | Should -Be 1
    }
}

Describe 'C3B-13: no internal label in a text a user can read' {
    It 'the engine, the window code, the reporters and the knowledge files' {
        $files = @($script:Code | Where-Object { $script:CatalogFiles -notcontains $_ })
        $files.Count | Should -BeGreaterThan 100
        $hits = @(foreach ($f in $files) { Get-MspkiUserWordHit -File $f.Name -Texts @(Get-MspkiCodeText -Path $f.FullName) })
        $hits | Should -BeNullOrEmpty -Because ("`n" + ($hits -join "`n"))
    }
    It 'the two entry scripts, with the help that Get-Help shows' {
        $hits = @(foreach ($n in 'Invoke-MspkiHealthCheck.ps1', 'Start-MspkiHealthCheckGui.ps1') { $p = Join-Path $script:RepoRoot $n; Get-MspkiUserWordHit -File $n -Texts @(Get-MspkiCodeText -Path $p -Help) })
        $hits | Should -BeNullOrEmpty -Because ("`n" + ($hits -join "`n"))
    }
    It 'every text of the window''s XAML files' {
        $files = @(Get-ChildItem -LiteralPath (Join-Path $script:RepoRoot 'src\Gui') -Filter '*.xaml' -File)
        $files.Count | Should -BeGreaterThan 3
        $hits = @(foreach ($f in $files) { $t = @(Get-MspkiXamlText -Path $f.FullName); $t.Count | Should -BeGreaterThan 10 -Because $f.Name; Get-MspkiUserWordHit -File $f.Name -Texts $t })
        $hits | Should -BeNullOrEmpty -Because ("`n" + ($hits -join "`n"))
    }
    It 'every text of every catalog entry, the script with its comments included (only the lab proof record, never shown, names sessions)' {
        $n = 0
        $hits = @(foreach ($f in $script:CatalogFiles) {
                foreach ($e in @((Import-PowerShellDataFile -LiteralPath $f.FullName).Entries)) { $n++; Get-MspkiUserWordHit -File ('{0} {1}' -f $f.Name, $e.Id) -Texts @(Get-MspkiDataText -Data $e -Skip @('Proof')) }
            })
        $n | Should -Be 44
        $paper = @($hits | Where-Object { $_ -match $script:KnownPaper })
        $paper.Count | Should -BeLessOrEqual 51 -Because 'the names left in the scripts may not spread'
        $hits = @($hits | Where-Object { $paper -notcontains $_ })
        $hits | Should -BeNullOrEmpty -Because ('{0} place(s), the first 20:{1}{2}' -f $hits.Count, "`n", (@($hits | Select-Object -First 20) -join "`n"))
    }
    It 'the example data of the window' {
        $t = [System.IO.File]::ReadAllText((Join-Path $script:RepoRoot 'tests\fixtures\demo-results.json'), [System.Text.Encoding]::UTF8)
        $hits = @(Get-MspkiUserWordHit -File 'demo-results.json' -Texts @([pscustomobject]@{ Line = 0; Where = 'json'; Text = $t }))
        $hits | Should -BeNullOrEmpty -Because ("`n" + ($hits -join "`n"))
    }
}

Describe 'C3B-13: what is shown never takes words from the lab proof record' {
    It 'the header of every copied script gives the date of the proof and no session name' {
        Import-Module $script:ModulePath -Force
        $all = @(& (Get-Module MspkiHealthCheck) { Get-MspkiFixScriptCatalog -Reload })
        $shown = 0
        foreach ($e in $all) {
            if ([string]$e.State -cne 'Offerable') { continue }
            $ca = 'Example-Sub-CA'
            $f = & (Get-Module MspkiHealthCheck) { param($ca) New-MspkiFinding -Category 'CA' -Target $ca -RelatedCA $ca -Status 'Fail' -StatusCode 'CONFIG_RISK' -Sources 'test' -Confidence 'Confirmed' -Message 'A test finding.' } $ca
            $f.Id = 'F0100'
            $f | Add-Member -NotePropertyName ConfirmedCauses -NotePropertyValue @([pscustomobject]@{ Cause = [string]$e.Repairs; Evidence = 'a test' }) -Force
            foreach ($v in @(& (Get-Module MspkiHealthCheck) { param($x, $one) Get-MspkiFixScriptView -Finding $x -Catalog @($one) } $f $e)) {
                $shown++
                $v.CopyScript | Should -Match 'proven in a lab on \d{4}-\d{2}-\d{2}\.'
                @(Get-MspkiUserWordHit -File $e.Id -Texts @(Get-MspkiDataText -Data $v) | Where-Object { $_ -notmatch $script:KnownPaper }) | Should -BeNullOrEmpty -Because $e.Id
            }
        }
        $shown | Should -BeGreaterThan 15
    }
}
