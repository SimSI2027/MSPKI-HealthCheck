# FIX-4 of 2026-12-14, F3B-9 (owner decision D104): RP-34's endings. Its live cycle ran the plain repair; these runs show the endings that cycle
# could not reach: -RemoveHttpBinding (the lab site has no HTTP binding and none may be added) and "stopped partway" (exit code 2). The whole
# script text runs in a child process, with stand-ins for the IIS and firewall commands; nothing of this computer is read or changed.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    $script:S = ([string]@((Import-PowerShellDataFile -LiteralPath (Join-Path $script:RepoRoot 'src\Knowledge\FixScripts.Enrollment.psd1')).Entries | Where-Object { $_.Id -eq 'RP-34' })[0].Script).Replace("`r`n", "`n")
    # Runs the script on a pretended server: { Exit; Text; Undo; Ssl; Epa; Pe }.
    $script:RunIt = {
        param([string]$Ssl = 'None', [string]$Epa = 'None', [string]$Pe = 'Never', [switch]$Http, [switch]$Remove, [switch]$OtherContent, [string]$Break = '')
        $d = Join-Path $TestDrive ([guid]::NewGuid().ToString('N')); $ascii = [System.Text.Encoding]::ASCII
        foreach ($n in 'app', 'root', 'backup', 'System32\inetsrv\config') { [void][System.IO.Directory]::CreateDirectory((Join-Path $d $n)) }
        [System.IO.File]::WriteAllText((Join-Path $d 'System32\inetsrv\config\applicationHost.config'), '<configuration />', $ascii)
        [System.IO.File]::WriteAllText((Join-Path $d 'app\web.config'), ('<configuration><system.serviceModel><bindings><wsHttpBinding><binding name="TransportWithHeaderClientAuth"><security mode="Transport"><transport clientCredentialType="Windows"><extendedProtectionPolicy policyEnforcement="{0}" /></transport></security></binding></wsHttpBinding></bindings></system.serviceModel></configuration>' -f $Pe), $ascii)
        [System.IO.File]::WriteAllText((Join-Path $d 'ssl.txt'), $Ssl, $ascii); [System.IO.File]::WriteAllText((Join-Path $d 'epa.txt'), $Epa, $ascii)
        if ($OtherContent) { [System.IO.File]::WriteAllText((Join-Path $d 'root\other.crl'), 'x', $ascii) }
        $stand = @"
`$dir = '$d'; `$env:windir = `$dir; `$break = '$Break'
`$script:httpOn = `$$([bool]$Http); `$script:fwOn = `$true
function Import-Module { }
function Get-Website { param(`$Name) [pscustomobject]@{ Name = `$Name } }
function Get-WebApplication { param(`$Site) [pscustomobject]@{ path = '/Example-Sub-CA2_CES_Kerberos'; PhysicalPath = (Join-Path `$dir 'app') } }
function Get-WebVirtualDirectory { param(`$Site) }
function Get-Item { param(`$Path) [pscustomobject]@{ physicalPath = (Join-Path `$dir 'root') } }
function Get-WebBinding { param(`$Name, `$Protocol) if (`$script:httpOn) { [pscustomobject]@{ bindingInformation = '*:80:' } } }
function Remove-WebBinding { throw 'not used: it reads [ ] and * as patterns.' }
function Get-NetFirewallRule { param(`$Name, `$ErrorAction) [pscustomobject]@{ Name = `$Name; Enabled = [string]`$script:fwOn } }
function Disable-NetFirewallRule { param([Parameter(ValueFromPipeline = `$true)]`$InputObject) process { `$script:fwOn = `$false } }
function Get-WebConfigurationProperty { param(`$PSPath, `$Location, `$Filter, `$Name) [System.IO.File]::ReadAllText((Join-Path `$dir 'epa.txt')) }
function Start-Sleep { param(`$Seconds) }
function Invoke-StandIn {
    `$all = `$args -join ' '
    `$global:LASTEXITCODE = 0
    if (`$all -match '^list ') { return [System.IO.File]::ReadAllText((Join-Path `$dir 'ssl.txt')) }
    if (`$break -eq 'appcmd') { `$global:LASTEXITCODE = 5; return }
    if (`$all -match '/-bindings\.') { if (`$break -eq 'binding') { `$global:LASTEXITCODE = 5 } else { `$script:httpOn = `$false }; return }
    if (`$all -match 'sslFlags' -and `$break -ne 'silent') { [System.IO.File]::WriteAllText((Join-Path `$dir 'ssl.txt'), 'Ssl, Ssl128') }
    if (`$all -match 'tokenChecking') { [System.IO.File]::WriteAllText((Join-Path `$dir 'epa.txt'), 'Require') }
}
function Get-Answer([string]`$Url) {
    if (`$Url -like 'https:*') { return @{ Code = 401; Auth = 'Negotiate' } }
    if (-not `$script:httpOn) { return @{ Code = -1; Auth = '' } }
    if ([System.IO.File]::ReadAllText((Join-Path `$dir 'ssl.txt')) -match 'Ssl') { return @{ Code = 403; Auth = '' } }
    return @{ Code = 401; Auth = 'Negotiate, NTLM' }
}

"@.Replace("`r`n", "`n")
        $t = $script:S.Replace("`$ErrorActionPreference = 'Stop'`n", ("`$ErrorActionPreference = 'Stop'`n" + $stand))
        $t = $t.Replace("`$appcmd = Join-Path `$env:windir 'System32\inetsrv\appcmd.exe'`nif (-not (Test-Path `$appcmd))", "`$appcmd = 'Invoke-StandIn'`nif (`$false)")
        $t = $t -replace '(?m)^function Get-Answer\(\[string\]\$Url\) \{\r?\n    \$r = ', "function Get-AnswerOfTheServer([string]`$Url) {`n    `$r = "
        if ($t -notmatch "appcmd = 'Invoke-StandIn'" -or $t -notmatch 'Get-AnswerOfTheServer') { throw 'the script no longer has the shape this test needs' }
        $file = Join-Path $d 'run.ps1'; [System.IO.File]::WriteAllText($file, $t, (New-Object System.Text.UTF8Encoding($true)))
        # (The script asks for an elevated window: tests/Lab7.FixScripts.Tests.ps1. This run stands for one.)
        $t = $t -replace '(?m)^function Test-Elevated .*$', 'function Test-Elevated { $true }'; [System.IO.File]::WriteAllText($file, $t, (New-Object System.Text.UTF8Encoding($true)))
        Assert-TestStandIn -Text $t -Folder $d
        $more = @(); if ($Remove) { $more = @('-RemoveHttpBinding') }
        $out = @(& powershell.exe -NoProfile -File $file -HostName 'enroll.corp.example.test' -BackupPath (Join-Path $d 'backup') @more)
        [pscustomobject]@{ Exit = $LASTEXITCODE; Text = ($out -join "`n"); Result = @($out | Where-Object { $_ -like 'Result: *' }); Undo = [string]@($out | Where-Object { $_ -like 'Undo: *' })[0]
            Ssl = [System.IO.File]::ReadAllText((Join-Path $d 'ssl.txt')); Epa = [System.IO.File]::ReadAllText((Join-Path $d 'epa.txt')); Pe = [System.IO.File]::ReadAllText((Join-Path $d 'app\web.config')) }
    }
}

Describe 'F3B-9: every ending of RP-34 is one plain sentence and the right exit code' {
    It 'fixes an application with the fault: 0, one result line, then the undo line with the three old values' {
        $r = & $script:RunIt -Http
        $r.Exit | Should -Be 0 -Because $r.Text
        $r.Result.Count | Should -Be 1
        $r.Result[0] | Should -Match '^Result: fixed - .*HTTP bindings were kept\.$'
        $r.Undo | Should -Match 'sslFlags:"None".*tokenChecking:"None".*Copy-Item -LiteralPath'
        $r.Ssl | Should -Be 'Ssl, Ssl128'; $r.Epa | Should -Be 'Require'; $r.Pe | Should -Match 'policyEnforcement="Always"'
    }
    It 'says nothing to do (0) when all is right, and prints no undo line' {
        $r = & $script:RunIt 'Ssl, Ssl128' 'Require' 'Always' -Http
        $r.Exit | Should -Be 0; $r.Result[0] | Should -Match '^Result: nothing to do'; $r.Undo | Should -BeNullOrEmpty
    }
    It '-RemoveHttpBinding: 0, and the undo line adds the binding back and turns the firewall rule on again' {
        $r = & $script:RunIt -Http -Remove
        $r.Exit | Should -Be 0 -Because $r.Text
        $r.Result[0] | Should -Match 'the site has no HTTP binding\.$'
        $r.Undo | Should -Match "set site '/site\.name:Default Web Site' '/\+bindings\.\[protocol=''http'',bindingInformation=''\*:80:''\]'"
        $r.Undo | Should -Match "Enable-NetFirewallRule -Name 'IIS-WebServerRole-HTTP-In-TCP'"
    }
    It '-RemoveHttpBinding on a site that serves other files: refused, 1, nothing changed' {
        $r = & $script:RunIt -Http -Remove -OtherContent
        $r.Exit | Should -Be 1; $r.Result[0] | Should -Match 'serves other content as well \(file other\.crl\).*Nothing was changed\.$'
        $r.Ssl | Should -Be 'None'; $r.Undo | Should -BeNullOrEmpty
    }
    It 'IIS refuses the change (<Break>): 2, "stopped partway", the undo line, and no PowerShell error block' -ForEach @(@{ Break = 'appcmd' }, @{ Break = 'silent' }, @{ Break = 'binding' }) {
        $r = & $script:RunIt -Http -Remove:($Break -eq 'binding') -Break $Break
        $r.Exit | Should -Be 2 -Because $r.Text
        $r.Result.Count | Should -Be 1
        $r.Result[0] | Should -Match '^Result: stopped partway - '
        $r.Undo | Should -Match '^Undo: & '
        $r.Text | Should -Not -Match 'CategoryInfo|FullyQualifiedErrorId'
    }
}