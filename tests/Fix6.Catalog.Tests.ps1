# FIX-6 Part A (docs/AUDIT-6B.md Part B2, the per-script table): the entries under revision, repaired one by one. For each entry this file
# holds what the audit asked of its text (read as DATA, never run) and, where the entry gets a cause, the place in the engine that confirms
# it. An entry repaired here stays UnderRevision (docs/FIX-MODE.md 12.5: another session verifies it before an owner decision moves it).

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:Catalog = @(& (Get-Module MspkiHealthCheck) { Get-MspkiFixScriptCatalog -Reload })
    $script:Entry = { param([string]$Id) @($script:Catalog | Where-Object { [string]$_.Id -eq $Id })[0] }
    $script:Param = { param($E, [string]$Name) @(@($E.Parameters) | Where-Object { [string]$_.Name -eq $Name })[0] }
    $script:Causes = & (Get-Module MspkiHealthCheck) { Get-MspkiFixCause }
    $script:Shape = { param($E) & (Get-Module MspkiHealthCheck) { param($x) Test-MspkiFixScriptOfferable -Entry $x } $E }
    # The synthetic inventory of tests/AdContainer.Tests.ps1, reduced to what the AIA check reads.
    $script:rootSubject = 'CN=Example Root CA, DC=example, DC=test'
    $script:subSubject = 'CN=Example Issuing CA, DC=corp, DC=example, DC=test'
    $script:Ent = {
        param([hashtable]$o)
        $d = @{ Thumbprint = 'AA00'; CAName = 'Example Issuing CA'; Role = 'EnterpriseSubordinate'; Lifecycle = 'Current'; LifecycleConfidence = 'Confirmed'; LifecycleBasis = 'CA reports Valid'
            Generation = 'V0.0'; Sources = @('AD:EnrollmentServices', 'CA:GetCAProperty'); InAIA = $false; InCertificationAuthorities = $false; InNTAuth = $true; InEnrollmentServices = $true
            Subject = $script:subSubject; Issuer = $script:rootSubject; SelfIssued = $false; NotAfter = '2030-01-01T00:00:00Z' }
        foreach ($k in $o.Keys) { $d[$k] = $o[$k] }
        [pscustomobject]@{ Thumbprint = $d.Thumbprint; CAName = $d.CAName; Role = $d.Role; Lifecycle = $d.Lifecycle; LifecycleConfidence = $d.LifecycleConfidence; LifecycleBasis = $d.LifecycleBasis
            Generation = $d.Generation; Sources = $d.Sources; InAIA = $d.InAIA; InCertificationAuthorities = $d.InCertificationAuthorities; InNTAuth = $d.InNTAuth; InEnrollmentServices = $d.InEnrollmentServices
            Info = [pscustomobject]@{ Subject = $d.Subject; Issuer = $d.Issuer; SelfIssued = $d.SelfIssued; NotAfter = $d.NotAfter } }
    }
    $script:Root = { param([hashtable]$o = @{}) $h = @{ Thumbprint = 'R001'; CAName = ''; Role = 'StandaloneRoot'; Subject = $script:rootSubject; Issuer = $script:rootSubject; SelfIssued = $true
            InAIA = $true; InCertificationAuthorities = $true; InNTAuth = $false; InEnrollmentServices = $false; Sources = @('AD:CertificationAuthorities', 'AD:AIA'); LifecycleConfidence = 'Inferred' }
        foreach ($k in $o.Keys) { $h[$k] = $o[$k] }; & $script:Ent $h }
    $script:Inv = { param($Entries, [string]$Name = 'Example Issuing CA') [pscustomobject]@{ CACertificates = @($Entries); TemplatesRead = $false; Templates = @()
            EnterpriseCAs = @([pscustomobject]@{ Name = $Name; Templates = @(); CertificateThumbprints = @('AA00'); Properties = $null }) } }
    $script:Run = { param($I) & (Get-Module MspkiHealthCheck) { param($x) Test-MspkiAdContainerConsistency -Inventory $x } $I }
    $script:AiaFinding = { param($I) @(& $script:Run $I | Where-Object { $_.Message -like '*was not found in the AIA container*' })[0] }
    $script:CausesOf = { param($F) @(& (Get-Module MspkiHealthCheck) { param($x) Get-MspkiFindingConfirmedCause -Finding $x } $F | ForEach-Object { [string]$_.Cause }) }
}

Describe 'RP-11 (add a CA certificate to its AIA object): AUDIT-6B A6B-04' {
    It 'ties the certificate to the CA of the finding: -CAName is filled from the finding and the certificate comes from that CA''s own object' {
        $e = & $script:Entry 'RP-11'
        $p = & $script:Param $e 'CAName'
        $p | Should -Not -BeNullOrEmpty
        $p.Required | Should -BeTrue
        $p.FillFrom.Field | Should -Be 'RelatedCA'
        [string]$e.Script | Should -Match 'CN=Enrollment Services'
        [string]$e.Script | Should -Match 'is not the certificate the Enrollment Services object of'
    }
    It 'never publishes a file as a trusted root, and refuses a self-signed certificate' {
        $e = & $script:Entry 'RP-11'
        [string]$e.Script | Should -Not -Match '\bRootCA\b'
        [string]$e.Script | Should -Not -Match '\$kind'
        [string]$e.Script | Should -Match 'self-signed'
        [string]$e.Safety | Should -Match 'never publishes a root'
    }
    It 'refuses an expired certificate and a CA name that is not exactly one Enterprise CA of this forest' {
        $s = [string](& $script:Entry 'RP-11').Script
        $s | Should -Match 'NotAfter -lt \(Get-Date\)'
        $s | Should -Match 'no Enterprise CA of this forest is named'
    }
    It 'prints an undo that is a command, and its "How to undo" says to run it' {
        $e = & $script:Entry 'RP-11'
        [string]$e.Script | Should -Match "Write-Output \('Undo:"
        [string]$e.HowToUndo | Should -Match 'Undo:'
        [string]$e.HowToUndo | Should -Not -Match 'certutil -viewdelstore'
    }
    It 'reads no text output of a tool: certutil only by its exit code, verification by reading the object' {
        $s = [string](& $script:Entry 'RP-11').Script
        $s | Should -Match '\$LASTEXITCODE'
        $s | Should -Not -Match 'certutil[^\r\n]*\|\s*(Select-String|Where-Object|ForEach-Object)'
    }
    It 'is rated Medium (forest-wide object), repairs one named cause and keeps the shape of an offerable entry' {
        $e = & $script:Entry 'RP-11'
        [string]$e.RiskLevel | Should -Match '^Medium: '
        [string]$e.Repairs | Should -Be 'aia-missing-ca-certificate'
        $script:Causes.ContainsKey('aia-missing-ca-certificate') | Should -BeTrue
        $t = & $script:Shape $e
        $t.Offerable | Should -BeTrue -Because (@($t.Missing) -join ', ')
    }
    It 'stays under revision and says it was re-proven in FIX-6 and waits for another session (FIX-MODE 12.5)' {
        $e = & $script:Entry 'RP-11'
        [string]$e.State | Should -Be 'UnderRevision'
        [string]$e.StateWhy | Should -Match 'FIX-6'
        [string]$e.StateWhy | Should -Match 'another session'
    }
}

Describe 'Engine: the cause aia-missing-ca-certificate is confirmed only by what the run read' {
    It 'confirms it for a subordinate CA whose current certificate (read from the CA) is missing while the AIA container answered with another certificate' {
        $f = & $script:AiaFinding (& $script:Inv @((& $script:Root), (& $script:Ent @{})))
        $f | Should -Not -BeNullOrEmpty
        $f.Confidence | Should -Be 'Confirmed'
        & $script:CausesOf $f | Should -Contain 'aia-missing-ca-certificate'
        (@($f.ConfirmedCauses)[0].Evidence) | Should -Match 'AA00'
    }
    It 'confirms nothing when no certificate at all was found in the AIA container (it may not have been read)' {
        $f = & $script:AiaFinding (& $script:Inv @((& $script:Root @{ InAIA = $false }), (& $script:Ent @{})))
        $f | Should -Not -BeNullOrEmpty
        & $script:CausesOf $f | Should -Not -Contain 'aia-missing-ca-certificate'
    }
    It 'confirms nothing for a self-signed (root) CA certificate: the script never publishes a root' {
        $root = & $script:Ent @{ Thumbprint = 'AA00'; Role = 'EnterpriseRoot'; Subject = $script:rootSubject; Issuer = $script:rootSubject; SelfIssued = $true }
        $other = & $script:Ent @{ Thumbprint = 'BB00'; CAName = 'Other CA'; Subject = 'CN=Other CA'; InAIA = $true }
        $f = & $script:AiaFinding (& $script:Inv @($root, $other))
        $f | Should -Not -BeNullOrEmpty
        & $script:CausesOf $f | Should -Not -Contain 'aia-missing-ca-certificate'
    }
    It 'confirms nothing when the certificate is not the one the CA''s Enrollment Services object carries' {
        $f = & $script:AiaFinding (& $script:Inv @((& $script:Root), (& $script:Ent @{ InEnrollmentServices = $false })))
        if ($null -ne $f) { & $script:CausesOf $f | Should -Not -Contain 'aia-missing-ca-certificate' }
    }
    It 'confirms nothing when the CA was not read (the finding is not Confirmed)' {
        $f = & $script:AiaFinding (& $script:Inv @((& $script:Root), (& $script:Ent @{ Sources = @('AD:EnrollmentServices') })))
        $f | Should -Not -BeNullOrEmpty
        & $script:CausesOf $f | Should -Not -Contain 'aia-missing-ca-certificate'
    }
}

Describe 'RP-16 (Web Enrollment over HTTPS with Extended Protection): AUDIT-6B A6B-06' {
    It 'sets and verifies Extended Protection (Required) on /CertSrv as well as Require SSL' {
        $s = [string](& $script:Entry 'RP-16').Script
        $s | Should -Match 'extendedProtection\.tokenChecking:"?Require'
        $s | Should -Match 'windowsAuthentication'
        $s | Should -Match "Result: nothing to do - SSL is required and Extended Protection is Required"
        $s | Should -Match "\('Undo: "
    }
    It 'refuses a site without an HTTPS binding, and says "Extended Protection" in why the fix works only because it sets it' {
        $e = & $script:Entry 'RP-16'
        [string]$e.Script | Should -Match 'has no https binding'
        [string]$e.WhyTheFixWorks | Should -Match 'sets Extended Protection'
        [string]$e.HowToUndo | Should -Match 'Undo:'
        [string]$e.Repairs | Should -Be 'web-enrollment-windows-signin-http'
        [string]$e.StateWhy | Should -Match 'FIX-6'
        $t = & $script:Shape $e
        $t.Offerable | Should -BeTrue -Because (@($t.Missing) -join ', ')
    }
    It 'the engine confirms the cause on the ESC8 finding from the challenge it received over plain HTTP, and only there' {
        $http401 = [pscustomobject]@{ Url = 'http://ca01.corp.example.test/certsrv/'; HttpStatus = 401; AuthSchemes = @('Negotiate', 'NTLM'); Code = 'HTTP_401_403'; Server = 'Microsoft-IIS/10.0' }
        $f = @(& (Get-Module MspkiHealthCheck) { param($h) Test-MspkiWebEnrollment -HostName 'ca01.corp.example.test' -Http $h -CAName 'Example-Root-CA' } $http401)
        $w = @($f | Where-Object { $_.StatusCode -eq 'CONFIG_RISK' })[0]
        $w.Confidence | Should -Be 'Confirmed'
        & $script:CausesOf $w | Should -Contain 'web-enrollment-windows-signin-http'
        $i = @($f | Where-Object { $_.Status -eq 'Information' })[0]
        & $script:CausesOf $i | Should -BeNullOrEmpty
        $basic = [pscustomobject]@{ Url = 'http://ca01.corp.example.test/certsrv/'; HttpStatus = 401; AuthSchemes = @('Basic'); Code = 'HTTP_401_403' }
        @(& (Get-Module MspkiHealthCheck) { param($h) Test-MspkiWebEnrollment -HostName 'ca01.corp.example.test' -Http $h } $basic | Where-Object { $_.StatusCode -eq 'CONFIG_RISK' }).Count | Should -Be 0
    }
    It 'says that Extended Protection on HTTPS was not checked when Web Enrollment answers there' {
        $http403 = [pscustomobject]@{ Url = 'http://ca01.corp.example.test/certsrv/'; HttpStatus = 403; AuthSchemes = @(); Code = 'HTTP_401_403' }
        $https401 = [pscustomobject]@{ Url = 'https://ca01.corp.example.test/certsrv/'; HttpStatus = 401; AuthSchemes = @('Negotiate'); Code = 'HTTP_401_403' }
        $g = @(& (Get-Module MspkiHealthCheck) { param($a, $b) Test-MspkiWebEnrollment -HostName 'ca01.corp.example.test' -Http $a -Https $b } $http403 $https401)
        ($g[0].Evidence -join "`n") | Should -Match 'Extended Protection on HTTPS: not checked'
    }
}
