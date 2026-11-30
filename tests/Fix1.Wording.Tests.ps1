# FIX-1 items 2.5 (PD-8) and 3.3 (AUDIT-5 statements the evidence does not support): each sentence the product writes must be carried by
# what the run observed. Generic names only.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:Ocsp = {
        param([int]$Status)
        InModuleScope MspkiHealthCheck -Parameters @{ S = $Status } {
            param($S)
            [void](Initialize-MspkiRun); Reset-MspkiEntityGraph
            Test-MspkiOcspResponderUse -HostName 'root-ca01.corp.example.test' -OcspUrls @() -Http ([pscustomobject]@{ Url = 'http://root-ca01.corp.example.test/ocsp/'; HttpStatus = $S; ElapsedMs = 12 })
        }
    }
}

Describe 'Item 2.5 (PD-8) and A5-20: an Online Responder that answers HTTP 500' {
    It 'is not said to "answer": it is installed and returns a server error' {
        $f = & $script:Ocsp 500
        $f.StatusCode | Should -Be 'CONFIG_MISMATCH'
        $f.Message | Should -Not -Match 'answers on'
        $f.Message | Should -Match 'installed'
        $f.Message | Should -Match 'server error'
        $f.Message | Should -Match 'no client will ever ask'
    }

    It 'says that the status is the one received on the wire, because the web server''s own log can show 200 for the same request (lab finding)' {
        $f = & $script:Ocsp 500
        (@($f.Evidence) -join "`n") | Should -Match 'HTTP 500'
        (@($f.Evidence) -join "`n") | Should -Match 'status line (this computer )?received'
        (@($f.Evidence) -join "`n") | Should -Match 'web server''s own log'
    }

    It 'still says "answers" for a responder that answers without a server error' {
        $f = & $script:Ocsp 200
        $f.Message | Should -Match 'answers on'
        (@($f.Evidence) -join "`n") | Should -Not -Match 'web server''s own log'
    }
}
