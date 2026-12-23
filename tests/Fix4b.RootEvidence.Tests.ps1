# FIX-4 of 2026-12-14 (CHECK-4 C4-08): the import of a results file from an offline root accepts a genuine one. The file is made here the way the
# product makes it: real certificates (DER, with and without the template extension), this computer's stores read by the product's own analysis without
# a directory, its own certificate list, its own results.json writer. Until now the list held only certificates with a template extension, which a
# standalone root's certificate does not have, so every genuine file was refused. The refusals that must hold are tested on the same real file.
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    . (Join-Path $PSScriptRoot 'MigrationFixture.ps1')
    # FIX-4C (C4B-06): both sides are written by the product's own functions (tests\MigrationRealFiles.ps1): the domain-side run is no longer
    # the synthetic run, whose offline root carried a CA name that real results never have.
    . (Join-Path $PSScriptRoot 'MigrationRealFiles.ps1')
    $script:Run = & $script:RealRunOf
    $script:RunFor = { return $script:Run }
    $script:Imp = { param([string]$Path, $Run = $script:Run)
        InModuleScope MspkiHealthCheck -Parameters @{ P = $Path; R = $Run; N = $script:Now } { param($P, $R, $N) Import-MspkiOfflineRootEvidence -Path $P -Results $R -Now $N } }
}

Describe 'C4B-06: the domain-side run has the shape of real results' {
    It 'two offline roots, and their certificates carry no CA name (an offline root has no Enrollment Services object)' {
        $roots = @($script:Run.Inventory.Hierarchy.Hierarchies | ForEach-Object { $_.Nodes } | Where-Object { $_.Kind -eq 'OfflineRoot' })
        @($roots | ForEach-Object { $_.Name } | Sort-Object) | Should -Be @('Example Root CA', 'Example Second Root CA')
        foreach ($n in $roots) {
            $e = @($script:Run.Graph.Entities | Where-Object { $_.Type -eq 'CACertificate' -and $_.Id -eq ('cacert:' + ([string]$n.Thumbprint).ToLowerInvariant()) })
            $e.Count | Should -Be 1 -Because $n.Name
            [string]$e[0].Properties.CAName | Should -BeNullOrEmpty -Because ('real results carry no CA name for an offline root: ' + $n.Name)
            [string]$e[0].Properties.Subject | Should -Match ('^CN=' + [regex]::Escape($n.Name) + ',')
        }
    }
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
    It 'genuine: the second root''s own file is accepted for that root only' {
        $e = & $script:Imp (& $script:FileOf -My @($script:cRoot2.Public) -Trusted @($script:cRoot2.Public) -Computer 'ROOTCA02')
        $e.State | Should -Be 'Accepted' -Because $e.Reason
        $e.Root | Should -Be 'Example Second Root CA'; $e.SourceComputer | Should -Be 'ROOTCA02'
        $plan = InModuleScope MspkiHealthCheck -Parameters @{ R = $script:Run; E = $e; N = $script:Now } { param($R, $E, $N) New-MspkiMigrationPlan -Results $R -Server 'Example Root CA' -OfflineRootEvidence $E -Now $N }
        $plan.OfflineRootEvidence.UsedFor | Should -Be ''
        $plan.OfflineRootEvidence.Note | Should -Match '^Not used'
    }
    It 'edited (C4B-06): a root''s thumbprint written over another root''s line is refused' {
        $p = & $script:FileOf -My @($script:cRoot2.Public) -Trusted @($script:cRoot2.Public) -Computer 'ROOTCA02'
        $e = & $script:Imp (& $script:Edit $p { param($t) $t.Replace($script:cRoot2.Public.Thumbprint, $script:cRoot.Public.Thumbprint) })
        $e.State | Should -Be 'Foreign' -Because $e.Reason
        $e.Reason | Should -Match 'names another certificate'
        $e.Reason | Should -Match 'the thumbprint of Example Root CA on a line that names another certificate \(CN=Example Second Root CA'
        $e.Root | Should -BeNullOrEmpty
    }
    It 'C4B-06: when the run holds no name for the root''s certificate, the line cannot be checked and the file is refused, never let through' {
        $r = & $script:RealRunOf
        foreach ($n in @($r.Inventory.Hierarchy.Hierarchies | ForEach-Object { $_.Nodes } | Where-Object { $_.Kind -eq 'OfflineRoot' })) { $n.Subject = '' }
        foreach ($x in @($r.Graph.Entities | Where-Object { $_.Type -eq 'CACertificate' })) { $x.Properties.Subject = '' }
        $e = & $script:Imp (& $script:FileOf) $r
        $e.State | Should -Be 'Foreign'
        $e.Reason | Should -Match 'does not hold that certificate''s name'
    }
    It 'LAB-7: with two offline roots, a refusal names only the root whose certificate the file shows' {
        $e = & $script:Imp (& $script:Edit (& $script:FileOf) { param($t) $t.Replace('Cert:\\LocalMachine\\My', 'Cert:\\LocalMachine\\Root') })
        $e.State | Should -Be 'Foreign'
        $e.Reason | Should -Match 'shows the certificate of Example Root CA only in a trusted root store'
        $e.Reason | Should -Not -Match 'Example Second Root CA'
        $none = & $script:Imp (& $script:FileOf -My @($script:cSelf.Public) -Trusted @() -Computer 'WS01')
        $none.Reason | Should -Match 'does not show any certificate of an offline root of this run \(Example Root CA, Example Second Root CA\).*it was not made on one of them'
    }
    It 'LAB-7: a line whose certificate name was emptied is called that, not "made on another computer"' {
        $subject = $script:cRoot.Public.Subject
        $e = & $script:Imp (& $script:Edit (& $script:FileOf) { param($t) $t.Replace(('"Subject": "{0}"' -f $subject), '"Subject": ""').Replace(('"Subject":  "{0}"' -f $subject), '"Subject":  ""') })
        $e.State | Should -Be 'Foreign'
        $e.Reason | Should -Match 'shows the thumbprint of Example Root CA on a line without a certificate name, so the file has been changed'
    }
    It 'LAB-7: a genuine file is refused with the next step when the root''s certificate is not in the directory: <Name>' -TestCases @(
        @{ Name = 'no root is published'; Published = 0; Says = '^This run found no offline root' }
        @{ Name = 'only another root is published'; Published = 1; Says = 'does not show any certificate of the offline root of this run \(Example Second Root CA\)' }
    ) {
        $r = & $script:RealRunOf -Roots @(if ($Published) { $script:cRoot2.Public })
        $e = & $script:Imp (& $script:FileOf) $r
        $e.State | Should -Be 'Foreign'
        $e.Reason | Should -Match $Says
        $e.Reason | Should -Match 'known only by its certificate in Active Directory'
        $e.Reason | Should -Match 'publish that certificate there \(container Certification Authorities\), run the health check again and import the file again'
    }
    It 'LAB-7: a plan for a root that is not in the directory says the same next step' {
        $r = & $script:RealRunOf -Roots @($script:cRoot2.Public)
        $m = ''; try { [void](InModuleScope MspkiHealthCheck -Parameters @{ R = $r; N = $script:Now } { param($R, $N) New-MspkiMigrationPlan -Results $R -Server 'Example Root CA' -Now $N }) } catch { $m = $_.Exception.Message }
        $m | Should -Match '^No PKI server of this run matches "Example Root CA"'
        $m | Should -Match 'known only by its certificate in Active Directory'
        # A server that simply has another name does not get a wrong hint about a CA it is not.
        $m | Should -Match 'If you mean an offline root'
    }
    It 'edited (C4B-06): the same, the other way round' {
        $p = & $script:FileOf -Computer 'ROOTCA01'
        $e = & $script:Imp (& $script:Edit $p { param($t) $t.Replace($script:cRoot.Public.Thumbprint, $script:cRoot2.Public.Thumbprint) })
        $e.State | Should -Be 'Foreign' -Because $e.Reason
        $e.Reason | Should -Match 'names another certificate'
    }
    It 'truncated: cut at a quarter, a half and one character before the end' {
        $t = [IO.File]::ReadAllText((& $script:FileOf))
        foreach ($n in [int]($t.Length / 4), [int]($t.Length / 2), ($t.TrimEnd().Length - 1)) {
            $p = Join-Path $TestDrive ('cut-{0}.json' -f $n); [IO.File]::WriteAllText($p, $t.Substring(0, $n))
            (& $script:Imp $p).State | Should -Be 'Unreadable' -Because "cut at $n"
        }
    }
}