# FINISH-1 Part A (docs/FIX-MODE.md section 12; owner decisions D23 to D26): a fix script is offered only for a cause the run confirmed.
# The gate: the entry's state is Offerable, it passes the shape test, the finding is not a pass, and the finding's ConfirmedCauses holds
# the cause the entry repairs. Status code, category, topic and message can never offer a script. A removal entry needs a retirement
# cause, which only a retirement proof can stamp. When several entries fit, nothing is chosen for the user.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    . (Join-Path $script:RepoRoot 'src\Gui\GuiModel.ps1')
    . (Join-Path $script:RepoRoot 'src\Gui\GuiFix.ps1')
    # A complete synthetic entry (generic names); each test changes one thing.
    $script:NewEntry = {
        param([string]$Id = 'RP-90', [string]$Repairs = 'ca-service-stopped', [string]$State = 'Offerable', [string]$Class = 'Repair')
        @{
            Id = $Id; Title = ('Test entry {0}' -f $Id); ScriptName = ('Fix-Test{0}.ps1' -f ($Id -replace '\D', ''))
            AppliesTo = @(@{ StatusCode = 'SERVICE_STOPPED'; Topic = 'CA_SERVICE_STOPPED' })
            Repairs = $Repairs; State = $State; StateWhy = $(if ($State -eq 'Offerable') { '' } else { 'A6B-99' }); Class = $Class
            WhyItHappens = 'why'; WhyTheFixWorks = 'works'; RightsNeeded = 'local administrator'; WhereToRun = 'on the CA host'
            Parameters = @(@{ Name = 'BackupFolder'; Required = $false; Default = 'x'; Description = 'where the backup goes' })
            HowToVerify = 'verify'; HowToUndo = 'undo'; RiskLevel = 'Low: starts a service.'; RestartImpact = 'None: the service is not running.'
            ProvenOn = '2026-12-01 (FIX-4)'
            Proof = @{ Session = 'FIX-4'; Injected = '2026-12-01'; Detected = '2026-12-01'; Fixed = '2026-12-01'; Verified = '2026-12-01'; Undone = '2026-12-01'; UndoHow = 'the inject' }
            Script = "param([string]`$BackupFolder = 'x')`r`n# 1. Precheck`r`n# 2. Backup`r`n# 3. Change`r`n# 4. Verify`r`nWrite-Output 'Result: fixed'"
        }
    }
    # A finding whose status code, category, topic and message all fit the entry's AppliesTo rule (what the old matcher needed).
    $script:NewFinding = {
        param([string]$Status = 'Fail')
        [pscustomobject]@{ Id = 'F0001'; Status = $Status; StatusCode = 'SERVICE_STOPPED'; Category = 'CA'; Target = 'Example-Sub-CA'; Endpoint = ''; RelatedCA = 'Example-Sub-CA'; Confidence = 'Confirmed'
            Message = 'Certificate Services on the CA host sub-ca01.corp.example.test is not running (service state: Stopped).'; Diagnosis = [pscustomobject]@{ Topic = 'CA_SERVICE_STOPPED' } }
    }
    $script:Stamp = { param($F, [string]$Cause, [string]$Evidence = 'The service state was read: Stopped.', $Proof = $null)
        & (Get-Module MspkiHealthCheck) { param($F, $C, $E, $P) Add-MspkiConfirmedCause -Finding $F -Cause $C -Evidence $E -Proof $P } $F $Cause $Evidence $Proof }
    $script:Match = { param($F, $Catalog) @(& (Get-Module MspkiHealthCheck) { param($F, $C) Get-MspkiFixScriptMatch -Finding $F -Catalog $C | ForEach-Object { [string]$_.Id } } $F @($Catalog)) }
    $script:State = { param($F, $Catalog) & (Get-Module MspkiHealthCheck) { param($F, $C) Get-MspkiFixScriptState -Finding $F -Catalog $C } $F @($Catalog) }
    $script:Proven = { & (Get-Module MspkiHealthCheck) {
            Get-MspkiCaRetirementProof -Kind HostRetired -Subject 'Example-Old-CA' -HostName 'old-ca01.corp.example.test' `
                -Dns ([pscustomobject]@{ State = 'NoSuchName'; Servers = @('192.0.2.10'); Detail = 'asked 1 DNS server of corp.example.test: no such name' }) `
                -Directory ([pscustomobject]@{ State = 'NoAccount'; Detail = 'global catalog: no computer account with dNSHostName old-ca01.corp.example.test' }) } }
}

Describe 'D23: the gate (a script is offered only for a cause the run confirmed)' {
    It 'offers nothing when status code, category, topic and message fit but the run confirmed no cause' {
        $f = & $script:NewFinding
        (& $script:Match $f (& $script:NewEntry)).Count | Should -Be 0
    }
    It 'offers the entry when the finding carries the cause the entry repairs' {
        $f = & $script:NewFinding
        & $script:Stamp $f 'ca-service-stopped'
        & $script:Match $f (& $script:NewEntry) | Should -Be @('RP-90')
        @($f.ConfirmedCauses).Count | Should -Be 1
        $f.ConfirmedCauses[0].Cause | Should -Be 'ca-service-stopped'
        $f.ConfirmedCauses[0].Evidence | Should -Be 'The service state was read: Stopped.'
    }
    It 'offers nothing for another confirmed cause, however well the rule fits' {
        $f = & $script:NewFinding
        & $script:Stamp $f 'reverse-zone-missing' 'No zone holds the address.'
        (& $script:Match $f (& $script:NewEntry)).Count | Should -Be 0
    }
    It 'offers on the cause alone: the AppliesTo rule is not needed for the offer' {
        $f = & $script:NewFinding; $f.StatusCode = 'RPC_FAIL'; $f.Diagnosis = [pscustomobject]@{ Topic = 'CA_NO_ANSWER' }
        & $script:Stamp $f 'ca-service-stopped'
        & $script:Match $f (& $script:NewEntry) | Should -Be @('RP-90')
    }
    It 'never offers an entry that is under revision or withdrawn, with the cause confirmed' {
        $f = & $script:NewFinding
        & $script:Stamp $f 'ca-service-stopped'
        foreach ($s in 'UnderRevision', 'Withdrawn', '', 'offerable ', 'Proven') { (& $script:Match $f (& $script:NewEntry -State $s)).Count | Should -Be 0 -Because ('state "{0}"' -f $s) }
    }
    It 'never offers an entry that names no cause, or a cause the registry does not hold' {
        $f = & $script:NewFinding
        & $script:Stamp $f 'ca-service-stopped'
        (& $script:Match $f (& $script:NewEntry -Repairs '')).Count | Should -Be 0
        (& $script:Match $f (& $script:NewEntry -Repairs 'made-up-cause')).Count | Should -Be 0
        $e = & $script:NewEntry; $e.Remove('Repairs'); (& $script:Match $f $e).Count | Should -Be 0
    }
    It 'never offers on a pass or a "not applicable" finding' {
        foreach ($s in 'Pass', 'NotApplicable') {
            $f = & $script:NewFinding -Status $s
            $f | Add-Member -NotePropertyName ConfirmedCauses -NotePropertyValue @([pscustomobject]@{ Cause = 'ca-service-stopped'; Evidence = 'x' })
            (& $script:Match $f (& $script:NewEntry)).Count | Should -Be 0 -Because $s
        }
    }
    It 'offers nothing for a results file written before this rule (ids stored, no confirmed cause)' {
        $f = & $script:NewFinding
        $f | Add-Member -NotePropertyName FixScripts -NotePropertyValue ([string[]]@('RP-01'))
        (Get-MspkiGuiFixMap -Findings @($f)).Count | Should -Be 0
        @(& (Get-Module MspkiHealthCheck) { param($F) Get-MspkiFixScriptView -Finding $F } $f).Count | Should -Be 0
    }
    It 'reads confirmed causes back from results.json (objects, a single object, or nothing)' {
        $f = & $script:NewFinding
        & $script:Stamp $f 'ca-service-stopped'
        $back = ($f | ConvertTo-Json -Depth 6 | ConvertFrom-Json)
        & $script:Match $back (& $script:NewEntry) | Should -Be @('RP-90')
        $one = & $script:NewFinding; $one | Add-Member -NotePropertyName ConfirmedCauses -NotePropertyValue ([pscustomobject]@{ Cause = 'ca-service-stopped'; Evidence = 'x' })
        & $script:Match $one (& $script:NewEntry) | Should -Be @('RP-90')
        $bad = & $script:NewFinding; $bad | Add-Member -NotePropertyName ConfirmedCauses -NotePropertyValue @('ca-service-stopped')
        (& $script:Match $bad (& $script:NewEntry)).Count | Should -Be 0 -Because 'a bare id without its evidence sentence is not a confirmed cause'
    }
}

Describe 'D23: only the engine stamps a cause, and only with evidence' {
    It 'refuses a cause the registry does not hold, an empty evidence sentence, and a passing finding' {
        $f = & $script:NewFinding
        { & $script:Stamp $f 'made-up-cause' } | Should -Throw
        { & $script:Stamp $f 'ca-service-stopped' '  ' } | Should -Throw
        $p = & $script:NewFinding -Status 'Pass'
        { & $script:Stamp $p 'ca-service-stopped' } | Should -Throw
        $f.PSObject.Properties['ConfirmedCauses'] | Should -BeNullOrEmpty
    }
    It 'does not stamp the same cause twice' {
        $f = & $script:NewFinding
        & $script:Stamp $f 'ca-service-stopped'; & $script:Stamp $f 'ca-service-stopped'
        @($f.ConfirmedCauses).Count | Should -Be 1
    }
    It 'gives every registry cause a statement, an evidence text and a class' {
        $all = & (Get-Module MspkiHealthCheck) { Get-MspkiFixCause }
        $all.Count | Should -BeGreaterThan 5
        foreach ($k in $all.Keys) {
            $k | Should -Match '^[a-z0-9]+(-[a-z0-9]+)+$'
            [string]$all[$k].Statement | Should -Not -BeNullOrEmpty -Because $k
            [string]$all[$k].Evidence | Should -Not -BeNullOrEmpty -Because $k
            [string]$all[$k].Class | Should -BeIn @('Repair', 'Retirement') -Because $k
        }
    }
}

Describe 'D25: the removal class needs positive proof of retirement' {
    It 'refuses a retirement cause without a proof, and with a proof that is not proven' {
        $f = & $script:NewFinding -Status 'Warning'
        { & $script:Stamp $f 'ca-host-retired' 'The host does not resolve from this computer.' } | Should -Throw
        $weak = & (Get-Module MspkiHealthCheck) {
            Get-MspkiCaRetirementProof -Kind HostRetired -Subject 'Example-Old-CA' -HostName 'old-ca01.corp.example.test' `
                -Dns ([pscustomobject]@{ State = 'NoSuchName'; Servers = @('192.0.2.10'); Detail = 'x' }) -Directory ([pscustomobject]@{ State = 'NotSearched'; Detail = 'the global catalog was not reached' }) }
        $weak.Proven | Should -BeFalse
        { & $script:Stamp $f 'ca-host-retired' 'x' $weak } | Should -Throw
        { & $script:Stamp $f 'ca-host-retired' 'x' ([pscustomobject]@{ Proven = $true }) } | Should -Throw -Because 'a hand-made object is not a proof'
        $f.PSObject.Properties['ConfirmedCauses'] | Should -BeNullOrEmpty
    }
    It 'accepts the proof only when the domain''s own DNS and the directory agree' {
        $rows = @(
            @{ Dns = 'NoSuchName'; Dir = 'NoAccount'; Proven = $true }
            @{ Dns = 'NoSuchName'; Dir = 'AccountExists'; Proven = $false }
            @{ Dns = 'NoSuchName'; Dir = 'NotSearched'; Proven = $false }
            @{ Dns = 'Resolves'; Dir = 'NoAccount'; Proven = $false }
            @{ Dns = 'NotAsked'; Dir = 'NoAccount'; Proven = $false }
            @{ Dns = 'NoAnswer'; Dir = 'NoAccount'; Proven = $false }
            @{ Dns = 'Mixed'; Dir = 'NoAccount'; Proven = $false }
            @{ Dns = ''; Dir = ''; Proven = $false }
        )
        foreach ($r in $rows) {
            $p = & (Get-Module MspkiHealthCheck) { param($d, $a)
                Get-MspkiCaRetirementProof -Kind HostRetired -Subject 'Example-Old-CA' -HostName 'old-ca01.corp.example.test' `
                    -Dns ([pscustomobject]@{ State = $d; Servers = @('192.0.2.10'); Detail = 'dns detail' }) -Directory ([pscustomobject]@{ State = $a; Detail = 'directory detail' }) } $r.Dns $r.Dir
            $p.Proven | Should -Be $r.Proven -Because ('DNS {0}, directory {1}' -f $r.Dns, $r.Dir)
            if (-not $r.Proven) { [string]$p.NotProvenWhy | Should -Not -BeNullOrEmpty }
        }
        $none = & (Get-Module MspkiHealthCheck) { Get-MspkiCaRetirementProof -Kind HostRetired -Subject 'Example-Old-CA' -HostName 'old-ca01.corp.example.test' }
        $none.Proven | Should -BeFalse -Because 'no facts, no proof'
    }
    It 'offers a removal entry only on a retirement cause stamped by a proof' {
        $e = & $script:NewEntry -Id 'RP-91' -Repairs 'ca-host-retired' -Class 'Removal'
        $f = & $script:NewFinding -Status 'Warning'
        (& $script:Match $f $e).Count | Should -Be 0
        & $script:Stamp $f 'ca-host-retired' 'DNS of the domain and the directory agree that the host is gone.' (& $script:Proven)
        & $script:Match $f $e | Should -Be @('RP-91')
    }
    It 'never offers a removal entry whose cause is not a retirement cause' {
        $e = & $script:NewEntry -Id 'RP-92' -Repairs 'ca-service-stopped' -Class 'Removal'
        $f = & $script:NewFinding
        & $script:Stamp $f 'ca-service-stopped'
        (& $script:Match $f $e).Count | Should -Be 0
        (& (Get-Module MspkiHealthCheck) { param($x) Test-MspkiFixScriptOfferable -Entry $x } $e).Missing -join ' ' | Should -Match 'Removal'
    }
    It 'never offers a removal entry when the finding names no CA to confirm in words' {
        $e = & $script:NewEntry -Id 'RP-91' -Repairs 'ca-host-retired' -Class 'Removal'
        $f = & $script:NewFinding -Status 'Warning'; $f.RelatedCA = ''
        & $script:Stamp $f 'ca-host-retired' 'x' (& $script:Proven)
        (& $script:Match $f $e).Count | Should -Be 0
    }
    It 'is never eligible for a one-click fix' {
        $rem = & $script:NewEntry -Id 'RP-91' -Repairs 'ca-host-retired' -Class 'Removal'
        $rep = & $script:NewEntry
        & (Get-Module MspkiHealthCheck) { param($a, $b)
            Test-MspkiFixScriptButtonEligible -Entry $a | Should -BeFalse
            Test-MspkiFixScriptButtonEligible -Entry $b | Should -BeTrue
            $u = $b.Clone(); $u.State = 'UnderRevision'; Test-MspkiFixScriptButtonEligible -Entry $u | Should -BeFalse
        } $rem $rep
    }
}

Describe 'D24: several scripts, and what the card says first' {
    It 'states the cause and the run''s evidence first, and calls the script proven only with its lab date' {
        $f = & $script:NewFinding
        & $script:Stamp $f 'ca-service-stopped'
        $s = & $script:State $f (& $script:NewEntry)
        $s.State | Should -Be 'One'
        $s.Heading | Should -Be 'Fix script for a confirmed cause'
        $v = $s.Views[0]
        $v.Cause | Should -Be 'ca-service-stopped'
        $v.CauseStatement | Should -Be 'Certificate Services on the CA host is stopped.'
        $v.CauseEvidence | Should -Be 'The service state was read: Stopped.'
        $v.IsRemoval | Should -BeFalse
        $lines = @($v.CopyScript -split "`r`n")
        $lines[2] | Should -Be '# Repairs this cause: Certificate Services on the CA host is stopped.'
        $lines[3] | Should -Be '# Confirmed by this run: The service state was read: Stopped.'
    }
    It 'lists every script with the cause it repairs and chooses none' {
        $f = & $script:NewFinding
        & $script:Stamp $f 'ca-service-stopped'
        & $script:Stamp $f 'reverse-zone-missing' 'No reverse zone holds the address.'
        $cat = @((& $script:NewEntry), (& $script:NewEntry -Id 'RP-93' -Repairs 'reverse-zone-missing'))
        $s = & $script:State $f $cat
        $s.State | Should -Be 'Several'
        $s.Count | Should -Be 2
        $s.Text | Should -Match 'Nothing is chosen for you'
        @($s.Views | ForEach-Object { $_.CauseStatement }) | Should -Be @('Certificate Services on the CA host is stopped.', 'The DNS servers hold no reverse lookup zone for the subnet of the PKI hosts.')
        $card = Get-MspkiGuiFixCard -Finding $f -State $s
        @($card.Rows).Count | Should -Be 2
        foreach ($r in $card.Rows) { $r.Repairs | Should -Match '^Repairs: '; $r.OpenName | Should -Match 'repairs' }
        # The sheet opens only for a named entry: nothing is "the first".
        Get-MspkiGuiFixSheet -Finding $f -Views $s.Views | Should -BeNullOrEmpty
        (Get-MspkiGuiFixSheet -Finding $f -EntryId 'RP-93' -Views $s.Views).Id | Should -Be 'RP-93'
    }
    It 'opens the one script of a finding without a name (there is nothing to choose)' {
        $f = & $script:NewFinding
        & $script:Stamp $f 'ca-service-stopped'
        $s = & $script:State $f (& $script:NewEntry)
        (Get-MspkiGuiFixSheet -Finding $f -Views $s.Views).Id | Should -Be 'RP-90'
    }
}

Describe 'A6: the honest lines when nothing is offered' {
    It 'says that a proven script is being revised, and offers nothing' {
        $f = & $script:NewFinding
        & $script:Stamp $f 'ca-service-stopped'
        $s = & $script:State $f (& $script:NewEntry -State 'UnderRevision')
        $s.State | Should -Be 'UnderRevision'
        $s.HasScript | Should -BeFalse
        @($s.Views).Count | Should -Be 0
        ('{0} {1} {2}' -f $s.Heading, $s.Why, $s.Text) | Should -Match 'A proven script for this problem is being revised'
        $s.Text | Should -Match 'guided steps'
        ($s | ConvertTo-Json -Depth 6) | Should -Not -Match 'RP-90|Fix-Test|Write-Output'
    }
    It 'does not mention a withdrawn entry at all' {
        $f = & $script:NewFinding
        & $script:Stamp $f 'ca-service-stopped'
        $s = & $script:State $f (& $script:NewEntry -State 'Withdrawn')
        $s.State | Should -Not -Be 'UnderRevision'
        $s.HasScript | Should -BeFalse
        ($s | ConvertTo-Json -Depth 6) | Should -Not -Match 'RP-90|Fix-Test|revised|withdrawn'
    }
    It 'says which cause was not confirmed when an offerable entry is about the finding' {
        $f = & $script:NewFinding
        $s = & $script:State $f (& $script:NewEntry)
        $s.State | Should -Be 'NotConfirmed'
        $s.HasScript | Should -BeFalse
        $s.Why | Should -Match 'this run did not confirm that cause'
        $s.Why | Should -Match 'Certificate Services on the CA host is stopped'
        ($s | ConvertTo-Json -Depth 6) | Should -Not -Match 'Write-Output'
    }
    It 'shows no repair card on a note without an offer, and marks an offer on a note as optional (A6A-07)' {
        $f = & $script:NewFinding -Status 'Information'
        (& $script:State $f (& $script:NewEntry)).HasCard | Should -BeFalse
        (& $script:State $f (& $script:NewEntry -State 'UnderRevision')).HasCard | Should -BeFalse
        & $script:Stamp $f 'ca-service-stopped'
        $s = & $script:State $f (& $script:NewEntry)
        $s.State | Should -Be 'One'
        $s.Views[0].Optional | Should -BeTrue
        $s.Views[0].OptionalText | Should -Match 'Optional'
    }
}
