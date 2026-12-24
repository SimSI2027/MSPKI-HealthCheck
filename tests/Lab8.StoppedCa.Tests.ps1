# Two CAs were stopped live with the ordinary stop command. Every run that could not read the service's exit code named a failed revocation check at start-up as the first
# cause, although nothing in the run pointed to it. An ordinary stop comes first now; the start-up check leads as soon as the run has a sign of it.
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:causes = {
        param([string[]]$More = @(), [object[]]$Others = @())
        InModuleScope MspkiHealthCheck -Parameters @{ M = $More; O = $Others } {
            param($M, $O)
            $s = New-MspkiFinding -Category 'CA' -Target 'Example-Sub-CA' -Status 'Fail' -StatusCode 'SERVICE_STOPPED' -Confidence 'Confirmed' -Severity 'High' -Sources @('AD:EnrollmentServices', 'CA:GetCAProperty', 'CAHost:ServiceState') `
                -Message 'Certificate Services on the CA host sub-ca01.corp.example.test is not running (service state: Stopped), so the CA Example-Sub-CA was not read.' `
                -Evidence (@('Certificate Services service state on the CA host sub-ca01.corp.example.test: Stopped (read from the host''s service manager in this run).',
                        'This CA''s certificate is issued by CN=Example-Root-CA: at start-up the CA checks the revocation of its own certificate against that CA''s CRL.') + $M)
            $null = Add-MspkiFindingCorrelation -Findings (@($s) + $O)
            @((Get-MspkiFindingDiagnosis -Finding $s -Recompute).Causes)
        }
    }
    $script:refused = 'Why Certificate Services stopped on sub-ca01.corp.example.test: its exit code was not read (Access is denied). Reading it needs local Administrators on sub-ca01.corp.example.test (remote management, as for the CA-side settings).'
}

Describe 'the first cause of a stopped CA' {
    It 'nobody may read the exit code: the ordinary stop comes first, the start-up check second' {
        $c = & $script:causes -More @($script:refused)
        $c[0].Id | Should -Be 'stopped-by-hand'
        $c[1].Id | Should -Be 'startup-revocation'
    }
    It 'the exit code of the start-up check puts that cause first' {
        $c = & $script:causes -More @('Certificate Services on sub-ca01.corp.example.test stopped with the service-specific exit code 0x80092013 (the revocation server was offline), start mode Auto (read on the CA host in this run).')
        $c[0].Id | Should -Be 'startup-revocation'
        $c[0].Likelihood | Should -Be 'Most likely'
    }
    It 'an expired CRL of the issuing CA puts it first too, also without rights on the server' {
        $crl = New-MspkiFinding -Category 'CRL' -Target 'CN=Example-Root-CA' -Status 'Critical' -StatusCode 'OBJECT_EXPIRED' -Confidence 'Confirmed' -Sources @('LDAP') -Message 'base CRL of CN=Example-Root-CA at ldap:///CN=Example-Root-CA,CN=CDP has expired'
        (& $script:causes -More @($script:refused) -Others @($crl))[0].Id | Should -Be 'startup-revocation'
    }
}