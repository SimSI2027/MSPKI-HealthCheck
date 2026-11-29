# Audit 4 low findings: event-log records of unusual shape (L-1), an expiry warning without a thumbprint (L-2), an unknown Lifecycle action
# (L-3), local CEP settings the user can write (L-6) and Active Directory refusing the read (L-7). Every read is mocked; example.test only.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:lcXml = @'
<Event xmlns="http://schemas.microsoft.com/win/2004/08/events/event"><System><Provider Name="Microsoft-Windows-CertificateServicesClient-Lifecycle-System"/><EventID Qualifiers="16384">1006</EventID><TimeCreated SystemTime="XTIMEX"/></System>
<UserData><CertNotificationData ProcessName="svchost.exe" AccountName="CORP\PC01$" Context="Machine"><Action>Enroll</Action><CertificateDetails Thumbprint="ab cd"><Template Name="ExampleRdp" OID="1.3.6.1.4.1.311.21.8.1.7"/></CertificateDetails></CertNotificationData></UserData></Event>
'@
    # A local-evidence run with AD read (or not), no certificate in any store, and the given Lifecycle and enrollment-event reads.
    $script:runLocal = {
        param($Lifecycle, $Enrollment, [bool]$AdRead = $true, [string]$Issue = '')
        InModuleScope MspkiHealthCheck -Parameters @{ Lc = $Lifecycle; Ae = $Enrollment; AdRead = $AdRead; Issue = $Issue } {
            param($Lc, $Ae, $AdRead, $Issue)
            Reset-MspkiEntityGraph
            Mock Read-MspkiLocalStore { [pscustomobject]@{ Store = ('Cert:\{0}\{1}' -f $Location, $Name); Certificates = @(); Error = $null } }
            Mock Get-MspkiEnterpriseStoreThumbprint { [pscustomobject]@{ Store = $Name; Thumbprints = @(); Exists = $true; Error = $null } }
            Mock Get-MspkiLifecycleEvent { $Lc }
            Mock Get-MspkiEnrollmentEvent { $Ae }
            Mock Get-MspkiEnrollmentPolicyState { [pscustomobject]@{ TemplateCache = @(); AutoEnrollment = @(); RdpTemplate = [pscustomobject]@{ Path = 'HKLM\y'; Template = ''; Error = $null } } }
            $inv = [pscustomobject]@{ AdRead = $AdRead; AdReadIssue = $Issue; Templates = @(); CACertificates = @() }
            @(Invoke-MspkiLocalEvidenceAnalysis -Inventory $inv)
        }
    }
    $script:noLc = [pscustomobject]@{ Events = @(); Logs = @() }
    $script:noAe = [pscustomobject]@{ Events = @(); Read = $true; Error = $null; Unread = 0 }
}

Describe 'L-1: event records of unusual shape are read or counted, never lost silently' {
    It 'reads an event id that carries a Qualifiers attribute' {
        $x = $script:lcXml -replace 'XTIMEX', '2026-11-05T13:25:56.000Z'
        $e = InModuleScope MspkiHealthCheck -Parameters @{ X = $x } { param($X) ConvertFrom-MspkiLifecycleEventXml -Xml $X }
        $e.EventId | Should -Be 1006
        $e.Time | Should -Be '2026-11-05T13:25:56Z'
    }

    It 'keeps a record whose time cannot be parsed or whose id is not a number (empty time, id 0)' {
        $x = ($script:lcXml -replace 'XTIMEX', 'not a time') -replace '>1006<', '>abc<'
        $e = InModuleScope MspkiHealthCheck -Parameters @{ X = $x } { param($X) ConvertFrom-MspkiLifecycleEventXml -Xml $X }
        $e.Time | Should -Be ''
        $e.EventId | Should -Be 0
        $e.Action | Should -Be 'Enroll'
    }

    It 'one autoenrollment record without a time does not lose the others; a record that cannot be read is counted' {
        $r = InModuleScope MspkiHealthCheck {
            $good = [pscustomobject]@{ Id = 13; TimeCreated = [datetime]'2026-11-02T00:00:00Z'; ProviderName = 'Microsoft-Windows-CertificateServicesClient-CertEnroll'; Level = 2; Message = 'failed'; Xml = '<Event><EventData><Data Name="Context">local system</Data></EventData></Event>' }
            $noTime = [pscustomobject]@{ Id = 64; TimeCreated = $null; ProviderName = 'Microsoft-Windows-CertificateServicesClient-AutoEnrollment'; Level = 3; Message = 'expiring'; Xml = '<Event/>' }
            $broken = [pscustomobject]@{ Id = 13; TimeCreated = 'not a date'; ProviderName = 'x'; Level = 2; Message = 'x'; Xml = '<Event/>' }
            foreach ($o in @($good, $noTime, $broken)) { $o | Add-Member -MemberType ScriptMethod -Name ToXml -Value { $this.Xml } }
            Mock Get-WinEvent { @($good, $noTime, $broken) }
            Get-MspkiEnrollmentEvent
        }
        $r.Read | Should -BeTrue
        $r.Error | Should -BeNullOrEmpty
        @($r.Events).Count | Should -Be 2
        @($r.Events | Where-Object { $_.EventId -eq 64 })[0].Time | Should -Be ''
        $r.Unread | Should -Be 1
    }

    It 'a Lifecycle record that cannot be parsed is counted, and the finding says so' {
        $r = InModuleScope MspkiHealthCheck -Parameters @{ X = ($script:lcXml -replace 'XTIMEX', '2026-11-05T13:25:56.000Z') } {
            param($X)
            $ok = [pscustomobject]@{ Xml = $X }; $bad = [pscustomobject]@{ Xml = '<Event><not closed' }
            foreach ($o in @($ok, $bad)) { $o | Add-Member -MemberType ScriptMethod -Name ToXml -Value { $this.Xml } }
            Mock Get-WinEvent { @($ok, $bad) }
            Get-MspkiLifecycleEvent
        }
        $r.Logs[0].Count | Should -Be 2
        $r.Logs[0].Unread | Should -Be 1
        $f = & $script:runLocal $r $script:noAe
        $lc = @($f | Where-Object { $_.Target -eq 'Certificate lifecycle events' })
        $lc.Count | Should -Be 1
        ($lc[0].Evidence -join "`n") | Should -Match '2 event\(s\) read, 1 record\(s\) could not be read'
        $lc[0].Message | Should -Match '; 2 record\(s\) could not be read\.$' -Because 'the mock serves both Lifecycle logs, one unreadable record each'
    }
}

Describe 'L-2: an expiry warning that names no certificate' {
    It 'says that the event names no certificate, instead of "Certificate []" that "is no longer in the store"' {
        $ae = [pscustomobject]@{ Read = $true; Error = $null; Unread = 0; Events = @([pscustomobject]@{ Time = '2026-11-01T00:00:00Z'; EventId = 64; Provider = 'Microsoft-Windows-CertificateServicesClient-AutoEnrollment'; Level = 'Warning'; Data = @{ Context = 'local system' }; Message = 'about to expire' }) }
        $f = & $script:runLocal $script:noLc $ae
        $w = @($f | Where-Object { $_.Message -like 'Autoenrollment warned*' })
        $w.Count | Should -Be 1
        $w[0].Target | Should -Not -Match '\[\]'
        $w[0].Message | Should -Not -Match 'no longer in the store'
        $w[0].Message | Should -Match 'does not name the certificate'
    }
}

Describe 'L-3: a Lifecycle event with an action the tool does not know' {
    It 'says that a Lifecycle event exists and names its action, instead of "no Lifecycle event"' {
        $o = InModuleScope MspkiHealthCheck {
            $i = [pscustomobject]@{ TemplateName = 'ExampleRdp'; TemplateDisplay = 'ExampleRdp'; Issuer = 'CN=Example Issuing CA' }
            Get-MspkiCertificateOrigin -Info $i -Events @([pscustomobject]@{ Action = 'Archived'; Process = 'svchost.exe'; Account = 'CORP\PC01$'; Context = 'Machine'; Time = '2026-11-05T13:25:56Z' })
        }
        $o.How | Should -Not -Match 'no Lifecycle event'
        $o.How | Should -Match 'action Archived'
        $o.Confidence | Should -Be 'Inferred'
    }
}

Describe 'L-6: CEP addresses from the user''s own settings are not trusted as authoritative' {
    It 'registers a CEP lead from HKCU local settings as Unverified, and one from Group Policy as Authoritative' {
        $leads = InModuleScope MspkiHealthCheck {
            Reset-MspkiLeadRegistry
            $inv = [pscustomobject]@{ EnterpriseCAs = @(); CepPolicies = @(
                    [pscustomobject]@{ IsWebService = $true; Url = 'https://cep-user.example.test/ADPolicyProvider_CEP_Kerberos/service.svc/CEP'; Source = 'Local:CEP:HKCU'; Managed = 'local configuration (user)'; KeyName = '{1}'; FriendlyName = '' }
                    [pscustomobject]@{ IsWebService = $true; Url = 'https://cep-gpo.example.test/ADPolicyProvider_CEP_Kerberos/service.svc/CEP'; Source = 'Policy:CEP:HKLM'; Managed = 'Group Policy (computer)'; KeyName = '{2}'; FriendlyName = '' }) }
            [void](Register-MspkiEnrollmentLead -Inventory $inv -SkipNetwork)
            @(Get-MspkiLead -Kind 'CEP')
        }
        @($leads | Where-Object { $_.Url -like '*cep-user*' })[0].Trust | Should -Be 'Unverified'
        @($leads | Where-Object { $_.Url -like '*cep-gpo*' })[0].Trust | Should -Be 'Authoritative'
    }
}

Describe 'L-7: keep the reason when Active Directory refused the read' {
    It 'tells a refused read of Public Key Services from an unreachable directory' {
        $r = InModuleScope MspkiHealthCheck {
            $ctx = [pscustomobject]@{ DomainController = 'dc01.corp.example.test'; PksDN = 'CN=Public Key Services,CN=Services,CN=Configuration,DC=corp,DC=example,DC=test' }
            Mock Get-MspkiLdapObject { throw (New-Object System.UnauthorizedAccessException('Access is denied.')) }
            $refused = (Get-MspkiPkiContainer -Context $ctx).Data
            Mock Get-MspkiLdapObject { throw (New-Object System.Runtime.InteropServices.COMException('The server is not operational.', -2147016646)) }
            $down = (Get-MspkiPkiContainer -Context $ctx).Data
            [pscustomobject]@{ Refused = $refused; Down = $down }
        }
        $r.Refused.Answered | Should -BeFalse
        $r.Refused.ReadIssue | Should -Be 'Refused'
        $r.Down.ReadIssue | Should -Be 'Unreachable'
    }

    It 'the local-only summary and the window say "refused", not "connect to the domain network", when AD refused' {
        $f = & $script:runLocal $script:noLc $script:noAe $false 'Refused'
        $s = @($f | Where-Object { $_.Target -eq 'This computer, without Active Directory' })[0]
        $s.Message | Should -Match 'refused'
        $s.Message | Should -Not -Match 'Connect to the domain network'
        $d = @($f | Where-Object { $_.Target -eq 'This computer, without Active Directory' })
        $d.Count | Should -Be 1
        $g = Join-Path $script:RepoRoot 'src\Gui'
        . (Join-Path $g 'GuiModel.ps1'); . (Join-Path $g 'GuiView.ps1')
        $data = [pscustomobject]@{ Inventory = [pscustomobject]@{ AdRead = $false; AdReadIssue = 'Refused' } }
        Get-MspkiGuiAdReadIssue -Data $data | Should -Be 'Refused'
        Get-MspkiGuiAdReadIssue -Data ([pscustomobject]@{ Inventory = [pscustomobject]@{ AdRead = $false } }) | Should -Be 'Unreachable'
        (Get-MspkiGuiAdNotReadText -Data $data) | Should -Match 'refused'
        (Get-MspkiGuiAdNotReadText -Data ([pscustomobject]@{ Inventory = [pscustomobject]@{ AdRead = $false } })) | Should -Match 'could not be reached'
    }
}
