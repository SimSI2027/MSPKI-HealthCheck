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

Describe 'B4-08: an account of another domain of the forest is read from a domain controller of its own domain' {
    BeforeAll {
        $script:referral = New-Object System.Runtime.InteropServices.COMException('A referral was returned from the server.', -2147016661)
    }
    It 'reads the account again from a known forest domain controller of the domain its DN names, when the selected one answers with a referral' {
        Mock -ModuleName MspkiHealthCheck Get-MspkiLeadDomainController { , @('dc01.corp.example.test', 'branch-dc01.branch.example.test') }
        Mock -ModuleName MspkiHealthCheck Get-MspkiLdapObject -ParameterFilter { $Server -eq 'branch-dc01.branch.example.test' } { @{ samaccountname = @('svc-cepces'); objectclass = @('top', 'user'); useraccountcontrol = @(512) } }
        Mock -ModuleName MspkiHealthCheck Get-MspkiLdapObject -ParameterFilter { $Server -ne 'branch-dc01.branch.example.test' } { throw $script:referral }
        $a = InModuleScope MspkiHealthCheck { Read-MspkiDirectoryAccount -DistinguishedName 'CN=svc-cepces,CN=Users,DC=branch,DC=example,DC=test' -Server 'dc01.corp.example.test' }
        $a.Status | Should -Be 'Found'
        $a.Sam | Should -Be 'svc-cepces'
        $a.ReadFrom | Should -Be 'branch-dc01.branch.example.test'
    }
    It 'never contacts a host that is not a known domain controller of the forest (the referral stays an error, worded plainly)' {
        Mock -ModuleName MspkiHealthCheck Get-MspkiLeadDomainController { , @('dc01.corp.example.test') }
        Mock -ModuleName MspkiHealthCheck Get-MspkiLdapObject { throw $script:referral }
        $a = InModuleScope MspkiHealthCheck { Read-MspkiDirectoryAccount -DistinguishedName 'CN=svc-cepces,CN=Users,DC=branch,DC=example,DC=test' -Server 'dc01.corp.example.test' }
        $a.Status | Should -Be 'Error'
        $a.Error | Should -Match 'branch\.example\.test'
        Should -Invoke -ModuleName MspkiHealthCheck Get-MspkiLdapObject -Times 1 -Exactly
    }
}

Describe 'B4-12: an Enterprise CA missing from the Cert Publishers group of a domain of the forest' {
    BeforeAll {
        $script:caDn = 'CN=SUB-CA03,CN=Computers,DC=branch,DC=example,DC=test'
        $script:cas = @([pscustomobject]@{ Name = 'Example-Sub-CA3'; Host = 'sub-ca03.branch.example.test'; ComputerDN = $script:caDn; Error = '' })
        $script:grp = { param($dom, $members) [pscustomobject]@{ Domain = $dom; Status = 'Found'; GroupDN = ('CN=Cert Publishers,CN=Users,DC={0}' -f ($dom -replace '\.', ',DC=')); Name = 'Cert Publishers'; DomainDN = ('DC={0}' -f ($dom -replace '\.', ',DC=')); NestedGroups = 0; Members = @($members); Error = '' } }
    }
    It 'warns for each domain whose group does not hold the CA, with a topic that explains it and the RP-42 fix script' {
        $g = @((& $script:grp 'branch.example.test' @($script:caDn)), (& $script:grp 'corp.example.test' @('CN=SUB-CA01,OU=PKI,DC=corp,DC=example,DC=test')))
        $ds = @([pscustomobject]@{ Name = 'Example-Sub-CA3'; Host = 'sub-ca03.branch.example.test'; ComputerDN = $script:caDn; Error = ''; PublishToDs = @('Example-UserAuth') })
        $f = InModuleScope MspkiHealthCheck -Parameters @{ C = $ds; G = $g } { param($C, $G) Test-MspkiCertPublishersMembership -CAs $C -Groups $G }
        $w = @($f | Where-Object { $_.Status -eq 'Warning' })
        $w.Count | Should -Be 1
        $w[0].StatusCode | Should -Be 'CONFIG_MISMATCH'
        $w[0].Confidence | Should -Be 'Confirmed'   # FIX-12 V2-05: the membership read is the same as for the Information case
        $w[0].Message | Should -Be 'Example-Sub-CA3 is not a member of the Cert Publishers group of corp.example.test: it cannot publish the certificates it issues to the user and computer objects of corp.example.test. It publishes 1 template(s) that store certificates in AD (Example-UserAuth); users or computers of corp.example.test that enrol on them get no directory copy.'
        @($f | Where-Object { $_.Status -eq 'Pass' }).Count | Should -Be 0
        # No template that stores certificates in AD: the gap is shown, but nothing is lost yet.
        $i = @(InModuleScope MspkiHealthCheck -Parameters @{ C = $script:cas; G = $g } { param($C, $G) Test-MspkiCertPublishersMembership -CAs $C -Groups $G } | Where-Object { $_.StatusCode -eq 'CONFIG_MISMATCH' })
        $i[0].Status | Should -Be 'Information'
        $i[0].Message | Should -Match 'nothing is lost yet'
        # Its own domain: setup adds it there, so missing is always a Warning. FIX-6 (AUDIT-6B A6B-32): Confirmed only when the CA
        # computer's token groups (nested membership) were read; with direct members alone it is Inferred and carries no cause.
        $noTok = @(InModuleScope MspkiHealthCheck -Parameters @{ C = $script:cas; G = @((& $script:grp 'branch.example.test' @())) } { param($C, $G) Test-MspkiCertPublishersMembership -CAs $C -Groups $G } | ForEach-Object { $_ })
        $noTok[0].Status | Should -Be 'Warning'
        $noTok[0].Confidence | Should -Be 'Inferred'
        $noTok[0].PSObject.Properties['ConfirmedCauses'] | Should -BeNullOrEmpty
        $casTok = @([pscustomobject]@{ Name = 'Example-Sub-CA3'; Host = 'sub-ca03.branch.example.test'; ComputerDN = $script:caDn; Error = ''; TokenSids = @('S-1-5-21-9-9-9-515') })
        $own = @(InModuleScope MspkiHealthCheck -Parameters @{ C = $casTok; G = @((& $script:grp 'branch.example.test' @())) } { param($C, $G) Test-MspkiCertPublishersMembership -CAs $C -Groups $G } | ForEach-Object { $_ })
        $own[0].Status | Should -Be 'Warning'
        $own[0].Message | Should -Match 'own domain'
        $d = InModuleScope MspkiHealthCheck -Parameters @{ F = $w[0] } { param($F) Get-MspkiFindingDiagnosis -Finding $F }
        $d.Topic | Should -Be 'CA_NOT_CERT_PUBLISHER'
        # FIX-12 (VERIFY-2 V2-05): the finding about another domain is Confirmed on the same read as the Information case (the cause's own
        # definition of evidence), so it carries the cause and RP-42 is offered; what is not known is said in its evidence (tests/Fix12.CertPublishers).
        @($w[0].ConfirmedCauses | ForEach-Object { [string]$_.Cause }) | Should -Be @('ca-not-in-cert-publishers')
        $ids = @(InModuleScope MspkiHealthCheck -Parameters @{ F = $w[0]; D = $d } { param($F, $D) $F | Add-Member -NotePropertyName Diagnosis -NotePropertyValue $D -Force; Get-MspkiFixScriptMatch -Finding $F | ForEach-Object { $_.Id } })
        $ids | Should -Be @('RP-42')
        # The CA's own domain is Confirmed: the offer rests on the cause the analyzer confirmed where it read the group, not on the topic.
        $own[0].Confidence | Should -Be 'Confirmed'
        @($own[0].ConfirmedCauses | ForEach-Object { [string]$_.Cause }) | Should -Be @('ca-not-in-cert-publishers')
        [string]@($own[0].ConfirmedCauses)[0].Evidence | Should -Match 'direct members of the Cert Publishers group of .* were read in this run'
        @(InModuleScope MspkiHealthCheck -Parameters @{ F = $own[0] } { param($F) Get-MspkiFixScriptMatch -Finding $F | ForEach-Object { $_.Id } }) | Should -Be @('RP-42')
        @($f | Where-Object { $_.Status -eq 'Pass' -or $_.StatusCode -eq 'NOT_TESTED' } | Where-Object { $null -ne $_.PSObject.Properties['ConfirmedCauses'] }).Count | Should -Be 0
    }
    It 'FIX-6 (A6B-32): a CA that is a member through a nested group (its token groups hold the group''s SID) is a member' {
        $g = [pscustomobject]@{ Domain = 'branch.example.test'; Status = 'Found'; GroupDN = 'CN=Cert Publishers,CN=Users,DC=branch,DC=example,DC=test'; Name = 'Cert Publishers'; Members = @('CN=PKI Servers,CN=Users,DC=branch,DC=example,DC=test'); Error = ''; Sid = 'S-1-5-21-9-9-9-517' }
        $c = @([pscustomobject]@{ Name = 'Example-Sub-CA3'; Host = 'sub-ca03.branch.example.test'; ComputerDN = $script:caDn; Error = ''; TokenSids = @('S-1-5-21-9-9-9-515', 'S-1-5-21-9-9-9-517') })
        $f = @(InModuleScope MspkiHealthCheck -Parameters @{ C = $c; G = @($g) } { param($C, $G) Test-MspkiCertPublishersMembership -CAs $C -Groups $G })
        @($f | Where-Object { $_.Status -eq 'Warning' }).Count | Should -Be 0
        @($f | Where-Object { $_.Status -eq 'Pass' }).Count | Should -Be 1
    }
    It 'passes when every group read holds the CA, and says what was not checked' {
        $g = @((& $script:grp 'branch.example.test' @($script:caDn)), (& $script:grp 'corp.example.test' @($script:caDn)),
               [pscustomobject]@{ Domain = 'child.corp.example.test'; Status = 'Error'; GroupDN = ''; Name = ''; Members = @(); Error = 'no domain controller of child.corp.example.test is known in this forest''s configuration' })
        $f = InModuleScope MspkiHealthCheck -Parameters @{ C = $script:cas; G = $g } { param($C, $G) Test-MspkiCertPublishersMembership -CAs $C -Groups $G }
        @($f | Where-Object { $_.Status -eq 'Pass' })[0].Message | Should -Match 'member of the Cert Publishers group of 2 domain\(s\)'
        @($f | Where-Object { $_.StatusCode -eq 'NOT_TESTED' })[0].Message | Should -Match 'child\.corp\.example\.test was not checked: no domain controller'
        @($f | Where-Object { $_.Status -eq 'Warning' }).Count | Should -Be 0
    }
    It 'reads the group by its relative ID 517 from the domain SID (the name may be localised)' {
        $sid = New-Object System.Security.Principal.SecurityIdentifier('S-1-5-21-1-2-3')
        $b = New-Object byte[] $sid.BinaryLength; $sid.GetBinaryForm($b, 0)
        $script:domSidBytes = $b
        Mock -ModuleName MspkiHealthCheck Get-MspkiLdapObject -ParameterFilter { $Scope -eq 'Base' } { @{ objectsid = @(, $script:domSidBytes) } }
        Mock -ModuleName MspkiHealthCheck Get-MspkiLdapObject -ParameterFilter { $Scope -eq 'Subtree' } {
            if ($Filter -ne '(objectSid=\01\05\00\00\00\00\00\05\15\00\00\00\01\00\00\00\02\00\00\00\03\00\00\00\05\02\00\00)') { throw ('unexpected filter ' + $Filter) }
            @{ distinguishedname = @('CN=Zertifikatherausgeber,CN=Users,DC=corp,DC=example,DC=test'); samaccountname = @('Zertifikatherausgeber'); member = @('CN=SUB-CA01,OU=PKI,DC=corp,DC=example,DC=test') } }
        $g = InModuleScope MspkiHealthCheck { Read-MspkiCertPublishersGroup -Domain 'corp.example.test' -Server 'dc01.corp.example.test' }
        $g.Status | Should -Be 'Found'
        $g.Name | Should -Be 'Zertifikatherausgeber'
        @($g.Members) | Should -Be @('CN=SUB-CA01,OU=PKI,DC=corp,DC=example,DC=test')
    }
    It 'is wired into the run (an analysis stage calls the review)' {
        $src = [IO.File]::ReadAllText((Join-Path $script:RepoRoot 'src\Start-MspkiHealthCheck.ps1'))
        $src | Should -Match 'Invoke-MspkiCertPublishersReview'
    }
}

Describe 'C3-10: a published CES whose server closes every TLS handshake is a failure, not a warning' {
    BeforeAll {
        $script:cesProbe = {
            param($Tls)
            Mock -ModuleName MspkiHealthCheck Resolve-MspkiDnsName { [pscustomobject]@{ Status = 'Pass'; StatusCode = 'OK'; Addresses = @('192.0.2.30'); Error = '' } }
            Mock -ModuleName MspkiHealthCheck Test-MspkiTcpPort { [pscustomobject]@{ Status = 'Pass'; StatusCode = 'OK'; Error = '' } }
            $script:tlsAnswer = $Tls
            Mock -ModuleName MspkiHealthCheck Test-MspkiTlsEndpoint { $script:tlsAnswer }
            InModuleScope MspkiHealthCheck {
                [void](Initialize-MspkiRun); Reset-MspkiLeadRegistry -LocalDomains @('corp.example.test'); Reset-MspkiProbeCache; Set-MspkiWebProbeOption
                $lead = Add-MspkiLead -Url 'https://enroll.corp.example.test/Example-Sub-CA2_CES_Kerberos/service.svc' -Kind 'CES' -Source 'AD:EnrollmentServices:msPKI-Enrollment-Servers' -Origin 'test fixture' -Confidence 'Referenced'
                (Test-MspkiEnrollmentEndpoint -Lead $lead -Url $lead.Url -Inventory $null -TimeoutSeconds 3).Findings
            }
        }
    }
    It 'fails when the handshake ends before the server presents any certificate' {
        $f = @(& $script:cesProbe ([pscustomobject]@{ Code = 'TLS_HANDSHAKE_FAIL'; Error = 'Authentication failed because the remote party has closed the transport stream.'; ChainErrors = @(); NameMatch = $null; Subject = ''; Issuer = ''; NotAfter = ''; Protocol = '' }))
        $f.Count | Should -Be 1
        $f[0].Status | Should -Be 'Fail'
        $f[0].Message | Should -Match 'this computer cannot connect'
    }
    It 'stays a warning when the server presents a certificate that this computer does not trust' {
        $f = @(& $script:cesProbe ([pscustomobject]@{ Code = 'TLS_UNTRUSTED_ROOT'; Error = 'chain'; ChainErrors = @('UntrustedRoot'); NameMatch = $true; Subject = 'CN=enroll.corp.example.test'; Issuer = 'CN=Example-Sub-CA2'; NotAfter = '2027-01-01'; Protocol = 'Tls12' }))
        $f[0].Status | Should -Be 'Warning'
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

Describe 'C3-07: key-based renewal is shown in the template matrix and in the CA-side settings' {
    BeforeAll {
        . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
        $script:kbrTpl = {
            param([string]$Name, [int]$Flag)
            [pscustomobject][ordered]@{ Name = $Name; DisplayName = $Name; DistinguishedName = ('CN={0},CN=Certificate Templates' -f $Name); Oid = '1.3.6.1.4.1.311.21.8.1.9'
                SchemaVersion = 2; NameFlag = 0; EnrollmentFlag = $Flag; RaSignature = 0; Eku = @('1.3.6.1.5.5.7.3.2'); ApplicationPolicies = @(); RaApplicationPolicies = @(); RaPolicies = @(); IssuancePolicies = @()
                OwnerSid = ''; Owner = ''; Acl = @(); AclError = ''; AclErrorClass = ''; WhenChanged = ''; ValidityText = '1 year'; ValidityDays = 365; RenewalText = '6 weeks'; MinimalKeySize = 2048 }
        }
    }
    It 'says that a template lets a valid existing certificate approve re-enrolment (msPKI-Enrollment-Flag 0x10000)' {
        $inv = [pscustomobject]@{ TemplatesRead = $true; Templates = @((& $script:kbrTpl 'Example-Kbr' 0x10000), (& $script:kbrTpl 'Example-Plain' 0)); EnterpriseCAs = @(); KraRead = $false; OidRead = $false; Kra = @(); OidObjects = @() }
        $m = InModuleScope MspkiHealthCheck -Parameters @{ I = $inv } { param($I) Get-MspkiTemplateMatrix -Inventory $I -Findings @() }
        $k = @($m.Templates | Where-Object { $_.Name -eq 'Example-Kbr' })[0]
        $k.KeyBasedRenewal | Should -Be $true
        $k.Renewal | Should -Match 'key-based renewal allowed'
        $p = @($m.Templates | Where-Object { $_.Name -eq 'Example-Plain' })[0]
        $p.KeyBasedRenewal | Should -Be $false
        $p.Renewal | Should -Be '6 weeks'
    }
    It 'lists the renew-on-behalf-of flag among the CA-side settings even when no key-based-renewal CES is published' {
        $sd = New-Object System.Security.AccessControl.RawSecurityDescriptor -ArgumentList 'O:BAG:BAD:(A;;0x200;;;AU)(A;;0x3;;;BA)'; $b = New-Object byte[] ($sd.BinaryLength); $sd.GetBinaryForm($b, 0)
        $ca = [pscustomobject]@{ Name = 'Example-Sub-CA2'; DnsHostName = 'sub-ca02.corp.example.test'; Config = 'sub-ca02.corp.example.test\Example-Sub-CA2'; Properties = $null; EnrollmentServers = @() }
        foreach ($case in @(@([int64]0x11014e, 'not set'), @([int64]0x411014e, 'set'))) {
            $cfg = [pscustomobject][ordered]@{ CA = 'Example-Sub-CA2'; HostName = 'sub-ca02.corp.example.test'; Outcome = 'Read'; Detail = ''; ActiveCa = 'Example-Sub-CA2'
                AuditFilter = [int64]127; AuditFilterRead = $true; AuditFilterMissing = $false; InterfaceFlags = [int64]0x641; InterfaceFlagsRead = $true
                PolicyModule = 'CertificateAuthority_MicrosoftDefault.Policy'; EditFlags = $case[0]; EditFlagsRead = $true
                DisableExtensionList = @(); DisableExtensionListRead = $true; Security = $b; SecurityRead = $true; ElapsedMs = 10 }
            $f = @(InModuleScope MspkiHealthCheck -Parameters @{ CA = $ca; C = $cfg } { param($CA, $C) Test-MspkiCaConfiguration -CA $CA -Configuration $C })
            $pass = @($f | Where-Object { $_.Status -eq 'Pass' })
            $pass.Count | Should -Be 1
            ($pass[0].Evidence -join "`n") | Should -Match ('EDITF_ENABLERENEWONBEHALFOF \(key-based renewal\): {0}; no CES for key-based renewal is published for this CA' -f $case[1])
        }
    }
}
Describe 'C3-18: a renewal-only CES needs the Read right on its CA' {
    BeforeAll {
        . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
        $script:readRun = {
            param([object[]]$Grants, [string]$Outcome = 'Read', [object[]]$TokenGroups = @())
            $eps = @([pscustomobject]@{ Url = 'https://kbr.corp.example.test/Example-Sub-CA2_CES_Certificate/service.svc/CES'; AuthName = 'Certificate'; AuthType = 8; Priority = 1; RenewalOnly = $true; KeyBasedRenewal = $true })
            $inv = [pscustomobject]@{ CepPolicies = @(); AdContext = [pscustomobject]@{ DomainController = 'dc01.corp.example.test'; DefaultNC = 'DC=corp,DC=example,DC=test' }
                EnterpriseCAs = @([pscustomobject]@{ Name = 'Example-Sub-CA2'; DnsHostName = 'sub-ca02.corp.example.test'; EnrollmentServers = $eps })
                CaSettings = @([pscustomobject]@{ CA = 'Example-Sub-CA2'; Host = 'sub-ca02.corp.example.test'; Outcome = $Outcome; ReadGrants = @($Grants) }) }
            InModuleScope MspkiHealthCheck -Parameters @{ I = $inv; T = $TokenGroups } {
                param($I, $T)
                $script:tg = $T
                Mock Resolve-MspkiDnsName { [pscustomobject]@{ Status = 'Pass'; StatusCode = 'OK'; Addresses = @('192.0.2.106'); Error = '' } }
                Mock Find-MspkiServicePrincipalOwner { [pscustomobject]@{ Status = 'Found'; Owners = @([pscustomobject]@{ DN = 'CN=svc-kbr,CN=Users,DC=corp,DC=example,DC=test'; Sam = 'svc-kbr'; Classes = @('user'); Spns = @('HTTP/kbr.corp.example.test') }); Scope = 'the forest'; Error = '' } }
                Mock Read-MspkiDirectoryAccount { [pscustomobject]@{ Status = 'Found'; Error = ''; DN = $DistinguishedName; Sam = 'svc-kbr'; Classes = @('top', 'person', 'user'); Uac = 0x10200; UacComputed = 0
                        DelegateTo = @(); Sid = 'S-1-5-21-1-2-3-1170'; PwdLastSet = ''; DnsHostName = ''; Rbcd = $null; ReadFrom = 'dc01.corp.example.test' } }
                Mock Read-MspkiTokenGroup { [pscustomobject]@{ Status = $(if (@($script:tg).Count) { 'Found' } else { 'Error' }); Sids = @($script:tg); Error = 'not read' } }
                $f = @(Test-MspkiCesServiceAccount -Inventory $I -TimeoutSeconds 2)
                foreach ($x in $f) { $x | Add-Member -NotePropertyName Topic -NotePropertyValue ((Get-MspkiFindingDiagnosis -Finding $x).Topic) -Force }
                $f
            }
        }
    }
    It 'warns when no entry of the CA security gives the account (or a group it belongs to) Read' {
        $f = @(& $script:readRun @([pscustomobject]@{ Sid = 'S-1-5-11'; Type = 'Deny' }, [pscustomobject]@{ Sid = 'S-1-5-32-544'; Type = 'Allow' }) 'Read' @('S-1-5-21-1-2-3-513'))
        $w = @($f | Where-Object { $_.Status -eq 'Warning' -and $_.Message -match 'Read right' })
        $w.Count | Should -Be 1
        $w[0].StatusCode | Should -Be 'NOT_CONFIGURED'
        $w[0].Message | Should -Match 'svc-kbr'
        $w[0].Message | Should -Match 'Example-Sub-CA2'
        $w[0].Topic | Should -Be 'CES_ACCOUNT_NO_CA_READ'
    }
    It 'is quiet when a group in the account''s token has Read, and names it in the evidence' {
        $f = @(& $script:readRun @([pscustomobject]@{ Sid = 'S-1-5-21-1-2-3-4400'; Type = 'Allow' }) 'Read' @('S-1-5-21-1-2-3-513', 'S-1-5-21-1-2-3-4400'))
        @($f | Where-Object { $_.Message -match 'Read right' }).Count | Should -Be 0
        (@($f | ForEach-Object { $_.Evidence }) -join "`n") | Should -Match 'Read on Example-Sub-CA2: granted through S-1-5-21-1-2-3-4400'
    }
    It 'counts Authenticated Users even when the token groups cannot be read' {
        $f = @(& $script:readRun @([pscustomobject]@{ Sid = 'S-1-5-11'; Type = 'Allow' }) 'Read' @())
        @($f | Where-Object { $_.Message -match 'Read right' }).Count | Should -Be 0
    }
    It 'only notes it when the CA-side settings were not read (an administrator-only read, D19)' {
        $f = @(& $script:readRun @() 'NeedsRights' @('S-1-5-21-1-2-3-513'))
        @($f | Where-Object { $_.Message -match 'Read right' }).Count | Should -Be 0
        (@($f | ForEach-Object { $_.Evidence }) -join "`n") | Should -Match 'Read on Example-Sub-CA2: not checked'
    }
    It 'collects the entries with the Read right from the CA security descriptor' {
        $sd = New-Object System.Security.AccessControl.RawSecurityDescriptor -ArgumentList 'O:BAG:BAD:(A;;0x300;;;AU)(A;;0x3;;;BA)(D;;0x100;;;S-1-5-21-1-2-3-1170)'; $b = New-Object byte[] ($sd.BinaryLength); $sd.GetBinaryForm($b, 0)
        $g = @(InModuleScope MspkiHealthCheck -Parameters @{ B = $b } { param($B) Get-MspkiCaReadEntry -Bytes $B })
        @($g | ForEach-Object { '{0} {1}' -f $_.Type, $_.Sid }) | Should -Be @('Allow S-1-5-11', 'Deny S-1-5-21-1-2-3-1170')
    }
}
Describe 'C3-18 (found live): the directory account reader returns the account SID' {
    It 'keeps objectSid as one byte array (a script block would unroll it), so the SID is read' {
        $sid = New-Object System.Security.Principal.SecurityIdentifier('S-1-5-21-1-2-3-1161')
        $b = New-Object byte[] $sid.BinaryLength; $sid.GetBinaryForm($b, 0)
        $script:acctSid = $b
        Mock -ModuleName MspkiHealthCheck Get-MspkiLdapObject { @{ objectsid = @(, $script:acctSid); samaccountname = @('svc-kbr'); objectclass = @('top', 'user'); useraccountcontrol = @(512) } }
        $a = InModuleScope MspkiHealthCheck { Read-MspkiDirectoryAccount -DistinguishedName 'CN=svc-kbr,CN=Users,DC=corp,DC=example,DC=test' -Server 'dc01.corp.example.test' }
        $a.Sid | Should -Be 'S-1-5-21-1-2-3-1161'
    }
}
Describe 'B4-13 and B4-01: NDES is tied to the CA it issues from' {
    BeforeAll {
        . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
        $script:ndesCase = {
            param([string]$CaStatus, [string]$CaCode)
            InModuleScope MspkiHealthCheck -Parameters @{ S = $CaStatus; C = $CaCode } {
                param($S, $C)
                $pass = New-MspkiFinding -Stage 'Probe' -Category 'NDES' -Role 'NDESEndpoint' -Target 'ndes01.corp.example.test' -Status 'Pass' -StatusCode 'OK' -Confidence 'Confirmed' -Sources @('AD:CertificateTemplates') -Scope 'Local' `
                    -Message 'NDES host ndes01.corp.example.test answers SCEP requests (ConfirmedEndpoint).' -Evidence @('GetCACert: HTTP 200, 3 certificate(s)')
                $ca = New-MspkiFinding -Stage 'Discovery' -Category 'CA' -Role 'Unknown' -Target 'Example-Sub-CA3' -RelatedCA 'Example-Sub-CA3' -Status $S -StatusCode $C -Confidence 'Confirmed' -Sources @('CA:COM') -Scope 'Local' `
                    -Message 'Certificate Services on the CA host sub-ca03.branch.example.test is not running (service state: Stopped), so the CA Example-Sub-CA3 was not read.'
                $links = @([pscustomobject]@{ Host = 'ndes01.corp.example.test'; CA = 'Example-Sub-CA3' })
                $new = @(Test-MspkiNdesCaDependency -Links $links -Findings @($pass, $ca))
                foreach ($x in $new) { $x | Add-Member -NotePropertyName Topic -NotePropertyValue ((Get-MspkiFindingDiagnosis -Finding $x).Topic) -Force }
                [pscustomobject]@{ Pass = $pass; New = $new }
            }
        }
    }
    It 'names the CA in the NDES finding (the issuer of its RA certificates)' {
        $r = & $script:ndesCase 'Pass' 'OK'
        $r.Pass.Message | Should -Match 'It issues from Example-Sub-CA3'
        $r.Pass.RelatedCA | Should -Be 'Example-Sub-CA3'
        @($r.New).Count | Should -Be 0
    }
    It 'warns that NDES cannot issue while the CA it issues from does not answer' {
        $r = & $script:ndesCase 'Fail' 'SERVICE_STOPPED'
        @($r.New).Count | Should -Be 1
        $r.New[0].Status | Should -Be 'Warning'
        $r.New[0].StatusCode | Should -Be 'CA_NO_ANSWER'
        $r.New[0].Category | Should -Be 'NDES'
        $r.New[0].Message | Should -Match 'NDES on ndes01\.corp\.example\.test answers SCEP requests, but the CA it issues from, Example-Sub-CA3, did not answer'
        $r.New[0].Topic | Should -Be 'NDES_CA_NO_ANSWER'
    }
    It 'lists NDES among the services that depend on the CA in the decommission readiness' {
        $r = & $script:ndesCase 'Pass' 'OK'
        $inv = [pscustomobject]@{ EnterpriseCAs = @([pscustomobject]@{ Name = 'Example-Sub-CA3'; DnsHostName = 'sub-ca03.branch.example.test'; DistinguishedName = 'CN=Example-Sub-CA3,CN=Enrollment Services'; EnrollmentServers = @() }); CACertificates = @() }
        $d = InModuleScope MspkiHealthCheck -Parameters @{ I = $inv; F = @($r.Pass) } { param($I, $F) Get-MspkiDecommissionReadiness -Inventory $I -Findings $F }
        $s = @($d.CAs[0].Items | Where-Object { $_.Kind -eq 'Services' -and $_.Name -match 'NDES' })
        $s.Count | Should -Be 1
        $s[0].Detail | Should -Be 'ndes01.corp.example.test'
    }
}