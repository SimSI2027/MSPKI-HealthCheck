# LAB-7: three fix scripts whose words or reach were wrong.
# C4B-02: RP-16 in a window that is not elevated said that Web Enrollment "is not installed here", although it could not read IIS. It asks for
#         elevation first, with its own sentence; so does RP-34.
# C4B-03: RP-34's undo line for an IPv6 binding was wrong ("-IPAddress '[' -Port  -HostHeader ']'"). It gives every binding back as it was. The
#         live cycle then found that the script could not even remove one: Remove-WebBinding reads [ ] and * as patterns.
# C4B-07: RP-41 named as the reason the one case it cannot repair; said "stopped partway" when the certificate is the only one on the list;
#         refused the earlier certificates of a renewed CA. RP-37 now sees those too, because it removes the proof they need.
# The whole script text runs in a child process with stand-ins for the directory; nothing of this computer or of a directory is read or
# changed. The certificates are made in memory by the tests' own helper, with the extension a renewed CA certificate really carries.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    $script:Entry = {
        param([string]$Id)
        foreach ($f in Get-ChildItem -LiteralPath (Join-Path $script:RepoRoot 'src\Knowledge') -Filter 'FixScripts.*.psd1') {
            foreach ($e in (Import-PowerShellDataFile -LiteralPath $f.FullName).Entries) { if ($e.Id -eq $Id) { return $e } }
        }
    }
    $script:Text = { param([string]$Id) ([string](& $script:Entry $Id).Script).Replace("`r`n", "`n") }
    $script:RunFile = {
        param([string]$Dir, [string]$Code, [string[]]$More = @())
        Assert-TestStandIn -Text $Code -Folder $Dir
        $file = Join-Path $Dir ('run-{0}.ps1' -f [guid]::NewGuid().ToString('N')); [System.IO.File]::WriteAllText($file, $Code, (New-Object System.Text.UTF8Encoding($true)))
        $out = @(& powershell.exe -NoProfile -File $file @More)
        [pscustomobject]@{ Exit = $LASTEXITCODE; Text = ($out -join "`n"); Result = @($out | Where-Object { $_ -like 'Result: *' }); Undo = [string]@($out | Where-Object { $_ -like 'Undo: *' })[0] }
    }
    $script:Fresh = { $d = Join-Path $TestDrive ([guid]::NewGuid().ToString('N')); [void][System.IO.Directory]::CreateDirectory($d); $d }
}

Describe 'C4B-02: a script that needs an elevated window says so first' {
    It '<Id> asks for elevation before it reads anything of IIS, and changes nothing' -ForEach @(@{ Id = 'RP-16' }, @{ Id = 'RP-34' }) {
        $s = & $script:Text $Id
        $s | Should -Match '(?m)^function Test-Elevated '
        $s.IndexOf('if (-not (Test-Elevated))') | Should -BeGreaterThan 0
        $s.IndexOf('if (-not (Test-Elevated))') | Should -BeLessThan $s.IndexOf('appcmd.exe''')
        # As the script finds a window that is not elevated: only the answer of that one question is replaced.
        # The text ends right after it: nothing that could reach IIS is in the run.
        $end = $s.IndexOf("`n", $s.IndexOf('if (-not (Test-Elevated))')); $end | Should -BeGreaterThan 0
        $t = ($s.Substring(0, $end) -replace '(?m)^function Test-Elevated .*$', 'function Test-Elevated { $false }') + "`nWrite-Output 'WENT ON'`nexit 99`n"
        $d = & $script:Fresh
        $r = & $script:RunFile $d $t @('-BackupPath', (Join-Path $d 'backup'))
        $r.Exit | Should -Be 1 -Because $r.Text
        $r.Text | Should -BeExactly 'Result: not fixed - this window is not elevated, so the settings of IIS cannot be read or changed. Open Windows PowerShell with "Run as administrator" and run the script again. Nothing was changed.'
        Test-Path -LiteralPath (Join-Path $d 'backup') | Should -BeFalse
    }
    It 'the question itself is answered by Windows, not by the name of the account' {
        (& $script:Text 'RP-16') | Should -Match 'function Test-Elevated \{ \(New-Object Security\.Principal\.WindowsPrincipal\(\[Security\.Principal\.WindowsIdentity\]::GetCurrent\(\)\)\)\.IsInRole\(\[Security\.Principal\.WindowsBuiltInRole\]::Administrator\) \}'
    }
}

Describe 'no script text of a test reaches the computer the tests run on' {
    # LAB-7: a red run once ran an undo line that named a real IIS command, and added a binding to the web site of the computer it ran on.
    It 'refuses <What>' -ForEach @(
        @{ What = 'an IIS command without a stand-in'; Text = "Import-Module WebAdministration; New-ItemProperty -LiteralPath 'IIS:\Sites\x' -Name bindings -Value 1" }
        @{ What = 'a program by its path'; Text = "& 'C:\Windows\System32\inetsrv\appcmd.exe' list site" }
        @{ What = 'a program in a variable'; Text = "`$ac = Join-Path `$env:windir 'System32\inetsrv\appcmd.exe'; & `$ac list site" }
        @{ What = 'a service command'; Text = 'Restart-Service CertSvc' }
        @{ What = 'a program by its name'; Text = 'certutil -crl' }
        @{ What = 'the directory'; Text = "`$o = [ADSI]'LDAP://RootDSE'; `$o.SetInfo()" }
        @{ What = 'text made into code at run time'; Text = ". ([scriptblock]::Create('Get-Date'))" }
    ) { { Assert-TestStandIn -Text $Text -Folder $TestDrive } | Should -Throw 'not run: *' }
    It 'lets a text through whose commands are its own functions, or only read and write files' {
        { Assert-TestStandIn -Text "function Restart-Service { }; `$ac = 'Restart-Service'; & `$ac x; Get-ChildItem . | ForEach-Object { `$_.Name } | Out-Null" -Folder $TestDrive } | Should -Not -Throw
    }
}
Describe 'C4B-03: RP-34 gives every HTTP binding back as it was' {
    BeforeAll {
        # The lines of the script that remove the bindings and write the undo line, run against stand-ins; then the undo line itself.
        $script:Bind = {
            param([string[]]$Bindings, [string]$Site = 'Default Web Site')
            $s = & $script:Text 'RP-34'
            $a = $s.IndexOf("`nif (`$RemoveHttpBinding) {`n") + 1; $e = $s.IndexOf("`nStart-Sleep -Seconds 3", $a)
            if ($a -lt 1 -or $e -lt $a) { throw 'the script no longer has the shape this test needs' }
            $literal = @($s -split "`n" | Where-Object { $_ -like 'function Get-Literal*' })[0]
            $d = & $script:Fresh
            $list = (@($Bindings | ForEach-Object { "'" + $_ + "'" }) -join ', ')
            $code = @"
`$ErrorActionPreference = 'Stop'
`$SiteName = '$($Site.Replace("'", "''"))'; `$RemoveHttpBinding = `$true; `$fwName = 'IIS-WebServerRole-HTTP-In-TCP'; `$undo = ''
`$undoSteps = New-Object System.Collections.Generic.List[string]
`$script:site = New-Object System.Collections.ArrayList; foreach (`$b in @($list)) { [void]`$script:site.Add(`$b) }
$literal
function Get-WebBinding { param(`$Name, `$Protocol) foreach (`$b in @(`$script:site)) { [pscustomobject]@{ bindingInformation = `$b } } }
# (As IIS answered in the lab: its PowerShell command reads [ ] and * as patterns.)
function Remove-WebBinding { param(`$Name, `$Protocol, `$BindingInformation) if (`$BindingInformation -match '\[') { throw ('Cannot find binding ''{0}''.' -f `$BindingInformation) }; foreach (`$x in @(`$script:site | Where-Object { `$_ -like `$BindingInformation })) { `$script:site.Remove(`$x) } }
`$appcmd = 'Invoke-StandIn'
function Invoke-StandIn {
    `$global:LASTEXITCODE = 0
    if (`$args.Count -ne 4 -or `$args[0] -ne 'set' -or `$args[1] -ne 'site' -or `$args[2] -ne ('/site.name:' + `$SiteName) -or `$args[3] -notmatch '^/([+-])bindings\.\[protocol=''http'',bindingInformation=''(.*)''\]`$') { throw ('not what IIS takes: ' + (`$args -join ' ')) }
    if (`$Matches[1] -eq '+') { [void]`$script:site.Add(`$Matches[2]) } elseif (`$script:site.Contains(`$Matches[2])) { `$script:site.Remove(`$Matches[2]) } else { `$global:LASTEXITCODE = 4312 }
}
function Get-NetFirewallRule { param(`$Name, `$ErrorAction) }
function Disable-NetFirewallRule { }
function Exit-Result([int]`$Code, [string]`$Line) { Write-Output `$Line; exit `$Code }
`$http = @(Get-WebBinding -Name `$SiteName -Protocol http)
"@.Replace("`r`n", "`n")
            $r = & $script:RunFile $d ($code + "`n" + $s.Substring($a, $e - $a) + "`nWrite-Output ('LEFT ' + `$script:site.Count)`nWrite-Output `$undo`n")
            if ($r.Text -notmatch '(?m)^LEFT 0$' -or -not $r.Undo) { return $r }
            # The undo line, run on the emptied site.
            $back = & $script:RunFile $d (($code -replace '(?m)^\$script:site = .*$', '$script:site = New-Object System.Collections.ArrayList') + "`n" + ($r.Undo -replace '^Undo: ', '') + "`nWrite-Output ('BACK ' + (`$script:site -join ' | '))`n")
            $back.Text = $r.Text + "`n" + $back.Text; $back
        }
    }
    It 'gives back <What>' -ForEach @(
        @{ What = 'the usual binding'; Bindings = @('*:80:') }
        @{ What = 'a binding with a host name'; Bindings = @('192.0.2.5:8080:enroll.corp.example.test') }
        @{ What = 'an IPv6 binding'; Bindings = @('[fd00::15]:80:') }
        @{ What = 'two bindings on one port, each by its own name'; Bindings = @('*:80:', '192.0.2.5:80:') }
        @{ What = 'an IPv6 binding with a host name, beside two others'; Bindings = @('*:80:', '[fd00::15]:8080:enroll.corp.example.test', '192.0.2.5:81:') }
    ) {
        $r = & $script:Bind $Bindings
        $r.Text | Should -Match '(?m)^LEFT 0$'
        $r.Text | Should -Match ('(?m)^BACK ' + [regex]::Escape($Bindings -join ' | ') + '$') -Because $r.Text
    }
    It 'gives them back to a site whose name holds an apostrophe' {
        (& $script:Bind @('[fd00::15]:80:') "Owner's site").Text | Should -Match '(?m)^BACK \[fd00::15\]:80:$'
    }
}

Describe 'C4B-07: RP-41 says what it repairs, and how it ends' {
    BeforeAll {
        $root = New-TestCertificate -Subject 'CN=Example-Root-CA'
        $script:C = @{ Stays = New-TestCertificate -Subject 'CN=Example-Sub-CA1' -Signer $root.Full -DaysBefore 100 -DaysValid 900 }
        # A retired CA that was renewed twice with a new key (each names the one before it) and once with the same key.
        $script:C.G0 = New-TestCertificate -Subject 'CN=Example-Old-CA' -Signer $root.Full -DaysBefore 900 -DaysValid 100 -CAVersion 0
        $script:C.G1 = New-TestCertificate -Subject 'CN=Example-Old-CA' -Signer $root.Full -DaysBefore 600 -DaysValid 200 -CAVersion 65537 -PreviousHashHex $script:C.G0.Public.Thumbprint
        $script:C.G2 = New-TestCertificate -Subject 'CN=Example-Old-CA' -Signer $root.Full -DaysBefore 300 -DaysValid 300 -CAVersion 131074 -PreviousHashHex $script:C.G1.Public.Thumbprint
        $script:C.G2same = New-TestCertificate -Subject 'CN=Example-Old-CA' -Signer $root.Full -DaysBefore 200 -DaysValid 400 -CAVersion 131075 -Key $script:C.G2.Key
        # A certificate that only copies the name.
        $script:C.Alike = New-TestCertificate -Subject 'CN=Example-Old-CA' -Signer $root.Full -DaysBefore 250 -DaysValid 400
        # A directory of files: one folder for NTAuth, one for the CA's own entry, one for its AIA entry.
        $script:Run = {
            param([string]$Want, [string[]]$NtAuth, [string[]]$InEntry, [string[]]$InAia = @(), [switch]$Confirm, [string]$Deny = '', [switch]$Placeholder, [switch]$NoProof, [string]$SignOfLife = '', [string]$Id = 'RP-41', [string]$Dir = '')
            $d = $(if ($Dir) { $Dir } else { & $script:Fresh })
            if (-not $Dir) {
                foreach ($p in @(@('nt', $NtAuth), @('entry', $InEntry), @('aia', $InAia))) {
                    [void][System.IO.Directory]::CreateDirectory((Join-Path $d $p[0])); $i = 0
                    foreach ($n in @($p[1])) { if ($n) { $i++; [System.IO.File]::WriteAllBytes((Join-Path $d ('{0}\{1:00}.bin' -f $p[0], $i)), $script:C[$n].Public.RawData) } }
                }
                if ($Placeholder) { [System.IO.File]::WriteAllBytes((Join-Path $d 'nt\99.bin'), [byte[]]@(0)) }
            }
            $stand = @"
`$dir = '$d'; `$deny = '$Deny'
function Read-Folder([string]`$n) { `$l = New-Object System.Collections.ArrayList; foreach (`$f in @(Get-ChildItem -LiteralPath (Join-Path `$dir `$n) -File -ErrorAction SilentlyContinue | Sort-Object Name)) { [void]`$l.Add([System.IO.File]::ReadAllBytes(`$f.FullName)) }; , `$l }
function Get-StandIn([string]`$Path) {
    if (`$Path -like '*RootDSE') { return [pscustomobject]@{ Properties = @{ configurationNamingContext = @('CN=Configuration,DC=corp,DC=example,DC=test') } } }
    if (`$Path -like '*CN=NTAuthCertificates,*') {
        `$o = [pscustomobject]@{ Properties = @{ cACertificate = (Read-Folder 'nt') }; Plan = (New-Object System.Collections.ArrayList) }
        `$o | Add-Member -MemberType ScriptMethod -Name PutEx -Value { param(`$How, `$Name, `$Values) [void]`$this.Plan.Add(@(`$How, `$Values)) }
        `$o | Add-Member -MemberType ScriptMethod -Name RefreshCache -Value { param(`$Names) `$this.Properties.cACertificate = (Read-Folder 'nt') }
        `$o | Add-Member -MemberType ScriptMethod -Name SetInfo -Value {
            if (`$deny) { throw `$deny }
            `$now = New-Object System.Collections.ArrayList; foreach (`$v in (Read-Folder 'nt')) { [void]`$now.Add([BitConverter]::ToString(`$v)) }
            foreach (`$p in `$this.Plan) { foreach (`$v in @(`$p[1])) { `$h = [BitConverter]::ToString([byte[]]`$v); if (`$p[0] -eq 4) { `$now.Remove(`$h) } else { [void]`$now.Add(`$h) } } }
            if (`$now.Count -eq 0) { throw 'An object class violation occurred.' }
            Get-ChildItem -LiteralPath (Join-Path `$dir 'nt') -File | ForEach-Object { [System.IO.File]::Delete(`$_.FullName) }
            `$i = 0; foreach (`$h in `$now) { `$i++; [System.IO.File]::WriteAllBytes((Join-Path `$dir ('nt\{0:00}.bin' -f `$i)), [byte[]]@(`$h.Split('-') | ForEach-Object { [Convert]::ToByte(`$_, 16) })) }
            `$this.Plan.Clear()
        }
        return `$o
    }
    `$one = { param(`$folder, `$name, `$hostName) [pscustomobject]@{ Properties = @{ cn = [pscustomobject]@{ Value = `$name }; dNSHostName = [pscustomobject]@{ Value = `$hostName }; cACertificate = (Read-Folder `$folder) } } }
    if (`$Path -like '*CN=Enrollment Services,*') { return [pscustomobject]@{ Children = @(& `$one 'entry' 'Example-Old-CA' 'old-ca.corp.example.test') } }
    if (`$Path -like '*CN=AIA,*') { return [pscustomobject]@{ Children = @(& `$one 'aia' 'Example-Old-CA' '') } }
    throw ('no such path in this test: ' + `$Path)
}
"@.Replace("`r`n", "`n")
            $t = & $script:Text $Id
            $a = $t.IndexOf('function Get-RetirementProof('); $e = $t.IndexOf("`n}`n", $a) + 3
            $t = $t.Substring(0, $a) + ('function Get-RetirementProof([string]$HostName) {{ [pscustomobject]@{{ Proven = ${0}; Lines = @("DNS server dc01: no such name") }} }}' -f (-not $NoProof)) + "`n" + $t.Substring($e)
            # The sign-of-life read is tested on its own (Fix5.SignOfLife.Tests.ps1); here it answers what the case says.
        $a = $t.IndexOf('function Get-ShortNameProof('); $e = $t.IndexOf("`n}`n", $t.IndexOf('function Get-SignOfLife(')) + 3
        $t = $t.Substring(0, $a) + ('function Get-SignOfLife([string]$CaCn, [string]$CaHost, $CaCertificates) {{ [pscustomobject]@{{ Stop = "{0}"; Lines = @("the CRL under X was signed on a day") }} }}' -f $SignOfLife) + "`n" + $t.Substring($e)
        $t = $t.Replace("`$ErrorActionPreference = 'Stop'`n", ("`$ErrorActionPreference = 'Stop'`n" + $stand + "`n")).Replace('[ADSI]', 'Get-StandIn ')
            $more = @('-Thumbprint', $script:C[$Want].Public.Thumbprint, '-BackupPath', (Join-Path $d ('backup' + [guid]::NewGuid().ToString('N')))); if ($Confirm) { $more += '-NoValidCertificateLeft' }
            $r = & $script:RunFile $d $t $more
            $left = @(Get-ChildItem -LiteralPath (Join-Path $d 'nt') -File | Sort-Object Name | ForEach-Object { $b = [System.IO.File]::ReadAllBytes($_.FullName); if ($b.Length -gt 1) { $x = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2 (, $b); foreach ($k in $script:C.Keys) { if ($script:C[$k].Public.Thumbprint -eq $x.Thumbprint) { $k } } } })
            $r | Add-Member -NotePropertyName Left -NotePropertyValue (($left | Sort-Object) -join ',') -PassThru | Add-Member -NotePropertyName Dir -NotePropertyValue $d -PassThru | Add-Member -NotePropertyName Stand -NotePropertyValue $stand -PassThru
        }
    }
    It 'names the case it repairs: a server that was lost or wiped without uninstalling the CA' {
        $e = & $script:Entry 'RP-41'
        foreach ($t in [string]$e.WhyItHappens, [string]$e.Script) {
            $t | Should -Match 'lost or wiped without uninstalling'
            $t | Should -Not -Match '(?i)uninstalling a CA does not (take|remove)'
        }
        [string]$e.Safety | Should -Match 'uninstalled properly'
    }
    It 'stops at a sign of life of the CA, says why, and changes nothing (C5-04)' {
        $r = & $script:Run 'G2' @('Stays', 'G2') @('G2') -Confirm -SignOfLife 'the CRL was signed after its server was gone'
        $r.Exit | Should -Be 1 -Because $r.Text
        $r.Result[0] | Should -Match 'does not prove that the CA is: the CRL was signed after its server was gone\. Nothing was changed'
        $r.Left | Should -Be 'G2,Stays'
    }
    It 'removes the certificate of the lost CA, and its undo line puts it back' {
        $r = & $script:Run 'G2' @('Stays', 'G2') @('G2') -Confirm
        $r.Exit | Should -Be 0 -Because $r.Text
        $r.Result[0] | Should -Match '^Result: fixed'
        $r.Left | Should -Be 'Stays'
        $u = & $script:RunFile $r.Dir ($r.Stand + "`n" + ($r.Undo -replace '^Undo: ', '').Replace('[adsi]', 'Get-StandIn '))
        $u.Exit | Should -Be 0 -Because $u.Text
        @(Get-ChildItem -LiteralPath (Join-Path $r.Dir 'nt') -File).Count | Should -Be 2
        (& $script:Run 'G2' -Confirm -Dir $r.Dir).Exit | Should -Be 0
        (& $script:Run 'G2' -Confirm -Dir $r.Dir).Result[0] | Should -Match '^Result: nothing to do'
    }
    It 'the only certificate on the list: not fixed (1), says why and what to do first, prints no undo line' {
        $r = & $script:Run 'G2' @('G2') @('G2') -Confirm
        $r.Exit | Should -Be 1 -Because $r.Text
        $r.Result.Count | Should -Be 1
        $r.Result[0] | Should -Match '^Result: not fixed - it is the only certificate in NTAuth, and the directory does not accept an empty list\. .*Nothing was changed\.$'
        $r.Undo | Should -BeNullOrEmpty; $r.Left | Should -Be 'G2'
    }
    It 'does not refuse when an empty placeholder value stays on the list' {
        $r = & $script:Run 'G2' @('G2') @('G2') -Confirm -Placeholder
        $r.Exit | Should -Be 0 -Because $r.Text
        $r.Left | Should -BeNullOrEmpty
    }
    It 'the directory refuses the write: not fixed (1), because the list is as it was' {
        $r = & $script:Run 'G2' @('Stays', 'G2') @('G2') -Confirm -Deny 'Access is denied.'
        $r.Exit | Should -Be 1 -Because $r.Text
        $r.Result[0] | Should -Match '^Result: not fixed - the directory did not accept the change: .*Access is denied\..*Nothing was changed\.$'
        $r.Undo | Should -BeNullOrEmpty; $r.Left | Should -Be 'G2,Stays'
    }
    It 'removes an earlier certificate of a renewed CA: <What>' -ForEach @(
        @{ What = 'the one its current certificate names'; Want = 'G1'; Nt = @('Stays', 'G1', 'G2'); Entry = @('G2'); Aia = @() }
        @{ What = 'the first one, through the one between them in NTAuth'; Want = 'G0'; Nt = @('Stays', 'G0', 'G1', 'G2'); Entry = @('G2'); Aia = @() }
        @{ What = 'the first one, through the one between them in the CA''s AIA entry'; Want = 'G0'; Nt = @('Stays', 'G0'); Entry = @('G2'); Aia = @('G0', 'G1', 'G2') }
        @{ What = 'one with the same name and the same key'; Want = 'G2'; Nt = @('Stays', 'G2'); Entry = @('G2same'); Aia = @() }
    ) {
        $r = & $script:Run $Want $Nt $Entry $Aia -Confirm
        $r.Exit | Should -Be 0 -Because $r.Text
        $r.Text | Should -Match 'is an earlier certificate of this CA'
        $r.Left | Should -Be ((@($Nt | Where-Object { $_ -ne $Want }) | Sort-Object) -join ',')
    }
    It 'still refuses a certificate that only copies the CA''s name, wherever else it is' {
        $r = & $script:Run 'Alike' @('Stays', 'Alike') @('G2') @('Alike', 'G1', 'G2') -Confirm
        $r.Exit | Should -Be 1 -Because $r.Text
        $r.Result[0] | Should -Match 'nothing proves that its CA is retired'
        $r.Left | Should -Be 'Alike,Stays'
    }
    It 'still refuses an earlier certificate whose link to the current one is missing' {
        $r = & $script:Run 'G0' @('Stays', 'G0') @('G2') -Confirm
        $r.Exit | Should -Be 1 -Because $r.Text
    }
    It 'still refuses without the proof that the host is gone, and a valid certificate without the user''s statement' {
        (& $script:Run 'G1' @('Stays', 'G1') @('G2') -Confirm -NoProof).Result[0] | Should -Match 'it is not proven that the host'
        (& $script:Run 'G1' @('Stays', 'G1') @('G2')).Result[0] | Should -Match 'Run again with -NoValidCertificateLeft only when'
    }
}

Describe 'C4B-07: RP-37 goes last also for a renewed CA' {
    It 'sees an earlier certificate of the CA in NTAuth, with the same reading of "earlier" as RP-41' {
        $a = & $script:Text 'RP-37'; $b = & $script:Text 'RP-41'
        $fn = { param($s) $i = $s.IndexOf('function Get-CaCertificateList('); $i | Should -BeGreaterThan 0; $s.Substring($i, $s.IndexOf("`n}`n", $i) - $i) }
        (& $fn $a) | Should -BeExactly (& $fn $b)
        $a | Should -Match '(?m)^\$inNt = @\(Get-CaCertificateList '
    }
}
