# LAB-7, second half: typing in the search box of a page with thousands of rows held the window for seconds (4.4 s per key with 16,000 findings), because the view asked
# a PowerShell function about every row, three times. The matching rows are now worked out once per change, in one loop. The rules must stay exactly the same.
# Pure helpers; rows are made with the product's own functions. Generic names only.
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    foreach ($f in 'GuiModel', 'GuiView', 'GuiState', 'GuiEntity') { . (Join-Path $script:RepoRoot "src\Gui\$f.ps1") }
    $script:Rows = {
        param([int]$N)
        $st = @('Pass', 'Warning', 'Fail', 'Information', 'Skipped', 'NotApplicable'); $cat = @('CRL', 'AIA', 'Template', 'CA', 'NDES', 'CES'); $sev = @('None', 'Low', 'Medium', 'High'); $con = @('Confirmed', 'Referenced', 'Inferred')
        $f = InModuleScope MspkiHealthCheck -Parameters @{ N = $N; St = $st; Cat = $cat; Sev = $sev; Con = $con } { param($N, $St, $Cat, $Sev, $Con)
            for ($i = 0; $i -lt $N; $i++) { $x = New-MspkiFinding -Category $Cat[$i % 6] -Role 'Unknown' -Stage 'Analysis' -Target ('host{0:d5}.corp.example.test' -f $i) -Status $St[$i % 5] -StatusCode 'OK' -Severity $Sev[$i % 4] -Confidence $Con[$i % 3] -Sources @('Test') -Message ('Item {0} serves the CRL of Example-CA{1}' -f $i, ($i % 7)); $x.Id = 'F{0:d5}' -f $i; $x } }
        $r = @(ConvertTo-MspkiGuiRowList -Findings $f | ForEach-Object { $_ }); for ($i = 0; $i -lt $r.Count; $i += 9) { Set-MspkiGuiRowFix -Row $r[$i] -Count 1 }
        return , $r
    }
    $script:F = { param([hashtable]$H = @{}) $b = @{ Text = ''; Status = [string[]]@(); Category = ''; Confidence = ''; Severity = ''; FixOnly = $false; Area = $null }; foreach ($k in $H.Keys) { $b[$k] = $H[$k] }; $b }
}

Describe 'The rows that pass the filters of the Findings page' {
    It 'are the same as with the rule for one row, for every filter and for combinations' {
        $r = & $script:Rows 420
        $sets = @(@{ Text = 'crl' }, @{ Text = 'HOST000 example-ca3' }, @{ Text = 'no-such-text' }, @{ Text = '   ' }, @{ Status = @('Warning') }, @{ Status = @('Warning', 'Fail') }, @{ Status = @('All') }, @{ Category = 'CRL' }, @{ Category = 'All' },
            @{ Confidence = 'Inferred' }, @{ Severity = 'High' }, @{ FixOnly = $true }, @{ Text = 'ca1'; Status = @('Fail'); Category = 'Template'; Severity = 'Medium' }, @{ Text = 'item 1'; FixOnly = $true; Confidence = 'Confirmed' }, @{})
        foreach ($s in $sets) {
            $f = & $script:F $s
            $want = @($r | Where-Object { Test-MspkiGuiRowFilter -Row $_ -Text $f.Text -Status $f.Status -Category $f.Category -Confidence $f.Confidence -Severity $f.Severity -FixOnly $f.FixOnly } | ForEach-Object { [string]$_.Id })
            $got = Get-MspkiGuiRowHit -Rows $r -Filter $f
            (@($r | Where-Object { $got.Contains([string]$_.Id) } | ForEach-Object { [string]$_.Id }) -join ',') | Should -Be ($want -join ',') -Because (ConvertTo-Json $s -Compress)
        }
    }
    It 'an empty list and a list with no match give an empty set, never nothing' {
        (Get-MspkiGuiRowHit -Rows @() -Filter (& $script:F)).Count | Should -Be 0
        (Get-MspkiGuiRowHit -Rows (& $script:Rows 12) -Filter (& $script:F @{ Text = 'zzz' })).Contains('F00001') | Should -BeFalse
    }
    It 'cost a small part of what the row by row question costs' {
        $r = & $script:Rows 1200; $f = & $script:F @{ Text = 'crl example-ca3' }
        [void](Get-MspkiGuiRowHit -Rows $r -Filter $f); [void](Test-MspkiGuiRowFilter -Row $r[0] -Text 'crl')
        $a = [Diagnostics.Stopwatch]::StartNew(); [void](Get-MspkiGuiRowHit -Rows $r -Filter $f); $a.Stop()
        $b = [Diagnostics.Stopwatch]::StartNew(); foreach ($x in $r) { [void](Test-MspkiGuiRowFilter -Row $x -Text $f.Text -Status $f.Status -Category $f.Category -Confidence $f.Confidence -Severity $f.Severity -FixOnly $f.FixOnly) }; $b.Stop()
        $a.Elapsed.TotalMilliseconds | Should -BeLessThan ($b.Elapsed.TotalMilliseconds / 3)
    }
}

Describe 'The rows that pass the filters of the Objects page' {
    It 'are the same as with the rule for one row' {
        $o = @(for ($i = 0; $i -lt 90; $i++) { [pscustomobject]@{ Id = 'host:h{0}' -f $i; TypeText = @('Host', 'CA', 'Template')[$i % 3]; NeedsAttention = ($i % 4 -eq 0); SearchText = ('h{0}.corp.example.test host' -f $i) } })
        foreach ($s in @(@{ Text = 'h1' }, @{ Text = 'CORP h2' }, @{ Type = 'CA' }, @{ Type = 'All' }, @{ Type = 'Host'; Text = '3' }, @{ Text = 'none-of-them' })) {
            foreach ($att in $true, $false) {
                $want = @($o | Where-Object { Test-MspkiGuiObjectFilter -Row $_ @s -AttentionOnly:$att } | ForEach-Object Id)
                $got = Get-MspkiGuiObjectHit -Rows $o @s -AttentionOnly:$att
                (@($o | Where-Object { $got.Contains($_.Id) } | ForEach-Object Id) -join ',') | Should -Be ($want -join ',')
            }
        }
    }
}

Describe 'The window' {
    It 'asks its lists only whether a row is in the set, and works the set out before the list is filtered' {
        $src = Get-Content -Raw -LiteralPath (Join-Path $script:RepoRoot 'src\Gui\GuiApp.ps1')
        foreach ($p in @(@('FindingsPredicate', 'RowHit', 'Get-MspkiGuiRowHit'), @('ObjPredicate', 'ObjHit', 'Get-MspkiGuiObjectHit'))) {
            $m = [regex]::Match($src, ('(?s)\$g\.{0} = \[System\.Predicate\[object\]\]\{{(.*?)\r?\n    \}}' -f $p[0]))
            $m.Success | Should -BeTrue
            $m.Groups[1].Value | Should -Match ('\.{0}\.Contains\(' -f $p[1])
            $m.Groups[1].Value | Should -Not -Match 'Test-Mspki'
            $src | Should -Match ('if \(\$active\) \{{ \$g\.{0} = {1} ' -f $p[1], $p[2])
        }
    }
}