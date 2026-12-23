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
        [string]$script:e.Proof.History | Should -Match 'V1-04'
    }
}

Describe 'RP-37 rebuilt for VERIFY-1 V1-02: the Enrollment Services object goes last' {
    BeforeAll { $script:e = & $script:Entry 'RP-37'; $script:s = [string]$script:e.Script }
    It 'looks for the CA''s AIA and KRA objects, its CDP objects (every host container) and its certificate in NTAuthCertificates' {
        $script:s | Should -Match "'AIA', 'KRA'"
        $script:s | Should -Match 'LDAP://CN=CDP,|Get-AdsPath \(''CN=CDP,'' \+ \$pks\)'  # NIGHT-3 (D60): the path is built with the escaping helper
        $script:s | Should -Match 'objectClass=cRLDistributionPoint'
        $script:s | Should -Match 'CN=NTAuthCertificates,'
    }
    It 'escapes the CA name in the CDP search (RFC 4515)' {
        # NIGHT-3 (D60): either the old inline chain or the shared helper that escapes the same characters (\ * ( ) and NUL).
        $old = [regex]::Escape(".Replace('\', '\5c').Replace('*', '\2a').Replace('(', '\28').Replace(')', '\29')")
        $new = [regex]::Escape('cRLDistributionPoint)(|(cn={0})(cn={0}\28*\29)))'' -f (ConvertTo-FilterValue $cn)')
        $script:s | Should -Match ($old + '|' + $new)
        if ($script:s -match 'ConvertTo-FilterValue') { $script:s | Should -Match ([regex]::Escape('if (''\*()''.IndexOf($ch) -ge 0 -or $ch -eq [char]0) { [void]$sb.AppendFormat(''\{0:x2}'', [int]$ch) }')) }
    }
    It 'refuses while any of them remains, after the proof and before the backup and the change, and no longer only notes it' {
        $refuse = & $script:At $script:s 'remove those first'
        $proof = & $script:At $script:s 'if \(-not \$proof\.Proven\)'
        $backup = & $script:At $script:s 'CreateDirectory\('
        $refuse | Should -BeGreaterThan $proof
        $refuse | Should -BeLessThan $backup
        $script:s | Should -Not -Match 'Note: the \{0\} object'
        [string]$script:e.Safety | Should -Match 'CDP'
        [string]$script:e.Safety | Should -Match 'NTAuth'
    }
    It 'is offered since its directory cycle in LAB-7 (D107); its history stays' {
        [string]$script:e.State | Should -Be 'Offerable'
        [string]$script:e.Proof.History | Should -Match 'V1-02'
    }
}

Describe 'RP-33 rebuilt for VERIFY-1 V1-03: a proof of retirement that does not rest on DNS alone' {
    BeforeAll { $script:e = & $script:Entry 'RP-33'; $script:s = [string]$script:e.Script }
    It 'searches the whole forest for any account that holds the service names of the host, not only computer accounts' {
        $script:s | Should -Match 'servicePrincipalName=HTTP/\{0\}'
        $script:s | Should -Match 'servicePrincipalName=HOST/\{0\}'
        $script:s | Should -Not -Match '\(&\(objectCategory=computer\)\(\|\(dNSHostName=\{0\}\)\(servicePrincipalName=HOST/\{0\}\)\)\)'
    }
    It 'checks that the search can see service names (a domain controller''s own HOST/ name)' {
        $script:s | Should -Match "'\(servicePrincipalName=HOST/\{0\}\)' -f \`$dcs\[0\]"
    }
    It 'needs a published Kerberos address of the host (authentication type 2), whose live service must hold HTTP/<host>' {
        $script:s | Should -Match "-eq '2'"
        $script:s | Should -Match 'KerberosPublished'
        $script:s | Should -Match '\$proven = \(\$nx -ge 1 -and \$exists -eq 0 -and \$holders\.Count -eq 0 -and \$seen -gt 0 -and \$KerberosPublished\)'
    }
    It 'refuses before the backup and the change when not proven' {
        $refuse = & $script:At $script:s 'if \(-not \$proof\.Proven\)'
        $backup = & $script:At $script:s 'CreateDirectory\('
        $refuse | Should -BeGreaterThan 0
        $refuse | Should -BeLessThan $backup
    }
    It 'says so in its safety text and stays withdrawn' {
        [string]$script:e.Safety | Should -Match 'HTTP/'
        [string]$script:e.Safety | Should -Match 'Kerberos'
        [string]$script:e.State | Should -Be 'Withdrawn'
        [string]$script:e.Proof.History | Should -Match 'V1-03'
    }
}