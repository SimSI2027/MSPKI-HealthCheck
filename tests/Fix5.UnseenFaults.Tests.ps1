# Four faults that a run did not see (C5-20): a paused CA service, a CA that holds or refuses every request, a name with a dead second address,
# and a published template in which nobody may enroll. Example names only.
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:Judge = { param([hashtable]$Over)
        $o = [ordered]@{ CA = 'Example-Sub-CA'; HostName = 'sub-ca01.corp.example.test'; Outcome = 'Read'; Detail = ''; ActiveCa = 'Example-Sub-CA'; AuditFilter = [int64]127; AuditFilterRead = $true; AuditFilterMissing = $false
            InterfaceFlags = [int64]0x641; InterfaceFlagsRead = $true; PolicyModule = 'CertificateAuthority_MicrosoftDefault.Policy'; EditFlags = [int64]0x11014e; EditFlagsRead = $true
            DisableExtensionList = @(); DisableExtensionListRead = $true; Security = $null; SecurityRead = $false; ElapsedMs = 10; ServiceState = 'Running'; RequestDisposition = [int64]1; RequestDispositionRead = $true }
        foreach ($k in $Over.Keys) { $o[$k] = $Over[$k] }
        InModuleScope MspkiHealthCheck -Parameters @{ C = [pscustomobject]$o } { param($C) Test-MspkiCaConfiguration -CA ([pscustomobject]@{ Name = 'Example-Sub-CA'; DnsHostName = 'sub-ca01.corp.example.test'; Properties = $null }) -Configuration $C } }
    $script:Web = { param([string[]]$Addresses, [string[]]$Dead, [bool]$Refused = $false, [string]$TcpStatus = 'Pass', [switch]$SkipNetwork)
        InModuleScope MspkiHealthCheck -Parameters @{ A = $Addresses; D = $Dead; R = $Refused; T = $TcpStatus; Skip = [bool]$SkipNetwork } { param($A, $D, $R, $T, $Skip)
            Reset-MspkiProbeCache; Set-MspkiProbeCacheEntry -Key 'dns|pki.example.test' -Value ([pscustomobject]@{ Status = 'Pass'; Addresses = $A })
            $script:asked = New-Object System.Collections.ArrayList
            Mock Test-MspkiTcpPort { [void]$script:asked.Add("$HostName`:$Port"); $bad = $D -contains $HostName; [pscustomobject]@{ Status = $(if ($bad) { 'Timeout' } else { 'Pass' }); StatusCode = 'X'; Refused = ($bad -and $R); Error = '' } }
            $st = $(if ($T -eq 'Pass') { 'Pass' } else { 'Fail' })
            $f = @('a.crl', 'b.crl' | ForEach-Object { New-MspkiFinding -Stage Probe -Category CDP -Target 'pki.example.test' -Endpoint "http://pki.example.test/pki/$_" -Status $st -StatusCode $(if ($st -eq 'Pass') { 'OK' } else { 'TIMEOUT' }) -Sources 'T' -Layers @{ DnsStatus = 'Pass'; TcpStatus = $T } -Message 'pki.example.test does not accept connections on TCP 80.' })
            [pscustomobject]@{ New = @(Get-MspkiDeadAddressFinding -Findings $f -SkipNetwork:$Skip); Old = $f; Asked = @($script:asked) } } }
    $script:Template = { param([object[]]$Acl, [bool]$Published = $true, [string]$AclError = '', [string]$Name = 'ExampleServer')
        $t = [pscustomobject]@{ Name = $Name; DisplayName = 'Example Server'; DistinguishedName = 'CN=ExampleServer,CN=Certificate Templates,DC=example,DC=test'; Oid = '1.3.6.1.4.1.311.21.8.1.2'; SchemaVersion = 2; EnrollmentFlag = 0; NameFlag = 0; PrivateKeyFlag = 0; GeneralFlag = 0
            RaSignatures = 0; RaApplicationPolicies = @(); ApplicationPolicies = @(); ExtendedKeyUsage = @('1.3.6.1.5.5.7.3.1'); IssuancePolicies = @(); Acl = $Acl; AclError = $AclError; AclErrorClass = $(if ($AclError) { 'NotReturned' } else { '' }) }
        $inv = [pscustomobject]@{ TemplatesRead = $true; Templates = @($t); OidObjects = @(); EnterpriseCAs = @([pscustomobject]@{ Name = 'Example-Sub-CA'; Templates = $(if ($Published) { @($Name) } else { @() }); Properties = $null }) }
        InModuleScope MspkiHealthCheck -Parameters @{ I = $inv } { param($I) foreach ($x in (Test-MspkiTemplateEnrollmentRisk -Inventory $I)) { $x } } }
    $script:Read = [pscustomobject]@{ Type = 'Allow'; Sid = 'S-1-5-11'; Mask = 0x20094; ObjectType = ''; InheritOnly = $false }
    $script:Enroll = [pscustomobject]@{ Type = 'Allow'; Sid = 'S-1-5-21-1-2-3-1105'; Mask = 0x100; ObjectType = '0e10c968-78fb-11d2-90d4-00c04f79dc55'; InheritOnly = $false }
}
Describe 'A paused CA' {
    It 'is a warning for an administrator, and is never called an outage' {
        $f = @(& $script:Judge @{ ServiceState = 'Paused' } | Where-Object { $_.Message -match 'is paused' })
        $f.Count | Should -Be 1; $f[0].Status | Should -Be 'Warning'; $f[0].Message | Should -Match 'can still answer and issue'; $f[0].Message | Should -Not -Match 'cannot|nobody'
        $d = Get-MspkiFindingDiagnosis -Finding $f[0] -Recompute; $d.Topic | Should -Be 'CA_SERVICE_PAUSED'; $d.Conclusion | Should -Be 'Known'
    }
    It 'says nothing when the service runs or its state was not read' { foreach ($s in 'Running', '', 'Pause Pending') { @(& $script:Judge @{ ServiceState = $s } | Where-Object { $_.Message -match 'paused' }).Count | Should -Be 0 } }
}
Describe 'The request handling of the CA' {
    It '0x<Hex>: <First>' -ForEach @(
        @{ Value = 0x101; Hex = '101'; First = 'holds-all' }, @{ Value = 0; Hex = '0'; First = 'holds-all' }, @{ Value = 2; Hex = '2'; First = 'refuses-all' }, @{ Value = 1; Hex = '1'; First = '' }, @{ Value = 3; Hex = '3'; First = '' }
    ) {
        $all = @(& $script:Judge @{ RequestDisposition = [int64]$Value }); $f = @($all | Where-Object { $_.Status -eq 'Warning' })
        if (-not $First) { $f.Count | Should -Be 0; (@($all | Where-Object Status -EQ 'Pass')[0].Message) | Should -Match 'request handling: the CA does not hold or refuse'; return }
        $f.Count | Should -Be 1
        $d = Get-MspkiFindingDiagnosis -Finding $f[0] -Recompute; $d.Topic | Should -Be 'CA_REQUEST_HANDLING'; $d.Conclusion | Should -Be 'Known'; $d.Causes[0].Id | Should -Be $First
    }
    It 'is not judged when it was not read, or when another policy module decides' {
        foreach ($o in @{ RequestDisposition = $null; RequestDispositionRead = $false }, @{ RequestDisposition = [int64]0x101; PolicyModule = 'Contoso.Policy' }) { (@(& $script:Judge $o) | ForEach-Object Message) -join ' ' | Should -Not -Match 'request handling|holds every request' }
    }
    It 'both are read by the one read of the CA host, and change nothing' {
        $t = InModuleScope MspkiHealthCheck { $script:MspkiCaConfigReader.ToString() }
        $t | Should -Match "'GetDWORDValue' .pk 'RequestDisposition'"; $t | Should -Match "Win32_Service"; $t | Should -Not -Match 'PauseService|ResumeService|StartService|SetDWORD'
    }
}
Describe 'A name with a dead second address' {
    It 'is one warning that names the address, when this computer met the good one' {
        $r = & $script:Web @('192.0.2.10', '192.0.2.250') @('192.0.2.250')
        $r.New.Count | Should -Be 1; $r.New[0].Status | Should -Be 'Warning'; $r.New[0].Message | Should -Match '2 addresses, and 1 of them \(192\.0\.2\.250\) does not answer'
        $r.Asked | Should -Be @('192.0.2.10:80', '192.0.2.250:80')
        $d = Get-MspkiFindingDiagnosis -Finding $r.New[0] -Recompute; $d.Topic | Should -Be 'NAME_DEAD_ADDRESS'; $d.Conclusion | Should -Be 'SeveralFit'
    }
    It 'a refusal means that a computer is there: the two causes without a computer are ruled out' {
        $r = & $script:Web @('192.0.2.10', '192.0.2.250') @('192.0.2.250') $true
        $d = Get-MspkiFindingDiagnosis -Finding $r.New[0] -Recompute
        @($d.Causes | Where-Object { $_.Likelihood -ne 'Ruled out' } | ForEach-Object Id) | Should -Be @('web-service-off', 'firewall-one')
    }
    It 'explains the failures of the name, when this computer met the dead one, and adds no second finding' {
        $r = & $script:Web @('192.0.2.10', '192.0.2.250') @('192.0.2.250') $false 'Timeout'
        $r.New.Count | Should -Be 0; $r.Old[0].Message | Should -Match '1 of them \(192\.0\.2\.250\)'
        (Get-MspkiFindingDiagnosis -Finding $r.Old[0] -Recompute).Topic | Should -Be 'NAME_DEAD_ADDRESS'
    }
    It 'says nothing for one address, for IPv6, when all answer, when none answers, and with -SkipNetwork' {
        (& $script:Web @('192.0.2.10') @()).Asked.Count | Should -Be 0
        (& $script:Web @('192.0.2.10', '2001:db8::1') @('2001:db8::1')).Asked.Count | Should -Be 0
        (& $script:Web @('192.0.2.10', '192.0.2.11') @()).New.Count | Should -Be 0
        (& $script:Web @('192.0.2.10', '192.0.2.11') @('192.0.2.10', '192.0.2.11')).New.Count | Should -Be 0
        (& $script:Web @('192.0.2.10', '192.0.2.250') @('192.0.2.250') -SkipNetwork).Asked.Count | Should -Be 0
    }
    It 'the run makes this check' { [IO.File]::ReadAllText((Join-Path $script:RepoRoot 'src\Start-MspkiHealthCheck.ps1')) | Should -Match 'Get-MspkiDeadAddressFinding' }
}
Describe 'A published template in which nobody may enroll' {
    It 'is a warning; the cause is proven by the access list' {
        $f = @(& $script:Template @($script:Read) | Where-Object { $_.Message -match 'nobody has the right' })
        $f.Count | Should -Be 1; $f[0].Status | Should -Be 'Warning'; $f[0].RelatedCA | Should -Be 'Example-Sub-CA'
        $d = Get-MspkiFindingDiagnosis -Finding $f[0] -Recompute; $d.Topic | Should -Be 'TEMPLATE_NOBODY_ENROLLS'; $d.Conclusion | Should -Be 'Known'
    }
    It 'says nothing about the template of the root CA itself ("CA"), which Windows makes without the right to enroll for anybody' {
        @(& $script:Template @($script:Read) $true '' 'CA' | Where-Object { $_.Message -match 'nobody has the right' }).Count | Should -Be 0
    }
    It 'says nothing when a group may enroll, when no CA publishes it, and when the list was not read or is empty' {
        foreach ($x in @(@{ A = @($script:Read, $script:Enroll); P = $true; E = '' }, @{ A = @($script:Read); P = $false; E = '' }, @{ A = @(); P = $true; E = 'not returned' }, @{ A = @(); P = $true; E = '' })) {
            @(& $script:Template $x.A $x.P $x.E | Where-Object { $_.Message -match 'nobody has the right' }).Count | Should -Be 0 }
    }
}