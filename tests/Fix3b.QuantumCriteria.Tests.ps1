# FIX-3B, finding C3B-11 (with owner decisions D49, D50 and D69): no criterion of the Quantum Readiness stages says "Not met" without evidence.
# What could not be read says "Could not check" and why: the exact right and host when rights are missing, that this Windows cannot verify
# the algorithm, that nothing answered or that the run made no network requests. The page, the report and results.json say the same, and
# neither the stage a PKI reaches nor the score nor the exit code depends on the wording. Fixtures: tests\fixtures\pqc (generic names).

BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    foreach ($guiFile in 'GuiModel.ps1', 'GuiView.ps1', 'GuiQuantum.ps1') { . (Join-Path $script:RepoRoot ('src\Gui\' + $guiFile)) }
    . (Join-Path $PSScriptRoot 'Gui8.QuantumEstate.ps1')
    $script:Url = { param([string]$Scheme = 'http') [pscustomobject]@{ SigningCertificates = @([pscustomobject]@{ AiaUrls = @($Scheme + '://pki.example.test/a.crt'); CdpUrls = @($Scheme + '://pki.example.test/a.crl'); BaseCrl = $null; DeltaCrl = $null }) } }
    # A classical estate: one RSA root and the Enterprise CAs given, each @{ Name; Outcome (Read, Denied, NoAnswer); Build; Scheme (http, ldap, '' = the CA's addresses were not read) }.
    $script:Classical = {
        param([hashtable[]]$CAs, [bool]$AdRead = $true, [bool]$TemplatesRead = $true, [object[]]$Templates = @(), [object[]]$Findings = @())
        $root = & $script:Load 'rsa3072-root.cer'
        $ent = @(foreach ($c in $CAs) { [pscustomobject]@{ Name = $c.Name; CommonName = $c.Name; DnsHostName = ($c.Name.ToLowerInvariant() + '.example.test'); Config = 'x'; Templates = @(); CertificateThumbprints = @($root.Thumbprint); Properties = $(if ($c.Scheme) { & $script:Url $c.Scheme } else { $null }) } })
        $set = @(foreach ($c in $CAs) { [pscustomobject]@{ CA = $c.Name; Host = ($c.Name.ToLowerInvariant() + '.example.test'); Outcome = $c.Outcome; Platform = $(if ($c.Outcome -eq 'Read') { & $script:Platform ([string]$c.Build) 40000 } else { $null }) } })
        InModuleScope MspkiHealthCheck { Reset-MspkiCryptoSighting }
        $inv = [pscustomobject]@{ AdRead = $AdRead; TemplatesRead = $TemplatesRead; EnterpriseCAs = $ent; CACertificates = $(if ($AdRead) { @(& $script:Entry $root 'ca01' 'EnterpriseRoot') } else { @() }); Templates = $Templates; CaSettings = $set
            Leads = @(); NdesHosts = @(); Kra = @(); AdContext = [pscustomobject]@{ DomainController = '' } }
        return [pscustomobject]@{ Discovery = [pscustomobject]@{ Inventory = $inv }; Findings = $Findings }
    }
    $script:SkipNet = { param($e) InModuleScope MspkiHealthCheck -Parameters @{ D = $e.Discovery; F = $e.Findings } { param($D, $F) Invoke-MspkiQuantumReadinessAnalysis -Discovery $D -Findings $F -SkipNetwork -Now ([DateTime]::new(2026, 12, 8, 0, 0, 0, [DateTimeKind]::Utc)) } }
    # One criterion by the stage number and the start of its text.
    $script:C = { param($Result, [int]$Stage, [string]$Like) $hit = @(@($Result.Model.Stages | Where-Object { $_.Number -eq $Stage })[0].Criteria | Where-Object { $_.Text -like $Like }); $hit.Count | Should -Be 1 -Because $Like; $hit[0] }
    $script:NewChain = { param([string]$Code, [string]$Status, [string]$Message, [string[]]$Evidence = @()) New-MspkiFinding -Category 'Hierarchy' -Target 'Example-PQC-Sub-CA' -Status $Status -StatusCode $Code -Sources @('AD:EnrollmentServices') -Message $Message -Evidence $Evidence }
    $script:CannotVerify = { $e = & $script:Estate; $e.Findings = @(& $script:NewChain 'UNSUPPORTED' 'Information' 'Not checked: this Windows can''t verify the signature algorithm in the chain of Example-PQC-Sub-CA.' @('Signature of CN=Example-PQC-Sub-CA could not be checked: Not checked: this Windows can''t verify ML-DSA-87. More words.')); $e }
    $script:PqTemplate = [pscustomobject]@{ Name = 'Sign'; DisplayName = 'Sign'; SchemaVersion = 3; Providers = @('Microsoft Software Key Storage Provider'); KeySpec = 2; KeyFlag = 0x02020000; CryptoSettings = $null }
}

Describe 'C3B-11: stage 2, when the CA hosts could not be read' {
    BeforeAll {
        # An ordinary first run of a normal user: three CAs on HTTP, every host refuses the read.
        $script:R1 = & $script:Analyze (& $script:Classical -CAs @(@{ Name = 'CA01'; Outcome = 'Denied'; Scheme = 'http' }, @{ Name = 'CA02'; Outcome = 'Denied'; Scheme = 'http' }, @{ Name = 'CA03'; Outcome = 'Denied'; Scheme = 'ldap' }) -Templates @($script:PqTemplate))
    }
    It 'the platform criterion is "could not check" and names the right and every host' {
        $c = & $script:C $script:R1 2 'At least one CA platform*'
        $c.Met | Should -BeNullOrEmpty; $c.Met | Should -Not -Be $false
        foreach ($h in 'ca01', 'ca02', 'ca03') { $c.Evidence | Should -Match ('local Administrators on {0}\.example\.test' -f $h) }
    }
    It 'the publication criterion is "could not check": the CAs on HTTP are named, the unread part is whether they are capable' {
        $c = & $script:C $script:R1 2 'CA certificates and CRLs of a capable CA*'
        ($null -eq $c.Met) | Should -BeTrue
        $c.Evidence | Should -Match 'CA01, CA02'
        $c.Evidence | Should -Match 'local Administrators on ca01\.example\.test'
        $c.Evidence | Should -Match 'local Administrators on ca02\.example\.test'
        # CA03 publishes over LDAP only: whatever its platform, it cannot meet this line, so its host is not asked for here.
        $c.Evidence | Should -Not -Match 'ca03'
    }
    It 'one host read and too old, another refused: "could not check", naming only the refused host' {
        $r = & $script:Analyze (& $script:Classical -CAs @(@{ Name = 'CA01'; Outcome = 'Read'; Build = 20348; Scheme = 'http' }, @{ Name = 'CA02'; Outcome = 'Denied'; Scheme = 'http' }))
        foreach ($like in 'At least one CA platform*', 'CA certificates and CRLs of a capable CA*') {
            $c = & $script:C $r 2 $like
            ($null -eq $c.Met) | Should -BeTrue -Because $like
            $c.Evidence | Should -Match 'local Administrators on ca02\.example\.test'
            $c.Evidence | Should -Not -Match 'Administrators on ca01'
        }
    }
    It 'a host that did not answer is said as that, never as a missing right' {
        $r = & $script:Analyze (& $script:Classical -CAs @(@{ Name = 'CA01'; Outcome = 'NoAnswer'; Scheme = 'http' }))
        $c = & $script:C $r 2 'At least one CA platform*'
        ($null -eq $c.Met) | Should -BeTrue
        $c.Evidence | Should -Match 'ca01\.example\.test did not answer'
        $c.Evidence | Should -Not -Match 'Administrators'
    }
    It 'every host read and too old: "not met", with the evidence' {
        $r = & $script:Analyze (& $script:Classical -CAs @(@{ Name = 'CA01'; Outcome = 'Read'; Build = 20348; Scheme = 'http' }, @{ Name = 'CA02'; Outcome = 'Read'; Build = 20348; Scheme = 'http' }))
        foreach ($like in 'At least one CA platform*', 'CA certificates and CRLs of a capable CA*') { $c = & $script:C $r 2 $like; $c.Met | Should -Be $false -Because $like; ($c.Met -is [bool]) | Should -BeTrue; $c.Evidence | Should -Not -BeNullOrEmpty -Because $like }
        (& $script:C $r 2 'At least one CA platform*').Evidence | Should -Match '2 CA host\(s\) read'
    }
    It 'a capable CA whose publication addresses were refused: "could not check", naming the right on that CA' {
        $denied = New-MspkiFinding -Category 'CA' -Target 'CA01' -Status 'Skipped' -StatusCode 'PERMISSION_DENIED' -Sources @('CA:GetCAProperty') -Message 'x' -RelatedCA 'CA01'
        $r = & $script:Analyze (& $script:Classical -CAs @(@{ Name = 'CA01'; Outcome = 'Read'; Build = 26100; Scheme = '' }) -Findings @($denied))
        $c = & $script:C $r 2 'CA certificates and CRLs of a capable CA*'
        ($null -eq $c.Met) | Should -BeTrue
        $c.Evidence | Should -Match 'the Read permission on the CA CA01'
    }
    It 'a capable CA that publishes over LDAP only: "not met", by name' {
        $r = & $script:Analyze (& $script:Classical -CAs @(@{ Name = 'CA01'; Outcome = 'Read'; Build = 26100; Scheme = 'ldap' }))
        $c = & $script:C $r 2 'CA certificates and CRLs of a capable CA*'
        $c.Met | Should -Be $false; $c.Evidence | Should -Match 'CA01'
    }
}

Describe 'C3B-11: what Active Directory did not give' {
    It 'templates not read: "could not check", with the right' {
        $r = & $script:Analyze (& $script:Classical -CAs @(@{ Name = 'CA01'; Outcome = 'Read'; Build = 20348; Scheme = 'http' }) -TemplatesRead $false)
        $c = & $script:C $r 2 'At least one template*'
        ($null -eq $c.Met) | Should -BeTrue
        $c.Evidence | Should -Match 'not read'; $c.Evidence | Should -Match 'Read permission on CN=Certificate Templates'
    }
    It 'the PKI containers not read: stage 1 and stage 3 say "could not check", and no CA found is not "no CA is capable"' {
        $r = & $script:Analyze (& $script:Classical -CAs @() -AdRead $false -TemplatesRead $false)
        $r.Model.Stage.Number | Should -Be 0
        foreach ($x in @(1, 'Every CA certificate found*'), @(2, 'At least one CA platform*'), @(2, 'CA certificates and CRLs*'), @(3, 'A post-quantum hierarchy*'), @(3, 'Its CRLs*'), @(3, 'At least one post-quantum template*')) {
            $c = & $script:C $r $x[0] $x[1]
            ($null -eq $c.Met) | Should -BeTrue -Because $x[1]
            $c.Evidence | Should -Match 'Public Key Services' -Because $x[1]
        }
    }
}

Describe 'C3B-11: a working pilot on a Windows that cannot verify ML-DSA (D49)' {
    BeforeAll { $script:R2 = & $script:Analyze (& $script:CannotVerify) }
    It 'the chain line is "could not check" and says it in the words of the check itself, with the algorithm' {
        $c = & $script:C $script:R2 3 'A post-quantum hierarchy*'
        ($null -eq $c.Met) | Should -BeTrue
        $c.Evidence | Should -Match "this Windows can't verify ML-DSA-87"
        $c.Evidence | Should -Not -Match 'not confirmed'
    }
    It 'the two lines whose evidence the run has are met, and show it' {
        $crl = & $script:C $script:R2 3 'Its CRLs*'; $crl.Met | Should -BeTrue; $crl.Evidence | Should -Match '1 post-quantum CRL\(s\) fetched over HTTP'
        $tpl = & $script:C $script:R2 3 'At least one post-quantum template*'; $tpl.Met | Should -BeTrue; $tpl.Evidence | Should -Match 'PQC-WebServer'
    }
    It 'the stage stays 2, is marked partial, and the page names this Windows as the reason' {
        $s = $script:R2.Model.Stage
        $s.Number | Should -Be 2; $s.Partial | Should -BeTrue
        ($s.PartialReasons -join ' ') | Should -Match "this Windows can't verify ML-DSA-87"
        $s.Text | Should -Match "this Windows can't verify ML-DSA-87"
    }
    It 'a chain that fails is "not met", with the finding''s own words' {
        $e = & $script:Estate; $e.Findings = @(& $script:NewChain 'SIGNATURE_INVALID' 'Fail' 'Chain of Example-PQC-Sub-CA has a signature that does not verify.')
        $r = & $script:Analyze $e
        $c = & $script:C $r 3 'A post-quantum hierarchy*'
        $c.Met | Should -Be $false; $c.Evidence | Should -Match 'has a signature that does not verify'
        $r.Model.Stage.Partial | Should -BeFalse
    }
}

Describe 'C3B-11: a run without network requests' {
    It 'CRLs not fetched and certificates in use are "could not check", because the run made no requests' {
        $e = & $script:Estate; InModuleScope MspkiHealthCheck { Reset-MspkiCryptoSighting }
        $r = & $script:SkipNet $e
        foreach ($x in @(3, 'Its CRLs*'), @(4, 'Post-quantum or composite certificates in use*')) { $c = & $script:C $r $x[0] $x[1]; ($null -eq $c.Met) | Should -BeTrue -Because $x[1]; $c.Evidence | Should -Match 'no network requests' }
    }
    It 'with the network, CRLs that nobody could fetch are "not met", and the line says none was fetched' {
        $e = & $script:Estate; InModuleScope MspkiHealthCheck { Reset-MspkiCryptoSighting }
        $c = & $script:C (& $script:Analyze $e) 3 'Its CRLs*'
        $c.Met | Should -Be $false; $c.Evidence | Should -Match 'none of its CRLs was fetched over HTTP'
    }
}

# REL-2D (CHECK-3C C3C-05): three uncommon ways to a "not met" without evidence.
Describe 'C3C-05: refused in part is "could not check" too' {
    It 'the Enrollment Services container refused: "no Enterprise CA was found" is not said, and the right is named' {
        $refused = New-MspkiFinding -Category 'CA' -Target 'Enrollment Services' -Status 'Skipped' -StatusCode 'PERMISSION_DENIED' -Sources @('AD:EnrollmentServices') -Message 'x'
        $r = & $script:Analyze (& $script:Classical -CAs @() -Findings @($refused))
        foreach ($like in 'At least one CA platform*', 'CA certificates and CRLs of a capable CA*') {
            $c = & $script:C $r 2 $like
            ($null -eq $c.Met) | Should -BeTrue -Because $like
            $c.Evidence | Should -Match 'Read permission on CN=Enrollment Services'
        }
        $r.Model.Stage.Number | Should -Be 1
        # No answer is not a missing right.
        $late = New-MspkiFinding -Category 'CA' -Target 'Enrollment Services' -Status 'Error' -StatusCode 'TIMEOUT' -Sources @('AD:EnrollmentServices') -Message 'x'
        $c = & $script:C (& $script:Analyze (& $script:Classical -CAs @() -Findings @($late))) 2 'At least one CA platform*'
        ($null -eq $c.Met) | Should -BeTrue; $c.Evidence | Should -Not -Match 'permission'
    }
    It 'the container read and empty (or absent) is still "not met"' {
        $none = New-MspkiFinding -Category 'CA' -Target 'Enrollment Services' -Status 'Information' -StatusCode 'NOT_DISCOVERED' -Sources @('AD:EnrollmentServices') -Message 'x'
        $c = & $script:C (& $script:Analyze (& $script:Classical -CAs @() -Findings @($none))) 2 'At least one CA platform*'
        $c.Met | Should -Be $false; $c.Evidence | Should -Match 'no Enterprise CA was found'
    }
    It 'a pilot whose Enrollment Services container was refused: no issuing CA found and no template published are "could not check"' {
        $e = & $script:Estate; $e.Discovery.Inventory.EnterpriseCAs = @()
        $e.Findings = @(New-MspkiFinding -Category 'CA' -Target 'Enrollment Services' -Status 'Skipped' -StatusCode 'PERMISSION_DENIED' -Sources @('AD:EnrollmentServices') -Message 'x')
        $r = & $script:Analyze $e
        foreach ($like in 'A post-quantum hierarchy*', 'At least one post-quantum template*') { $c = & $script:C $r 3 $like; $c.Met | Should -Not -Be $true; ($null -eq $c.Met) | Should -BeTrue -Because ($like + ': ' + $c.Evidence) }
    }
    It 'a capable CA that answered, but refused its publication addresses: "could not check"; one list read without HTTP is enough for "not met"' {
        $mk = { param([string[]]$Failed, $Aia, $Cdp)
            $e = & $script:Classical -CAs @(@{ Name = 'CA01'; Outcome = 'Read'; Build = 26100; Scheme = 'http' })
            $e.Discovery.Inventory.EnterpriseCAs[0].Properties = [pscustomobject]@{ SigningCertificates = @([pscustomobject]@{ Index = 0; AiaUrls = @($Aia); CdpUrls = @($Cdp); BaseCrl = $null; DeltaCrl = $null })
                PropertyErrors = @($Failed | ForEach-Object { [pscustomobject]@{ Property = $_; HResult = '0x80070005'; Class = 'PermissionDenied'; Message = 'x' } }) }
            & $script:C (& $script:Analyze $e) 2 'CA certificates and CRLs of a capable CA*' }
        $c = & $mk @('CertAiaUrls[0]', 'CertCdpUrls[0]') @() @()
        ($null -eq $c.Met) | Should -BeTrue; $c.Evidence | Should -Match 'CA01'; $c.Evidence | Should -Match 'did not give'; $c.Evidence | Should -Not -Match 'did not answer'
        $c = & $mk @('CertCdpUrls[0]') @('http://pki.example.test/a.crt') @()
        ($null -eq $c.Met) | Should -BeTrue
        $c = & $mk @('CertCdpUrls[0]') @('ldap:///CN=x') @()
        $c.Met | Should -Be $false
        $c = & $mk @() @() @()
        $c.Met | Should -Be $false -Because 'the CA answered and has no such addresses'
    }
    It 'one of several watched addresses gave no certificate: "could not check", and the line names it' {
        $stage4 = { param([string[]]$Answered, [string]$Watch)
            $rows = @($Answered | ForEach-Object { [pscustomobject]@{ Touchpoint = 'WatchList'; Class = 'QuantumVulnerable'; SignatureClass = 'QuantumVulnerable'; SourceAddress = $_; Hierarchy = '' } })
            $inv = (& $script:Classical -CAs @()).Discovery.Inventory
            @((InModuleScope MspkiHealthCheck -Parameters @{ I = $inv; R = $rows; W = $Watch } { param($I, $R, $W) 
                    # On this branch (D81) "not met" also needs the issued certificates read: here every CA's were, and none is post-quantum.
                    Get-MspkiQuantumStageCriteria -Inventory $I -Rows $R -WatchAddress $W -Issued ([pscustomobject]@{ CAs = 1; Read = 1; Others = 0; Self = 0 }) }).Stage4)[0] }
        $c = & $stage4 @('www.example.test') 'www.example.test, shop.example.test:8443'
        ($null -eq $c.Met) | Should -BeTrue; $c.Evidence | Should -Match 'shop\.example\.test:8443'; $c.Evidence | Should -Not -Match 'www\.example\.test'
        (& $stage4 @('www.example.test', 'shop.example.test:8443') 'www.example.test, shop.example.test:8443').Met | Should -Be $false
        # An address that has no certificate to show (plain HTTP) is not waited for.
        (& $stage4 @('www.example.test') 'www.example.test, http://ndes01.corp.example.test/certsrv/mscep/mscep.dll').Met | Should -Be $false
    }
}

Describe 'C3B-11: the rule for every criterion, every stage and every place that shows them' {
    BeforeAll {
        $one = @{ Name = 'CA01'; Outcome = 'Read'; Build = 20348; Scheme = 'http' }
        $script:All = [ordered]@{
            'administrator'          = & $script:Analyze (& $script:Estate)
            'normal user'            = & $script:Analyze (& $script:Estate -StandardUser)
            'classical, refused'     = & $script:Analyze (& $script:Classical -CAs @(@{ Name = 'CA01'; Outcome = 'Denied'; Scheme = 'http' }))
            'classical, read'        = & $script:Analyze (& $script:Classical -CAs @($one))
            'classical, not read'    = & $script:Analyze (& $script:Classical -CAs @(@{ Name = 'CA01'; Outcome = 'NoAnswer'; Scheme = '' }) -TemplatesRead $false)
            'no CA'                  = & $script:Analyze (& $script:Classical -CAs @())
            'AD not read'            = & $script:Analyze (& $script:Classical -CAs @() -AdRead $false -TemplatesRead $false)
            'cannot verify'          = & $script:Analyze (& $script:CannotVerify)
            'no network'             = & $script:SkipNet (& $script:Estate)
        }
    }
    It 'gives evidence for every line, met or not, and never counts an unread line as met' {
        foreach ($k in $script:All.Keys) {
            foreach ($s in $script:All[$k].Model.Stages) {
                foreach ($c in $s.Criteria) { [string]$c.Evidence | Should -Not -BeNullOrEmpty -Because ('{0}, stage {1}: {2}' -f $k, $s.Number, $c.Text) }
                $s.CriteriaMet | Should -Be (@($s.Criteria | Where-Object { $_.Met -ne $true }).Count -eq 0) -Because ('{0}, stage {1}' -f $k, $s.Number)
            }
        }
    }
    It 'reaches the same stage as before: administrator and normal user 3, classical 1, AD not read 0' {
        @($script:All.Keys | ForEach-Object { [int]$script:All[$_].Model.Stage.Number }) | Should -Be @(3, 3, 1, 1, 1, 1, 0, 2, 3)
    }
    It 'says the same on the page, in the report and in results.json' {
        $word = { param($m) if ($null -eq $m) { 'could not check' } elseif ($m) { 'met' } else { 'not met' } }
        foreach ($k in $script:All.Keys) {
            $model = $script:All[$k].Model
            $file = $model | ConvertTo-Json -Depth 12 | ConvertFrom-Json
            $page = Get-MspkiGuiQuantumView -Data ([pscustomobject]@{ Inventory = [pscustomobject]@{ QuantumReadiness = $file }; RunInfo = $null })
            $html = InModuleScope MspkiHealthCheck -Parameters @{ I = [pscustomobject]@{ QuantumReadiness = $model } } { param($I) New-MspkiHtmlQuantumReadiness -Inventory $I }
            for ($i = 0; $i -lt 4; $i++) {
                $n = @($model.Stages[$i].Criteria).Count
                for ($j = 0; $j -lt $n; $j++) {
                    $c = $model.Stages[$i].Criteria[$j]; $w = & $word $c.Met; $why = '{0}: {1}' -f $k, $c.Text
                    (& $word $file.Stages[$i].Criteria[$j].Met) | Should -BeExactly $w -Because $why
                    $page.Stage.Steps[$i].Criteria[$j].MetText.ToLowerInvariant() | Should -BeExactly $w -Because $why
                    $html.Contains(('<li>{0}: <span class="{1}">{2}</span> <span class="muted">({3})</span></li>' -f [System.Net.WebUtility]::HtmlEncode($c.Text), $(switch ($w) { 'met' { 's-pass' } 'not met' { 's-warn' } default { 'muted' } }), $w, (InModuleScope MspkiHealthCheck -Parameters @{ T = [string]$c.Evidence } { param($T) ConvertTo-MspkiHtmlText $T }))) | Should -BeTrue -Because ($why + ' in the report')
                }
            }
        }
    }
    It 'the stage text, the partial reasons and the executive line agree, also in QuantumInventory.json' {
        foreach ($k in $script:All.Keys) {
            $m = $script:All[$k].Model
            $m.ExecutiveLine.Contains([string]$m.Stage.Text) | Should -BeTrue -Because $k
            foreach ($r in @($m.Stage.PartialReasons)) { $m.Stage.Text.Contains([string]$r) | Should -BeTrue -Because $k }
            $j = InModuleScope MspkiHealthCheck -Parameters @{ M = $m } { param($M) ConvertTo-MspkiQuantumInventoryJson -Model $M } | ConvertFrom-Json
            [string]$j.Stage.Text | Should -BeExactly ([string]$m.Stage.Text) -Because $k
        }
    }
    It 'no finding of the section changes the exit code' {
        $base = @(New-MspkiFinding -Category 'Run' -Target 'x' -Status 'Pass' -StatusCode 'OK' -Sources @('Run') -Message 'ok')
        foreach ($k in $script:All.Keys) {
            InModuleScope MspkiHealthCheck -Parameters @{ B = $base; Q = @($script:All[$k].Findings) } { param($B, $Q) Get-MspkiExitCode -Findings (@($B) + @($Q)) | Should -Be (Get-MspkiExitCode -Findings $B) }
        }
    }
}
