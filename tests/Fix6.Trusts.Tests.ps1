# FIX-6 D3 (docs/SCENARIOS.md 2.3, TF-01, TF-02, TF-04): what the run says about the forest and its trusts.
# TF-01: a forest trust names every namespace of the partner forest (its top-level names, read from this forest's own trust object).
# TF-02: the trust's Kerberos encryption setting (msDS-SupportedEncryptionTypes on the trusted domain object) is reported.
# TF-04: the forest functional level is named also when the .NET enum has no member for it (level 10 gave "Unknown").
# TF-03 (whether the trust can be used from here) needs an owner decision: it would contact hosts of another forest (rule 4).

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
}

Describe 'TF-04: the forest functional level' {
    It 'names level 10 when the enum says Unknown, and keeps a known mode as it is' {
        InModuleScope MspkiHealthCheck { ConvertTo-MspkiForestModeText -Mode 'Unknown' -Level 10 } | Should -Be 'Windows Server 2025 (functional level 10)'
        InModuleScope MspkiHealthCheck { ConvertTo-MspkiForestModeText -Mode 'Windows2016Forest' -Level 7 } | Should -Be 'Windows2016Forest'
        InModuleScope MspkiHealthCheck { ConvertTo-MspkiForestModeText -Mode 'Unknown' -Level 12 } | Should -Be 'functional level 12 (newer than this computer''s .NET Framework knows)'
    }
}

Describe 'TF-01 and TF-02: the trust evidence line' {
    It 'names every namespace of the partner forest and the trust''s encryption setting' {
        $tr = [pscustomobject]@{ Source = 'Forest'; TargetName = 'partner.example.test'; TrustType = 'Forest'; TrustDirection = 'Inbound'; Namespaces = @('partner.example.test', 'partner2.example.test'); EncryptionRead = $true; Encryption = $null }
        $l = InModuleScope MspkiHealthCheck -Parameters @{ T = $tr } { param($T) Format-MspkiTrustEvidence -Trust $T }
        $l | Should -Match '^Trust \(Forest\): partner\.example\.test Forest Inbound'
        $l | Should -Match 'namespaces of the partner forest: partner\.example\.test, partner2\.example\.test'
        $l | Should -Match 'Kerberos encryption types: not set on the trust object'
    }
    It 'reads the encryption types as names' {
        InModuleScope MspkiHealthCheck { Get-MspkiTrustEncryptionText -Value 24 } | Should -Be 'AES128, AES256'
        InModuleScope MspkiHealthCheck { Get-MspkiTrustEncryptionText -Value 4 } | Should -Match '^RC4'
        InModuleScope MspkiHealthCheck { Get-MspkiTrustEncryptionText -Value 0 } | Should -Be ''   # measured in the lab: 0 on both trust objects
    }
    It 'an older trust object (no namespaces, encryption not read) keeps the old line' {
        $tr = [pscustomobject]@{ Source = 'Domain'; TargetName = 'branch.example.test'; TrustType = 'TreeRoot'; TrustDirection = 'Bidirectional' }
        InModuleScope MspkiHealthCheck -Parameters @{ T = $tr } { param($T) Format-MspkiTrustEvidence -Trust $T } | Should -Be 'Trust (Domain): branch.example.test TreeRoot Bidirectional'
    }
}