# BUILD-4 Part E4: product defects found while building the second tree's sub CA and running scenarios there (docs/SCENARIOS.md
# section 2.3, B4-nn). Synthetic example.test data only.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
}

Describe 'B4-05: directory times are UTC, whatever the time zone of this computer' {
    It 'reads a directory time with no time kind (as DirectorySearcher and DirectoryEntry return it) as UTC' {
        $t = InModuleScope MspkiHealthCheck { ConvertTo-MspkiIsoTime ([DateTime]::new(2026, 12, 2, 5, 0, 0, [DateTimeKind]::Unspecified)) }
        $t | Should -Be '2026-12-02T05:00:00Z'
    }
    It 'still converts a local time and keeps a UTC time' {
        $local = [DateTime]::new(2026, 12, 2, 5, 0, 0, [DateTimeKind]::Local)
        InModuleScope MspkiHealthCheck -Parameters @{ L = $local } { param($L) ConvertTo-MspkiIsoTime $L } | Should -Be ($local.ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ'))
        InModuleScope MspkiHealthCheck { ConvertTo-MspkiIsoTime ([DateTime]::new(2026, 12, 2, 5, 0, 0, [DateTimeKind]::Utc)) } | Should -Be '2026-12-02T05:00:00Z'
        InModuleScope MspkiHealthCheck { ConvertTo-MspkiIsoTime '20261202050000.0Z' } | Should -Be '20261202050000.0Z'
    }
}

Describe 'B4-09: a refused CIM read is a permission refusal, and the local service list does not decide the exit code' {
    It 'classifies a CIM "access denied" (generic HResult 0x80131500) as PermissionDenied, not Error' {
        $cim = [pscustomobject]@{ PSTypeName = 'Microsoft.Management.Infrastructure.CimException'; Message = 'Access denied'; HResult = -2146233088; NativeErrorCode = 'AccessDenied'; InnerException = $null }
        $i = InModuleScope MspkiHealthCheck -Parameters @{ X = $cim } { param($X) Get-MspkiErrorInfo $X }
        $i.Class | Should -Be 'PermissionDenied'
        $other = [pscustomobject]@{ PSTypeName = 'Microsoft.Management.Infrastructure.CimException'; Message = 'Invalid class'; HResult = -2146233088; NativeErrorCode = 'InvalidClass'; InnerException = $null }
        (InModuleScope MspkiHealthCheck -Parameters @{ X = $other } { param($X) Get-MspkiErrorInfo $X }).Class | Should -Be 'Error'
    }
    It 'treats a refused list of the local services as a check a normal user cannot always complete (a batch sign-in may not list services)' {
        $f = InModuleScope MspkiHealthCheck { New-MspkiFinding -Category 'IntuneConnector' -Target 'ws01' -Status 'Skipped' -StatusCode 'PERMISSION_DENIED' -Sources 'Local:Win32_Service' -Message 'Permission denied while reading the Windows services of this computer.' }
        InModuleScope MspkiHealthCheck -Parameters @{ F = $f } { param($F) Test-MspkiAdminOnlyFinding -Finding $F } | Should -BeTrue
        InModuleScope MspkiHealthCheck -Parameters @{ F = $f } { param($F) Test-MspkiUserRefusedFinding -Finding $F } | Should -BeFalse
    }
}
