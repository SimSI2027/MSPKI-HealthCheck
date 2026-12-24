# Seen live after an outage: an Online Responder that starts while its CA is off cannot get its signing certificate. The CA came back, the responder kept answering HTTP 500 until
# its service was started again. The run named the right part ("what it serves"), but not this reason and not this repair.
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:ask = {
        param([string[]]$Evidence = @())
        InModuleScope MspkiHealthCheck -Parameters @{ E = $Evidence } {
            param($E)
            $f = New-MspkiFinding -Stage 'Probe' -Category 'OCSP' -Target 'root-ca01.pki.example.test' -Endpoint 'http://root-ca01.pki.example.test/ocsp' -Status 'Fail' -StatusCode 'HTTP_500' -Confidence 'Confirmed' -Sources @('Cert:test') -Severity 'Medium' `
                -Message 'The OCSP responder at http://root-ca01.pki.example.test/ocsp returns an error to a valid OCSP request for Example-Sub-CA: HTTP 500.' -Evidence (@('Answer: HTTP 500 (HTTP_500), Content-Type text/html, 1 bytes, after 5 ms') + $E)
            [void](Add-MspkiFindingDiagnosis -Findings @($f)); $f.Diagnosis
        }
    }
}
Describe 'an Online Responder that answers HTTP 500 after an outage of its CA' {
    It 'with the service seen running, the first cause names the signing certificate it could not get, and the repair is one restart of the service' {
        $d = & $script:ask -Evidence @('Online Responder service (OCSPSvc) on root-ca01.pki.example.test: Running (read from the host''s service manager in this run).')
        [string]$d.Topic | Should -Be 'OCSP_ERROR_STATUS'
        [string]$d.Causes[0].Id | Should -Be 'config-broken'
        [string]$d.Causes[0].Cause | Should -Match 'started while the CA was off'
        (@($d.Causes[0].Fix) -join ' ') | Should -Match 'restart the Online Responder service'
    }
    It 'without the reading, the check says where to look for both' {
        $d = & $script:ask
        (@($d.Causes | ForEach-Object { $_.Fix }) -join ' ') | Should -Match 'restart the Online Responder service'
    }
}