# Planted live in a lab: an NDES server names a template that does not exist in the directory at all. The product called it "unpublished", gave a template clean-up as
# the first cause and offered the script that publishes a template, which cannot work for a name that no template has.
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:run = {
        param([string]$Asked = 'Example-Device', [string[]]$InAd = @('Example-Other', 'Example-Web'), [string[]]$Published = @('Example-Other'), [bool]$TemplatesRead = $true)
        InModuleScope MspkiHealthCheck -Parameters @{ A = $Asked; D = $InAd; P = $Published; R = $TemplatesRead } {
            param($A, $D, $P, $R)
            Mock Get-MspkiNdesTemplateConfig { [pscustomobject]@{ HostName = $HostName; Outcome = 'Read'; Detail = ''; Templates = @{ EncryptionTemplate = $A; GeneralPurposeTemplate = 'Example-Other'; SignatureTemplate = 'Example-Other' }; ElapsedMs = 5 } }
            $inv = [pscustomobject]@{ TemplatesRead = $R; Templates = @($D | ForEach-Object { [pscustomobject]@{ Name = $_; DisplayName = $_ } }); EnterpriseCAs = @([pscustomobject]@{ Name = 'Example-Sub-CA'; DnsHostName = 'sub-ca01.corp.example.test'; Templates = $P }) }
            $f = @(Test-MspkiNdesTemplatePublication -Links @([pscustomobject]@{ Host = 'ndes01.corp.example.test'; CA = 'Example-Sub-CA' }) -Inventory $inv -TimeoutSeconds 2 | Where-Object { $_.Status -eq 'Fail' })
            [void](Add-MspkiFindingDiagnosis -Findings $f); [void](Add-MspkiFindingFixScript -Findings $f)
            $f
        }
    }
    $script:offered = { param($F) @($F.PSObject.Properties['FixScripts'] | ForEach-Object { $_.Value } | Where-Object { $_ } | ForEach-Object { [string]$_ }) }
}

Describe 'NDES names a template that does not exist' {
    It 'says that it does not exist, gives the wrong name as the first cause, and offers no script' {
        $f = @(& $script:run)
        $f.Count | Should -Be 1
        $f[0].Severity | Should -Be 'High'
        $f[0].Message | Should -Match 'the template Example-Device, which does not exist in Active Directory'
        $f[0].Diagnosis.Topic | Should -Be 'NDES_TEMPLATE_MISSING'
        $f[0].Diagnosis.Causes[0].Id | Should -Be 'wrong-name'
        @($f[0].ConfirmedCauses | Where-Object { $_ }).Count | Should -Be 0
        @(& $script:offered $f[0]) | Should -Not -Contain 'RP-17'
    }
    It 'a template that exists but is not published keeps its finding, its cause and its script' {
        $f = @(& $script:run -InAd @('Example-Device', 'Example-Other'))
        $f.Count | Should -Be 1
        $f[0].Message | Should -Match 'which its CA Example-Sub-CA does not publish'
        $f[0].Diagnosis.Topic | Should -Be 'NDES_TEMPLATE_UNPUBLISHED'
        @($f[0].ConfirmedCauses)[0].Cause | Should -Be 'service-template-unpublished'
    }
    It 'nothing is claimed about the directory when its template list was not read' {
        $f = @(& $script:run -TemplatesRead $false -InAd @())
        $f[0].Message | Should -Match 'does not publish'
        $f[0].Message | Should -Not -Match 'does not exist'
    }
}