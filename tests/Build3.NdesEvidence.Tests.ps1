# BUILD-3 E4 (C3-19): the NDES evidence from a CA database asked only for the two standard RA templates. In the lab the valid RA certificates
# come from copies of them (same purpose: Certificate Request Agent EKU, subject from the request), which the same run already recognises
# as NDES RA templates; the standard ones were revoked, so the CA server's run said "0 issued certificates from the NDES templates".

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:Inv = [pscustomobject]@{ TemplatesRead = $true; Templates = @(
            [pscustomobject]@{ Name = 'CEPEncryption'; DisplayName = 'CEP Encryption'; Oid = '1.3.6.1.4.1.311.21.8.1.1.22'; Eku = @('1.3.6.1.4.1.311.20.2.1'); ApplicationPolicies = @(); NameFlag = 1 },
            [pscustomobject]@{ Name = 'Example-NDES-02'; DisplayName = 'Example NDES CEP Encryption'; Oid = '1.3.6.1.4.1.311.21.8.1.2.3'; Eku = @('1.3.6.1.4.1.311.20.2.1'); ApplicationPolicies = @(); NameFlag = 1 },
            [pscustomobject]@{ Name = 'Example-UserAuth'; DisplayName = 'Example User Authentication'; Oid = '1.3.6.1.4.1.311.21.8.1.2.4'; Eku = @('1.3.6.1.5.5.7.3.2'); ApplicationPolicies = @(); NameFlag = 0 }) }
}

Describe 'C3-19: NDES evidence asks the CA database for copies of the RA templates too' {
    It 'includes the OID of a template with the NDES RA purpose, and not of an unrelated template' {
        $k = @(InModuleScope MspkiHealthCheck -Parameters @{ I = $script:Inv } { param($I) Get-MspkiNdesTemplateKey -Inventory $I } | ForEach-Object { $_ })
        $k | Should -Contain 'CEPEncryption'
        $k | Should -Contain '1.3.6.1.4.1.311.21.8.1.2.3'
        $k | Should -Not -Contain '1.3.6.1.4.1.311.21.8.1.2.4'
    }
}
