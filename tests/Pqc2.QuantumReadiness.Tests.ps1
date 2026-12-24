# PQC-2 (docs/PQC-2.md): PQ1-2, issued certificates counted per algorithm family and level, and Stage 4 "Transition" from them; owner
# decision D81, the weak-today cryptography health check (SHA-1 or MD5 signatures, RSA under 2048 bits, curves under 256 bits in a CA
# certificate or a published template), and Quantum Readiness linking to it without changing the score (D53). Red then green: every
# test here failed before the change. The CA view is a fake (no CA is contacted); names are the generic test names.
BeforeAll {
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
    Import-Module $script:ModulePath -Force
    $script:Pqc = Join-Path $script:FixturePath 'pqc'
    $script:Load = { param([string]$Name) New-Object System.Security.Cryptography.X509Certificates.X509Certificate2(, [IO.File]::ReadAllBytes((Join-Path $script:Pqc $Name))) }
    $script:Now = [DateTime]::new(2026, 12, 8, 0, 0, 0, [DateTimeKind]::Utc)
    # One issued row as ConvertTo-MspkiIssuedRow returns it.
    $script:Row = {
        param([string]$Oid, [string]$Bits, [string]$Requester = 'CORP\web01$', [string]$Status = 'Issued', [int]$DaysLeft = 300, [string]$Template = 'PQC-WebServer')
        [pscustomobject][ordered]@{ CA = 'Example-PQC-Sub-CA'; RequestId = '7'; Template = $Template; TemplateOid = ''; Requester = $Requester; CommonName = 'web01'
            NotBefore = '2026-01-01T00:00:00Z'; NotAfter = $script:Now.AddDays($DaysLeft).ToString('yyyy-MM-ddTHH:mm:ssZ'); SerialNumber = '1a'; Status = $Status
            KeyAlgorithmOid = $Oid; KeyLength = $Bits }
    }
    $script:MlDsa65 = '2.16.840.1.101.3.4.3.18'; $script:Rsa = '1.2.840.113549.1.1.1'; $script:Ec = '1.2.840.10045.2.1'
    # A fake of the in-box CA view (the same shape as tests\Night1.IssuedCertificates.Tests.ps1 uses).
    $script:newFakeView = {
        param([object[]]$Table)
        $v = [pscustomobject]@{ Table = @($Table); Cols = (New-Object System.Collections.ArrayList); Names = @{}; Config = '' }
        $v | Add-Member -MemberType ScriptMethod -Name OpenConnection -Value { param($c) $this.Config = $c }
        $v | Add-Member -MemberType ScriptMethod -Name SetResultColumnCount -Value { param($n) }
        $v | Add-Member -MemberType ScriptMethod -Name GetColumnIndex -Value { param($flag, $name) $i = 100 + ([string]$name).Length * 7 + [int][char]([string]$name)[0] + ([int][char]([string]$name)[([string]$name).Length - 1]) * 1000; $this.Names[$i] = [string]$name; return $i }
        $v | Add-Member -MemberType ScriptMethod -Name SetResultColumn -Value { param($i) [void]$this.Cols.Add($this.Names[$i]) }
        $v | Add-Member -MemberType ScriptMethod -Name SetRestriction -Value { param($i, $op, $sort, $val) }
        $v | Add-Member -MemberType ScriptMethod -Name OpenView -Value {
            $e = [pscustomobject]@{ Rows = @($this.Table); Pos = -1; Cols = @($this.Cols) }
            $e | Add-Member -MemberType ScriptMethod -Name Next -Value { $this.Pos++; if ($this.Pos -lt $this.Rows.Count) { return $this.Pos } else { return -1 } }
            $e | Add-Member -MemberType ScriptMethod -Name EnumCertViewColumn -Value {
                $c = [pscustomobject]@{ Row = $this.Rows[$this.Pos]; Cols = $this.Cols; Pos = -1 }
                $c | Add-Member -MemberType ScriptMethod -Name Next -Value { $this.Pos++; if ($this.Pos -lt $this.Cols.Count) { return $this.Pos } else { return -1 } }
                $c | Add-Member -MemberType ScriptMethod -Name GetName -Value { return $this.Cols[$this.Pos] }
                $c | Add-Member -MemberType ScriptMethod -Name GetValue -Value { param($f) return $this.Row[$this.Cols[$this.Pos]] }
                return $c }
            return $e }
        return $v
    }
    # The PQC-1 estate (a classical root with an ML-DSA sub, and a post-quantum hierarchy), with or without issued-certificate summaries.
    $script:Entry = {
        param($Cert, [string]$CaName, [string]$Role)
        $info = InModuleScope MspkiHealthCheck -Parameters @{ C = $Cert } { param($C) Get-MspkiCertificateInfo -Certificate $C }
        [pscustomobject]@{ Thumbprint = $Cert.Thumbprint; CAName = $CaName; Role = $Role; Lifecycle = 'Current'; LifecycleConfidence = 'Referenced'; Leftover = $false
            LifecycleBasis = 'test'; Sources = @('AD:CertificationAuthorities'); Info = $info; Certificate = $Cert }
    }
    $script:Estate = {
        param($Issued = $null)
        $rsaRoot = & $script:Load 'rsa3072-root.cer'; $mixedSub = & $script:Load 'mldsa65-sub-under-rsa.cer'
        $pqRoot = & $script:Load 'mldsa87-root.cer'; $pqSub = & $script:Load 'mldsa65-sub.cer'
        $pqCrl = [IO.File]::ReadAllBytes((Join-Path $script:Pqc 'mldsa65-sub.crl'))
        $cas = @(
            [pscustomobject]@{ Name = 'Example-Sub-CA-Mixed'; CommonName = 'Example-Sub-CA-Mixed'; DnsHostName = 'ca01.corp.example.test'; Config = 'ca01.corp.example.test\Example-Sub-CA-Mixed'; Templates = @('WebServer'); CertificateThumbprints = @($mixedSub.Thumbprint); Properties = $null }
            [pscustomobject]@{ Name = 'Example-PQC-Sub-CA'; CommonName = 'Example-PQC-Sub-CA'; DnsHostName = 'pqc-sub01.corp.example.test'; Config = 'pqc-sub01.corp.example.test\Example-PQC-Sub-CA'; Templates = @('PQC-WebServer')
                CertificateThumbprints = @($pqSub.Thumbprint)
                Properties = [pscustomobject]@{ SigningCertificates = @([pscustomobject]@{ AiaUrls = @('http://pki.example.test/pqc/sub.crt'); CdpUrls = @('http://pki.example.test/pqc/sub.crl'); BaseCrl = $null; DeltaCrl = $null }) } }
        )
        $certs = @((& $script:Entry $rsaRoot '' 'StandaloneRoot'), (& $script:Entry $mixedSub 'Example-Sub-CA-Mixed' 'EnterpriseSubordinate'), (& $script:Entry $pqRoot '' 'StandaloneRoot'), (& $script:Entry $pqSub 'Example-PQC-Sub-CA' 'EnterpriseSubordinate'))
        $tpl = @(
            [pscustomobject]@{ Name = 'WebServer'; DisplayName = 'Web Server'; SchemaVersion = 1; Providers = @('Microsoft RSA SChannel Cryptographic Provider'); KeySpec = 1; KeyFlag = 0; MinimalKeySize = 2048; CryptoSettings = $null }
            [pscustomobject]@{ Name = 'PQC-WebServer'; DisplayName = 'PQC Web Server'; SchemaVersion = 3; Providers = @('Microsoft Software Key Storage Provider'); KeySpec = 2; KeyFlag = 0x02020000; MinimalKeySize = 15616
                CryptoSettings = [pscustomobject]@{ Read = $true; AsymmetricAlgorithm = 'ML-DSA:65'; HashAlgorithm = 'SHA256'; KeyUsage = 2; Settings = @{} } }
        )
        $settings = @(
            [pscustomobject]@{ CA = 'Example-Sub-CA-Mixed'; Host = 'ca01.corp.example.test'; Outcome = 'Denied'; Platform = $null }
            [pscustomobject]@{ CA = 'Example-PQC-Sub-CA'; Host = 'pqc-sub01.corp.example.test'; Outcome = 'Denied'; Platform = $null }
        )
        $inv = [pscustomobject]@{ AdRead = $true; TemplatesRead = $true; EnterpriseCAs = $cas; CACertificates = $certs; Templates = $tpl; CaSettings = $settings
            Leads = @(); NdesHosts = @(); Kra = @(); AdContext = [pscustomobject]@{ DomainController = '' } }
        if ($null -ne $Issued) { $inv | Add-Member -NotePropertyName 'IssuedCertificates' -NotePropertyValue $Issued }
        $chainOk = New-MspkiFinding -Category 'Hierarchy' -Target 'Example-PQC-Sub-CA' -Status 'Pass' -StatusCode 'OK' -Sources @('AD:EnrollmentServices') -Message 'Chain of Example-PQC-Sub-CA is complete and every signature verifies.'
        InModuleScope MspkiHealthCheck -Parameters @{ Crl = $pqCrl } { param($Crl)
            Reset-MspkiCryptoSighting
            Add-MspkiCryptoSighting -Touchpoint 'CDP' -Address 'http://pki.example.test/pqc/sub.crl' -RelatedCA 'Example-PQC-Sub-CA' -Crl (ConvertFrom-MspkiCrl -Bytes $Crl)
        }
        return [pscustomobject]@{ Discovery = [pscustomobject]@{ Inventory = $inv }; Findings = @($chainOk) }
    }
    $script:Analyze = { param($e)
        InModuleScope MspkiHealthCheck -Parameters @{ D = $e.Discovery; F = $e.Findings; N = $script:Now } { param($D, $F, $N)
            Invoke-MspkiQuantumReadinessAnalysis -Discovery $D -Findings $F -Now $N } }
    # Issued-certificate summaries as Invoke-MspkiIssuedCertificateAnalysis attaches them, built from rows by the product's own summary.
    $script:Issued = {
        param([object[]]$Rows, [string]$Status = 'Read')
        $sum = $null
        if ($Status -eq 'Read') {
            $sum = InModuleScope MspkiHealthCheck -Parameters @{ R = $Rows; N = $script:Now } { param($R, $N)
                Get-MspkiIssuedCertificateSummary -Rows $R -Now $N -PublishedTemplates @('PQC-WebServer') -SelfRequesters @('CORP\admin1', '*\WEB01$') }
        }
        [pscustomobject][ordered]@{ Requested = $true; MaxRows = 50000; CAs = @([pscustomobject][ordered]@{ CA = 'Example-PQC-Sub-CA'; Config = 'pqc-sub01.corp.example.test\Example-PQC-Sub-CA'; Status = $Status; Reason = ''; Rows = @($Rows).Count; Truncated = $false; Pages = 1; ElapsedMs = 5; Summary = $sum }) }
    }
    # A CA certificate entry with a hand-made certificate summary (no fixture needed for a weak key or signature).
    $script:FakeCa = {
        param([string]$Name, [string]$KeyAlgorithm, $KeySize, [string]$KeyText, [string]$KeyClass, [string]$SigOid, [string]$SigText, [string]$SigClass, [string]$Tp, [int]$DaysLeft = 900)
        [pscustomobject]@{ Thumbprint = $Tp; CAName = $Name; Role = 'EnterpriseSubordinate'; Lifecycle = 'Current'; Sources = @('AD:CertificationAuthorities')
            Info = [pscustomobject]@{ Subject = ('CN={0}' -f $Name); Issuer = 'CN=Example-Root-CA'; Thumbprint = $Tp; SelfIssued = $false; KeyAlgorithm = $KeyAlgorithm; KeySize = $KeySize; KeyText = $KeyText; KeyClass = $KeyClass
                SignatureOid = $SigOid; SignatureAlgorithm = $SigText; SignatureText = $SigText; SignatureClass = $SigClass; NotAfter = $script:Now.AddDays($DaysLeft).ToString('yyyy-MM-ddTHH:mm:ssZ') } }
    }
    $script:Tpl = {
        param([string]$Name, [int]$Schema, [string[]]$Providers, $MinKey, [string]$Alg = '', [string]$Hash = '')
        [pscustomobject]@{ Name = $Name; DisplayName = $Name; SchemaVersion = $Schema; Providers = @($Providers); MinimalKeySize = $MinKey
            CryptoSettings = $(if ($Alg -or $Hash) { [pscustomobject]@{ Read = $true; AsymmetricAlgorithm = $Alg; HashAlgorithm = $Hash; KeyUsage = 2; Settings = @{} } } else { $null }) }
    }
    $script:Weak = {
        param([object[]]$CaCerts = @(), [object[]]$Templates = @(), [string[]]$Published = @(), [object[]]$Findings = @(), [bool]$TemplatesRead = $true)
        $inv = [pscustomobject]@{ AdRead = $true; TemplatesRead = $TemplatesRead; CACertificates = @($CaCerts); Templates = @($Templates)
            EnterpriseCAs = @([pscustomobject]@{ Name = 'Example-Sub-CA'; Templates = @($Published) }) }
        InModuleScope MspkiHealthCheck -Parameters @{ I = $inv; F = $Findings; N = $script:Now } { param($I, $F, $N) Test-MspkiWeakCryptography -Inventory $I -Findings $F -Now $N }
    }
}

Describe 'PQC-2 PQ1-2: the CA database reader also reads the public-key algorithm and length' {
    It 'asks for PublicKeyAlgorithm and PublicKeyLength, still never for a certificate, request or key blob' {
        $row = @{ 'Request.RequestID' = 1; 'CertificateTemplate' = 'User'; 'Request.RequesterName' = 'CORP\u1'; 'CommonName' = 'u1'; 'NotBefore' = [datetime]'2026-01-01'; 'NotAfter' = [datetime]'2027-01-01'
            'SerialNumber' = '01'; 'Request.Disposition' = 20; 'PublicKeyAlgorithm' = $script:Rsa; 'PublicKeyLength' = 2048 }
        $fake = & $script:newFakeView @($row)
        $r = InModuleScope MspkiHealthCheck -Parameters @{ V = $fake } { param($V) & $script:MspkiIssuedDbReader 'x\y' 0 10 $V }
        @($fake.Cols) | Should -Contain 'PublicKeyAlgorithm'
        @($fake.Cols) | Should -Contain 'PublicKeyLength'
        (@($fake.Cols) -join ' ') | Should -Not -Match 'Raw|Binary|Blob'
        $r.Rows[0]['publickeyalgorithm'] | Should -Be $script:Rsa
        $r.Rows[0]['publickeylength'] | Should -Be '2048'
    }
    It 'a normalised row carries the key algorithm and length, and the CSV keeps its nine columns' {
        $x = InModuleScope MspkiHealthCheck -Parameters @{ O = $script:MlDsa65 } { param($O)
            ConvertTo-MspkiIssuedRow -Row @{ 'request.requestid' = '7'; 'request.disposition' = '20'; 'publickeyalgorithm' = $O; 'publickeylength' = '15616' } -CaName 'Example-PQC-Sub-CA' }
        $x.KeyAlgorithmOid | Should -Be $script:MlDsa65
        $x.KeyLength | Should -Be '15616'
        $csv = InModuleScope MspkiHealthCheck -Parameters @{ X = $x } { param($X) ConvertTo-MspkiIssuedCertificateCsv -Rows @($X) }
        ($csv -split "`r`n")[0] | Should -Be '"CA","Request id","Template","Requester","Common name","Valid from","Valid to","Serial number","Status"'
    }
}

Describe 'PQC-2 PQ1-2: an issued key is named from its identifier and length, never guessed (D51)' {
    It '<Oid> with <Bits> bits is "<Text>" (<Class>)' -TestCases @(
        @{ Oid = '1.2.840.113549.1.1.1'; Bits = '2048'; Text = 'RSA 2048'; Class = 'QuantumVulnerable'; Family = 'RSA' }
        @{ Oid = '1.2.840.113549.1.1.1'; Bits = '1024'; Text = 'RSA 1024'; Class = 'WeakToday'; Family = 'RSA' }
        @{ Oid = '1.2.840.10045.2.1'; Bits = '256'; Text = 'ECDSA P-256'; Class = 'QuantumVulnerable'; Family = 'ECDSA' }
        @{ Oid = '1.2.840.10045.2.1'; Bits = '192'; Text = 'ECDSA, 192-bit curve'; Class = 'WeakToday'; Family = 'ECDSA' }
        @{ Oid = '2.16.840.1.101.3.4.3.18'; Bits = '15616'; Text = ('ML-DSA-65 {0} NIST category 3' -f [char]0x00B7); Class = 'PostQuantum'; Family = 'ML-DSA' }
        @{ Oid = '1.3.6.1.5.5.7.6.45'; Bits = '0'; Text = ('ML-DSA-65 + ECDSA P-256 (SHA-512) {0} NIST category 3' -f [char]0x00B7); Class = 'Composite'; Family = 'Composite ML-DSA' }
        @{ Oid = '1.2.3.4.5'; Bits = '99'; Text = 'Unknown (1.2.3.4.5)'; Class = 'Unknown'; Family = '' }
        @{ Oid = ''; Bits = ''; Text = 'Not recorded'; Class = 'Unknown'; Family = '' }
    ) {
        param($Oid, $Bits, $Text, $Class, $Family)
        $k = InModuleScope MspkiHealthCheck -Parameters @{ O = $Oid; B = $Bits } { param($O, $B) Get-MspkiIssuedKeyCrypto -Oid $O -Bits $B }
        $k.Text | Should -Be $Text
        $k.Class | Should -Be $Class
        $k.Family | Should -Be $Family
        if ($Class -in @('PostQuantum', 'Composite')) { $k.KeySize | Should -BeNullOrEmpty; $k.NistCategory | Should -BeGreaterThan 0 }
    }
}

Describe 'PQC-2 PQ1-2: the per-CA summary counts per algorithm family and level' {
    BeforeAll {
        $script:Rows = @(
            (& $script:Row $script:MlDsa65 '15616' 'CORP\web01$')                          # pilot: this computer
            (& $script:Row $script:MlDsa65 '15616' 'CORP\admin1')                          # pilot: the running account
            (& $script:Row $script:MlDsa65 '15616' 'CORP\app07$')                          # in use: another requester
            (& $script:Row $script:MlDsa65 '15616' 'CORP\app08$' 'Revoked')                # revoked: not in use
            (& $script:Row $script:MlDsa65 '15616' 'CORP\app09$' 'Issued' -5)              # expired: not in use
            (& $script:Row $script:Rsa '2048' 'CORP\u1' 'Issued' 300 'User')
            (& $script:Row $script:Rsa '2048' 'CORP\u2' 'Issued' 300 'User')
            (& $script:Row $script:Rsa '1024' 'CORP\u3' 'Issued' 300 'User')
        )
        $script:S = InModuleScope MspkiHealthCheck -Parameters @{ R = $script:Rows; N = $script:Now } { param($R, $N)
            Get-MspkiIssuedCertificateSummary -Rows $R -Now $N -PublishedTemplates @('PQC-WebServer', 'User') -SelfRequesters @('CORP\admin1', '*\WEB01$') }
    }
    It 'counts every certificate once per algorithm, with its family, level and class, and how many are still valid' {
        $by = @($script:S.ByAlgorithm)
        ($by | Measure-Object Count -Sum).Sum | Should -Be 8
        $ml = $by | Where-Object Algorithm -eq ('ML-DSA-65 {0} NIST category 3' -f [char]0x00B7)
        $ml.Count | Should -Be 5; $ml.Valid | Should -Be 3; $ml.Family | Should -Be 'ML-DSA'; $ml.NistCategory | Should -Be 3; $ml.Class | Should -Be 'PostQuantum'
        ($by | Where-Object Algorithm -eq 'RSA 2048').Count | Should -Be 2
        ($by | Where-Object Algorithm -eq 'RSA 1024').Class | Should -Be 'WeakToday'
    }
    It 'splits the valid post-quantum certificates into the pilot (this computer, the running account) and other requesters' {
        $p = $script:S.PostQuantumValid
        $p.Count | Should -Be 3
        $p.FromThisComputerOrAccount | Should -Be 2
        $p.FromOthers | Should -Be 1
        @($p.OtherRequesters | ForEach-Object Requester) | Should -Be @('CORP\app07$')
    }
    It 'the summary without self patterns counts nobody as pilot' {
        $s2 = InModuleScope MspkiHealthCheck -Parameters @{ R = $script:Rows; N = $script:Now } { param($R, $N) Get-MspkiIssuedCertificateSummary -Rows $R -Now $N }
        $s2.PostQuantumValid.FromOthers | Should -Be 3
    }
    It 'the patterns of this computer and the running account come from Windows, never from configuration' {
        $p = @(InModuleScope MspkiHealthCheck { Get-MspkiSelfRequesterPattern })
        $p.Count | Should -Be 2
        $p[1] | Should -Be ('*\{0}$' -f $env:COMPUTERNAME)
    }
}

Describe 'PQC-2 PQ1-2: Quantum Readiness uses the issued counts (coverage, model, Stage 4)' {
    It 'without the issued-certificate reader, the coverage says it was not asked for, and Stage 4 says so' {
        $r = & $script:Analyze (& $script:Estate)
        $c = @($r.Model.Coverage | Where-Object Touchpoint -eq 'Issued certificates')[0]
        $c.State | Should -Be 'NotUsed'
        $c4 = @(@($r.Model.Stages | Where-Object Number -eq 4)[0].Criteria)[0]
        $c4.Evidence | Should -Match 'issued certificates were not read'
        # Merged with main's rule (C3B-11): what was not read is "could not check", never "not met", also when an address was seen.
        ($null -eq $c4.Met) | Should -BeTrue
        $row = { param($T, $C) [pscustomobject]@{ Touchpoint = $T; Class = $C } }
        foreach ($x in @($null, $null), @([pscustomobject]@{ CAs = 2; Read = 1; Others = 0; Self = 1 }, $null), @([pscustomobject]@{ CAs = 2; Read = 2; Others = 0; Self = 1 }, $false), @([pscustomobject]@{ CAs = 2; Read = 1; Others = 1; Self = 0 }, $true)) {
            $s4 = InModuleScope MspkiHealthCheck -Parameters @{ I = $x[0]; R = @((& $row 'TLS' 'QuantumVulnerable')) } { param($I, $R) @((Get-MspkiQuantumStageCriteria -Inventory ([pscustomobject]@{ AdRead = $true; TemplatesRead = $true; EnterpriseCAs = @() }) -Rows $R -Issued $I).Stage4)[0] }
            [string]$s4.Met | Should -BeExactly ([string]$x[1])
        }
    }
    It 'with only pilot certificates (this computer, the running account) the coverage is Read and Stage 4 is not reached' {
        $iss = & $script:Issued @((& $script:Row $script:MlDsa65 '15616' 'CORP\web01$'), (& $script:Row $script:Rsa '2048' 'CORP\u1' 'Issued' 300 'User'))
        $r = & $script:Analyze (& $script:Estate $iss)
        $c = @($r.Model.Coverage | Where-Object Touchpoint -eq 'Issued certificates')[0]
        $c.State | Should -Be 'Read'
        $c.Detail | Should -Match '2 certificate\(s\) of 1 of 1 CA\(s\) counted per algorithm'
        $r.Model.Stage.Number | Should -Be 3
        $c4 = @(@($r.Model.Stages | Where-Object Number -eq 4)[0].Criteria)[0]
        $c4.Met | Should -BeFalse
        $c4.Evidence | Should -Match '0 valid post-quantum certificate\(s\) issued to other requesters, 1 to this computer, the running account or a server of this PKI \(pilot evidence\)'
        $ia = @($r.Model.IssuedAlgorithms)
        @($ia | Where-Object { $_.CA -eq 'Example-PQC-Sub-CA' -and $_.Algorithm -eq ('ML-DSA-65 {0} NIST category 3' -f [char]0x00B7) }).Count | Should -Be 1
    }
    It 'a valid post-quantum certificate issued to another requester reaches Stage 4, Transition' {
        $iss = & $script:Issued @((& $script:Row $script:MlDsa65 '15616' 'CORP\web01$'), (& $script:Row $script:MlDsa65 '15616' 'CORP\app07$'))
        $r = & $script:Analyze (& $script:Estate $iss)
        $r.Model.Stage.Number | Should -Be 4
        $r.Model.Stage.Name | Should -Be 'Transition'
    }
    It 'QuantumInventory.json carries the issued certificates counted per algorithm (PQ1-2)' {
        $iss = & $script:Issued @((& $script:Row $script:MlDsa65 '15616' 'CORP\app07$'), (& $script:Row $script:Rsa '2048' 'CORP\u1' 'Issued' 300 'User'))
        $r = & $script:Analyze (& $script:Estate $iss)
        $json = InModuleScope MspkiHealthCheck -Parameters @{ M = $r.Model } { param($M) ConvertTo-MspkiQuantumInventoryJson -Model $M }
        $o = $json | ConvertFrom-Json
        @($o.IssuedAlgorithms).Count | Should -Be 2
        @($o.IssuedAlgorithms | Where-Object { $_.Class -eq 'PostQuantum' -and $_.Valid -eq 1 }).Count | Should -Be 1
    }
    It 'a CA whose database was refused makes the coverage "needs rights", never Read' {
        $r = & $script:Analyze (& $script:Estate (& $script:Issued @() 'PermissionDenied'))
        @($r.Model.Coverage | Where-Object Touchpoint -eq 'Issued certificates')[0].State | Should -Be 'NeedsRights'
        $r.Model.Stage.Number | Should -Be 3
    }
}

Describe 'PQC-2 D81: the weak-today cryptography health check' {
    It 'a published template that allows RSA keys under 2048 bits is a confirmed Warning that explains itself' {
        $f = @(& $script:Weak -Templates @((& $script:Tpl 'Legacy-User' 2 @('Microsoft Enhanced Cryptographic Provider v1.0') 1024)) -Published @('Legacy-User'))
        $w = @($f | Where-Object Status -eq 'Warning')
        $w.Count | Should -Be 1
        $w[0].Category | Should -Be 'Template'; $w[0].StatusCode | Should -Be 'CONFIG_RISK'; $w[0].Confidence | Should -Be 'Confirmed'
        $w[0].Message | Should -Match '^Weak today: the published template Legacy-User allows keys of 1024 bits'
        $d = InModuleScope MspkiHealthCheck -Parameters @{ F = $w[0] } { param($F) Get-MspkiFindingDiagnosis -Finding $F }
        $d.Topic | Should -Be 'WEAK_TODAY_CRYPTO'
        @($d.Causes).Count | Should -BeGreaterThan 0
        @($d.Sources).Count | Should -BeGreaterThan 0
        foreach ($c in @($d.Causes)) { @($c.Confirm).Count | Should -BeGreaterThan 0; @($c.Fix).Count | Should -BeGreaterThan 0 }
    }
    It 'a template no CA publishes is not a finding' {
        $f = @(& $script:Weak -Templates @((& $script:Tpl 'Legacy-User' 2 @('Microsoft Enhanced Cryptographic Provider v1.0') 1024)) -Published @())
        @($f | Where-Object Status -eq 'Warning').Count | Should -Be 0
    }
    It 'a published template that asks for SHA-1 or MD5 request signatures is a Warning' {
        $f = @(& $script:Weak -Templates @((& $script:Tpl 'OCSP-Signing' 3 @() 2048 'RSA' 'SHA1')) -Published @('OCSP-Signing'))
        $w = @($f | Where-Object Status -eq 'Warning')
        $w.Count | Should -Be 1
        $w[0].Message | Should -Match 'SHA-1'
    }
    It 'a published template with an elliptic curve under 256 bits is a Warning; P-256 and ML-DSA are not' {
        $f = @(& $script:Weak -Templates @((& $script:Tpl 'Ec-Small' 4 @('Microsoft Software Key Storage Provider') 192 'ECDSA_P192' 'SHA256'), (& $script:Tpl 'Ec-Ok' 4 @('Microsoft Software Key Storage Provider') 256 'ECDSA_P256' 'SHA256'), (& $script:Tpl 'Pq' 3 @('Microsoft Software Key Storage Provider') 15616 'ML-DSA:65' 'SHA256')) -Published @('Ec-Small', 'Ec-Ok', 'Pq'))
        $w = @($f | Where-Object Status -eq 'Warning')
        $w.Count | Should -Be 1
        $w[0].Target | Should -Match 'Ec-Small'
    }
    It 'a CA certificate with a curve under 256 bits is a Warning (the generation check does not cover curves)' {
        $ca = & $script:FakeCa 'Example-Sub-CA-Ec' 'ECDSA' 192 'ECDSA, 192-bit curve' 'WeakToday' '1.2.840.10045.4.3.2' 'ecdsa-with-SHA256' 'QuantumVulnerable' 'AA11'
        $w = @(& $script:Weak -CaCerts @($ca) | Where-Object Status -eq 'Warning')
        $w.Count | Should -Be 1
        $w[0].Category | Should -Be 'Hierarchy'
        $w[0].Message | Should -Match '^Weak today: the CA certificate of Example-Sub-CA-Ec .*curve under 256 bits'
    }
    It 'a CA certificate with SHA-1 or RSA under 2048 that the generation check already reports is not reported twice' {
        $ca = & $script:FakeCa 'Example-Sub-CA-Old' 'RSA' 1024 'RSA 1024' 'WeakToday' '1.2.840.113549.1.1.5' 'sha1RSA' 'WeakToday' 'BB22'
        $gen = New-MspkiFinding -Category 'Hierarchy' -Target 'CN=Example-Sub-CA-Old (BB22)' -Status 'Fail' -StatusCode 'CONFIG_RISK' -Sources @('Analysis:Generations') `
            -Message 'CA certificate generation 1 of Example-Sub-CA-Old: RSA key of 1024 bits: below 2048 bits it is considered breakable and current clients reject it; signed with sha1RSA: clients that block SHA-1/MD5 reject the chain.'
        @(& $script:Weak -CaCerts @($ca) -Findings @($gen) | Where-Object Status -eq 'Warning').Count | Should -Be 0
        $w = @(& $script:Weak -CaCerts @($ca) | Where-Object Status -eq 'Warning')
        $w.Count | Should -Be 1
        $w[0].Message | Should -Match 'RSA key of 1024 bits'
        $w[0].Message | Should -Match 'SHA-1'
    }
    It 'an expired CA certificate is not judged' {
        $ca = & $script:FakeCa 'Example-Sub-CA-Gone' 'RSA' 1024 'RSA 1024' 'WeakToday' '1.2.840.113549.1.1.5' 'sha1RSA' 'WeakToday' 'CC33' -10
        @(& $script:Weak -CaCerts @($ca) | Where-Object Status -eq 'Warning').Count | Should -Be 0
    }
    It 'nothing weak is a Pass that says what it checked (D50)' {
        $ca = & $script:FakeCa 'Example-Sub-CA' 'RSA' 4096 'RSA 4096' 'QuantumVulnerable' '1.2.840.113549.1.1.11' 'sha256RSA' 'QuantumVulnerable' 'DD44'
        $f = @(& $script:Weak -CaCerts @($ca) -Templates @((& $script:Tpl 'User' 1 @('Microsoft Enhanced Cryptographic Provider v1.0') 2048)) -Published @('User'))
        # NIGHT-5 (D83): this CA has no CRL, so the hash it signs with is its own "Could not check" (Night5.WeakToday.Tests.ps1).
        $f = @($f | Where-Object { [string]$_.Message -notmatch 'signing hash' })
        $f.Count | Should -Be 1
        $f[0].Status | Should -Be 'Pass'
        $f[0].Message | Should -Match '1 CA certificate\(s\) and 1 published template\(s\)'
    }
    It 'templates that were not read make it "not checked" for templates, never a pass' {
        $f = @(& $script:Weak -TemplatesRead $false)
        @($f | Where-Object Status -eq 'Pass').Count | Should -Be 0
        @($f | Where-Object { $_.Status -eq 'Skipped' -and $_.StatusCode -eq 'NOT_TESTED' }).Count | Should -Be 1
    }
}

Describe 'PQC-2 D81 and D53: Quantum Readiness links to the health check and still never changes the score' {
    It 'PQ-03 names the health-check findings that report the weak items' {
        $e = & $script:Estate
        $weakCa = & $script:Load 'dsa2048-root.cer'
        $e.Discovery.Inventory.CACertificates = @($e.Discovery.Inventory.CACertificates) + @((& $script:Entry $weakCa '' 'StandaloneRoot'))
        $hc = New-MspkiFinding -Category 'Template' -Target 'Template Legacy-User' -Status 'Warning' -StatusCode 'CONFIG_RISK' -Sources @('AD:CertificateTemplates') -Message 'Weak today: the published template Legacy-User allows keys of 1024 bits (under 2048).'
        $e.Findings = @($e.Findings) + @($hc)
        $r = & $script:Analyze $e
        $p3 = $r.Findings | Where-Object Rule -eq 'PQ-03'
        $p3 | Should -Not -BeNullOrEmpty
        (@($p3.Evidence) -join ' ') | Should -Match ([regex]::Escape($hc.Id))
        $p3.Category | Should -Be 'QuantumReadiness'
    }
    It 'the health check is not a Quantum Readiness finding, so it counts in the score; Quantum Readiness does not' {
        $f = @(& $script:Weak -Templates @((& $script:Tpl 'Legacy-User' 2 @('Microsoft Enhanced Cryptographic Provider v1.0') 1024)) -Published @('Legacy-User'))
        @($f | Where-Object Category -eq 'QuantumReadiness').Count | Should -Be 0
        @($f | ForEach-Object { @($_.Sources) } | Where-Object { $_ -eq 'Analysis:QuantumReadiness' }).Count | Should -Be 0
    }
    It 'the engine runs the health check in its own stage' {
        $src = Get-Content -Raw (Join-Path $script:RepoRoot 'src\Start-MspkiHealthCheck.ps1')
        $src | Should -Match "Start-MspkiStageTimer -Stage 'Analysis:WeakCryptography'"
        $src | Should -Match 'Test-MspkiWeakCryptography -Inventory'
    }
}
