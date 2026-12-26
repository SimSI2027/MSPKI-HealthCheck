# Batch 2 item 5: "Observed in this run" only for evidence this run produced. The NTAuth walkthrough must not say "the CA lists this
# generation" when the CA was not read; the CA version of each generation (read from the certificates themselves) separates a renewal
# (the version rises) from a reinstall with the same name (both V0.0). example.test only.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:Gen = {
        param([string]$Tp, [string]$Life, [string]$Conf, [string]$Basis, [string]$Ver, [int]$CertIdx, [bool]$InAia, [int]$FromYear)
        [pscustomobject]@{ Thumbprint = $Tp; Subject = 'CN=Example Issuing CA, DC=corp, DC=example, DC=test'; CAName = 'Example Issuing CA'
            NotBefore = [datetime]::new($FromYear, 7, 1, 0, 0, 0, [DateTimeKind]::Utc); NotAfter = [datetime]::new($FromYear + 2, 7, 1, 0, 0, 0, [DateTimeKind]::Utc)
            Lifecycle = $Life; LifecycleConfidence = $Conf; LifecycleBasis = $Basis; CAVersion = $Ver; CertIndex = $CertIdx; InAIA = $InAia; InNTAuth = $true }
    }
    $script:Diagnose = {
        param([object[]]$Gens)
        $f = InModuleScope MspkiHealthCheck -Parameters @{ G = $Gens } { param($G) @(Test-MspkiNtAuthAiaMatch -CACertificates $G -Now ([datetime]::new(2026, 11, 29, 0, 0, 0, [DateTimeKind]::Utc))) }
        $w = @($f | Where-Object { [string]$_.StatusCode -eq 'CONFIG_MISMATCH' })[0]
        $w | Should -Not -BeNullOrEmpty
        [pscustomobject]@{ Finding = $w; Diagnosis = (Get-MspkiFindingDiagnosis -Finding $w) }
    }
}

Describe 'Item 5: the NTAuth walkthrough observes only what this run saw' {
    It 'ranks "rebuilt or reinstalled" first, as a hint and not as proof, when both generations are V0.0 and the CA was not read (round-0 lab shape)' {
        $r = & $script:Diagnose @(
            (& $script:Gen 'AA01' 'Current' 'Referenced' 'cACertificate on the Enrollment Services object' 'V0.0' 0 $true 2026),
            (& $script:Gen 'AA02' 'Historical' 'Inferred' 'Inferred: belongs to the CA but is not the cACertificate on the Enrollment Services object' 'V0.0' 0 $false 2026))
        @($r.Finding.Evidence) -join ' ' | Should -Match 'lifecycle: Historical \(Inferred'
        @($r.Finding.Evidence) -join ' ' | Should -Match 'same version: fits a reinstall'
        $top = @($r.Diagnosis.Causes)[0]
        $top.Id | Should -Be 'earlier-installation'
        $top.Supported | Should -BeFalse -Because 'the CA was not read (D114)'
        (@($top.Because) -join ' ') | Should -Match 'same CA version'
        $ren = @($r.Diagnosis.Causes | Where-Object { $_.Id -eq 'renewal-leftover' })[0]
        $ren.Supported | Should -BeFalse
        (@($ren.Because) -join ' ') | Should -Not -Match 'the CA (itself )?lists'
    }

    It 'ranks the renewal first, observed, when the CA itself confirms the older generation and the version rose' {
        $r = & $script:Diagnose @(
            (& $script:Gen 'BB01' 'Current' 'Confirmed' 'CA signing certificate index 1 of 2' 'V1.1' 1 $true 2026),
            (& $script:Gen 'BB02' 'Historical' 'Confirmed' 'CA signing certificate index 0 of 2' 'V0.0' 0 $false 2025))
        $top = @($r.Diagnosis.Causes)[0]
        $top.Id | Should -Be 'renewal-leftover'
        $top.Supported | Should -BeTrue
        (@($top.Because) -join ' ') | Should -Match 'the CA itself lists this generation'
        (@($top.Because) -join ' ') | Should -Match 'version'
    }

    It 'marks no cause as observed when nothing this run read separates them' {
        $r = & $script:Diagnose @(
            (& $script:Gen 'CC01' 'Current' 'Referenced' 'cACertificate on the Enrollment Services object' '' 0 $true 2026),
            (& $script:Gen 'CC02' 'Historical' 'Inferred' 'Inferred: not the cACertificate on the Enrollment Services object' '' 0 $false 2025))
        @($r.Diagnosis.Causes | Where-Object { $_.Supported }).Count | Should -Be 0
        $r.Diagnosis.Basis | Should -Be 'Typical'
    }
}
