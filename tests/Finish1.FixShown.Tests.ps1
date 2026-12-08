# FINISH-1 A5 (docs/FIX-MODE.md section 12.7): how a fix script is offered and shown. Each test names the audit finding it closes and
# fails on the behaviour the audit found:
#   A6A-01  a filled value is one PowerShell literal whatever quote characters it holds (U+0027, U+2018 to U+201B);
#   A6A-17  a finding that is not Confirmed is never offered a script, whatever it carries;
#   A6A-23  a switch that is off reads "Off unless you add -Name", never an empty string;
#   A6B-15  no green pill on a change to a production PKI; a removal script is never rated below High on screen;
#   A6B-17  every fix script says what security software may report;
#   D25     the screen model of a removal script: nothing to copy, and it says so, until the CA's name is typed.
# Nothing here runs a script text: a command line is only PARSED (System.Management.Automation.Language.Parser), never invoked.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    . (Join-Path $script:RepoRoot 'src\Gui\GuiModel.ps1')
    . (Join-Path $script:RepoRoot 'src\Gui\GuiFix.ps1')
    $script:Catalog = @(& (Get-Module MspkiHealthCheck) { Get-MspkiFixScriptCatalog -Reload })
    $script:Entry = { param([string]$Id) @($script:Catalog | Where-Object { [string]$_.Id -eq $Id })[0] }
    # A real finding with the given confidence; -Cause stamps a confirmed cause the way an analyzer does.
    # FIX-12: a removal entry is offered only on the finding it is about (its AppliesTo); the RP-04 finding reads as the analyzer writes it.
    $script:AsNtAuthLeftover = { param($f) $f.Message = 'A certificate with the name of Example-Sub-CA (valid to 2027-01-01) that the CA itself does not list is in NTAuth but not in the AIA container: a leftover of an earlier installation that is still trusted for logon.'; $f | Add-Member -NotePropertyName Diagnosis -NotePropertyValue ([pscustomobject]@{ Topic = 'NTAUTH_AIA_MISMATCH'; Title = 'A test topic'; Summary = ''; BasisNote = ''; Basis = 'Typical'; Causes = @(); Sources = @() }) -Force; $f }
    $script:Finding = {
        param([string]$Cause = '', [string]$Confidence = 'Confirmed', [string]$Status = 'Fail', [string]$Target = 'Example-Sub-CA')
        $f = & (Get-Module MspkiHealthCheck) { param($s, $c, $t) New-MspkiFinding -Category 'CA' -Target $t -RelatedCA 'Example-Sub-CA' -Status $s -StatusCode 'CONFIG_MISMATCH' -Sources 'test' -Confidence $c -Message 'A finding of a test.' } $Status $Confidence $Target
        $f.Id = 'F0200'
        if ($Cause) { & (Get-Module MspkiHealthCheck) { param($x, $c) Add-MspkiConfirmedCause -Finding $x -Cause $c -Evidence 'The fact was read in this run.' } $f $Cause }
        return $f
    }
    # A copy of a catalog entry that repairs another cause (the product's own entries are never changed).
    $script:Clone = { param([string]$Id, [string]$Repairs) $e = (& $script:Entry $Id).Clone(); $e['State'] = 'Offerable'; $e['StateWhy'] = ''; $e['Repairs'] = $Repairs; $e['Class'] = 'Repair'; return $e }
    $script:Literal = { param([string]$v) & (Get-Module MspkiHealthCheck) { param($x) ConvertTo-MspkiFixScriptLiteral -Value $x } $v }
    # Parses one line of PowerShell without running it: { Errors; Statements; Commands; Strings }.
    $script:Parse = {
        param([string]$Text)
        $tok = $null; $err = $null
        $ast = [System.Management.Automation.Language.Parser]::ParseInput($Text, [ref]$tok, [ref]$err)
        [pscustomobject]@{
            Errors     = @($err).Count
            Statements = @($ast.EndBlock.Statements).Count
            Commands   = @($ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.CommandAst] }, $true))
            Strings    = @($ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.StringConstantExpressionAst] -and $n.StringConstantType -eq 'SingleQuoted' }, $true))
        }
    }
}

Describe 'A6A-01: a filled value is one literal, whatever quote characters it holds' {
    It 'gives the value back unchanged for the quote character U+<_>' -ForEach @('0027', '2018', '2019', '201A', '201B') {
        $ch = [string][char][Convert]::ToInt32($_, 16)
        $value = 'O' + $ch + 'Brien CA'
        $p = & $script:Parse ('$v = ' + (& $script:Literal $value))
        $p.Errors | Should -Be 0
        $p.Statements | Should -Be 1
        $p.Strings.Count | Should -Be 1
        $p.Strings[0].Value | Should -BeExactly $value
    }
    It 'keeps a crafted name inside the literal: no second statement and no command' {
        $value = 'Example' + [char]0x2019 + '; Remove-Item C:\x -Recurse; ' + [char]0x2018 + 'CA'
        $p = & $script:Parse ('.\Fix-Something.ps1 -CaName ' + (& $script:Literal $value))
        $p.Errors | Should -Be 0
        $p.Statements | Should -Be 1
        $p.Commands.Count | Should -Be 1
        $p.Strings.Count | Should -Be 1
        $p.Strings[0].Value | Should -BeExactly $value
    }
    It 'builds the command line of a view from a finding whose name holds a typographic quote as one command' {
        $e = & $script:Clone 'RP-14' 'ca-service-stopped'
        $name = 'Web' + [char]0x2019 + '; Stop-Service x; ' + [char]0x2018 + 'Server'
        $f = & $script:Finding 'ca-service-stopped' 'Confirmed' 'Fail' $name
        $f.Endpoint = 'CN=' + $name + ',CN=Certificate Templates,CN=Public Key Services,CN=Services,CN=Configuration,DC=example,DC=test'
        $v = @(& (Get-Module MspkiHealthCheck) { param($x, $c) Get-MspkiFixScriptView -Finding $x -Catalog $c } $f @($e))[0]
        $v | Should -Not -BeNullOrEmpty
        $filled = @($v.Parameters | Where-Object { $_.Kind -eq 'Finding' })
        $filled.Count | Should -BeGreaterThan 0 -Because 'the test needs a value filled from the finding'
        $line = ([string]$v.Command) -replace '<REPLACE-ME:[^>]+>', "'x'"
        $p = & $script:Parse $line
        $p.Errors | Should -Be 0
        $p.Statements | Should -Be 1
        $p.Commands.Count | Should -Be 1
    }
}

Describe 'A6A-17: a finding that is not Confirmed is never offered a script' {
    It 'stamps no cause on a finding whose confidence is <_>' -ForEach @('Inferred', 'Unknown') {
        $f = & $script:Finding 'ca-service-stopped' $_
        @(& (Get-Module MspkiHealthCheck) { param($x) Get-MspkiFindingConfirmedCause -Finding $x } $f).Count | Should -Be 0
    }
    It 'offers nothing on an Inferred finding even when a results file carries the cause' {
        $f = & $script:Finding '' 'Inferred'
        $f | Add-Member -NotePropertyName ConfirmedCauses -NotePropertyValue @([pscustomobject]@{ Cause = 'ca-service-stopped'; Evidence = 'Written by hand into a results file.' }) -Force
        @(& (Get-Module MspkiHealthCheck) { param($x) Get-MspkiFixScriptMatch -Finding $x } $f).Count | Should -Be 0
        @(& (Get-Module MspkiHealthCheck) { param($x) Get-MspkiFixScriptView -Finding $x } $f).Count | Should -Be 0
        (Get-MspkiGuiFixMap -Findings @($f)).Count | Should -Be 0
    }
    It 'offers the script on the same finding when it is Confirmed' {
        $f = & $script:Finding 'ca-service-stopped' 'Confirmed'
        @(& (Get-Module MspkiHealthCheck) { param($x) Get-MspkiFixScriptMatch -Finding $x } $f | ForEach-Object { [string]$_.Id }) | Should -Be @('RP-01')
        (Get-MspkiGuiFixMap -Findings @($f)).Count | Should -Be 1
    }
}

Describe 'A6A-23: a value that has no default' {
    BeforeAll {
        $e = & $script:Clone 'RP-28' 'ca-service-stopped'
        $f = & $script:Finding 'ca-service-stopped'
        $script:V28 = @(& (Get-Module MspkiHealthCheck) { param($x, $c) Get-MspkiFixScriptView -Finding $x -Catalog $c } $f @($e))[0]
    }
    It 'reads "Off unless you add -Name" for a switch, with the kind "Optional switch"' {
        $p = @($script:V28.Parameters | Where-Object { $_.Name -eq 'Recycle' })[0]
        $p.Shown | Should -Be 'Off unless you add -Recycle'
        $p.KindText | Should -Be 'Optional switch'
        $p.Say | Should -BeLike 'Recycle: Off unless you add -Recycle. Optional switch.*'
    }
    It 'reads "Not set unless you add -Name" for another optional value without a default' {
        $p = @($script:V28.Parameters | Where-Object { $_.Name -eq 'PoolCredential' })[0]
        $p.Shown | Should -Be 'Not set unless you add -PoolCredential'
        $p.KindText | Should -Be 'Optional value'
    }
    It 'never shows an empty string as a value, and keeps such values out of the command line' {
        foreach ($p in @($script:V28.Parameters)) { [string]$p.Shown | Should -Not -Be "''" -Because $p.Name }
        [string]$script:V28.Command | Should -Not -Match '-Recycle|-PoolCredential|-PurgeKerberosTickets'
    }
}

Describe 'A6B-15: the risk pill' {
    It 'is never green: a Low rating is shown in the neutral tone' {
        $low = @($script:Catalog | Where-Object { [string]$_.State -ceq 'Offerable' -and [string]$_.RiskLevel -like 'Low:*' -and [string]$_.Class -ceq 'Repair' })[0]
        $low | Should -Not -BeNullOrEmpty
        $e = & $script:Clone ([string]$low.Id) 'ca-service-stopped'
        $v = @(& (Get-Module MspkiHealthCheck) { param($x, $c) Get-MspkiFixScriptView -Finding $x -Catalog $c } (& $script:Finding 'ca-service-stopped') @($e))[0]
        $v.RiskLevel | Should -Be 'Low'
        $v.RiskPill | Should -Be 'Low risk'
        $v.RiskTone | Should -Be 'Neutral'
    }
    It 'shows a removal script as "Removal: High risk" in the bad tone, whatever the catalog rates it' {
        $f = & $script:Finding
        $proof = & (Get-Module MspkiHealthCheck) { Get-MspkiCaRetirementProof -Kind InstallationRetired -Subject 'Example-Sub-CA' -CaAnswered $true -CaListsCertificate $false -InAia $false -Thumbprint 'AB12' }
        & (Get-Module MspkiHealthCheck) { param($x, $p) Add-MspkiConfirmedCause -Finding $x -Cause 'ca-installation-retired' -Evidence $p.Evidence -Proof $p } $f $proof
        [void](& $script:AsNtAuthLeftover $f)
        $v = @(& (Get-Module MspkiHealthCheck) { param($x) Get-MspkiFixScriptView -Finding $x } $f)[0]
        $v.Id | Should -Be 'RP-04'
        $v.IsRemoval | Should -BeTrue
        $v.RiskPill | Should -Be 'Removal: High risk'
        $v.RiskTone | Should -Be 'Bad'
        $v.RiskWhy | Should -BeLike 'A removal cannot be taken back by the tool*'
    }
}

Describe 'A6B-17: what security software may report' {
    It 'is said on every view and in the header of the copied text' {
        $v = @(& (Get-Module MspkiHealthCheck) { param($x) Get-MspkiFixScriptView -Finding $x } (& $script:Finding 'ca-service-stopped'))[0]
        [string]$v.SecurityNote | Should -Match 'security software'
        [string]$v.SecurityNote | Should -Match 'security team'
        [string]$v.CopyScript | Should -Match '(?m)^# Security software: '
    }
}

Describe 'D25: the screen model of a removal script' {
    BeforeAll {
        $script:Rm = & $script:Finding
        $proof = & (Get-Module MspkiHealthCheck) { Get-MspkiCaRetirementProof -Kind InstallationRetired -Subject 'Example-Sub-CA' -CaAnswered $true -CaListsCertificate $false -InAia $false -Thumbprint 'AB12' }
        & (Get-Module MspkiHealthCheck) { param($x, $p) Add-MspkiConfirmedCause -Finding $x -Cause 'ca-installation-retired' -Evidence $p.Evidence -Proof $p } $script:Rm $proof
        [void](& $script:AsNtAuthLeftover $script:Rm)
    }
    It 'cannot copy, holds no script text and says what is missing until the name is typed' {
        $s = Get-MspkiGuiFixSheet -Finding $script:Rm -EntryId 'RP-04'
        $s.NeedsConfirm | Should -BeTrue
        $s.CanCopy | Should -BeFalse
        $s.Locked | Should -BeTrue
        "$($s.Script)$($s.CopyScript)$($s.Command)" | Should -BeNullOrEmpty
        $s.ConfirmMark.Tone | Should -Be 'Warn'
        $s.ConfirmMark.Text | Should -Be 'Not confirmed yet. Copy and Save are off.'
    }
    It 'says so when what was typed is not the name' {
        $s = Get-MspkiGuiFixSheet -Finding $script:Rm -EntryId 'RP-04' -Typed 'Example-Sub'
        $s.CanCopy | Should -BeFalse
        $s.ConfirmMark.Text | Should -Be 'That is not the name of the CA. Copy and Save are off.'
    }
    It 'can copy once the name is typed, and says that the user confirmed it' {
        $s = Get-MspkiGuiFixSheet -Finding $script:Rm -EntryId 'RP-04' -Typed ' example-sub-ca '
        $s.CanCopy | Should -BeTrue
        $s.Locked | Should -BeFalse
        [string]$s.CopyScript | Should -Match 'REMOVAL SCRIPT'
        $s.ConfirmMark.Tone | Should -Be 'Good'
        $s.ConfirmMark.Text | Should -Be 'You confirmed that the earlier installation of Example-Sub-CA is retired. Copy and Save now work.'
    }
    It 'needs no confirmation for a repair script' {
        $s = Get-MspkiGuiFixSheet -Finding (& $script:Finding 'ca-service-stopped')
        $s.NeedsConfirm | Should -BeFalse
        $s.CanCopy | Should -BeTrue
        [string]$s.CauseNote | Should -Match 'guided steps'
    }
}

Describe 'What the user confirms in words depends on the cause (FINISH-1 D3; owner decision D25)' {
    # Found by driving the real window: the removal script for a leftover certificate of an EARLIER installation asked the user to
    # confirm that "the CA is retired", although the CA of that name runs today (that is the very proof the run holds).
    It 'names the earlier installation, not the CA, when only an earlier installation is retired' {
        $m = Get-Module MspkiHealthCheck
        (& $m { Get-MspkiFixRetiredPhrase -Cause 'ca-installation-retired' -Name 'Example-Sub-CA' }) | Should -Be 'the earlier installation of Example-Sub-CA'
        (& $m { Get-MspkiFixRetiredPhrase -Cause 'ca-host-retired' -Name 'Example-Sub-CA' }) | Should -Be 'Example-Sub-CA'
        (& $m { Get-MspkiFixRetiredPhrase -Cause 'ca-installation-retired' -Name '' }) | Should -Be 'the earlier installation of the CA'
    }
    It 'every retirement cause of the registry says what is retired, with the place for the name' {
        $all = & (Get-Module MspkiHealthCheck) { Get-MspkiFixCause }
        $n = 0
        foreach ($k in $all.Keys) {
            if ([string]$all[$k].Class -cne 'Retirement') { continue }
            $n++
            [string]$all[$k].Retired | Should -Match '\{0\}' -Because $k
            [string]$all[$k].RemovalRisk | Should -Match '\{0\}' -Because $k
            [string]$all[$k].RemovalRisk | Should -Match 'Copy and Save stay off until you confirm in words\.$' -Because $k
        }
        $n | Should -BeGreaterOrEqual 2
    }
    It 'the sheet asks for the right thing and never says that the running CA is retired' {
        $s = Get-MspkiGuiFixSheet -Finding $script:Rm -EntryId 'RP-04'
        $s.ConfirmHeading | Should -Be 'Removal script: confirm that the earlier installation of the CA is retired'
        $s.ConfirmPrompt | Should -Be 'Type the name of the CA to confirm that the earlier installation of Example-Sub-CA is retired: Example-Sub-CA'
        $s.ConfirmWhy | Should -Match 'the CA that runs under that name today is not touched'
        foreach ($t in $s.ConfirmHeading, $s.ConfirmPrompt, $s.ConfirmWhy, $s.ConfirmBoxName, $s.LockedText) { $t | Should -Not -Match 'retired CA|that Example-Sub-CA is retired|that the CA is retired' -Because $t }
    }
}