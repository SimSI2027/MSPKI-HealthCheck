# FIX-1 items 1.2 and 1.3 (PD-3, PD-4): findings of one run are read together. An NDES server that fails while the CA it enrolls through
# is stopped or could not be read gets that cause first, with both findings linked; an overdue CRL and an unread CA point at each other.
# "Most likely" only with evidence of this run. The lab shape (generic names): NDES answered HTTP 500 because its CA's service was stopped.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force

    $script:Ndes = {
        param([string]$Ca = 'Example-Sub-CA')
        New-MspkiFinding -Stage 'Probe' -Category 'NDES' -Role 'NDESEndpoint' -Target 'ndes01.corp.example.test' -Endpoint 'https://ndes01.corp.example.test/certsrv/mscep/mscep.dll' `
            -RelatedCA $Ca -Status 'Fail' -StatusCode 'SERVICE_FAILING' -Confidence 'Inferred' -Sources @('AD:CertificateTemplates:nTSecurityDescriptor', 'AD:Account:servicePrincipalName/dNSHostName') `
            -Message 'NDES on ndes01.corp.example.test is failing: it answers every SCEP request with a server error (GetCACaps HTTP 500, GetCACert HTTP 500), so devices cannot get certificates through it.' `
            -Evidence @('Classification: FailingEndpoint (evidence classification before the probe: ProbableCandidate)', 'TLS 443: OK', 'GetCACaps: HTTP 500 HTTP_500', 'GetCACert: HTTP 500 HTTP_500')
    }
    $script:Ca = {
        param([string]$Code, [string]$Status, [string]$Name = 'Example-Sub-CA', [string]$Msg = 'x')
        New-MspkiFinding -Category 'CA' -Target $Name -Endpoint ('sub-ca01.corp.example.test\' + $Name) -RelatedCA $Name -Status $Status -StatusCode $Code `
            -Confidence $(if ($Code -eq 'SERVICE_STOPPED') { 'Confirmed' } elseif ($Code -eq 'PERMISSION_DENIED') { 'Inferred' } else { 'Unknown' }) -Sources @('AD:EnrollmentServices', 'CA:GetCAProperty') -Message $Msg
    }
    $script:Diagnose = {
        param([object[]]$Findings)
        InModuleScope MspkiHealthCheck -Parameters @{ F = $Findings } { param($F) [void](Add-MspkiFindingDiagnosis -Findings $F) }
        $Findings
    }
}

Describe 'Item 1.2: an NDES server error is read together with the CA that NDES enrolls through' {
    It 'ranks "its CA is not available" first, but does not call it the cause (D114), when that CA could not be read in the same run (cause not known)' {
        $n = & $script:Ndes
        $c = & $script:Ca 'CA_NO_ANSWER' 'Warning' -Msg 'The CA Example-Sub-CA on sub-ca01.corp.example.test could not be read, and this run cannot tell why.'
        [void](& $script:Diagnose @($c, $n))
        $first = @($n.Diagnosis.Causes)[0]
        $first.Id | Should -Be 'ca-not-available'
        $first.Supported | Should -BeFalse -Because 'a CA that could not be read may still run'
        ($first.Because -join ' ') | Should -Match 'could not be read'
        $n.Diagnosis.Basis | Should -Be 'Typical'; $n.Diagnosis.Conclusion | Should -Be 'SeveralFit'
        $link = @($n.Evidence | Where-Object { $_ -like 'Linked:*' })
        $link.Count | Should -Be 1
        $link[0] | Should -Match 'Example-Sub-CA'
        $link[0] | Should -Match ([regex]::Escape([string]$c.Id))
    }

    It 'says the CA is not running when the service state proved it, and links both findings to each other' {
        $n = & $script:Ndes
        $c = & $script:Ca 'SERVICE_STOPPED' 'Fail' -Msg 'Certificate Services on the CA host sub-ca01.corp.example.test is not running (service state: Stopped), so the CA Example-Sub-CA was not read.'
        [void](& $script:Diagnose @($n, $c))
        $first = @($n.Diagnosis.Causes)[0]
        $first.Id | Should -Be 'ca-not-available'
        $first.Likelihood | Should -Be 'Most likely'
        ($first.Because -join ' ') | Should -Match 'not running'
        (@($n.Evidence) -join "`n") | Should -Match ('Linked:[^\n]*is not running[^\n]*' + [regex]::Escape([string]$c.Id))
        (@($c.Evidence) -join "`n") | Should -Match ('Linked:[^\n]*ndes01\.corp\.example\.test[^\n]*' + [regex]::Escape([string]$n.Id))
    }

    It 'keeps the cause in the list but neither first nor "likely" when the CA was read' {
        $n = & $script:Ndes
        [void](& $script:Diagnose @($n))
        $ids = @($n.Diagnosis.Causes | ForEach-Object { $_.Id })
        $ids | Should -Contain 'ca-not-available'
        @($n.Diagnosis.Causes)[0].Likelihood | Should -Be 'Most common'
        @($n.Diagnosis.Causes | Where-Object { $_.Id -eq 'ca-not-available' })[0].Supported | Should -BeFalse
        $n.Diagnosis.Basis | Should -Be 'Typical'
        @($n.Evidence | Where-Object { $_ -like 'Linked:*' }).Count | Should -Be 0
    }

    It 'does not link an NDES server to a CA it does not enroll through' {
        $n = & $script:Ndes
        $c = & $script:Ca 'CA_NO_ANSWER' 'Warning' -Name 'Example-Root-CA'
        [void](& $script:Diagnose @($c, $n))
        @($n.Evidence | Where-Object { $_ -like 'Linked:*' }).Count | Should -Be 0
        @($n.Diagnosis.Causes)[0].Id | Should -Not -Be 'ca-not-available'
    }

    It 'gives the confirm steps and the fix of that cause as checks and an owner action (no change by this tool)' {
        $n = & $script:Ndes
        $c = & $script:Ca 'SERVICE_STOPPED' 'Fail'
        [void](& $script:Diagnose @($n, $c))
        $first = @($n.Diagnosis.Causes)[0]
        ($first.Confirm -join ' ') | Should -Match 'Get-Service CertSvc|certutil'
        ($first.Fix -join ' ') | Should -Match 'CA'
        $first.FixOwner | Should -Not -BeNullOrEmpty
    }

    It 'adds each link once, however often the diagnosis step runs' {
        $n = & $script:Ndes
        $c = & $script:Ca 'SERVICE_STOPPED' 'Fail'
        [void](& $script:Diagnose @($n, $c))
        [void](& $script:Diagnose @($n, $c))
        @($n.Evidence | Where-Object { $_ -like 'Linked:*' }).Count | Should -Be 1
        @($c.Evidence | Where-Object { $_ -like 'Linked:*' }).Count | Should -Be 1
    }

    It 'tells the reader of an unread CA that a service which enrolls through it is failing, without calling a cause "most likely" on that alone' {
        $n = & $script:Ndes
        $c = & $script:Ca 'CA_NO_ANSWER' 'Warning' -Msg 'The CA Example-Sub-CA on sub-ca01.corp.example.test could not be read, and this run cannot tell why.'
        [void](& $script:Diagnose @($c, $n))
        (@($c.Evidence) -join "`n") | Should -Match 'Linked:[^\n]*enrolls through this CA is failing'
        @($c.Diagnosis.Causes | Where-Object { $_.Likelihood -eq 'Most likely' }).Count | Should -Be 0 -Because 'a failing NDES fits a stopped CA and a CA host that refuses ordinary accounts alike'
    }
}
