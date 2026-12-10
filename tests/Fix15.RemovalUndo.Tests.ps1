# FIX-15 (owner decision D60; CHECK-3A C3-04, C3-05): the removal scripts RP-38, RP-39 and RP-40.
# - C3-04: the printed undo re-created the class and the byte values only (new GUID, default access list, no other value). Now the undo
#   restores every value the script removed and the security descriptor, and the script names, with the reason, what no undo can give
#   back, before it changes anything (and the entry's "How to undo", shown on the confirmation sheet, says so).
# - C3-05: the scripts built directory paths from -CAName / -HostName without RFC 4514 escaping. Now every CA name is escaped in every
#   path, the CA is found by its display name or its directory name, and the engine's own paths and matches do the same.
# Static checks of the script texts (the product never runs them); the ghost-CA cycles of FIX-15 prove them live. Red, then green.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:RepoRoot = Split-Path -Parent $PSScriptRoot
    $script:Catalog = @((Import-PowerShellDataFile (Join-Path $script:RepoRoot 'src\Knowledge\FixScripts.Directory.psd1')).Entries)
    $script:Entry = { param([string]$Id) @($script:Catalog | Where-Object { [string]$_.Id -eq $Id })[0] }
    $script:Pks = 'CN=Public Key Services,CN=Services,CN=Configuration,DC=corp,DC=example,DC=test'
}

Describe 'D60 / C3-05: CA names escaped in directory paths (engine)' {
    It 'escapes a value for a distinguished name as RFC 4514 says' {
        InModuleScope MspkiHealthCheck {
            ConvertTo-MspkiLdapRdnValue -Value 'Example, Sub+CA' | Should -Be 'Example\, Sub\+CA'
            ConvertTo-MspkiLdapRdnValue -Value '#Lead' | Should -Be '\#Lead'
            ConvertTo-MspkiLdapRdnValue -Value ' both ' | Should -Be '\ both\ '
            ConvertTo-MspkiLdapRdnValue -Value 'a"b<c>d;e=f\g' | Should -Be 'a\"b\<c\>d\;e\=f\\g'
            ConvertTo-MspkiLdapRdnValue -Value 'Example-Sub-CA' | Should -Be 'Example-Sub-CA'
        }
    }
    It 'reads the CDP host container of an object whose name holds an escaped comma' {
        InModuleScope MspkiHealthCheck -Parameters @{ Pks = $script:Pks } {
            param($Pks)
            Mock Get-MspkiLdapObject { @(@{ cn = @('Example, Sub+CA'); distinguishedname = @("CN=Example\, Sub\+CA,CN=SUB-CA01,CN=CDP,$Pks"); certificaterevocationlist = @(, [byte[]]@(0)) }) }
            $ctx = [pscustomobject]@{ PksDN = $Pks; DomainController = 'dc01.corp.example.test' }
            $r = Get-MspkiAdCdpObject -Context $ctx
            @($r.Data)[0].HostName | Should -Be 'SUB-CA01'
            @($r.Data)[0].CAName | Should -Be 'Example, Sub+CA'
        }
    }
    It 'ties the leftover CDP and KRA objects to a CA by its directory name too, and escapes the names in the paths it reports' {
        $f = @(InModuleScope MspkiHealthCheck -Parameters @{ Pks = $script:Pks } {
            param($Pks)
            $info = [pscustomobject]@{ Subject = 'CN=Example, Sub+CA'; NotAfter = '2020-01-01T00:00:00Z' }
            $inv = [pscustomobject]@{
                CACertificates = @([pscustomobject]@{ CAName = 'Example, Sub+CA'; Thumbprint = 'A1B2'; InAIA = $true; InNTAuth = $false; InCertificationAuthorities = $true; Info = $info })
                CdpObjects     = @([pscustomobject]@{ CAName = 'Example!002c Sub!002bCA'; Name = 'Example!002c Sub!002bCA'; HostName = 'SUB-CA01'; DistinguishedName = "CN=Example!002c Sub!002bCA,CN=SUB-CA01,CN=CDP,$Pks" })
                Kra            = @([pscustomobject]@{ Name = 'Example!002c Sub!002bCA'; DistinguishedName = "CN=Example!002c Sub!002bCA,CN=KRA,$Pks"; Certificates = @() })
            }
            $ca = [pscustomobject]@{ Name = 'Example, Sub+CA'; CommonName = 'Example!002c Sub!002bCA'; DisplayName = 'Example, Sub+CA'; DnsHostName = 'sub-ca01.corp.example.test'
                DistinguishedName = "CN=Example!002c Sub!002bCA,CN=Enrollment Services,$Pks" }
            Get-MspkiCaLeftoverFinding -CA $ca -Inventory $inv -Now ([datetime]'2026-12-09')
        })
        $kinds = @($f | ForEach-Object { @(@($_.Evidence) | Where-Object { $_ -like 'Leftover kind: *' })[0] })
        $kinds | Should -Contain 'Leftover kind: CDP'
        $kinds | Should -Contain 'Leftover kind: KRA'
        $aia = @($f | Where-Object { @($_.Evidence) -contains 'Leftover kind: AIA' })[0]
        $aia.Target | Should -Be ('CN=Example!002c Sub!002bCA,CN=AIA,{0}' -f $script:Pks)
        $aia.RelatedCA | Should -Be 'Example, Sub+CA'
        $root = @($f | Where-Object { @($_.Evidence) -contains 'Leftover kind: Root' })[0]
        $root.Target | Should -Be ('CN=Example!002c Sub!002bCA,CN=Certification Authorities,{0}' -f $script:Pks)
    }
    It 'escapes a CA name with a comma in a reported path when the CA has no separate directory name' {
        $f = @(InModuleScope MspkiHealthCheck -Parameters @{ Pks = $script:Pks } {
            param($Pks)
            $info = [pscustomobject]@{ Subject = 'CN=x'; NotAfter = '2020-01-01T00:00:00Z' }
            $inv = [pscustomobject]@{ CACertificates = @([pscustomobject]@{ CAName = 'Example, Sub+CA'; Thumbprint = 'A1B2'; InAIA = $true; Info = $info }); CdpObjects = @(); Kra = @() }
            $ca = [pscustomobject]@{ Name = 'Example, Sub+CA'; CommonName = 'Example, Sub+CA'; DnsHostName = 'sub-ca01.corp.example.test'; DistinguishedName = "CN=Example\, Sub\+CA,CN=Enrollment Services,$Pks" }
            Get-MspkiCaLeftoverFinding -CA $ca -Inventory $inv -Now ([datetime]'2026-12-09')
        })
        @($f)[0].Target | Should -Be ('CN=Example\, Sub\+CA,CN=AIA,{0}' -f $script:Pks)
    }
}

Describe 'D60 / C3-05: the offer fills a CA name with a comma or a plus sign' {
    It 'fills -CAName of <_> from a CA name with a comma and a plus sign' -ForEach @('RP-38', 'RP-39', 'RP-40') {
        $e = & $script:Entry $_
        $rule = @(@($e.Parameters) | Where-Object { $_.Name -eq 'CAName' })[0].FillFrom
        InModuleScope MspkiHealthCheck -Parameters @{ R = $rule } {
            param($R)
            $f = [pscustomobject]@{ RelatedCA = 'Example, Sub+CA'; Target = 'x'; Message = 'm' }
            Get-MspkiFixScriptFill -Finding $f -Rule $R | Should -Be 'Example, Sub+CA'
        }
    }
    It 'fills -HostName of RP-39 from a CDP path whose CA name holds an escaped comma' {
        $rule = @(@((& $script:Entry 'RP-39').Parameters) | Where-Object { $_.Name -eq 'HostName' })[0].FillFrom
        InModuleScope MspkiHealthCheck -Parameters @{ R = $rule; Pks = $script:Pks } {
            param($R, $Pks)
            $f = [pscustomobject]@{ RelatedCA = 'Example, Sub+CA'; Target = "CN=Example\, Sub\+CA,CN=SUB-CA01,CN=CDP,$Pks"; Message = 'm' }
            Get-MspkiFixScriptFill -Finding $f -Rule $R | Should -Be 'SUB-CA01'
        }
    }
}

Describe 'D60 / C3-04, C3-05: the script texts of RP-38, RP-39, RP-40' {
    It '<_> escapes every CA name in every directory path (RFC 4514) and finds the CA by display name or directory name' -ForEach @('RP-38', 'RP-39', 'RP-40') {
        $s = [string](& $script:Entry $_).Script
        $s | Should -Match 'function ConvertTo-RdnValue'
        $s | Should -Match 'function ConvertTo-FilterValue'
        $s | Should -Match '\(\|\(cn=\{0\}\)\(displayName=\{0\}\)\)'
        # No path is built from the raw parameter any more.
        $s | Should -Not -Match "'CN=\{0\},[^']*' -f \`$CAName"
        $s | Should -Not -Match "-f \`$CAName, \`$pks"
        $s | Should -Not -MatchExactly "'LDAP://' \+ \`$(dn|es|parent)"
    }
    It '<_> keeps every value and the security descriptor for the undo, and names what no undo can give back before it changes anything' -ForEach @('RP-38', 'RP-39', 'RP-40') {
        $s = [string](& $script:Entry $_).Script
        $s | Should -Match 'function Get-UndoRecord'
        $s | Should -Match 'Export-Clixml'
        $s | Should -Match 'SetSecurityDescriptorSddlForm'
        $s | Should -Match "objectGUID\s*=\s*'"
        $s | Should -Match 'Undo cannot restore: '
        $s | Should -Match 'they are of a kind the undo cannot write back'
        # The names come before the change.
        $s.IndexOf('Undo cannot restore: ') | Should -BeLessThan $s.IndexOf('.DeleteTree()')
        $s.IndexOf('Export-Clixml') | Should -BeLessThan $s.IndexOf('.DeleteTree()')
        # The old undo that put back the byte values only is gone.
        $s | Should -Not -Match 'ByteAttributes'
    }
    It '<_> says on the confirmation sheet what the undo restores and what it cannot' -ForEach @('RP-38', 'RP-39', 'RP-40') {
        $u = [string](& $script:Entry $_).HowToUndo
        $u | Should -Match 'every value'
        $u | Should -Match 'owner, group and access list'
        $u | Should -Match 'GUID'
        $u | Should -Not -Match 're-creates the object with every value it had\.$'
    }
    It 'RP-39 keeps the host container for the undo when it removes it' {
        $s = [string](& $script:Entry 'RP-39').Script
        $s | Should -Match 'Get-UndoRecord \$hc '
    }
}
