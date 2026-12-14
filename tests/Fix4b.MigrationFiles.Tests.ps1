# FIX-4 of 2026-12-14 (CHECK-4 C4-09, C4-10, C4-11): the two files a person gives the Migration Planner (the offline root's results file, and the
# "before" results file). A bad one is refused in one plain sentence, never with the file's own text or .NET wording, never read whole when it is far
# too large, and never at the cost of the finished plan; a file dated in the future is not fresh evidence. The good files are written by the product's
# own results.json writer.
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    . (Join-Path $PSScriptRoot 'MigrationFixture.ps1')
    # A results file of the synthetic run, written by the product. $Root: with the offline root's certificate in the machine store.
    $script:Write = { param([datetime]$Started = $script:Now.AddDays(-3), [string]$Computer = 'ROOTCA01', [scriptblock]$Mutate = $null)
        $p = Join-Path $TestDrive ('file-{0}.json' -f [guid]::NewGuid().ToString('N'))
        $r = & $script:NewRun $Mutate
        $r.Inventory | Add-Member -NotePropertyName LocalCertificates -NotePropertyValue ([pscustomobject]@{ Rows = @([pscustomobject]@{ Subject = 'CN=Example Root CA'; Issuer = 'CN=Example Root CA'; Thumbprint = $script:TpRoot; Stores = 'Cert:\LocalMachine\My' }); Counts = [pscustomobject]@{ Certificates = 1 } }) -Force
        InModuleScope MspkiHealthCheck -Parameters @{ P = $p; R = $r; C = $Computer; S = $Started } { param($P, $R, $C, $S)
            Set-MspkiOutputFolder -Path (Split-Path -Parent $P)
            [void](Export-MspkiJson -Path $P -Inventory $R.Inventory -Graph $R.Graph -ExitCode 3 -RunInfo ([pscustomobject]@{ ComputerName = $C; StartedUtc = $S.ToString('yyyy-MM-ddTHH:mm:ssZ'); OSVersion = '10.0.20348.0'; ToolVersion = '0.1.0'; IsAdmin = $true; UserContext = 'CORP\pkiadmin' })) }
        return $p
    }
    $script:Imp = { param([string]$Path, [long]$Max = 0)
        InModuleScope MspkiHealthCheck -Parameters @{ P = $Path; R = (& $script:NewRun); N = $script:Now; M = $Max } { param($P, $R, $N, $M)
            $x = @{}; if ($M) { $x.MaxBytes = $M }
            Import-MspkiOfflineRootEvidence -Path $P -Results $R -Now $N @x } }
    $script:Before = { param([string]$Path, [long]$Max = 0)
        InModuleScope MspkiHealthCheck -Parameters @{ P = $Path; R = (& $script:NewRun); N = $script:Now; M = $Max } { param($P, $R, $N, $M)
            $x = @{}; if ($M) { $x.MaxBytes = $M }
            $plan = New-MspkiMigrationPlan -Results $R -Server 'ca01.corp.example.test' -Now $N
            [pscustomobject]@{ Plan = $plan; Out = (Compare-MspkiMigrationBeforeFile -Path $P -Plan $plan -Results $R @x) } } }
    # What a person must never be shown: .NET wording, a stack, JSON text.
    $script:Raw = '(?i)exception|deserializ|serializer|MaxJsonLength|Invalid object passed|parameter name|System\.|HResult|"Schema"|\{\s*"'
    $script:Bad = {
        $good = & $script:Write; $t = [IO.File]::ReadAllText($good)
        $mk = { param([string]$Name, [string]$Text) $p = Join-Path $TestDrive $Name; [IO.File]::WriteAllText($p, $Text); $p }
        [ordered]@{
            'cut in half'     = & $mk 'half.json' ($t.Substring(0, [int]($t.Length / 2)))
            'empty'           = & $mk 'empty.json' ''
            'only blanks'     = & $mk 'blank.json' "  `r`n "
            'not JSON'        = & $mk 'text.json' ('lorem ipsum ' * 20000)
            'missing'         = (Join-Path $TestDrive 'not-there.json')
            'missing folder'  = (Join-Path $TestDrive 'no-folder\not-there.json')
            'a folder'        = [string]$TestDrive
            'no valid name'   = 'C:\bad|name<>.json'
            'type hints'      = & $mk 'hint.json' '{"__type":"System.Diagnostics.Process, System","Schema":"mspki-healthcheck/2"}'
            'deeply nested'   = & $mk 'deep.json' (('[' * 5000) + (']' * 5000))
            'other JSON'      = & $mk 'other.json' '{"name":"something","value":1}'
            'a JSON list'     = & $mk 'list.json' '[1,2,3]'
        }
    }
}

Describe 'C4-09: a file that cannot be used is refused in plain words, short, and without its own text' {
    It 'the offline root''s file: every kind of bad file' {
        $bad = & $script:Bad
        foreach ($k in $bad.Keys) {
            $e = & $script:Imp $bad[$k]
            $e.State | Should -Be 'Unreadable' -Because $k
            $e.Reason.Length | Should -BeGreaterThan 20 -Because $k
            $e.Reason.Length | Should -BeLessThan 400 -Because $k
            $e.Reason | Should -Not -Match $script:Raw -Because $k
            $e.Reason | Should -Not -Match 'lorem ipsum' -Because $k
        }
        (& $script:Imp $bad['empty']).Reason | Should -Match 'is empty'
        (& $script:Imp $bad['cut in half']).Reason | Should -Match 'damaged or cut off'
        (& $script:Imp $bad['missing']).Reason | Should -Match 'was not found'
    }
    It 'a file that is open in another program, or that this account may not read, says which' {
        $p = & $script:Write
        $h = [IO.File]::Open($p, 'Open', 'ReadWrite', 'None')
        try { $e = & $script:Imp $p } finally { $h.Dispose() }
        $e.State | Should -Be 'Unreadable'; $e.Reason | Should -Match 'in use by another program'; $e.Reason | Should -Not -Match $script:Raw
    }
    It 'a file over the size limit is refused by its size, before it is read' {
        $p = & $script:Write
        (& $script:Imp $p).State | Should -Be 'Accepted'
        $e = & $script:Imp $p 1000
        $e.State | Should -Be 'Unreadable'; $e.Reason | Should -Match 'too large'
        # The real limit: a sparse-looking 150 MB file, refused at once.
        $big = Join-Path $TestDrive 'big.json'; $fs = [IO.File]::Create($big); try { $fs.SetLength(150MB) } finally { $fs.Dispose() }
        $before = [GC]::GetTotalMemory($true); $sw = [Diagnostics.Stopwatch]::StartNew(); $e = & $script:Imp $big; $sw.Stop()
        $e.Reason | Should -Match 'too large.*150 MB'
        $sw.Elapsed.TotalSeconds | Should -BeLessThan 5
        ([GC]::GetTotalMemory($false) - $before) | Should -BeLessThan 100MB
        (& $script:Before $big).Out.Note.Reason | Should -Match 'too large'
        Remove-Item -LiteralPath $big -Force
    }
    It 'long or odd values in a file are shortened, not copied into the plan' {
        $e = & $script:Imp (& $script:Write -Computer ('X' * 50000))
        ($e | ConvertTo-Json).Length | Should -BeLessThan 3000
    }
    It 'the plan with a cut file stays small' {
        $p = (& $script:Bad)['cut in half']
        $plan = InModuleScope MspkiHealthCheck -Parameters @{ R = (& $script:NewRun); E = (& $script:Imp $p); N = $script:Now } { param($R, $E, $N) New-MspkiMigrationPlan -Results $R -Server 'Example Root CA' -OfflineRootEvidence $E -Now $N }
        $plan.OfflineRootEvidence.Note | Should -Match 'damaged or cut off'
        ($plan.OfflineRootEvidence | ConvertTo-Json).Length | Should -BeLessThan 2000
    }
}

Describe 'C4-10: a bad "before" file never costs the finished plan, and is never compared silently' {
    It 'every kind of bad file: no comparison, one plain reason' {
        $bad = & $script:Bad
        foreach ($k in $bad.Keys) {
            $x = & $script:Before $bad[$k]
            $x.Out.Comparison | Should -BeNullOrEmpty -Because $k
            $x.Out.Note.State | Should -Be 'Unreadable' -Because $k
            $x.Out.Note.Reason | Should -Match 'no comparison was made' -Because $k
            $x.Out.Note.Reason | Should -Not -Match $script:Raw -Because $k
            $x.Out.Note.Reason.Length | Should -BeLessThan 400 -Because $k
        }
        (& $script:Before $bad['other JSON']).Out.Note.Reason | Should -Match 'not a results file of this product'
    }
    It 'a results file whose contents are gone (no list of CAs) is refused, not compared as if everything had disappeared' {
        $x = & $script:Before (& $script:Write -Mutate { param($r) $r.Inventory = [pscustomobject]@{} })
        $x.Out.Comparison | Should -BeNullOrEmpty; $x.Out.Note.Reason | Should -Match 'no comparison was made'
    }
    It 'a good file with a plan for a server without a CA: said as "not compared", not as an unreadable file' {
        $p = & $script:Write
        $n = InModuleScope MspkiHealthCheck -Parameters @{ P = $p; R = (& $script:NewRun); N = $script:Now } { param($P, $R, $N) (Compare-MspkiMigrationBeforeFile -Path $P -Plan (New-MspkiMigrationPlan -Results $R -Server 'web01.corp.example.test' -Now $N) -Results $R).Note }
        $n.State | Should -Be 'NotCompared'; $n.Reason | Should -Match 'without a certification authority'
    }
    It 'a good file is compared, and the note says which file and run' {
        $x = & $script:Before (& $script:Write -Computer 'WS01')
        $x.Out.Note.State | Should -Be 'Read'; $x.Out.Comparison.CA | Should -Be 'Example Issuing CA'; @($x.Out.Comparison.Items).Count | Should -BeGreaterThan 5
        $x.Out.Note.Reason | Should -Match '2027-01-12'
    }
    It 'the Markdown and HTML plans say why there is no comparison' {
        $x = & $script:Before ((& $script:Bad)['missing'])
        $x.Plan.BeforeFile = $x.Out.Note
        $o = InModuleScope MspkiHealthCheck -Parameters @{ P = $x.Plan } { param($P) @((ConvertTo-MspkiMigrationMarkdown -Plan $P), (ConvertTo-MspkiMigrationHtml -Plan $P)) }
        foreach ($t in $o) { $t | Should -Match 'Comparison with the run before the move: not made'; $t | Should -Match 'was not found' }
    }
    It 'the engine writes the plan files whatever the "before" file is: it uses that function and no unguarded read' {
        $eng = [IO.File]::ReadAllText((Join-Path $script:SrcRoot 'Start-MspkiHealthCheck.ps1'))
        $eng | Should -Match 'Compare-MspkiMigrationBeforeFile -Path \$MigrationBefore'
        $eng | Should -Not -Match 'Read-MspkiResultsJson -Path \$MigrationBefore'
        [IO.File]::ReadAllText((Join-Path $script:RepoRoot 'Invoke-MspkiHealthCheck.ps1')) | Should -Match 'BeforeFile'
    }
}

Describe 'C4-11: evidence dated in the future is not fresh' {
    It 'ten years ahead: used as stale, and the label says the date lies in the future, with no negative age' {
        $e = & $script:Imp (& $script:Write -Started $script:Now.AddDays(3653))
        $e.State | Should -Be 'Accepted'; $e.Stale | Should -BeTrue
        $e.Label | Should -Match 'in the future'; $e.Label | Should -Match 'stale'; $e.Label | Should -Not -Match '-\d+ days'
        $plan = InModuleScope MspkiHealthCheck -Parameters @{ R = (& $script:NewRun); E = $e; N = $script:Now } { param($R, $E, $N) New-MspkiMigrationPlan -Results $R -Server 'Example Root CA' -OfflineRootEvidence $E -Now $N }
        $h = @($plan.Plans[0].Facts | Where-Object Id -eq 'ca.host')[0]
        $h.State | Should -Be 'Inferred'; $h.Reason | Should -Match 'in the future'; $h.Reason | Should -Not -Match '-\d+ days'
    }
    It 'two days ahead is the future too; a few hours (a clock or time zone slip) counts as today' {
        (& $script:Imp (& $script:Write -Started $script:Now.AddDays(2))).Stale | Should -BeTrue
        $e = & $script:Imp (& $script:Write -Started $script:Now.AddHours(5))
        $e.Stale | Should -BeFalse; $e.AgeDays | Should -Be 0; $e.Label | Should -Match '\(0 days old\)'
    }
}