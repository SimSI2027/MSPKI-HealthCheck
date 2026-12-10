# DAY-3 item 1 (ROADMAP N2-1; owner decisions D64 and DAY-3 N2-1): every "needs rights" / "could not check" message names the exact right
# AND the host or CA it applies to: "local Administrators on <host>", "the Read permission on the CA <CA>", "CA Administrator on <CA>".
# Before: "needs rights on the CA host", "administrator rights on that web server", "needs the right to read the CA database".
# Red on the old wording, then green.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:Host1 = 'ca01.corp.example.test'
    $script:Ca1 = 'Example-Issuing-CA'
}

Describe 'Get-MspkiRightPhrase' {
    It 'names the right and the host or CA' {
        InModuleScope MspkiHealthCheck {
            Get-MspkiRightPhrase -Kind LocalAdmin -Name 'web01.corp.example.test' | Should -Be 'local Administrators on web01.corp.example.test'
            Get-MspkiRightPhrase -Kind CaRead -Name 'Example-Issuing-CA' | Should -Be 'the Read permission on the CA Example-Issuing-CA'
            Get-MspkiRightPhrase -Kind CaAdmin -Name 'Example-Issuing-CA' | Should -Be 'CA Administrator on Example-Issuing-CA'
        }
    }
    It 'never returns an empty place when the name is unknown' {
        InModuleScope MspkiHealthCheck {
            Get-MspkiRightPhrase -Kind LocalAdmin -Role 'the CA host' | Should -Be 'local Administrators on the CA host'
            Get-MspkiRightPhrase -Kind CaRead | Should -Be 'the Read permission on this CA'
        }
    }
}

Describe 'Messages name the exact right and the host (behaviour)' {
    It 'CA-side settings refused: the finding names local Administrators on the CA host' {
        $f = @(InModuleScope MspkiHealthCheck -Parameters @{ H = $script:Host1; N = $script:Ca1 } {
            param($H, $N)
            [void](Initialize-MspkiRun)
            $ca = [pscustomobject]@{ Name = $N; Properties = [pscustomobject]@{ CATypeName = 'EnterpriseSubordinate' } }
            $cfg = [pscustomobject]@{ Outcome = 'Denied'; HostName = $H; Detail = 'Access is denied.' }
            @(Test-MspkiCaConfiguration -CA $ca -Configuration $cfg)
        })
        $f.Count | Should -Be 1
        $f[0].Message | Should -Match '^Needs rights: the CA-side settings'
        $f[0].Message | Should -Match ([regex]::Escape('local Administrators on ' + $script:Host1))
        $f[0].Notes | Should -Match ([regex]::Escape('local Administrators on ' + $script:Host1))
    }
    It 'service state not read: the evidence line names local Administrators on the CA host' {
        $l = InModuleScope MspkiHealthCheck -Parameters @{ H = $script:Host1 } {
            param($H)
            Get-MspkiCaServiceEvidenceLine -ServiceState ([pscustomobject]@{ Read = $false; HostName = $H; Detail = 'Access is denied' })
        }
        $l | Should -Match ([regex]::Escape('local Administrators on ' + $script:Host1))
    }
    It 'service exit code not read: the line names local Administrators on the CA host' {
        $l = InModuleScope MspkiHealthCheck -Parameters @{ H = $script:Host1 } {
            param($H)
            Get-MspkiCaServiceExitLine -ServiceState ([pscustomobject]@{ Read = $true; Running = $false; HostName = $H; ExitRead = $false; ExitDetail = 'Access is denied.' })
        }
        $l | Should -Match ([regex]::Escape('local Administrators on ' + $script:Host1))
    }
    It 'quantum platform not read: the verdict names local Administrators on the CA host' {
        $v = InModuleScope MspkiHealthCheck -Parameters @{ H = $script:Host1 } {
            param($H)
            Get-MspkiQuantumPlatformVerdict -Platform $null -Outcome 'Denied' -HostName $H
        }
        $v.Text | Should -Match ([regex]::Escape('local Administrators on ' + $script:Host1))
    }
    It 'administrator-only gap: names the hosts for CA-side settings and the CA for the database' {
        $g = InModuleScope MspkiHealthCheck -Parameters @{ H = $script:Host1; N = $script:Ca1 } {
            param($H, $N)
            $side = [pscustomobject]@{ Category = 'CA'; Status = 'Skipped'; StatusCode = 'PERMISSION_DENIED'; Target = $N; RelatedCA = $N; Endpoint = $H; Sources = @('AD:EnrollmentServices', 'CAHost:WMI:StdRegProv') }
            $db = [pscustomobject]@{ Category = 'CA'; Status = 'Skipped'; StatusCode = 'PERMISSION_DENIED'; Target = $N; RelatedCA = $N; Endpoint = ($H + '\' + $N); Sources = @('CA:CertificateAuthority.View') }
            Get-MspkiAdminOnlyGap -Findings @($side, $db)
        }
        $g.Text | Should -Match ([regex]::Escape('local Administrators on ' + $script:Host1))
        $g.Text | Should -Match ([regex]::Escape('the Read permission on the CA ' + $script:Ca1))
    }
    It 'CA database refused (issued certificates, NDES evidence, CA read): the note is built with the CA''s name' {
        foreach ($rel in @('src\Discovery\IssuedCertificates.ps1', 'src\Discovery\NdesEvidence.ps1', 'src\Discovery\CAProperty.ps1')) {
            $t = [System.IO.File]::ReadAllText((Join-Path $script:RepoRoot $rel))
            $t | Should -Match 'Get-MspkiRightPhrase -Kind CaRead -Name' -Because $rel
        }
    }
}

Describe 'No loose rights wording left in engine and report code (static)' {
    BeforeAll {
        $repo = Split-Path -Parent $PSScriptRoot
        # Engine, model, reports and the diagnosis data. The window (src\Gui) is a GUI session's (ROADMAP N2-1); the fix catalog's
        # RightsNeeded texts are entry content (never changed here) and name their rights already.
        $script:Files = @(Get-ChildItem -LiteralPath (Join-Path $repo 'src') -Recurse -File -Include '*.ps1', '*.psd1' |
            Where-Object { $_.FullName -notmatch '\\src\\Gui\\' -and $_.Name -notlike 'FixScripts.*' })
        $script:Loose = @(
            'needs rights on the CA host', 'needs rights on that host', 'needs rights there', 'administrator rights on th',
            'remote management rights on the', 'needs an administrator of the', 'needs the right to read the CA database',
            'needs administrator rights', 'Needed: Read permission on the CA', 'needs Read permission on the CA',
            '\(needs rights\)', 'needs rights \(an administrator', 'administrator rights on the CA\)'
        )
    }
    It 'no file says a loose "needs rights" phrase' {
        $hits = foreach ($f in $script:Files) {
            $t = [System.IO.File]::ReadAllText($f.FullName)
            foreach ($p in $script:Loose) { if ($t -match $p) { '{0}: {1}' -f $f.Name, $p } }
        }
        @($hits) | Should -BeNullOrEmpty
    }
}
