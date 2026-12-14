# FIX-4 of 2026-12-14 (CHECK-4 C4-08): the import of a results file from an offline root accepts a genuine one. The file is made here the way the
# product makes it: real certificates (DER, with and without the template extension), this computer's stores read by the product's own analysis without
# a directory, its own certificate list, its own results.json writer. Until now the list held only certificates with a template extension, which a
# standalone root's certificate does not have, so every genuine file was refused. The refusals that must hold are tested on the same real file.
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    . (Join-Path $PSScriptRoot 'MigrationFixture.ps1')
    $script:cRoot = New-TestCertificate -Subject 'CN=Example Root CA, DC=example, DC=test'
    $script:cOther = New-TestCertificate -Subject 'CN=Example Foreign Root, DC=example, DC=test'
    $script:cSame = New-TestCertificate -Subject 'CN=Example Root CA, DC=example, DC=test'
    $script:cSub = New-TestCertificate -Subject 'CN=Example Issuing CA, DC=example, DC=test' -Signer $script:cRoot.Full -WithAki
    $script:cSelf = New-TestCertificate -Subject 'CN=rootca01' -IsCA $false
    # The run on the domain side: the same synthetic run, its offline root being the real certificate above.
    $script:RunFor = { param($Cert = $script:cRoot.Public)
        $tp = $Cert.Thumbprint
        $r = & $script:NewRun
        foreach ($n in @($r.Inventory.Hierarchy.Hierarchies[0].Nodes | Where-Object Kind -eq 'OfflineRoot')) { $n.Thumbprint = $tp }
        foreach ($e in @($r.Graph.Entities | Where-Object { $_.Id -eq ('cacert:' + $script:TpRoot.ToLowerInvariant()) })) { $e.Id = 'cacert:' + $tp.ToLowerInvariant(); $e.Properties.Subject = $Cert.Subject }
        return $r
    }
    # A results file written by the product on a computer without a directory: $My = its machine store, $Trusted = its trusted roots.
    $script:FileOf = {
        param([object[]]$My = @($script:cRoot.Public), [object[]]$Trusted = @($script:cRoot.Public), [string]$Computer = 'ROOTCA01', [object[]]$User = @())
        $p = Join-Path $TestDrive ('real-{0}.json' -f [guid]::NewGuid().ToString('N'))
        $script:LastFindings = InModuleScope MspkiHealthCheck -Parameters @{ My = $My; Trusted = $Trusted; User = $User; Computer = $Computer; P = $p; N = $script:Now } {
            param($My, $Trusted, $User, $Computer, $P, $N)
            Reset-MspkiEntityGraph
            Mock Read-MspkiLocalStore {
                $c = $(if ($Name -eq 'My' -and $Location -eq 'LocalMachine') { $My } elseif ($Name -eq 'My') { $User } elseif ($Name -eq 'Root') { $Trusted } else { @() })
                [pscustomobject]@{ Store = ('Cert:\{0}\{1}' -f $Location, $Name); Certificates = @($c); Error = $null }
            }
            Mock Get-MspkiEnterpriseStoreThumbprint { [pscustomobject]@{ Store = $Name; Thumbprints = @(); Exists = $false; Error = $null } }
            Mock Get-MspkiLifecycleEvent { [pscustomobject]@{ Events = @(); Logs = @([pscustomobject]@{ Name = 'Lifecycle-System'; Read = $true; Count = 0; Error = $null }) } }
            Mock Get-MspkiEnrollmentEvent { [pscustomobject]@{ Events = @(); Read = $true; Error = $null } }
            Mock Get-MspkiEnrollmentPolicyState { [pscustomobject]@{ TemplateCache = @(); AutoEnrollment = @(); RdpTemplate = [pscustomobject]@{ Path = 'HKLM\y'; Template = ''; Error = $null } } }
            $inv = [pscustomobject]@{ AdRead = $false; Templates = @(); CACertificates = @(); EnterpriseCAs = @() }
            $f = @(Invoke-MspkiLocalEvidenceAnalysis -Inventory $inv)
            $g = Get-MspkiEntityGraphExport
            $inv | Add-Member -NotePropertyName LocalCertificates -NotePropertyValue (Get-MspkiLocalCertificateList -Graph $g)
            $ri = [pscustomobject]@{ ComputerName = $Computer; StartedUtc = $N.AddDays(-3).ToString('yyyy-MM-ddTHH:mm:ssZ'); OSVersion = '10.0.20348.0'; ToolVersion = '0.1.0'; IsAdmin = $true; UserContext = ($Computer + '\Administrator') }
            Set-MspkiOutputFolder -Path (Split-Path -Parent $P)
            [void](Export-MspkiJson -Path $P -RunInfo $ri -Inventory $inv -Findings $f -ExitCode 3 -Graph $g)
            , $f
        }
        return $p
    }
    $script:Imp = { param([string]$Path, $Run = (& $script:RunFor))
        InModuleScope MspkiHealthCheck -Parameters @{ P = $Path; R = $Run; N = $script:Now } { param($P, $R, $N) Import-MspkiOfflineRootEvidence -Path $P -Results $R -Now $N } }
    $script:Edit = { param([string]$Path, [scriptblock]$Change) $t = [IO.File]::ReadAllText($Path); $n = & $Change $t; $n | Should -Not -BeExactly $t -Because 'the edit must change the file'; [IO.File]::WriteAllText($Path, $n, (New-Object Text.UTF8Encoding($false))); return $Path }
}

Describe 'C4-08: a genuine results file from an offline root is accepted' {
    It 'the root''s own certificate has no template extension, as a standalone root''s has not' {
        InModuleScope MspkiHealthCheck -Parameters @{ C = $script:cRoot.Public } { param($C) $i = ConvertTo-MspkiLocalCertificateInfo -Certificate $C; $i.TemplateOid | Should -BeNullOrEmpty; $i.TemplateName | Should -BeNullOrEmpty; $i.IsCA | Should -BeTrue }
    }
    It 'the file lists the root''s certificate from the machine store, named for what it is, and the import accepts it' {
        $p = & $script:FileOf
        $doc = InModuleScope MspkiHealthCheck -Parameters @{ P = $p } { param($P) Read-MspkiResultsJson -Path $P }
        $row = @($doc.Inventory.LocalCertificates.Rows | Where-Object { $_.Thumbprint -eq $script:cRoot.Public.Thumbprint })
        $row.Count | Should -Be 1
        $row[0].Stores | Should -BeExactly 'Cert:\LocalMachine\My'
        $row[0].Template | Should -BeNullOrEmpty
        $row[0].Origin | Should -Match 'certification authority'
        $e = & $script:Imp $p
        $e.State | Should -Be 'Accepted' -Because $e.Reason
        $e.Root | Should -Be 'Example Root CA'; $e.SourceComputer | Should -Be 'ROOTCA01'; $e.Stale | Should -BeFalse
    }
    It 'the plan for the root then names the computer its key lives on' {
        $e = & $script:Imp (& $script:FileOf)
        $plan = InModuleScope MspkiHealthCheck -Parameters @{ R = (& $script:RunFor); E = $e; N = $script:Now } { param($R, $E, $N) New-MspkiMigrationPlan -Results $R -Server 'Example Root CA' -OfflineRootEvidence $E -Now $N }
        $h = @($plan.Plans[0].Facts | Where-Object Id -eq 'ca.host')[0]
        $h.State | Should -Be 'Confirmed'; $h.Value | Should -Be 'ROOTCA01'
    }
    It 'the run on the root gets no new warning from it: its certificate is a fact, not a fault' {
        [void](& $script:FileOf)
        @($script:LastFindings | Where-Object { $_.Status -in @('Warning', 'Fail', 'Error') }).Count | Should -Be 0
        ($script:LastFindings | ForEach-Object { $_.Evidence }) -join "`n" | Should -Match 'Certificate of a certification authority on this computer: CN=Example Root CA'
    }
    It 'only a CA''s own self-signed certificate in the machine store is added: not a self-signed server certificate, not one in the user''s store' {
        $p = & $script:FileOf -My @($script:cSelf.Public, $script:cRoot.Public) -User @($script:cOther.Public)
        $doc = InModuleScope MspkiHealthCheck -Parameters @{ P = $p } { param($P) Read-MspkiResultsJson -Path $P }
        @($doc.Inventory.LocalCertificates.Rows | ForEach-Object Thumbprint) | Should -Be @($script:cRoot.Public.Thumbprint)
    }
}

Describe 'C4-08: the refusals still hold, on files the product really writes' {
    It 'foreign: a computer that only trusts the root' {
        $e = & $script:Imp (& $script:FileOf -My @($script:cSelf.Public) -Computer 'WS01')
        $e.State | Should -Be 'Foreign'; $e.Reason | Should -Match 'WS01'
    }
    It 'foreign: another root, also one that carries the same name with another key' {
        (& $script:Imp (& $script:FileOf -My @($script:cOther.Public) -Computer 'ROOTX')).State | Should -Be 'Foreign'
        (& $script:Imp (& $script:FileOf -My @($script:cSame.Public) -Computer 'ROOTY')).State | Should -Be 'Foreign'
    }
    It 'edited: the certificate''s number, its store, the schema or the computer''s name' {
        $tp = $script:cRoot.Public.Thumbprint
        (& $script:Imp (& $script:Edit (& $script:FileOf) { param($t) $t.Replace($tp, ('E' * 40)) })).State | Should -Be 'Foreign'
        (& $script:Imp (& $script:Edit (& $script:FileOf) { param($t) $t.Replace('Cert:\\LocalMachine\\My', 'Cert:\\LocalMachine\\Root') })).State | Should -Be 'Foreign'
        (& $script:Imp (& $script:Edit (& $script:FileOf) { param($t) $t.Replace('mspki-healthcheck/', 'other-tool/') })).State | Should -Be 'Unreadable'
        (& $script:Imp (& $script:Edit (& $script:FileOf) { param($t) $t.Replace('"ROOTCA01"', '""') })).State | Should -Be 'Unreadable'
    }
    It 'edited: the root''s number written over another certificate''s line (the line then names another certificate)' {
        $p = & $script:FileOf -My @($script:cOther.Public) -Computer 'WS03'
        $e = & $script:Imp (& $script:Edit $p { param($t) $t.Replace($script:cOther.Public.Thumbprint, $script:cRoot.Public.Thumbprint) })
        $e.State | Should -Be 'Foreign'; $e.Reason | Should -Match 'names another certificate|does not match'
    }
    It 'truncated: cut at a quarter, a half and one character before the end' {
        $t = [IO.File]::ReadAllText((& $script:FileOf))
        foreach ($n in [int]($t.Length / 4), [int]($t.Length / 2), ($t.TrimEnd().Length - 1)) {
            $p = Join-Path $TestDrive ('cut-{0}.json' -f $n); [IO.File]::WriteAllText($p, $t.Substring(0, $n))
            (& $script:Imp $p).State | Should -Be 'Unreadable' -Because "cut at $n"
        }
    }
}