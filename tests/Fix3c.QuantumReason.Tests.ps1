# FIX-3C item 4 (CHECK-3C C3C-03; owner decisions D49, D50, D53 and D69): the Quantum Readiness cards PQ-06 (CA platforms) and PQ-07 (CA
# key providers) give the real reason when something was not read: the missing right (exact right and host), a host that did not answer,
# a run without network requests, or what else it was. Before, both cards blamed missing rights whatever the cause, beside a stage line
# that gave the true one. The page, the report and results.json say the same; the score and the exit code do not depend on it.

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    foreach ($guiFile in 'GuiModel.ps1', 'GuiView.ps1', 'GuiMission.ps1', 'GuiQuantum.ps1') { . (Join-Path $script:RepoRoot ('src\Gui\' + $guiFile)) }
    . (Join-Path $PSScriptRoot 'Gui8.QuantumEstate.ps1')

    # A classical estate: one RSA root and Enterprise CAs CA01, CA02 ... with the outcome of the read of each CA host.
    # @{ Outcome; Platform (what was read; $null = nothing); NoHost (the CA object names no host) }
    $script:Run = {
        param([hashtable[]]$Hosts, [switch]$SkipNetwork)
        $root = & $script:Load 'rsa3072-root.cer'
        $i = 0; $ent = @(); $set = @()
        foreach ($h in $Hosts) {
            $i++; $n = 'CA{0:00}' -f $i; $dns = $(if ($h.NoHost) { '' } else { $n.ToLowerInvariant() + '.example.test' })
            $ent += [pscustomobject]@{ Name = $n; CommonName = $n; DnsHostName = $dns; Config = 'x'; Templates = @(); CertificateThumbprints = @($root.Thumbprint); Properties = $null }
            $set += [pscustomobject]@{ CA = $n; Host = $dns; Outcome = $h.Outcome; Platform = $h.Platform }
        }
        InModuleScope MspkiHealthCheck { Reset-MspkiCryptoSighting }
        $inv = [pscustomobject]@{ AdRead = $true; TemplatesRead = $true; EnterpriseCAs = $ent; CACertificates = @(& $script:Entry $root 'ca01' 'EnterpriseRoot'); Templates = @(); CaSettings = $set
            Leads = @(); NdesHosts = @(); Kra = @(); AdContext = [pscustomobject]@{ DomainController = '' } }
        InModuleScope MspkiHealthCheck -Parameters @{ D = [pscustomobject]@{ Inventory = $inv }; S = [bool]$SkipNetwork } { param($D, $S)
            Invoke-MspkiQuantumReadinessAnalysis -Discovery $D -Findings @() -SkipNetwork:$S -Now ([DateTime]::new(2026, 12, 8, 0, 0, 0, [DateTimeKind]::Utc)) }
    }
    $script:NoUbr = { $p = & $script:Platform '26100' $null; $p.CspRead = $false; $p.CspProvider = ''; $p }
    $script:NothingRead = { $p = & $script:Platform '' $null; $p.OsRead = $false; $p.CspRead = $false; $p.CspProvider = ''; $p }
    $script:Cases = [ordered]@{
        denied    = & $script:Run @(@{ Outcome = 'Denied'; Platform = (& $script:NothingRead) }, @{ Outcome = 'Denied'; Platform = $null })
        noanswer  = & $script:Run @(@{ Outcome = 'NoAnswer'; Platform = (& $script:NothingRead) }, @{ Outcome = 'NoAnswer'; Platform = $null })
        nonetwork = & $script:Run @(@{ Outcome = 'Skipped'; Platform = (& $script:NothingRead) }, @{ Outcome = 'Skipped'; Platform = $null }) -SkipNetwork
        mixed     = & $script:Run @(@{ Outcome = 'Denied'; Platform = $null }, @{ Outcome = 'NoAnswer'; Platform = $null })
        noubr     = & $script:Run @(@{ Outcome = 'Read'; Platform = (& $script:NoUbr) })
        error     = & $script:Run @(@{ Outcome = 'Error'; Platform = $null })
        nokey     = & $script:Run @(@{ Outcome = 'NoCaKey'; Platform = $null })
        nohost    = & $script:Run @(@{ Outcome = 'Skipped'; Platform = $null; NoHost = $true })
        partread  = & $script:Run @(@{ Outcome = 'Read'; Platform = (& $script:Platform '20348' 1000) }, @{ Outcome = 'NoAnswer'; Platform = $null })
        partdeny  = & $script:Run @(@{ Outcome = 'Read'; Platform = (& $script:Platform '20348' 1000) }, @{ Outcome = 'Denied'; Platform = $null })
    }
    $script:Of = { param([string]$Case, [string]$Rule) @($script:Cases[$Case].Findings | Where-Object { $_.Rule -eq $Rule })[0] }
}

Describe 'C3C-03: PQ-06 and PQ-07 name the real reason' {
    It 'rights missing: the exact right and every host, as before' {
        foreach ($rule in 'PQ-06', 'PQ-07') {
            $f = & $script:Of 'denied' $rule
            $f.Status | Should -Be 'Skipped'; $f.StatusCode | Should -Be 'PERMISSION_DENIED'
            foreach ($h in 'ca01', 'ca02') { $f.Message | Should -Match ('local Administrators on {0}\.example\.test' -f $h) -Because $rule }
            $f.Message | Should -Not -Match 'did not answer|no network' -Because $rule
        }
    }
    It '<Case>, <Rule>: says "<Want>" and never blames a missing right' -ForEach @(
        foreach ($rule in 'PQ-06', 'PQ-07') {
            @{ Case = 'noanswer'; Rule = $rule; Want = 'ca01.example.test did not answer' }
            @{ Case = 'noanswer'; Rule = $rule; Want = 'ca02.example.test did not answer' }
            @{ Case = 'nonetwork'; Rule = $rule; Want = 'this run made no network requests' }
            @{ Case = 'error'; Rule = $rule; Want = 'the read of ca01.example.test failed' }
            @{ Case = 'nokey'; Rule = $rule; Want = 'ca01.example.test holds no configuration of the CA CA01' }
            @{ Case = 'nohost'; Rule = $rule; Want = 'the CA object of CA01 in Active Directory names no host' }
        }
        @{ Case = 'noubr'; Rule = 'PQ-06'; Want = 'the update level of ca01.example.test was not readable' }
        @{ Case = 'noubr'; Rule = 'PQ-07'; Want = 'the key provider was not readable on ca01.example.test' }
    ) {
        $f = & $script:Of $Case $Rule
        $f.Status | Should -Be 'Skipped'
        $f.StatusCode | Should -Not -Be 'PERMISSION_DENIED'
        $f.Message.Contains($Want) | Should -BeTrue -Because $f.Message
        $f.Message | Should -Not -Match 'Administrators|needs'
        # Said once, not once per host.
        if ($Case -eq 'nonetwork') { [regex]::Matches($f.Message, 'no network requests').Count | Should -Be 1 }
    }
    It 'one host refused and one did not answer: both reasons, each with its own host' {
        foreach ($rule in 'PQ-06', 'PQ-07') {
            $f = & $script:Of 'mixed' $rule
            $f.StatusCode | Should -Be 'PERMISSION_DENIED'
            $f.Message | Should -Match 'local Administrators on ca01\.example\.test'
            $f.Message | Should -Not -Match 'Administrators on ca02'
            $f.Message | Should -Match 'ca02\.example\.test did not answer'
        }
    }
    It 'some key providers read: the reason for the others is the real one' {
        (& $script:Of 'partread' 'PQ-07').Message | Should -Match 'ca02\.example\.test did not answer'
        (& $script:Of 'partread' 'PQ-07').Message | Should -Not -Match 'Administrators'
        (& $script:Of 'partdeny' 'PQ-07').Message | Should -Match '\(it needs local Administrators on ca02\.example\.test\)'
    }
    It 'the first cause given for a platform that was not read does not name one reason only' {
        $c = @((& $script:Of 'noanswer' 'PQ-06').Diagnosis.Causes)[0]
        $c.Id | Should -Be 'not-read'
        $c.Cause | Should -Match 'did not answer'; $c.Cause | Should -Match 'without network'
    }
}

Describe 'C3C-03: the page, the report and results.json agree, and nothing else moves' {
    It '<_>: the stage line gives the same reason as the card' -ForEach 'denied', 'noanswer', 'nonetwork', 'mixed', 'noubr', 'error', 'nokey', 'nohost' {
        $r = $script:Cases[$_]
        $line = @($r.Model.Stages[1].Criteria | Where-Object { $_.Text -like 'At least one CA platform*' })[0].Evidence
        $card = (& $script:Of $_ 'PQ-06').Message
        $marks = [ordered]@{ 'local Administrators on ca01' = 'a'; 'ca01.example.test did not answer' = 'b'; 'ca02.example.test did not answer' = 'c'; 'no network requests' = 'd'; 'update level of ca01.example.test was not readable' = 'e'; 'the read of ca01.example.test failed' = 'f'; 'holds no configuration' = 'g'; 'names no host' = 'h' }
        $hit = 0
        foreach ($m in $marks.Keys) { $line.Contains($m) | Should -Be ($card.Contains($m)) -Because ('{0} | {1} | {2}' -f $m, $line, $card); if ($card.Contains($m)) { $hit++ } }
        $hit | Should -BeGreaterThan 0 -Because $card
    }
    It '<_>: the card on the page, in the report and in results.json holds the message of the finding, and the CA line the same reason' -ForEach 'denied', 'noanswer', 'nonetwork', 'mixed', 'noubr', 'error', 'nokey', 'nohost' {
        $r = $script:Cases[$_]
        $file = $r.Model | ConvertTo-Json -Depth 12 | ConvertFrom-Json
        $page = Get-MspkiGuiQuantumView -Data ([pscustomobject]@{ Inventory = [pscustomobject]@{ QuantumReadiness = $file }; RunInfo = $null })
        $html = InModuleScope MspkiHealthCheck -Parameters @{ I = [pscustomobject]@{ QuantumReadiness = $r.Model } } { param($I) New-MspkiHtmlQuantumReadiness -Inventory $I }
        foreach ($rule in 'PQ-06', 'PQ-07') {
            $msg = [string](& $script:Of $_ $rule).Message
            (@($file.Cards | Where-Object { $_.Id -eq $rule })[0].WhatWasFound) | Should -BeExactly $msg
            (Remove-MspkiGuiBreakHint -Text ([string]@($page.Cards.Plan | Where-Object { $_.Id -eq $rule })[0].WhatWasFound)) | Should -BeExactly (Remove-MspkiGuiBreakHint -Text (Format-MspkiGuiQuantumText -Text $msg))
            $html.Contains((InModuleScope MspkiHealthCheck -Parameters @{ T = $msg } { param($T) ConvertTo-MspkiHtmlText $T })) | Should -BeTrue -Because $rule
        }
        $row = [string]$r.Model.Platforms[0].Text
        if ($_ -in 'denied', 'mixed') { $row | Should -Match 'needs local Administrators on ca01' } else { $row | Should -Not -Match 'Administrators' }
        if ($_ -eq 'nonetwork') { $row | Should -Match 'no network requests' }
    }
    It 'the exit code and the score are the same whatever the reason' {
        $base = @(New-MspkiFinding -Category 'CRL' -Target 'CA01' -Status 'Warning' -StatusCode 'OBJECT_EXPIRING' -Sources @('HTTP') -Message 'x')
        $exit = @(); $score = @(); $count = @()
        foreach ($k in 'denied', 'noanswer', 'nonetwork', 'mixed') {
            $all = @($base) + @($script:Cases[$k].Findings)
            $exit += [int](InModuleScope MspkiHealthCheck -Parameters @{ F = $all } { param($F) Get-MspkiExitCode -Findings $F })
            $score += [string](Get-MspkiGuiHealthScore -Findings $all -Completed $true -HasCa $true).Overall
            $count += @($script:Cases[$k].Findings).Count
        }
        $want = [int](InModuleScope MspkiHealthCheck -Parameters @{ F = $base } { param($F) Get-MspkiExitCode -Findings $F })
        $exit | Should -Be @($want, $want, $want, $want)
        @($score | Sort-Object -Unique).Count | Should -Be 1
        @($count | Sort-Object -Unique).Count | Should -Be 1
    }
}
