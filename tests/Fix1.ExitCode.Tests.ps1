# FIX-1 item 2.7 (PD-11): a check that is not applicable, or that this tool skips by design, does not make the run "incomplete".
# The lab shape (generic names): with every fault repaired the run still ended with exit code 5, because the question "does the NDES
# host run the Intune connector" is never asked of another computer and was reported as Skipped / UNSUPPORTED. Wherever a working NDES
# host existed, the exit code could therefore never be 0, 2 or 3.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    foreach ($f in 'GuiModel.ps1') { . (Join-Path $script:RepoRoot ('src\Gui\' + $f)) }
    . (Join-Path $PSScriptRoot 'Batch2Fixture.ps1')
    $script:Exit = { param([object[]]$F, [switch]$Incomplete) InModuleScope MspkiHealthCheck -Parameters @{ F = $F; I = [bool]$Incomplete } { param($F, $I) Get-MspkiExitCode -Findings $F -Incomplete:$I } }
    # The Intune connector stage for a confirmed NDES host that is another computer (nothing is probed: the stage reads local evidence only).
    $script:Intune = {
        InModuleScope MspkiHealthCheck {
            [void](Initialize-MspkiRun)
            $r = Test-MspkiIntuneConnector -Local $null -ComputerName 'web01' -DnsDomain 'corp.example.test' -NdesHosts @([pscustomobject]@{ Host = 'ndes01.corp.example.test'; Classification = 'ConfirmedEndpoint'; Confirmed = $true })
            @($r | Where-Object { $_.Target -eq 'ndes01.corp.example.test' })[0]
        }
    }
    $script:Pass = { New-MspkiFinding -Category 'CA' -Target 'x' -Status 'Pass' -StatusCode 'OK' -Sources 't' -Message 'fine' }
    $script:Warn = { New-MspkiFinding -Category 'CDP' -Target 'x' -Status 'Warning' -StatusCode 'CONFIG_RISK' -Sources 't' -Message 'LDAP only' }
}

Describe 'Item 2.7 (PD-11): what makes a run incomplete' {
    It 'the Intune connector question about another host (never asked by this tool) is "not applicable", not "unsupported"' {
        $f = & $script:Intune
        $f | Should -Not -BeNullOrEmpty
        $f.StatusCode | Should -Be 'NOT_APPLICABLE'
        $f.Status | Should -Be 'Skipped'
        $f.Message | Should -Match 'was not checked'
        $f.Message | Should -Match 'by design|does not ask other computers|only looked for on this computer'
    }

    It 'a healthy run with a working NDES host on another computer exits 0, and with warnings 3 (was always 5)' {
        $i = & $script:Intune
        & $script:Exit @((& $script:Pass), $i) | Should -Be 0
        & $script:Exit @((& $script:Pass), (& $script:Warn), $i) | Should -Be 3
    }

    It 'a finding with the status NotApplicable never makes the run incomplete, whatever its code' {
        $na = New-MspkiFinding -Category 'AIA' -Target 'x' -Status 'NotApplicable' -StatusCode 'UNSUPPORTED' -Sources 't' -Message 'A file:// address is not something this tool fetches.'
        & $script:Exit @((& $script:Pass), $na) | Should -Be 0
        $skipNet = New-MspkiFinding -Category 'CA' -Target 'x' -Status 'Skipped' -StatusCode 'NOT_APPLICABLE' -Sources 't' -Message 'CA properties were not read because -SkipNetwork was used.'
        & $script:Exit @((& $script:Pass), $skipNet) | Should -Be 0
    }

    It 'still calls a run incomplete (5) when a check the tool makes could not be completed' {
        $unsup = New-MspkiFinding -Category 'Run' -Target '.NET Framework' -Status 'Warning' -StatusCode 'UNSUPPORTED' -Sources 't' -Message 'Signatures cannot be checked on this computer.'
        & $script:Exit @((& $script:Pass), $unsup) | Should -Be 5
        $err = New-MspkiFinding -Category 'Run' -Target 'Analysis' -Status 'Error' -StatusCode 'INTERNAL_ERROR' -Sources 't' -Message 'Unexpected error.'
        & $script:Exit @((& $script:Pass), $err) | Should -Be 5
        $noAnswer = New-MspkiFinding -Category 'CA' -Target 'x' -Status 'Warning' -StatusCode 'CA_NO_ANSWER' -Sources 't' -Message 'could not be read'
        & $script:Exit @((& $script:Pass), $noAnswer) | Should -Be 5
        $notTested = New-MspkiFinding -Category 'CES' -Target 'x' -Status 'Skipped' -StatusCode 'NOT_TESTED' -Sources 't' -Message 'could not be tested'
        & $script:Exit @((& $script:Pass), $notTested) | Should -Be 5
        & $script:Exit @((& $script:Pass)) -Incomplete | Should -Be 5
    }

    It 'keeps the order 4 > 6 > 5 > 3 > 2 > 0' {
        $fail = New-MspkiFinding -Category 'NDES' -Target 'x' -Status 'Fail' -StatusCode 'SERVICE_FAILING' -Sources 't' -Message 'failing'
        $denied = New-MspkiFinding -Category 'CA' -Target 'x' -Status 'Skipped' -StatusCode 'PERMISSION_DENIED' -Sources 't' -Message 'refused'
        $unsup = New-MspkiFinding -Category 'Run' -Target 'x' -Status 'Warning' -StatusCode 'UNSUPPORTED' -Sources 't' -Message 'unsupported'
        $info = New-MspkiFinding -Category 'Identity' -Target 'x' -Status 'Information' -StatusCode 'NOT_CONFIGURED' -Sources 't' -Message 'no PTR'
        & $script:Exit @($fail, $denied, $unsup, (& $script:Warn), $info) | Should -Be 4
        & $script:Exit @($denied, $unsup, (& $script:Warn), $info) | Should -Be 6
        & $script:Exit @($unsup, (& $script:Warn), $info) | Should -Be 5
        & $script:Exit @((& $script:Warn), $info) | Should -Be 3
        & $script:Exit @($info, (& $script:Pass)) | Should -Be 2
    }

    It 'explains code 5 with the findings that decide it, and never lists a by-design skip among them' {
        $i = & $script:Intune
        $notTested = New-MspkiFinding -Category 'CES' -Target 'x' -Status 'Skipped' -StatusCode 'NOT_TESTED' -Sources 't' -Message 'could not be tested'
        $info = InModuleScope MspkiHealthCheck -Parameters @{ F = @($i, $notTested) } { param($F) Get-MspkiExitCodeInfo -Code 5 -Findings $F }
        $info.DriverIds | Should -Contain ([string]$notTested.Id)
        $info.DriverIds | Should -Not -Contain ([string]$i.Id)
        $info.Meaning | Should -Match 'could not be completed'
    }

    It 'documents every exit code in REQUIREMENTS.md and in the README, with what does not count as incomplete' {
        $req = [System.IO.File]::ReadAllText((Join-Path $script:RepoRoot 'docs\REQUIREMENTS.md'))
        $req | Should -Match '(?s)Exit codes.*NotApplicable.*by\s+design'
        foreach ($c in 0, 2, 3, 4, 5, 6) { $req | Should -Match ('\| `{0}` \|' -f $c) }
    }

    It 'still treats the by-design skip as outside the tool''s reach in the coverage model (not counted), also in results written before this fix' {
        foreach ($code in @('NOT_APPLICABLE', 'UNSUPPORTED')) {
            $i = [pscustomobject]@{ Id = 'IC'; Category = 'IntuneConnector'; Status = 'Skipped'; Severity = 'None'; StatusCode = $code; Target = 'ndes01.corp.example.test'; Message = 'Whether the NDES host ndes01.corp.example.test runs the Intune Certificate Connector was not checked'
                Sources = @('Local:Win32_Service'); Evidence = @(); Confidence = 'Unknown'; EntityIds = @(); Notes = ''; Role = 'IntuneConnector'; Endpoint = ''; RelatedCA = '' }
            $f = @(& $script:FullFindings | Where-Object { $_.Category -ne 'IntuneConnector' }) + @($i)
            $c = @((& $script:AreaOf (& $script:Cov $f) 'Services').Checks | Where-Object { $_.Id -eq 'services.intune' })[0]
            $c.State | Should -Be 'Beyond' -Because $code
            (& $script:Cov $f).State | Should -Be 'Full' -Because $code
        }
    }
}
