# FIX-4 B1 (REQUIREMENTS section 11.1, FS-01 to FS-05): what makes a "Copy fix script" catalog entry OFFERABLE, and that only offerable
# entries are ever attached to a finding. An entry is offerable only when every text a stranger needs is filled (why it happens, why the
# fix works, rights, where to run, every parameter described, the script, how to verify, how to undo, risk level, restart impact), it is
# mapped to at least one finding the product really emits (a recorded lab finding in tests/fixtures/fix-findings.json), and it was
# proven in the lab by inject, detect, fix, verify and undo, each with a date that docs/REMEDIATION-PLAYBOOK.md records too. Entries
# that are not offerable stay in the catalog, marked with the reason, and are never attached to a finding.
# FINISH-1 (owner decisions D23 to D26; docs/FIX-MODE.md section 12): the true/false mark became State (Offerable, UnderRevision,
# Withdrawn) with StateWhy, an entry names the cause it repairs (Repairs) and its Class, and it is attached only to a finding whose run
# confirmed that cause. AppliesTo says which findings an entry is ABOUT (Get-MspkiFixScriptRelated); it never offers anything.
# The pinned list of states is in tests/Finish1.FixStates.Tests.ps1.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:Catalog = @(& (Get-Module MspkiHealthCheck) { Get-MspkiFixScriptCatalog -Reload })
    $script:Playbook = [System.IO.File]::ReadAllText((Join-Path $script:RepoRoot 'docs\REMEDIATION-PLAYBOOK.md'), [System.Text.Encoding]::UTF8)
    $script:Recorded = @((Get-Content -LiteralPath (Join-Path $script:RepoRoot 'tests\fixtures\fix-findings.json') -Raw -Encoding UTF8 | ConvertFrom-Json) | ForEach-Object { $_ })
    # A complete synthetic entry (generic names); each test removes or breaks one thing.
    $script:NewEntry = {
        @{
            Id = 'RP-90'; Title = 'Test entry'; ScriptName = 'Fix-Test.ps1'
            AppliesTo = @(@{ StatusCode = 'SERVICE_STOPPED'; Topic = 'CA_SERVICE_STOPPED' })
            WhyItHappens = 'why'; WhyTheFixWorks = 'works'; RightsNeeded = 'local administrator'; WhereToRun = 'on the CA host'
            Parameters = @(@{ Name = 'BackupFolder'; Required = $false; Default = 'x'; Description = 'where the backup goes' })
            HowToVerify = 'verify'; HowToUndo = 'undo'; RiskLevel = 'Low: starts a service.'; RestartImpact = 'None: the service is not running.'
            ProvenOn = '2026-12-01 (FIX-4)'
            Proof = @{ Session = 'FIX-4'; Injected = '2026-12-01'; Detected = '2026-12-01'; Fixed = '2026-12-01'; Verified = '2026-12-01'; Undone = '2026-12-01'; UndoHow = 'the inject' }
            State = 'Offerable'; StateWhy = ''; Repairs = 'ca-service-stopped'; Class = 'Repair'
            Script = "param([string]`$BackupFolder = 'x')`r`n# 1. Precheck`r`n# 2. Backup`r`n# 3. Change`r`n# 4. Verify`r`nWrite-Output 'Result: fixed'"
        }
    }
    $script:Finding = [pscustomobject]@{ Status = 'Fail'; StatusCode = 'SERVICE_STOPPED'; Category = 'CA'; Message = 'stopped'; Confidence = 'Confirmed'; Diagnosis = [pscustomobject]@{ Topic = 'CA_SERVICE_STOPPED' } }
    & (Get-Module MspkiHealthCheck) { param($f) Add-MspkiConfirmedCause -Finding $f -Cause 'ca-service-stopped' -Evidence 'The service state was read: Stopped.' } $script:Finding
}

Describe 'B1: the definition of an offerable entry' {
    It 'accepts a complete entry and names every missing or malformed part of an incomplete one' {
        & (Get-Module MspkiHealthCheck) {
            param($new)
            $e = & $new
            (Test-MspkiFixScriptOfferable -Entry $e).Offerable | Should -BeTrue
            foreach ($k in 'WhyItHappens', 'WhyTheFixWorks', 'RightsNeeded', 'WhereToRun', 'Script', 'HowToVerify', 'HowToUndo', 'RiskLevel', 'RestartImpact', 'ProvenOn') {
                $x = & $new; $x[$k] = ''
                $t = Test-MspkiFixScriptOfferable -Entry $x
                $t.Offerable | Should -BeFalse -Because $k
                @($t.Missing) -join ' ' | Should -Match ([regex]::Escape($k))
            }
            $x = & $new; $x.Parameters[0].Description = ''; (Test-MspkiFixScriptOfferable -Entry $x).Missing -join ' ' | Should -Match 'Parameters\.BackupFolder'
            $x = & $new; $x.AppliesTo = @(); (Test-MspkiFixScriptOfferable -Entry $x).Missing -join ' ' | Should -Match 'AppliesTo'
            $x = & $new; $x.AppliesTo = @(@{}); (Test-MspkiFixScriptOfferable -Entry $x).Offerable | Should -BeFalse
            foreach ($k in 'Injected', 'Detected', 'Fixed', 'Verified', 'Undone') {
                $x = & $new; $x.Proof[$k] = ''; (Test-MspkiFixScriptOfferable -Entry $x).Missing -join ' ' | Should -Match ('Proof\.' + $k)
            }
            $x = & $new; $x.Proof = $null; (Test-MspkiFixScriptOfferable -Entry $x).Offerable | Should -BeFalse
            $x = & $new; $x.RiskLevel = 'Medium to High'; (Test-MspkiFixScriptOfferable -Entry $x).Missing -join ' ' | Should -Match 'RiskLevel'
            $x = & $new; $x.RiskLevel = 'Low'; (Test-MspkiFixScriptOfferable -Entry $x).Missing -join ' ' | Should -Match 'RiskLevel'
            $x = & $new; $x.RestartImpact = 'Restarts Certificate Services.'; (Test-MspkiFixScriptOfferable -Entry $x).Missing -join ' ' | Should -Match 'RestartImpact'
            $x = & $new; $x.Script = 'Write-Output 1'; (Test-MspkiFixScriptOfferable -Entry $x).Missing -join ' ' | Should -Match 'Script'
        } $script:NewEntry
    }
    It 'never attaches an entry that is not offerable, even when its rule matches the finding' {
        & (Get-Module MspkiHealthCheck) {
            param($new, $f)
            $ok = & $new
            @(Get-MspkiFixScriptMatch -Finding $f -Catalog @($ok) | ForEach-Object { $_.Id }) | Should -Be @('RP-90')
            foreach ($state in 'UnderRevision', 'Withdrawn', 'offerable', '', 'True') {
                $marked = & $new; $marked.State = $state; $marked.StateWhy = 'being revised'
                @(Get-MspkiFixScriptMatch -Finding $f -Catalog @($marked)).Count | Should -Be 0 -Because ('state "{0}"' -f $state)
            }
            $noCause = & $new; $noCause.Repairs = ''   # an entry that names no cause can never be offered
            @(Get-MspkiFixScriptMatch -Finding $f -Catalog @($noCause)).Count | Should -Be 0
            $incomplete = & $new; $incomplete.HowToVerify = ''   # marked offerable but not complete: refused too
            @(Get-MspkiFixScriptMatch -Finding $f -Catalog @($incomplete)).Count | Should -Be 0
        } $script:NewEntry $script:Finding
    }
}

Describe 'E1: a review note is not offered a removal script' {
    It 'gives the informational ESC7 review of a delegated certificate manager no fix script (RP-09 is for an extra "Manage CA" holder only)' {
        $f = [pscustomobject]@{ Status = 'Information'; StatusCode = 'CONFIG_RISK'; Category = 'CA'; Diagnosis = [pscustomobject]@{ Topic = 'ESC7' }
            Message = 'Delegated certificate managers on Example-Sub-CA: CORP\svc-ndes$ hold Issue and Manage Certificates: review pattern ESC7 (delegated certificate manager).' }
        @(& (Get-Module MspkiHealthCheck) { param($x) Get-MspkiFixScriptMatch -Finding $x | ForEach-Object { $_.Id } } $f).Count | Should -Be 0
        @(& (Get-Module MspkiHealthCheck) { param($x) Get-MspkiFixScriptRelated -Finding $x | ForEach-Object { $_.Id } } $f).Count | Should -Be 0
        $f.Status = 'Warning'; $f.Message = 'Principals other than the built-in administrator groups hold Manage CA on Example-Sub-CA: CORP\TEST-CAManagers (Manage CA): review pattern ESC7.'
        # FINISH-1: RP-09 is about this finding, and it is under revision (A6B-07), so it is not offered.
        @(& (Get-Module MspkiHealthCheck) { param($x) Get-MspkiFixScriptRelated -Finding $x | ForEach-Object { $_.Id } } $f) | Should -Be @('RP-09')
        @(& (Get-Module MspkiHealthCheck) { param($x) Get-MspkiFixScriptMatch -Finding $x | ForEach-Object { $_.Id } } $f).Count | Should -Be 0
    }
}

Describe 'B1: every catalog entry is marked, and the mark is true' {
    It 'gives every entry a state, with the reason unless it is offerable' {
        foreach ($e in $script:Catalog) {
            [string]$e.State | Should -BeIn @('Offerable', 'UnderRevision', 'Withdrawn') -Because $e.Id
            if ([string]$e.State -cne 'Offerable') { [string]$e.StateWhy | Should -Not -BeNullOrEmpty -Because $e.Id }
            else { [string]$e.StateWhy | Should -BeNullOrEmpty -Because $e.Id }
        }
    }
    It 'marks an entry offerable only when the definition holds' {
        foreach ($e in $script:Catalog) {
            $t = & (Get-Module MspkiHealthCheck) { param($x) Test-MspkiFixScriptOfferable -Entry $x } $e
            if ([string]$e.State -ceq 'Offerable') { $t.Offerable | Should -BeTrue -Because ('{0}: {1}' -f $e.Id, (@($t.Missing) -join ', ')) }
        }
    }
    It 'has a playbook record with the same five lab dates for every entry that was proven in the lab (whatever its state is now)' {
        foreach ($e in @($script:Catalog | Where-Object { $null -ne $_.Proof -and [string]$_.Proof.Session -and @($_.AppliesTo).Count -gt 0 })) {
            $h = [regex]::Match($script:Playbook, '(?m)^### ' + [regex]::Escape($e.Id) + '[: ][^\n]*\n(?:(?!### )[^\n]*\n)*?- Proven in lab \(' + [regex]::Escape([string]$e.Proof.Session) + '\):[^\n]*')
            $h.Success | Should -BeTrue -Because $e.Id
            foreach ($k in 'Injected', 'Detected', 'Fixed', 'Verified', 'Undone') {
                $word = @{ Injected = 'inject'; Detected = 'detect'; Fixed = 'fix'; Verified = 'verify'; Undone = 'undo' }[$k]
                $h.Value | Should -Match ('\b' + $word + ' ' + [regex]::Escape([string]$e.Proof[$k])) -Because ('{0} {1}' -f $e.Id, $k)
            }
        }
    }
    It 'maps every entry that is about a finding to one the product really emitted in the lab (recorded, generic names)' {
        foreach ($e in @($script:Catalog | Where-Object { @($_.AppliesTo).Count -gt 0 })) {
            $mine = @($script:Recorded | Where-Object { $_.Entry -eq $e.Id })
            $mine.Count | Should -BeGreaterThan 0 -Because ('{0} needs a recorded lab finding' -f $e.Id)
            foreach ($r in $mine) {
                $f = [pscustomobject]@{ Status = $r.Status; StatusCode = $r.StatusCode; Category = $r.Category; Message = $r.Message; Diagnosis = [pscustomobject]@{ Topic = $r.Topic } }
                $ids = @(& (Get-Module MspkiHealthCheck) { param($x) Get-MspkiFixScriptRelated -Finding $x | ForEach-Object { $_.Id } } $f)
                $ids | Should -Contain $e.Id -Because ('{0} must be about its recorded finding "{1}"' -f $e.Id, $r.Message)
                # A recorded finding carries no confirmed cause: the rule alone must never offer anything (D23).
                @(& (Get-Module MspkiHealthCheck) { param($x) Get-MspkiFixScriptMatch -Finding $x } $f).Count | Should -Be 0 -Because ('{0}: a matching rule is not an offer' -f $e.Id)
            }
        }
    }
    It 'keeps the recorded findings free of real names (generic names only)' {
        foreach ($r in $script:Recorded) { [string]$r.Session | Should -Match '^(FIX-4|FIX-5|BUILD-3|BUILD-4|LAB-5)$' }
        $map = 'C:\ClaudeCode\private\NAME-MAP.txt'
        if (-not (Test-Path -LiteralPath $map)) { Set-ItResult -Skipped -Because 'the private name map is not on this computer'; return }
        $names = @([System.IO.File]::ReadAllLines($map) | Where-Object { $_.Trim() -and -not $_.TrimStart().StartsWith('#') } | ForEach-Object { ($_ -split '=>')[0].Trim().ToLowerInvariant() } | Where-Object { $_ })
        $t = [System.IO.File]::ReadAllText((Join-Path $script:RepoRoot 'tests\fixtures\fix-findings.json')).ToLowerInvariant()
        @($names | Where-Object { $t.Contains($_) }).Count | Should -Be 0 -Because 'the recorded findings must use generic names only (not printed)'
    }
}

Describe 'B5 / FS-05: every script reads like the others (precheck, backup, change, verify, a plain result)' {
    It 'has the four numbered steps in order and says its result in plain words' {
        foreach ($e in $script:Catalog) {
            $s = [string]$e.Script
            $i = @('# 1. Precheck', '# 2. Backup', '# 3. Change', '# 4. Verify') | ForEach-Object { $s.IndexOf($_) }
            foreach ($n in $i) { $n | Should -BeGreaterThan -1 -Because $e.Id }
            ($i[0] -lt $i[1] -and $i[1] -lt $i[2] -and $i[2] -lt $i[3]) | Should -BeTrue -Because ('{0}: steps in order' -f $e.Id)
            $s | Should -Match "Result: nothing to do" -Because ('{0}: says when it changed nothing' -f $e.Id)
            $s | Should -Match "Result: fixed" -Because ('{0}: says when it fixed it' -f $e.Id)
            $s | Should -Match "Result: not fixed" -Because ('{0}: says when it failed' -f $e.Id)
        }
    }
}
