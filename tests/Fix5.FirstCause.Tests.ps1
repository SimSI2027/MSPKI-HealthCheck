# One cause is "the" cause only when this run separates it from the others (owner decision D114). The table src\Knowledge\Diagnosis.Evidence.psd1
# names, for every cause of every topic, what proves it, what rules it out, and the one look that decides. These tests walk that table, and run
# the product's own functions on findings with real shapes. Example names only.
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:Kb = InModuleScope MspkiHealthCheck { Get-MspkiDiagnosisKnowledge -Reload }
    $script:Fix = (Import-PowerShellDataFile (Join-Path $script:RepoRoot 'src\Knowledge\FixCauses.psd1')).Causes
    $script:F = { param([hashtable]$P) InModuleScope MspkiHealthCheck -Parameters @{ P = $P } { param($P)
            $d = @{ Category = 'CDP'; Target = 'Example-Sub-CA'; Status = 'Fail'; StatusCode = 'HTTP_404'; Sources = @('Test'); Message = 'm'; Confidence = 'Confirmed' }; foreach ($k in $P.Keys) { $d[$k] = $P[$k] }
            New-MspkiFinding @d } }
    $script:D = { param([hashtable]$P) Get-MspkiFindingDiagnosis -Finding (& $script:F $P) -Recompute }
}
Describe 'The evidence table covers every cause' {
    It 'has every topic, every cause with evidence for it and against it, and one look for each topic' {
        $bad = New-Object System.Collections.ArrayList
        foreach ($t in $script:Kb.Topics.Keys) {
            $row = $script:Kb.Evidence[$t]
            if ($null -eq $row) { [void]$bad.Add("$t is missing"); continue }
            if (([string]$row.Look).Length -lt 18) { [void]$bad.Add("$t has no look") }
            foreach ($c in @($script:Kb.Topics[$t].Causes)) {
                $e = @($(if ($row.ContainsKey([string]$c.Id)) { $row[[string]$c.Id] }))
                if ($e.Count -lt 2 -or ([string]$e[0]).Length -lt 12 -or ([string]$e[1]).Length -lt 12 -or [string]$e[0] -eq [string]$e[1]) { [void]$bad.Add("$t/$($c.Id) has no evidence for or against it") }
            }
            foreach ($id in $row.Keys) { if ($id -ne 'Look' -and @($script:Kb.Topics[$t].Causes | ForEach-Object { [string]$_.Id }) -notcontains $id) { [void]$bad.Add("$t/$id is not a cause") } }
        }
        $script:Kb.Topics.Count | Should -BeGreaterThan 150
        $bad | Should -BeNullOrEmpty
    }
    It 'has only valid patterns, and no two causes of a topic have the same proof' {
        $bad = New-Object System.Collections.ArrayList
        foreach ($t in $script:Kb.Evidence.Keys) {
            $seen = @{}
            foreach ($id in @($script:Kb.Evidence[$t].Keys | Where-Object { $_ -ne 'Look' })) {
                $e = @($script:Kb.Evidence[$t][$id])
                foreach ($p in @($e | Select-Object -Skip 2)) { if ($p) { try { $null = [regex]::new([string]$p) } catch { [void]$bad.Add("$t/$id pattern") } } }
                if ($e.Count -ge 3 -and $e[2]) { if ($seen.ContainsKey([string]$e[2])) { [void]$bad.Add("$t/$id has the proof of $($seen[[string]$e[2]])") }; $seen[[string]$e[2]] = $id }
            }
        }
        $bad | Should -BeNullOrEmpty
    }
    It 'proves nothing when the run saw nothing: no topic names a cause for an empty finding' {
        $bad = foreach ($t in $script:Kb.Topics.Keys) {
            $r = InModuleScope MspkiHealthCheck -Parameters @{ T = $script:Kb.Topics[$t]; E = $script:Kb.Evidence[$t] } { param($T, $E) Get-MspkiRankedCause -Topic $T -SearchText 'x' -Evidence $E }
            if (@($r | Where-Object { $_.Proven -or $_.Excluded }).Count) { $t } }
        @($bad) | Should -BeNullOrEmpty
    }
    It 'says for every cause that a script can repair why no other explanation needs another repair' {
        $bad = foreach ($id in $script:Fix.Keys) { if ($script:Fix[$id].Confirmable -ne $false -and ([string]$script:Fix[$id].Alone).Length -lt 30) { $id } }
        @($bad) | Should -BeNullOrEmpty
        $ids = @(foreach ($e in (InModuleScope MspkiHealthCheck { Get-MspkiFixScriptCatalog })) { if ([string]$e.State -eq 'Offerable') { [string]$e.Repairs } })
        $ids.Count | Should -BeGreaterThan 20
        foreach ($i in $ids) { $script:Fix[$i].Confirmable | Should -Not -Be $false -Because $i }
    }
}
Describe 'How sure the run is' {
    It 'nothing seen: several causes fit, no cause is called likely, and the one look is shown' {
        $d = & $script:D @{ StatusCode = 'TIMEOUT'; Message = 'The address did not answer.' }
        $d.Conclusion | Should -Be 'SeveralFit'; $d.Basis | Should -Be 'Typical'
        $d.BasisNote | Should -Match '^Several causes fit, and this run cannot tell which one it is\.'; $d.BasisNote | Should -Match 'One look decides: '
        @($d.Causes | Where-Object { $_.Supported -or $_.Likelihood -in @('Most likely', 'Likely') }).Count | Should -Be 0
    }
    It 'a hint alone never makes a cause the cause (a failing address of a service whose name was not proven wrong)' {
        $d = & $script:D @{ StatusCode = 'DNS_FAIL'; Message = 'pki.example.test does not resolve.'; Evidence = @('Linked: the DNS servers of this forest, asked directly, say that the name pki.example.test does not exist (DNS answered "no such name").') }
        $d.Conclusion | Should -Be 'SeveralFit' -Because 'a missing record and a mistyped address give the same answer'
        @($d.Causes | Where-Object { $_.Id -eq 'wrong-dns-server' })[0].Likelihood | Should -Be 'Ruled out'
        $d.QuickLook | Should -Match 'letter by letter'
    }
    It 'evidence that fits one cause only: that cause leads and is called most likely' {
        $d = & $script:D @{ StatusCode = 'DNS_FAIL'; Message = 'pki.example.test does not resolve.'; Evidence = @('Linked: the DNS servers of this forest, asked directly, resolve the name pki.example.test: only this computer cannot.') }
        $d.Conclusion | Should -Be 'Known'; $d.Causes[0].Id | Should -Be 'wrong-dns-server'; $d.Causes[0].Likelihood | Should -Be 'Most likely'; $d.Causes[0].Supported | Should -BeTrue
        $d.BasisNote | Should -Match 'none of the others'
    }
    It 'evidence for two causes: both are named, neither is called the cause' {
        $d = & $script:D @{ Category = 'CDP'; StatusCode = 'RETRIEVAL_ORDER'; Message = 'None of the 2 CDP URLs of Example-Sub-CA works.'; Evidence = @('Linked: the address in place 1 fails because of its own finding F0001 (OBJECT_EXPIRED)', 'Linked: the address in place 2 fails because of its own finding F0002 (TIMEOUT)') }
        if ($d.Topic -ne 'NO_ADDRESS_WORKS') { $d.Topic | Should -Be 'NO_ADDRESS_WORKS' }
        $d.Conclusion | Should -Be 'SeveralSeen'; @($d.Causes | Where-Object { $_.Supported }).Count | Should -Be 2
        @($d.Causes | Where-Object { $_.Likelihood -eq 'Most likely' }).Count | Should -Be 0
    }
    It 'the window and the report show how sure the run is before the list, and the Overview names no cause it did not find' {
        $open = & $script:F @{ StatusCode = 'TIMEOUT'; Message = 'The address did not answer.'; Severity = 'High' }
        $open | Add-Member -NotePropertyName Diagnosis -NotePropertyValue (Get-MspkiFindingDiagnosis -Finding $open -Recompute) -Force
        . (Join-Path $script:RepoRoot 'src\Gui\GuiModel.ps1'); . (Join-Path $script:RepoRoot 'src\Gui\GuiView.ps1')
        (ConvertTo-MspkiGuiDiagnosisView -Diagnosis $open.Diagnosis).CausesHeading | Should -Be 'Several causes fit'
        $h = InModuleScope MspkiHealthCheck -Parameters @{ D = $open.Diagnosis } { param($D) New-MspkiHtmlDiagnosis -Diagnosis $D }
        $h.IndexOf('Several causes fit') | Should -BeGreaterThan 0; $h.IndexOf('Several causes fit') | Should -BeLessThan $h.IndexOf('<li>')
    }
}
Describe 'A script is offered only when no other cause gives the same evidence' {
    BeforeAll {
        $script:Ids = { param($f) @(@($f.ConfirmedCauses) | Where-Object { $_ } | ForEach-Object { [string]$_.Cause }) }
        $script:Web = { param([string]$Missing, [string[]]$Served, [string]$Sub = '', [string]$Ca = 'Example-Sub-CA')
            InModuleScope MspkiHealthCheck -Parameters @{ M = $Missing; S = $Served; X = $Sub; Ca = $Ca } { param($M, $S, $X, $Ca)
                $f = New-MspkiFinding -Stage Probe -Category CDP -Target 'pki.example.test' -Endpoint "http://pki.example.test/pki/$M" -RelatedCA $Ca -Status Fail -StatusCode HTTP_404 -Sources 'T' -Message 'not found' -Confidence Referenced -Evidence @($(if ($X) { "IIS substatus: $X (named)" } else { 'IIS substatus: the answer did not say which kind it was.' }))
                $o = @($S | ForEach-Object { New-MspkiFinding -Stage Probe -Category $(if ($_ -like '*.crl') { 'CDP' } else { 'AIA' }) -Target 'pki.example.test' -Endpoint "http://pki.example.test/pki/$_" -RelatedCA $Ca -Status Pass -StatusCode OK -Sources 'T' -Message 'ok' -Layers @{ HttpStatus = 'Pass' } })
                $null = Add-MspkiWebFileMissingCause -Findings (@($f) + $o); $f } }
    }
    It 'a web server that does not know the file type .crl is not "the file is missing" (404.3, or no CRL from that folder at all)' {
        $f = & $script:Web 'Example-Sub-CA.crl' @('Example-Sub-CA.crt') '404.3'
        & $script:Ids $f | Should -BeNullOrEmpty
        $d = Get-MspkiFindingDiagnosis -Finding $f -Recompute; $d.Conclusion | Should -Be 'Known'; $d.Causes[0].Id | Should -Be 'type-not-known'
        $g = & $script:Web 'Example-Sub-CA.crl' @('Example-Sub-CA.crt')
        & $script:Ids $g | Should -BeNullOrEmpty
        (Get-MspkiFindingDiagnosis -Finding $g -Recompute).Conclusion | Should -Be 'SeveralFit'
    }
    It 'a wrong name in the address is not "the file is missing"' {
        $f = & $script:Web 'Exmple-Sub-CA.crl' @('Example-Sub-CA.crl') '404.0'
        & $script:Ids $f | Should -BeNullOrEmpty
        (Get-MspkiFindingDiagnosis -Finding $f -Recompute).Conclusion | Should -Not -Be 'Known'
    }
    It 'the file is missing when the web server says so, or another CRL came from the same folder' {
        & $script:Ids (& $script:Web 'Example-Sub-CA.crl' @('Example-Sub-CA.crt') '404.0') | Should -Be @('crl-file-missing-on-web')
        & $script:Ids (& $script:Web 'Example-Sub-CA(1).crl' @('Example-Sub-CA.crl')) | Should -Be @('crl-file-missing-on-web')
    }
    It 'one address alone does not prove a missing DNS record: it can be a typing error' {
        $r = InModuleScope MspkiHealthCheck {
            Mock Get-MspkiForestDnsAnswer { [pscustomobject]@{ HostName = $HostName; State = 'NoSuchName'; Servers = @('dc01.corp.example.test'); Answers = @() } }
            $inv = [pscustomobject]@{ AdContext = [pscustomobject]@{ DomainController = 'dc01.corp.example.test'; ForestDomains = @('corp.example.test') } }
            $mk = { param($u) New-MspkiFinding -Stage Probe -Category CDP -Target 'x' -Endpoint $u -Status Fail -StatusCode DNS_FAIL -Confidence Referenced -Sources 'T' -Message 'does not resolve' }
            $one = & $mk 'http://pkj.corp.example.test/a.crl'; $a = & $mk 'http://pki.corp.example.test/a.crl'; $b = & $mk 'http://pki.corp.example.test/b.crl'
            $null = Add-MspkiDnsAliasMissingCause -Findings @($one, $a, $b) -Inventory $inv; [pscustomobject]@{ One = $one; A = $a } }
        & $script:Ids $r.One | Should -BeNullOrEmpty; ($r.One.Evidence -join ' ') | Should -Match 'typing error'
        & $script:Ids $r.A | Should -Be @('dns-alias-missing')
    }
    It 'a wrong file type label is a fault of the site only when IIS itself answered' {
        $run = { param($Server) InModuleScope MspkiHealthCheck -Parameters @{ S = $Server } { param($S)
                $out = [pscustomobject]@{ Findings = (New-Object System.Collections.ArrayList) }
                $lead = [pscustomobject]@{ Kind = 'CDP'; Id = 'L1'; Host = 'pki.example.test'; Trust = 'Verified'; Scope = 'Local'; RelatedCAs = @('Example-Sub-CA'); Sources = @('T'); UrlType = 'Http' }
                Add-MspkiPublicationLabelFinding -Out $out -Lead $lead -Url 'http://pki.example.test/pki/a.crl' -ContentType 'text/plain' -Bytes ([byte[]](0x30, 0x01)) -Server $S; $out.Findings[0] } }
        & $script:Ids (& $run 'Microsoft-IIS/10.0') | Should -Be @('http-content-type-wrong')
        & $script:Ids (& $run 'ExampleProxy/2.1') | Should -BeNullOrEmpty
    }
    It 'a template that a published one replaces is not "unpublished by mistake"' {
        $run = { param($By) InModuleScope MspkiHealthCheck -Parameters @{ B = $By } { param($B)
                Test-MspkiLocalTemplateUnpublished -Info ([pscustomobject]@{ Subject = 'CN=pc01'; Thumbprint = 'AA'; Store = 'LocalMachine\My'; Expired = $false; NotAfter = '2027-06-01T00:00:00Z' }) -Template ([pscustomobject]@{ Name = 'ExampleOld'; Oid = '1.2.3' }) -PublishedNames @('ExampleNew') -CAsRead 1 -SupersededBy $B } }
        $f = & $run @('ExampleNew'); & $script:Ids $f | Should -BeNullOrEmpty
        $d = Get-MspkiFindingDiagnosis -Finding $f -Recompute; $d.Conclusion | Should -Be 'Known'; $d.Causes[0].Id | Should -Be 'superseded-on-purpose'
        & $script:Ids (& $run ([string[]]@())) | Should -Be @('template-unpublished-in-use')
    }
    It 'a CA that may be in Cert Publishers by way of another group is not "not a member"' {
        $run = { param($Members, $Nested) InModuleScope MspkiHealthCheck -Parameters @{ M = $Members; N = $Nested } { param($M, $N)
                $ca = [pscustomobject]@{ Name = 'Example-Sub-CA'; Host = 'ca01.corp.example.test'; ComputerDN = 'CN=CA01,DC=corp,DC=example,DC=test'; Error = ''; PublishToDs = @('User') }
                $g = [pscustomobject]@{ Domain = 'child.corp.example.test'; Status = 'Found'; GroupDN = 'CN=Cert Publishers,CN=Users,DC=child,DC=corp,DC=example,DC=test'; Name = 'Cert Publishers'; DomainDN = 'DC=child,DC=corp,DC=example,DC=test'; NestedGroups = $N; Members = $M; Error = '' }
                @(Test-MspkiCertPublishersMembership -CAs @($ca) -Groups @($g))[0] } }
        & $script:Ids (& $run @('CN=PKI Servers,DC=child,DC=corp,DC=example,DC=test') 1) | Should -BeNullOrEmpty
        & $script:Ids (& $run @('CN=PKI Servers,DC=corp,DC=example,DC=test') 0) | Should -BeNullOrEmpty -Because 'a member of another domain can be a group'
        & $script:Ids (& $run @('CN=SRV9,DC=child,DC=corp,DC=example,DC=test') 0) | Should -Be @('ca-not-in-cert-publishers')
        & $script:Ids (& $run @() 0) | Should -Be @('ca-not-in-cert-publishers')
    }
    It 'a template that another domain controller holds is on its way, not deleted' {
        $run = { param($Hit) InModuleScope MspkiHealthCheck -Parameters @{ H = $Hit } { param($H)
                Mock Get-MspkiLeadDomainController { , @('dc01.corp.example.test', 'dc02.corp.example.test') }
                Mock Get-MspkiLdapObject { if ($H) { @{ cn = @('ExampleNew') } } }
                $inv = [pscustomobject]@{ TemplatesRead = $true; Templates = @([pscustomobject]@{ Name = 'User' }); AdContext = [pscustomobject]@{ DomainController = 'dc01.corp.example.test'; ConfigNC = 'CN=Configuration,DC=corp,DC=example,DC=test' }
                    EnterpriseCAs = @([pscustomobject]@{ Name = 'Example-Sub-CA'; Templates = @('User', 'ExampleNew'); Config = 'ca01\Example-Sub-CA' }) }
                Mock Get-MspkiPublishedTemplateMap { @{ user = @{ Name = 'User'; Cas = @('Example-Sub-CA'); AD = $true; CA = $true }; examplenew = @{ Name = 'ExampleNew'; Cas = @('Example-Sub-CA'); AD = $true; CA = $true } } }
                @(Test-MspkiAdContainerObject -Inventory $inv | ForEach-Object { $_ } | Where-Object { $_.StatusCode -eq 'NOT_DISCOVERED' })[0] } }
        $f = & $run $true; & $script:Ids $f | Should -BeNullOrEmpty
        $d = Get-MspkiFindingDiagnosis -Finding $f -Recompute; $d.Topic | Should -Be 'TEMPLATE_OBJECT_MISSING'; $d.Conclusion | Should -Be 'Known'; $d.Causes[0].Id | Should -Be 'replication'
        & $script:Ids (& $run $false) | Should -Be @('template-name-without-object')
    }
    It 'a key-based-renewal service that did not answer may be retired: no script to set the flag' {
        $run = { param($Status, $Code) InModuleScope MspkiHealthCheck -Parameters @{ S = $Status; C = $Code } { param($S, $C)
                $f = New-MspkiFinding -Stage Analysis -Category CA -Target 'Example-Sub-CA' -Status Warning -StatusCode CONFIG_MISMATCH -Confidence Confirmed -Sources 'T' -Message 'flag not set' -Evidence @('Key-based renewal CES published on the CA''s Enrollment Services object: https://ces.example.test/x/service.svc/CES')
                Add-MspkiConfirmedCause -Finding $f -Cause 'ca-kbr-flag-missing' -Evidence 'The flag was read.'
                $e = New-MspkiFinding -Stage Probe -Category CES -Target 'ces.example.test' -Endpoint 'https://ces.example.test/x/service.svc/CES' -Status $S -StatusCode $C -Sources 'T' -Message 'm'
                $null = Add-MspkiFindingCorrelation -Findings @($f, $e); $f } }
        & $script:Ids (& $run 'Pass' 'OK') | Should -Be @('ca-kbr-flag-missing')
        & $script:Ids (& $run 'Fail' 'TIMEOUT') | Should -BeNullOrEmpty
    }
}