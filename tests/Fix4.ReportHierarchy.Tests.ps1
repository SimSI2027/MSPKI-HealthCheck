# FIX-4 D1: report.html shows every CA under its root (one block per trust anchor), from the hierarchy results.json already carries
# (Inventory.Hierarchy, src/Model/Hierarchy.ps1), in the report's existing style. Generic names only.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $node = { param($k, $name, $kind, $text, $depth, $parent, $ent, $off, $days)
        [pscustomobject]@{ Key = $k; Name = $name; Subject = "CN=$name"; Kind = $kind; KindText = $text; Enterprise = $ent; ExpectedOff = $off; CAName = $(if ($ent) { $name } else { '' })
            Config = ''; Host = ''; Depth = $depth; ParentKey = $parent; IssuerName = ''; IssuerConfirmed = ($depth -gt 0); CertificateFound = $true; Thumbprint = ''
            SubjectKeyId = ''; NotBefore = '2026-01-01T00:00:00Z'; NotAfter = '2036-01-01T00:00:00Z'; DaysLeft = $days; KeyText = 'RSA 4096'; Generations = 1; Children = 0 } }
    $h1 = [pscustomobject]@{ Root = 'Example-Root-CA'; RootKind = 'EnterpriseRoot'; Offline = $false; EnterpriseCAs = 2; Nodes = @(
            (& $node 'r1' 'Example-Root-CA' 'EnterpriseRoot' 'Enterprise root CA' 0 '' $true $false 1600),
            (& $node 's1' 'Example-Sub-CA' 'EnterpriseSubordinate' 'Enterprise subordinate CA' 1 'r1' $true $false 600)) }
    $h2 = [pscustomobject]@{ Root = 'Example-Root-CA2'; RootKind = 'OfflineRoot'; Offline = $true; EnterpriseCAs = 1; Nodes = @(
            (& $node 'r2' 'Example-Root-CA2' 'OfflineRoot' 'Offline root CA' 0 '' $false $true 7300),
            (& $node 's2' 'Example-Sub-CA2' 'EnterpriseSubordinate' 'Enterprise subordinate CA' 1 'r2' $true $false 3650)) }
    $script:Inv = [pscustomobject]@{ EnterpriseCAs = @(); CACertificates = @(); Hierarchy = [pscustomobject]@{ SchemaVersion = 1; Hierarchies = @($h1, $h2); Counts = [pscustomobject]@{ Hierarchies = 2; CAs = 4; EnterpriseCAs = 3; OfflineRoots = 1; UnknownIssuers = 0 } } }
    $script:Ri = [pscustomobject]@{ Forest = 'corp.example.test'; Domain = 'corp.example.test'; UserContext = 'CORP\std-user'; Computer = 'web01'; StartTime = '2026-12-01T00:00:00Z'; Completed = $true }
    $f = [pscustomobject]@{ Id = 'F1'; Status = 'Warning'; StatusCode = 'NOT_CONFIGURED'; Category = 'CA'; Target = 'Example-Sub-CA'; RelatedCA = 'Example-Sub-CA'; Message = 'CA auditing is off on Example-Sub-CA.'; Confidence = 'Confirmed'; Sources = @('CA'); Evidence = @(); Severity = 'Medium' }
    $script:Html = InModuleScope MspkiHealthCheck -Parameters @{ R = $script:Ri; I = $script:Inv; F = @($f) } { param($R, $I, $F) Get-MspkiReportHtml -RunInfo $R -Inventory $I -Findings $F -ExitCode 3 }
}

Describe 'D1: the CA hierarchy in report.html' {
    It 'has a hierarchy block with one group per root, in the CAs and templates section' {
        $script:Html | Should -Match 'id="ca-hierarchy"'
        $i = $script:Html.IndexOf('id="ca-hierarchy"'); $j = $script:Html.IndexOf('id="template-matrix"')
        ($j -ge 0 -and $i -gt $j) | Should -BeTrue
        ([regex]::Matches($script:Html, 'class="hier-root"')).Count | Should -Be 2
        $script:Html | Should -Match '2 hierarchies'
    }
    It 'puts each CA under its own root (nesting from the hierarchy data, not a flat list)' {
        $b = $script:Html.Substring($script:Html.IndexOf('id="ca-hierarchy"'))
        $r1 = $b.IndexOf('Example-Root-CA<'); $s1 = $b.IndexOf('Example-Sub-CA<'); $r2 = $b.IndexOf('Example-Root-CA2<'); $s2 = $b.IndexOf('Example-Sub-CA2<')
        ($r1 -ge 0 -and $s1 -gt $r1 -and $r2 -gt $s1 -and $s2 -gt $r2) | Should -BeTrue
        $b | Should -Match '<li class="hier-ca" data-depth="1"[^>]*>\s*<span class="hier-name">Example-Sub-CA</span>'
        $b | Should -Match '<li class="hier-ca" data-depth="0"[^>]*>\s*<span class="hier-name">Example-Root-CA2</span>'
    }
    It 'says an offline root is expected to be off, and shows type, validity and the worst finding of each CA' {
        $b = $script:Html.Substring($script:Html.IndexOf('id="ca-hierarchy"'))
        $b | Should -Match 'Offline root CA[^<]*expected to be off'
        $b | Should -Match 'Enterprise subordinate CA'
        $b | Should -Match 'valid to 2036-01-01'
        $b | Should -Match '(?s)Example-Sub-CA</span>.*?Warning'
    }
}
