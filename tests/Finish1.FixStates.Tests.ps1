# FINISH-1 A3 (owner decision D26; docs/FIX-MODE.md section 12.5): the state of every catalog entry is pinned here, with the per-script
# table of docs/AUDIT-6B.md Part B2 as the source. THIS LIST CHANGES ONLY WITH AN OWNER DECISION recorded in docs/FIX-MODE.md section 12:
# moving an entry to Offerable needs the entry re-proven and verified by another session. A session may move an entry away from Offerable.
# The second half proves that an entry that is under revision or withdrawn reaches no screen model, no report, no copied text and no
# saved file, and that every count reflects only what is offered.

BeforeDiscovery {
    # The ids of every entry that is not offerable, read as data (one test each).
    $script:NotOffered = @(Get-ChildItem -LiteralPath (Join-Path (Split-Path -Parent $PSScriptRoot) 'src\Knowledge') -Filter 'FixScripts.*.psd1' |
        ForEach-Object { (Import-PowerShellDataFile -LiteralPath $_.FullName).Entries } | Where-Object { [string]$_.State -cne 'Offerable' } |
        Sort-Object { [string]$_.Id } | ForEach-Object { @{ Id = [string]$_.Id } })
}

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    . (Join-Path $script:RepoRoot 'src\Gui\GuiModel.ps1')
    . (Join-Path $script:RepoRoot 'src\Gui\GuiFix.ps1')
    $script:Catalog = @(& (Get-Module MspkiHealthCheck) { Get-MspkiFixScriptCatalog -Reload })
    $script:Causes = & (Get-Module MspkiHealthCheck) { Get-MspkiFixCause }
    # --- the pin (AUDIT-6B Part B2: verdict A = Offerable, B = UnderRevision, C = Withdrawn; RP-45 has no check that finds its fault) ---
    # FIX-8 (owner decisions D32 and D33): an entry whose script text changed returned to Offerable only after a passed live cycle of this build in FIX-8; the rest stay under revision or withdrawn (docs/FIX-8.md).
    # FIX-12 (owner decision D44): RP-03, RP-21 and RP-22 under revision until a passed live cycle of the FIX-12 build (all three passed: Offerable); RP-37 and RP-41 from Withdrawn to Under revision.
    # LAB-5: RP-17 passed its live cycle on the NDES's own CA (the prompt's rule: a passed cycle makes the entry Offerable; docs/LAB-5.md).
    # FIX-13 (owner decisions D56 and D33): RP-16, RP-19, RP-28 and RP-34 under revision while their backup changed, Offerable again after a passed
    # live cycle of the FIX-13 build each; RP-32 re-proven but stays under revision (its cause is not confirmable; docs/FIX-13.md).
    # LAB-7 (owner decision D107): RP-37 and RP-41 Offerable after every step of the directory cycle DIR-1 passed with their final texts.
    $script:Pin = @{
        Offerable     = @('RP-01', 'RP-03', 'RP-04', 'RP-07', 'RP-08', 'RP-09', 'RP-10', 'RP-11', 'RP-12', 'RP-13', 'RP-16', 'RP-17', 'RP-18', 'RP-19', 'RP-20', 'RP-21', 'RP-22', 'RP-24', 'RP-26', 'RP-28', 'RP-34', 'RP-35', 'RP-36', 'RP-37', 'RP-38', 'RP-39', 'RP-40', 'RP-41', 'RP-42')
        UnderRevision = @('RP-02', 'RP-05', 'RP-06', 'RP-14', 'RP-15', 'RP-23', 'RP-25', 'RP-29', 'RP-30', 'RP-31', 'RP-32', 'RP-43', 'RP-44', 'RP-45')
        Withdrawn     = @('RP-33')
    }
    # The removal class (owner decision D25): everything that deletes directory data of a CA or a service.
    $script:Removal = @('RP-04', 'RP-33', 'RP-37', 'RP-38', 'RP-39', 'RP-40', 'RP-41')
    # A finding that is "about" an entry: built from the entry's first AppliesTo rule (what the old matcher needed and nothing more).
    $script:FindingFor = {
        param($Entry, [string]$Status = 'Fail')
        $r = @($Entry.AppliesTo)[0]
        $msg = 'A finding of the kind this entry is about.'
        if ($r.ContainsKey('MessageLike')) { $msg = ([string]$r.MessageLike).Replace('*', ' x ').Trim() }
        $code = $(if ($r.ContainsKey('StatusCode')) { [string]$r.StatusCode } else { 'CONFIG_MISMATCH' })
        $cat = $(if ($r.ContainsKey('Category')) { [string]$r.Category } else { 'CA' })
        # A real finding (every field the reporters read), then the topic the rule names.
        $f = & (Get-Module MspkiHealthCheck) { param($c, $s, $k, $m) New-MspkiFinding -Category $c -Target 'Example-Sub-CA' -RelatedCA 'Example-Sub-CA' -Status $s -StatusCode $k -Sources 'test' -Confidence 'Confirmed' -Message $m } $cat $Status $code $msg
        $f | Add-Member -NotePropertyName Diagnosis -NotePropertyValue ([pscustomobject]@{ Topic = [string]$r.Topic; Title = 'A test topic'; Summary = ''; BasisNote = ''; Basis = 'Typical'; Causes = @(); Sources = @() })
        $f.Id = 'F0100'
        return $f
    }
    # What would give an entry away: its id, its script name, its title, and the first script lines that no offerable entry shares.
    $script:OfferedLines = @{}
    foreach ($o in @($script:Catalog | Where-Object { [string]$_.State -ceq 'Offerable' })) { foreach ($ln in ([string]$o.Script -split "`r?`n")) { $script:OfferedLines[$ln.Trim()] = $true } }
    $script:Marks = { param($Entry) @([string]$Entry.Id, [string]$Entry.ScriptName, [string]$Entry.Title) + @(([string]$Entry.Script -split "`r?`n") | Where-Object { $_.Trim().Length -gt 30 -and -not $script:OfferedLines.ContainsKey($_.Trim()) } | Select-Object -First 3) }
}

Describe 'D26: the state of every catalog entry (pinned; an owner decision changes it)' {
    It 'gives every entry exactly one of the three states' {
        $script:Catalog.Count | Should -Be 44
        foreach ($e in $script:Catalog) { [string]$e.State | Should -BeIn @('Offerable', 'UnderRevision', 'Withdrawn') -Because $e.Id }
    }
    It 'has exactly the pinned entries in each state: <_>' -ForEach @('Offerable', 'UnderRevision', 'Withdrawn') {
        $state = $_
        @($script:Catalog | Where-Object { [string]$_.State -ceq $state } | ForEach-Object { [string]$_.Id } | Sort-Object) | Should -Be @($script:Pin[$state] | Sort-Object)
    }
    It 'counts 29 offerable, 14 under revision and 1 withdrawn (FIX-12, D44; RP-03, RP-21, RP-22 after their live cycles, RP-38, RP-39, RP-40 after their ghost-CA cycles; NIGHT-2: RP-39 again after its cycle with several CDP objects; LAB-7: RP-37 and RP-41, D107)' {
        $script:Pin.Offerable.Count | Should -Be 29; $script:Pin.UnderRevision.Count | Should -Be 14; $script:Pin.Withdrawn.Count | Should -Be 1
    }
    It 'withdraws RP-33 and says why; RP-37 and RP-41 keep that history (D44) and name the decision that offers them (D107)' {
        foreach ($id in 'RP-37', 'RP-41') { $x = @($script:Catalog | Where-Object { $_.Id -eq $id })[0]; $x.State | Should -Be 'Offerable'; [string]$x.Proof.History | Should -Match 'D44.*D107' }
        foreach ($id in 'RP-33') {
            $e = @($script:Catalog | Where-Object { $_.Id -eq $id })[0]
            $e.State | Should -Be 'Withdrawn'
            [string]$e.Proof.History | Should -Match 'withdrawn \(owner decision D26\)'
            [string]$e.Proof.History | Should -Match 'A6B-0[123]'
        }
    }
    It 'says what must change for every entry that is not offerable, and nothing for one that is' {
        foreach ($e in $script:Catalog) {
            if ([string]$e.State -ceq 'Offerable') { [string]$e.StateWhy | Should -BeNullOrEmpty -Because $e.Id }
            else { ([string]$e.StateWhy).Length | Should -BeGreaterThan 40 -Because $e.Id }
        }
    }
    It 'has no entry with the earlier true/false mark' {
        foreach ($e in $script:Catalog) { $e.ContainsKey('Offerable') | Should -BeFalse -Because $e.Id; $e.ContainsKey('NotOfferableWhy') | Should -BeFalse -Because $e.Id }
    }
    It 'names a registry cause for every offerable entry, and the shape test agrees' {
        foreach ($e in @($script:Catalog | Where-Object { [string]$_.State -ceq 'Offerable' })) {
            $script:Causes.ContainsKey([string]$e.Repairs) | Should -BeTrue -Because ('{0} repairs "{1}"' -f $e.Id, $e.Repairs)
            $t = & (Get-Module MspkiHealthCheck) { param($x) Test-MspkiFixScriptOfferable -Entry $x } $e
            $t.Offerable | Should -BeTrue -Because ('{0}: {1}' -f $e.Id, (@($t.Missing) -join ', '))
        }
    }
    It 'puts exactly the pinned entries into the removal class, each on a retirement cause when it names one' {
        @($script:Catalog | Where-Object { [string]$_.Class -ceq 'Removal' } | ForEach-Object { [string]$_.Id } | Sort-Object) | Should -Be @($script:Removal | Sort-Object)
        foreach ($e in $script:Catalog) {
            [string]$e.Class | Should -BeIn @('Repair', 'Removal') -Because $e.Id
            if ([string]$e.Class -ceq 'Removal' -and [string]$e.Repairs) { [string]$script:Causes[[string]$e.Repairs].Class | Should -Be 'Retirement' -Because $e.Id }
            & (Get-Module MspkiHealthCheck) { param($x) Test-MspkiFixScriptButtonEligible -Entry $x } $e | Should -Be ([string]$e.Class -ceq 'Repair' -and [string]$e.State -ceq 'Offerable') -Because $e.Id
        }
    }
    It 'treats every entry whose title says "Remove ... of a retired CA", or whose script deletes a directory object, as a removal' {
        foreach ($e in $script:Catalog) {
            $deletes = ([string]$e.Script -match '\.DeleteTree\(|Remove-ADObject|\.Children\.Remove\(') -or ([string]$e.Title -match 'retired CA|from NTAuth|stale CES address')
            if ($deletes -and [string]$e.Title -notmatch '^Add ') { [string]$e.Class | Should -Be 'Removal' -Because ('{0} "{1}"' -f $e.Id, $e.Title) }
        }
    }
}

Describe 'D23: the cause registry and the engine' {
    It 'stamps every confirmable cause somewhere in the engine, and never a cause the registry calls not confirmable' {
        $src = @(Get-ChildItem -LiteralPath (Join-Path $script:RepoRoot 'src') -Recurse -Filter '*.ps1' | Where-Object { $_.FullName -notmatch '\\Gui\\' } | ForEach-Object { [System.IO.File]::ReadAllText($_.FullName) }) -join "`n"
        foreach ($k in $script:Causes.Keys) {
            $stamped = ($src -match ("-Cause\s+'" + [regex]::Escape($k) + "'")) -or ($src -match ("Cause\s*=\s*'" + [regex]::Escape($k) + "'"))
            if ($script:Causes[$k].ContainsKey('Confirmable') -and $script:Causes[$k].Confirmable -eq $false) {
                $stamped | Should -BeFalse -Because ('{0} is not confirmable yet' -f $k)
                [string]$script:Causes[$k].Needs | Should -Not -BeNullOrEmpty -Because ('{0}: the evidence the engine would need' -f $k)
            }
            else { $stamped | Should -BeTrue -Because ('{0} must be stamped where the engine reads the fact' -f $k) }
        }
    }
    It 'lists every gap in docs/ROADMAP.md with the evidence that is needed' {
        $road = [System.IO.File]::ReadAllText((Join-Path $script:RepoRoot 'docs\ROADMAP.md'), [System.Text.Encoding]::UTF8)
        foreach ($k in @($script:Causes.Keys | Where-Object { $script:Causes[$_].ContainsKey('Confirmable') -and $script:Causes[$_].Confirmable -eq $false })) { $road | Should -Match ([regex]::Escape('`' + $k + '`')) -Because $k }
    }
    It 'writes only through Add-MspkiConfirmedCause (no other code sets ConfirmedCauses)' {
        foreach ($file in Get-ChildItem -LiteralPath (Join-Path $script:RepoRoot 'src') -Recurse -Filter '*.ps1') {
            if ($file.Name -eq 'ConfirmedCause.ps1') { continue }
            $t = [System.IO.File]::ReadAllText($file.FullName)
            $t | Should -Not -Match "NotePropertyName\s+'?ConfirmedCauses" -Because $file.Name
            $t | Should -Not -Match '\.ConfirmedCauses\s*\+?=' -Because $file.Name
        }
    }
}

Describe 'A3: an entry that is under revision or withdrawn reaches nothing' {
    It 'is never matched, shown, copied or saved, even with a confirmed cause on a finding it is about: <Id>' -ForEach $script:NotOffered {
        $e = @($script:Catalog | Where-Object { $_.Id -eq $Id })[0]
        if (@($e.AppliesTo).Count -eq 0) { Set-ItResult -Skipped -Because 'the entry is about no finding (RP-45)'; return }
        $f = & $script:FindingFor $e
        # Every confirmable cause of the registry is stamped on the finding: still nothing may come out for this entry.
        $proof = & (Get-Module MspkiHealthCheck) { Get-MspkiCaRetirementProof -Kind HostRetired -Subject 'Example-Sub-CA' -HostName 'old-ca01.corp.example.test' -Dns ([pscustomobject]@{ State = 'NoSuchName'; Detail = 'd' }) -Directory ([pscustomobject]@{ State = 'NoAccount'; Detail = 'a' }) }
        $proof2 = & (Get-Module MspkiHealthCheck) { Get-MspkiCaRetirementProof -Kind InstallationRetired -Subject 'Example-Sub-CA' -CaAnswered $true -CaListsCertificate $false -InAia $false }
        foreach ($k in $script:Causes.Keys) {
            if ($script:Causes[$k].ContainsKey('Confirmable') -and $script:Causes[$k].Confirmable -eq $false) { continue }
            $p = $(if ($k -eq 'ca-host-retired') { $proof } elseif ($k -eq 'ca-installation-retired') { $proof2 } else { $null })
            & (Get-Module MspkiHealthCheck) { param($F, $C, $P) Add-MspkiConfirmedCause -Finding $F -Cause $C -Evidence 'Observed in this run.' -Proof $P } $f $k $p
        }
        $marks = & $script:Marks $e
        $ids = @(& (Get-Module MspkiHealthCheck) { param($F) Get-MspkiFixScriptMatch -Finding $F | ForEach-Object { [string]$_.Id } } $f)
        $ids | Should -Not -Contain $Id
        $state = & (Get-Module MspkiHealthCheck) { param($F) Get-MspkiFixScriptState -Finding $F } $f
        @($state.Views | Where-Object { $_.Id -eq $Id }).Count | Should -Be 0
        $card = Get-MspkiGuiFixCard -Finding $f -State $state
        Get-MspkiGuiFixSheet -Finding $f -EntryId $Id -Views $state.Views | Should -BeNullOrEmpty
        Get-MspkiGuiFixSheet -Finding $f -EntryId $Id | Should -BeNullOrEmpty
        $html = & (Get-Module MspkiHealthCheck) { param($F) $sb = New-Object System.Text.StringBuilder; $st = Get-MspkiHtmlFixState -Finding $F; foreach ($v in @($st.Views)) { [void]$sb.Append((New-MspkiHtmlFixScript -View $v)) }; [void]$sb.Append((New-MspkiHtmlFixNote -State $st)); [void]$sb.Append((ConvertTo-MspkiHtmlFinding -Finding $F)); $sb.ToString() } $f
        $everything = (($state | ConvertTo-Json -Depth 8), ($card | ConvertTo-Json -Depth 8), $html) -join "`n"
        foreach ($m in $marks) { $everything.Contains([string]$m) | Should -BeFalse -Because ('"{0}" of {1} must not appear' -f $m, $Id) }
        if ([string]$e.State -ceq 'Withdrawn') { $everything | Should -Not -Match 'revised|withdrawn' }
    }
    It 'says "being revised" on a failing finding that an under-revision entry is about, and nothing of the kind for a withdrawn one' {
        $ur = @($script:Catalog | Where-Object { $_.Id -eq 'RP-15' })[0]
        $s = & (Get-Module MspkiHealthCheck) { param($F) Get-MspkiFixScriptState -Finding $F } (& $script:FindingFor $ur)
        $s.State | Should -Be 'UnderRevision'
        $s.Why | Should -Be 'A proven script for this problem is being revised.'
        $s.Text | Should -Be 'Use the guided steps below.'
        foreach ($id in 'RP-33') {
            $w = @($script:Catalog | Where-Object { $_.Id -eq $id })[0]
            foreach ($rule in @($w.AppliesTo)) {
                $w2 = $w.Clone(); $w2.AppliesTo = @($rule)
                $sw = & (Get-Module MspkiHealthCheck) { param($F) Get-MspkiFixScriptState -Finding $F } (& $script:FindingFor $w2 -Status 'Warning')
                $sw.HasScript | Should -BeFalse -Because $id
                ($sw | ConvertTo-Json -Depth 6) | Should -Not -Match 'revised|withdrawn|RP-\d\d|script exists' -Because $id
            }
        }
    }
}

Describe 'A3: the counts reflect only what is offered' {
    BeforeAll {
        # Five findings: one offered (cause confirmed, RP-01), one about RP-01 without a confirmed cause, one about an under-revision
        # entry, one about a withdrawn entry, one pass.
        $byId = @{}; foreach ($e in $script:Catalog) { $byId[[string]$e.Id] = $e }
        $a = & $script:FindingFor $byId['RP-01']; $a.Id = 'F0001'
        & (Get-Module MspkiHealthCheck) { param($F) Add-MspkiConfirmedCause -Finding $F -Cause 'ca-service-stopped' -Evidence 'The service state was read: Stopped.' } $a
        $b = & $script:FindingFor $byId['RP-01']; $b.Id = 'F0002'
        $c = & $script:FindingFor $byId['RP-15']; $c.Id = 'F0003'
        $d = & $script:FindingFor $byId['RP-37'] -Status 'Warning'; $d.Id = 'F0004'
        $p = & $script:FindingFor $byId['RP-01'] -Status 'Pass'; $p.Id = 'F0005'
        $script:Five = @($a, $b, $c, $d, $p)
    }
    It 'counts one finding in the window''s map and the job, and attaches one id for results.json' {
        $map = Get-MspkiGuiFixMap -Findings $script:Five
        @($map.Keys) | Should -Be @('F0001')
        # FIX-7 D28: the window asks for a live run with Live = $true (without it the job offers nothing: tests/Fix7.LiveOnly.Tests.ps1).
        $job = Invoke-MspkiGuiFixJob -Request @{ Gen = 1; Options = @{ Findings = $script:Five; Live = $true } }
        @($job.Map.Keys) | Should -Be @('F0001')
        $job.States['F0003'].State | Should -Be 'UnderRevision'
        $job.States['F0002'].State | Should -Be 'NotConfirmed'
        $job.States.ContainsKey('F0005') | Should -BeFalse
        $copy = @($script:Five | ForEach-Object { $_ | ConvertTo-Json -Depth 6 | ConvertFrom-Json })
        & (Get-Module MspkiHealthCheck) { param($L) Add-MspkiFindingFixScript -Findings $L } $copy | Should -Be 1
        @($copy | Where-Object { $null -ne $_.PSObject.Properties['FixScripts'] } | ForEach-Object { $_.Id }) | Should -Be @('F0001')
        @($copy[0].FixScripts) | Should -Be @('RP-01')
    }
    It 'says the same number in the Overview line and in the executive summary' {
        Get-MspkiGuiFixSummaryText -Count 1 | Should -Be '1 finding has a fix script for a cause this run confirmed.'
        Get-MspkiGuiFixSummaryText -Count 3 | Should -Be '3 findings have a fix script for a cause this run confirmed.'
        Get-MspkiGuiFixSummaryText -Count 0 | Should -Be ''
    }
}
