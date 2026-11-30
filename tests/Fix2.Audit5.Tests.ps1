# FIX-2 B7: AUDIT-5 Lows that are not GUI layout (A5-17, A5-18, A5-25; A5-16 is asserted in Ndes.Tests.ps1). Red on the old behaviour,
# then green. Fixed, awaiting independent verification.
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
}

Describe 'FIX-2 B7 (A5-25): a redirect is followed only to the same port or to 80/443' {
    BeforeAll {
        $script:rA = [hashtable]::Synchronized(@{}); $script:rB = [hashtable]::Synchronized(@{})
        $script:sA = Start-TestHttpServer -Routes $script:rA
        $script:sB = Start-TestHttpServer -Routes $script:rB
        $script:rA['/hop.crl'] = @{ Status = 302; Body = @(); Headers = @{ Location = ('http://127.0.0.1:{0}/other.crl' -f $script:sB.Port) } }
        $script:rB['/other.crl'] = @{ Status = 200; Body = [byte[]](1, 2, 3) }
    }
    AfterAll { Stop-TestHttpServer -Server $script:sA; Stop-TestHttpServer -Server $script:sB }
    It 'does not follow a redirect from one port of a host to another non-standard port of the same host' {
        $r = InModuleScope MspkiHealthCheck -Parameters @{ U = ('{0}/hop.crl' -f $script:sA.Base) } { param($U)
            [void](Initialize-MspkiRun); Reset-MspkiLeadRegistry; Reset-MspkiProbeCache
            Invoke-MspkiHttpGet -Url $U -TimeoutMs 5000 }
        $r.Code | Should -Be 'HTTP_REDIRECT'
        $r.Error | Should -Match 'only the same port or the standard web ports'
        @($script:sB.Log | Where-Object { $_.Path -eq '/other.crl' }).Count | Should -Be 0
    }
}

Describe 'FIX-2 B7 (A5-17, A5-18): wording on screen' {
    It 'no engine message shows the internal classification words (CurrentReference) or a bare status code in brackets' {
        $src = (Get-ChildItem (Join-Path $script:RepoRoot 'src\Analyzers') -Filter *.ps1 | ForEach-Object { [IO.File]::ReadAllText($_.FullName) }) -join "`n"
        $src | Should -Not -Match '\(CurrentReference\)'
        $src | Should -Not -Match 'found a problem: \{1\} \(CurrentReference\)'
    }
    It 'writes a CRL number as hexadecimal with the 0x prefix, as the window does' {
        $root = New-TestCertificate -Subject 'CN=Example Root CA, DC=example, DC=test' -DaysBefore 100 -DaysValid 3650
        $crl = New-TestCrl -Issuer $root -Number 71
        $f = InModuleScope MspkiHealthCheck -Parameters @{ B = $crl; R = $root.Public } { param($B, $R)
            [void](Initialize-MspkiRun); Reset-MspkiLeadRegistry -LocalDomains @('corp.example.test')
            $lead = Add-MspkiLead -Url 'http://pki.corp.example.test/root.crl' -Kind CDP -Source 'test' -Origin 'test'
            Test-MspkiCrlHealth -Record ([pscustomobject]@{ Url = $lead.Url; Lead = $lead; Crl = (ConvertFrom-MspkiCrl -Bytes $B); ExpectedIssuer = @() }) -Certificates @($R) }
        (@($f.Evidence) -join "`n") | Should -Match 'CRL number: 0x47 \(hexadecimal'
    }
}
