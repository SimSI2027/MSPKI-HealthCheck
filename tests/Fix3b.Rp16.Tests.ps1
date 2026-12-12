# FIX-3B, finding C3B-17 (owner decision D90): RP-16 does not check that the server has the CertSrv application. Until it does, it says so in one
# plain sentence: where the window, the report and the copied text say where to run it, and as a warning when the script starts.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:E = @(& (Get-Module MspkiHealthCheck) { Get-MspkiFixScriptCatalog -Reload } | Where-Object { [string]$_.Id -eq 'RP-16' })[0]
    $script:Sentence = 'Run this script only on the server that the health check named: it does not yet check that /CertSrv exists there.'
}

Describe 'C3B-17: RP-16 says to run it only on the server the health check named' {
    It 'stays Offerable' { [string]$script:E.State | Should -BeExactly 'Offerable' }
    It 'says it once in "Where to run it"' {
        ([regex]::Matches([string]$script:E.WhereToRun, [regex]::Escape($script:Sentence))).Count | Should -Be 1
    }
    It 'warns with the same sentence when the script starts, before it reads or changes anything' {
        $errs = $null; $ast = [System.Management.Automation.Language.Parser]::ParseInput([string]$script:E.Script, [ref]$null, [ref]$errs)
        @($errs).Count | Should -Be 0
        $first = $ast.EndBlock.Statements[0]
        $first.Extent.Text | Should -BeExactly ("Write-Warning '{0}'" -f $script:Sentence)
    }
    It 'does not claim in its comments that it checks the application' {
        [string]$script:E.Script | Should -Not -Match '/CertSrv exists;'
    }
    It 'shows the sentence on the screen, in the report and in the copied text' {
        $f = & (Get-Module MspkiHealthCheck) { New-MspkiFinding -Category 'WebEnrollment' -Target 'ca01.example.test' -Status 'Warning' -StatusCode 'CONFIG_RISK' -Sources 'test' -Confidence 'Confirmed' -Message 'A test finding.' }
        $f.Id = 'F0100'; $f | Add-Member -NotePropertyName ConfirmedCauses -NotePropertyValue @([pscustomobject]@{ Cause = [string]$script:E.Repairs; Evidence = 'a test' }) -Force
        $v = @(& (Get-Module MspkiHealthCheck) { param($x, $one) Get-MspkiFixScriptView -Finding $x -Catalog @($one) } $f $script:E)
        $v.Count | Should -Be 1
        $v[0].WhereToRun | Should -Match ([regex]::Escape($script:Sentence))
        $head = $v[0].CopyScript.Substring(0, $v[0].CopyScript.IndexOf('[CmdletBinding()]'))
        $head | Should -Match ([regex]::Escape($script:Sentence))
    }
}