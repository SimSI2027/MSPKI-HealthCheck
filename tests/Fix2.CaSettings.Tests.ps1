# FIX-2 B1 (N1-10, owner decision D11): CA-side settings read-only on the CA host: auditing, ESC6, ESC7, ESC11, ESC16, and a distinct
# "needs rights" when the account may not read them. Each test failed on the old behaviour (red: nothing was read or reported), then the
# code was added (green). Fixed, awaiting independent verification.
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:diag = { param($f) InModuleScope MspkiHealthCheck -Parameters @{ F = $f } { param($F) Get-MspkiFindingDiagnosis -Finding $F } }
    $script:sd = {
        param([string]$Sddl)
        $raw = New-Object System.Security.AccessControl.RawSecurityDescriptor -ArgumentList $Sddl
        $b = New-Object byte[] ($raw.BinaryLength); $raw.GetBinaryForm($b, 0); return , $b
    }
    # Default Enterprise CA permissions: Authenticated Users enroll; Administrators, Domain Admins, Enterprise Admins manage.
    $script:defaultSddl = 'O:BAG:BAD:(A;;0x200;;;AU)(A;;0x3;;;S-1-5-21-1-2-3-512)(A;;0x3;;;S-1-5-21-1-2-3-519)(A;;0x3;;;BA)'
    $script:ca = [pscustomobject]@{ Name = 'Example-Sub-CA'; DnsHostName = 'sub-ca01.corp.example.test'; Config = 'sub-ca01.corp.example.test\Example-Sub-CA'; Properties = $null }
    $script:cfg = {
        param([hashtable]$Over = @{})
        $o = [ordered]@{ CA = 'Example-Sub-CA'; HostName = 'sub-ca01.corp.example.test'; Outcome = 'Read'; Detail = ''; ActiveCa = 'Example-Sub-CA'
            AuditFilter = [int64]127; AuditFilterRead = $true; AuditFilterMissing = $false; InterfaceFlags = [int64]0x641; InterfaceFlagsRead = $true
            PolicyModule = 'CertificateAuthority_MicrosoftDefault.Policy'; EditFlags = [int64]0x11014e; EditFlagsRead = $true
            DisableExtensionList = @(); DisableExtensionListRead = $true; Security = (& $script:sd $script:defaultSddl); SecurityRead = $true; ElapsedMs = 10 }
        foreach ($k in $Over.Keys) { $o[$k] = $Over[$k] }
        return [pscustomobject]$o
    }
    $script:judge = { param($c) @(InModuleScope MspkiHealthCheck -Parameters @{ CA = $script:ca; C = $c } { param($CA, $C) Test-MspkiCaConfiguration -CA $CA -Configuration $C }) }
}

Describe 'FIX-2 B1: CA-side settings are judged when read' {
    It 'a healthy CA gives one Pass that names every clean check (FIX-15, D62: auditing is its own "Partly checked" finding)' {
        $f = @(& $script:judge (& $script:cfg))
        $f.Count | Should -Be 2
        $f = @($f | Where-Object { $_.Status -eq 'Pass' })
        $f.Count | Should -Be 1
        $f[0].Confidence | Should -Be 'Confirmed'
        $f[0].Message | Should -Not -Match 'CA auditing'
        $f[0].Message | Should -Match 'ESC6'; $f[0].Message | Should -Match 'ESC7'; $f[0].Message | Should -Match 'ESC11'; $f[0].Message | Should -Match 'ESC16'
        @($f[0].Sources) | Should -Contain 'CAHost:WMI:StdRegProv'
    }
    It 'FIX-6 (AUDIT-6B A6B-25), FIX-15 (D62): the auditing result says the Windows audit policy was not read, and the evidence says how to check it' {
        $f = @(& $script:judge (& $script:cfg) | Where-Object { $_.Message -match 'CA auditing' })
        $f[0].Message | Should -Match '^Partly checked: CA auditing'; $f[0].Message | Should -Match 'not read: the Windows audit policy'
        ($f[0].Evidence -join "`n") | Should -Match 'auditpol'
    }
    It 'FIX-6 (AUDIT-6B A6B-39): an audit filter that could not be read is "not judged", never "auditing is off"' {
        $f = @(& $script:judge (& $script:cfg @{ AuditFilter = $null; AuditFilterRead = $false; AuditFilterMissing = $false }))
        @($f | Where-Object { $_.Message -match 'auditing is off' }).Count | Should -Be 0
        $n = @($f | Where-Object { $_.StatusCode -eq 'NOT_TESTED' })
        $n.Count | Should -Be 1
        $n[0].Message | Should -Match 'was not judged: its audit filter could not be read'
        (& $script:diag $n[0]).Topic | Should -Be 'CA_AUDIT_NOT_READ'
        @($n[0].ConfirmedCauses | Where-Object { $_ }).Count | Should -Be 0
    }
    It 'FIX-6 (AUDIT-6B A6B-48): settings not read because the CA host name does not resolve rank the name first, not WinRM' {
        $f = New-MspkiFinding -Stage 'Analysis' -Category 'CA' -Target 'Example-Old-CA' -Status 'Skipped' -StatusCode 'NOT_TESTED' -Confidence 'Unknown' -Sources @('CAHost:WMI:StdRegProv') -Scope 'Local' `
            -Message 'The CA-side settings of Example-Old-CA could not be read: its name old-ca01.corp.example.test does not resolve.'
        $d = & $script:diag $f
        $d.Topic | Should -Be 'CA_SETTINGS_NOT_READ'
        @($d.Causes)[0].Id | Should -Be 'name-or-kerberos'
    }
    It 'auditing off (no audit filter) is a Warning with its own topic (N1-10)' {
        $f = @(& $script:judge (& $script:cfg @{ AuditFilter = $null; AuditFilterRead = $false; AuditFilterMissing = $true }))
        $a = @($f | Where-Object { $_.StatusCode -eq 'NOT_CONFIGURED' })
        $a.Count | Should -Be 1
        $a[0].Status | Should -Be 'Warning'
        $a[0].Message | Should -Match '^CA auditing is off on Example-Sub-CA'
        (& $script:diag $a[0]).Topic | Should -Be 'CA_AUDIT_OFF'
        (& $script:diag $a[0]).Causes[0].Id | Should -Be 'never-enabled'
    }
    It 'partial auditing names the categories that are not audited' {
        $f = @(& $script:judge (& $script:cfg @{ AuditFilter = [int64]0x3B }))
        $a = @($f | Where-Object { $_.StatusCode -eq 'NOT_CONFIGURED' })[0]
        $a.Severity | Should -Be 'Low'
        $a.Message | Should -Match 'certificate requests and issuance'
        $a.Message | Should -Match 'changes to CA configuration'
        (& $script:diag $a).Causes[0].Id | Should -Be 'reduced-for-volume'
    }
    It 'the ESC6 flag is a Fail with the ESC6 topic' {
        $f = @(& $script:judge (& $script:cfg @{ EditFlags = [int64](0x11014e -bor 0x40000) }))
        $e = @($f | Where-Object { $_.Message -match 'ESC6\.' })
        $e.Count | Should -Be 1
        $e[0].Status | Should -Be 'Fail'; $e[0].Severity | Should -Be 'High'; $e[0].StatusCode | Should -Be 'CONFIG_RISK'
        (& $script:diag $e[0]).Topic | Should -Be 'ESC6'
    }
    It 'requests over RPC without required encryption is an ESC11 Warning' {
        $f = @(& $script:judge (& $script:cfg @{ InterfaceFlags = [int64]0x441 }))
        $e = @($f | Where-Object { $_.Message -match 'ESC11\.' })
        $e.Count | Should -Be 1
        $e[0].Status | Should -Be 'Warning'
        (& $script:diag $e[0]).Topic | Should -Be 'ESC11'
    }
    It 'the SID extension in the disabled list is an ESC16 Warning' {
        $f = @(& $script:judge (& $script:cfg @{ DisableExtensionList = @('1.3.6.1.4.1.311.25.2') }))
        $e = @($f | Where-Object { $_.Message -match 'ESC16\.' })
        $e.Count | Should -Be 1
        (& $script:diag $e[0]).Topic | Should -Be 'ESC16'
    }
    It 'a broad group with Manage CA is an ESC7 Fail' {
        $f = @(& $script:judge (& $script:cfg @{ Security = (& $script:sd ($script:defaultSddl + '(A;;0x1;;;AU)')) }))
        $e = @($f | Where-Object { $_.Message -match '^Broad groups hold CA management rights' })
        $e.Count | Should -Be 1
        $e[0].Status | Should -Be 'Fail'
        $e[0].Message | Should -Match 'Authenticated Users'
        (& $script:diag $e[0]).Topic | Should -Be 'ESC7'
        (& $script:diag $e[0]).Causes[0].Id | Should -Be 'wide-ca-acl'
    }
    It 'a non-default group with Manage CA is an ESC7 Warning for review (the NIGHT-1 inject: an empty test group)' {
        $f = @(& $script:judge (& $script:cfg @{ Security = (& $script:sd ($script:defaultSddl + '(A;;0x1;;;S-1-5-21-1-2-3-4242)')) }))
        $e = @($f | Where-Object { $_.Message -match 'hold Manage CA' })
        $e.Count | Should -Be 1
        $e[0].Status | Should -Be 'Warning'; $e[0].Severity | Should -Be 'ReviewRequired'
        $e[0].Message | Should -Match 'S-1-5-21-1-2-3-4242|4242'
        @($f | Where-Object { $_.Status -eq 'Pass' })[0].Message | Should -Not -Match 'ESC7'
    }
    It 'ranks the leftover cause first only when the evidence names a test-like principal; otherwise no cause is "Most likely" (B5 rule)' {
        InModuleScope MspkiHealthCheck { Reset-MspkiSidCache }
        $n = @{ Sid = 'S-1-5-21-1-2-3-4243'; Name = 'CORP\TEST-CAManagers' }
        $f = InModuleScope MspkiHealthCheck -Parameters @{ CA = $script:ca; C = (& $script:cfg @{ Security = (& $script:sd ($script:defaultSddl + '(A;;0x1;;;S-1-5-21-1-2-3-4243)')) }) } {
            param($CA, $C)
            Mock Resolve-MspkiSid { if ($Sid -eq 'S-1-5-21-1-2-3-4243') { 'CORP\TEST-CAManagers' } else { 'CORP\Other' } }
            @(Test-MspkiCaConfiguration -CA $CA -Configuration $C)
        }
        $e = @($f | Where-Object { $_.Message -match 'hold Manage CA' })[0]
        $d = & $script:diag $e
        @($d.Causes)[0].Id | Should -Be 'test-or-leftover'
        $f2 = InModuleScope MspkiHealthCheck -Parameters @{ CA = $script:ca; C = (& $script:cfg @{ Security = (& $script:sd ($script:defaultSddl + '(A;;0x1;;;S-1-5-21-1-2-3-4244)')) }) } {
            param($CA, $C)
            Mock Resolve-MspkiSid { 'CORP\PKI-Delegates' }
            @(Test-MspkiCaConfiguration -CA $CA -Configuration $C)
        }
        $d2 = & $script:diag (@($f2 | Where-Object { $_.Message -match 'hold Manage CA' })[0])
        @($d2.Causes | Where-Object { $_.Likelihood -eq 'Most likely' }).Count | Should -Be 0
    }
    It 'a delegated certificate manager only is Information for review, not a warning' {
        $f = @(& $script:judge (& $script:cfg @{ Security = (& $script:sd ($script:defaultSddl + '(A;;0x2;;;S-1-5-21-1-2-3-1119)')) }))
        $e = @($f | Where-Object { $_.Message -match 'Delegated certificate managers' })
        $e.Count | Should -Be 1
        $e[0].Status | Should -Be 'Information'
    }
}

Describe 'FIX-2 B1: without the rights the result is "needs rights", never a pass and never silence' {
    It 'a refused account gives one Skipped PERMISSION_DENIED "Needs rights" finding with its own topic' {
        $f = @(& $script:judge (& $script:cfg @{ Outcome = 'Denied'; Detail = 'Access is denied.' }))
        $f.Count | Should -Be 1
        $f[0].Status | Should -Be 'Skipped'; $f[0].StatusCode | Should -Be 'PERMISSION_DENIED'
        $f[0].Message | Should -Match '^Needs rights: the CA-side settings of Example-Sub-CA'
        @($f | Where-Object { $_.Status -eq 'Pass' }).Count | Should -Be 0
        (& $script:diag $f[0]).Topic | Should -Be 'CA_SETTINGS_NEEDS_RIGHTS'
        # Owner decision D19 (FIX-5 B1): an admin-only check that needs rights does not decide the exit code (was 6).
        InModuleScope MspkiHealthCheck -Parameters @{ F = $f } { param($F) Get-MspkiExitCode -Findings $F } | Should -Be 0
    }
    It 'no answer from remote management is NOT_TESTED with its own topic' {
        $f = @(& $script:judge (& $script:cfg @{ Outcome = 'NoAnswer'; Detail = 'no answer within 30 s' }))
        $f.Count | Should -Be 1
        $f[0].StatusCode | Should -Be 'NOT_TESTED'
        (& $script:diag $f[0]).Topic | Should -Be 'CA_SETTINGS_NOT_READ'
    }
    It 'a host without that CA configuration is a mismatch with the existing topic' {
        $f = @(& $script:judge (& $script:cfg @{ Outcome = 'NoCaKey'; ActiveCa = 'Other-CA' }))
        $f[0].StatusCode | Should -Be 'CONFIG_MISMATCH'
        (& $script:diag $f[0]).Topic | Should -Be 'CA_NAME_NOT_ON_HOST'
    }
    It 'a standard user''s "needs rights" is an expected gap in the window, not "needs review"' {
        $f = @(& $script:judge (& $script:cfg @{ Outcome = 'Denied'; Detail = 'Access is denied.' }))
        . (Join-Path $script:RepoRoot 'src\Gui\GuiModel.ps1')
        Test-MspkiGuiExpectedGap -Finding $f[0] | Should -BeTrue
    }
}

Describe 'FIX-2 B1: the reader' {
    It 'with -SkipNetwork contacts nothing' {
        InModuleScope MspkiHealthCheck -Parameters @{ CA = $script:ca } {
            param($CA)
            Mock Invoke-MspkiTimeLimitedScript { throw 'must not be called' }
            $r = Get-MspkiCaConfiguration -CA $CA -SkipNetwork
            $r.Outcome | Should -Be 'Skipped'
            Should -Invoke Invoke-MspkiTimeLimitedScript -Times 0
        }
    }
    It 'maps the reader''s answer and contacts only the host named by the Enrollment Services object' {
        InModuleScope MspkiHealthCheck -Parameters @{ CA = $script:ca } {
            param($CA)
            Reset-MspkiProbeCache
            Mock Invoke-MspkiTimeLimitedScript {
                $script:seenHost = $ArgumentList[0]
                [pscustomobject]@{ Completed = $true; TimedOut = $false; ElapsedMs = 5; Errors = @()
                    Output = @(@{ Outcome = 'Read'; Detail = ''; ActiveCa = 'Example-Sub-CA'; KeyFound = $true
                            Values = @{ AuditFilterRead = $false; AuditFilterMissing = $true; InterfaceFlagsRead = $true; InterfaceFlags = [int64]0x641; PolicyModule = 'P'; EditFlagsRead = $true; EditFlags = [int64]0x40000; DisableExtensionListRead = $true; DisableExtensionList = @(); SecurityRead = $false } }) }
            }
            $r = Get-MspkiCaConfiguration -CA $CA
            $script:seenHost | Should -Be 'sub-ca01.corp.example.test'
            $r.Outcome | Should -Be 'Read'
            $r.EditFlags | Should -Be 0x40000
            $r.AuditFilterMissing | Should -BeTrue
        }
    }
    It 'uses only the read methods of the WMI registry provider, and never the Remote Registry service' {
        $text = [IO.File]::ReadAllText((Join-Path $script:RepoRoot 'src\Discovery\CAConfiguration.ps1'))
        $methods = @([regex]::Matches($text, "'(Get|Set|Create|Delete|Enum)[A-Za-z]*Value'|'(CreateKey|DeleteKey|SetSecurityDescriptor)'") | ForEach-Object { $_.Value.Trim("'") } | Select-Object -Unique)
        @($methods | Where-Object { $_ -notmatch '^Get(DWORD|String|Binary|MultiString)Value$' }) | Should -BeNullOrEmpty
        $all = (Get-ChildItem (Join-Path $script:RepoRoot 'src') -Recurse -Filter *.ps1 | ForEach-Object { [IO.File]::ReadAllText($_.FullName) }) -join "`n"
        $all | Should -Not -Match 'OpenRemoteBaseKey'
        $all | Should -Not -Match 'Invoke-Command\s'
    }
}

Describe 'FIX-2 B1: coverage lists the CA-side settings as a check' {
    It 'is Refused for a refused account and Ran when read; an old results file keeps the "not covered" line' {
        $deny = & $script:judge (& $script:cfg @{ Outcome = 'Denied'; Detail = 'Access is denied.' })
        $read = & $script:judge (& $script:cfg)
        $inv = [pscustomobject]@{ EnterpriseCAs = @($script:ca); AdRead = $true }
        $cov = { param($fs) InModuleScope MspkiHealthCheck -Parameters @{ Fs = $fs; I = $inv } { param($Fs, $I) Get-MspkiRunCoverage -Findings $Fs -Inventory $I } }
        $c1 = & $cov $deny
        # FINISH-1 B2 (AUDIT-6A A6A-04): the check is filed under the area that scores its findings (category CA: "CA hierarchy").
        $s1 = @($c1.Areas | Where-Object { $_.Key -eq 'Hierarchy' })[0]
        @($s1.Checks | Where-Object { $_.Id -eq 'security.caside' })[0].State | Should -Be 'Refused'
        $c2 = & $cov $read
        @(@($c2.Areas | Where-Object { $_.Key -eq 'Hierarchy' })[0].Checks | Where-Object { $_.Id -eq 'security.caside' })[0].State | Should -Be 'Ran'
        $c3 = & $cov @()
        $s3 = @($c3.Areas | Where-Object { $_.Key -eq 'Hierarchy' })[0]
        @($s3.Checks | Where-Object { $_.Id -eq 'security.caside' }).Count | Should -Be 0
        @($s3.Beyond | Where-Object { $_.Short -match 'CA-side settings' }).Count | Should -Be 1
    }
}
