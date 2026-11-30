# NIGHT-1 C1 (REQUIREMENTS CT-01 to CT-04): which CA publishes which template, as a matrix. Red then green: every test here
# failed before the matrix, the period decoder, the "publishes nothing" finding and the reporters existed.
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force

    # An Allow ACE as ConvertFrom-MspkiSecurityDescriptor returns it. Enroll = extended right 0x100 with the Enroll GUID.
    $script:ace = {
        param([string]$Sid, [string]$Principal, [string]$Guid, [string]$Type = 'Allow')
        [pscustomobject]@{ Sid = $Sid; Principal = $Principal; Type = $Type; Mask = 0x130; ObjectType = $Guid; InheritOnly = $false; Inherited = $false; Rights = @('Enroll') }
    }
    $script:enrollGuid = '0e10c968-78fb-11d2-90d4-00c04f79dc55'
    $script:autoGuid = 'a05b8cc2-17bc-4802-a710-e7c15ab866a2'
    $script:tpl = {
        param([string]$Name, [hashtable]$o = @{})
        $d = [ordered]@{
            Name = $Name; DisplayName = ('{0} display' -f $Name); DistinguishedName = ('CN={0},CN=Certificate Templates' -f $Name); Oid = ('1.3.6.1.4.1.311.21.8.1.{0}' -f $Name.Length)
            SchemaVersion = 2; NameFlag = 0; EnrollmentFlag = 0; RaSignature = 0; Eku = @('1.3.6.1.5.5.7.3.2'); ApplicationPolicies = @(); RaApplicationPolicies = @(); RaPolicies = @(); IssuancePolicies = @()
            OwnerSid = ''; Owner = ''; Acl = @(); AclError = ''; AclErrorClass = ''; WhenChanged = ''
            ValidityText = '1 year'; ValidityDays = 365; RenewalText = '6 weeks'; MinimalKeySize = 2048
        }
        foreach ($k in $o.Keys) { $d[$k] = $o[$k] }
        [pscustomobject]$d
    }
    $script:inv = {
        param([object[]]$Templates, [object[]]$CAs, [bool]$Read = $true)
        [pscustomobject]@{ TemplatesRead = $Read; Templates = @($Templates); EnterpriseCAs = @($CAs); KraRead = $false; OidRead = $false; Kra = @(); OidObjects = @() }
    }
    $script:ca = {
        param([string]$Name, [string[]]$Ad, $CaList = $null)
        $p = $null
        if ($null -ne $CaList) { $p = [pscustomobject]@{ Templates = @($CaList | ForEach-Object { [pscustomobject]@{ Name = $_; Oid = '' } }) } }
        [pscustomobject]@{ Name = $Name; Config = ('ca01.corp.example.test\{0}' -f $Name); DistinguishedName = ('CN={0},CN=Enrollment Services' -f $Name); Templates = @($Ad); Properties = $p }
    }
    $script:matrix = { param($i, $f = @()) InModuleScope MspkiHealthCheck -Parameters @{ I = $i; F = $f } { param($I, $F) Get-MspkiTemplateMatrix -Inventory $I -Findings $F } }
}

Describe 'ConvertFrom-MspkiPkiPeriod (pKIExpirationPeriod / pKIOverlapPeriod)' {
    It 'decodes the 8-byte negative interval into the units the template console shows' {
        InModuleScope MspkiHealthCheck {
            $b = { param([int64]$days) [BitConverter]::GetBytes([int64](-1 * $days * 864000000000)) }
            (ConvertFrom-MspkiPkiPeriod -Bytes (& $b 365)).Text | Should -Be '1 year'
            (ConvertFrom-MspkiPkiPeriod -Bytes (& $b 730)).Text | Should -Be '2 years'
            (ConvertFrom-MspkiPkiPeriod -Bytes (& $b 42)).Text | Should -Be '6 weeks'
            (ConvertFrom-MspkiPkiPeriod -Bytes (& $b 10)).Text | Should -Be '10 days'
            (ConvertFrom-MspkiPkiPeriod -Bytes (& $b 365)).Days | Should -Be 365
            (ConvertFrom-MspkiPkiPeriod -Bytes ([BitConverter]::GetBytes([int64](-8 * 36000000000)))).Text | Should -Be '8 hours'
        }
    }
    It 'returns an empty result for a missing or malformed value, never throws' {
        InModuleScope MspkiHealthCheck {
            (ConvertFrom-MspkiPkiPeriod -Bytes $null).Text | Should -Be ''
            (ConvertFrom-MspkiPkiPeriod -Bytes ([byte[]](1, 2, 3))).Text | Should -Be ''
        }
    }
    It 'reads validity, renewal and minimum key size from a template record' {
        InModuleScope MspkiHealthCheck {
            $rec = @{ cn = @('Example-WebServer'); 'pkiexpirationperiod' = @(, [BitConverter]::GetBytes([int64](-730 * 864000000000))); 'pkioverlapperiod' = @(, [BitConverter]::GetBytes([int64](-42 * 864000000000))); 'mspki-minimal-key-size' = @(4096) }
            $t = ConvertFrom-MspkiTemplateRecord -Record $rec
            $t.ValidityText | Should -Be '2 years'
            $t.ValidityDays | Should -Be 730
            $t.RenewalText | Should -Be '6 weeks'
            $t.MinimalKeySize | Should -Be 4096
        }
    }
}

Describe 'Get-MspkiTemplateMatrix: cells (CT-01)' {
    It 'marks a template the CA itself confirms as Confirmed, and an AD-only list (CA unread) as Referenced' {
        $m = & $script:matrix (& $script:inv @((& $script:tpl 'User'), (& $script:tpl 'Machine')) @((& $script:ca 'Example-Sub-CA' @('User', 'Machine') @('User', 'Machine')), (& $script:ca 'Example-Root-CA' @('User'))))
        $u = @($m.Templates | Where-Object Name -eq 'User')[0]
        ($u.Cells | Where-Object CA -eq 'Example-Sub-CA').State | Should -Be 'Confirmed'
        ($u.Cells | Where-Object CA -eq 'Example-Root-CA').State | Should -Be 'Referenced'
        ($u.Cells | Where-Object CA -eq 'Example-Root-CA').Text | Should -Be 'Published (AD says so; the CA was not read)'
        $mc = @($m.Templates | Where-Object Name -eq 'Machine')[0]
        ($mc.Cells | Where-Object CA -eq 'Example-Root-CA').State | Should -Be 'None'
        $u.PublishedOn | Should -Be 2
    }
    It 'shows both kinds of disagreement between the AD list and the CA list' {
        $m = & $script:matrix (& $script:inv @((& $script:tpl 'User'), (& $script:tpl 'Machine')) @((& $script:ca 'Example-Sub-CA' @('User') @('Machine'))))
        (@($m.Templates | Where-Object Name -eq 'User')[0].Cells | Where-Object CA -eq 'Example-Sub-CA').State | Should -Be 'AdOnly'
        (@($m.Templates | Where-Object Name -eq 'Machine')[0].Cells | Where-Object CA -eq 'Example-Sub-CA').State | Should -Be 'CaOnly'
        @($m.CAs)[0].Disagreements | Should -Be 2
        @($m.CAs)[0].ListSource | Should -Be 'AD and the CA'
    }
    It 'gives a row to a published name that has no template object, and says so' {
        $m = & $script:matrix (& $script:inv @((& $script:tpl 'User')) @((& $script:ca 'Example-Sub-CA' @('User', 'Example-Ghost'))))
        $g = @($m.Templates | Where-Object Name -eq 'Example-Ghost')[0]
        $g.ObjectFound | Should -BeFalse
        ($g.Cells | Where-Object CA -eq 'Example-Sub-CA').State | Should -Be 'Referenced'
    }
    It 'counts templates published nowhere and CAs that publish nothing' {
        $m = & $script:matrix (& $script:inv @((& $script:tpl 'User'), (& $script:tpl 'Spare')) @((& $script:ca 'Example-Sub-CA' @('User')), (& $script:ca 'Example-Sub-CA2' @() @())))
        $m.Counts.PublishedNowhere | Should -Be 1
        $m.Counts.CAsPublishingNothing | Should -Be 1
        @($m.Templates | Where-Object Name -eq 'Spare')[0].PublishedOn | Should -Be 0
    }
    It 'is matched case-insensitively (AD and the CA may differ in case)' {
        $m = & $script:matrix (& $script:inv @((& $script:tpl 'User')) @((& $script:ca 'Example-Sub-CA' @('USER') @('user'))))
        (@($m.Templates)[0].Cells | Where-Object CA -eq 'Example-Sub-CA').State | Should -Be 'Confirmed'
    }
}

Describe 'Get-MspkiTemplateMatrix: template facts (CT-02)' {
    It 'fills display name, schema, purposes, validity, subject source, approval, signatures and key size' {
        $t = & $script:tpl 'Example-WebServer' @{ SchemaVersion = 4; NameFlag = 1; EnrollmentFlag = 2; RaSignature = 1; Eku = @('1.3.6.1.5.5.7.3.1'); MinimalKeySize = 3072; ValidityText = '2 years' }
        $r = @((& $script:matrix (& $script:inv @($t) @((& $script:ca 'Example-Sub-CA' @('Example-WebServer'))))).Templates)[0]
        $r.DisplayName | Should -Be 'Example-WebServer display'
        $r.SchemaVersion | Should -Be 4
        $r.Purposes | Should -Match 'Server Authentication'
        $r.Validity | Should -Be '2 years'
        $r.SubjectFrom | Should -Match 'request'
        $r.ManagerApproval | Should -BeTrue
        $r.RaSignatures | Should -Be 1
        $r.MinimalKeySize | Should -Be 3072
    }
    It 'says "built from Active Directory" when the enrollee does not supply the subject, and "any purpose" without an EKU' {
        $t = & $script:tpl 'Example-Any' @{ Eku = @(); ApplicationPolicies = @() }
        $r = @((& $script:matrix (& $script:inv @($t) @())).Templates)[0]
        $r.SubjectFrom | Should -Match 'Active Directory'
        $r.Purposes | Should -Match 'any purpose'
    }
    It 'summarises who may enroll and auto-enroll: broad groups by name, other principals as a count (no account names, no SIDs)' {
        $acl = @(
            (& $script:ace 'S-1-5-11' 'NT AUTHORITY\Authenticated Users' $script:enrollGuid),
            (& $script:ace 'S-1-5-21-1-2-3-513' 'CORP\Domain Users' $script:autoGuid),
            (& $script:ace 'S-1-5-21-1-2-3-1105' 'CORP\pki-admin' $script:enrollGuid),
            (& $script:ace 'S-1-5-21-1-2-3-1106' 'CORP\std-user' $script:enrollGuid 'Deny')
        )
        $r = @((& $script:matrix (& $script:inv @((& $script:tpl 'User' @{ Acl = $acl })) @())).Templates)[0]
        $r.Enroll | Should -Match 'Authenticated Users'
        $r.Enroll | Should -Match '1 other'
        $r.Enroll | Should -Not -Match 'pki-admin'
        $r.Enroll | Should -Not -Match 'S-1-5'
        $r.AutoEnroll | Should -Match 'Domain Users'
        $r.AclRead | Should -BeTrue
    }
    It 'says the rights are unknown when the security descriptor was not read' {
        $r = @((& $script:matrix (& $script:inv @((& $script:tpl 'User' @{ AclError = 'not returned' })) @())).Templates)[0]
        $r.Enroll | Should -Match 'not read'
        $r.AclRead | Should -BeFalse
    }
    It 'links the template''s non-passing findings by id and key' {
        $f = @([pscustomobject]@{ Id = 'F0007'; Key = 'k7'; Category = 'Template'; Target = 'User'; Status = 'Fail'; StatusCode = 'CONFIG_RISK'; Message = 'ESC1 ...' },
            [pscustomobject]@{ Id = 'F0008'; Key = 'k8'; Category = 'Template'; Target = 'User'; Status = 'Pass'; StatusCode = 'OK'; Message = 'fine' },
            [pscustomobject]@{ Id = 'F0009'; Key = 'k9'; Category = 'CA'; Target = 'User'; Status = 'Fail'; StatusCode = 'OK'; Message = 'other category' })
        $r = @((& $script:matrix (& $script:inv @((& $script:tpl 'User')) @()) $f).Templates)[0]
        @($r.Risks).Count | Should -Be 1
        $r.Risks[0].Id | Should -Be 'F0007'
        $r.Risks[0].Key | Should -Be 'k7'
    }
    It 'returns an honest empty matrix when the templates were not read' {
        $m = & $script:matrix (& $script:inv @() @((& $script:ca 'Example-Sub-CA' @('User'))) $false)
        $m.TemplatesRead | Should -BeFalse
        @($m.Templates)[0].ObjectFound | Should -BeNullOrEmpty
    }
}

Describe 'Test-MspkiAdContainerObject: a CA that publishes nothing (CT-03)' {
    It 'warns about an Enterprise CA whose AD list is empty, Referenced when the CA was not read' {
        $f = InModuleScope MspkiHealthCheck -Parameters @{ I = (& $script:inv @((& $script:tpl 'User')) @((& $script:ca 'Example-Sub-CA' @('User')), (& $script:ca 'Example-Sub-CA2' @()))) } { param($I) Test-MspkiAdContainerObject -Inventory $I }
        $w = @($f | Where-Object { $_.Target -eq 'Example-Sub-CA2' -and $_.Status -eq 'Warning' })
        $w.Count | Should -Be 1
        $w[0].StatusCode | Should -Be 'NOT_CONFIGURED'
        $w[0].Confidence | Should -Be 'Referenced'
        $w[0].Message | Should -Match 'publishes no certificate template'
    }
    It 'is Confirmed when the CA itself reports an empty list too' {
        $f = InModuleScope MspkiHealthCheck -Parameters @{ I = (& $script:inv @((& $script:tpl 'User')) @((& $script:ca 'Example-Sub-CA2' @() @()))) } { param($I) Test-MspkiAdContainerObject -Inventory $I }
        @($f | Where-Object { $_.Target -eq 'Example-Sub-CA2' -and $_.Status -eq 'Warning' })[0].Confidence | Should -Be 'Confirmed'
    }
    It 'does not raise it when the CA offers templates that AD does not list (that is the disagreement finding)' {
        $f = InModuleScope MspkiHealthCheck -Parameters @{ I = (& $script:inv @((& $script:tpl 'User')) @((& $script:ca 'Example-Sub-CA2' @() @('User')))) } { param($I) Test-MspkiAdContainerObject -Inventory $I }
        @($f | Where-Object { $_.Message -match 'publishes no certificate template' }).Count | Should -Be 0
    }
}

Describe 'Reporters: template-matrix.csv and the report section (CT-04)' {
    It 'builds the CSV with one row per template and one column per CA' {
        $m = & $script:matrix (& $script:inv @((& $script:tpl 'User'), (& $script:tpl '=Evil')) @((& $script:ca 'Example-Sub-CA' @('User') @('User')), (& $script:ca 'Example-Root-CA' @())))
        $csv = InModuleScope MspkiHealthCheck -Parameters @{ M = $m } { param($M) ConvertTo-MspkiTemplateMatrixCsv -Matrix $M }
        $lines = @($csv -split "`r`n" | Where-Object { $_ })
        $lines.Count | Should -Be 3
        $lines[0] | Should -Match '"CA: Example-Sub-CA","CA: Example-Root-CA"'
        $lines[0] | Should -Match '"Template","Display name","Schema version"'
        ($lines | Where-Object { $_ -like '"User"*' }) | Should -Match 'Published \(the CA confirms\)'
        ($lines | Where-Object { $_ -like '*Evil*' }) | Should -Match "^`"'=Evil`""
    }
    It 'writes template-matrix.csv beside the other reports and puts the matrix in report.html' {
        $folder = Join-Path $TestDrive ('m' + [guid]::NewGuid().ToString('N').Substring(0, 6))
        $m = & $script:matrix (& $script:inv @((& $script:tpl 'User')) @((& $script:ca 'Example-Sub-CA' @('User') @('User'))))
        $inv = [pscustomobject]@{ TemplateMatrix = $m }
        InModuleScope MspkiHealthCheck -Parameters @{ D = $folder; Inv = $inv } {
            param($D, $Inv)
            $null = Use-MspkiOutputFolder -Path $D
            $ri = [pscustomobject]@{ RunId = 'r1'; Tool = 'MSPKI Health Check'; Version = '0.1.0'; StartedUtc = '2026-11-30T00:00:00Z'; UserContext = 'CORP\std-user'; IsAdmin = $false; ComputerName = 'ws01' }
            $r = Write-MspkiRunReport -Folder $D -RunInfo $ri -Inventory $Inv -Findings @() -ExitCode 0
            $r.MatrixCsvPath | Should -Be (Join-Path $D 'template-matrix.csv')
        }
        Test-Path (Join-Path $folder 'template-matrix.csv') | Should -BeTrue
        $h = [IO.File]::ReadAllText((Join-Path $folder 'report.html'))
        $h | Should -Match 'id="template-matrix"'
        $h | Should -Match 'Published \(the CA confirms\)'
    }
}
