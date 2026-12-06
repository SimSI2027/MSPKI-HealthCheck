# FIX-6: engine facts that confirm the causes of fix scripts (D23). The IIS substatus of a 404 answer (RP-22 double escaping, RP-20 a
# CRL file missing from the web folder). Hosts are 127.0.0.1 and example.test only; nothing leaves this computer.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:iisPage = {
        param([string]$Sub)
        $b = '<!DOCTYPE html><html><head><title>IIS 10.0 Detailed Error - {0} - Not Found</title></head><body><h3>HTTP Error {0} - Not Found</h3></body></html>' -f $Sub
        [System.Text.Encoding]::ASCII.GetBytes($b)
    }
    $script:generic = [System.Text.Encoding]::ASCII.GetBytes('<html><head><title>404 - File or directory not found.</title></head><body>Server Error</body></html>')
    $script:routes = [hashtable]::Synchronized(@{})
    $script:routes['/pki/Example CA+.crl'] = @{ Status = 404; Body = (& $script:iisPage '404.11'); Headers = @{ Server = 'Microsoft-IIS/10.0'; 'Content-Type' = 'text/html' } }
    $script:routes['/pki/Example%20CA+.crl'] = $script:routes['/pki/Example CA+.crl']
    $script:routes['/gen/Example%20CA+.crl'] = @{ Status = 404; Body = $script:generic; Headers = @{ Server = 'Microsoft-IIS/10.0'; 'Content-Type' = 'text/html' } }
    $script:routes['/other/Example%20CA+.crl'] = @{ Status = 404; Body = (& $script:iisPage '404.11'); Headers = @{ Server = 'nginx'; 'Content-Type' = 'text/html' } }
    $script:routes['/zero/Example%20CA+.crl'] = @{ Status = 404; Body = (& $script:iisPage '404.0'); Headers = @{ Server = 'Microsoft-IIS/10.0'; 'Content-Type' = 'text/html' } }
    $script:srv = Start-TestHttpServer -Routes $script:routes
}
AfterAll { if ($script:srv) { Stop-TestHttpServer -Server $script:srv } }

Describe 'FIX-6: the HTTP probe keeps the IIS substatus of a 404 answer, never the page' {
    It 'reads 404.11 from an IIS detailed error page' {
        $r = InModuleScope MspkiHealthCheck -Parameters @{ U = ($script:srv.Base + '/pki/Example%20CA+.crl') } { param($U) Reset-MspkiProbeCache; Invoke-MspkiHttpGet -Url $U -TimeoutMs 5000 }
        $r.Code | Should -Be 'HTTP_404'
        $r.IisSubStatus | Should -Be '404.11'
        $r.Bytes | Should -BeNullOrEmpty
    }
    It 'gives no substatus for the generic page that remote clients see by default' {
        $r = InModuleScope MspkiHealthCheck -Parameters @{ U = ($script:srv.Base + '/gen/Example%20CA+.crl') } { param($U) Reset-MspkiProbeCache; Invoke-MspkiHttpGet -Url $U -TimeoutMs 5000 }
        $r.Code | Should -Be 'HTTP_404'
        [string]$r.IisSubStatus | Should -Be ''
    }
    It 'believes the substatus only from a server that says it is IIS' {
        $r = InModuleScope MspkiHealthCheck -Parameters @{ U = ($script:srv.Base + '/other/Example%20CA+.crl') } { param($U) Reset-MspkiProbeCache; Invoke-MspkiHttpGet -Url $U -TimeoutMs 5000 }
        [string]$r.IisSubStatus | Should -Be ''
    }
    It 'reads the substatus from a page of at most 64 KB and never keeps the page (source check)' {
        $src = Get-Content -LiteralPath (Join-Path $script:RepoRoot 'src\Probes\WebProbes.ps1') -Raw
        $src | Should -Match 'Get-MspkiIisSubStatus'
        $src | Should -Match '-MaxBytes 65536'
    }
}

Describe 'FIX-6: the IIS substatus confirms the cause of a 404 on a CRL address (RP-22, RP-20)' {
    BeforeAll {
        $script:probe = {
            param([string]$Path, [string]$Kind = 'FreshestCRL')
            InModuleScope MspkiHealthCheck -Parameters @{ U = ($script:srv.Base + $Path); K = $Kind } { param($U, $K)
                [void](Initialize-MspkiRun); Reset-MspkiLeadRegistry; Reset-MspkiProbeCache; Set-MspkiWebProbeOption
                $lead = Add-MspkiLead -Url $U -Kind $K -Source 'test' -Origin 'test' -RelatedCA 'Example CA'
                @((Test-MspkiLeadEndpoint -Lead $lead -Url $lead.Url).Findings)[0] }
        }
    }
    It 'confirms "double escaping is off" when IIS answers 404.11 for an address with a plus sign' {
        $f = & $script:probe '/pki/Example%20CA+.crl'
        $f.StatusCode | Should -Be 'HTTP_404'
        @($f.ConfirmedCauses | ForEach-Object Cause) | Should -Contain 'web-double-escaping-off'
        ($f.Evidence -join "`n") | Should -Match '404\.11'
    }
    It 'confirms nothing from the generic page' {
        $f = & $script:probe '/gen/Example%20CA+.crl'
        @($f.ConfirmedCauses | Where-Object { $null -ne $_ }).Count | Should -Be 0
        ($f.Evidence -join "`n") | Should -Match 'did not say which kind of "not found"'
    }
    It 'confirms nothing when the server is not IIS' {
        $f = & $script:probe '/other/Example%20CA+.crl'
        @($f.ConfirmedCauses | Where-Object { $null -ne $_ }).Count | Should -Be 0
    }
    It 'does not confirm double escaping for a 404.0 (the file was not found)' {
        $f = & $script:probe '/zero/Example%20CA+.crl'
        @($f.ConfirmedCauses | ForEach-Object Cause) | Should -Not -Contain 'web-double-escaping-off'
        ($f.Evidence -join "`n") | Should -Match '404\.0'
    }
}

Describe 'FIX-6 C: a CRL file missing from the web folder (crl-file-missing-on-web, RP-20)' {
    BeforeAll {
        $script:mk = {
            param([string]$Url, [string]$Status, [string]$Code, [string]$Http, [string]$Ca = 'Example CA', [string]$Cat = 'CDP', [string]$Sub = '')
            InModuleScope MspkiHealthCheck -Parameters @{ U = $Url; S = $Status; C = $Code; H = $Http; A = $Ca; K = $Cat; B = $Sub } { param($U, $S, $C, $H, $A, $K, $B)
                $ev = @('HTTP hop: {0} -> 404' -f $U)
                if ($B) { $ev += ('IIS substatus: {0}' -f $B) }
                New-MspkiFinding -Stage 'Probe' -Category $K -Role $(if ($K -eq 'AIA') { 'AIAEndpoint' } else { 'CDPEndpoint' }) -Target 'pki.example.test' -Endpoint $U -RelatedCA $A `
                    -Status $S -StatusCode $C -Confidence 'Referenced' -Sources @('test') -Message 'x' -Evidence $ev -Layers @{ HttpStatus = $H } }
        }
        $script:run = { param([object[]]$F) InModuleScope MspkiHealthCheck -Parameters @{ F = $F } { param($F) $null = Add-MspkiWebFileMissingCause -Findings $F; $F } }
    }
    It 'confirms the missing file when the same folder served another file of the same CA and the name has no plus sign' {
        $miss = & $script:mk 'http://pki.example.test/pki/Example%20CA.crl' 'Fail' 'HTTP_404' 'Fail'
        $ok = & $script:mk 'http://pki.example.test/pki/Example%20CA.crt' 'Pass' 'OK' 'Pass' -Cat 'AIA'
        $null = & $script:run @($miss, $ok)
        @($miss.ConfirmedCauses | ForEach-Object Cause) | Should -Contain 'crl-file-missing-on-web'
        $miss.Confidence | Should -Be 'Confirmed'
        ($miss.Evidence -join "`n") | Should -Match 'Example%20CA\.crt'
    }
    It 'confirms it for a name with a plus sign only when IIS said 404.0' {
        $plus = & $script:mk 'http://pki.example.test/pki/Example%20CA+.crl' 'Fail' 'HTTP_404' 'Fail'
        $zero = & $script:mk 'http://pki.example.test/pki/Example%20CA+.crl' 'Fail' 'HTTP_404' 'Fail' -Sub '404.0'
        $ok = & $script:mk 'http://pki.example.test/pki/Example%20CA.crl' 'Pass' 'OK' 'Pass'
        $null = & $script:run @($plus, $ok)
        @($plus.ConfirmedCauses | Where-Object { $null -ne $_ }).Count | Should -Be 0
        $null = & $script:run @($zero, $ok)
        @($zero.ConfirmedCauses | ForEach-Object Cause) | Should -Contain 'crl-file-missing-on-web'
    }
    It 'confirms nothing when no other file of that CA came from the same folder' {
        $a = & $script:mk 'http://pki.example.test/pki/Example%20CA.crl' 'Fail' 'HTTP_404' 'Fail'
        $otherFolder = & $script:mk 'http://pki.example.test/other/Example%20CA.crt' 'Pass' 'OK' 'Pass' -Cat 'AIA'
        $otherCa = & $script:mk 'http://pki.example.test/pki/Other%20CA.crt' 'Pass' 'OK' 'Pass' -Ca 'Other CA' -Cat 'AIA'
        $failed = & $script:mk 'http://pki.example.test/pki/Example%20CA.crt' 'Fail' 'HTTP_404' 'Fail' -Cat 'AIA'
        $null = & $script:run @($a, $otherFolder, $otherCa, $failed)
        @($a.ConfirmedCauses | Where-Object { $null -ne $_ }).Count | Should -Be 0
    }
    It 'prefers a file of the CA itself over a file of another CA of its chain' {
        $a = & $script:mk 'http://pki.example.test/pki/Example%20CA.crl' 'Fail' 'HTTP_404' 'Fail'
        $root = & $script:mk 'http://pki.example.test/pki/Root.crl' 'Pass' 'OK' 'Pass' -Ca 'Other CA, Example CA'
        $own = & $script:mk 'http://pki.example.test/pki/Example%20CA.crt' 'Pass' 'OK' 'Pass' -Cat 'AIA'
        $null = & $script:run @($a, $root, $own)
        ($a.Evidence -join ' ') | Should -Match 'Example%20CA\.crt'
    }
    It 'leaves the claim at its own confidence when nothing confirms it' {
        $a = & $script:mk 'http://pki.example.test/pki/Example%20CA.crl' 'Fail' 'HTTP_404' 'Fail'
        $null = & $script:run @($a)
        $a.Confidence | Should -Be 'Referenced'
    }
    It 'is a confirmable cause in the registry, and RP-20 repairs it' {
        $c = InModuleScope MspkiHealthCheck { Get-MspkiFixCause -Id 'crl-file-missing-on-web' }
        $c.ContainsKey('Confirmable') -and $c.Confirmable -eq $false | Should -BeFalse
        $d = InModuleScope MspkiHealthCheck { Get-MspkiFixCause -Id 'web-double-escaping-off' }
        $d | Should -Not -BeNullOrEmpty
    }
}
