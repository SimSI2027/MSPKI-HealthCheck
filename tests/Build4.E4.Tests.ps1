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
        $script:grp = { param($dom, $members) [pscustomobject]@{ Domain = $dom; Status = 'Found'; GroupDN = ('CN=Cert Publishers,CN=Users,DC={0}' -f ($dom -replace '\.', ',DC=')); Name = 'Cert Publishers'; Members = @($members); Error = '' } }
    }
    It 'warns for each domain whose group does not hold the CA, with a topic that explains it and the RP-42 fix script' {
        $g = @((& $script:grp 'branch.example.test' @($script:caDn)), (& $script:grp 'corp.example.test' @('CN=SUB-CA01,OU=PKI,DC=corp,DC=example,DC=test')))
        $ds = @([pscustomobject]@{ Name = 'Example-Sub-CA3'; Host = 'sub-ca03.branch.example.test'; ComputerDN = $script:caDn; Error = ''; PublishToDs = @('Example-UserAuth') })
        $f = InModuleScope MspkiHealthCheck -Parameters @{ C = $ds; G = $g } { param($C, $G) Test-MspkiCertPublishersMembership -CAs $C -Groups $G }
        $w = @($f | Where-Object { $_.Status -eq 'Warning' })
        $w.Count | Should -Be 1
        $w[0].StatusCode | Should -Be 'CONFIG_MISMATCH'
        $w[0].Confidence | Should -Be 'Inferred'
        $w[0].Message | Should -Be 'Example-Sub-CA3 is not a member of the Cert Publishers group of corp.example.test: it cannot publish the certificates it issues to the user and computer objects of corp.example.test. It publishes 1 template(s) that store certificates in AD (Example-UserAuth); users or computers of corp.example.test that enrol on them get no directory copy.'
        @($f | Where-Object { $_.Status -eq 'Pass' }).Count | Should -Be 0
        # No template that stores certificates in AD: the gap is shown, but nothing is lost yet.
        $i = @(InModuleScope MspkiHealthCheck -Parameters @{ C = $script:cas; G = $g } { param($C, $G) Test-MspkiCertPublishersMembership -CAs $C -Groups $G } | Where-Object { $_.StatusCode -eq 'CONFIG_MISMATCH' })
        $i[0].Status | Should -Be 'Information'
        $i[0].Message | Should -Match 'nothing is lost yet'
        # Its own domain: setup adds it there, so missing is always a Warning.
        $own = @(InModuleScope MspkiHealthCheck -Parameters @{ C = $script:cas; G = @((& $script:grp 'branch.example.test' @())) } { param($C, $G) Test-MspkiCertPublishersMembership -CAs $C -Groups $G })
        $own[0].Status | Should -Be 'Warning'
        $own[0].Message | Should -Match 'own domain'
        $d = InModuleScope MspkiHealthCheck -Parameters @{ F = $w[0] } { param($F) Get-MspkiFindingDiagnosis -Finding $F }
        $d.Topic | Should -Be 'CA_NOT_CERT_PUBLISHER'
        $ids = @(InModuleScope MspkiHealthCheck -Parameters @{ F = $w[0]; D = $d } { param($F, $D) $F | Add-Member -NotePropertyName Diagnosis -NotePropertyValue $D -Force; Get-MspkiFixScriptMatch -Finding $F | ForEach-Object { $_.Id } })
        $ids | Should -Contain 'RP-42'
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
