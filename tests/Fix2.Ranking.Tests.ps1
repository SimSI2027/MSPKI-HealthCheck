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
    It 'FIX-6 (AUDIT-6B A6B-41): a CRL that is current now says nothing about the failed start, so it pushes no cause down and backs none' {
        $s = & $script:stopped
        $d = & $script:diagAfterLink @($s, (& $script:crl 'Pass' 'OK' ('base CRL of {0} at ldap:///CN=Example-Root-CA,CN=CDP: 10% of its lifetime used' -f $script:issuer)))
        ($s.Evidence -join "`n") | Should -Match 'Linked: the base CRL of the issuing CA .* is current'
        # LAB-7: without a sign of the start-up check, the ordinary stop comes first (stopped live by hand).
        @($d.Causes)[0].Id | Should -Be 'stopped-by-hand'
        @($d.Causes | Where-Object { $_.Likelihood -eq 'Most likely' }).Count | Should -Be 0
    }
    It 'FIX-6 (A6B-41): the service''s own exit code, read on the CA host, decides between the start-up check and a normal stop' {
        $s = & $script:stopped
        $s.Evidence = [string[]](@($s.Evidence) + 'Certificate Services on sub-ca01.corp.example.test stopped with the service-specific exit code 0x80092013 (the revocation server was offline), start mode Auto (read on the CA host in this run).')
        $d = InModuleScope MspkiHealthCheck -Parameters @{ F = $s } { param($F) Get-MspkiFindingDiagnosis -Finding $F -Recompute }
        @($d.Causes)[0].Id | Should -Be 'startup-revocation'
        @($d.Causes)[0].Likelihood | Should -Be 'Most likely'
        $s = & $script:stopped
        $s.Evidence = [string[]](@($s.Evidence) + 'Certificate Services on sub-ca01.corp.example.test stopped with exit code 0 (a normal stop), start mode Manual (read on the CA host in this run).')
        $d = InModuleScope MspkiHealthCheck -Parameters @{ F = $s } { param($F) Get-MspkiFindingDiagnosis -Finding $F -Recompute }
        @($d.Causes)[0].Id | Should -Be 'stopped-by-hand'
    }
    It 'FIX-6 (A6B-41): the exit-code line says what was read, or that it was not read' {
        InModuleScope MspkiHealthCheck {
            $st = [pscustomobject]@{ HostName = 'sub-ca01.corp.example.test'; Read = $true; State = 'Stopped'; Running = $false; ExitRead = $true; ExitCode = 1066; SpecificExitCode = 2148081683; StartMode = 'Auto'; ExitDetail = '' }
            Get-MspkiCaServiceExitLine -ServiceState $st | Should -Match 'service-specific exit code 0x80092013 \(the revocation server was offline\), start mode Auto'
            $st.ExitCode = 0; $st.SpecificExitCode = 0; $st.StartMode = 'Manual'
            Get-MspkiCaServiceExitLine -ServiceState $st | Should -Match 'stopped with exit code 0 \(a normal stop\), start mode Manual'
            $st.ExitRead = $false; $st.ExitDetail = 'Access is denied.'
            Get-MspkiCaServiceExitLine -ServiceState $st | Should -Match 'exit code .* not read'
        }
    }
    It 'ranks it first, but does not call it the cause, when the issuer''s CRL has expired in this run and the exit code was not read (D114)' {
        $s = & $script:stopped
        $d = & $script:diagAfterLink @($s, (& $script:crl 'Critical' 'OBJECT_EXPIRED' ('base CRL of {0} at ldap:///CN=Example-Root-CA,CN=CDP has expired' -f $script:issuer)))
        @($d.Causes)[0].Id | Should -Be 'startup-revocation'
        $d.Conclusion | Should -Be 'SeveralFit'; @($d.Causes)[0].Likelihood | Should -Be 'Possible'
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

Describe 'FIX-6 (A6B-41): the exit code is read only for a Certificate Services that is not running, read-only' {
    It 'reads it after the state Stopped, not after Running, and never for the Online Responder' {
        $n = InModuleScope MspkiHealthCheck {
            $script:calls = New-Object System.Collections.ArrayList
            Mock Invoke-MspkiTimeLimitedScript {
                [void]$script:calls.Add($(if ([object]::ReferenceEquals($ScriptBlock, $script:MspkiCaServiceExitReader)) { 'exit' } else { 'state:' + $ArgumentList[1] }))
                if ([object]::ReferenceEquals($ScriptBlock, $script:MspkiCaServiceExitReader)) { return [pscustomobject]@{ Completed = $true; TimedOut = $false; ElapsedMs = 5; Errors = @(); Output = @(@{ Read = $true; ExitCode = [int64]1066; SpecificExitCode = [int64]2148081683; StartMode = 'Auto'; Error = '' }) } }
                $st = $(if ($ArgumentList[0] -like 'down*') { 'Stopped' } else { 'Running' })
                [pscustomobject]@{ Completed = $true; TimedOut = $false; ElapsedMs = 5; Errors = @(); Output = @(@{ Read = $true; State = $st; Error = '' }) }
            }
            Reset-MspkiProbeCache
            $a = Get-MspkiCaServiceState -HostName 'down01.corp.example.test'
            $b = Get-MspkiCaServiceState -HostName 'up01.corp.example.test'
            $c = Get-MspkiCaServiceState -HostName 'down02.corp.example.test' -ServiceName 'OCSPSvc'
            [pscustomobject]@{ Calls = @($script:calls); A = $a; Line = (Get-MspkiCaServiceExitLine -ServiceState $a) }
        }
        @($n.Calls | Where-Object { $_ -eq 'exit' }).Count | Should -Be 1
        $n.A.ExitRead | Should -BeTrue
        $n.Line | Should -Match '0x80092013 \(the revocation server was offline\)'
    }
    It 'the reader only queries Win32_Service for CertSvc (no method call, no other class)' {
        $src = [System.IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot -Parent) 'src\Discovery\CAServiceState.ps1'))
        $src | Should -Match "Get-CimInstance -CimSession \`$s -ClassName 'Win32_Service' -Filter ""Name='CertSvc'"""
        $src | Should -Not -Match 'Invoke-CimMethod|Set-CimInstance|Start-Service|Stop-Service|Set-Service|Invoke-Command'
    }
}
