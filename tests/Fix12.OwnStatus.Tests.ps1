# FIX-12, owner decisions D41 and D42 (VERIFY-2 V2-04 and V2-14).
# D41: watch-list results never change the PKI score or the exit code; they keep their own status (they are still findings, listed and
# shown with their status). A watch-list result is a finding whose only sources are the user's list and the TLS handshake made for it:
# the watch-list stage's own findings and the notes about a listed address the NDES stage did not use. A PKI finding that an address
# from the list helped confirm (the NDES host) keeps its own sources and counts as before.
# D42: the OCSP response-cache note (Information, STALE_DATA) is information only and never changes the exit code. A real stale answer
# (Warning or Fail) still does. example.test only.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    foreach ($f in @('GuiModel.ps1', 'GuiView.ps1', 'GuiEntity.ps1', 'GuiMission.ps1')) { . (Join-Path (Join-Path $script:RepoRoot 'src\Gui') $f) }
    $script:New = {
        param([string]$Category, [string]$Status, [string]$Code, [string[]]$Sources, [string]$Target = 'Example-Sub-CA2')
        InModuleScope MspkiHealthCheck -Parameters @{ C = $Category; S = $Status; K = $Code; Src = $Sources; T = $Target } {
            param($C, $S, $K, $Src, $T)
            New-MspkiFinding -Stage 'Probe' -Category $C -Target $T -Status $S -StatusCode $K -Confidence 'Confirmed' -Sources $Src -Message ('Test finding ({0} {1}).' -f $S, $K)
        }
    }
    $script:Exit = { param([object[]]$F) InModuleScope MspkiHealthCheck -Parameters @{ F = $F } { param($F) Get-MspkiExitCode -Findings $F } }
    $script:Pass = & $script:New 'CA' 'Pass' 'OK' @('AD:EnrollmentServices')
    $script:WatchWarn = & $script:New 'Identity' 'Warning' 'TIMEOUT' @('User:WatchAddress', 'TLS:Handshake') 'Watched address ndes01.corp.example.test:8443'
    $script:WatchFail = & $script:New 'Identity' 'Fail' 'OBJECT_EXPIRED' @('User:WatchAddress', 'TLS:Handshake') 'Watched address www.example.test'
    $script:WatchNote = & $script:New 'NDES' 'Information' 'NOT_APPLICABLE' @('User:WatchAddress') 'enroll.corp.example.test'
    $script:NdesHost = & $script:New 'NDES' 'Warning' 'SERVICE_FAILING' @('AD:Templates', 'User:WatchAddress') 'ndes01.corp.example.test'
    $script:OcspCache = & $script:New 'OCSP' 'Information' 'STALE_DATA' @('Cert:AIA')
    $script:OcspStale = & $script:New 'OCSP' 'Warning' 'STALE_DATA' @('Cert:AIA')
}

Describe 'D41: watch-list results never change the exit code' {
    It 'a watched address that timed out (Warning) leaves a healthy run at 0' {
        & $script:Exit @($script:Pass, $script:WatchWarn) | Should -Be 0
    }
    It 'a watched address with an expired certificate (Fail) leaves a healthy run at 0' {
        & $script:Exit @($script:Pass, $script:WatchFail) | Should -Be 0
    }
    It 'a note about a listed address the NDES stage did not use leaves a healthy run at 0' {
        & $script:Exit @($script:Pass, $script:WatchNote) | Should -Be 0
    }
    It 'a PKI finding that a listed address helped confirm still counts (control)' {
        & $script:Exit @($script:Pass, $script:NdesHost, $script:WatchWarn) | Should -Be 3
    }
    It 'keeps their own status: the findings are unchanged' {
        $script:WatchWarn.Status | Should -Be 'Warning'
        $script:WatchFail.Status | Should -Be 'Fail'
    }
    It 'says so in the exit-code explanation' {
        $i = InModuleScope MspkiHealthCheck -Parameters @{ F = @($script:Pass, $script:WatchWarn, $script:WatchFail) } { param($F) Get-MspkiExitCodeInfo -Code 0 -Findings $F }
        $i.Note | Should -Match '2 watch-list results keep their own status and do not change the exit code'
    }
}

Describe 'D42: the OCSP response-cache note never changes the exit code' {
    It 'leaves a healthy run at 0 (it was 2)' {
        & $script:Exit @($script:Pass, $script:OcspCache) | Should -Be 0
    }
    It 'a real stale OCSP answer (Warning) still counts (control)' {
        & $script:Exit @($script:Pass, $script:OcspStale) | Should -Be 3
    }
    It 'says so in the exit-code explanation' {
        $i = InModuleScope MspkiHealthCheck -Parameters @{ F = @($script:Pass, $script:OcspCache) } { param($F) Get-MspkiExitCodeInfo -Code 0 -Findings $F }
        $i.Note | Should -Match 'OCSP response-cache note is information only'
    }
}

Describe 'D41: watch-list results never change the PKI score' {
    It 'the overall score and the Publication area are the same with and without a watched Warning or Fail' {
        $pki = @($script:Pass, (& $script:New 'AIA' 'Warning' 'HTTP_404' @('Cert:AIA')))
        $a = Get-MspkiGuiHealthScore -Findings $pki
        $b = Get-MspkiGuiHealthScore -Findings (@($pki) + @($script:WatchWarn, $script:WatchFail, $script:WatchNote))
        $b.Overall | Should -Be $a.Overall
        $pa = @($a.Areas | Where-Object { $_.Key -eq 'Publication' })[0]; $pb = @($b.Areas | Where-Object { $_.Key -eq 'Publication' })[0]
        $pb.Score | Should -Be $pa.Score
    }
    It 'a PKI finding that a listed address helped confirm still counts in the score (control)' {
        $a = Get-MspkiGuiHealthScore -Findings @($script:Pass)
        $b = Get-MspkiGuiHealthScore -Findings @($script:Pass, $script:NdesHost)
        $b.Overall | Should -BeLessThan $a.Overall
    }
}
