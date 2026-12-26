# FIX-12 V2-05 (RP-42): the Cert Publishers finding about another domain of the forest rests on one fact read in this run: the direct
# members of that domain's group and the CA's computer account (the cause's own definition of confirmed evidence, FixCauses.psd1). A CA
# whose templates store nothing in AD got Information / Confirmed with the cause and RP-42; a CA that DOES publish such templates (the
# case where the membership matters) got Warning / Inferred, no cause and no script, although the membership read is the same. The
# "Inferred" was about the impact (whether users of that domain enrol), which the message states only as a condition. Now both are
# Confirmed on the same read, and the evidence says what is not known. Its own domain without the token groups stays Inferred (A6B-32:
# a nested membership there is not seen). example.test only.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:caDn = 'CN=SUB-CA03,CN=Computers,DC=branch,DC=example,DC=test'
    $script:grp = { param($dom, $members) [pscustomobject]@{ Domain = $dom; Status = 'Found'; GroupDN = ('CN=Cert Publishers,CN=Users,DC={0}' -f ($dom -replace '\.', ',DC=')); Name = 'Cert Publishers'; DomainDN = ('DC={0}' -f ($dom -replace '\.', ',DC=')); NestedGroups = 0; Members = @($members); Error = '' } }
    $script:run = {
        param($Cas, $Groups)
        @(InModuleScope MspkiHealthCheck -Parameters @{ C = $Cas; G = $Groups } { param($C, $G) Test-MspkiCertPublishersMembership -CAs $C -Groups $G } | ForEach-Object { $_ })
    }
    $script:offer = {
        param($F)
        @(InModuleScope MspkiHealthCheck -Parameters @{ F = $F } { param($F) $F | Add-Member -NotePropertyName Diagnosis -NotePropertyValue (Get-MspkiFindingDiagnosis -Finding $F) -Force; Get-MspkiFixScriptMatch -Finding $F | ForEach-Object { $_.Id } })
    }
    $g = @((& $script:grp 'branch.example.test' @($script:caDn)), (& $script:grp 'corp.example.test' @('CN=SUB-CA01,OU=PKI,DC=corp,DC=example,DC=test')))
    $script:Matters = @(& $script:run @([pscustomobject]@{ Name = 'Example-Sub-CA3'; Host = 'sub-ca03.branch.example.test'; ComputerDN = $script:caDn; Error = ''; PublishToDs = @('Example-UserAuth') }) $g | Where-Object { $_.StatusCode -eq 'CONFIG_MISMATCH' })
    $script:Nothing = @(& $script:run @([pscustomobject]@{ Name = 'Example-Sub-CA3'; Host = 'sub-ca03.branch.example.test'; ComputerDN = $script:caDn; Error = ''; PublishToDs = @() }) $g | Where-Object { $_.StatusCode -eq 'CONFIG_MISMATCH' })
}

Describe 'V2-05: one read, one answer, for another domain''s Cert Publishers group' {
    It 'confirms the cause where the membership matters (templates that store certificates in AD), as it does where it does not yet' {
        $script:Matters.Count | Should -Be 1
        $w = $script:Matters[0]
        $w.Status | Should -Be 'Warning'
        $w.Confidence | Should -Be 'Confirmed'
        @($w.ConfirmedCauses | ForEach-Object { [string]$_.Cause }) | Should -Be @('ca-not-in-cert-publishers')
        [string]@($w.ConfirmedCauses)[0].Evidence | Should -Match 'direct members of the Cert Publishers group of corp\.example\.test .* were read in this run'
        $script:Nothing[0].Status | Should -Be 'Information'
        $script:Nothing[0].Confidence | Should -Be 'Confirmed'
    }
    It 'offers RP-42 on both (the cause is the same, read the same way)' {
        & $script:offer $script:Matters[0] | Should -Be @('RP-42')
        & $script:offer $script:Nothing[0] | Should -Be @('RP-42')
    }
    It 'says plainly what is not known: whether users or computers of that domain enrol on the templates, and nested membership' {
        $ev = ($script:Matters[0].Evidence -join "`n")
        $ev | Should -Match 'Whether users or computers of corp\.example\.test enrol on these templates is not known from here'
        $ev | Should -Match 'Nested membership ruled out: '   # FIX-5 (D114): the group holds no other group; tests/Fix5.FirstCause.Tests.ps1 has the case with one
        $script:Matters[0].Message | Should -Match 'users or computers of corp\.example\.test that enrol on them get no directory copy'
    }
    It 'keeps its own domain without the token groups Inferred, with no cause (A6B-32, control)' {
        $own = @(& $script:run @([pscustomobject]@{ Name = 'Example-Sub-CA3'; Host = 'sub-ca03.branch.example.test'; ComputerDN = $script:caDn; Error = ''; PublishToDs = @('Example-UserAuth') }) @((& $script:grp 'branch.example.test' @())))
        $own[0].Confidence | Should -Be 'Inferred'
        $own[0].PSObject.Properties['ConfirmedCauses'] | Should -BeNullOrEmpty
        @(& $script:offer $own[0]).Count | Should -Be 0
    }
}
