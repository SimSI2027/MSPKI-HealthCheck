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
        $f = [ordered]@{ Id = 'F-0042'; Status = [string]$r.Status; StatusCode = [string]$r.StatusCode; Category = [string]$r.Category; Target = [string]$r.Target; Endpoint = ''; RelatedCA = 'Example-Sub-CA'; Confidence = 'Confirmed'
            Message = [string]$r.Message; Diagnosis = [pscustomobject]@{ Topic = [string]$r.Topic } }
        foreach ($k in $More.Keys) { $f[$k] = $More[$k] }
        [pscustomobject]$f
    }
    $script:Of = { param([string]$Entry, [string]$Code = '') @($script:Recorded | Where-Object { $_.Entry -eq $Entry -and (-not $Code -or $_.StatusCode -eq $Code) })[0] }
    # FINISH-1 (owner decisions D23, D26): a script is offered only when the entry is Offerable and the finding's run confirmed the
    # cause it repairs. $script:Offer makes that true for one entry and one finding: it stamps the entry's cause on the finding (with a
    # retirement proof for a removal script). An entry that is under revision, or whose cause the engine cannot confirm yet, is taken
    # through a COPY in the state Offerable on a test cause, so that its view model (values, texts, copy) stays tested while the
    # product does not offer it. Returns { Finding; Catalog }.
    $script:Offer = {
        param([string]$Entry, $Finding)
        & $script:Mod {
            param($id, $f)
            $cat = @(Get-MspkiFixScriptCatalog | ForEach-Object { $_ })
            $e = @($cat | Where-Object { $_.Id -eq $id })[0]
            $cause = [string]$e.Repairs
            $def = $(if ($cause) { Get-MspkiFixCause -Id $cause } else { $null })
            $real = ([string]$e.State -ceq 'Offerable' -and $null -ne $def -and -not ($def.ContainsKey('Confirmable') -and $def.Confirmable -eq $false))
            if (-not $real) {
                $x = $e.Clone(); $x.State = 'Offerable'; $x.StateWhy = ''
                $x.Repairs = $(if ([string]$e.Class -eq 'Removal') { 'ca-host-retired' } else { 'ca-service-stopped' })
                $cause = [string]$x.Repairs
                $cat = @($cat | Where-Object { $_.Id -ne $id -and [string]$_.Repairs -ne $cause }) + @($x)
            }
            $proof = $null
            if ($cause -eq 'ca-installation-retired') { $proof = Get-MspkiCaRetirementProof -Kind InstallationRetired -Subject 'Example-Sub-CA' -CaAnswered $true -CaListsCertificate $false -InAia $false }
            elseif ($cause -eq 'ca-host-retired') { $proof = Get-MspkiCaRetirementProof -Kind HostRetired -Subject 'Example-Sub-CA' -HostName 'old-ca01.corp.example.test' -Dns ([pscustomobject]@{ State = 'NoSuchName'; Detail = 'asked directly: no such name' }) -Directory ([pscustomobject]@{ State = 'NoAccount'; Detail = 'no computer account' }) }
            Add-MspkiConfirmedCause -Finding $f -Cause $cause -Evidence 'Observed in this test run.' -Proof $proof
            [pscustomobject]@{ Finding = $f; Catalog = $cat }
        } $Entry $Finding
    }
    # The view of one entry on a finding whose run confirmed its cause.
    $script:View = { param([string]$Entry, $Finding) $o = & $script:Offer $Entry $Finding; @(& $script:Mod { param($f, $c) Get-MspkiFixScriptView -Finding $f -Catalog $c } $o.Finding $o.Catalog | Where-Object { $_.Id -eq $Entry }) }
    $script:State = { param($Finding) & $script:Mod { param($f) Get-MspkiFixScriptState -Finding $f } $Finding }
}

Describe 'B4: a value is filled from the finding only when it is certain' {
    It 'takes the thumbprint of an NTAuth leftover from the target, and leaves nothing to fill' {
        $v = (& $script:View 'RP-04' (& $script:AsFinding (& $script:Of 'RP-04')))[0]
        $v.Id | Should -Be 'RP-04'
        $p = @($v.Parameters | Where-Object { $_.Name -eq 'Thumbprint' })[0]
        $p.Kind | Should -Be 'Finding'
        $p.KindText | Should -Be 'From this finding'
        $p.Shown | Should -Be "'A9037C6D6F4F37B052FB8E101F5798E86495D108'"
        $v.LeftToFill | Should -Be 0
        $v.LeftText | Should -Be 'Nothing to fill: every value comes from this finding or has a default in the script.'
        $v.Command | Should -Be ".\Fix-NtAuthLeftover.ps1 -Thumbprint 'A9037C6D6F4F37B052FB8E101F5798E86495D108'"
        @($v.Parameters | Where-Object { $_.Name -eq 'BackupPath' })[0].Kind | Should -Be 'Default'
    }
    It 'takes the CA from the finding''s own sentence and leaves the template name as a placeholder that is counted' {
        $v = (& $script:View 'RP-12' (& $script:AsFinding (& $script:Of 'RP-12')))[0]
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
        $v = (& $script:View 'RP-13' $f)[0]
        (@($v.Parameters | Where-Object { $_.Name -eq 'CaName' })[0]).Shown | Should -Be "'Example Issuing CA 01(1)'"
        (@($v.Parameters | Where-Object { $_.Name -eq 'CaHost' })[0]).Kind | Should -Be 'Fill'
    }
    It 'takes an address, a template and a subnet only in their exact shape' {
        $crl = & $script:AsFinding (& $script:Of 'RP-20') @{ Endpoint = 'http://pki.corp.example.test/pki/Example-Sub-CA2.crl' }
        (@((& $script:View 'RP-20' $crl)[0].Parameters | Where-Object { $_.Name -eq 'CrlUrl' })[0]).Shown | Should -Be "'http://pki.corp.example.test/pki/Example-Sub-CA2.crl'"
        # The same finding without an address in that shape: the value is not guessed from the host name.
        $no = & $script:AsFinding (& $script:Of 'RP-20') @{ Endpoint = 'pki.corp.example.test' }
        (@((& $script:View 'RP-20' $no)[0].Parameters | Where-Object { $_.Name -eq 'CrlUrl' })[0]).Kind | Should -Be 'Fill'
        $tpl = & $script:AsFinding (& $script:Of 'RP-14') @{ Endpoint = 'CN=ExampleWebServerCopy,CN=Certificate Templates,CN=Public Key Services,CN=Services,CN=Configuration,DC=corp,DC=example,DC=test' }
        $tv = (& $script:View 'RP-14' $tpl)[0]
        (@($tv.Parameters | Where-Object { $_.Name -eq 'TemplateName' })[0]).Shown | Should -Be "'ExampleWebServerCopy'"
        $tv.LeftToFill | Should -Be 0
        $zone = (& $script:View 'RP-02' (& $script:AsFinding (& $script:Of 'RP-02')))[0]
        (@($zone.Parameters | Where-Object { $_.Name -eq 'Subnet24' })[0]).Shown | Should -Be "'192.0.2'"
        $zone.LeftNames | Should -Be @('Hosts')
    }
    It 'quotes a value as one PowerShell literal' {
        & $script:Mod { ConvertTo-MspkiFixScriptLiteral -Value "O'Brien CA" } | Should -Be "'O''Brien CA'"
        $f = & $script:AsFinding (& $script:Of 'RP-12') @{ Message = "O'Brien CA; publishes 1 template name(s) for which no template object exists in AD." }
        (@((& $script:View 'RP-12' $f)[0].Parameters | Where-Object { $_.Name -eq 'CaName' })[0]).Shown | Should -Be "'O''Brien CA;'"
    }
    It 'says on which host to run it when the finding names that host' {
        $v = (& $script:View 'RP-06' (& $script:AsFinding (& $script:Of 'RP-06') @{ Endpoint = 'root-ca01.corp.example.test' }))[0]
        $v.HostInFinding | Should -Be 'root-ca01.corp.example.test'
        (& $script:View 'RP-06' (& $script:AsFinding (& $script:Of 'RP-06')))[0].HostInFinding | Should -Be ''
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
        $v = (& $script:View 'RP-05' (& $script:AsFinding (& $script:Of 'RP-05')))[0]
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
        $v.ProvenText | Should -Be 'Proven in a lab on 5 Dec 2026'
        # GUI-7 W-04: the development session's name is not shown.
        $v.ProofLine | Should -Be 'Injected 2026-12-05, detected 2026-12-05, fixed 2026-12-05, verified 2026-12-05, undone 2026-12-05.'
        $v.Honest | Should -Be 'A proof in a lab is not a guarantee for your environment. Read the script, and try it where a mistake is cheap, before you run it in production. This tool never runs it.'
        $low = (& $script:View 'RP-01' (& $script:AsFinding (& $script:Of 'RP-01')))[0]
        # No pill is green on a change to a production PKI (AUDIT-6B A6B-15): Low is shown in the neutral tone.
        $low.RiskPill | Should -Be 'Low risk'; $low.RiskTone | Should -Be 'Neutral'
        $low.RestartKind | Should -Be 'None'; $low.RestartPill | Should -Be 'No restart'; $low.RestartTone | Should -Be 'Neutral'
        $low.ScriptLines | Should -Be (@(([string]$low.Script) -split "`r?`n")).Count
    }
}

Describe 'B5: what is copied and saved' {
    It 'copies a comment header that names the finding and the catalog entry, then the script unchanged' {
        $f = & $script:AsFinding (& $script:Of 'RP-12')
        $v = (& $script:View 'RP-12' $f)[0]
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
        $v = (& $script:View 'RP-01' (& $script:AsFinding (& $script:Of 'RP-01')))[0]
        $v.CopyVerify | Should -BeLike 'How to verify the fix "Start Certificate Services on a CA host" (catalog entry RP-01) for finding F-0042:*The script ends with "Result: fixed"*'
        $v.CopyUndo | Should -BeLike 'How to undo the fix "Start Certificate Services on a CA host" (catalog entry RP-01) for finding F-0042:*Stop-Service CertSvc*'
    }
    It 'names the saved file after the script and the finding, with safe characters only' {
        $v = (& $script:View 'RP-01' (& $script:AsFinding (& $script:Of 'RP-01') @{ Id = 'F:00/42*?' }))[0]
        $v.FileName | Should -Be 'Fix-CaServiceStopped-F-00-42.ps1'
        $v.FileName | Should -Match '^[A-Za-z0-9._-]+\.ps1$'
    }
}

Describe 'B1: the states of a finding' {
    It 'one fix script, for a cause the run confirmed: the cause and what was observed come first' {
        $o = & $script:Offer 'RP-01' (& $script:AsFinding (& $script:Of 'RP-01'))
        $s = & $script:State $o.Finding
        $s.State | Should -Be 'One'
        $s.Count | Should -Be 1
        $s.Heading | Should -Be 'Fix script for a confirmed cause'
        $s.Views[0].Id | Should -Be 'RP-01'
        $s.Views[0].RepairsLine | Should -Be 'Repairs: Certificate Services on the CA host is stopped.'
        $s.Views[0].ConfirmedLine | Should -Be 'Confirmed by this run: Observed in this test run.'
        $s.Views[0].IsRemoval | Should -BeFalse
    }
    It 'nothing for the same finding when the run confirmed no cause: the rule alone is never an offer' {
        $s = & $script:State (& $script:AsFinding (& $script:Of 'RP-01'))
        $s.State | Should -Be 'NotConfirmed'
        $s.Count | Should -Be 0
        $s.HasScript | Should -BeFalse
        $s.Heading | Should -Be 'No fix script is offered for this finding.'
        $s.Why | Should -Be 'A script exists for one cause of this problem (Certificate Services on the CA host is stopped), but this run did not confirm that cause.'
        $s.Text | Should -Be 'Follow the guided steps below to find the cause.'
    }
    It 'several fix scripts, each for a cause the run confirmed: nothing is chosen for the user' {
        $f = & $script:AsFinding (& $script:Of 'RP-01')
        & $script:Mod { param($x) Add-MspkiConfirmedCause -Finding $x -Cause 'ca-service-stopped' -Evidence 'The service state was read: Stopped.'; Add-MspkiConfirmedCause -Finding $x -Cause 'ocsp-service-stopped' -Evidence 'The Online Responder service state was read: Stopped.' } $f
        $two = & $script:State $f
        $two.State | Should -Be 'Several'
        $two.Count | Should -Be 2
        $two.Heading | Should -Be '2 fix scripts, each for a cause this run confirmed'
        $two.Text | Should -Be 'Choose by the cause each one repairs. Nothing is chosen for you.'
        @($two.Views | ForEach-Object { $_.Id } | Sort-Object) | Should -Be @('RP-01', 'RP-18')
        @($two.Views | ForEach-Object { $_.RepairsLine } | Select-Object -Unique).Count | Should -Be 2
    }
    It 'a script that is being revised: said in one line, with the guided steps' {
        $s = & $script:State (& $script:AsFinding (& $script:Of 'RP-06'))
        $s.State | Should -Be 'UnderRevision'
        $s.Count | Should -Be 0
        $s.Heading | Should -Be 'No fix script is offered for this finding.'
        $s.Why | Should -Be 'A proven script for this problem is being revised.'
        $s.Text | Should -Be 'Use the guided steps below.'
    }
    It 'guided steps only, with the reason there is no script' {
        $f = [pscustomobject]@{ Id = 'F-0007'; Status = 'Fail'; StatusCode = 'EXPIRED'; Category = 'CA'; Target = 'Example-Sub-CA'; Message = 'The CA certificate has expired.'; Diagnosis = [pscustomobject]@{ Topic = 'CA_CERT_EXPIRED' } }
        $s = & $script:State $f
        $s.State | Should -Be 'Guided'
        $s.Count | Should -Be 0
        $s.Heading | Should -Be 'No fix script is offered for this finding.'
        $s.Why | Should -Be 'CA renewal is a key ceremony: never a script.'
        $s.Text | Should -Be 'Follow the guided steps below.'
    }
    It 'guided steps for a topic whose script is about another case than this finding' {
        $f = [pscustomobject]@{ Id = 'F-0008'; Status = 'Fail'; StatusCode = 'HTTP_404'; Category = 'AIA'; Target = 'pki.corp.example.test'; Endpoint = 'http://pki.corp.example.test/pki/Example-Sub-CA.crt'; Message = 'The CA certificate address answers HTTP 404.'; Diagnosis = [pscustomobject]@{ Topic = 'HTTP_NOT_FOUND' } }
        $s = & $script:State $f
        $s.State | Should -Be 'Guided'
        $s.Why | Should -Be 'No script fits what this finding says.'
    }
    It 'nothing to repair, and no card at all for a note' {
        $f = [pscustomobject]@{ Id = 'F-0009'; Status = 'Warning'; StatusCode = 'NOT_TESTED'; Category = 'CA'; Target = 'Example-Sub-CA'; Message = 'The CA settings were not read.'; Diagnosis = [pscustomobject]@{ Topic = 'CA_SETTINGS_NEEDS_RIGHTS' } }
        $s = & $script:State $f
        $s.State | Should -Be 'NothingToRepair'
        $s.Heading | Should -Be 'Nothing to repair.'
        $s.Why | Should -Be 'The running account lacks the rights; run the check as an administrator of the CA host.'
        # A6A-07: a note (Information) is a normal state, not a repair that was left undone: it gets no card.
        $n = [pscustomobject]@{ Id = 'F-0010'; Status = 'Information'; StatusCode = 'NOT_APPLICABLE'; Category = 'CA'; Target = 'Example-Root-CA2'; Message = 'Offline root.'; Diagnosis = [pscustomobject]@{ Topic = 'EXPECTED_OFFLINE' } }
        (& $script:State $n).State | Should -Be 'None'
        (& $script:State $n).HasCard | Should -BeFalse
    }
    It 'no card for a passing finding or a finding without a topic' {
        (& $script:State ([pscustomobject]@{ Id = 'F-1'; Status = 'Pass'; StatusCode = 'OK'; Category = 'CA'; Target = 'x'; Message = 'ok'; Diagnosis = [pscustomobject]@{ Topic = 'OK' } })).State | Should -Be 'None'
        (& $script:State ([pscustomobject]@{ Id = 'F-2'; Status = 'Warning'; StatusCode = 'X'; Category = 'CA'; Target = 'x'; Message = 'm'; Diagnosis = $null })).State | Should -Be 'None'
    }
    It 'never shows an entry that is under revision or withdrawn, even when its rule fits and a cause is confirmed' {
        $f = [pscustomobject]@{ Id = 'F-3'; Status = 'Warning'; StatusCode = 'STALE_DATA'; Category = 'OCSP'; Target = 'ocsp.corp.example.test'; RelatedCA = 'Example-Sub-CA'; Message = 'cached'; Diagnosis = [pscustomobject]@{ Topic = 'OCSP_CACHED_ANSWER' } }
        & $script:Mod { param($x) Add-MspkiConfirmedCause -Finding $x -Cause 'ca-service-stopped' -Evidence 'Observed in this test run.' } $f
        foreach ($state in 'UnderRevision', 'Withdrawn') {
            $s = & $script:Mod {
                param($finding, $st)
                $cat = @(Get-MspkiFixScriptCatalog | ForEach-Object { $_ })
                $rp25 = @($cat | Where-Object { $_.Id -eq 'RP-25' })[0].Clone(); $rp25.AppliesTo = @(@{ Topic = 'OCSP_CACHED_ANSWER' }); $rp25.State = $st; $rp25.StateWhy = 'test'; $rp25.Repairs = 'ca-service-stopped'
                Get-MspkiFixScriptState -Finding $finding -Catalog (@($cat | Where-Object { $_.Id -notin @('RP-25', 'RP-01') }) + @($rp25))
            } $f $state
            $s.Count | Should -Be 0 -Because $state
            $s.HasScript | Should -BeFalse -Because $state
            if ($state -eq 'UnderRevision') { $s.State | Should -Be 'UnderRevision' }
            else {
                # A withdrawn entry is never mentioned: the finding says what its topic says and nothing more.
                $s.State | Should -Be 'NothingToRepair'
                ($s | ConvertTo-Json -Depth 4) | Should -Not -Match 'revised|withdrawn|RP-25'
            }
        }
    }
    It 'gives every recorded lab finding the view of its entry, complete and valid, once the cause is confirmed' {
        foreach ($r in $script:Recorded) {
            $views = @(& $script:View ([string]$r.Entry) (& $script:AsFinding $r))
            @($views | ForEach-Object { $_.Id }) | Should -Contain ([string]$r.Entry) -Because ('{0} {1}' -f $r.Entry, $r.StatusCode)
            foreach ($v in $views) {
                $errs = $null; [void][System.Management.Automation.Language.Parser]::ParseInput([string]$v.CopyScript, [ref]$null, [ref]$errs)
                @($errs).Count | Should -Be 0 -Because $v.Id
                @($v.Parameters | Where-Object { $_.Kind -eq 'Fill' -or $_.Kind -eq 'Decide' }).Count | Should -Be $v.LeftToFill
                [string]$v.RepairsLine | Should -Match '^Repairs: \S' -Because $v.Id
                [string]$v.ConfirmedLine | Should -Match '^Confirmed by this run: \S' -Because $v.Id
            }
        }
    }
    It 'offers nothing for a recorded lab finding as it is stored: it carries no confirmed cause' {
        foreach ($r in $script:Recorded) {
            $f = & $script:AsFinding $r
            @(& $script:Mod { param($x) Get-MspkiFixScriptView -Finding $x } $f).Count | Should -Be 0 -Because ('{0} {1}' -f $r.Entry, $r.StatusCode)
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
    It 'shows one fix script with the cause it repairs first, then its two pills, the lab date, the values to fill and one Open button' {
        $o = & $script:Offer 'RP-12' (& $script:AsFinding (& $script:Of 'RP-12'))
        $c = Get-MspkiGuiFixCard -Finding $o.Finding
        $c.HasCard | Should -BeTrue; $c.IsScript | Should -BeTrue; $c.IsQuiet | Should -BeFalse
        $c.Heading | Should -Be 'Fix script for a confirmed cause'
        @($c.Rows).Count | Should -Be 1
        $row = $c.Rows[0]
        $row.Repairs | Should -Be 'Repairs: A CA publishes a template name for which Active Directory holds no template object.'
        $row.Confirmed | Should -Be 'Confirmed by this run: Observed in this test run.'
        $row.Say | Should -BeLike 'Repairs: A CA publishes a template name*Confirmed by this run:*Remove a published template name*'
        $c.Say | Should -BeLike 'Fix script for a confirmed cause. Repairs: *'
        $row.IsRemoval | Should -BeFalse
        $row.Title | Should -Be 'Remove a published template name that has no template object'
        $row.RiskPill.Text | Should -Match '^(Low|Medium|High) risk$'
        $row.RestartPill.Text | Should -Not -BeNullOrEmpty
        $row.Proven | Should -Match '^Proven in a lab on \d{1,2} [A-Z][a-z]{2} \d{4}$'
        $row.Left | Should -Be '1 value to fill'
        $row.OpenTag | Should -Be 'fix:RP-12'
        $row.OpenText | Should -Be 'Open fix script'
        $row.OpenName | Should -Be 'Open the fix script that repairs this cause: A CA publishes a template name for which Active Directory holds no template object. Script: Remove a published template name that has no template object'
        # The same finding without a confirmed cause: a quiet line, no row, no Open button.
        $q = Get-MspkiGuiFixCard -Finding (& $script:AsFinding (& $script:Of 'RP-12'))
        $q.IsScript | Should -BeFalse; $q.IsQuiet | Should -BeTrue; @($q.Rows).Count | Should -Be 0
        $q.Say | Should -Be 'No fix script is offered for this finding. A script exists for one cause of this problem (A CA publishes a template name for which Active Directory holds no template object), but this run did not confirm that cause. Follow the guided steps below to find the cause.'
    }
    It 'shows a quiet line for guided steps only and for nothing to repair, and no card for a passing finding' {
        $g = Get-MspkiGuiFixCard -Finding ([pscustomobject]@{ Id = 'F-7'; Status = 'Fail'; StatusCode = 'EXPIRED'; Category = 'CA'; Target = 'x'; Message = 'm'; Diagnosis = [pscustomobject]@{ Topic = 'CA_CERT_EXPIRED' } })
        $g.HasCard | Should -BeTrue; $g.IsQuiet | Should -BeTrue; $g.IsScript | Should -BeFalse
        $g.Say | Should -Be 'No fix script is offered for this finding. CA renewal is a key ceremony: never a script. Follow the guided steps below.'
        @($g.Rows).Count | Should -Be 0
        $n = Get-MspkiGuiFixCard -Finding ([pscustomobject]@{ Id = 'F-9'; Status = 'Warning'; StatusCode = 'X'; Category = 'CA'; Target = 'x'; Message = 'm'; Diagnosis = [pscustomobject]@{ Topic = 'CA_SETTINGS_NEEDS_RIGHTS' } })
        $n.Heading | Should -Be 'Nothing to repair.'
        # A script under revision: one quiet line that says so and sends the reader to the guided steps.
        $u = Get-MspkiGuiFixCard -Finding (& $script:AsFinding (& $script:Of 'RP-06'))
        $u.IsQuiet | Should -BeTrue
        $u.Say | Should -Be 'No fix script is offered for this finding. A proven script for this problem is being revised. Use the guided steps below.'
        # A note gets no card (A6A-07).
        (Get-MspkiGuiFixCard -Finding ([pscustomobject]@{ Id = 'F-8'; Status = 'Information'; StatusCode = 'X'; Category = 'CA'; Target = 'x'; Message = 'm'; Diagnosis = [pscustomobject]@{ Topic = 'EXPECTED_OFFLINE' } })).HasCard | Should -BeFalse
        (Get-MspkiGuiFixCard -Finding ([pscustomobject]@{ Id = 'F-1'; Status = 'Pass'; StatusCode = 'OK'; Category = 'CA'; Target = 'x'; Message = 'ok'; Diagnosis = [pscustomobject]@{ Topic = 'OK' } })).HasCard | Should -BeFalse
    }
    It 'knows which findings of a run are offered a script: only those whose run confirmed a cause, checked against the catalog as it is now' {
        $with = (& $script:Offer 'RP-01' (& $script:AsFinding (& $script:Of 'RP-01') @{ Id = 'F-1' })).Finding
        # Ids stored by an earlier build are never trusted: this finding carries one and no confirmed cause.
        $old = & $script:AsFinding (& $script:Of 'RP-01') @{ Id = 'F-2'; FixScripts = @('RP-01') }
        # A confirmed cause that only an under-revision entry is about: not offered.
        $rev = & $script:AsFinding (& $script:Of 'RP-06') @{ Id = 'F-3'; FixScripts = @('RP-06') }
        # A bare cause id (no evidence sentence), as a hand-edited results file could carry: not a confirmed cause.
        $bare = & $script:AsFinding (& $script:Of 'RP-01') @{ Id = 'F-4'; ConfirmedCauses = @('ca-service-stopped') }
        $map = Get-MspkiGuiFixMap -Findings @($with, $old, $rev, $bare)
        @($map.Keys) | Should -Be @('F-1')
        $map['F-1'] | Should -Be 1
        # A results file written before causes were confirmed offers nothing at all.
        (Get-MspkiGuiFixMap -Findings @($old, $rev)).Count | Should -Be 0
        # The same after a round trip through JSON (what the window reads from results.json).
        $back = $with | ConvertTo-Json -Depth 6 | ConvertFrom-Json
        (Get-MspkiGuiFixMap -Findings @($back))['F-1'] | Should -Be 1
    }
    It 'filters the Findings page to the rows with a fix script' {
        $a = & $script:Row (& $script:AsFinding (& $script:Of 'RP-01')) $true
        $b = & $script:Row (& $script:AsFinding (& $script:Of 'RP-06')) $false
        Test-MspkiGuiRowFilter -Row $a -FixOnly $true | Should -BeTrue
        Test-MspkiGuiRowFilter -Row $b -FixOnly $true | Should -BeFalse
        Test-MspkiGuiRowFilter -Row $b -FixOnly $false | Should -BeTrue
        @(Get-MspkiGuiFilteredRow -Rows @($a, $b) -FixOnly $true).Count | Should -Be 1
        $a.FixSay | Should -Be 'A fix script for a cause this run confirmed'
        $b.FixSay | Should -Be 'No fix script'
    }
    It 'builds the sheet of one entry with the finding line, the pills and the names for screen readers' {
        $o = & $script:Offer 'RP-12' (& $script:AsFinding (& $script:Of 'RP-12'))
        $s = Get-MspkiGuiFixSheet -Finding $o.Finding -EntryId 'RP-12' -FindingTitle 'Template list of Example-Sub-CA'
        $s.Kind | Should -Be 'FixSheet'
        $s.RepairsLine | Should -BeLike 'Repairs: A CA publishes a template name*'
        $s.NeedsConfirm | Should -BeFalse; $s.Locked | Should -BeFalse
        # One script offered and none named: that one opens (nothing to choose).
        (Get-MspkiGuiFixSheet -Finding $o.Finding).Id | Should -Be 'RP-12'
        # GUI-7 W-04: no id in the header; both ids in the support line at the foot.
        $s.Head | Should -Be 'Fix script'
        $s.ForFinding | Should -Be 'For the finding: Template list of Example-Sub-CA'
        $s.SupportLine | Should -Be 'Reference for support: script RP-12, finding F-0042.'
        $s.LeftPill.Text | Should -Be '1 value left to fill'
        $s.LeftPill.Tone | Should -Be 'Warn'
        $s.ScriptLabel | Should -BeLike 'The script (Fix-TemplateNameWithoutObject.ps1, * lines)'
        $s.HasSafety | Should -BeTrue
        # An entry whose cause the run did not confirm is not offered, and nothing is offered without a confirmed cause.
        Get-MspkiGuiFixSheet -Finding $o.Finding -EntryId 'RP-01' | Should -BeNullOrEmpty
        Get-MspkiGuiFixSheet -Finding (& $script:AsFinding (& $script:Of 'RP-12')) -EntryId 'RP-12' | Should -BeNullOrEmpty
    }
    It 'opens no sheet for "the first" of several scripts: the user chooses the cause (owner decision D24)' {
        $f = & $script:AsFinding (& $script:Of 'RP-01')
        & $script:Mod { param($x) Add-MspkiConfirmedCause -Finding $x -Cause 'ca-service-stopped' -Evidence 'The service state was read: Stopped.'; Add-MspkiConfirmedCause -Finding $x -Cause 'ocsp-service-stopped' -Evidence 'The Online Responder service state was read: Stopped.' } $f
        $c = Get-MspkiGuiFixCard -Finding $f
        $c.Heading | Should -Be '2 fix scripts, each for a cause this run confirmed'
        $c.Text | Should -Be 'Choose by the cause each one repairs. Nothing is chosen for you.'
        @($c.Rows | ForEach-Object { $_.OpenText } | Select-Object -Unique) | Should -Be @('Open')
        @($c.Rows | ForEach-Object { $_.Repairs } | Select-Object -Unique).Count | Should -Be 2
        Get-MspkiGuiFixSheet -Finding $f | Should -BeNullOrEmpty
        (Get-MspkiGuiFixSheet -Finding $f -EntryId 'RP-18').Id | Should -Be 'RP-18'
    }
    It 'says on the row and the sheet that a script repairs something Windows PKI does not need (RP-02, optional)' {
        # FIX-8: RP-02 is under revision; its view is taken through the in-memory offerable copy ($script:Offer), as for every such entry.
        $o = & $script:Offer 'RP-02' (& $script:AsFinding (& $script:Of 'RP-02'))
        $st = & $script:Mod { param($f, $c) Get-MspkiFixScriptState -Finding $f -Catalog $c } $o.Finding $o.Catalog
        $c = Get-MspkiGuiFixCard -Finding $o.Finding -State $st
        (Get-MspkiGuiFixSheet -Finding $o.Finding -EntryId 'RP-02' -Views $st.Views).HasOptional | Should -BeTrue
        @($c.Rows | Where-Object { $_.Id -eq 'RP-02' })[0].OptionalText | Should -Not -BeNullOrEmpty
    }
    It 'keeps a removal script locked until the name of the retired CA is typed: the locked sheet holds no script text (owner decision D25)' {
        $o = & $script:Offer 'RP-04' (& $script:AsFinding (& $script:Of 'RP-04'))
        $c = Get-MspkiGuiFixCard -Finding $o.Finding
        $c.Rows[0].IsRemoval | Should -BeTrue
        $c.Rows[0].RemovalText | Should -Be 'Removal script: you confirm in words that the earlier installation of the CA is retired before it can be copied.'
        $c.Rows[0].Repairs | Should -Be 'Repairs: The certificate belongs to an earlier installation of a CA that now runs under the same name with another certificate.'
        $s = Get-MspkiGuiFixSheet -Finding $o.Finding -EntryId 'RP-04'
        $s.NeedsConfirm | Should -BeTrue; $s.Confirmed | Should -BeFalse; $s.Locked | Should -BeTrue
        ([string]$s.Script + [string]$s.CopyScript + [string]$s.Command) | Should -BeNullOrEmpty
        $s.LockedText | Should -Be 'The script is shown, and can be copied or saved, after you type the name of the CA above. Until then this screen holds no script text.'
        $s.ConfirmPrompt | Should -Be 'Type the name of the CA to confirm that the earlier installation of Example-Sub-CA is retired: Example-Sub-CA'
        $s.ConfirmBoxName | Should -Be 'Name of the CA. Type Example-Sub-CA to confirm that the earlier installation of Example-Sub-CA is retired.'
        Get-MspkiGuiFixDoneText -What NeedsConfirm -View $s | Should -Be 'Nothing was copied or saved. This is a removal script: first type the name of the CA (Example-Sub-CA) in the box that confirms the retirement.'
        foreach ($typed in '', ' ', 'yes', 'I confirm', 'Example-Sub-CA2', 'Example') {
            Test-MspkiGuiFixConfirm -View $s -Typed $typed | Should -BeFalse -Because ('typed "{0}"' -f $typed)
            (Get-MspkiGuiFixSheet -Finding $o.Finding -EntryId 'RP-04' -Typed $typed).Locked | Should -BeTrue -Because ('typed "{0}"' -f $typed)
        }
        $open = Get-MspkiGuiFixSheet -Finding $o.Finding -EntryId 'RP-04' -Typed '  example-sub-ca '
        $open.Locked | Should -BeFalse; $open.Confirmed | Should -BeTrue
        $open.LeftPill.Text | Should -Be 'Nothing to fill'
        $open.Script | Should -Not -BeNullOrEmpty
        $open.CopyScript | Should -BeLike '*# REMOVAL SCRIPT. The window released this text only after the name of the CA was typed to confirm that the earlier installation of Example-Sub-CA is retired. If that is not so, do not run it.*'
        Get-MspkiGuiFixDoneText -What Confirmed -View $open | Should -Be 'You confirmed that the earlier installation of Example-Sub-CA is retired. Copy and Save now work.'
        # Without a CA name on the finding a removal script is not offered at all: there is nothing to confirm in words.
        $noCa = & $script:Offer 'RP-04' (& $script:AsFinding (& $script:Of 'RP-04') @{ RelatedCA = '' })
        Get-MspkiGuiFixSheet -Finding $noCa.Finding -EntryId 'RP-04' | Should -BeNullOrEmpty
        (Get-MspkiGuiFixCard -Finding $noCa.Finding).IsScript | Should -BeFalse
        # A removal script can never become a one-click fix.
        & $script:Mod { Test-MspkiFixScriptButtonEligible -Entry (@(Get-MspkiFixScriptCatalog | Where-Object { $_.Id -eq 'RP-04' })[0]) } | Should -BeFalse
        & $script:Mod { Test-MspkiFixScriptButtonEligible -Entry (@(Get-MspkiFixScriptCatalog | Where-Object { $_.Id -eq 'RP-01' })[0]) } | Should -BeTrue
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
        $v = (& $script:View 'RP-12' (& $script:AsFinding (& $script:Of 'RP-12')))[0]
        Get-MspkiGuiFixDoneText -What Script -View $v | Should -BeLike 'Copied the script (* lines). 1 value is still to fill.'
        Get-MspkiGuiFixDoneText -What Verify -View $v | Should -Be 'Copied the verify steps.'
        Get-MspkiGuiFixDoneText -What Undo -View $v | Should -Be 'Copied the undo steps.'
        Get-MspkiGuiFixDoneText -What Saved -View $v -Path 'C:\x\out\r\fix-scripts\a.ps1' | Should -Be 'Saved to C:\x\out\r\fix-scripts\a.ps1. It was not opened and not run. 1 value is still to fill.'
        Get-MspkiGuiFixDoneText -What NotSaved -Reason 'the folder is read-only' | Should -Be 'Not saved: the folder is read-only'
    }
}
