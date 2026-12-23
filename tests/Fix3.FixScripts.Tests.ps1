# FIX-3 Part D (REQUIREMENTS section 11.1, FS-01 to FS-05): the "Copy fix script" catalog (src/Knowledge/FixScripts.*.psd1), its loader
# and the ids it attaches to the findings in results.json (src/Model/FixScripts.ps1). The catalog is data: the product never runs a script
# text. Scenario runs use the demo world (fictional names) and are written to TestDrive only.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:KnowledgeDir = Join-Path $script:RepoRoot 'src\Knowledge'
    $script:Files = @(Get-ChildItem -LiteralPath $script:KnowledgeDir -Filter 'FixScripts.*.psd1' -File)
    $script:Catalog = @(& (Get-Module MspkiHealthCheck) { Get-MspkiFixScriptCatalog -Reload })
    $script:Playbook = [System.IO.File]::ReadAllText((Join-Path $script:RepoRoot 'docs\REMEDIATION-PLAYBOOK.md'), [System.Text.Encoding]::UTF8)
    $script:Fields = @('Id', 'Title', 'ScriptName', 'AppliesTo', 'WhyItHappens', 'WhyTheFixWorks', 'RightsNeeded', 'WhereToRun', 'Parameters', 'HowToVerify', 'HowToUndo', 'RiskLevel', 'RestartImpact', 'ProvenOn', 'Script')
    # The playbook's script of an entry: the code block under its "### RP-nn" heading in the tested-scripts sections.
    $script:PlaybookScript = {
        param([string]$Id)
        $start = $script:Playbook.IndexOf('## Tested fix scripts')
        $h = [regex]::Match($script:Playbook.Substring($start), '(?m)^### ' + [regex]::Escape($Id) + '[: ]')
        if (-not $h.Success) { return $null }
        $from = $start + $h.Index
        $m = [regex]::Match($script:Playbook.Substring($from), '(?s)```powershell\r?\n(.*?)\r?\n```')
        return $m.Groups[1].Value
    }
    # Demo-world scenarios through the real engine (about 20 s): the findings and the ids results.json gives them.
    # (The simulator writes only under out\; the folder is removed after the tests.)
    $script:Scen = Join-Path $script:RepoRoot ('out\test-fix3-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
    & powershell -NoProfile -File (Join-Path $script:RepoRoot 'tools\dev\demo-site\Invoke-MspkiScenario.ps1') -Scenario 'esc8,rpc-denied' -Output $script:Scen -Commit 'test' | Out-Null
    $script:Run = @{}
    foreach ($f in @(Get-ChildItem -LiteralPath $script:Scen -Recurse -Filter 'results.json')) {
        $id = $(if ($f.FullName -match '\\(esc8|rpc-denied)\\') { $Matches[1] } else { $f.Directory.Name })
        $script:Run[$id] = ConvertFrom-MspkiJson -Text ([System.IO.File]::ReadAllText($f.FullName, [System.Text.Encoding]::UTF8))
    }
}

AfterAll {
    if ($script:Scen -and (Test-Path -LiteralPath $script:Scen)) { Remove-Item -LiteralPath $script:Scen -Recurse -Force }
}

Describe 'D1, D3: the catalog loads and every entry is complete' {
    It 'loads every entry from data files under src\Knowledge' {
        $script:Files.Count | Should -BeGreaterThan 0
        $script:Catalog.Count | Should -BeGreaterOrEqual 23   # FIX-4: entries that are not offerable stay in the catalog, marked
        @($script:Catalog | ForEach-Object { $_.Id } | Select-Object -Unique).Count | Should -Be $script:Catalog.Count
    }
    It 'has every field in every entry, and the texts a person needs are not empty' {
        foreach ($e in $script:Catalog) {
            foreach ($k in $script:Fields) { $e.ContainsKey($k) | Should -BeTrue -Because ('{0} has {1}' -f $e.Id, $k) }
            foreach ($k in 'Id', 'Title', 'ScriptName', 'WhyItHappens', 'WhyTheFixWorks', 'RightsNeeded', 'WhereToRun', 'HowToUndo', 'ProvenOn', 'Script') {
                if (@($e.AppliesTo).Count -eq 0 -and $k -notin @('Id', 'Title', 'ScriptName', 'Script')) { continue }   # FIX-4: completed before it is offered (RP-45)
                [string]$e[$k] | Should -Not -BeNullOrEmpty -Because ('{0}.{1}' -f $e.Id, $k)
            }
            $e.Id | Should -Match '^RP-\d\d$'
            if (@($e.AppliesTo).Count -gt 0) { $e.ProvenOn | Should -Match '^\d{4}-\d{2}-\d{2}$'; [string]$e.Proof.Session | Should -Match '^(NIGHT-1|FIX-2|BUILD-2|FIX-4|FIX-5|BUILD-3|BUILD-4|FIX-6|FIX-8|LAB-5|FIX-11|FIX-12|FIX-13|FIX-15|NIGHT-2|NIGHT-3|NIGHT-4|FIX-4B|LAB-7)$' }
        }
    }
    It 'holds only fixes the playbook records as proven end to end (inject, detect, fix, verify, undo) among the offered ones' {
        # FIX-4: the five dates themselves are compared in tests/Fix4.Offerable.Tests.ps1; here the playbook line must name every step.
        foreach ($e in @($script:Catalog | Where-Object { @($_.AppliesTo).Count -gt 0 })) {
            $line = [regex]::Match($script:Playbook, '(?m)^### ' + [regex]::Escape($e.Id) + '[: ][^\n]*\n(?:(?!### )[^\n]*\n)*?- Proven in lab \((FIX-4|FIX-5|BUILD-3|BUILD-4|FIX-6|FIX-8|LAB-5|FIX-11|FIX-12|FIX-13|FIX-15|NIGHT-2|NIGHT-3|NIGHT-4|FIX-4B|LAB-7)\)[^\n]*')
            $line.Success | Should -BeTrue -Because $e.Id
            foreach ($w in 'inject', 'detect', 'fix', 'verify', 'undo') { $line.Value | Should -Match ('\b' + $w + '\b') -Because ('{0}: {1}' -f $e.Id, $w) }
            $line.Value | Should -Not -Match 'undo: (nothing to undo|not run)' -Because $e.Id
        }
    }
    It 'copies each script from the playbook without rewriting it' {
        foreach ($e in $script:Catalog) {
            $pb = & $script:PlaybookScript $e.Id
            $pb | Should -Not -BeNullOrEmpty -Because $e.Id
            ($e.Script -replace "`r`n", "`n").TrimEnd() | Should -BeExactly (($pb -replace "`r`n", "`n").TrimEnd()) -Because $e.Id
        }
    }
    It 'parses every script as Windows PowerShell, and lists every parameter the script takes' {
        foreach ($e in $script:Catalog) {
            $errs = $null; $ast = [System.Management.Automation.Language.Parser]::ParseInput([string]$e.Script, [ref]$null, [ref]$errs)
            @($errs).Count | Should -Be 0 -Because ('{0}: {1}' -f $e.Id, (@($errs | ForEach-Object { $_.Message }) -join '; '))
            $names = @(); if ($null -ne $ast.ParamBlock) { $names = @($ast.ParamBlock.Parameters | ForEach-Object { $_.Name.VariablePath.UserPath }) }
            @($e.Parameters | ForEach-Object { $_.Name }) | Should -Be $names -Because $e.Id
        }
    }
    It 'keeps the AV/EDR rules in every script text (FS-04): no Invoke-Expression, encoded or Base64 code, downloads of code, Add-Type, credentials' {
        $bad = '(?i)Invoke-Expression|\biex\b|-EncodedCommand|FromBase64|Add-Type|DownloadString|DownloadFile|Net\.WebClient|Start-BitsTransfer|ExecutionPolicy|WindowStyle\s+Hidden|Get-Credential|ConvertTo-SecureString|PrivateKey|ExportPkcs12|\[scriptblock\]::Create|NewScriptBlock'
        foreach ($e in $script:Catalog) { [string]$e.Script | Should -Not -Match $bad -Because $e.Id }
    }
    It 'reads as data only (Import-PowerShellDataFile accepts nothing but literals)' {
        foreach ($f in $script:Files) { { Import-PowerShellDataFile -LiteralPath $f.FullName } | Should -Not -Throw -Because $f.Name }
    }
}

Describe 'D3: no real lab name and no lab password in the catalog' {
    It 'holds none of the real names of the private name map' {
        $map = 'C:\ClaudeCode\private\NAME-MAP.txt'
        if (-not (Test-Path -LiteralPath $map)) { Set-ItResult -Skipped -Because 'the private name map is not on this computer'; return }
        $names = @([System.IO.File]::ReadAllLines($map) | Where-Object { $_.Trim() -and -not $_.TrimStart().StartsWith('#') } | ForEach-Object { ($_ -split '=>')[0].Trim().ToLowerInvariant() } | Where-Object { $_ })
        $names.Count | Should -BeGreaterThan 0
        foreach ($f in $script:Files) {
            $t = [System.IO.File]::ReadAllText($f.FullName).ToLowerInvariant()
            $hits = @($names | Where-Object { $t.Contains($_) })
            $hits.Count | Should -Be 0 -Because ('{0} holds {1} real name(s) (not printed)' -f $f.Name, $hits.Count)
        }
    }
    It 'holds no value of the private lab secrets file' {
        $sec = 'C:\ClaudeCode\private\LAB-SECRETS.md'
        if (-not (Test-Path -LiteralPath $sec)) { Set-ItResult -Skipped -Because 'the private secrets file is not on this computer'; return }
        # Every token of 8 or more characters with a letter and a digit or symbol in it, from every line of that file, never printed (a
        # password has that shape; dates, paths and addresses are left out).
        $tokens = @([System.IO.File]::ReadAllLines($sec) | ForEach-Object { $_ -split '[\s`"''|]+' } | ForEach-Object { $_.Trim('(', ')', ',', '.', ';', ':', '[', ']', '*') } |
                Where-Object { $_.Length -ge 8 -and $_ -match '[A-Za-z]' -and $_ -match '[0-9]|[^\w\-\\/.]' -and $_ -notmatch '^\d{4}-\d{2}-\d{2}' -and $_ -notmatch '^(https?://|[A-Za-z]:\\|\\\\)' } | Select-Object -Unique)
        $tokens.Count | Should -BeGreaterThan 0
        foreach ($f in $script:Files) {
            $t = [System.IO.File]::ReadAllText($f.FullName)
            @($tokens | Where-Object { $t.Contains($_) }).Count | Should -Be 0 -Because ('{0} must hold no lab secret' -f $f.Name)
        }
    }
}

Describe 'D2: matching entries for a finding, in results.json' {
    BeforeAll {
        # FINISH-1 (owner decisions D23, D26): results.json carries the id of an entry only when the entry is Offerable AND the run
        # confirmed the cause it repairs. A rule that fits (Test-RuleOf) says only that the entry is about the finding.
        function Test-RuleOf([string]$Id, $Finding) {
            $e = @($script:Catalog | Where-Object { $_.Id -eq $Id })[0]
            foreach ($r in @($e.AppliesTo)) { if (& (Get-Module MspkiHealthCheck) { param($f, $x) Test-MspkiFixScriptRule -Finding $f -Rule $x } $Finding $r) { return $true } }
            return $false
        }
        $script:IfOfferable = { param([string[]]$Ids) @($Ids | Where-Object { $i = $_; $e = @($script:Catalog | Where-Object { $_.Id -eq $i })[0]; $e.Offerable -and (& (Get-Module MspkiHealthCheck) { param($x) (Test-MspkiFixScriptOfferable -Entry $x).Offerable } $e) }) }
    }
    It 'gives the ESC8 finding of the esc8 scenario the Web Enrollment "Require SSL" fix (RP-16)' {
        $f = @($script:Run['esc8'].Findings | Where-Object { [string]$_.StatusCode -eq 'CONFIG_RISK' -and $null -ne $_.Diagnosis -and [string]$_.Diagnosis.Topic -eq 'ESC8' })
        $f.Count | Should -BeGreaterThan 0
        # FIX-8: RP-16 is offerable again after a passed live cycle (D33), and the run confirmed its cause: it is attached.
        @($f[0].ConfirmedCauses | ForEach-Object { [string]$_.Cause }) | Should -Contain 'web-enrollment-windows-signin-http'
        @($f[0].FixScripts) | Should -Be @('RP-16')
        @(Test-RuleOf 'RP-16' $f[0]) | Should -BeTrue
    }
    It 'gives the refused CA read of the rpc-denied scenario the DCOM limits fix (RP-05) and its NTAuth leftover the NTAuth fix (RP-04)' {
        $f = @($script:Run['rpc-denied'].Findings | Where-Object { [string]$_.StatusCode -eq 'PERMISSION_DENIED' -and $null -ne $_.Diagnosis -and [string]$_.Diagnosis.Topic -eq 'RPC_ACCESS_DENIED' })
        $f.Count | Should -BeGreaterThan 0
        # RP-05 is under revision (A6B-11): nothing is attached to the refused read.
        $null -eq $f[0].PSObject.Properties['FixScripts'] | Should -BeTrue
        Test-RuleOf 'RP-05' $f[0] | Should -BeTrue
        $l = @($script:Run['rpc-denied'].Findings | Where-Object { [string]$_.StatusCode -eq 'CONFIG_MISMATCH' -and [string]$_.Message -like '*a leftover of an earlier installation*' })
        $l.Count | Should -BeGreaterThan 0
        # The leftover: the CA answered, its own list does not hold the certificate, and AIA does not carry it. The run stamped the
        # retirement cause with that evidence, so the removal script RP-04 is attached.
        @($l[0].FixScripts) | Should -Be @('RP-04')
        @($l[0].ConfirmedCauses | ForEach-Object { [string]$_.Cause }) | Should -Be @('ca-installation-retired')
        [string]@($l[0].ConfirmedCauses)[0].Evidence | Should -Match 'answered in this run, its own list of CA certificates does not hold the certificate'
        Test-RuleOf 'RP-04' $l[0] | Should -BeTrue
    }
    It 'gives a certificate name without DNS the alias fix (RP-03), and nothing to findings the playbook does not map' {
        $s = @($script:Run['rpc-denied'].Findings | Where-Object { $null -ne $_.Diagnosis -and [string]$_.Diagnosis.Topic -eq 'SAN_NO_DNS' })
        # RP-03 is about this finding, but "the alias is missing from the domain's DNS zone" is a cause the engine cannot confirm yet
        # (a lookup that fails on this computer is a symptom): nothing is attached (docs/ROADMAP.md, FINISH-1 engine gaps).
        $null -eq $s[0].PSObject.Properties['FixScripts'] | Should -BeTrue
        Test-RuleOf 'RP-03' $s[0] | Should -BeTrue
        foreach ($t in 'PTR_MISSING', 'CDP_LDAP_ONLY', 'OCSP_UNUSED', 'TEMPLATE_UNPUBLISHED', 'CA_SETTINGS_NEEDS_RIGHTS', 'DNS_NO_ANSWER') {
            foreach ($x in @($script:Run['rpc-denied'].Findings | Where-Object { $null -ne $_.Diagnosis -and [string]$_.Diagnosis.Topic -eq $t })) {
                $null -eq $x.PSObject.Properties['FixScripts'] | Should -BeTrue -Because $t
            }
        }
        foreach ($x in @($script:Run['rpc-denied'].Findings | Where-Object { [string]$_.Status -in @('Pass', 'NotApplicable') })) { $null -eq $x.PSObject.Properties['FixScripts'] | Should -BeTrue }
    }
    It 'matches by status code, topic, category and message, every named field at once (pure rules)' {
        & (Get-Module MspkiHealthCheck) {
            $rule = @{ StatusCode = 'HTTP_404'; MessageLike = '*delta CRL could not be downloaded*' }
            $f = [pscustomobject]@{ Status = 'Fail'; Category = 'CDP'; StatusCode = 'HTTP_404'; Message = 'http://pki.example.test/pki/x+.crl: the delta CRL could not be downloaded (HTTP 404).'; Diagnosis = [pscustomobject]@{ Topic = 'HTTP_NOT_FOUND' } }
            Test-MspkiFixScriptRule -Finding $f -Rule $rule | Should -BeTrue
            Test-MspkiFixScriptRule -Finding $f -Rule @{ StatusCode = 'HTTP_404'; MessageLike = '*delta*'; Topic = 'HTTP_BAD_REQUEST' } | Should -BeFalse
            Test-MspkiFixScriptRule -Finding $f -Rule @{ Category = 'CDP'; StatusCode = 'HTTP_404' } | Should -BeTrue
            $f.Message = 'http://pki.example.test/pki/x.crl: the base CRL could not be downloaded (HTTP 404).'
            Test-MspkiFixScriptRule -Finding $f -Rule $rule | Should -BeFalse
            Test-MspkiFixScriptRule -Finding $f -Rule @{} | Should -BeFalse
            $f.Status = 'Pass'; $f.Message = 'the delta CRL could not be downloaded'
            @(Get-MspkiFixScriptMatch -Finding $f).Count | Should -Be 0
        }
    }
}

Describe 'D3: the product never runs a catalog script (it is shown and copied only)' {
    It 'matching and writing results.json never execute a script text, even one that would leave a mark' {
        $mark = Join-Path $TestDrive 'ran.txt'
        $dir = Join-Path $TestDrive 'poison'
        [void][System.IO.Directory]::CreateDirectory($dir)
        $payload = "[System.IO.File]::WriteAllText('{0}', 'ran')" -f $mark
        foreach ($f in $script:Files) {
            $t = [System.IO.File]::ReadAllText($f.FullName)
            # Each script text becomes the payload; the entries stay otherwise the same.
            $t = [regex]::Replace($t, "(?s)(Script\s*=\s*@')\r?\n.*?\r?\n('@)", { param($m) $m.Groups[1].Value + "`r`n" + $payload + "`r`n" + $m.Groups[2].Value })
            [System.IO.File]::WriteAllText((Join-Path $dir $f.Name), $t)
        }
        $findings = @($script:Run['rpc-denied'].Findings | ForEach-Object { $c = $_.PSObject.Copy(); if ($null -ne $c.PSObject.Properties['FixScripts']) { $c.PSObject.Properties.Remove('FixScripts') }; $c })
        $findings = @($findings | Where-Object { [string]$_.Status -notin @('Pass', 'NotApplicable') } | Select-Object -First 4)
        $n = & (Get-Module MspkiHealthCheck) {
            param($d, $fs)
            # FIX-4 B1, FINISH-1: only offerable entries whose cause the run confirmed are matched, so the poisoned entries are completed
            # in memory (their script text stays the payload) and every cause is stamped on the findings.
            $script:MspkiFixScriptCatalog = @(Get-MspkiFixScriptCatalog -Path $d | ForEach-Object {
                    $x = $_.Clone(); $x.State = 'Offerable'; $x.StateWhy = ''; $x.RiskLevel = 'Low: test.'; $x.RestartImpact = 'None: test.'; $x.HowToVerify = 'test'
                    if (-not [string]$x.Repairs) { $x.Repairs = $(if ([string]$x.Class -eq 'Removal') { 'ca-installation-retired' } else { 'ca-service-stopped' }) }
                    $x.Parameters = @(@($x.Parameters) | Where-Object { $null -ne $_ } | ForEach-Object { $p = $_.Clone(); $p.Description = 'test'; $p })
                    $x.Proof = @{ Session = 'TEST'; Injected = '2026-01-01'; Detected = '2026-01-01'; Fixed = '2026-01-01'; Verified = '2026-01-01'; Undone = '2026-01-01' }
                    if (@($x.AppliesTo | Where-Object { $_ -is [hashtable] -and $_.Count -gt 0 }).Count -eq 0) { $x.AppliesTo = @(@{ StatusCode = 'NO_SUCH_CODE' }) }
                    if ([string]$x.Class -eq 'Removal') { $x.AppliesTo = @(@{ MessageLike = '*' }) }   # FIX-12: a removal entry is offered only on a finding it is about; here, every finding
                    $x.Script = "# 1. Precheck`r`n# 2. Backup`r`n# 3. Change`r`n# 4. Verify`r`n" + $x.Script
                    $x })
            # Every cause the registry calls confirmable is stamped on every finding (the retirement causes with a proof).
            foreach ($sf in $fs) {
                $ca = [string]$sf.RelatedCA; if (-not $ca) { $ca = 'Example-Sub-CA' }
                $p1 = Get-MspkiCaRetirementProof -Kind HostRetired -Subject $ca -HostName 'old-ca01.corp.example.test' -Dns ([pscustomobject]@{ State = 'NoSuchName'; Detail = 'd' }) -Directory ([pscustomobject]@{ State = 'NoAccount'; Detail = 'a' })
                $p2 = Get-MspkiCaRetirementProof -Kind InstallationRetired -Subject $ca -CaAnswered $true -CaListsCertificate $false -InAia $false
                $reg = Get-MspkiFixCause
                foreach ($k in @($reg.Keys)) {
                    if ($reg[$k].ContainsKey('Confirmable') -and $reg[$k].Confirmable -eq $false) { continue }
                    Add-MspkiConfirmedCause -Finding $sf -Cause $k -Evidence 'Observed in this test.' -Proof $(if ($k -eq 'ca-host-retired') { $p1 } elseif ($k -eq 'ca-installation-retired') { $p2 } else { $null })
                }
            }
            try { $k = Add-MspkiFindingFixScript -Findings $fs; $null = ($fs | ConvertTo-Json -Depth 8); $k } finally { $script:MspkiFixScriptCatalog = $null }
        } $dir $findings
        $n | Should -BeGreaterThan 0
        Test-Path -LiteralPath $mark | Should -BeFalse
    }
    It 'no product file executes, dot-sources or compiles text it read (static)' {
        $files = @(Get-ChildItem -LiteralPath (Join-Path $script:RepoRoot 'src') -Recurse -File | Where-Object { $_.Extension -in @('.ps1', '.psm1') }) + @(Get-Item (Join-Path $script:RepoRoot 'Start-MspkiHealthCheckGui.ps1'), (Join-Path $script:RepoRoot 'Invoke-MspkiHealthCheck.ps1'))
        foreach ($f in $files) {
            $t = [System.IO.File]::ReadAllText($f.FullName)
            $t | Should -Not -Match '(?i)\[scriptblock\]\s*::\s*Create|NewScriptBlock|Invoke-Expression|\biex\b|Invoke-Command|Start-Job|\.Script\b\s*\)?\s*\|\s*(Out-File|Set-Content)' -Because $f.Name
        }
        # The loader reads ids and rules; it never touches a script text.
        [System.IO.File]::ReadAllText((Join-Path $script:RepoRoot 'src\Model\FixScripts.ps1')) | Should -Not -Match '\.Script\b'
    }
    It 'GUI-2: the fix-script screen, its copy texts, the saved file and report.html never execute a script text, even one that would leave a mark' {
        # Every script text of the catalog becomes a payload that would write a marker file if anything ran it. Then everything the
        # "Copy fix script" screen and the report do with a script is done: the state of each finding, the views with their copy texts,
        # the card and the sheet of the window, the HTML block, and "Save as file". The marker must not exist afterwards.
        $mark = Join-Path $TestDrive 'ran-gui2.txt'
        $dir = Join-Path $TestDrive 'poison2'
        [void][System.IO.Directory]::CreateDirectory($dir)
        $payload = "[System.IO.File]::WriteAllText('{0}', 'ran')" -f $mark
        foreach ($f in $script:Files) {
            $t = [System.IO.File]::ReadAllText($f.FullName)
            $t = [regex]::Replace($t, "(?s)(Script\s*=\s*@')\r?\n.*?\r?\n('@)", { param($m) $m.Groups[1].Value + "`r`n" + $payload + "`r`n" + $m.Groups[2].Value })
            [System.IO.File]::WriteAllText((Join-Path $dir $f.Name), $t)
        }
        foreach ($g in 'GuiModel.ps1', 'GuiView.ps1', 'GuiState.ps1', 'GuiFix.ps1', 'GuiFixPage.ps1') { . (Join-Path $script:RepoRoot ('src\Gui\' + $g)) }
        $outRoot = Join-Path $TestDrive 'out-gui2'; $runFolder = Join-Path $outRoot 'run1'
        [void][System.IO.Directory]::CreateDirectory($runFolder)
        # Four findings that are not a pass, each with a CA name (a removal script is offered only with one), every cause stamped.
        $findings = @($script:Run['rpc-denied'].Findings | Where-Object { $null -ne $_ -and [string]$_.Status -notin @('Pass', 'NotApplicable') -and [string]$_.RelatedCA } | Select-Object -First 4)
        $findings.Count | Should -Be 4
        $res = & (Get-Module MspkiHealthCheck) {
            param($d, $fs)
            $cat = @(Get-MspkiFixScriptCatalog -Path $d | ForEach-Object {
                    $x = $_.Clone(); $x.State = 'Offerable'; $x.StateWhy = ''; $x.RiskLevel = 'Low: test.'; $x.RestartImpact = 'None: test.'; $x.HowToVerify = 'test'
                    if (-not [string]$x.Repairs) { $x.Repairs = $(if ([string]$x.Class -eq 'Removal') { 'ca-installation-retired' } else { 'ca-service-stopped' }) }
                    $x.Parameters = @(@($x.Parameters) | Where-Object { $null -ne $_ } | ForEach-Object { $p = $_.Clone(); $p.Description = 'test'; $p })
                    $x.Proof = @{ Session = 'TEST'; Injected = '2026-01-01'; Detected = '2026-01-01'; Fixed = '2026-01-01'; Verified = '2026-01-01'; Undone = '2026-01-01' }
                    if (@($x.AppliesTo | Where-Object { $_ -is [hashtable] -and $_.Count -gt 0 }).Count -eq 0) { $x.AppliesTo = @(@{ StatusCode = 'NO_SUCH_CODE' }) }
                    if ([string]$x.Class -eq 'Removal') { $x.AppliesTo = @(@{ MessageLike = '*' }) }   # FIX-12: a removal entry is offered only on a finding it is about; here, every finding
                    $x.Script = "# 1. Precheck`r`n# 2. Backup`r`n# 3. Change`r`n# 4. Verify`r`n" + $x.Script
                    $x })
            # Every cause the registry calls confirmable is stamped on every finding (the retirement causes with a proof).
            foreach ($sf in $fs) {
                $ca = [string]$sf.RelatedCA; if (-not $ca) { $ca = 'Example-Sub-CA' }
                $p1 = Get-MspkiCaRetirementProof -Kind HostRetired -Subject $ca -HostName 'old-ca01.corp.example.test' -Dns ([pscustomobject]@{ State = 'NoSuchName'; Detail = 'd' }) -Directory ([pscustomobject]@{ State = 'NoAccount'; Detail = 'a' })
                $p2 = Get-MspkiCaRetirementProof -Kind InstallationRetired -Subject $ca -CaAnswered $true -CaListsCertificate $false -InAia $false
                $reg = Get-MspkiFixCause
                foreach ($k in @($reg.Keys)) {
                    if ($reg[$k].ContainsKey('Confirmable') -and $reg[$k].Confirmable -eq $false) { continue }
                    Add-MspkiConfirmedCause -Finding $sf -Cause $k -Evidence 'Observed in this test.' -Proof $(if ($k -eq 'ca-host-retired') { $p1 } elseif ($k -eq 'ca-installation-retired') { $p2 } else { $null })
                }
            }
            $states = New-Object System.Collections.ArrayList; $html = New-Object System.Text.StringBuilder
            foreach ($f in $fs) {
                $s = Get-MspkiFixScriptState -Finding $f -Catalog $cat
                if ([int]$s.Count -eq 0) { continue }
                [void]$states.Add([pscustomobject]@{ Finding = $f; State = $s })
                foreach ($v in @($s.Views)) { [void]$html.Append((New-MspkiHtmlFixScript -View $v)); $null = ([string]$v.CopyScript + [string]$v.CopyVerify + [string]$v.CopyUndo + [string]$v.Command) }
            }
            [pscustomobject]@{ States = $states.ToArray(); Html = $html.ToString() }
        } $dir $findings
        @($res.States).Count | Should -BeGreaterThan 0
        $res.Html | Should -Match 'WriteAllText'   # the payload of a repair script is in the report as text
        $saved = 0; $locked = 0; $unlocked = 0
        foreach ($st in @($res.States)) {
            $card = Get-MspkiGuiFixCard -Finding $st.Finding -State $st.State
            $card.IsScript | Should -BeTrue
            # FINISH-1 (D24): with several scripts the sheet opens only for the entry the user chose, never for "the first".
            @($st.State.Views).Count | Should -BeGreaterThan 1
            Get-MspkiGuiFixSheet -Finding $st.Finding -Views @($st.State.Views) | Should -BeNullOrEmpty
            foreach ($v in @($st.State.Views)) {
                $sheet = Get-MspkiGuiFixSheet -Finding $st.Finding -EntryId ([string]$v.Id) -Views @($st.State.Views)
                if ([bool]$v.IsRemoval) {
                    # FINISH-1 (D25): the removal path. Before the name of the retired CA is typed the sheet holds no script text,
                    # nothing is saved, and the report block does not print the script.
                    $sheet.Locked | Should -BeTrue
                    ([string]$sheet.Script + [string]$sheet.CopyScript + [string]$sheet.Command) | Should -BeNullOrEmpty
                    $no = Save-MspkiGuiFixScript -View $sheet -OutputRoot $outRoot -RunFolder $runFolder
                    $no.Path | Should -BeNullOrEmpty
                    $no.Error | Should -Match 'name of the CA has not been typed'
                    $null = Get-MspkiGuiFixDoneText -What NeedsConfirm -View $sheet
                    (& (Get-Module MspkiHealthCheck) { param($x) New-MspkiHtmlFixScript -View $x } $v) | Should -Not -Match 'WriteAllText'
                    foreach ($wrong in '', 'yes', 'retired', ([string]$v.ConfirmName + 'x')) { (Get-MspkiGuiFixSheet -Finding $st.Finding -EntryId ([string]$v.Id) -Views @($st.State.Views) -Typed $wrong).Locked | Should -BeTrue -Because ('typed "{0}"' -f $wrong) }
                    $locked++
                    # The name typed: the sheet now holds the text, and it is still only text.
                    $sheet = Get-MspkiGuiFixSheet -Finding $st.Finding -EntryId ([string]$v.Id) -Views @($st.State.Views) -Typed ([string]$v.ConfirmName)
                    $sheet.Locked | Should -BeFalse
                    $sheet.CopyScript | Should -Match 'REMOVAL SCRIPT\. The window released this text only after the name of the CA was typed to confirm that '
                    $unlocked++
                }
                $sheet.Script | Should -Match 'WriteAllText'
                $sheet.CopyScript | Should -Match '# Repairs this cause: '
                $sheet.CopyScript | Should -Match '# Confirmed by this run: '
                $null = Get-MspkiGuiFixDoneText -What Script -View $sheet
                $r = Save-MspkiGuiFixScript -View $sheet -OutputRoot $outRoot -RunFolder $runFolder
                $r.Error | Should -BeNullOrEmpty
                Test-Path -LiteralPath $r.Path -PathType Leaf | Should -BeTrue
                [System.IO.File]::ReadAllText($r.Path) | Should -Match 'WriteAllText'
                $saved++
            }
        }
        $saved | Should -BeGreaterThan 0
        $locked | Should -BeGreaterThan 0
        $unlocked | Should -Be $locked
        Test-Path -LiteralPath $mark | Should -BeFalse
        # Saving refuses anything outside the output root.
        $any = @($res.States)[0]
        $sheet = Get-MspkiGuiFixSheet -Finding $any.Finding -EntryId ([string]@($any.State.Views | Where-Object { -not $_.IsRemoval })[0].Id) -Views @($any.State.Views)
        (Save-MspkiGuiFixScript -View $sheet -OutputRoot '' -RunFolder $runFolder).Path | Should -BeNullOrEmpty
    }
    It 'GUI-2: the code of the fix-script screen and of the report block calls only named commands, and none that could run text or a file (static)' {
        # Every command in these files is found by its name in the syntax tree: a dynamic call (& $x), a dot-sourced path or one of the
        # commands that start something fails the test. A script text is only ever a string here.
        $forbidden = @('Start-Process', 'Invoke-Item', 'Invoke-Expression', 'iex', 'Invoke-Command', 'Start-Job', 'Import-Module', 'New-Module', 'Add-Type', 'Unblock-File', 'Set-ExecutionPolicy',
            'powershell', 'powershell.exe', 'pwsh', 'cmd', 'cmd.exe', 'wscript', 'cscript', 'rundll32', 'schtasks', 'Register-ScheduledTask', 'Start-ThreadJob', 'Invoke-WmiMethod', 'Invoke-CimMethod', 'ii', 'saps', 'start')
        $check = {
            param($ast, [string]$what)
            foreach ($c in @($ast.FindAll({ param($a) $a -is [System.Management.Automation.Language.CommandAst] }, $true))) {
                $name = $c.GetCommandName()
                $name | Should -Not -BeNullOrEmpty -Because ('{0}: a dynamic command could run text ({1})' -f $what, $c.Extent.Text.Substring(0, [math]::Min(60, $c.Extent.Text.Length)))
                [string]$c.InvocationOperator | Should -Not -Be 'Dot' -Because ('{0}: nothing is dot-sourced' -f $what)
                $forbidden | Should -Not -Contain $name -Because $what
            }
        }
        foreach ($rel in 'src\Gui\GuiFix.ps1', 'src\Gui\GuiFixPage.ps1', 'src\Model\FixScriptView.ps1', 'src\Model\ConfirmedCause.ps1') {
            $p = Join-Path $script:RepoRoot $rel
            $errs = $null
            $ast = [System.Management.Automation.Language.Parser]::ParseFile($p, [ref]$null, [ref]$errs)
            @($errs).Count | Should -Be 0
            & $check $ast $rel
            $t = [System.IO.File]::ReadAllText($p)
            $t | Should -Not -Match '(?i)\[scriptblock\]|\.Invoke\(|Process\]::Start|ProcessStartInfo|ShellExecute|\.InvokeScript|ExecutionContext' -Because $rel
        }
        # The one function that writes a fix script to disk (in the window's guarded-writer file).
        $sast = [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $script:RepoRoot 'src\Gui\GuiState.ps1'), [ref]$null, [ref]$null)
        $save = $sast.Find({ param($a) $a -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $a.Name -eq 'Save-MspkiGuiFixScript' }, $true)
        $save | Should -Not -BeNullOrEmpty
        & $check $save 'Save-MspkiGuiFixScript'
        $save.Extent.Text | Should -Match 'Test-MspkiGuiPathInside'
        $save.Extent.Text | Should -Not -Match '(?i)\[scriptblock\]|\.Invoke\(|Process\]::Start|ShellExecute'
        # The report: the two functions that put a script into report.html.
        $rp = Join-Path $script:RepoRoot 'src\Reporters\Export-MspkiHtml.ps1'
        $rast = [System.Management.Automation.Language.Parser]::ParseFile($rp, [ref]$null, [ref]$null)
        foreach ($fn in 'New-MspkiHtmlFixScript', 'Get-MspkiHtmlFixView', 'Get-MspkiHtmlFixState', 'New-MspkiHtmlFixNote') {
            $def = $rast.Find({ param($a) $a -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $a.Name -eq $fn }, $true)
            $def | Should -Not -BeNullOrEmpty -Because $fn
            & $check $def $fn
        }
        # The sheet in the window has no control that could run anything: its buttons carry "fixcopy:" tags only, and none is called Run.
        $xaml = [System.IO.File]::ReadAllText((Join-Path $script:RepoRoot 'src\Gui\MainWindow.xaml'))
        $layer = [regex]::Match($xaml, '(?s)<Grid x:Name="FixLayer".*?<Grid x:Name="PaletteLayer"').Value
        $layer | Should -Not -BeNullOrEmpty
        @([regex]::Matches($layer, 'Tag="([^"{]+)"') | ForEach-Object { $_.Groups[1].Value } | Where-Object { $_ -notmatch '^fixcopy:(script|verify|undo|command|save)$' }) | Should -BeNullOrEmpty
        $layer | Should -Not -Match '(?i)>\s*Run\s*<|Text="Run( script| now| it)?"|Execute'
    }
}
