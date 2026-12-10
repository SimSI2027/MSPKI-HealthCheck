# NIGHT-2 item 1 (ROADMAP F15-3): RP-39 removed only the CDP object named after the CA (key index 0). AD CS keeps one CDP object per CA
# key ("CA", "CA(1)", "CA(2)" ...; the CRL name suffix %8), so the objects of earlier keys stayed and were reported again. Now the script
# removes every CDP object of the CA in the host container, its undo restores every one, and objects of the CA under another host container
# are named and left alone. Static checks of the catalog text plus its name rule run in isolation (the product never runs a script text;
# the ghost-CA cycle of NIGHT-2 proves the script live). Red, then green.

BeforeAll {
    $script:RepoRoot = Split-Path -Parent $PSScriptRoot
    $script:E39 = @((Import-PowerShellDataFile (Join-Path $script:RepoRoot 'src\Knowledge\FixScripts.Directory.psd1')).Entries) | Where-Object { $_.Id -eq 'RP-39' }
    $script:Text = [string]$script:E39.Script
    $errs = $null
    $script:Ast = [System.Management.Automation.Language.Parser]::ParseInput($script:Text, [ref]$null, [ref]$errs)
    $script:ParseErrors = @($errs)
    $fn = $script:Ast.Find({ param($a) $a -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $a.Name -eq 'Test-CaCdpName' }, $true)
    $script:HasRule = ($null -ne $fn)
    if ($script:HasRule) {
        # Only the name rule (a pure function) is taken out and loaded; nothing else of the script runs.
        $file = Join-Path $TestDrive 'Test-CaCdpName.ps1'
        [System.IO.File]::WriteAllText($file, $fn.Extent.Text, (New-Object System.Text.UTF8Encoding($true)))
        . $file
    }
}

Describe 'F15-3: RP-39 removes every CDP object of the CA' {
    It 'parses' { $script:ParseErrors.Count | Should -Be 0 }
    It 'has a name rule for the CA''s CDP objects' { $script:HasRule | Should -BeTrue }
    It 'takes the object of key index 0 and those of earlier keys, and nothing else' {
        if (-not $script:HasRule) { throw 'no name rule' }
        Test-CaCdpName -Name 'Example-Old-CA' -CaName 'Example-Old-CA' | Should -BeTrue
        Test-CaCdpName -Name 'Example-Old-CA(1)' -CaName 'Example-Old-CA' | Should -BeTrue
        Test-CaCdpName -Name 'example-old-ca(12)' -CaName 'Example-Old-CA' | Should -BeTrue
        Test-CaCdpName -Name 'Example-Old-CA2' -CaName 'Example-Old-CA' | Should -BeFalse
        Test-CaCdpName -Name 'Example-Old-CA(1)x' -CaName 'Example-Old-CA' | Should -BeFalse
        Test-CaCdpName -Name 'Example-Old-CA()' -CaName 'Example-Old-CA' | Should -BeFalse
        Test-CaCdpName -Name 'Other-Example-Old-CA' -CaName 'Example-Old-CA' | Should -BeFalse
        # A name with regex characters is taken literally.
        Test-CaCdpName -Name 'Example.Old+CA(2)' -CaName 'Example.Old+CA' | Should -BeTrue
        Test-CaCdpName -Name 'ExampleXOld+CA(2)' -CaName 'Example.Old+CA' | Should -BeFalse
    }
    It 'lists the CDP objects in the host container and keeps an undo record of each' {
        $script:Text | Should -Match '\$targets = @\('
        $script:Text | Should -Match 'Test-CaCdpName'
        $script:Text | Should -Match "foreach \(\`$t in \`$targets\) \{ \[void\]\`$records\.Add\(\(Get-UndoRecord "
    }
    It 'removes every one, then the container only when it is empty, and checks every one is gone' {
        $script:Text | Should -Match "foreach \(\`$t in \`$targets\) \{[^}]*\.DeleteTree\(\)"
        $script:Text | Should -Match 'still there'
        $script:Text | Should -Match "\`$gonePaths = @\(\`$targets \| ForEach-Object"
        $script:Text | Should -Match "@\(\`$gonePaths \| Where-Object \{ \[ADSI\]::Exists\(\`$_\) \}\)\.Count -gt 0"
    }
    It 'keeps the container for the undo only when every child is one of the CA''s objects' {
        $script:Text | Should -Match "if \(@\(\`$hc\.Children\)\.Count -eq \`$targets\.Count\) \{ \[void\]\`$records\.Add\(\(Get-UndoRecord \`$hc "
    }
    It 'names the CA''s CDP objects under another host container and leaves them alone' {
        $script:Text | Should -Match 'Not touched'
        $script:Text | Should -Match '\\28\*'
    }
    It 'says so on the entry: every CDP object, the earlier keys too' {
        [string]$script:E39.WhyTheFixWorks | Should -Match 'every CDP object'
        [string]$script:E39.Safety | Should -Match 'earlier CA keys'
        [string]$script:E39.HowToUndo | Should -Match 'every CDP object'
    }
}
