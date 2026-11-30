# FIX-2 B3 (N1-07, owner decision D12): CES/CEP at their standard addresses on a CA host that answer 401 are reported as found and
# answering, not tested further, never signed in to. Red on the old behaviour (they were counted as "did not answer; 0 answered"), then
# green. Fixed, awaiting independent verification.
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:run = {
        InModuleScope MspkiHealthCheck {
            Reset-MspkiLeadRegistry; Reset-MspkiProbeCache
            # Kerberos variants ask for sign-in; every other standard path on the same host answers 404 (so the 401 is path-specific).
            Mock Test-MspkiEnrollmentEndpoint {
                $o = [pscustomobject]@{ Findings = (New-Object System.Collections.ArrayList); Origin = 'ConstructedCandidate'; State = 'Unreachable'; Responding = $false; Url = $Url; Summary = 'HTTP 404' }
                if ($Url -match '_Kerberos/') { $o.State = 'AuthRequired'; $o.Summary = 'HTTP 401' }
                $o
            }
            $inv = [pscustomobject]@{ CepPolicies = @(); EnterpriseCAs = @([pscustomobject]@{ Name = 'Example-Root-CA'; DnsHostName = 'root-ca01.corp.example.test'; EnrollmentServers = @() }) }
            @(Invoke-MspkiEnrollmentServiceAnalysis -Discovery ([pscustomobject]@{ Inventory = $inv }) -TimeoutSeconds 3)
        }
    }
}

Describe 'FIX-2 B3: enrollment services that ask for sign-in are found and answering' {
    It 'reports one Information finding per host that names the services, says not tested further and not published' {
        $f = & $script:run
        $s = @($f | Where-Object { $_.Message -match 'found answering on the CA host' })
        $s.Count | Should -Be 1
        $s[0].Status | Should -Be 'Information'
        $s[0].StatusCode | Should -Be 'HTTP_401_403'
        $s[0].Confidence | Should -Be 'Inferred'
        $s[0].Target | Should -Be 'root-ca01.corp.example.test'
        $s[0].Message | Should -Match 'CES \(Kerberos\)'
        $s[0].Message | Should -Match 'CEP \(Kerberos\)'
        $s[0].Message | Should -Match 'not tested further'
        $s[0].Message | Should -Match 'Nothing in Active Directory or in policy on this computer publishes them'
        ($s[0].Evidence -join "`n") | Should -Match 'specific to the paths above, not a site-wide rule'
        ($s[0].Evidence -join "`n") | Should -Match 'no credentials sent'
        $d = InModuleScope MspkiHealthCheck -Parameters @{ F = $s[0] } { param($F) Get-MspkiFindingDiagnosis -Finding $F }
        $d.Topic | Should -Be 'CES_CEP_SIGNIN_REQUIRED'
        @($d.Causes)[0].Id | Should -Be 'installed-not-published'
    }
    It 'no longer says "0 answered" for the other candidates' {
        $f = & $script:run
        $sil = @($f | Where-Object { $_.Message -like '*constructed CEP/CES candidate URL(s)*' })
        $sil.Count | Should -Be 1
        $sil[0].Message | Should -Not -Match '; 0 answered'
        $sil[0].Message | Should -Match '2 answered, 2 of them asking for sign-in'
    }
}
