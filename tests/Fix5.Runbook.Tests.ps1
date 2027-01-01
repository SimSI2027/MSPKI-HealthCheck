# FIX-5 of 2026-12-26 (docs\CHECK-5.md C5-01, C5-03, C5-08, C5-09): the migration runbook never renames a CA, and a step is either a command that runs
# as copied or a step that is done by hand. tests\fixtures\certsvc-configuration-export.reg is a real registry export of a CA whose name holds
# its server's name, with every name, hash and security descriptor replaced.
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    . (Join-Path $PSScriptRoot 'MigrationFixture.ps1')
    $script:RealReg = Join-Path $PSScriptRoot 'fixtures\certsvc-configuration-export.reg'
    $script:Data = Import-PowerShellDataFile -LiteralPath (Join-Path $script:RepoRoot 'src\Knowledge\MigrationRunbook.psd1')
    $script:StepIn = { param($Plan, [string]$Id) @($Plan.Plans[0].Runbook.Steps | Where-Object Id -eq $Id)[0] }
    # The CA of the plan gets the name of the real export: CORP-CA01-CA on ca01.
    $script:Named = & $script:NewRun
    $script:Named = ($script:Named | ConvertTo-Json -Depth 14).Replace('Example Issuing CA', 'CORP-CA01-CA').Replace('Example%20Issuing%20CA', 'CORP-CA01-CA') | ConvertFrom-Json
    $script:NamedPlan = & $script:Plan $script:Named 'ca01.corp.example.test' 'ca03.corp.example.test'
    # The part of step X-09 before the import, run on a copy of the export. It holds text work only; the rest of the command is not run.
    $script:RunText = {
        param([string]$Folder)
        $cmd = [string](& $script:StepIn $script:NamedPlan 'X-09').Command
        $at = $cmd.IndexOf(' ; reg import'); if ($at -lt 0) { throw 'no import in step X-09' }
        $text = $cmd.Substring(0, $at).Replace('<BACKUP FOLDER>', $Folder)
        $err = $null; $ast = [System.Management.Automation.Language.Parser]::ParseInput($text, [ref]$null, [ref]$err); @($err).Count | Should -Be 0
        foreach ($c in @($ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.CommandAst] }, $true) | ForEach-Object { $_.GetCommandName() })) { $c | Should -BeIn @('Get-Content', 'ForEach-Object', 'Compare-Object', 'Format-Table', 'Out-Host', 'Out-String', 'Set-Content') }
        & ([scriptblock]::Create($text.Replace('Out-Host', 'Out-String')))
    }
    $script:Value = { param([string]$File, [string]$Name) @([System.IO.File]::ReadAllLines($File) | Where-Object { $_ -match ('^"' + $Name + '"=') }) }
}

Describe 'The CA keeps its name when its name holds the name of its server' {
    BeforeAll {
        $script:Dir = Join-Path $TestDrive 'named'; [void](New-Item -ItemType Directory -Path $script:Dir)
        Copy-Item -LiteralPath $script:RealReg -Destination (Join-Path $script:Dir 'CertSvc-Configuration.reg')
        $script:Out = (& $script:RunText $script:Dir | Out-String)
        $script:New = Join-Path $script:Dir 'CertSvc-Target.reg'
    }
    It 'the fixture is the case: the short name of the server stands in the name of the CA' {
        (& $script:Value $script:RealReg 'CommonName') | Should -Be '"CommonName"="CORP-CA01-CA"'
        (& $script:Value $script:RealReg 'CAServerName') | Should -Be '"CAServerName"="CA01.corp.example.test"'
    }
    It 'the active CA, its common name and every settings key keep the name' {
        (& $script:Value $script:New 'CommonName') | Should -Be '"CommonName"="CORP-CA01-CA"'
        @(& $script:Value $script:New 'Active')[0] | Should -Be '"Active"="CORP-CA01-CA"'
        $k = { param($p) @([System.IO.File]::ReadAllLines($p) | Where-Object { $_.StartsWith('[') }) }
        (& $k $script:New) | Should -Be (& $k $script:RealReg)
    }
    It 'the server name is the target''s, and that is the only line that changed' {
        (& $script:Value $script:New 'CAServerName') | Should -Be '"CAServerName"="ca03.corp.example.test"'
        $d = @(Compare-Object ([System.IO.File]::ReadAllLines($script:RealReg)) ([System.IO.File]::ReadAllLines($script:New)))
        $d.Count | Should -Be 2 -Because 'one line out, one line in'
    }
    It 'it shows what it changed, and the other lines with the old name' {
        $script:Out | Should -Match '"CAServerName"="ca03\.corp\.example\.test"'
        $script:Out | Should -Match '"CAServerName"="CA01\.corp\.example\.test"'
        $script:Out | Should -Match 'RequestFileName'
    }
    It 'the two values that exist only on some servers are changed too, and the CA''s name inside them stays' {
        $d = Join-Path $TestDrive 'more'; [void](New-Item -ItemType Directory -Path $d)
        $t = [System.IO.File]::ReadAllText($script:RealReg, [System.Text.Encoding]::Unicode).Replace("`"DBDirectory`"", "`"ConfigurationDirectory`"=`"\\\\CA01\\CertConfig`"`r`n`"DBDirectory`"").Replace("`"CAServerName`"", "`"CACertFileName`"=`"\\\\CA01.corp.example.test\\CertEnroll\\CA01.corp.example.test_CORP-CA01-CA.crt`"`r`n`"CAServerName`"")
        [System.IO.File]::WriteAllText((Join-Path $d 'CertSvc-Configuration.reg'), $t, [System.Text.Encoding]::Unicode)
        [void](& $script:RunText $d); $n = Join-Path $d 'CertSvc-Target.reg'
        (& $script:Value $n 'ConfigurationDirectory') | Should -Be '"ConfigurationDirectory"="\\\\CA03\\CertConfig"'
        (& $script:Value $n 'CACertFileName') | Should -Be '"CACertFileName"="\\\\ca03.corp.example.test\\CertEnroll\\ca03.corp.example.test_CORP-CA01-CA.crt"'
    }
    It 'it stops before the import when the file has no server name of a CA' {
        $d = Join-Path $TestDrive 'none'; [void](New-Item -ItemType Directory -Path $d)
        $t = @([System.IO.File]::ReadAllLines($script:RealReg) | Where-Object { $_ -notmatch '^"CAServerName"' }); [System.IO.File]::WriteAllLines((Join-Path $d 'CertSvc-Configuration.reg'), [string[]]$t, [System.Text.Encoding]::Unicode)
        { & $script:RunText $d } | Should -Throw '*nothing imported*'
        Test-Path -LiteralPath (Join-Path $d 'CertSvc-Target.reg') | Should -BeFalse
    }
    It 'no step of the runbook replaces a name over a whole file' {
        foreach ($s in @($script:Data.Steps)) { [string]$s.Command | Should -Not -Match '\(Get-Content [^)]*\)\s*-replace' -Because $s.Id }
    }
}

Describe 'A step is a command that runs as copied, or a step done by hand' {
    It 'every command of the data is PowerShell and nothing else: no sentence, no "then", no "the same for"' {
        $known = '^([A-Z][A-Za-z]+-[A-Z]\w+|certutil|reg|icacls|setspn|auditpol|dsacls|ipconfig|iisreset|net|\.\\Invoke-MspkiHealthCheck\.ps1)$'
        foreach ($s in @($script:Data.Steps)) {
            foreach ($key in 'Command', 'CommandManagedAccount') {
                $c = [string]$s[$key]; if (-not $c) { continue }
                # A value that the plan or the reader fills in stands for a word; snippets are checked in the plans below.
                $t = [regex]::Replace([regex]::Replace($c, '\{(MakeFolders|CoexDirectoryGrant|CoexDirectoryAdd|CoexDirectoryRemove|RoleRemoval)\}', ''), '<[A-Z][^<>]*>|\{[A-Za-z]+\}', 'VALUE').Trim()
                if (-not $t) { continue }
                $err = $null; $ast = [System.Management.Automation.Language.Parser]::ParseInput($t.TrimStart(' ', ';'), [ref]$null, [ref]$err)
                @($err).Count | Should -Be 0 -Because "$($s.Id): $c"
                foreach ($n in @($ast.FindAll({ param($x) $x -is [System.Management.Automation.Language.CommandAst] }, $true) | ForEach-Object { $_.GetCommandName() })) { $n | Should -MatchExactly $known -Because "$($s.Id): $c" }
                $c | Should -Not -Match '(?i)\bthe same for\b|; then |^On |^In |^Do |UNRESOLVED' -Because $s.Id
            }
            if ([string]$s.Command -and [string]$s.ByHand) { throw "$($s.Id) is both a command and a step done by hand" }
        }
    }
    It 'the steps that were sentences say how they are done by hand, in the plan, the exports and the copied text' {
        foreach ($id in 'P-22', 'S-05', 'X-22', 'X-31', 'X-32', 'X-34', 'R-07', 'R-08', 'D-07') { $s = @($script:Data.Steps | Where-Object { $_.Id -eq $id })[0]; [string]$s.Command | Should -BeNullOrEmpty -Because $id; [string]$s.ByHand | Should -Match '\.$' -Because $id }
        $run = & $script:NewRun { param($r) $r.Inventory.CaSettings[0].PolicyModule = 'ExampleVendor.Policy' }
        $plan = & $script:Plan $run 'ca01.corp.example.test' 'ca03.corp.example.test'
        $s = & $script:StepIn $plan 'S-05'; $s | Should -Not -BeNullOrEmpty; $s.Command | Should -BeNullOrEmpty; $s.ByHand | Should -Match 'installer'
        $dir = Join-Path $TestDrive 'exp'; [void](New-Item -ItemType Directory -Path $dir)
        [void](InModuleScope MspkiHealthCheck -Parameters @{ P = $plan; D = $dir } { param($P, $D) Mock Assert-MspkiOutputPath { param($Path) $Path }; Write-MspkiMigrationExport -Folder $D -Plan $P })
        [System.IO.File]::ReadAllText((Join-Path $dir 'migration-plan.md')) | Should -Match 'By hand \(this step has no command\): Run the vendor'
        [System.IO.File]::ReadAllText((Join-Path $dir 'migration-plan.html')) | Should -Match 'By hand \(this step has no command\): Run the vendor'
    }
    It 'a group managed service account of NDES gets a step of its own, done by hand' {
        $x = @($script:Data.Steps | Where-Object { $_.Id -eq 'X-38' })[0]; $x.Only | Should -Be 'ManagedAccount'; [string]$x.Command | Should -BeNullOrEmpty
    }
    It 'every step that a text names exists' {
        $ids = @($script:Data.Steps | ForEach-Object { $_.Id }); $ids.Count | Should -Be @($ids | Select-Object -Unique).Count
        foreach ($s in @($script:Data.Steps)) { foreach ($k in 'What', 'Why', 'Command', 'ByHand', 'Expected', 'Check', 'Rollback') { foreach ($m in [regex]::Matches([string]$s[$k], '\b[PSCXVRD]-\d\d\b')) { $m.Value | Should -BeIn $ids -Because "$($s.Id) $k" } } }
    }
}

Describe 'What Microsoft''s guide has and the plan had not' {
    It 'the target''s own settings are saved right before the import' {
        $p = & $script:Plan (& $script:NewRun) 'ca01.corp.example.test' 'ca03.corp.example.test'
        $a = & $script:StepIn $p 'X-36'; $b = & $script:StepIn $p 'X-09'
        $a.Command | Should -Match '^reg export .*DefaultRegCfgBackup\.reg"$'; $a.Number | Should -Be ($b.Number - 1)
    }
    It 'the plan says that it does not cover a CA in a failover cluster' {
        $p = & $script:Plan (& $script:NewRun)
        ($p.NotCovered -join ' ') | Should -Match 'failover cluster'
        [System.IO.File]::ReadAllText((Join-Path $script:RepoRoot 'src\Gui\GuiMigration.ps1')) | Should -Match "'NotCovered' \| Where-Object \{ \[string\]\`$_ -match 'failover cluster'" -Because 'the page shows it beside its other limits'
    }
}

Describe 'A new server that is named by its short name' {
    It 'gets the domain of the old server, so that no command and no alias points at a name of one label (<Given>)' -ForEach @(@{ Given = 'CA03' }, @{ Given = 'CA03.' }, @{ Given = ' CA03 ' }) {
        $p = & $script:Plan $script:Named 'ca01.corp.example.test' $Given
        $p.Target.Host | Should -Be 'CA03.corp.example.test'; $p.Target.State | Should -Match 'the domain of the old server was added'
        (& $script:StepIn $p 'X-10').Command | Should -Match 'HostNameAlias = "CA03\.corp\.example\.test\."'
        (& $script:StepIn $p 'X-09').Command | Should -Match '"CA03\.corp\.example\.test"'
    }
    It 'a full name stays as it was given, and so does "no name"' {
        $script:NamedPlan.Target.Host | Should -Be 'ca03.corp.example.test'; $script:NamedPlan.Target.State | Should -Be 'Planned: not verified by this tool'
        (& $script:Plan $script:Named 'ca01.corp.example.test' '').Target.Host | Should -Be '<NEW SERVER>'
    }
}

Describe 'What the second real move showed' {
    It 'a finding is a leftover of the old server only when it names that server, not when it names the CA whose name holds the server''s name' {
        $after = ($script:Named | ConvertTo-Json -Depth 14) | ConvertFrom-Json
        $after.RunInfo.StartedUtc = '2027-02-01T12:00:00Z'; $ca = @($after.Inventory.EnterpriseCAs | Where-Object Name -eq 'CORP-CA01-CA')[0]
        $ca.DnsHostName = 'ca03.corp.example.test'; $ca.Config = 'ca03.corp.example.test\CORP-CA01-CA'
        $after.Findings = @(
            [pscustomobject]@{ Id = 'F0001'; Status = 'Skipped'; StatusCode = 'UNSUPPORTED'; Target = 'CORP-CA01-CA'; Message = 'The certificates issued by CORP-CA01-CA were not read.' }
            [pscustomobject]@{ Id = 'F0002'; Status = 'Warning'; StatusCode = 'CONFIG_RISK'; Target = 'Example-Root-CA'; Message = 'The CAs under it (CORP-CA01-CA) do not start again.' }
            [pscustomobject]@{ Id = 'F0003'; Status = 'Warning'; StatusCode = 'STALE'; Target = 'CORP-CA01-CA'; Message = 'The CDP container CA01 of CORP-CA01-CA is still there.' })
        $c = InModuleScope MspkiHealthCheck -Parameters @{ B = $script:Named; A = $after } { param($B, $A) Compare-MspkiMigrationRun -Before $B -After $A -CAName 'CORP-CA01-CA' }
        $left = @($c.Items | Where-Object Result -eq 'Leftover'); $left.Count | Should -Be 1; $left[0].Detail | Should -Match 'F0003'
    }
    It 'the key of the CA stays on the old server when only the role is removed: two steps say so, and how to delete it' {
        (& $script:StepIn $script:NamedPlan 'X-05').Why | Should -Match 'key stays in the key store of this server, also after the role is removed'
        $d = @($script:Data.Steps | Where-Object Id -eq 'D-02')[0].Why; $d | Should -Match 'its copy of the key is still there, also when the CA role was removed'; $d | Should -Match '-delkey "\{CAName\}"'
    }
    It 'the members of Cert Publishers are read with the command that can find a domain local group' {
        (& $script:StepIn $script:NamedPlan 'X-12').Command | Should -Be 'net localgroup "Cert Publishers" /domain'
    }
    It 'the step that makes a share says what Windows adds with the first one' { @($script:Data.Steps | Where-Object Id -eq 'X-27')[0].Why | Should -Match 'adds the File Server role service and opens file sharing in the firewall' }
    It 'the second list of step X-09 says what it leaves out' { (& $script:StepIn $script:NamedPlan 'X-09').Why | Should -Match 'the lines with the CA''s own name are left out' }
}
