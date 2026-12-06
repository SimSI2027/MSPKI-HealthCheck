# FIX-8 step 4: the rebuilds VERIFY-1 asked for. Static checks of the catalog text (the product never runs it); the states stay as they
# were whatever the result (owner decision D33: an independent check decides). Example names only.

BeforeAll {
    $script:Catalog = @(Get-ChildItem (Join-Path $PSScriptRoot '..\src\Knowledge') -Filter 'FixScripts.*.psd1' | ForEach-Object { @((Import-PowerShellDataFile $_.FullName).Entries) })
    $script:Entry = { param([string]$Id) @($script:Catalog | Where-Object { [string]$_.Id -eq $Id })[0] }
    # Character position of the first match of a pattern in a text (-1 when absent).
    $script:At = { param([string]$Text, [string]$Pattern) $m = [regex]::Match($Text, $Pattern); if ($m.Success) { $m.Index } else { -1 } }
}

Describe 'RP-29 rebuilt for VERIFY-1 V1-04: the account given must be the one the application pools run as' {
    BeforeAll { $script:e = & $script:Entry 'RP-29'; $script:s = [string]$script:e.Script }
    It 'asks for the CES server, as a required value' {
        $p = @($script:e.Parameters | Where-Object { [string]$_.Name -eq 'CesServer' })
        $p.Count | Should -Be 1
        $p[0].Required | Should -BeTrue
        $script:s | Should -Match '\[Parameter\(Mandatory = \$true\)\]\[string\]\$CesServer'
    }
    It 'reads on that server only the identity of the pools that serve the CES and CEP applications, never a password' {
        $script:s | Should -Match 'Invoke-Command -ComputerName \$CesServer'
        $script:s | Should -Match "_CE\[SP\]_"
        $script:s | Should -Match 'identityType'
        $script:s | Should -Match 'userName'
        $script:s | Should -Not -Match '(?i)\.password\b|-Name\s+password|GetNetworkCredential|applicationHost\.config'
    }
    It 'compares the accounts by SID' {
        $script:s | Should -Match 'objectSid'
        $script:s | Should -Match 'Translate\(\[System\.Security\.Principal\.SecurityIdentifier\]\)'
    }
    It 'refuses before any change: a different account, pools that run as the computer, an identity it cannot read' {
        $change = & $script:At $script:s 'CommitChanges\(\)'
        $backup = & $script:At $script:s 'CreateDirectory\('
        $change | Should -BeGreaterThan 0
        foreach ($why in @('could not be read', 'run as the computer', 'runs as \{2\}, not \{3\}', 'no CES or CEP application', 'could not be found: check the pool')) {
            $i = & $script:At $script:s $why
            $i | Should -BeGreaterThan 0 -Because $why
            $i | Should -BeLessThan $backup -Because ('{0}: refused before the backup and the change' -f $why)
        }
    }
    It 'says where it runs and what it needs, and stays under revision' {
        [string]$script:e.WhereToRun | Should -Match 'remoting'
        [string]$script:e.Safety | Should -Match 'application pools'
        [string]$script:e.State | Should -Be 'UnderRevision'
        [string]$script:e.StateWhy | Should -Match 'V1-04'
    }
}
