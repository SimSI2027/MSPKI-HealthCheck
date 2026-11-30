# FIX-2 B5 / B7: first-ranked causes follow the evidence of the run (N1-05: a stopped subordinate CA and its issuer's CRL; N1-12: the
# CURRENT CA certificate missing from AIA). "Most likely" only with evidence. Red on the old ranking, then green. Fixed, awaiting
# independent verification.
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:mk = { param([hashtable]$p) InModuleScope MspkiHealthCheck -Parameters @{ P = $p } { param($P) New-MspkiFinding @P } }
    $script:issuer = 'CN=Example-Root-CA, DC=corp, DC=example, DC=test'
    $script:stopped = {
        & $script:mk @{ Category = 'CA'; Target = 'Example-Sub-CA'; Status = 'Fail'; StatusCode = 'SERVICE_STOPPED'; Confidence = 'Confirmed'; Severity = 'High'; Sources = @('AD:EnrollmentServices', 'CA:GetCAProperty', 'CAHost:ServiceState'); Scope = 'Local'
            Message = 'Certificate Services on the CA host sub-ca01.corp.example.test is not running (service state: Stopped), so the CA Example-Sub-CA was not read. While the service is down the CA issues no certificates and publishes no new CRLs.'
            Evidence = @('Certificate Services service state on the CA host sub-ca01.corp.example.test: Stopped (read from the host''s service manager in this run).', 'The failing call came back after 4 ms.',
                ('This CA''s certificate is issued by {0}: at start-up the CA checks the revocation of its own certificate against that CA''s CRL.' -f $script:issuer)) }
    }
    $script:crl = { param($st, $code, $msg) & $script:mk @{ Category = 'CRL'; Target = $script:issuer; Status = $st; StatusCode = $code; Confidence = 'Confirmed'; Sources = @('LDAP'); Scope = 'Local'; Message = $msg } }
    $script:diagAfterLink = {
        param([object[]]$fs)
        InModuleScope MspkiHealthCheck -Parameters @{ Fs = $fs } { param($Fs) $null = Add-MspkiFindingCorrelation -Findings $Fs; Get-MspkiFindingDiagnosis -Finding $Fs[0] -Recompute }
    }
}

Describe 'FIX-2 B5 (N1-05): a stopped subordinate CA' {
    It 'does not rank the start-up revocation failure first when its issuer''s CRL is current in this run' {
        $s = & $script:stopped
        $d = & $script:diagAfterLink @($s, (& $script:crl 'Pass' 'OK' ('base CRL of {0} at ldap:///CN=Example-Root-CA,CN=CDP: 10% of its lifetime used' -f $script:issuer)))
        ($s.Evidence -join "`n") | Should -Match 'Linked: the base CRL of the issuing CA .* is current'
        @($d.Causes)[0].Id | Should -Not -Be 'startup-revocation'
        @($d.Causes | Where-Object { $_.Likelihood -eq 'Most likely' }).Count | Should -Be 0
    }
    It 'ranks it first, "Most likely", when the issuer''s CRL has expired in this run' {
        $s = & $script:stopped
        $d = & $script:diagAfterLink @($s, (& $script:crl 'Critical' 'OBJECT_EXPIRED' ('base CRL of {0} at ldap:///CN=Example-Root-CA,CN=CDP has expired' -f $script:issuer)))
        @($d.Causes)[0].Id | Should -Be 'startup-revocation'
        @($d.Causes)[0].Likelihood | Should -Be 'Most likely'
    }
}

Describe 'FIX-2 B5 (N1-12): the current CA certificate missing from AIA' {
    It 'ranks "current certificate not in AIA" first and the message says it is the current certificate' {
        $now = (Get-Date).ToUniversalTime()
        $cur = [pscustomobject]@{ Subject = 'CN=Example-Sub-CA'; Thumbprint = 'AA11'; CAName = 'Example-Sub-CA'; InNTAuth = $true; InAIA = $false; NotBefore = $now.AddDays(-100); NotAfter = $now.AddDays(600)
            Lifecycle = 'Current'; LifecycleConfidence = 'Confirmed'; LifecycleBasis = 'CA signing certificate index 1'; Leftover = $false; CAVersion = 'V1.1'; CertIndex = 1 }
        $old = [pscustomobject]@{ Subject = 'CN=Example-Sub-CA'; Thumbprint = 'BB22'; CAName = 'Example-Sub-CA'; InNTAuth = $true; InAIA = $true; NotBefore = $now.AddDays(-400); NotAfter = $now.AddDays(300)
            Lifecycle = 'Historical'; LifecycleConfidence = 'Confirmed'; LifecycleBasis = 'CA signing certificate index 0'; Leftover = $false; CAVersion = 'V0.0'; CertIndex = 0 }
        $f = @(InModuleScope MspkiHealthCheck -Parameters @{ C = @($cur, $old) } { param($C) Test-MspkiNtAuthAiaMatch -CACertificates $C } | Where-Object { $_.Message -match 'in NTAuth but not in the AIA' })
        $f.Count | Should -Be 1
        $f[0].Message | Should -Match '^The current certificate of Example-Sub-CA'
        $d = InModuleScope MspkiHealthCheck -Parameters @{ F = $f[0] } { param($F) Get-MspkiFindingDiagnosis -Finding $F -Recompute }
        $d.Topic | Should -Be 'NTAUTH_AIA_MISMATCH'
        @($d.Causes)[0].Id | Should -Be 'current-not-in-aia'
        @($d.Causes)[0].Likelihood | Should -Be 'Most likely'
    }
}
