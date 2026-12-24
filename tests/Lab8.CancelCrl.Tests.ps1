# Found by a live run in the window: after "Cancel" the run went on for up to 17 seconds on a busy computer, because judging the CRLs (their signatures are verified several
# times) asked nowhere whether the run was cancelled. Judging stops at the next CRL.
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:root = New-TestCertificate -Subject 'CN=Example-Root-CA2'
    $routes = [hashtable]::Synchronized(@{})
    foreach ($i in 1..6) { $routes["/$i.crl"] = @{ Status = 200; Body = (New-TestCrl -Issuer $script:root -Number $i) } }
    $script:server = Start-TestHttpServer -Routes $routes
    $script:sub = New-TestCertificate -Subject 'CN=Example-Sub-CA2' -Signer $script:root.Full -DaysValid 900 -CdpUrls @(1..6 | ForEach-Object { '{0}/{1}.crl' -f $script:server.Base, $_ })
    # The analysis over six real CRLs; the named function runs as it is, and the user presses Cancel during its call number $At (0: never).
    $script:Judge = {
        param([string]$Function, [int]$At)
        $disc = [pscustomobject]@{
            Certificates = @{ $script:sub.Public.Thumbprint = $script:sub.Public; $script:root.Public.Thumbprint = $script:root.Public }
            Inventory = [pscustomobject]@{ AdContext = [pscustomobject]@{ DomainController = ''; ForestDomains = @(); TrustedDomains = @() }; EnterpriseCAs = @()
                CACertificates = @([pscustomobject]@{ Thumbprint = $script:sub.Public.Thumbprint; CAName = 'Example-Sub-CA2'; Info = [pscustomobject]@{ Subject = $script:sub.Public.Subject } }) } }
        InModuleScope MspkiHealthCheck -Parameters @{ D = $disc; Function = $Function; At = $At } {
            param($D, $Function, $At)
            $script:lab8Calls = 0; $script:lab8At = $At
            $script:lab8Real = (Get-Command $Function).ScriptBlock
            Mock $Function { $script:lab8Calls++; if ($script:lab8Calls -eq $script:lab8At) { $script:MspkiControl['Cancel'] = $true }; & $script:lab8Real @PesterBoundParameters }
            Reset-MspkiLeadRegistry
            Register-MspkiDiscoveredLead -Discovery $D
            Set-MspkiRunControl -Control (New-MspkiRunControl)
            $stopped = $false; $f = @()
            try { $f = Invoke-MspkiEndpointAnalysis -Discovery $D -TimeoutSeconds 5 } catch [System.OperationCanceledException] { $stopped = $true } finally { Set-MspkiRunControl }
            [pscustomobject]@{ Calls = $script:lab8Calls; Stopped = $stopped; Crls = @($f | Where-Object { $_.Category -eq 'CRL' }).Count }
        }
    }
}
AfterAll { if ($null -ne $script:server) { Stop-TestHttpServer $script:server } }
Describe 'a run cancelled while the CRLs are judged' {
    It 'without a cancel every CRL is judged' { $r = & $script:Judge 'Test-MspkiCrlHealth' 0; $r.Stopped | Should -BeFalse; $r.Calls | Should -Be 6; $r.Crls | Should -BeGreaterOrEqual 6 }
    It 'a cancel stops it at the next CRL (<Function>)' -TestCases @(@{ Function = 'Test-MspkiCrlHealth' }, @{ Function = 'Test-MspkiCrlIssuerSignature' }) {
        param($Function)
        $r = & $script:Judge $Function 1; $r.Stopped | Should -BeTrue; $r.Calls | Should -Be 1
    }
}