# FIX-6 Part C and D4 (ruling B4-15; ROADMAP engine gap service-template-unpublished, RP-17): the templates an NDES server is configured
# to use are read from its registry, read-only, only on a host proven to be NDES (it answered SCEP and its RA certificates name the CA),
# only the three template names, "needs rights" otherwise. A template that the CA it issues from does not publish is a confirmed fault.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:RepoRoot = Split-Path $PSScriptRoot -Parent
    $script:Run = {
        param([string]$Outcome = 'Read', [string[]]$Published = @('Example-Other'), [hashtable]$Templates = @{ EncryptionTemplate = 'Example-Device'; GeneralPurposeTemplate = 'Example-Device'; SignatureTemplate = 'Example-Device' }, [switch]$SkipNetwork, [object[]]$Links = $null)
        InModuleScope MspkiHealthCheck -Parameters @{ O = $Outcome; P = $Published; T = $Templates; K = [bool]$SkipNetwork; L = $Links } { param($O, $P, $T, $K, $L)
            $script:read = New-Object System.Collections.ArrayList
            Mock Get-MspkiNdesTemplateConfig { [void]$script:read.Add($HostName); [pscustomobject]@{ HostName = $HostName; Outcome = $O; Detail = $(if ($O -eq 'Denied') { 'Access is denied.' } else { '' }); Templates = $(if ($O -eq 'Read') { $T } else { @{} }); ElapsedMs = 5 } }
            $inv = [pscustomobject]@{ EnterpriseCAs = @([pscustomobject]@{ Name = 'Example-Sub-CA'; DnsHostName = 'sub-ca01.corp.example.test'; Templates = $P }) }
            if ($null -eq $L) { $L = @([pscustomobject]@{ Host = 'ndes01.corp.example.test'; CA = 'Example-Sub-CA' }) }
            $out = @(Test-MspkiNdesTemplatePublication -Links $L -Inventory $inv -TimeoutSeconds 2 -SkipNetwork:$K)
            foreach ($f in $out) { $f | Add-Member -NotePropertyName Topic -NotePropertyValue ((Get-MspkiFindingDiagnosis -Finding $f).Topic) -Force }
            [pscustomobject]@{ Findings = $out; Read = @($script:read) }
        }
    }
}

Describe 'B4-15: the templates an NDES server uses, read from its registry' {
    It 'a template the CA does not publish: Fail, Confirmed, its own topic, the cause stamped with its evidence and RP-17 about it (LAB-5)' {
        $r = & $script:Run
        $f = @($r.Findings | Where-Object { $_.Status -eq 'Fail' })
        $f.Count | Should -Be 1
        $f[0].StatusCode | Should -Be 'NOT_CONFIGURED'
        $f[0].Confidence | Should -Be 'Confirmed'
        $f[0].RelatedCA | Should -Be 'Example-Sub-CA'
        $f[0].Message | Should -Match 'Example-Device'
        $f[0].Topic | Should -Be 'NDES_TEMPLATE_UNPUBLISHED'
        ($f[0].Evidence -join ' ') | Should -Match 'Example-Device'
        # LAB-5: the recorded lab finding (the NDES's own CA, one template removed) proved the read; the cause is now stamped, with the
        # sentence of what this run observed (the registry name and the CA's list).
        $c = @(@($f[0].ConfirmedCauses) | Where-Object { $_ })
        $c.Count | Should -Be 1
        $c[0].Cause | Should -Be 'service-template-unpublished'
        $c[0].Evidence | Should -Match 'Example-Device'
        $c[0].Evidence | Should -Match 'Example-Sub-CA'
        # RP-17 is about this finding (its AppliesTo names the topic), and the gate offers it as soon as its state is Offerable: the
        # finding carries the cause it repairs (the state itself is set only by a passed live cycle, D33).
        $ids = @(InModuleScope MspkiHealthCheck -Parameters @{ F = $f[0] } { param($F)
            $F | Add-Member -NotePropertyName Diagnosis -NotePropertyValue ([pscustomobject]@{ Topic = $F.Topic }) -Force
            $e = @(Get-MspkiFixScriptCatalog | Where-Object { [string]$_.Id -eq 'RP-17' })[0].Clone(); $e['State'] = 'Offerable'
            @(Get-MspkiFixScriptRelated -Finding $F | ForEach-Object { 'related:' + [string]$_.Id }) + @(Get-MspkiFixScriptMatch -Finding $F -Catalog @($e) | ForEach-Object { 'offered:' + [string]$_.Id }) })
        $ids | Should -Contain 'related:RP-17'
        $ids | Should -Contain 'offered:RP-17'
    }
    It 'a template that could not be read is never a stamped cause (needs rights)' {
        $r = & $script:Run -Outcome 'Denied'
        @($r.Findings | ForEach-Object { @($_.ConfirmedCauses) } | Where-Object { $_ }).Count | Should -Be 0
    }
    It 'the registry calls the cause confirmable (LAB-5 proof recorded)' {
        $def = InModuleScope MspkiHealthCheck { Get-MspkiFixCause -Id 'service-template-unpublished' }
        ($def.ContainsKey('Confirmable') -and $def['Confirmable'] -eq $false) | Should -BeFalse
    }
    It 'every template published: one Pass naming them, no cause' {
        $r = & $script:Run -Published @('Example-Device', 'Example-Other')
        @($r.Findings | Where-Object { $_.Status -ne 'Pass' }).Count | Should -Be 0
        @($r.Findings | Where-Object { $_.Status -eq 'Pass' })[0].Message | Should -Match 'Example-Device'
        @($r.Findings | ForEach-Object { @($_.ConfirmedCauses) } | Where-Object { $_ }).Count | Should -Be 0
    }
    It 'two different unpublished templates give one finding each' {
        $r = & $script:Run -Templates @{ EncryptionTemplate = 'Example-Enc'; GeneralPurposeTemplate = 'Example-Device'; SignatureTemplate = 'Example-Sig' } -Published @('Example-Device')
        @($r.Findings | Where-Object { $_.Status -eq 'Fail' }).Count | Should -Be 2
    }
    It 'refused: Skipped PERMISSION_DENIED, "needs rights", an administrator-only check that does not change the exit code' {
        $r = & $script:Run -Outcome 'Denied'
        $f = @($r.Findings)[0]
        $f.Status | Should -Be 'Skipped'
        $f.StatusCode | Should -Be 'PERMISSION_DENIED'
        $f.Message | Should -Match '^Needs rights'
        @($f.Sources) | Should -Contain 'NdesHost:WMI:StdRegProv'
        (InModuleScope MspkiHealthCheck -Parameters @{ F = $f } { param($F) Test-MspkiAdminOnlyFinding -Finding $F }) | Should -BeTrue
        $gap = InModuleScope MspkiHealthCheck -Parameters @{ F = $f } { param($F) Get-MspkiAdminOnlyGap -Findings @($F) }
        ($gap | ConvertTo-Json -Depth 5) | Should -Match 'NDES'
    }
    It 'no answer, or no NDES key: Skipped NOT_TESTED, never a pass' {
        foreach ($o in 'NoAnswer', 'NoKey', 'Error') {
            $f = @((& $script:Run -Outcome $o).Findings)[0]
            $f.Status | Should -Be 'Skipped' -Because $o
            $f.StatusCode | Should -Be 'NOT_TESTED' -Because $o
            $f.Topic | Should -Be 'NDES_TEMPLATES_NOT_READ' -Because $o
        }
    }
    It 'reads nothing with -SkipNetwork, and only on hosts that answered as NDES (the links), once per host' {
        (& $script:Run -SkipNetwork).Read.Count | Should -Be 0
        (& $script:Run -Links @()).Read.Count | Should -Be 0
        $two = @([pscustomobject]@{ Host = 'ndes01.corp.example.test'; CA = 'Example-Sub-CA' }, [pscustomobject]@{ Host = 'ndes01.corp.example.test'; CA = 'Example-Sub-CA2' })
        (& $script:Run -Links $two).Read.Count | Should -Be 1
    }
}

Describe 'B4-15: the remote read stays read-only and narrow' {
    It 'uses only StdRegProv GetStringValue, on the MSCEP key, for the three template names' {
        $src = [System.IO.File]::ReadAllText((Join-Path $script:RepoRoot 'src\Discovery\NdesConfiguration.ps1'))
        $methods = @([regex]::Matches($src, "-MethodName\s+'?(\w+)'?|'(Get\w+Value|Set\w+|Create\w+|Delete\w+)'") | ForEach-Object { ($_.Groups[1].Value + $_.Groups[2].Value) } | Where-Object { $_ } | Sort-Object -Unique)
        $methods | Should -Be @('GetStringValue')
        $src | Should -Match ([regex]::Escape('SOFTWARE\Microsoft\Cryptography\MSCEP'))
        foreach ($v in 'EncryptionTemplate', 'GeneralPurposeTemplate', 'SignatureTemplate') { $src | Should -Match $v }
        $src | Should -Not -Match 'Invoke-Command|New-PSSession|OpenRemoteBaseKey|Set\w*Value'
    }
}

Describe 'FIX-6 (AUDIT-6B A6B-48): checks that could not be made get their own topic, never "HTTPS of the host is broken"' {
    It 'the Cert Publishers check of a CA whose computer account was not found' {
        $t = InModuleScope MspkiHealthCheck {
            $f = New-MspkiFinding -Stage 'Analysis' -Category 'CA' -Target 'Example-Old-CA' -Status 'Skipped' -StatusCode 'NOT_TESTED' -Confidence 'Unknown' -Sources @('AD:EnrollmentServices') -Scope 'Local' `
                -Message 'Whether Example-Old-CA is a member of the Cert Publishers group of each domain was not checked: its computer account (old-ca01.corp.example.test) was not found: no computer with that host name'
            (Get-MspkiFindingDiagnosis -Finding $f).Topic
        }
        $t | Should -Be 'CERT_PUBLISHERS_NOT_CHECKED'
    }
}
