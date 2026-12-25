# LAB-9 (L8-50): a CA in the directory whose server is gone. The run lists what it left behind, entry by entry; all of it exists because of
# one thing, the CA whose server no longer answers, and the Overview leads with that one.
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    foreach ($f in 'GuiModel.ps1', 'GuiView.ps1', 'GuiEntity.ps1', 'GuiMission.ps1') { . (Join-Path $script:RepoRoot ('src\Gui\' + $f)) }
    $script:Make = {
        param([string]$ReadCode = 'DNS_FAIL')
        InModuleScope MspkiHealthCheck -Parameters @{ ReadCode = $ReadCode } {
            param($ReadCode)
            $dn = 'CN=Public Key Services,CN=Services,CN=Configuration,DC=corp,DC=example,DC=test'
            $n = 'Example-Old-CA'; $ep = 'old01.corp.example.test\Example-Old-CA'
            @(
                (New-MspkiFinding -Category 'CA' -Role 'IssuingCA' -Stage 'Discovery' -Status 'Fail' -StatusCode $ReadCode -Severity 'Medium' -Target $n -RelatedCA $n -Endpoint $ep -Sources @('AD:EnrollmentServices', 'CA:GetCAProperty') -Message 'The CA host does not resolve.')
                (New-MspkiFinding -Category 'StaleRef' -Role 'IssuingCA' -Stage 'Analysis' -Status 'Warning' -StatusCode 'DNS_FAIL' -Target $n -RelatedCA $n -Endpoint $ep -Sources @('AD:EnrollmentServices') -Message 'Registered, but its host does not answer.')
                (New-MspkiFinding -Category 'StaleRef' -Role 'IssuingCA' -Stage 'Analysis' -Status 'Warning' -StatusCode 'STALE_REFERENCE' -Target "CN=NTAuthCertificates,$dn" -RelatedCA $n -Sources @('AD:NTAuth') -Message 'The NTAuth store still trusts it.')
                (New-MspkiFinding -Category 'StaleRef' -Role 'IssuingCA' -Stage 'Analysis' -Status 'Warning' -StatusCode 'STALE_REFERENCE' -Target "CN=Another-CA,CN=AIA,$dn" -RelatedCA 'Another-CA' -Sources @('AD:AIA') -Message 'Another CA''s leftover.')
            )
        }
    }
    $script:Link = { param($f) InModuleScope MspkiHealthCheck -Parameters @{ F = $f } { param($F) [void](Add-MspkiFindingCorrelation -Findings $F) }; $f }
    $script:From = { param($x) if ($null -ne $x.PSObject.Properties['FollowsFrom']) { [string]$x.FollowsFrom } else { '' } }
}
Describe 'a CA whose server is gone' {
    It 'what it left behind follows from the one finding about the CA; another CA''s leftover does not' {
        $f = & $script:Link (& $script:Make)
        & $script:From $f[1] | Should -Be ([string]$f[0].Id); & $script:From $f[2] | Should -Be ([string]$f[0].Id)
        & $script:From $f[3] | Should -Be ''; & $script:From $f[0] | Should -Be ''
    }
    It 'a CA that only refused the read, or is stopped, explains no leftover' {
        foreach ($c in 'PERMISSION_DENIED', 'SERVICE_STOPPED') { $f = & $script:Link (& $script:Make -ReadCode $c); & $script:From $f[2] | Should -Be '' -Because $c }
    }
    It 'the score does not change' {
        $a = @(& $script:Make); $b = @(& $script:Link (& $script:Make))
        (Get-MspkiGuiHealthScore -Findings $b -Completed $true -HasCa $true).Score | Should -Be (Get-MspkiGuiHealthScore -Findings $a -Completed $true -HasCa $true).Score
    }
}
