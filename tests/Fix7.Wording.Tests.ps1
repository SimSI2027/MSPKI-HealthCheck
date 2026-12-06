# FIX-7: the VERIFY-1 wording findings. Each test fails on the old wording. Example names only (example.test).
#   V1-11  "the NDES template settings of <CA>" named a CA; the settings live on the NDES host, which is named now.
#   V1-13  a normal user's Online Responder read showed the raw system text "Cannot find any service with service name 'OCSPSvc'".
#   V1-16  a configuration warning whose message states a present failure ("cannot publish") still said "Nothing is failing yet".
#   V1-21  a CEP path that answered HTTP 404 was labelled "Unreachable (HTTP 404)": the host answered; the path does not exist.
#   V1-23  an administrator was told "1 check needs an administrator" when the CA host refused that account remote management.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    foreach ($f in @('GuiModel.ps1', 'GuiView.ps1', 'GuiMission.ps1')) { . (Join-Path $script:RepoRoot ('src\Gui\' + $f)) }
    $script:Gap = {
        param([object[]]$Findings)
        InModuleScope MspkiHealthCheck -Parameters @{ F = $Findings } { param($F) Get-MspkiAdminOnlyGap -Findings $F }
    }
    $script:NdesSkip = [pscustomobject]@{ Id = 'F1'; Category = 'NDES'; Status = 'Skipped'; StatusCode = 'PERMISSION_DENIED'; Target = 'ndes01.corp.example.test'; RelatedCA = 'Example-Sub-CA2'
        Sources = @('NdesHost:WMI:StdRegProv'); Message = 'Needs rights: the templates NDES on ndes01.corp.example.test is configured to use were not read: the host refused this account remote management (WinRM) access.' }
    $script:CaSkip = [pscustomobject]@{ Id = 'F2'; Category = 'CA'; Status = 'Skipped'; StatusCode = 'PERMISSION_DENIED'; Target = 'Example-Sub-CA3'; RelatedCA = 'Example-Sub-CA3'
        Sources = @('CAHost:WMI:StdRegProv'); Message = 'Needs rights: the CA-side settings of Example-Sub-CA3 could not be read.' }
}

Describe 'V1-11: the NDES template settings are named by their NDES host' {
    It 'names the NDES host, not the CA it issues from' {
        $g = & $script:Gap @($script:NdesSkip)
        $g.Text | Should -Match 'the NDES template settings of ndes01\.corp\.example\.test'
        $g.Text | Should -Not -Match 'settings of Example-Sub-CA2'
    }
    It 'the CA-side settings are still named by their CA' {
        (& $script:Gap @($script:CaSkip)).Text | Should -Match 'the CA-side settings of Example-Sub-CA3'
    }
}

Describe 'V1-23: the headline says the host refused the account, true for an administrator too' {
    It 'does not tell the account it "needs an administrator"; it says the check was refused to this account' {
        $g = & $script:Gap @($script:CaSkip)
        $g.HeadlineTail | Should -Not -Match 'needs an administrator'
        $g.HeadlineTail | Should -Be '1 check was refused to this account: the CA-side settings of Example-Sub-CA3.'
        (& $script:Gap @($script:CaSkip, $script:NdesSkip)).HeadlineTail | Should -Match '^2 checks were refused to this account: '
    }
}

Describe 'V1-13: a service read that failed is said in plain words' {
    It 'translates "Cannot find any service with service name" and "Cannot open Service Control Manager"' {
        InModuleScope MspkiHealthCheck {
            $a = ConvertTo-MspkiServiceReadReason -Detail "Cannot find any service with service name 'OCSPSvc'."
            $a | Should -Not -Match 'Cannot find any service'
            $a | Should -Match 'did not show the service to this account'
            $b = ConvertTo-MspkiServiceReadReason -Detail 'Cannot open Service Control Manager on computer ''ca01''. This operation might require other privileges.'
            $b | Should -Match 'refused this account'
            ConvertTo-MspkiServiceReadReason -Detail 'no answer within 30 s' | Should -Be 'no answer within 30 s'
        }
    }
    It 'the CA service evidence line carries the plain reason' {
        InModuleScope MspkiHealthCheck {
            $l = Get-MspkiCaServiceEvidenceLine -ServiceState ([pscustomobject]@{ HostName = 'ca01.corp.example.test'; Read = $false; Detail = "Cannot find any service with service name 'CertSvc'." })
            $l | Should -Not -Match 'Cannot find any service'
            $l | Should -Match 'did not show the service to this account'
        }
    }
}

Describe 'V1-16: a warning whose message states a present failure is not "nothing is failing yet"' {
    It 'says part of it fails when the message says the CA cannot publish' {
        $f = [pscustomobject]@{ Id = 'F3'; Category = 'CA'; Status = 'Warning'; StatusCode = 'CONFIG_MISMATCH'
            Message = 'Example-Sub-CA2 is not a member of the Cert Publishers group of corp.example.test: it cannot publish the certificates it issues to the user and computer objects of corp.example.test.' }
        $v = Get-MspkiGuiActionVerdict -Finding $f
        $v.Why | Should -Not -Match '^Nothing is failing yet'
        $v.Verdict | Should -Be 'Plan a fix'
    }
    It 'a warning about a risk keeps "Nothing is failing yet"' {
        $f = [pscustomobject]@{ Id = 'F4'; Category = 'AIA'; Status = 'Warning'; StatusCode = 'CONFIG_MISMATCH'; Message = 'The AIA of Example-Sub-CA2 lists an LDAP address before its HTTP address.' }
        (Get-MspkiGuiActionVerdict -Finding $f).Why | Should -Match '^Nothing is failing yet'
    }
}

Describe 'V1-21: a path that answered 404 is not "unreachable"' {
    It 'the state text says the host answers and the path does not exist' {
        InModuleScope MspkiHealthCheck {
            $t = Get-MspkiEnrollmentStateText -State 'Unreachable' -Summary 'HTTP 404'
            $t | Should -Not -Match 'Unreachable'
            $t | Should -Be 'answers, but the path does not exist (HTTP 404)'
            Get-MspkiEnrollmentStateText -State 'Unreachable' -Summary 'TCP 443 TIMEOUT' | Should -Be 'Unreachable (TCP 443 TIMEOUT)'
            Get-MspkiEnrollmentStateText -State 'AuthRequired' -Summary 'HTTP 403' | Should -Be 'AuthRequired (HTTP 403)'
        }
    }
    It 'no evidence line of the CEP code writes "Unreachable (HTTP 404)" by itself' {
        $src = [System.IO.File]::ReadAllText((Join-Path $script:RepoRoot 'src\Analyzers\EnrollmentServices.ps1'))
        $src | Should -Not -Match "'\{0\}: \{1\} \(\{2\}\)' -f \`$(row\.Url|url), \`$(row|r)\.State, \`$(row|r)\.Summary"
    }
}
