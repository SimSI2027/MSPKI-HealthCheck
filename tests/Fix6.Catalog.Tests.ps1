# FIX-6 Part A (docs/AUDIT-6B.md Part B2, the per-script table): the entries under revision, repaired one by one. For each entry this file
# holds what the audit asked of its text (read as DATA, never run) and, where the entry gets a cause, the place in the engine that confirms
# it. An entry repaired here stays UnderRevision (docs/FIX-MODE.md 12.5: another session verifies it before an owner decision moves it).

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:Catalog = @(& (Get-Module MspkiHealthCheck) { Get-MspkiFixScriptCatalog -Reload })
    # FIX-7 (D29) and FIX-8 (D33): an offerable entry has no StateWhy; any other is under revision, and its proof record says which session repaired it (Proof.History, FIX-3B).
    # The states themselves are pinned in tests/Finish1.FixStates.Tests.ps1.
    $script:StateOk = { param($x) if ([string]$x.State -eq 'Offerable') { [string]$x.StateWhy | Should -Be '' } else { [string]$x.State | Should -Be 'UnderRevision'; [string]$x.StateWhy | Should -Not -BeNullOrEmpty; [string]$x.Proof.History | Should -Match 'FIX-6|FIX-8|NIGHT-3' } }
    # The session that repaired an entry: in the History of its proof record while it is under revision, in its proof once a live cycle made it offerable again.
    $script:Repaired = { param($x) ([string]$x.Proof.History) + ' ' + [string]$x.Proof.Session }
    $script:Entry = { param([string]$Id) @($script:Catalog | Where-Object { [string]$_.Id -eq $Id })[0] }
    $script:Param = { param($E, [string]$Name) @(@($E.Parameters) | Where-Object { [string]$_.Name -eq $Name })[0] }
    $script:Causes = & (Get-Module MspkiHealthCheck) { Get-MspkiFixCause }
    $script:Shape = { param($E) & (Get-Module MspkiHealthCheck) { param($x) Test-MspkiFixScriptOfferable -Entry $x } $E }
    # The synthetic inventory of tests/AdContainer.Tests.ps1, reduced to what the AIA check reads.
    $script:rootSubject = 'CN=Example Root CA, DC=example, DC=test'
    $script:subSubject = 'CN=Example Issuing CA, DC=corp, DC=example, DC=test'
    $script:Ent = {
        param([hashtable]$o)
        $d = @{ Thumbprint = 'AA00'; CAName = 'Example Issuing CA'; Role = 'EnterpriseSubordinate'; Lifecycle = 'Current'; LifecycleConfidence = 'Confirmed'; LifecycleBasis = 'CA reports Valid'
            Generation = 'V0.0'; Sources = @('AD:EnrollmentServices', 'CA:GetCAProperty'); InAIA = $false; InCertificationAuthorities = $false; InNTAuth = $true; InEnrollmentServices = $true
            Subject = $script:subSubject; Issuer = $script:rootSubject; SelfIssued = $false; NotAfter = '2030-01-01T00:00:00Z' }
        foreach ($k in $o.Keys) { $d[$k] = $o[$k] }
        [pscustomobject]@{ Thumbprint = $d.Thumbprint; CAName = $d.CAName; Role = $d.Role; Lifecycle = $d.Lifecycle; LifecycleConfidence = $d.LifecycleConfidence; LifecycleBasis = $d.LifecycleBasis
            Generation = $d.Generation; Sources = $d.Sources; InAIA = $d.InAIA; InCertificationAuthorities = $d.InCertificationAuthorities; InNTAuth = $d.InNTAuth; InEnrollmentServices = $d.InEnrollmentServices
            Info = [pscustomobject]@{ Subject = $d.Subject; Issuer = $d.Issuer; SelfIssued = $d.SelfIssued; NotAfter = $d.NotAfter } }
    }
    $script:Root = { param([hashtable]$o = @{}) $h = @{ Thumbprint = 'R001'; CAName = ''; Role = 'StandaloneRoot'; Subject = $script:rootSubject; Issuer = $script:rootSubject; SelfIssued = $true
            InAIA = $true; InCertificationAuthorities = $true; InNTAuth = $false; InEnrollmentServices = $false; Sources = @('AD:CertificationAuthorities', 'AD:AIA'); LifecycleConfidence = 'Inferred' }
        foreach ($k in $o.Keys) { $h[$k] = $o[$k] }; & $script:Ent $h }
    $script:Inv = { param($Entries, [string]$Name = 'Example Issuing CA') [pscustomobject]@{ CACertificates = @($Entries); TemplatesRead = $false; Templates = @()
            EnterpriseCAs = @([pscustomobject]@{ Name = $Name; Templates = @(); CertificateThumbprints = @('AA00'); Properties = $null }) } }
    $script:Run = { param($I) & (Get-Module MspkiHealthCheck) { param($x) Test-MspkiAdContainerConsistency -Inventory $x } $I }
    $script:AiaFinding = { param($I) @(& $script:Run $I | Where-Object { $_.Message -like '*was not found in the AIA container*' })[0] }
    $script:CausesOf = { param($F) @(& (Get-Module MspkiHealthCheck) { param($x) Get-MspkiFindingConfirmedCause -Finding $x } $F | ForEach-Object { [string]$_.Cause }) }
}

Describe 'RP-11 (add a CA certificate to its AIA object): AUDIT-6B A6B-04' {
    It 'ties the certificate to the CA of the finding: -CAName is filled from the finding and the certificate comes from that CA''s own object' {
        $e = & $script:Entry 'RP-11'
        $p = & $script:Param $e 'CAName'
        $p | Should -Not -BeNullOrEmpty
        $p.Required | Should -BeTrue
        $p.FillFrom.Field | Should -Be 'RelatedCA'
        [string]$e.Script | Should -Match 'CN=Enrollment Services'
        [string]$e.Script | Should -Match 'is not the certificate the Enrollment Services object of'
    }
    It 'never publishes a file as a trusted root, and refuses a self-signed certificate' {
        $e = & $script:Entry 'RP-11'
        [string]$e.Script | Should -Not -Match '\bRootCA\b'
        [string]$e.Script | Should -Not -Match '\$kind'
        [string]$e.Script | Should -Match 'self-signed'
        [string]$e.Safety | Should -Match 'never publishes a root'
    }
    It 'refuses an expired certificate and a CA name that is not exactly one Enterprise CA of this forest' {
        $s = [string](& $script:Entry 'RP-11').Script
        $s | Should -Match 'NotAfter -lt \(Get-Date\)'
        $s | Should -Match 'no Enterprise CA of this forest is named'
    }
    It 'prints an undo that is a command, and its "How to undo" says to run it' {
        $e = & $script:Entry 'RP-11'
        [string]$e.Script | Should -Match "Write-Output \('Undo:|\$undo = .*'Undo: "  # NIGHT-3 (F11-2): the undo line is printed by Exit-Result
        [string]$e.HowToUndo | Should -Match 'Undo:'
        [string]$e.HowToUndo | Should -Not -Match 'certutil -viewdelstore'
    }
    It 'reads no text output of a tool: certutil only by its exit code, verification by reading the object' {
        $s = [string](& $script:Entry 'RP-11').Script
        $s | Should -Match '\$LASTEXITCODE'
        $s | Should -Not -Match 'certutil[^\r\n]*\|\s*(Select-String|Where-Object|ForEach-Object)'
    }
    It 'is rated Medium (forest-wide object), repairs one named cause and keeps the shape of an offerable entry' {
        $e = & $script:Entry 'RP-11'
        [string]$e.RiskLevel | Should -Match '^Medium: '
        [string]$e.Repairs | Should -Be 'aia-missing-ca-certificate'
        $script:Causes.ContainsKey('aia-missing-ca-certificate') | Should -BeTrue
        $t = & $script:Shape $e
        $t.Offerable | Should -BeTrue -Because (@($t.Missing) -join ', ')
    }
    It 'stays under revision and says it was re-proven in FIX-6 and waits for another session (FIX-MODE 12.5)' {
        $e = & $script:Entry 'RP-11'
        & $script:StateOk $e
        if ([string]$e.State -ne 'Offerable') { [string]$e.Proof.History | Should -Match 'another session' }
        # FIX-7: RP-11 became Offerable by owner decision D29 after VERIFY-1.
    }
}

Describe 'Engine: the cause aia-missing-ca-certificate is confirmed only by what the run read' {
    It 'confirms it for a subordinate CA whose current certificate (read from the CA) is missing while the AIA container answered with another certificate' {
        $f = & $script:AiaFinding (& $script:Inv @((& $script:Root), (& $script:Ent @{})))
        $f | Should -Not -BeNullOrEmpty
        $f.Confidence | Should -Be 'Confirmed'
        & $script:CausesOf $f | Should -Contain 'aia-missing-ca-certificate'
        (@($f.ConfirmedCauses)[0].Evidence) | Should -Match 'AA00'
    }
    It 'confirms nothing when no certificate at all was found in the AIA container (it may not have been read)' {
        $f = & $script:AiaFinding (& $script:Inv @((& $script:Root @{ InAIA = $false }), (& $script:Ent @{})))
        $f | Should -Not -BeNullOrEmpty
        & $script:CausesOf $f | Should -Not -Contain 'aia-missing-ca-certificate'
    }
    It 'confirms nothing for a self-signed (root) CA certificate: the script never publishes a root' {
        $root = & $script:Ent @{ Thumbprint = 'AA00'; Role = 'EnterpriseRoot'; Subject = $script:rootSubject; Issuer = $script:rootSubject; SelfIssued = $true }
        $other = & $script:Ent @{ Thumbprint = 'BB00'; CAName = 'Other CA'; Subject = 'CN=Other CA'; InAIA = $true }
        $f = & $script:AiaFinding (& $script:Inv @($root, $other))
        $f | Should -Not -BeNullOrEmpty
        & $script:CausesOf $f | Should -Not -Contain 'aia-missing-ca-certificate'
    }
    It 'confirms nothing when the certificate is not the one the CA''s Enrollment Services object carries' {
        $f = & $script:AiaFinding (& $script:Inv @((& $script:Root), (& $script:Ent @{ InEnrollmentServices = $false })))
        if ($null -ne $f) { & $script:CausesOf $f | Should -Not -Contain 'aia-missing-ca-certificate' }
    }
    It 'confirms nothing when the CA was not read (the finding is not Confirmed)' {
        $f = & $script:AiaFinding (& $script:Inv @((& $script:Root), (& $script:Ent @{ Sources = @('AD:EnrollmentServices') })))
        $f | Should -Not -BeNullOrEmpty
        & $script:CausesOf $f | Should -Not -Contain 'aia-missing-ca-certificate'
    }
}

Describe 'RP-16 (Web Enrollment over HTTPS with Extended Protection): AUDIT-6B A6B-06' {
    It 'sets and verifies Extended Protection (Required) on /CertSrv as well as Require SSL' {
        $s = [string](& $script:Entry 'RP-16').Script
        $s | Should -Match 'extendedProtection\.tokenChecking:"?Require'
        $s | Should -Match 'windowsAuthentication'
        $s | Should -Match "Result: nothing to do - SSL is required and Extended Protection is Required"
        $s | Should -Match "\('Undo: "
    }
    It 'refuses a site without an HTTPS binding, and says "Extended Protection" in why the fix works only because it sets it' {
        $e = & $script:Entry 'RP-16'
        [string]$e.Script | Should -Match 'has no https binding'
        [string]$e.WhyTheFixWorks | Should -Match 'sets Extended Protection'
        [string]$e.HowToUndo | Should -Match 'Undo:'
        [string]$e.Repairs | Should -Be 'web-enrollment-windows-signin-http'
        # FIX-13 re-proved it (D56: backup only in the D32 folder), and the FIX-4 session of 2026-12-14 ("FIX-4B" in the records) proved its present text.
        (& $script:Repaired $e) | Should -Match 'FIX-6|FIX-8|FIX-13|FIX-4B'
        $t = & $script:Shape $e
        $t.Offerable | Should -BeTrue -Because (@($t.Missing) -join ', ')
    }
    It 'the engine confirms the cause on the ESC8 finding from the challenge it received over plain HTTP, and only there' {
        $http401 = [pscustomobject]@{ Url = 'http://ca01.corp.example.test/certsrv/'; HttpStatus = 401; AuthSchemes = @('Negotiate', 'NTLM'); Code = 'HTTP_401_403'; Server = 'Microsoft-IIS/10.0' }
        $f = @(& (Get-Module MspkiHealthCheck) { param($h) Test-MspkiWebEnrollment -HostName 'ca01.corp.example.test' -Http $h -CAName 'Example-Root-CA' } $http401)
        $w = @($f | Where-Object { $_.StatusCode -eq 'CONFIG_RISK' })[0]
        $w.Confidence | Should -Be 'Confirmed'
        & $script:CausesOf $w | Should -Contain 'web-enrollment-windows-signin-http'
        $i = @($f | Where-Object { $_.Status -eq 'Information' })[0]
        & $script:CausesOf $i | Should -BeNullOrEmpty
        $basic = [pscustomobject]@{ Url = 'http://ca01.corp.example.test/certsrv/'; HttpStatus = 401; AuthSchemes = @('Basic'); Code = 'HTTP_401_403' }
        @(& (Get-Module MspkiHealthCheck) { param($h) Test-MspkiWebEnrollment -HostName 'ca01.corp.example.test' -Http $h } $basic | Where-Object { $_.StatusCode -eq 'CONFIG_RISK' }).Count | Should -Be 0
    }
    It 'says that Extended Protection on HTTPS was not checked when Web Enrollment answers there' {
        $http403 = [pscustomobject]@{ Url = 'http://ca01.corp.example.test/certsrv/'; HttpStatus = 403; AuthSchemes = @(); Code = 'HTTP_401_403' }
        $https401 = [pscustomobject]@{ Url = 'https://ca01.corp.example.test/certsrv/'; HttpStatus = 401; AuthSchemes = @('Negotiate'); Code = 'HTTP_401_403' }
        $g = @(& (Get-Module MspkiHealthCheck) { param($a, $b) Test-MspkiWebEnrollment -HostName 'ca01.corp.example.test' -Http $a -Https $b } $http403 $https401)
        ($g[0].Evidence -join "`n") | Should -Match 'Extended Protection on HTTPS: not checked'
    }
}

Describe 'RP-09 (take the manager rights from a broad group, ESC7): AUDIT-6B A6B-07 and A6B-11' {
    BeforeAll {
        $script:Sd = { param([string]$Sddl) $raw = New-Object System.Security.AccessControl.RawSecurityDescriptor -ArgumentList $Sddl; $b = New-Object byte[] ($raw.BinaryLength); $raw.GetBinaryForm($b, 0); return , $b }
        $script:Dflt = 'O:BAG:BAD:(A;;0x3;;;S-1-5-21-1-2-3-512)(A;;0x3;;;S-1-5-21-1-2-3-519)(A;;0x3;;;BA)'
        $script:Ca = [pscustomobject]@{ Name = 'Example-Sub-CA'; DnsHostName = 'sub-ca01.corp.example.test'; Config = 'sub-ca01.corp.example.test\Example-Sub-CA'; Properties = $null }
        $script:Cfg = { param([string]$Sddl) [pscustomobject]@{ CA = 'Example-Sub-CA'; HostName = 'sub-ca01.corp.example.test'; Outcome = 'Read'; Detail = ''; ActiveCa = 'Example-Sub-CA'
                AuditFilter = [int64]127; AuditFilterRead = $true; AuditFilterMissing = $false; InterfaceFlags = [int64]0x641; InterfaceFlagsRead = $true
                PolicyModule = 'CertificateAuthority_MicrosoftDefault.Policy'; EditFlags = [int64]0x11014e; EditFlagsRead = $true
                DisableExtensionList = @(); DisableExtensionListRead = $true; Security = (& $script:Sd $Sddl); SecurityRead = $true; ElapsedMs = 10 } }
        $script:Judge = { param($c) @(& (Get-Module MspkiHealthCheck) { param($a, $b) Test-MspkiCaConfiguration -CA $a -Configuration $b } $script:Ca $c) }
    }
    It 'keeps the other rights of a combined entry: only the two manager bits are taken away' {
        $s = [string](& $script:Entry 'RP-09').Script
        $s | Should -Match '-band \(-bnot 3\)'
        $s | Should -Match 'AccessMask = '
        $s | Should -Match 'other rights of that entry are kept'
        [string](& $script:Entry 'RP-09').WhyTheFixWorks | Should -Match 'keeps every other right'
    }
    It 'refuses when Certificate Services is not running (A6B-11), and says so in the entry' {
        $e = & $script:Entry 'RP-09'
        [string]$e.Script | Should -Match "(Status|\`$svcState) -ne 'Running'"  # NIGHT-3 (D45): the shared running check
        [string]$e.Script | Should -Match 'is not running'
        [string]$e.Safety | Should -Match 'not running'
    }
    It 'fills the SID from the finding when exactly one broad group is named, and repairs the cause ca-manager-broad-group' {
        $e = & $script:Entry 'RP-09'
        [string]$e.Repairs | Should -Be 'ca-manager-broad-group'
        $p = & $script:Param $e 'Sid'
        $p.FillFrom.Field | Should -Be 'Message'
        $f = @(& $script:Judge (& $script:Cfg ($script:Dflt + '(A;;0x201;;;AU)')) | Where-Object { $_.Status -eq 'Fail' })[0]
        $f.Message | Should -Match '\[S-1-5-11\]'
        & (Get-Module MspkiHealthCheck) { param($x, $r) Get-MspkiFixScriptFill -Finding $x -Rule $r } $f $p.FillFrom | Should -Be 'S-1-5-11'
        $t = & $script:Shape $e
        $t.Offerable | Should -BeTrue -Because (@($t.Missing) -join ', ')
        & $script:StateOk $e
    }
    It 'the engine confirms the cause on the Fail for a broad group, and never on a named delegate (intent cannot be read)' {
        $f = @(& $script:Judge (& $script:Cfg ($script:Dflt + '(A;;0x201;;;AU)')))
        $fail = @($f | Where-Object { $_.Status -eq 'Fail' })[0]
        & $script:CausesOf $fail | Should -Contain 'ca-manager-broad-group'
        $g = @(& $script:Judge (& $script:Cfg ($script:Dflt + '(A;;0x1;;;S-1-5-21-1-2-3-4242)')))
        $w = @($g | Where-Object { $_.Status -eq 'Warning' -and $_.Message -like '*ESC7*' })[0]
        $w | Should -Not -BeNullOrEmpty
        & $script:CausesOf $w | Should -BeNullOrEmpty
    }
    It 'does not fill a SID when two broad groups are named (the user chooses)' {
        $p = & $script:Param (& $script:Entry 'RP-09') 'Sid'
        $f = @(& $script:Judge (& $script:Cfg ($script:Dflt + '(A;;0x1;;;AU)(A;;0x2;;;S-1-1-0)')) | Where-Object { $_.Status -eq 'Fail' })[0]
        & (Get-Module MspkiHealthCheck) { param($x, $r) Get-MspkiFixScriptFill -Finding $x -Rule $r } $f $p.FillFrom | Should -BeNullOrEmpty
    }
}

Describe 'FIX-6: a backup the undo needs is kept where it survives (found in the lab: a TEMP folder of a remote session was gone)' {
    It 'defaults the backup folder of <_> to ProgramData, not TEMP' -ForEach @('RP-09', 'RP-11') {
        $e = & $script:Entry $_
        $p = & $script:Param $e 'BackupPath'
        [string]$p.Default | Should -Match '\$env:ProgramData'
        [string]$e.Script | Should -Not -Match 'BackupPath = \(Join-Path \$env:TEMP'
    }
}

Describe 'RP-34 (HTTPS and Extended Protection on CES/CEP): AUDIT-6B A6B-08' {
    BeforeAll {
        $script:PlainRun = {
            param([int]$HttpStatus, [string[]]$Schemes = @(), [string]$Auth = 'Kerberos')
            InModuleScope MspkiHealthCheck -Parameters @{ S = $HttpStatus; A = $Schemes; N = $Auth } {
                param($S, $A, $N)
                Reset-MspkiLeadRegistry; Reset-MspkiProbeCache
                $u = 'https://enroll.corp.example.test/Example-Sub-CA2_CES_{0}/service.svc/CES' -f $(if ($N -eq 'Kerberos') { 'Kerberos' } else { 'UsernamePassword' })
                Mock Test-MspkiEnrollmentEndpoint { [pscustomobject]@{ Findings = (New-Object System.Collections.ArrayList); Origin = (Get-MspkiEnrollmentOrigin -Lead $Lead); State = 'AuthRequired'; Responding = $false; Url = $Url; Summary = 'HTTP 401' } }
                Mock Test-MspkiCesServiceAccount { @() }
                Mock Test-MspkiTcpPort { [pscustomobject]@{ Status = 'Pass'; StatusCode = 'OK'; Error = '' } }
                Mock Invoke-MspkiHttpGet { [pscustomobject]@{ HttpStatus = $S; Code = ('HTTP_{0}' -f $S); Hops = @([pscustomobject]@{ Url = $Url; HttpStatus = $S; Location = ''; Error = '' }); ProxyMode = 'none'; Redirected = $false; AuthSchemes = $A; Bytes = $null; ContentType = ''; Error = '' } }
                $inv = [pscustomobject]@{ CepPolicies = @(); AdContext = $null; EnterpriseCAs = @([pscustomobject]@{ Name = 'Example-Sub-CA2'; DnsHostName = 'sub-ca02.corp.example.test'
                            EnrollmentServers = @([pscustomobject]@{ Url = $u; AuthName = $N; AuthType = $(if ($N -eq 'Kerberos') { 2 } else { 4 }); Priority = 1; RenewalOnly = $false }) }) }
                $null = Add-MspkiLead -Url $u -Kind 'CES' -Source 'AD:EnrollmentServices:msPKI-Enrollment-Servers' -Origin 'x' -RelatedCA 'Example-Sub-CA2'
                @(@(Invoke-MspkiEnrollmentServiceAnalysis -Discovery ([pscustomobject]@{ Inventory = $inv }) -TimeoutSeconds 2) | ForEach-Object { $_ } | Where-Object { $_.StatusCode -eq 'CONFIG_RISK' })
            }
        }
    }
    It 'keeps HTTP unless -RemoveHttpBinding is given (no -KeepHttpBinding any more)' {
        $s = [string](& $script:Entry 'RP-34').Script
        $s | Should -Match '\[switch\]\$RemoveHttpBinding'
        $s | Should -Not -Match 'KeepHttpBinding'
        # (LAB-7: the undo line of each binding is written beside its removal.)
        $i = $s.IndexOf("`nif (`$RemoveHttpBinding) {"); $i | Should -BeGreaterThan 0
        @([regex]::Matches($s, 'Remove-WebBinding -Name \$SiteName') | Where-Object { $_.Index -lt $i }).Count | Should -Be 0
        $s.Substring($i) | Should -Match 'Remove-WebBinding -Name \$SiteName -Protocol http'
        @((& $script:Entry 'RP-34').Parameters | ForEach-Object { $_.Name }) | Should -Contain 'RemoveHttpBinding'
    }
    It 'refuses -RemoveHttpBinding when the site serves other applications, virtual directories or files' {
        $s = [string](& $script:Entry 'RP-34').Script
        $s | Should -Match 'Get-WebVirtualDirectory -Site \$SiteName'
        $s | Should -Match 'serves other content'
    }
    It 'finds the firewall rule by its name, not its display name, and turns it off only when no site keeps an HTTP binding' {
        $s = [string](& $script:Entry 'RP-34').Script
        $s | Should -Match "Get-NetFirewallRule -Name 'IIS-WebServerRole-HTTP-In-TCP'"
        $s | Should -Not -Match 'Get-NetFirewallRule -DisplayName'
        $s | Should -Match '@\(Get-WebBinding -Protocol http\)\.Count -eq 0'
    }
    It 'tells the truth about risk and restart, uses a durable backup, prints an undo, and is shaped to be offered' {
        $e = & $script:Entry 'RP-34'
        [string]$e.RiskLevel | Should -Match 'RemoveHttpBinding'
        [string]$e.RiskLevel | Should -Match 'CRL'
        [string]$e.RestartImpact | Should -Match '^Restarts '
        [string](& $script:Param $e 'BackupPath').Default | Should -Match '\$env:ProgramData'
        [string]$e.Script | Should -Match "'Undo: "
        [string]$e.Repairs | Should -Be 'enrollment-web-windows-signin-http'
        & $script:StateOk $e
        $t = & $script:Shape $e
        $t.Offerable | Should -BeTrue -Because (@($t.Missing) -join ', ')
    }
    It 'the engine confirms the cause on a Windows sign-in challenge over HTTP' {
        $f = @(& $script:PlainRun 401 @('Negotiate', 'NTLM'))
        $f.Count | Should -Be 1
        & $script:CausesOf $f[0] | Should -Contain 'enrollment-web-windows-signin-http'
    }
    It 'the engine does not confirm it for a service answer without a Windows sign-in (the script repairs only Windows sign-in applications)' {
        $f = @(& $script:PlainRun 200 @() 'UsernamePassword')
        $f.Count | Should -Be 1
        & $script:CausesOf $f[0] | Should -BeNullOrEmpty
    }
}

Describe 'RP-34: an application that is right already is not touched (found in the lab: it restarted the CEP application for nothing)' {
    It 'changes and backs up only the applications that are wrong, and writes a web.config only when a value changed' {
        $s = [string](& $script:Entry 'RP-34').Script
        ([regex]::Matches($s, 'foreach \(\$s in @\(\$state \| Where-Object \{ \$_\.Wrong \}\)\)')).Count | Should -Be 2
        $s | Should -Match 'if \(\$edited\) \{ \$x\.Save\(\$f\) \}'
        $s | Should -Match "if \(\`$s\.Epa -ne 'Require'\)"
    }
}

Describe 'RP-43 (a firewall block on the CA host): AUDIT-6B A6B-09' {
    It 'lists the rules and stops when no rule is named' {
        $s = [string](& $script:Entry 'RP-43').Script
        $s | Should -Match '\[string\[\]\]\$RuleName'
        $s | Should -Match 'if \(@\(\$RuleName\)\.Count -eq 0\)'
        $s | Should -Match 'Result: (nothing changed - |not fixed - nothing was changed: )'  # NIGHT-3 (F11-2): the list-only ending is exit 1
    }
    It 'acts only on the rules named, and refuses a rule that is not in the list or covers more than the CA ports' {
        $s = [string](& $script:Entry 'RP-43').Script
        $s | Should -Not -Match 'foreach \(\$b in \$blocks\) \{ Disable-NetFirewallRule'
        $s | Should -Match 'is not one of the rules listed above'
        $s | Should -Match 'covers more than the CA ports'
        $s | Should -Match 'Wide = '
    }
    It 'says High risk, keeps a durable backup and prints an undo' {
        $e = & $script:Entry 'RP-43'
        [string]$e.RiskLevel | Should -Match '^High: '
        [string]$e.RiskLevel | Should -Match 'deliberate'
        [string](& $script:Param $e 'BackupPath').Default | Should -Match '\$env:ProgramData'
        [string]$e.Script | Should -Match "'Undo: "
        @($e.Parameters | ForEach-Object { $_.Name }) | Should -Contain 'RuleName'
    }
    It 'repairs a cause the engine cannot confirm, so it is never offered (a timeout is a symptom)' {
        $e = & $script:Entry 'RP-43'
        [string]$e.Repairs | Should -Be 'ca-host-firewall-block'
        $c = $script:Causes['ca-host-firewall-block']
        $c.Confirmable | Should -BeFalse
        [string]$c.Needs | Should -Match 'does not read them today'
        (& $script:Repaired $e) | Should -Match 'FIX-6|FIX-8|NIGHT-3'
        $e.State | Should -Be 'UnderRevision'
    }
}

Describe 'RP-18 (start the Online Responder service): AUDIT-6B A6B-10' {
    BeforeAll {
        $script:OcspRun = {
            param([string]$Status, [string]$Code, [string]$TargetHost, $State, [switch]$Skip)
            & (Get-Module MspkiHealthCheck) {
                param($St, $Co, $Ho, $Sv, $Sk)
                $asked = New-Object System.Collections.ArrayList
                $f = New-MspkiFinding -Stage 'Probe' -Category 'OCSP' -Role 'OCSPEndpoint' -Target $Ho -Endpoint ('http://{0}/ocsp' -f $Ho) -Status $St -StatusCode $Co -Confidence 'Confirmed' -Sources @('Cert:AIA:OCSP') -Message 'The OCSP responder returns an error to a valid OCSP request.'
                $inv = [pscustomobject]@{ EnterpriseCAs = @([pscustomobject]@{ Name = 'Example-Sub-CA'; DnsHostName = 'sub-ca01.corp.example.test' }) }
                $orig = ${function:Get-MspkiCaServiceState}
                try {
                    ${function:Get-MspkiCaServiceState} = { param($HostName, $TimeoutSeconds, $ServiceName) [void]$asked.Add(('{0}|{1}' -f $HostName, $ServiceName)); if ($null -eq $Sv) { [pscustomobject]@{ HostName = $HostName; Read = $false; State = ''; Detail = 'Access is denied' } } else { [pscustomobject]@{ HostName = $HostName; Read = $true; State = $Sv; Detail = '' } } }.GetNewClosure()
                    $null = Add-MspkiOcspServiceState -Findings @($f) -Inventory $inv -TimeoutSeconds 2 -SkipNetwork:$Sk
                }
                finally { ${function:Get-MspkiCaServiceState} = $orig }
                [pscustomobject]@{ Finding = $f; Asked = @($asked) }
            } $Status $Code $TargetHost $State ([bool]$Skip)
        }
    }
    It 'confirms the cause only when the service state was read as Stopped on the Enterprise CA host' {
        $r = & $script:OcspRun 'Fail' 'HTTP_500' 'sub-ca01.corp.example.test' 'Stopped'
        $r.Asked | Should -Be @('sub-ca01.corp.example.test|OCSPSvc')
        & $script:CausesOf $r.Finding | Should -Contain 'ocsp-service-stopped'
        ($r.Finding.Evidence -join ' ') | Should -Match 'OCSPSvc\) on sub-ca01\.corp\.example\.test: Stopped'
    }
    It 'names the running service and confirms nothing when the service runs (the case the audit saw)' {
        $r = & $script:OcspRun 'Fail' 'HTTP_500' 'sub-ca01.corp.example.test' 'Running'
        & $script:CausesOf $r.Finding | Should -BeNullOrEmpty
        ($r.Finding.Evidence -join ' ') | Should -Match ': Running'
    }
    It 'says the state could not be read for an account without rights, and confirms nothing' {
        $r = & $script:OcspRun 'Fail' 'SERVICE_FAILING' 'sub-ca01.corp.example.test' $null
        & $script:CausesOf $r.Finding | Should -BeNullOrEmpty
        ($r.Finding.Evidence -join ' ') | Should -Match 'could not be read with this account'
    }
    It 'asks nothing for a host that is not an Enterprise CA host, for a passing responder, or with -SkipNetwork' {
        (& $script:OcspRun 'Fail' 'HTTP_500' 'ocsp.corp.example.test' 'Stopped').Asked | Should -BeNullOrEmpty
        (& $script:OcspRun 'Pass' 'OK' 'sub-ca01.corp.example.test' 'Stopped').Asked | Should -BeNullOrEmpty
        (& $script:OcspRun 'Fail' 'HTTP_500' 'sub-ca01.corp.example.test' 'Stopped' -Skip).Asked | Should -BeNullOrEmpty
    }
    It 'the reader reads only CertSvc or OCSPSvc' {
        $p = (Get-Command -Module MspkiHealthCheck Get-MspkiCaServiceState -ErrorAction SilentlyContinue)
        if ($null -eq $p) { $p = & (Get-Module MspkiHealthCheck) { Get-Command Get-MspkiCaServiceState } }
        $v = $p.Parameters['ServiceName'].Attributes | Where-Object { $_ -is [System.Management.Automation.ValidateSetAttribute] }
        @($v.ValidValues | Sort-Object) | Should -Be @('CertSvc', 'OCSPSvc')
    }
    It 'the entry repairs ocsp-service-stopped, says FIX-6 and prints an undo' {
        $e = & $script:Entry 'RP-18'
        [string]$e.Repairs | Should -Be 'ocsp-service-stopped'
        (& $script:Repaired $e) | Should -Match 'FIX-6|FIX-8|NIGHT-3'
        [string]$e.Script | Should -Match "'Undo: "
        $t = & $script:Shape $e
        $t.Offerable | Should -BeTrue -Because (@($t.Missing) -join ', ')
    }
}

Describe 'The CA-side scripts that restart Certificate Services (RP-05, 06, 07, 08, 26, 36): AUDIT-6B A6B-11' {
    It '<Id> refuses when Certificate Services is not running, says so, backs up durably, prints an undo and repairs <Cause>' -ForEach @(
        @{ Id = 'RP-05'; Cause = 'ca-dcom-limits-missing-entry' }, @{ Id = 'RP-06'; Cause = 'ca-audit-filter-incomplete' }, @{ Id = 'RP-07'; Cause = 'ca-esc6-flag-set' },
        @{ Id = 'RP-08'; Cause = 'ca-esc11-not-enforced' }, @{ Id = 'RP-26'; Cause = 'ca-esc16-sid-extension-disabled' }, @{ Id = 'RP-36'; Cause = 'ca-kbr-flag-missing' }) {
        $e = & $script:Entry $Id
        [string]$e.Script | Should -Match "(\`$svc\.Status|\`$svcState) -ne 'Running'"  # NIGHT-3 (D45): the shared running check
        [string]$e.Script | Should -Match 'Certificate Services is not running'
        [string]$e.Safety | Should -Match 'not running'
        [string](& $script:Param $e 'BackupPath').Default | Should -Match '\$env:ProgramData'
        [string]$e.Script | Should -Match "'Undo: "
        [string]$e.Repairs | Should -Be $Cause
        & $script:StateOk $e
        $t = & $script:Shape $e
        $t.Offerable | Should -BeTrue -Because (@($t.Missing) -join ', ')
    }
    It '<_> refuses a CA whose active policy module is not the Microsoft default (it writes that module''s key)' -ForEach @('RP-07', 'RP-26', 'RP-36') {
        [string](& $script:Entry $_).Script | Should -Match 'is not the Microsoft default policy module'
    }
    It 'RP-06 reads the audit policy without depending on the display language, and says it replaces a chosen subset' {
        $e = & $script:Entry 'RP-06'
        [string]$e.Script | Should -Not -Match "-(eq|ne) 'Success and Failure'"
        [string]$e.Script | Should -Match 'Setting Value'
        [string]$e.Safety | Should -Match 'every CA event category'
    }
    It 'RP-05 repairs a cause the engine cannot confirm (needs an owner decision), so it is never offered' {
        $c = $script:Causes['ca-dcom-limits-missing-entry']
        $c.Confirmable | Should -BeFalse
        [string]$c.Needs | Should -Match 'does not read them today'
    }
}

Describe 'The engine confirms the CA-side causes where it read the value (D11, D23)' {
    BeforeAll {
        $script:Cfg2 = { param([hashtable]$Over = @{}) $o = [ordered]@{ CA = 'Example-Sub-CA'; HostName = 'sub-ca01.corp.example.test'; Outcome = 'Read'; Detail = ''; ActiveCa = 'Example-Sub-CA'
                AuditFilter = [int64]127; AuditFilterRead = $true; AuditFilterMissing = $false; InterfaceFlags = [int64]0x641; InterfaceFlagsRead = $true
                PolicyModule = 'CertificateAuthority_MicrosoftDefault.Policy'; EditFlags = [int64]0x11014e; EditFlagsRead = $true
                DisableExtensionList = @(); DisableExtensionListRead = $true; Security = (& $script:Sd $script:Dflt); SecurityRead = $true; ElapsedMs = 10 }
            foreach ($k in $Over.Keys) { $o[$k] = $Over[$k] }; [pscustomobject]$o }
        $script:Sd = { param([string]$Sddl) $raw = New-Object System.Security.AccessControl.RawSecurityDescriptor -ArgumentList $Sddl; $b = New-Object byte[] ($raw.BinaryLength); $raw.GetBinaryForm($b, 0); return , $b }
        $script:Dflt = 'O:BAG:BAD:(A;;0x200;;;AU)(A;;0x3;;;S-1-5-21-1-2-3-512)(A;;0x3;;;S-1-5-21-1-2-3-519)(A;;0x3;;;BA)'
        $script:Ca2 = [pscustomobject]@{ Name = 'Example-Sub-CA'; DnsHostName = 'sub-ca01.corp.example.test'; Config = 'sub-ca01.corp.example.test\Example-Sub-CA'; Properties = $null
            EnrollmentServers = @([pscustomobject]@{ Url = 'https://enroll.corp.example.test/Example-Sub-CA_CES_Certificate/service.svc/CES'; KeyBasedRenewal = $true }) }
        $script:All = { param($c) @(& (Get-Module MspkiHealthCheck) { param($a, $b) Test-MspkiCaConfiguration -CA $a -Configuration $b } $script:Ca2 $c) | ForEach-Object { & $script:CausesOf $_ } }
    }
    It 'a healthy CA confirms nothing' {
        @(& $script:All (& $script:Cfg2 @{ EditFlags = [int64](0x11014e -bor 0x04000000) })) | Should -BeNullOrEmpty
    }
    It 'confirms <Cause> when the value was read' -ForEach @(
        @{ Cause = 'ca-audit-filter-incomplete'; Over = @{ AuditFilter = [int64]0 } },
        @{ Cause = 'ca-audit-filter-incomplete'; Over = @{ AuditFilter = [int64]3 } },
        @{ Cause = 'ca-esc6-flag-set'; Over = @{ EditFlags = [int64](0x11014e -bor 0x40000 -bor 0x04000000) } },
        @{ Cause = 'ca-kbr-flag-missing'; Over = @{ EditFlags = [int64]0x11014e } },
        @{ Cause = 'ca-esc11-not-enforced'; Over = @{ InterfaceFlags = [int64]0x441 } },
        @{ Cause = 'ca-esc16-sid-extension-disabled'; Over = @{ DisableExtensionList = @('1.3.6.1.4.1.311.25.2') } }) {
        @(& $script:All (& $script:Cfg2 $Over)) | Should -Contain $Cause
    }
    It 'does not confirm a policy-module cause for another policy module (the scripts write the Microsoft default module''s key)' {
        @(& $script:All (& $script:Cfg2 @{ PolicyModule = 'Example.Policy'; EditFlags = [int64](0x11014e -bor 0x40000) })) | Should -Not -Contain 'ca-esc6-flag-set'
    }
}

Describe 'RP-22 (IIS double escaping for the delta CRL): AUDIT-6B A6B-20' {
    BeforeAll { $script:e22 = & $script:Entry 'RP-22' }
    It 'repairs only the confirmed cause, and stays under revision until another session verifies it' {
        [string]$script:e22.Repairs | Should -Be 'web-double-escaping-off'
        $script:Causes.ContainsKey('web-double-escaping-off') | Should -BeTrue
        & $script:StateOk $script:e22
        # FIX-7: RP-22 became Offerable by owner decision D29 after VERIFY-1.
        (& $script:Shape $script:e22).Offerable | Should -BeTrue
    }
    It 'acts only on an answer of 404, as its safety text says (A6B-20)' {
        $s = [string]$script:e22.Script
        $s | Should -Match '\$before\.Code -ne 404'
        $s | Should -Not -Match "if \(\`$before -eq 200\) \{[^}]*\}\s*\r?\n\`$cfg"
        [string]$script:e22.Safety | Should -Match 'answers 404'
    }
    It 'refuses the wrong target: an address outside the folder, a file that is missing (RP-20), another IIS substatus' {
        $s = [string]$script:e22.Script
        $s | Should -Match 'is not in the folder'
        $s | Should -Match 'Test-Path -LiteralPath \$file'
        $s | Should -Match "-ne '404\.11'"
        $s | Should -Match 'RP-20'
    }
    It 'prints an undo that turns exactly this setting back' {
        $s = [string]$script:e22.Script
        $s | Should -Match "'Undo: "
        $s | Should -Match '/allowDoubleEscaping:false'
        [string]$script:e22.HowToUndo | Should -Match 'Undo:'
    }
}

Describe 'RP-23 (the CA''s write right on the publication share): AUDIT-6B A6B-14' {
    BeforeAll { $script:e23 = & $script:Entry 'RP-23' }
    It 'repairs a cause the run cannot confirm yet, so it is never offered, and the gap is listed' {
        [string]$script:e23.Repairs | Should -Be 'crl-share-write-denied'
        $script:Causes['crl-share-write-denied'].Confirmable | Should -BeFalse
        [string]$script:Causes['crl-share-write-denied'].Needs | Should -Match 'reads neither of them today'
        [string]$script:e23.Proof.History | Should -Match 'FIX-6'
        (& $script:Shape $script:e23).Offerable | Should -BeTrue
    }
    It 'takes the account from the CA object in AD, never from the user (A6B-14)' {
        $s = [string]$script:e23.Script
        @($script:e23.Parameters | ForEach-Object { [string]$_.Name }) | Should -Not -Contain 'CaComputerAccount'
        $p = & $script:Param $script:e23 'CaName'
        $p | Should -Not -BeNullOrEmpty
        [string]$p.FillFrom.Field | Should -Be 'RelatedCA'
        $s | Should -Match 'CN=Enrollment Services,CN=Public Key Services'
        $s | Should -Match 'dNSHostName'
        $s | Should -Match 'objectSid'
        # Found in the lab: the naming context read as a property collection gave an invalid DN.
        $s | Should -Match "Properties\['configurationNamingContext'\]\[0\]"
    }
    It 'refuses the wrong target: another CA host, a deny entry, a CA that is not in AD' {
        $s = [string]$script:e23.Script
        $s | Should -Match 'is not the host of'
        $s | Should -Match "AccessControlType -eq 'Deny'"
        $s | Should -Match 'is not an Enterprise CA of this forest'
    }
    It 'prints an undo that works as written: the share right back as it was, the folder ACL restored on its parent' {
        $s = [string]$script:e23.Script
        $s | Should -Match "'Undo: "
        $s | Should -Match 'Split-Path -Parent'
        $s | Should -Match '/restore'
        $s | Should -Match 'Revoke-SmbShareAccess'
        [string]$script:e23.HowToUndo | Should -Match 'Undo:'
        [string]$script:e23.Script | Should -Match 'MSPKI-HealthCheck\\Backups\\'
    }
}

Describe 'RP-25 (empty the responder''s cache after a revocation): AUDIT-6B A6B-12' {
    BeforeAll { $script:e25 = & $script:Entry 'RP-25' }
    It 'repairs the cause the run confirms (F4-05), and stays under revision' {
        [string]$script:e25.Repairs | Should -Be 'ocsp-response-cache-stale'
        $script:Causes.ContainsKey('ocsp-response-cache-stale') | Should -BeTrue
        [string]$script:e25.Proof.History | Should -Match 'FIX-6'
        (& $script:Shape $script:e25).Offerable | Should -BeTrue
    }
    It 'reads no text output of a tool: the CRL and the addresses are read as DER, the same in every display language (A6B-12)' {
        $s = [string]$script:e25.Script
        $s.Substring($s.IndexOf('#>')) | Should -Not -Match 'certutil'   # the header may advise it to the reader; the code never runs it
        $s | Should -Not -Match '\.Format\(\$true\)'
        $s | Should -Match 'function Get-CrlSerials'
        $s | Should -Match 'function Get-ExtensionUris'
    }
    It 'checks the pool first and keeps its record where it survives' {
        $s = [string]$script:e25.Script
        $s | Should -Match '\.State -ne ''Started'''
        $s | Should -Match 'MSPKI-HealthCheck\\Backups\\RP-25-'
    }
}

Describe 'RP-29 (register the CES SPN): AUDIT-6B A6B-16' {
    BeforeAll { $script:e29 = & $script:Entry 'RP-29' }
    It 'repairs the confirmed missing SPN and has no removal branch (A6B-16: -RemoveFrom was never proven)' {
        [string]$script:e29.Repairs | Should -Be 'ces-spn-missing'
        [string]$script:e29.Proof.History | Should -Match 'FIX-6'
        (& $script:Shape $script:e29).Offerable | Should -BeTrue
        @($script:e29.Parameters | ForEach-Object { [string]$_.Name }) | Should -Not -Contain 'RemoveFrom'
        $s = [string]$script:e29.Script
        $s | Should -Not -Match 'RemoveFrom'
        $s | Should -Not -Match '(?m)^(?!\$undo = ).*Properties\[''servicePrincipalName''\]\.Remove\('   # only the printed undo removes the name it added
        [string]$script:e29.RiskLevel | Should -Not -Match 'removed'
    }
    It 'refuses a name another account holds (a duplicate is for a person to resolve), and prints an undo' {
        $s = [string]$script:e29.Script
        $s | Should -Match 'is already held by'
        $s | Should -Match "[""']Undo: "
        $s | Should -Match 'MSPKI-HealthCheck\\Backups\\RP-29-'
        [string]$script:e29.HowToUndo | Should -Match 'Undo:'
    }
}

Describe 'RP-30, RP-31, RP-35 (the CES account and a template publication): AUDIT-6B A6B-15' {
    It 'labels the risk as the audit asked, prints an undo and keeps the backup under ProgramData' {
        $e30 = & $script:Entry 'RP-30'; $e31 = & $script:Entry 'RP-31'; $e35 = & $script:Entry 'RP-35'
        [string]$e30.RiskLevel | Should -Match '^High: with -AnyProtocol'
        [string]$e31.RiskLevel | Should -Match '^Medium: .*disabled on purpose'
        [string]$e35.RiskLevel | Should -Match '^Medium: '
        foreach ($e in @($e30, $e31, $e35)) {
            [string]$e.Script | Should -Match '"Undo: '
            [string]$e.Script | Should -Match 'MSPKI-HealthCheck\\Backups\\'
            [string]$e.HowToUndo | Should -Match 'Undo:'
            (& $script:Repaired $e) | Should -Match 'FIX-6|FIX-8|NIGHT-3'
            (& $script:Shape $e).Offerable | Should -BeTrue
        }
    }
    It 'gives RP-30 and RP-31 causes the run cannot confirm yet, and RP-35 the confirmed one' {
        [string](& $script:Entry 'RP-30').Repairs | Should -Be 'ces-delegation-missing'
        [string](& $script:Entry 'RP-31').Repairs | Should -Be 'ces-account-disabled'
        [string](& $script:Entry 'RP-35').Repairs | Should -Be 'template-unpublished-in-use'
        $script:Causes['ces-delegation-missing'].Confirmable | Should -BeFalse
        $script:Causes['ces-account-disabled'].Confirmable | Should -BeFalse
        $script:Causes['template-unpublished-in-use'].ContainsKey('Confirmable') | Should -BeFalse
    }
    It 'RP-30 refuses a CA host that no Enrollment Services object names, and escapes the account name in its filter' {
        $s = [string](& $script:Entry 'RP-30').Script
        $s | Should -Match 'CN=Enrollment Services,CN=Public Key Services'
        $s | Should -Match 'is not the host of an Enterprise CA of this forest'
        # FIX-8 (VERIFY-1 V1-09): the full RFC 4515 escape (backslash first, then *, (, ) and NUL).
        $s | Should -Match ([regex]::Escape("('(sAMAccountName={0})' -f ([string]`$ServiceAccount).Replace('\', '\5c').Replace('*', '\2a').Replace('(', '\28').Replace(')', '\29').Replace([string][char]0, '\00'))"))
        $s | Should -Match ([regex]::Escape("('(dNSHostName={0})' -f ([string]`$fq).Replace('\', '\5c')"))
    }
    It 'RP-35 refuses a template that matches a risk pattern (ESC1, ESC2, ESC3) unless approval or a signature is needed' {
        $s = [string](& $script:Entry 'RP-35').Script
        $s | Should -Match "msPKI-Certificate-Name-Flag"
        $s | Should -Match 'ESC1'; $s | Should -Match 'ESC2'; $s | Should -Match 'ESC3'
        $s | Should -Match "matches a risk pattern"
        $s | Should -Match '\(\$enrollFlag -band 2\) -eq 0 -and \$ra -eq 0'
    }
}

Describe 'FIX-6: no script text carries a stray regex group reference (found in this session: an edit left "$1" for a line)' {
    It 'has no line that is only $1 and no "($1 " in any script' {
        foreach ($e in $script:Catalog) { [string]$e.Script | Should -Not -Match '(?m)^\s*\$1\s*$' -Because $e.Id; [string]$e.Script | Should -Not -Match '\(\$1 ' -Because $e.Id }
    }
}

Describe 'RP-32 (the TLS certificate of the enrollment web services): AUDIT-6B A6B-12' {
    BeforeAll { $script:e32 = & $script:Entry 'RP-32' }
    It 'reads names, key and chain with in-box .NET, never text of a tool' {
        $s = [string]$script:e32.Script
        $s | Should -Not -Match 'certutil'
        $s | Should -Not -Match '\.Format\(\$false\)'
        $s | Should -Not -Match 'PrivateKey'
        $s | Should -Match 'key is proven by the binding'
        $s | Should -Match 'Test-Certificate -Cert \$Cert -Policy SSL'
    }
    It 'puts the old binding back when the change or the check fails, and prints an undo' {
        $s = [string]$script:e32.Script
        $s | Should -Match '\$rollback = \{'
        $s | Should -Match 'catch \{ & \$rollback'
        $s | Should -Match 'if \(\$bad -gt 0\) \{ & \$rollback'
        $s | Should -Match '"Undo: '
        [string]$script:e32.Repairs | Should -Be 'enrollment-web-tls-certificate-wrong'
        (& $script:Shape $script:e32).Offerable | Should -BeTrue
    }
}

Describe 'RP-38, RP-39, RP-40 (leftover objects of a retired CA): AUDIT-6B A6B-01, A6B-20, A6B-50a' {
    It 'repairs ca-host-retired, a Retirement cause, and stays a Removal entry' {
        foreach ($id in 'RP-38', 'RP-39', 'RP-40') {
            $e = & $script:Entry $id
            [string]$e.Repairs | Should -Be 'ca-host-retired' -Because $id
            [string]$e.Class | Should -Be 'Removal' -Because $id
            $script:Causes['ca-host-retired'].Class | Should -Be 'Retirement'
            (& $script:Shape $e).Offerable | Should -BeTrue -Because $id
        }
    }
    It 'proves retirement in itself from the domain''s DNS servers and the directory, never from this computer''s lookup or a port' {
        foreach ($id in 'RP-38', 'RP-39', 'RP-40') {
            $s = [string](& $script:Entry $id).Script
            $s | Should -Match 'function Get-RetirementProof' -Because $id
            $s | Should -Match 'NativeErrorCode -eq 9003' -Because $id
            $s | Should -Match "Resolve-DnsName -Name \`$h -Type A -Server \`$dc -DnsOnly -NoHostsFile" -Because $id
            $s | Should -Match "GC://" -Because $id
            $s | Should -Match 'the search sees computer accounts' -Because $id
            $s | Should -Not -Match 'GetHostEntry|BeginConnect|Test-CaHostAnswers|TimeoutSeconds' -Because $id
            $s | Should -Match 'if \(-not \$proof\.Proven\) \{ (throw|Exit-Result 1)' -Because $id  # NIGHT-3 (F11-2): a refusal ends with exit code 1
            $s | Should -Match 'Remove the Enrollment Services object last' -Because $id
        }
    }
    It 'writes every value to files, prints an undo that re-creates the object, and keeps the backup under ProgramData' {
        foreach ($id in 'RP-38', 'RP-39', 'RP-40') {
            $e = & $script:Entry $id; $s = [string]$e.Script
            # FIX-15 (D60, C3-04): the undo re-creates every object it removed from the backup file, every value and the security descriptor.
            $s | Should -Match '"Undo: foreach \(`\$r in @\(Import-Clixml -LiteralPath ''\{0\}''\)\) \{\{ if \(\[adsi\]::Exists\(`\$r\.Path\)\)' -Because $id
            $s | Should -Match 'MSPKI-HealthCheck\\Backups\\RP-' -Because $id
            [string]$e.HowToUndo | Should -Match 'Undo:' -Because $id
        }
        # FIX-15: every value of the object is kept (the base and delta CRL among them), not a fixed list of byte attributes.
        [string](& $script:Entry 'RP-39').Script | Should -Match 'foreach \(\$n in @\(\$Entry\.Properties\.PropertyNames'
        [string](& $script:Entry 'RP-39').Script | Should -Match 'is not the container of the host'
        [string](& $script:Entry 'RP-38').Script | Should -Match 'NoValidCertificateLeft'
        [string](& $script:Entry 'RP-40').Script | Should -Not -Match '\$aia'
    }
}

Describe 'FIX-6 Part B: RP-33, RP-37, RP-41 rebuilt with a positive proof of retirement (A6B-01, A6B-02, A6B-03)' {
    It 'RP-33 is withdrawn; RP-37 and RP-41 are offered since their directory cycle (D107); each repairs a Retirement cause' {
        foreach ($id in 'RP-33', 'RP-37', 'RP-41') {
            $e = & $script:Entry $id
            [string]$e.State | Should -Be $(if ($id -eq 'RP-33') { 'Withdrawn' } else { 'Offerable' }) -Because $id
            [string]$e.Class | Should -Be 'Removal' -Because $id
            $script:Causes[[string]$e.Repairs].Class | Should -Be 'Retirement' -Because $id
            [string]$e.Proof.History | Should -Match 'Rebuilt in FIX-6 \(Part B\)' -Because $id
        }
        [string](& $script:Entry 'RP-33').Repairs | Should -Be 'ces-host-retired'
        $script:Causes['ces-host-retired'].Confirmable | Should -BeFalse
    }
    It 'prove retirement in themselves and never test reachability from this computer' {
        foreach ($id in 'RP-33', 'RP-37', 'RP-41') {
            $s = [string](& $script:Entry $id).Script
            $s | Should -Match 'function Get-RetirementProof' -Because $id
            $s | Should -Match 'if \(-not \$proof\.Proven\) \{ (throw|Exit-Result 1)' -Because $id  # NIGHT-3 (F11-2): a refusal ends with exit code 1
            $s | Should -Not -Match 'GetHostEntry|BeginConnect|Test-CaHostAnswers|TimeoutSeconds' -Because $id
            $s | Should -Match '"Undo: ' -Because $id
            $s | Should -Match 'MSPKI-HealthCheck\\Backups\\' -Because $id
        }
    }
    It 'RP-41 refuses a certificate that no Enterprise CA object holds, and a valid one without the switch; RP-37 restores the access list' {
        $s = [string](& $script:Entry 'RP-41').Script
        $s | Should -Match 'belongs to no Enterprise CA object of this forest, so nothing proves'
        $s | Should -Match '-not \$NoValidCertificateLeft'
        [string](& $script:Entry 'RP-37').Script | Should -Match ('SetSecurityDescriptorSddlForm\(\[IO\.File\]::ReadAllText\(''\{3\}''\), ''Access''\)' + '|psbase\.ObjectSecurity\.SetSecurityDescriptorSddlForm\(`?\$r\.Sddl, `?\$r\.Sections\)')  # NIGHT-3 (F15-2, D60): the whole security descriptor from the backup record
    }
}

Describe 'RP-44 (local DNS view): AUDIT-6B A6B-13' {
    It 'changes nothing in the precheck, removes only a rule whose servers answer differently, refuses DNSSEC or DirectAccess rules' {
        $s = [string](& $script:Entry 'RP-44').Script
        $pre = $s.Substring($s.IndexOf('# 1. Precheck'), $s.IndexOf('# 2. Backup') - $s.IndexOf('# 1. Precheck'))
        $pre | Should -Not -Match 'Clear-DnsClientCache\s*$|^\s*Clear-DnsClientCache' 
        @([regex]::Matches($pre, '(?m)^\s*Clear-DnsClientCache')).Count | Should -Be 0
        $s | Should -Match 'DnsSecEnabled -or \$r\.DirectAccessEnabled'
        $s | Should -Match 'foreach \(\$r in \$wrong\) \{ Remove-DnsClientNrptRule'
        $s | Should -Match 'Export-Clixml'
        # @($null).Count is 1: a rule without DirectAccess servers must not count as special.
        $s | Should -Not -Match '@\(\$r\.DirectAccessDnsServers\)\.Count'
        $s | Should -Match "'Undo: ' \+"
        [string](& $script:Entry 'RP-44').Repairs | Should -Be 'local-nrpt-rule-wrong'
        $script:Causes['local-nrpt-rule-wrong'].Confirmable | Should -BeFalse
    }
}
