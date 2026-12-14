# FIX-4 of 2026-12-14, owner decisions D100 and D101 (F3B-3, F3B-4): a Quantum Readiness stage counts only when every stage before it is met;
# what is already there further on stays, as a sentence of its own; when an earlier stage could not be checked, the stage stays at the
# highest proven one and says so. And one short plain line under each stage name says what the name means. Real certificates
# (tests\fixtures\pqc) through the product's own sightings, analysis, page model, report and export.
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    foreach ($guiFile in 'GuiModel.ps1', 'GuiView.ps1', 'GuiQuantum.ps1') { . (Join-Path $script:RepoRoot ('src\Gui\' + $guiFile)) }
    . (Join-Path $PSScriptRoot 'Gui8.QuantumEstate.ps1')
    # A classical estate with one CA whose host was read (too old to issue ML-DSA), and a real ML-DSA certificate on a watched address.
    $script:ClassicalWatched = {
        param([int]$Addresses = 1, [string[]]$Files = @('mldsa44-leaf.cer'))
        $root = & $script:Load 'rsa3072-root.cer'; $leaf = @($Files | ForEach-Object { & $script:Load $_ })
        $ca = [pscustomobject]@{ Name = 'CA01'; CommonName = 'CA01'; DnsHostName = 'ca01.corp.example.test'; Config = 'x'; Templates = @(); CertificateThumbprints = @($root.Thumbprint)
            Properties = [pscustomobject]@{ SigningCertificates = @([pscustomobject]@{ AiaUrls = @('http://pki.example.test/a.crt'); CdpUrls = @('http://pki.example.test/a.crl'); BaseCrl = $null; DeltaCrl = $null }) } }
        $inv = [pscustomobject]@{ AdRead = $true; TemplatesRead = $true; EnterpriseCAs = @($ca); CACertificates = @(& $script:Entry $root 'CA01' 'EnterpriseRoot'); Templates = @()
            CaSettings = @([pscustomobject]@{ CA = 'CA01'; Host = 'ca01.corp.example.test'; Outcome = 'Read'; Platform = (& $script:Platform '20348' 3000 'Windows Server 2022 Datacenter' '21H2') })
            Leads = @(); NdesHosts = @(); Kra = @(); AdContext = [pscustomobject]@{ DomainController = '' } }
        InModuleScope MspkiHealthCheck -Parameters @{ C = $leaf; N = $Addresses } { param($C, $N)
            Reset-MspkiCryptoSighting
            for ($i = 1; $i -le $N; $i++) { Add-MspkiCryptoSighting -Touchpoint 'WatchList' -Address ('https://shop{0}.example.test/' -f $i) -Certificate $C[($i - 1) % $C.Count] } }
        [pscustomobject]@{ Discovery = [pscustomobject]@{ Inventory = $inv }; Findings = @() }
    }
    $script:Page = { param($Model) Get-MspkiGuiQuantumView -Data ([pscustomobject]@{ Inventory = [pscustomobject]@{ QuantumReadiness = ($Model | ConvertTo-Json -Depth 12 | ConvertFrom-Json) }; RunInfo = $null }) }
    $script:Html = { param($Model) InModuleScope MspkiHealthCheck -Parameters @{ I = [pscustomobject]@{ QuantumReadiness = $Model } } { param($I) New-MspkiHtmlQuantumReadiness -Inventory $I } }
}

Describe 'D100 (F3B-3): a stage counts only when every stage before it is met' {
    It 'one post-quantum certificate on a watched address does not jump a classical PKI to stage 4' {
        $m = (& $script:Analyze (& $script:ClassicalWatched)).Model
        @($m.Stages | Where-Object Number -eq 4)[0].CriteriaMet | Should -BeTrue -Because 'the fact itself is seen'
        $m.Stage.Number | Should -Be 1
        @($m.Stages | Where-Object Reached | ForEach-Object { $_.Number }) | Should -Be @(1)
    }
    It 'the fact stays as a sentence of its own, on the page, in the report, the executive line and the export' {
        $m = (& $script:Analyze (& $script:ClassicalWatched)).Model
        $fact = '1 post-quantum certificate is already in use.'
        @($m.Stage.Already) | Should -Contain $fact
        $m.Stage.Held | Should -BeExactly 'Stage 2, Prepare, is not met yet, so the stage stays at 1: a stage counts only when every stage before it is met.'
        $m.ExecutiveLine | Should -Match ([regex]::Escape($fact))
        $p = & $script:Page $m
        @($p.Stage.Notes) | Should -Be @($m.Stage.Held, $fact)
        ($p.Stage.Steps | Where-Object Number -eq 4).StateText | Should -Not -Be 'Reached'
        $h = & $script:Html $m
        $h | Should -Match ([regex]::Escape($fact)); $h | Should -Match ([regex]::Escape($m.Stage.Held))
        $j = InModuleScope MspkiHealthCheck -Parameters @{ M = $m } { param($M) ConvertTo-MspkiQuantumInventoryJson -Model $M } | ConvertFrom-Json
        @($j.Stage.Already) | Should -Contain $fact
    }
    It 'two certificates are said in the plural; one certificate on two addresses is still one' {
        $m = (& $script:Analyze (& $script:ClassicalWatched -Addresses 2 -Files 'mldsa44-leaf.cer', 'mldsa65-ecdsa-p256-sha512-rfc10073.cer')).Model
        @($m.Stage.Already) | Should -Contain '2 post-quantum certificates are already in use.'
        $m = (& $script:Analyze (& $script:ClassicalWatched -Addresses 2)).Model
        @($m.Stage.Already) | Should -Contain '1 post-quantum certificate is already in use.'
    }
    It 'a normal user is not held back where the run has its own proof: the post-quantum CA''s certificate shows that it can issue' {
        $m = (& $script:Analyze (& $script:Estate -StandardUser)).Model
        $m.Stage.Number | Should -Be 3; $m.Stage.Held | Should -BeNullOrEmpty
    }
    It 'a pilot whose CA did not give its publication addresses stays at the highest proven stage, says so, and names the pilot' {
        $e = & $script:Estate -StandardUser
        foreach ($c in $e.Discovery.Inventory.EnterpriseCAs) { $c.Properties = $null }
        $m = (& $script:Analyze $e).Model
        $m.Stage.Number | Should -Be 1; $m.Stage.Partial | Should -BeTrue
        $m.Stage.Held | Should -BeExactly 'Stage 2, Prepare, could not be checked in full, so the stage stays at 1, the highest one this run could prove.'
        (@($m.Stage.Already) -join ' ') | Should -Match '^A post-quantum pilot hierarchy is already in place: .+\.$'
        # "Bring one CA platform to a level..." would be wrong advice for a PKI that may have it.
        $m.Stage.NextStep | Should -BeExactly 'Next: have stage 2, Prepare, checked in full. What this run could not read, and what unlocks it, is listed with this stage.'
    }
    It 'the administrator, for whom every stage up to the pilot is met, is at stage 3 with nothing held back' {
        $m = (& $script:Analyze (& $script:Estate)).Model
        $m.Stage.Number | Should -Be 3; $m.Stage.Held | Should -BeNullOrEmpty; @($m.Stage.Already).Count | Should -Be 0
        @((& $script:Page $m).Stage.Notes).Count | Should -Be 0
    }
    It 'for every mix of met, not met and could not check, the stage is the last one of the unbroken run from stage 1' {
        foreach ($a in $true, $false, $null) { foreach ($b in $true, $false, $null) { foreach ($c in $true, $false, $null) { foreach ($d in $true, $false, $null) {
            $want = 0; foreach ($v in $a, $b, $c, $d) { if ($v -eq $true) { $want++ } else { break } }
            $got = InModuleScope MspkiHealthCheck -Parameters @{ M = @($a, $b, $c, $d) } { param($M)
                $mk = { param($v) , @([pscustomobject]@{ Text = 'x'; Met = $v; Evidence = 'y' }) }
                Get-MspkiQuantumStageNumber -Criteria ([pscustomobject]@{ Stage1 = (& $mk $M[0]); Stage2 = (& $mk $M[1]); Stage3 = (& $mk $M[2]); Stage4 = (& $mk $M[3]) }) }
            $got | Should -Be $want -Because ('{0}, {1}, {2}, {3}' -f $a, $b, $c, $d)
        } } } }
    }
}

Describe 'D101 (F3B-4): one short plain line under each stage name' {
    BeforeAll { $script:M3 = (& $script:Analyze (& $script:Estate)).Model }
    It 'the engine gives every stage its line: one sentence, short, without codes' {
        foreach ($s in $script:M3.Stages) {
            [string]$s.Meaning | Should -Not -BeNullOrEmpty -Because $s.Name
            ([string]$s.Meaning).Length | Should -BeLessOrEqual 90 -Because $s.Name
            [string]$s.Meaning | Should -Match '^[A-Z][^.]+\.$' -Because $s.Name
            [string]$s.Meaning | Should -Not -Match '(?i)\bPQC\b|\bPQ-|ML-DSA|CDP|AIA' -Because $s.Name
        }
        ($script:M3.Stages | Where-Object Number -eq 1).Meaning | Should -BeExactly 'Every CA key and signature has a name we recognise.'
    }
    It 'the page has it for every step, and a screen reader hears it' {
        foreach ($s in (& $script:Page $script:M3).Stage.Steps) {
            $want = [string]@($script:M3.Stages | Where-Object Number -eq $s.Number)[0].Meaning
            $s.Meaning | Should -BeExactly $want; $s.AutomationName | Should -Match ([regex]::Escape($want))
        }
    }
    It 'the report says it at each stage' {
        $h = & $script:Html $script:M3
        foreach ($s in $script:M3.Stages) { $h | Should -Match ([regex]::Escape([System.Net.WebUtility]::HtmlEncode([string]$s.Meaning))) -Because $s.Name }
    }
    It 'results of an older version have no such line: the page shows the stages without it' {
        $old = $script:M3 | ConvertTo-Json -Depth 12 | ConvertFrom-Json
        foreach ($s in $old.Stages) { $s.PSObject.Properties.Remove('Meaning') }
        foreach ($n in 'Held', 'Already') { $old.Stage.PSObject.Properties.Remove($n) }
        $p = & $script:Page $old
        $p.State | Should -Be 'Ready'; @($p.Stage.Steps).Count | Should -Be 4
        @($p.Stage.Steps | Where-Object { $_.HasMeaning }).Count | Should -Be 0; @($p.Stage.Notes).Count | Should -Be 0
    }
}