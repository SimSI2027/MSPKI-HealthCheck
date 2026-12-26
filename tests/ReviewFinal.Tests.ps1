# Fixes from docs/REVIEW-FINAL.md that have no older test file of their own: coverage in words (F-09), this computer's certificates on the
# Timeline (F-07), distinct CEP/CES labels (F-12), category display names (F-15), the qualifier first in the grid (F-16), the error-state
# placeholders (F-25) and one action for "no domain controller" when Active Directory was not read (F-37). Synthetic example.test data only.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    foreach ($n in 'GuiModel.ps1', 'GuiView.ps1', 'GuiEntity.ps1', 'GuiMap.ps1', 'GuiLifecycle.ps1', 'GuiMission.ps1') { . (Join-Path $script:RepoRoot ('src\Gui\' + $n)) }
    $script:F = {
        param([string]$Id, [string]$Category, [string]$Status, [string]$Code = 'OK', [string[]]$Sources = @(), [string]$Message = 'x')
        [pscustomobject]@{ Id = $Id; Category = $Category; Status = $Status; StatusCode = $Code; Severity = 'None'; Confidence = 'Confirmed'; Message = $Message
            Target = ''; Endpoint = ''; Sources = $Sources; Evidence = @(); Domain = ''; Forest = '' }
    }
}

Describe 'Discovery coverage in words (F-09)' {
    It 'names no exception class, gives each code once with its meaning, merges repeated attempts and links every problem to a finding' {
        $run = [pscustomobject]@{ Methods = @(
                [pscustomobject]@{ Method = 'AD:RootDSE:Serverless'; Outcome = 'Unreachable'; Detail = 'System.Runtime.InteropServices.COMException 0x8007203A: The server is not operational.' }
                [pscustomobject]@{ Method = 'AD:RootDSE:DomainController'; Outcome = 'Unreachable'; Detail = 'System.Runtime.InteropServices.COMException 0x8007054B: The specified domain either does not exist or could not be contacted.' }
                [pscustomobject]@{ Method = 'AD:Sites:Servers'; Outcome = 'Skipped'; Detail = 'no domain controller answered for RootDSE' }
                [pscustomobject]@{ Method = 'CA:GetCAProperty'; Outcome = 'Unreachable'; Detail = 'ca01.example.test\Example CA -> Failed 0x800706BA in 25 ms (The RPC server is unavailable.): 0x800706BA' }
            ) }
        $f = @((& $script:F 'F1' 'ADDependency' 'Warning' 'DC_NOT_FOUND' @('AD:RootDSE')), (& $script:F 'F2' 'CA' 'Skipped' 'PERMISSION_DENIED' @('CA:GetCAProperty')))
        $f[1].Target = 'Example CA'
        $c = Get-MspkiGuiCoverage -RunInfo $run -Findings $f
        foreach ($i in $c.Attention) {
            $i.Reason | Should -Not -Match 'Exception|System\.|->| ms '
            $i.HasFinding | Should -BeTrue -Because $i.MethodText
            $i.Reason | Should -Match '^[A-Z]' -Because 'a sentence'
            $i.Reason | Should -Match '\.$'
        }
        $dc = @($c.Attention | Where-Object { $_.Method -like 'AD:RootDSE*' })
        $dc.Count | Should -Be 1
        $dc[0].MethodText | Should -Match '\(2 attempts\)$'
        # Test round 0: the reason is in words; the codes are in the Technical tooltip.
        $dc[0].Reason | Should -Be 'Could not reach a domain controller (the directory server did not answer; the domain could not be contacted).'
        $dc[0].Technical | Should -Match '0x8007203A: the directory server did not answer.*0x8007054B'
        # FIX-1 (A5-04, PD-9): the row has the class of its finding (refused), never "the RPC server is unavailable" beside a refusal.
        @($c.Attention | Where-Object { $_.Method -eq 'CA:GetCAProperty' })[0].Reason | Should -Be 'Refused for Example CA: the account running the check is not allowed to read it. Reading it needs the Read permission on the CA Example CA.'
        @($c.Attention | Where-Object { $_.Method -eq 'AD:Sites:Servers' })[0].Reason | Should -Be 'Not tried: no domain controller answered.'
    }
}

Describe 'This computer''s certificates on the Timeline (F-07)' {
    It 'adds them as their own group and lets them run out first' {
        $now = [datetime]::new(2026, 11, 20, 9, 0, 0, [DateTimeKind]::Utc)
        $graph = [pscustomobject]@{ Entities = @(
                [pscustomobject]@{ Id = 'cacert:1'; Type = 'CACertificate'; Name = 'CN=Example Issuing CA'; Properties = [pscustomobject]@{ NotBefore = '2024-01-01T00:00:00Z'; NotAfter = '2028-05-19T09:51:00Z'; Lifecycle = 'Current'; Subject = 'CN=Example Issuing CA'; Issuer = 'CN=Example Root CA' } }
                [pscustomobject]@{ Id = 'localcert:1'; Type = 'LocalCertificate'; Name = 'CN=pc01.corp.example.test'; Properties = [pscustomobject]@{ NotBefore = '2025-12-01T08:12:00Z'; NotAfter = '2026-12-01T08:12:00Z' } }
            ); Relations = @(); Observations = @() }
        $ix = New-MspkiGuiGraphIndex -Graph $graph -Findings @()
        $m = Get-MspkiGuiLifecycleModel -Index $ix -Now $now
        $g = @($m.Groups | Where-Object { $_.Name -eq 'This computer' })
        $g.Count | Should -Be 1
        $g[0].Certs[0].Tone | Should -Be 'Warn'
        $m.NextCerts[0].Text | Should -Be 'Certificate on this computer (pc01.corp.example.test): expires in 10 days 23 hours'
    }
}

Describe 'Words on the map, the grid and the actions (F-12, F-15, F-16)' {
    It 'tells CEP and CES addresses apart by their authentication' {
        Get-MspkiGuiEndpointLabel -Url 'https://ca01.example.test/Example%20CA_CES_Kerberos/service.svc' | Should -Be ('CES {0} Kerberos' -f [char]0x00B7)
        Get-MspkiGuiEndpointLabel -Url 'https://ca01.example.test/ADPolicyProvider_CEP_UsernamePassword/service.svc' | Should -Be ('CEP {0} user name' -f [char]0x00B7)
        Get-MspkiGuiEndpointLabel -Url 'https://ca01.example.test/other/service.svc' | Should -Be 'service.svc'
    }
    It 'shows categories in words, never as CamelCase tokens' {
        foreach ($c in 'ADDependency', 'LocalEvidence', 'IntuneConnector', 'WebEnrollment', 'StaleRef') { (Get-MspkiGuiCategoryName -Category $c) -cmatch '[a-z][A-Z]' | Should -BeFalse -Because $c }
        $a = Get-MspkiGuiNextAction -Findings @((& $script:F 'L1' 'LocalEvidence' 'Warning' 'X_UNKNOWN_CODE'))
        @($a.Items)[0].AreaName | Should -Be 'This computer'
    }
    It 'puts the part that tells copies apart first in the Target column' {
        $f = & $script:F 'C1' 'CRL' 'Fail' 'OBJECT_EXPIRED'; $f.Target = 'CN=Example Issuing CA'; $f.Endpoint = 'http://pki.example.test/Example%20Issuing%20CA.crl'
        (ConvertTo-MspkiGuiRow -Finding $f).TargetText | Should -BeLike ('at pki (HTTP) {0} *' -f [char]0x00B7)
    }
}

Describe 'Error state and degraded runs (F-25, F-37)' {
    It 'fills the domain into the read-only checks of the error state' {
        $v = Get-MspkiGuiRunErrorView -Problem 'The domain controller could not be reached (LDAP bind timed out after 5 s).' -Domain 'corp.example.test'
        @($v.Causes | Where-Object { $_.Check -match '<DomainDnsName>' }).Count | Should -Be 0
    }
    It 'makes "no domain controller found" and "did not answer" one action when Active Directory was not read' {
        $f = @((& $script:F 'F1' 'ADDependency' 'Warning' 'DC_NOT_FOUND' @('AD:RootDSE') 'No domain controller could be found.'), (& $script:F 'F2' 'ADDependency' 'Error' 'DIRECTORY_UNAVAILABLE' @('AD:Forest') 'The specified domain either does not exist or could not be contacted.'))
        $a = Get-MspkiGuiNextAction -Findings $f -AdRead $false
        $a.Total | Should -Be 1
        @($a.Items)[0].Count | Should -Be 2
        @($a.Items)[0].Observed | Should -BeFalse -Because 'neither answer proves why (D114)'
        (Get-MspkiGuiNextAction -Findings $f).Total | Should -Be 2
    }
}
