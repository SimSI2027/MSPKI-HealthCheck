# FIX-2 C3 (F2-01, F2-02): a responder that certificates name is not "Pass" when its address answers 503 (pool or site stopped), and not
# called healthy when a plain request answers 500 (which a working responder also returns). Red on the old behaviour, then green.
# Fixed, awaiting independent verification.
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:use = {
        param([int]$Status)
        InModuleScope MspkiHealthCheck -Parameters @{ S = $Status } { param($S)
            Test-MspkiOcspResponderUse -HostName 'root-ca01.corp.example.test' -Http ([pscustomobject]@{ Url = 'http://root-ca01.corp.example.test/ocsp/'; HttpStatus = $S; ElapsedMs = 3 }) `
                -OcspUrls @('http://root-ca01.corp.example.test/ocsp') }
    }
}

Describe 'FIX-2 C3: a referenced OCSP responder' {
    It 'answering 503 is a Warning with its own topic (F2-02)' {
        $f = & $script:use 503
        $f.Status | Should -Be 'Warning'
        $f.StatusCode | Should -Be 'SERVICE_FAILING'
        $f.Message | Should -Match 'answers HTTP 503'
        (InModuleScope MspkiHealthCheck -Parameters @{ F = $f } { param($F) Get-MspkiFindingDiagnosis -Finding $F }).Topic | Should -Be 'OCSP_UNAVAILABLE'
    }
    It 'answering 500 to a plain request is not called healthy (F2-01)' {
        $f = & $script:use 500
        $f.Status | Should -Not -Be 'Pass'
        $f.Message | Should -Match 'was not tested'
    }
    It 'answering anything else is still a Pass' {
        (& $script:use 200).Status | Should -Be 'Pass'
    }
}
