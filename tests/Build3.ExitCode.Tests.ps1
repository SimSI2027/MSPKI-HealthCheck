# BUILD-3 C2 (C3-06): with -IncludeIssuedCertificates on a computer that has no CA database reader, the run was "incomplete" (5) for
# both accounts. REQUIREMENTS section 2 says the missing reader does not make a run incomplete, and D19 says the CA database reads never
# decide 5 or 6 by themselves. A missing component on another computer (any other UNSUPPORTED) still gives 5.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:Exit = { param([object[]]$F) InModuleScope MspkiHealthCheck -Parameters @{ F = $F } { param($F) Get-MspkiExitCode -Findings $F } }
    $script:Info = { param([int]$C, [object[]]$F) InModuleScope MspkiHealthCheck -Parameters @{ C = $C; F = $F } { param($C, $F) Get-MspkiExitCodeInfo -Code $C -Findings $F } }
    $script:Mk = {
        param([string]$Status, [string]$Code, [string[]]$Sources = @('t'))
        New-MspkiFinding -Category 'CA' -Target 'Example-Sub-CA2' -Status $Status -StatusCode $Code -Sources $Sources -Message 'The certificates issued by Example-Sub-CA2 were not read: the CA database reader is not installed on this computer.'
    }
    $script:Warn = { New-MspkiFinding -Category 'CA' -Target 'x' -Status 'Warning' -StatusCode 'CONFIG_RISK' -Sources @('t') -Message 'w' }
    $script:ReaderMissing = { & $script:Mk 'Skipped' 'UNSUPPORTED' @('CA:CertificateAuthority.View') }
}

Describe 'C3-06: the CA database reader that is not installed does not make a run incomplete' {
    It 'a run with warnings and the reader missing for three CAs exits 3, not 5' {
        & $script:Exit @((& $script:Warn), (& $script:ReaderMissing), (& $script:ReaderMissing), (& $script:ReaderMissing)) | Should -Be 3
    }
    It 'with nothing else to say the run exits 0' {
        & $script:Exit @((& $script:ReaderMissing)) | Should -Be 0
    }
    It 'any other UNSUPPORTED check is still incomplete (5)' {
        $other = & $script:Mk 'Skipped' 'UNSUPPORTED' @('Local:CertEnroll')
        & $script:Exit @((& $script:Warn), $other) | Should -Be 5
    }
    It 'the exit-code explanation names the reader among the checks not counted' {
        $i = & $script:Info 3 @((& $script:Warn), (& $script:ReaderMissing))
        $i.Note | Should -Match 'reader'
        $i.Note | Should -Match 'not change the exit code'
    }
}
