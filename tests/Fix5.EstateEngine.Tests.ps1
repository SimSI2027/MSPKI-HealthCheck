# FIX-5 D1: the two-hierarchy sample comes from the REAL ENGINE run against the simulated world (tools\dev\demo-site\estate: the second
# hierarchy's public PKI files and the scenario two-hierarchies), not from additions made by hand. The public demo site is unchanged: the
# scenario is kept outside site\world. Demo-world names (docs\DEMO-WORLD.md) as the simulator's world uses them; the window tests keep their
# example.test builder (CLAUDE.md rule 2: tests and fixtures keep example.test).
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    $script:Dev = Join-Path $script:RepoRoot 'tools\dev\demo-site'
    $script:Out = Join-Path $script:RepoRoot ('out\test-estate-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
    $null = & (Join-Path $script:Dev 'Invoke-MspkiScenario.ps1') -ScenarioPath (Join-Path $script:Dev 'estate\two-hierarchies.json') -ExtraPki (Join-Path $script:Dev 'estate\pki') -IncludeIssuedCertificates -Output $script:Out
    Import-Module $script:ModulePath -Force
    $script:Path = @(Get-ChildItem -LiteralPath $script:Out -Recurse -Filter 'results.json' | Select-Object -First 1)[0].FullName
    $script:Doc = InModuleScope MspkiHealthCheck -Parameters @{ P = $script:Path } { param($P) ConvertFrom-MspkiResultsDocument -Document (ConvertFrom-MspkiJson -Text ([IO.File]::ReadAllText($P))) }
}
AfterAll { if ($script:Out -and (Test-Path -LiteralPath $script:Out)) { Remove-Item -LiteralPath $script:Out -Recurse -Force } }

Describe 'D1: the two-hierarchy sample is an engine run of the simulated world' {
    It 'is a results file the engine wrote (format 2, key rules 2), with no simulation gap and no Error finding' {
        $script:Doc.SchemaVersion | Should -Be 2
        @($script:Doc.Findings | Where-Object { $_.Status -eq 'Error' }).Count | Should -Be 0
        (Get-Content -Raw -LiteralPath $script:Path | ConvertFrom-Json).FindingKeyVersion | Should -Be 2
    }
    It 'holds two hierarchies; the new issuing CA sits under the offline root, its issuer confirmed by the engine' {
        $h = $script:Doc.Inventory.Hierarchy
        [int]$h.Counts.Hierarchies | Should -Be 2
        [int]$h.Counts.OfflineRoots | Should -BeGreaterOrEqual 1
        [int]$h.Counts.EnterpriseCAs | Should -Be 3
        ($h | ConvertTo-Json -Depth 12) | Should -Match 'Alcyone Polaris Offline Root CA'
        $chain = @($script:Doc.Findings | Where-Object { $_.Message -match 'Alcyone Aurora Issuing CA' -and $_.Status -in @('Fail', 'Critical') -and $_.Category -eq 'Hierarchy' })
        $chain.Count | Should -Be 0
    }
    It 'has the template matrix with the new CA and its templates, and one name on its list without an object' {
        $m = $script:Doc.Inventory.TemplateMatrix
        @($m.CAs | ForEach-Object { $_.Name }) | Should -Contain 'Alcyone Aurora Issuing CA'
        foreach ($n in 'Alcyone-Aurora-TLS', 'Alcyone-Aurora-Device', 'Alcyone-Aurora-User') { @($m.Templates | ForEach-Object { $_.Name }) | Should -Contain $n }
        [int]$m.Counts.MissingObjects | Should -Be 1
    }
    It 'read the issued certificates of the readable CAs through the inventory (rows from the simulated CA database)' {
        $a = @($script:Doc.Inventory.IssuedCertificates.CAs | Where-Object { $_.CA -eq 'Alcyone Aurora Issuing CA' })[0]
        $a.Status | Should -Be 'Read'
        [int]$a.Rows | Should -Be 72
        [int]$a.Summary.Revoked | Should -Be 2
        @(Get-ChildItem -LiteralPath $script:Out -Recurse -Filter 'issued-certificates.csv').Count | Should -BeGreaterThan 0   # written in the run folder
    }
    It 'has findings that carry a fix script for a cause the run confirmed (the template name without an object, the CRL file missing from a working web folder), and none for a symptom' {
        $ids = @($script:Doc.Findings | ForEach-Object { @($_.FixScripts) } | Where-Object { $_ } | Select-Object -Unique)
        $ids | Should -Contain 'RP-12'
        # FIX-6 C (D23): the base CRL missing from the web folder answers HTTP 404 while the same folder serves the CA's other files, and
        # its name has no plus sign: the run confirms the missing file, so RP-20 is attached, on that finding only.
        $ids | Should -Contain 'RP-20'
        foreach ($x in @($script:Doc.Findings | Where-Object { @($_.FixScripts) -contains 'RP-20' })) { [string]$x.StatusCode | Should -Be 'HTTP_404'; @($x.ConfirmedCauses | ForEach-Object Cause) | Should -Contain 'crl-file-missing-on-web' }
        # Every attached id rests on a confirmed cause with its evidence sentence.
        foreach ($x in @($script:Doc.Findings | Where-Object { $null -ne $_.PSObject.Properties['FixScripts'] })) {
            @($x.ConfirmedCauses).Count | Should -BeGreaterThan 0 -Because $x.Id
            foreach ($c in @($x.ConfirmedCauses)) { [string]$c.Evidence | Should -Not -BeNullOrEmpty -Because $x.Id }
        }
    }
    It 'leaves the public demo site unchanged: the scenario and its PKI files live outside site\world' {
        Test-Path -LiteralPath (Join-Path $script:RepoRoot 'site\world\scenarios\two-hierarchies.json') | Should -BeFalse
        @(Get-ChildItem -LiteralPath (Join-Path $script:RepoRoot 'site\world\pki') -Filter 'aurora*').Count | Should -Be 0
        @(Get-ChildItem -LiteralPath (Join-Path $script:RepoRoot 'site\world\pki') -Filter 'polaris*').Count | Should -Be 0
    }
    It 'commits public PKI material only (certificates and CRLs, no key file)' {
        foreach ($f in Get-ChildItem -LiteralPath (Join-Path $script:Dev 'estate\pki') -File) {
            $f.Extension | Should -BeIn @('.cer', '.crl')
            ([System.IO.File]::ReadAllBytes($f.FullName))[0] | Should -Be 0x30
        }
    }
}
