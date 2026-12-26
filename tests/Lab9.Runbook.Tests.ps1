# LAB-9: what a real move of a CA, made by following the plan's own runbook word for word, found wrong in it (docs\LAB-9.md). Read from real plans.
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    . (Join-Path $PSScriptRoot 'MigrationFixture.ps1')
    # The product's own data shapes: an alias with an address record of its own, a CA that also writes to a web folder on its own disk.
    $script:OwnRecord = { param($r)
        foreach ($e in $r.Graph.Entities) { if ($e.Id -eq 'host:pki.corp.example.test') { $e.Properties = [pscustomobject]@{ Addresses = @('192.0.2.11'); DnsLookup = 'Found' } } }
        $r.Inventory.CaSettings[0].Migration.CrlPublicationUrls = @('65:C:\Windows\system32\CertSrv\CertEnroll\%3%8%9.crl', '65:D:\pki\web\%3%8%9.crl')
    }
    $svc = [pscustomobject]@{ Id = 'service:ces:ca01'; Type = 'Service'; Name = 'CES'; Properties = [pscustomobject]@{ Kind = 'CES'; Url = 'https://ca01.corp.example.test/Example%20Issuing%20CA_CES_Kerberos/service.svc'; HostName = 'ca01.corp.example.test' } }
    $script:Plans = [ordered]@{
        'plain'        = & $script:Plan (& $script:NewRun) 'ca01.corp.example.test' 'ca03.corp.example.test'
        'own record'   = & $script:Plan (& $script:NewRun $script:OwnRecord) 'ca01.corp.example.test' 'ca03.corp.example.test'
        'offline root' = & $script:Plan (& $script:NewRun) 'Example Root CA'
        'other roles'  = & $script:Plan (& $script:NewRun { param($r) $r.Graph.Entities = @($r.Graph.Entities) + @($svc) }.GetNewClosure()) 'ca01.corp.example.test' 'ca03.corp.example.test'
    }
    $script:StepOf = { param([string]$Kind, [string]$Id) @($script:Plans[$Kind].Plans[0].Runbook.Steps | Where-Object Id -eq $Id)[0] }
    $script:No = { param([string]$Kind, [string]$Id) $s = & $script:StepOf $Kind $Id; if ($null -eq $s) { 0 } else { [int]$s.Number } }
    $script:Wait = [regex]::Escape('do { Start-Sleep 2 ; $n++ ; certutil -ping | Out-Null } until ($LASTEXITCODE -eq 0 -or $n -ge 30)')
}

Describe 'A CA that was just started is asked only when it answers' {
    It 'every command that starts Certificate Services and then talks to the CA waits for its answer in between' {
        foreach ($k in $script:Plans.Keys) {
            foreach ($s in @($script:Plans[$k].Plans[0].Runbook.Steps | Where-Object { $_.Command -match '(Re)?[Ss]tart-Service CertSvc' })) {
                if ($s.Command -match '(?:Restart|Start)-Service CertSvc(?<rest>.*)$' -and $Matches['rest'] -match 'certutil') { $s.Command | Should -Match ('Start-Service CertSvc ; \$n = 0 ; ' + $script:Wait + '|Restart-Service CertSvc ; \$n = 0 ; ' + $script:Wait) -Because "$k $($s.Id)" }
            }
        }
        foreach ($id in 'X-01', 'X-09', 'X-11', 'R-01') { (& $script:StepOf 'plain' $id).Command | Should -Match $script:Wait -Because $id }
        (& $script:StepOf 'plain' 'R-02').Why | Should -Match 'R-01'
    }
}

Describe 'The last CRL of the old server stays the last one' {
    It 'it is published without a delta CRL, and the usual periods are set back only after the CA has stopped, before the export' {
        foreach ($k in 'plain', 'offline root') {
            $x = & $script:StepOf $k 'X-01'
            $x.Command | Should -Match 'CRLPeriodUnits <LONGER PERIOD UNITS> ; certutil -setreg CA\\CRLDeltaPeriodUnits 0 ; Restart-Service CertSvc' -Because $k
            @([regex]::Matches($x.Command, 'CRLPeriodUnits')).Count | Should -Be 1 -Because "$k : the usual period is not set back while the CA runs"
            $s = & $script:StepOf $k 'X-04'
            $s.Command | Should -Match '^Stop-Service CertSvc ; Set-Service CertSvc -StartupType Disabled ; certutil -setreg CA\\CRLPeriodUnits (\d+|<[^>]+>) ; certutil -setreg CA\\CRLDeltaPeriodUnits (\d+|<[^>]+>)' -Because $k
            (& $script:No $k 'X-02') | Should -BeLessThan (& $script:No $k 'X-04') -Because "$k : the backup needs the CA running"
            (& $script:No $k 'X-04') | Should -BeLessThan (& $script:No $k 'X-03') -Because $k
        }
    }
    It 'the usual periods this run read are filled in, and asked for when it did not read them' {
        (& $script:StepOf 'plain' 'X-04').Command | Should -Match 'CRLPeriodUnits 1 ; certutil -setreg CA\\CRLDeltaPeriodUnits 1$'
        (& $script:StepOf 'offline root' 'X-04').Command | Should -Match 'CRLPeriodUnits <USUAL PERIOD UNITS> ; certutil -setreg CA\\CRLDeltaPeriodUnits <USUAL DELTA PERIOD UNITS>$'
    }
}

Describe 'What the target needs before the CA writes to it' {
    It 'the folders on its own disks that the CA writes to are made before the CA starts' {
        (& $script:StepOf 'own record' 'X-09').Command | Should -Match ([regex]::Escape('New-Item -ItemType Directory -Force "D:\pki\web"'))
        (& $script:StepOf 'plain' 'X-09').Command | Should -Not -Match 'New-Item'
    }
    It 'a web address that leads to the old server gets its web folder on the target, before the name moves, also when the alias has a record of its own' {
        foreach ($k in 'plain', 'own record') {
            $w = & $script:StepOf $k 'X-27'; $w | Should -Not -BeNullOrEmpty -Because $k
            $w.What | Should -Match '/pki/' -Because $k
            (& $script:No $k 'X-27') | Should -BeLessThan (& $script:No $k 'X-10') -Because $k
            (& $script:No $k 'X-27') | Should -BeLessThan (& $script:No $k 'X-13') -Because $k
            ($w.What + $w.Why) | Should -Match '\.crt' -Because "$k : certutil -crl does not publish the CA certificate"
        }
        (& $script:StepOf 'plain' 'X-13').What | Should -Not -Match 'CA certificate'
    }
    It 'the target may write to the old directory location before the CA publishes there' {
        (& $script:No 'plain' 'X-15') | Should -BeLessThan (& $script:No 'plain' 'X-11')
        (& $script:StepOf 'plain' 'X-15').Command | Should -Match '^dsacls .*CN=CA01,CN=CDP,CN=Public Key Services.* /I:T /G ''[^'']+\\CA03\$:GA''$'
    }
    It 'the audit policy of the old server is written down and set on the target: it is in no backup' {
        (& $script:StepOf 'plain' 'P-02').Command | Should -Match 'auditpol /get /subcategory:"\{0CCE9221-69AE-11D9-BED3-505054503030\}"'
        (& $script:StepOf 'plain' 'X-19').Command | Should -Match 'auditpol /set /subcategory:"\{0CCE9221-69AE-11D9-BED3-505054503030\}"'
        (& $script:No 'plain' 'X-19') | Should -BeGreaterThan (& $script:No 'plain' 'X-08')
    }
    It 'the step that puts CAPolicy.inf in place does not look for the backup folder, which comes later' {
        (& $script:StepOf 'plain' 'S-06').Command | Should -Not -Match 'BACKUP FOLDER'
    }
    It 'the registry file is edited by a command, and the step says what cannot be seen in it' {
        $x = & $script:StepOf 'plain' 'X-09'
        $x.Command | Should -Match 'CAServerName.*"ca03\.corp\.example\.test"'
        $x.Why | Should -Match 'hex'
    }
}

Describe 'A command is a command' {
    It 'no command of a plan has prose in brackets or a sentence where PowerShell expects a command' {
        foreach ($k in $script:Plans.Keys) {
            foreach ($s in @($script:Plans[$k].Plans[0].Runbook.Steps | Where-Object { $_.Id -in 'S-07', 'X-01', 'X-02', 'X-03', 'X-04', 'X-05', 'X-06', 'X-08', 'X-09', 'X-10', 'X-11', 'X-12', 'X-13', 'X-15', 'X-18', 'X-19', 'X-27', 'X-28', 'V-01', 'V-02', 'V-20', 'R-01', 'R-02', 'R-03', 'R-06', 'D-03', 'D-04' -and $_.Command })) {
                # A value the reader fills in stands for a word; everything else must be PowerShell.
                $text = [regex]::Replace($s.Command, '<[^<>]+>', 'VALUE'); $err = $null; $tok = $null
                $ast = [System.Management.Automation.Language.Parser]::ParseInput($text, [ref]$tok, [ref]$err)
                @($err).Count | Should -Be 0 -Because "$k $($s.Id): $text"
                $names = @($ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.CommandAst] }, $true) | ForEach-Object { $_.GetCommandName() } | Where-Object { $_ })
                foreach ($c in $names) { $c | Should -Match '^([A-Z][a-z]+-[A-Z]\w+|certutil|reg|icacls|setspn|auditpol|dsacls|ipconfig|net|\.\\Invoke-MspkiHealthCheck\.ps1)$' -Because "$k $($s.Id)" }
            }
        }
    }
    It 'an alias with an address record of its own is changed as one, not only as a CNAME' {
        foreach ($id in 'X-10', 'R-03') { $c = (& $script:StepOf 'own record' $id); ($c.What + $c.Why + $c.Command) | Should -Match 'A record|IPv4Address' -Because $id }
        (& $script:StepOf 'plain' 'S-07').Check | Should -Not -Match '-Type CNAME'
    }
    It 'the test certificate goes to the store that fits its template' { (& $script:StepOf 'plain' 'V-01').Why | Should -Match 'Cert:\\LocalMachine\\My' }
}

Describe 'The way back is complete' {
    It 'the target''s Certificate Services is disabled, and certificates it issued in between are listed and taken into the old CA' {
        $r = & $script:StepOf 'plain' 'R-02'
        $r.Command | Should -Match 'Set-Service CertSvc -StartupType Disabled'
        ($r.What + $r.Why + $r.Command + $r.Check) | Should -Match 'certutil -importcert'
        $r.Unresolved | Should -BeFalse
    }
    It 'the directory entry is put back by a command that also gives the old server its rights back' {
        $r = & $script:StepOf 'plain' 'R-06'
        $r.Command | Should -Match 'Set-ADObject .*dNSHostName = "ca01\.corp\.example\.test"'; $r.Command | Should -Match 'dsacls \$dn /G ''[^'']+\\CA01\$:GA''$'
    }
    It 'going forward again after a rollback is described' { (& $script:StepOf 'plain' 'R-06').Why | Should -Match '(?i)again' }
    It 'the last steps say what the way back is, or that there is none' {
        (& $script:StepOf 'plain' 'D-01').RollbackPoint | Should -Match 'R-02'
        (& $script:StepOf 'plain' 'D-02').RollbackPoint | Should -Match '0x80094800'
        (& $script:StepOf 'plain' 'D-02').RollbackPoint | Should -Match 'Enrollment Services'
    }
    It 'one right that is needed on two servers names both' { (& $script:StepOf 'plain' 'R-02').Account | Should -Be 'Local Administrators on the target server + Local Administrators on the source server' }
}

Describe 'A server that stays in use for other work' {
    It 'is not switched off, wiped or taken out of the directory without that choice being named' {
        foreach ($id in 'X-05', 'D-02', 'D-03') { $s = & $script:StepOf 'other roles' $id; ($s.What + $s.Why) | Should -Match '(?i)stays in use' -Because $id }
        foreach ($id in 'X-05', 'D-02', 'D-03') { $s = & $script:StepOf 'plain' $id; ($s.What + $s.Why) | Should -Not -Match '(?i)stays in use' -Because $id }
    }
}

Describe 'What the plan says about this server' {
    It 'a server whose Windows calls itself 2025 is not newer than a planned 2025, whatever its build number' {
        $run = & $script:NewRun { param($r) $r.Inventory.CaSettings[0].Platform = [pscustomobject]@{ OsRead = $true; OsBuild = '29667'; OsUbr = '1000'; OsProductName = 'Windows Server 2025 Datacenter'; CspRead = $true; CspProvider = 'Microsoft Software Key Storage Provider' } }
        (& $script:Rule (& $script:Plan $run 'ca01.corp.example.test' 'ca03.corp.example.test' 'Windows Server 2025') 'MR-16').Result | Should -Be 'Info'
        (& $script:Rule (& $script:Plan $run 'ca01.corp.example.test' 'ca03.corp.example.test' 'Windows Server 2022') 'MR-16').Result | Should -Be 'Prerequisite'
    }
    It 'an older planned Windows is not called a post-quantum key' {
        $p = & $script:Plan (& $script:NewRun) 'ca01.corp.example.test' 'ca03.corp.example.test' 'Windows Server 2019'
        $t = $p | ConvertTo-Json -Depth 12
        $t | Should -Not -Match 'Post-quantum key'
        $t | Should -Match 'older than the Windows of this server'
    }
    It 'a small database has a size that is not 0 GB' {
        $run = & $script:NewRun { param($r) $r.Inventory.CaSettings[0].Migration.Database = [pscustomobject]@{ DatabaseDirectory = 'C:\Windows\system32\CertLog'; LogDirectory = 'C:\Windows\system32\CertLog'; DatabaseBytes = [int64]1MB; LogBytes = [int64]4MB } }
        (& $script:Rule (& $script:Plan $run) 'MR-13').Message | Should -Match '5 MB in all'
    }
    It 'the list of old addresses reads as sentences: no double full stop, spaces instead of %20' {
        $s = & $script:StepOf 'plain' 'S-08'
        $s.What | Should -Not -Match '\.\.|%20'
    }
    It 'step titles carry no rule numbers' { foreach ($k in $script:Plans.Keys) { foreach ($s in $script:Plans[$k].Plans[0].Runbook.Steps) { $s.What | Should -Not -Match 'MR-\d\d' -Because "$k $($s.Id)" } } }
}
