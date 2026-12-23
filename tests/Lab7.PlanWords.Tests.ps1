# LAB-7 (C4C-09): the migration plan speaks plain words. One table (src/Knowledge/Migration.psd1, Words) read by one function
# (Get-MspkiMigrationWord) gives the words that the written plan, the comparison, the map data and the window page show. The plans here are
# made by the product from the shared synthetic run; every code word they hold must have a word, and no text for people shows a code word.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    . (Join-Path $PSScriptRoot 'MigrationFixture.ps1')
    $svc = { param([string]$Kind, [string]$Url)
        $h = ([Uri]$Url).Host
        [pscustomobject]@{ Id = ('service:{0}:{1}' -f $Kind.ToLowerInvariant(), $h); Type = 'Service'; Name = $Kind; Properties = [pscustomobject]@{ Kind = $Kind; Url = $Url; HostName = $h } } }
    $lead = { param([string]$Url) [pscustomobject]@{ Kind = 'CDP'; UrlType = 'Http'; Url = $Url; Host = ([Uri]$Url).Host; Sources = @('CA:Example Issuing CA:CertCdpUrls') } }
    $script:Plans = [ordered]@{
        'CA'                  = & $script:Plan (& $script:NewRun)
        'every address'       = & $script:Plan (& $script:NewRun { param($r) $r.Inventory.Leads = @($r.Inventory.Leads) + @((& $lead 'http://192.0.2.11/pki/a.crl'), (& $lead 'http://cdn.corp.example.test/pki/b.crl'), (& $lead 'http://web01.corp.example.test/pki/c.crl'), (& $lead 'http://gone.corp.example.test/pki/d.crl')) })
        'CA with every role'  = & $script:Plan (& $script:NewRun { param($r) $r.Graph.Entities = @($r.Graph.Entities) + @((& $svc 'OCSP' 'http://ca01.corp.example.test/ocsp'), (& $svc 'WebEnrollment' 'https://ca01.corp.example.test/certsrv/'), (& $svc 'CES' 'https://ca01.corp.example.test/Example_CES_Kerberos/service.svc/CES'), (& $svc 'CEP' 'https://ca01.corp.example.test/ADPolicyProvider_CEP_Kerberos/service.svc/CEP'), (& $svc 'NDES' 'http://ca01.corp.example.test/certsrv/mscep/mscep.dll')) })
        'settings not read'   = & $script:Plan (& $script:NewRun { param($r) $r.Inventory.CaSettings = @([pscustomobject]@{ CA = 'Example Issuing CA'; Host = 'ca01.corp.example.test'; Outcome = 'Denied' }) })
        'a module not known'  = & $script:Plan (& $script:NewRun { param($r) $r.Inventory.CaSettings[0].PolicyModule = 'Example.Policy' })
        'offline root'        = & $script:Plan (& $script:NewRun) 'Example Root CA'
        'server without a CA' = & $script:Plan (& $script:NewRun) 'web01.corp.example.test'
    }
    $before = & $script:NewRun { param($r) $r.Inventory.EndpointTable.Rows = @([pscustomobject]@{ Url = 'http://ca01.corp.example.test/CertEnroll/Example%20Issuing%20CA.crl'; Result = 'Pass' }) }
    $after = & $script:NewRun { param($r)
        $r.RunInfo.StartedUtc = '2027-02-01T12:00:00Z'
        $r.Inventory.EnterpriseCAs[0].DnsHostName = 'ca03.corp.example.test'; $r.Inventory.EnterpriseCAs[0].Templates = @('WebServer')
        $r.Inventory.EndpointTable.Rows = @([pscustomobject]@{ Url = 'http://ca01.corp.example.test/CertEnroll/Example%20Issuing%20CA.crl'; Result = 'Fail' }) }
    $script:Comparison = InModuleScope MspkiHealthCheck -Parameters @{ B = $before; A = $after } { param($B, $A) Compare-MspkiMigrationRun -Before $B -After $A -CAName 'Example Issuing CA' }
    $script:Word = { param([string]$Kind, [string]$Value) InModuleScope MspkiHealthCheck -Parameters @{ K = $Kind; V = $Value } { param($K, $V) Get-MspkiMigrationWord -Kind $K -Value $V } }
    # The code words: every key of the table that is written together (two words in one).
    $script:Codes = @(InModuleScope MspkiHealthCheck { $w = (Get-MspkiMigrationKnowledge).Words; foreach ($k in $w.Keys) { $w[$k].Keys } } | Where-Object { $_ -cmatch '[a-z][A-Z]' } | Sort-Object -Unique)
    # What a person reads: no command block, no web or directory address.
    $script:Read = { param([string]$Text) $t = [regex]::Replace($Text, '(?s)```.*?```', ''); $t = [regex]::Replace($t, '(?s)<pre>.*?</pre>', ''); [regex]::Replace($t, '(?i)\b(https?|ldap):\S+', '') }
    $script:CodeIn = { param([string]$Text)
        $t = & $script:Read $Text
        @(foreach ($c in $script:Codes) { if ($t -cmatch ('\b' + [regex]::Escape($c) + '\b')) { $c } }) + @([regex]::Matches($t, '\b(mig|role|endpoint|template|offlineroot):[a-z]\S*') | ForEach-Object { $_.Value } | Select-Object -Unique)
    }
}

Describe 'One table of plain words' {
    It 'has a word for every code in the plans and the comparison' {
        $miss = New-Object System.Collections.ArrayList
        $need = { param([string]$kind, $value) $v = [string]$value; if ($v) { $w = [string](& $script:Word $kind $v); if (-not $w -or $w -cmatch '[a-z][A-Z]') { [void]$miss.Add(('{0}: {1} = {2}' -f $kind, $v, $w)) } } }
        foreach ($k in $script:Plans.Keys) {
            foreach ($p in @($script:Plans[$k].Plans)) {
                foreach ($r in @($p.Rules)) { & $need 'Result' $r.Result; & $need 'Evidence' $r.EvidenceState }
                foreach ($f in @($p.Facts)) { & $need 'Evidence' $f.State; if ($f.Id -eq 'ca.type') { & $need 'CaType' $f.Value } }
                foreach ($a in @($p.Addresses)) { & $need 'Address' $a.Class; & $need 'Evidence' $a.ClassState; & $need 'Until' $a.LatestExpiryState }
                foreach ($n in @($p.View.Nodes)) { & $need 'Node' $n.Kind; & $need 'Evidence' $n.Evidence }
                foreach ($e in @($p.View.Edges)) { & $need 'Link' $e.Type; & $need 'Evidence' $e.Evidence }
                foreach ($c in @($p.View.Coexistence)) { & $need 'Case' $c.Case; & $need 'Until' $c.UntilState }
                foreach ($q in @($p.View.Sequence)) { & $need 'Phase' $q.Phase }
                foreach ($q in @($p.Roles)) { & $need 'Role' $q }
            }
        }
        foreach ($i in @($script:Comparison.Items)) { & $need 'Comparison' $i.Result }
        @($miss | Select-Object -Unique) -join '; ' | Should -BeNullOrEmpty
    }
    It 'meets every way an address can depend on the server in these plans' {
        @($script:Plans.Keys | ForEach-Object { $script:Plans[$_].Plans[0].Addresses } | ForEach-Object { $_.Class } | Sort-Object -Unique) |
            Should -Be @('Alias', 'AliasElsewhere', 'DirectoryHostPath', 'DirectoryPath', 'HostAddress', 'HostName', 'OtherHost', 'Unresolved')
    }
    It 'gives back a value it does not know, never an empty text' { & $script:Word 'Address' 'SomethingNew' | Should -Be 'SomethingNew' }
    It 'covers every result the comparison can have' {
        $src = [System.IO.File]::ReadAllText((Join-Path $script:SrcRoot 'Model\MigrationCompare.ps1'))
        $m = [regex]::Match($src, '(?s)Result per item: (.*?), with Ok =').Groups[1].Value
        foreach ($w in @([regex]::Matches($m, '\b[A-Z][A-Za-z]+\b') | ForEach-Object { $_.Value })) { & $script:Word 'Comparison' $w | Should -Not -BeNullOrEmpty; InModuleScope MspkiHealthCheck -Parameters @{ W = $w } { param($W) (Get-MspkiMigrationKnowledge).Words.Comparison.ContainsKey($W) } | Should -BeTrue -Because $w }
    }
}

Describe 'The written plan shows no code word' {
    It '<_>: Markdown and HTML' -ForEach @('CA', 'every address', 'CA with every role', 'settings not read', 'a module not known', 'offline root', 'server without a CA') {
        $o = InModuleScope MspkiHealthCheck -Parameters @{ P = $script:Plans[$_] } { param($P) @((ConvertTo-MspkiMigrationMarkdown -Plan $P), (ConvertTo-MspkiMigrationHtml -Plan $P)) }
        (& $script:CodeIn $o[0]) -join ', ' | Should -BeNullOrEmpty -Because 'Markdown'
        (& $script:CodeIn $o[1]) -join ', ' | Should -BeNullOrEmpty -Because 'HTML'
    }
    It 'the comparison' {
        $md = InModuleScope MspkiHealthCheck -Parameters @{ C = $script:Comparison } { param($C) ConvertTo-MspkiMigrationCompareMarkdown -Comparison $C }
        $md | Should -Match 'Stopped answering'
        (& $script:CodeIn $md) -join ', ' | Should -BeNullOrEmpty
    }
    It 'the step list names the phase and the parts by their names' {
        $md = InModuleScope MspkiHealthCheck -Parameters @{ P = $script:Plans['CA'] } { param($P) ConvertTo-MspkiMigrationMarkdown -Plan $P }
        $seq = $md.Substring($md.IndexOf('### Migration view: step sequence'))
        $seq | Should -Match '\| Pre-stage the target \|'
        $seq | Should -Match '\| Key of Example Issuing CA, Database of Example Issuing CA|Database of Example Issuing CA, Key of Example Issuing CA'
    }
}

Describe 'The map data shows no code word' {
    It '<_>: labels, states, evidence lines and notes on the links' -ForEach @('CA', 'every address', 'CA with every role', 'settings not read', 'offline root', 'server without a CA') {
        $v = $script:Plans[$_].Plans[0].View
        $t = New-Object System.Collections.ArrayList
        foreach ($n in @($v.Nodes)) { foreach ($x in @($n.Label, $n.States.Now, $n.States.During, $n.States.After) + @($n.EvidenceLines)) { [void]$t.Add([string]$x) } }
        foreach ($e in @($v.Edges)) { [void]$t.Add([string]$e.During) }
        (& $script:CodeIn ($t -join "`n")) -join ', ' | Should -BeNullOrEmpty
    }
    It 'an address on the map says how it depends on the server, and claims no answer that the run did not check' {
        $v = $script:Plans['every address'].Plans[0].View
        $n = { param($like) @($v.Nodes | Where-Object { $_.Label -like $like })[0] }
        (& $n 'http://ca01*').States.Now | Should -Be 'Names this server'
        (& $n 'http://cdn*').States.Now | Should -Be 'Alias of another server'
        (& $n 'http://gone*').States.Now | Should -Be 'Not known where it points'
        @($v.Nodes | Where-Object { $_.Kind -eq 'Address' -and $_.States.Now -match '(?i)^answers' }).Count | Should -Be 0
    }
}
