# DAY-3 item 9: Migration Planner slice MIG-2 (docs/MIGRATION-DESIGN.md section 19; owner decision D66). The other roles on a server
# (Web Enrolment, OCSP, CEP, CES, NDES, web publishing), rules MR-03 to MR-05, MR-08 to MR-12 and MR-15, their runbook steps with rights,
# their Migration view nodes, and the administrator-only reads (made only with -MigrationPlan, never admin$ or C$). Includes the
# false-positive cases: roles behind an alias of another server, an offline root, a CA with one role, unread reads, MR-04 never more
# than information, no shares. example.test names only.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    . (Join-Path $PSScriptRoot 'MigrationFixture.ps1')
    $script:Step = { param($Plan, [string]$Id) @($Plan.Plans[0].Runbook.Steps | Where-Object { $_.Id -eq $Id })[0] }
    $script:Svc = { param([string]$Kind, [string]$Url, [string]$HostName = '')
        $h = $(if ($HostName) { $HostName } else { ([Uri]$Url).Host })
        [pscustomobject]@{ Id = ('service:{0}:{1}' -f $Kind.ToLowerInvariant(), $h); Type = 'Service'; Name = $Kind; Properties = [pscustomobject]@{ Kind = $Kind; Url = $Url; HostName = $HostName } } }
    $script:HostE = { param([string]$Name, [string]$Ip, [string]$Canonical = '')
        $p = [ordered]@{ Addresses = @($Ip); DnsLookup = 'Found' }; if ($Canonical) { $p.CanonicalName = $Canonical; $p.AliasChain = @($Name, $Canonical) }
        [pscustomobject]@{ Id = 'host:' + $Name; Type = 'Host'; Name = $Name; Properties = [pscustomobject]$p } }
    # A run with an NDES server (its service account from the directory, two RA certificates) and its own host entity.
    $script:NdesRun = {
        param([scriptblock]$More = $null)
        & $script:NewRun {
            param($r)
            $r.Graph.Entities = @($r.Graph.Entities) + @(
                (& $script:HostE 'ndes01.corp.example.test' '192.0.2.40'),
                (& $script:Svc 'NDES' 'http://ndes01.corp.example.test/certsrv/mscep/mscep.dll' 'ndes01.corp.example.test'),
                [pscustomobject]@{ Id = 'account:svc-ndes'; Type = 'Account'; Name = 'svc-ndes'; Properties = [pscustomobject]@{ SamAccountName = 'svc-ndes'; Spns = @('HTTP/ndes01.corp.example.test', 'HTTP/ndes01') } },
                [pscustomobject]@{ Id = 'racert:' + ('D' * 40); Type = 'RACertificate'; Name = 'RA'; Properties = [pscustomobject]@{ Thumbprint = ('D' * 40); Template = 'EnrollmentAgentOffline'; NotAfter = '2028-12-01T00:00:00Z' } }
            )
            $r.Graph | Add-Member -NotePropertyName Relations -NotePropertyValue @(
                [pscustomobject]@{ From = 'account:svc-ndes'; To = 'host:ndes01.corp.example.test'; Type = 'identifies' },
                [pscustomobject]@{ From = 'racert:' + ('D' * 40); To = 'service:ndes:ndes01.corp.example.test'; Type = 'certificateOf' }) -Force
            if ($null -ne $More) { & $More $r }
        }
    }
    $script:AddReads = { param($r, [object[]]$Reads) $r.Inventory | Add-Member -NotePropertyName MigrationReads -NotePropertyValue @($Reads) -Force }
    $script:Read = { param([string]$HostName, [string]$Outcome = 'Read', $Ocsp = $null, $IisUsers = $null, [object[]]$Shares = @())
        [pscustomobject]@{ HostName = $HostName; ReadFrom = $HostName; Outcome = $Outcome; Detail = $(if ($Outcome -eq 'Denied') { 'Access is denied.' } else { '' }); Right = ''; Ocsp = $Ocsp; IisUsers = $IisUsers; Shares = @($Shares); ElapsedMs = 1 } }
}

Describe 'Role index and candidates' {
    It 'finds each role on its server, an alias leading to the canonical server' {
        $run = & $script:NewRun { param($r) $r.Graph.Entities = @($r.Graph.Entities) + @((& $script:Svc 'OCSP' 'http://pki.corp.example.test/ocsp'), (& $script:Svc 'WebEnrollment' 'https://ca01.corp.example.test/certsrv/')) }
        $idx = InModuleScope MspkiHealthCheck -Parameters @{ R = $run } { param($R) Get-MspkiMigrationRoleIndex -Results $R }
        @($idx['ca01.corp.example.test'].Roles | ForEach-Object { $_.Role }) | Should -Contain 'OCSP'
        @($idx['ca01.corp.example.test'].Roles | ForEach-Object { $_.Role }) | Should -Contain 'WebEnrollment'
        $idx.Contains('pki.corp.example.test') | Should -BeFalse
        @($idx['ca01.corp.example.test'].Roles | Where-Object { $_.Role -eq 'OCSP' })[0].Evidence -join ' ' | Should -Match 'alias \(CNAME\) of ca01'
    }
    It 'lists a server that runs no CA but serves an address as a candidate, with its roles' {
        $c = InModuleScope MspkiHealthCheck -Parameters @{ R = (& $script:NdesRun) } { param($R) @(Get-MspkiMigrationCandidate -Results $R) }
        @($c | ForEach-Object { $_.Host }) | Should -Contain 'ndes01.corp.example.test'
        @($c | Where-Object { $_.Host -eq 'ndes01.corp.example.test' })[0].Roles | Should -Be @('NDES')
        @($c | Where-Object { $_.Host -eq 'web01.corp.example.test' })[0].Roles | Should -Be @('WebPublishing')
        @($c | Where-Object { $_.Kind -eq 'OfflineRoot' })[0].Roles | Should -Be @('CA')
    }
    It 'resolves a name that has the same addresses as the server (its own A record, not an alias), and keeps it apart from the alias case' {
        $run = & $script:NewRun { param($r) $r.Graph.Entities = @($r.Graph.Entities) + @((& $script:HostE 'enroll.corp.example.test' '192.0.2.50'), (& $script:HostE 'cepces01.corp.example.test' '192.0.2.50'), (& $script:Svc 'CES' 'https://enroll.corp.example.test/Example%20Issuing%20CA_CES_Kerberos/service.svc')) }
        $p = & $script:Plan $run 'cepces01'
        $p.Subject.Host | Should -Be 'enroll.corp.example.test'
        $p.Plans[0].Roles | Should -Be @('CES')
        $p.Subject.AlsoKnownAs | Should -Contain 'cepces01.corp.example.test'
    }
}

Describe 'Role-only plan (a server with no CA)' {
    It 'NDES: MR-10 is a prerequisite naming the account, its SPNs, the RA certificates and the Intune checklist' {
        $p = & $script:Plan (& $script:NdesRun) 'ndes01'
        $p.Plans[0].CA | Should -Be ''
        $r = & $script:Rule $p 'MR-10'
        $r.Result | Should -Be 'Prerequisite'
        ($r.Evidence -join "`n") | Should -Match 'svc-ndes'
        ($r.Evidence -join "`n") | Should -Match 'HTTP/ndes01.corp.example.test'
        ($r.Evidence -join "`n") | Should -Match ('D' * 40)
        ($r.Evidence -join "`n") | Should -Match 'Intune'
        @($p.Plans[0].Rules | ForEach-Object { $_.Rule }) | Should -Not -Contain 'MR-06'
        @($p.Plans[0].Rules | ForEach-Object { $_.Rule }) | Should -Not -Contain 'MR-13'
    }
    It 'unread IIS_IUSRS is a checklist item that names the exact right and host (D69)' {
        $p = & $script:Plan (& $script:NdesRun) 'ndes01'
        (& $script:Rule $p 'MR-10').Evidence -join "`n" | Should -Match 'local Administrators on ndes01\.corp\.example\.test'
        (& $script:Rule $p 'MR-10').EvidenceState | Should -Be 'Inferred'
    }
    It 'a refused read says Refused with the right; a read showing the account outside IIS_IUSRS says so' {
        $p = & $script:Plan (& $script:NdesRun { param($r) & $script:AddReads $r @(& $script:Read 'ndes01.corp.example.test' 'Denied') }) 'ndes01'
        (& $script:Rule $p 'MR-10').Evidence -join "`n" | Should -Match 'Refused: needs local Administrators on ndes01'
        $iu = [pscustomobject]@{ Read = $true; Detail = ''; Members = @('NDES01\Other') }
        $p2 = & $script:Plan (& $script:NdesRun { param($r) & $script:AddReads $r @(& $script:Read 'ndes01.corp.example.test' 'Read' $null $iu) }) 'ndes01'
        (& $script:Rule $p2 'MR-10').Message | Should -Match 'NOT in IIS_IUSRS'
        $iu.Members = @('CORP\svc-ndes')
        $p3 = & $script:Plan (& $script:NdesRun { param($r) & $script:AddReads $r @(& $script:Read 'ndes01.corp.example.test' 'Read' $null $iu) }) 'ndes01'
        (& $script:Rule $p3 'MR-10').Message | Should -Not -Match 'NOT in IIS_IUSRS'
        (& $script:Rule $p3 'MR-10').EvidenceState | Should -Be 'Confirmed'
    }
    It 'the runbook has the NDES steps and no CA step; every step names its rights; no command holds a password' {
        $p = & $script:Plan (& $script:NdesRun) 'ndes01'
        $ids = & $script:Steps $p
        foreach ($id in 'P-23', 'X-25', 'X-26', 'V-20', 'D-20', 'D-21', 'R-20') { $ids | Should -Contain $id }
        foreach ($id in 'P-02', 'X-01', 'X-06', 'D-02', 'X-21', 'X-23') { $ids | Should -Not -Contain $id }
        (& $script:Step $p 'X-26').Command | Should -Be 'setspn -S HTTP/<NEW SERVER> "svc-ndes"'
        foreach ($s in $p.Plans[0].Runbook.Steps) { @($s.Rights).Count | Should -BeGreaterThan 0 -Because $s.Id; [string]$s.Command | Should -Not -Match '(?i)-(Service)?AccountPassword\s+["''\w]' }
        (& $script:Step $p 'X-25').Command | Should -Match 'Read-Host -AsSecureString'
    }
    It 'a web-publishing-only server: MR-15 checklist prerequisite and the web-path step' {
        $p = & $script:Plan (& $script:NewRun) 'web01'
        (& $script:Rule $p 'MR-15').Result | Should -Be 'Prerequisite'
        (& $script:Step $p 'X-27').What | Should -Match '/pki/'
        (& $script:Rule $p 'MR-08').Result | Should -Be 'Info'
    }
}

Describe 'Roles on a CA server' {
    It 'a CA whose only other role is publishing its own files is one role (no MR-08 prerequisite: false positive)' {
        $p = & $script:Plan (& $script:NewRun)
        (& $script:Rule $p 'MR-08').Result | Should -Be 'Info'
        (& $script:Rule $p 'MR-09').Result | Should -Be 'NotApplicable'
        (& $script:Rule $p 'MR-10').Result | Should -Be 'NotApplicable'
        (& $script:Rule $p 'MR-11').Result | Should -Be 'NotApplicable'
    }
    It 'OCSP and Web Enrolment on the CA server: MR-08 and MR-11 prerequisites; unread configurations name the right' {
        $run = & $script:NewRun { param($r) $r.Graph.Entities = @($r.Graph.Entities) + @((& $script:Svc 'OCSP' 'http://ca01.corp.example.test/ocsp'), (& $script:Svc 'WebEnrollment' 'https://ca01.corp.example.test/certsrv/')) }
        $p = & $script:Plan $run
        (& $script:Rule $p 'MR-08').Result | Should -Be 'Prerequisite'
        (& $script:Rule $p 'MR-11').Result | Should -Be 'Prerequisite'
        (& $script:Rule $p 'MR-11').Message | Should -Match 'local Administrators on ca01\.corp\.example\.test'
        $ids = & $script:Steps $p
        foreach ($id in 'P-20', 'P-22', 'X-20', 'X-21', 'X-22', 'X-06') { $ids | Should -Contain $id }
        $p.Plans[0].Verdict.OverallText | Should -Match 'prerequisites'
    }
    It 'read OCSP configurations are listed by name, CA and template' {
        $oc = [pscustomobject]@{ Read = $true; Detail = ''; Configs = @([pscustomobject]@{ Name = 'Example Issuing CA'; CAConfig = 'ca01.corp.example.test\Example Issuing CA'; SigningTemplate = 'OCSPResponseSigning'; SigningFlags = 0 }) }
        $run = & $script:NewRun { param($r) $r.Graph.Entities = @($r.Graph.Entities) + @(& $script:Svc 'OCSP' 'http://ca01.corp.example.test/ocsp'); & $script:AddReads $r @(& $script:Read 'ca01.corp.example.test' 'Read' $oc) }
        $p = & $script:Plan $run
        (& $script:Rule $p 'MR-11').EvidenceState | Should -Be 'Confirmed'
        (& $script:Rule $p 'MR-11').Evidence -join ' ' | Should -Match 'OCSPResponseSigning'
        (& $script:Step $p 'X-22').What | Should -Match 'OCSPResponseSigning'
    }
    It 'an OCSP address of the CA behind an alias of another server is not a role of the CA server (false positive)' {
        $run = & $script:NewRun { param($r) $r.Graph.Entities = @($r.Graph.Entities) + @((& $script:HostE 'ocsp.corp.example.test' '192.0.2.20' 'web01.corp.example.test'), (& $script:Svc 'OCSP' 'http://ocsp.corp.example.test/ocsp')) }
        $p = & $script:Plan $run
        (& $script:Rule $p 'MR-11').Result | Should -Be 'NotApplicable'
        $w = & $script:Plan $run 'web01'
        (& $script:Rule $w 'MR-11').Result | Should -Be 'Prerequisite'
    }
    It 'CES on the server: MR-09 is a risk with an unresolved checklist (another forest cannot be seen)' {
        $run = & $script:NewRun { param($r) $r.Graph.Entities = @($r.Graph.Entities) + @(& $script:Svc 'CES' 'https://ca01.corp.example.test/Example%20Issuing%20CA_CES_Kerberos/service.svc') }
        $p = & $script:Plan $run
        (& $script:Rule $p 'MR-09').Result | Should -Be 'Risk'
        (& $script:Rule $p 'MR-09').EvidenceState | Should -Be 'Unresolved'
        & $script:Steps $p | Should -Contain 'P-21'
    }
    It 'IIS applications read on the server confirm roles the directory does not show (CEP, NDES)' {
        $iis = [pscustomobject]@{ HostName = 'ca01.corp.example.test'; Read = $true; Sites = @([pscustomobject]@{ Name = 'Default Web Site'; State = 'Started'; Apps = @([pscustomobject]@{ Path = '/'; Pool = 'DefaultAppPool' }, [pscustomobject]@{ Path = '/ADPolicyProvider_CEP_Kerberos'; Pool = 'WSEnrollmentPolicyServer' }, [pscustomobject]@{ Path = '/CertSrv/mscep'; Pool = 'SCEP' }) }) }
        $p = & $script:Plan (& $script:NewRun { param($r) $r.Inventory | Add-Member -NotePropertyName MigrationIis -NotePropertyValue @($iis) -Force })
        $p.Plans[0].Roles | Should -Contain 'CEP'
        $p.Plans[0].Roles | Should -Contain 'NDES'
        (& $script:Rule $p 'MR-10').Evidence -join ' ' | Should -Match 'local Administrators on ca01\.corp\.example\.test'
        @($p.Plans[0].RoleFacts.Roles | Where-Object { $_.Role -eq 'CEP' })[0].State | Should -Be 'Confirmed'
    }
    It 'Web Enrollment and NDES application paths are classified by the one file that names them (NdesProbe.ps1)' {
        InModuleScope MspkiHealthCheck {
            Get-MspkiEnrollmentApplicationRole -Path '/CertSrv/mscep' | Should -Be 'NDES'
            Get-MspkiEnrollmentApplicationRole -Path '/CertSrv/mscep_admin' | Should -Be 'NDES'
            Get-MspkiEnrollmentApplicationRole -Path '/CertSrv' | Should -Be 'WebEnrollment'
            Get-MspkiEnrollmentApplicationRole -Path '/certsrv/other' | Should -Be ''
            Get-MspkiEnrollmentApplicationRole -Path '/ocsp' | Should -Be ''
        }
    }
}

Describe 'CA-side rules MR-03, MR-04, MR-05, MR-12' {
    It 'MR-04 is information only, for a legacy CryptoAPI provider and for CNG (false positive: never a prerequisite or blocker)' {
        foreach ($prov in 'Microsoft Strong Cryptographic Provider', 'Microsoft Software Key Storage Provider') {
            $run = & $script:NewRun ([scriptblock]::Create(('param($r) $r.Inventory.CaSettings[0].Platform.CspProvider = ''{0}''' -f $prov)))
            $r = & $script:Rule (& $script:Plan $run) 'MR-04'
            $r.Result | Should -Be 'Info' -Because $prov
        }
        (& $script:Rule (& $script:Plan (& $script:NewRun { param($r) $r.Inventory.CaSettings[0].Platform.CspProvider = 'Microsoft Strong Cryptographic Provider' })) 'MR-04').Message | Should -Match 'legacy CryptoAPI'
    }
    It 'MR-03: a provider that is not Microsoft is a prerequisite and drives the verdict once' {
        $p = & $script:Plan (& $script:NewRun { param($r) $r.Inventory.CaSettings[0].Platform.CspProvider = 'Example HSM Key Storage Provider' })
        (& $script:Rule $p 'MR-03').Result | Should -Be 'Prerequisite'
        @($p.Plans[0].Verdict.Drivers | Where-Object { $_.Driver -match 'hardware security module' }).Count | Should -Be 1
        (& $script:Rule (& $script:Plan (& $script:NewRun)) 'MR-03').Result | Should -Be 'Info'
    }
    It 'MR-05: key archival is a prerequisite with the recovery test step; none is information' {
        $p = & $script:Plan (& $script:NewRun { param($r) $r.Inventory.EnterpriseCAs[0].Properties.KraCertCount = 2 })
        (& $script:Rule $p 'MR-05').Result | Should -Be 'Prerequisite'
        & $script:Steps $p | Should -Contain 'V-21'
        @($p.Plans[0].Verdict.Drivers | Where-Object { $_.Driver -match 'Key archival' }).Count | Should -Be 1
        $q = & $script:Plan (& $script:NewRun)
        (& $script:Rule $q 'MR-05').Result | Should -Be 'Info'
        & $script:Steps $q | Should -Not -Contain 'V-21'
    }
    It 'MR-12 is information for an Enterprise CA; an offline root has every role rule not applicable' {
        (& $script:Rule (& $script:Plan (& $script:NewRun)) 'MR-12').Result | Should -Be 'Info'
        $o = & $script:Plan (& $script:NewRun) 'Example Root CA'
        foreach ($id in 'MR-08', 'MR-09', 'MR-10', 'MR-11', 'MR-12', 'MR-15') { (& $script:Rule $o $id).Result | Should -Be 'NotApplicable' -Because $id }
        (& $script:Rule $o 'MR-03').Result | Should -Be 'NotKnown'
    }
}

Describe 'MR-15 publishing shares' {
    It 'no share in the publication addresses: information (false positive)' {
        (& $script:Rule (& $script:Plan (& $script:NewRun)) 'MR-15').Result | Should -Be 'Info'
    }
    It 'a share not read names the host''s right; a read share lists its trustees' {
        $mut = { param($r) $r.Inventory.CaSettings[0].Migration.CrlPublicationUrls = @('65:C:\Windows\system32\CertSrv\CertEnroll\%3%8%9.crl', '6:\\web01.corp.example.test\pki$\%3%8%9.crl') }
        $p = & $script:Plan (& $script:NewRun $mut)
        $r = & $script:Rule $p 'MR-15'
        $r.Result | Should -Be 'Prerequisite'
        ($r.Evidence -join ' ') | Should -Match 'local Administrators on web01\.corp\.example\.test'
        $sh = [pscustomobject]@{ Name = 'pki$'; Read = $true; Detail = ''; Entries = @([pscustomobject]@{ Trustee = 'CORP\CA01$'; AccessMask = 1245631; AceType = 0 }) }
        $p2 = & $script:Plan (& $script:NewRun { param($r) & $mut $r; & $script:AddReads $r @(& $script:Read 'web01.corp.example.test' 'Read' $null $null @($sh)) })
        (& $script:Rule $p2 'MR-15').Evidence -join ' ' | Should -Match 'CORP\\CA01\$'
        & $script:Steps $p2 | Should -Contain 'X-28'
        # The share host's own plan sees the CA's share too.
        (& $script:Rule (& $script:Plan (& $script:NewRun $mut) 'web01') 'MR-15').Evidence -join ' ' | Should -Match 'pki\$'
    }
}

Describe 'Migration view role nodes' {
    It 'each role is a node with a stable id, its evidence and the steps that touch it' {
        $p = & $script:Plan (& $script:NdesRun) 'ndes01'
        $n = @($p.Plans[0].View.Nodes | Where-Object { $_.Id -eq 'role:ndes:ndes01.corp.example.test' })[0]
        $n | Should -Not -BeNullOrEmpty
        $n.Kind | Should -Be 'Role'
        @($n.Steps).Count | Should -BeGreaterThan 2
        @($p.Plans[0].View.Nodes | Where-Object { $_.Kind -eq 'CA' }).Count | Should -Be 0
        $a = & $script:Plan (& $script:NdesRun) 'ndes01'
        (@($a.Plans[0].View.Nodes | ForEach-Object { $_.Id }) -join ',') | Should -Be (@($p.Plans[0].View.Nodes | ForEach-Object { $_.Id }) -join ',')
    }
    It 'the exports name the roles of a role-only plan, never an empty CA' {
        $p = & $script:Plan (& $script:NdesRun) 'ndes01'
        $d = Join-Path $TestDrive 'mig2-export'; New-Item -ItemType Directory -Force $d | Out-Null
        InModuleScope MspkiHealthCheck -Parameters @{ P = $p; D = $d } { param($P, $D) Use-MspkiOutputFolder -Path $D | Out-Null; Write-MspkiMigrationExport -Folder $D -Plan $P | Out-Null }
        $md = Get-Content -Raw (Join-Path $d 'migration-plan.md')
        $md | Should -Match '## Roles on this server: NDES \(SCEP\)'
        $md | Should -Not -Match '(?m)^## CA\s*$'
        Get-Content -Raw (Join-Path $d 'migration-plan.html') | Should -Match '<h2>Roles on this server: NDES \(SCEP\)</h2>'
    }
}

Describe 'The reads: only with -MigrationPlan, read-only, never admin$ or C$ (static)' {
    BeforeAll {
        $script:ReadsText = Get-Content -Raw (Join-Path $script:SrcRoot 'Discovery\MigrationRoleReads.ps1')
        $script:StartText = Get-Content -Raw (Join-Path $script:SrcRoot 'Start-MspkiHealthCheck.ps1')
    }
    It 'is called once, inside the -MigrationPlan block' {
        $m = [regex]::Matches($script:StartText, 'Invoke-MspkiMigrationRoleRead\b')
        $m.Count | Should -Be 1
        $before = $script:StartText.Substring(0, $m[0].Index)
        $before.LastIndexOf('if ($MigrationPlan) {') | Should -BeGreaterThan $before.LastIndexOf('Decommission readiness not built')
        @(Get-ChildItem -Path $script:SrcRoot -Recurse -Filter *.ps1 | Where-Object { $_.Name -ne 'MigrationRoleReads.ps1' -and (Get-Content -Raw $_.FullName) -match 'Get-MspkiMigrationRoleRead\b' }).Count | Should -Be 0
    }
    It 'uses only read methods and never a file share, remote command or change' {
        $code = ($script:ReadsText -split "`n" | Where-Object { $_ -notmatch '^\s*#' }) -join "`n"
        $code | Should -Not -Match '(?i)admin\$|\bc\$'
        # No file access at all (a share is read through WMI, never opened): no file cmdlet or .NET file class.
        $code | Should -Not -Match '(?i)Get-ChildItem|Get-Content|Get-Acl|Test-Path|Get-Item\b|\[(System\.)?IO\.(File|Directory)'
        $code | Should -Not -Match '(?i)Invoke-Command|Enter-PSSession|New-PSSession|Set-CimInstance|New-CimInstance|Remove-CimInstance|Set-Item|New-Item|Remove-Item|Copy-Item|Start-Process|Win32_Process'
        foreach ($mth in [regex]::Matches($code, "MethodName\s+'?(\w+)") | ForEach-Object { $_.Groups[1].Value }) { $mth | Should -BeIn @('method', 'GetSecurityDescriptor') }
        foreach ($mth in [regex]::Matches($code, "& \`$reg '(\w+)'") | ForEach-Object { $_.Groups[1].Value }) { $mth | Should -BeIn @('EnumKey', 'GetStringValue', 'GetDWORDValue') }
    }
    It 'makes no read with -SkipNetwork' {
        $o = InModuleScope MspkiHealthCheck -Parameters @{ R = (& $script:NdesRun) } { param($R) Invoke-MspkiMigrationRoleRead -Results $R -Server 'ndes01' -SkipNetwork }
        @($o.Reads).Count | Should -Be 0
        @($o.Iis).Count | Should -Be 0
    }
}
