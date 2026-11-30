# GUI-1 (B1, SCENARIOS B2-01): every CA under its root. Before this model existed the product listed the Enterprise CAs as siblings and
# put an offline root under "seen only in AD"; nothing counted the hierarchies. Example names only (docs/NAMING.md).

BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '..\src\MspkiHealthCheck.psd1') -Force
    $script:cert = {
        param([string]$Cn, [string]$Role, [string]$Ski, [string]$Aki = '', [string]$CaName = '', [string]$IssuerCn = '', [string]$Lifecycle = 'Current', [int]$Days = 900, [string]$Dc = ', DC=corp, DC=example, DC=test')
        $subject = 'CN=' + $Cn + $Dc
        $issuer = $(if ($IssuerCn) { 'CN=' + $IssuerCn + $Dc } else { $subject })
        [pscustomobject]@{
            Thumbprint = ('AA' + $Ski).PadRight(40, '0').Substring(0, 40); CAName = $CaName; Role = $Role; Lifecycle = $Lifecycle; Leftover = $false; Generation = 'V0.0'
            Info = [pscustomobject]@{ Subject = $subject; Issuer = $issuer; SubjectKeyId = $Ski; AuthorityKeyId = $Aki; SelfIssued = (-not $IssuerCn); IsCA = $true
                NotBefore = '2026-01-01T00:00:00Z'; NotAfter = '2031-01-01T00:00:00Z'; DaysLeft = $Days; KeyAlgorithm = 'RSA'; KeySize = 4096; SignatureAlgorithm = 'sha256RSA'; Thumbprint = ('AA' + $Ski).PadRight(40, '0').Substring(0, 40) }
        }
    }
    $script:ca = {
        param([string]$Name, [string]$HostName, [string]$Type = 'Enterprise Subordinate CA', [string]$Parent = '')
        [pscustomobject]@{ Name = $Name; CommonName = $Name; DnsHostName = $HostName; Config = ('{0}\{1}' -f $HostName, $Name); Templates = @('User')
            Properties = [pscustomobject]@{ CATypeName = $Type; ParentCA = $Parent } }
    }
    $script:twoHierarchies = {
        [pscustomobject]@{
            EnterpriseCAs = @(
                (& $script:ca 'Example-Root-CA' 'root-ca01.corp.example.test' 'Enterprise Root CA'),
                (& $script:ca 'Example-Sub-CA' 'sub-ca01.corp.example.test'),
                (& $script:ca 'Example-Sub-CA2' 'sub-ca02.corp.example.test'))
            CACertificates = @(
                (& $script:cert 'Example-Sub-CA2' 'EnterpriseSubordinate' '2222' '2000' 'Example-Sub-CA2' 'Example-Root-CA2'),
                (& $script:cert 'Example-Root-CA' 'EnterpriseRoot' '1000' '' 'Example-Root-CA'),
                (& $script:cert 'Example-Sub-CA' 'EnterpriseSubordinate' '1111' '1000' 'Example-Sub-CA' 'Example-Root-CA'),
                (& $script:cert 'Example-Root-CA2' 'StandaloneRoot' '2000' '' '' '' 'Current' 7000 ''))
        }
    }
    $script:h = { param($Inventory) Get-MspkiCaHierarchy -Inventory $Inventory }
}

Describe 'Get-MspkiCaHierarchy (B2-01: every CA under its root)' {
    It 'gives one hierarchy per root and puts each CA under the CA that signed it' {
        $r = & $script:h (& $script:twoHierarchies)
        $r.Counts.Hierarchies | Should -Be 2
        $r.Counts.CAs | Should -Be 4
        @($r.Hierarchies | ForEach-Object { $_.Root }) | Should -Be @('Example-Root-CA', 'Example-Root-CA2')
        $h1 = $r.Hierarchies[0]; $h2 = $r.Hierarchies[1]
        @($h1.Nodes | ForEach-Object { '{0}:{1}' -f $_.Depth, $_.Name }) | Should -Be @('0:Example-Root-CA', '1:Example-Sub-CA')
        @($h2.Nodes | ForEach-Object { '{0}:{1}' -f $_.Depth, $_.Name }) | Should -Be @('0:Example-Root-CA2', '1:Example-Sub-CA2')
        $h2.Nodes[1].ParentKey | Should -Be $h2.Nodes[0].Key
        $h2.Nodes[1].IssuerConfirmed | Should -BeTrue
        $h2.Nodes[1].IssuerName | Should -Be 'Example-Root-CA2'
    }

    It 'calls a root with a certificate in AD and no Enterprise CA object an offline root that is expected to be off' {
        $r = & $script:h (& $script:twoHierarchies)
        $root = $r.Hierarchies[1].Nodes[0]
        $root.Kind | Should -Be 'OfflineRoot'
        $root.KindText | Should -Be 'Offline root CA'
        $root.Enterprise | Should -BeFalse
        $root.ExpectedOff | Should -BeTrue
        $r.Hierarchies[1].Offline | Should -BeTrue
        $r.Counts.OfflineRoots | Should -Be 1
        # The online Enterprise root is not "expected to be off".
        $r.Hierarchies[0].Nodes[0].Kind | Should -Be 'EnterpriseRoot'
        $r.Hierarchies[0].Nodes[0].ExpectedOff | Should -BeFalse
        $r.Hierarchies[0].Nodes[0].Host | Should -Be 'root-ca01.corp.example.test'
    }

    It 'carries the type, the validity and the key of the current generation' {
        $inv = & $script:twoHierarchies
        $inv.CACertificates += (& $script:cert 'Example-Sub-CA' 'EnterpriseSubordinate' '1110' '1000' 'Example-Sub-CA' 'Example-Root-CA' 'Historical' -20)
        $r = & $script:h $inv
        $n = @($r.Hierarchies[0].Nodes | Where-Object { $_.Name -eq 'Example-Sub-CA' })[0]
        $n.KindText | Should -Be 'Enterprise subordinate CA'
        $n.SubjectKeyId | Should -Be '1111'
        $n.NotAfter | Should -Be '2031-01-01T00:00:00Z'
        $n.DaysLeft | Should -Be 900
        $n.KeyText | Should -Be 'RSA 4096, sha256RSA'
        $n.Generations | Should -Be 2
    }

    It 'links by issuer name when there is no authority key identifier, and says the issuer is not confirmed' {
        $inv = [pscustomobject]@{
            EnterpriseCAs = @((& $script:ca 'Example-Sub-CA' 'sub-ca01.corp.example.test'))
            CACertificates = @((& $script:cert 'Example-Root-CA' 'StandaloneRoot' '1000'), (& $script:cert 'Example-Sub-CA' 'EnterpriseSubordinate' '1111' '' 'Example-Sub-CA' 'Example-Root-CA'))
        }
        $r = & $script:h $inv
        $r.Counts.Hierarchies | Should -Be 1
        $n = $r.Hierarchies[0].Nodes[1]
        $n.Name | Should -Be 'Example-Sub-CA'
        $n.IssuerConfirmed | Should -BeFalse
    }

    It 'heads a block with "issuer not found" when the issuer certificate is not in the run' {
        $inv = [pscustomobject]@{
            EnterpriseCAs = @((& $script:ca 'Example-Sub-CA' 'sub-ca01.corp.example.test'))
            CACertificates = @((& $script:cert 'Example-Sub-CA' 'EnterpriseSubordinate' '1111' '9999' 'Example-Sub-CA' 'Example-Old-Root'))
        }
        $r = & $script:h $inv
        $r.Counts.Hierarchies | Should -Be 1
        $r.Counts.UnknownIssuers | Should -Be 1
        $r.Hierarchies[0].Nodes[0].Kind | Should -Be 'UnknownIssuer'
        $r.Hierarchies[0].Nodes[0].Name | Should -Be 'Example-Old-Root'
        $r.Hierarchies[0].Nodes[0].ExpectedOff | Should -BeFalse
        $r.Hierarchies[0].Nodes[1].Name | Should -Be 'Example-Sub-CA'
        $r.Hierarchies[0].Nodes[1].Depth | Should -Be 1
    }

    It 'keeps an Enterprise CA whose certificate was not read, under the parent its own properties name' {
        $inv = [pscustomobject]@{
            EnterpriseCAs = @((& $script:ca 'Example-Root-CA' 'root-ca01.corp.example.test' 'Enterprise Root CA'), (& $script:ca 'Example-Sub-CA' 'sub-ca01.corp.example.test' 'Enterprise Subordinate CA' 'root-ca01.corp.example.test\Example-Root-CA'))
            CACertificates = @((& $script:cert 'Example-Root-CA' 'EnterpriseRoot' '1000' '' 'Example-Root-CA'))
        }
        $r = & $script:h $inv
        $r.Counts.Hierarchies | Should -Be 1
        $n = $r.Hierarchies[0].Nodes[1]
        $n.Name | Should -Be 'Example-Sub-CA'
        $n.CertificateFound | Should -BeFalse
        $n.IssuerConfirmed | Should -BeFalse
    }

    It 'treats a certificate that is its own issuer as a root when the self-issued flag is missing (older results files)' {
        $root = & $script:cert 'Example-Root-CA' 'StandaloneRoot' ''
        $root.Info.PSObject.Properties.Remove('SelfIssued'); $root.Info.PSObject.Properties.Remove('SubjectKeyId'); $root.Info.PSObject.Properties.Remove('AuthorityKeyId')
        $inv = [pscustomobject]@{
            EnterpriseCAs = @((& $script:ca 'Example-Sub-CA' 'sub-ca01.corp.example.test'))
            CACertificates = @($root, (& $script:cert 'Example-Sub-CA' 'EnterpriseSubordinate' '' '' 'Example-Sub-CA' 'Example-Root-CA'))
        }
        $r = & $script:h $inv
        $r.Counts.Hierarchies | Should -Be 1
        $r.Counts.UnknownIssuers | Should -Be 0
        $r.Hierarchies[0].Nodes[0].Kind | Should -Be 'OfflineRoot'
        $r.Hierarchies[0].Nodes[1].Name | Should -Be 'Example-Sub-CA'
    }

    It 'says why there is no issuer: the CA''s certificate was not read, or it names an issuer that is not in the run' {
        $inv = [pscustomobject]@{ EnterpriseCAs = @((& $script:ca 'Example-Sub-CA' 'sub-ca01.corp.example.test' '')); CACertificates = @() }
        $r = & $script:h $inv
        $r.Hierarchies[0].Nodes[0].Kind | Should -Be 'UnknownIssuer'
        $r.Hierarchies[0].Nodes[0].Reason | Should -Be 'CertificateNotRead'
        $r.Hierarchies[0].Nodes[0].Name | Should -Be 'Issuer not known'
        $inv2 = [pscustomobject]@{
            EnterpriseCAs = @((& $script:ca 'Example-Sub-CA' 'sub-ca01.corp.example.test'))
            CACertificates = @((& $script:cert 'Example-Sub-CA' 'EnterpriseSubordinate' '1111' '9999' 'Example-Sub-CA' 'Example-Old-Root'))
        }
        (& $script:h $inv2).Hierarchies[0].Nodes[0].Reason | Should -Be 'IssuerNotFound'
    }

    It 'groups the CAs of the discovery tree under their roots when the forest has two or more hierarchies' {
        $tree = Get-MspkiDiscoveryTree -Inventory (& $script:twoHierarchies) -Findings @()
        $groups = @($tree.Children | Where-Object { $_.Type -eq 'Group' -and $_.Label -like 'Hierarchy *' })
        $groups.Count | Should -Be 2
        $groups[0].Label | Should -Be 'Hierarchy 1 of 2: Example-Root-CA (Enterprise root CA)'
        $groups[1].Label | Should -Be 'Hierarchy 2 of 2: Example-Root-CA2 (offline root CA, expected to be off)'
        @($groups[0].Children | ForEach-Object { $_.Type + ':' + $_.Label }) | Should -Be @('CA:Example-Root-CA', 'CA:Example-Sub-CA')
        # The offline root is at the top of its own hierarchy (its certificate from AD), not in a "seen only in AD" group.
        $groups[1].Children[0].Type | Should -Be 'Certificate'
        $groups[1].Children[0].Detail[0] | Should -Be 'Subject: CN=Example-Root-CA2'
        $groups[1].Children[1].Label | Should -Be 'Example-Sub-CA2'
        @($tree.Children | Where-Object { $_.Type -eq 'CA' }).Count | Should -Be 0
        @($tree.Children | Where-Object { $_.Label -like 'CA certificates seen only in AD*' }).Count | Should -Be 0
    }

    It 'leaves the discovery tree of a single hierarchy as it was' {
        $inv = [pscustomobject]@{
            EnterpriseCAs = @((& $script:ca 'Example-Root-CA' 'root-ca01.corp.example.test' 'Enterprise Root CA'), (& $script:ca 'Example-Sub-CA' 'sub-ca01.corp.example.test'))
            CACertificates = @((& $script:cert 'Example-Root-CA' 'EnterpriseRoot' '1000' '' 'Example-Root-CA'), (& $script:cert 'Example-Sub-CA' 'EnterpriseSubordinate' '1111' '1000' 'Example-Sub-CA' 'Example-Root-CA'))
        }
        $tree = Get-MspkiDiscoveryTree -Inventory $inv -Findings @()
        @($tree.Children | Where-Object { $_.Type -eq 'CA' } | ForEach-Object { $_.Label }) | Should -Be @('Example-Root-CA', 'Example-Sub-CA')
        @($tree.Children | Where-Object { $_.Label -like 'Hierarchy *' }).Count | Should -Be 0
    }

    It 'returns an empty model for no inventory and for no CA' {
        (& $script:h $null).Counts.Hierarchies | Should -Be 0
        (& $script:h ([pscustomobject]@{ EnterpriseCAs = @(); CACertificates = @() })).Counts.CAs | Should -Be 0
    }

    It 'orders three levels depth first and counts every level' {
        $inv = [pscustomobject]@{
            EnterpriseCAs = @((& $script:ca 'Example-Issuing-B' 'b.corp.example.test'), (& $script:ca 'Example-Issuing-A' 'a.corp.example.test'))
            CACertificates = @(
                (& $script:cert 'Example-Issuing-B' 'EnterpriseSubordinate' '3002' '3000' 'Example-Issuing-B' 'Example-Policy-CA'),
                (& $script:cert 'Example-Issuing-A' 'EnterpriseSubordinate' '3001' '3000' 'Example-Issuing-A' 'Example-Policy-CA'),
                (& $script:cert 'Example-Policy-CA' 'StandaloneSubordinate' '3000' '1000' '' 'Example-Root-CA'),
                (& $script:cert 'Example-Root-CA' 'StandaloneRoot' '1000'))
        }
        $r = & $script:h $inv
        @($r.Hierarchies[0].Nodes | ForEach-Object { '{0}:{1}' -f $_.Depth, $_.Name }) | Should -Be @('0:Example-Root-CA', '1:Example-Policy-CA', '2:Example-Issuing-A', '2:Example-Issuing-B')
        $r.Hierarchies[0].Nodes[1].KindText | Should -Be 'Standalone subordinate CA'
        $r.Hierarchies[0].Nodes[0].Children | Should -Be 1
        $r.Hierarchies[0].Nodes[1].Children | Should -Be 2
    }
}
