# MIG-3 (owner decision D82; docs/MIG-3.md): the Migration Planner imports a results file made by running the product on the offline root
# itself, as additional evidence for that root only: labelled with its source computer and date, read-only, never offering scripts; older
# than 30 days shown as stale. Foreign, edited and unreadable files are refused with a plain reason, never a crash. Red then green: every
# test failed before the import existed. example.test names only.
# FIX-4C (CHECK-4B C4B-06): both files are written by the product's own functions (tests\MigrationRealFiles.ps1), never by hand: the root's
# file by its local analysis, certificate list and results writer; the domain-side run by its merge, hierarchy, entity graph and writer, so
# the offline root carries no CA name, as in real results. Edited files are edits of those files.
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    . (Join-Path $PSScriptRoot 'MigrationFixture.ps1')
    . (Join-Path $PSScriptRoot 'MigrationRealFiles.ps1')
    $script:Run = & $script:RealRunOf
    # A results file as the product writes it on the offline root: its machine store holds the root's own certificate. -EditText changes
    # the written file (an edited file).
    $script:RootFile = {
        param([int]$AgeDays = 3, [object[]]$My = @($script:cRoot.Public), [string]$Computer = 'ROOTCA01', [scriptblock]$EditText = $null)
        $p = & $script:FileOf -My $My -Trusted @($script:cRoot.Public) -Computer $Computer -AgeDays $AgeDays
        if ($null -ne $EditText) { [void](& $script:Edit $p $EditText) }
        return $p
    }
    $script:Import = { param([string]$Path, $Run = $script:Run)
        InModuleScope MspkiHealthCheck -Parameters @{ P = $Path; R = $Run; N = $script:Now } { param($P, $R, $N) Import-MspkiOfflineRootEvidence -Path $P -Results $R -Now $N } }
    $script:PlanWith = { param($Evidence, [string]$Server = 'Example Root CA', $Run = $script:Run)
        InModuleScope MspkiHealthCheck -Parameters @{ R = $Run; S = $Server; E = $Evidence; N = $script:Now } { param($R, $S, $E, $N) New-MspkiMigrationPlan -Results $R -Server $S -OfflineRootEvidence $E -Now $N } }
    $script:Fact = { param($Plan, [string]$Id) @($Plan.Plans[0].Facts | Where-Object { $_.Id -eq $Id })[0] }
}

Describe 'MIG-3 D82: a results file from the offline root itself is accepted for that root, labelled with its computer and date' {
    It 'is accepted when its machine store holds the root''s own certificate' {
        $e = & $script:Import (& $script:RootFile)
        $e.State | Should -Be 'Accepted'
        $e.Root | Should -Be 'Example Root CA'
        $e.SourceComputer | Should -Be 'ROOTCA01'
        $e.AgeDays | Should -Be 3
        $e.Stale | Should -BeFalse
        $e.Label | Should -Match '^Evidence from ROOTCA01, \d{4}-\d{2}-\d{2} \(3 days old\), read-only$'
    }
    It 'the plan for that root shows the computer the key lives on and the evidence, labelled, read-only' {
        $plan = & $script:PlanWith (& $script:Import (& $script:RootFile))
        $h = & $script:Fact $plan 'ca.host'
        $h.State | Should -Be 'Confirmed'; $h.Value | Should -Be 'ROOTCA01'
        $h.Source | Should -Match 'results file made on ROOTCA01'
        $ev = & $script:Fact $plan 'root.evidence'
        $ev.State | Should -Be 'Confirmed'
        $ev.Value.SourceComputer | Should -Be 'ROOTCA01'
        $ev.Value.OSVersion | Should -Be '10.0.20348.0'
        $plan.OfflineRootEvidence.State | Should -Be 'Accepted'
        $plan.OfflineRootEvidence.UsedFor | Should -Be 'Example Root CA'
    }
    It 'never brings findings or fix scripts from the file into the plan (read-only)' {
        $p = & $script:RootFile
        $doc = InModuleScope MspkiHealthCheck -Parameters @{ P = $p } { param($P) Read-MspkiResultsJson -Path $P }
        @($doc.Findings).Count | Should -BeGreaterThan 0 -Because 'the root''s own run has findings that must stay out of the plan'
        $plan = & $script:PlanWith (& $script:Import $p)
        $json = $plan | ConvertTo-Json -Depth 20
        foreach ($f in @($doc.Findings)) { $json | Should -Not -Match ('"' + [regex]::Escape([string]$f.Id) + '"') -Because ('finding ' + $f.Id) }
        $json | Should -Not -Match 'Certificate of a certification authority on this computer'
        $json | Should -Not -Match 'RP-\d\d'
        $plan.OfflineRootEvidence.Note | Should -Match 'read-only'
    }
    It 'the Markdown and HTML plans name the source computer and date' {
        $plan = & $script:PlanWith (& $script:Import (& $script:RootFile))
        $md = InModuleScope MspkiHealthCheck -Parameters @{ P = $plan } { param($P) ConvertTo-MspkiMigrationMarkdown -Plan $P }
        $md | Should -Match 'Offline-root evidence: Evidence from ROOTCA01, \d{4}-\d{2}-\d{2} \(3 days old\), read-only'
        $html = InModuleScope MspkiHealthCheck -Parameters @{ P = $plan } { param($P) ConvertTo-MspkiMigrationHtml -Plan $P }
        $html | Should -Match 'Offline-root evidence: Evidence from ROOTCA01'
    }
}

Describe 'MIG-3 D82: stale evidence (older than 30 days)' {
    It 'is shown as stale, and its facts are Inferred with the reason, never Confirmed' {
        $e = & $script:Import (& $script:RootFile -AgeDays 45)
        $e.State | Should -Be 'Accepted'
        $e.Stale | Should -BeTrue
        $e.Label | Should -Match '\(45 days old: stale\)'
        $plan = & $script:PlanWith $e
        $h = & $script:Fact $plan 'ca.host'
        $h.State | Should -Be 'Inferred'; $h.Reason | Should -Match 'stale'
        (& $script:Fact $plan 'root.evidence').State | Should -Be 'Inferred'
    }
    It 'exactly 30 days is not stale; 31 is' {
        (& $script:Import (& $script:RootFile -AgeDays 30)).Stale | Should -BeFalse
        (& $script:Import (& $script:RootFile -AgeDays 31)).Stale | Should -BeTrue
    }
    It 'a run date that cannot be read is treated as stale and says so' {
        $e = & $script:Import (& $script:RootFile -EditText { param($t) ([regex]'"StartedUtc"\s*:\s*"[^"]*"').Replace($t, '"StartedUtc": "yesterday-ish"', 1) })
        $e.State | Should -Be 'Accepted'; $e.Stale | Should -BeTrue
        $e.Label | Should -Match 'date not readable: stale'
    }
}

Describe 'MIG-3 D82: foreign files are refused, for that root only' {
    It 'a file from a computer whose machine store does not hold the root''s certificate is foreign' {
        $e = & $script:Import (& $script:RootFile -My @($script:cSelf.Public) -Computer 'WS01')
        $e.State | Should -Be 'Foreign'
        $e.Reason | Should -Match 'WS01'
        $e.Reason | Should -Match 'Example Root CA'
    }
    It 'the root''s certificate in the trusted root store only (every computer has that) is not proof' {
        $e = & $script:Import (& $script:RootFile -Computer 'WS02' -EditText { param($t) $t.Replace('Cert:\\LocalMachine\\My', 'Cert:\\LocalMachine\\Root') })
        $e.State | Should -Be 'Foreign'
        $e.Reason | Should -Match 'trusted root store'
    }
    It 'a foreign file changes nothing in the plan, and the plan says why it was not used' {
        $plain = & $script:Plan $script:Run 'Example Root CA'
        $plan = & $script:PlanWith (& $script:Import (& $script:RootFile -My @($script:cSelf.Public) -Computer 'WS01'))
        (& $script:Fact $plan 'ca.host').State | Should -Be 'NotApplicable'
        @($plan.Plans[0].Facts | Where-Object Id -eq 'root.evidence').Count | Should -Be 0
        ($plan.Plans[0].Facts | ConvertTo-Json -Depth 12) | Should -Be ($plain.Plans[0].Facts | ConvertTo-Json -Depth 12)
        $plan.OfflineRootEvidence.State | Should -Be 'Foreign'
    }
    It 'evidence for the root is not applied to a plan for another server' {
        $plan = & $script:PlanWith (& $script:Import (& $script:RootFile)) 'ca01.corp.example.test'
        @($plan.Plans[0].Facts | Where-Object Id -eq 'root.evidence').Count | Should -Be 0
        $plan.OfflineRootEvidence.UsedFor | Should -Be ''
        $plan.OfflineRootEvidence.Note | Should -Match 'only for the offline root Example Root CA'
    }
}

Describe 'MIG-3 D82 and D61: edited or unreadable files are refused with a plain line, never a crash' {
    It 'a file that is not JSON' {
        $p = Join-Path $TestDrive 'broken.json'; [IO.File]::WriteAllText($p, '{ "Schema": "mspki-healthcheck/2", "RunInfo": { ')
        $e = & $script:Import $p
        $e.State | Should -Be 'Unreadable'; $e.Reason | Should -Match 'could not be read'
    }
    It 'a file that is not a results file of this product' {
        $e = & $script:Import (& $script:RootFile -EditText { param($t) $t.Replace('mspki-healthcheck/', 'something-else/') })
        $e.State | Should -Be 'Unreadable'; $e.Reason | Should -Match 'not a results file of this product'
    }
    It 'a results file that names no source computer' {
        $e = & $script:Import (& $script:RootFile -EditText { param($t) ([regex]'"ComputerName"\s*:\s*"ROOTCA01"\s*,?').Replace($t, '', 1) })
        $e.State | Should -Be 'Unreadable'; $e.Reason | Should -Match 'names no computer'
    }
    It 'a results file without the computer''s certificates' {
        $e = & $script:Import (& $script:RootFile -EditText { param($t) $t.Replace('"LocalCertificates"', '"LocalCertificatesRemoved"') })
        $e.State | Should -Be 'Foreign'; $e.Reason | Should -Match 'holds no list of its computer''s certificates'
    }
    It 'a file in which one root''s thumbprint was written over another root''s line (C4B-06)' {
        $p = & $script:FileOf -My @($script:cRoot2.Public) -Trusted @($script:cRoot2.Public) -Computer 'ROOTCA02'
        $e = & $script:Import (& $script:Edit $p { param($t) $t.Replace($script:cRoot2.Public.Thumbprint, $script:cRoot.Public.Thumbprint) })
        $e.State | Should -Be 'Foreign'; $e.Reason | Should -Match 'has been changed'
        $plan = & $script:PlanWith $e
        (& $script:Fact $plan 'ca.host').State | Should -Be 'NotApplicable'
    }
    It 'a file that does not exist' {
        $e = & $script:Import (Join-Path $TestDrive 'nothing-here.json')
        $e.State | Should -Be 'Unreadable'
    }
    It 'the plan with an unreadable file is the plain plan, with the reason' {
        $p = Join-Path $TestDrive 'broken2.json'; [IO.File]::WriteAllText($p, 'not json')
        $plan = & $script:PlanWith (& $script:Import $p)
        (& $script:Fact $plan 'ca.host').State | Should -Be 'NotApplicable'
        $plan.OfflineRootEvidence.State | Should -Be 'Unreadable'
    }
}

Describe 'MIG-3 D82: the engine takes the file only with a migration plan' {
    It 'the entry scripts have the parameter, and the engine imports it only when a plan is asked for' {
        $inv = Get-Content -Raw (Join-Path $script:RepoRoot 'Invoke-MspkiHealthCheck.ps1')
        $inv | Should -Match '\[string\]\$MigrationOfflineRootEvidence'
        $eng = Get-Content -Raw (Join-Path $script:RepoRoot 'src\Start-MspkiHealthCheck.ps1')
        $eng | Should -Match 'Import-MspkiOfflineRootEvidence -Path \$MigrationOfflineRootEvidence'
        $eng | Should -Match 'OfflineRootEvidence \$'
    }
}
