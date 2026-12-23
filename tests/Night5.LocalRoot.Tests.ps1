# NIGHT-5 B3, owner decision D84: on a standalone root the product may read the local CA's settings, read-only, when it runs there as a local
# Administrator; otherwise "Could not check" names that right and that host. Tests only: the lab's offline roots stay off, so the registry
# of such a host is faked at the two places where the product reads it (the locator and the in-box registry provider). Keys are .test names.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    # What the local CA configuration says (Get-MspkiLocalCaIdentity): no CA, a CA of a type, or refused.
    $script:Id = { param([string]$State = 'Read', [string]$Name = 'Example-Root-CA', $Type = 3) [pscustomobject]@{ State = $State; Name = $Name; TypeId = $Type; Detail = $(if ($State -eq 'Refused') { 'Requested registry access is not allowed.' } else { '' }) } }
    $script:Raw = @{ Outcome = 'Read'; Detail = ''; ActiveCa = 'Example-Root-CA'; KeyFound = $true; Values = @{
            PolicyModule = 'CertificateAuthority_MicrosoftDefault.Policy'; AuditFilterRead = $true; AuditFilter = [int64]0; AuditFilterMissing = $false; EditFlagsRead = $true; EditFlags = [int64]0x40000
            CspRead = $true; CspProvider = 'Microsoft Software Key Storage Provider'; CNGHashAlgorithm = 'SHA256'
            Migration = @{ PeriodsRead = $true; Periods = @{ ValidityPeriod = 'Years'; ValidityPeriodUnits = 10; CRLPeriod = 'Months'; CRLPeriodUnits = 6 }; PublicationRead = $true
                CRLPublicationURLs = @('1:C:\Windows\system32\CertSrv\CertEnroll\%3%8.crl'); CACertPublicationURLs = @(); ExitModulesRead = $true; ExitModules = @(); DatabaseRead = $false; CaPolicy = @{ Read = $true; Present = $false; Path = 'C:\Windows\CAPolicy.inf' } } } }
    $script:Run = {
        param($Identity, [bool]$Admin = $true, [object[]]$EnterpriseCAs = @(), $Raw = $script:Raw, [switch]$SkipNetwork)
        $d = [pscustomobject]@{ Inventory = [pscustomobject]@{ EnterpriseCAs = @($EnterpriseCAs) } }
        $global:N5 = @{ Identity = $Identity; Raw = $Raw; Hosts = (New-Object System.Collections.ArrayList) }
        InModuleScope MspkiHealthCheck -Parameters @{ D = $d; A = $Admin; S = [bool]$SkipNetwork } {
            param($D, $A, $S)
            Reset-MspkiProbeCache
            Mock Get-MspkiLocalComputerIdentity { [pscustomobject]@{ ComputerName = 'ROOT-CA02'; DnsDomain = '' } }
            Mock Get-MspkiLocalCaIdentity { $global:N5.Identity }
            Mock Invoke-MspkiTimeLimitedScript { [void]$global:N5.Hosts.Add([string]$ArgumentList[0]); [pscustomobject]@{ Completed = $true; TimedOut = $false; ElapsedMs = 5; Errors = @(); Output = @($global:N5.Raw) } }
            Invoke-MspkiCaConfigurationAnalysis -Discovery $D -IsAdministrator $A -SkipNetwork:$S
        }
    }
}
AfterAll { Remove-Variable -Name N5 -Scope Global -ErrorAction SilentlyContinue }

Describe 'D84: the local CA settings on a standalone root' {
    It 'run there as a local Administrator: the settings are read on this computer, without the network, and kept with the CA' {
        $r = & $script:Run (& $script:Id)
        @($global:N5.Hosts) | Should -Be @('.')
        @($r.Summary).Count | Should -Be 1
        $s = $r.Summary[0]
        $s.CA | Should -BeExactly 'Example-Root-CA'; $s.Host | Should -BeExactly 'ROOT-CA02'; $s.Outcome | Should -BeExactly 'Read'; $s.LocalStandaloneRoot | Should -BeTrue
        $s.Migration.Periods.Validity | Should -BeExactly '10 Years'; $s.Migration.Periods.Crl | Should -BeExactly '6 Months'
        @($s.Migration.CrlPublicationUrls).Count | Should -Be 1
    }
    It 'the finding states what was read, as information: no Warning, no fix cause, no change of the exit code' {
        $f = @((& $script:Run (& $script:Id)).Findings)
        $f.Count | Should -Be 1
        $f[0].Status | Should -BeExactly 'Information'; $f[0].StatusCode | Should -BeExactly 'OK'; $f[0].Role | Should -BeExactly 'StandaloneRoot'; $f[0].Confidence | Should -BeExactly 'Confirmed'
        $f[0].Message | Should -Match '^The settings of the standalone root CA Example-Root-CA were read on this computer \(ROOT-CA02\)'
        ($f[0].Evidence -join "`n") | Should -Match 'New certificates are valid for: 10 Years'
        $f[0].PSObject.Properties['ConfirmedCauses'] | Should -BeNullOrEmpty
        InModuleScope MspkiHealthCheck -Parameters @{ F = $f } { param($F) Get-MspkiExitCode -Findings $F } | Should -Be 0
    }
    It 'without local Administrators nothing is read: "Could not check" names that right and that host, and the exit code stays' {
        $r = & $script:Run (& $script:Id) -Admin $false
        @($global:N5.Hosts).Count | Should -Be 0
        $f = @($r.Findings); $f.Count | Should -Be 1
        $f[0].Status | Should -BeExactly 'Skipped'; $f[0].StatusCode | Should -BeExactly 'PERMISSION_DENIED'
        $f[0].Message | Should -Match '^Could not check the settings of the standalone root CA Example-Root-CA'
        $f[0].Message | Should -Match ([regex]::Escape('local Administrators on ROOT-CA02'))
        InModuleScope MspkiHealthCheck -Parameters @{ F = $f } { param($F) Get-MspkiExitCode -Findings $F } | Should -Be 0
        $r.Summary[0].Outcome | Should -BeExactly 'Denied'
        (InModuleScope MspkiHealthCheck -Parameters @{ F = $f[0] } { param($F) Get-MspkiFindingDiagnosis -Finding $F }).Topic | Should -BeExactly 'LOCAL_ROOT_SETTINGS_NOT_READ'
    }
    It 'a CA configuration this account may not open is "Could not check" too: the kind of CA is not guessed' {
        $f = @((& $script:Run (& $script:Id -State 'Refused' -Name '' -Type $null) -Admin $false).Findings)
        $f.Count | Should -Be 1; $f[0].StatusCode | Should -BeExactly 'PERMISSION_DENIED'
        $f[0].Message | Should -Match ([regex]::Escape('local Administrators on ROOT-CA02')); $f[0].Message | Should -Not -Match 'standalone root CA'
    }
    It 'a computer without a CA says nothing' {
        $r = & $script:Run (& $script:Id -State 'None' -Name '' -Type $null)
        @($r.Findings).Count | Should -Be 0; @($r.Summary).Count | Should -Be 0; @($global:N5.Hosts).Count | Should -Be 0
    }
    It 'a local CA of type <_> is not a standalone root: not read by this rule' -ForEach @(0, 1, 4) {
        $r = & $script:Run (& $script:Id -Type $_)
        @($r.Findings).Count | Should -Be 0; @($global:N5.Hosts).Count | Should -Be 0
    }
    It 'a CA host that Active Directory names is read by the existing rule only, once' {
        $ca = [pscustomobject]@{ Name = 'Example-Sub-CA'; DnsHostName = 'root-ca02'; Properties = $null; EnrollmentServers = @() }
        $r = & $script:Run (& $script:Id -State 'Refused' -Name '' -Type $null) -EnterpriseCAs @($ca)
        @($r.Summary).Count | Should -Be 1; $r.Summary[0].CA | Should -BeExactly 'Example-Sub-CA'
        @($global:N5.Hosts) | Should -Be @('root-ca02')
    }
    It 'the network switch does not matter: this read never leaves the computer' {
        @((& $script:Run (& $script:Id) -SkipNetwork).Findings)[0].Status | Should -BeExactly 'Information'
    }
    It 'a local read that fails is said as it is, and does not make the run incomplete' {
        $f = @((& $script:Run (& $script:Id) -Raw @{ Outcome = 'Error'; Detail = 'Provider load failure'; Values = @{} }).Findings)
        $f.Count | Should -Be 1; $f[0].Status | Should -BeExactly 'Skipped'; $f[0].Message | Should -Match 'Provider load failure'
        InModuleScope MspkiHealthCheck -Parameters @{ F = $f } { param($F) Get-MspkiExitCode -Findings $F } | Should -Be 0
    }
}

Describe 'D84: how the local read is made' {
    It 'the reader opens no session for this computer, and a Kerberos session for any other host' {
        $o = InModuleScope MspkiHealthCheck {
            Mock New-CimSessionOption { $null }; Mock New-CimSession { throw 'no session expected' }
            Mock Invoke-CimMethod { [pscustomobject]@{ ReturnValue = 1 } } -RemoveParameterType CimSession
            Mock Get-CimInstance { @() } -RemoveParameterType CimSession
            $r = & $script:MspkiCaConfigReader '.' 'Example-Root-CA' 5
            Should -Invoke New-CimSession -Times 0 -Exactly
            Should -Invoke Invoke-CimMethod -ParameterFilter { $PSBoundParameters.ContainsKey('CimSession') } -Times 0 -Exactly
            $r
        }
        $o.Outcome | Should -BeExactly 'Read' -Because $o.Detail
    }
    It 'the locator opens the local registry for reading only, and finds no CA on this computer' {
        $x = InModuleScope MspkiHealthCheck { @{ R = Get-MspkiLocalCaIdentity; T = ${function:Get-MspkiLocalCaIdentity}.ToString() } }
        $x.R.State | Should -BeIn @('None', 'Read')
        $x.T | Should -Match 'OpenSubKey\([^,)]+, \$false\)'; $x.T | Should -Not -Match 'OpenSubKey\([^)]*\$true|SetValue|CreateSubKey|DeleteSubKey'
    }
    It 'the engine tells the check whether the account is an administrator' {
        [System.IO.File]::ReadAllText((Join-Path $script:RepoRoot 'src\Start-MspkiHealthCheck.ps1')) | Should -Match 'Invoke-MspkiCaConfigurationAnalysis [^\r\n]*-IsAdministrator \$runInfo\.IsAdmin'
    }
}