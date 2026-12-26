# BUILD-3 Part D (C3-14): a template unpublished from its CA (D10) only moved the count "templates published by no CA" from 19 to 20.
# The consequence an engineer needs is that certificates from it can no longer be renewed. A normal user sees it for the certificates on
# their own computer: a valid certificate in a personal store whose template exists in AD but is published by no Enterprise CA.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:Info = [pscustomobject]@{ Store = 'Cert:\LocalMachine\My'; Thumbprint = 'AB12'; Subject = 'CN=partner01.partner.example.test'; NotAfter = '2027-12-01T17:20:22Z'; Expired = $false; TemplateDisplay = 'Example-CrossForestAuth' }
    $script:Tpl = [pscustomobject]@{ Name = 'Example-CrossForestAuth'; Oid = '1.3.6.1.4.1.311.21.8.1.2' }
    $script:Test = { param($Info, $Published) InModuleScope MspkiHealthCheck -Parameters @{ I = $Info; T = $script:Tpl; P = $Published } { param($I, $T, $P) Test-MspkiLocalTemplateUnpublished -Info $I -Template $T -PublishedNames $P -CAsRead 1 -SupersededBy @() } }
}

Describe 'C3-14: a certificate on this computer from a template that no CA publishes' {
    It 'is a Warning that says it cannot be renewed, with the template and the expiry' {
        $f = & $script:Test $script:Info @('Example-UserAuth', 'Example-ComputerAuth')
        $f | Should -Not -BeNullOrEmpty
        $f.Status | Should -Be 'Warning'
        $f.Category | Should -Be 'LocalEvidence'
        $f.Message | Should -Match 'cannot be renewed'
        $f.Message | Should -Match 'Example-CrossForestAuth'
        $f.Message | Should -Match '2027-12-01'
        @($f.ConfirmedCauses | ForEach-Object Cause) | Should -Contain 'template-unpublished-in-use'   # FIX-6 (RP-35, D23)
        (InModuleScope MspkiHealthCheck -Parameters @{ F = $f } { param($F) (Get-MspkiFindingDiagnosis -Finding $F).Topic }) | Should -Be 'LOCAL_CERT_TEMPLATE_UNPUBLISHED'
    }
    It 'nothing while a CA publishes the template' {
        & $script:Test $script:Info @('Example-CrossForestAuth') | Should -BeNullOrEmpty
    }
    It 'nothing for an expired certificate, or when no CA could be read' {
        $old = $script:Info.PSObject.Copy(); $old.Expired = $true
        & $script:Test $old @() | Should -BeNullOrEmpty
        (InModuleScope MspkiHealthCheck -Parameters @{ I = $script:Info; T = $script:Tpl } { param($I, $T) Test-MspkiLocalTemplateUnpublished -Info $I -Template $T -PublishedNames @() -CAsRead 0 }) | Should -BeNullOrEmpty
    }
}
