# GUI-2 Part B (REQUIREMENTS FS-01, FS-02, FS-06; docs/GUI-DESIGN.md section 12): the model behind "Copy fix script"
# (src/Model/FixScriptView.ps1). What a finding offers (one script, several, guided steps only, nothing to repair), the values that are
# filled from the finding only when they are certain, the placeholders that are counted and cannot run, and the texts that are copied or
# saved. The product never runs a script text: tests/Fix3.FixScripts.Tests.ps1 proves it, also for this code. Example names only.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:Mod = Get-Module MspkiHealthCheck
    $script:Catalog = @(& $script:Mod { Get-MspkiFixScriptCatalog -Reload })
    $script:Recorded = @((Get-Content -LiteralPath (Join-Path $script:RepoRoot 'tests\fixtures\fix-findings.json') -Raw -Encoding UTF8 | ConvertFrom-Json) | ForEach-Object { $_ })
    # A recorded lab finding as the engine's finding object (the fixture keeps its topic beside it).
    $script:AsFinding = {
        param($r, [hashtable]$More = @{})
        $f = [ordered]@{ Id = 'F-0042'; Status = [string]$r.Status; StatusCode = [string]$r.StatusCode; Category = [string]$r.Category; Target = [string]$r.Target; Endpoint = ''; RelatedCA = ''
            Message = [string]$r.Message; Diagnosis = [pscustomobject]@{ Topic = [string]$r.Topic } }
        foreach ($k in $More.Keys) { $f[$k] = $More[$k] }
        [pscustomobject]$f
    }
    $script:Of = { param([string]$Entry, [string]$Code = '') @($script:Recorded | Where-Object { $_.Entry -eq $Entry -and (-not $Code -or $_.StatusCode -eq $Code) })[0] }
    $script:View = { param($Finding) @(& $script:Mod { param($f) Get-MspkiFixScriptView -Finding $f } $Finding) }
    $script:State = { param($Finding) & $script:Mod { param($f) Get-MspkiFixScriptState -Finding $f } $Finding }
}

Describe 'B4: a value is filled from the finding only when it is certain' {
    It 'takes the thumbprint of an NTAuth leftover from the target, and leaves nothing to fill' {
        $v = (& $script:View (& $script:AsFinding (& $script:Of 'RP-04')))[0]
        $v.Id | Should -Be 'RP-04'
        $p = @($v.Parameters | Where-Object { $_.Name -eq 'Thumbprint' })[0]
        $p.Kind | Should -Be 'Finding'
        $p.KindText | Should -Be 'From this finding'
        $p.Shown | Should -Be "'A9037C6D6F4F37B052FB8E101F5798E86495D108'"
        $v.LeftToFill | Should -Be 0
        $v.LeftText | Should -Be 'Nothing to fill: every value comes from this finding or has a default in the script.'
        $v.Command | Should -Be ".\Fix-NtAuthLeftover.ps1 -Thumbprint 'A9037C6D6F4F37B052FB8E101F5798E86495D108'"
        @($v.Parameters | Where-Object { $_.Name -eq 'BackupFolder' })[0].Kind | Should -Be 'Default'
    }
    It 'takes the CA from the finding''s own sentence and leaves the template name as a placeholder that is counted' {
        $v = (& $script:View (& $script:AsFinding (& $script:Of 'RP-12')))[0]
        (@($v.Parameters | Where-Object { $_.Name -eq 'CaName' })[0]).Shown | Should -Be "'Example-Sub-CA'"
        $t = @($v.Parameters | Where-Object { $_.Name -eq 'TemplateName' })[0]
        $t.Kind | Should -Be 'Fill'
        $t.KindText | Should -Be 'You must fill this'
        $t.Shown | Should -Be '<REPLACE-ME:TemplateName>'
        $v.LeftToFill | Should -Be 1
        $v.LeftText | Should -Be '1 value left to fill: TemplateName.'
        # The placeholder is not quoted: PowerShell refuses the line until it is replaced.
        $v.Command | Should -BeLike "*-CaName 'Example-Sub-CA' -TemplateName <REPLACE-ME:TemplateName>"
        $errs = $null; [void][System.Management.Automation.Language.Parser]::ParseInput($v.Command, [ref]$null, [ref]$errs)
        @($errs).Count | Should -BeGreaterThan 0
    }
    It 'reads the CA name of a stale AD copy from the address in the finding, decoded' {
        $r = & $script:Of 'RP-13'
        $f = & $script:AsFinding $r @{ Message = 'ldap:///CN=Example%20Issuing%20CA%2001(1),CN=ca01,CN=CDP,CN=Public%20Key%20Services,CN=Services,CN=Configuration,DC=corp,DC=example,DC=test?certificateRevocationList?base?objectClass=cRLDistributionPoint serves base CRL number 1B but the CA holds number 1C: older.' }
        $v = @((& $script:View $f) | Where-Object { $_.Id -eq 'RP-13' })[0]
        (@($v.Parameters | Where-Object { $_.Name -eq 'CaName' })[0]).Shown | Should -Be "'Example Issuing CA 01(1)'"
        (@($v.Parameters | Where-Object { $_.Name -eq 'CaHost' })[0]).Kind | Should -Be 'Fill'
    }
    It 'takes an address, a template and a subnet only in their exact shape' {
        $crl = & $script:AsFinding (& $script:Of 'RP-20') @{ Endpoint = 'http://pki.corp.example.test/pki/Example-Sub-CA2.crl' }
        (@(((& $script:View $crl) | Where-Object { $_.Id -eq 'RP-20' })[0].Parameters | Where-Object { $_.Name -eq 'CrlUrl' })[0]).Shown | Should -Be "'http://pki.corp.example.test/pki/Example-Sub-CA2.crl'"
        # The same finding without an address in that shape: the value is not guessed from the host name.
        $no = & $script:AsFinding (& $script:Of 'RP-20') @{ Endpoint = 'pki.corp.example.test' }
        (@(((& $script:View $no) | Where-Object { $_.Id -eq 'RP-20' })[0].Parameters | Where-Object { $_.Name -eq 'CrlUrl' })[0]).Kind | Should -Be 'Fill'
        $tpl = & $script:AsFinding (& $script:Of 'RP-14') @{ Endpoint = 'CN=ExampleWebServerCopy,CN=Certificate Templates,CN=Public Key Services,CN=Services,CN=Configuration,DC=corp,DC=example,DC=test' }
        (@((& $script:View $tpl)[0].Parameters | Where-Object { $_.Name -eq 'TemplateName' })[0]).Shown | Should -Be "'ExampleWebServerCopy'"
        (& $script:View $tpl)[0].LeftToFill | Should -Be 0
        $zone = (& $script:View (& $script:AsFinding (& $script:Of 'RP-02')))[0]
        (@($zone.Parameters | Where-Object { $_.Name -eq 'Subnet24' })[0]).Shown | Should -Be "'192.0.2'"
        $zone.LeftNames | Should -Be @('Hosts')
    }
    It 'quotes a value as one PowerShell literal' {
        & $script:Mod { ConvertTo-MspkiFixScriptLiteral -Value "O'Brien CA" } | Should -Be "'O''Brien CA'"
        $f = & $script:AsFinding (& $script:Of 'RP-12') @{ Message = "O'Brien CA; publishes 1 template name(s) for which no template object exists in AD." }
        (@((& $script:View $f)[0].Parameters | Where-Object { $_.Name -eq 'CaName' })[0]).Shown | Should -Be "'O''Brien CA;'"
    }
    It 'says on which host to run it when the finding names that host' {
        $v = (& $script:View (& $script:AsFinding (& $script:Of 'RP-06') @{ Endpoint = 'root-ca01.corp.example.test' }))[0]
        $v.HostInFinding | Should -Be 'root-ca01.corp.example.test'
        (& $script:View (& $script:AsFinding (& $script:Of 'RP-06')))[0].HostInFinding | Should -Be ''
    }
}

Describe 'B2: the palette offers the finding before its fix script for the same words' {
    It 'ranks the finding itself first when its id is typed, and the fix script first when "fix script" is typed' {
        foreach ($f in 'GuiModel.ps1', 'GuiPalette.ps1', 'GuiFix.ps1') { . (Join-Path $script:RepoRoot ('src\Gui\' + $f)) }
        $row = [pscustomobject]@{ Id = 'F0020'; Message = 'The alias does not resolve'; StatusRank = 3; SearchText = 'f0020 the alias does not resolve' }
        $fix = @(Get-MspkiGuiFixPaletteItem -Rows @($row) -Map @{ F0020 = 1 })
        $fix.Count | Should -Be 1
        $finding = New-MspkiGuiPaletteEntry -Kind Finding -Title 'The alias does not resolve' -Detail 'F0020' -Action 'finding:F0020' -Seq 99999
        [string]@(Find-MspkiGuiPaletteItem -Query 'F0020' -Items (@($fix) + @($finding)))[0].Action | Should -Be 'finding:F0020'
        [string]@(Find-MspkiGuiPaletteItem -Query 'fix script' -Items (@($fix) + @($finding)))[0].Action | Should -Be 'fix:F0020'
    }
}

Describe 'B3: what the screen shows, risk and restart before the script' {
    It 'carries every text of the entry, the risk and the restart impact in words, and the lab proof' {
        $v = (& $script:View (& $script:AsFinding (& $script:Of 'RP-05')))[0]
        foreach ($k in 'Title', 'WhatIsWrong', 'WhyItHappens', 'WhyTheFixWorks', 'Safety', 'RightsNeeded', 'WhereToRun', 'Script', 'HowToVerify', 'HowToUndo') { [string]$v.$k | Should -Not -BeNullOrEmpty -Because $k }
        $v.RiskLevel | Should -Be 'High'
        $v.RiskPill | Should -Be 'High risk'
        $v.RiskTone | Should -Be 'Bad'
        # The reason is a sentence of its own beside the pill: it begins with a capital letter (the catalog writes "Medium: it changes ...").
        $v.RiskWhy | Should -MatchExactly '^It changes machine-wide COM security'
        $v.RestartWhy | Should -MatchExactly '^[A-Z0-9"]'
        $v.RestartKind | Should -Be 'Restart'
        $v.RestartPill | Should -Be 'Restarts Certificate Services'
        $v.RestartTone | Should -Be 'Warn'
        $v.ProvenText | Should -Be 'Proven in a lab on 1 Dec 2026'
        $v.ProofLine | Should -Be 'Injected 2026-12-01, detected 2026-12-01, fixed 2026-12-01, verified 2026-12-01, undone 2026-12-01 (session FIX-4).'
        $v.Honest | Should -Be 'A proof in a lab is not a guarantee for your environment. Read the script, and try it where a mistake is cheap, before you run it in production. This tool never runs it.'
        $low = (& $script:View (& $script:AsFinding (& $script:Of 'RP-01')))[0]
        $low.RiskPill | Should -Be 'Low risk'; $low.RiskTone | Should -Be 'Good'
        $low.RestartKind | Should -Be 'None'; $low.RestartPill | Should -Be 'No restart'; $low.RestartTone | Should -Be 'Neutral'
        $low.ScriptLines | Should -Be (@(([string]$low.Script) -split "`r?`n")).Count
    }
}

Describe 'B5: what is copied and saved' {
    It 'copies a comment header that names the finding and the catalog entry, then the script unchanged' {
        $f = & $script:AsFinding (& $script:Of 'RP-12')
        $v = (& $script:View $f)[0]
        $entry = @($script:Catalog | Where-Object { $_.Id -eq 'RP-12' })[0]
        $c = [string]$v.CopyScript
        $nl = "`r`n"
        $c.EndsWith((([string]$entry.Script) -replace "`r?`n", $nl)) | Should -BeTrue
        $head = $c.Substring(0, $c.Length - (([string]$entry.Script) -replace "`r?`n", $nl).Length)
        foreach ($line in @($head -split "`r`n" | Where-Object { $_ })) { $line | Should -Match '^#' }
        $head | Should -BeLike '*# Finding: F-0042*Example-Sub-CA publishes 1 template name*'
        $head | Should -BeLike '*# Catalog entry: RP-12*Remove a published template name that has no template object*proven in a lab on 2026-*'
        $head | Should -BeLike "*#   .\Fix-TemplateNameWithoutObject.ps1 -CaName 'Example-Sub-CA' -TemplateName <REPLACE-ME:TemplateName>*"
        $head | Should -BeLike '*# 1 value left to fill: TemplateName. Replace every <REPLACE-ME:...> before you run it.*'
        $head | Should -BeLike '*# Review the script before you run it. A proof in a lab is not a guarantee for your environment.*'
        $head | Should -BeLike '*never run by the tool*'
        # The whole text is still a valid script (the header is comments only).
        $errs = $null; [void][System.Management.Automation.Language.Parser]::ParseInput($c, [ref]$null, [ref]$errs)
        @($errs).Count | Should -Be 0
    }
    It 'copies the verify and the undo steps with the finding and the entry on the first line' {
        $v = (& $script:View (& $script:AsFinding (& $script:Of 'RP-01')))[0]
        $v.CopyVerify | Should -BeLike 'How to verify the fix "Start Certificate Services on a CA host" (catalog entry RP-01) for finding F-0042:*The script ends with "Result: fixed"*'
        $v.CopyUndo | Should -BeLike 'How to undo the fix "Start Certificate Services on a CA host" (catalog entry RP-01) for finding F-0042:*Stop-Service CertSvc*'
    }
    It 'names the saved file after the script and the finding, with safe characters only' {
        $v = (& $script:View (& $script:AsFinding (& $script:Of 'RP-01') @{ Id = 'F:00/42*?' }))[0]
        $v.FileName | Should -Be 'Fix-CaServiceStopped-F-00-42.ps1'
        $v.FileName | Should -Match '^[A-Za-z0-9._-]+\.ps1$'
    }
}

Describe 'B1: the four states of a finding' {
    It 'one proven script' {
        $s = & $script:State (& $script:AsFinding (& $script:Of 'RP-01'))
        $s.State | Should -Be 'One'
        $s.Count | Should -Be 1
        $s.Heading | Should -Be 'Proven fix script'
        $s.Views[0].Id | Should -Be 'RP-01'
    }
    It 'several proven scripts, each for another cause' {
        $f = & $script:AsFinding (& $script:Of 'RP-11' 'CONFIG_MISMATCH')
        $two = & $script:Mod {
            param($finding)
            $cat = @(Get-MspkiFixScriptCatalog | ForEach-Object { $_ })
            $extra = @($cat | Where-Object { $_.Id -eq 'RP-10' })[0].Clone()
            $extra.AppliesTo = @(@{ StatusCode = 'CONFIG_MISMATCH' })
            Get-MspkiFixScriptState -Finding $finding -Catalog (@($cat | Where-Object { $_.Id -ne 'RP-10' }) + @($extra))
        } $f
        $two.State | Should -Be 'Several'
        $two.Count | Should -Be 2
        $two.Heading | Should -Be '2 proven fix scripts'
        $two.Text | Should -Be 'Each repairs a different cause: confirm the cause first (the causes are below).'
    }
    It 'guided steps only, with the reason there is no script' {
        $f = [pscustomobject]@{ Id = 'F-0007'; Status = 'Fail'; StatusCode = 'EXPIRED'; Category = 'CA'; Target = 'Example-Sub-CA'; Message = 'The CA certificate has expired.'; Diagnosis = [pscustomobject]@{ Topic = 'CA_CERT_EXPIRED' } }
        $s = & $script:State $f
        $s.State | Should -Be 'Guided'
        $s.Count | Should -Be 0
        $s.Heading | Should -Be 'No proven fix script for this finding.'
        $s.Why | Should -Be 'CA renewal is a key ceremony: never a script.'
        $s.Text | Should -Be 'Follow the guided steps below.'
    }
    It 'guided steps for a topic that has a script for another cause, saying for which' {
        $f = [pscustomobject]@{ Id = 'F-0008'; Status = 'Fail'; StatusCode = 'SERVICE_FAILING'; Category = 'NDES'; Target = 'ndes01.corp.example.test'; Message = 'NDES answers HTTP 500.'; Diagnosis = [pscustomobject]@{ Topic = 'NDES_SERVER_ERROR' } }
        $s = & $script:State $f
        $s.State | Should -Be 'Guided'
        $s.Why | Should -Be 'A proven script exists for another case of this problem (for a stopped NDES application pool (HTTP 503); other server errors are guided).'
    }
    It 'nothing to repair' {
        $f = [pscustomobject]@{ Id = 'F-0009'; Status = 'Information'; StatusCode = 'NOT_APPLICABLE'; Category = 'CA'; Target = 'Example-Root-CA2'; Message = 'Offline root.'; Diagnosis = [pscustomobject]@{ Topic = 'EXPECTED_OFFLINE' } }
        $s = & $script:State $f
        $s.State | Should -Be 'NothingToRepair'
        $s.Heading | Should -Be 'Nothing to repair.'
        $s.Why | Should -Be 'An offline root is meant to be off.'
    }
    It 'no card for a passing finding or a finding without a topic' {
        (& $script:State ([pscustomobject]@{ Id = 'F-1'; Status = 'Pass'; StatusCode = 'OK'; Category = 'CA'; Target = 'x'; Message = 'ok'; Diagnosis = [pscustomobject]@{ Topic = 'OK' } })).State | Should -Be 'None'
        (& $script:State ([pscustomobject]@{ Id = 'F-2'; Status = 'Warning'; StatusCode = 'X'; Category = 'CA'; Target = 'x'; Message = 'm'; Diagnosis = $null })).State | Should -Be 'None'
    }
    It 'never shows an entry that is not offerable, even when its rule fits' {
        $f = [pscustomobject]@{ Id = 'F-3'; Status = 'Warning'; StatusCode = 'STALE_DATA'; Category = 'OCSP'; Target = 'ocsp.corp.example.test'; Message = 'cached'; Diagnosis = [pscustomobject]@{ Topic = 'OCSP_CACHED_ANSWER' } }
        $s = & $script:Mod {
            param($finding)
            $cat = @(Get-MspkiFixScriptCatalog | ForEach-Object { $_ })
            $rp25 = @($cat | Where-Object { $_.Id -eq 'RP-25' })[0].Clone(); $rp25.AppliesTo = @(@{ Topic = 'OCSP_CACHED_ANSWER' }); $rp25.Offerable = $false; $rp25.NotOfferableWhy = 'test: an entry marked not offerable'   # FIX-5: RP-25 itself is offerable now
            Get-MspkiFixScriptState -Finding $finding -Catalog (@($cat | Where-Object { $_.Id -ne 'RP-25' }) + @($rp25))
        } $f
        $s.State | Should -Be 'NothingToRepair'
        $s.Count | Should -Be 0
    }
    It 'gives every recorded lab finding its entry, complete and valid' {
        foreach ($r in $script:Recorded) {
            $views = @(& $script:View (& $script:AsFinding $r))
            @($views | ForEach-Object { $_.Id }) | Should -Contain ([string]$r.Entry) -Because ('{0} {1}' -f $r.Entry, $r.StatusCode)
            foreach ($v in $views) {
                $errs = $null; [void][System.Management.Automation.Language.Parser]::ParseInput([string]$v.CopyScript, [ref]$null, [ref]$errs)
                @($errs).Count | Should -Be 0 -Because $v.Id
                @($v.Parameters | Where-Object { $_.Kind -eq 'Fill' }).Count | Should -Be $v.LeftToFill
            }
        }
    }
}

Describe 'The coverage reasons are the ones of docs/FIX-MODE.md section 11' {
    It 'has every topic of the table with its class, and the same reason for guided steps and nothing to repair' {
        $fm = [System.IO.File]::ReadAllText((Join-Path $script:RepoRoot 'docs\FIX-MODE.md'), [System.Text.Encoding]::UTF8)
        $sec = $fm.Substring($fm.IndexOf('## 11. Coverage of the fix catalog'))
        $rows = @([regex]::Matches($sec, '(?m)^\| `([A-Z0-9_]+)` \| ([^|]+) \| ([^\r\n]*) \|\s*$') | ForEach-Object { [pscustomobject]@{ Topic = $_.Groups[1].Value; Coverage = $_.Groups[2].Value.Trim(); Detail = $_.Groups[3].Value.Trim() } })
        $data = (Import-PowerShellDataFile -LiteralPath (Join-Path $script:RepoRoot 'src\Knowledge\FixCoverage.psd1')).Topics
        $data.Count | Should -Be $rows.Count
        $class = @{ 'Offerable fix script' = 'Offerable'; 'Guided steps only' = 'Guided'; 'Nothing yet' = 'NothingYet'; 'Nothing to repair' = 'NothingToRepair' }
        foreach ($r in $rows) {
            $d = $data[$r.Topic]
            $d | Should -Not -BeNullOrEmpty -Because $r.Topic
            $d.Coverage | Should -Be $class[$r.Coverage] -Because $r.Topic
            if ($d.Coverage -in @('Guided', 'NothingToRepair')) {
                # The table may name playbook ids and sessions in brackets; the window's sentence leaves those brackets out.
                $want = [regex]::Replace($r.Detail, '\s*\([^()]*(RP-\d\d|FX-\d\d|FIX-\d)[^()]*\)', '')
                [string]$d.Why | Should -Be $want -Because $r.Topic
                [string]$d.Why | Should -Not -Match 'RP-\d|FX-\d|FIX-\d'
            }
        }
    }
}

Describe 'B2: the card of a finding, the mark and the filter (window side, pure)' {
    BeforeAll {
        foreach ($f in 'GuiModel.ps1', 'GuiView.ps1', 'GuiFix.ps1') { . (Join-Path $script:RepoRoot ('src\Gui\' + $f)) }
        $script:Row = { param($Finding, [bool]$HasFix) $r = ConvertTo-MspkiGuiRow -Finding $Finding; Set-MspkiGuiRowFix -Row $r -Count $(if ($HasFix) { 1 } else { 0 }); $r }
    }
    It 'shows one proven script with its two pills, the lab date, the values to fill and one Open button' {
        $c = Get-MspkiGuiFixCard -Finding (& $script:AsFinding (& $script:Of 'RP-12'))
        $c.HasCard | Should -BeTrue; $c.IsScript | Should -BeTrue; $c.IsQuiet | Should -BeFalse
        $c.Heading | Should -Be 'Proven fix script'
        @($c.Rows).Count | Should -Be 1
        $row = $c.Rows[0]
        $row.Title | Should -Be 'Remove a published template name that has no template object'
        $row.RiskPill.Text | Should -Match '^(Low|Medium|High) risk$'
        $row.RestartPill.Text | Should -Not -BeNullOrEmpty
        $row.Proven | Should -Match '^Proven in a lab on \d{1,2} [A-Z][a-z]{2} \d{4}$'
        $row.Left | Should -Be '1 value to fill'
        $row.OpenTag | Should -Be 'fix:RP-12'
        $row.OpenText | Should -Be 'Open fix script'
        $row.OpenName | Should -Be 'Open the fix script: Remove a published template name that has no template object'
    }
    It 'shows a quiet line for guided steps only and for nothing to repair, and no card for a passing finding' {
        $g = Get-MspkiGuiFixCard -Finding ([pscustomobject]@{ Id = 'F-7'; Status = 'Fail'; StatusCode = 'EXPIRED'; Category = 'CA'; Target = 'x'; Message = 'm'; Diagnosis = [pscustomobject]@{ Topic = 'CA_CERT_EXPIRED' } })
        $g.HasCard | Should -BeTrue; $g.IsQuiet | Should -BeTrue; $g.IsScript | Should -BeFalse
        $g.Say | Should -Be 'No proven fix script for this finding. CA renewal is a key ceremony: never a script. Follow the guided steps below.'
        @($g.Rows).Count | Should -Be 0
        $n = Get-MspkiGuiFixCard -Finding ([pscustomobject]@{ Id = 'F-9'; Status = 'Information'; StatusCode = 'X'; Category = 'CA'; Target = 'x'; Message = 'm'; Diagnosis = [pscustomobject]@{ Topic = 'EXPECTED_OFFLINE' } })
        $n.Heading | Should -Be 'Nothing to repair.'
        (Get-MspkiGuiFixCard -Finding ([pscustomobject]@{ Id = 'F-1'; Status = 'Pass'; StatusCode = 'OK'; Category = 'CA'; Target = 'x'; Message = 'ok'; Diagnosis = [pscustomobject]@{ Topic = 'OK' } })).HasCard | Should -BeFalse
    }
    It 'knows which findings of a run have a proven script: the ids the run attached are checked against the catalog as it is now' {
        $with = & $script:AsFinding (& $script:Of 'RP-01') @{ Id = 'F-1'; FixScripts = @('RP-01') }
        $gone = [pscustomobject]@{ Id = 'F-2'; Status = 'Information'; StatusCode = 'CONFIG_RISK'; Category = 'CA'; Target = 'x'; Endpoint = ''; RelatedCA = ''; Message = 'Delegated certificate managers on x'; Diagnosis = [pscustomobject]@{ Topic = 'ESC7' }; FixScripts = @('RP-09') }
        $plain = & $script:AsFinding (& $script:Of 'RP-06') @{ Id = 'F-3' }
        $map = Get-MspkiGuiFixMap -Findings @($with, $gone, $plain)
        $map['F-1'] | Should -Be 1
        # The run attached an entry whose rule no longer fits this finding: it is not offered.
        $map.ContainsKey('F-2') | Should -BeFalse
        # A finding without stored ids is not looked at when other findings of the run carry them...
        $map.ContainsKey('F-3') | Should -BeFalse
        # ...and is looked at when the results file has no ids at all (written before they existed).
        (Get-MspkiGuiFixMap -Findings @($plain))['F-3'] | Should -Be 1
    }
    It 'filters the Findings page to the rows with a proven script' {
        $a = & $script:Row (& $script:AsFinding (& $script:Of 'RP-01')) $true
        $b = & $script:Row (& $script:AsFinding (& $script:Of 'RP-06')) $false
        Test-MspkiGuiRowFilter -Row $a -FixOnly $true | Should -BeTrue
        Test-MspkiGuiRowFilter -Row $b -FixOnly $true | Should -BeFalse
        Test-MspkiGuiRowFilter -Row $b -FixOnly $false | Should -BeTrue
        @(Get-MspkiGuiFilteredRow -Rows @($a, $b) -FixOnly $true).Count | Should -Be 1
        $a.FixSay | Should -Be 'A proven fix script fits this finding'
        $b.FixSay | Should -Be 'No fix script'
    }
    It 'builds the sheet of one entry with the finding line, the pills and the names for screen readers' {
        $s = Get-MspkiGuiFixSheet -Finding (& $script:AsFinding (& $script:Of 'RP-12')) -EntryId 'RP-12' -FindingTitle 'Template list of Example-Sub-CA'
        $s.Kind | Should -Be 'FixSheet'
        $s.Head | Should -BeLike 'Fix script*RP-12'
        $s.ForFinding | Should -Be 'For finding F-0042: Template list of Example-Sub-CA'
        $s.LeftPill.Text | Should -Be '1 value left to fill'
        $s.LeftPill.Tone | Should -Be 'Warn'
        $s.ScriptLabel | Should -BeLike 'The script (Fix-TemplateNameWithoutObject.ps1, * lines)'
        $s.HasSafety | Should -BeTrue
        (Get-MspkiGuiFixSheet -Finding (& $script:AsFinding (& $script:Of 'RP-04')) -EntryId 'RP-04').LeftPill.Text | Should -Be 'Nothing to fill'
        # An entry that does not fit the finding is not offered.
        Get-MspkiGuiFixSheet -Finding (& $script:AsFinding (& $script:Of 'RP-12')) -EntryId 'RP-01' | Should -BeNullOrEmpty
    }
    It 'saves only under the output root, in the run folder''s fix-scripts folder' {
        Get-MspkiGuiFixSavePath -OutputRoot 'C:\x\out' -RunFolder 'C:\x\out\20261130-101010' -FileName 'Fix-A-F-1.ps1' | Should -Be 'C:\x\out\20261130-101010\fix-scripts\Fix-A-F-1.ps1'
        # A results file opened from outside the output root: the script goes to the output root, never beside that file.
        Get-MspkiGuiFixSavePath -OutputRoot 'C:\x\out' -RunFolder 'D:\elsewhere\run' -FileName 'Fix-A-F-1.ps1' | Should -Be 'C:\x\out\fix-scripts\Fix-A-F-1.ps1'
        Get-MspkiGuiFixSavePath -OutputRoot 'C:\x\out' -RunFolder 'C:\x\out\..\..\Windows' -FileName 'Fix-A-F-1.ps1' | Should -Be 'C:\x\out\fix-scripts\Fix-A-F-1.ps1'
        Get-MspkiGuiFixSavePath -OutputRoot 'C:\x\out' -RunFolder '' -FileName '..\evil.ps1' | Should -Be ''
        Get-MspkiGuiFixSavePath -OutputRoot 'C:\x\out' -RunFolder '' -FileName 'a.cmd' | Should -Be ''
        Get-MspkiGuiFixSavePath -OutputRoot '' -RunFolder '' -FileName 'a.ps1' | Should -Be ''
    }
    It 'answers each action with one sentence in the window' {
        $v = (& $script:View (& $script:AsFinding (& $script:Of 'RP-12')))[0]
        Get-MspkiGuiFixDoneText -What Script -View $v | Should -BeLike 'Copied the script (* lines). 1 value is still to fill.'
        Get-MspkiGuiFixDoneText -What Verify -View $v | Should -Be 'Copied the verify steps.'
        Get-MspkiGuiFixDoneText -What Undo -View $v | Should -Be 'Copied the undo steps.'
        Get-MspkiGuiFixDoneText -What Saved -View $v -Path 'C:\x\out\r\fix-scripts\a.ps1' | Should -Be 'Saved to C:\x\out\r\fix-scripts\a.ps1. It was not opened and not run. 1 value is still to fill.'
        Get-MspkiGuiFixDoneText -What NotSaved -Reason 'the folder is read-only' | Should -Be 'Not saved: the folder is read-only'
    }
}
