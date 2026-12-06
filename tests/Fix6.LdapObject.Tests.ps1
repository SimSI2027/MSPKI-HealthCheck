# FIX-6 D4 (AUDIT-6B ruling G1-1, A5-19): one CRL or CA-certificate object in AD read through two spellings of its LDAP address is one
# finding, keyed by the object and the attribute, with both addresses in the evidence (two findings cost the score twice).

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:Dn = 'CN=Example-Sub-CA,CN=sub-ca01,CN=CDP,CN=Public Key Services,CN=Services,CN=Configuration,DC=corp,DC=example,DC=test'
    $script:Mk = { param($ep, $st = 'Pass', $code = 'OK') New-MspkiFinding -Stage 'Probe' -Category 'CRL' -Target 'Example-Sub-CA' -Endpoint $ep -Status $st -StatusCode $code -Confidence 'Confirmed' -Sources @('CA:CDP') -Message ('base CRL of Example-Sub-CA at {0}: 10% of its lifetime used.' -f $ep) }
}

Describe 'G1-1: one finding per LDAP object' {
    It 'merges two spellings of the same object and attribute, keeping the first and naming both addresses' {
        $a = & $script:Mk ('ldap:///' + $script:Dn + '?certificateRevocationList?base?objectClass=cRLDistributionPoint')
        $b = & $script:Mk ('ldap:///' + $script:Dn)
        $other = & $script:Mk ('ldap:///' + ($script:Dn -replace 'Example-Sub-CA,', 'Example-Root-CA,') + '?certificateRevocationList?base?objectClass=cRLDistributionPoint')
        $list = New-Object System.Collections.ArrayList; foreach ($x in @($a, $b, $other)) { [void]$list.Add($x) }
        $n = InModuleScope MspkiHealthCheck -Parameters @{ L = $list } { param($L) Merge-MspkiLdapObjectFinding -Findings $L }
        $n | Should -Be 1
        $list.Count | Should -Be 2
        $list[0].Id | Should -Be $a.Id
        ($list[0].Evidence -join ' ') | Should -Match ('The same object was also read through: ldap:///' + [regex]::Escape($script:Dn) + '( |$)')
    }
    It 'keeps two findings when the two spellings gave different results (two facts)' {
        $a = & $script:Mk ('ldap:///' + $script:Dn + '?certificateRevocationList?base?objectClass=cRLDistributionPoint')
        $b = & $script:Mk ('ldap:///' + $script:Dn) 'Fail' 'OBJECT_EXPIRED'
        $list = New-Object System.Collections.ArrayList; foreach ($x in @($a, $b)) { [void]$list.Add($x) }
        InModuleScope MspkiHealthCheck -Parameters @{ L = $list } { param($L) Merge-MspkiLdapObjectFinding -Findings $L } | Should -Be 0
        $list.Count | Should -Be 2
    }
}