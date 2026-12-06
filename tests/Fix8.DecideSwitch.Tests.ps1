# FIX-8 (VERIFY-1 V1-12): a switch the user must decide (RP-41's -NoValidCertificateLeft) is shown as a value to decide, never as
# "Nothing to fill": the printed command holds -Name:<REPLACE-ME:...> (it does not parse until the user writes $true or $false), and the
# value counts as left to fill. Example names only.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:Entry = {
        param([bool]$Decide = $true)
        $sw = @{ Name = 'NoValidCertificateLeft'; Required = $false; Default = ''; Description = 'Decide: $true only when no certificate this CA issued is still valid.' }
        if ($Decide) { $sw['Decide'] = $true }
        @{
            Id = 'RP-90'; Title = 'Test entry RP-90'; ScriptName = 'Fix-Test90.ps1'
            AppliesTo = @(@{ StatusCode = 'SERVICE_STOPPED'; Topic = 'CA_SERVICE_STOPPED' })
            Repairs = 'ca-service-stopped'; State = 'Offerable'; StateWhy = ''; Class = 'Repair'
            WhyItHappens = 'why'; WhyTheFixWorks = 'works'; RightsNeeded = 'local administrator'; WhereToRun = 'on the CA host'
            Parameters = @($sw, @{ Name = 'BackupPath'; Required = $false; Default = 'x'; Description = 'where the backup goes' })
            HowToVerify = 'verify'; HowToUndo = 'undo'; RiskLevel = 'Low: starts a service.'; RestartImpact = 'None: the service is not running.'
            ProvenOn = '2026-12-01 (FIX-4)'
            Proof = @{ Session = 'FIX-4'; Injected = '2026-12-01'; Detected = '2026-12-01'; Fixed = '2026-12-01'; Verified = '2026-12-01'; Undone = '2026-12-01'; UndoHow = 'the inject' }
            Script = "param([switch]`$NoValidCertificateLeft, [string]`$BackupPath = 'x')`r`n# 1. Precheck`r`n# 2. Backup`r`n# 3. Change`r`n# 4. Verify`r`nWrite-Output 'Result: fixed'"
        }
    }
    $script:View = {
        param($Entry)
        & (Get-Module MspkiHealthCheck) {
            param($E)
            $f = [pscustomobject]@{ Id = 'F0001'; Status = 'Fail'; StatusCode = 'SERVICE_STOPPED'; Category = 'CA'; Target = 'Example-Sub-CA'; Endpoint = ''; RelatedCA = 'Example-Sub-CA'; Confidence = 'Confirmed'
                Message = 'Certificate Services on the CA host sub-ca01.corp.example.test is not running.'; Diagnosis = [pscustomobject]@{ Topic = 'CA_SERVICE_STOPPED' } }
            Add-MspkiConfirmedCause -Finding $f -Cause 'ca-service-stopped' -Evidence 'The service state was read: Stopped.'
            @(Get-MspkiFixScriptView -Finding $f -Catalog @($E))[0]
        } $Entry
    }
}

Describe 'V1-12: a switch to decide is a value left to fill' {
    It 'shows it as "You must decide", counts it, and puts -Name: with a REPLACE-ME placeholder on the command line' {
        $v = & $script:View (& $script:Entry)
        $p = @($v.Parameters | Where-Object { $_.Name -eq 'NoValidCertificateLeft' })[0]
        $p.Kind | Should -Be 'Decide'
        $p.KindText | Should -Be 'You must decide'
        $v.LeftToFill | Should -Be 1
        $v.LeftText | Should -Not -Match 'Nothing to fill'
        $v.LeftText | Should -Match 'NoValidCertificateLeft'
        $v.Command | Should -Match ([regex]::Escape('-NoValidCertificateLeft:<REPLACE-ME:'))
        $v.Command | Should -Match ([regex]::Escape('$true or $false>'))
    }
    It 'leaves a plain optional switch as it was (off unless added)' {
        $v = & $script:View (& $script:Entry -Decide $false)
        $p = @($v.Parameters | Where-Object { $_.Name -eq 'NoValidCertificateLeft' })[0]
        $p.Kind | Should -Be 'Default'
        $v.LeftToFill | Should -Be 0
    }
    It 'the printed command does not run until the value is written (it does not parse)' {
        $v = & $script:View (& $script:Entry)
        $e = $null; [void][System.Management.Automation.Language.Parser]::ParseInput([string]$v.Command, [ref]$null, [ref]$e)
        @($e).Count | Should -BeGreaterThan 0
        $ok = $null; [void][System.Management.Automation.Language.Parser]::ParseInput(([string]$v.Command).Replace('<REPLACE-ME:$true or $false>', '$true'), [ref]$null, [ref]$ok)
        @($ok).Count | Should -Be 0
    }
    It 'RP-41 marks -NoValidCertificateLeft as a switch to decide' {
        $d = Import-PowerShellDataFile (Join-Path $script:RepoRoot 'src\Knowledge\FixScripts.Directory.psd1')
        $e = @($d.Entries | Where-Object { $_.Id -eq 'RP-41' })[0]
        $p = @($e.Parameters | Where-Object { $_.Name -eq 'NoValidCertificateLeft' })[0]
        $p.Decide | Should -BeTrue
    }
}
