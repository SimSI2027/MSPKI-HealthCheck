# FIX-4 of 2026-12-14, F3B-8 (owner decision D104; before it, FIX-3B finding C3B-17 and D90: a warning sentence): RP-16 checks that the server
# has the CertSrv application and refuses with exit code 1 and a plain reason when it has not. IIS answers "None" with exit code 0 for a folder
# that does not exist, and a list by name falls back to the site's root, so only the full list of IIS folders tells (NIGHT-4).
# The script's own precheck runs here in a child process, against an appcmd.cmd that prints what the real appcmd.exe printed in the lab (names
# replaced). Nothing after the precheck runs.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:E = @(& (Get-Module MspkiHealthCheck) { Get-MspkiFixScriptCatalog -Reload } | Where-Object { [string]$_.Id -eq 'RP-16' })[0]
    $script:With = @('Default Web Site/', 'Default Web Site/CertEnroll', 'Default Web Site/CertSrv/', 'Default Web Site/ocsp/', 'Default Web Site/CertSrv/mscep_admin/', 'Default Web Site/CertSrv/mscep/')
    $script:Without = @('Default Web Site/', 'Default Web Site/certs', 'Default Web Site/pki', 'Default Web Site/secure/')
    # Runs the script text up to its backup step with the recorded answers: { Exit; Text }. Exit code 99 = the precheck let it pass.
    $script:Precheck = {
        param([string[]]$Folders, [string]$SslFlags = 'None', [string]$Site = 'Default Web Site')
        $dir = Join-Path $TestDrive ([guid]::NewGuid().ToString('N')); [void][System.IO.Directory]::CreateDirectory($dir)
        $ascii = [System.Text.Encoding]::ASCII
        [System.IO.File]::WriteAllText((Join-Path $dir 'vdirs.txt'), (($Folders -join "`r`n") + "`r`n"), $ascii)
        [System.IO.File]::WriteAllText((Join-Path $dir 'auth.txt'), "<?xml version=`"1.0`" encoding=`"UTF-8`"?><appcmd><CONFIG><system.webServer-security-authentication-windowsAuthentication enabled=`"true`"><extendedProtection tokenChecking=`"None`" /></system.webServer-security-authentication-windowsAuthentication></CONFIG></appcmd>`r`n", $ascii)
        $cmd = "@echo off`r`nif /i `"%2`"==`"vdir`" type `"%~dp0vdirs.txt`" & exit /b 0`r`nif /i `"%2`"==`"site`" echo http/*:80:,https/*:443:& exit /b 0`r`nif /i `"%~4`"==`"/section:access`" echo $SslFlags& exit /b 0`r`ntype `"%~dp0auth.txt`"`r`nexit /b 0`r`n"
        [System.IO.File]::WriteAllText((Join-Path $dir 'appcmd.cmd'), $cmd, $ascii)
        $s = ([string]$script:E.Script).Replace("`r`n", "`n")
        $s = $s.Replace("`$ac = Join-Path `$env:windir 'System32\inetsrv\appcmd.exe'", ("`$ac = '{0}'" -f (Join-Path $dir 'appcmd.cmd')))
        $cut = $s.IndexOf("`n# 2. Backup"); if ($cut -lt 0 -or $s -notmatch 'appcmd\.cmd') { throw 'the script no longer has the shape this test needs' }
        # HTTP and HTTPS are not asked: the answers are the ones of a server with the fault.
        $s = $s.Substring(0, $cut) -replace '(?m)^function Get-Answer\(', 'function Get-AnswerOfTheServer('
        $s = $s -replace '(?m)^function Get-Ssl ', "function Get-Answer([string]`$Url) { @{ Code = 401; Auth = 'NTLM' } }`nfunction Get-Ssl "
        $s = $s -replace '(?m)^function Test-Elevated .*$', 'function Test-Elevated { $true }'   # (tests/Lab7.FixScripts.Tests.ps1 has the window that is not elevated)
        Assert-TestStandIn -Text $s -Folder $dir
        $file = Join-Path $dir 'precheck.ps1'
        [System.IO.File]::WriteAllText($file, ($s + "`nexit 99`n"), (New-Object System.Text.UTF8Encoding($true)))
        $text = (& powershell.exe -NoProfile -File $file -SiteName $Site -BackupPath (Join-Path $dir 'backup')) -join "`n"
        [pscustomobject]@{ Exit = $LASTEXITCODE; Text = $text; Backup = (Test-Path -LiteralPath (Join-Path $dir 'backup')) }
    }
}

Describe 'F3B-8: RP-16 checks that /CertSrv exists' {
    It 'refuses a server without /CertSrv: exit code 1, one plain reason, nothing written' {
        $r = & $script:Precheck $script:Without
        $r.Exit | Should -Be 1
        $r.Text | Should -BeExactly 'Result: not fixed - the web site Default Web Site on this server has no /CertSrv folder: Web Enrollment is not installed here. Run the script on the server that the health check named. Nothing was changed.'
        $r.Backup | Should -BeFalse
    }
    It 'refuses it also when the settings look right already (no "nothing to do" on the wrong server)' {
        $r = & $script:Precheck $script:Without 'Ssl, Ssl128'
        $r.Exit | Should -Be 1
        $r.Text | Should -Match 'has no /CertSrv folder'
    }
    It 'refuses a web site that has no /CertSrv while another site of the server has it' {
        $r = & $script:Precheck @('Default Web Site/', 'Second Site/', 'Second Site/CertSrv/')
        $r.Exit | Should -Be 1
    }
    It 'does not take a folder below /CertSrv, or one whose name only starts alike, for Web Enrollment' {
        (& $script:Precheck @('Default Web Site/', 'Default Web Site/CertSrvOld/', 'Default Web Site/CertSrv2')).Exit | Should -Be 1
    }
    It 'goes on where /CertSrv exists, as an application or as a virtual directory, whatever the case of its name' {
        $r = & $script:Precheck $script:With
        $r.Exit | Should -Be 99 -Because $r.Text
        $r.Text | Should -Match '^Before: Default Web Site/CertSrv: sslFlags None; Extended Protection None;'
        (& $script:Precheck @('Default Web Site/', 'Default Web Site/certsrv')).Exit | Should -Be 99
    }
}

Describe 'F3B-8: the warning sentence of the time without the check is gone' {
    It 'stays Offerable' { [string]$script:E.State | Should -BeExactly 'Offerable' }
    It 'says nowhere that it does not check, and where to run it is still named' {
        foreach ($k in 'Script', 'WhereToRun', 'Safety') { [string]$script:E[$k] | Should -Not -Match 'does not yet check|not yet whether' -Because $k }
        [string]$script:E.Script | Should -Not -Match 'Write-Warning'
        [string]$script:E.WhereToRun | Should -Match 'Web Enrollment host named in the finding'
        [string]$script:E.Safety | Should -Match 'refuses .*no /CertSrv'
    }
}