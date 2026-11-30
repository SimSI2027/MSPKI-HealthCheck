# FIX-2 B2 (N1-14, A5-12 live): ESC15 / CVE-2024-49019. A schema version 1 template with an enrollee-supplied subject, broad Enroll, no
# approval and no signatures is a CONDITION: Medium, Inferred (the CA's update level cannot be read), never Confirmed. Each test failed on
# the old behaviour (no ESC15 finding), then the pattern was added. Fixed, awaiting independent verification.
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:enrollGuid = '0e10c968-78fb-11d2-90d4-00c04f79dc55'
    $script:du = 'S-1-5-21-1111-2222-3333-513'
    $script:da = 'S-1-5-21-1111-2222-3333-512'
    $script:ace = { param($sid, $mask, $objType = '') @{ Sid = $sid; Principal = ('CORP\' + $sid); Type = 'Allow'; Mask = [int64]$mask; ObjectType = $objType; InheritOnly = $false; Inherited = $false; Rights = @('x') } }
    $script:tpl = {
        param([string]$Name = 'Example-V1Web', [hashtable]$o = @{})
        $t = [ordered]@{
            Name = $Name; DisplayName = $Name; DistinguishedName = ('CN={0},CN=Certificate Templates,CN=Public Key Services,CN=Services,CN=Configuration,DC=corp,DC=example,DC=test' -f $Name)
            Oid = '1.3.6.1.4.1.311.21.8.100.7'; SchemaVersion = 1; NameFlag = [int64]1; EnrollmentFlag = [int64]0; RaSignature = 0
            Eku = @('1.3.6.1.5.5.7.3.1'); ApplicationPolicies = @(); RaApplicationPolicies = @(); RaPolicies = @(); IssuancePolicies = @()
            OwnerSid = $script:da; Owner = 'CORP\Domain Admins'; Acl = @((& $script:ace $script:da 0x10000000), (& $script:ace $script:du 0x100 $script:enrollGuid)); AclError = ''
        }
        foreach ($k in $o.Keys) { $t[$k] = $o[$k] }
        [pscustomobject]$t
    }
    $script:inv = { param([object[]]$T, $Published = $null)
        $n = $Published; if ($null -eq $n) { $n = @($T | ForEach-Object { $_.Name }) }
        [pscustomobject]@{ TemplatesRead = $true; Templates = @($T); OidObjects = @(); EnterpriseCAs = @([pscustomobject]@{ Name = 'Example-Sub-CA'; Templates = @($n); Properties = $null }) } }
    $script:run = { param($i) @(InModuleScope MspkiHealthCheck -Parameters @{ I = $i } { param($I) Test-MspkiTemplateEnrollmentRisk -Inventory $I }) }
    $script:hits = { param($f, $rule) @($f | Where-Object { $_.StatusCode -eq 'CONFIG_RISK' -and $_.Message -like ('*pattern {0}:*' -f $rule) }) }
}

Describe 'FIX-2 B2: ESC15 is reported as a condition' {
    It 'fires for a schema 1 server-authentication template with an enrollee-supplied subject and broad Enroll (the NIGHT-1 miss)' {
        $f = & $script:run (& $script:inv @((& $script:tpl)))
        $h = @(& $script:hits $f 'ESC15')
        $h.Count | Should -Be 1
        $h[0].Status | Should -Be 'Warning'
        $h[0].Severity | Should -Be 'Medium'
        $h[0].Confidence | Should -Be 'Inferred'
        $h[0].Confidence | Should -Not -Be 'Confirmed'
        ($h[0].Evidence -join "`n") | Should -Match 'Not read \(a condition, not a fact\): whether each CA that publishes it has the November 2024'
        $h[0].Notes | Should -Match 'CVE-2024-49019'
        @(& $script:hits $f 'ESC1').Count | Should -Be 0
        $d = InModuleScope MspkiHealthCheck -Parameters @{ F = $h[0] } { param($F) Get-MspkiFindingDiagnosis -Finding $F }
        $d.Topic | Should -Be 'ESC15'
        @($d.Causes)[0].Id | Should -Be 'v1-template-open-to-broad-group'
    }
    It 'is named beside ESC1 for a schema 1 copy with client authentication' {
        $f = & $script:run (& $script:inv @((& $script:tpl 'Example-V1User' @{ Eku = @('1.3.6.1.5.5.7.3.2') })))
        @(& $script:hits $f 'ESC1').Count | Should -Be 1
        @(& $script:hits $f 'ESC15').Count | Should -Be 1
    }
    It 'does not fire for schema 2, for a template without an enrollee-supplied subject, without broad Enroll, or with approval' {
        (& $script:hits (& $script:run (& $script:inv @((& $script:tpl 'V2' @{ SchemaVersion = 2 })))) 'ESC15').Count | Should -Be 0
        (& $script:hits (& $script:run (& $script:inv @((& $script:tpl 'NoSubject' @{ NameFlag = [int64]0 })))) 'ESC15').Count | Should -Be 0
        (& $script:hits (& $script:run (& $script:inv @((& $script:tpl 'AdminsOnly' @{ Acl = @((& $script:ace $script:da 0x10000000), (& $script:ace $script:da 0x100 $script:enrollGuid)) })))) 'ESC15').Count | Should -Be 0
        (& $script:hits (& $script:run (& $script:inv @((& $script:tpl 'Approval' @{ EnrollmentFlag = [int64]2 })))) 'ESC15').Count | Should -Be 0
    }
    It 'is one step lower and marked Unpublished when no CA publishes the template' {
        $h = @(& $script:hits (& $script:run (& $script:inv @((& $script:tpl)) @())) 'ESC15')
        $h.Count | Should -Be 1
        $h[0].Status | Should -Be 'Information'
        $h[0].Message | Should -Match '^\[Unpublished\]'
    }
    It 'is listed among the evaluated patterns, and coverage no longer calls ESC15 "not covered"' {
        $f = & $script:run (& $script:inv @((& $script:tpl 'Safe' @{ SchemaVersion = 2 })))
        $s = @($f | Where-Object { $_.Message -like 'Reviewed *' })[0]
        ($s.Evidence -join "`n") | Should -Match 'Patterns evaluated: [^.]*ESC15'
        $cov = InModuleScope MspkiHealthCheck -Parameters @{ F = $f } { param($F) Get-MspkiRunCoverage -Findings $F -Inventory ([pscustomobject]@{ AdRead = $true; EnterpriseCAs = @() }) }
        $sec = @($cov.Areas | Where-Object { $_.Key -eq 'Security' })[0]
        @($sec.Beyond | Where-Object { $_.Short -match 'ESC15' }).Count | Should -Be 0
        @($sec.Beyond | Where-Object { $_.Short -match 'ESC14' }).Count | Should -Be 1
    }
}
