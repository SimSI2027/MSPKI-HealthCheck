# FIX-5 B1 (owner decision D19, 2026-12-01): a check that only an administrator can complete (the CA-side settings read on a CA host,
# the CA database reads) is reported as "needs rights", but it does not by itself make the run "incomplete" (5) or "permissions" (6).
# Those codes are for checks a normal domain user is expected to complete and could not. Precedence: 4 > 6 > 5 > 3 > 2 > 0.
# Before D19 a normal user ALWAYS got 6, because the CA-side settings need remote management rights on the CA hosts.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:Exit = { param([object[]]$F, [switch]$Incomplete) InModuleScope MspkiHealthCheck -Parameters @{ F = $F; I = [bool]$Incomplete } { param($F, $I) Get-MspkiExitCode -Findings $F -Incomplete:$I } }
    $script:Info = { param([int]$C, [object[]]$F) InModuleScope MspkiHealthCheck -Parameters @{ C = $C; F = $F } { param($C, $F) Get-MspkiExitCodeInfo -Code $C -Findings $F } }
    $script:Mk = {
        param([string]$Status, [string]$Code, [string[]]$Sources = @('t'), [string]$Category = 'CA')
        New-MspkiFinding -Category $Category -Target 'Example-Sub-CA' -Status $Status -StatusCode $Code -Sources $Sources -Message 'm'
    }
    $script:Pass = { & $script:Mk 'Pass' 'OK' }
    $script:Warn = { & $script:Mk 'Warning' 'CONFIG_RISK' }
    $script:Fail = { & $script:Mk 'Fail' 'HTTP_404' }
    $script:InfoF = { & $script:Mk 'Information' 'NOT_CONFIGURED' }
    $script:NotTested = { & $script:Mk 'Skipped' 'NOT_TESTED' }
    # The CA-side settings: the CA host refused WinRM (the shape src/Analyzers/CAConfiguration.ps1 writes for a normal user).
    $script:CaSideDenied = { & $script:Mk 'Skipped' 'PERMISSION_DENIED' @('AD:EnrollmentServices', 'CAHost:WMI:StdRegProv') }
    # The CA database (issued certificates, NDES evidence): read permission on the CA is for CA administrators and certificate managers.
    $script:DbDenied = { & $script:Mk 'Skipped' 'PERMISSION_DENIED' @('CA:CertificateAuthority.View') }
    # A check a normal user is expected to complete: the CA's own properties through the request interface (DCOM), refused.
    $script:UserDenied = { & $script:Mk 'Skipped' 'PERMISSION_DENIED' @('AD:EnrollmentServices', 'CA:ICertRequest2.GetCAProperty') }
}

Describe 'D19: admin-only checks do not decide the exit code' {
    It 'a normal-user run whose only refusal is the CA-side settings exits 3 with warnings (was 6)' {
        & $script:Exit @((& $script:Pass), (& $script:Warn), (& $script:CaSideDenied)) | Should -Be 3
    }
    It 'a CA database read refused does not make the run "permissions" either' {
        & $script:Exit @((& $script:Pass), (& $script:Warn), (& $script:DbDenied)) | Should -Be 3
    }
    It 'with nothing else to say, admin-only refusals leave 0 (passed)' {
        & $script:Exit @((& $script:Pass), (& $script:CaSideDenied), (& $script:DbDenied)) | Should -Be 0
    }
    It 'an Information finding still gives 2 next to an admin-only refusal' {
        & $script:Exit @((& $script:Pass), (& $script:InfoF), (& $script:CaSideDenied)) | Should -Be 2
    }
}

Describe 'D19: the full precedence 4 > 6 > 5 > 3 > 2 > 0' {
    It '4 beats everything' {
        & $script:Exit @((& $script:Fail), (& $script:UserDenied), (& $script:NotTested), (& $script:Warn), (& $script:CaSideDenied)) -Incomplete | Should -Be 4
    }
    It '6 for a check a normal user is expected to complete and was refused, also with admin-only refusals present' {
        & $script:Exit @((& $script:UserDenied), (& $script:CaSideDenied), (& $script:Warn)) | Should -Be 6
    }
    It '6 beats 5' {
        & $script:Exit @((& $script:UserDenied), (& $script:NotTested)) | Should -Be 6
        & $script:Exit @((& $script:UserDenied)) -Incomplete | Should -Be 6
    }
    It '5 beats 3, and an admin-only refusal does not lift 5 to 6' {
        & $script:Exit @((& $script:NotTested), (& $script:Warn), (& $script:CaSideDenied)) | Should -Be 5
        & $script:Exit @((& $script:Warn), (& $script:CaSideDenied)) -Incomplete | Should -Be 5
    }
    It '3 beats 2, 2 beats 0' {
        & $script:Exit @((& $script:Warn), (& $script:InfoF)) | Should -Be 3
        & $script:Exit @((& $script:InfoF), (& $script:Pass)) | Should -Be 2
        & $script:Exit @((& $script:Pass)) | Should -Be 0
    }
    It 'FIX-6 (AUDIT-6B A6B-27, D19, D27): a CA-side read that got no answer does not make the run incomplete; the note counts it' {
        # Remote management of CA hosts is commonly closed from a workstation; a check a normal user could never complete must not hide
        # the real warnings' exit code for every account.
        $f = & $script:Mk 'Skipped' 'NOT_TESTED' @('AD:EnrollmentServices', 'CAHost:WMI:StdRegProv')
        & $script:Exit @((& $script:Warn), $f) | Should -Be 3
        $g = & $script:Mk 'Skipped' 'NOT_TESTED' @('NdesHost:WMI:StdRegProv')
        & $script:Exit @((& $script:Warn), $g) | Should -Be 3
        $i = & $script:Info 3 @((& $script:Warn), $f, $g)
        $i.Note | Should -Match '2 checks that only an administrator can complete'
        # A check a normal user is expected to complete that got no answer still does.
        & $script:Exit @((& $script:Warn), (& $script:Mk 'Skipped' 'NOT_TESTED' @('Probe:HTTP'))) | Should -Be 5
    }
}

Describe 'D19: the explanation names what was not counted' {
    It 'the drivers of 6 are only the refusals a normal user should not get' {
        $u = & $script:UserDenied; $c = & $script:CaSideDenied
        $i = & $script:Info 6 @($u, $c)
        $i.DriverCount | Should -Be 1
        @($i.DriverIds) | Should -Be @($u.Id)
    }
    It 'code 3 with admin-only refusals says they need administrator rights and do not change the code' {
        $i = & $script:Info 3 @((& $script:Warn), (& $script:CaSideDenied), (& $script:DbDenied))
        $i.Note | Should -Match '2 checks'
        $i.Note | Should -Match 'administrator'
        $i.Note | Should -Match 'do not change the exit code'
    }
    It 'Test-MspkiAdminOnlyFinding is true only for admin-only refusals' {
        InModuleScope MspkiHealthCheck -Parameters @{ A = (& $script:CaSideDenied); B = (& $script:DbDenied); C = (& $script:UserDenied); D = (& $script:Warn) } {
            param($A, $B, $C, $D)
            Test-MspkiAdminOnlyFinding -Finding $A | Should -BeTrue
            Test-MspkiAdminOnlyFinding -Finding $B | Should -BeTrue
            Test-MspkiAdminOnlyFinding -Finding $C | Should -BeFalse
            Test-MspkiAdminOnlyFinding -Finding $D | Should -BeFalse
        }
    }
}
